#!/usr/bin/env python3
"""Check the pipeline fields in feature_list.json (docs/harness/STUDIO_ORG.md, chapter 2).

    python scripts/check-pipeline.py [--list] [path/to/feature_list.json]

Optional fields per item (items without `stage` are older work and are not checked):

    stage       1..6  (1 企画, 2 試作, 3 本制作, 4 QA, 5 公開, 6 ふり返り)
    kpi         text: the target number and where it is read
    kill        text: the condition for removing or reworking the feature
    review_due  "YYYY-MM-DD": the look-back date (7 days after publish)
    wip_exempt  true when the owner allowed this work to run outside the limits

Errors (exit 1): a field of the wrong type or range; `review_due` that is not a date;
an item at stage 5 or 6 that has `kpi` but no `review_due`.
Limits (exit 1): more than LIMITS[3] items at stage 3, or more than LIMITS[2] at stage 2,
not counting `wip_exempt` items.
"""
from __future__ import annotations

import datetime
import json
import sys

LIMITS = {2: 3, 3: 2}
NAMES = {1: "企画", 2: "試作", 3: "本制作", 4: "QA", 5: "公開", 6: "ふり返り"}


def check(data):
    errors, by_stage = [], {}
    for item in data.get("items", []):
        if not isinstance(item, dict) or "stage" not in item:
            continue
        fid = item.get("id", "?")
        stage = item["stage"]
        if isinstance(stage, bool) or not isinstance(stage, int) or stage not in NAMES:
            errors.append("%s: stage must be an integer 1..6, got %r" % (fid, stage))
            continue
        for key in ("kpi", "kill"):
            if key in item and not isinstance(item[key], str):
                errors.append("%s: %s must be text" % (fid, key))
        if "wip_exempt" in item and not isinstance(item["wip_exempt"], bool):
            errors.append("%s: wip_exempt must be true or false" % fid)
        due = item.get("review_due")
        if due not in (None, ""):
            try:
                if not isinstance(due, str):
                    raise ValueError
                datetime.date.fromisoformat(due)
            except ValueError:
                errors.append("%s: review_due must be YYYY-MM-DD, got %r" % (fid, due))
        if stage >= 5 and item.get("kpi") and not due:
            errors.append("%s: stage %d with a kpi needs review_due (the look-back date)" % (fid, stage))
        by_stage.setdefault(stage, []).append((fid, bool(item.get("wip_exempt"))))
    for stage, limit in LIMITS.items():
        counted = [fid for fid, exempt in by_stage.get(stage, []) if not exempt]
        if len(counted) > limit:
            errors.append("stage %d (%s): %d items, limit %d: %s"
                          % (stage, NAMES[stage], len(counted), limit, ", ".join(counted)))
    return errors, by_stage


def self_test():
    ok = {"items": [{"id": "A", "stage": 3}, {"id": "B", "stage": 3}, {"id": "C", "stage": 3, "wip_exempt": True},
                    {"id": "D"}, {"id": "E", "stage": 6, "kpi": "x", "review_due": "2026-12-28"}]}
    assert check(ok)[0] == [], check(ok)[0]
    bad = [
        {"items": [{"id": "A", "stage": 7}]},
        {"items": [{"id": "A", "stage": True}]},
        {"items": [{"id": "A", "stage": 3}, {"id": "B", "stage": 3}, {"id": "C", "stage": 3}]},
        {"items": [{"id": "A", "stage": 5, "kpi": "x"}]},
        {"items": [{"id": "A", "stage": 1, "review_due": "12/28"}]},
        {"items": [{"id": "A", "stage": 1, "kpi": 3}]},
    ]
    for data in bad:
        assert check(data)[0], data


def main(argv):
    self_test()
    args = [a for a in argv if not a.startswith("--")]
    path = args[0] if args else "feature_list.json"
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    errors, by_stage = check(data)
    if "--list" in argv:
        for stage in sorted(by_stage):
            print("%d %s: %s" % (stage, NAMES[stage], ", ".join(fid for fid, _ in by_stage[stage])))
    for e in errors:
        print("NG  " + e)
    if errors:
        return 1
    print("pipeline OK (%d items with a stage)" % sum(len(v) for v in by_stage.values()))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
