---
description: Stage 6 gate (docs/harness/STUDIO_ORG.md) - one-page look-back 7 days after publish, comparing the brief's target numbers with real numbers, with a keep / fix / remove recommendation. Never invents numbers.
argument-hint: <feature-id> [published version] (then paste or point to the numbers)
---

Write the stage 6 (ふり返り) page for **$ARGUMENTS**.

1. **Is it time?** Read the ID's `review_due` in `feature_list.json` and the publish date (`docs/PLACE_VERSIONS.md` or the owner's word). Before 7 full days have passed, say so and write only a REHEARSAL.
2. **Numbers.** Use only numbers the human supplies or that a thread has read from Creator Hub or the play log and recorded with a date and source. Anything missing is `unavailable`. Keep the denominator and the window with every number. Say plainly that before/after is not proof of cause.
3. **Compare.** Fill `docs/harness/templates/POSTMORTEM.template.md` into `docs/proposals/<id-lowercase>/POSTMORTEM.md`: the brief's `kpi` and `kill` (from `docs/proposals/<id-lowercase>/GREENLIGHT.md` or `feature_list.json`) next to the actual numbers; whether the kill condition was met (はい / いいえ / 分からない).
4. **Director review.** Delegate to `director-reviewer` with the feature ID and the page. Add its verdict.
5. **Recommend** one of 残す / 直す (what, as a new feature ID starting at stage 3) / 消す (switch off by Config first; deleting code and saved data is a separate ID).
6. **Decide.** 残す and small 直す proceed under the owner's standing rule if one applies. **Removing or switching off a published feature is the owner's decision**: ask once, with the page attached. Record the owner's words and date on the page. Set the ID's `stage` to 6.
