import csv
import io
import json
import os
from pathlib import Path
import sqlite3
import sys
import tempfile
import unittest
from unittest.mock import patch

import ai_usage as meter
import usage_sheets as sheets

SESSION = "00000000-0000-4000-8000-111111111111"
SECRET = "private prompt sk-test-never-store"


class UsageTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name) / "log"
        self.db = Path(tmp.name) / "data" / "test.db"
        db_patch = patch.object(meter, "DB", self.db)
        db_patch.start()
        self.addCleanup(db_patch.stop)
        data_patch = patch.object(meter, "DATA", self.db.parent)
        data_patch.start()
        self.addCleanup(data_patch.stop)

    def run_cli(self, *args):
        with patch.object(sys, "argv", ["ai_usage.py", *map(str, args)]):
            meter.main()

    def write(self, *items):
        self.path.write_text("".join(json.dumps(item) + "\n" for item in items), encoding="utf8")

    def row(self):
        with meter.closing(sqlite3.connect(self.db)) as conn:
            conn.row_factory = sqlite3.Row
            rows = conn.execute("select * from runs").fetchall()
            self.assertEqual(len(rows), 1)
            return dict(rows[0])

    def test_jst_month_rollover_and_model_change(self):
        def count(when, n):
            return dict(type="event_msg", timestamp=when, payload=dict(type="token_count",
                        info=dict(total_token_usage=dict(input_tokens=n, output_tokens=2))))

        first = count("2027-01-31T14:59:59Z", 12)
        self.write(dict(type="session_meta", payload=dict(id=SESSION, cwd=str(meter.ROOT))),
                   dict(type="turn_context", payload=dict(model="gpt-a")),
                   first, first, dict(type="turn_context", payload=dict(model="gpt-b")),
                   count("2027-01-31T15:00:00Z", 12), count("2027-01-31T15:00:01Z", 19))
        for _ in range(2):
            self.run_cli("session", self.path, "--stage", "design", "--feature", "OPS-004")
        day, month, detail, monthly = sheets.aggregate(self.db)
        self.assertEqual(len(detail), 3)
        self.assertEqual(len(monthly), 3)
        self.assertEqual(detail[1][:7], ["2027-02-01", "codex", "gpt-b", "OPS-004", "設計", 7, 0])
        self.assertEqual(detail[2][5], 12)
        self.assertIn(["2027-01", "機能ID", "OPS-004", 12, 2, None, None], month)
        self.assertIn(["2027-02-01", "開発工程", "設計", 7, 0, None, None], day)

    def test_sync_retry_and_privacy(self):
        self.write(dict(type="thread.started", thread_id=SESSION, text=SECRET),
                   dict(type="turn.completed", usage=dict(input_tokens=32)))
        self.run_cli("codex", self.path, "--started", 1000, "--ended", 2500)
        data = self.db.parent
        self.db.rename(data / "usage.sqlite3")
        (data / "sheet.json").write_text(json.dumps({"id": "a" * 30}))
        with patch.object(sheets, "token", return_value="test"), patch.object(sheets, "call") as call:
            call.side_effect = TimeoutError
            with self.assertRaises(TimeoutError):
                sheets.sync(data, "sync")
            call.side_effect = None
            with patch("sys.stdout", io.StringIO()):
                sheets.sync(data, "sync")
                sheets.sync(data, "sync")
            self.assertEqual(call.call_count, 2)
            self.assertEqual(call.call_args_list[0], call.call_args_list[1])
            payload = json.dumps(call.call_args.args[2])
            for private in (SESSION, SECRET, "appendCells"):
                self.assertNotIn(private, payload)

    def test_claude_stop(self):
        def message(mid, tokens):
            return dict(sessionId=SESSION, type="assistant", timestamp="2026-01-01T00:00:01Z",
                        message=dict(id=mid, model="claude-opus-4-6", content=SECRET,
                                     usage=dict(input_tokens=tokens, output_tokens=0,
                                                cache_creation_input_tokens=2)))

        self.write(dict(sessionId=SESSION, timestamp="2026-01-01T00:00:00Z"),
                   message("a", 1), message("a", 3), message("b", 5),
                   dict(message("c", 55), isSidechain=True))
        for _ in range(2):
            hook = json.dumps(dict(session_id=SESSION, transcript_path=str(self.path)))
            with patch("sys.stdin", io.StringIO(hook)):
                self.run_cli("claude")
        row = self.row()
        self.assertEqual(row["input_tokens"], 8)
        self.assertEqual(row["cache_write_tokens"], 4)
        self.assertEqual(row["duration_ms"], 1000)
        self.assertIsNone(row["cache_read_tokens"])
        self.assertIsNone(row["result"])
        self.assertNotIn(SECRET.encode(), self.db.read_bytes())

    def test_review_and_csv(self):
        self.write(dict(type="thread.started", thread_id=SESSION),
                   dict(type="item.completed", item=dict(text=SECRET)),
                   dict(type="turn.completed", usage=dict(input_tokens=32, cached_input_tokens=20,
                                                          output_tokens=0)))
        for _ in range(2):
            self.run_cli("codex", self.path, "--feature", "OPS-004", "--exit-code", 0,
                         "--started", 1000, "--ended", 2500)
        row = self.row()
        self.assertEqual(row["stage"], "review")
        self.assertEqual(row["cache_read_tokens"], 20)
        self.assertEqual(row["result"], "success")
        self.assertEqual(row["feature_id"], "OPS-004")
        self.assertEqual(row["duration_ms"], 1500)
        self.run_cli("csv", self.path.with_suffix(".csv"))
        with self.path.with_suffix(".csv").open(encoding="utf-8-sig", newline="") as f:
            exported, = csv.DictReader(f)
        self.assertEqual(exported["cache_write_tokens"], "")
        self.assertEqual(exported["output_tokens"], "0")
        self.assertNotIn(SECRET.encode(), self.db.read_bytes())

    def test_grok_pretty(self):
        obj = dict(sessionId=SESSION, modelUsage={"grok-4.7-build": {}}, text=SECRET,
                   usage=dict(input_tokens=8, output_tokens=-1, cache_read_input_tokens=0))
        self.path.write_text(json.dumps(obj, indent=2), encoding="utf-8-sig")
        self.run_cli("grok", self.path, "--feature", SECRET)
        row = self.row()
        self.assertEqual(row["model"], "grok-4.7-build")
        self.assertEqual(row["input_tokens"], 8)
        self.assertIsNone(row["feature_id"])
        self.assertIsNone(row["output_tokens"])
        self.assertNotIn(SECRET.encode(), self.db.read_bytes())

    def test_grok_streaming_exact_usage_and_invocation_dedupe(self):
        usage = dict(input_tokens=15877, cache_read_input_tokens=1664,
                     cache_creation_input_tokens=0, output_tokens=75,
                     reasoning_tokens=74, total_tokens=17616)
        terminal = dict(type="end", sessionId=SESSION, usage=usage,
                        modelUsage={"grok-4.7-build": {"inputTokens": 15877}},
                        total_cost_usd_ticks=112322400, text=SECRET)
        self.path.write_bytes(("\ufeff" + json.dumps(dict(type="usage", usage=usage)) +
                               "\r\nnon-json warning\r\n" + json.dumps(terminal) +
                               "\r\n").encode("utf8"))
        invocation = "00000000-0000-4000-8000-222222222222"
        for _ in range(2):
            self.run_cli("grok", self.path, "--run-id", invocation,
                         "--started", 1000, "--ended", 11567, "--exit-code", 0)
        row = self.row()
        self.assertEqual(row["session_id"], invocation)
        self.assertEqual(row["input_tokens"], 15877)
        self.assertEqual(row["duration_ms"], 10567)
        with meter.closing(sqlite3.connect(self.db)) as conn:
            self.assertEqual(conn.execute("""SELECT output_format,provider_session_id,input_total,
                total_tokens,provider_total_tokens,reasoning_tokens,cost_usd_ticks,cli_duration_ms
                FROM grok_invocations""").fetchone(),
                ("streaming-json", SESSION, 17541, 17616, 17616, 74, 112322400, None))
        # A resumed provider session can still be a separate invocation.
        self.run_cli("grok", self.path, "--run-id", "00000000-0000-4000-8000-333333333333",
                     "--started", 1000, "--ended", 11567, "--exit-code", 0)
        with meter.closing(sqlite3.connect(self.db)) as conn:
            self.assertEqual(conn.execute("SELECT count(*) FROM runs").fetchone()[0], 2)
            self.assertEqual(conn.execute("SELECT count(*) FROM grok_invocations").fetchone()[0], 2)
        day, *_ = sheets.aggregate(self.db)
        self.assertIn(["1970-01-01", "AIサービス", "grok", 35082, 150, 3328, 0], day)
        self.assertNotIn(SECRET.encode(), self.db.read_bytes())

    def test_grok_truncated_stream_and_terminal_error(self):
        self.write(dict(type="usage", usage=dict(input_tokens=37)))
        self.run_cli("grok", self.path, "--exit-code", 130)
        row = self.row()
        self.assertEqual(row["result"], "interrupted")
        self.assertIsNone(row["input_tokens"])
        self.write(dict(type="usage", usage=dict(input_tokens=37)),
                   dict(type="error", usage=dict(input_tokens=7, output_tokens=0), message=SECRET))
        self.run_cli("grok", self.path, "--exit-code", 1)
        row = self.row()
        self.assertEqual(row["result"], "failure")
        self.assertEqual(row["input_tokens"], 7)
        self.assertEqual(row["output_tokens"], 0)
        with meter.closing(sqlite3.connect(self.db)) as conn:
            self.assertEqual(conn.execute("SELECT input_total,total_tokens FROM grok_invocations")
                             .fetchone(), (None, None))

    def test_grok_multiple_models_not_added_to_terminal_total(self):
        self.write(dict(type="usage", usage=dict(input_tokens=100)),
                   dict(type="end", sessionId=SESSION,
                        usage=dict(input_tokens=10, cache_read_input_tokens=20,
                                   cache_creation_input_tokens=0, output_tokens=3, total_tokens=33),
                        modelUsage={"grok-4.7-build": {"inputTokens": 8},
                                    "grok-4.6": {"inputTokens": 2}}))
        self.run_cli("grok", self.path, "--exit-code", 0)
        row = self.row()
        self.assertIsNone(row["model"])
        self.assertEqual(row["input_tokens"], 10)
        with meter.closing(sqlite3.connect(self.db)) as conn:
            self.assertEqual(conn.execute("SELECT total_tokens FROM grok_invocations").fetchone()[0], 33)

    def test_grok_messages_placeholder_and_absence(self):
        self.write(dict(type="result", session_id=SESSION, duration_ms=0,
                        usage=dict(input_tokens=0, output_tokens=0,
                                   cache_read_input_tokens=0, cache_creation_input_tokens=0),
                        total_cost_usd_ticks=0))
        self.run_cli("grok", self.path, "--exit-code", 0)
        self.assertIsNone(self.row()["input_tokens"])
        with meter.closing(sqlite3.connect(self.db)) as conn:
            self.assertEqual(conn.execute("SELECT cost_usd_ticks,input_total FROM grok_invocations")
                             .fetchone(), (None, None))

    def test_normalized_inputs_and_existing_database(self):
        # The old persisted layout is retained; new metadata table is additive.
        self.db.parent.mkdir(parents=True)
        with meter.closing(sqlite3.connect(self.db)) as conn, conn:
            conn.execute(meter.SCHEMA)
            conn.execute("""INSERT INTO runs VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)""",
                         ("2027-01-02T00:00:00+00:00", "codex", "gpt-a", SESSION,
                          None, "review", 125, 2, 98, None, None, None, 1))
        self.write(dict(sessionId=SESSION, modelUsage={"grok-4.7-build": {}},
                        usage=dict(input_tokens=27, cache_read_input_tokens=98,
                                   cache_creation_input_tokens=0, output_tokens=2)))
        self.run_cli("grok", self.path, "--started", 1798848000000, "--ended", 1798848001000)
        with meter.closing(sqlite3.connect(self.db)) as conn:
            self.assertEqual(conn.execute("SELECT input_tokens FROM runs WHERE service='codex'")
                             .fetchone()[0], 125)
            self.assertEqual(conn.execute("SELECT input_tokens FROM runs WHERE service='grok'")
                             .fetchone()[0], 27)
            self.assertEqual(conn.execute("SELECT input_total FROM grok_invocations").fetchone()[0], 125)
        self.assertEqual(sheets.normalize_counts("codex", [125, 2, 98, None]), [125, 2, 98, None])
        self.assertEqual(sheets.normalize_counts("grok", [27, 2, 98, 0]), [125, 2, 98, 0])
        self.assertEqual(sheets.normalize_counts("claude", [27, 2, 98, 0]), [125, 2, 98, 0])
        self.assertEqual(sheets.normalize_counts("grok", [27, 2, None, 0]), [None, 2, None, 0])

    def test_failed_launch(self):
        for _ in range(2):
            self.run_cli("grok", self.path, "--exit-code", -1)
        row = self.row()
        self.assertEqual(row["result"], "failure")
        self.assertEqual(row["usage_available"], 0)
        self.assertIsNone(row["input_tokens"])

    def test_rollout_snapshots(self):
        def snapshot(count):
            return dict(type="event_msg", payload=dict(type="token_count",
                        info=dict(total_token_usage=dict(input_tokens=count))))

        meta = dict(type="session_meta", payload=dict(id=SESSION, cwd=str(meter.ROOT)))
        self.write(meta, snapshot(4), snapshot(7), snapshot(7))
        self.run_cli("session", self.path, "--stage", "design")
        self.write(meta, snapshot(11))
        self.run_cli("session", self.path)
        self.assertEqual(self.row()["input_tokens"], 11)
        self.assertEqual(self.row()["stage"], "design")
        meta["payload"]["cwd"] = str(self.path.parent)
        self.write(meta, snapshot(99))
        self.run_cli("session", self.path)
        self.assertEqual(self.row()["input_tokens"], 11)

    def test_scan_sync_uses_the_same_data_directory(self):
        self.db.parent.mkdir(parents=True)
        (self.db.parent / "sheet.json").write_text("{}")
        with patch.object(meter, "scan") as scan, patch.object(meter.subprocess, "run") as run:
            self.run_cli("scan")
            scan.assert_called_once()
            run.assert_called_once_with(
                [sys.executable, "-I", str(Path(meter.__file__).with_name("usage_sheets.py")),
                 "sync", str(self.db.parent)], timeout=75, check=True)
        self.assertFalse(self.db.exists())

    def test_automatic_scan(self):
        home = self.path.parent
        folder = home / "sessions/2027/01/02"
        folder.mkdir(parents=True)
        path = folder / f"rollout-2027-01-02T00-00-00-{SESSION}.jsonl"
        meta = dict(type="session_meta", payload=dict(id=SESSION, cwd=str(meter.ROOT)))
        def count(n):
            return dict(type="event_msg", payload=dict(type="token_count",
                        info=dict(total_token_usage=dict(input_tokens=n))))

        with patch.dict(os.environ, CODEX_HOME=str(home)):
            for excluded in (dict(cwd=str(home)), dict(forked_from_id=SESSION)):
                path.write_text(json.dumps(dict(meta, payload={**meta["payload"], **excluded})))
                self.run_cli("scan")
                with meter.closing(sqlite3.connect(self.db)) as conn:
                    self.assertEqual(conn.execute("SELECT count(*) FROM snapshots").fetchone()[0], 0)

            path.write_text(json.dumps(meta) + "\n" + json.dumps(count(12)) + "\n")
            self.run_cli("scan")
            self.assertEqual(self.row()["input_tokens"], 12)
            with patch.object(meter, "record", side_effect=AssertionError):
                self.run_cli("scan")
            self.run_cli("session", path, "--feature", "OPS-004", "--stage", "implementation")
            with path.open("a") as log:
                log.write(json.dumps(count(19)) + "\n" + json.dumps(count(19)) + "\n")
            self.run_cli("scan")
            self.run_cli("scan")
            row = self.row()
            self.assertEqual(row["input_tokens"], 19)
            self.assertEqual(row["stage"], "implementation")
            self.assertEqual(row["feature_id"], "OPS-004")


if __name__ == "__main__":
    unittest.main()
