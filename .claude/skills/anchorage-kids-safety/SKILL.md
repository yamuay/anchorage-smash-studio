---
name: anchorage-kids-safety
description: Child-safety rules (players aged 9-12) for ANCHORAGE SMASH STUDIO. Use whenever adding or changing UI text, HUD, chat, social features, rewards, saving, sounds, effects, assets, links or anything a player sees or hears.
---

# Kids safety check (ANCHORAGE SMASH STUDIO)

The source of truth is `docs/SAFETY_MATRIX.md` (and `docs/SPEC.md`, `docs/PUBLISH_CHECKLIST.md`). Read the matrix row for anything you touch. This skill is a reminder, not a replacement; if it and the matrix differ, the matrix wins. Verdicts in the matrix are written by the human; never mark a row PASS yourself.

## Hard rules (refuse or stop and ask the owner)
- **No monetization**: no Robux, Developer Products, Game Passes, gacha, battle pass, premium perks, ads. Cosmetics (Loadout) never change stats, score or win rate.
- **No free chat or voice**: TextChat stays disabled or fixed phrases only (`src/server/SafetyService.luau`). Anything other players can see is fixed/preset (emotes, preset text).
- **No way to contact other players** outside fixed emotes. No friend-invite flows that expose identities beyond Roblox defaults without owner approval.
- **No personal data**: never ask for or store real name, school, SNS ID, age, location. DataStore keys are `UserId` only.
- **No external communication**: no `HttpService` (MVP). No URLs, QR codes or sign-up buttons on child-facing screens. Parent-facing info only through approved signage after legal check.
- **No child tracking / analytics events** unless owner-approved and privacy-reviewed.
- **Violence**: no blood, KO/death animation, realistic fight footage style, weapons. Hits give non-lethal feedback (sound, particles, UI).
- **No fear or pressure**: no dark confinement, insulting NPCs, hostile crowds. No loss on failure, no long lockouts, no login streaks, no time-limited rewards, no "you lose out if you quit".
- **Rankings**: no public ranking of low performers; self-comparison first.
- **Session breaks**: rounds 2-4 min, sessions 8-15 min; "play again" and "leave" shown with equal weight.
- **Original IP only**: no Nintendo or other third-party characters, names, logos, music, levels or look. Assets need license evidence in `assets/manifest.json`.
- **Health claims**: never promise diagnosis, treatment or fitness results.
- Never set the experience PUBLIC, change Audience/age rating, or enable purchases. Owner only.

## Wording rules for in-game text
- Write kanji taught up to grade 5 (学年別漢字配当表 grades 1-5) as kanji; write grade 6+ kanji in hiragana (owner 2026-11-23). Short, natural sentences a child understands. Run `python scripts/check-kids-kanji.py`.
- Say **スタジオ**, never 道場.
- Never show "AI", "ChatGPT" or model names to members/players.
- Touch-first: text and buttons readable on a phone in landscape.
- **Every new player-visible text ships in all 9 languages** (owner 2026-12-25: 「今後も追加する機能は多言語対応するようにして」): when you add or change Japanese text a player can see (Luau strings, `"text"` in `src/shared/*.json`, signs, ProximityPrompt), add the same row to `i18n/*.json` with `en`, `ko`, `zh-cn`, `zh-tw`, `th`, `id`, `vi`, `es`, `pt` in easy words for a 5th grader, then run `python scripts/i18n.py` and `python scripts/i18n.py --check --strict` (CI fails on any missing language). Developer-only logs and staff Slack text are exempt.

## How to apply
1. Before editing, list which matrix rows your change touches.
2. After editing, grep your diff for: `HttpService`, `MarketplaceService`, `ProductId`, `GamePass`, `TextChatService`, `http`, `www.`, `道場`, `AI`.
3. In your report, add a "Safety" line per touched row: unchanged / changed (why) / needs human check. Mark Studio-only checks as such; phone and multi-player checks stay UNVERIFIED until a human does them.
