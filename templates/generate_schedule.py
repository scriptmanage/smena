#!/usr/bin/env python3
"""Zero-dependency Smena bulk schedule generator (1-10 years, JSON or CSV)."""

from __future__ import annotations

import argparse
import csv
import datetime as dt
import json
import sys
from pathlib import Path
from typing import Dict, List, Optional, Tuple

REST_TOKENS = {"", "-", "—", "off", "rest", "выходной", "вых", "none", "null"}

DEFAULT_TEMPLATES = {
    "день": {
        "name": "День",
        "short": "Д",
        "color": "#FF5C72",
        "start": "08:00",
        "end": "20:00",
        "breakMinutes": 60,
        "icon": "sun",
    },
    "д": {
        "name": "Д",
        "short": "Д",
        "color": "#FF5C72",
        "start": "08:00",
        "end": "20:00",
        "breakMinutes": 60,
        "icon": "sun",
    },
    "day": {
        "name": "Day",
        "short": "D",
        "color": "#FF5C72",
        "start": "08:00",
        "end": "20:00",
        "breakMinutes": 60,
        "icon": "sun",
    },
    "ночь": {
        "name": "Ночь",
        "short": "Н",
        "color": "#6C8CFF",
        "start": "20:00",
        "end": "08:00",
        "breakMinutes": 60,
        "icon": "moon",
    },
    "н": {
        "name": "Н",
        "short": "Н",
        "color": "#6C8CFF",
        "start": "20:00",
        "end": "08:00",
        "breakMinutes": 60,
        "icon": "moon",
    },
    "night": {
        "name": "Night",
        "short": "N",
        "color": "#6C8CFF",
        "start": "20:00",
        "end": "08:00",
        "breakMinutes": 60,
        "icon": "moon",
    },
    "отпуск": {
        "name": "Отпуск",
        "short": "Отп",
        "color": "#F4AF37",
        "allDay": True,
        "icon": "palm",
    },
    "vacation": {
        "name": "Vacation",
        "short": "Vac",
        "color": "#F4AF37",
        "allDay": True,
        "icon": "palm",
    },
}

FALLBACK_COLORS = [
    "#34C759",
    "#30D5C8",
    "#AF52DE",
    "#FF9F0A",
    "#5AC8FA",
    "#FF375F",
    "#FFD60A",
    "#32ADE6",
]


def parse_date(raw: str) -> dt.date:
    try:
        return dt.date.fromisoformat(raw.strip())
    except ValueError as exc:
        raise argparse.ArgumentTypeError(f"Invalid date '{raw}', expected YYYY-MM-DD") from exc


def add_years(d: dt.date, years: int) -> dt.date:
    try:
        return d.replace(year=d.year + years) - dt.timedelta(days=1)
    except ValueError:
        # Handle Feb 29 -> Feb 28
        return dt.date(d.year + years, 2, 28)


def parse_pattern(raw: str) -> List[Optional[str]]:
    items: List[Optional[str]] = []
    for part in raw.split(","):
        token = part.strip()
        if token.lower() in REST_TOKENS:
            items.append(None)
        else:
            items.append(token)
    if not items:
        raise ValueError("Pattern must contain at least one element.")
    return items


def parse_shared_arg(raw: str) -> Tuple[str, str, List[Optional[str]]]:
    parts = raw.split(":", 2)
    if len(parts) != 3:
        raise ValueError(
            f"Invalid --shared value '{raw}'. Expected format: 'Owner:#RRGGBB:D,-,N,-'"
        )
    owner, color, pat_raw = parts[0].strip(), parts[1].strip(), parts[2].strip()
    if not owner:
        raise ValueError("Shared schedule owner cannot be empty.")
    if not color.startswith("#"):
        color = f"#{color}"
    return owner, color, parse_pattern(pat_raw)


def build_templates(names: List[Optional[str]]) -> List[Dict[str, object]]:
    seen = set()
    templates: List[Dict[str, object]] = []
    color_idx = 0
    for name in names:
        if not name:
            continue
        key = name.lower()
        if key in seen:
            continue
        seen.add(key)
        preset = DEFAULT_TEMPLATES.get(key)
        if preset:
            tpl = dict(preset)
            tpl["name"] = name
            templates.append(tpl)
        else:
            templates.append(
                {
                    "name": name,
                    "short": name[:4],
                    "color": FALLBACK_COLORS[color_idx % len(FALLBACK_COLORS)],
                    "start": "09:00",
                    "end": "18:00",
                    "breakMinutes": 60,
                    "icon": "briefcase",
                }
            )
            color_idx += 1
    return templates


def generate_json_payload(
    *,
    title: str,
    start: dt.date,
    end: dt.date,
    pattern: List[Optional[str]],
    offset: int,
    job_name: Optional[str],
    currency: str,
    hourly_rate: float,
    shared_specs: List[Tuple[str, str, List[Optional[str]]]],
) -> Dict[str, object]:
    payload: Dict[str, object] = {
        "format": "smena-schedule-v1",
        "title": title,
    }
    if job_name:
        payload["job"] = {
            "name": job_name,
            "currency": currency,
            "hourlyRate": hourly_rate,
        }
    payload["templates"] = build_templates(pattern)
    payload["rules"] = [
        {
            "start": start.isoformat(),
            "end": end.isoformat(),
            "pattern": pattern,
            "offset": offset,
        }
    ]
    payload["days"] = {}

    if shared_specs:
        shared_list = []
        for owner, color, s_pat in shared_specs:
            shared_list.append(
                {
                    "ownerName": owner,
                    "color": color,
                    "rules": [
                        {
                            "start": start.isoformat(),
                            "end": end.isoformat(),
                            "pattern": s_pat,
                            "offset": 0,
                        }
                    ],
                    "days": {},
                }
            )
        payload["sharedSchedules"] = shared_list

    return payload


def write_csv(
    path: Path,
    *,
    start: dt.date,
    end: dt.date,
    pattern: List[Optional[str]],
    offset: int,
    shared_specs: List[Tuple[str, str, List[Optional[str]]]],
) -> int:
    templates = {
        str(t["name"]).lower(): t for t in build_templates(pattern)
    }
    rows = 0
    with path.open("w", encoding="utf-8-sig", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["date", "shift", "start", "end", "notes", "color", "owner"])
        total_days = (end - start).days
        for i in range(total_days + 1):
            cur = start + dt.timedelta(days=i)
            idx = (i + offset) % len(pattern)
            shift = pattern[idx]
            if shift is not None:
                tpl = templates.get(shift.lower(), {})
                writer.writerow(
                    [
                        cur.isoformat(),
                        shift,
                        "" if tpl.get("allDay") else tpl.get("start", ""),
                        "" if tpl.get("allDay") else tpl.get("end", ""),
                        "",
                        tpl.get("color", ""),
                        "",
                    ]
                )
                rows += 1
            for owner, color, s_pat in shared_specs:
                s_shift = s_pat[i % len(s_pat)]
                if s_shift is not None:
                    writer.writerow(
                        [cur.isoformat(), s_shift, "", "", "", color, owner]
                    )
                    rows += 1
    return rows


def main(argv: Optional[List[str]] = None) -> int:
    parser = argparse.ArgumentParser(
        description="Generate 1-10 year shift schedules for Smena (smena-schedule-v1 JSON or CSV)."
    )
    parser.add_argument(
        "--start",
        type=parse_date,
        default=dt.date.today().replace(month=1, day=1),
        help="Start date in YYYY-MM-DD (default: Jan 1 of current year).",
    )
    parser.add_argument(
        "--end",
        type=parse_date,
        default=None,
        help="End date in YYYY-MM-DD (overrides --years).",
    )
    parser.add_argument(
        "--years",
        type=int,
        default=1,
        help="Number of years to generate (1-10, default: 1).",
    )
    parser.add_argument(
        "--pattern",
        required=True,
        help="Comma-separated cycle, use '-' for rest days. Example: 'День,Ночь,-,-'",
    )
    parser.add_argument(
        "--offset",
        type=int,
        default=0,
        help="Starting index inside the rotation pattern (default: 0).",
    )
    parser.add_argument(
        "--title",
        default=None,
        help="Schedule title (JSON format).",
    )
    parser.add_argument(
        "--job",
        default=None,
        help="Optional job name (JSON format).",
    )
    parser.add_argument(
        "--currency",
        default="RUB",
        help="Job currency code (default: RUB).",
    )
    parser.add_argument(
        "--hourly-rate",
        type=float,
        default=0.0,
        help="Default hourly rate for the job (default: 0).",
    )
    parser.add_argument(
        "--shared",
        action="append",
        default=[],
        help="Optional shared schedule 'Owner:#RRGGBB:pattern'. May be repeated.",
    )
    parser.add_argument(
        "--format",
        choices=["json", "csv"],
        default="json",
        help="Output format (default: json).",
    )
    parser.add_argument(
        "--output",
        required=True,
        help="Output file path.",
    )

    args = parser.parse_args(argv)
    if args.end is not None:
        end = args.end
    else:
        years = max(1, min(10, args.years))
        end = add_years(args.start, years)

    if end < args.start:
        print("Error: --end must be on or after --start.", file=sys.stderr)
        return 2

    pattern = parse_pattern(args.pattern)
    shared_specs = [parse_shared_arg(s) for s in args.shared]
    out_path = Path(args.output)
    out_path.parent.mkdir(parents=True, exist_ok=True)

    title = args.title or f"Schedule {args.start.isoformat()}..{end.isoformat()}"
    if args.format == "csv":
        rows = write_csv(
            out_path,
            start=args.start,
            end=end,
            pattern=pattern,
            offset=args.offset,
            shared_specs=shared_specs,
        )
        print(f"Wrote {rows} rows to {out_path}")
    else:
        payload = generate_json_payload(
            title=title,
            start=args.start,
            end=end,
            pattern=pattern,
            offset=args.offset,
            job_name=args.job,
            currency=args.currency,
            hourly_rate=args.hourly_rate,
            shared_specs=shared_specs,
        )
        out_path.write_text(
            json.dumps(payload, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )
        days = (end - args.start).days + 1
        print(f"Wrote smena-schedule-v1 ({days} days, {len(shared_specs)} shared) to {out_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
