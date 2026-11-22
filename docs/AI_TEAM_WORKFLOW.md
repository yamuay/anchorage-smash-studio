# AI team workflow — subscription-conscious edition (2026-11-22)

## Operating model
Current owner-reported subscriptions: Claude Max $100/month, ChatGPT/Codex $20/month, Grok Lite $10/month (**$130/month total**, before tax, exchange-rate effects or separate usage fees). Subscription allowances, automatic GitHub review entitlements and API billing are separate concerns. **Do not turn on paid API/autonomous loops without approval.**

| Stage | Agent | Evidence / handoff | Gate |
|---|---|---|---|
| Plan and feature branch | Claude | feature ID, scope, base, risks | frozen spec respected |
| Implement | Claude | diff, `rojo build` / existing test logs | code only on feature branch |
| Playtest | Roblox Studio MCP invoked by Claude where supported | log/screenshot, exact actions, PASS/FAIL/NOT RUN | never imply human-equivalent gameplay |
| Independent PR review | Codex | comments on actual diff, severity, suggested fixes | no self-review |
| Fix and regression | Claude | changed files, re-run evidence | no unresolved blocking finding |
| Human playtest | Owner/testers | Local Server 2–4 players; phone device; enjoyment | G4 human acceptance |
| Merge/public release | Owner | explicit approval | main merge; PUBLIC separate approval |
| Optional creative critique | Grok | de-identified synopsis, UX proposals | only for large feature/retention milestones |

**Agent concurrency:** at most two active at once, never editing the same file or working the same feature ID simultaneously. Easiest implementation is sequential: Claude finishes → Codex reviews → Claude fixes. Grok is not on the default critical path.

## Practical review checklist for Codex
1. G1b invariants: 180 s matches, 3 stocks, 2–4 FFA, solo coach, FightReady and results; check `docs/SPEC.md`.
2. Server-authoritative hit detection; reject spoofed RemoteEvent arguments and unbounded damage/stock mutations.
3. Camera/HUD/touch controls; spectator no attack/damage; ring-out and respawn behavior.
4. DataStore safety (Studio may access live data), reset/migration risks and retries.
5. Childhood safety: no free chat, payments, unapproved URLs/marketing or personal identifiers.
6. Performance; replication edge cases; no restoration of intentionally removed legacy systems.
7. Verify that each claim is supported by a command output or recorded test. Mark unresolved risks.

## Playtest evidence table (attach to PR)
| Scenario | Method | Result | Evidence / limitation |
|---|---|---|---|
| Spawn in plan-based gym | Studio MCP | NOT RUN | |
| FightReady and solo coach | Studio MCP | NOT RUN | |
| Punch/kick/smash and ring-out | Studio MCP | NOT RUN | |
| 180s result + gear unlock | Studio MCP | NOT RUN | |
| 2–4-player Local Server | Human or actual multi-client automation | NOT RUN | |
| Physical phone HUD/input | Human on device | NOT RUN | |

Results must remain NOT RUN until actually tested. MCP capabilities vary by installation; inspect available tools before designing input automation. Existing `HANDOFF.md` gives G4 to humans.

## PR template
- **Feature ID & purpose:**
- **Frozen spec checked:**
- **Change summary:**
- **Build/static tests (command + result):**
- **MCP playtests (supported tools, result, screenshots/log references):**
- **Local Server 2–4 players:** NOT RUN / result
- **Physical smartphone:** NOT RUN / result
- **Codex review link & blocking findings:**
- **Grok critique (optional):**
- **Human acceptance and merge decision:** PENDING

## Automation boundary
A Cursor Claude plugin and Cursor Codex plugin do not automatically exchange messages merely because both are installed. Start with manual PR-based handoff; enable Codex GitHub PR auto-review only after checking repository connection, quotas and permissions. GitHub CI can run builds and static checks; it cannot run a local Studio interactive playtest without an appropriately configured runner/bridge. Do not send private source or user data to Grok without authorization.

## Next rollout
1. Merge this documentation-only PR after review.
2. Pilot the sequence on one small approved feature, preserving existing branch workflow.
3. Measure review findings, setup time, fix cycles and human playtest failures across 3 PRs.
4. Only then consider MCP test orchestration or additional automation; keep main and PUBLIC human-gated.
