# 環境構築 — IMPLEMENTATION_READY（G2）

> 素材起点実装（AST-* → P1-SMASH-*）に入る前のチェックリスト。2026-11-18 時点。

## 1. リポジトリ

| 項目 | 状態 | 手順 |
|------|------|------|
| クローン | 済 | `c:\Users\aston\cursor\anchorage-smash-studio` |
| Rojo | **7.7.1** 利用可 | `C:\Users\aston\tools\rojo\rojo.exe serve`（`progress.md` 参照） |
| `rojo build` | **PASS** | `rojo build default.project.json -o %TEMP%\smash-build.rbxl` |
| `assets/` | 初期化済 | `manifest.json`・`textures/gym/`・`meshes/st_a|st_b/` |

## 2. Roblox Studio

| 項目 | 値 |
|------|-----|
| Place ID | **99163873058291** |
| Universe ID | **10777313547** |
| 体験名 | SMASH STUDIO |
| Rojo | プラグインで **Connect** 後 F5 Play |
| Studio MCP | **`.cursor/mcp.json`** の `Roblox_Studio`。Vault `調査/06_Roblox_Studio_MCP_Cursor設定.md`。`studio_id` → `HANDOFF.md` |

## 3. Cursor（レビュー）

| MCP | 用途 |
|-----|------|
| `Roblox_Studio` | 読取: `script_read` / `search_game_tree` |
| `clusterControl` | ST-A/B 写経スクショ照合 |
| `blender` | AST-MESH レビュー時（Poly Haven ON） |

Blender MCP 設定: Vault `調査/04_Blender_MCP_Cursor設定.md` — Blender **N** → **Connect to MCP server**。

## 4. Claude Code（実装）

| 読む順 | ファイル |
|--------|----------|
| 1 | `HANDOFF.md` |
| 2 | `docs/ASSET_FIRST_PIPELINE.md`・`docs/MANIFEST_SCHEMA.md` |
| 3 | Vault `49_素材起点_アンカレ・スマブラ実装設計.md` |
| 4 | `harness/PROMPT_CL_ASSET_ST_A.md` — **AST-MAT-001** から |

編集可: `src/**`・`assets/**`・`default.project.json`・`progress.md`

## 5. G2 ゲート（人間）

- [x] `rojo serve` + Studio Connect で起動
- [x] MCP Play 記録あり（`docs/PLAYTEST_MCP_*.md`）
- [x] `HANDOFF.md` に `studio_id` 記入（`59288f4a-bf7f-4407-805f-8b807b4bd882`）
- [ ] 次 Claude セッション: **AST-MAT-001**（素材）。SMASH は **AST-INT-201** 後

## 6. やらないこと（凍結）

- `Config.WORLD` の無承認変更
- 48 ランドマーク以外の追加
- `passes: true` を AI が単独で付ける