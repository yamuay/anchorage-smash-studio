# Cursor C-2 — 素材バッチ現状レビュー（2026-11-18 夜）

> feature_id: **AST-MAT-001** / **002** / **LIT-201** / **MESH-101** / **102**（Claude 連続実施）  
> overall: **fail**（blocker 0・**major 4**・次工程ブロック 2 件）  
> `passes: true` は付けていない

## 現状サマリー

| id | Git/Studio | 判定 |
|----|------------|------|
| AST-MAT-001 | テクスチャ・manifest・MaterialService 4 variant・rbxassetid | **ほぼ完了**（人間の目視・passes は人間） |
| AST-MAT-002 | ブランド PNG 3 種・アップロード済・Decal 未配置 | **資産のみ OK** |
| AST-LIT-201 | LobbyShell 壁・天井に `GymConcreteWall`・床は従来 Rubber+Color | **部分完了**（AC・Play 未確認） |
| AST-MESH-101/102 | FBX 3 ファイル・manifest 636 tris | **Studio 未取込** |
| AST-STU-201 | ReplicatedStorage.Assets.GymLobby **なし** | **未着手**（依存） |

MCP: `studio_id` **`96aa49cd-aa34-495e-bcfe-030715901f50`**・Edit。MaterialService に Gym* 4 件確認済。

## 七観点

| 観点 | 結果 | 根拠 |
|------|------|------|
| 憲章 | pass | 商標・ロゴなし（A2・decals/manifest） |
| サーバー権威 | pass | 素材 id のみ Luau 変更は LobbyShell 見た目 |
| HttpService/秘密 | pass | grep 対象外変更なし |
| UI 文言 | pass | 本バッチ対象外 |
| セッション長 | pass | 対象外 |
| feature 対応 | **major** | 1 セッション 3 id 超過（progress 自認） |
| Rojo build | pass | exit 0 |

## 素材観点

| id | 結果 | 証拠 |
|----|------|------|
| A1 写経 | **major** | MESH notes: 壁厚 0.56m vs 48 の 0.18m・黄壁 x 切詰め・Back wall はみ出し。人間が 48_ 追随 or 承認要 |
| A2 商標 | pass | |
| A3 出典 | pass | MAT CC0・002 自作 CC0 |
| A4 性能 | pass | 636 tris・1K テクスチャ |
| A5 Toolbox | pass | 自前 FBX |
| A6 分離 | pass | manifest collision=separate |
| A7 | n/a | SMASH 未着手 |

## Major 一覧

1. **FBX 取り込みブロック** — Open Cloud が `assets/meshes/st_a/` 外ディレクトリ拒否。→ Assistant Settings MCP Permissions で `anchorage-smash-studio/assets` 承認、または 3D Importer 手動。**STU-201 前提**（owner: human）
2. **48_ 寸法の食い違い** — progress 記載 4 点。Vault `48_` リビジョン or モデル修正（owner: human/Cursor 設計）
3. **AST-LIT 未完了** — ロビー床は `GymRubberFloor` 非適用（明るさ方針・妥当）。**Play #1〜3・P0 AC 未再確認**（owner: human）
4. **ハーネス逸脱** — 1 セッション 1 id を破った。以降は id 単位に戻す（owner: claude 運用）

## Minor

- `manifest.json` に `decals[]`・`roblox_asset_ids` 追加。**`docs/MANIFEST_SCHEMA.md` 未更新**（Cursor が schema v1.1 追記推奨）
- `HANDOFF` の `studio_id` を Cursor が **96aa49cd-…** に更新済
- `rbxassetid://203785492` ContentId エラー未調査（既知）

## 人間の次アクション（優先順）

1. Studio: P0 AC チェックリスト（progress AST-LIT 節）を Play で確認
2. MCP 権限 or 手動で FBX 3 本インポート → MeshPart `CanCollide=false`
3. 48_ と壁厚・黄壁・奥壁はみ出しを **承認 or 48 追記**
4. OK なら **AST-MAT-001** のみ `passes: true`（MaterialVariant 目視後）

## Claude 差戻し（CL-2）

今回 **コード差戻し必須なし**。ブロック解除後:

1. **AST-STU-201** のみ（GymLobby Model）
2. **AST-INT-201**（Loader + Collider）

`handoff_to_claude`: （空 — 人間ゲート優先）