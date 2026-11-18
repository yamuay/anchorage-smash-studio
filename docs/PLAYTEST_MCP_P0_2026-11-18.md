---
作成日時: 2026-11-18 12:50
更新日時: 2026-11-18 12:50
リビジョン番号: 1
タグ: [Roblox, Playtest, MCP, P0-ENV-001]
---

# P0-ENV-001 Studio Play レビュー（Roblox Studio MCP）

> 📅 作成日時: 2026-11-18 12:50 ｜ 🔄 更新日時: 2026-11-18 12:50 ｜ 🏷 リビジョン: 1

**実施**: Cursor ＋ `project-0-obsidian-Roblox_Studio`  
**プレイス**: `placeId: 99163873058291`（スマッシュスタジオ ver 0.1）  
**studio_id**: `59288f4a-bf7f-4407-805f-8b807b4bd882`

## 📋 対象

`progress.md` P0-ENV-001 の AC-1〜5 と #1〜3 回帰。

## 🔧 修正（レビュー中）

初回 Play では `EnvironmentLighting.apply()` が **`Lighting.LightingStyle` 書き込み**で例外 → `WorldBuilder.build` 中断 → **`SmashWorld` 未生成**（blocker）。

- Output: `The current thread cannot write 'LightingStyle' (lacking capability PluginOrOpenCloud)`
- 対応: `EnvironmentLighting.luau` で `LightingStyle` を **pcall ガード**（他プロパティは続行）
- 再 Play: `SmashWorld=true`、ロビー床 Rubber、天井・壁 4 枚、SpotLight **7**（Shadows ON **4**）

## ✅ 結果サマリ

| 項目 | 結果 | 根拠 |
|------|------|------|
| AC-1 室内シェル | **PASS** | 壁 4・`LobbyCeiling` y≈24.75・`screen_capture` p0_play_lobby で天井灯パネル・ターコイズ腰壁 |
| AC-1 明るさ | **PASS** | Brightness 2.5・atm density 0.25。暗い廊下ではない（目視キャプチャ） |
| AC-2 床 Rubber | **PASS** | `LobbyFloor_mat=Enum.Material.Rubber` |
| AC-3 #1 UI | **PASS** | `SmashGui`・下段 4 ボタン・「とうほう」あり |
| AC-3 #2 バッグ | **PASS** | `goBag` 後距離 **6.5** studs。結果 UI「おつかれ！」表示（キャプチャ） |
| AC-3 #3 シャドー | **PASS** | 9 ステップ **92.3 秒**・完了「かっこいい！」 |
| AC-5 パフォーマンス | **PASS（目視弱）** | 92 秒ループ中クラッシュなし。極端なカクつきはキャプチャ上なし |
| LightingStyle Realistic | **WARN** | Studio Play では `Soft` のまま（Realistic は書き込み拒否）。本番サーバーで再確認推奨 |

**総合**: **PASS**（`P0-ENV-001` の `passes: true` は従来どおり **人間署名**で付与）。

## ⚠️ Output（既知）

- `[SmashStudio] サーバー起動` — OK
- DataStore OFF — 1 回
- `203785492` Asset mismatch ×3 — 要確認（前回と同様）

## 📚 参考

- 静的レビュー: `docs/REVIEW_P0_2026-11-18.md`
- 前回 MCP: `docs/PLAYTEST_MCP_2026-11-18.md`

> 次のステップ → 人間が F5 で AC-1 明るさを最終確認し、問題なければ `feature_list` の `P0-ENV-001` を `passes: true`