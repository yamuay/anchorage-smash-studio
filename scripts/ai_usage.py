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
    """Only take the terminal invocation record; never sum streaming events."""
    fmt = "json"
    try:
        with path.open(encoding="utf-8-sig") as stream:
            obj = json.load(stream)
        if not isinstance(obj, dict):
            obj = {}
        event_type = obj.get("type")
        if event_type is not None and event_type != "error":
            fmt = "streaming-messages-json" if event_type == "result" else "streaming-json"
            if event_type not in ("end", "result"):
                obj = {}
    except (OSError, ValueError, UnicodeError):
        fmt = "streaming-json"
        obj = {}
        try:
            for item in events(path):
                # An error may itself carry frozen spend. Ignore all interim usage.
                if item.get("type") in ("end", "error", "result"):
                    obj = item
                    if item["type"] == "result":
                        fmt = "streaming-messages-json"
        except OSError:
            pass
    models = obj.get("modelUsage")
    model = model_name(next(iter(models))) if isinstance(models, dict) and len(models) == 1 else None
    usage = obj.get("usage")
    usage = usage if isinstance(usage, dict) else {}
    ticks = number(obj.get("total_cost_usd_ticks"))
    if fmt == "streaming-messages-json":
        # Some CLI versions emit placeholders. Until this output format is
        # verified locally, treat an all-zero report as unknown.
        observed = [number(usage.get(k)) for k in (*FIELDS, "reasoning_tokens", "total_tokens")]
        if any(v is not None for v in observed) and not any(observed):
            usage = {}
        if ticks == 0:
            ticks = None
    counts = [number(usage.get(k)) for k in FIELDS]
    uncached, output, read, write = counts
    total_in = number(sum((uncached, read, write))) if None not in (uncached, read, write) else None
    computed_total = number(total_in + output) if None not in (total_in, output) else None
    provider_total = number(usage.get("total_tokens"))
    reasoning = number(usage.get("reasoning_tokens"))
    # Reasoning is a subset of output, not an additional token category.
    if reasoning is not None and output is not None and reasoning > output:
        reasoning = None
    incomplete = obj.get("usage_is_incomplete")
    if type(incomplete) is not bool:
        incomplete = None
    terminal = bool(obj)
    if not terminal or (provider_total is not None and computed_total is not None
                        and provider_total != computed_total):
        incomplete = True
    meta = (fmt, identifier(obj.get("sessionId") or obj.get("session_id")),
            total_in, computed_total, provider_total, reasoning, ticks,
            (number(obj.get("duration_ms")) or None) if fmt == "streaming-messages-json" else None,
            incomplete, terminal, obj.get("type") == "error" or obj.get("is_error") is True)
    return (meta[1], model, usage, None, None), meta


CODEX_FIELDS = ("input_tokens", "output_tokens", "cached_input_tokens", "cache_write_input_tokens")


def record(db, service, path, parsed, feature=None, stage=None, started=None, status=None,
           ended=None, launch_model=None, buckets=None, run_id=None, grok_meta=None):
    session, model, usage, start, end = parsed
    # New Grok launches have a distinct invocation ID; keep legacy JSON
    # session keys intact for old imports. Streaming files use a stable path
    # surrogate when no explicit run ID is supplied.
    if service == "grok":
        session = run_id or (session if grok_meta is None or grok_meta[0] == "json" else None)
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
    if grok_meta is not None:
        if status in (130, 143):
            result = "interrupted"
        elif not grok_meta[-2]:
            result = "interrupted" if status in (None, 0, 130, 143) else "failure"
        elif grok_meta[-1]:
            result = "failure"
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
        if grok_meta is not None:
            # Additive side table: existing runs, daily buckets and snapshots
            # are left untouched, including on databases created by older code.
            conn.execute("""CREATE TABLE IF NOT EXISTS grok_invocations (
                run_id TEXT PRIMARY KEY, output_format TEXT, provider_session_id TEXT,
                input_total INTEGER, total_tokens INTEGER, provider_total_tokens INTEGER,
                reasoning_tokens INTEGER, cost_usd_ticks INTEGER, cli_duration_ms INTEGER,
                usage_incomplete INTEGER)""")
            if changed.rowcount:
                conn.execute("""INSERT OR REPLACE INTO grok_invocations
                    VALUES (?,?,?,?,?,?,?,?,?,?)""", (session, *grok_meta[:-2]))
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
    parser.add_argument("--run-id", help="Unique Grok invocation UUID")
    args = parser.parse_args()
    if args.run_id is not None and (args.service != "grok" or not identifier(args.run_id)):
        parser.error("--run-id must be a UUID and is only supported for Grok")
    args.run_id = identifier(args.run_id)
    path = args.path
    service = args.service
    stage = args.stage or STAGES.get(service)
    buckets = {}
    grok_meta = None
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
            if service == "codex":
                parsed = codex(path)
            else:
                parsed, grok_meta = grok(path)
        except (OSError, ValueError, TypeError, AttributeError):
            parsed = (None, None, {}, None, None)
    record(DB, service, path, parsed, args.feature, stage, args.started, args.exit_code,
           args.ended, args.model, buckets, args.run_id, grok_meta)


if __name__ == "__main__":
    try:
        main()
    except Exception:
        if sys.argv[1:2] != ["claude"]:
            sys.exit("Usage measurement failed")
