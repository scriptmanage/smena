#!/usr/bin/env python3
"""Smena Sync Server (v1.1.0).

Zero-dependency self-hosted synchronization backend for the Smena shift
calendar app. Uses only Python 3 standard library modules and SQLite (WAL).
"""

from __future__ import annotations

import datetime as dt
import gzip
import hashlib
import hmac
import json
import os
import re
import secrets
import signal
import sqlite3
import sys
import threading
import zlib
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any
from urllib.parse import parse_qs, urlparse

APP_NAME = "smena-sync"
APP_VERSION = "1.1.0"
ID_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_.-]{1,63}$")
DATE_KEY_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")

_SYNC_PREFIX = "/api/v1/sync/"
_WIDGET_PREFIX = "/api/v1/widget/"
_SHARED_PREFIX = "/api/v1/shared/"

_THREAD_LOCAL = threading.local()


def _load_env_file(path: str) -> None:
    if not path or not os.path.isfile(path):
        return
    try:
        with open(path, "r", encoding="utf-8") as f:
            for raw_line in f:
                line = raw_line.strip()
                if not line or line.startswith("#"):
                    continue
                if line.startswith("export "):
                    line = line[7:].strip()
                if "=" not in line:
                    continue
                key, value = line.split("=", 1)
                key = key.strip()
                value = value.strip()
                if not key or key in os.environ:
                    continue
                if len(value) >= 2 and value[0] == value[-1] and value[0] in ("'", '"'):
                    value = value[1:-1]
                os.environ[key] = value
    except OSError as exc:
        print(f"[smena-sync] warning: failed to read env file {path}: {exc}", file=sys.stderr)


def _utc_now_iso() -> str:
    return dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z")


def _hash_secret(secret: str, salt: str | None = None) -> tuple[str, str]:
    actual_salt = salt if salt is not None else secrets.token_hex(16)
    digest = hashlib.sha256(f"{actual_salt}:{secret}".encode("utf-8")).hexdigest()
    return actual_salt, digest


def _verify_secret(secret: str, salt: str, expected_hash: str) -> bool:
    if not secret or not salt or not expected_hash:
        return False
    _, actual_hash = _hash_secret(secret, salt)
    return hmac.compare_digest(actual_hash, expected_hash)


def _canonical_json_bytes(obj: Any) -> bytes:
    return json.dumps(obj, ensure_ascii=False, sort_keys=True, separators=(",", ":")).encode("utf-8")


def _format_minutes(minutes: int, use_24h: bool = True) -> str:
    norm = ((int(minutes) % 1440) + 1440) % 1440
    h, m = divmod(norm, 60)
    if use_24h:
        return f"{h:02d}:{m:02d}"
    period = "AM" if h < 12 else "PM"
    h12 = 12 if h % 12 == 0 else h % 12
    return f"{h12}:{m:02d} {period}"


def _format_time_range(is_all_day: bool, start_min: int, end_min: int, use_24h: bool = True) -> str:
    if is_all_day:
        return ""
    return f"{_format_minutes(start_min, use_24h)}-{_format_minutes(end_min, use_24h)}"


def _safe_int(value: Any, default: int = 0) -> int:
    try:
        return int(value)
    except (TypeError, ValueError):
        return default


class Config:
    def __init__(self) -> None:
        env_file = os.environ.get("SMENA_ENV_FILE", "").strip()
        if env_file:
            _load_env_file(env_file)

        self.host: str = os.environ.get("SMENA_HOST", "0.0.0.0").strip() or "0.0.0.0"
        self.port: int = _safe_int(os.environ.get("SMENA_PORT", "8420"), 8420)
        self.db_path: str = os.environ.get(
            "SMENA_DB_PATH", "/opt/smena-sync/data/smena.db"
        ).strip() or "/opt/smena-sync/data/smena.db"
        self.server_key: str = os.environ.get("SMENA_SERVER_KEY", "").strip()
        self.max_body_bytes: int = max(
            1024, _safe_int(os.environ.get("SMENA_MAX_BODY_BYTES", "10485760"), 10485760)
        )


def _get_db(db_path: str) -> sqlite3.Connection:
    conn = getattr(_THREAD_LOCAL, "conn", None)
    conn_path = getattr(_THREAD_LOCAL, "db_path", None)
    if conn is not None and conn_path == db_path:
        return conn

    if conn is not None:
        try:
            conn.close()
        except sqlite3.Error:
            pass

    conn = sqlite3.connect(db_path, timeout=5.0, isolation_level=None)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA journal_mode=WAL;")
    conn.execute("PRAGMA busy_timeout=5000;")
    conn.execute("PRAGMA synchronous=NORMAL;")
    conn.execute("PRAGMA foreign_keys=ON;")
    _THREAD_LOCAL.conn = conn
    _THREAD_LOCAL.db_path = db_path
    return conn


def _init_db(db_path: str) -> None:
    parent = os.path.dirname(os.path.abspath(db_path))
    if parent:
        os.makedirs(parent, mode=0o700, exist_ok=True)
    conn = _get_db(db_path)
    conn.execute("BEGIN IMMEDIATE;")
    try:
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS workspaces (
                id TEXT PRIMARY KEY,
                secret_salt TEXT NOT NULL,
                secret_hash TEXT NOT NULL,
                version INTEGER NOT NULL DEFAULT 0,
                updated_at TEXT NOT NULL,
                checksum TEXT NOT NULL,
                payload_gz BLOB NOT NULL
            )
            """
        )
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS shared_schedules (
                code_id TEXT PRIMARY KEY,
                secret_salt TEXT NOT NULL,
                secret_hash TEXT NOT NULL,
                owner_name TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                payload_gz BLOB NOT NULL
            )
            """
        )
        conn.execute("COMMIT;")
    except Exception:
        conn.execute("ROLLBACK;")
        raise


def _build_widget_snapshot(data: dict[str, Any], version: int, updated_at: str) -> dict[str, Any]:
    today = dt.datetime.now(dt.timezone.utc).date()
    today_key = today.isoformat()
    start_key = (today - dt.timedelta(days=30)).isoformat()
    end_key = (today + dt.timedelta(days=120)).isoformat()

    raw_settings = data.get("settings")
    settings = raw_settings if isinstance(raw_settings, dict) else {}
    show_shared = bool(settings.get("widgetShowSharedSchedules", True))
    first_day = _safe_int(settings.get("firstDayOfWeek", 1), 1)
    if first_day not in (1, 6, 7):
        first_day = 1
    locale_code = "en" if settings.get("localeCode") == "en" else "ru"
    use_24h = bool(settings.get("use24HourFormat", True))

    visible_jobs: dict[str, bool] = {}
    raw_jobs = data.get("jobs")
    if isinstance(raw_jobs, list):
        for job in raw_jobs:
            if isinstance(job, dict) and isinstance(job.get("id"), str):
                visible_jobs[job["id"]] = bool(job.get("isVisible", True))

    templates: dict[str, dict[str, Any]] = {}
    raw_templates = data.get("templates")
    if isinstance(raw_templates, list):
        for tpl in raw_templates:
            if isinstance(tpl, dict) and isinstance(tpl.get("id"), str):
                templates[tpl["id"]] = tpl

    sortable_days: dict[str, list[tuple[int, int, dict[str, Any]]]] = {}
    raw_shifts = data.get("shiftEntries")
    if isinstance(raw_shifts, list):
        for entry in raw_shifts:
            if not isinstance(entry, dict):
                continue
            date_key = entry.get("dateKey")
            if not isinstance(date_key, str) or not DATE_KEY_RE.match(date_key):
                continue
            if date_key < start_key or date_key > end_key:
                continue
            job_id = entry.get("jobId")
            if isinstance(job_id, str) and job_id in visible_jobs and not visible_jobs[job_id]:
                continue
            tpl_id = entry.get("templateId")
            tpl = templates.get(tpl_id) if isinstance(tpl_id, str) else None
            if tpl is None:
                continue

            has_custom = (
                entry.get("customStartMinutes") is not None
                or entry.get("customEndMinutes") is not None
            )
            is_all_day = (not has_custom) and bool(tpl.get("isAllDay", False))
            start_min = _safe_int(
                entry.get("customStartMinutes")
                if entry.get("customStartMinutes") is not None
                else tpl.get("startMinutes", 0),
                0,
            )
            end_min = _safe_int(
                entry.get("customEndMinutes")
                if entry.get("customEndMinutes") is not None
                else tpl.get("endMinutes", 0),
                0,
            )
            short_label = str(tpl.get("shortLabel") or "").strip()
            name = str(tpl.get("name") or "").strip()
            label = short_label or name or str(tpl_id or "")
            color = _safe_int(tpl.get("colorValue", 0xFF3E7BFA), 0xFF3E7BFA)
            item = {
                "label": label,
                "color": color,
                "time": _format_time_range(is_all_day, start_min, end_min, use_24h),
                "isShared": False,
                "owner": None,
            }
            sortable_days.setdefault(date_key, []).append(
                (0 if is_all_day else 1, start_min, item)
            )

    days: dict[str, list[dict[str, Any]]] = {}
    for date_key in sorted(sortable_days.keys()):
        items = sorted(sortable_days[date_key], key=lambda t: (t[0], t[1]))
        days[date_key] = [t[2] for t in items]

    if show_shared:
        raw_shared = data.get("sharedSchedules")
        if isinstance(raw_shared, list):
            for sched in raw_shared:
                if not isinstance(sched, dict):
                    continue
                if not bool(sched.get("isVisible", True)):
                    continue
                owner = str(sched.get("ownerName") or "").strip()
                avatar_color = _safe_int(sched.get("avatarColorValue", 0xFF6C8CFF), 0xFF6C8CFF)
                raw_entries = sched.get("entries")
                if not isinstance(raw_entries, list):
                    continue
                for entry in raw_entries:
                    if not isinstance(entry, dict):
                        continue
                    date_key = entry.get("dateKey")
                    if not isinstance(date_key, str) or not DATE_KEY_RE.match(date_key):
                        continue
                    if date_key < start_key or date_key > end_key:
                        continue
                    is_all_day = bool(entry.get("isAllDay", False))
                    start_min = _safe_int(entry.get("startMinutes", 0), 0)
                    end_min = _safe_int(entry.get("endMinutes", 0), 0)
                    label = str(entry.get("label") or "").strip() or owner
                    color = _safe_int(entry.get("colorValue", avatar_color), avatar_color)
                    days.setdefault(date_key, []).append(
                        {
                            "label": label,
                            "color": color,
                            "time": _format_time_range(is_all_day, start_min, end_min, use_24h),
                            "isShared": True,
                            "owner": owner,
                        }
                    )

    return {
        "version": version,
        "updatedAt": updated_at,
        "todayKey": today_key,
        "days": days,
        "showSharedSchedules": show_shared,
        "firstDayOfWeek": first_day,
        "localeCode": locale_code,
    }


def _make_handler(config: Config):
    class SmenaRequestHandler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"
        timeout = 60

        def log_message(self, format: str, *args: Any) -> None:  # noqa: A002
            # Minimal structured log without headers, tokens, or secrets.
            sys.stdout.write(
                f"[{_utc_now_iso()}] {self.client_address[0]} {format % args}\n"
            )
            sys.stdout.flush()

        def _add_common_headers(self) -> None:
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header(
                "Access-Control-Allow-Headers",
                "Content-Type, Authorization, X-Workspace-Secret, X-Share-Secret",
            )
            self.send_header("Access-Control-Allow-Methods", "GET, PUT, DELETE, OPTIONS")

        def _send_empty(self, status: int) -> None:
            self.send_response(status)
            self._add_common_headers()
            self.send_header("Content-Length", "0")
            self.end_headers()

        def _send_json(self, status: int, payload: dict[str, Any]) -> None:
            raw = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
            accept_enc = self.headers.get("Accept-Encoding", "").lower()
            use_gzip = "gzip" in accept_enc and len(raw) >= 1024
            body = gzip.compress(raw, compresslevel=5) if use_gzip else raw

            self.send_response(status)
            self._add_common_headers()
            self.send_header("Content-Type", "application/json; charset=utf-8")
            if use_gzip:
                self.send_header("Content-Encoding", "gzip")
                self.send_header("Vary", "Accept-Encoding")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            if self.command != "HEAD":
                self.wfile.write(body)

        def _send_error_json(self, status: int, code: str, extra: dict[str, Any] | None = None) -> None:
            body: dict[str, Any] = {"error": code}
            if extra:
                body.update(extra)
            self._send_json(status, body)

        def _check_server_auth(self) -> bool:
            if not config.server_key:
                return True
            auth = self.headers.get("Authorization", "")
            prefix = "Bearer "
            if not auth.startswith(prefix):
                self._send_error_json(HTTPStatus.UNAUTHORIZED, "unauthorized")
                return False
            token = auth[len(prefix):].strip()
            if not hmac.compare_digest(
                token.encode("utf-8"), config.server_key.encode("utf-8")
            ):
                self._send_error_json(HTTPStatus.UNAUTHORIZED, "unauthorized")
                return False
            return True

        def _extract_id(self, path: str, prefix: str) -> str | None:
            suffix = path[len(prefix):]
            if "/" in suffix or not ID_RE.match(suffix):
                return None
            return suffix

        def _read_json_body(self) -> tuple[dict[str, Any] | None, bool]:
            max_bytes = config.max_body_bytes
            cl_header = self.headers.get("Content-Length")
            if cl_header is None:
                self._send_error_json(HTTPStatus.LENGTH_REQUIRED, "content_length_required")
                return None, False
            try:
                content_length = int(cl_header)
            except ValueError:
                self._send_error_json(HTTPStatus.BAD_REQUEST, "invalid_content_length")
                return None, False
            if content_length < 0 or content_length > max_bytes:
                self._send_error_json(HTTPStatus.REQUEST_ENTITY_TOO_LARGE, "payload_too_large")
                return None, False

            raw = self.rfile.read(content_length) if content_length > 0 else b""
            if len(raw) != content_length:
                self._send_error_json(HTTPStatus.BAD_REQUEST, "incomplete_body")
                return None, False

            content_enc = self.headers.get("Content-Encoding", "").strip().lower()
            if content_enc == "gzip":
                try:
                    decomp = zlib.decompressobj(16 + zlib.MAX_WBITS)
                    out = bytearray()
                    chunk_size = 65536
                    pos = 0
                    while pos < len(raw):
                        piece = decomp.decompress(raw[pos : pos + chunk_size], max_bytes - len(out) + 1)
                        out.extend(piece)
                        if len(out) > max_bytes:
                            self._send_error_json(HTTPStatus.REQUEST_ENTITY_TOO_LARGE, "payload_too_large")
                            return None, False
                        pos += chunk_size
                    tail = decomp.flush(max_bytes - len(out) + 1)
                    out.extend(tail)
                    if len(out) > max_bytes:
                        self._send_error_json(HTTPStatus.REQUEST_ENTITY_TOO_LARGE, "payload_too_large")
                        return None, False
                    if not decomp.eof:
                        self._send_error_json(HTTPStatus.BAD_REQUEST, "invalid_gzip")
                        return None, False
                    raw = bytes(out)
                except zlib.error:
                    self._send_error_json(HTTPStatus.BAD_REQUEST, "invalid_gzip")
                    return None, False
            elif content_enc not in ("", "identity"):
                self._send_error_json(HTTPStatus.UNSUPPORTED_MEDIA_TYPE, "unsupported_content_encoding")
                return None, False

            try:
                parsed = json.loads(raw.decode("utf-8"))
            except (UnicodeDecodeError, json.JSONDecodeError):
                self._send_error_json(HTTPStatus.BAD_REQUEST, "invalid_json")
                return None, False

            if not isinstance(parsed, dict):
                self._send_error_json(HTTPStatus.BAD_REQUEST, "json_object_required")
                return None, False
            return parsed, True

        def _dispatch(self) -> None:
            parsed_url = urlparse(self.path)
            path = parsed_url.path
            query = parse_qs(parsed_url.query)

            if self.command == "OPTIONS":
                self._send_empty(HTTPStatus.NO_CONTENT)
                return

            if path == "/api/v1/health" and self.command == "GET":
                self._send_json(
                    HTTPStatus.OK,
                    {
                        "ok": True,
                        "app": APP_NAME,
                        "version": APP_VERSION,
                        "authRequired": bool(config.server_key),
                        "time": _utc_now_iso(),
                    },
                )
                return

            if not self._check_server_auth():
                return

            if path.startswith(_SYNC_PREFIX):
                workspace = self._extract_id(path, _SYNC_PREFIX)
                if workspace is None:
                    self._send_error_json(HTTPStatus.BAD_REQUEST, "invalid_workspace_id")
                    return
                if self.command == "GET":
                    self._handle_get_sync(workspace, query)
                elif self.command == "PUT":
                    self._handle_put_sync(workspace)
                elif self.command == "DELETE":
                    self._handle_delete_sync(workspace)
                else:
                    self._send_error_json(HTTPStatus.METHOD_NOT_ALLOWED, "method_not_allowed")
                return

            if path.startswith(_WIDGET_PREFIX):
                workspace = self._extract_id(path, _WIDGET_PREFIX)
                if workspace is None:
                    self._send_error_json(HTTPStatus.BAD_REQUEST, "invalid_workspace_id")
                    return
                if self.command == "GET":
                    self._handle_get_widget(workspace)
                else:
                    self._send_error_json(HTTPStatus.METHOD_NOT_ALLOWED, "method_not_allowed")
                return

            if path.startswith(_SHARED_PREFIX):
                code_id = self._extract_id(path, _SHARED_PREFIX)
                if code_id is None:
                    self._send_error_json(HTTPStatus.BAD_REQUEST, "invalid_code_id")
                    return
                if self.command == "GET":
                    self._handle_get_shared(code_id)
                elif self.command == "PUT":
                    self._handle_put_shared(code_id)
                else:
                    self._send_error_json(HTTPStatus.METHOD_NOT_ALLOWED, "method_not_allowed")
                return

            self._send_error_json(HTTPStatus.NOT_FOUND, "not_found")

        def _handle_get_sync(self, workspace: str, query: dict[str, list[str]]) -> None:
            ws_secret = self.headers.get("X-Workspace-Secret", "")
            if not ws_secret:
                self._send_error_json(HTTPStatus.UNAUTHORIZED, "invalid_workspace_secret")
                return

            conn = _get_db(config.db_path)
            row = conn.execute(
                "SELECT secret_salt, secret_hash, version, updated_at, checksum, payload_gz FROM workspaces WHERE id = ?",
                (workspace,),
            ).fetchone()
            if row is None:
                self._send_error_json(HTTPStatus.NOT_FOUND, "workspace_not_found")
                return
            if not _verify_secret(ws_secret, row["secret_salt"], row["secret_hash"]):
                self._send_error_json(HTTPStatus.UNAUTHORIZED, "invalid_workspace_secret")
                return

            since_raw = query.get("sinceVersion", [None])[0]
            if since_raw is not None:
                try:
                    if int(since_raw) == int(row["version"]):
                        self._send_empty(HTTPStatus.NOT_MODIFIED)
                        return
                except ValueError:
                    pass

            data = json.loads(gzip.decompress(row["payload_gz"]).decode("utf-8"))
            self._send_json(
                HTTPStatus.OK,
                {
                    "version": int(row["version"]),
                    "updatedAt": row["updated_at"],
                    "checksum": row["checksum"],
                    "data": data,
                },
            )

        def _handle_put_sync(self, workspace: str) -> None:
            ws_secret = self.headers.get("X-Workspace-Secret", "")
            if not ws_secret:
                self._send_error_json(HTTPStatus.UNAUTHORIZED, "invalid_workspace_secret")
                return
            if len(ws_secret) < 4:
                self._send_error_json(HTTPStatus.BAD_REQUEST, "workspace_secret_too_short")
                return

            body, ok = self._read_json_body()
            if not ok or body is None:
                return

            data = body.get("data")
            if not isinstance(data, dict):
                self._send_error_json(HTTPStatus.BAD_REQUEST, "data_object_required")
                return

            force = bool(body.get("force", False))
            base_version_raw = body.get("baseVersion")
            base_version: int | None = None
            if base_version_raw is not None:
                if isinstance(base_version_raw, bool):
                    self._send_error_json(HTTPStatus.BAD_REQUEST, "invalid_base_version")
                    return
                try:
                    base_version = int(base_version_raw)
                except (TypeError, ValueError):
                    self._send_error_json(HTTPStatus.BAD_REQUEST, "invalid_base_version")
                    return

            canonical_bytes = _canonical_json_bytes(data)
            checksum = hashlib.sha256(canonical_bytes).hexdigest()
            payload_gz = gzip.compress(canonical_bytes, compresslevel=6)
            now_iso = _utc_now_iso()

            conn = _get_db(config.db_path)
            conn.execute("BEGIN IMMEDIATE;")
            try:
                row = conn.execute(
                    "SELECT secret_salt, secret_hash, version, updated_at FROM workspaces WHERE id = ?",
                    (workspace,),
                ).fetchone()
                if row is None:
                    salt, digest = _hash_secret(ws_secret)
                    new_version = 1
                    conn.execute(
                        """
                        INSERT INTO workspaces (id, secret_salt, secret_hash, version, updated_at, checksum, payload_gz)
                        VALUES (?, ?, ?, ?, ?, ?, ?)
                        """,
                        (workspace, salt, digest, new_version, now_iso, checksum, payload_gz),
                    )
                else:
                    if not _verify_secret(ws_secret, row["secret_salt"], row["secret_hash"]):
                        conn.execute("ROLLBACK;")
                        self._send_error_json(HTTPStatus.UNAUTHORIZED, "invalid_workspace_secret")
                        return
                    current_version = int(row["version"])
                    if base_version is not None and not force and base_version != current_version:
                        updated_at = row["updated_at"]
                        conn.execute("ROLLBACK;")
                        self._send_error_json(
                            HTTPStatus.CONFLICT,
                            "version_conflict",
                            {"serverVersion": current_version, "updatedAt": updated_at},
                        )
                        return
                    new_version = current_version + 1
                    conn.execute(
                        """
                        UPDATE workspaces
                        SET version = ?, updated_at = ?, checksum = ?, payload_gz = ?
                        WHERE id = ?
                        """,
                        (new_version, now_iso, checksum, payload_gz, workspace),
                    )
                conn.execute("COMMIT;")
            except Exception:
                conn.execute("ROLLBACK;")
                raise

            self._send_json(
                HTTPStatus.OK,
                {
                    "ok": True,
                    "version": new_version,
                    "updatedAt": now_iso,
                    "checksum": checksum,
                },
            )

        def _handle_delete_sync(self, workspace: str) -> None:
            ws_secret = self.headers.get("X-Workspace-Secret", "")
            if not ws_secret:
                self._send_error_json(HTTPStatus.UNAUTHORIZED, "invalid_workspace_secret")
                return

            conn = _get_db(config.db_path)
            conn.execute("BEGIN IMMEDIATE;")
            try:
                row = conn.execute(
                    "SELECT secret_salt, secret_hash FROM workspaces WHERE id = ?",
                    (workspace,),
                ).fetchone()
                if row is None:
                    conn.execute("ROLLBACK;")
                    self._send_error_json(HTTPStatus.NOT_FOUND, "workspace_not_found")
                    return
                if not _verify_secret(ws_secret, row["secret_salt"], row["secret_hash"]):
                    conn.execute("ROLLBACK;")
                    self._send_error_json(HTTPStatus.UNAUTHORIZED, "invalid_workspace_secret")
                    return
                conn.execute("DELETE FROM workspaces WHERE id = ?", (workspace,))
                conn.execute("COMMIT;")
            except Exception:
                conn.execute("ROLLBACK;")
                raise

            self._send_json(HTTPStatus.OK, {"ok": True})

        def _handle_get_widget(self, workspace: str) -> None:
            ws_secret = self.headers.get("X-Workspace-Secret", "")
            if not ws_secret:
                self._send_error_json(HTTPStatus.UNAUTHORIZED, "invalid_workspace_secret")
                return

            conn = _get_db(config.db_path)
            row = conn.execute(
                "SELECT secret_salt, secret_hash, version, updated_at, payload_gz FROM workspaces WHERE id = ?",
                (workspace,),
            ).fetchone()
            if row is None:
                self._send_error_json(HTTPStatus.NOT_FOUND, "workspace_not_found")
                return
            if not _verify_secret(ws_secret, row["secret_salt"], row["secret_hash"]):
                self._send_error_json(HTTPStatus.UNAUTHORIZED, "invalid_workspace_secret")
                return

            data = json.loads(gzip.decompress(row["payload_gz"]).decode("utf-8"))
            snapshot = _build_widget_snapshot(data, int(row["version"]), row["updated_at"])
            self._send_json(HTTPStatus.OK, snapshot)

        def _handle_put_shared(self, code_id: str) -> None:
            share_secret = self.headers.get("X-Share-Secret", "")
            if not share_secret:
                self._send_error_json(HTTPStatus.UNAUTHORIZED, "share_secret_required")
                return
            if len(share_secret) < 4:
                self._send_error_json(HTTPStatus.BAD_REQUEST, "share_secret_too_short")
                return

            body, ok = self._read_json_body()
            if not ok or body is None:
                return

            owner_name = str(body.get("ownerName") or body.get("owner") or "").strip()
            if not owner_name:
                self._send_error_json(HTTPStatus.BAD_REQUEST, "owner_name_required")
                return
            entries = body.get("entries")
            if not isinstance(entries, list):
                self._send_error_json(HTTPStatus.BAD_REQUEST, "entries_list_required")
                return

            now_iso = _utc_now_iso()
            stored_payload = dict(body)
            stored_payload["ownerName"] = owner_name
            stored_payload["entries"] = entries
            stored_payload["updatedAt"] = now_iso
            payload_gz = gzip.compress(_canonical_json_bytes(stored_payload), compresslevel=6)

            conn = _get_db(config.db_path)
            conn.execute("BEGIN IMMEDIATE;")
            try:
                row = conn.execute(
                    "SELECT secret_salt, secret_hash FROM shared_schedules WHERE code_id = ?",
                    (code_id,),
                ).fetchone()
                if row is None:
                    salt, digest = _hash_secret(share_secret)
                    conn.execute(
                        """
                        INSERT INTO shared_schedules (code_id, secret_salt, secret_hash, owner_name, updated_at, payload_gz)
                        VALUES (?, ?, ?, ?, ?, ?)
                        """,
                        (code_id, salt, digest, owner_name, now_iso, payload_gz),
                    )
                else:
                    if not _verify_secret(share_secret, row["secret_salt"], row["secret_hash"]):
                        conn.execute("ROLLBACK;")
                        self._send_error_json(HTTPStatus.UNAUTHORIZED, "invalid_share_secret")
                        return
                    conn.execute(
                        """
                        UPDATE shared_schedules
                        SET owner_name = ?, updated_at = ?, payload_gz = ?
                        WHERE code_id = ?
                        """,
                        (owner_name, now_iso, payload_gz, code_id),
                    )
                conn.execute("COMMIT;")
            except Exception:
                conn.execute("ROLLBACK;")
                raise

            self._send_json(
                HTTPStatus.OK,
                {
                    "ok": True,
                    "codeId": code_id,
                    "ownerName": owner_name,
                    "updatedAt": now_iso,
                },
            )

        def _handle_get_shared(self, code_id: str) -> None:
            conn = _get_db(config.db_path)
            row = conn.execute(
                "SELECT code_id, owner_name, updated_at, payload_gz FROM shared_schedules WHERE code_id = ?",
                (code_id,),
            ).fetchone()
            if row is None:
                self._send_error_json(HTTPStatus.NOT_FOUND, "shared_schedule_not_found")
                return

            data = json.loads(gzip.decompress(row["payload_gz"]).decode("utf-8"))
            self._send_json(
                HTTPStatus.OK,
                {
                    "codeId": row["code_id"],
                    "ownerName": row["owner_name"],
                    "updatedAt": row["updated_at"],
                    "data": data,
                },
            )

        def _safe_dispatch(self) -> None:
            try:
                self._dispatch()
            except Exception as exc:
                sys.stderr.write(f"[{_utc_now_iso()}] unhandled error: {type(exc).__name__}: {exc}\n")
                sys.stderr.flush()
                try:
                    self._send_error_json(HTTPStatus.INTERNAL_SERVER_ERROR, "internal_error")
                except OSError:
                    pass

        def do_GET(self) -> None:  # noqa: N802
            self._safe_dispatch()

        def do_PUT(self) -> None:  # noqa: N802
            self._safe_dispatch()

        def do_DELETE(self) -> None:  # noqa: N802
            self._safe_dispatch()

        def do_OPTIONS(self) -> None:  # noqa: N802
            self._safe_dispatch()

    return SmenaRequestHandler


class SmenaHTTPServer(ThreadingHTTPServer):
    allow_reuse_address = True
    daemon_threads = True


def main() -> int:
    config = Config()
    _init_db(config.db_path)

    server = SmenaHTTPServer((config.host, config.port), _make_handler(config))

    def _shutdown_handler(signum: int, _frame: Any) -> None:
        sys.stdout.write(f"[{_utc_now_iso()}] received signal {signum}, shutting down\n")
        sys.stdout.flush()
        threading.Thread(target=server.shutdown, daemon=True).start()

    signal.signal(signal.SIGTERM, _shutdown_handler)
    signal.signal(signal.SIGINT, _shutdown_handler)

    auth_mode = "enabled" if config.server_key else "disabled"
    sys.stdout.write(
        f"[{_utc_now_iso()}] {APP_NAME} v{APP_VERSION} listening on "
        f"{config.host}:{config.port} (db={config.db_path}, auth={auth_mode})\n"
    )
    sys.stdout.flush()

    try:
        server.serve_forever()
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
