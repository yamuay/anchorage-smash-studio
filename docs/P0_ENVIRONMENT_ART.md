---
作成日時: 2026-11-18 12:15
更新日時: 2026-11-18 12:15
リビジョン番号: 1
タグ: [環境アート, P0, SMASH_STUDIO, WorldBuilder]
---

# P0 環境アート — 設計書（照明・室内シェル・床材質）

> 📅 作成日時: 2026-11-18 12:15 ｜ 🔄 更新日時: 2026-11-18 12:15 ｜ 🏷 リビジョン: 1

**目的**: greybox の角ばったロビーを、**明るい室内ジム**として読めるようにする（参考: [[調査メモ/2026-11/2026-11-18_Roblox_BlueHeater2_参考ビジュアル分析]] の「光・密度」技法のみ。ゲーム性はコピーしない）。

**チケット**: `feature_list.json` **`P0-ENV-001`**

**実装担当**: Claude Code（本設計の範囲のみ）

---

## 📋 スコープ

### 含める（P0）

| # | 項目 | 概要 |
|---|------|------|
| 1 | **ライティング** | `LightingStyle.Realistic`・環境スケール・明るい Ambient |
| 2 | **Atmosphere** | 薄い霞・**暗くしない**（ダンジョン調禁止） |
| 3 | **室内シェル** | **天井＋不透明な側壁**（現 `invisibleWall` を置換） |
| 4 | **床材質** | ロビー床を Rubber/Concrete 等（SmoothPlastic 一色から脱却） |
| 5 | **天井照明** | ロビー中心部に SpotLight **最大 8 灯**（モバイル配慮） |
| 6 | **入場 Neon 抑制** | `buildStage` の Neon 球を弱める or SurfaceLight に |

### 含めない（P1 以降）

- MeshPart・Blender・Creator Store インポート
- `Config.WORLD` の座標変更（スポーン・リング・バッグ・Prompt 位置は **不変**）
- ゲームロジック（BagGame・Shadow・UI）の変更
- `docs/SPEC.md` §8 の凍結数値変更（クールダウン等）
- `passes: true` の付与

---

## 🎨 ビジュアル原則（憲章・RFP）

| 原則 | 内容 |
|------|------|
| 明るさ | 小5向け。**地下・洞窟・ホラー調 NG** |
| ブランド色 | `Config.COLORS` 踏襲（ターコイズ・黄・ネイビー・グレー床） |
| 語彙 | **スタジオ**（道場禁止） |
| 権利 | 外部メッシュ・アセット流用なし（P0 は Part のみ） |

---

## 🔧 技術設計

### 新規モジュール（推奨）

| ファイル | 責務 |
|----------|------|
| `src/server/EnvironmentLighting.luau` | Lighting・Atmosphere・ColorCorrection（任意）の適用 |
| `src/server/LobbyShell.luau` | 天井・壁・床材質・天井灯（`WorldBuilder` から呼ぶ） |

`WorldBuilder.build()` の先頭で `EnvironmentLighting.apply()`、床生成の直後で `LobbyShell.build(root)` を呼ぶ形を推奨（`WorldBuilder.luau` が肥大化しないように）。

`default.project.json` に server 配下のモジュールを Rojo で含める（既存パターンに合わせる）。

### `Config.luau` 追加（`Config.LIGHTING`）

数値は Play で ±20% 調整可。座標は触らない。

```lua
-- 例（実装時に微調整してよい）
Config.LIGHTING = {
  STYLE = "Realistic", -- Enum.LightingStyle.Realistic
  CLOCK_TIME = 14,
  BRIGHTNESS = 2.5,
  AMBIENT = Color3.fromRGB(140, 145, 155),
  OUTDOOR_AMBIENT = Color3.fromRGB(160, 165, 175),
  ENV_DIFFUSE_SCALE = 1,
  ENV_SPECULAR_SCALE = 1,
  CEILING_Y = 24, -- 天井下面の高さ（studs）
  WALL_THICKNESS = 2.5,
  ATMOSPHERE_DENSITY = 0.25,
  ATMOSPHERE_COLOR = Color3.fromRGB(199, 210, 220),
  ATMOSPHERE_DECAY = Color3.fromRGB(120, 130, 145),
  ATMOSPHERE_GLARE = 0,
  ATMOSPHERE_HAZE = 0.5,
  CEILING_LIGHT_MAX = 8, -- SpotLight 上限
  CEILING_LIGHT_RANGE = 48,
  CEILING_LIGHT_BRIGHTNESS = 1.2,
  CEILING_LIGHT_COLOR = Color3.fromRGB(255, 248, 235),
}
```

### 室内ボリューム（既存 invisibleWall と同じ外接）

現行 `WorldBuilder.build` の壁位置・サイズを **外寸の基準**とする（衝突境界を変えない）。

| パーツ | 現状 | P0 |
|--------|------|-----|
| `WallW/E/N/S` | Transparency 1 | 不透明。内側 `C.turquoise` または腰下ターコイズ＋上グレー |
| 天井 | なし | `LobbyCeiling` 1 枚（厚み 1〜2 studs、y = `CEILING_Y`） |
| `LobbyFloor` | SmoothPlastic | **Rubber** または **Concrete**、`C.floor` |
| `BackWall` | あり | 材質 Concrete、高さをシェルに合わせてよい |

### 天井灯レイアウト（ロビー）

グリッドまたは手置き **最大 8**。照らす優先ゾーン:

1. `W.LOBBY` 付近（スポーン）
2. `W.RECEPTION`
3. `W.SHADOW_RING` 中心
4. `W.BAG_POS` 付近

各灯: 天井 Part の底面に `SpotLight`（`Face = Bottom` の小 Part に parent でも可）。**Shadows** はロビー 4 灯まで ON、残り OFF でよい（パフォーマンス）。

### `buildStage` の Neon

| 現状 | P0 |
|------|-----|
| `LampBulb` Neon + PointLight Brightness 2 | Neon 廃止。薄い Part + **SurfaceLight** または Brightness ≤ 0.6 |

入場ステージ全体は P0 最低限（ロビー主戦）。

---

## ✅ 受入基準（人間 Play）

| # | 確認 |
|---|------|
| AC-1 | スポーンで **天井と壁が見える**（真っ青な空・無限遠感が消える） |
| AC-2 | **明るい**（子ども向け。暗い廊下になっていない） |
| AC-3 | 床が **ゴム/コンクリート感**（全面ピカピカ SmoothPlastic ではない） |
| AC-4 | `progress.md` Play #1〜3 が **従来どおり**（ボタン・距離・シャドー 9 周） |
| AC-5 | Studio Play で **目視フリーズなし**（ライト 8 灯上限遵守） |

---

## 📁 変更ファイル（予定）

| ファイル | 変更 |
|----------|------|
| `src/shared/Config.luau` | `Config.LIGHTING` 追加 |
| `src/server/EnvironmentLighting.luau` | 新規 |
| `src/server/LobbyShell.luau` | 新規 |
| `src/server/WorldBuilder.luau` | 呼び出し・`invisibleWall` 削除・床材質・`buildStage` 灯 |
| `progress.md` | セッション追記 |
| `default.project.json` | 必要なら server 子を追加 |

**触らない**: `BagGame`・`ShadowStudio`・`Hud`・`feature_list passes`

---

## 📚 参考

- Roblox: [Enhance indoor environments](https://create.roblox.com/docs/tutorials/use-case-tutorials/lighting/enhance-indoor-environments)
- Vault: `調査メモ/2026-11/2026-11-18_Robloxジム内装リアル化.md`
- Claude 用プロンプト: `harness/PROMPT_CL_P0_ENVIRONMENT.md`

> 次のステップ → P1: 受付・リング・バッグの MeshPart 差し替え