# Smena Sync Server / Сервер синхронизации Smena

Zero-dependency self-hosted sync backend for **Smena v1.1.0**, written in pure Python 3 stdlib + SQLite (WAL mode).
Легковесный self-hosted сервер синхронизации для **Smena v1.1.0** на чистом Python 3 stdlib и SQLite (режим WAL), без внешних зависимостей.

---

## English

### Requirements
- Linux server with Python 3.11+ (tested on Python 3.13)
- `systemd` (recommended)

### Environment Variables (`.env`)
| Variable | Default | Description |
| --- | --- | --- |
| `SMENA_HOST` | `0.0.0.0` | Bind address |
| `SMENA_PORT` | `8420` | Listening TCP port |
| `SMENA_DB_PATH` | `/opt/smena-sync/data/smena.db` | Path to SQLite database file |
| `SMENA_SERVER_KEY` | *(empty)* | Optional Bearer API key. When set, every endpoint except `/api/v1/health` requires `Authorization: Bearer <key>` |
| `SMENA_MAX_BODY_BYTES` | `10485760` | Max request body size (both compressed and decompressed), default 10 MB |
| `SMENA_ENV_FILE` | *(empty)* | Optional path to a `.env` file loaded when running outside systemd |

### Installation (systemd)
```bash
sudo mkdir -p /opt/smena-sync/data
sudo chmod 700 /opt/smena-sync/data

sudo cp smena_server.py /opt/smena-sync/smena_server.py
sudo chmod 755 /opt/smena-sync/smena_server.py

# Create /opt/smena-sync/.env with a fresh random API key
KEY=$(python3 -c 'import secrets; print(secrets.token_urlsafe(24))')
sudo tee /opt/smena-sync/.env >/dev/null <<EOF
SMENA_HOST=0.0.0.0
SMENA_PORT=8420
SMENA_DB_PATH=/opt/smena-sync/data/smena.db
SMENA_SERVER_KEY=${KEY}
EOF
sudo chmod 600 /opt/smena-sync/.env

sudo cp smena-sync.service /etc/systemd/system/smena-sync.service
sudo systemctl daemon-reload
sudo systemctl enable --now smena-sync
sudo systemctl status smena-sync --no-pager
```

### Firewall
- **ufw**:
  ```bash
  sudo ufw allow 8420/tcp
  ```
- **iptables** (persist with `netfilter-persistent`):
  ```bash
  sudo iptables -A INPUT -p tcp --dport 8420 -j ACCEPT
  sudo netfilter-persistent save
  ```

### Reverse Proxy / HTTPS Recommendation
In production, place the server behind **Caddy** or **Nginx** with TLS (Let's Encrypt) and set `SMENA_HOST=127.0.0.1` so traffic between the app and your server is encrypted.

Example Caddy snippet:
```caddyfile
sync.example.com {
    reverse_proxy 127.0.0.1:8420
}
```

### API Endpoints
- `GET /api/v1/health` — Public health check (`ok`, `app`, `version`, `authRequired`, `time`)
- `GET /api/v1/sync/<workspace>[?sinceVersion=N]` — Pull workspace JSON (`X-Workspace-Secret`; returns `304` if unchanged)
- `PUT /api/v1/sync/<workspace>` — Push workspace JSON (`X-Workspace-Secret`; optimistic locking with `baseVersion`, `409` on conflict)
- `DELETE /api/v1/sync/<workspace>` — Delete workspace (`X-Workspace-Secret`)
- `GET /api/v1/widget/<workspace>` — Compact widget snapshot (`-30d` to `+120d`, `X-Workspace-Secret`)
- `PUT /api/v1/shared/<code_id>` — Publish shared schedule (`X-Share-Secret` required)
- `GET /api/v1/shared/<code_id>` — Fetch shared schedule by `code_id`

IDs (`<workspace>`, `<code_id>`) must match `^[A-Za-z0-9][A-Za-z0-9_.-]{1,63}$`.

---

## Русский

### Требования
- Linux-сервер с Python 3.11+ (проверено на Python 3.13)
- `systemd` (рекомендуется)

### Переменные окружения (`.env`)
| Переменная | По умолчанию | Описание |
| --- | --- | --- |
| `SMENA_HOST` | `0.0.0.0` | Адрес прослушивания |
| `SMENA_PORT` | `8420` | TCP-порт |
| `SMENA_DB_PATH` | `/opt/smena-sync/data/smena.db` | Путь к файлу базы SQLite |
| `SMENA_SERVER_KEY` | *(пусто)* | Опциональный Bearer-ключ. Если задан, все эндпоинты кроме `/api/v1/health` требуют заголовок `Authorization: Bearer <ключ>` |
| `SMENA_MAX_BODY_BYTES` | `10485760` | Макс. размер тела запроса (в сжатом и распакованном виде), по умолчанию 10 МБ |
| `SMENA_ENV_FILE` | *(пусто)* | Опциональный путь к `.env` при запуске без systemd |

### Установка (systemd)
```bash
sudo mkdir -p /opt/smena-sync/data
sudo chmod 700 /opt/smena-sync/data

sudo cp smena_server.py /opt/smena-sync/smena_server.py
sudo chmod 755 /opt/smena-sync/smena_server.py

# Создать /opt/smena-sync/.env со случайным ключом API
KEY=$(python3 -c 'import secrets; print(secrets.token_urlsafe(24))')
sudo tee /opt/smena-sync/.env >/dev/null <<EOF
SMENA_HOST=0.0.0.0
SMENA_PORT=8420
SMENA_DB_PATH=/opt/smena-sync/data/smena.db
SMENA_SERVER_KEY=${KEY}
EOF
sudo chmod 600 /opt/smena-sync/.env

sudo cp smena-sync.service /etc/systemd/system/smena-sync.service
sudo systemctl daemon-reload
sudo systemctl enable --now smena-sync
sudo systemctl status smena-sync --no-pager
```

### Открытие порта в файрволе
- **ufw**:
  ```bash
  sudo ufw allow 8420/tcp
  ```
- **iptables** (с сохранением через `netfilter-persistent`):
  ```bash
  sudo iptables -A INPUT -p tcp --dport 8420 -j ACCEPT
  sudo netfilter-persistent save
  ```

### Рекомендация по HTTPS (reverse proxy)
Для постоянного использования рекомендуется поставить перед сервером **Caddy** или **Nginx** с сертификатом Let's Encrypt и указать `SMENA_HOST=127.0.0.1`, чтобы трафик и ключи всегда передавались по HTTPS.

Пример для Caddy:
```caddyfile
sync.example.com {
    reverse_proxy 127.0.0.1:8420
}
```

### Эндпоинты API
- `GET /api/v1/health` — проверка состояния сервиса (`ok`, `app`, `version`, `authRequired`, `time`)
- `GET /api/v1/sync/<workspace>[?sinceVersion=N]` — загрузка данных (`X-Workspace-Secret`; возвращает `304`, если версия не изменилась)
- `PUT /api/v1/sync/<workspace>` — сохранение данных (`X-Workspace-Secret`; оптимистичная блокировка через `baseVersion`, `409` при конфликте)
- `DELETE /api/v1/sync/<workspace>` — удаление рабочего пространства (`X-Workspace-Secret`)
- `GET /api/v1/widget/<workspace>` — компактный снимок для виджетов (`-30..+120` дней, `X-Workspace-Secret`)
- `PUT /api/v1/shared/<code_id>` — публикация общего графика (`X-Share-Secret` обязателен)
- `GET /api/v1/shared/<code_id>` — получение общего графика по `code_id`

Идентификаторы (`<workspace>`, `<code_id>`) должны соответствовать `^[A-Za-z0-9][A-Za-z0-9_.-]{1,63}$`.
