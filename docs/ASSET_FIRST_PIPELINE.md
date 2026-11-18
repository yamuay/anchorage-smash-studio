# Asset-first pipeline — ANCHORAGE SMASH STUDIO

Vault 正本:  
`obsidian/プロジェクト/アンカレ・マーケティング/ワールド/アンカレ・スマブラ/要件_設計/49_素材起点_アンカレ・スマブラ実装設計.md`

環境: `docs/ENV_SETUP.md`  
Manifest: `assets/manifest.json` + `docs/MANIFEST_SCHEMA.md`

## Order of work

| 順 | feature id | 成果物 |
|----|------------|--------|
| 1 | AST-MAT-001 | textures + manifest material_variants |
| 2 | AST-MAT-002 | ブランド色 Decal（任意） |
| 3 | AST-LIT-201 | 照明・LobbyShell（P0 吸収・コード既存） |
| 4 | AST-MESH-101/102 | FBX |
| 5 | AST-STU-201 | `ReplicatedStorage.Assets.GymLobby` |
| 6 | AST-INT-201 | Collider + Loader |
| 7 | P1-SMASH-001〜004 | Luau 対戦 M1 |
| 8 | AST-MESH-301 → INT-301 | ST-B |
| 9 | P1-SMASH-005 | ST-B ゲート |

## MaterialVariant 名（Claude が AST-MAT-001 で確定）

| roblox_name | 用途 | feature |
|-------------|------|---------|
| `GymRubberFloor` | ジムマット | AST-MAT-001 |
| `GymConcreteWall` | 腰壁・柱 | AST-MAT-001 |
| `GymWoodLobby` | ロビー木床 | AST-MAT-001 |
| `GymMetalTrim` | リング金具 | AST-MAT-001 |

## Review (Cursor C-2)

- `review_feedback/schema.json` — `asset_checks` A1〜A7
- G3 SMASH M1: **AST-STU-201** 必須

## Studio MCP（接続確認 2026-11-18）

| 項目 | 値 |
|------|-----|
| `studio_id` | `59288f4a-bf7f-4407-805f-8b807b4bd882` |
| placeId | 99163873058291 |

Vault: `調査/06_Roblox_Studio_MCP_Cursor設定.md` — AST ごとの推奨ツール。

## Claude entry

`harness/PROMPT_CL_ASSET_ST_A.md` — **AST-MAT-001** から。