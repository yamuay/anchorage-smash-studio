# ANCHORAGE SMASH STUDIO — Market research & market-response playbook
Updated: 2026-11-22. Research baseline only; **not** proof of product-market fit. Read alongside `HANDOFF.md`, `docs/SPEC.md`, `docs/AI_TEAM_WORKFLOW.md`, and OpenClaw portal documentation.

## Business outcome and research questions
Goal 1: Free game accessible globally, with a fun and age-appropriate 9–12-year-old experience. Goal 2: Build awareness of ANCHORAGE with its browser game portal and Roblox title. Goal 3: Through **parent-directed, external** channels, increase trials and memberships at four Fukuoka gyms. These are separate funnels, and individual children must not be traced across services.

Research **before large feature decisions** and **monthly after launch**:
1. What do players of age 9–12 enjoy in Roblox brawler / battleground / party-PvP titles? How do they learn controls, invite friends and replay?
2. What does the public competitor landscape show about first-30-second onboarding, 3-minute fights, rematches, mobile HUD and non-pay-to-win cosmetics?
3. Which Japanese-language and global discovery channels can actually reach the target audience while respecting children's advertising restrictions?
4. What makes a parent interested in supervised, beginner-friendly real-world kickboxing? What are the risks and differentiators versus other children's activities?
5. What can our own anonymized game, browser portal and parent-booking data truly measure?

## Public evidence baseline (source and date)
| Claim | Evidence | Qualification |
|---|---|---|
| Roblox has global reach | Roblox Q3 2026 shareholder letter (Oct 29, 2026): 138 million DAU in Q3, nearly 34 billion engaged hours | Platform totals, **not** 9–12-year-old / Japanese / combat-game audience; audience growth does not establish demand for this title |
| Child audience exists and age safety matters | Roblox Q3 2026 letter: among age-checked users in seven days ending Sep 30, 34% under 13, 37% aged 13–17, 29% over 18 | Distribution within age-checked users only; not all Roblox players |
| Japan schoolchild Roblox traction | Gemutore elementary school survey June 2026 (n=367): Roblox 12.7%, Minecraft 31.8% listed as game played most | Small self-reported sample, not national incidence or purchase intent |
| Battle/action preference in selected users | newgame survey (responses 1,015; Nov 24 2025–Aug 9 2026) reports battle/action as top genre | Convenience sample from people browsing Roblox articles; cannot generalize to all pupils |
| Real-world trial funnel feasibility | ANCHORAGE public FAQ already describes web/phone trial reservations; local children's combat-gym competitors also promote trial classes | Confirm current opening, kids schedules, pricing and capacity directly before launching events |
| Child marketing compliance is binding | Roblox Advertising Standards updated Oct 22, 2026; age and promotion rules apply | Recheck official rules before any external links, brand placements or real-world-reward campaigns |

Sources:
- Roblox Q3 2026 SEC earnings release: https://www.sec.gov/Archives/edgar/data/1315098/000162828026068235/ex991-q32026earningsshar.htm
- Roblox Q3 shareholder letter: https://s27.q4cdn.com/984876518/files/content_files/Q3-2026-Earnings-Shareholder-Letter.pdf
- Japanese schoolchildren poll summary: https://ninpatentswatch.com/2026/07/09/most-played-games-by-japanese-schoolchildren-2026/
- newgame survey: https://prtimes.jp/main/html/rd/p/000000008.000157985.html
- Roblox advertising rules: https://en.help.roblox.com/hc/en-us/articles/13722260778260-Advertising-Standards
- ANCHORAGE FAQ: https://www.anchorage.asia/faq/

## Competitive scan (repeat before decisions)
Log at least 5 current, live Roblox combat/party titles and 3 mobile-friendly browser games; record actual date checked, source URL, description, disclosed age rating, play loop, first-fight time, combat inputs, social appeal, replay reason, monetization, mobile support, public rating/concurrent players **where legitimately visible**, and applicability. Names and metrics require current verification. Do not infer audience age, revenue or conversion from concurrent player counts. Review both successful and unsuccessful discoverable titles, not only winners. Do not imitate proprietary character designs, sounds or the Super Smash Bros. trade dress.

## Initial differentiated hypotheses (not established facts)
H1 — Real gym-inspired 3D ring makes the experience memorable, but visually busy detail could obscure playable space. A/B test simpler camera guidance and clear boundaries against baseline.
H2 — Short, readable punches/kicks/knockbacks plus easy rematch produce more repeat rounds than additional mechanics. Test a UX polish variant without changing frozen combat values.
H3 — A parent-and-child offline game + pad-work event may outperform a regular introductory gym visit on trial intent in Fukuoka. Test on a small cohort with parent opt-in, not through child-targeted in-game solicitation.

## Measurement plan
**Global game:** eligible impressions (if platform provides them), game starts, first fight completion, second match start, session length, day-1/day-7 returning players; segmented only where compliant and sufficiently aggregated. Clarify metric definitions and sampling bias.
**Browser portal (OpenClaw):** anonymous page views, click-through to Roblox title, device-category totals, and returning aggregate visits where permissible. Do not claim individual Roblox referrals can be matched to specific users.
**Parent funnel (Fukuoka):** parent-facing page visits by UTM channel, voluntary trial bookings, show-ups, enrollments, enrollment / attendee conversion, CAC; collect only necessary parent contact data with consent.
**Human research:** 5–10 guardian-approved elementary-age players for a first usability round (not statistical proof); observe first action, confusion moments, completion, whether they voluntarily request another match. Follow with a larger 15–30 participant qualitative/quant test if direction is promising. Avoid collecting child names/account handles/screens or personal profiles unless necessary and consented. Parent interviews for trust, schedule, perceived safety and value.
**Example evaluation gates (provisional, owner to adjust):** target 80% first-fight completion in the small usability sample; parent trial page click-through, bookings and enrollment against current baseline rather than invented norms; stop or redesign if safety or age eligibility fails.

## Production iteration
The post-launch operating procedure is `docs/POST_RELEASE_PDCA.md`. Use Roblox Creator Hub native acquisition, engagement and retention metrics where accessible, and privacy-reviewed event funnels only when separately approved. Compare game replay/retention to browser-game discovery and Fukuoka parent booking/enrollment as **different aggregate measurement systems**. Every improvement proposal needs a baseline, hypothesis, success and safety guardrails, implementation/rollback plan and owner decision. Do not infer cross-platform user journeys.

## Monthly market-response meeting
Claude assembles a 1-page dated evidence brief: platform/competitor changes, real playtest observations, portal engagement, parent booking outcomes, uncertainty and top 3 actions. Grok critiques narrative/game concepts only if needed, using public or approved data. Codex validates metric definitions, instrumentation safety and implementation feasibility. Owner decides continue/pivot/stop. Record decisions; keep scope change and frozen-spec amendment separate.

## Constraints and first next actions
- Game remains FREE; no advertising, in-game external booking links, child-specific cross-platform tracking or real-world-visit-for-digital-item rewards by default.
- Verify current public policy and age eligibility before enabling real-world promotions.
- Start with 5 comparable games and 5–10 child playtests; choose one measurable improvement instead of a broad redesign.
- No actual ANCHORAGE player telemetry or Fukuoka trial conversion was retrieved in this research pass. Treat business impact as **unvalidated** until first-party measurements are available.
- **Do not** auto-publish, auto-merge, change G1/G1b, or switch `passes:true`. Existing human acceptance gates remain.
