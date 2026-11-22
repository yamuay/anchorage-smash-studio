---
description: Gate D0/D1 - evidence-based concept brief with three ranked S/M/L options. Plans only; no implementation.
argument-hint: <topic: new idea, large feature, or observed playtest problem>
---

Prepare the concept brief for: **$ARGUMENTS**. This is planning only: do not edit `src/**`, `docs/SPEC.md` or Obsidian freeze documents, and do not start implementation.

1. Read `docs/MARKET_RESEARCH_PLAYBOOK.md`, `docs/AI_TEAM_WORKFLOW.md`, `docs/END_TO_END_GAME_LIFECYCLE.md` and `docs/SPEC.md`. Ask the human for any real playtest observations or notes they already have (where kids got stuck, whether they asked for a rematch). Keep **observed** and **assumed** separate.
2. Delegate to the `concept-researcher` subagent with the topic, the frozen-spec summary, and any observations the human gave. Do not give it private data or secrets. Check its output for undated or unlabeled claims and send those back or drop them.
3. Consolidate into `docs/templates/IMPROVEMENT_PROPOSAL.md` fields and the Design critique template in `docs/AI_TEAM_WORKFLOW.md`: three ranked options (S/M/L) each with fun hypothesis, scope, risk, KPI, and one observable child playtest (guardian consent). Recommend the smallest testable option and say why. Flag any frozen-spec conflict.
4. Produce, ready to paste (nothing is sent automatically, no plugin hands off by itself):
   - **Codex feasibility request**: the brief, the files likely affected, and the specific questions (performance, Roblox limits, server trust, devices, regression scope). Codex must not change code.
   - **Grok critique brief** (default; the owner may skip it): one sanitized summary starting with `# SANITIZED SUMMARY`, with no code, secrets, private repository content, child/parent data or unpublished ids (owner authorization does not widen this). Claude may send it only through `scripts/run-grok-critique.ps1`; ask where a 9-12-year-old would be confused or bored and for 2-3 alternatives. Label the answers as hypotheses.
5. State which parts you actually did (e.g. web searches performed) and which are NOT DONE. End with `Owner decision: PENDING`.

If the human wants it kept, save it as `docs/proposals/<YYYY-MM-DD>_<slug>.md` (create the folder on first use). Do not save automatically.
