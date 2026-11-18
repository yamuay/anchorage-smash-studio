# Cursor C-2 レビュー — AST-MAT-001

> reviewed_at: 2026-11-18T17:55+09:00  
> feature_id: **AST-MAT-001**  
> overall: **pass**（blocker 0・人間ゲート 1 件 major）

## サマリー

Claude の AST-MAT-001 は **Git/Rojo 側の受入を満たす**。CC0 テクスチャ 4 セット・`manifest.json`・`MaterialCatalog.luau`・`rojo build` OK。**Studio 上の MaterialVariant 作成は未実施**（設計どおり人間手順 or 次セッション）。

## 七観点

| # | 結果 |
|---|------|
| 憲章 | pass |
| サーバー権威 | pass（本 id は素材のみ） |
| 秘密・HttpService | pass |
| UI 文言 | pass |
| セッション長 | pass |
| feature 対応 | pass |
| Rojo | pass（exit 0） |

## 素材観点 A1〜A7

| id | 結果 |
|----|------|
| A2 商標 | pass |
| A3 出典 | pass |
| A4 性能 | pass |
| A5 Toolbox | pass |
| A1/A6/A7 | n/a（MAT-001 スコープ外） |

## Major（人間）

`progress.md` の **SurfaceAppearance 手順 5 行**に従い、MaterialService に 4 MaterialVariant を作成・目視確認後、必要なら `passes: true`（**人間のみ**）。

## 次セッション

**AST-LIT-201**（LobbyShell / EnvironmentLighting と `MaterialCatalog` 突合）— Claude CL-ASSET ブロックを使用。