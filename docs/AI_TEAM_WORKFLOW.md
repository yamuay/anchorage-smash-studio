# AI team workflow — subscription-conscious edition (2026-11-22)

**End-to-end owner and stage-gate reference:** `docs/END_TO_END_GAME_LIFECYCLE.md`. Use `docs/templates/IMPROVEMENT_PROPOSAL.md` to log hypotheses, evidence, review results, release decisions and measured outcomes. Stage gates D0–D7 apply from initial concept to recurring post-release PDCA.

## Operating model
Current owner-reported subscriptions: Claude Max $100/month, ChatGPT/Codex $20/month, Grok Lite $10/month (**$130/month total**, before tax, exchange-rate effects or separate usage fees). Subscription allowances, automatic GitHub review entitlements and API billing are separate concerns. **Do not turn on paid API/autonomous loops without approval.**

| Stage | Agent | Evidence / handoff | Gate |
|---|---|---|---|
| Concept critique | Grok (sanitized summary) | confusion/boredom risks, 2–3 alternatives, labelled as hypotheses | no code or private data sent |
| Feasibility and design draft | Codex (read-only) | technical risks, effort, design draft, frozen-spec conflicts | no code changes |
| Three options (S/M/L) | Claude | consolidated options, fun hypothesis, KPI, playtest | owner selects proposal; no frozen-spec changes |
| Plan and feature branch | Claude plans and creates the feature branch | feature ID, scope, base, risks | frozen spec respected; `HANDOFF.md` table D honored |
| Implement | Claude edits, commits, pushes and opens the PR (table D revised 2026-11-22) | diff, `rojo build` / existing test logs | code only on human-selected feature branch |
| Playtest | Roblox Studio MCP invoked by Claude where supported | log/screenshot, exact actions, PASS/FAIL/NOT RUN | never imply human-equivalent gameplay |
| Independent PR review | Codex | comments on actual diff, severity, suggested fixes | no self-review |
| Fix and regression | Claude | changed files, re-run evidence | no unresolved blocking finding |
| Human playtest | Owner/testers | Local Server 2–4 players; phone device; enjoyment | G4 human acceptance |
| Merge/public release | Owner | explicit approval | main merge; PUBLIC separate approval |

**Agent concurrency:** at most two active at once, never editing the same file or working the same feature ID simultaneously. Easiest implementation is sequential: Claude finishes → Codex reviews → Claude fixes. Planning (Grok critique of a sanitized summary → Codex feasibility/design draft → Claude S/M/L options) is run manually, one agent at a time; `/team-cycle` automates only the Codex review loop (role revision OPS-002, owner-approved 2026-11-22, `docs/proposals/ROLE_REVISION_2026-11-22.md`). Grok receives sanitized summaries only: no source code, secrets, child or parent data, or unpublished place/universe ids; owner authorization does not widen this payload.

## Live-operations PDCA after launch
Follow `docs/POST_RELEASE_PDCA.md`: monitor available game safety/performance and baseline indicators daily at initial release, inspect engagement/onboarding and retention weekly, and review separate parent-led Fukuoka trial conversion monthly. The loop is **PLAN** measurable hypothesis → **DO** branch/PR and tests → **CHECK** documented cohort and guardrail comparisons → **ACT** owner keeps/reverts/iterates. Codex reviews telemetry validity and implementation; Grok provides optional anonymized creative critique. Creator Hub analytics eligibility and instrumentation are conditional: this documentation is not a live monitoring setup.

## Research before creative ideation
For large features and quarterly planning, complete `docs/MARKET_RESEARCH_PLAYBOOK.md` before ideation. Claude researches and summarizes public evidence; Grok is an optional independent hypothesis generator; Codex challenges feasibility and experiment validity. All external sources need dates, citations and sampling limitations. The owner signs off on proposed tests. **Do not automatically scrape Roblox or launch marketing campaigns**.

## Game concept brush-up process (planning and post-playtest)
**When to run:** new games, major gameplay changes, a retention problem, or an observed child playtest issue. Skip the full process for routine bug fixes.

1. **Evidence:** Claude describes existing mechanics and player journey. List known observations separately from assumptions; do not fabricate analytics or child reactions. Respect existing 180-second rounds, 3 stocks, gym recreation and frozen rules.
2. **Game-design brief:** Target ages 9–12, one-sentence hook, 30-second onboarding, 3-minute core loop, 10-minute replay reason, meaningful but non-manipulative feedback/rewards, mobile controls, multiplayer, accessibility, safety and originality. Prioritize fun over advertising.
3. **Creative divergence:** Grok (default in planning; the owner may skip it) critiques a sanitized summary and proposes 2–3 distinct improvements. Ask where a child might become confused or bored, what makes it different from other games, and what would make friends want to play again. Grok receives sanitized summaries only: no source code, credentials, private repository files, child/parent or other personal data, or unpublished ids; owner authorization does not widen this. Claude sends it only through `scripts/run-grok-critique.ps1`. If Grok unavailable, Claude performs an explicit alternative-ideas pass without falsely claiming independent validation.
4. **Synthesis:** Claude presents three ranked options — **S** (small polish, <= one feature), **M** (moderate UX/retention change), **L** (ambitious concept). For each: expected fun, risks, approximate effort, compatibility with freeze, and one falsifiable experiment. Favor the smallest testable improvement.
5. **Feasibility:** Codex independently assesses performance, Roblox limitations, data model, server trust, device compatibility, and regression scope. Note blockers; do not imply technical review predicts enjoyment.
6. **Decision gate:** Owner approves an option. Changes to frozen G1/G1b values require the formal Obsidian/spec revision process before implementation. No agent unilaterally changes implementation, monetization or age classification.
7. **Experiment:** Roblox Studio MCP records tool-supported behavior and logs; real child/guardian-approved playtests validate learnability and enjoyment. Track first-fight completion, retries, replay intent and qualitative confusion without collecting unnecessary child identifiers.
8. **Iteration:** Claude writes a concise evidence-based improvement backlog; Codex reviews the code for the chosen changes. Repeat only if the observed benefit justifies it.

### Design critique template
- **Player / objective:**
- **Existing gameplay & constraints:**
- **Observed friction (evidence) vs assumptions:**
- **Three proposals (S/M/L):**
- **Primary fun hypothesis and 10-minute experience:**
- **Mobile / accessibility / child safety:**
- **Implementation impact and frozen-spec conflict:**
- **Experiment and success measure:**
- **Grok critique (optional, whether actually performed):**
- **Codex feasibility review (whether actually performed):**
- **Owner decision:** PENDING

### Suggested initial concepts to evaluate (not approved features)
- First 30-second interactive attack tutorial using **existing** ring and controls (do not restore removed lobby).
- Clearer hit/knockback feedback and post-match rematch UX without changing frozen combat constants.
- Friendly co-play guidance and non-coercive cosmetic progress, avoiding pay-to-win or manipulative streaks.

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

Before any playtest that writes saved data (including match completion and gear unlock), verify the save target and test account using `docs/PUBLISH_CHECKLIST.md`. Record NOT RUN with the reason if those requirements cannot be met. Results must remain NOT RUN until actually tested. MCP capabilities vary by installation; inspect available tools before designing input automation. Existing `HANDOFF.md` gives G4 to humans.

## PR template
- **Dated market research and user evidence:**
- **Approved concept brief / experiment:**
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

## Git permissions and approval
`HANDOFF.md` table D was revised on 2026-11-22 with the owner's explicit consent: Claude may create feature branches, commit, push them and open/update PRs; merge, `main`, G4 and PUBLIC stay with the human, and force-push/rebase/reset/tag/PR merge are refused by the guard and `.claude/settings.json`. Further delegation again needs explicit human consent; a new agent instruction cannot silently widen it. The Obsidian 40 role table should be updated by the owner. This repository documentation PR was created via GitHub by the assistant at the user's explicit request, but does not change the standing policy for the Cursor workflow.

## Automation boundary
A Cursor Claude plugin and Cursor Codex plugin do not automatically exchange messages merely because both are installed. Handoff via the CLI is allowed through `/team-cycle` (the trusted launcher `scripts/run-codex-review.ps1` (pins `gpt-6.2-sol` with reasoning effort `medium` (set only for review runs via `-c model_reasoning_effort=medium`; the user-level config is unchanged), `-s read-only`, `--ephemeral`, stdin prompt, per-attempt output outside the repo, no `CODEX_HOME`, user-level MCP off), max 9 review rounds and 10 Codex calls per ID (owner 2026-12-21, raised from 3 / 4) reserved before each launch, failed launches included; human stop points unchanged); manual PR-based handoff remains available; enable Codex GitHub PR auto-review only after checking repository connection, quotas and permissions. GitHub CI can run builds and static checks; it cannot run a local Studio interactive playtest without an appropriately configured runner/bridge. Never send source code or user data to Grok; only sanitized summaries through `scripts/run-grok-critique.ps1`.

## Next rollout
1. Merge this documentation-only PR after review.
2. Pilot a brief concept critique (Claude; optional Grok; Codex feasibility), then the implementation/review/playtest sequence on one approved small feature.
3. Measure review findings, setup time, fix cycles and human playtest failures across 3 PRs.
4. Only then consider MCP test orchestration or additional automation; keep main and PUBLIC human-gated.
