"""Publish only aggregate usage to a dedicated, app-created Google spreadsheet."""
from contextlib import closing
import hashlib
import json
from pathlib import Path
import re
import sqlite3
import sys
from urllib.parse import quote, urlencode
from urllib.request import Request, urlopen

API = "https://sheets.googleapis.com/v4/spreadsheets"
TITLE = "Anchorage Smash Studio | AI トークン使用量"
TABS = ["日次集計", "月次集計", "日次明細", "月次明細"]
METRICS = ["入力合計（キャッシュ含む）", "出力", "キャッシュ読込", "キャッシュ書込"]
STAGES = {"implementation": "実装", "review": "レビュー", "design": "設計", "planning": "企画"}


def aggregate(db):
    groups = [{} for _ in TABS]
    with closing(sqlite3.connect(db, timeout=2)) as conn:
        query = """SELECT coalesce(d.day,date(r.started_utc,'+9 hours')),r.service,
            CASE WHEN d.session_id IS NULL THEN r.model ELSE d.model END,r.feature_id,r.stage,
            r.input_tokens,r.output_tokens,r.cache_read_tokens,r.cache_write_tokens,
            d.input_tokens,d.output_tokens,d.cache_read,d.cache_write,d.session_id IS NOT NULL
            FROM runs r LEFT JOIN daily_usage d USING(service,session_id)"""
        for day, service, model, feature, stage, *values in conn.execute(query):
            if service not in ("claude", "codex", "grok"):
                continue
            if not model or not re.fullmatch(r"(?:claude-|gpt-|grok-|o[1-9])[\w.:-]{1,80}", model):
                model = "不明"
            if not feature or not re.fullmatch(r"[A-Z]{1,12}(?:-[A-Z0-9]{1,16}){1,4}", feature):
                feature = "未設定"
            dims = (service, model, feature, STAGES.get(stage, "未設定"))
            counts = normalize_counts(service, values[4:8] if values[-1] else values[:4])
            for i, period in enumerate((day, day[:7] if day else None)):
                period = period or "日時不明"
                for key, group in [((period, "全体", "合計"), groups[i]),
                                   ((period, *dims), groups[i + 2])]:
                    add(group, key, counts)
                for label, value in zip(("AIサービス", "モデル", "機能ID", "開発工程"), dims):
                    add(groups[i], (period, label, value), counts)
    tables = []
    for i, group in enumerate(groups):
        head = ["日付 (JST)" if i % 2 == 0 else "年月 (JST)"]
        head += ["集計軸", "項目"] if i < 2 else ["AIサービス", "モデル", "機能ID", "開発工程"]
        rows = [head + METRICS]
        for key in sorted(group, reverse=True):
            rows.append([*key, *group[key]])
        tables.append(rows)
    return tables


def normalize_counts(service, counts):
    """Keep raw provider counts in SQLite; expose comparable total input."""
    uncached, output, read, write = counts
    # Codex input already includes cached input. Claude and Grok report
    # cache reads/writes separately. Missing components are not zero.
    input_total = uncached if service == "codex" else (
        sum((uncached, read, write)) if None not in (uncached, read, write) else None)
    return [input_total, output, read, write]


def add(group, key, counts):
    totals = group.setdefault(key, [None] * 4)
    for i, value in enumerate(counts):
        if value is not None:
            totals[i] = (totals[i] or 0) + value


def token():
    # Reuse the local clasp authorized user. Never persist or log OAuth responses.
    auth = json.loads((Path.home() / ".clasprc.json").read_text(encoding="utf8"))["tokens"]["default"]
    form = {key: auth[key] for key in ("client_id", "client_secret", "refresh_token")}
    form["grant_type"] = "refresh_token"
    with urlopen("https://oauth2.googleapis.com/token", urlencode(form).encode(), timeout=10) as resp:
        return json.load(resp)["access_token"]


def call(bearer, suffix, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = Request(API + suffix, data, {"Authorization": "Bearer " + bearer,
                                      "Content-Type": "application/json"})
    with urlopen(req, timeout=25) as resp:
        return json.load(resp)


def create(bearer):
    sheets = []
    for i, name in enumerate(TABS):
        sheets.append({"properties": {"sheetId": i + 1, "title": name,
                       "gridProperties": {"frozenRowCount": 1, "columnCount": 9}}})
    return call(bearer, "", {"properties": {"title": TITLE, "timeZone": "Asia/Tokyo"},
                             "sheets": sheets})["spreadsheetId"]


def cell(value):
    if value is None:
        return {}
    return {"userEnteredValue": {"numberValue" if isinstance(value, int) else "stringValue": value}}


def requests(tables):
    changes = []
    for sid, table in enumerate(tables, 1):
        width = len(table[0])
        grid = {"sheetId": sid}
        changes.append({"updateSheetProperties": {"properties": {
            "sheetId": sid, "gridProperties": {"rowCount": max(50, len(table) + 10)}},
            "fields": "gridProperties.rowCount"}})
        # A bounded sheet-wide replacement clears stale rows in the same atomic batch.
        changes.append({"updateCells": {"range": grid, "fields": "userEnteredValue",
                        "rows": [{"values": [cell(v) for v in row]} for row in table]}})
        header = {"backgroundColor": {"red": 0.05, "green": 0.23, "blue": 0.32},
                  "textFormat": {"bold": True, "foregroundColor": {"red": 1, "green": 1, "blue": 1}}}
        changes.append({"repeatCell": {"range": dict(grid, endRowIndex=1),
                        "cell": {"userEnteredFormat": header}, "fields": "userEnteredFormat"}})
        changes.append({"repeatCell": {"range": dict(grid, startRowIndex=1, startColumnIndex=width-4),
                        "cell": {"userEnteredFormat": {"numberFormat": {"type": "NUMBER", "pattern": "#,##0"}}},
                        "fields": "userEnteredFormat.numberFormat"}})
        changes.append({"updateDimensionProperties": {"range": dict(grid, dimension="COLUMNS",
                        startIndex=0, endIndex=width), "properties": {"pixelSize": 160}, "fields": "pixelSize"}})
        changes.append({"updateDimensionProperties": {"range": dict(grid, dimension="COLUMNS",
                        startIndex=2, endIndex=3), "properties": {"pixelSize": 260}, "fields": "pixelSize"}})
        changes.append({"setBasicFilter": {"filter": {"range": dict(grid, endColumnIndex=width)}}})
    return changes


def sync(data, mode):
    config = data / "sheet.json"
    db = data / "usage.sqlite3"
    if not db.is_file():
        raise FileNotFoundError
    if mode == "create":
        # Reserve the target before creating a remote document. Authentication
        # failures must not leave an empty configuration behind.
        with config.open("x", encoding="utf8") as out:
            try:
                json.dump({"id": create(token())}, out)
            except Exception:
                out.close()
                config.unlink()
                raise
    sheet = json.loads(config.read_text(encoding="utf8"))["id"]
    if not re.fullmatch(r"[A-Za-z0-9_-]{20,120}", sheet):
        raise ValueError
    tables = aggregate(db)
    digest = hashlib.sha256(json.dumps([sheet, tables]).encode()).hexdigest()
    state = data / "sheet.last"
    if mode == "sync" and state.exists() and state.read_text() == digest:
        return
    bearer = token()
    if mode == "verify":
        for i, table in enumerate(tables):
            region = quote(f"'{TABS[i]}'!A1:I{len(table) + 1}")
            result = call(bearer, "/" + sheet + "/values/" + region +
                          "?valueRenderOption=UNFORMATTED_VALUE")
            rows = result.get("values", [])
            expected = [["" if v is None else v for v in r] for r in table]
            if [r + [""] * (len(table[0]) - len(r)) for r in rows] != expected:
                raise ValueError
        print("Verified", [len(t)-1 for t in tables])
        return
    call(bearer, "/" + sheet + ":batchUpdate", {"requests": requests(tables)})
    state.write_text(digest)
    print("https://docs.google.com/spreadsheets/d/" + sheet + "/edit")


if __name__ == "__main__":
    try:
        if len(sys.argv) not in (2, 3) or sys.argv[1] not in ("create", "sync", "force", "verify"):
            raise ValueError
        data = Path(sys.argv[2]).resolve() if len(sys.argv) == 3 else Path(__file__).resolve().parent
        sync(data, sys.argv[1])
    except Exception as error:
        sys.exit("Sheets sync failed: " + type(error).__name__ + str(getattr(error, "code", "")))
