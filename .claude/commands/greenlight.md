---
description: Stage 1 gate (docs/harness/STUDIO_ORG.md) - one-page greenlight brief with KPI and kill condition, plus the director review. Plans only; no implementation.
argument-hint: <feature-id> <one-line idea, or path of an existing concept brief>
---

Prepare the stage 1 (企画) gate for **$ARGUMENTS**. Planning only: do not edit `src/**` or `docs/SPEC.md`.

1. **Does it need a brief?** Bug fixes and small tuning start at stage 3 (`docs/harness/STUDIO_ORG.md` chapter 2). If this is one of those, say so and stop. A brief is for new features big enough to compare S/M/L options.
2. **Source.** If `/concept-brief` was already run for this idea, reuse its S/M/L options and evidence; do not redo the research. Otherwise write the three options yourself and mark the market evidence `NOT RUN`.
3. **Write the brief** from `docs/harness/templates/GREENLIGHT.template.md` into `docs/proposals/<id-lowercase>/GREENLIGHT.md`: the owner's request (words and date), who it is for, one-sentence fun hypothesis, what happens in the first 30 seconds, which pillar of `docs/DIRECTION.md` it strengthens, overlap with existing features and what to remove or switch off, three options, **the target number with its source and the kill condition**, and the Config switch that turns it off. Numbers you do not have are `unavailable`, never estimates.
4. **Director review.** Delegate to the `director-reviewer` subagent with only the feature ID and the path of the brief. Paste its five-point table and verdict into the brief's 関門の記録. Do not argue with it in the brief; if you disagree, add one line under it labelled "Claude の意見".
5. **Other gates.** Record Grok critique and Codex feasibility as done / NOT RUN (they are launched only through `scripts/run-grok-critique.ps1` and `scripts/run-codex-review.ps1`; this command does not launch them).
6. **Pipeline record.** Propose the `feature_list.json` fields for this ID: `"stage": 1`, `"kpi"`, `"kill"`, and leave `"review_due"` empty until it is published. `passes` stays `false`.
7. **Hand back.** Verdict 進める on a small/medium option: proceed under the owner's standing rule if one applies (say which message). A large feature, a frozen-spec change, or verdict やめる: ask the owner once, with your recommendation.
