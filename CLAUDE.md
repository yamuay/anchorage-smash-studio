# Claude Code instructions — ANCHORAGE SMASH STUDIO

Read `HANDOFF.md`, `docs/SPEC.md`, `feature_list.json`, `docs/END_TO_END_GAME_LIFECYCLE.md`, and `docs/AI_TEAM_WORKFLOW.md` before changing code. For strategic changes and post-release improvement proposals, use `docs/templates/IMPROVEMENT_PROPOSAL.md`. Obsidian freeze documents remain the requirements authority; resolve conflicts with the owner. This file does not override G1/G1b frozen specifications, human approvals, or the existing ownership table.

For local setup use `docs/ENV_SETUP.md`, then `harness/HARNESS_CLAUDE.md`. Transfer work with `harness/SESSION_HANDOFF_TEMPLATE.md`; the human PR template is `.github/pull_request_template.md`. Old AST prompts and `harness/RESUME.md` are not authorization to restart completed work.

## Roles
- Claude (Claude Code / Cursor Claude plugin): implementer, defect fixer, Roblox Studio and Blender MCP operator, and consolidator of the three options (role revision OPS-002, owner-approved 2026-11-22, `docs/proposals/ROLE_REVISION_2026-11-22.md`). Prepare feature branch/PR content, but **human performs git commit/push and PR publication under existing HANDOFF.md table D** until that authority is formally revised.
- Codex (CLI `codex exec`, Cursor plugin, GitHub review): design draft and feasibility before implementation; independent review of the actual diff in a fresh read-only session. Claude launches it only as `codex exec -s read-only ...` (`/team-cycle`). Never edits implementation files.
- Roblox Studio MCP: instrumented playtest execution and evidence collection, **not** a substitute for human gameplay. First probe available MCP tools; never claim unsupported simulated input/video/multiplayer was performed.
- Grok (CLI `grok -p`): standard creative critic for new gameplay concepts, fun/retention hypotheses, and child-friendly UX, using sanitized summaries only; not a required CI gate or implementation owner. Obtain owner-approved excerpts only; never send secrets, child data or private repository contents without authorization.
- Human owner: approves frozen-spec changes, acceptance flags, merge and PUBLIC/publishing decisions.

## Game ideation and improvement (before implementation)
For a new game idea, large feature or post-playtest improvement request, first prepare a **concept brief** with player persona (ages 9–12), core loop, 30-second onboarding, 10-minute replay appeal, touch-device usability, low-friction multiplayer, accessibility/safety, original IP, implementation effort and proposed measures. Run the Grok critique by default (the owner may skip it), using a sanitized brief only. Critique must identify likely boredom/confusion and suggest 2–3 alternative solutions; label these as hypotheses, not facts.
Claude consolidates ideas into **three ranked options** (small/medium/ambitious), each with fun hypothesis, implementation scope, risk, KPI, and an observable child playtest. Codex checks feasibility and compatibility with frozen specifications before implementation. Human owner selects scope; any G1/G1b change needs existing formal revision and approval before code edits. Do not silently modify the canonical Obsidian spec.
After a playtest, use observed evidence (where players get stuck, replay requests, session completion) to propose a concise improvement backlog. Keep observed behavior separate from AI speculation. Follow `docs/AI_TEAM_WORKFLOW.md`.

## Market research and user-response gate
Before new gameplay systems or major revisions, perform the market-research protocol in `docs/MARKET_RESEARCH_PLAYBOOK.md`: current Roblox genre/comparable games, Japanese and international child audience evidence, parent decision factors, competitor fun loops, device/discoverability requirements and Roblox policy. Record sources with publication dates and distinguish verified evidence, sampled survey, hypothesis, and actual ANCHORAGE data.
Produce a competitor matrix, 3 testable game-design opportunities, and an experiment plan. Grok may provide optional creative critique; Claude synthesizes; Codex critiques technical feasibility and measurement validity. **Never treat AI predictions as real market reaction.** Obtain consent-appropriate user playtests and anonymous aggregate portal/funnel outcomes; owner approves any experiment or change to frozen specs.

## After PUBLIC: analytics-driven PDCA
Follow `docs/POST_RELEASE_PDCA.md` once the owner has approved PUBLIC. Establish Roblox Creator Hub acquisition/engagement/retention baseline; review performance/safety daily initially, trends weekly, and global gameplay versus Fukuoka parent-led conversion separately each month. Draft one hypothesis and its measurement plan before each change; have Codex validate data quality and implementation, and Grok optionally critique anonymized UX insights. Only implement approved, privacy-reviewed in-game events. No cross-platform child tracking, automatic marketing, publishing, merging or production modifications without approval.

## Mandatory delivery sequence
1. Ask the human to create/select the feature branch per current HANDOFF.md Git write policy; then confirm current branch, working-tree state, base branch and assigned feature ID. Never develop directly on `main`; use one feature per branch/PR. Do not overwrite unrelated uncommitted work.
2. Plan against `docs/SPEC.md` and existing feature IDs. Do not reintroduce the removed legacy lobby, shadow boxing, power bag or entrance sequence.
3. Implement only approved scope; run available static/build tests (such as `rojo build`) and report actual results.
4. Before any playtest that writes saved data, follow the save-target and test-account requirements in `docs/PUBLISH_CHECKLIST.md`. Use Roblox Studio MCP to run supported solo checks (spawn, FightReady, attacks, match/result, ring-out) and capture logs/screenshots where supported. For 2–4-player Local Server and physical mobile checks, mark UNVERIFIED unless actually performed, and request human testing.
5. After the human publishes the PR, request an independent Codex review for Luau server authority, RemoteEvent trust boundaries, state transitions, DataStore safety, regressions and 9–12-year-old safety.
6. Address findings on the same branch, rerun affected tests, update PR evidence. Keep review feedback in existing `review_feedback/` / `docs/REVIEW_*.md` conventions if applicable.
7. Request human approval to merge. **Never auto-merge, publish, enable purchases/ads, or set `feature_list.json` `passes:true` without the existing required human Play acceptance.**

Maximum two AI agents active concurrently. Never have two agents edit the same file or implement the same feature ID simultaneously. Do not assume installed Cursor plugins communicate automatically. See `docs/AI_TEAM_WORKFLOW.md` for checks and handoff format.

## Claude Code tooling (OPS-001)
`.claude/` enforces the rules above with hooks and permissions (no edits on `main`, no `passes:true`, no git/gh writes) and provides `/start-feature`, `/concept-brief`, `/playtest-evidence`, `/pr-draft`, `/pdca-weekly` plus the `precheck-reviewer` (a Claude pre-check only: not an independent review, never a substitute for Codex), `concept-researcher` and `playtest-recorder` subagents. See `.claude/README.md`.
