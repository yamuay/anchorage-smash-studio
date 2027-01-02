"""Local usage snapshots. Only allowlisted metadata crosses the SQLite boundary."""
import argparse
import csv
from contextlib import closing
from datetime import datetime, timezone, timedelta
import json
import os
from pathlib import Path
import re
import sqlite3
import subprocess
import sys
import uuid

ROOT = Path(__file__).resolve().parents[1]
DATA = Path(os.getenv("LOCALAPPDATA", Path.home() / ".local/share")) / "anchorage-smash-studio"
DB = DATA / "usage.sqlite3"
FEATURE = r"[A-Z]{1,12}(?:-[A-Z0-9]{1,16}){1,4}"
FIELDS = ("input_tokens", "output_tokens", "cache_read_input_tokens", "cache_creation_input_tokens")
STAGES = {"claude": "implementation", "codex": "review", "grok": "planning"}
SCHEMA = """CREATE TABLE IF NOT EXISTS runs (
    started_utc TEXT, service TEXT, model TEXT, session_id TEXT, feature_id TEXT,
    stage TEXT, input_tokens INTEGER, output_tokens INTEGER, cache_read_tokens INTEGER,
    cache_write_tokens INTEGER, duration_ms INTEGER, result TEXT, usage_available INTEGER,
    PRIMARY KEY(service, session_id))"""


def number(value):
    if type(value) is int and 0 <= value < 2**63:
        return value


def identifier(value):
    if isinstance(value, str) and re.fullmatch(
            r"[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}", value):
        return value.lower()


def model_name(value):
    if isinstance(value, str) and re.fullmatch(r"(?:claude-|grok-|gpt-|o[1-9])[\w.:-]{1,80}", value):
        return value


def events(path):
    with path.open("rb") as stream:
        for line in stream:
            try:
                obj = json.loads(line.decode("utf-8-sig"))
            except (ValueError, UnicodeError):
                continue
            if isinstance(obj, dict):
                yield obj


def timestamp(value):
    try:
        return int(datetime.fromisoformat(value.replace("Z", "+00:00")).timestamp() * 1000)
    except (ValueError, AttributeError, OverflowError, OSError):
        return None


JST = timezone(timedelta(hours=9))


def allocate(buckets, when, model, counts):
    day = datetime.fromtimestamp(when / 1000, JST).date().isoformat() if when else None
    key = day, model
    previous = buckets.get(key, [0] * 4)
    buckets[key] = [a + b if a is not None and b is not None else None
                    for a, b in zip(previous, counts)]


def claude(path, session, buckets=None):
    # Streaming content blocks may repeat the same message with updated usage.
    messages = {}
    start = end = None
    for item in events(path):
        if identifier(item.get("sessionId")) != session or item.get("isSidechain"):
            continue
        when = timestamp(item.get("timestamp"))
        if when is not None:
            start = when if start is None else min(start, when)
            end = when if end is None else max(end, when)
        msg = item.get("message") or {}
        if item.get("type") == "assistant" and msg.get("id"):
            messages[msg["id"]] = (model_name(msg.get("model")), msg.get("usage") or {}, when)
    models = {model for model, _, _ in messages.values()}
    if buckets is not None:
        for model, usage, when in messages.values():
            allocate(buckets, when, model, [number(usage.get(k)) for k in FIELDS])
    totals = {}
    for key in FIELDS:
        values = [number(u.get(key)) for _, u, _ in messages.values()]
        if values and None not in values:
            totals[key] = sum(values)
    return session, next(iter(models)) if len(models) == 1 else None, totals, start, end


def codex(path, project=False, root=ROOT, buckets=None):
    session = start = end = None
    models = set()
    model = None
    usage = {}
    for item in events(path):
        kind = item.get("type")
        payload = item.get("payload") or {}
        if project and not session and kind != "session_meta":
            return None
        if not project and kind == "thread.started":
            session = identifier(item.get("thread_id"))
        elif not project and kind == "turn.completed":
            usage = item.get("usage") or {}
        elif project and kind == "session_meta":
            if Path(payload.get("cwd", "")).resolve() != root or payload.get("forked_from_id"):
                return None
            session = identifier(payload.get("id"))
            start = timestamp(item.get("timestamp"))
        elif project and kind == "turn_context":
            model = model_name(payload.get("model"))
            models.add(model)
        elif project and kind == "event_msg" and payload.get("type") == "token_count":
            info = payload.get("info") or {}
            if info.get("total_token_usage"):
                end = timestamp(item.get("timestamp"))
                current = info["total_token_usage"]
                if buckets is not None and current != usage:
                    delta = []
                    for key in CODEX_FIELDS:
                        before = number(usage.get(key)) if usage else 0
                        after = number(current.get(key))
                        delta.append(number(after - before) if None not in (before, after) else None)
                    allocate(buckets, end, model, delta)
                usage = current
    if project and not session:
        return None
    return session, next(iter(models)) if len(models) == 1 else None, usage, start, end


def grok(path):
    with path.open(encoding="utf-8-sig") as stream:
        obj = json.load(stream)
    models = obj.get("modelUsage") or {}
    model = model_name(next(iter(models))) if len(models) == 1 else None
    return identifier(obj.get("sessionId")), model, obj.get("usage") or {}, None, None


CODEX_FIELDS = ("input_tokens", "output_tokens", "cached_input_tokens", "cache_write_input_tokens")


def record(db, service, path, parsed, feature=None, stage=None, started=None, status=None,
           ended=None, launch_model=None, buckets=None):
    session, model, usage, start, end = parsed
    # Stable local surrogate for failed launches with no provider ID.
    if not session:
        session = str(uuid.uuid5(uuid.NAMESPACE_URL, str(path.resolve())))
    if started is not None:
        start = started
        end = ended
    moment = datetime.fromtimestamp(start / 1000, timezone.utc).isoformat() if start else None
    duration = number(end - start) if end is not None and start is not None else None
    if service == "codex":
        model = model or model_name(launch_model)
        keys = CODEX_FIELDS
    else:
        keys = FIELDS
    counts = [number(usage.get(k)) for k in keys]
    if not isinstance(feature, str) or not re.fullmatch(FEATURE, feature):
        feature = None
    result = None if status is None else ("success" if status == 0 else "failure")
    row = (moment, service, model, session, feature, stage, *counts, duration, result,
           int(any(n is not None for n in counts)))
    db.parent.mkdir(parents=True, exist_ok=True)
    with closing(sqlite3.connect(db, timeout=1)) as conn, conn:
        conn.execute(SCHEMA)
        changed = conn.execute("""INSERT INTO runs VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)
            ON CONFLICT(service, session_id) DO UPDATE SET
              feature_id=coalesce(excluded.feature_id,runs.feature_id),
              stage=coalesce(excluded.stage,runs.stage),
              model=excluded.model, input_tokens=excluded.input_tokens,
              output_tokens=excluded.output_tokens, cache_read_tokens=excluded.cache_read_tokens,
              cache_write_tokens=excluded.cache_write_tokens, duration_ms=excluded.duration_ms,
              result=excluded.result, usage_available=excluded.usage_available
            WHERE excluded.usage_available >= runs.usage_available AND
              (runs.duration_ms IS NULL OR excluded.duration_ms >= runs.duration_ms)""", row)
        conn.execute("""CREATE TABLE IF NOT EXISTS daily_usage (
            service TEXT, session_id TEXT, day TEXT, model TEXT,
            input_tokens INTEGER, output_tokens INTEGER, cache_read INTEGER, cache_write INTEGER)""")
        if changed.rowcount and buckets:
            conn.execute("DELETE FROM daily_usage WHERE service=? AND session_id=?", (service, session))
            conn.executemany("INSERT INTO daily_usage VALUES (?,?,?,?,?,?,?,?)",
                             [(service, session, day, name, *values)
                              for (day, name), values in buckets.items()])


def export(db, target):
    with closing(sqlite3.connect(db)) as conn, target.open("x", encoding="utf-8-sig", newline="") as out:
        conn.execute(SCHEMA)
        rows = conn.execute("SELECT * FROM runs ORDER BY started_utc, service, session_id")
        writer = csv.writer(out)
        writer.writerow([column[0] for column in rows.description])
        writer.writerows(rows)


def scan(sessions, root, db):
    """Keep only size and write time for rollouts already processed."""
    if not sessions.is_dir() or not root.is_dir():
        raise FileNotFoundError
    db.parent.mkdir(parents=True, exist_ok=True)
    with closing(sqlite3.connect(db, timeout=1)) as conn, conn:
        conn.execute("""CREATE TABLE IF NOT EXISTS snapshots (
            session_id TEXT PRIMARY KEY, size INTEGER, modified_ns INTEGER)""")
        if conn.execute("PRAGMA user_version").fetchone()[0] == 0:
            conn.execute("DELETE FROM snapshots")
            conn.execute("PRAGMA user_version=1")
            conn.commit()
        known = dict((sid, (size, modified)) for sid, size, modified in
                     conn.execute("SELECT * FROM snapshots"))
        for path in sessions.rglob("rollout-*.jsonl"):
            thread = identifier(path.stem[-36:])
            if not thread:
                continue
            try:
                stat = path.stat()
                signature = (stat.st_size, stat.st_mtime_ns)
                if known.get(thread) == signature:
                    continue
                buckets = {}
                parsed = codex(path, project=True, root=root, buckets=buckets)
                if not parsed or parsed[0] != thread:
                    continue
                record(db, "codex", path, parsed, buckets=buckets)
                with conn:
                    conn.execute("INSERT OR REPLACE INTO snapshots VALUES (?,?,?)",
                                 (thread, *signature))
            except (OSError, ValueError, AttributeError, TypeError):
                continue


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("service", choices=[*STAGES, "session", "scan", "csv"])
    parser.add_argument("path", type=Path, nargs="?")
    parser.add_argument("--feature", default=os.getenv("AI_FEATURE_ID"))
    parser.add_argument("--stage", choices=[*STAGES.values(), "design"])
    parser.add_argument("--started", type=int)
    parser.add_argument("--ended", type=int)
    parser.add_argument("--model")
    parser.add_argument("--exit-code", type=int)
    args = parser.parse_args()
    path = args.path
    service = args.service
    stage = args.stage or STAGES.get(service)
    buckets = {}
    if service == "scan":
        home = Path(os.getenv("CODEX_HOME") or Path.home() / ".codex")
        try:
            scan(home / "sessions", (path or ROOT).resolve(), DB)
        finally:
            if (DATA / "sheet.json").is_file():
                subprocess.run([sys.executable, "-I", str(Path(__file__).with_name("usage_sheets.py")),
                                "sync", str(DATA)], timeout=75, check=True)
        return
    if service == "csv":
        DB.parent.mkdir(parents=True, exist_ok=True)
        export(DB, path)
        return
    if service == "claude":
        hook = json.load(sys.stdin)
        session = identifier(hook.get("session_id"))
        if not session:
            return
        path = Path(hook["transcript_path"])
        parsed = claude(path, session, buckets)
        stage = args.stage or os.getenv("AI_STAGE", "implementation")
        if stage not in (*STAGES.values(), "design"):
            stage = None
    elif service == "session":
        thread = identifier(os.getenv("CODEX_THREAD_ID")) if not path else None
        if not path:
            if not thread:
                parser.error("Specify a rollout file or run within a Codex session")
            path = next((Path.home() / ".codex/sessions").rglob(f"*-{thread}.jsonl"))
        parsed = codex(path, project=True, buckets=buckets)
        if not parsed:
            return
        service = "codex"
    else:
        try:
            parsed = codex(path) if service == "codex" else grok(path)
        except (OSError, ValueError, TypeError, AttributeError):
            parsed = (None, None, {}, None, None)
    record(DB, service, path, parsed, args.feature, stage, args.started, args.exit_code,
           args.ended, args.model, buckets)


if __name__ == "__main__":
    try:
        main()
    except Exception:
        if sys.argv[1:2] != ["claude"]:
            sys.exit("Usage measurement failed")
