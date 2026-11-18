---
作成日時: 2026-11-18 11:25
更新日時: 2026-11-18 11:30
リビジョン番号: 2
タグ: [Roblox, Playtest, MCP, anchorage-smash-studio]
---

# Studio Play レビュー（Roblox Studio MCP）

> 📅 作成日時: 2026-11-18 11:25 ｜ 🔄 更新日時: 2026-11-18 11:30 ｜ 🏷 リビジョン: 2

**実施**: Cursor ＋ `project-0-obsidian-Roblox_Studio` MCP（**Edit→Play**・Client/Server `execute_luau`・`screen_capture`）。  
**プレイス**: `placeId: 99163873058291`（**SMASH STUDIO**・Rojo 同期済み）。  
**前提**: API Services OFF（DataStore 警告 1 回）。**スマホ実機・2 人入場は未実施**（MCP の限界）。

## 📋 対象

`progress.md`「Play で見る項目」#1〜5 のうち、MCP で自動化できた範囲。

## ✅ 結果サマリ

| # | 項目 | 結果 | 根拠 |
|---|---|---|---|
| 1 | スポーン・ロビー UI | **PASS** | `SmashGui` 有効。下部 4 ボタン・チュートリアル「はじめての にゅうじょう」。`screen_capture` play_review_1 |
| 2 | パワーバッグ | **PASS（§8-2 人間承認）** | `goBag` 後距離 6.5 studs。キック 5 回で **12 点**（約 0.85s 間隔＝0.8s CD 想定どおり）。人間: **0.8 秒クールダウンでよい** |
| 3 | シャドー 9 周 | **PASS** | Client Remote で 9 ステップ完走 **94.3 秒**（おてほん後すぐ正解ペース）。完了 UI「かっこいい！」。**60 秒未満なし** |
| 4 | ロッカー・入場 | **未実施** | 入場モーダル表示のみ確認。2 択・並列は UI クリック系が必要 |
| 5 | 安全・通報案内 | **PASS（FR-4.3 部分）** | DataStore OFF 警告 1 回。MCP 再 Play: `REPORT_*` 同期・HUD「とうほう」ボタンあり。看板は 3D 目視推奨。Creator Dashboard 説明は未

## 🔍 Output ログ

- `[SmashStudio] サーバー起動` — 起動 OK
- `StudioAccessToApisNotAllowed` / `[PlayerData] 保存データを読めません` — **1 回のみ**（B-2 想定どおり即フォールバック）
- `ContentId: rbxassetid://203785492` ×3 — Asset type mismatch（**repo 内に ID なし**。アバター／エンジン側の可能性。**要確認**）

## 📊 シャドー所要（MCP・「早押し正解」ペース）

| 指標 | 値 | 解釈 |
|---|---|---|
| 計測 | **94.3 秒** | 9 ステップ・`MIN_STEP_SECONDS=7` 遵守下の実測 |
| 普通の子ども想定 | 体感 **約 95〜120 秒** 帯 | 読み・迷いで +10〜30 秒あり得る。案 A のまま **許容** |
| 完了 UI | `かっこいい！` | FR-2A.2 手前まで OK |

## ⚠️ 未検証（人間推奨）

- モバイル **TouchEnabled** ボタン位置（66%）
- 入場シーン完走・FR-5.10 2 択・並列 4 人
- `rojo build`（CLI）
- DataStore ON 時の退出・再入室保存
- 203785492 の発生元（Play 中エモート／アニメを触ったか）

## 💡 結論

**G2 相当の「Studio で一度動く」は MCP で達成。** blocker 級のクラッシュ・無限待ちなし。次は **人間が入場完走＋スマホ 1 台**で G3 Play 署名。

> 次のステップ → `feature_list` の `passes: true` は人間が #4・#5 実機確認後に付与