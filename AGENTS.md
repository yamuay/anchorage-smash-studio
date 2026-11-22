# Repository AI-agent rules

Applicable to all AI coding agents in this repository. Follow `HANDOFF.md`, frozen `docs/SPEC.md`, `docs/END_TO_END_GAME_LIFECYCLE.md`, and `docs/AI_TEAM_WORKFLOW.md`; more restrictive existing owner controls take precedence.

Operational entrypoints: `docs/ENV_SETUP.md` for local checks, `harness/HARNESS_CODEX.md` for independent review, and `harness/SESSION_HANDOFF_TEMPLATE.md` for explicit handoffs. Environment diagnostics do not constitute a review or gameplay acceptance.

## Separation of duties
- Claude implements approved changes on the human-created/selected feature branch; per existing `HANDOFF.md` table D, the **human remains responsible for `git commit`, `push`, and PR publishing** until canonical permissions are amended.
- Codex drafts designs and checks feasibility before implementation, and reviews PR diffs in a fresh read-only session that is not given its own design draft or Claude's reasoning. It documents specific actionable findings; it does not approve its own implementation or design, and it never edits files. Claude may launch it only as `codex exec -s read-only ...` (`/team-cycle`; enforced by `.claude/hooks/guard.py`).
- Grok critiques sanitized concept summaries only (no private source code, secrets or child data unless the owner explicitly authorizes otherwise). Role revision OPS-002 approved by the owner on 2026-11-22: `docs/proposals/ROLE_REVISION_2026-11-22.md`.
- Roblox Studio MCP executes only tool-supported playtests, with proof; multiplayer and actual phone tests require separate verification.
- Grok is **optional**, for game concept, novelty and fun/UX critique during planning or after playtests; it is not a per-commit requirement.
- Human owner decides acceptance, merges into main, rating/publication and any specification changes.

## Evidence-first market gate
Read `docs/MARKET_RESEARCH_PLAYBOOK.md` for new features and major design changes. Market research must use dated sources, comparable gameplay, explicit uncertainty, and actual human observation; do not fabricate conversion, popularity or user feedback. Separate global awareness from Fukuoka parent-led trials and enrollment. Never add child tracking or Roblox-to-external marketing without compliance review.

## Creative iteration gate
Before implementing a major feature, Claude documents a small/medium/ambitious design comparison, 9–12-year-old player journey, replay motivation, testable fun hypothesis, and effect on the existing game. Grok critiques a sanitized brief by default (the owner may skip it); Codex evaluates technical feasibility and drafts the design; Claude consolidates the three options. The owner approves the proposal and any necessary frozen-spec revision. AI opinion alone is not evidence of children's enjoyment; use actual player observation with appropriate guardian consent.

## Production measurement and iteration
After an owner-approved launch use `docs/POST_RELEASE_PDCA.md`. Measure anonymous aggregate player engagement, retention, game quality and safety separately from parent-directed booking and membership outcomes. Weekly PDCA hypotheses require baselines and test/rollback plans; owner approves changes. Do not invent metrics or assume analytics are active, export identifiable children's data, or perform unattended deployments.

## Non-negotiables
- Never commit directly to `main`; one feature ID per feature branch / PR. **AI does not perform commits, pushes, PR creation or merge on behalf of the local workflow unless the human formally changes `HANDOFF.md`/Obsidian authority.**
- Respect G1/G1b freezes; do not restore the removed lobby, shadow/power bag, or entrance.
- Do not declare code review equal to gameplay acceptance.
- Keep `feature_list.json` `passes:false` until human Play verification authorizes the change.
- Preserve private release status. No automatic PUBLIC, in-game monetization, unapproved external links or child-identifying tracking.
- Max two simultaneous AI agents; never concurrently edit the same file.
- Report test evidence as PASS / FAIL / NOT RUN, distinguishing Studio MCP simulation, Local Server multi-client and physical-device tests.
- Do not assume a model subscription includes third-party API execution or that a plugin-to-plugin handoff exists. Explicitly configure and validate integrations before claiming automation.
