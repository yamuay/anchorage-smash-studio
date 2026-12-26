# 新しい神さまの体（GODS-UNIQUE-KIT-001）

オーナー 2026-12-26「Blenderだけで作る」「デザインタッチはいまのヒンズー教の神々をベースにして、作り始めて下さい」。
設計: Claude Doc「街の神々を重複なしで全員出す設計」（ヒンドゥー教 56 柱・神道 60 柱＝116 柱。今の 10 体のほかに 106 柱を作る）。

- `god_specs.json` … 1 柱 = 1 行（肌・髪・服の色、冠、光の輪、腕の数、動物の頭、持ち物）。持ち物に武器は入れない。
- `god_kit.py` … 共通の体（今の 10 体に近い三頭身）＋部品を組み、`make_god_r15.py` と同じ形（15 部品・骨 `Rig`・前は -Z）で書き出す。4,000 三角形をこえたら減らす。
- `out/` … 関節の json（`TownGodsService` の JOINTS に使う）。色の画像（1024 px）と FBX は大きいので入れていない（下のコマンドで同じ物が作れる）。

## なめらかな体と、1 柱ずつのしるし（2026-12-26 の 2 回目）

オーナー「角ばってポリゴン感が強いので、もっと柔らかいタッチでリアリティのあるキャラにして」「各々の神が同じように見えるので、特徴を出してそれぞれを個性的なデザインにしてください」。

- `_soft: true`（ふつう）: 手足と胴は骨の線に太さをつけた 1 つのつながった形（スキン＋細分）。ほかの部品は部品ごとにボクセルでとかしてなでる。
  元の色（顔の目・口も）とすきまのかげ（AO）を、新しい 1 枚の画像（`_bake` px）に焼きこむ。三角形は 4,000 まで。
- 頭身は今の神さまに近い（`_head_k` 0.5・`_leg_k` 1.55）。足を開いて立つ。
- 1 柱ずつのしるし（`god_specs.json` の各行）:
  - `build` … slim / stout（ふっくら）/ muscle（力もち）/ child（子ども）/ elder（年より）/ lithe（ほっそり）
  - `height` … 大きさ（studs・頭のてっぺんまで。スクナビコナ 2.9 〜 タヂカラオ 6.3）
  - `back` … 背中の大きな飾り: sun・moon・flames・wings・peacock・drums・ribbons・clouds・tree・petals・waves・stars・lotus・rainbow・mountain（`back_color`・`back_color2`）
  - `armor`（かたと胸のよろい）・`hat`（kasa / eboshi）・`nose: long`・`mustache`・`brows_big`・`scarf`・`ears: big`・`aura`
- 武器は作らない（SPEC §NG）。

```
python3 assets/meshes/gods/kit/god_kit.py assets/meshes/gods/kit/god_specs.json <書き出し先> <id> [<id> ...]
blender -b --factory-startup --python assets/meshes/gods/kit/god_kit.py -- assets/meshes/gods/kit/god_specs.json <書き出し先> <id> ...
```

見本: `docs/proposals/gods_unique_001/`（sheet_*.jpg・compare_old_new.jpg。2 回目は soft_sheet_*.jpg）。
