---
description: Weekly post-release PDCA scorecard and one hypothesis card from data the human supplies. Never invents numbers.
argument-hint: <period, e.g. 2026-12-01..2026-12-07> (then paste or point to the exported data)
---

Prepare the weekly PDCA review for: **$ARGUMENTS**. Follow `docs/POST_RELEASE_PDCA.md` and `docs/END_TO_END_GAME_LIFECYCLE.md` (D6/D7).

1. **Activation check first.** The PDCA is `NOT CONFIGURED` until the human has recorded the operating plan, the pre-release rehearsal, the live baseline and a completed reporting cycle. Check `HANDOFF.md` and `docs/PUBLISH_CHECKLIST.md`. If the game is still PRIVATE or not activated, say so, run the review only as a rehearsal on sample or approved test data, and label it REHEARSAL.
2. **Data.** Use only what the human pastes or points to (Creator Hub exports, OpenClaw portal aggregates, parent-channel aggregates). You have no access to Roblox analytics. Anything not supplied is `unavailable`, never zero or an estimate.
3. **Scorecard** per metric: name, source, period, numerator, denominator, eligible cohort, release version, owner, availability, caveat, sample size. Keep three systems separate and do not link individuals across them: Roblox game metrics, OpenClaw browser portal, Fukuoka parent-led funnel. Only compare like-for-like windows and mature cohorts (D7 needs seven elapsed days). Say that before/after is not causal proof without a controlled experiment.
4. **Top 3 bottlenecks** with the evidence for each, then **one** hypothesis card in the format of `docs/templates/IMPROVEMENT_PROPOSAL.md` with primary metric, guardrail (safety/performance), observation window, rollback. Targets are proposals; set none before a baseline exists.
5. Add **questions for Codex** (denominator and event-validity check) and, only if useful, a sanitized aggregate-only brief for Grok.
6. End with `Owner decision: keep / iterate / revert / hold = PENDING`. Do not implement, merge, publish or change audience/rating.
