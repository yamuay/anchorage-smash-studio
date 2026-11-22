# ANCHORAGE SMASH STUDIO — End-to-end game operating system
Updated 2026-11-22 · Status: **process proposal, not an operating automation**.

## Mission and boundaries
Build a globally free, fun, age-appropriate Roblox ring-fighting game that builds ANCHORAGE awareness; learn whether separate *parent-directed* promotions for Fukuoka gyms increase trials and enrollment. Keep Roblox activity and parent bookings as separate aggregate funnels. No cross-platform identification of children.

This is the **single entrypoint** for a continuous discovery → design → build → quality → release → observe → improve cycle. Reference: `HANDOFF.md`, `docs/SPEC.md`, `docs/MARKET_RESEARCH_PLAYBOOK.md`, `docs/AI_TEAM_WORKFLOW.md`, `docs/POST_RELEASE_PDCA.md`. Obsidian frozen requirements and human gates supersede this process.

## Ownership and operating capacity
| Role | Default owner | Allowed | Not allowed |
|---|---|---|---|
| Product lead / final approval | Human | Prioritize, accept safety/UX, approve freeze changes, merge, PUBLIC, experiments | Delegating safety or publication approval |
| Discovery and game design | Claude | Public market scan, concept brief, 3 options, ticket breakdown | Inventing player evidence, silently changing frozen design |
| Creative challenger (default in planning, owner may skip) | Grok via `scripts/run-grok-critique.ps1` | Critique a sanitized summary of the game concept and UX hypotheses | Source code, secrets, child/parent data or unpublished ids, even with authorization; automatic required runs; substituting for the Codex review |
| Implementation | Claude in Cursor + human Git operator | Claude edits approved code/tests and prepares PR content; human performs Git writes under HANDOFF table D | Claude commits/pushes/creates PRs without authority; direct work on main |
| Independent engineering reviewer | Codex | Review code, test plans, event validity, privacy/performance impact | Self-approve or silently edit Claude's files during review |
| Playtest instrumentation | Roblox Studio MCP | Available Play operations, logs and screenshots with evidence | Claiming unsupported mobile/multiplayer tests were performed |
| Player/parent research | Human with guardian consent | Observed playtesting/interviews, separate booking data | Collecting unnecessary minor identifiers |

No more than **two AI agents concurrently**; prefer sequential Claude → Codex → Claude. The stated $100 Claude Max, $20 Codex and $10 Grok subscriptions do not authorize paid API/autonomous execution. Cursor plugin installation is not itself an automatic inter-agent handoff.

## Stage gates (repeat each change cycle)
| Gate | Stage / action | Deliverable | Advancement condition |
|---|---|---|---|
| D0 | **Market and player discovery** | Dated competitor research; observed pain point / market hypothesis; audience, parent value and safety constraints | Sources dated; observations vs assumptions distinguished |
| D1 | **Concept and priority** | 3 options (small/medium/ambitious), core fun loop, UX and testable hypothesis, effort/impact/risk; Grok critique of a sanitized summary by default (owner may skip) | Owner selects a proposal; any frozen-spec amendment formally approved |
| D2 | **Specification and measurement design** | Feature ID, acceptance criteria, event/metric definitions, sample and rollback plan | Claude plan reviewed for feasibility and privacy; owner authorizes implementation |
| D3 | **Develop** | Feature branch, diff, static/build checks, draft PR | Existing scope/frozen rules preserved; test evidence attached |
| D4 | **Independent QA + playtesting** | Codex code review, supported MCP solo tests, human Local Server 2–4, physical mobile, young players where relevant | Blocking issues resolved; G4 human play approval; `passes:true` only after existing human acceptance |
| D5 | **Release readiness** | `docs/PUBLISH_CHECKLIST.md` record; Creator Hub age eligibility evidence for intended ages 9–12 (last recorded 13+ is a blocker); privacy, device/multiplayer evidence, rollback, performance and listing checks, and PDCA operating plan and rehearsal | Human proves target access eligibility, records G4 play acceptance and the pre-release PDCA rehearsal, and signs off separately on merge and PUBLIC |
| D6 | **Post-release observations** | Creator Hub cohort scorecard, crashes, match/rematch funnel where available, portal CTR, parent trial counts separately | Live access, initial baseline and first reporting cycle documented before PDCA is marked operational; data quality, eligibility, dates and sample sizes checked |
| D7 | **PDCA and next backlog** | One-page experiment report with keep/change/revert and top 3 opportunities | Human chooses next D0/D1 or rollback, logging reason and evidence |

**No stage may be marked PASS without real supporting evidence.** Mark NOT RUN / N/A / BLOCKED when appropriate. AI-generated projections are not actual player response.

## Continuous workflow — explicit handoffs
1. Claude drafts a *proposal* issue for human submission from `docs/templates/IMPROVEMENT_PROPOSAL.md`, links public competitor references, actual test results, and one KPI bottleneck. For routine defects, use a smaller issue with error evidence.
2. Claude produces ranked S/M/L options. Grok critiques a sanitized summary by default (owner may skip) through `scripts/run-grok-critique.ps1`; sanitized summaries only: no source code, secrets, child or parent data, or unpublished place/universe ids; owner authorization does not widen this payload. Codex performs independent feasibility / event-contract checks.
3. Owner accepts one scope. Claude maps it to an existing or new feature ID without changing G1/G1b frozen values. The human creates/selects the topic branch; Claude edits approved files on that branch; the human performs commit/push/PR publication under `HANDOFF.md` table D.
4. Claude runs actual available build / Studio MCP tests, recording exact commands/actions, images/logs and limitations. Codex reviews the **diff** independently, citing specific lines/risks.
5. Claude fixes blockers; human performs 2–4-player Local Server and smartphone usability checks as applicable. Human signs G4.
6. Merge is a separate human act. PUBLIC is a separate later human act after `docs/PUBLISH_CHECKLIST.md` and age-rating compliance. Record version/release date, baseline snapshot and rollback reference.
7. After release: daily safety/performance attention for the first 14 days; weekly gameplay analysis, monthly market and parent-funnel analysis; prioritize one hypothesis/change per iteration.
8. Owner decides keep/iterate/revert. Link measured outcome back to the issue and open the next cycle.

## Instrumentation and data contract
**Start with Roblox Creator Hub native Acquisition / Engagement / Retention / performance where access is available.** Suggested core KPIs: impressions and starts, first fight completion, rematch, average duration, eligible D1/D7 retention, errors. Event-based funnel needs separately approved API/schema code and current privacy review. Never infer absent KPIs; mark unavailable.

**OpenClaw game portal**: aggregate page visits, game-card and Roblox outbound CTR. **Fukuoka parent channels**: parent LP traffic, UTM, trial booking, attendance, enrollment, CAC with consent. These **cannot** be treated as linked individual players. Avoid targeted advertising to minors and unsupported in-game off-platform invitations.

For each KPI store: name, source, period, numerator, denominator, eligible cohort, release version, owner, availability, caveat. No reporting of fake values. Low-N qualitative child sessions with guardian consent guide UX; not a statistically representative market estimate.

## Cadence and thresholds
- **Every feature**: D0/D1 when strategic, D2–D5 always.
- **Days 1–14 after PUBLIC**: daily attention to errors, performance, moderation/safety; escalate safety and security incidents immediately.
- **Weekly**: Claude summarizes changed KPIs and user observations, Codex checks denominator/event correctness, owner chooses one experiment.
- **Monthly**: competitor scan, Roblox discovery/retention, anonymous OpenClaw traffic and separate parent booking/enrollment funnel; Grok creative critique if useful.
- **Quarterly**: evaluate product-market fit hypotheses, development burden, safety, and business ROI; invest/pivot/stop.

Targets (e.g., first fight completion or D7 uplift) are **proposals**, to be set only after initial baseline. Do not treat relative before/after observations as causal proof absent controlled experimentation and sufficient sample.

## Decision log fields
Decision ID · date · stage · proposal/feature ID · source links · observed evidence / uncertainty · options and predicted trade-offs · Codex findings · Grok input (if actually performed) · required child safety/age checks · approver · decision · PR/release reference · follow-up date · measured outcome.

## Immediate adoption checklist
- [ ] Review and merge this documentation PR to activate repository instructions (owner).
- [ ] Confirm Cursor Claude/Codex and Studio MCP connectivity; no automatic handoff assumed.
- [ ] Review current game and frozen-spec backlog for first D0/D1 proposal.
- [ ] Set baseline instrumentation plan (Creator Hub access, no invasive child data).
- [ ] Complete existing outstanding G4 human tests (2–4 players and physical smartphone) before PUBLIC.
- [ ] Complete Creator Hub age/content maturity questionnaire and record actual age eligibility for ages 9–12; prior checklist's 13+ is a blocker until verified and corrected if warranted.
- [ ] Before PUBLIC, assign a human analytics owner, document access, schedule and the baseline plan, and rehearse reporting with sample or approved test data. After PUBLIC, verify live access and record the initial baseline and first reporting cycle.
- [ ] After launch, begin daily/weekly/monthly evidence logging; automation is a separate, approved implementation.

Documentation updates **do not** create scheduled agents, run Studio locally, deploy analytics, change PUBLIC or grant new permissions.
