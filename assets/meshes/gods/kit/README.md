# 新しい神さまの体（GODS-UNIQUE-KIT-001）

オーナー 2026-12-26「Blenderだけで作る」「デザインタッチはいまのヒンズー教の神々をベースにして、作り始めて下さい」。
設計: Claude Doc「街の神々を重複なしで全員出す設計」（ヒンドゥー教 56 柱・神道 60 柱＝116 柱。今の 10 体のほかに 106 柱を作る）。

- `god_specs.json` … 1 柱 = 1 行（肌・髪・服の色、冠、光の輪、腕の数、動物の頭、持ち物）。持ち物に武器は入れない。
- `god_kit.py` … 共通の体（今の 10 体に近い三頭身）＋部品を組み、`make_god_r15.py` と同じ形（15 部品・骨 `Rig`・前は -Z）で書き出す。4,000 三角形をこえたら減らす。
- `out/` … 関節の json（`TownGodsService` の JOINTS に使う）と色の画像（512 px）。FBX は大きいので入れていない（下のコマンドで同じ物が作れる）。

```
python3 assets/meshes/gods/kit/god_kit.py assets/meshes/gods/kit/god_specs.json <書き出し先> <id> [<id> ...]
blender -b --factory-startup --python assets/meshes/gods/kit/god_kit.py -- assets/meshes/gods/kit/god_specs.json <書き出し先> <id> ...
```

見本: `docs/proposals/gods_unique_001/`（sheet_*.jpg・compare_old_new.jpg）。
