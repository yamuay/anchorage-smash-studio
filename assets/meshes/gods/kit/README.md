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

## 1 柱ずつの顔（2026-12-26）

オーナー「顔がみんな同じなので、各々の特徴に合わせて顔つきや表情を変えてください」→「神々のキックに出てくるキャラクター風の表情にしてください」→「jitoのパターンをもっと増やして、神々の2/3はjitoパターンにして」。

- 描き方は `god_kit.py` の `FACE_STYLE` で決まる。標準は `manga`（漫画「神々のキック」ふう: 黒い太線の目・太いまゆ・赤い口の中・ピンクのほお）。環境変数 `GOD_FACE_STYLE=real` で前の顔（白目と色のある黒目の、人に近い顔）にもどせる。
- 表情は 47 種（`FACE_PRESETS` と、漫画の目と口の `MANGA` が同じ名前で 1 対 1）。
  - ふつうの表情 14: serene・gentle・cheerful・laugh・stern・fierce・cool・wise・determined・playful・shy・jolly・dreamy・proud
  - 漫画ふうでふやした表情 14: surprised・sparkle・smug・teehee・angry・nervous・sleepy・moved・love・grit・whistle・bored・pout・hungry（real では近い表情 `base` でかわりに描く）
  - 「神々のキック」の顔 19: ohoho（ヴィシュヌのオーホッホ笑い）と、ジト目 18: jito・jito_sweat・jito_grin・jito_angry・jito_open・jito_smile・jito_side・jito_up・jito_shock・jito_tongue・jito_sleepy・jito_laugh・jito_wink・jito_tear・jito_hmm・jito_sharp・jito_droop・jito_hungry
- 名簿 `god_specs.json` の 106 柱のうち 73 柱（約 2/3）がジト目の表情。
- 各行の `face` で上書きできるもの:
  - `expr` … 上の表情の名前（ないときは体つき `build` から決まる: elder→wise・child→cheerful・muscle→determined・stout→jolly・lithe→serene・ほか gentle）
  - `shape` … 顔の形（oval / round / long / square / heart。ないときは体つきから）
  - `nose`（small / round / long / broad）・`lip`（くちびるの色）・`eye_color`（ひとみの色）… real の描き方で使う
- こわい顔は作らない（おこった顔も漫画の記号だけ・赤い目や血はない）。
- 見本: `docs/proposals/gods_unique_001/face_sheet_A.jpg`・`face_sheet_B.jpg`（real の描き方の 2 案をくらべた絵。いまの標準は manga）。

```
python3 assets/meshes/gods/kit/god_kit.py assets/meshes/gods/kit/god_specs.json <書き出し先> <id> [<id> ...]
blender -b --factory-startup --python assets/meshes/gods/kit/god_kit.py -- assets/meshes/gods/kit/god_specs.json <書き出し先> <id> ...
```

見本: `docs/proposals/gods_unique_001/`（sheet_*.jpg・compare_old_new.jpg。2 回目は soft_sheet_*.jpg）。
