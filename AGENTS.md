# Repository AI-agent rules

Applicable to all AI coding agents in this repository. Follow `HANDOFF.md`, frozen `docs/SPEC.md`, and `docs/AI_TEAM_WORKFLOW.md`; more restrictive existing owner controls take precedence.

## Separation of duties
- Claude implements changes on a feature branch.
- Codex reviews PR diffs as an independent agent and documents specific actionable findings; it does not approve its own implementation.
- Roblox Studio MCP executes only tool-supported playtests, with proof; multiplayer and actual phone tests require separate verification.
- Grok is **optional**, for game concept/UX critique at milestones, not per-commit or a passing requirement.
- Human owner decides acceptance, merges into main, rating/publication and any specification changes.

## Non-negotiables
- Never commit directly to `main`; one feature ID per feature branch / PR.
- Respect G1/G1b freezes; do not restore the removed lobby, shadow/power bag, or entrance.
- Do not declare code review equal to gameplay acceptance.
- Keep `feature_list.json` `passes:false` until human Play verification authorizes the change.
- Preserve private release status. No automatic PUBLIC, in-game monetization, unapproved external links or child-identifying tracking.
- Max two simultaneous AI agents; never concurrently edit the same file.
- Report test evidence as PASS / FAIL / NOT RUN, distinguishing Studio MCP simulation, Local Server multi-client and physical-device tests.
- Do not assume a model subscription includes third-party API execution or that a plugin-to-plugin handoff exists. Explicitly configure and validate integrations before claiming automation.
