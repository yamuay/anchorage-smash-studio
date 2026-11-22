# Post-release analytics and PDCA — ANCHORAGE SMASH STUDIO
Updated 2026-11-22. **Operating procedure, not an activated monitoring pipeline.** Release remains PRIVATE until the human owner approves publication.

## Outcome and separation
Improve a free, safe, fun Roblox game for ages 9–12 while measuring *separately* whether the ANCHORAGE browser-game portal and parent-facing Fukuoka promotion contribute to four-gym trial reservations and enrollment. Do **not** identify individual child Roblox accounts across platforms. The browser portal does not establish which Roblox player later became a gym member.

## Metrics and definitions (record source, denominator and date range)
| Layer | Metric | Why it matters | Data source / caveat |
|---|---|---|---|
| Discover | impressions, play-through rate, new entrants | Is discoverability improving? | Roblox Creator Hub Acquisition, **when eligible/available** |
| Engage | DAU, average session time, sessions/user | Are players staying? | Creator Hub Engagement; use definition given by dashboard |
| Retain | D1 / D7 new-user return rate | Do players voluntarily come back? | Creator Hub Retention cohort; wait for cohort maturity |
| Learn | spawn → FightReady → first hit → match completed → rematch | Where does onboarding fail? | Propose Roblox AnalyticsService funnel/custom events **only after privacy/performance review and explicit approval** |
| Quality | crashes, script errors, latency, mobile input regressions | Avoid improvements that break play | Creator Hub performance + Studio logs; no unverified claims |
| Safety | incidents/reports, unintended chat/link/payment surfaces | Protect children | Platform moderation and approved support channels; use aggregate reporting |
| Browser portal | landing views, game-card CTR, Roblox outbound clicks | Is OpenClaw game listing working? | Anonymous aggregate first-party web analytics; no child profiles |
| Fukuoka business | parent LP visits, trial requests, show-up, memberships, CAC | Real-world impact | Parent-directed UTM/booking/admin data; parent consent; no Roblox account joining |

Roblox Analytics dashboard availability/permission is conditional, and thresholds/features may change. Verify currently applicable exact requirements in Creator Hub and official documentation at enablement; **do not rely on a hardcoded numeric access threshold**. If unavailable, record `N/A (access not confirmed)` and use allowable manual/Studio tests instead. Use built-in acquisition, engagement and retention data before adding instrumentation. Avoid raw identifiers, exact locations, or unnecessary child data in events.

## Proposed event taxonomy (not yet implemented)
- onboarding: `spawned`, `fight_ready`, `first_attack`, `first_valid_hit`, `first_match_completed`, `rematch_started`.
- match context: `solo_coach` vs `pvp`, platform category and concise failure reason only where privacy-compliant; no player handles or free-form messages.
- Include event schema, expected aggregation, rate/volume limits, code touchpoints, rollback approach and performance checks in a PR before emitting events. Prefer Roblox native funnel events/custom fields; confirm exact AnalyticsService API in current official docs.

## Activation gate: production PDCA is NOT CONFIGURED
Before public launch, a human owner must record the operating plan:
- Named person responsible for daily safety escalation and weekly/monthly reviews, backup contact and actual schedule;
- Creator Hub data-access permissions and expected metrics, identifying any access that can only be verified after launch;
- Planned baseline window, cohort and denominator definitions, export method and privacy approval;
- Separate OpenClaw anonymous portal statistics and parent-only booking/attendance access approval, if used;
- Manual operation (default) or independently approved automation credentials, jobs, failure notifications and cost limits;
- One documented rehearsal using sample or approved test data: example report, analyst review, a written improvement decision and a mock ticket handoff.

After PUBLIC, the owner verifies actual metric access and records the first usable live baseline and a completed reporting cycle before declaring production PDCA operational. Use approved manual observations as a baseline for measures they can support. Record inaccessible dashboard metrics as unavailable. Until the required setup, rehearsal and live reporting cycle are documented, mark **NOT CONFIGURED** and do not imply that Claude runs unattended, has access to Roblox analytics, or can send immediate alerts. The human operator must perform reviews manually until an authorized scheduled workflow has been verified. Record missing metrics as unavailable rather than fabricating zeros.

## Operating cadence and accountabilities
**Daily, initial 14 days after release:** Assigned human checks accessible error/safety data and, if available, asks Claude to analyze a shared sanitized report. Escalate critical issues through an agreed real-world contact path; Claude alone cannot monitor or alert without connected, verified automation. Automated notification is a *future option* requiring a supported source, credentials, approval and verified schedule.
**Weekly (30-minute review):** Claude assembles baseline-versus-current scorecard with cohort size, observation window, uncertainty and top 3 bottlenecks. Codex checks event correctness, denominator definitions, regressions and experimental implementation. Grok may critique game fun/UX patterns from sanitized aggregates and observations, not actual identities.
**Monthly:** compare acquisition, D1/D7 retention, match completion, replay, portal CTR, parent trials and enrollments; examine the actual business trend, competitor changes and qualitative kid/parent feedback. Owner approves a roadmap, budget and next experiment.
**Quarterly:** decide whether to scale, pivot, freeze or stop a feature based on evidence, maintenance cost, safety and trial acquisition impact.

## Strict PDCA for each change
1. **PLAN:** Name 1 bottleneck and a single falsifiable hypothesis, baseline, primary/guardrail metrics, observation period and segment eligibility. Example: clearer FightReady prompt may improve first-match completion without increasing exits/crashes. No made-up baseline or uplift.
2. **DO:** Owner approves one feature branch and PR; Claude implements; Codex independently reviews; Roblox Studio MCP tests available scenarios; human checks multi-client/mobile and fun. G1/G1b freezes unchanged unless formally revised.
3. **CHECK:** Compare like-for-like time windows/cohorts, denominators and releases; label causation as uncertain unless valid randomized assignment exists. For A/B, check eligible traffic and privacy policy first; with low traffic prefer sequential usability tests and explicit confounding caveats.
4. **ACT:** Owner chooses keep / iterate / revert / hold; log decision with observed numbers and links. Keep known-good rollback path. Do not automatically deploy, merge, change audience/rating, or alter payment/ads.

## Example dashboard specification (not yet configured)
Weekly view: game DAU, average session duration, D1/D7 retention (mature cohorts), onboarding/fight completion/rematch ratios if implemented, crash/error count, browser card CTR, parent trial bookings, trial attendance, new memberships. Every chart needs source, interval, denominator, sample count and missing-data marker. Show release annotations so before/after can be interpreted carefully.

## First 30 days after launch (relative to actual approved release)
- Pre-release: establish metric dictionary; confirm available Creator Hub permissions; rehearse reporting with sample or approved test data and record QA; review child safety; enable *only* sanctioned telemetry.
- Days 1–7: watch performance and safety daily; confirm live metric access, start collecting the baseline, and gather first completion/replay signals where measurable; run guardian-approved usability sessions.
- Days 8–14: evaluate mature D1 cohorts; prioritize one friction improvement; no multiple simultaneous feature changes that prevent attribution.
- Days 15–30: check D7 only for matured cohorts, compare after improvement, draft next experiment; review parent booking metrics only from parent-directed channels.
- Do not promise numerical lift or a fixed dashboard access level.

## Sources (verify again at implementation)
- Official analytics overview https://create.roblox.com/docs/production/analytics/analytics-dashboard
- Official acquisition https://create.roblox.com/docs/production/analytics/acquisition
- Official engagement https://create.roblox.com/docs/production/analytics/engagement
- Official retention https://create.roblox.com/docs/production/analytics/retention
- Official custom events https://create.roblox.com/docs/production/analytics/custom-events
- Official event types https://create.roblox.com/docs/production/analytics/event-types

## Change control
This document alone does **not** connect any production analytics service, install events, create scheduled jobs, expose the PRIVATE experience, access customer records or deploy. Further repository/code/API work is a separately approved feature PR. Existing max-two-AI concurrency, human G4 acceptance, main merge and PUBLIC authorization remain mandatory.
