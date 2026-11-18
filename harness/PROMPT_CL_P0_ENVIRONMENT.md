# Claude Code 用プロンプト — P0 環境アート（コピペ用）

ワークスペース: `c:\Users\aston\cursor\anchorage-smash-studio`

---

```text
あなたは anchorage-smash-studio の「実装担当（P0 環境アート）」です。
要件は凍結済み（G1）。今回のチケットは **feature_list id = P0-ENV-001** のみ。

## 最初に読む（必須）

- docs/P0_ENVIRONMENT_ART.md（本タスクの設計正本・受入 AC）
- HANDOFF.md、progress.md、docs/SPEC.md §8（座標は変えない）
- src/server/WorldBuilder.luau、src/shared/Config.luau
- review_feedback/latest.json（overall: pass。blocker 対応済み）

## 編集してよい

- src/server/EnvironmentLighting.luau（新規）
- src/server/LobbyShell.luau（新規）
- src/server/WorldBuilder.luau（P0 に必要な呼び出し・invisibleWall 置換・buildStage 灯のみ）
- src/shared/Config.luau（Config.LIGHTING 追加のみ。BAG/SHADOW/WORLD の数値は触らない）
- default.project.json（新規 server モジュールがあれば）
- progress.md（完了追記のみ）

## 触らない

- Obsidian Vault
- BagGame・ShadowStudio・PlayerData・クライアント UI 一式
- Config.WORLD / ゲート座標 / ProximityPrompt の距離
- docs/SPEC.md
- feature_list.json の passes（すべて false のまま）
- HttpService・課金・外部 URL

## ゴール（docs/P0_ENVIRONMENT_ART.md どおり）

1. LightingStyle **Realistic**、EnvironmentDiffuse/SpecularScale = 1、明るい Ambient
2. Lighting に **Atmosphere**（薄い・明るい。ダンジョン調禁止）
3. **天井＋不透明壁**でロビーを室内化（現 invisibleWall の外寸を維持）
4. ロビー床 **Rubber または Concrete**（色は Config.COLORS.floor）
5. ロビー **SpotLight 最大 8 灯**（スポーン・受付・シャドー・バッグ付近）
6. buildStage の **Neon 球を弱める**（SurfaceLight または低 Brightness）

## 実装ルール

- ロジックは server のみ。ゲーム状態・スコアは変更しない
- 文言・道場表記ルールは既存どおり
- WorldBuilder を分割し、EnvironmentLighting / LobbyShell に責務を逃がす
- Luau 型・既存 mk() パターンに合わせる。大規模リファクタ禁止

## 完了時

1. progress.md 冒頭にセクション: **id P0-ENV-001・変更ファイル・Play #1〜3 再確認項目**
2. 人間向け Studio 手順 5 行（rojo serve → Connect → F5 → 天井/明るさ/床）
3. やらなかったこと（P1 Mesh 等）を 1 行

Studio Play・rojo build はこの環境でできなくてもよい。人間が確認する。
```

---

正本の設計詳細は `docs/P0_ENVIRONMENT_ART.md`。