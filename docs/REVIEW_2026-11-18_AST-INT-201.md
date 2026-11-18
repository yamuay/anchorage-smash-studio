# Cursor C-2 — 素材トラック再レビュー（AST-INT-201 完了後）

> reviewed_at: **2026-11-18 20:20 JST**  
> overall: **pass**（blocker **0**・major **3**＝いずれも**人間 Play / 実測**）  
> `passes: true` は付けていない

## 対象 id（凍結順）

| id | 判定 | 根拠 |
|----|------|------|
| AST-MAT-001 | 実装完了（人間 passes 待ち） | MaterialService Gym* 4・manifest・`MaterialCatalog.luau` |
| AST-MAT-002 | 資産 OK（Decal 未配置） | brand PNG 3・manifest `decals[]` |
| AST-LIT-201 | 部分完了 | LobbyShell 壁・天井 `GymConcreteWall`・床は明るさ方針で非適用 |
| AST-MESH-101/102 | **完了** | FBX・Open Cloud revision 3・636 tris |
| AST-STU-201 | **完了** | `ReplicatedStorage.Assets.GymLobby`・37 MeshPart・`build_gymlobby.luau` |
| AST-INT-201 | **完了（コード）** | `GymLobbyLoader`・`StageColliderBuilder`・`WORLD_CLUSTER.ENABLED` スイッチ |

前回レビュー（`REVIEW_2026-11-18_ASTバッチ.md`）の **FBX 未取込・GymLobby なし・A1 未承認** は解消。

## Studio MCP 検証（Edit）

| 項目 | 値 |
|------|-----|
| studio_id | **`cdd89aa2-7eaf-4f35-8ec5-d1812d53fa73`**（再起動ごとに変わる） |
| MaterialService | GymRubberFloor / GymConcreteWall / GymWoodLobby / GymMetalTrim |
| GymLobby | Ring 19・Pillars 4・GlassShell 14・**meshParts 37**・`badCollide []` |
| 対戦床 | Size **18.75** studs 四方（5.25m 換算一致） |

Claude 記載の Play ON 検証（壁当たり・ClusterSpawn・対戦床上面 y）は progress に残しており、Cursor は **Edit モードの構造確認**まで実施。

## 七観点

| 観点 | 結果 | 根拠 |
|------|------|------|
| 憲章 | pass | A2・児童向けコメント・暴力/課金なし |
| サーバー権威 | pass | スコア等は未変更。Collider は見た目分離のみ |
| HttpService/秘密 | pass | `src/**` に秘密 API 追加なし |
| UI 文言 | pass | 本バッチ対象外 |
| セッション長 | pass | Config 凍結値維持 |
| feature 対応 | pass | `feature_list` 依存順どおり INT-201 までコード存在 |
| Rojo build | pass | exit 0（2026-11-18 20:17 再確認） |

## 素材観点 A1〜A7

| id | 結果 | 証拠 |
|----|------|------|
| A1 | **pass** | 人間 2026-11-18 3 点承認・座標規則 `(-x,y,z)/0.28`・Vault `48_` rev3 |
| A2 | pass | |
| A3 | pass | |
| A4 | pass | |
| A5 | pass | |
| A6 | pass | Studio + `StageColliderBuilder` |
| A7 | n/a | P1-SMASH 未着手 |

## 設計上の妥当性（INT-201）

- **`Config.WORLD` 不変更**・`WORLD_CLUSTER.ENABLED` 既定 **false** → 土曜デモ向けに旧ロビー単体が維持される方針は妥当。
- GymLobby テンプレートは **Rojo 外（rbxl / Assets）**。`GymLobbyLoader` の `warn` は運用上明確。
- コライダー寸法は **MeshPart から読む**（二重管理回避）。対戦床 5% ずれ `warn` は A1 監視として妥当。

## Major（コード差戻し不要・人間ゲート）

1. **人間 Play** — progress の INT-201 / STU-201「5 項目」・OFF/ON 両方。
2. **AST-LIT** — P0 AC・Play #1〜3 再確認が progress に未記録。
3. **モンコン台** — `MONGKHON_STAND_M` 仮置き。48 の未計測 TODO 継続。

## Minor / Nit

- `MANIFEST_SCHEMA.md` と `decals[]` の同期（Cursor 追記予定）
- 1 セッション複数 id（運用）
- 右ガラス Z-Window（P1-SMASH-005）
- clusterControl スクショ未実施

## 次の一手

| 担当 | 作業 |
|------|------|
| 人間 | Play 確認後、該当 `feature_list` id にのみ `passes: true` |
| Claude | **P1-SMASH-001**（1 id）。`ENABLED` は人間指示まで false |
| Cursor | Vault 48 差分追記済・HANDOFF `studio_id` 更新 |

> 次のステップ → `harness/PROMPT_CL_*.md`（P1-SMASH-001）｜`review_feedback/latest.json`