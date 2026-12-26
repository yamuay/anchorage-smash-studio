# GODS-UNIQUE-001 A1 Codex レビュー（2026-12-26）

- 対象: `git diff origin/main...76acf52`（head 76acf52f）
- 道具: `scripts/run-codex-review.ps1`（read-only・ephemeral）。結果ファイル sha256 617b6bb1…54d7（PC の一時フォルダ）。Codex 1/10 回
- 見る所: TownGodsService の KIT_DEFS・putKitLook・lazyLookLoop のサーバーの守り、TownGiants の LAZY、GodRoster・GodBodies と生成・チェックのスクリプト、今の 10 柱と名簿 OFF の時の後退、9〜12 歳の安全
- 判定: **FAIL**（P0 0・P1 0・P2 2）

## 原文

FAIL

- P2 — src/client/TownGiants.luau:815 — A late template leaves the god in its clay fallback for the rest of the encounter. Reproduction: Keep a kit god within 2,600 studs, delay its template for over 15 seconds, then let it replicate. The fallback stays in `looks` until the god leaves `FAR` or the node disappears. Suggested fix: Retry nearby fallback looks when the template becomes complete, then replace the fallback and destroy its parts.
- P2 — scripts/gen-god-bodies.py:35 — Both CI checks can pass with a missing kit body, silently reducing the enabled roster. Reproduction: Remove one kit ID from `uploaded.json`, regenerate `GodBodies.json`, then run both checks. The generator iterates only uploaded IDs, and `check-gods-unique.py:78` checks only `god_specs.json`. `TownGodsService.luau:1334` skips the missing god. Suggested fix: When the roster is enabled, require every kit ID to have a generated body with all 15 joints.

No findings in server authority, KEEP cleanup, node removal during builds, the existing 10 gods, the disabled roster path, or player-facing text.

PASS — Static data checks found 116 unique roster IDs, 106 distinct kit model IDs, and 15 joints per kit. The roster uses 80 distinct spawn references. Several gods share a district or landmark within the checker’s limits.

NOT RUN — Python checks (`python` and `py` unavailable), Studio MCP, Local Server with 8+ players, and physical-device tests. Runtime cost and uploaded model appearance, including weapons or frightening imagery, remain unverified.