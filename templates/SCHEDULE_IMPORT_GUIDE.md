# Smena Schedule Import Guide / Руководство по импорту графиков

Smena supports importing multi-year shift schedules (1–10 years) in one file using four formats:

1. **Smena Schedule JSON (`smena-schedule-v1`)** — recommended! Supports repeating `rules`, per-day `days` overrides (including `null` to clear a shift), custom shift `templates`, `job` settings, and `sharedSchedules` for family/colleagues.
2. **CSV (`.csv`)** — UTF-8 (with or without BOM), auto-detects `,` or `;`. Optional `owner` column imports colleague schedules directly.
3. **Calendar (`.ics`)** — imports `VEVENT` items including `RRULE` recurrences.
4. **Full Backup (`.smena` / JSON)** — restores complete app state.

---

## Быстрый старт (RU)

1. Откройте **Smena → Ещё / Поделиться → Импорт графика**.
2. Выберите файл `.json`, `.csv`, `.ics` или `.smena` (либо вставьте текст/JSON).
3. Проверьте предпросмотр: количество смен, новых шаблонов, графики коллег и диапазон дат.
4. Выберите режим конфликтов:
   - **Заменить диапазон** (рекомендуется) — заменяет только даты внутри импортируемого файла.
   - **Объединить** — добавляет смены поверх существующих, очищая только даты с `null`.
   - **Заменить всё** — полностью очищает старые смены перед импортом.
5. Нажмите **Импортировать**. Всегда можно откатить операцию одной кнопкой **Отменить (Undo)**.

### Промпт для ChatGPT / Claude / Gemini (RU)

Скопируйте и вставьте в любой ИИ, заменив последний абзац на свой график:

```text
Сгенерируй график смен строго в формате JSON (`smena-schedule-v1`) для приложения Smena.
Верни только валидный JSON без лишнего текста и пояснений.

Схема:
{
  "format": "smena-schedule-v1",
  "title": "График 2/2 на 2027 год",
  "job": { "name": "Основная работа", "currency": "RUB", "hourlyRate": 500 },
  "templates": [
    {
      "name": "День",
      "short": "Д",
      "color": "#FF5C72",
      "start": "08:00",
      "end": "20:00",
      "breakMinutes": 60,
      "icon": "sun"
    },
    {
      "name": "Ночь",
      "short": "Н",
      "color": "#6C8CFF",
      "start": "20:00",
      "end": "08:00",
      "breakMinutes": 60,
      "icon": "moon"
    },
    {
      "name": "Отпуск",
      "short": "Отп",
      "color": "#F4AF37",
      "allDay": true,
      "icon": "palm"
    }
  ],
  "rules": [
    {
      "start": "2027-01-01",
      "end": "2027-12-31",
      "pattern": ["День", "День", null, null],
      "offset": 0
    }
  ],
  "days": {
    "2027-01-01": null,
    "2027-05-09": { "shift": "День", "extraPay": 2000, "notes": "Праздничная смена" }
  },
  "sharedSchedules": [
    {
      "ownerName": "Отец",
      "color": "#00BCD4",
      "rules": [
        { "start": "2027-01-01", "end": "2027-12-31", "pattern": ["Д", null, "Н", null] }
      ],
      "days": {}
    }
  ]
}

Правила:
- `pattern`: массив названий смен или `null` для выходного дня. Цикл повторяется на весь диапазон `start..end` (до 10 лет).
- `days`: точечные исключения поверх `rules`. `null` удаляет смену на эту дату; строка ставит смену; объект задаёт custom-время/перерыв/overtimeMinutes/extraPay/notes/location/color; массив ставит несколько смен.
- `sharedSchedules`: графики родных или коллег (необязательно).
- Даты строго `YYYY-MM-DD`, время строго `HH:MM`, цвета `#RRGGBB`.

Мой график: [опиши свой график, даты, время, исключения и при необходимости графики коллег]
```

---

## Quick Start (EN)

1. Open **Smena → More / Share → Import Schedule**.
2. Pick a `.json`, `.csv`, `.ics`, or `.smena` file (or paste text).
3. Review the preview (shift count, new templates, shared schedules, date range).
4. Choose conflict mode:
   - **Replace range** (recommended) — replaces only shifts inside the imported date range.
   - **Merge** — keeps existing shifts except explicit `null` overrides and avoids exact duplicates.
   - **Replace all** — clears all existing shifts before import.
5. Confirm. The whole import is wrapped in a single **Undo** step.

### CSV Format

```csv
date,shift,start,end,notes,color,owner
2027-01-01,День,06:30,18:30,Новогодняя смена,#FF5C72,
2027-01-02,Ночь,18:30,06:30,,#6C8CFF,
2027-01-03,,,,Выходной,,
2027-01-01,Д,08:00,20:00,,#00BCD4,Отец
```

Empty shift cells (or `-`, `off`, `rest`, `выходной`, `вых`) clear/skip that date. Setting `owner` imports that row into **Shared Schedules** instead of your own shifts.

---

## CLI Generator (`templates/generate_schedule.py`)

Generate 1, 2, 3, or 5-year schedules with zero dependencies (Python 3 stdlib):

```bash
# 3-year 2x2 day/night rotation as smena-schedule-v1 JSON
python3 templates/generate_schedule.py \
  --start 2027-01-01 \
  --years 3 \
  --pattern "День,Ночь,-,-" \
  --title "График 2027–2029" \
  --shared "Отец:#00BCD4:Д,-,Н,-" \
  --output my_3years.json

# 1-year schedule exported as CSV
python3 templates/generate_schedule.py \
  --start 2027-01-01 \
  --years 1 \
  --pattern "День,День,-,-" \
  --format csv \
  --output my_2027.csv
```

## Included Examples

- [`example_1year_2x2.json`](example_1year_2x2.json) — full 2027 2×2 schedule with holiday overrides.
- [`example_3years_pattern.json`](example_3years_pattern.json) — 3-year (2027–2029) schedule with `День` / `Ночь` / `Отпуск`, overrides, and shared schedule `Отец` (`#00BCD4`).
- [`example_schedule.csv`](example_schedule.csv) — UTF-8 CSV sample with user shifts + `Отец` shared schedule rows.
