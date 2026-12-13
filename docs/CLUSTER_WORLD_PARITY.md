# CLUSTER_WORLD_PARITY — アンカレP 公開ワールド（2026-11-18）

> 正本: Obsidian `要件_設計/48_Roblox_Cluster写経_全要素一覧.md`（全要素 MOC）／境界ログ `調査メモ/2026-11/2026-11-18_Cluster_ST-B境界_MCP巡回.md`  
> 実装順: `docs/ASSET_FIRST_PIPELINE.md`（メッシュは `assets/manifest.json`）  
> 確認: **clusterControl MCP** ＋ `NagahamaPhotorealWorldBuilder.cs`

## 識別

| 項目 | 値 |
|------|-----|
| Cluster 表示名 | アンカレP 26901 |
| 座標系 | Unity/CCK **メートル**（−Z＝ジム正面・SERIA・屋外） |

## ST-A / ST-B 境界（凍結 2026-11-18）

| ID | CCK 参照 | Z（m）目安 | Roblox |
|----|----------|------------|--------|
| ST-A 南限 | ロビー木床南縁 | **≈ −6.0** | M1 対戦・モンコンはここより **+Z 側** |
| **ST-B 開始** | `Floor_Thin_Black_Entrance_Threshold` | **−8.7** | `STB_Enter` Trigger：−Z へ越えたら ST-B |
| 正面扉 | `Glass_Double_Door` | **≈ −9.0** | 扉 Location／スポーン向き |
| ST-B 歩道 | `Exterior_Sidewalk` | **−12.25**（29×7.5） | M2 主対戦面・KillPlane 上 |
| SERIA 看板 | `Exterior_Seria_Floor_Text` | **−15.35** | 北ファサード・背景のみ |
| ジオラマ | `ATW_Fukuoka_Outdoor` | 歩道先 | 32×32m ランドマーク写経（追加禁止） |

**KillPlane**: Cluster **y ≈ −6**（落下 KO）。Roblox `KillPlaneY` はホール床からオフセット実測で埋める。

## ゾーン → Roblox マッピング（ジム内）

| Zone ID | M1 ST-A |
|---------|---------|
| Z-Ring | 中心対戦床 |
| Z-Pillar | 左右足場 |
| Z-Reception | z > −6（FightReady 外して散策） |
| Z-SERIA | ガラス **SERIA 2F**＝ST-B への目印 |

## UI パリティ

| 平台 | 対戦 UI |
|------|---------|
| Cluster | **ふっとび n%**（タイマーマッチなし） |
| Roblox G1b | `まだ試合の前だよ`（2026-12-13 改訂・旧 `マッチ未開始_タイマー停止`）→ 180 秒・ストック 3 |

## MCP 再現手順

```text
cluster_status → cluster_screenshot
受付から正面（-Z）へ gameKey w 長押し
cluster_drag で SERIA 看板が見えるまで回転
B2 敷居越え後スクリーンショット → 歩道 B4 を記録
```

## Studio 計測 TODO

- [x] ST-B 開始 Z（CCK −8.7m）— 本ファイルで凍結
- [ ] B2 トリガー Part の Roblox Stud 換算
- [ ] 歩道外縁 X/Z と KillPlane Y 実測
- [ ] リング中心〜ピラー（ST-A）