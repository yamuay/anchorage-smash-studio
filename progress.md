# progress — セッション記録

> セッションが切れても続きから進められるように、1 セッションごとに追記する（新しいものを上に）。
> 実装セッションの書式: **id・変更ファイル・人間が Studio Play で見る 5 項目**。`passes` は人間の Play 確認後だけ。

## PEACE-GIANT-001 打ち合っていない間は 13 倍のまま — Claude 2026-12-24

> ブランチ `claude/peace-giant-001`（main be484ba の上）。オーナー 2026-12-23 18:27 JST の任務書で承認。
- **変えたこと**: 街のモンコンの子が 2 人以上いても、プレイヤーどうしで当てた・当てられた・ガードした時から 10 秒をすぎていれば、13 倍の 25 秒を数えない（`REAL1X.FIGHT.PEACE_GIANT`）。はじめての体験の 1 こ目を長く待つ条件（OnboardService の aloneInStreet）も同じ判定にした。
- **変えないもの**: 打ち合っている間の 25 秒 → 40 秒・HP・守り・ふっとび・足もとねらい・大はにわ・§8 の凍結値。
- **変更ファイル**: Config・StreetFightService・SmashCombatService（ガードの時の知らせ 1 か所）・OnboardService・SPEC・SAFETY_MATRIX・feature_list。
- **Play で見る 5 項目**: ①2 人がはなれてビルをこわす間、5 分 13 倍のまま ②1 発当てると、丸いのこりの表示がへり始める ③打ち合いを続けると 25 秒で 1 倍 ④打ち合いをやめて 10 秒で、へるのが止まる ⑤1 人の時は前と同じ。
## RUSH-LINK-001 ラッシュの回と回をつなぐ — Claude 2026-12-24

> ブランチ `claude/rush-link-001`（main be484ba の上）。オーナー 2026-12-23 18:27 JST の任務書で承認。
- **変えたこと**: 回を始められない間（回の終わりから 3 秒・はじめての体験の終わりから 6 秒）に 13 倍でこわした分を捨てずに、次の回の始めの点に足す。2 回目からの長さを 90 秒 → 30 秒（`Config.SMASH_RUSH.LINK`）。
- **消える時**: 1 倍にもどる・街を出る・モンコンを外す・街の 1 対 1・ぬける。画面には出さない。
- **変えないもの**: 1 つごとの点・1 回目の 30 秒・「みんなで ○点」の決まり（取っておいた分は、その子の点として合計に入る）・保存なし・ごほうびなし。
- **変更ファイル**: Config・RushService・SPEC・SAFETY_MATRIX・feature_list。
- **Play で見る 5 項目**: ①終わりの字が出ている 3 秒に 1 こ、そのあと 1 ここわすと、2 回目が 20 点から始まる ②2 回目の時計が 30 秒 ③体験のあと 6 秒のうちにこわした分が 1 回目に入る ④間に 1 倍にもどると 0 から ⑤ENABLED = false で前と同じ。
## REST-GROW-001 負けたあと、3 秒でまた 13 倍に — Claude 2026-12-24

> ブランチ `claude/rest-grow-001`（main be484ba の上）。オーナー 2026-12-23 18:27 JST の任務書で承認。
- **変えたこと**: 大はにわ・神さまに HP 0 にされてその場で 1 倍になった子を、3 秒あとにサーバーが 13 倍にする（`SizeService.grow`・今ある決まりのまま）。だめなら 1 秒おきに 5 回まで（`REAL1X.FIGHT.REST_GROW`）。
- **しない時**: 人に負けた・モンコンを外した・街を出た・体が変わった・自分で「大きく」をおした・近くに街のモンコンの子・人に当てられて 8 秒。
- **変えないもの**: 知らせの文（「大きく」のボタンはその間も使える）・HP・守り・大はにわの強さ・保存なし。
- **変更ファイル**: Config・StreetFightService・SPEC・SAFETY_MATRIX・feature_list。
- **Play で見る 5 項目**: ①大はにわに負けて 3 秒でまた 13 倍 ②せまい所では、広い所へ出ると（5 回のうちに）大きくなる ③3 秒の間に「やめる」と、大きくならない ④自分で「大きく」→「小さく」としたら、また大きくならない ⑤ENABLED = false で前と同じ。
- **Codex A2（be7e3ce）= FIX-NEEDED（P1 1・P2 2）→ 直した**: 打ち合ったあとの 10 秒は、モンコンを外しても 13 倍のままなら数える／見回りの間と打ち合いの間が重なった秒だけを数える（最大 0.5 秒のずれをなくす）／のばした体験で、こわしたのと打ち合いが同時の時も次の輪へ進まない。
- **Codex A2（d563967）= FIX-NEEDED（P1 1）→ 直した**: 街の 1 対 1 の組ができた時に、その場で消す（`SmashCombatService.onTownPair`）／点を足す時に街の外・1 対 1・1 倍と分かったら、その場で消す。街を出たのは毎コマの見回りで消す（位置は 1 コマより細かく分からないので、これより細かくはしない）。
- **Codex A2（3297222）= FIX-NEEDED（P1 3・P2 2）→ 直した**: 大きくなっている最中も毎コマ見て、「やめる」・サイズのボタン・近くに来た子（モンコンなしもふくむ）・入ってきた物で、すぐ 1 倍へもどす／HP 0 になった時に体と大きさを 1 回だけ決め、ひと休みが動くまで追い打ちも回復も入れない（スイッチに関係なく効く直し）／取り消したら待っているタスクも止める。
- **Codex A3（36f090b）= FIX-NEEDED（P1 1）→ 直した**: 「いっしょに」のお知らせの相手をえらぶ時に街の外と分かった子の点も、その場で消す。Studio（1 人・PC）: 持ちこし・街を出た時・1 倍にもどった時・体験のあと 6 秒 = PASS。
- **Codex A3（a1365cc）= FIX-NEEDED（P1 2・P2 1）→ 直した**: 近くの子を見る広さを 13 倍の体のはば（約 35 studs）に広げた／とちゅうで子や物が入って 1 倍にもどったら、のこりの回数でやり直す／スイッチの説明を直した。Studio（1 人・PC・d85941f）: 約 3 秒で 13 倍・大きくなる最中の Q で 1 倍にもどる・固まりなし = PASS。
- **NOT RUN**: Studio・Codex・2 人以上・実機（PC の順番待ち）。
## ONBOARD-EARLY-001 自分で先に動いたはじめての子も体験へ — Claude 2026-12-24

> ブランチ `claude/onboard-early-001`（main f3e7b36 の上）。任務書の判定（入室 → trySmash が 80% 未満）による直し。
- **数字**: 12/23 の版 753・764 のはじめての 24 回で、trySmash は 17 回（71%）。5 回は tryStart が無く、試合・ジム・街歩きで終わった。技を出した時刻が 5〜12 秒と早いので、自動で始まる前に自分で動いたと読んだ（Claude の読み）。
- **変えたこと**: ジムのモンコンを着けただけの子（練習・試合の前・着けているのがその子だけ）は、外して体験へ。もう街にいる 1 倍の子は、そのまま体験へ（`Config.ONBOARD.GIANT.EARLY`）。
- **変えないもの**: 自分で外した子・ほかの子と対戦になる時・練習や試合が始まったあと・勝負の間は、前と同じ。
- **変更ファイル**: Config・OnboardService・SPEC・SAFETY_MATRIX・feature_list。
- **Play で見る 5 項目**: ①入ってすぐジムのモンコンを着けると、2 秒ほどで街の体験が始まる ②入ってすぐ街へ走って出ても体験が始まる ③着けてすぐ外すと始まらない ④何もしなければ前と同じ ⑤EARLY = false で前と同じ。
- **NOT RUN**: Studio・Codex・2 人以上・実機。
## NAV-10MIN-001 の続き: ジムで試合があっても、街の案内を消さない — Claude 2026-12-24

> ブランチ `claude/nav-10min-002`（main 91f5673 の上）。PR 418 のマージのあとの Codex A6（7696590）の P1。
- **変えたこと**: 街にいる子の上の帯には、ジムのほかの子の試合の時計を出さない（SmashHud の 1 か所）。「次にやること」・ウェーブの文・赤い矢印がそのまま出る。`Config.NAV_GUIDE.ENABLED = false` で前と同じ。
- **Codex A7（5f01959）= FIX-NEEDED（P1 1・P2 2）→ 直した**: ホールを通る子にも案内を出す（試合の時計は、出ている子・観戦席の子・リングの近くの子だけ。案内がない時は今までどおり時計）／技の名前が出ている間は矢印をその下へ／技を出し始める距離の式を 1 つにした。
- **Play で見る 5 項目**: ①ジムで練習が始まっても街の子の帯が変わらない ②ジムの子には今までどおり時計が出る ③街からジムへもどると時計が出る ④はじめての体験の間は前と同じ ⑤エラーなし。
- **Codex A8（285be76）= FIX-NEEDED（P1 1・P2 なし）→ 直した**: とびらのすぐ外のホール（リングから 20 studs の中）でも、案内がある間は時計より先に出す（`Arena.inHall`）。Studio（1 人・PC・f0d8dfb）: はなれたホールで案内・リングの近くで時計・技の名前と矢印が重ならない = PASS。
- **NOT RUN**: Studio・2 人以上・実機。
- **Codex A1（bacb87b）= FIX-NEEDED（P0 なし・P1 3・P2 1）→ 全部直した**: ①ジムで着けてから 1.5 秒（`EARLY_GRACE`）待って、外せば運ばない。運んだ直後にとどいた「外す」は入れかえにせず、体験を取り消す ②大きくなれない間（休み・当てられて 8 秒）は始めない。立つ所が見つかってからジムの待ちをやめ、だめだった時は、街のモンコン・ジムの待ちをもとにもどす ③体の大きさが変わる間はガードを受けない（歩く速さ 0 を覚えない・前からあった共通の不具合） ④「始めない」印は、本人が「外す」をおした時だけ・`EARLY` が true の時だけ。
- **Codex A2（9656740）= FIX-NEEDED（P0 なし・P1 2・P2 2）→ P1 を直した**: 体験を始められずジムへもどす時、ほかの子が着けた・練習や試合が始まっていたら着けない（その子の練習を対戦に変えない）／街へ運ぶじゅんびの間は、ランクのワープを受けない（属性 `OnboardMoving`）。**直さない P2**: 着けて 0.5 秒の間の「やめる」は、連打よけで受けない（2 回おしの子が、すぐ外れてしまうため。0.5〜1.5 秒は外せる・Studio で 0.6 秒を確認）／街で「着ける」がもう着けている時に入れかえないのは、`EARLY` に関係ない共通の直し。
- **Studio（f249548・1 人・PC）PASS**: 0.6 秒で外すと運ばれない・着けたまま 2.6 秒で街へ、4.8 秒で 13 倍・街へ出た子も 3.8 秒で 13 倍・何もしない子は前と同じ・ガードのあとの速さが 0 にならない。運ばれた直後の「外す」では、街のモンコンが 0.05 秒だけ着いて外れ、体験は取り消された。
- **Codex A3（53427b9）= FIX-NEEDED（P0 なし・P1 1）→ 直した**: 着けたあと少し歩いた子（リングから 20〜30 studs）も、始められなかった時にジムの待ちへもどす。
- **NOT RUN**: 直したあとの Studio と Codex・2 人以上・実機。
## P2-RAPID-002 連発の Codex の指摘の直し — Claude 2026-12-24

> ブランチ `claude/p2-rapid-002`（main 91f5673 の上）。PR #416（P2-RAPID-001）のマージ後に、100 人のスレッドが Codex で見た結果（FIX-NEEDED・P0 なし・P1 2 つ・P2 4 つ）の直し。
- **P1-1 強い技が消える**: ハイキックの 0.2 秒あとのジャブが先に当たり（0.28 秒 < 0.30 秒）、当たった相手の続けて当たらない間（HIT_IMMUNE）でハイキックが消えていた。`SizeRules.orderGap`（WINDUP[前] − WINDUP[次] ＋ `RAPID.ORDER_PAD` 0.03）を、サーバーの `SmashCombatService.attack` とクライアントの `SmashHud` の両方で間かくの下限に。変わるのはハイキックのあとのジャブだけ（0.2 → 0.25 秒）。必殺技のあとは最後の発を前の技として数える（クライアントもそろえた）。
- **P1-2 乗り物の「当たった」が捨てられる**: `TownSmashService` の待ちを 1 人 1 件から、技の番号ごと（`CLAIM_PENDING` 6 件・`CLAIM_WINDOW` 1 秒）に。照らし合わせた番号だけを 1 回使う。
- **P2**: `CombatAttack` の受信は 1 人 1 秒に 30 まで／乗り物の受ける間かくは街の RAPID が ON のとき `CLAIM_INTERVAL_RAPID` 0.05 秒・OFF のとき前の 0.2 秒（`CLAIM_INTERVAL` を 0.2 にもどした）／`RAPID.GAP` の 0・負・NaN・10 以上は使わない（前の数え方）／SPEC FR-2C.56 の受け入れ欄と S8 の行を今の動きに。
- **変更ファイル**: `src/shared/SizeRules.luau`・`src/shared/Config.luau`・`src/server/SmashCombatService.luau`・`src/client/SmashHud.luau`・`src/server/TownSmashService.luau`・`docs/SPEC.md`。
- **確かめ（クラウド）**: `rojo build` PASS・`luau-compile` 5 ファイル PASS・`attackGap`/`orderGap` の式のテスト 11 通り（全 9 組で次の技が前の技より後に当たる）PASS・かっこ・漢字・i18n strict PASS。**Studio・スマホ・2 人・Codex の見直しは NOT RUN**（100 人のスレッドがまとめて回す）。

## GODS-CHASE-001 襲ってくる神さまを 5 倍速く・建物の上もジャンプして追う — Claude 2026-12-23

> ブランチ `claude/gods-chase-001`（main 95b1aa0 の上）。Ryota 2026-12-23 19:35 JST「襲ってくる神々のスピードも5倍にして、建物の上もジャンプして追ってくるようにして」。
- **変更ファイル**: `src/shared/Config.luau`（`TOWN_GODS.GIANT.CHASE`）・`src/server/TownGiantService.luau`（`chaseOf`・`runSpeed`・`roofSpot`・`spotFor`・`jumpTo`、`step` と `think` の追う所）・`src/server/TownGodsService.luau`（`res.chase` の 1 行）・`src/client/TownGiants.luau`（状態 `jump` の山なりと形・速いときの近づけ方）・`docs/SPEC.md`（FR-2C.55）・`qa/regression/QA-012-gods-chase.md`。
- **作り**: 追う・帰る速さ = `LEVELS.speed × CHASE.SPEED(5)`（100〜130 → 500〜650 studs/秒）。追う間は、平らな地面（前の `standable`）がだめな所で、いちばん上の面（屋根・高架・山）に立つ。高さが `JUMP_MIN`(12) より変わる所へは状態 `jump`（0.45〜1.1 秒・ふっとびと同じ属性 FlyFrom/FlyH/FlyT）。子のすぐ近くで段がちがうときは、子のいる段へジャンプ（前は 5 秒であきらめた）。打てるのは前と同じ `LEVEL_BAND` の中だけ。
- **変えないもの**: 大はにわ（ウェーブ）・1 倍の神さま・歩き回る速さ・合図の長さ・赤い輪・HP をへらす数・§8・人どうし・Remote・保存。`CHASE.ENABLED = false` で前と同じ。
- **Claude の解釈**: (1)「スピード」は追ってくる足の速さ（技の間かくは変えない）。(2) 歩き回る間は屋根へ上がらない（30 体が屋根の上をうろつかない）。(3) ジャンプの間は、ふっとび（GODS-FIGHT-002）と同じく子の技が当たらない。(4) 13 倍の子より速くなるので、走ってはにげ切れない（自分の場所から leash より遠くへは前と同じく追わない）。
- **PC の確認 1 回目（3adb8be・2026-12-23 20:2x JST）**: 速さ 502〜650・屋根へ 1.5 秒で飛び乗る・下りると 0.9〜1.4 秒で飛び下りる・error/warn 0・心拍 p95 18.08 ms（main 18.07〜18.11）・iPhone 16 横 PASS。気になった点: 立ったままの子が 37 秒で 11 回打たれて HP 0（main は 100 秒で 3 回）・歩き回る神さまが低い物のたびに小さくジャンプ。Codex A2 = FAIL（P1 2・P2 5）。
- **直し（2 回目のコミット）**: 一歩を `STEP_CHECK`(16) ごとに区切って確かめる（P1 通りぬけ）・ジャンプの見た目を「上がる時は先に高さ」に（P1 かべ）・高架の下の低い屋根もえらぶ（P1・体の高さの空きを見る）・着地して `JUMP_GAP`(0.5) 秒は飛ばない（P2）・こわれた屋根からは子が遠くても下りる（P2）・`ENABLED=false` で大はにわの一歩と見た目の追いつき方が前と同じ（P2）・ジャンプは屋根がからむ時だけ（歩き回る時の小さなジャンプ）・当てたあと `REST`(4) 秒待つ（打たれつづける）。**直していない**: `LEVEL_BAND` 30 の中なら 28 下の屋根の子にも当たる（P2。大はにわ・ジャンプでよける決まりと同じ数なので変えていない）。
- **PC の確認 2 回目（9a9940a・2026-12-23 22:06〜22:13 JST）**: 速さ 650（hard）・屋根へ 0.6 秒・下りると 1.5 秒で飛び下りる・error/warn 0・心拍 p95 0.20〜0.23 ms（main 0.19）・iPhone 16 横 PASS。FAIL: 歩き回る神さまのジャンプ 2 分で 8 回（高さ 25〜26 の物の上を屋根と数えた）・ジャンプの途中の通りぬけ 36 回中 7 回（高架・市場の屋根の真下から真上）。打たれる回数は、同じ所の main でも 38 秒で 8 回で、場所と近くの数で変わる（1 回目の「main は 100 秒で 3 回」とはくらべられない）。Codex A3 = FAIL（P1 2・P2 5・P3 1）。
- **直し（3 回目のコミット）**: ジャンプの道すじ（低いほうでまっすぐ上がり下り＋高いほうの高さで横）に物があれば飛ばない `jumpClear`（P1）・一歩の区切りの間を足もと＋27 の高さの光で確かめる `walkClear`（P1。体のはばは見ていない）・`REST` の間は近くても打たない・飛ばない（P2）・高い屋根では、足をついた子は高さの差 12 までが同じ段（P2）・屋根がなくなって真下に立てない時はまわり 16 か所をさがす（P2）・見た目の追いつき方はスイッチ ON の神さまだけ（P2）・1 歩で調べるのは 5 か所まで（P2）・屋根の線を STEP_OVER＋2 に／歩き回る間は屋根から下りるだけ（PC の FAIL）・QA-012 に 5 倍と待ちの確かめ（P3）。**残る**: 屋根に立つ時、体の柱がとなりの当たりの形と重なることがある（36 回中 8 回・main とくらべていない）。
- **PC の確認 3 回目（94d63c9・2026-12-23 23 時ごろ JST）**: 速さ 500・575・650 ちょうど・当てたあと 4.02〜4.12 秒待つ・高架の上（高さ 130）へ 2.3 秒・error/warn 0・心拍 p95 0.22〜0.34 ms（main 0.27）・iPhone 16 横 PASS。FAIL: 高架の上のまん中に乗った神さまが 100 秒より長く止まる・ジャンプの途中の通りぬけ 137 回中 11 回（屋根のかど・高架のふち）・帰る途中の神さまが高さ 332 のビルへ上がる。Codex A4 = FAIL（P1 2・P2 5・P3 1）。
- **直し（4 回目のコミット）**: ジャンプの道すじをサーバーの確かめと見た目で同じ 3 本（まっすぐ上＝高いほう＋`CLEAR` 14 → 横 → 下）にし、はば 8 の箱でなぞる（P1）・飛べない時は今の段を歩いてふちへ `levelSpot`（高架の上で止まる FAIL）・子の真上/真下で飛べない時は回り道 `findDetour`（P1）・歩く時の光を上半身の高さにも 1 本（P2）・屋根の上では差 12 までが同じ段を、低い屋根（27 より上）にも（P2）・どこにも下りられない時は白いけむりで自分の場所へ（P2）・当てたあとの 4 秒は、その子に対して全部の神さまが待つ `kidRest`（P2）・帰る間も屋根へ上がらない（PC FAIL）・QA-012 に高架・2 体・スイッチ OFF の確かめ（P3）。**残る**: 当たりの部品が重なる所（高さ 14.5 など）への着地は main と同じ見分け方のまま・1 回の step で調べる所の数は向きごとの上限（重さは PC の p95 で見る）。
- **PC の確認 4 回目（8faa910・2026-12-23 23:52〜12-24 00:20 JST）**: 進んだ長さで速さ 500〜501（easy）・市場の屋根へ 0.7 秒・高架の上へ 2.7〜4.5 秒・ジャンプの途中の通りぬけ 163 回中 0 回（3 回目 137 回中 11 回）・ねらっていない神さまが上へ飛ぶ 0 回・神さまどうしの当たりの間かく最小 5.00 秒・error/warn 0・心拍 p95 0.27〜0.44 ms（OFF 0.25）・iPhone 16 横 PASS・`ENABLED=false` で前と同じ PASS。FAIL: 高架で子が真上・真下の時に 10 秒より長く止まる 4 回（10.9〜18.4 秒）・高架の上の神さま 15 体中 3 体が 20〜25 秒下りて来ない。Codex A5 = FAIL（P1 3・P2 4・P3 1）。
- **直し（5 回目のコミット）**: 回り道 `findDetour` を「今の段の所 S と、そこから `jumpClear` で飛べる子の段の所 L の組」だけに（L は子のほうと外のほうにさがす・着いた時に高さを見て飛ぶ）（P1・PC FAIL）・`jumpClear` を体の高さでなぞる（上がり下りは頭の高さまで・横は体の高さの箱・下りる所もはば 8 の箱）（P1）・待ちの間の子には、別の子をねらった神さまの輪も当たらない（P1）・`ROOF=false` の説明を「速さと待ちだけ」に（P3）・QA-012 の速さは進んだ長さで測る。**残る（P2）**: 横へずれる・短く下がる動きは高さの差 30 までジャンプなしで移る／屋根がなくなった時の飛び下りは JUMP_GAP を待たない／回り道さがしは 0.5 秒に 1 回・最大 16 か所 × 8 回の確かめ（重さは PC の p95 で見る）。
- **人間が Studio Play で見る 5 項目**: ① 13 倍で神さまに近づくと、前よりはっきり速く来る ② ビルの屋根へ上がると、神さまが山なりに飛び乗って来て、屋根の上で打ってくる ③ 屋根から下りると、飛び下りて追ってくる ④ ジャンプの見た目（うでを上げてひざをかかえる）がおかしくない・体がビルにめりこまない ⑤ スマホの表示で重くならない（p95 を前とくらべる）。
- **main 取りこみ（f3e7b36・PR 417 入り）**: main に `QA-011-fly-quick.md` が入ったので、この台本を `QA-012-gods-chase.md` に番号を変えた。

## P2-RAPID-001 街ではパンチ・キックを素早く連発できる — Claude 2026-12-23

> ブランチ `claude/p2-rapid-001`（main 95b1aa0 の上）。Ryota 2026-12-23 19:54 JST「プレイヤーのパンチやキックを素早く連発できるようにして」。
- **変えたこと**: 街のモンコンの間（1 倍も 13 倍も）、次の技までの間を パンチ 0.2・前げり/ミドル 0.35・ハイキック 0.55 秒に（前は 0.35・0.6・1.0、13 倍は ＋0.45）。`Config…FIGHT.RAPID`（`ENABLED = false` で前と同じ）。乗り物の `CLAIM_INTERVAL` 0.2 → 0.12。
- **変更ファイル**: `src/shared/Config.luau`・`src/shared/SizeRules.luau`（`attackGap`・サーバーとクライアントで同じ式）・`src/server/SmashCombatService.luau`・`src/client/SmashHud.luau`・`docs/SPEC.md`（FR-2C.56）。
- **変えないもの**: ジムのリングの間かく（§8-SMASH の COOLDOWN）・ダメージ・ふっとび・届く距離・WINDUP と 13 倍の人への当たりの遅れ・必殺技・コーチ/神さま/大はにわの速さ。
- **Claude の解釈**: 「街だけ」にした（ジムの間かくは凍結値なので、変えるかは Ryota さんに聞く）。数字（およそ半分）は Claude の案。ビルをこわす速さ＝ラッシュの点の入り方も速くなる（パンチで最大 4 倍）。
- **追加（同日 19:58 JST）**: Ryota さんがカードで「ジムのリングも速くする」。ジムの試合・練習・スパーでも、本物のプレイヤーの手の技を同じ数字に（`Config.SMASH.COMBAT.RAPID`・`ENABLED = false` でジムだけ前と同じ）。`COOLDOWN` は残し、必殺技の発の間・コーチの続け打ちはそのまま。上の「変えないもの」「Claude の解釈」のうちジムの所はこれで上書き。人が見る項目 ③ は「ジムのリングでも速く連発でき、コーチ戦がかんたんすぎない・コンビの名前が今までどおり出る」。
- **確かめ（クラウド）**: `rojo build` PASS・`luau-compile` 4 ファイル PASS・`attackGap` の式のテスト 9 通り PASS・かっこ/漢字/i18n strict PASS。
- **PC の Studio（2026-12-23・1 人・PR のコード＋main 629837c の Config）**: 街 13 倍/1 倍とジムで パンチ 0.21・キック 0.36・ハイ 0.56 秒 PASS。スイッチ OFF で前の数字にもどる PASS。コンビの名前・必殺技（発の間 0.35 秒のまま）・コーチの速さ（変わらず）PASS。スマホ表示（Galaxy A06 街・iPhone 16 ジム）PASS。コンソール main と同じ。J の連打でビル 15 秒に 42 けん（OFF は 15 けん＝約 2.8 倍）。神さまは HP 200 を約 4 秒・300 を約 6 秒（前は計算で約 15・22 秒）、ジムの練習のコーチは 10 発ほどでリングの外 → 強さは Ryota さんの判断。2 人・スマホ実機は NOT RUN。
- **人間が Studio Play で見る 5 項目（NOT RUN）**: ① 街 13 倍でパンチ連打が速い ② ビルが続けて飛び、ラッシュの点が多すぎない ③ ジムのリングは前と同じ速さ ④ 神さま・大はにわとの戦いが かんたんすぎない ⑤ スマホで連打しても動きがおかしくない。
## NAV-10MIN-001 入ってから 10 分の間のナビ（赤い矢印） — Claude 2026-12-23

> ブランチ `claude/nav-10min-001`（main 629837c の上）。オーナー 2026-12-23 20:09 JST「プレイ時間が10分を超えるまで、次にやることと向かうところのナビゲーションが出るようにしてください。」・20:11 JST「ナビゲーションの赤い矢印が出ると、次の行動につながりやすいです。」
- **変更ファイル**: `src/client/NavGuide.luau`（新しい・文と向かう所を決める・赤い矢印ときょり・赤い線）・`src/client/SmashHud.luau`（上の帯に出す順番に足す）・`src/client/Main.client.luau`・`src/server/GuideRingService.luau`（Workspace の属性 `NavTownDoor`）・`src/shared/Config.luau`（`NAV_GUIDE`）・`i18n/ui.json` と LangData（5 つの文 × 10 言語）・`docs/SPEC.md`・`docs/SAFETY_MATRIX.md`・`feature_list.json`。
- **Claude の読み**: 「10 分」は入室からの時間（クライアントの時計）。案内は 1 つだけ出す（NEXT-GOAL-001 と同じ考え）。ほかのゲームの見た目はまねず、「次にやること＋向かう所の矢印」という仕組みだけ使った。
- **変えないもの**: 当たり・強さ・保存・解析の印・§8。はじめての体験・試合・ウェーブの文が先。
- **人が Studio Play で見る 5 項目**: (1) ジムで「とびらから 街へ出よう！」と赤い矢印が扉の方を向く (2) 街でモンコンなしなら「緑のボタンで…」 (3) 1 倍なら「『大きく』で 13倍になろう！」、待ちの間は「あと○秒で…」 (4) 13 倍なら「次の光るビルを ドカーン！」と赤い矢印・赤い線が光る輪のビルを向く (5) スマホ横向きで字と矢印がほかのボタンに重ならない・10 分で消える。
- **確かめ（クラウド）**: luau-compile・かっこ・rojo build・漢字・翻訳・check-pipeline PASS。Studio・スマホ横向き・2 人以上・実機は NOT RUN（PC で行う）。
## P2-FLY-002 すばやくふっとんで、すぐ起き上がる — Claude 2026-12-23

> ブランチ `claude/fly-quick-002`（main 95b1aa0 の上）。Ryota 2026-12-23 19:55 JST「プレイヤーがダメージを受けたときに動きが遅くなるので、素早く吹っ飛んで起き上がれるようにして」。
- **原因（コードで確かめた）**: (1) P2-FLY-001 で重力を 55% 軽く・横の速さをゆっくりへらす形にしたので、強い技だと飛び終わるまで 1〜1.9 秒、その間は操作できない（硬直 0.35〜1.5 秒）。(2) 技でふっとんだあとは、体がたおれたまま本人へ返していた（まっすぐ立たせるのは乗り物・神さまのときだけ）。本人の Humanoid が起き上がるまで動けない。(3) 乗り物・13 倍で神さまにはねられると、空中 約 2.2 秒＋ころがる 0.7〜0.9 秒＋起き上がり待ち 0.8 秒まで。
- **変えたこと**: `Config.SMASH.COMBAT.FLY.QUICK`（新しい）。飛ぶ道すじ（距離・高さ）は同じまま、時間だけ TIME = 0.6 倍（速さ ÷ 0.6・へる速さと重さ ÷ 0.36。重さが 1 をこえる分は FlyFloat が下向きの力になる）。硬直 0.2〜0.9 秒。操作がもどるとき、かたむいていたらサーバーがその場でまっすぐ立たせ、属性 `TumbleUntil` で本人の「たおれた」をすぐ起こす（前からある `TumbleGetUp`）。はねられたとき: ころがる秒 × 0.4・起き上がり待ち 0.15 秒まで。
- **変更ファイル**: `src/shared/Config.luau`・`src/server/SmashCombatService.luau`（`flyFor` を足し、技のふっとび・`bump` の 2 つの形・`launch` の終わり）・`docs/SPEC.md`（FR-2C.49 に追記）・`feature_list.json`・`qa/regression/QA-011`。クライアントは変えていない。
- **変えないもの**: ダメージ・KB（S8）・飛ぶ距離の式・上限・リングアウトの判定・街の「強くふっとばされた」の数え方・神さま自身のふっとび（TownGiants の FLY）・保存・Remote。
- **Claude の解釈**: 「ダメージを受けたとき」は、技でふっとぶ時と、乗り物・神さまにはねられる時の両方と読んだ。0.6 倍・0.2〜0.9 秒は Claude が決めた数で、`FLY.QUICK` で変えられる。`QUICK.ENABLED = false` で前と同じ。
- **確かめ（クラウド）**: `rojo build` PASS・`luau-compile`（2 ファイル）PASS・かっこ PASS・漢字 PASS。**Studio Play は NOT RUN**（PC のスレッド待ち）。
- **人間が Studio Play で見る 5 項目**: (1) ジムでコーチのハイキックを受けて、前より早く飛び終わり、すぐ歩ける (2) 飛ぶ距離と高さが前と同じ（天井にめりこまない・リングアウトの早さが同じ） (3) ジャブを続けて受けても、間に動ける (4) 街で乗り物にはねられて、回って着地してすぐ立つ (5) 13 倍で神さまに打たれて、前（約 3 秒）より早く（約 2 秒までに）立つ。2 人（Local Server）とスマホ実機は NOT RUN。
- **PC の Studio（2026-12-23 21:25〜21:40 JST・d9fcbf9・MCP だけ・1 人）**: 測れた項目は PASS（数字は `qa/regression/QA-011-fly-quick.md` の記録）。ふっとばしは Play 中の一時の Script から本物の `SmashCombatService.bump` を呼んだ（コーチの技そのものは NOT RUN）。神さま・大はにわは本物に打たれた。Rojo 34872 が出している main の写しに 2 ファイルを重ねて入れ、終わってから main にもどした。**21:25〜21:40 JST ごろの自動保存の版は公開に使わない。**
- **Codex レビュー（1 回・対象 d9fcbf9・ランチャーの名札は FLY-QUICK-002）**: P0 なし・P1 2 件・P2 3 件。直し: (P1) かべ・時間切れで持つのをやめる時、残った速さを 0.6 倍にもどす（そこから先は前と同じ道すじ。前は 1/0.6 倍の速さのまま ふつうの重力へ返していた）・かべを見はじめる秒も 0.6 倍・固定された体の飛びを止める。(P2) まっすぐ立たせる先が屋根・かべに重なる時は立たせない（Humanoid の起き上がりにまかせる）・`TumbleUntil` は飛ばせた時だけ書き、リングアウトの出直しで消す・QA-011／QA-006 の合格の条件を実際の数字に合わせた（神さまは 2.3 秒以内）。**直しのあとの Studio の確認と Codex の再確認は NOT RUN。**
- **Codex の指摘で直していないもの**: うすいかべを速い体がぬけるかの先読み（sweep）は入れていない（NOT RUN の確認として QA-011 に書いた）。飛んでいるとちゅうで体の重さが変わる場合の力の計算し直しも入れていない（前からの作り）。
- **PC の Studio 2 回目（70e9938・21:45〜22:00 JST）**: 測れた項目はすべて PASS（QA-011 の記録の 2 行目）。本物のコーチの技も回した。とても低い屋根は場所が見つからず NOT RUN。**自動保存の版 787〜793 は公開に使わない。**
- **Codex 2 回目（対象 70e9938）**: P0 なし・P1 2 件が残る・新しい P2 3 件。直し: (P1) 次の 1 こまで進む先にかべ（うすいガラスも）があれば、ぶつかる前に横の速さを持つのをやめる。(P1) ころがる秒の倍率を飛ぶ時間と同じ 0.6 にした（別の倍率 0.4 だと、低い屋根の下で持つのをやめる所が前の道すじより手前になる）。かわりに起き上がりの待ちを 0.05 秒に。(P2) はねられた時も同じ `standUp`（屋根の下では立たせない・待ったあと体を確かめ直す）。立てるかは外わくの箱でなく、頭の上へのレイで見る（大きな当たりの箱のあいている所を「ふさがっている」と見ないため）。`TumbleUntil` は、はねられた時も飛ばせた時だけ書き、体が新しくなったら消す。放す時に 0.6 倍にするのは、時間切れは横と上下・かべと横の速さ 0 は上下だけ。飛んでいる間の力は毎こま今の重さで計算。固定された体の止め・属性を消す所は QUICK の時だけ（切れば前とまったく同じ）。
- **今の数（はじめの記録とちがう所）**: はねられた時のころがる秒は 0.6 倍・起き上がり待ちは 0.05 秒・飛んでいる間の力は毎こま今の重さで計算（この記録の上のほうの「× 0.4・0.15 秒」は、はじめの版の数）。**計算（Studio では未確認）**: ころがる秒が 0.4 倍 → 0.6 倍になったので、はねられた時に立つまでが、乗り物で約 +0.1 秒・神さまで約 +0.05 秒（待ち 0.15 → 0.05 秒の分を引いて）。**この直しのあとの Studio と Codex の確認は NOT RUN。**
- **PC の Studio 3 回目・Codex 3 回目（ea0c803・22:30〜22:50 JST）**: 測れた項目は PASS（QA-011 の記録の 3 行目）。Codex は P0 なし・P1 2 件（新しく入れた「かべの先読み」が、こえられる段・すりぬける体を見て早く飛ぶのをやめる／うすいガラスは 1 こま目と体のはしで見のがす）。Studio でも、リングのふちでリングアウトまでに受けた回数が あり 12・2・5 回 / 切り 1・3 回と、手前に止まる回が出た。**直し: かべの先読みを外した**（かべ・屋根・ガラスの動きは 2 回目に PASS した 70e9938 と同じ形にもどる）。うすいガラスは Studio で 11 回ふっとばして 1 回もぬけていないので、先読みなしで進める（残るおそれとして PR に書いた）。神さまの合格の条件は 2.8 秒以内に。**自動保存の版 794〜799 は公開に使わない。先読みを外したあとの Studio（リングのふちを あり・切りで 10 回ずつ）と Codex は NOT RUN。**
- **PC の Studio 4 回目・Codex 4 回目（0504b2c・23:20〜23:45 JST）**: ジム・ガラス・error は PASS。**リングのふちは FAIL が 2 つ。** (1) すぐ先（1.36 studs）がジムのかべの西のふち: スパー「つよい」でリングアウトまでに受けた回数が あり 中央 2.5 回（最大 25 回）/ 切り 中央 1 回（最大 2 回）。あり はかべからマットの中へ 1 stud ほど多くはね返る。先読みを外しても残ったので、先読みのせいではなかった。(2) かべのない東のふち: スパーは あり 中央 1.5 / 切り 1 で同じ。同じ距離の bump では、ふちぎりぎりの 2 つの条件（ふちまで 6.0 から 5.8・向こうのふちの 0.23 手前で止まる 12.8）だけ、切りは出て あり は出ない。マットの上では、切りが書いてある距離より 0.5 ほど長く、あり は 0〜0.3 短く止まる（ジムの床では同じ）。
- **直し（Codex 4 回目 P1 と (1)）**: かべで止まった時は、横の速さも 0.6 倍にもどす（速く当たった分だけ大きいはね返りを、前の大きさに）。リングの戦いで、マットのふちの外へ出ている体は立たせない（すき間へ落ちる動きを前と同じに）。**(2) は直していない**（Claude の読み: すぐ立つと、ねたまま すべる分が無くなるため。「すぐ起き上がる」の作りそのものなので、ふちぎりぎりでは 0.5 stud ほど出にくい。PR に書いた）。Codex の P2（ふつうの技のあと 1 秒ほどワープが「いそがしい」になる・立てるかの確かめがレイ 1 本）も直していない。**この直しのあとの Studio（西のふち）と Codex は NOT RUN。自動保存の版 800〜806 は公開に使わない。**
- **PC の Studio 5 回目・Codex 5 回目（0bc2fda・2026-12-24 0:25〜0:35 JST）**: 西のふちのスパーは あり 中央 2・最大 5 / 切り 中央 1・最大 2（4 回目の あり は最大 25）。良くなったが、切りとの差は残る。東のふちのぎりぎりの差も残る。ほかは PASS。Codex は P0 なし・P1 1 件（ふちぎりぎりで、同じ 1 発が片方の設定だけリングアウトになる）。**これは「すぐ立つ」ことと引きかえの差なので、おすすめの「リングでもすぐ立てるままにする」で進める（Ryota さん 2026-12-09「おすすめがあるなら承認なしで進めて」の決まり。リングの中だけ前の起き上がりにもどす案は取らなかった。あとから変えるなら `FLY.QUICK.STAND`）。自動保存の版 807〜813 は公開に使わない。**

## CUT-TOWNSPAR-001 街の「ガネーシャをよぶ」を取りやめ — Claude 2026-12-23

> ブランチ `claude/remove-town-spar-call`（main 95b1aa0 の上）。Ryota 2026-12-23 19:53 JST「ガネーシャをよぶの機能はなくしてしまってよいです」。
- **変えたこと**: `Config.SPAR.TOWN.ENABLED = false`。街のモンコン中に技のボタンの左に出ていた「ガネーシャをよぶ」・強さの板・砂時計・結果の板を作らない（`TownSparUI.init` が前からこのスイッチを見ている）。サーバーは「よぶ・終わる・もう一度」を受けない（`TownSparService.onRequest` と `call()`）。
- **気をつけた所**: `TownSparService.init` は当たりの組 `TownSparCoach`・`PlayerBodies` も作っていて、街の神さま・ナカマル・SizeService・TownSolidify が同じ組を使う。前のままスイッチを切ると init ごと止まり、神さまの体が子の体とぶつかるようになるので、組を作る所と体を組に入れる所は切っても動くようにした。
- **変更ファイル**: `src/shared/Config.luau`（1 行とコメント）・`src/server/TownSparService.luau`（init と onRequest）・`docs/SPEC.md`（FR-2C.31 を取りやめに）・`feature_list.json`（TOWN-SPAR-001 に deferred）・`progress.md`。
- **変えないもの**: ジムのスパー（ガネーシャと練習）・ミッションの「スパーに勝とう」（ジムでできる）・保存データ・§8 の凍結値・訳の表（文は Config に残るので i18n はそのまま）。コードのファイルは消していない（ほかのスレッドが Config.luau などを直している最中なので、ぶつからない小さな変更にした。`true` でもどる）。
- **確かめ（クラウド）**: rojo build 7.7.1・漢字・訳・pipeline・札・guard のチェック PASS。main 629837c を取りこんだ 7964f19 でも PASS。
- **確かめ（PC・2026-12-23 20:43〜20:58 JST・7964f19・1 人の Studio Play 2 回・place は保存なし）**: (1) 街でモンコンを着けても TownSparCall が無い PASS（PC と Galaxy A06 横向きのエミュレーター） (2) 技のボタン・ジャンプ・「大きく」PASS (3) TownSparCoach と PlayerBodies／TownWalkers／TownSparCoach どうしはぶつからない設定 PASS・13 倍でクリシュナに技を当てると HP 200→155 でふっとぶ (4) ジムの「ガネーシャと練習」が始まる PASS（勝ち負けと ✓ の保存は NOT RUN） (5) 出力に TownSpar のエラー・warn なし PASS。切ってあるサーバーへ call・sync・again・stop を送っても返事 0。**NOT RUN**: 2 人以上・スマホ実機・iPhone のエミュレーター。
- **Codex レビュー（1 回・CUT-TOWNSPAR-001-A1・origin/main...7964f19）**: VERDICT PASS・P0〜P2 なし。P3「SPEC FR-2C.31 の確かめの欄が、取りやめる前のまま」→ 同じブランチで直した。
- **気をつけること**: 20:43〜20:58 JST の間にできた place の自動保存の版には、マージ前のこの PR のコードが入っている。公開には使わない。
- **人が Studio Play で見る 5 項目**: (1) 街でモンコンを着けても「ガネーシャをよぶ」が出ない (2) 技のボタン・ジャンプ・「大きく」が今までどおり押せる (3) 街の神さまに技を当てると勝負が始まり、神さまの体とぶつからない（すりぬける） (4) ジムの「ガネーシャと練習」のスパーが今までどおり始まる (5) サーバーの出力に TownSpar のエラーがない。

## 12/24 に公開する版の候補の確認（RUSH-CLEAR-001＋NEXT-GOAL-001） — Claude 2026-12-23

> 対象 b450f33（RUSH-CLEAR-001 d7dae99 ＋ NEXT-GOAL-001 ece6c7d）。PC の Studio で `/qa-regression release`。
- **結果**: FAIL 0。QA-001〜009 PASS（一部 NOT RUN）・QA-010（2 人以上・人だけ）NOT RUN。足した確認 A〜F（A06 横向き・1 人）PASS。RUSH-CLEAR-001 は台本で動かした 2 人テストも PASS（d7dae99）。
- **NOT RUN と理由**: 乗り物をこわす・5 分でもどる（自動で見分けられない・待っていない）／神さまの技の札の重なり（札の場所を自動で見つけられない）／ロッカーの入り直し（保存を止めて確かめた）／スマホでボタンを指で押す・A06 以外の端末・実機（エミュレーターでクリックが届かない）／3 人以上・人の 2 人プレイ／実寸の 60 秒の上限（MAX を短くして代わりに確かめた）。
- **重さの基準（はじめての記録）**: 13 倍で 60 秒こわし続けて、サーバー 1 こま p50 16.9 ms・p95 18.1 ms・最大 19.9 ms、PC 60.8 こま／秒。
- **Codex**: RUSH-CLEAR-001 は A2 で PASS。NEXT-GOAL-001 は A1〜A4（PC のフォルダの起動スクリプトの上限 4 回を使い切り）。A4 は P0・P1 なし、P2 3 つを残した（縮んでいる最中に体験が終わると案内が出る／次に光らせるビルがない時も案内が出る／見回りの間に街を出てもどると残る。どれも最長 90 秒でミッションの行はもどる）。
- **数字（公開後に見る）**: 初回完走率 50% 以上・tryCombo から rushStart 70% 以上。今は未確認。
- **PC の自動の保存の版 765〜775 は使わない**（マージ前のコードか、確かめのしかけ入り）。公開中は 764。

## NEXT-GOAL-001 体験のあとの目当てを「次の光るビル」1 つに — Claude 2026-12-23

> ブランチ `claude/next-goal-001`（main 95b1aa0 の上）。オーナー 2026-12-23 18:27 JST の任務書の 2 番。
- **変更ファイル**: `src/shared/Config.luau`（`ONBOARD.GIANT.NEXT_GOAL`・`TEXT.combo_done_next`）・`src/server/OnboardService.luau`（ほめる文）・`src/server/RushService.luau`（属性 `FirstGoal` を付ける・外す）・`src/server/TownGiantService.luau`（「土はにわが来た！」の知らせを出さない）・`src/client/RankHud.luau`（ミッションの行をかくす）・`i18n/ui.json` と `src/shared/LangData`（10 言語）・`docs/SPEC.md`・`docs/SAFETY_MATRIX.md`・`feature_list.json`。
- **設計とのちがい**: 任務書は「ほかの目的の案内を重ねない」。今のコードで体験の直後に重なるのは、左上のミッションの行と「土はにわが来た！」の知らせの 2 つだったので、その 2 つを対象にした（Claude の読み）。
- **変えないもの**: `Config.RANK.CHAIN` の順番・ミッションの数え・土はにわ・光る輪（NEXT-RING-001）・§8。
- **人が Studio Play で見る 5 項目**: (1) 体験の終わりに「次の光るビルも ドカーン！」が出る (2) そのあと左上はランクの帯だけで、ミッションの行がない (3) 「土はにわが来た！」が出ない（土はにわは来る） (4) はじめてのラッシュが終わるとミッションの行がもどる (5) スマホ横向きで字が切れない。
- **確かめ（クラウド）**: luau-compile・かっこ・rojo build・漢字・翻訳・check-pipeline PASS。Studio・スマホ横向き・2 人以上・実機は NOT RUN（PC で行う）。
## RUSH-CLEAR-001 はじめてのラッシュにウェーブ 1 を割りこませない — Claude 2026-12-23

> ブランチ `claude/rush-clear-001`（main 95b1aa0 の上）。オーナー 2026-12-23 18:27 JST の任務書（12/30 までに HEP 100）の 1 番。
- **もとの数字（版 748・行動の記録 40 行）**: tryStart 33・trySmash 27（82%）。ラッシュを始めた約 20 回は 15〜45 秒で帰り、rushDone は 0。版 753（1 回目 30 秒）と版 764（みんなで ○点）の効果は未確認。
- **変更ファイル**: `src/shared/Config.luau`（`TOWN_GIANTS.RUSH_CLEAR`）・`src/server/TownGiantService.luau`（tick で、phase が wait・wave が 0 の間だけ nextAt を送る。起点 `rushHoldFrom` は 1 つ）・`src/server/RushService.luau`（1 回目のラッシュ中の子がいるかを答える関数を入れる）・`docs/SPEC.md`・`docs/SAFETY_MATRIX.md`・`feature_list.json`。
- **変えないもの**: 始まっているウェーブ・ウェーブ 2 からあと・敵の強さ・点・§8。
- **人が Studio Play で見る 5 項目**: (1) はじめての体験のあと、ビルをこわしてラッシュが始まる (2) ラッシュの 30 秒の間、土はにわの集団（ウェーブ 1）が来ない (3) ラッシュが終わって約 8 秒後にウェーブ 1 が始まる (4) ラッシュをしないで待つと、前と同じ 20 秒ほどでウェーブ 1 が始まる (5) エラーと警告なし。
- **確かめ（クラウド）**: luau-compile・かっこ・rojo build・漢字・翻訳・check-pipeline は PR の表のとおり。Studio・2 人以上・実機は NOT RUN（PC で行う）。

## STUDIO-ORG-004 受け入れを公開する版ごとに変える・ゲームの芯を確定 — Claude 2026-12-22

> ブランチ `claude/studio-org-004`（main 4d16c2a の上）。Ryota 2026-12-22 8:17 JST、決定カード「受け入れの決まりを、版ごとの受け入れに変えますか」で「版ごとの受け入れに変える」。8:18 JST「ディレクター役が基準にする「ゲームの芯」5 本がこれでよいです。」
- **変えた決まり**: 受け入れは、機能ごと（`passes`）ではなく公開する版ごと。条件は 3 つ（`/qa-regression release` の全数が FAIL 0・NOT RUN の一覧が持ち主に届いている・持ち主がその版を公開した）。くわしくは `docs/harness/STUDIO_ORG.md` 5 章。`HANDOFF.md` の G4 の行は「版ごとの受け入れに置きかえ」。
- **変更ファイル**: `docs/harness/STUDIO_ORG.md`（5 章を足し、前の 5 章は 6 章に）・`HANDOFF.md`（G4 の行・`passes` の 4 か所）・`CLAUDE.md`・`AGENTS.md`・`.github/pull_request_template.md`・`docs/RELEASE_CHECKLIST.md`・`docs/PLACE_VERSIONS.md`（公開の行に書くこと）・`docs/harness/EXAMPLE_ROBLOX.md`・`qa/regression/README.md`・`.claude/commands/qa-regression.md`・`docs/DIRECTION.md`（状態を確定に）・`.claude/agents/director-reviewer.md`・`feature_list.json`。
- **変えないもの**: ゲームのコード・`guard.py`・`settings.json`（AI は今までどおり `passes` を立てられない）・Git の権限・公開は Ryota さんが行うこと。`feature_list.json` の `passes` は 1 つも変えていない。
- **Claude の解釈**: (1) `passes` は消さず、「人が遊んで確かめた機能」の印として残す（公開の関門には使わない）。(2) 子どものプレイテスト（`docs/PLAYTEST_PLAN.md`）は版ごとの必須にしない。(3) ディレクターの最終講評は受け入れの条件ではなく、公開を決める材料。(4) `docs/END_TO_END_GAME_LIFECYCLE.md`・`docs/AI_TEAM_WORKFLOW.md` の G4 の文は英語の元の工程表なので直していない（`HANDOFF.md` と `STUDIO_ORG.md` が新しい決まり）。
- **確かめ（クラウド）**: `python .claude/hooks/test_guard.py` ALL PASS・`python scripts/check-pipeline.py` PASS。文書の変更だけなので Studio の確認は対象なし。

## STUDIO-ORG-003 確認の台本の棚（はじめの 10 本） — Claude 2026-12-21

> ブランチ `claude/studio-org-003`（`claude/studio-org-002` の上）。STUDIO-ORG-001 の続き（3 本の 3 本目）。
- **変更ファイル**: `qa/regression/README.md`（回し方・足し方・一覧）・`TEMPLATE.md`・`QA-001`〜`QA-010`（ビルドと静的チェック／入って 30 秒／はじめての 30 秒／リングでコーチと練習／街で吹っ飛ばす／大きな神さま／ロッカー／スマホ表示／重さ／2 人以上＝人だけ）・`feature_list.json`。
- **変えないもの**: ゲームのコード・guard・CI。
- **Claude の解釈**: 10 本は、よく遊ばれる流れと、これまで PR のたびに手で確かめてきた項目（`progress.md`・`docs/harness/EXAMPLE_ROBLOX.md`）から選んだ。**文書と記録から書いた下書きで、まだ 1 回も回していない。** 重さ（QA-009）の「前より 20% をこえて悪くならない」は Claude が置いた仮の線で、はじめの記録を見て直す。
- **確かめ（クラウド）**: 文書だけなので、回した確かめは `python scripts/check-pipeline.py` PASS と、リンク先のファイルがあることだけ。**台本を Studio で回す確かめは NOT RUN**（PC のスレッドで、次の公開の前に `/qa-regression release` を回す）。

## STUDIO-ORG-002 パイプラインの欄と、関門のコマンド 3 つ・サブエージェント 2 つ — Claude 2026-12-21

> ブランチ `claude/studio-org-002`（`claude/studio-org-001` の上）。STUDIO-ORG-001 の続き（3 本の 2 本目）。
- **変更ファイル**: `scripts/check-pipeline.py`（新しい・`feature_list.json` の `stage`・`kpi`・`kill`・`review_due`・`wip_exempt` の形と、本制作 2 本・試作 3 本の上限を確かめる。自分のテストつき）・`.github/workflows/ci.yml`（その 1 行）・`.claude/commands/greenlight.md`・`qa-regression.md`・`postmortem.md`・`.claude/agents/director-reviewer.md`・`qa-planner.md`・`.claude/README.md`・`CLAUDE.md`（道具の 1 文）・`docs/harness/STUDIO_ORG.md`（4 章 道具）・`docs/harness/templates/feature_list.template.json`・`feature_list.json`。
- **変えないもの**: ゲームのコード・guard（`guard.py`・`settings.json`）・Git の権限・マージの手順・`passes` の決まり。前からある 141 項目には段を入れていない。
- **Claude の解釈**: 今どの機能が進行中かは、ほかのスレッドの様子が分からないので、この PR では段を 1 つも入れていない。新しい機能から、進行管理の役（コーディネーター）が入れる。ハーネスの作業（STUDIO-ORG-*）には段を付けない。
- **確かめ（クラウド）**: `python scripts/check-pipeline.py` PASS（中のテスト 7 通り＋今の `feature_list.json`）・ひな形の `feature_list.template.json` も PASS・`python .claude/hooks/test_guard.py` ALL PASS・`python scripts/check-mcp-sync.py` ALL PASS・`ci.yml` は YAML として読める。コマンドとサブエージェントを実際に動かす確かめは NOT RUN（PC のスレッドで、次の新しい機能のときに初めて回る）。

## STUDIO-ORG-001 スタジオ体制（ディレクター役・6 つの段の関門）の文書とひな形 — Claude 2026-12-21

> ブランチ `claude/studio-org-001`（main 90bfc50 の上）。Ryota 2026-12-21「スクエア・エニックスのような開発体制のハーネスを提案してください」。提案（Claude Doc）の 3 案のうち、おすすめの「中」を、2026-12-09「おすすめがあるなら承認なしで進めて」で進めた。3 本に分けた 1 本目（文書）。
- **変更ファイル**: `docs/harness/STUDIO_ORG.md`（新しい・役と 6 つの段）・`docs/DIRECTION.md`（新しい・ゲームの芯の下書き）・`docs/harness/templates/` の DIRECTION／GREENLIGHT／POSTMORTEM／QA_SCRIPT のひな形・`docs/harness/install.py`（5 つを写す）・`docs/harness/README.md`・`docs/harness/HARNESS_RULES.md`（11 章の案内）・`feature_list.json`。
- **変えないもの**: ゲームのコード（`src/`）・guard・Git の権限・マージの手順・凍結仕様・`passes` の決まり・`HANDOFF.md` の表 D と G4。
- **Claude の解釈**: `docs/DIRECTION.md` の芯 5 本と「作らないもの」は、これまでの Ryota さんの決定から Claude が拾った下書き。承認されるまで、ディレクターの講評は「下書きの芯にもとづく」と書く。
- **確かめ（クラウド）**: `python docs/harness/install.py <空のリポジトリ>` で 5 つが写る PASS・`python .claude/hooks/test_guard.py` ALL PASS・`python scripts/check-mcp-sync.py` ALL PASS。Studio の確認は要らない（文書とインストーラーだけ）。
- **Ryota さんに見てほしい所**: (1) `docs/DIRECTION.md` の芯 5 本でよいか (2) 同時に本制作 2 本・試作 3 本まででよいか (3) 受け入れ（`passes`）を版ごとに変えるか（この PR では変えていない）。

## GODS-FIGHT-001 神々とのバトルを、パンチとキックの打ち合いと大きなふっとびに — Claude 2026-12-16

> ブランチ `claude/gods-fight-001`（main 7206553 の上）。Ryota 2026-12-16「神々とのバトルは、アクションが分かりにくくてすぐ飽きてしまいます。もっと激しくパンチやキックを打って、お互い大きく吹っ飛ぶようにしてください。」
- **読み方**: 今の本番の「神々とのバトル」＝実寸の街の大きな神さま 30 体（TOWN-GODS-GIANT-001）。技は「うでを頭の上へふりかぶって下ろす」1 つ・ふみつけだけで、打たれた子のふっとびは 60 studs（13 倍の体 1 つぶん）、神さまは 13 倍の技でも 26 studs 下がるだけだった。
- **変更ファイル**: `shared/Config.luau`（TOWN_GODS.GIANT.FIGHT）・`server/TownGiantService.luau`（技の名前・神さまのふっとび launchGod・子のふっとび knockKid・状態 fly/land）・`server/TownGodsService.luau`（res.fight）・`client/TownGiants.luau`（7 つの技の形・技の名前の札・衝げき・ふっとぶ動き）・`i18n/ui.json`（ふみつけ）。
- **変えないもの**: 合図の長さ・赤い輪の大きさと場所・HP をへらす数（LEVELS）・よけ方・§8・人どうし・ジム・大はにわ（ウェーブ）。新しい Remote・保存なし。`FIGHT.ENABLED = false` で前と同じ。
- **人間が Play で見る 5 項目**: (1) 13 倍で神さまに近づくと、頭の上に「ジャブ」「ハイキック」などが出て、かまえ→打ちぬく形が分かる (2) 赤い輪の中で打たれると、山なりに大きく飛んで回り、起き上がれる（HP が少ないほど遠く） (3) こちらの技で神さまが山なりにふっとび、着地して起き上がる（前げり・スマッシュキックは合図も止める） (4) 起き上がってすぐはふっとばず、神さまも打ち返してくる (5) スマホ（横）で技の名前と輪が読める・重くならない。
- **PC Studio 1 人 Play（2026-12-16・Studio MCP）**: 8 つの技の名前 PASS・形 PASS（ミドル/ハイキックは真横に上げるだけで分からなかった → 回しげりの形に直した）・技の名前が神さまの名前の札に重なった → 「！」→ 技の名前 → 神さまの名前の順に直した・13 倍の子のふっとび PASS（HP 82 で 256 / 32 で 366 / 21 で 513 studs、約 3 秒で立てる、ビルにめりこまない）・神さまのふっとび: 42 秒で 1 回しか飛ばなかった（13 倍の技の 0.45 秒のおそれで合図の間に当たる）→ 前げりも合図を止める・距離 120/210/340 に → 40 秒に 5〜6 回（239〜487 studs）・打ち返し PASS・iPhone 16 / Galaxy A06 横 PASS・サーバー p95 19.0 ms・warn/error なし。NOT RUN: 2 人以上・実機・人の手。

## TOWN-SMASH-ALL-003 神社仏閣以外のすべての建物を吹っ飛ばせるようにする — Claude 2026-12-15

> ブランチ `claude/town-smash-all-003`（main 06aee1f の上）。Ryota 2026-12-15「吹っ飛ばせない建物がいくつかありました。神社仏閣以外のすべての建物は吹っ飛ばせるようにしてください。」
- **調べ方**: PC の Studio で 1 人 Play し、街の見えている大きな部品のうち、サーバーが SmashId を付けていない物を一覧にした（236 けんがこわせる状態）。こわれなかった建物 = 名所 100 の建物（Town13LM100 の部品はぜんぶこわれない作りだった）・モール（Town13Mall）・柳橋の市場（Town13River）・博多の商店街（アーケード）・天神の美術館と友泉亭と地下街の入口（Town13Tenjin のメッシュが 1 つにまとまっていた）。
- **作り**: `TownSmashService` に ②''（一覧の外の建物）を足した。区画のモジュールが部品に属性 `TownId` と `Smashable = true` を付けると、同じ TownId の部品を 1 けんにまとめる（当たり・見た目・Night_・看板）。四角は当たりの部品ごと（うすい床はのぞく）。③ の四角での拾い・⑤ のまとめには入れない。
- **こわせるようにした物**: 名所 26 か所（`Town13LM100.BREAKABLE`）・モールの棟（看板ごと）と立体駐車場・柳橋の市場・博多の商店街・天神の美術館の棟・友泉亭の大広間と茶室・地下街の入口 3 つ。
- **こわれないまま**: 神社・お寺（警固・水鏡・護国・鳥飼・承天寺・聖福寺・崇福寺・十日恵比須・紅葉八幡・愛宕・香椎宮・志賀海・博多千年門・櫛田・筥崎・住吉・東長寺・天満宮・竈門・春日・宗像・宮地嶽・五重の塔・浮見堂）、山・島・浜・干潟・公園・遺跡・城あと・橋・ダム・高架と駅の台・舁き山・ロボの台。
- **メッシュ**: `assets/blender/town13_tenjin_kit.py` で美術館の棟・大広間と茶室・地下街の入口を別の MeshPart に（三角形は同じ 1692）。`town13_tenjin.fbx` を PC で上げ直す。上がるまでは、その 3 つはこわれない（ほかは前と同じ）。kit の置き場所の確かめは、都市高速（高架の道）を見ないようにした（外わくの四角が街のほとんどをおおって、前から NG になっていた）。
- **確かめ（クラウド）**: `rojo build`・`luau-compile`・`i18n.py --check --strict`・`check-kids-kanji.py`・`check-luau-brackets.py`・`gen-town13-smash.py --check` OK。
- **人間が Play で見る 5 項目**: (1) 街でモンコンを着けて、モールを 10 回たたくと吹っ飛ぶ・5 分でもどる (2) アジア美術館・アウトレットなど名所の建物も吹っ飛ぶ (3) 神社・お寺（櫛田・承天寺など）はたたいてもこわれない (4) 博多の商店街・柳橋の市場が吹っ飛び、床は残る (5) 13 倍の体で 1 発、大はにわのふみつけでも名所の建物がこわれる

## TOWN-GODS-GIANT-001 街の神さまも大きくなり、大きい子だけをおそう — Claude 2026-12-15

- 依頼: オーナー 2026-12-15「神々も大はにわと同じく巨大化させて、大きいときだけ襲ってくるようにして。」
- 作ったもの: 実寸の街で、神さま 30 体を TownGiantService の「住んでいる大きな体」として出す（`TownGiantService.addResident`）。大はにわと同じ決まりで、街のモンコンの 13 倍の子だけを打つ。ウェーブの数には入らない・建物はふまない・自分の場所から遠くへ追わない・子が遠いと止まって待つ。HP 0 でアンカレPとランクのパワー、45 秒あとに出し直す。見た目はクライアントが `ReplicatedStorage.TownGodLooks` の見本（R15）を写して大きくし、関節を回す。SPEC FR-2C.53。`Config.TOWN_GODS.GIANT`（ENABLED = false で前の 1 倍の神さまと総攻撃）。
- 確かめ（クラウド）: rojo build・luau-compile・i18n --check --strict・漢字・かっこ。
- NOT RUN（クラウドでは動かせない）: Studio の Play・スマホ表示・大きくした神さまの見た目（関節の向き・足が地面につくか）・2 人以上・実機。

## TOWN-GIANT-001 街を歩き回る「大はにわ」と戦う（ウェーブ） — Claude 2026-12-15

> ブランチ `claude/town-giant-001`（main 81f8bad の上）。Ryota 2026-12-15「福岡市内の街に進撃の巨人の巨人たちが徘徊して、大きくなったプレイヤーを襲って戦えるようにして。世界の人が30分以上、楽しく戦えるゲームにしてほしいです。」
- **読み方**: ほかの作品の巨人はまねない（権利・Roblox の規約・ナカマルと同じ）。九州のはにわから作ったオリジナルの「大はにわ」が街をうろつき、街のモンコンの 13 倍の子をおそう遊びにした。3 案のうち中（ウェーブつき）。設計メモ `docs/proposals/town_giant_001/README.md`。
- **変更ファイル**: `server/TownGiantService.luau`（新・場所・ねらい・合図つきの技・HP・ウェーブ）・`client/TownGiants.luau`（新・体・札・赤い輪・たおれる動き）・`server/StreetFightService.luau`（foeHit・heal・attackOf・13 倍の時間を数えない間）・`server/TownSmashService.luau`（smashAround）・`client/SmashHud.luau`（上の帯に「ウェーブ 3　残り 2体」）・`shared/Config.luau`（TOWN_GIANTS）・`Main.*.luau`・`i18n/ui.json` 12 文 × 7 言語・`docs/SPEC.md` FR-2C.52。
- **作り**: 大はにわの体は Roblox の部品ではなくサーバーの数字（Workspace.TownGiants の属性）。見た目は各クライアントが作る（物理なし・最大 5 体）。新しい Remote なし・保存なし・§8 は変えない。
- **確かめたこと（クラウド）**: `rojo build`・`luau-compile`（構文）・`i18n.py --check --strict`・`check-kids-kanji.py`・`check-luau-brackets.py` OK。Studio・スマホは PC で（NOT RUN）。
- **人間が Play で見る 5 項目**: (1) 街でモンコンを着けて大きくなると、20 秒ほどで「ウェーブ 1！」と大はにわが出て近づいてくる (2) 赤い輪の外へ出ると当たらない・当たると HP がへって少しふっとぶ (3) 技を当てると札の HP がへり、たおすと飛んで光になって消える (4) 全部たおすと「クリア！」で HP がもどり、次のウェーブで数がふえる (5) 1 倍・モンコンなしでは打たれない／スマホで札と輪が見える。

## REPORT-WHO-001 スタッフへの知らせで、だれが送ったかを分かるようにする — Claude 2026-12-14

> ブランチ `claude/report-notify-who-001`（main f8f8c1d の上）。Ryota 2026-12-14「slackに送られるメッセージを見ても、誰が送ったか分からないので対応することができません。改善して」。
- **読み方**: Roblox「ユーザーのプライバシーと外部の連携」（DevForum 2026-06-02）は、ユーザー ID・ユーザー名・表示名をチャットアプリ（Slack）へ送ることを禁止し、ゲームを動かす基盤・開発の道具は許している。そこで、名前・ID は Roblox の DataStore にだけ残し、Slack には受付番号を出して、スタッフが Creator Hub で番号から引けるようにした。
- **変更ファイル**: `server/ReportNotifyService.luau`（受付番号・おおまかな場所・DataStore `StaffReports_v1` への記録・30 日より古い記録の削除・Slack の文）・`shared/Config.luau`（RECORD_* と CLEANUP_*、子ども向けの 2 文）・`i18n/ui.json` 2 文 × 7 言語・`shared/LangData/*.json`・`docs/SPEC.md`（FR-4.4 と HttpService の例外）。
- **記録の中身**（キー = 受付番号 `YYYYMMDD-XXXX`・日本時間の日付）: 時刻・種類・場所・押した人（userId・name・displayName）・同じサーバーにいた人（30 人まで）・placeVersion・JobId。SetAsync の userIds に全員を付ける。
- **Slack の文**: 受付番号・種類・時刻（日本時間）・場所（試合中／街（地区名）／ジム・広場など）と、Creator Hub での見方。名前・ID・サーバー番号は出さない。記録に失敗したときはその旨を出す。
- **子どもの画面**: 送れたら「番号は K7MX」を出す。パネルの注意書きは「送った人の名前は、スタッフだけが見られるよ」。
- **確かめたこと（クラウド）**: `i18n.py --check --strict`・`check-kids-kanji.py`・`check-luau-brackets.py` OK・`luau-compile` で 2 ファイルの構文 OK。
- **人間が Play で見る 5 項目**: (1) 通報 → スタッフに知らせる → 種類を選ぶと「番号は ○○○○」が出る (2) Slack に受付番号・時刻・場所が出て、名前・ID が出ない (3) Creator Hub → データストア → StaffReports_v1 でその番号に押した人の名前が入っている (4) スマホ表示で文がはみ出さない (5) 出力にエラーがない

## LM100-TALK-002 名所の札をタップ →「どんな所か」「なるほど！」「キックボクシングで例えると」の 3 ページ — Claude 2026-12-12

> ブランチ `claude/landmark-tag-3pages`（main e59ad03 の上）。Ryota 2026-12-12「ランドマークのテキストをタップすると、概要詳細、なるほど、キックボクシングに例えると、を記載してください。」
- **読み方**: 札 109 か所のうち、もとの 35 か所（LandmarkBook）はもう 3 ページ（#221・#251）。新しい 74 か所（LandmarkBook100）は 1 ページだけだったので、naruhodo・kick（と英語 en2・en3）を足して 109 か所すべて 3 ページにした。板（LandmarkTalk）の形は変えない（カードに naruhodo・kick があれば 3 ページになるしくみ）。
- **変更ファイル**: `shared/LandmarkBook100.luau`（74 か所 × 4 項目）・`client/LandmarkTalk.luau`（コメントだけ）・`i18n/lm100_more.json`（148 文 × 7 言語）・`shared/LangData/*.json`・`docs/proposals/lm100_talk_002/README.md`（事実の一覧と確かめ方）。
- **文の長さ**: 日本語は 1 ページ 66 字まで（いままでの最長 70 字より短い・英語ありで 6 行に入る）。
- **確かめたこと（クラウド）**: `i18n.py --check --strict`・`check-kids-kanji.py`・`check-landmark-tags.py`・`check-luau-brackets.py` OK。Studio・スマホは PC で。
- **人間が Play で見る 5 項目**: (1) 新しい名所（例: 長浜の屋台・博多千年門）の札をタップすると 1 / 3 → 2 / 3「なるほど！」→ 3 / 3「キックボクシングで例えると」(2) 「次」「×」が効く (3) iPhone 横で本文がはみ出さない (4) 英語の表示で en2・en3 が出る (5) 出力にエラーがない

## CUT-PLAY-001 しっぽ取り・ラリー・タオルとどけを削除 — Claude 2026-12-10

> ブランチ `claude/remove-tail-rally-signal`。Ryota 2026-12-10「以下機能は削除してください。しっぽ取り、ラリー、タオルとどけ」。
- **消したファイル**: `server/TownTail.luau`・`TownTailService.luau`・`TownSignal.luau`・`TownSignalService.luau`・`TownRally.luau`・`RallyService.luau`、`client/TownTailUI.luau`・`TownSignalUI.luau`・`RallyUI.luau`。
- **直したファイル**: `Main.server.luau`（init と TailPlaying/SignalPlaying の見方）・`Main.client.luau`・`FukuokaTown.luau`（台・コートを作らない）・`Remotes.luau`（TownTail・TownSignal）・`Config.luau`（SMASH.RALLY・TOWN_TAIL・TOWN_SIGNAL・PLAY_BEACON の 3 行）・`UI.luau`（左の板の表）・`SmashCombatService.luau`（ラリーのコートの「子どうしの技が当たらない円」と inRallyArea）・`TownGodsService`/`TownRobotService`/`TownSparService`（コートで待つ決まり → 水の中だけ）・`Town13Play.luau`（SKIP の Rally）・`scripts/gen-town-traffic.py`（よける物の読みこみ先）・`i18n/ui.json` 39 行と LangData。
- **保存データ**: 3 つとも保存しない遊び（PlayerData・アンカレP・バッジに項目なし）なので、DataStore の形は変えない。
- **確かめたこと（クラウド）**: `i18n.py --check --strict`・`check-kids-kanji.py`・`check-luau-brackets.py`・`check-mcp-sync.py`・`gen-town*.py --check` 10 本 OK。
- **人間が Play で見る 5 項目**: (1) 扉を出た広場にしっぽ取り・タオルとどけの台がない (2) 百道の浜にラリーのボールとコートがない (3) 遠くの札は「写真の台」だけ (4) 街のスパー・神さま・ナカマルがふつうに始まり、終わる (5) 出力にエラーがない（PC・スマホ表示）

## TOWN-MALL-001 / TOWN-ROBOT-001 ショッピングモールとロボ「ナカマル」 — Claude 2026-12-09

> ブランチ `claude/town-robot-mall`（main 8ffe609 の上）。Ryota 2026-12-09「ららぽーと福岡をジオラマに追加して、ガンダムも配置してください。ガンダムも1発攻撃したら動いてプレイヤーと対戦できるようにして」、続けて「すべてのランドマークは本物のようにクオリティの高いものをBlenderで再現して取り込むようにして」。
- **読み方**: 実在のロボット作品は形・名前・色をまねると権利と Roblox の規約にふれるので作らず、同じ場所にオリジナルのロボ「ナカマル」を立てた。モールも FUKUOKA LANDMARKS の決まりどおり、名前・ロゴ・特徴的な形はまねない。
- **モール**（`server/Town13Mall.luau`・`assets/blender/town13_mall_kit.py`）: 南の道の先（x −111〜−74・z 164〜242・`Town13Layout.LOTS.mall`）。公開された数字（店の棟 地上 5 階・立体駐車場 地上 7 階）から、5 階の白い棟・まん中の大きなガラスの入口とひさし・木の色のたてルーバー・西のかどのガラスの塔・屋上の駐車場・立体駐車場・広場の木と街灯とだ円の芝生。t13s_mall.fbx 7,324 三角形・画像の組 dazaifu（上げ済み）。当たりは 8 箱（kit.json と Luau の表が同じかを台本が確かめる）。メッシュが無いうちは色つきの箱。
- **ロボ**（`server/TownRobotService.luau`・`assets/blender/town13_robot_kit.py`）: 広場の台の上で止まっている（Anchored）。街のモンコンの子が 1 発当てると目が光って「ピピッ…起動！」、1.6 秒あとから 1 対 1（SparCoach・ふつう・すき 0.8 倍）。ロボを 3 回強くふっとばすと勝ち・子が 3 回で負け・120 秒で時間切れ。おわったら台へもどって 6 秒休む。体は R15 の箱を人の大きさで作って `ScaleTo(2)`（約 10 studs）。見た目は t13r_robot.fbx（42 部品・6,024 三角形・画像なし・色は Luau）で、`Config.TOWN_ROBOT.MODEL` が nil のあいだは箱と玉の同じ色の体。
- **ほかの変更**: `SmashCombatService.setWandererHook` を足していく表に（神さまとロボの 2 つ）。`CoachDummy.create` に opts.model。i18n に 15 文（7 言語）。
- **確かめたこと（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py`・`i18n.py --check --strict`・`gen-town13-*.py --check` 6 本 OK。Blender の 2 本の台本で FBX と絵（docs/proposals/town13_mall/・town13_robot/）。Luau の実行・Studio・スマホは PC で（NOT RUN）。
- **PC でやること**: t13s_mall.fbx・t13r_robot.fbx を Model として上げる → `build_town13.luau` の Town13Mall の番号・`Config.TOWN_ROBOT.MODEL` を入れる → Edit で build_town13 を流して保存 → Play でロボの勝負・スマホ表示。

## PLAY-LOG-005 書けているのに失敗あつかいになる束の対策と原因の手がかり — Claude 2026-12-14

> ブランチ `claude/play-log-redirect`（main の上）。PLAY-LOG-004 のあとも、12/14 11:33〜11:50 に同じ間かくの送り直し（11:33 に行は書けている）が実行数に出た。
- **見立て（未確認）**: Apps Script は doPost のあと 302 で答えの置き場所（script.googleusercontent.com）へ転送する。サーバーによって Roblox が転送をたどらず、302 と空の本文を受けとって not_json の失敗にしている、と考えた。
- **直し**: 3xx で Location が `https://script.googleusercontent.com/` のときは、自分でそこを GET して答えを読む（ほかのドメインはたどらない）。
- **手がかり**: 失敗したときの短い符号（例 `not_json:302`・`timeout:-`）を、つぎに送る束の `diag` に足す。Apps Script は決まった形のときだけ実行ログに `diag …` と出す。エラーの文面・URL・名前・ID は入れない。
- **確かめたこと（クラウド）**: `python scripts/test-playlog.py`（302 のあと置き場所を GET・ほかのドメインはたどらない・diag を送る・届いたら diag を消す を追加）・Code.gs の構文と node のまね・`rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`。

## PLAY-LOG-004 送れない束があっても、ほかの行は送る — Claude 2026-12-14

> ブランチ `claude/play-log-no-block`（main の上）。Ryota 2026-12-14「昨日19時ごろに1時間くらい遊んだはずですが、ログに記録されていません」。
- **わかったこと**: Apps Script の実行数で、12/13 18:57 から 20:16 まで同じ間かく（2・4・8 分のあと 10 分ごと）の doPost が続いていた＝あるサーバーが 1 つの束を送り直し続けていた。最初の 18:57 の doPost でその束の行（18:55 の人）はシートに書かれているので、シートには届いているのにサーバーが応答を読めていなかった（理由はサーバーのログでしかわからない）。`flush` は最初の失敗で止まるので、そのうしろに並んだ行（オーナーの遊び）は一度も送られず、20:16 にサーバーが閉じて消えた。
- **直し**: `flush` は失敗した束があっても、ほかの束もすべて送る。失敗した束だけ同じ id で残す。全部失敗したときだけ間をあける。シートは同じ束を 2 回書かないので、何度送っても重ならない。
- **確かめたこと（クラウド）**: `python scripts/test-playlog.py`（読めない束を 1 つ作り、うしろの行が送られることを追加。前のコードでは失敗することも確認）・`rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`。

## PLAY-LOG-002 プレイ記録に国と地域を足す — Claude 2026-12-12

> ブランチ `claude/play-log-country`（main 6ba1a05 の上）。Ryota 2026-12-12「roblox_play_log に追加して」（シート roblox_access に国・地域の列を足したあと）。
- **ゲーム**: `PlayLogService` が入ったときに `LocalizationService:GetCountryRegionForPlayerAsync` を別に呼び（入った時刻はずらさない）、2 文字の大文字の符号だけを行の `country` に入れる。取れない・形がちがうときは空。
- **シート**: `Code.gs` が H 列「国・地域」に書く（2 文字の大文字だけ・それ以外は空）。前の版のシートには、次に書くときに H 列の見出しを足す。
- **削除の権利**: Roblox の Right to Erasure の Webhook（Creator Hub → Webhooks。URL は Secret と同じ「…/exec?k=合いことば」）が来たら、D 列がその UserId の行をすべて消す（Roblox「RTBF and creators」: 外に置いた記録も消す決まり）。SampleNotification は何もしない。
- **確かめたこと（クラウド）**: `python scripts/test-playlog.py`（27 件。国の符号・形ちがいは空・取れないときは空を追加）・Apps Script を node でまねた確認（H 列の見出しを足す・US は残り式は空・Webhook の試し・合いことばちがい・削除で 2 行消える）・`rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`。

## PLAY-LOG-001 だれが・いつ遊んだかを記録する — Claude 2026-12-09

> ブランチ `claude/play-log-001`（main 6520037 の上）。Ryota 2026-12-09「いつ、だれが、まで分解してログを残すことはできないの？」→ 提案に「それでお願いします」。
- **しくみ**: `server/PlayLogService.luau` が Players の出入りを見て、出たときに 1 行（入った時刻・出た時刻（日本時間）・秒・UserId・ユーザー名）を作る。60 秒ごとに 50 行までの束にして、Roblox の Secrets `PLAY_LOG_URL` の Apps Script の Web アプリへ POST。失敗した束は同じ id で間をあけて送り直す（シート側は同じ id を 2 回書かない）。サーバーが閉じるときは残っている人を「いま出た」として送る。Studio では送らない（`Config.PLAY_LOG.IN_STUDIO`）。
- **シート側**: `scripts/playlog/Code.gs`（「神々のセコンド管理用」の Apps Script に貼る）。合いことば（Script Properties の TOKEN）を確かめ、形がちがう行（式になる名前など）を捨て、シート `roblox_play_log` に足す。180 日より古い行は 1 日 1 回消す。
- **規約**: Roblox「A Reminder About User Privacy and Third-Party Integrations」（2026-06-02）の決まり（ほかの場所での追いかけ・業者や SNS への共有・ほかの人に見せる道具の禁止）に合わせ、見るのはオーナーだけ・ほかへ渡さない・会員の記録と照らし合わせない。SPEC・SAFETY_MATRIX・PUBLISH_CHECKLIST に外部通信の例外 2 として書いた。
- **確かめたこと（クラウド）**: `python scripts/test-playlog.py`（Roblox のサービスをまねた 22 件）・Apps Script の doPost を node でまねた確認（合いことばちがい・送り直し・式の名前・古い行の消去）・`rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`i18n.py --check --strict` OK。Studio と本物のシートへの書きこみは Secret 登録のあと。

## I18N-001c 7 言語の残りの直し（PC の Studio 確認から）— Claude 2026-12-08

> ブランチ `claude/i18n-fix-002`（main da01a39 の上）。PC の Studio 確認（place 版 436）で見つかった残り。
- **ロッカーの色ボタン**「ピンク / 100P / 交かん」: 3 行目の「交かん」だけの行が表になかった → 「交かん」を足した。
- **ひみつのコンボ名**「ワンツー・フック・ロー」「ロー・ミドル・前げり」: 「ロー」「ミドル」だけの語が表になかった → 足した。
- **鍵のかかったずかんカード**の「？」（全角）→ 「?」。
- **ずかんの裏の行き方**「行き方：…」: 区切りで分けると訳せなかった → 「行き方：%s」の型を足した（中の行き方は表の訳）。
- **更衣室の札**（#男子/#남자/#men's）: 本物の札で 3 言語が書いてあるので訳さない（`GymDecor` で NoTranslate）。
- **遊び方の 2・5・7・8 行目**: 英語・インドネシア語・ベトナム語の訳を短くした（スマホで字が小さくならないように）。
- **確かめたこと（クラウド）**: `i18n.py --check --strict`・`test-lang.luau`・`rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py` OK。実際の表を使った置きかえで上の 6 つが訳されることを確認。Studio は PC で。

## I18N-001b 7 言語の直し（Codex P2 2 件）— Claude 2026-12-08

> ブランチ `claude/i18n-fix-001`（main 9811931 の上）。#303 の Codex P2 から。
- **★付きの技の名前**: 当てたことのある技のボタンが「★ジャブ」「今月・★ジャブ」になると、辞書にないので日本語にもどっていた → `LangCore` に「前後の印をはずして訳す」段（byAffix）を足し、★ や ✓ を残して技の名前だけ訳す。
- **ENABLED=false**: `Config.I18N.ENABLED = false` でも言語ボタンが出て切りかえられた → false のときはボタンを作らず（遊び方の題はもとの幅）、`Localizer.set` も何もしない。
- **確かめたこと（クラウド）**: `scripts/test-lang.luau` 34 件・`rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`i18n.py --check --strict` OK。Studio は PC で。
- **人間が Play で見る 2 項目**: (1) 英語で技を当てたあと、技のボタンが「★Jab」のまま英語 (2) `Config.I18N.ENABLED = false` にすると遊び方の板に言語ボタンが出ない

## I18N-001 7 つの言語で遊べるようにする — Claude 2026-12-08

> ブランチ `claude/i18n-7lang`（main d915b61 の上）。Ryota 2026-12-08「以下言語に対応できるようにしてください。英語 / 韓国語 / 簡体字 / 繁體字 / タイ語 / インドネシア語 / ベトナム語」。
- **しくみ**: 画面に出る日本語の文をそのままキーにして、表示するときに訳す（`client/Localizer.luau`・`shared/LangCore.luau`）。最初の言語は Roblox の言語設定（LocaleId）から自動で選び、ヘルプの板の「言語 / Language」ボタンで 8 言語から変えられる（その回だけ・保存しない・サーバーへ送らない）。日本語の人には何も変わらない。訳がない文は英語→日本語の順に出す。
- **訳**: `i18n/ui.json`（ボタン・帯・技など 514 文）と `i18n/long.json`（ランドマークの話・コーチの一言・福岡ずかん 269 文）。`python scripts/i18n.py` で `src/shared/LangData/*.json` を作る。CI は `--check --strict`（新しい画面の文に 7 言語の訳がないと落ちる）。
- **新しい文を足すとき**: `python scripts/i18n.py --missing` で訳のない文を出し、`i18n/ui.json` に 7 言語を足して `python scripts/i18n.py`。
- **確かめたこと（クラウド）**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`i18n.py --check --strict`・`scripts/test-lang.luau`（29 件）OK。Studio は PC で。
- **人間が Play で見る 5 項目**: (1) Studio の言語を English にすると最初から英語 (2) 遊び方の「言語 / Language」で 8 言語を切りかえると、HUD・ロッカー・ずかん・コーチの話がその言語になる (3) タイ語・韓国語・中国語の字が□にならない (4) スマホ横で英語・インドネシア語・ベトナム語の長いボタンがはみ出さない (5) 日本語にもどすと今までと同じ

## SPAR-KEEP-001 スパーではリングアウトしてもモンコンを着けたまま — Claude 2026-12-08

> ブランチ `claude/spar-keep-ready-001`（main 93c81c5 の上）。#301 の Studio 確認（PC・place 版 434）で、ジムのスパーで子が 1 回リングアウトするとモンコンが外れ、ストックが 2 つのこっているのに 5 秒後にスパーが終わった。
- **原因**: リングアウトで必ず `setReady(false)` → だれもモンコンを着けていない扱い（`checkAbandoned`・ABANDON_SECONDS）で練習ごとやめになっていた。
- **変えたこと**: `SmashCombatService` の hooks に `keepReady` を足し、スパーの子（ストックがのこっているとき）だけモンコンを外さない。お知らせは「リングの外へ！ のこり ◯ 回。そのままリングにもどろう」（`Config.SPAR.TEXT.ringout_keep`）。ストック 0 は今までどおり「おしい！」で結果へ。
- **変えないこと**: スパー以外（試合・ふつうの練習・街）のリングアウトでモンコンが外れる決まり。ストック・ゲージ 0・2 秒無敵・出直す場所。
- **確かめたこと（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py` OK。`rojo build` は CI。Studio は PC で。
- **人間が Play で見る 4 項目**: (1) スパーで 1 回リングアウトしても頭のモンコンが着いたまま・「のこり 2 回」と出てそのまま続く (2) 3 回リングアウトで「おしい！ もう1回？」 (3) スパーのとちゅうで自分でモンコンを外すと今までどおりやめになる (4) 2 人の試合・ふつうの練習のリングアウトでは今までどおり外れる

## RING-GAP-001 リングとかべのすき間でくり返し打たれない — Claude 2026-12-08

> ブランチ `claude/ring-gap-001`（main 397ad01 の上）。#300 の Studio 確認（PC・place 版 433）で、強いコーチに押された子がリングのはしとジムのかべの間に入り、リングアウトにならないままくり返し打たれた。
- **原因**: リングアウトは「ふちから 1.5 studs より外」か「体の中心がマットより 2 studs 下」。すき間が 1.5 studs よりせまく、リングの台が低いので、床に立っても体の中心はマットの 2 studs 下にならず、どちらにも当たらなかった。
- **変えたこと**: マットの外で、足がマットの上面より 0.6 studs 以上低ければ（わきの床に立った）、ふちから 1.5 studs の中でもリングアウト（当てられて 2 秒のうちだけ・自分でおりたのは今までどおり数えない）。ジムのスパーのコーチは、リングからおりた子を打たず立ち位置へもどる（`SmashCombatService.onRing`）。
- **変えたファイル**: `SmashCombatService.luau`・`SmashMatchService.luau`（スパーの canFight）・`Config.luau`（`COMBAT.FEET_BELOW`）・`docs/SPEC.md`（FR-2C.2 の注）・`feature_list.json`。
- **確かめたこと（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py` OK。`rojo build` は CI。Studio は PC で。
- **人間が Play で見る 4 項目**: (1) つよいスパーでリングのかべ側のふちへ押され、すき間に落ちたらリングアウトになる (2) 自分でリングからおりてもストックは減らず、コーチは追ってこない (3) リングのふち（マットの上）で打ち合ってもまちがってリングアウトにならない (4) 2 人の試合のリングアウトも今までどおり

## P2-FLY-001 ダメージがたまるほど大きくふっとぶ — Claude 2026-12-08

> ブランチ `claude/smash-fly-001`（main fb4d705 の上）。Ryota 2026-12-08 13:13 JST「ダメージを受けたときの吹っ飛び方をもっと大きくしてください。本物のスマブラみたいに」。
- **変えたこと**: 飛ぶ距離 = KB × 0.13 × (1+ゲージ/100) × (1+2×ゲージ/100) studs（街は 2 倍・上限 80）。飛んでいるあいだサーバーが横の速さを持ち一定にへらす（まさつで止まらない）・重力を 55% 軽く・硬直は飛ぶ秒数に合わせて 0.35〜1.5 秒・かべ（前 3 studs のレイ）で止まる。
- **変えないこと**: ダメージ・KB の数値（S8）・リングアウトの判定・街の「強くふっとばされた」の数え方（前の式の power のまま）・カメラ・Remote・保存。
- **変えたファイル**: `server/SmashCombatService.luau`（launch・applyHit・毎フレームの steerFlights）・`Config.luau`（`SMASH.COMBAT.FLY`）・`docs/SPEC.md`（FR-2C.49・S8 の注）・`feature_list.json`。
- **確かめたこと（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py` OK。`rojo build` は CI。Studio は PC で。
- **人間が Play で見る 5 項目**: (1) ゲージ 0〜30% は少しだけ・60% 前後でリングの中心からリングアウト (2) 100% 以上でジムのかべまで飛び、天井にめりこまない (3) 街ではもっと遠く高く飛び、ビルで止まる・3 回で外れる早さは前と同じ (4) スパーのコーチ・神さまのけいこでも同じに飛ぶ (5) スマホ横で見て気持ちよい・重くない

## GODS-KEIKO-001 街の神さまとの戦いを「けいこ」の言葉に — Claude 2026-12-08

> ブランチ `claude/gods-keiko-001`（main の上）。Ryota 2026-12-08 のカード「街の神さまとの戦いの見せ方を、どうしますか」で「「けいこ」の言葉に変える」を選択。公開版レビュー（本物の宗教の神さまを「たおす」形が、ずかん・ワイクルーで教える「敬う話」とぶつかる）から。
- **変えたこと**（字だけ）: 「勝負だ！」→「けいこをつけてやろう！」・「まいった！」→「いい技だ！」・「◯◯に勝った！」→「◯◯に技が決まった！」・負けは「けいこはここまで！…またおいで」・時間切れのふきだし「いいけいこだった！」・名札の下「当てると全員でけいこ！」・アンカレP の知らせ（全員・最後の 1 体）・遊び方 5 行目「神さまとのけいこでアンカレPがたまる」。
- **変えないこと**: キャラ・動き・強さ・総攻撃の決まり・アンカレP の数・ダメージ（§8-SMASH）。
- **変えたファイル**: `Config.luau`（TOWN_GODS.TEXT・ANCHOR_P.TEXT.gods/gods_end・遊び方 5 行目）・`progress.md`・`feature_list.json`。
- **確かめたこと（クラウド）**: `check-kids-kanji.py`・`check-luau-brackets.py` OK。`rojo build` は CI。Studio は PC で。
- **人間が Play で見る 3 項目**: (1) 神さまに当てると頭の上が「けいこをつけてやろう！」 (2) 神さまをふっとばすと「いい技だ！」と「◯◯に技が決まった！ のこり◯体」 (3) スマホ横で字が折り返さない（とくに始まりの知らせと遊び方 5 行目）
## GODS-TEXT-001 街の神さまの字を、画面と動きに合わせる — Claude 2026-12-08

> ブランチ `claude/gods-text-001`（main の上）。Ryota 2026-12-08「公開したのでレビューして」→ 公開版（版 426）の E2E（Studio Play・PC 1192×522 と Galaxy A06 横）で見つかった、字と動きの食いちがい 3 つ。
- **変えたこと**（`Config.TOWN_GODS.TEXT` だけ）: `stop_hint`「モンコンを外してね」→「「やめる」ボタンをおしてね」（画面のボタンの字）。`hint`「技を当てるとスパー！」→「当てると全員集合！」（実際は全員の総攻撃）。`start` を「神さま全員と勝負！ %d回ふっとばされたら負け」に短く（スマホで 2 行に折り返していた）。
- **変えないこと**: 神さまの動き・強さ・総攻撃の決まり・アンカレP。言葉の見せ方（「けいこ」への言いかえ）は Ryota の決定待ちで、ここでは変えない。
- **確かめたこと（クラウド）**: `check-kids-kanji.py`・`check-luau-brackets.py` OK。`rojo build` は CI。Studio は PC で。
- **人間が Play で見る 3 項目**: (1) 歩いている神さまの名札の下が「当てると全員集合！」で読める (2) 総攻撃の始まりの知らせがスマホ横で 1 行 (3) 4 秒後の知らせが「「やめる」ボタンをおしてね」で、画面のボタンと同じ字
## BRUSH-MARKER-001 街の遊びの台の目印 — Claude 2026-12-07

> ブランチ `claude/brush-marker-001`（main の上）。オーナー 2026-12-07 21:08 JST「…このゲームを批評してブラッシュアップしてください」の批評の問題 4（遊びの台が見つからない）。絵地図に印を足す案は、地図が小さく印が重なるのでやめ、台の上の目印にした。
- **変えたこと**: しっぽ取り・タオルとどけ・ラリー・写真の台の上に、名前と ▼ の小さな札（本人の画面だけ・ビルの向こうでも見える）。台から 26 studs より近い・450 より遠い・モンコン中・街の外では出さない。
- **変えたファイル**: `client/PlayBeacon.luau`（新しい）・`Main.client.luau`・`Config.luau`（`PLAY_BEACON`）・`docs/SPEC.md`（FR-2C.48）・`feature_list.json`。サーバー・Remote・保存は変えない。
- **確かめたこと（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py` OK。`rojo build` は CI。Studio の Play とスマホ表示は PC で。
- **人間が Play で見る 5 項目**: (1) 扉を出て少し歩くと、しっぽ取り・タオルとどけの札が見える（2 つが重ならない） (2) 浜の方にラリー・写真の台の札が見える (3) 台に近づくと札が消え、離れると出る (4) 街でモンコンを着けると札が消える・ジムでは出ない (5) スマホ横で札の字が読め、技のボタンや上の帯にじゃまでない
## BRUSH-LORE-001 結果の吹き出しでムエタイの話 — Claude 2026-12-07

> ブランチ `claude/brush-lore-board-001`（main 1c06a65 の上）。オーナー 2026-12-07 21:08 JST「…このゲームを批評してブラッシュアップしてください」の続き。BRUSH-TEXT-001（#289）で練習の始まりにひとことを出さなくなり、出る場所が「gym」だけのムエタイの話（LoreBook 15 枚）が出なくなっていた。
- **変えたこと**: 結果の画面の「よかった1つ」が、当てはまる印のない決まった文（いいあせかいたね・来てくれてありがとう・次は空中から）になった回だけ、同じ吹き出しをムエタイの本当の話に入れかえる。吹き出しはその回だけ 48 → 84 の高さ（2〜4 行）。当てはまる印がある回は今までどおり。90 秒の間かく・その回でまだ出していない話を先に、は LoreService のまま。
- **なぜこの場所か**: ジムのかべには今月の技の板の横に場所がない（北のかべ 2.3 studs）。結果の画面は戦いが終わった落ち着いた時間で、吹き出しは 1 つのまま（FR-2C.29「ひとことを足さない」を守る）。
- **変えたファイル**: `SmashMatchService.luau`（matchEnd に `lore` の id）・`SmashResult.luau`（id を LoreBook で引いて吹き出しに・高さ）・`Config.luau`（`LORE.IN_GOODPOINT`）・`docs/SPEC.md`（FR-2C.23・2C.29）・`feature_list.json`。
- **確かめたこと（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py` OK。`rojo build` は CI。Studio の Play とスマホ表示は PC で。
- **人間が Play で見る 5 項目**: (1) 1 人の練習で何も当てずに終わると、結果の上の吹き出しにムエタイの話（例「ワイクルーは…」） (2) 技を当てて終わると今までどおり「◯◯が当たったね！」 (3) 90 秒以内にもう一度何もせず終わると決まった文 (4) 吹き出しが結果の板・上の時計にかぶらない (5) スマホ横で吹き出しの字が読める
## BRUSH-COACH-001 コーチと練習の板を「えらぶボタン」に — Claude 2026-12-07

> ブランチ `claude/brush-coach-001`（main 5cbc2e2 の上）。オーナー 2026-12-07 21:08 JST「任天堂とスクウェア・エニックスのゲームプロデューサーとして、このゲームを批評してブラッシュアップしてください。不要な機能は削除して構いません」→ 批評の問題 2（押すと字が変わるボタン）・問題 5（1 人の子にいちばん楽しいスパーが奥にある）。
- **変えたこと**: 板の段を「スパー（易しい・ふつう・強い）」「チャレンジ（キックだけ・パンチだけ・必殺技・飛ぶコーチ）」「こまかい設定（コーチの動き・ゲージ・とどく円）」に。強さを押すとすぐスパーが始まる。チャレンジはえらんだ物が金色、もう一度おすとやめる。スマホの開くボタンは金色、えらんだら閉じる（勝手に開くのは Codex P1・Grok の指摘でやめた）。
- **変えたファイル**: `TrainUI.luau`（板の作り直し）・`SmashMatchService.luau`（TrainSet に "sparGo"・"trialSet" と value。表にある id だけ受ける。前の回す意図もそのまま受ける）・`Config.luau`（段の名前・短い名前・スマホの開くボタンの字）・`Remotes.luau`（説明）・`docs/SPEC.md`（FR-2C.12）・`feature_list.json`。
- **確かめたこと（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py` OK。`rojo build` は CI。Studio の Play とスマホ表示は PC で。
- **人間が Play で見る 5 項目**: (1) 1 人でモンコンを着けると右に「コーチと練習」の板（スマホは左上の金色のボタンで開く） (2) 「ふつう」を押すと「よーい…」ですぐスパー、板は「スパー中」だけ (3) チャレンジを押すと金色になり目標が出る・もう一度おすと消える (4) 「こまかい設定」でコーチの動き・ゲージ・とどく円が出る (5) スマホ横で板が技のボタン・必殺・ガードと重ならない
## BRUSH-CUT-001 地区のかけ声を止める — Claude 2026-12-07

> ブランチ `claude/brush-cut-001`（main 5cbc2e2 の上）。オーナー 2026-12-07 21:08 JST「…このゲームを批評してブラッシュアップしてください。不要な機能は削除して構いません」→ 批評の問題 6（見えない決まり）。
- **変えたこと**: `Config.FUKUOKA_TOWN.CALLS.ENABLED = false`。かけ声の字・光・音・ノートの「街のかけ声」欄・街に入ったときの「かけ声があるよ」の 1 行が出なくなる。止めているあいだ、広場の絵地図（DistrictMap）は地区を全部点ける（Codex BRUSH-DESIGN A1 P1: 止めると新しい子の地図が全部暗いまま）。
- **残したもの**: コード・保存の印（PlayerData の calls）・地区の表（TownDistricts）・地区の色のふち・街の案内・`town_walk` のバッジ。true にもどせば前と同じ。
- **やらなかったこと**: 古い街のデータの削除。Codex P0「新しい街の広場・地区・大濠・太宰府・山の生成がまだ古い JSON を読んでいて、消すと起動が止まる」ため、参照を移す別の作業にする。
- **変えたファイル**: `Config.luau`・`DistrictMap.luau`・`docs/SPEC.md`（FR-2C.9）・`docs/BADGES.md`（town_calls は作らなくてよい）・`feature_list.json`。
- **確かめたこと（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py` OK。`rojo build` は CI。Studio は PC で。
- **人間が Play で見る 5 項目**: (1) 街で技を出しても、かけ声の字と光が出ない (2) 街に入ったとき「かけ声があるよ」の行が出ない（ふつうの案内は出る） (3) 広場の絵地図の 4 地区が全部点いている (4) 「技」のノートに「街のかけ声」の欄が無い (5) 地区に入ると画面のふちの色は今までどおり出る
## BRUSH-TEXT-001 1 人の練習の始まりの字を 1 つにする — Claude 2026-12-07

> ブランチ `claude/brush-text-001`（main 5cbc2e2 の上）。オーナー 2026-12-07 21:08 JST「任天堂とスクウェア・エニックスのゲームプロデューサーとして、このゲームを批評してブラッシュアップしてください」→ 批評の問題 1（画面の字が多すぎる）。スマホの練習の画面（cf40_iphone_se）で、上の帯・お題・「コーチの一言」の大きな札・下の板が同時に出て、コーチが字にうもれていた。
- **変えたこと**: 練習の最初のお題（今月の技）で、帯を「今月の技：◯◯ をコーチに当ててみよう」1 つにした（前は「今月の技は ◯◯！」の帯と 2.5 秒後のお題の帯）。コーチの頭の上の「今月の技は ◯◯！」は残す。7 秒後のコーチのひとこと（左の板と頭の上の「コーチの一言」）は出さない（`Config.LORE.PRACTICE = false`・true で前と同じ）。
- **変えないこと**: お題の判定・クリアのあとの次のお題・45 秒後の思い出させ・街の地区のひとこと・結果の画面（よかった1つ）。
- **気をつけること**: 出る場所が「gym」だけのムエタイの話は、今は出る場所がない（結果の画面は前から「よかった1つ」が先）。続きとして、ジムのかべの板に出す案をのこす。
- **変えたファイル**: `SmashMatchService.luau`（_issueChallenge）・`Config.luau`（LORE.PRACTICE・SMASH.TEXT.challenge_monthly）・`docs/SPEC.md`（FR-2C.23）・`feature_list.json`。
- **確かめたこと（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py` OK。`rojo build` は CI。Studio の Play とスマホ表示は PC で。
- **人間が Play で見る 5 項目**: (1) 1 人でモンコンを着けて練習が始まると、コーチの頭の上に「今月の技は ◯◯！」 (2) 画面の帯は「今月の技：◯◯ をコーチに当ててみよう」1 つだけ (3) 7 秒たっても「コーチの一言」の札と左の板が出ない (4) 今月の技を当てると「お題クリア！」と次のお題 (5) スマホ横でコーチの体が字にかくれない

## ANCHOR-HELP-001 「遊び方」にアンカレPを足す — Claude 2026-12-07

> ブランチ `claude/anchor-p-help`（main ec8b272 の上）。オーナー 2026-12-07 08:59 JST「メニューの遊び方にアンカレPを追加して」。
- **変えたこと**: `Config.HELP_UI.lines` の 5 行目を「5. 試合を終えるとアンカレPがたまる。来た日もたまるよ。ロッカーで新しい色と交かんしよう」にした。前の「試合が終わると、新しいそうびがもらえるよ」は解禁が 1・3・5 回目だけで 6 回目からは正しくなかった（機能仕様書の指摘）。行の数は 9 のまま（スマホで字が小さくならない）。SPEC FR-3.4 に一言。
- **確かめたこと（クラウド）**: `check-kids-kanji.py`・`check-luau-brackets.py`・`rojo build`・`luau-compile` OK。Studio の表示は PC で。
- **人間が Play で見る 5 項目**: (1) 右上の「遊び方」を開くと 5 行目にアンカレP (2) PC で 1 行に読める (3) スマホ横で読める (4) ほかの行・注意書き・ボタンに重ならない (5) 「とじる」で閉じる

## ANCHOR-P-001 アンカレP（段1）— Claude 2026-12-07

> ブランチ `claude/anchor-p-001`（main ea6b7f8 の上）。オーナー 2026-12-06「…アンカレPを提案して」→ 提案 `docs/proposals/ANCHORAGE_P_2026-12-07.md`（版2・Grok と Codex の全文は `anchorage_p_2026-12-07/`）→ 2026-12-07 06:35 JST カード「版2のおすすめで段1から作る」。凍結仕様（S1〜S8）は変えない。アップロードなし。
- **新しいファイル**: `src/server/AnchorPLedger.luau`（帳面の計算だけ・id で二重に足さない・交換は足りるときだけ）、`src/server/AnchorPService.luau`（来た日スタンプ・はじめての技・交換の受け付け）、`src/client/AnchorPHud.luau`（右上の自分の P）、`scripts/test-anchorp-ledger.luau`（帳面の確かめ・luau CLI）。
- **変えたファイル**: `PlayerData.luau`（版 8・`ap`・`addAp`・`buy`・保存の書きこみの中で交換）、`SmashMatchService.luau`（結果 1 か所で 10P・その子の入った時刻）、`LoadoutTypes.luau`（値段 `price`・色 3 つ）、`LockerUI.luau`（P の行・交換のボタン）、`SmashResult.luau`（「+10P」の札）、`SideMenu.luau`（開いているか・置き方の知らせ）、`Config.luau`（`Config.ANCHOR_P`）、`Remotes.luau`（`AnchorP`）、`Main.server/client`、`docs/SPEC.md`（FR-3.4）、`docs/SAFETY_MATRIX.md`、`feature_list.json`。
- **確かめたこと（クラウド）**: `rojo build`（7.7.1 linux）OK・`check-luau-brackets.py`・`check-kids-kanji.py` OK・`luau-compile` で変えた .luau の文法 OK・`luau scripts/test-anchorp-ledger.luau` 15 件 PASS（同じ id を 2 回・やり直し・1 日 200P・日をまたぐ・7 こごと・2 つのサーバーの同時交換でマイナスにならない・こわれた値）。Studio の Play とスマホ表示は PC のスレッドで。
- **Studio 確認（PC・2026-12-07・e1458d7 をゲームの place に Rojo 34872 で流して 1 人 Play・本番の DataStore・オーナーのアカウント・保存も公開もしていない）**: (a) 起動のエラーなし（前からの 203785492 の警告だけ）PASS。(b) 始めてすぐ右上「アンカレP 35」（前に当てた技 7 つ × 5P）→ 68.7 秒で「来た日スタンプ！ アンカレP +20」・55 PASS。(c) モンコンを着けると右上がかくれる PASS。(d) 3 分のコーチ練習を終えるたび +10P（55→65→75→85→95→105）・「+10P」は結果の板の右上のふちでコーチの吹き出しと重ならない・とちゅうで「やめる」は P なし PASS。(e) ロッカーの上「アンカレP 65　来た日スタンプ 1こ」・水色／むらさき／金に「100P 交かん」PASS。(f) 65P で水色 →「あと 35P で交かんできるよ」PASS。(g) 105P で水色 →「交かんしたよ！ グローブ 水色」で着る・105→5・赤にしてからもう一度押すと着るだけで 5 のまま PASS。(h) Play を止めて始め直しても P 5 と水色が残る・同じ日は来た日スタンプが出ない（85 秒待った）PASS。スマホ表示（Galaxy A06 横 705×338・iPhone 16 横 733×391）: 右上の P は「通報」の左で重ならない・メニューを開くとかくれる・ロッカーの字が読める・結果の「+10P」が見える PASS。2 人以上・実機は NOT RUN。写しは `captures/anchor-p-20261207/`（23 枚・Git 管理外）。
- **Studio 確認で見つけて直したこと**: (1) Studio は JobId が空なので試合の印が「local:番号」になり、Play を始め直すと番号が 1 にもどって同じ日の前の印とぶつかり、1 試合目の 10P が入らなかった（2 回）→ JobId が空のときはサーバーごとの乱数（`SmashMatchService` の `SERVER_TAG`・HttpService は使わない）。本番は JobId がサーバーごとにちがうので起きない見こみ。(2) スマホでは入ってすぐの「おうちの方へのお知らせは、後ろのかべにあるよ」の帯の右はしが右上の P の下にかくれた → スマホではお知らせの帯が出ている間は P をかくす（`AnchorPHud`）。
- **人間が Play で見る 5 項目**: (1) 来て 1 分で「来た日スタンプ！ アンカレP +20」と右上の数 (2) コーチ練習を 30 秒以上して 1 回当てて終えると結果の板のすみに「+10P」（はじめての技があればその分も） (3) ロッカーの上に「アンカレP ○　来た日スタンプ ○こ」・水色／むらさき／金に「100P 交かん」 (4) 100P あるとき押すと「交かんしたよ！」でその色を着る・足りないときは「あと ○P」 (5) スマホでメニューを開くと右上の P がかくれる・モンコン中は出ない

## SPAR-LEVEL-002 スパーのコーチを強くする（今のつよい＝新しいやさしい）— Claude 2026-12-07

> ブランチ `claude/spar-level-up`（main ea6b7f8 の上）。オーナー 2026-12-07「コーチと戦うで、コーチのレベルがつよいでも弱いです。よわい、ふつう、つよいを、いまのつよいをよわいにして、ふつう、つよいのレベルをもっと上げてください」。凍結仕様（S1〜S8）のダメージ・ふっとび・届く距離・発生・技の間かくは変えない。新しい言葉・通信・保存なし。
- **やさしい**: 前のつよいと同じ数（合図 0.55・すき 0.5・間かく 1.3・同じ技 2 回でガード・40% で 2 発目）。
- **ふつう**: 合図 0.4・すき 0.35・間かく 0.9。読みのガード 30%・打ち返し 45%・3 発まで（60%）・追いかけ・まん中がわへ回りこむ・ふちをさける・子のガードには 1 秒待つ・ゲージ 90% 以上で前げり・歩く速さ 16.5。
- **つよい**: 合図 0.3・すき 0.22・間かく 0.6。読みのガード 55%（すきの間も）・打ち返し 85%・3 発まで（85%）・追いかけ・回りこみ・ふちをさける・子のガードの横へ回る・ゲージ 70% 以上で前げり・歩く速さ 18。
- **変えたファイル**: `SparCoach.luau`（頭）・`Config.luau`（`SPAR.LEVEL`・`CHAIN`・`RING_MARGIN`）・`SmashCombatService.luau`（`gaugeOf`）・`SmashMatchService.luau`（リングのまん中と半径をわたす）・`docs/SPEC.md`（FR-2C.30）・`feature_list.json`。
- **確かめたこと（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py` OK。`rojo build` は CI、Studio の Play とスマホ表示は PC で。
- **人間が Play で見る 5 項目**: (1) やさしいが前のつよいと同じくらい (2) ふつうは技を出すとときどき止められ、打ち終わりに打ち返してくる (3) つよいは 3 発続け・ふっとばすと追いかけてくる (4) ガードしているとつよいは横へ回る (5) どの強さでも打つ前に黄色いふちと「！」が出る

## TOWN-SIGNAL-002 タオルとどけ・しっぽ取り：もう一方の遊びに入ったら結果の板を消す — Claude 2026-12-06

> ブランチ `claude/town-signal-result-fix`（main 1e13a25 の上）。PR #270 の Codex P2 の直し。
- **不具合**: タオルとどけの結果の板が出ている 30 秒の間にしっぽ取りに入る（またはその逆）と、前の結果の板がのこり、次の結果の板と同じ場所に重なる。
- **直し**: `TownSignalUI` は `TailPlaying`、`TownTailUI` は `SignalPlaying` が付いたら、自分の結果の板を消す（クライアントだけ）。
- **確かめたこと（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py` OK。Studio は PC のスレッドで。
- **Studio 確認（PC・2026-12-06・99d32cf をゲームの place に Rojo 34872 で流して 1 人 Play・保存も公開もしていない）**: 待ち時間をへらすため、Studio の中の Config だけ 2 つの砂時計（しっぽ取り・タオルとどけ）を 25 秒にして確かめ、終わってから 120 にもどした（もどした Config はリポと同じ 134,664 バイト・リポの Config は変えていない）。(a) 起動のエラーなし（前からの 203785492 の警告だけ）PASS。(b) タオルとどけを 1 回終え、結果の板が出ている間にしっぽ取りの台を押す → しっぽ取りに入り、タオルとどけの結果の板が消える・しっぽ取りが終わったとき、結果の板は 1 枚だけ PASS。(c) 逆: しっぽ取りの結果の板が出ている間にタオルとどけの台を押す → しっぽ取りの結果の板が消える・タオルとどけが終わったとき 1 枚だけ PASS。(d) 「もう一度」と「終わる」を、両方の遊びで PC の画面のクリックで押した: 「もう一度」で次の回が始まり板が消える・「終わる」で板が消える PASS。(e) Galaxy A06 横で (b) をくり返した: タオルとどけの板が消え、しっぽ取りの結果の板 1 枚だけ PASS。2 人以上・実機は NOT RUN。
- **人間が Play で見る 5 項目**: (1) タオルとどけの結果の板が出ている間にしっぽ取りを押すと板が消える (2) その逆 (3) 2 枚が重ならない (4) ふつうの「もう一度」はそのまま (5) スマホでも同じ

## TOWN-SIGNAL-001 タオルとどけ（小）（次のフェーズ 2 周目「合図と屋根」）— Claude 2026-12-06

> ブランチ `claude/town-signal-001`（main d0cca1b の上）。オーナー 2026-12-05「…設計し実装・レビューして改善ループを回してください」の 2 周目。凍結仕様（S1〜S8）は変えない。アップロードなし。
- **企画の案と講評**: `docs/proposals/SIGNAL_ROOF_2026-12-06.md`（小・中・大。Grok と Codex の全文は `signal_roof_2026-12-06/`）。二人とも「小から」→ 小を作った。役を分ける形（合図の係）は次の回。
- **新しいファイル**: `src/server/TownSignal.luau`（台・合図の台の矢印・屋根の旗 8 本）、`src/server/TownSignalService.luau`（入る／ぬける・行き先・とどいたかの判定・砂時計）、`src/client/TownSignalUI.luau`（砂時計とみんなの数・やめる・結果の板）。
- **変えたファイル**: `Config.luau`（`Config.TOWN_SIGNAL`・しっぽ取りの言葉 1 つ）、`Remotes.luau`（`TownSignal`）、`FukuokaTown.luau`、`Main.server.luau`・`Main.client.luau`、`UI.luau`（左の板の名前）、`TownTailService.luau`（タオルとどけの間はしっぽ取りに入れない）、`docs/SPEC.md`（FR-2C.36）、`feature_list.json`。
- **確かめたこと（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py` OK。`rojo build` は CI、Studio の Play とスマホ表示は PC のスレッドで（下に追記）。
- **人間が Play で見る 5 項目**: (1) 台を押すと肩にタオルが付き、1 本の旗が赤くなって「ここ！」が出る (2) 合図の台の矢印がその旗の方をさす (3) 屋根の旗にさわると「とどいた！」で次の旗へ (4) 2 分で「おしまい！」と「○か所 とどけた！」 (5) スマホで屋根の上から「ここ！」が見える
- **Studio 確認（PC・2026-12-06・ゲームの place に Rojo 34872 でこのブランチ 1a744ac とその直しを流して 1 人 Play・保存も公開もしていない）**: 途中の 1 回だけ Studio の中の Config の砂時計を 40 秒にして確かめ、Rojo がリポの内容（120）で上書きしたのを確かめた（リポの DURATION は 120 のまま）。画面の写しは `captures/town-signal-20261206/`（Git 管理外）。(a) 起動のエラーなし（前からの 203785492 の警告だけ）・台・看板・合図の台と矢印・旗 8 本がメッシュの街でも見える PASS。(b) 台はしっぽ取りの台の 10 右・看板どうしは 4.3 はなれて重ならない・道路の上ではない PASS。(c) 旗 8 本の柱の根元は、どれも家の当たり（Town13_h005〜h018）の上の面ちょうど（下へのレイで確認）・上に高架はない PASS。家は 2.1〜2.9 studs の小さな屋根で、家どうしは 8.4 はなれているので、屋根から屋根へとぶより、道からふつうの 1 回のジャンプで乗る形になる。(d) プロンプトは近いほう 1 つだけ出る（x 69 でしっぽ取り・x 71 からタオル）PASS。(e) 押すと肩にタオル・行き先の旗が赤・矢印が行き先をさす（内積 1.000）PASS。「ここ！」の札は `AlwaysOnTop` なので MCP の画面の写しには写らない（かごの上の「とどけた ○か所」の札も `AlwaysOnTop` にすると写らなくなるのを確かめた）ので、目では NOT RUN（Enabled・大きさ 96×40・画面の中の位置はコードで確認）。(f) 屋根に立つと「とどいた！ 次の旗へ」・数がふえる・行き先が変わる PASS。屋根のわきの道（同じ x・z +2.2）に 1.2 秒立っても数えない PASS。(g) 「おしまい！」と「○か所 とどけた！」・0 か所は「おしい！ 次は屋根をとんで行こう」PASS。「終わる」で板が消える PASS。**「もう一度」は、台から 16 より遠いとはじかれ、回は屋根の上（台から 26〜52）で終わるので、ほとんど毎回はじかれた → 遊ぶ範囲（RADIUS 80）の中ならよいように直した（`TownSignalService.join`）**。直したあと、台から 41 と 40 の屋根の上から「もう一度」で次の回が始まる PASS。1 回で届けた数: 道を走って 1 回ジャンプする機械の動き（MoveTo・WalkSpeed 16）で 22.8 秒に 11 か所（1 か所 約 2 秒）。(h) モンコンを着けたまま押す →「モンコンを外してから来てね」・遊んでいる間に着ける → ぬける PASS。しっぽ取りの間は「しっぽ取りの間は入れないよ」・その逆も「タオルとどけの間は入れないよ」PASS。名所の話は `Main.server.luau` の条件に `SignalPlaying` が入っているのをコードで確認（近くに名所がなく Play は NOT RUN）。(i) 台から 90 はなれると「広場の近くにもどってね」・約 5 秒でぬける PASS。(j) Galaxy A06 横・iPhone 16 横: 砂時計・「やめる」・始まりの言葉・結果の板が見え、スティックとジャンプのボタンに重ならない PASS（A06 で「やめる」は「メニュー」のすぐ左・重ならない）。屋根の上から「ここ！」が見つかるかは、上と同じわけで写せず NOT RUN。(k) **家をこわしたとき（Studio で当たりと見た目を消してまねした）、旗と柱が空中にうかんでいた → 家がこわれている間は柱と旗をかくし、行き先なら次の旗へ（数はふやさない）・こわれた家は行き先にえらばないように直した（`Config.TOWN_SIGNAL.FLAGS` に `house`・`TownSignalService.watchHouses`）**。直したあと、行き先の家をこわすと旗がかくれて行き先が 5→7 に変わり、数は 0 のまま・家をもどすと旗がもどる PASS。2 人以上・実機・本物の技で家をこわすのは NOT RUN。**気になる点**: 1 か所が約 2 秒でとどき、やさしすぎた → 91d80cd で旗を 2 列・高い家入り・MIN_HOP にした（下の 2 回目の確認）。旗 5〜8 が合図の台から同じ方向だった件も、2 列で少しましになった。屋根の上ではカメラが高架にぶつかることがある（直していない）。かごの上の「とどけた ○か所」の札が「ここ！」の方向にかさなる件は、下の 2 回目で直した。
- **Studio 確認 2（PC・2026-12-06・91d80cd〔旗を z 38 と z 45 の 2 列・高い家 h033・h037・h017（屋根 5.8）・MIN_HOP 28〕とその直しを、ゲームの place に Rojo 34872 で流して 1 人 Play・保存も公開もしていない・砂時計は 120 秒のまま）**: (a) 起動のエラーなし（前からの 203785492 の警告だけ）PASS。新しい 8 本の柱の根元は、どれも家の当たり Town13_<house> の上の面ちょうど（下へのレイ: h005 3.02・h030 3.96・h033 5.82・h011 3.24・h012 3.02・h037 5.82・h017 5.82・h043 3.24）・上へのレイで高架などなし・8 けんとも当たりが見つかる PASS。高い家 3 けんの当たりを消すと柱と旗がかくれ、もどすともどる PASS。(b) 高い家（屋根 5.8）に、道から 1 回のジャンプで乗れた（h037 は 2.5〜2.9 秒・ジャンプ 1 回）PASS（ふつうのジャンプの高さ 7.2 で、屋根まで 5.7）。入れかえはしていない。(c) 次の行き先は 2 回で 25 回見て、いつも今の旗から 30〜84 はなれている（一番近くて 30・28 より下なし）PASS。(d) 1 回 120 秒で届けた数: 道をまっすぐ走って 1 回ジャンプする機械の動き（MoveTo・WalkSpeed 16・人の操作ではない）で 10 か所（103 秒）と 14 か所（106 秒）。1 か所 2.4〜7.5 秒が多く、高架の柱や家につかえた回は 12〜18 秒。つかえない回だけだと 1 か所 約 3〜6 秒。人がスティックで走るとこれより少しおそいと考えて、目安（1 か所 5〜8 秒・1 回 15〜25 か所）の中か少し下と見て、MIN_HOP と旗の家は変えなかった（人の 1 回の数は NOT RUN）。(e) 矢印は毎回行き先をさす（内積 1.00）・「とどいた！」・数がふえる・「おしまい！」と「10か所 とどけた！」「14か所 とどけた！」PASS。台から 37 の高い屋根の上で「もう一度」（ボタンが送るのと同じ "again"）で次の回が始まる PASS（デバイスエミュレーターの中では MCP のクリックが届かず、ボタンのクリックは NOT RUN。PC の画面でのクリックは 1 回目の確認で PASS）。(f) Galaxy A06 横で、砂時計・「やめる」・始まりの言葉・結果の板（14か所）が見え、スティックとジャンプのボタンに重ならない PASS。(g) 「ここ！」の札の場所を数字で確かめた: 札のまん中は屋根から 5.0 studs 上（柱の上のはしは 3.4）。旗から 15 studs のところで、札の下のはしは画面で柱の上のはしより 19 px 上・屋根より 98 px 上。札は 96×40 px の大きさのままなので、30 studs より遠いと札の下のはしが柱にかかり、93 studs より遠いと屋根の高さにかかるが、`AlwaysOnTop` なので家にうまって見えなくなることはない（目では NOT RUN）。**直したこと**: 遊んでいる子の画面では、かごの上の「とどけた ○か所」の札の字をかくす（`TownSignalUI`・本人の画面だけ・サーバーは Visible をさわらない）。遊んでいる間はかくれ、回が終わると出る PASS。2 人以上・実機・本物の技で家をこわすのは NOT RUN。

## TOWN-TAIL-003 しっぽ取り：「もう一度」がきかないときの直しと、遊び方の板を手前に — Claude 2026-12-06

> ブランチ `claude/town-tail-polish`（main fbd187b の上）。オーナー 2026-12-05「…改善ループを回してください」。r369 の 1 人 Play で見つけた小さい 2 点の直し。凍結仕様（S1〜S8）・SPEC は変えない。新しい言葉・通信なし。
- **「もう一度」**: おしたとたんに結果の板を消していたので、サーバーが入れなかったとき（台から 60 より遠い・前の送信から 0.8 秒たっていない）に、板だけ消えて何も起きなかった。板はサーバーの知らせ（入れた）で消すようにし（`TownTailUI`）、入れなかったときはサーバーが今の状態を返す・台から遠いときは「台の近くにもどってね」と知らせる（`TownTailService.join`・`onRequest`）。
- **遊び方・通報の板**: `ZIndex = 10` にして、あとから作られる小さな帯（しっぽ取りの砂時計と「やめる」）より手前に出す（`Hud.luau`）。前は砂時計が「遊び方」の字に重なっていた。
- **直していない**: 台のすぐうしろに立つと「かご ○本」の札が上の帯に重なる（立つ場所で変わる・小さい）。
- **確かめたこと（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py` OK。Studio は PC のスレッドで（下に追記）。
- **Studio 確認（PC・2026-12-06・ゲームの place に Rojo 34872 でこのブランチを流して 1 人 Play・保存はしていない）**: 待ち時間をへらすため、Studio の中の Config だけ砂時計を 25 秒にして確かめ、終わってから 120 にもどした（もどした Config はリポと同じ 130,709 バイト・リポの Config は変えていない）。(a) 起動のエラーなし（前からの 203785492 の警告だけ）PASS。(b) 「もう一度」で次の回が始まり板が消える・3 回続けて PASS。(c) 台から 75 はなれて「もう一度」→「台の近くにもどってね」が出て、板と「もう一度」がのこる・もどっておすと始まる PASS。(d) 「もう一度」を 0.06 秒おきに 2 度おしても、1 回だけ始まってこわれない PASS。(e) しっぽ取りのあいだの「遊び方」の板は砂時計と「やめる」より手前 PASS。「通報」の板も手前 PASS（通報のボタンは画面の上のはしで、MCP のクリックが届かなかったので、板はコードで出した）。**ただし「通報」の板の説明の字が白で、クリーム色の板の上で読めなかった（2026-11-18 からある）ので、濃い色（`UI.colors.ink`）にした**（`Hud.luau`）。直したあとは Galaxy A06 横で読めるのを確認。(f) Galaxy A06 横で「もう一度」（本当の 0 本の回の「おしい！」の板から）で始まる PASS・「遊び方」の板が砂時計より手前 PASS（板はコードで出した・メニューの中のボタンも上のはしで届かなかった）。(g) 遊び方を「とじる」で閉じたあと、「技」の板がふつうに開く PASS。2 人以上・実機は NOT RUN。**気になる点（直していない）**: 「技」の板と、しっぽ取りの結果の板はどちらも左にあり、結果の板が「技」の板の上にかぶる。結果の板が出ているときに「コーチの一言」が出ると、結果の板の上にかぶる（「もう一度」の上のはしが少しかくれる）。
- **人間が Play で見る 5 項目**: (1) 結果の板の「もう一度」で次の回が始まる (2) 台から遠くで「もう一度」をおすと「台の近くにもどってね」と出て、板がのこる (3) もどっておすと始まる (4) しっぽ取りのあいだに「遊び方」を開くと、砂時計が字に重ならない (5) 「通報」の板も同じ

## TOWN-TAIL-002 しっぽ取り：立っているだけでは取れないようにする — Claude 2026-12-06

> ブランチ `claude/town-tail-coach-fix`（main 13335b1 の上）。オーナー 2026-12-05「…改善ループを回してください」。ゲームの place（r369・#265 入り・保存だけで公開していない）の 1 人 Play で見つけた不具合の直し。
- **不具合**: 何も動かさずに立っているだけで、コーチのしっぽが 1 回（120 秒）に 7 本、コーチのほうを向いて立つと 18 本取れた。コーチが回りこむあいだ・向きを変えるあいだに、子がコーチの「うしろ半分」に入るため。
- **直し**: 取る子は、相手のほうへ動いていること（横の速さ `TAKE_MIN_SPEED` 5 以上・動く向きと相手への向きの内積 `TAKE_TOWARD_DOT` 0.2 以上）を取れる条件に足した（`TownTailService.canTake`・子にもコーチにも同じ決まり）。看板と始まりの言葉を「うしろから走って取ろう」に。SPEC FR-2C.35 に 1 文。
- **確かめたこと（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py` OK。Studio は PC のスレッドで（下に追記）。
- **Studio 確認（PC・2026-12-06・ゲームの place に Rojo 34872 でこのブランチ 093be9a を流して 1 人 Play・保存はしていない）**: 起動のエラーなし（前からの 203785492 の警告だけ）PASS。看板と始まりの言葉「うしろから走って取ろう」PASS。何も動かさずに立つ 113 秒で子が取ったのは 0 本（前は 7 本）PASS。コーチのほうを向いて立つ 111 秒で 0 本（前は 18 本）PASS。コーチの背中のうしろへ歩いて追う（WalkSpeed 16・MoveTo）112 秒で 13 本・最初は 3 秒目 PASS。ジャンプし続けながら追う 60 秒で 2 本（2 本とも空中で取れた）PASS（歩くより少ない）。コーチが取った数: 立っている子から 10・追いかける子から 27・円をえがいてにげる子から 7（コーチも取れる）PASS。屋根から下りながら・スマホのスティック・2 人以上・実機は NOT RUN。数字はそのままで、調整はしていない。
- **人間が Play で見る 5 項目**: (1) 立っているだけでは 1 本も取れない (2) コーチのうしろへ走ると今までどおり「取った！」 (3) コーチも走って来たときだけ取る (4) 2 人で、すれちがいざまに立っている子が取れない (5) スマホのスティックで走っても取れる

## TOWN-TAIL-001 街のしっぽ取り（次のフェーズ・小学5年生に人気のゲームの調べものから）— Claude 2026-12-05

> ブランチ `claude/next-phase-kids-trends`（main 68a8d43 の上）。オーナー 2026-12-05 10:06 JST「Robloxで小学5年生がハマっているゲームをリサーチして、次期フェーズをハーネス体制で設計し実装・レビューして改善ループを回してください。」凍結仕様（S1〜S8）は変えない。アップロードなし。
- **調べものと案**: `docs/proposals/NEXT_PHASE_KIDS_TRENDS_2026-12-05.md`（出どころとラベルつき・小中大の 3 案・中をえらんだ）。人数上位は「取って集める」と「おにごっこ」。取られても何も失わない形（3 秒で生えかわる・保存なし・順位なし）にした。
- **新しいファイル**: `src/server/TownTail.luau`（広場の台・かご・看板・ProximityPrompt）、`src/server/TownTailService.luau`（入る／ぬける・取れたかの判定・砂時計・1 人のときのコーチ）、`src/client/TownTailUI.luau`（砂時計と自分の数・やめる・結果の板）。
- **変えたファイル**: `Config.luau`（`Config.TOWN_TAIL`）、`Remotes.luau`（`TownTail`）、`FukuokaTown.luau`（台を作る）、`Main.server.luau`・`Main.client.luau`（配線）、`UI.luau`（左の板の名前に `TownTailResult`）、`docs/SPEC.md`（FR-2C.35）、`feature_list.json`。
- **確かめたこと（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py` OK。Luau の構文チェック・`rojo build` は CI、Studio の Play とスマホ表示は PC のスレッドで（下に追記）。
- **版 2（Grok と Codex の講評のあと・同じ日）**: かごにみんなの分がたまる（2 人以上の回は 1 人ずつの数を出さない）・同じ相手から 6 秒は続けて取れない・取った子のしっぽが 4 秒長くなる・壁ごしに取れない・広さ 60 と外 5 秒・コーチが取るのは追う番だけ・しっぽ取りのあいだは名所の話とコーチのひとことを出さない。講評の全文は `docs/proposals/next_phase_2026-12-05/`。Codex は TOWN-TAIL-001 Attempt 1 を使った。
- **Studio 確認（PC のスレッド・2026-12-05）**: マージ前のブランチなので作業フォルダの Rojo は使わず、ブランチの src を `rojo build` した試しの place（C:/tmp/town_tail_test・`build_town13.luau` で Town13 を組み立て・保存しない）で 1 人 Play とデバイスエミュレーター。画面の写しは `captures/town-tail-20261205/`（Git 管理外）。
  - PASS: Luau のエラーなし（出力に TownTail の警告・エラーなし）／E で入ると、こしのうしろに帯・コーチが空から来て白いしっぽ／うしろから「取った！」・かごの上と画面の上の数がふえる・前から 2 秒はりついても取れない／「いくぞ！」「取ってみろ！」の交代／高架の上（高さ 9）へにげると「見つけた！」で高架の上に出直して取る／砂時計 0 で「おしまい！」と左の板・「もう一度」で入り直し・「終わる」・「やめる」／モンコンを着けると「しっぽ取りをぬけたよ」・着けたまま押すと「モンコンを外してから来てね」／広さの外で 0.8 秒後に「台の近くにもどってね」・約 5.9 秒でぬける（コーチは台で待つ）／入る前と後で部品 +18・メモリ +1MB（PC）。
  - 見つけて直した（このブランチ）: (1) 台が「スタジオへもどる」の看板のすぐ後ろで扉から見えず、博多への道しるべ（赤い四角）に重なる → `SPOT` を x 24・z 12（Codex の x 9・z 12 は西の道しるべ〔青い四角〕に重なるので不採用）・看板を台の右へ (2) コーチの「追う」が子の体をつきぬけ、立っているだけの子が毎回コーチのしっぽを取れた → 子の前がわでは横からななめ後ろへ回りこむ (3) 高さを体の中心でくらべていた（コーチは足が短く約 2.2 低い）→ 足の高さでくらべる（取れる高さの差・ジャンプ・出直しの判定） (4) コーチが広さの外までついて来た → 子が外のあいだは台で待つ・出直す場所が広さの中になければ出ない (5) 高架の上の子に出直すと下の地面に出た → まず子と同じ高さの床をさがす (6) コーチのしっぽ（白）が体の中にうまって見えなかった → こしの厚みに合わせて背中の外へ (7) コーチが取った 0.1 秒後に取り返されていた → 取ったあと 1.5 秒は取られない (8) 同じ相手を待つ 6 秒のあいだ、コーチが子の真うしろで止まっていた → 少しはなれて追う (9) 砂時計が「取った！」などのお知らせの帯と同じ高さで字がかくれた → 帯の下へ (10) Galaxy A06 の横で結果の板の「もう一度」が歩くスティックにかぶった → タッチの画面では下から 112 までにちぢめる (11) かごの上の数が台のそばの子の頭にかさなった → 高くした。
  - スマホ表示: Galaxy A06 横（705×338）・iPhone 16 横（733×391）・PC で、砂時計・「やめる」・結果の板が、キャラ・上の帯・右のボタン・スティックにかぶらない（直したあと PASS）。
  - NOT RUN: 2〜4 人（Local Server）・実機・スティックで歩いての追いかけ（クライアントの MoveTo で代わりに確かめた）・夕方と昼の見た目（夜で確かめた）。
- **人間が Play で見る 5 項目**: (1) 扉を出て右前の広場（案内板の右）に「しっぽのかご」があり、「しっぽ取り」を押すとこしにしっぽが付いて、コーチが空から来る (2) コーチのうしろから近づくと「取った！」、前からは取れない。コーチに取られると「取られた！」で 3 秒で生える (3) 屋根の上へにげると、コーチが近くに出直す (4) 取るとかごの上の数がふえる。120 秒で「おしまい！」と数。「もう一度」「終わる」が押せ、板が自分のキャラにかぶらない（スマホ横も） (5) 2 人で入るとコーチが帰り、子どもどうしで取り合える。モンコンを着けるとぬける

## GYM-REAL-001 ジムの用具と設備を実物らしい形と質感にする — Claude 2026-12-04

> ブランチ `claude/gym-real-001`（main 985a762 の上）。オーナー 2026-12-04 17:32 JST「ジム内の用具や設備のクオリティが低いので実物のようにブラッシュアップしてください。」アップロードは 12/1 20:02 の承認の範囲。ダメージ・試合の床・当たりの大きさは変えない。
- **作り**: `assets/blender/gym_kit.py`（pip の bpy 5.3 でクラウドでも動く）→ `assets/meshes/gym/gym_kit.fbx`（17 組・64 部品・32,860 三角形）・`gym_kit.json`・`assets/textures/gym/kit/`（質感 7 種 × color/normal/rough = 21 枚・512px。color は AlphaMode Overlay の絵で、透明な所 = MeshPart.Color）。ロゴ・文字・実在の商品の写しなし。
- **置きかえる物（GymProps）**: サンドバッグ（縫い目・補強の帯・打つ所のすれ・ベルト・D リング・輪の見える鎖・より戻し。鎖の上の端は今と同じ 2.55m）、フレーム（角パイプ・ななめの支え・三角の補強板・足の板とボルト・目玉。図面の大きさで作り `FinalSize`）、リング（ポスト・コーナーパッド・テープを巻いたロープ 3 段・ベルト。Ring_Mat・Ring_Platform・Ring_Trim はそのまま）、ロッカー（扉の箱は今と同じ大きさ・ガラリと取っ手のくぼみの絵・取っ手・かぎ穴・番号札）、ベンチ（木の板 3 枚・鉄の脚）、テレビ（うすいふち・壁の金具）。
- **小物（Assets.GymKit → GymDecor）**: キックミット・パンチングミット・すね当て（棚）、棚のグローブ = 装備のグローブのメッシュ（Assets.Gear）を 0.62 倍、ダンベル・丸いす・観葉植物・サボテン・壁の扇風機・時計・タイマー・ウォーターサーバー。見本が無いときは今までの部品のまま。
- **コード**: `GymProps.luau`（属性 `KeepLook` の部品は材質・色を上書きしない・`FinalSize` の見本は伸ばさない）、`GymDecor.luau`（`placeKit`・`placeGlove`・`faceToward`）、`GymPlan.luau`（棚の並びにすね当て・パンチングミット）。
- **確かめたこと（クラウド）**: Blender の見本の絵 `assets/textures/gym/kit/preview_all.png`・`preview_ring.png`。`check-luau-brackets.py`・`check-kids-kanji.py` OK。Studio・スマホ・重さは PC のスレッドで（下に追記）。
- **人間が Play で見る 5 項目**: (1) サンドバッグを「たたく」と今までどおり揺れ、鎖とフレームの目玉がずれない (2) リングのロープ・コーナーパッド・ポストがリングの角に合い、リングの中で戦える（床と当たりは前と同じ） (3) フレームの柱とバッグがぶつからない・柱に当たって止まる (4) ロッカーとベンチに今までどおり当たる (5) スマホ横でジムを歩いて、重くならない

## HUD-CLEAR-001 パネルや文字でプレイヤー（自分のキャラ）を隠さない — Claude 2026-12-04

> ブランチ `claude/hud-clear-center`（main ffa5b2b の上）。オーナー 2026-12-04 15:27 JST「メッセージパネルはオッケーです。その他のメッセージでプレイヤーが隠れるものがあるので、パネルやメッセージでプレイヤーが隠れないようにしてください。全体的に確認して修正して」。ランドマークの話の板（PR #252）は変えない。地名の漢字は別のスレッド。
- **決まり（`UI.luau` に道具）**: ひとりでに出る大きな字は上の帯のすぐ下（`UI.bandY`：横向きスマホ 66・ほか 100）から、横向きスマホは 0.72 倍（`UI.placeBanner`）。読む板は画面の左がわ（`UI.leftColumnScale`）。画面のまん中から下には、ひとりでに出る字や板を置かない。
- **直したもの**: 号令（ComboCall）・きめ技（FinishFlash）・地区のかけ声（DistrictCall）・ラスト30秒（LastThirty）・ファイト！/ストップ！（RefereeSign）・止めた！/ガード！（GuardFx）・ずかんの「取った」・ラリーの数（RallyUI）・写真の台の札（PhotoSpot）→ 上の帯の下。コーチのひとこと（LoreLine）→ ふだんは左の縦長の板（ランドマークの板と同じ場所・同時には出ない）、モンコン中と結果の板が出ているあいだは下のまん中の細い帯。試合の結果（SmashResult）・街のスパーの結果（TownSparUI）→ 左がわ（「やめる」の下から）。街のスパーの砂時計 → 上の帯の下。トーナメントの「○回戦」→ 上の段の時計の右どなり。福岡ずかん → 左がわ（横幅 45% まで）。
- **そのまま**: ランドマークの話の板（OK 済み）・ロッカー（#238/#241）・技のパネルとジョブ（もとから左）・練習のパネル（右）・遊び方と通報（自分で開いて読む画面。通報の文は法務確認ずみなので形を変えない）。
- **確かめたこと**: `check-luau-brackets.py`・`check-kids-kanji.py` OK。Luau の型チェックと Studio の確認はこのクラウドではできないので NOT RUN（PC のスレッドに PC とスマホ横の画面で確かめてもらう）。
- **Studio 確認（PC のスレッド・f2b93a9・試しの place）**: コーチのひとこと・上の字・結果の板・PC のずかん・エラーなしは PASS。直したもの（2 つ目のコミット）: iPhone 横のずかんの右はしがキャラの左かたにかかった → スマホは横幅 34% まで。号令がコーチのお題（お知らせの帯 "Notice"）と重なった → お知らせが出ているときは、その下に 0.85 倍で出す。左のひとことの板と地区のかけ声の帯が重なった → 左に板があるときは、上の字の幅をその板をよけた幅にちぢめる（`UI.leftPanelRight`）。
- **人間が Play で見る 5 項目**: (1) スマホ横で、街を歩いているときにコーチのひとことが左に出て、自分のキャラにかぶらない (2) 試合で号令・きめ技・ラスト30秒・ファイト！が上の帯のすぐ下に出て、戦う 2 人にかぶらない (3) 試合のあとの結果の板が左に出て、まん中の自分が見える。「もう一度」「さんぽ」が押せる (4) ガードで「止めた！」が上に出る (5) ずかんを開くと左に出て、まん中の自分が見える。

## TOWN-019 大通りの歩道と縁石（LOOK-REAL-001 段階 2）と、重さの測り直し — Claude 2026-12-04

> ブランチ `claude/project-thread-2th6pi`（main 92db76e の上）。オーナー 2026-12-02「一言で進めるものは進めて」と、残件の返事（2026-12-04）をうけて。新しいアップロードなし。place の保存・公開はしていない。
- **変えたファイル**: `src/shared/Town13Layout.luau`（`SIDEWALK`）・`src/server/Town13.luau`（`buildRoads` に歩道と縁石）・`scripts/gen-town13-props.py`（大通りの歩道の上の部品に足もとの高さ）・それで作り直した `src/shared/Town13Props.json`・`docs/proposals/LOOK_REAL_2026-12-03.md`。
- **歩道**: 大通りの両がわに、はば 1.04 の敷石（Pavement・(150, 142, 132)・上の面 0.12）と、車道がわの縁石（Concrete・(198, 198, 192)・はば 0.16・上の面 0.14）。横の道の口・横断歩道・那珂川の橋の上で切る。見た目だけで当たりなし。車の道すじ（z 112.6 / 117.4）にはかからない。歩道の上の部品 102 個は足もとを 0.12 に上げた（`TownProps.luau` の row[6]）。
- **確かめたこと（PC の試しの place・昼・main 92db76e に歩道の変更を入れて）**: 歩道 19・縁石 19 の板ができ、歩道の上の部品で足もとが 0.1 より低いものは 0。エラーなし。道の目線の 2 枚と、Galaxy A06 の横向き（エミュレーター）で、歩道と縁石が見え、ボタンにかくれない（`.claude-shots/miniature/real/town13/sidewalk/`）。
- **重さ（PC の画面 1645×753・昼・空だけで 59〜60 fps・7 つの視点）**:

| 視点 | 今の公開版（92db76e・Play を始めて約 1 分・2 回） | 歩道を入れた版（Play を始めて数分・2 回目と 3 回目） |
|---|---|---|
| 広場 | 137,785 / 137,445 | 150,848 / 152,094 |
| 西 | 59,092 / 58,344 | 52,262 / 59,727 |
| 東 | 62,003 / 61,664 | 61,663 / 62,219 |
| 上 | **222,769** / 221,604 | 234,633 / **235,093** |
| 西の近く | 65,364 / 66,571 | 67,560 / 68,804 |
| 東の近く | 73,253 / 73,229 | 73,445 / 71,085 |
| うしろ | 220,226 / 218,457 | 218,270 / 218,517 |

- **わかったこと**: 同じ Play・同じ「上」の視点で、歩道と縁石を消すともどすをくらべると、235,464〜236,124（あり）と 235,008〜235,800（なし）で、歩道の差は出ない。2 つの列の差（上で約 +1.3 万）は、歩道ではなく、Play を長く続けて遠くの部品がこまかくなった分と、乗り物の位置（推測）。**長く落ち着いた今の街は約 23.5 万で、目標の約 22.9 万（前の街の落ち着いた最大）より約 6 千（約 3%）多い**。西と東の数が前（21 万台）より小さいのは、地図の向きの直し（#219・#220）で、同じ視点から見える物が変わったため。最初の Play は窓がうしろで 15 fps になり、使わない。
- **NOT RUN**: 実機・低めの機種・2 人以上・夜・影とメモリ。合格の線は、実機を見てからオーナーが決める。
- **人間が Play で見る 5 項目**: (1) 大通りの両がわに、車道より 1 段高い歩道と白っぽい縁石が見える (2) 横断歩道と横の道の口では、歩道が切れている (3) 街路樹・自転車・マンホールなどが歩道にうまらない (4) 歩道の上を歩いても、ひっかからない（当たりはない） (5) スマホ横画面で、歩道がボタンや人物をかくさない。

## TOWN-019 博多駅まわりの間のビルを実物の高さに寄せる — Claude 2026-12-04

> ブランチ `claude/project-thread-2th6pi`（main 63522c1 の上）。オーナー 2026-12-04 09:18 JST「博多駅まわりを直して」（`docs/proposals/LOOK_REAL_2026-12-03.md` 5 章の 3）。新しいアップロードなし。place の保存・公開はしていない。
- **変えたファイル**: `scripts/gen-town13-town.py`（`BLOCK_KEYS`・博多駅まわりの区画だけ型を入れかえる）・それで作り直した `src/shared/Town13Town.json` と `src/shared/Town13SmashLayout.json`（f44〜f48 だけ）・`docs/proposals/LOOK_REAL_2026-12-03.md`。
- **高さ**: f44〜f48 を 14〜35 m（a・b・d / e・h）→ 28〜48 m（d・c・d / g・i）。実物（PLATEAU の博多駅 ±300 m）は中央 31.6 m・75% 41.1 m・90% 51.0 m。1 行の間口は窓 26 個分のままなので、区画の外わく・家と店・並木・乗り物・舁き山の表は同じ（`gen-town13-props/traffic/yamakasa.py --check` OK）。三角形は約 +500。
- **確かめたこと（PC の試しの place・昼）**: `build_town13` 138 個・FAIL 0。Play で f44〜f48 の見た目の高さ 9.85 / 7.98 / 9.85 / 13.59 / 7.98・当たり 9.56 / 7.69 / 9.56 / 13.30 / 7.69。5 棟の当たりの中に、ほかの部品・当たりは入っていない。上からと道からの見た目、iPhone 16 の横向き（エミュレーター）で、博多駅のビルのとなりに高さのそろった通りに見え、ボタンにかくれない（`.claude-shots/miniature/real/town13/hakata_height/`）。
- **NOT RUN**: 実機・2 人以上・夜・重さの測り直し・こわすときの見え方（ビルの id は同じ）。
- **人間が Play で見る 5 項目**: (1) 博多駅のビルのとなりの通りのビルが、前より高く、駅のビルとつり合って見える (2) うらの列のいちばん高いビル（48 m）の屋上に、3 段ジャンプで上がれる (3) 5 棟とも、殴るとこわれて、少したつと元にもどる (4) 夜、5 棟の窓が光る (5) スマホ横画面で、ビルがボタンや人物をかくさない。

## P2-ZUKAN-002 福岡ずかんのカードを名所 35 か所に広げる — Claude 2026-12-04

> ブランチ `claude/p2-zukan-002`（main 63522c1 から）。オーナー 2026-12-04 09:18 JST「博多駅まわりを直して、図鑑カードも広げて」のうちカード（博多駅まわりは別スレッド）。クラウドで作った。

- **変えたファイル**: `Config.ZUKAN`（IDS = 35 か所・TEXT に flip/front/go）・新 `src/shared/ZukanCards.luau`（表 kid・裏 hist・行き方 go）・`src/client/Zukan.luau`（カードを大きく出して表↔裏・UIScale）・SPEC FR-2C.34 追記・`feature_list.json` P2-ZUKAN-002・資料 `docs/proposals/p2_zukan_002/README.md`（行き方の出典）。
- **確かめたこと（クラウド）**: `rojo build` OK・`check-kids-kanji.py` OK・`check-luau-brackets.py` OK。スマホ横 844×390 で文が入るかをブラウザではかった（表 24・歴史 14 のまま、行き方は 9 か所で 11）。NOT RUN: luau-compile・Studio の Play・エミュレーター。
- **人間が Studio Play で見る 4 項目**: (1) 博多駅以外の名所（例: くしだ神社・天神）でも話の板に「パシャ」 (2) ずかんに 35 まいのカード（まだは「？」）がならびスクロールできる (3) 取ったカードを押すと表＝ひとこと、「うらを見る」で歴史と行き方 (4) スマホのエミュレーターで板が画面に入り、字が読める。

## P2-ZUKAN-001 福岡ずかん（最初は 1 か所）— Claude 2026-12-03

> ブランチ `claude/p2-zukan-001`（main a241df1 から）。オーナー 2026-12-03 20:40 JST「おすすめの案で進めてください」（提案 `proposals-2026-12-03/KIDS_ADULTS_PROPOSAL_2026-12-03.md` 版2 の⑤）。クラウドで作った。

- **変えたファイル**: `src/client/Zukan.luau`（新・パシャ・その回だけのずかん・カードと裏の話）・`LandmarkTalk`（パシャのボタン・ずかんと同時に開かない）・`Main.client`・`Config.ZUKAN`（IDS = 博多駅だけ）・SPEC FR-2C.34・feature_list。
- **確かめたこと（クラウド）**: `rojo build` OK・luau-compile OK（Zukan・LandmarkTalk・Config・Main.client）・`check-kids-kanji.py` OK・`check-luau-brackets.py` OK。
- **NOT RUN**: Studio Play・スマホ。
- **人間が Studio Play で見る 5 項目**: (1) 街の博多駅に近づくと話の板に「パシャ」が出て、押すと白く光って「ずかんに 1 まい！」 (2) 右上（スマホはメニューの中）に「ずかん」が出て、開くと博多駅のカード、押すと裏の話 (3) ほかの名所では「パシャ」が出ない (4) モンコンを着ける・ロッカーを開くと、ずかんが閉じて「ずかん」ボタンも消える (5) スマホ横画面で、ずかんの板・パシャのボタンが読めて押せる（話の板の「つぎ」「×」と押しまちがえない）。
## P2-REFEREE-001 レフェリーの合図 — Claude 2026-12-03

> ブランチ `claude/p2-referee-001`（main a241df1 から）。オーナー 2026-12-03 20:40 JST「おすすめの案で進めてください」（提案 `proposals-2026-12-03/KIDS_ADULTS_PROPOSAL_2026-12-03.md` 版2 の③）。クラウドで作った。

- **変えたファイル**: `src/client/RefereeSign.luau`（新・SmashState の running の始まりで「ファイト！」、running → result で「ストップ！」）・`Main.client`・`Config.SMASH.REFEREE`・`Config.INTL.TEXT.fight/stop`・SPEC FR-2C.33・feature_list。
- **確かめたこと（クラウド）**: `rojo build` OK・luau-compile OK（RefereeSign・Config・Main.client）・`check-kids-kanji.py` OK・`check-luau-brackets.py` OK。
- **NOT RUN**: Studio Play・Local Server 2 人・スマホ。
- **人間が Studio Play で見る 5 項目**: (1) 2 人の試合が始まると、時計の下に「ファイト！」が 1 秒 (2) 180 秒で「ストップ！」が 1 秒、そのあと礼と結果の画面 (3) 観戦席の子にも出る・試合に出ていない子には出ない (4) 1 人の練習・スパー・街では出ない (5) スマホ横画面で、時計・ストックの札・ラスト30秒の字とかぶらない。
## TOWN-019 糸島と宗像の名所 v2（PR #242）の上げ直しと組みこみ — Claude 2026-12-03

> ブランチ `claude/project-thread-2th6pi`（main a241df1 の上）。オーナー 12/1 20:02 JST「studioアップロードは承認する」の範囲。place の保存・公開はしていない。
- **アップロード**: `assets/meshes/town13/t13c_*.fbx` の 6 個（SHA-256 は `t13c_kit.json` と一致・全部 審査 Approved）。`assets/manifest.json` の `AST-TOWN-037-*` の番号・SHA・三角形を書きかえ、v1 の番号は notes に残した。
- **コード**: `assets/studio/build_town13.luau` の t13c_ の 6 行（番号と README 0 章の min / max）。
- **確かめたこと（PC の試しの place・昼）**: 部品の組み立て 138 個・大きさ FAIL 0。二見ヶ浦・芥屋・白糸の滝・宮地嶽・宗像の前と後の写真（`.claude-shots/miniature/real/town13/coast_v2/`）。宗像の拝殿の屋根に立つと、見た目の屋根と足の高さが合う。宮地嶽の拝殿・本殿、宗像の拝殿・本殿の屋根の当たりの高さ 11.7 / 12.0 / 5.1 / 5.9。Galaxy A06（二見ヶ浦）・iPhone 16（宮地嶽）の横向き。
- **NOT RUN**: 実機・2 人以上・重さの測り直し（README の正味 +5,600 三角形ほど）。
- **人間が Play で見る 5 項目**: (1) 二見ヶ浦の 2 つの岩が丸みのある形に見える (2) 芥屋の大門の柱の岩が立ち並んで見え、横の段で上がれる (3) 白糸の滝の水が岩の切れこみから落ちる (4) 宮地嶽の石段を上がって拝殿の前まで行ける (5) 宗像の拝殿・本殿の屋根に乗っても、体が屋根にめりこまない。

## P2-TOMETA-001 ガードで止めた本人に「とめた！」— Claude 2026-12-03

> ブランチ `claude/p2-tometa-001`（main a241df1 から）。オーナー 2026-12-03 20:40 JST「おすすめの案で進めてください」（提案 `proposals-2026-12-03/KIDS_ADULTS_PROPOSAL_2026-12-03.md` 版2 の推奨①③⑤。①の最小）。クラウドで作った。

- **変えたファイル**: `src/client/GuardFx.luau`（guardBlock の体が自分・はじかれていない → 本人の画面に「とめた！」0.5 秒）・`Config.SMASH.GUARD.TOMETA`・`GUARD.TEXT.stopped`・`Config.INTL.TEXT.tometa`・SPEC FR-2C.32・feature_list。
- **確かめたこと（クラウド）**: `rojo build` OK・luau-compile OK（GuardFx・Config）・`check-kids-kanji.py` OK・`check-luau-brackets.py` OK。
- **NOT RUN**: Studio Play・Local Server 2 人・スマホ。
- **人間が Studio Play で見る 5 項目**: (1) スパー（ふつう）でコーチの技をガードすると「とめた！」が 0.5 秒 (2) ハイキックではじかれたときは出ない (3) 2 人の試合で、止められた側（当てた子）には「ガード！」だけ・「とめた！」は出ない (4) 「光の演出：OFF」で出ない (5) スマホ横画面で字がボタンや時計にかぶらず、ガードを続けて押せる。

## TOWN-SPAR-001 街のスパー（街でコーチをよぶ）— Claude 2026-12-03

> ブランチ `claude/town-spar-001`（`claude/p2-spar-001` の上に作った。#234 のマージのあとに main を入れる）。オーナー 2026-12-03「街並みに出ても相手してもらえるようにして」・同日 設計 版2 を承認。クラウドで作った。place の保存・公開はしていない。

- **コード**: `TownSparService`（新・よぶ・着地・2 人だけの組・砂時計・水とコート・出直し・勝ち負け・帰る・空き 4）・`TownSparUI`（新・「コーチをよぶ」・強さの板・砂時計・結果の板）・`SmashCombatService`（`setTownPair` / `clearTownPair`・組の 2 人はおたがいにだけ当たる・ふっとびはスパーの数だけ）・`SparCoach`（`ready`・`hold`・home なしはその場で待つ）・`FukuokaTown.inWater`・Remote `TownSpar`・`Config.SPAR.TOWN`・結果の板に「よかった1つ」（`SmashCombatService.townGood`・GoodPointBook）・当たりの組 `TownSparCoach` / `PlayerBodies`（コーチの体は人とぶつからない）。
- **確かめたこと（クラウド）**: `rojo build` OK・luau-compile OK（変えた 9 ファイル）・luau-analyze で Roblox の名前以外の未定義なし・`check-kids-kanji.py` OK・`check-luau-brackets.py` OK。
- **NOT RUN**: Studio Play・Local Server 2 人（ほかの子の技が当たらないこと）・スマホ・水の中の決め方（体の高さ）・コーチの着地と出直しの場所。
- **人間が Play で見る 5 項目**: (1) 街でモンコンを着けると「コーチをよぶ」が出て、強さをえらんでよべる (2) コーチがとんできて「さあ、こい！」のあとに打ってくる (3) 3 回ふっとばすと「（地区）でスパー クリア！」、負けてもモンコンは着けたまま (4) 遠くへふっとばしたら、けむりで出直してくる (5) 2 人目の子が打ってもスパーの 2 人に当たらない。
## P2-LAST30-001 ラスト30秒の盛り上げ — Claude 2026-12-03

> ブランチ `claude/p2-last30-001`（main 137d885 から）。オーナー 2026-12-03 12:00 JST のカード「1〜3をこの設計（版2）で作ってよいですか」に「全部OK、1→2→3の順に作る」。設計 `docs/proposals/BATTLE_FUN_1to3_2026-12-03.md` 1 章（ブランチ `claude/battle-fun-design-1to3`）。クラウドで作った。

- **変えたファイル**: `src/client/LastThirty.luau`（新）・`SmashHud`（時計を大きく赤く）・`SoundFx`（`setMusicSpeed`・`has`）・`Main.client`・`SmashMatchService`（SmashState に `round`・`lastStand`）・`Config.SMASH.LAST30`・`Config.SOUND.IDS.drum`（空）・`Config.INTL.TEXT`・SPEC FR-2C.28・feature_list。
- **人間が Studio Play で見る 5 項目**: (1) 2 人の試合で残り 30 秒に「ラスト30秒！」・ふちの赤い帯・赤く大きい時計・速い BGM (2) ジムのライトがゆっくり赤 ↔ 白・残り 10 秒から合図の音（5 秒から速く） (3) 2 人ともストック 1 で「さいごの勝負！」が 1 回 (4) 観戦席の子には大きな字が出ない・1 人の練習では何も出ない (5) 「光の演出：OFF」でライトが変わらない・スマホで字がボタンにかぶらない。
- **NOT RUN**: Studio Play・Local Server 2 人・スマホ。太鼓の音（Pro Sound Effects の番号を PC で選ぶ。それまでは click）。

## P2-GOODPOINT-001 試合のあとのコーチの「よかった1つ」 — Claude 2026-12-03

> ブランチ `claude/p2-goodpoint-001`（main 137d885 から）。オーナー 2026-12-03 12:00 JST のカード「全部OK、1→2→3の順に作る」。設計 `docs/proposals/BATTLE_FUN_1to3_2026-12-03.md` 2 章。クラウドで作った。

- **変えたファイル**: `src/shared/GoodPointBook.luau`（新・文の表と選び方）・`SmashCombatService`（markGood: 空中・コンビ・もどって当てた・今月の技・ガードで止めた・必殺技・パンチ／キック）・`SmashMatchService`（matchEnd に goodPoint・結果のひとことを出さない・今月の技のフック）・`SmashResult`（板の上の吹き出し）・`Config.GOODPOINT`・SPEC FR-2C.29・feature_list。
- **人間が Studio Play で見る 5 項目**: (1) 1 人の練習を終えると結果の板の上にコーチの顔と 1 行 (2) ガードだけ・空中で当てた、などで文が変わる (3) 何もしないと決まった文 (4) 結果の画面のあとにひとことの板が出ない (5) スマホで吹き出しが上の時計などにかぶらない。
- **NOT RUN**: Studio Play・Local Server 2 人・スマホ。

## P2-SPAR-001 ジムのスパー（コーチが相手・3 段）— Claude 2026-12-03

> ブランチ `claude/p2-spar-001`（main 137d885 から）。オーナー 2026-12-03 12:00 JST 設計 版2 をカードで承認「全部OK、1→2→3の順に作る」。クラウドで作った。place の保存・公開はしていない。

- **コード**: `SparCoach`（新・近づく・合図・打つ・すき・ガード）・`SmashMatchService`（スパーの始まりと終わり・コーチのストック 3・勝ち負け・保存・つぎの強さ）・`SmashCombatService`（`setCoachGuard`・代役のガードは 1 回止めたら外れる・リングアウトの知らせを止められるフック）・`PlayerData`（`spars`・VERSION 7・和集合）・`TrainUI`（スパーのボタン 2 つ）・`Config.SPAR`。
- **確かめたこと（クラウド）**: `rojo build` OK・luau-compile OK（変えた 6 ファイル）・luau-analyze で Roblox の名前以外の未定義なし・`check-kids-kanji.py` OK・`check-luau-brackets.py` OK。
- **NOT RUN**: Studio Play（1 人でスパー 3 段・ガード・クリアの印の保存）・スマホのボタン・2 人のときに始まらないこと・ラスト 30 秒との組み合わせ（#232 のマージのあとに足す）。
- **人間が Play で見る 5 項目**: (1) 1 人で「スパー」を押すと強さが変わり「スパーをはじめる」で始まる (2) 黄色いふちと「！」のあとに打ってくる (3) ふつうで同じ技を 2 回当てると青いふちで 1 発止める (4) コーチを 3 回落とすと「スパー クリア！」とボタンに印 (5) 負けると「おしい！ もう1回？」。

## GEAR-REAL-001 装備（グローブ・モンコン・パープラチアット・トランクス）を実物らしい質感にし、色ともようを増やす — Claude 2026-12-02

> ブランチ `claude/gear-real-001`（main 952ffb9 から）。オーナー 2026-12-02 22:10 JST「プレイヤーが装着するグローブ、モンコン、パープラチアット、トランクスも実物のような質感を出してください。バリエーションも増やして。」。クラウドで作った。place の保存・公開はしていない。

- **メッシュと画像**（`assets/blender/gear_kit.py` が 0 から作る・pip の bpy 5.3）: `assets/meshes/gear/gear_kit.fbx`（8 メッシュ・1 人あたり約 6,700 三角形）・`assets/textures/gear/`（512 の画像 26 枚＋見本の絵 2 枚）。色は MeshPart.Color、もようは SurfaceAppearance（AlphaMode Overlay）。ロゴ・文字・実在の商品の写しなし。
- **コード**: `GearLook`（新）・`GearService`（グローブとトランクスをメッシュに。見本が無ければ作りこんだ部品）・`MongkolService`（頭の輪とうでの輪をメッシュに・うでの輪の色ともようはロッカー・えらぶと 8 秒見せる）・`LoadoutTypes`（色を増やし、もようのカテゴリ 3 つとパープラチアットを足した・解禁 1/3/5 回）・`LockerUI`（ボタンを折り返す・もようのボタンは今の色の上に）・`SmashMatchService`（解禁が多いときは短く知らせる）・`Config.GEAR_REAL`。
- **確かめたこと（クラウド）**: `rojo build` OK・luau-compile OK・`check-kids-kanji.py` OK・`check-luau-brackets.py` OK・LoadoutTypes の sanitize（前の保存データ）を luau で確かめた・Blender（Cycles）の見本の絵 `assets/textures/gear/preview_all.jpg`。
- **NOT RUN**: アップロードと `assets/studio/build_gear.luau`（PC のスレッド）・Studio Play・向き（TURN・SWAP_LR）・スマホの見た目と重さ・2 人以上。

## TOWN-019 名所を全部入れたあとの重さの測り直しと、ゲームの place の組み直し — Claude 2026-12-02

> main 8e5bf18（PR #217 のマージのあと）。Ryota さんの「34872 を起動して」（14:49 JST）で Claude が Rojo を起動し、Ryota さんが Connect。保存は Ryota さん（15:05 JST）。公開はしていない。

- **ゲームの place**: コード（.luau 104 個）が main と同じことを長さとチェックサムで確かめ、`build_town13.luau`（中身のチェックサムを確かめてから）で `Assets.Town13` を組み直した（138 個・大きさ FAIL 0）。Play はしていない。保存は Ryota さん。保存のあと Rojo を止めた。
- **重さ（手元の試しの place・main 8e5bf18・昼・PC の画面・空だけで 62 fps・「上」で 50 秒待って落ち着いてから・7 つの視点を 2 回）**:

| 視点 | 1 回目 | 2 回目 | 前（軽い玉にした後） |
|---|---|---|---|
| 広場 | 118,853 | 118,320 | 115,759 |
| 西 | 213,432 | 214,383 | 195,151 |
| 東 | 212,242 | 211,778 | 194,315 |
| 上 | 221,695（落ち着いた時 222,139） | **223,223** | 201,751 |
| 西の近く | 194,563 | 197,179 | 182,287 |
| 東の近く | 188,413 | 186,493 | 173,227 |
| うしろ | 175,874 | 174,485 | 166,851 |
| 描く回数の最大 | 263 | 261 | 229 |

- **わかったこと**: 029〜037 の名所を全部入れて、落ち着いた最大は約 20.2 万 → **約 22.3 万**（+約 2.1 万）。目標の約 22.9 万（今の街の落ち着いた最大）より約 6 千少ない。最初の 1 回の Play は、空だけでも 16 fps で、数が少なく出た（最大 188,974）ので使わない（窓を前に出して Play し直した）。
- **NOT RUN**: スマホ実機・低めの機種・2 人以上・影とメモリ。合格の線は、実機を見てからオーナーが決める。

## TOWN-019 残りの名所 6 つ（TOWN-030・031・032・034・035・036）を組みこむ — Claude 2026-12-02

> ブランチ `claude/project-thread-lk61mr`（PR #216 のマージ 38b6455 のあと）。オーナー 12/1 20:02 JST「studioアップロードは承認する」・12/2 13:12 JST のランドマークの並列追加の依頼。Claude は place を保存・公開していない。

- **やったこと**: PR #206・#207・#209・#210・#212・#213 の FBX 20 個（全部 Approved・SHA-256 は各 README と一致）を `build_town13.luau` と `assets/manifest.json` に入れた。
  - 宝満山（#206）: `Town13Dazaifu`・`Town13DazaifuSeason` を新しい番号に。竈門神社（#207）: `Town13KamadoGegu`・`Jogu`・`Season` を足した。
  - 太宰府天満宮と春日神社（#209）: `Town13DazaifuLandmark` を新しい番号に、`Town13Kasuga` を足した。
  - 天神（#210）: `Town13Tenjin`・`Green`・`Season` を足し、`redbrick_b` を作り直した形（画像の組 hakata）に。
  - 百道（#212）: `t13m_dome`・`t13m_ezo`・`Night_seatower_b`（海のタワーの夜の灯り。`putNight` が名前で見つける）・`t13m_uminaka`・`t13m_marine` を足した。
  - 博多駅とキャナル（#213）: `canal_b` を新しい番号に、`Night_canal_b`・`Night_station_b`・柳橋の市場・中洲の川ぞいの道（と夜の灯り）を足した。
- `Town13.AREAS` に `Town13Kamado`・`Town13Kasuga`・`Town13Tenjin`・`Town13River`。`Town13.FAR` を作り、海の中道とマリンワールドを見えない壁の外 (-85, -177) に当たりなし・影なしで置く。
- `Town13Layout.LOTS` に `kasuga`・`castle`・`museum`・`garden`・`market` を足した（区画 23）。地下街の入口 3 つは歩道の上の小さな物なので区画にしていない。
- `gen-town13-town.py`: `SWAP`（`dome_b` → `t13m_dome`・場所と x z の外わくは同じ・高さ 22.874）と `EXTRA`（遊びのビル `ezo`・建物の外わく 164.2〜182.8 × 50.0〜64.9）を足し、当たり（ドーム 158・ezo 6）は `t13m_colliders.json` から読む。家と店・間のビルの場所は変わらない。こわせる建物は 209 → 210（ezo）。
- **PASS**: `rojo build`・かっこ（`build_town13.luau` も）・漢字・mcp-sync・5 つの台本の `--check`。
- **PASS（手元の試しの place・ENABLED = true・Studio の 1 人 Play・ゲームの place は使っていない）**: 部品 138 個の大きさ FAIL 0・新しいエラーなし・名所 17。竈門神社 20・春日 52・天神 27・市場 3 の部品。下宮の台へ地面から石段で上がり拝殿の前まで、上宮の石段、春日の石段（上の段 1.5）と神楽殿の舞台（1.4）、城跡の天守台の石段（4.6）、柳橋の市場の通りを端から端まで歩けた。ドームの屋根（まん中 22.87・わきの板）と遊びのビルの屋上に立てた。夜は海のタワー・博多駅・キャナル・市場・中洲の灯りが光る。Galaxy A06（下宮）と iPhone 16（遊びのビルの屋上）の横持ち。
- **NOT RUN**: 重さの測り直し（足した分は README の正味で合わせて約 +1.6 万三角形）、季節の色の切りかえ、スマホ実機、2 人以上、古い `dome_b` などを外すこと（新しい形をオーナーが見てから）。
- **人間が見る 5 項目**: (1) 宝満山と竈門神社 (2) 天満宮と春日神社 (3) 城跡・美術館・友泉亭・赤れんが (4) ドーム・遊びのビル・夜の海のタワー・海の中道 (5) キャナル・市場・中洲の夜

## TOWN-019 糸島と宗像（TOWN-037）を組みこみ、陸を広げる・空港の屋根の新しい部品 — Claude 2026-12-02

> ブランチ `claude/project-thread-lk61mr`（PR #215 のマージ e47fa52 のあと）。オーナー 12/1 20:02 JST「studioアップロードは承認する」・12/2 13:12 JST のランドマークの並列追加の依頼。Claude は place を保存・公開していない。

- **やったこと**: `t13c_*.fbx` を 6 個上げた（全部 Approved）。`Town13Layout.LAND` を x -245〜340 に広げ、`LOTS` に `itoshima` と `munakata` を足した。`munakata` は README の x 〜-185 だと JR ふうの高架と柱に重なるので、中の物（x 〜-205.7）に合わせて x 〜-199 にした。`Town13.AREAS` に `Town13Coast`、`build_town13.luau` に 6 行を足した。
- **陸を広げたことによる直し（gen-town13-traffic.py）**: 海ぞいの JR ふうは陸の外の海の上の高架（柱は海の底から）だったが、陸の中になったので、陸の上の高架にした（柱は地面から・北のはしを z -4 → 4・博多駅の横で止まる所は同じ z 89.9）。飛行機の着陸の通り道（滑走路の西・z 184〜206）が宗像の地区の中を通るので、確かめの対象から外し、そこに物を置かない決まりを `Town13Layout` に書いた。`Town13TrafficLayout.json` を書き出し直した。
- **空港**: PR #214 の日よけの屋根を上げた `t13_terminal.fbx` を上げ直し（105106713052925）、`terminal_b` と `Night_terminal_b` の番号と高さ（8.791・7.473）を直した。
- **変更ファイル**: `assets/manifest.json`・`assets/studio/build_town13.luau`・`scripts/gen-town13-traffic.py`・`src/server/Town13.luau`・`src/shared/Town13Layout.luau`・`src/shared/Town13TrafficLayout.json`・`progress.md`
- **PASS**: `rojo build`・かっこ（`build_town13.luau` も）・漢字・mcp-sync・5 つの台本の `--check`（区画 18・こわせる建物 209・くり返し部品 126・乗り物 OK・山笠 OK）。
- **PASS（手元の試しの place・ENABLED = true・昼・Studio の 1 人 Play・ゲームの place は使っていない）**: 部品 120 個の大きさ FAIL 0。海辺の部品 52（メッシュ 6・当たり 39）・新しいエラーなし。陸の地面は新しいはしまであり、見えない壁で x -245 と 340 で止まる。前の西のはし（x -185）をこえて歩ける。JR ふうは柱 11 本と根もとがあり、横切れる。宮地嶽神社の石段を上まで歩ける。空港は出発の車の道を端から端まで歩け、地面のジャンプと空中のジャンプ 1 回で日よけの屋根（y 7.44）に立てる。Galaxy A06（宮地嶽）と iPhone 16（二見ヶ浦）の横持ち。
- **NOT RUN**: 重さの測り直し（海辺は 3,762 三角形）、夜、スマホ実機、2 人以上、広場の絵地図と地区の四角に糸島・宗像を入れるか（TOWN-023）。
- **人間が見る 5 項目**: (1) 糸島と宗像の名所の見た目 (2) 陸が広くなって迷わないか (3) JR ふうの高架が陸の上になった見た目 (4) 宮地嶽の石段 (5) 空港の日よけの屋根と車の道

## TOWN-019 博多の寺社（TOWN-033）を組みこむ — Claude 2026-12-02

> ブランチ `claude/project-thread-lk61mr`（PR #211 のマージ 78a7dae のあと）。オーナー 12/1 20:02 JST「studioアップロードは承認する」・12/2 13:12 JST のランドマークの並列追加の依頼。Claude は place を保存・公開していない。

- **やったこと**: `t13j_*.fbx` を 10 個上げた（全部 Approved・番号は manifest）。`build_town13.luau` の `t13h_shrine` を作り直した櫛田神社 `t13j_kushida` に差しかえ（キーはそのまま・前の 106886302276543 は残す）、新しい 8 行と木の葉 `t13j_crown`（bare）を足した。`Town13.AREAS` に `Town13Shrines` を足した。`Town13Layout.LOTS` に筥崎宮・住吉と楽水園・東長寺を足した。東長寺は README の範囲（x -87〜-50.5・z 131〜155）だと、北の間のビル f47・f48 と空港の区画に重なったので、本堂の所（x -71.5〜-50.5・z 139〜155）と参道（x -87〜-71.5・z 139〜150）の 2 つに分けた（置く物はどれもこの中）。`gen-town13-town.py` の区画の数を 16 にした。
- **変更ファイル**: `assets/manifest.json`・`assets/studio/build_town13.luau`・`scripts/gen-town13-town.py`・`src/server/Town13.luau`・`src/shared/Town13Layout.luau`・`progress.md`
- **PASS**: `rojo build`・かっこ（`build_town13.luau` も）・漢字・mcp-sync・3 つの台本の `--check`（区画 16・こわせる建物 209・くり返し部品 126）。
- **PASS（手元の試しの place・ENABLED = true・昼・Studio の 1 人 Play・ゲームの place は使っていない）**: 部品 114 個の大きさ FAIL 0、寺社の部品 85（メッシュ 21・当たり 25）、新しいエラーなし。向き（筥崎宮は海へ・住吉と楽水園は大通りへ・東長寺の山門は参道へ）、門のまん中を歩いて通れる（筥崎宮の参道を海から社殿の前まで・住吉の鳥居・楽水園の門・東長寺の山門）、楽水園の茶室の当たりは茶室と同じ奥の西のすみ。櫛田神社の新しい形。Galaxy A06（筥崎宮）と iPhone 16（東長寺）の横持ち。
- **NOT RUN**: 重さの測り直し（寺社は合わせて約 4,700 三角形）、夜、スマホ実機、2 人以上。
- **人間が見る 5 項目**: (1) 4 つの寺社が実物らしく見えるか (2) 向き (3) 門を通れるか (4) 櫛田神社の新しい形 (5) スマホの横持ち

## TOWN-019 作り直した空港ターミナル（TOWN-029）を組みこむ — Claude 2026-12-02

> ブランチ `claude/project-thread-lk61mr`（PR #204 のマージ 0ae2bb5 のあと）。オーナー 12/1 20:02 JST「studioアップロードは承認する」・12/2 13:12 JST のランドマークの並列追加の依頼。Claude は place を保存・公開していない。

- **やったこと**: `t13_terminal.fbx` を上げて（105915997664531・Approved）、`build_town13.luau` の `terminal_b` を差しかえ、夜の窓 `Night_terminal_b` を足した（キーは前のまま。前の 87182768491457 は試作の place 用に残す）。`gen-town13-town.py` に作り直した名所の表（REMADE）を足し、外わくと当たり 8 個を `town13_airport_kit.json` から読むようにした。`Town13Town.json`・`Town13Colliders.json`・`Town13SmashLayout.json`・`Town13Props.json` を作り直した。手元の確かめで、名所には夜の窓が置かれていなかったので、`Town13.luau` の名所の所でも `putNight` を呼ぶようにした（夜の窓がある名所は、今は空港だけ）。
- **変更ファイル**: `assets/manifest.json`・`assets/studio/build_town13.luau`・`scripts/gen-town13-town.py`・`src/server/Town13.luau`・`src/shared/Town13Town.json`・`src/shared/Town13Colliders.json`・`src/shared/Town13SmashLayout.json`・`src/shared/Town13Props.json`・`progress.md`
- **PASS**: `rojo build`・かっこ（`build_town13.luau` も check_text で）・漢字・mcp-sync・3 つの台本の `--check`（こわせる建物 209・くり返し部品 126・三角形 24,261）。
- **PASS（手元の試しの place・ENABLED = true・Studio の 1 人 Play・ゲームの place は使っていない）**: 昼の見た目、夜は窓が光り昼は見えない（Night_Brk_terminal）、地面から 1 回のジャンプで日よけの屋根に立てる（y 4.11）、坂の上から 1 回のジャンプで屋根にのれる、屋根の前の地面を歩いて通れる、Galaxy A06 と iPhone 16 の横持ちで建物が分かり、iPhone 16 で屋根の上に立てた。
- **わかったこと**: 遊ぶ人の背の高さ（約 6 studs）に対して、日よけの屋根の下は 2.4 studs しかないので、出発の車の道（高さ 1.65）は坂をのぼったところで屋根につかえ、その上を歩くことはできない。坂の上で止まってもジャンプで屋根へ出られるので、とじこめられはしない。
- **NOT RUN**: 重さの測り直し（前の terminal_b 844 → 2,360 三角形で +1,516）、スマホ実機、2 人以上、夕方。
- **人間が見る 5 項目**: (1) 空港の形が実物らしく見えるか (2) 夜の窓 (3) 日よけの屋根にのる遊び (4) 坂をのぼると屋根につかえるのが気にならないか (5) スマホの横持ち

## GYM-105 奥の事務所の床の高さを、確認ずみに書き直す — Claude 2026-12-02

> ブランチ `claude/project-thread-6310n9`（worktree・PR #201 のマージ d9bd28c のあと）。オーナー 11:26 JST「奥の事務所の床の実際の高さ+20cmです。」

- **やったこと**: 奥の事務所の床（今の +0.2m）は実物と同じだったので、図面の説明（`docs/GYM_FLOORPLAN_SPEC.md`）とコードのメモ（`src/shared/GymPlan.luau`）の「現場は未確認」を、オーナーが確認した値に書き直した。床の高さ・形・当たりは変えていない（コードはメモだけ）。
- **PASS**: `rojo build`・かっこ・漢字。
- **PASS（新しい 1/13 の街とジムの扉・Studio の 1 人 Play・main 0df53f0 のコード〔Town13Layout.ENABLED = true〕・34872 の Rojo・今のアカウントと本番の保存先・歩くだけ・Claude は place を保存・公開していない）**: 街の原点は前と同じ (39.42, 784.85)。扉は開いていて当たりなし。扉の外の床は、ホール（`HallFloor`）から街の地面（`Land_2`）へつながり、腰の高さで前をさえぎる物はない。扉から街まで歩けて（街の中の判定は true）、ジムにもどれた（false）。Galaxy A06 と iPhone 16 の横向きの表示の、扉の外の画面で、ボタンどうしは重ならない（A06 は 1 回目は自動の道案内が道を見つけられず、2 回目で行けた）。新しいエラーなし（前からある ContentId 203785492 だけ）。
- **NOT RUN**: 街の中を広く歩くこと、新しい街での戦い、夜、スマホ実機、2 人以上。

## GYM-105 写真をもう 9 枚見て、受付と入口を足す — Claude 2026-12-02

> ブランチ `claude/project-thread-6310n9`（worktree・PR #171 のマージ dc4bae0 のあと）。オーナー 2026-12-02 09:50 JST「再開して」。アップロードなし。Claude は place を保存・公開していない。

- **やったこと**: 写真をもう 9 枚見た（合わせて 24 枚。全部は見ていない）。受付のカウンターの上の黄色い下がり壁（A-23 の「下がり壁」・下のはし 2.9m）と受付の中の黄色い天井、主扉の西の白い靴箱、非常口の緑の表示（文字なし）を足し、ラウンドタイマーを黒い箱に白い数字「3:00」のデジタル表示にした。写真・人の顔・スポンサーの名前やロゴは使っていない。
- **変更ファイル**: `src/shared/GymPlan.luau`・`src/server/GymDecor.luau`・`docs/GYM_FLOORPLAN_SPEC.md`・`progress.md`
- **PASS**: `rojo build`・かっこ・漢字。
- **PASS（Studio の 1 人 Play・昼・Ryota が起動しつないだジム用の Rojo 34873・今のアカウントと本番の保存先・歩くだけ・試合などはしていない）**: ジムの部品 417（上限 450）、`GymDecor` の部品に当たり・レイ・タッチなし、看板 2 枚の前 3 studs に見える部品は 0。看板の 9 点ずつへの目の高さのレイは、カウンターの前から 9 / 9。出てすぐの場所とリングの南からは 3 / 9、西からは 0 / 9 で、さえぎったのは前からある更衣室の前の壁（alcoveNorth・alcoveEast）だけ（今回の下がり壁ではない）。下がり壁と天井・靴箱・非常口の表示は画面で見えた。Galaxy A06 と iPhone 16 の横向きの表示の、出てすぐの画面で、ボタンどうしは重ならない。iPhone 16 の Play で新しいエラーなし（前からある ContentId 203785492 だけ）。Claude は place を保存・公開していない。
- **NOT RUN**: タイマーの数字が読めるか（画面で確かめていない）、夜・朝・夕方、試合、スマホ実機、2 人以上。
- **人間が見る 5 項目**: (1) 受付の黄色が写真と合っているか (2) 下がり壁が、保護者向けの看板の文字をかくさないか (3) 靴箱と非常口の表示の場所 (4) タイマーの数字が読めるか (5) 出てすぐの画面とスマホ表示

## GYM-105 写真の色と小物の仕上げ・夜の明るさ — Claude 2026-12-01

> ブランチ `claude/project-thread-6310n9`（PR #144 のマージ b5b3340 のあと）。オーナー 20:02 JST「studioアップロードは承認するので、本番公開の直前まですべてすすめてください。」。アップロードなし。Claude は place を保存・公開していない。

- **やったこと**: 写真をもう 6 枚見て（合わせて 15 枚。全部は見ていない）、サンドバッグを紺、正面のガラスの枠を白、更衣室とその前の上げ床を木の板にした。入口わきのいすとロッカー・サボテン・ダンベルの棚・壁の扇風機・更衣室の文字を足し、写真にないストレッチのマット 2 枚と、入口のすみの観葉植物 1 つをやめた。写真・人の顔・スポンサーの名前やロゴは使っていない。図面のマシン（レッグプレス）は残した。バランスボールは、リングから届く範囲に物を置かない決まりのため入れていない。
- **夜の明るさ**: GYM-105 でライトを 1.35 → 0.65 に下げたとき、夜の倍率（1.12）を見直していなかった。夜の Play で、ジムが暗く青く見えた。夜と夕方の倍率を 2（0.65 × 2 = 1.3）にした（夕方は、1.5 では少し暗く見えた）。
- **変更ファイル**: `src/shared/GymPlan.luau`・`src/shared/Config.luau`・`src/server/`（`GymDecor`・`GymProps`・`GymShell`）・`docs/GYM_FLOORPLAN_SPEC.md`・`progress.md`
- **PASS**: `rojo build`・かっこ・漢字。夜の 1 人 Play（今のアカウントと本番の保存先・試合などはしていない）で、ジムの部品 411（上限 450）、`GymDecor` の部品に当たり・レイ・タッチなし、サンドバッグの画像（SurfaceAppearance）は外れて紺、2 枚の看板の前 3 studs に見える部品は 0（サボテンを窓ぎわへ移す前）。ライト 1.3 で床は白く飛ばなかった。サボテンを移したあと、Galaxy A06 と iPhone 16 の横向きの表示の、夜の出てすぐの画面で、ボタンどうしは重ならず、サボテンも映らない。iPhone 16 の Play で新しいエラーなし（前からある ContentId 203785492 だけ）。
- **PASS（PC 表示・Play 中だけ、主な光の値を変えた。本当の時間帯の切りかえではない）**: 昼・朝・夕方（ライト 1.3）の、出てすぐの画面で色が見えた。昼の値で、扉の外のホールまで行き、ジムにもどれた。看板は、カメラを動かした直後の 1 枚では文字が出ていなかったが、待って撮り直すと 2 枚とも文字が出た（描画の待ちと考えられる）。リング側からは、看板の右側が更衣室の前の壁で隠れる。
- **NOT RUN**: 本当の昼・朝・夕方の切りかえ、朝と夕方の看板とスマホ表示、更衣室の文字の読みやすさ、小物のまわり全部の歩きやすさ、試合・リングの上の 3 段ジャンプ、スマホ実機、2 人以上。更衣室の男子の文字は小さい。
- **人間が見る 5 項目**: (1) サンドバッグ・ガラスの枠・更衣室の床の色 (2) 小物の場所が実物と合っているか（サボテンはわざと窓ぎわ） (3) 昼・朝・夕方・夜の明るさ (4) 2 枚の看板が読めるか (5) 更衣室の文字が読めるか

## TOWN-019 新しい福岡の街のスイッチを ON にする — Claude 2026-12-02

> ブランチ `claude/project-thread-lk61mr`（main d9bd28c から）。オーナー 12/2 11:26 JST「福岡の街並みも実装完了したならONにしてください」と、12/1 の「本番公開の直前まですべてすすめてください」。変えたのは `Town13Layout.ENABLED = true` の 1 行だけ。**本番の公開はオーナーがする。**

- **ゲームの place**: 12/2 11:40 ごろ JST、ゲームの Studio（Rojo 34872・コードは main d9bd28c と同じ）で、main の `build_town13.luau`（23,689 バイト・長さとハッシュを確かめた）を 1 回流し、`Assets.Town13` を 56 → 104 個に作り直した（大きさ FAIL 0・地区の 7 つ）。Play・保存・公開はしていない。**保存はオーナーにたのんだ。** この PR のマージまで、Rojo がつながっているフォルダのファイルは変えない（変えると、ゲームの Studio にすぐ入るため）。
- **PASS（番号のないローカルの Studio・main d9bd28c にこの 1 行・保存なし）**: ジムの部品 104 個を組み立て、昼に Play。ジムの中の出てくる所から、ガラスの扉を通って、広場・大通り（x −60〜60・z 32）を歩き、ジムにもどれた（サーバーの MoveTo・毎回 1.5 studs 以内に着いた）。広場の先の店（`h007`・`h010`）の当たりで止まるのは、建物なので正しい。当たり 386 個。
- **重さ（昼・PC・空だけで 61 fps・落ち着いてから・7 つの視点を 2 回）**: 最大 205,827（東）。「上」は落ち着いて 202,559。目標の約 22.9 万（今の街）より下。前の PR の 202,135 とほぼ同じ。
- **スマホ表示**: A06 のエミュレーターで、扉から広場を見て、「福岡の街へ ようこそ」の門と「スタジオへもどる」の札、ボタンが重ならない。夜とほかの地区のスマホ表示は、前の PR（同じ部品）で見た。
- **NOT RUN**: 実機（iPhone・低めの機種）、2〜4 人の Local Server、夕方、宝満山の階段、ゲームの place での Play、保存の後の place の中身。

## TOWN-019 太宰府・宝満山・大濠・浜・博多の新しい部品の組みこみと、重さを目標の下に（スイッチは OFF） — Claude 2026-12-02

> ブランチ `claude/project-thread-lk61mr`（main 1024cb9 から）。TOWN-026（#195）・027（#194）・028（#196・#197・#199）の部品。オーナーの「studioアップロードは承認する」（12/1 20:02 JST）で、FBX 28 個と画像 4 枚（組 `dazaifu`）を 1 回ずつ上げた（全部 Approved。`t13h_machiya_b` は 1 回目が Unknown Error で番号が出なかったので、同じファイルをもう 1 回上げた）。`Town13Layout.ENABLED = false` なので、遊ぶ街は今のまま。

- **やったこと**: `build_town13.luau` に、画像の組 `dazaifu`、博多（t13h）の新しい番号と 8 行、大濠・浜（t13b）の 9 行、軽い玉 `t13_ball`（画像なし）を足した。`AREAS` の見た目を、太宰府 = `dazaifu`・大濠 = `station`（こわせる家は `lite`）・季節の木 = `plain` にした。`assets/manifest.json` は、020・021 の 13 件を新しい版に書きかえ（前の番号は notes に残した）、026・027・028 の 19 件を足した。`t13b_torii` と `t13b_stand`（写真の場所用）は登録だけで、`TownPhotoSpot.luau` はまだ使わない（別の ID のファイル）。
- **重さ（昼・PC の画面 1192×522・空だけで 61 fps・「上」で約 50 秒待って落ち着いてから・7 つの視点を 2 回）**:

| 視点 | 今の街（OFF） | 新しい街（#198 まで） | 新しい部品を全部入れた後 | 軽い玉にした後 |
|---|---|---|---|---|
| 広場 | 114,056 | 126,322 | 116,295 | 115,759 |
| 西 | 199,054 | 212,878 | 200,803 | 195,151 |
| 東 | 217,312 | 234,837 | 227,471 | 194,315 |
| 上 | **228,369**（落ち着いた最大 228,826） | **245,886** | **237,399**（落ち着いた最大 237,755） | **201,751**（落ち着いた最大 202,135） |
| 西の近く | 222,812 | 230,685 | 217,087 | 182,287 |
| 東の近く | 178,475 | 195,540 | 191,575 | 173,227 |
| うしろ | 222,867 | 207,133 | 194,816 | 166,851 |
| 描く回数の最大 | 315 | 214 | 227 | 229 |

- **わかったこと**: 部品をかくして測ると、走る舁き山（368 部品）が約 4.1 万で、そのうち Roblox の球の Part 80 個が 34,560（1 個 約 430）だった。TOWN-028 が #199 で、新しい街では球を 80 三角形の `t13_ball` の写しにする変更を入れ、この PR で上げて登録した。**新しい街の落ち着いた最大は約 20.2 万になり、目標の約 22.9 万（今の街）より約 2.7 万少ない。** 今の街（OFF）は、球の Part のまま。前の Play の「上」約 26.1 万は、写真のために Claude が置いた写しが入っていた可能性が高いので、使わない（推測）。
- **PASS（番号のないローカルの Studio・スイッチ ON・保存なし・リポジトリのスクリプトを実行・スクリプト 113 個は実行の前後で同じ）**: 部品の大きさ 96 種類（FAIL 0）。こわせる物 215・街の部品 1,799。浜の 13 メッシュ・屋台 10・灯ろう 4・飾り山・舁き山が置かれ、走る舁き山は進む向きを向き（1.00）、山ごとの色が付いた。`seahouse`・`oh01`・`dh01` がジャブ 10 発でこわれ、見た目と当たりが消えた。太宰府の参道と橋・浜のデッキ・大濠の岸を歩いた（新しい部品で投げ出されない）。夜は、町家の窓 8・屋台の灯り 10 が Neon になり、光源 10 がついた。走る舁き山の玉 80 個が全部 `t13_ball` になり、球の Part は 0。クリスマスの電球 20。
- **見た目（Claude が画像で・一部 PASS）**: 昼の神社・屋台・大濠・浜・太宰府・宝満山。夜の屋台・町家。スマホのエミュレーターで、A06（夜・屋台・大濠・太宰府）と iPhone 16（夜・浜・町家・宝満山）を見て、ボタンと文字は重ならなかった。**大濠のまわりの家 16 けんは、小さなアパートのように見える**（オーナーに見てもらう）。軽い玉の頭は、遠くからは前と同じに見えた（近くの絵は NOT RUN）。
- **まちがえた確認**: `hk01` を殴ったつもりが `hk02` がこわれた（`hk02` の見た目が消えたかは見ていない）。写しを置いたまま測った重さ（約 26.1 万）は使わない。
- **NOT RUN**: 宝満山の階段を新しい見た目で歩く、飾り山と当たり、舁き山の上の人のめりこみ、夕方、クリスマス以外の行事、スイッチ OFF の Play、電車・バス・飛行機の吹っ飛び、影・メモリ、実機、低めの機種、2〜4 人、ゲームの place での組み立て。

## TOWN-019 電車・新幹線・車・バス・飛行機の組みこみと、重さの訂正（スイッチは OFF） — Claude 2026-12-02

> ブランチ `claude/project-thread-lk61mr`（main 3d3ef96 から）。TOWN-024（#190）と TOWN-025（#189・#191・#192・#193）の部品。オーナーの「studioアップロードは承認する」（12/1 20:02 JST）で、FBX 21 個と画像 4 枚を 1 回ずつ上げた（全部 Approved）。`Town13Layout.ENABLED = false` なので、遊ぶ街は今のまま。

- **重さの訂正（大事）**: Play を始めてすぐは、遠くのメッシュなどが粗く、三角形の数が小さめに出る（理由は推測）。同じ Play・同じ「上」の視点で、188,955 → 約 243,000 と変わり、その後の 70 秒は約 242,000〜244,000 で落ち着いた。**そのため、12/1 の「新しい街は 199,271〜205,800 で、今の街の 216,615 より軽い」という比較と、#185 の「243,141 → 205,800 に減った」は、測るのが早すぎた数で、使えない。** `RenderFidelity = Automatic` の効果は、確かめられていない。
- **測り方（これから）**: 「上」の視点で 45 秒くらい待ち、数が落ち着き、空だけの視点でも約 60 fps なのを確かめてから、7 つの視点を 2 回ずつ測る。この place では、画面に何もない時間も含めて 16 fps の Play もあり、そのときは三角形が約 15〜17 万と少なく出るので、使わない。
- **測り直した結果（昼・PC の画面 1192×522・約 56〜62 fps。値は 2 回のうち大きいほう）**:

| 視点 | 今の街（OFF） | 新しい街（電車だけ入れた） | 新しい街（電車・車・バス・飛行機を入れた） |
|---|---|---|---|
| 広場 | 114,056 | 124,335 | 126,322 |
| 西 | 199,054 | 210,783 | 212,878 |
| 東 | 217,312 | 232,395 | 234,837 |
| 上 | **228,369**（落ち着いたときの最大 228,826） | **243,650**（同 243,738） | **245,886** |
| 西の近く | 222,812 | 229,701 | 230,685 |
| 東の近く | 178,475 | 194,543 | 195,540 |
| うしろ | 222,867 | 203,937 | 207,133 |
| 描く回数の最大 | 315 | 206 | 214 |

- **くらべた結果**: 新しい街は、最大が今の街より約 1.7 万（約 7%）多い。描く回数は約 3 割少ない。乗り物の車・バス・飛行機で増えたのは、「上」で約 2,200。**街全体の目標を「今の街の落ち着いた最大（約 22.9 万）まで」に直した**（計画の 7 章）。あと約 1.7 万、減らす所を探す。影・メモリ・実機は NOT RUN。
- **やったこと**: `build_town13.luau` に、画像の組 `vehicle` と乗り物のメッシュ 30 個を足した（印 `bare` = 画像を付けず、見えたままにする。`_Window` と `_Paint`）。`assets/manifest.json` に 25 個を足した。
- **PASS（番号のないローカルの Studio・スイッチ ON・保存なし・リポジトリのスクリプトを実行）**: 部品 79 種類の大きさ。**乗り物は全部が新しいメッシュになり、箱の部品は 0**（車 16・バス 6・飛行機 2・電車と新幹線 24 両）。車とバスは正面が進む向き、先頭とうしろの顔は反対向き、3 つのメッシュの基準点のずれ 0。車体としっぽの色が付く。街でモンコンを着けてジャブ 1 発で、車 1 台が吹っ飛び、飛ぶ写しに本体・色・窓の 3 つが入った（別の Play で 1 回）。夜は窓 48 個が全部光った（電車 24・車とバス 22・飛行機 2）。
- **見た目（Claude が画像で・一部 PASS）**: 電車・新幹線・高架と駅、広場にならべたバス（赤い自作の波）と車 3 台、飛んでいる飛行機。字・ロゴはない。スマホのエミュレーターで、A06（夜・天神駅のホームと、広場の前の道）と iPhone 16（昼・広場の前の道）を見て、ボタンと文字は重ならなかった。オーナーの確認はまだ。
- **原因不明**: 「Failed to load … SurfaceAppearance」の知らせが、手元の Play で何回も出た。画像の組ごとに、1 つの部品で出るように見える（推測）。知らせが出た市場とバス（写しを近くに置いた）では、模様が見えた。初めての Play では、新しい部品 1 つの「being generated」（準備中）も出た。
- **まちがえた確認**: 16 fps の Play で測った重さと、モンコンを着けていないまま車を殴った確認は、数えていない。
- **NOT RUN**: スイッチ OFF の Play、電車・バス・飛行機を吹っ飛ばす動き、5 分後にもどる乗り物、昼と夜を切りかえたときの窓、窓の板の向きを全部見る確認、影・メモリ、実機、低めの機種、2 人以上、ゲームの place での組み立て。

## TOWN-019 乗り物のメッシュの受け口と、TOWN-024〜028 の分担（スイッチは OFF） — Claude 2026-12-02

> ブランチ `claude/project-thread-lk61mr`（main 298577c から）。オーナー 7:15 JST「town13_view.rbxl 見た目オッケーです。乗り物やその他のランドマークも実物と同じクオリティにブラッシュアップして」。見た目の OK を、スイッチを ON にする OK や公開の OK とは読まない。`Town13Layout.ENABLED = false` なので、遊ぶ街は今のまま。

- **ゲームの place**: 12/2 0:33 JST から、オーナーの「組み立ててOK」で `build_town13.luau`（298577c）だけを流した（`Assets.Town13` の子 56・部品 88・大きさ 49 種類とも PASS）。流す前と後に、コード 111 個が 298577c と同じことを確かめた。オーナーから「保存しました」（0:50 JST）と連絡があった。クラウドの最新は版 300（0:36 JST）で、部品を足した後だが、版の中身は直接見ていない。公開されたかは、この確認では分からない。
- **やったこと**: 計画に 7 章（分担・名前・重さと画像の上限）を、`feature_list.json` に TOWN-024〜028（全部 `passes: false`）を足した。`src/client/TownTraffic.luau` に受け口 `addMesh` を足した。新しい街で `veh_<名前>` があれば箱の代わりに使い、無い種類と、スイッチが OFF のときは今の箱のまま。`_Paint` に車体としっぽの色を付け、`_Window` を夜に光らせる。大きさの数字・動き・当たる距離は変えていない。
- **変更ファイル**: `src/client/TownTraffic.luau`・`feature_list.json`・計画・`progress.md`
- **PASS（番号のないローカルの Studio・スイッチ ON・夜・保存なし・仮のメッシュを家の部品から作った）**: 車と先頭の電車は正面が進む向き、うしろの顔は反対向き（進む向きとの内積が 1.00・-1.00。カーブの車は 0.69）。飛行機も前を向く。基準点の高さは、道 0.10・線路 10.12・地面の飛行機 1.70。車体としっぽの色が付き、車の窓は夜に光った。部品のないバス・新幹線などは、箱のままだった。
- **気になったこと（原因は不明）**: この Play だけ、Output に「Failed to load … SurfaceAppearance」が 6 つの部品で出た（市場・海のタワー・ドーム・太宰府・f11・hk06）。画面では、写った範囲の壁と窓の模様が見えた。`PreloadAsync` では 23 個の画像が全部 Failure だったが、見えている画像とも合わないので、判断には使わない。オーナーが見ている Studio の Output には出ていない。組みこむときに、もう一度見る。
- **NOT RUN**: スイッチ OFF の Play、本物の車両のメッシュ、仮のメッシュを使った吹っ飛び（写しの動き）・バス・新幹線の受け口、昼の窓、スマホ表示（今は部品がないので、見た目は変わらない）、実機、2 人以上。

## TOWN-019 夜にもどった建物の窓が光らないのを直す（スイッチは OFF） — Claude 2026-12-02

> ブランチ `claude/project-thread-lk61mr`（#186 のマージ 5429273 から）。#186 の Codex の P2 への直し。`Town13Layout.ENABLED = false` なので、遊ぶ街は今のまま。

- **問題**: 新しい街には `Visual/Night` がなかった。`TownSmashService` は、建物をもどすときの窓の見本をここから取るので、夜にこわした建物がもどっても、窓が見えないままだった。#186 では、夜にもどる動きは NOT RUN だった。
- **直し**: `Town13.luau` が、こわれない小さな見本 `Night_Reference` を `Visual/Night` に置く（海の底より下・当たりと影なし）。夜と夕方に光らせるのは今の `WorldClockService`。TOWN-023 のファイルは変えていない。
- **PASS（番号のないローカルの Studio・スイッチ ON・夜・保存なし）**: ビル f01 と町家 hk05 をジャブ 10 発でこわすと窓が消え、建物がもどると窓も同じ色で光った。**待つ時間は、写しの `RESPAWN` だけを 300 秒から 8 秒に変えて短くした**（リポジトリの値は 300 のまま）。
- **NOT RUN**: 夜の本当の 5 分、昼や夕方にもどるとき、途中で時間帯が変わるとき、スマホ表示（見本は見えない場所なので、ふだんの見た目は変えていない）、実機、2 人以上。

## TOWN-019 ビルの夜の窓の組みこみ（スイッチは OFF） — Claude 2026-12-02

> ブランチ `claude/project-thread-lk61mr`。`town13_night.fbx`（TOWN-023・#175）を 1 回だけ上げた（Approved・画像なし）。`Town13Layout.ENABLED = false` なので、遊ぶ街は今のまま。

- **アップロードの許可**: `docs/proposals/town13_night` が Studio の MCP Permissions の許可フォルダに入っていなかったので、オーナーが自分で足した（0:05 JST「追加しました」）。ファイルを移したり写したりはしていない。公式の説明では、この設定を変えられるのは本人だけ。
- **やったこと**: `build_town13.luau` に夜の窓 10 個（`Night_lite_a`〜`j`・1,124 三角形）を足した。`Town13.luau` が、間のビルと同じ場所・向きに `Night_Brk_<id>` で置く（当たり・影・問い合わせなし・はじめは透明）。光らせるのは今の `WorldClockService`、建物といっしょに消すのは今の `TownSmashService`。
- **変更ファイル**: `src/server/Town13.luau`・`assets/studio/build_town13.luau`・`assets/manifest.json`・計画・`progress.md`
- **PASS（番号のないローカルの Studio・スイッチ ON・夜・`Use2022Materials` は true・保存なし・リポジトリのスクリプトを実行）**: 部品 49 種類の大きさ。間のビル 48 棟すべてに窓があり、基準点のずれは 0、向きも同じで、48 個とも光った。ビル f01 はジャブ 10 発でこわれ、窓の光・ビル・当たり 2 つ（屋上の台をふくむ）がいっしょに消えた。
- **重さ（夜・PC の画面 1192×522・61〜62 fps・1 回の Play）**: 広場 124,827、西 175,395、東 204,463、上 **204,645**、うしろ 170,512 三角形。描く回数は最大 238。今の街の夜は測っていない。影・メモリ・実機は NOT RUN。
- **見た目（一部 PASS・画像 3 枚）**: PC の画面で天神のあたり、Galaxy A06（705×338）と iPhone 16（733×391）のエミュレーターで大通り。窓がぽつぽつ光り、ボタンと文字は重ならない。**エミュレーターなので、実機の軽さではない。**
- **NOT RUN**: 夕方と朝の窓、ランドマークと小さな家の夜の窓（部品が無い）、こわしたビルが夜にもどったときの窓、実機、低めの機種、2 人以上、試合、ゲームの place での組み立て。

## TOWN-019 新しい街の行事・水・とび移り・スマホ表示の確認（スイッチは OFF・コードの変更なし） — Claude 2026-12-01

> 写しのスイッチだけを ON・昼にした、番号のないローカルの place（保存なし・`Use2022Materials` は true）で確かめた。コードは #185 と同じで、`build_town13.luau` と `build_town_props.luau` もそのまま実行した。

- **行事（PASS・Play 中に 1 つずつ一時のフォルダへ作った）**: 15 の行事が全部できた。部品は 13〜57 個（上限 60）、看板も全部出た。当たりのある部品は、街の当たりとぶつからなかった（`Visual`・地面・道・今出ている行事は調べる対象から外した）。日付を変えた Play、行事の絵、夜の花火の見え方は NOT RUN。
- **水から出る（PASS・サーバーの `MoveTo` と 1 秒ごとのジャンプ）**: 那珂川の西と東、大濠、太宰府の池の 4 か所で、水の底（体の中心の y 1.45）から岸（3.66）へ上がれた。
- **とび移り（PASS・1 段ジャンプ）**: 家 h001 → h002、h002 → h003、ビル f02 → f03、f04 → f05。3 段ジャンプと、ほかの建物は NOT RUN。
- **失敗した確かめ方**: クライアントから `Humanoid:Move` を送る方法では、キャラクターが動かなかった（操作スクリプトを止めても同じ。理由は未確認）。このとき出たとび移りの「PASS」は、動かずに高さの条件を満たしただけなので数えていない。
- **スマホ表示（一部 PASS・エミュレーター・Claude が画像 3 枚で）**: Galaxy A06（705×338）は博多と広場、iPhone 16（733×391）は博多。ボタンと文字は重ならず、読めた。61 fps、81,430〜98,158 三角形、描く回数 87〜100。**PC の上のエミュレーターなので、実機の軽さではない。** 博多のふちの赤は、前からある地区の色のふち（`DistrictEdge`）だった。
- **2 回目の Play（PASS・1 人・昼・同じ place とコード）**:
  - 乗り物: 画面の乗り物の部品 307 個のうち、263 個が 3 秒で動いた（止まっていた 44 個は調べていない）。乗る動きは NOT RUN
  - 3 段ジャンプ: スペースを 3 回押して、体の中心が 13.7 studs 上がった（1 段は約 6.4 の計算）
  - こわした町家 `hk05`: 約 5 分後に、見た目と当たりがもどった（昼なので夜の窓は見えないまま）
  - 駅の坂: 天神・大濠・二日市（大牟田線）の 3 つを歩いて上がれた。二日市では、線路をわたってもう 1 つの線のホームまで行けた
  - 浜のラリー: ボールがコートのまん中に浮き、ジャブのあと、はじめの場所から最大 8.25 studs 動いた。数は 0 のままで、2 人でつなぐ動きは NOT RUN
- **2 回目の見た目（一部 PASS・画像 2 枚）**: 写真の場所のカメラの位置から見ると、台のうしろに海のタワーが見え、鳥居は左で台をかくさなかった（見る向きは手で決めた。ポーズと写真をとる動きは NOT RUN）。広場の絵地図には、川・扉・4 つの地区が出た。
- **NOT RUN**: 実機、低めの機種、2 人以上、試合、試合の画面のスマホ表示、乗り物に乗る動き、乗り物を吹っ飛ばす動き、ジムのリングでの 3 段ジャンプ、波、ビルの夜の窓（フォルダの許可待ち）、ゲームの place での組み立て。

## TOWN-019 遠くの大きなメッシュを自動で粗くして、新しい街を軽くする（スイッチは OFF） — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`（#184 のマージ c86da8e から）。`Town13Layout.ENABLED = false` なので、遊ぶ街は今のまま。新しいアップロードなし。

- **やったこと**: `assets/studio/build_town13.luau` の `AREAS` の部品を全部 `RenderFidelity = Automatic` にした（前は、太宰府・大濠・季節の木など 8 つの大きなメッシュが Precise）。部品の数と種類は減らしていない。
- **変更ファイル**: `assets/studio/build_town13.luau`・計画・`progress.md`
- **PASS（番号のないローカルの Studio・スイッチ ON・昼・保存なし・変更後のスクリプトをそのまま実行）**: 部品 39 種類の大きさ、Automatic でないメッシュは 0。
- **重さ（昼・PC の画面 1192×522・61〜62 fps。乗り物が動くので、Play ごとに数はゆれる）**:

| 視点（1 回ずつの Play） | 今の街（OFF） | 新しい街・変更前 | 新しい街・変更後（同じ設定を手で付けた Play） | 新しい街・変更後（スクリプトの Play） |
|---|---|---|---|---|
| 広場 | 131,761 | 122,162 | 121,735 | 118,703 |
| 西 | 183,384 | 201,612 | 173,720 | 167,935 |
| 東 | 208,967 | 219,540 | 200,043 | 199,271 |
| 上 | 187,184 | 243,141 | 205,800 | 186,803 |
| 太宰府 | 測っていない | 48,950 | 48,649 | 48,673 |
| 西の近く | 180,739 | 測っていない | 測っていない | 175,312 |
| 東の近く | 198,475 | 測っていない | 測っていない | 185,366 |
| うしろ | 216,615 | 測っていない | 測っていない | 183,285 |

- **くらべた結果**: 最大は、今の街 216,615、新しい街は変更前 243,141、変更後 205,800 と 199,271。最後の Play では、両方で測った 7 つの視点の全部で、今の街より少なかった（「上」は 187,184 と 186,803 でほぼ同じ。手で付けた Play の「上」は 205,800 で、今の街より多い）。描く回数の最大は、今の街が 340、変更後は 236 と 222。街の形がちがうので、同じ物どうしの比較ではない。10 万三角形は試作の仮の上限で、今の街もこえている。**影の重さ・メモリ・実機は NOT RUN で、軽さの合格ではない。**
- **見た目（Claude が画像 3 枚で・手で付けた Play）**: 上からの全体、太宰府と宝満山、大濠で、形のくずれや穴は見えなかった（一部 PASS）。遠くから近づくときの変わり方は NOT RUN。
- **木が黒く見えた理由**: 柳などの葉（`Fabric`）が黒かった。色の設定は正しく、`SmoothPlastic` にした 1 本は設定どおりの色だった。手元の place だけ `MaterialService.Use2022Materials = true` にすると、柳は薄い茶色に見えた。**手元の place の設定のせいで、街のコードは変えていない。ゲームの place の設定は、スクリプトから読めないので未確認**（前の Play では、葉はふつうに見えていた）。これからの手元の確認は、true の place で行う。
- **今の街の OFF の place**: 街の警告なしで起動し、重さを測った。遊ぶ確認は NOT RUN。
- **NOT RUN**: 遠くから近づく見え方、スマホ表示、実機、低めの機種、2 人以上、夜の重さ、影の重さ、ビルの夜の窓（フォルダの許可待ち）、ゲームの place での組み立て。

## TOWN-019 太宰府・大濠・博多の部品の組みこみと、道のくり返し部品（スイッチは OFF） — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナーの「studioアップロードは承認する」（20:02 JST）で、13 個の FBX を 1 回ずつ上げた（全部 Approved・新しい画像なし）。`Town13Layout.ENABLED = false` なので、遊ぶ街は今のまま。

- **やったこと**: TOWN-020 の 7 個と TOWN-021 の 6 個を `assets/manifest.json` と `build_town13.luau` に足した（1 つの FBX に 2 つのメッシュがある町家は、名前で選ぶ）。道のはしのくり返し部品 126 個（24,261 三角形）の表を作るスクリプトを足し、スイッチが ON のときだけ、`TownProps` が各モジュールの `props()` といっしょに置く（合計 216 個）。CI に `gen-town13-props.py`・`gen-town13-smash.py`・`gen-town13-yamakasa.py` の `--check` を足した。
- **変更ファイル**: 新しい `scripts/gen-town13-props.py`・`src/shared/Town13Props.json`、`src/server/TownProps.luau`・`src/server/FukuokaTown.luau`・`assets/studio/build_town13.luau`・`assets/manifest.json`・`.github/workflows/ci.yml`・計画・`progress.md`
- **入れていない物**: ビルの夜の窓（`town13_night.fbx`）。置いてあるフォルダが、Studio のアップロードの許可に入っていないため、止められた。エラーのとおり、コピーや移動で回避せず、オーナーに許可を頼んだ。
- **見つけて直してもらった物**: 海の家が 2 回登録され、「見た目が見つからない」と警告が出ていた。TOWN-023 が #183 で直した。
- **PASS（番号のないローカルの Studio・スイッチだけ ON・保存なし・リポジトリのスクリプトをそのまま実行）**: 部品 39 種類の大きさ、ランドマーク 16・ビル 48・店と家 108、くり返し部品 216。博多の歩き 3 本（商店街から大きな鳥居をくぐって神社、北の門、川ぞいの屋台の道）。夜は町家 8 けんの窓がつき、ちょうちんの光は 11。
- **PASS（main 40a0f8c を取りこんだ後）**: 海の家の警告が消えた（こわせる物は 215）。街でモンコンを着け、ジャブ 10 発で海の家・町家 hk05・家 h001・ビル f01・太宰府 dh01・大濠 oh01 がこわれて、見た目が消えた（町家の夜の窓は昼の Play で消えていることだけを見た）。当たりが消えたことを見たのは、海の家と、`Town13_<id>` の名前の hk05・h001・f01。**dh01・oh01 の当たりは未確認。** もどる動き（5 分後）は NOT RUN。
- **町家の間（幅 1.5 studs）は通れない**（`MoveTo` が止まった）。通り道として作った場所ではない。
- **重さ（main 2b32213 + この変更・昼・PC の画面 1192×522・61〜62 fps）**: 広場 122,162、西 201,612、東 219,540、上 **243,141**、太宰府 48,950、博多 14,207 三角形。**4 つの見え方が、試作の仮の上限 10 万をこえた。** 前の測定（174,703）より重い。街の部品は 2,473 個。今の街とはまだくらべていない。影の数は 0 と 35,331 にゆれるので、影の重さの合格ではない。次に軽くする。
- **見た目（Claude が画像で確認）**: 昼の博多と上からの全体は、ねらった場所の絵で一部 PASS。夜は、屋台のあたりの 1 枚だけで一部 PASS（1 枚は時間切れ）。灰色の空き地が多い。
- **NOT RUN**: スイッチ OFF の Studio の Play、ビルの夜の窓、行事を 1 つずつ、とび移り、水から出る動き、スマホ表示、実機、低めの機種、2 人以上、試合、ゲームの place での組み立て。

## TOWN-019 こわせる小さな店と家 108 けん・南の道と港の直し（スイッチは OFF） — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナーの「studioアップロードは承認する」（20:02 JST）で、`house_a`〜`house_e` を 1 回ずつ上げた（全部 Approved・新しい画像なし）。`Town13Layout.ENABLED = false` なので、遊ぶ街は今のまま。

- **やったこと**: こわせる建物を今の 196 より少なくしないように、軽い店 3 種類と家 2 種類を作った（1 けん 78〜126 三角形）。108 けん（店 40・家 68・合計 9,432 三角形）の場所を、スクリプトが決める。建物・区画・道のほかに、TOWN-022 の車の道すじ・高架・柱もよける。はじめは h107 が高架の柱に近すぎたので、この決まりを足した。
- **約束の直し（TOWN-022 が見つけた）**: 那珂川の南のはしを z 160 → 155.5（南の道が橋なしで川をまたいでいた）、港の区画を z 32 → 30（広場の前の道がかかっていた）にした。
- **023 のお願い**: `Town13.AREAS` に `Town13Play` を足した（モジュールができるまでは、とばす）。CI に `gen-town13-traffic.py --check` を足した。`gen-town13-smash.py` は、#175 のマージの後に足す。
- **変更ファイル**: 新しい `assets/blender/real_house_kit.py`・`assets/meshes/real_block/house_a〜e.fbx`・`assets/manifest.json`・`assets/studio/build_town13.luau`・`src/server/Town13.luau`・`src/shared/Town13Layout.luau`・`Town13Town.json`・`scripts/gen-town13-town.py`・`.github/workflows/ci.yml`・計画・`progress.md`
- **PASS（番号のないローカルの Studio・スイッチだけ ON・昼・保存なし。#176・#177 を入れる前で、家の一部は今とちがう場所）**: 部品 31 種類の大きさ、ランドマーク 16・ビル 48・店と家 108、家の列の間を歩く（3 本）。昼の見た目（画像 1 枚）は一部 PASS。
- **PASS**: 店と家の FBX の検査、SHA-256、新しい街と 022 の `--check`、今の街の 3 つの `--check`、かっこ、漢字、rojo build。
- **重さ（同じ Play・昼・PC の画面・61〜62 fps）**: 広場 64,584、西 101,500、東 **117,426**、上 102,172 三角形。街の部品は 1,344 個。**3 つの見え方が、試作の仮の上限 10 万をこえた。** まだ今の街の乗り物・行事などもふくむ数で、影の三角形は 0 と出た（影の重さの合格ではない）。全部そろってから測り直して、減らす。
- **NOT RUN**: 家の場所・川・港を直した後の Studio の Play、家をこわす動き、とび移り、スマホ表示、実機、2 人以上、夜の家。
- **次**: 太宰府・大濠と夜の窓の部品を上げて組みこむ。並木などの部品を、高架の柱や駅の坂をよけて置く。全部そろったら、重さをへらす。

## TOWN-019 1/13 の街を組み立てるコード（スイッチは OFF） — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。`Town13Layout.ENABLED = false` なので、遊ぶ街は今のまま。計画は `docs/proposals/TOWN_REPLACE_2026-12-01.md`。

- **やったこと**: スイッチが true のときだけ、`FukuokaTown.build` が 1/13 の街を作るようにした。陸・海・外の壁・ジムの扉・「街の中」の範囲は、今のコードを使う。新しい `Town13.luau` が、道・横の道・線と横断歩道・那珂川の橋・ランドマーク 16・間のビル 48・屋上の台と当たりを作り、ほかの ID のモジュール（`Town13Dazaifu`・`Town13Ohori`・`Town13Hakata`）があれば呼ぶ。広場では、古い港のタワー・魚市場・じゃまな木 2 本を作らない。道の面の約束（`ROADS`）と、横の道・横断歩道の表も足した。
- **名前の約束（TOWN-023）**: Model は `SmashWorld.FukuokaTown`、見た目は `Visual` の `Brk_<id>`、当たりは `Colliders` の `Town13_<id>`（属性 `TownId`）。`MeshMode` は true。部品が足りないときは warn を出し、当たりの形を色つきで見せる。
- **変更ファイル**: 新しい `src/server/Town13.luau`・新しい `assets/studio/build_town13.luau`・`src/server/FukuokaTown.luau`・`FukuokaAreas.luau`・`src/shared/Town13Layout.luau`・`Town13Town.json`・`scripts/gen-town13-town.py`・計画・`progress.md`
- **PASS（番号のないローカルの Studio・スイッチだけ ON の写し・保存なし）**: 部品 26 種類の大きさ（±2%）、ランドマーク 16 / 16・ビル 48 / 48、ジムの扉、広場 → 大通り → 西と東（川をわたる）・北の橋・南の道・太宰府の区画・港まで歩く（7 本）、街の 4 つのはしの見えない壁、向き（画像で: まっすぐ天神・右に海のタワーとドーム・左に博多）。
- **PASS（スイッチ OFF）**: かっこ、漢字、ゲームの rojo build、今の乗り物・舁き山・こわせる建物の `--check`、新しい街の `--check`。
- **まだ今の街の場所のまま**: 乗り物と高架・行事・かけ声・絵地図・浜の遊び・こわせる建物など（TOWN-020〜023 が作る。`TownSmashService` の「見た目が見つからない」の warn も出る）。くり返し部品（並木など）は、まだ置いていない。
- **NOT RUN**: スイッチ OFF での Studio の Play、昼の見た目、とび移り、重さ、スマホ表示、実機、2 人以上、戦い、ゲームの place での部品の組み立て。
- **次**: こわせる小さな家と店を約 100 けん足す（今の 196 より少なくしない）。そのあと、くり返し部品・材質と街の色を合わせる。

## TOWN-019 1/13 の街の置く場所の表と、座標の約束の直し — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。#172 の続き。まだ何も読みこまないので、ゲームの動きは変わらない（`Town13Layout.ENABLED = false`）。

- **やったこと**: ランドマーク 16・間のビル 48・屋上の台 1 の場所と、当たりの形を、スクリプトで作るようにした。重なり・港の区画からのはみ出し・大通りへのはみ出し・陸の外を、CI でも調べる。水と橋の場所と、大濠の池のずれも約束に足した。
- **直したこと**: スクリプトで調べると、(1) 天神の高架の区画と天神の大きなビルが 0.03 studs 重なる (2) 魚市場が港の区画から出る、と分かった。#172 の手の計算では、小さな数を四捨五入し、魚市場の向きの計算もまちがえていた。西の物のずれを 8 → 8.5 に、高架の区画を x 23.8〜30.2 に、魚市場の基準点を (39.6, 12) にした。
- **変更ファイル**: `src/shared/Town13Layout.luau`・新しい `src/shared/Town13Town.json`・`Town13Colliders.json`・新しい `scripts/gen-town13-town.py`・`.github/workflows/ci.yml`・計画・`progress.md`
- **PASS**: スクリプトの `--check`（重なり 0）、かっこ、漢字、ゲームの rojo build。**NOT RUN**: Studio の Play・スマホ・2 人以上。

## TOWN-019 1/13 の街への置きかえ: 座標と区画の約束・計画・SPEC — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナーの「Bで進めてください。なくなる機能は、同じクオリティで複数のスレッドで再実装して再現してください。」（22:08 JST）。B には SPEC の変更が必要だと伝えた後の返事なので、FR-2C.7 だけを変えた。正本（Obsidian）への追補はオーナー。

- **やったこと**: 今の街の機能を調べて、TOWN-019〜023 の 5 つに分けた。ほかのスレッドとぶつからないように、新しい街の座標・区画・直してよいファイルを決めた。新しい街は、試作を 180 度回した向き（左＝博多・まっすぐ＝天神・右＝大濠と百道・おく＝太宰府）。
- **変更ファイル**: 新しい `src/shared/Town13Layout.luau`（まだ何も読みこまない。`ENABLED = false`）・新しい `docs/proposals/TOWN_REPLACE_2026-12-01.md`・`docs/SPEC.md`（FR-2C.7）・`feature_list.json`（TOWN-019〜023。`passes:false`）・`progress.md`
- **PASS**: かっこの確認（92 個）、ゲームの rojo build、ランドマーク・間のビル・区画の四角の重なりが 0（計算）。
- **NOT RUN**: Studio の Play・スマホ・2 人以上・今のゲームの中での重さ（ゲームの動きはまだ変えていない）。
- **次**: この PR のマージのあと、5 つのスレッドで同時に作る。今の街の機能が全部そろって確かめられるまでは、今の街を出す。公開はオーナーが行う。

## TOWN-018 段階 J の iPhone の実機の結果（書類だけ） — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナーが iPhone で測り、写真と答えを送った（22:03 JST）。写真と place の番号は Git に入れていない。リポジトリのコードと今のゲームは変えていない。

- **PASS（この iPhone・15:25）**: p95 17.5 ms（目標 33.3 ms 以下）、1 分ごとの fps は 15 回とも 60、メモリは最大 1,088 MB。落ちない・熱くならない・かくつかない（オーナーの答え）。
- **はじめに落ちた原因**: 新しい別の「実機テスト」に公開され、place に書いてあった番号が合わなかった。番号を直すと、PC の Play で街が出た。その後の実機の写真でも、街が出ている。
- **NOT RUN**: 低めの機種、影だけの重さ、2 人以上、戦い、夕と夜、今のゲームの中での重さ。機種の番号・歩いた所・とび移った所は、聞いていない。
- **次**: 1/13 の街を今のゲームにつなぐかを、オーナーが決める（街を置きかえるなら、コードの前に SPEC の変更の承認がいる）。

## TOWN-018 残りの確認と、段階 J の実機テストの準備（書類だけ） — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。コードと部品は変えていない。試作の place には、実機テスト用の番号の属性だけを書いた（番号は Git に書かない・保存していない）。「実機テスト」の place と今のゲームは変えていない。公開はオーナーが行う。

- **PASS（PC の Studio）**: ドームの重なりなし（上からの場所だけで調べた）、7 か所へのとび移り 21 / 21（塔の前の低い建物もふくむ）、番号を書いた後の組み立て（586 個）。
- **一部 PASS**: 軽いビルと魚市場の PC の見た目（16 fps の Play・Claude が画像で）、魚市場の Galaxy A06 と iPhone 16 の表示（重さの表示が、建物の上に少し重なる）。
- **博物館の広場**: 見た目と合う低いひさしに上半身が当たって止まる（見えない壁ではない）。足場として残すので、玄関までは歩けない。
- **届かない所**: 管制塔の下の台から、窓の部屋の屋根へ（0 / 3）。ターミナルの屋根からは 3 / 3。
- **NOT RUN**: 本物の「実機テスト」の place での動き、実機、低めの機種、本物のキー入力、戦い、カメラの動き、ちらつき、段階 A〜C の見直し、2 人以上、夕と夜。影の重さは、まだ合格とは言えない。
- **次の人の作業（オーナー）**: 計画の 41 章の手順で、試作の Studio から「実機テスト」に公開して、スマホで 10〜15 分測る。**今のゲーム「アンカレッジ・スマッシュスタジオ」には、ぜったいに公開しない。**

## TOWN-018 間のビルを軽くして、新しいランドマーク 9 個を試作の街に入れる — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。承認は、すぐ下の記録と同じ（オーナーの 20:00 JST・20:02 JST の言葉）。軽いビル 14 個と、クラウドのスレッドが作ったランドマーク 9 個・画像 4 枚を上げた（全部 Approved）。そのうち、出なかった画像 2 枚を、同じ中身で上げ直した。1/13 の試作だけ。今のゲームのコードと place は変えていない。試作の place は保存していない。公開はオーナーが行う。

- **やったこと**: 間のビルの窓 2 × 2 つを 1 枚の面にまとめた（48 棟で 47,564 → 21,568 三角形の計算）。博物館・やぐら・運河のまち・五重の塔・ターミナル・管制塔・魚市場を作り直した部品に替え、浮見堂と赤れんがの館を足した。ランドマークは 16 か所で、全部が作り直した部品になった。並びを決め直して床を広げ、当たりを 41 個作った。
- **変更ファイル**: `assets/blender/`（`real_lite_kit.py`・`landmark_colliders.py`）・`assets/meshes/real_block/lite_a〜j.fbx`・`assets/textures/real_block/stage_j/lite_*.png`・`assets/manifest.json`・`assets/studio/build_real_block.luau`・`experiments/real_block/`（`StageJ.luau`・`RealBlockSpec.luau`・`LandmarkColliders.json`）・計画の 40 章・`progress.md`
- **PASS（PC の Studio）**: 大きさ、16 / 16 の組み立て（586 / 600）、重なりなし（ドームは調べていない）、決めた 5 か所へのとび移り 15 / 15、やぐらの石段・浮見堂の橋・運河のまちの中・横の道 2 本を歩く。**一部 PASS**: 見た目（Claude が画像で）、スマホ表示（場所と機種の組み合わせは計画の 40 章）。
- **FAIL**: 博物館の広場は、ひさしの前で止まる（ひさしの下が 4.1 studs で低いためと考えられる）。
- **重さ**: いちばん重い見え方は、PC の画面で 70,997 三角形（61〜62 fps）。同じ Galaxy A06 の表示では 86,277 → 68,293。影の数は安定しない。
- **画像のこと**: hakata の色と凹凸の 2 枚は、`SurfaceAppearance` で灰色のまま出なかった（Output に色の HTTP 502）。同じ中身を上げ直すと出た。なぜ出なかったのかは分からない。
- **NOT RUN**: 軽いビルを Studio の PC で近くから見る確認、ドームの重なり、残ったとび移り、魚市場を近くから見たスマホ表示、本物のキー入力、戦い、カメラの動き、ちらつき、段階 A〜C の見直し、実機、低めの機種、2 人以上、夕と夜。**どの形も、使ってよいかは確かめていない（一般に公開する前に見直す）**。
- **人間が見る 5 項目**: (1) 新しいランドマークが、それぞれの場所に見えるか (2) 間のビルが、近くで粗く見えないか (3) 博物館のひさしの前で止まるのが、いやではないか (4) 運河のまちの中を歩くと、体がめりこんで変に見えないか (5) スマホで街が重くないか

## TOWN-018 2 つならんだ塔と商業施設を、試作の街に入れる — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナーの「並列で実装してください。」（20:00 JST）と「studioアップロードは承認するので、本番公開の直前まですべてすすめてください。」（20:02 JST）で、`twin_b` と、PR #158 の `mall_b` を 1 個ずつ上げた（どちらも Approved・新しい画像なし）。1/13 の試作だけ。今のゲームのコードと place は変えていない。試作の place は保存していない。公開はオーナーが行う。

- **やったこと**: 2 つならんだ塔を作り直し、商業施設といっしょに段階 J に入れた。商業施設は大きいので、博物館（前の部品）を西へ動かし、床を西へ 12・南へ 6 studs 広げた。当たりは 17 個と 9 個。
- **変更ファイル**: `assets/blender/real_station_kit.py`・`assets/blender/landmark_colliders.py`・`assets/meshes/real_block/twin_b.fbx`・`assets/manifest.json`・`assets/studio/build_real_block.luau`・`experiments/real_block/shared/`（`RealBlockSpec.luau`・`LandmarkColliders.json`）・計画の 39 章・`progress.md`
- **PASS（PC の Studio）**: 大きさ、14 / 14 の組み立て（578 / 600）、重なりなし、塔の屋上（ふち）への 3 段ジャンプ 6 / 6、道・階段・坂・デッキを歩く、Galaxy A06（塔と商業施設）と iPhone 16（商業施設）の表示。**一部 PASS**: 見た目（Claude が画像で）、塔のテラス（高い段は外へずれる）。大通りから低い建物へのジャンプは、足の高さが合わなかったので PASS にしない。
- **重さ**: いちばん重い見え方は 86,277 三角形（Galaxy A06 の表示・61〜62 fps）。影の数は安定しない。空だけでも 16 fps の Play がまたあった（原因は不明）。
- **NOT RUN**: iPhone 16 での塔、本物のキー入力、戦い、カメラの動き、ちらつき、段階 A〜C の見直し、実機、低めの機種、2 人以上、夕と夜。**2 つの形を使ってよいかは確かめていない（一般に公開する前に見直す）**。
- **人間が見る 5 項目**: (1) 2 つの塔が、前後にずれて見えるか (2) 高いビルから塔の屋上へとび移れるか (3) 商業施設の大きな階段を、屋上のほうまで上がれるか (4) スマホで塔と商業施設が見やすいか (5) 街が重くないか

## TOWN-018 軽いバスを、試作の街に入れる — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナーの「バス アップロード OK」（19:47 JST）で 1 個を上げた（Approved）。画像は博多駅の物を使う。1/13 の試作だけ。今のゲームのコードと place は変えていない。試作の place は保存していない。

- **やったこと**: 段階 J のバス 2 台を、1 台 384 三角形の `bus_b` に入れかえ、当たりの箱の大きさを合わせた（段階 B・C は、前の `bus_a` のまま）。
- **変更ファイル**: `assets/meshes/real_block/bus_b.fbx`・`assets/manifest.json`・`assets/studio/build_real_block.luau`・`experiments/real_block/`（`StageJ.luau` は説明だけ・`RealBlockSpec.luau`）・計画の 38 章・`progress.md`
- **PASS（PC の Studio）**: 大きさ、場所と当たりの箱、14 / 14 の組み立て（567 個）、Galaxy A06 と iPhone 16 の表示、かっこ、試作の rojo build。**一部 PASS**: 見た目（Claude が画像で）。
- **重さ**: いちばん重い見え方が 89,764 → 85,444 三角形（計算どおり 4,320 減った）。61〜62 fps。影の数は安定しない。
- **16 fps のこと**: 空だけを見ても 16 fps と出た Play があった。次の Play では空も街も 61〜62 fps。街を描く重さのせいではないが、何のせいかは分からない。
- **NOT RUN**: バスにぶつかる・のる動き、本物のキー入力、段階 B・C の見直し、戦い、実機、低めの機種、2 人以上、夕と夜。
- **人間が見る 5 項目**: (1) バスが小さくてもバスらしく見えるか (2) 角ばりすぎて見えないか (3) バスに当たったとき、変な動きをしないか (4) スマホでもバスと分かるか (5) 街が重くないか

## TOWN-018 三角形を減らす: 軽いバス（Blender だけ）— Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。**新しい 1 個（`real_bus_2` の `bus_b.fbx`）は上げていない**（オーナーの「バス アップロード OK」待ち）。今の試作・番号・ゲームのコードと place は変えていない。

- **調べたこと**: 置いた部品は合わせて 76,407 三角形（Part の分をのぞく）。間のビル 48 棟が 47,564 でいちばん多く、ドーム 7,194、バス 2 台で 5,088。
- **やったこと**: 1 台 2,544 三角形のバスのかわりに、384 三角形の軽いバスを作った（2 台で 4,320 減る・計算）。画像は、上げてある博多駅の組を使うので、バスだけの画像の組がいらなくなる。今のバスより角ばっていて、ミラーがない。
- **変更ファイル**: `assets/blender/real_station_kit.py`・計画の 37 章・`progress.md`
- **PASS（Blender）**: FBX の形、UV、PC のユーザー名がない、画像が、上げてある物と同じ。**一部 PASS**: 見た目（Claude が絵で見た。オーナーの確認はまだ）。
- **NOT RUN**: Studio での見た目・重さ・影・当たり・スマホ表示・実機・2 人以上・夕と夜。
- **次**: OK のあと、1 個を上げて入れかえ、見た目と、減った三角形を確かめる。

## TOWN-018 点線を直した天神のビルを、試作の街に入れる — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナーの「点線の直し アップロード OK」（19:30 JST）で 1 個を上げた（Approved）。画像・並び・当たりは同じ。1/13 の試作だけ。今のゲームのコードと place は変えていない。試作の place は保存していない。形を使ってよいかは確かめていないので、一般公開の前に、かならず見直す。

- **やったこと**: 帯の上と下の面を暗くした `one_b` に入れかえ、番号を直した。
- **変更ファイル**: `assets/meshes/real_block/one_b.fbx`・`assets/manifest.json`・`assets/studio/build_real_block.luau`・計画の 36 章・`progress.md`
- **PASS（PC の Studio）**: 大きさ、当たりのデータとの比較、横の帯の白い点線（上から 1 つ・下から 1 つの向きで見えない）、14 / 14 の組み立て（567 個）、右の 14 階のビルから屋根へのとび移り（スクリプト・2 回中 2 回）、かっこ、試作の rojo build。4 つの見え方で 40,578〜89,764 三角形・61〜62 fps（空だけは 61）。
- **残ったこと**: たての柱のわきの細い点線と、横の壁をとてもななめに見たときの細かい点（原因は調べていない）。影の数は安定しない。
- **一部 PASS**: Galaxy A06 と iPhone 16 の表示（大通りからは、屋根が画面の外）。
- **NOT RUN**: 動かしたときのちらつき、本物のキー入力、戦い、実機、低めの機種、2 人以上、夕と夜。
- **人間が見る 5 項目**: (1) 横の帯の線が気にならないか (2) 歩きながら見て、ちらつかないか (3) 横の壁の細かい点が気にならないか (4) 屋根へとび移りやすいか (5) スマホで重くないか

## TOWN-018 天神のビルの白い点線と、南のビルからのとび移り（点線の直しは Blender だけ）— Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。**直した 1 個（`real_one_3` の `one_b.fbx`）は上げていない**（オーナーの「点線の直し アップロード OK」待ち）。今の試作・番号・当たり・ゲームのコードと place は変えていない。

- **点線の原因**: 格子の横の帯の上の面に、明るい屋上の絵をはっていた。Studio の一時の写しで、上の面を暗い絵に変えると、同じ向きで、ほとんどの点線が見えなくなった（写しは消した。いちばん上の帯の下の短い線と、たての柱のわきの細い点線は少し残る）。
- **やったこと**: 帯の上と下の面を、格子と同じ暗い絵にした（テラスの床と天井はそのまま）。大きさ・三角形・画像は同じ。
- **とび移り**: 南の 14 階のビルから屋根へは、はしから 3 回中 3 回のれた。まん中からも 3 回中 3 回のれたが、ぎりぎり（どれもスクリプト）。形と並びは変えない。
- **変更ファイル**: `assets/blender/real_station_kit.py`・計画の 35 章・`progress.md`
- **PASS（Blender）**: FBX の形、前の版と同じ大きさ・三角形、画像が同じ、PC のユーザー名がない。
- **NOT RUN**: 直した版の Studio での見た目（下から見た線も）・重さ・とび移り・スマホ表示・実機・2 人以上・夕と夜。人の手でのとびやすさ。
- **次**: OK のあと、1 個を上げて入れかえ、上と下の向きからくらべる。

## TOWN-018 作り直した天神の大きなビルを、試作の街に入れる — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナーの「天神のビル アップロード OK」（18:49 JST）で 1 個を上げた（Approved）。画像は博多駅の物を使う。1/13 の試作だけ。今のゲームのコードと place は変えていない。試作の place は保存していない。形を使ってよいかは確かめていないので、一般公開の前に、かならず見直す。

- **やったこと**: 大きなビルを `one_b` に入れかえ、左右の横の道の色を動かし、当たり（箱 7）を作って、番号を書いた。
- **変更ファイル**: `assets/meshes/real_block/one_b.fbx`・`assets/manifest.json`・`assets/studio/build_real_block.luau`・`assets/blender/landmark_colliders.py`・`experiments/real_block/shared/`（`RealBlockSpec.luau`・`LandmarkColliders.json`）・計画の 34 章・`progress.md`
- **PASS（PC の Studio）**: 大きさ、当たりの高さ、14 / 14 の組み立て（567 個）、重なり 0、右の 14 階のビルから屋根へ（スクリプト・3 回中 3 回）、屋根から塔屋へ（1 回）、左右の道を歩く、かっこ、試作の rojo build。4 つの見え方で 40,578〜89,764 三角形・61〜62 fps（空だけは 62）。
- **FAIL**: 大通りの南の 14 階のビルから屋根へ（1 回中 0 回・正面の途中で止まった）。
- **残ったこと**: 格子の横の帯にそって、白い点線のような線が見える（原因は調べていない）。
- **一部 PASS**: 見た目（Claude が画像で。近くの絵はとれなかった）、Galaxy A06 と iPhone 16 の表示（大通りからは、屋根が画面の外）。影の数は安定しない。
- **NOT RUN**: テラスの中、本物のキー入力、戦い、実機、低めの機種、2 人以上、夕と夜。
- **人間が見る 5 項目**: (1) 天神のビルらしく見えるか (2) 近くで見て、線やちらつきがないか (3) となりのビルから屋根へとび移って楽しいか (4) 左右の道がせますぎないか (5) テラスの白い柱を通りぬけることが気にならないか

## TOWN-018 天神の大きなビルの作り直し（Blender だけ）— Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。**新しい 1 個（`real_one_2` の `one_b.fbx`）は上げていない**（オーナーの「天神のビル アップロード OK」待ち）。今の試作・番号・ゲームのコードと place は変えていない。

- **やったこと**: 公式サイトの数字（高さ約 97 m・幅約 100 m・奥行約 70 m・地上 19 階と塔屋 1 階・階の使い方・格子のわく）から、天神の大きなビルを 1/13 で作り直した（3,072 三角形・本当の形の格子・6 階の緑のテラス）。画像は、上げてある博多駅の組を使い、新しい画像をふやさない。
- **変更ファイル**: `assets/blender/real_station_kit.py`・計画の 33 章・`progress.md`
- **PASS（Blender）**: FBX の形、高さ、UV、PC のユーザー名がない、画像 4 枚が上げてある物とバイトまで同じ。**一部 PASS**: 見た目（Claude が絵で見た。オーナーの確認はまだ）。
- **気をつける所**: 外のデザインにデザイナーの名前が公開されている、新しいビル。形を使ってよいかは確かめていないので、一般に公開する前に、かならず見直す。
- **NOT RUN**: Studio での見た目・線・重さ・影・新しい当たり・並び・とび移り・スマホ表示・実機・2 人以上・夕と夜。
- **次**: OK のあと、1 個を上げ、左右の道の場所を合わせて入れかえ、当たりを作り、重さを測る。

## TOWN-018 ドームの当たりを減らす（試作だけ・アップロードなし）— Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。見た目の部品・番号・今のゲームのコードと place は変えていない。試作の place は保存していない。

- **やったこと**: 置いた部品が 593 個で、仮の上限 600 に近かったので、ドームの見えない当たりを 141 → 110 個にした（屋根は 8 つの輪 → 7 つの輪、正面のガラスと床は 10 列 → 5 列）。置いた部品は 562 個。22 通りをくらべて選んだ。
- **差**: 屋根の差の平均は 0.090 → 0.106 studs。当たりのほうが 0.6 studs より高い点は、0.5 studs ごとの比較で 283 → 335 と、少しふえた。
- **変更ファイル**: `assets/blender/landmark_colliders.py`・`experiments/real_block/shared/LandmarkColliders.json`・計画の 32 章・`progress.md`
- **PASS（PC の Studio）**: 14 / 14 の組み立て（562 個）、屋根のはしへのとび移り（スクリプト・4 回中 4 回）、屋根を 6 つの向きに歩く、正面のガラスの上に立つ、かっこ、試作の rojo build。
- **NOT RUN**: 正面のガラスへのとび乗り（数が合わず、合格に数えない）、本物のキー入力、屋根での戦いとふっとび、横の面、重さの測り直し、実機、2 人以上。スマホ表示は対象外（見た目は同じ）。
- **人間が見る 5 項目**: (1) 屋根を歩いて引っかからないか (2) つなぎ目で急に上がらないか (3) デッキから屋根へとび移れるか (4) 正面のガラスの上に立てるか (5) 屋根で戦って、落ちたりうまったりしないか

## TOWN-018 作り直した港のタワーを、試作の街に入れる — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナーの「港のタワー アップロード OK」（18:15 JST）で 1 個を上げた（Approved）。画像は海のタワーの物を使う。1/13 の試作だけ。今のゲームのコードと place は変えていない。試作の place は保存していない。

- **やったこと**: 港のタワーを `porttower_b` に入れかえ、入口を大通りへ向けた。当たり（箱 3・円柱 8）を作り、番号を書いた。
- **変更ファイル**: `assets/meshes/real_block/porttower_b.fbx`・`assets/manifest.json`・`assets/studio/build_real_block.luau`・`assets/blender/landmark_colliders.py`・`experiments/real_block/shared/`（`RealBlockSpec.luau`・`LandmarkColliders.json`）・計画の 31 章・`progress.md`
- **PASS（PC の Studio）**: 大きさ、当たりの高さ、14 / 14 の組み立て（593 個）、重なり 0、下の建物の屋上（1 回）と展望室の屋根（管制塔から 3 回中 3 回・下の建物の所から 3 回中 3 回）へのとび移り（スクリプト）、かっこ、試作の rojo build。4 つの見え方で 41,200〜89,192 三角形・61〜62 fps（空だけも 61）。
- **一部 PASS**: 見た目と窓のつなぎ目（Claude が画像で）、Galaxy A06 と iPhone 16 の表示（大通りからは、タワーの上が画面の外。試作の重さの表示が、タワーに重なる）。影の数は安定しない。
- **NOT RUN**: 細い鉄骨のちらつき（動かして見る）、本物のキー入力、戦い、実機、低めの機種、2 人以上、夕と夜。
- **人間が見る 5 項目**: (1) 港のタワーらしく見えるか (2) 動くときに鉄骨がちらつかないか (3) 展望室の屋根へとび移って楽しいか (4) 鉄骨のすき間に入れないことが気にならないか (5) スマホでタワーの上まで見られるか

## TOWN-018 fps の調べと、港のタワーの作り直し（Blender だけ）— Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。**新しい 1 個（`real_tower_4` の `porttower_b.fbx`）は上げていない**（オーナーの「港のタワー アップロード OK」待ち）。今の試作・番号・ゲームのコードと place は変えていない。

- **fps**: 29 章の 16〜17 fps は、同じ試作の測り直しでは出なかった（街も空だけも 60.5 fps）。街を描く重さのせいだとは言えず、遅くなった原因は分からない。これからは空だけの向きもいっしょに測る。
- **やったこと**: 港のタワーを、高さ 100 m・展望室 70 m（福岡市のページ）で作り直した（1/13・2,220 三角形・本当の形の赤い鉄骨）。画像は、上げてある海のタワーの組を使い、新しい画像をふやさない。
- **変更ファイル**: `assets/blender/real_tower_kit.py`・計画の 30 章・`progress.md`
- **PASS（Blender）**: FBX の形、高さ、UV、PC のユーザー名がない、画像 4 枚が上げてある物とバイトまで同じ。**一部 PASS**: 見た目（Claude が絵で見た。オーナーの確認はまだ）。
- **NOT RUN**: Studio での見た目・線・重さ・影・新しい当たり・とび移り・スマホ表示・実機・2 人以上・夕と夜。
- **次**: OK のあと、1 個を上げ、試作の港のタワーを入れかえて、当たりを作り、重さを測る。

## TOWN-018 直した時計とドームを、試作の街に入れる — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナーの「時計とドーム アップロード OK」（17:45 JST）で 5 個を上げた（全部 Approved）。1/13 の試作だけ。今のゲームのコードと place は変えていない。試作の place は保存していない。

- **やったこと**: 駅とドームの FBX と、変わった画像 3 枚をいっしょに入れかえ、番号を直した。並びと当たりは同じ。
- **変更ファイル**: `assets/meshes/real_block/`（FBX 2）・`assets/textures/real_block/stage_j/`（PNG 3）・`assets/manifest.json`・`assets/studio/build_real_block.luau`・計画の 29 章・`progress.md`
- **PASS（PC の Studio）**: 大きさ、当たりのデータとの比較、ドームの線（2 つの向きで見えない）、時計の輪（1 つの向き）、Galaxy A06 と iPhone 16 の表示、14 / 14 の組み立て（589 個）、駅の屋上（1 回）とドームの屋根（動かし方を直して 3 回中 3 回。1 回目は FAIL）へのとび移り（スクリプト）、かっこ、試作の rojo build。
- **記録だけ**: 4 つの見え方で 39,760〜84,996 三角形。fps は 16〜17 と出た（前は 61〜62。原因は調べていないので、合格と言わない）。影は数えられていない。
- **NOT RUN**: 本物のキー入力でのとび移り、車の当たり、戦い、実機、低めの機種、2 人以上、夕と夜。
- **人間が見る 5 項目**: (1) ドームの線が気にならないか (2) 時計が遠くから読めるか (3) 屋根のうすい模様の線が気にならないか (4) 駅とドームにとび移って楽しいか (5) スマホで動きが重くないか

## TOWN-018 駅の時計と、ドームに残った線の直し（Blender だけ）— Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。**新しい 5 個は上げていない**（オーナーの「時計とドーム アップロード OK」待ち）。今の試作・番号・ゲームのコードと place は変えていない。

- **原因**: 時計は、白い面がふちより前に出ていて、ななめから見ると、ふちの片側がかくれた（LOD ではない）。ドームは、小さな面ごとに絵をはっていた。Studio の一時の写しで、屋根の UV を絵のはしから離すと、同じ画像のまま線が見えなくなった（写しは消した）。
- **やったこと**: 時計のふちを輪にして前に出し、針と目もりを太くした。ドームの屋根は、1 枚の絵を板の全体につなげてはった。
- **変更ファイル**: `assets/blender/real_station_kit.py`・`assets/blender/real_dome_kit.py`・計画の 28 章・`progress.md`
- **PASS（Blender）**: FBX の形、前の版と同じ大きさ、UV、PC のユーザー名がない、スマホ表示の絵と同じくらいの場所からの時計の見え方（Claude が画像で）。
- **NOT RUN**: 直した版の Studio での見た目・線・重さ・とび移り・スマホ表示・実機・2 人以上・夕と夜。
- **次**: OK のあと、5 個を上げ、FBX と画像をいっしょに入れかえて、同じ向きからくらべる。

## TOWN-018 博多駅・軽い車・線を直したタワーとドームを、試作の街に入れる — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナーの「駅と車 アップロード OK」「線の直し アップロード OK」（16:57 JST）で 16 個を上げた（全部 Approved）。1/13 の試作だけ。今のゲームのコードと place は変えていない。試作の place は保存していない。

- **やったこと**: 番号・読みこみ・並びを直し、駅の当たり（箱 12・ななめの板 8）を作った。車を、重い 2 台から軽い 8 台にした。置く部品が 613 個で仮の上限 600 をこえたので、589 個にへらした。
- **変更ファイル**: `assets/meshes/real_block/`（FBX 4）・`assets/textures/real_block/stage_j/`（PNG 12）・`assets/manifest.json`・`assets/studio/build_real_block.luau`・`assets/blender/landmark_colliders.py`・`experiments/real_block/`（`StageJ.luau`・`RealBlockSpec.luau`・`LandmarkColliders.json`）・計画の 27 章・`progress.md`
- **PASS（PC の Studio）**: 大きさ、14 / 14 の組み立て、駅の当たりの高さ、駅の屋上（3 回中 3 回）・大屋根・塔屋・展望テラスへのとび移り（スクリプト）、大屋根の下を歩く、Galaxy A06 と iPhone 16 の表示、かっこ、試作の rojo build。タワーの大きな線は、くらべた向きでは見えない。4 つの見え方で 39,736〜87,728 三角形。
- **残ったこと**: ドームの屋根の線は細くなったが、うすく残る。遠くやスマホ表示では、時計の絵がかけて見える。影の数は安定しない。
- **NOT RUN**: 本物のキー入力でのとび移り、車の当たり、戦い、実機、低めの機種、2 人以上、夕と夜。
- **人間が見る 5 項目**: (1) 駅が博多駅らしく見えるか (2) タワーとドームの線が気になるか (3) 大屋根・屋上・塔屋へとび移って楽しいか (4) 車の数と大きさ (5) スマホで動きが重くないか

## TOWN-018 博多駅の作り直しと、軽い車（Blender だけ）— Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。**新しい 6 個（`real_station_5`）は上げていない**（オーナーの「駅と車 アップロード OK」待ち）。今の試作・ゲームのコードと place は変えていない。

- **やったこと**: 公開されている数字（高さ 60 m・軒 53.8 m・南北 約 240 m・L 字形・直径 6 m の大時計）と、PLATEAU の形から読んだ奥行きで、博多駅を 1/13 で作り直した（3,162 三角形・実物と同じ左右の向き）。1 台 5,112 三角形の車のかわりに、220 三角形の車を作った。2 つは同じ 1 組の画像を使う。
- **変更ファイル**: `assets/blender/real_station_kit.py`・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（26 章）・`progress.md`
- **PASS（Blender）**: 書き出した 2 つの FBX の形、高さ・軒・時計の大きさ、UV、ファイルに PC のユーザー名がない。**一部 PASS**: 見た目（Claude が絵で見た。オーナーの確認はまだ）。
- **NOT RUN**: Studio での見た目・線・重さ・影・新しい当たり・並び・とび移り・スマホ表示・実機・2 人以上・夕と夜。
- **次**: OK のあと、上げて番号を書き、試作の駅と車を入れかえて、当たりを作り、重さを測る。

## GYM-105 保護者向けの看板と通報の案内が壁に埋まったのを直す — Claude 2026-12-01

> ブランチ `claude/project-thread-6310n9`（PR #141 のマージ 67e5c84 のあとの直し）。Codex の PR #141 の指摘（P2）。アップロードなし。Claude は place を保存していない。

- **原因**: GYM-105 で更衣室の仕切りの北の面が Y=10.135 になったのに、看板は Y=10.17 のままで、表示面が壁の中に入った。GYM-105 の確認では、看板が読めるかを見ていなかった。
- **やったこと**: 看板の位置を `lockerNorth` の壁の面から計算し、壁の手前 1cm に出した。左右のはしが壁に入らないよう、幅 2.0m → 1.84m・中心 X 7.6 → 7.595 にした。緑の壁は受付の東の壁へ移して葉をうすくし、丸い照明は 2.45m → 3.0m に上げた。
- **変更ファイル**: `src/server/WorldBuilder.luau`・`src/server/GymDecor.luau`・`src/shared/GymPlan.luau`・`docs/GYM_FLOORPLAN_SPEC.md`・`progress.md`
- **PASS**: `rojo build`・かっこ・漢字。1 人 Play（歩くだけ・今のアカウントと本番の保存先）で、2 枚の看板の前 3 studs に重なる見える部品は 0。Galaxy A06 と iPhone 16 の横向きの表示で、カウンターの前のあたり（高さ 8.2 studs）にカメラを置き、2 枚とも表に出ているのを見た。iPhone 16 では文字が全部見えた。カウンターの前まで歩けた。A06 の Play で新しいエラーなし（前からある ContentId 203785492 だけ）。
- **気になる点**: A06 では、この角度だと通報の案内の最後の行に、画面の「準備できた人」の表示が重なる（カメラの向きを変えたときは未確認）。
- **NOT RUN**: ふつうのカメラでの読みやすさ、夜、スマホ実機、2 人以上。
- **人間が見る 5 項目**: (1) 2 枚の文字が全部読めるか (2) カメラを動かしても、緑の壁・照明・いすが文字をかくさないか (3) スマホで読める大きさか (4) 夜も読めるか (5) カウンターの前まで行けるか
## TOWN-018 タワーとドームの線の原因と、直した版 — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。**直した 10 個は上げていない**（オーナーの「線の直し アップロード OK」待ち）。今の試作・ゲームのコードと place は変えていない。

- **やったこと**: Studio の Edit で画像を外してくらべ、線が、タワーは色の画像、ドームは色・つや・金属の画像で出ることを確かめた。2 つのスクリプトの余白を 8 → 32 画素にし、くり返す絵は反対がわの続きでうめた。ドームの屋根の板ごとの色のちがいもなくした。
- **変更ファイル**: `assets/blender/real_tower_kit.py`・`assets/blender/real_dome_kit.py`・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（25 章）・`progress.md`
- **PASS（Blender）**: 書き出した 2 つの FBX の形・大きさ・三角形の数（前の版と同じ）。**数字**: 小さくした画像では、ドームの屋根とタワーの鏡の面で、はしと内がわの色・つや・金属の差がへった（となりとまざるからという説明は推測）。
- **NOT RUN**: Studio での見た目（線が消えるか）・重さ・当たり・スマホ表示・実機。
- **次**: OK のあと、FBX と画像をいっしょに入れかえて、前と後をくらべる。答えを待つ間に、博多駅の数字を調べる。

## TOWN-018 作り直したタワーとドームを、試作の街に入れる — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナー 16:04 JST「タワーとドーム アップロード OK」。今のゲームのコード・place と、公開ずみの「実機テスト」は変えていない。

- **やったこと**: 見せた版と同じ 10 個を上げ（全部 Approved）、番号の一覧と読みこみのスクリプトに足した。試作のタワーとドームを入れかえ、新しい当たりを作って、見た目のメッシュとくらべた（深い穴を直した）。展望室の屋根に行けるように、となりのビルに機械室を足した。重い車を 5 台から 2 台に減らした。
- **変更ファイル**: `assets/manifest.json`・`assets/studio/build_real_block.luau`・`assets/blender/landmark_colliders.py`・`assets/meshes/real_block/`（`seatower_b.fbx`・`dome_b.fbx`）・`assets/textures/real_block/stage_j/`（8 枚）・`experiments/real_block/`（`server/StageJ.luau`・`shared/RealBlockSpec.luau`・`shared/LandmarkColliders.json`）・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（24 章）・`progress.md`
- **PASS（PC の Studio・ローカルの試作の place・保存していない）**: 大きさ、組み立て（14 / 14・580 個）、ドームの上、大階段、機械室から展望室の屋根のまん中（3 回中 3 回）、そこから鏡の面の上（2 回中 2 回）、車を減らしたあとの三角形（4 つの見え方で 50,949〜96,898・60 fps）。
- **FAIL**: 展望室の屋根の角（3 回中 0 回）。入れかえたすぐあとの三角形（最大 112,234。車を減らして直した）。
- **見つけたこと**: ドームの屋根に細い白い線、タワーの鏡の面にうすい大きな線（原因は未確認）。ドームの屋根のつなぎ目のそばなどに、見た目より約 1〜3 studs 高い当たりが残る。
- **NOT RUN**: ドームの正面のガラスの上へ行くこと、本物のキー入力でのとび移り、人の手での遊びやすさ、戦い、影の重さの合格、実機、2 人以上・夕と夜。
- **次**: 線の原因を調べる。博多駅の作り直しと、軽い車。

## GYM-105 ジムを図面どおりの広さと間取り・写真の色に作り直す — Claude 2026-12-01

> ブランチ `claude/project-thread-6310n9`（オーナーの「worktree OK」で、フォルダの中の別の作業場所 `.claude/worktrees/gym-105` を使用）。place は保存していない。アップロードなし。

- **やったこと**: `PLAN_SCALE` を 1、天井を 3.5m、リングを 4.5m 角に戻した。A-23 を拡大して、更衣室の前の壁と上げ床・柱・更衣室の仕切りと東の壁・鏡・ロッカー・ベンチの位置、主扉の開く向きを直した。色は写真に合わせた。ジムの `KB_SCALE` は 1.6、カメラは 9 / 19、準備 OK の範囲は 20（+10）で、GYM-101 の前の値。街のふっとびは `KB_SCALE_TOWN = 2.26` で今までと同じ。凍結値（S8）は変えない。扉が動いても街の原点 (39.42, 784.85) が変わらないように、ジムの `ORIGIN` を約 (11.55, 0, 795.56) にした（計算で確認）。
- **変更ファイル**: `src/shared/GymPlan.luau`・`src/shared/Config.luau`・`src/server/`（`GymShell`・`GymDecor`・`SmashCombatService`・`StreetFightService`・`FukuokaTown`）・`docs/GYM_FLOORPLAN_SPEC.md`・`feature_list.json`・`progress.md`
- **PASS**: `rojo build`・かっこの対応・画面の文言の漢字。
- **PASS（Studio の Edit・一時的な組み立て・Play ではない・片付けずみ・place は Claude から保存していない）**: 部品 359・光源 8・リングの台座とマットの外わく 16.07 / 15.57 studs（台座は 4.5m）・主扉の中心 X 39.42・ホールの北のふち Z 784.85（街の原点は前と同じ）。試合のカメラと同じ位置から、人のいないリング全体が見えた。主な光の値だけを昼の Play に合わせて見て、天井と天板の材質・床の色・ライトの明るさ（1.35 → 0.65）を写真に近づけた（色補正などは合わせていない）。
- **PASS（Studio の 1 人 Play・昼・未 push の変更もふくむコード・いまのアカウントと本番の保存先。オーナーの 2026-11-30 の「なんどでも遊んでよいです。」と、そのやりとりの範囲で、歩くこととジャンプだけ。試合・技・モンコン・ロッカー・ジョブは使っていない）**: 街の原点 (39.42, 784.85)。扉から街まで歩き（街の中の判定は true）、ジムにもどれた。3 段ジャンプ（キー入力・ジャンプ 3 回）の頭の上は 11.82 studs で、12.5 studs の天井より下。更衣室（男・女）と倉庫は、まっすぐ歩いて出入りできた。新しいエラーなし（前からある ContentId 203785492 だけ）。
- **気になる点**: 自動の道案内（Studio の道具）では、男子更衣室と倉庫への道が見つからなかった（女子更衣室は試していない。直接歩けば 3 つとも入れた）。出てすぐのカメラの右はしに、更衣室の前の壁が入る。
- **スマホ表示（エミュレーター・横向き・Galaxy A06 705×338 と iPhone 16 733×391）**: 出てすぐの画面（A06 は街も）で、移動・ジャンプ・通報・メニュー・緑のボタンどうしは重ならない。ボタンは押していない。ジムでは、緑のボタンが「観戦席」の文字の右はしに少しかかった。そのあと観戦席を (3.7, 8.9) から (3.4, 9.4) へ移し、同じ 2 つの表示で、出てすぐの画面では重ならないことを確認した。
- **93d1efe のあとに足したもの**: 受付のいす・丸い照明・緑の壁、マットのふちの黄色（写真から・位置は仮・当たりなし・光源なし）。1 人 Play で、ジムの部品は 388（上限 450）、マットの黄色（PC 表示）と受付の小物（A06 の表示・カメラは受付側）が見えた。PC 表示の Play で新しいエラーなし。小物を足したあとの、出てすぐのスマホ表示は NOT RUN。
- **NOT RUN**: リングの上での 3 段ジャンプ、試合・練習（ふっとび・リングアウト・試合中のカメラ）、夜の見た目、保存データの前後の比べ、スマホ実機、2 人以上。街の扉は、向きのほかは今の作りのまま（外は今の街。1/13 の街は別の place の試作なので、まだつながっていない）。残りの写真と小物（マットの黄色の模様など）もまだ。
- **人間が Studio Play で見る 5 項目**: (1) リング・壁・更衣室が実物と同じ配置か (2) 壁・床・天井・受付の色 (3) 扉から街へ出て、もどれるか (4) リングアウトのしやすさと試合中のカメラ（天井や壁にかくれないか） (5) 低い天井での 3 段ジャンプ、倉庫の扉（0.62m）を通れるか

## TOWN-018 段階 J の間のビル 14 個のアップロードと Studio の結果 — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナー 15:29 JST「段階 J アップロード OK」（原文は、前にかぎかっこが 1 つ）。**タワーとドームは上げていない**（OK 待ち）。今のゲームのコード・place と、公開ずみの「実機テスト」は変えていない。

- **やったこと**: 見せた版と同じ 14 個を上げ（全部 Approved）、番号の一覧と読みこみのスクリプトに足した。試作の街の 48 棟を、色の箱から軽いビルに入れかえた。
- **変更ファイル**: `assets/manifest.json`・`assets/studio/build_real_block.luau`・`assets/meshes/real_block/lite_*.fbx`（10 個）・`assets/textures/real_block/stage_j/`（4 枚）・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（23 章）・`progress.md`
- **PASS（PC の Studio・ローカルの試作の place・保存していない）**: 10 種類の大きさ、48 棟の入れかえ、見た目と当たりのずれ 0、Galaxy A06 と iPhone 16 の表示（Studio）。
- **記録だけ**: 77,203〜86,837 三角形・47〜50 draw call（前の部品のタワーとドームで測った）。
- **NOT RUN**: 入れかえたあとの、のぼる・とび移る、影の重さ、人の手での遊びやすさ、戦い、実機、2 人以上・夕と夜。
- **次**: タワーとドームの OK を待つ。入れかえたあとに、もう一度重さを測る。

## TOWN-018 海のタワーとドームの作り直し（Blender だけ）— Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。**10 個は上げていない**（オーナーの「タワーとドーム アップロード OK」待ち）。今のゲーム・試作のコードと place は変えていない。

- **やったこと**: 公開されている数字（タワー 234 m・展望室 116 / 120 / 123 m・アンテナ 111 m、ドームの直径 212 m・高さ 83.96 m など）から、1/13 の部品を作る 2 つのスクリプト。書かれていない所は設計値として、計画の 22 章に分けて書いた。
- **変更ファイル**: `assets/blender/real_tower_kit.py`・`assets/blender/real_dome_kit.py`・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（22 章）・`progress.md`
- **PASS（Blender）**: 書き出した 2 つの FBX の形（開いた辺・裏返しなし）、UV、高さと直径。タワー 1,800・ドーム 7,194 三角形、画像は 1 組ずつ。
- **NOT RUN**: Studio での見た目・重さ・影、新しい当たり、のぼる・とび移る、スマホ表示・実機。
- **次**: OK のあと、試作のタワーとドームを入れかえ、新しい当たりを作る。

## TOWN-018 段階 J に、これまで設計したランドマークを入れる（試作だけ）— Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナー 14:59 JST「福岡市内のランドマークの建物に見えません。これまで設計してきたランドマークを再現してください。」。**新しいアップロードはなし**。今のゲームのコード・place と、公開ずみの「実機テスト」は変えていない。

- **やったこと**: 今の街のために上げてある部品から、福岡市内の 14 か所を試作に読みこみ、1/13 の街の主役にした。自動の当たりで見えない坂ができたので、簡単な当たりに作り直し、見た目のメッシュと 1 stud ごとにくらべた。
- **変更ファイル**: `assets/studio/build_real_landmarks.luau`・`assets/blender/landmark_colliders.py`・`assets/blender/real_lite_kit.py`（説明だけ）・`experiments/real_block/`（`server/StageJ.luau`・`server/init.server.luau`・`shared/RealBlockSpec.luau`・`shared/LandmarkColliders.json`・`README.md`）・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（21 章）・`progress.md`
- **PASS（PC の Studio・ローカルの試作の place・保存していない）**: 14 か所の読みこみ・重なり 0・当たりの高さ 11 点・駅の建物のない所に見えない床がない（3 点）・スクリプトの 3 段ジャンプで、五重の塔のほかの 13 か所にのれた。
- **FAIL のまま**: 管制塔と港のタワーへ地面からのること（展望台の下にぶつかる。となりの屋根からは行ける）。
- **見つけたこと**: 今の街の博多駅の当たりは外わく 1 つの箱で、L 字の建物のない所にもある（数字の上。今の街の Play では確かめていない・この PR では直さない）。
- **NOT RUN**: 本物のキー入力でのとび移り、人の手での遊びやすさ、カメラ、戦い、影の重さ、スマホ表示・実機、2 人以上・夕と夜。
- **次**: 海のタワーとドームから、本物らしい見た目に作り直す。間のビル 14 個の答えを待つ。

## TOWN-018 段階 J: 1/13 の、ビルを飛び回る街（試作だけ）— Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナー 14:33 JST「1/13：ビルを飛び回る感じが出るようにして」。今の街も変えるかは書いていないので、試作だけ。**新しい 14 個は上げていない**。今のゲームのコード・place と、公開ずみの「実機テスト」は変えていない。

- **やったこと**: `RealBlockStage = "J"` で、1/13 の街（31 棟・道のはばをジャンプに合わせた）を組み立てる `StageJ.luau` と、今のゲームと同じ決まりの 3 段ジャンプ。1 棟を 1 つの軽い部品にしたビル 10 種類を作る `real_lite_kit.py`。
- **変更ファイル**: `experiments/real_block/`（`server/StageJ.luau`・`server/init.server.luau`・`client/AirJump.luau`・`client/init.client.luau`・`shared/RealBlockSpec.luau`・`real_block.project.json`・`README.md`）・`assets/blender/real_lite_kit.py`・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（19・20 章）・`progress.md`
- **PASS（PC の Studio・ローカルの試作の place・保存していない・ビルは箱だけ）**: 31 棟の組み立て、本物のキー入力で 3 段ジャンプ、スクリプトで動かしたビルからビルへの移動 16 回中 16 回、横断歩道と乗り物の位置、段階 A〜C の組み立て（24・77・246 個）。**Blender**: 10 個の形の検査（開いた辺・裏返しなし）、31 棟で 30,686 三角形・画像 1 組。
- **NOT RUN**: 軽いビルの Studio での見た目・重さ・影、人の手での遊びやすさ、カメラ、戦いとふっとび、スマホ表示・実機、2 人以上・夕と夜。
- **次**: オーナーの「段階 J アップロード OK」を待つ。そのあと 14 個を上げ、試作で確かめる。軽い街路樹と街灯を作る。

## TOWN-018 段階 C のアップロードと Studio の結果・街の大きさの見直し — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナー 14:08 JST「段階 C アップロード OK」（画像の組は 6 組）・14:18 JST「建物を飛び回りながら戦うので、スケールサイズは実物の50分の1にしてください。」。今のゲームのコード・place と、公開ずみの「実機テスト」は変えていない。

- **やったこと**: 14 個を上げ（全部 Approved）、番号の一覧と読みこみのスクリプトに足した。実物大の通りを試作の place で確かめた。縮尺の話を受けて、実物大の実機テストを止め、同じ通りを 1/50・1/25・1/13 に縮めてくらべた絵をオーナーに送った。
- **変更ファイル**: `assets/manifest.json`・`assets/studio/build_real_block.luau`・`assets/meshes/real_block/`（6 個）・`assets/textures/real_block/stage_c/`（8 枚）・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（4・18・19 章）・`progress.md`
- **PASS（PC の Studio・ローカルの試作の place）**: 部品 14 種類の大きさ・246 個の組み立て・見た目（Claude が画像で）・点字ブロックをふさがない・幹と街灯とバスの当たり・バスの屋根・ジャンプ（約 7.4 studs）。
- **記録だけ**: 最大で約 9 万三角形・21 draw call。1/50 の通りを 25 本並べると、約 110 万三角形・6,250 個で、細かい部品を並べる作り方は使えない。
- **NOT RUN**: 影の重さ、つや・でこぼこ・金属の画像の 1 枚ずつの確認、スマホ表示・実機、縮めたビルへとび乗るテスト、低めの機種、2 人以上・夕と夜。
- **次**: 縮尺と、試作だけか今の街も変えるかの答えを待つ。ビル 1 棟を 1 つの軽い部品に作り直す案を、Blender で作る（アップロードの前に OK をもらう）。

## TOWN-018 段階 C の組み立てのコードと、1 分ごとのメモリの表示 — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。**新しい 14 個は上げていない**（オーナーの 14:01 JST の「実機テスト OK」は、アップロードの OK とは受け取らず、「段階 C アップロード OK」をもう一度お願いした）。公開ずみの「実機テスト」と、今のゲームのコード・place は変えていない。

- **やったこと**: `RealBlockStage = "C"` で約 50 m の通りを組み立てる `StageC.luau`（当たりは箱だけ・境界は段階 C だけ ±110）。部品がないときは、部品ごとに 1 回だけ知らせて続ける。重さの表示に、1 分ごとのメモリ（保存も送信もしない）。サーバーの、部品を置く道具と最後のまとめを、3 つの段階で使えるように前へ出した。
- **変更ファイル**: `experiments/real_block/`（`server/StageC.luau`・`server/init.server.luau`・`shared/RealBlockSpec.luau`・`client/init.client.luau`・`README.md`）・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（18 章）・`progress.md`
- **PASS（PC の Studio・新しいローカルの試作の place・保存していない）**: 段階 C は、新しい 6 部品がないままで 156 個（部品が全部あれば 246 個）。知らせは 6 部品に 1 回ずつ。歩く確認・左側通行・1 分ごとのメモリの表示・段階 B（77 個）。段階 A は床と 1 階の箱だけ（窓の部品を入れていない）。試作の 4 つの Luau のかっこ（`check_text` を直接使った）・2 つの `rojo build`。**PC の数なので、実機の合格には使わない。**
- **NOT RUN**: 新しい部品の見た目・当たり・重さ、スマホ表示・実機、15 分分のメモリの表示、影の重さ、低めの機種、2 人以上・夕と夜。
- **次**: 「段階 C アップロード OK」のあとに 14 個を上げ、読みこみのスクリプトに足して、試作の place で確かめる。

## TOWN-018 段階 C の準備（Blender だけ）— Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。**A（6 組）か B（4 組）かと、新しい 14 個のアップロードは、オーナーの答え待ち。** 下は、Blender の中だけで A として作った案。アップロードなし。ゲームのコード・place は変えていない。

- **やったこと**: 街路樹（うすい閉じた葉 1,400 枚）・街灯・電柱の見本と、ビルの壁 3 種類・木・街灯で 1 組（`block`）。約 50 m の通りをならべ、部品と三角形を数えるしくみ（`street_c.json`）。部品 238 個・**81,660 三角形**（上限 100,000・うしろと向かい側の箱、子の人形はのぞく）。
- **調べたこと**: 福岡市の天神の景観の資料の写真 2 枚（明治通り・渡辺通り・とった日は不明）では電柱と電線が見えず、街灯が見えたので、大通りは街灯にした。無電柱化が終わったとは確かめていない（計画の 18 章）。
- **直したこと**: 葉が組の画像のほとんどを使い、石の壁がぼやけるところだった → 直して、部品ごとの細かさを書き出すようにした（壁 76・バス 89 画素 / m）。
- **変更ファイル**: `assets/blender/real_block_kit.py`・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（18 章）・`progress.md`（FBX と画像は入れていない）
- **PASS（Blender とファイル）**: 焼く前の 13 部品（画像の分け方を直す前・形は同じ）と、直した版から書き出した FBX 13 個で、開いた辺・向きの合わない辺・裏返しの形が 0。新しい 14 個に個人の名前なし。
- **NOT RUN**: Studio・スマホ表示・スマホ実機（6 組での重さとメモリ）・影の重さ・性能が低めのスマホ・2 人以上・夕と夜・似たデザインの調査（公開の前に見直す）。
- **次**: オーナーの答えのあと、試作の place に組み立て、1 分ごとのメモリの表示を足して、実機で測る。

## TOWN-018 段階 B のスマホの実機の結果（iPhone 17）— Claude 2026-12-01

> オーナーの「実機テスト OK」（12:07 JST）。非公開の体験「実機テスト」は、オーナーが作って公開した（入れるのはオーナーだけ）。**place の番号と写真は Git に入れていない。** 今のゲームのコード・place は変えていない。

- **結果（オーナーの写真と答え）**: 2 回目は iPhone 17 で 14:36。**p95 17.5 ms（目標 33.3 以下）・14 回の 1 分ごとの fps は全部 60・いちばん長いコマ 74 ms・メモリ 1,059 MB（最大 1,096 MB）・落ちず、熱くならなかった = PASS（iPhone 17 だけ）。** 1 回目は 6:53（10 分に足りないので、判定に使わない）で、p95 17.5 ms・60 fps・最大 890 MB。
- **途中で起きたこと**: 1 回目の公開のあと、番号を書く前だったので床が作られず、落ち続けた（動く place の判定は、決めたとおりに動いた）。番号を「実機テスト」の place の中だけに書き、PC の Play で歩道に立てることを確かめてから、オーナーが 2 回目の公開をした。**番号を書くまで落ち続けると、先に伝えていなかった。**
- **変更ファイル**: `docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（16・17 章）・`progress.md`（書類だけ）
- **NOT RUN**: 性能が低めのスマホ（Galaxy A06 など）・影の重さ・床が出るまでの時間・2 人以上・夕と夜。メモリがふえ続けるかも分からない（段階 C で、1 分ごとに記録する）。
- **次**: 見た目と実機（iPhone 17）の条件がそろったので、段階 C の準備に進む。画像の組の上限（4 組）を変えるかは、オーナーに聞く。広げるか（段階 D）を決める前に、低めの機種でも測る。

## TOWN-018 重さの表示の数え方の直し（Codex PR #131 の P2 が 2 件）— Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。実機で測る前の直し。**実機テスト用の体験は、まだ作っていない。** 今のゲームのコード・place は変えていない。

- **直したこと**:
  1. p95 がいちばん後ろの箱に入ると、全体の最大値を p95 として出していた → 数ではなく「199.9 ms 以上」と出す（いちばん長いコマは、別に出す）。
  2. 始めの 30 秒の境目をまたぐ長いコマが、最大値・平均・最初の 1 分に入っていた → そのコマは数えず、次のコマから時計を始める。
  3. 自分で見つけた所: 1 分より長く止まると、次の 1 コマだけで「1 分」になることがあった → 1 分ごとに新しく始める。箱を 0.5 ms から 0.1 ms にして、目標（33.3 ms）の近くを見分けられるようにした。
- **変更ファイル**: `experiments/real_block/client/init.client.luau`・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（16 章）・`progress.md`
- **PASS（PC の Studio・試作の place）**: 数え方だけを取り出して、Codex の例（16 ms × 94・210 ms × 5・5000 ms × 1 → 「199.9 ms 以上」。最大 5000 ms は別に出す）、33.2〜33.4 ms（33.3〜33.4 と出る）、199.85 と 199.95 ms。時計は、10 秒のあと 25 秒止まる例（止まった時間は数えず、最初の 1 分は 95 秒で決まる）と、計測中に 130 秒止まる例（1 コマだけの 1 分はできない）。最大と時計の例は、箱を 0.1 ms にする前に試した（その所のコードは同じ）。直したコードの Play でも、約 30 秒で数え始め、p95 などが出た（**PC の数なので、実機の合格には使わない**）。かっこ・試作の `rojo build`。
- **NOT RUN**: スマホ実機・15 分の計測・iPhone 16 での表示・直したあとの A06 での表示・影の重さ・2 人以上。

## TOWN-018 段階 B の見た目の合格と、実機テストの準備 — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナー（11:41 JST）:「実物らしいと感じるので、これで進めてください」= 段階 B の見た目の合格。**実機テスト用の体験は、まだ作っていない（オーナーの「実機テスト OK」待ち）。** 今のゲームのコード・place は変えていない。

- **調べたこと**: 公式の文書では、新しい体験は最初は Private で、遊べるのは持ち主と Edit の権限の人だけ。手順と、文書の中で書き方がそろっていない所は、計画の 16 章。
- **やったこと**: 試作のサーバーは、Studio の PlaceId 0 のファイルか、place の中の属性に書いた番号と同じ place のときだけ動く（今のゲームの place は必ず断る）。p95・fps・メモリを画面に出す表示（保存も送信もしない）。
- **変更ファイル**: `experiments/real_block/`（`client/`・`server/`・`real_block.project.json`・`README.md`）・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（15・16 章）・`progress.md`
- **PASS（PC の Studio）**: 判定だけを取り出した 9 通り・試験スイッチを切ると何も出ない・A06 の画面で表示が読める・8 部品の大きさ・2 つの `rojo build`（今のゲームの build に試作は入らない）。
- **訂正**: PR #123・#125・#130 に書いた「かっこの確認」（`check-luau-brackets.py`）は `src/` だけを調べるもので、`experiments/` と `assets/studio/` は入っていなかった。同じ確認の関数で、今の試作の 4 つのファイル（サーバー・表示・寸法・読みこみ）を直接調べて、問題なし（わざとこわした文は見つけた）。
- **NOT RUN**: スマホ実機・本物の別の place での判定・15 分の計測・iPhone 16 での表示・影の重さ・2 人以上・夕と夜。
- **次**: オーナーの「実機テスト OK」と機種名のあと、手順を送る。段階 C は、実機で目標に入ってから。

## TOWN-018 段階 B のアップロードと、試作の place での確認 — Claude 2026-12-01

> オーナーの「段階 B アップロード OK」（11:20 JST）。ブランチ `claude/project-thread-lk61mr`。**今のゲームのコード・place は変えていない。試作の place は保存していない。**

- **アップロード**: 直した版（`real_block_b4`）のメッシュ 7 つと画像 15 枚だけ。22 個とも審査 Approved。上げる前に、22 個の SHA-256 が見せた版と同じことを確かめた。番号と SHA-256 は `assets/manifest.json`（TOWN-018 の 27 個を、ファイルと照らし合わせて全部同じ）。`ground` の金属の画像は全部 0 なので上げていない。
- **やったこと**: 部品を読みこむスクリプトを 8 部品・5 組の画像にし、基準点は FBX から測った外わくで決めた。試作のサーバーに段階 B の組み立て（建物 1 棟・店・屋上のふち・歩道・車道・車）を足し、`RealBlockStage = "A"` で段階 A にもどせる。数の上限に、屋上のふちの高さと、店・歩道・車道・車の数も入れた。
- **変更ファイル**: `assets/manifest.json`・`assets/meshes/real_block/`（7 つ）・`assets/textures/real_block/stage_b/`（15 枚）・`assets/studio/build_real_block.luau`・`experiments/real_block/`・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（13・15 章）・`progress.md`
- **PASS・計測の数・NOT RUN**: 計画の 15 章の表。影をのぞいて、三角形は約 21,400〜21,700、draw call は 15〜16（空をふくむ）。
- **読みこみのスクリプト**: Studio では、説明のコメントを外し、部品の数を数える行を足した同じ内容を流した。
- **NOT RUN**: スマホ実機・影の重さ（計測に出なかった）・MicroProfiler・動画でのちらつき・2 人以上・夕と夜・3 段ジャンプ。
- **次**: オーナーが画像を見て「実物らしい」かを決める。実機は、非公開のテスト用の体験の公式の入り方を調べ、OK をもらってから。

## TOWN-018 見本のビルの箱と窓の重なりの直し（Codex PR #128 P2）— Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。確かめる絵の置き方だけの直し。**アップロードはしていない。** ゲームのコード・place は変えていない。

- **直したこと**: 見本の絵で、石のビル（`stone_a`）の窓の面と、うしろの箱の正面が、どちらも正面から 0.28 m にあって重なっていた。箱の正面を、部品の厚みより 0.01 m 手前にした（石の壁とベランダは 0.39、事務所は 0.29）。1 階の店の窓（0.25）も、箱より手前にある。
- **変更ファイル**: `assets/blender/real_block_kit.py`（絵を作る所だけ）・`progress.md`
- **PASS（Blender）**: `window,shop,ground,city` を作り直し、通りの絵で石のビルの窓が見えた。10 部品の三角形と大きさは、直す前と同じ。
- **NOT RUN**: Studio での見た目・当たり・重さ・スマホ（まだアップロードしていない）。段階 C で建物を組むときも、箱を窓より奥に置く。

## TOWN-018 福岡らしいビル・屋台・新幹線の見本 — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナーの選択 A（許可なし・本物は写さない）の続き。**アップロードはしていない。** ゲームのコード・place は変えていない。バスのデザインは、オーナーが OK（10:13 JST・アップロードの OK ではない）。

- **やったこと**: 高さをそろえた 3 種類のビルの壁（ガラスの事務所・石の壁・ベランダ）、字のない屋台、オリジナルの新幹線（客室・扉つき・先頭・台車）の見本。実在のビル・店名・ロゴ・車両の形や模様は写していない。決まりと寸法は計画の 14 章。
- **直したこと**: 最初の絵で、屋台が歩道の点字ブロックをふさいでいた → ビルの間の広場へ移した。なべの向き・木目・ちょうちん・中の暗さ・新幹線の先の平らな面と半分に切れた窓を直した。5 角より多い面は、どの部品も三角形に分ける（接線を書き出すため）。
- **変更ファイル**: `assets/blender/real_block_kit.py`・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（14 章）・`progress.md`
- **PASS（Blender とファイル）**: 焼く前の形を調べた全部の部品と、最後に書き出した `city`（いっしょに作った window・shop・ground をふくむ）と `shin` の FBX の読み直しで、開いた辺 0・向きの合わない辺 0・裏返しの形 0。接線の警告なし。
- **NOT RUN**: Studio での見た目・当たり・重さ・スマホ表示・スマホ実機・2 人以上・夕と夜。新幹線の寸法と、屋台の奥行き・高さのきまりの資料での確認。似たデザインの調査（公開の前に見直す）。
- **残り**: 画像の組は合わせて 8 組（計画の上限は 4 組）。段階 B の重さを測ってから、まとめるか、上限を変えるかをオーナーに聞く。1 階はどのビルも同じ店で、上の階は同じ窓のくり返し。屋台の中は少し暗い。
- **次**: 段階 B の 22 個（`real_block_b4`）のアップロードの OK 待ち（見本は入らない）。そのあと、試作の place で確かめる。

## TOWN-018 面の向きの直しと、オリジナルのバス・電車の見本 — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。オーナーの「許可は取れませんが、Aで進めて。」（09:48 JST）と、バスの写真の「このカラーリングにして」（10:00 JST）。**アップロードはしていない。** ゲームのコード・place は変えていない。

- **見つけた問題（アップロードの前）**: PR #126 のスクリプトで作った段階 B の 7 つの FBX を調べると、どれにも、開いた辺や裏返しと判定された形があった。箱などの面が点を共有しておらず、自動の向きの処理で一部の面が裏返ったことが原因（Roblox では裏の面が見えない）。前に「大きさとファイルを確かめた」と伝えたが、面の向きは確かめていなかった。オーナーに伝えて、アップロードを止めた。
- **直したこと**: 同じ立体の面は点を共有して作る。焼く前に、つながった形ごとに「閉じている・向きがそろっている・外を向いている」を調べ、だめなら止まる（`check_solid`）。大きさに 0 を書くと、焼かずに形だけを調べる。
- **やったこと**: オリジナルの路線バス（白と赤の自作の波）と通勤電車（紫と金色の自作の山なみ）の見本。会社のロゴ・文字・車体の模様・特ちょうのある形は写していない。決まりと残りは計画の 14 章。
- **変更ファイル**: `assets/blender/real_block_kit.py`・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（13・14 章）・`progress.md`
- **PASS（Blender とファイル）**: 段階 B・バス・電車の 12 部品で、焼く前と、書き出した FBX の読み直しの両方で、開いた辺 0・向きの合わない辺 0・裏返しの形 0。同じ調べ方で、直す前の段階 B の 7 つは全部だめだった（調べ方が問題を見つけられることの確認）。車とバスの長さ・高さは計画の ±2%。上げる予定の段階 B のファイル（メッシュ 7・画像 15）に個人の名前なし。
- **NOT RUN**: Studio での見た目・当たり・重さ・スマホ表示・スマホ実機・2 人以上・夕と夜。電車の寸法の資料での確認。似た模様がほかにないかの確認（公開の前に見直す）。
- **次**: 段階 B の 22 個は、直した版を見せて、アップロードの OK 待ち（バスと電車は入らない）。次の見本は、福岡らしいビルの並び、そのあと新幹線。

## TOWN-018 段階 B の部品（Blender）と、PR #125 の P2 の直し — Claude 2026-12-01

> ブランチ `claude/project-thread-lk61mr`。**アップロードはしていない（オーナーの OK 待ち）。** ゲームのコード・place は変えていない。

- **直したこと（Codex PR #125 の P2）**: 計画の 12 章の「重さの差が大きいのは影」を、「影の三角形数の差が大きかった。実際の処理負荷への影響は未計測」に直し、代わりの案は確かめる仮説にした。
- **やったこと**: 窓・店・自動ドア・屋上のふち・歩道・車道・車の 7 つの部品と、画像 4 組を作るスクリプト（`assets/blender/real_block_kit.py`）。寸法・三角形・残っている所は計画の 13 章。
- **変更ファイル**: 上のスクリプト・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（12・13 章）・`progress.md`
- **PASS（Blender とファイル）**: 車の長さ 14.19・高さ 5.31 studs（計画の ±2%）。車体の閉じた形（開いた辺 0）。全部の部品の UV は 0〜1。画像はどれも 1024px で、色・でこぼこ・つやの画像に真っ黒の画素は 0%。上げる予定のファイルに個人の名前なし。
- **ゲームの Studio（09:15 に開き直したもの・place の版 288・読むだけ）**: 地面は新しい版（`125280537696106`）。地面のほかの街のメッシュ 10 組も今のリストと同じ（読みこんだモデルは、どの組も部品が 1 つ多かった。その中身は調べていない）。98 個のコードの、長さとチェックサムが PC の build と同じ。Rojo への通信があったので、コードが保存されていたことの証拠にはならない。ジムの部品・小物・光・公開ずみかどうかは NOT RUN。
- **NOT RUN**: 部品の Studio での見た目・大きさ・当たり・重さ・スマホ表示・スマホ実機・2 人以上・夕と夜。
- **次**: オーナーの OK のあとにアップロードし、試作の place だけで確かめる。

## TOWN-018 段階 A の計測と、PR #123 の P2 の直し — Claude 2026-12-01

> オーナーの「大で進めて」の続き。ブランチ `claude/project-thread-lk61mr`。今のゲームのコード・place・アップロードずみの素材は変えていない。新しいアップロードなし。試作の place（`build/real_block.rbxl`）は保存していない。

- **直したこと（Codex PR #123 の P2 の 2 件）**: (1) `assets/studio/build_real_block.luau` は、始めと、`LoadAsset` のあと（前のフォルダを入れかえる直前）の 2 回、place とゲームのコードを確かめる。(2) 試作のサーバーは、窓の列と行を先に決め、床を建物より長くする（はしで落ちない）。上限は 15 列 × 10 行で、へらしたら警告を出す。
- **ほかに直したこと**: 窓の部品の向きと基準点・建物の当たりの箱を見えなくした（窓のくぼみがかくれるため）・試作の `Lighting` を今のゲームの昼と同じ値にし、`GlobalShadows` を true にした（今のゲームの Studio の値を読むだけで確かめた）。
- **変更ファイル**: `assets/studio/build_real_block.luau`・`experiments/real_block/`（`README.md`・`real_block.project.json`・`server/`・`shared/`）・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`（6 章・12 章）
- **PASS・計測の数・NOT RUN**: 計画の 12 章の表。大事な点: 同じ窓は 50 個でも 1 つの draw call にまとまった。150 個では、窓の影を切ると影の三角形が約 73,000 へった。
- **Rojo**: 起動し直した Rojo のプラグインが、PlaceId 0 の試作の place を断った（自動でつながる場合）= PASS。手で Connect を押した場合は NOT RUN。
- **窓の画像が灰色だった件**: でこぼこの画像の読みこみが HTTP 502 で失敗していた。メッシュ・UV・画像には問題がなく、Studio を開き直すと出た。失敗が残っていたことが原因と思われるが、確かめていない。
- **NOT RUN**: 読みこみのスクリプト全体を、ゲームのコードがある place で流すこと（止まる判定だけを確かめた）・`RenderFidelity`・MicroProfiler・3 段ジャンプ・カメラを回すこと・西のはし・スマホ実機・2 人以上・夕と夜。
- **残り**: つなぎ目の細い線と、タイルの白っぽさ（計画の 12 章）。見た目の合格は、まだ決めていない。
- **次**: 段階 B（建物 1 棟・歩道・車道・車 1 台）。アップロードの前と、実機用の体験を作る前に、オーナーの OK をもらう。

## TOWN-017 広場の帯の外側のすき間の直し（Codex PR #122 P2）— Claude 2026-12-01

> 地面のメッシュ 1 つの上げ直しは、オーナーの「両方OK」（08:17 JST）を受けた。ブランチ `claude/project-thread-lk61mr`。見た目だけ（当たり・強さ・カメラ・Remote・保存は変えない）。

- **直したこと**: PR #122 で帯を幅ごと切ったので、植えこみの外側に 0.25 × 3.5 studs のすき間が左右にできた。外側の細い石の帯を残し、切る所を植えこみ（石のふちまで）だけにした。
- **前に見落とした理由**: 重なりだけを調べ、すき間を調べていなかった。今回は、広場の左右のふち（幅 0.9）を 0.05 きざみで調べた（一時のスクリプト・リポジトリには入れていない）。
- **変更ファイル**: `assets/blender/build_fukuoka_town.py`・`assets/meshes/town/town_ground.fbx`・`assets/manifest.json`・`assets/studio/build_fukuoka_town.luau`
- **アップロード**: Model 1 つ `rbxassetid://125280537696106`（審査 Approved・SHA-256 e6b10afe…・個人の名前なし）。前の版は `74053702641973`。
- **PASS**: 左右のふちのすき間の点は 700 → 0、`plaza_details` の面どうしの同じ高さの重なりは 0（35 面）。Blender のデータで 267 個のメッシュを比べ、変わったのは地面の 1 個だけ（合計 107,584 → 107,592 三角形）。Studio の Edit で、大きさと位置は前と同じ。右の植えこみは Galaxy A06 の表示の Play（オーナーのアカウントと本番の保存先）、左は Edit で地面だけを置いて近くから見て、外側の石の帯がつながっていた。新しいエラーなし（前からある ContentId 203785492 だけ）。
- **確認できなかったこと**: 右の植えこみの、近くからの Edit の画像（時間切れ）。
- **Rojo（段階 A の前の確認）**: オーナーの「両方OK」で、動いていた Rojo（PID 33680）だけを止め、同じコマンドで起動し直した（PID 37500）。新しいサーバーは、今のゲームの place だけを相手として出す。**空のローカルの place を開いても、ゲームのコードは入らず、プラグインの画面は「Connect」（つながっていない）だった＝ PASS（自動でつながる場合だけ）。** 手で Connect を押した場合と、試作のファイルでは NOT RUN。空の place の Studio は、保存せずに閉じた。今のゲームの Studio は「つなぎますか？」と出ていて、まだつながっていない（コードの数と Config の大きさはリポジトリと同じ）。オーナーが Connect を押す。
- **NOT RUN**: iPhone 16 の表示・PC 表示の Play・スマホ実機・2 人以上・夕と夜・動画でのちらつき・街全体の `check_town_collision.luau`（当たりは変えていない）。
- **place**: 保存・公開はしていない。開いている Studio の `Assets.FukuokaTown.Ground` だけ入れかえた。
- **戻し方**: `build_fukuoka_town.luau` の Ground を `74053702641973`（外側にすき間がある版）か `100503597725076`（重なりがある版）にもどして流し直す。

## TOWN-018 段階 A の準備と、Rojo が今のゲームのコードを試作の place に入れた件 — Claude 2026-12-01

> 窓の部品（メッシュ 1 つ・画像 4 枚）のアップロードは、オーナーの「両方OK」（08:02 JST）を受けた。ブランチ `claude/project-thread-lk61mr`。**段階 A の計測はまだ始めていない。**

- **起きたこと**: ローカルの `build/real_block.rbxl` を別の Studio で開いたら、Rojo のプラグインが今のゲームのサーバー（ポート 34872）に自動でつながり、`Shared`・`Server`・`Client` が試作の place に入った。計画の P0（今のゲームと分ける）が守れていなかった。**Play も部品の読みこみもする前に気づき、止めた。** つながったまま消すと、PC の元のファイルが消えるおそれがあるので消さず、自分で開いた試作の Studio だけを、保存せずに閉じた。`src/` の中身は変わっておらず（`TownSmashLayout.json` は前からの改行の差だけ）、今のゲームの Studio と Rojo は動いたまま。
- **直したこと**: (1) `default.project.json` に `servePlaceIds`（今のゲームの place だけ）。(2) 試作のサーバーと読みこみのスクリプトは、PlaceId が 0 でないか、ゲームのコードがあると止まる。(3) 開いたあとに確かめる手順と、ゲームのコードがあれば消さずに閉じる決まり（`experiments/real_block/README.md`）。計画の 6 章も直した。
- **やったこと**: 窓の部品（`assets/blender/real_block_window.py`・176 三角形・1024px の画像 4 枚）と、試作のプロジェクト（`experiments/real_block/`）・部品の読みこみ（`assets/studio/build_real_block.luau`）。
- **変更ファイル**: 上のほか、`assets/meshes/real_block/`・`assets/textures/real_block/`・`assets/manifest.json`・`docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md`
- **アップロード**: Model `105057018829958`、Image `117168108241469`（色）・`131771918458900`（でこぼこ）・`87797837034468`（つや）・`108507172369982`（金属）。5 つとも審査 Approved・個人の名前なし・オーナーに見せたファイルと SHA-256 が同じ。
- **PASS**: 窓の部品の Blender の確認（はば 9.286・高さ 12.143 studs・本体は閉じた形・UV は 0〜1・正面 197 px/m）。今のゲームの `rojo build` に `RealBlock` が入らない。試作の `rojo build`。JSON の読みこみ。Rojo 7.7.1 の一時のサーバー（別のポート）が、`servePlaceIds` を相手の place の一覧として出す。
- **FAIL → 直し中**: 別の place の分け方（上のとおり）。
- **NOT RUN**: Rojo のプラグインが PlaceId 0 を断ること（動いている Rojo の起動し直しが要る）・試作のコードの Studio での動き（止まるしくみもふくむ）・窓の部品の Studio での向き・基準点・寸法・見た目・歩く・ジャンプ・draw call・メモリ・スマホ表示・スマホ実機・2 人以上。
- **次**: Rojo を起動し直して、断られることを確かめてから、段階 A をやり直す。広場の P2（PR #122 の帯の外側のすき間）の直しは、別の PR（地面のメッシュの OK 待ち）。

## TOWN-017 広場の植えこみと帯の重なりの直し（Codex PR #120 P2）— Claude 2026-12-01

> 広場の地面のメッシュ 1 つの上げ直しは、オーナーの「両方OK」（08:02 JST）を受けた。ブランチ `claude/project-thread-lk61mr`。見た目だけ（当たり・強さ・カメラ・Remote・保存は変えない）。

- **直したこと**: 広場の左右の石と砂の帯を、木の植えこみ（石のふちまで）の所で切った。同じ高さ 0.06 で重なると、ちらつくおそれがあった（Codex の指摘）。
- **変更ファイル**: `assets/blender/build_fukuoka_town.py`（`plaza_details`）・`assets/meshes/town/town_ground.fbx`・`assets/manifest.json`・`assets/studio/build_fukuoka_town.luau`
- **アップロード**: Model 1 つ `rbxassetid://74053702641973`（審査 Approved・SHA-256 a4c35e13…・個人の名前なし）。前の版は `100503597725076`。
- **PASS**: 計算で調べて、`plaza_details` の面どうしの同じ高さの重なりは 14 → 0。Blender のデータで 267 個のメッシュを比べ、変わったのは地面の 1 個だけ（合計 107,598 → 107,584 三角形）。Studio の Edit で、新しい地面の大きさと位置は前と同じ。左の植えこみは Galaxy A06 の表示の Play（朝・オーナーのアカウントと本番の保存先）、右の植えこみは Edit で地面だけを置いて見て、重なりや模様の欠けなし。新しいエラーなし（前からある ContentId 203785492 だけ）。
- **確認できなかったこと**: 右の植えこみの Play の画像は、Studio の道具がカメラをもどしたため、左と同じ場所が写った（右は Edit だけで確認）。左の Edit の画像は時間切れ。動画ではちらつきを見ていない。
- **NOT RUN**: iPhone 16 の表示・PC 表示の Play・スマホ実機・2 人以上・夕と夜・街全体の `check_town_collision.luau`（当たりは変えていない）。
- **place**: 保存・公開はしていない。開いている Studio の `Assets.FukuokaTown.Ground` だけ入れかえた。
- **戻し方**: `build_fukuoka_town.luau` の Ground を `100503597725076` にもどして流し直す。

## TOWN-018 実物大の天神 1 区画（計画だけ・コードの変更なし）— Claude 2026-12-01

> オーナー 2026-12-01 07:13 JST「大で進めて」。前の日の「クオリティが低いです。…」「Googleマップやストリートビュー…そのレベルまで」をうけた方針の作り直し。ブランチ `claude/project-thread-lk61mr`。

- **やったこと**: 計画 `docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md` と、`feature_list.json` の `TOWN-018`（`passes: false`）。市場調査（`concept-researcher`）・Grok（伏せた要約だけ・仮説）・Codex（読み取りだけの実現性の確認・1 回目）の答えを入れた。
- **方針**: 今のゲームとは別のローカルの place で、A 測る台（窓の部品 1 種）→ B 建物 1 棟と車 → C 通りの片側 → D 広げるか決める。B から先は、実機で測ってから進む。今の place・街・ジムには試作を入れない。
- **直した点**: Codex の P0（既定で OFF にするだけでは、まちがえた公開を防げない・`Arena.inTown` は高さを見ない）→ 別の place・`IsStudio()` と試験スイッチ・専用の XYZ の境界。見本の三角形は 44,416 ではなく **52,616**（車 2 台ぶんが抜けていた）。
- **不採用**: 2026-11-30 の天神の見た目の変更（窓の絵・クリーム色の壁など）はコミットせず、PC の `.claude-shots/miniature/rejected_tenjin_20261130/` に控えだけ残した。書き出したメッシュ 2 つは上げていない。
- **別に残る物**: PR #120 の Codex P2（植えこみと帯の重なり）の直しは手元にある（重なり 14 → 0）。地面のメッシュの上げ直しが要るので、オーナーの OK のあとに別の PR で出す。この PR には入れない。
- **PASS**: `feature_list.json` の読みこみ。P2 の直しは、main と比べて 267 個のメッシュのうち地面の 1 個だけが変わることを、Blender のデータで確かめた。
- **NOT RUN**: 試作の Blender の部品・Studio での組み立て・draw call とメモリ・1 人 Play・スマホ表示・スマホ実機・2 人以上（まだ作っていない）。
- **気をつけること**: 調査・Grok・Codex を同時に動かし、「AI は同時に 2 つまで」をこえた（次からは 1〜2 つずつ）。調査係が、断られた（403）福岡市のデータのページを別の道でも開こうとした（データは取れていない。次からは最初で止まる）。PLATEAU の出典の文に、加工した人の名前が無い（公開の前に直す）。

## TOWN-017 街を本物の模型のように磨く・段階 1（扉の前の広場）と、Codex P2 の直し — Claude 2026-11-30

> 段階 0（PR #119）は main にマージ済み（2535d6a）。広場の地面のメッシュ 1 つのアップロードは、オーナーの「OK」（22:32 JST）を受けた。ブランチ `claude/project-thread-lk61mr`。見た目だけ（当たり・強さ・カメラ・凍結値・Remote・保存は変えない）。

- **やったこと**: (1) 広場の大きな白います目を、縮尺に合う細かいしき石に（ます目の色のちがいはうすく残す）。(2) 木 3 本の根もとに、植毛の草と石のふちの植えこみ。(3) 広場のふち（道の側と左右）に石と細かい砂の帯。(4) 市場・屋台・港のタワーの足もとを少し暗く（墨入れ）。まん中の輪と赤い丸・道しるべの帯・絵地図は同じ。(5) Codex の P2（PR #119）: 当たりのある物の材質を変えても、すべり・はね方が変わらないように、元の物理特性を設定し直す（`TownMaterials.setMaterial`）。
- **変更ファイル**: `assets/blender/build_fukuoka_town.py`（`plaza_details`）・`assets/meshes/town/town_ground.fbx`・`assets/manifest.json`・`assets/studio/build_fukuoka_town.luau`・`src/server/TownMaterials.luau`
- **アップロード**: Model 1 つ `rbxassetid://100503597725076`（審査 Approved・SHA-256 933b4482…・FBX に個人の名前なし）。前の版は `96859240864613`。広場の床は Ground のメッシュの中なので、こわせる建物の 9 つの組は入れかえていない。
- **重さ（Blender で数えた値）**: 地面の三角形 6,117 → 6,790、まとめたメッシュの合計 106,925 → 107,598／110,000。地面のメッシュの数（1）と画像の数は同じ。
- **PASS（Studio の Edit・一時の街・春の昼）**: 新しい地面のメッシュの大きさと位置は、前と同じ。広場の 2,400 点（1 stud おき）で、見た目の床は当たりの床より 0.040〜0.110 上（0.110 はもとからある赤い丸の高さ）。メッシュは当たりなし。段階 0 で未確認だった、直した版の昼の太宰府の池も白く光らない。
- **PASS（P2）**: 自販機・バス停・木の幹など 7 種類で、材質を SmoothPlastic → Plaster に変えても、摩擦 0.20・はねかえり 0.50・密度が同じ（Edit）。1 人 Play でも摩擦 0.20・はねかえり 0.50。
- **PASS（1 人 Play・秋の夜・オーナーのアカウントと本番の保存先）**: 広場に立てる。Galaxy A06（705×338）と iPhone 16（733×391）の横向きの表示で、画面のボタンをクリックしてモンコンを着け、キャラ・ボタン・床が見分けられる。新しいエラーなし（A06 で確認。前からある ContentId 203785492 だけ）。`rojo build`・かっこの点検も PASS。
- **10 のしるし（広場・Claude の点・仮説）**: 前 2 点 → 後 14 点／20 点（「前」は段階 0 の前）。1 つや消し 1→2・2 角 0→1・3 墨入れ 0→2・4 よごし 0→1・5 素材の種類 0→2・6 縮尺 0→2・7 色 0→1・8 地面 0→2・9 光 1→1・10 ぼかし 0→0（広場では使わない）。
- **撮影の注意**: 入れかえてすぐの上からの 1 枚は、地面のメッシュの読みこみ前だったので使わず、撮り直した。
- **NOT RUN**: 2 人以上（戦う 2 人の見え方）・スマホ実機と重さ・広場の朝と夕・夏と冬・PC 表示の Play・iPhone 16 の Play のエラーの記録・広場を歩く入力・街全体の `check_town_collision.luau`（数百個のメッシュの当たりの形を作り直すので、広場の床だけを測った）・Studio での三角形の数。新しい Grok の講評はたのんでいない（段階 0 の講評の「白い床」を、この段階で直した）。
- **place**: 保存・公開はしていない。開いている Studio の `Assets.FukuokaTown.Ground` だけ入れかえた。一時の街は消し、光の値は元にもどし、エミュレーターは切った。
- **人間が Studio Play で見る 5 項目**: (1) 扉を出たときに床が細かい石だたみに見える (2) 床がちらちらしない・道しるべの帯と絵地図が見える (3) 広場を歩いて、引っかからない (4) 自販機や木にぶつかったときの動きが前と同じ (5) スマホ実機で重くなく、戦う相手とワザが見やすい
- **画像**: PC の `.claude-shots/miniature/plaza/`（コミットしない）。

## TOWN-017 街を本物の模型のように磨く・段階 0（見本の台と素材の棚）— Claude 2026-11-30

> オーナー 2026-11-30 22:04 JST「始めてください」（`docs/harness/MINIATURE_PROMPT.md`）。質感の画像 1 枚のアップロードは、オーナーの「OK」（22:12 JST）を受けた。ブランチ `claude/project-thread-lk61mr`。見た目だけ（当たり・強さ・カメラ・凍結値・Remote・保存は変えない）。

- **やったこと**: (1) 質感の画像 v3（`gen_town_atlas.py`）: すきまの墨入れ・角の明るい線・細かいれんがと瓦・植毛の草・スポンジの木・あたたかい灰色の道・1 階の足もとだけのよごし。並びと UV は v2 と同じなので、メッシュは上げ直していない。(2) 見本の台（`sample_miniature.py`）: 街と同じ部品を小さな板にのせて見くらべる。(3) 素材の棚（`TownMaterials.luau`・内蔵の材質だけ）: 塗装 = Plaster・木 = Fabric・いちばん下の水 = Glass。(4) 街の色と影（`TownLook.luau`）: カメラが街にあるときだけ。ジムは前のまま。遠くのぼかしは写真の台だけで、画面の短い辺が 500px より小さいと切る。(5) 海・川・池を深い色に、地面を少しあたたかい灰色に。
- **変更ファイル**: `assets/blender/gen_town_atlas.py`・`assets/blender/sample_miniature.py`（新）・`assets/textures/town/town_atlas.png`・`assets/manifest.json`・`assets/studio/build_fukuoka_town.luau`・`assets/studio/build_town_props.luau`・`src/client/TownLook.luau`（新）・`src/client/Main.client.luau`・`src/client/PhotoSpot.luau`・`src/server/TownMaterials.luau`（新）・`src/server/FukuokaTown.luau`・`src/shared/Config.luau`・`feature_list.json`
- **アップロード**: Image 1 枚 `rbxassetid://95426242852773`（審査 Approved・SHA-256 5ded16f3…）。前の版 v2 は `88562027510943`（戻すときは `build_fukuoka_town.luau` と `build_town_props.luau` の番号をいっしょに戻す）。
- **PASS（Studio の 1 人 Play・秋の夜）**: ジムの中は彩度 0・影 0.35・写りこみ 1.00、街に入ると −0.10・0.80・0.35、ジムにもどると元の値。街のメッシュ 489 個が v3 で、v2 は 0 個。季節の葉 81 個が Fabric。写真の台では PC だけぼかしが入り（焦点 24.5）、離れると切れる。Galaxy A06 の表示では入らない。iPhone 16 の表示で、街のモンコンを着けた画面のキャラとボタンが見える。新しいエラーなし（前からある ContentId 203785492 だけ）。`rojo build`・かっこ・漢字の点検も PASS。
- **FAIL → 直した**: 木を Grass にすると、絵の緑が秋の赤と掛け合わさって暗くにごった → Fabric（直した版を A06 と iPhone 16 の表示で確認）。水の色の板まで Glass にすると、太宰府の池が光で白く見えた → いちばん下の水だけ Glass（Edit の一時の街で、色の板だけ前の材質にもどして確認。直した版のコードでの昼の池は未確認）。
- **10 のしるし（Claude の点・仮説・街ぜんたい）**: 前 3 点 → 後 10 点／20 点。1 つや消し 1→2・2 角 0→1・3 墨入れ 0→1・4 よごし 0→1・5 素材の種類 0→1・6 縮尺 0→1・7 色 0→1・8 地面 1→1・9 光 1→1・10 ぼかし 0→0（切りかえは動くが、見え方は未確認）。地区ごとの点は、地区の PR でつける。
- **Grok の講評（伏せた要約だけ・仮説）**: 広場の白い床・大きすぎるれんが・青いガラスと紺の道がおもちゃっぽい。屋台と塔の赤・市場の青い屋根は明るく残す。窓はそろえる。クリーム色の壁を混ぜる。→ 道・れんが・明るく残す色はこの段階で反映。床と壁の色は地区の PR で。
- **注意**: 「後」の 14 枚（春の昼・Edit の一時の街）は、上の 2 つの直しの前に撮った。地区の PR で撮り直す。
- **NOT RUN**: 2 人以上（戦う 2 人の見え方）・スマホ実機と重さ・直した版の春／夏／冬・朝・夕・昼・ぼかしが目で分かるか・`check_town_collision.luau`（形と当たりは変えていない）・三角形と部品の数の測り直し（メッシュは変えていない）。Codex のレビューはマージの直前に 1 回。
- **place**: 保存・公開はしていない。開いている Studio の `Assets.FukuokaTown`（209 個）と `Assets.TownProps`（18 個）の `TextureID` だけ v3 に変えた。Studio を開き直したら、組み立てのスクリプト 2 つを流し直す。一時の街・材質は消し、光の値は元にもどした。
- **人間が Studio Play で見る 5 項目**: (1) 扉を出ると街が模型のように見える (2) ジムにもどると色と影が前と同じ (3) 昼の海と太宰府の池が白く光らない (4) 写真の台で遠くが少しぼけ、離れるともどる (5) スマホ実機で重くなく、戦う相手とワザが見やすい
- **画像**: PC の `.claude-shots/miniature/`（コミットしない）。

## TOWN-016 高架の線路と駅に乗れる・JR ふうの電車と新幹線ふうの電車 — Claude 2026-11-30

> オーナー 2026-11-30 14:13 JST「線路の上に乗れないので修正してください。JRの電車や新幹線も動くようにしてください。」。ブランチ `claude/town-rail-ride`。

- **やったこと**: 陸の上の高架（橋げた・手すり・砂利・ホーム・車止め）を当たりありに（屋根は当たりなし）。4 つの駅のホームの外がわに、のぼり坂（WedgePart・はば 2・長さ 13）。線路に人がいると、その電車が手前で止まる（TownSmashService が `TrainDelay_<線路の番号>` を配る）。博多駅のうしろの高架に JR ふう 3 両と新幹線ふう 3 両（2 本の線路・砂利の帯とレールを足す）。`TRAFFIC.HAKATA_TRAINS` は、止まっている新幹線を消した博多のメッシュ（TOWN-015 の作り直し）が入るまで false。
- **変更ファイル**: `scripts/gen-town-traffic.py`（坂の場所さがし・博多の 2 つの線・大牟田線ふうの線の南を x -49 へ）・`src/shared/TownTrafficLayout.json`・`src/server/TownTraffic.luau`・`src/server/TownSmashService.luau`・`src/client/TownTraffic.luau`（新幹線ふう・電車の待ち時間）・`src/server/FukuokaAreas.luau`（HAKATA_TRAINS のとき止まっている新幹線の箱を置かない）・`src/shared/Config.luau`・`assets/blender/gen_props.py` と `src/shared/TownPropsLayout.json`（大濠の柳 2 本を坂のためにずらす）・`feature_list.json`。
- **PASS（8cbc9f8・Studio の 1 人 Play）**: 4 つの坂を歩く入力でのぼれる。駅の外の橋げたの上に立てる。大牟田線ふうの線路に立つと電車が約 3.3 手前で止まり、どくと動く（TrainDelay_5 が 0.7 → 9.3）。HAKATA_TRAINS を Studio の中だけ true にして、JR ふうと新幹線ふうが両はしと博多駅で止まって折り返す。坂・ホーム・柱などの重なり 0（Studio の部品・Blender のメッシュ）。新しいエラーなし。スマホ表示（A06 横）で平均 60 コマ/秒（PC の性能）。
- **FAIL → 直した**: 屋根の当たりで、坂の上からホームへ入れなかった（すき間 3.2・キャラ 6.4）→ 屋根を当たりなしに（Studio で外すと 4 駅とも歩けたことを確認ずみ）。新幹線ふうの青い帯が鼻から出ていた → 胴の長さに。運転席の窓が鼻の坂から浮いていた → 坂と同じ向き・坂の上に。直した版の見直しはこれから。
- **PASS（f0f6831 の見直し）**: 4 駅とも、坂の下から歩く入力だけで坂 → ホーム → 線路まで入れた（ジャンプなし）。紺の線（TrainDelay_3）でも、線路に立つと電車が約 3.1 手前で止まり、どくと動いた（もどる向き）。新幹線ふうの帯は胴の中だけ・運転席の窓は鼻の坂の上（前後とも）。新しいエラーなし。見た目の注意: 屋根が当たりなしなので、線路の上に立つと頭が屋根から出て見える（動きは問題なし）。
- **屋根を高くした（6967034）**: ホームの上から屋根の下まで 3.2 → 7.2（小学 5 年生なら気になる見た目なので）。PASS: 4 駅のホーム 2 つと線路 2 本の 16 か所で、頭のてっぺんから屋根の下まで 0.76〜1.02 空く。屋根・柱・板・ホーム・坂の重なり 0（Studio・Blender）。天神の大牟田線ふうの駅で坂 → ホーム → 線路を歩く入力で通れる。新しいエラーなし。NOT RUN: ジャンプ中・背の高いアバター（屋根を通りぬける）。
- **NOT RUN**: スマホ実機・2 人以上・夜・ほかの線路で止まる動き・iPhone 16。place の保存と公開はしていない。`passes` は変えない。
- **人間が Studio Play で見る 5 項目**: (1) 駅の坂をのぼってホームと線路に入れる (2) 線路に立つと電車が手前で止まる (3) 博多駅のうしろで JR ふうの電車と新幹線ふうの電車が走る（博多のメッシュの入れかえと HAKATA_TRAINS = true のあと） (4) 坂や高架が木・建物にめりこまない (5) スマホ実機で重くない
- **画像**: PC の `.claude-shots/town-rail-ride/` の 01〜07（コミットしない）。

## P2-MONGKOL-002 モンコンを戦うあいだ着けたまま・着けるたびに色が変わる — Claude 2026-11-30

> オーナー 2026-11-30 14:10 JST「モンコンを着けて数秒するとモンコンが外れます。戦闘中はモンコンが付けっぱなしになるようにして。また、モンコンのカラーは使う度に色が変わって様々な色のモンコンを着けられるようにして」。ブランチ `claude/mongkol-stay-on`・PR #115。

- **外れていた原因**: MongkolService（PR #98）の街 `STREET_SECONDS` 1.5 秒・技を出すと外す（onAttack）・ゴングで外す。
- **やったこと**: 頭の輪は FightReady／StreetReady のあいだずっと着けたまま（技・試合の始まりでは外れない）。外す（やめる・リングアウト・試合の終わり・街で 3 回）とすぐふわっと上がって消える（台の近くでも下がらない）。うでの輪は前と同じく試合のあいだ残る。頭の輪の色は着けるたびに `HEAD.PALETTE` 10 色から前とちがう色（白と交互）。本物の順番は LoreBook `mt_mongkol`「本物の試合では…」で伝える。SPEC FR-2C.27。
- **PASS（クラウド）**: rojo build 7.7.1・luau-compile・check-luau-brackets・check-kids-kanji・check-mcp-sync・CI 緑。Codex（92e348e）指摘なし。
- **PASS（Studio 1 人 Play・オーナーの「なんどでも遊んでよいです」・今のアカウントと本番の保存先）**: 92e348e でジム（約 55 秒・技 13 回・コーチ場外）と街（約 15 秒・技 6 回）で外れない・色 3→9→10→8→3 など同じ色が続かない。**FAIL 2 件 → 1bf38b3 で直した**: 練習中にやめても輪が約 5 秒残った（isInMatch を見ていた）・マットの上でやめると輪が 0.5 下がった（liftOff）。直したあと: やめて 0.2 秒以内に外れる・1.5 秒で着け直すと色が変わる・マットの上で +0.98 上がる・技・コーチ場外でも残る・新しいエラーなし。
- **PASS（エミュレーター・横）**: iPhone 16・Galaxy A06 で頭の輪と HUD が重ならない・やめて着け直すと色が変わる。気づき: マットの上では輪が小さく色が見分けにくい。練習中に台の近く（リングの外）にいると技のボタンがキャラに重なる（前からかは未確認）。
- **NOT RUN**: スマホ実機・2 人以上（ほかの人から同じ色に見えるか）・自分のリングアウト・たおれて生き返る・時間切れ・直した版の街・街で 3 回ふっとばされる。place の保存はしていない。`passes` は変えない。
- **人間が Studio Play で見る 5 項目**: (1) ジムで技を出しても試合が始まっても頭の輪が外れない (2) 街でも外れない (3) やめるとすぐふわっと上がって消える (4) 着け直すたびに色が変わる (5) 2 人でほかの人の色も見える

## P2-JUMP-001 3 段ジャンプ — Claude 2026-11-30

> オーナー 2026-11-30 11:42 JST「ジャンプは3段ジャンプまでできるようにして」。ブランチ `claude/triple-jump`。前は Roblox のふつうのジャンプ 1 回だけ（2 段ジャンプのしくみは無かった）。

- **やったこと**: 地面のジャンプのあと、空中でもう 2 回とべる（`src/client/AirJump.luau`・新）。`UserInputService.JumpRequest` を使うので、スペース・スマホのジャンプボタン・コントローラーのどれでも動く。空中のジャンプは地面と同じ高さ（落ちる速さを消して JumpPower の速さで上へ）。押しっぱなしでも 0.25 秒あける。地面・水・はしご・すわるで回数がもどる。ふっとばされている最中（PlatformStand）はとばず、終わると回数がもどる。リングでも街でも同じ（小学 5 年生なら「どこでも 3 段とびたい」）。
- **ジムの天井**: 天井は見た目だけ（当たりなし）で、壁の上は 16 studs。3 段だと頭が 20 studs をこえて、壁の上から外へ出られる。天井と同じ形の見えない当たり（`CeilingCollider_*`・CanQuery=false でカメラと raycast に入らない）を `GymShell` に足した。街の外の見えない壁は高さ 120 で、宝満山の頂上（約 45）＋3 段（約 19）より高いので、そのまま。
- **変えていない物**: ダメージ・ゲージ・ふっとびの数値（S8）・リングアウトの判定（サーバー）・新しい Remote なし・ボタンの配置。
- **変更ファイル**: `src/client/AirJump.luau`（新）・`src/client/Main.client.luau`・`src/shared/Config.luau`（AIR_JUMP）・`src/server/GymShell.luau`・`docs/SPEC.md`（FR-2C.26）・`feature_list.json`。
- **PASS（クラウド）**: `check-luau-brackets.py`・`check-kids-kanji.py`・`rojo build`（7.7.1）・`luau-compile`（変えた 4 ファイルの文法）。
- **PASS（Studio の 1 人 Play・de2e4b0・いまのアカウントと本番の保存先・2026-11-30 13:13 JST にオーナー本人が文字で承認・モンコン／試合／練習／技／ロッカー／ジョブは使っていない）**: 街 (4, 0, 754) で HumanoidRootPart の最高の高さは 1 段 10.96・2 段 17.98・3 段 25.05（立って 3.66 から +7.31・+14.33・+21.40）。3 段のあと空中で 2 回押しても 4 回目は出ない。スペースの押しっぱなし約 1.2 秒でも一気に 3 段にならない。`CeilingCollider_*` 5 個（CanCollide=true）。ジムの出現場所・リング・斜めのガラス側・女子更衣室の 4 か所で外へ出ない（全部の壁ぎわは試していない）。着地後にまた 3 段。新しいエラーなし（`203785492` は前からの既知）。
- **PASS（エミュレーター・横）**: iPhone 16（733×391）ジャンプボタン 70×70・ほかのボタンと重ならない・ボタンで 3 段（+18.62）・4 回目なし。Galaxy A06（705×338）同じく（+20.73）。攻撃ボタンとの重なりは、モンコンを使わないため NOT RUN（この PR は HUD を変えていない）。
- **FAIL → 直した**: 3 段でジムの天井まで行くと、頭が天井に約 1.1 studs めりこんだ（頭の上 17.14／天井の下の面 16.07。このアバターは Head.CanCollide=false で、胴体が当たりで止まる）。見えない当たりを 1.6 studs 下げた（HEAD_ROOM）。また、CanCollide=true の部品は CanQuery=false が効かず raycast に当たったので、CanQuery の行とコメントを直した（クライアントの raycast は体より下へ打つ物だけなので関係しない）。直したあとの Play は下。
- **PASS（直したあとの Studio の 1 人 Play・60e5123・オーナーが文字で承認「遊んでよい」・同じ範囲）**: `CeilingCollider_*` の下の面はジム 14.471・更衣室 10.186（見た目の天井より 1.600 下）。3 段とびの頭の最高は、出現場所 15.72・リング 15.64・ガラス側 15.62／15.61（押しつけても外へ出ない）・女子更衣室 11.31。どこも見た目の天井（16.07／11.79）より 0.35〜0.47 下。立つ・歩く（リング・ガラス側・更衣室の扉）で当たりに引っかからない。新しいエラーなし。髪の部品の箱の角は 16.28／11.88 で天井より 0.21／0.09 上（目では見ていない。背の高い髪や帽子ははみ出すかもしれない）。
- **NOT RUN**: 男子更衣室と倉庫の中・全部の壁ぎわ・ほかのアバター・ふっとばされている最中のジャンプ・コントローラー・スマホ実機・2 人以上。`passes` は変えない。
- **人間が Studio Play で見る 5 項目**: (1) 街で 3 回続けてとべて、4 回目は出ない (2) 着地するとまた 3 段とべる (3) スマホのジャンプボタンでも 3 段 (4) ジムで 3 段とんでも天井で止まり、外へ出ない (5) 試合でふっとばされている最中はとべず、リングアウトの数え方は前と同じ

## TOWN-013 博多の町を駆け巡る舁き山 — Claude 2026-11-30

> オーナー 2026-11-30 09:50 JST「博多の町は舁山が駆け巡っているのも再現してください。舁き手や台上がり、後押しなど忠実に再現してください。」。ブランチ `claude/town-yamakasa-run`。設計 `docs/proposals/YAMAKASA_RUN_2026-11-30.md`。

- **やったこと**: 博多のお祭りの神社のまわりを 1 周するコース（清道旗を回る → 鳥居の前 → 中洲の屋台の横 → アーケードの中 → 北の通り → 五重の塔の東）を、舁き山 2 つが半周ずらして走る。1 つの山に舁き棒 6 本（一番棒は少し高い・棒鼻に金の口金）・台上がり 3+3 人（赤い鉄砲をふる・「オイサ！」）・鼻取り 4 人・舁き手 20 人・後押し 2 列 6 人・先走りの子ども 2 人（ふり返って招き板をふる）。勢い水の水係 3 か所（山が来ると上へ水しぶき）と清道旗。水法被と締め込み（白か紺）で品よく。クライアントだけ・当たりなし・前に人がいると止まる。
- **変更ファイル**: `scripts/gen-town-yamakasa.py`（新・コースと時刻表を作って確かめる）・`src/shared/TownYamakasaLayout.json`（新）・`src/client/TownYamakasa.luau`（新）・`src/client/Main.client.luau`・`src/shared/Config.luau`（YAMAKASA_RUN・TEXT.kakiyamaShout）・`.github/workflows/ci.yml`・`feature_list.json`・`docs/proposals/YAMAKASA_RUN_2026-11-30.md`。
- **PASS（クラウド）**: `gen-town-yamakasa.py --check`（この時の一覧には、下の 2 つが入っていなかった）・`gen-town-traffic.py --check`・`check-luau-brackets.py`・`check-kids-kanji.py`・`rojo build`（7.7.1）。
- **NOT RUN**: Studio の Play（見た目・地面の高さ・Blender のメッシュとのかさなり）・スマホ表示・スマホ実機・2 人以上・夜。Luau の型の検査（luau-analyze）はクラウドで動かせなかった。place の保存と公開はしていない。`passes` は変えない。
- **Studio の Edit の確認と手直し（2026-11-30・保存が起きない一時の街）**: 部品 406・「オイサ！」2。**見つけて直した物 2 つ**: (A) 外がわの舁き手に、お祭りの神社の飾り山のかつぎ棒（x -71.8・z 52.9 と 55.1・高さ 0.9）がささっていた (B) 清道旗を回る角で、山の飾りと台上がりが神社の木（-95, 48）の葉に入っていた。どちらも Blender のメッシュだけの物で、台本の一覧に無かった。一覧に足すと前のコースは FAIL（7 件）になり、コースの点を直して OK（1 周 167.0 studs・49.0 秒）。
- **PASS（直したあと）**: 博多の FBX の三角形と、行列（動きのない形の箱）・先走り・水係 3 人・清道旗の重なり 0（コースの 0.25 studs ごと・667 か所。直す前は 8 種類の部品が重なった）。アーケードの屋根の下の面は 5.53〜5.75 で、山のいちばん上 4.46 より高い。Studio の部品との重なりは、アーチをうめたにせの当たり（ガラスの屋根）だけ。`gen-town-yamakasa.py --check`・`gen-town-traffic.py --check`・`check-luau-brackets.py`・`check-kids-kanji.py`・`rojo build`。
- **地面の高さ（直していない）**: コースの地面は Y 0.00〜0.08 がほとんどで、s 72〜84 と 100〜101 の道の所は 0.14。足もとの基準は 0.06 なので、最大 0.06 浮き、0.08 沈む。
- **PASS（Studio の 1 人 Play・43a84b3・いまのアカウントと本番の保存先・2026-11-30 にオーナー本人が承認・試合と練習と装備とジョブは変えていない）**: `TownYamakasaLocal` ができた（部品 406）。55 秒の記録で、山は 2 つとも平均 約 3.3 studs/秒・1 コマの動きは最大 0.19。記録した山は、アーケード・北の通り・五重の塔の東・清道旗のまわりを通った。鉄砲・招き板・水係 3 人の手おけが動いた。神社の前の水係のしぶきは、その Play だけ `TimeScale` を 0.15 にして、山のほうへ上がるのを画面で見た（ふつうの速さの画像には写っていない）。人が 7.7 studs 手前にいると 2 つとも止まり（速さ 0.001）、どくとまた動いた。新しいエラーなし（`203785492` は前からの既知）。PC は平均 60.0 fps・いちばん長いコマ 20.9 ms。
- **PASS（エミュレーター・博多の参道に立って 50 秒ずつ・PC の性能）**: Galaxy A06 横（705×338）は平均 60.0 fps・最長 20.9 ms、iPhone 16 横（733×391）は平均 60.0 fps・最長 23.5 ms。どちらも 33 ms をこえたコマは 0。移動・ジャンプ・「通報」・「メニュー」が見えた（押してはいない）。A06 では山の更新が 1 秒に 16.9 回（設定は、タッチなら 20・それ以外は 30。理由は調べていない）。
- **TOWN-014 の 5 項目（同じ Play・PC）**: (1) PASS: 大階段 → デッキ → 橋 → テラス → 階段の 16 か所を、引っかからずに歩けた。(2) NOT RUN（戦わないため）。(3) 一部だけ PASS: 屋根の上に置いて、歩いて下りた。ドームは 4 方向のうち 3 方向、商業施設は 3 方向とも地面まで。ドームから商業施設の側へ下りるとテラスで壁に当たった（テラスからの階段は (1) で歩けた）。ふっとばされる動きは NOT RUN。(4) 昼の画像 1 枚だけ見た。夜は NOT RUN。(5) スマホ実機は NOT RUN。
- **見た目で気づいたこと → 直した（de49be0）**: 台上がりの手ぬぐいが四角い板で、四角い皿をかぶったように見えた → 頭のまん中の高さの横向きの円柱にして、頭のまわりの輪に。Galaxy A06 で山の更新が 1 秒 16.9 回（設定 20）→ 時間のあまりを持ちこして 19.99 回。A06 横で短く Play: 手ぬぐいは白い輪に見えた（表の 3 人を近くから）・平均 60.0 コマ・最長 20.4 ms・新しいエラーなし。iPhone 16 と PC 表示の再確認は NOT RUN。
- **NOT RUN**: スマホ実機・2 人以上・夜・エミュレーターでボタンを押すこと。`passes` は変えない。place の保存と公開はしていない。
- **人間が Studio Play で見る 5 項目**: (1) 博多のお祭りの神社のまわりを舁き山が 2 つ走り、清道旗を回る (2) 台上がりが鉄砲をふり、「オイサ！」が出る (3) 先走りの子どもがふり返って招き板をふる・勢い水が上へ飛ぶ (4) 山の前に立つと止まって待つ・建物やアーケードの柱にめりこまない (5) スマホ実機で重くない

## TOWN-014 百道のドームの作り直しと、となりの商業施設（place r256）— Claude 2026-11-30

> オーナー 2026-11-30 09:48 JST「福岡ドームのクオリティが低いです。もっと実物と同じものにして。隣接するマークイズも追加して」。前は、白い半球を低い円柱にのせただけの形で、商業施設は無かった。ブランチ `claude/town-dome-markis`。

- **実物（確かめた物）**: ドームは屋根が 3 枚のパネルで、2 枚が回って開く・最高 83.96 m・まわりに駐車場をかねた広いデッキ・大階段（Wikipedia「福岡ドーム」）。PLATEAU（福岡市 2024 年度）の高さは、ドーム 84.8 m・商業施設 31.2 m。どちらも LOD1（箱の形）なので、屋根と壁の形は Wikimedia Commons の写真を画面で見て作った（写真は保存せず、素材にも使っていない）。商業施設とドームをつなぐデッキは、検索の結果の要約と写真で確かめた。
- **Grok の講評**（伏せた要約・仮説）: 窓の列は 1 本の太い帯に・屋根の 3 枚の間は暗く／商業施設の弓は建物より高く・波の帯は太く／幅 3 のデッキはせまい・橋は平らに／入れない建物に戸や取っ手を作らない・中を見せない・屋根が開きそうなすき間を作らない／板を 1 本ずつ別の部品にしない・見えない壁を置かない。
- **やったこと**:
  - ドーム（`build_fukuoka_town.py` の `lm_dome`）: うす茶の壁と窓の列・3 階の正面・うすい色の縁・3 枚が重なる茶色い金属の屋根・歩けるデッキ（高さ 2.4・幅 5）・海とタワーのほうを向く大階段（幅 8）。直径 30 → 28（デッキは 38）・高さ 19.9 → 14.6。平たさを実物に近づけた（正確な縮尺ではない）。屋根は開かない。
  - 商業施設（`lm_mall`）: 丸い角・たての板が弓のように上がる正面・波の帯 2 本・白い帯・くもりガラス・2 階のテラス（奥行き 約 4）・ドームのデッキへの平らな橋・地面へ下りる階段。キャラクターに合わせて、ドームとくらべた高さは実物より高くした（弓の上 約 10.5）。
  - 名前・ロゴ・店の看板なし。中には入れない（戸なし）。
  - 質感の画像 LandmarksV4: 512×512 → 1024×512（3 枚）。左の半分は V3 と 1 画素も変わらないことを、3 枚とも確かめた。
  - 夜: ドームの正面の窓・商業施設のガラス・弓の上のふちが光る。
  - 当たり（`FukuokaAreas` の `bayDome`・`bayMall`・30 部品）。
- **確かめて直した所**: 商業施設の角の内がわに、屋根から落ちると出られない穴があった → 箱でうめた／夜のガラスが 1 枚の光る壁に見えた → 1 枚ずつ分けた／商業施設の西のはしで弓が途中で切れ、すき間もあった → 弓を下まで下ろし、ふたをした／階段の見た目が当たりより高めだった → 下げた（差は計算で最大 0.15）。
- **個人の名前**: FBX には、開いている .blend の場所と、書き出し先のフォルダ（画像の場所として）が入る。最初に書き出した `town_landmarks.fbx` に PC のユーザー名が入っていたので、アップロードしなかった。`C:\\tmp` で書き出し直し、アップロードした FBX 5 個と画像 3 枚に入っていないことを確かめた。作業の前にコミットされていた `town_landmarks.fbx` にはユーザー名が入っていた（この作業で入れかえ）。前にアップロードした FBX は調べていない。やり方は `build_fukuoka_town.py` の先頭に書いた。
- **重さ**: まとめたメッシュ 21・三角形 105,668 → **107,075**（上限 110,000）。画像 1024px 約 1.75 → 2.5 枚ぶん（上限 4・これまでの記録から計算）。くり返し部品は変えていない。
- **アップロード**（Approved）: 目立つ物 v8 `126504833848888`・夜 v4 `89038829077185`・大濠と百道 `100219674274552`・画像 `80126162381558`（色）・`139656413772622`（でこぼこ）・`92740794798803`（つや）。使わない物: 目立つ物 v7 `77936704639347`・夜 v3 `94895453964574`。
- **場所**: ゲームではドームがタワーの反対がわにある（実物ではドームはタワーの東）。博物館やオフィス街とぶつかるので、ドームはほぼ前の場所に作った（中心 (166, 40) → (169, 34)）。商業施設はドームの南（実物では南南東）。
- **place**: r256 として保存（公開はしていない・名前には触っていない）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`・`gen-town-traffic.py --check`。画面なしの Blender の絵。Studio（Edit・一時的に組み立てて撮影し削除・秋）: 昼の前後、夜（後だけ）。同じ画像を使う山笠・博多駅・太宰府の楼門は、見たところ変わっていない。スマホ表示は、エミュレーターの横向きの昼で、Galaxy A06（画面 705×338）と iPhone 16（733×391）。どちらの建物も見分けられる。
- **当たり（Studio の Edit・レイ）**: 大階段 → デッキ → 橋 → テラス → 階段の道すじで、となりの点との高さの差は最大 0.20。0.5 studs おきの 10,464 点で、まわりを高さ 5 より高い壁に囲まれた穴は 0（半径 6 までの 8 方向を見る方法）。`USE_MESHES = false` では 30 部品とも見える。直す前の版で、見た目と当たりの差が 1 を超えたレイは、3,292 本のうち、床から 1 で入りこめる 51・見えない壁 18、床から 3 で 6・18。見えない壁の一覧（先頭の 10 個）は、9 個が商業施設の角の穴の中、1 個がドームの正面のはし。階段の近くを調べると、測るための形が階段を坂のようにしている所があった。ほかの点は 1 つずつ調べていない。直したあとの版では、この測り方をやり直していない。
- **NOT RUN**: Play（PC・エミュレーターとも。本番の保存データに書くので、始めていない）・スマホの操作画面・スマホ実機・2 人以上・スマホ表示の夜・街全体の `check_town_collision.luau`。
- **人間が Studio Play で見る 5 項目**: (1) 大階段 → デッキ → 橋 → テラス → 階段と歩いて、引っかからないか (2) デッキと橋で戦うとき、カメラが壁に入らないか (3) ドームと商業施設の屋根に飛ばされても、下りられるか (4) 昼と夜の見え方（夜の灯りがまぶしすぎないか） (5) スマホ実機で、百道がカクカクしないか・板の線がちらつかないか。

## TOWN-012 天神駅につながる大牟田線ふうの線と、路線バスの作りこみ — Claude 2026-11-30

> オーナー 2026-11-30 09:01 JST「西鉄大牟田線も天神駅につながる線として追加してください。車両は薄グリーンの西鉄ならではものにして。西鉄バスも現在の特徴を活かしてクオリティを上げて再現してください。」。ブランチ `claude/town-nishitetsu`。

- **やったこと**: 新しい高架の線 `omuta`（天神の南のはしの天神駅 → 那珂川の西のふちを南へ → 二日市駅）。薄いグリーン・赤い帯・細い白の線の 3 両が上りと下りに 1 本ずつ。天神駅は前からの線の終点とホームがならぶ（名前の板は 2 つのホームの間に 1 枚）。前からの線の駅の名前は おおほり公園駅 ↔ 天神駅。2 つの線の高架を 8.5 → 10 studs に（天神の南の街路樹をよける）。駅のある線の両はしに車止め。路線バスを 6 → 17 部品（アイボリー・すその赤い帯と細い赤の線・窓・オレンジの行き先の表示（字なし）・左がわの前と中の扉・屋根のエアコン・バンパー・うしろの窓とランプ・ミラー）。
- **変更ファイル**: `scripts/gen-town-traffic.py`（線・駅・お社と鳥居を「ぶつかってはいけない物」に・柱の間の上限 22）・`src/shared/TownTrafficLayout.json`・`src/server/TownTraffic.luau`（板の場所 signS・sign = false・車止め）・`src/client/TownTraffic.luau`（look = "omuta"・バス）・`src/shared/Config.luau`（駅の名前）・`feature_list.json`。
- **PASS**: `gen-town-traffic.py --check`・`check-luau-brackets.py`・`check-kids-kanji.py`・`rojo build`。Studio の 1 人 Play（前と同じアカウントと保存先・試合と装備は変えていない）: 電車が天神駅と二日市駅で止まって折り返す（100 秒の記録・a3200f9）。高架・駅・柱と、見た目のメッシュ 8 つ（Blender）・Studio の部品との重なり 0（4d0ad5a）。バスの扉は左がわ（歩道がわ）・前の扉と前輪が重ならない・ミラーが車体につく・行き先がオレンジ・うしろの窓。新しいエラーなし。
- **FAIL → 直した**: 1 回目の確認で、柱 1 本がけごのお社の屋根と土台にめりこんでいた（--check がお社を知らなかった）。お社と鳥居を検査に足し、柱が x 28.0 に動いた。バスの扉と前輪の重なり・浮いたミラー・黄色に見える行き先・うしろの白い面・天神駅の板の場所も直した。
- **PASS（スマホ表示）**: Galaxy A06 横（705×338）と iPhone 16 横（733×391、a3200f9）で天神駅・二日市駅のあたり平均 60 コマ/秒（PC の性能）。移動・ジャンプ・「通報」・「メニュー」が見えた。場所へはスクリプトで移動（歩く操作・ボタンを押す操作はしていない）。
- **NOT RUN**: スマホ実機・2 人以上・夜。place の保存と公開はしていない。`passes` は変えない。
- **人間が Studio Play で見る 5 項目**: (1) 天神駅に紺の電車と薄いグリーンの電車がならんで止まる (2) 薄いグリーンの電車が二日市駅まで走って折り返す (3) 高架が木・建物・お社にめりこまない (4) バスが前・横・うしろから見て路線バスらしく、扉が歩道がわ (5) スマホ実機で重くない
- **画像**: PC の `.claude-shots/town-nishitetsu/` の 01〜20（コミットしない）。

## TOWN-011 止まっている車と飛行機を見た目から消す — Claude 2026-11-30

> オーナー 2026-11-30 08:03 JST「止まっている車と飛行機はなくしてください。アップロードまですすめて」。`TRAFFIC.PARKED_IN_MESH = false`（d540ed6）の続き。

- **やったこと**: Blender の `TRAFFIC_MOVES = True` で街を書き出し、変わった 2 つだけを入れかえた。Studio（Edit）で `Assets.FukuokaTown` を作り直した。
- **変更ファイル**: `assets/meshes/town/town_ground.fbx`・`town_hakata.fbx`・`assets/manifest.json`・`assets/studio/build_fukuoka_town.luau`。manifest の前の番号はスクリプトより古かったので、「前の版」にはスクリプトで使っていた番号を書いた。三角形とメッシュの数も今の値にした。
- **Blender**: Blender MCP につながらなかったので、画面なしの Blender 5.3 で書き出した（`.blend` は保存していない）。FBX には `.blend` の場所が入る。PC のユーザー名が入っていたので、`.blend` を名前の入らない場所（`C:\tmp\town011`）にコピーして開き、書き出し直してからアップロードした。
- **比較（PASS）**: 面の位置（0.001 stud まで）・色・UV・なめらかさをくらべた。`TRAFFIC_MOVES` だけを False にした書き出しは、9 つの FBX ともコミット済みの物と同じ。新しい物は、Ground の車とバス 9 台（139 面 × 9 = 1,251 面）と、Hakata の飛行機（234 面）だけが消え、増えた面は 0。ほかの 7 つは同じ。コードの一覧の 14 台のうち 5 台は PLATEAU の範囲の中で、前からメッシュに入っていない。アップロードした版（書き出し直した 2 つ）も同じ結果。
- **重さ**: まとめたメッシュ 21・三角形 108,044 → **105,668**（上限 110,000）。Ground 8,043 → 6,117・Hakata 15,509 → 15,059（原点の目印をふくまない、書き出す前の数）。
- **アップロード**（assetType Model・オーナーのアカウント・Approved）: Ground `96859240864613`（前の版 `87589817464291`）・Hakata `102685984094672`（前の版 `89673021788751`）。形を足していないので、新しいロゴや会社名はない。FBX の中の名前にもロゴや会社名は見つからなかった。
- **Studio での作り直し（PASS）**: 部品 21 → 21。変わったのは Ground_Main_1・Hakata_Main_2・Hakata_Glass_1 のメッシュだけで、どの部品も位置・大きさ・向き・材質の設定は前と同じ。
- **PASS（Studio の 1 人 Play・オーナーのアカウント・本番と同じ保存先・試合と装備は変えていない）**: `TrafficMode` は "clear"。90 秒（219 回）の記録で、乗り物の部品は昭和通り x -163〜145・西の通り z 43〜134・太宰府の道 x -3〜59 に広がった。飛行機は x -121 で止まって向きを 180 度変えた。当たりのある部品との重なりは、海の上の見えない壁 `Barrier_Left` だけ（x -179・飛行機）。滑走路の画像で、止まっていた飛行機が消えていた。新しいエラーなし（`203785492` は前からの既知）。`rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`gen-town-traffic.py --check`・manifest の JSON も PASS。
- **PASS（スマホ表示・Galaxy A06 横・705×338）**: 広場と昭和通りで平均 60 コマ/秒・いちばん長いコマ 20.7 ミリ秒（PC の性能）。撮った画像では、移動・ジャンプ・「通報」・「メニュー」のボタンが見え、新しいエラーなし。場所へはスクリプトで移動した（歩く操作・ボタンを押す操作はしていない）。
- **確かめていないこと**: 重なりは当たりのある部品だけを調べた（見た目のメッシュは調べられない。画像では、めりこみは見つからなかった）。車とバスが止まっていた 9 か所を 1 つずつ近くから見てはいない（消えたことは FBX の比較で確かめた）。
- **NOT RUN**: スマホ実機・2 人以上・iPhone 16 の表示・夜。place の保存と公開はしていない。`passes` は変えない。
- **人間が Studio Play で見る 5 項目**: (1) 昭和通り・西の通り・太宰府の道に、止まったままの車がない (2) 昭和通りのはしからはしまで車とバスが走る (3) 滑走路に止まったままの飛行機がなく、飛行機が奥まで走って向きを変える (4) 前に車が止まっていた所に見えない壁がない (5) スマホ実機で重くない
- **画像**: `.claude-shots/town-traffic/` の 26〜31（コミットしない）。

## P2-MOBILE-001 スマホの画面を広く見せる — Claude 2026-11-29

> オーナー 2026-11-29（コーディネーター経由）「プレイ画面がすくなる」を「小さくなる」と読んだ。これからの確認はスマホ表示でもする、も同じ依頼。ブランチ `claude/project-thread-qa2tin`。

- **原因（直す前の画面をエミュレーターで撮って確認・iPhone 16〔733×391〕と Galaxy A06〔705×338〕の横向き）**: (1) 練習の設定の板が上のまん中に出たままで、戦う 2 人の上半身をかくしていた (2) 技のボタンの列・ガード・必殺の帯がリングの右手前に重なっていた (3) 試合のカメラではキャラの高さが画面の約 14%（53px）しかなかった (4) 右上のボタン 6 つがたてにならび、「ジョブ」がジャンプのボタンに 9px 重なっていた（iPhone 16）。直したあとの確認中に、(5) コーチのひとことの板も練習中の 2 人に重なると分かった。
- **変更ファイル**: `src/client/SideMenu.luau`（新）・`UI.luau`（`phone`・`onLayout`）・`Hud.luau`・`JobUI.luau`・`TrainUI.luau`・`SmashHud.luau`・`LoreLine.luau`・`SmashCamera.luau`・`src/shared/Config.luau`（`MOBILE`・`MATCH.PHONE_FOV`）・`docs/harness/`・PR テンプレート・`feature_list.json`。
  - 右上: スマホでは「通報」と「メニュー」だけ。メニューを押すと左に 3 列 × 2 段で開き、えらぶと閉じる。「通報」はいつも同じ場所。
  - 練習の板: スマホでは閉じておき、左上の「練習の設定」で開く・閉じる。円の説明は円を出しているときだけ。
  - 技のボタン: 大きさ 60px はそのままで、ジャンプのまわりに集めた（下の段 パンチ・キック、上の段 ガード・ハイ、その上に必殺）。必殺のボタンだけ 72 → 64px。
  - 上の帯: 横向きのスマホでは、残り時間とふっとびを横にならべて 1 段にし、お知らせを 30px 上げた。コーチのひとことは、練習・試合中だけ下のまん中に出す。
  - カメラ: 横向きのスマホで、自分がリングの近くにいるときだけ画角を 70 → 56 度にする。リングからはなれているとき（観戦席など）は 70 度。試合が終わったら 70 度にもどす（前は、細い画面で広げた画角が残ることがあった）。
- **Claude の解釈**: S5「ステージ中心・固定距離」は、カメラの位置・向き・きょりを変えないことと読んだ（画角は、前から細い画面で広げている）。`PHONE_FOV = 0` で前の画角にもどる。
- **変えていないもの**: ダメージなどの数値（S8）・カメラの位置・サーバー・Remote・保存。タブレットとパソコンの置き方と画角。
- **PASS（Studio のエミュレーター・1 人 Play・オーナーのアカウント・本番と同じ保存先・前の Play 確認で承認済み）**: iPhone 16 の横向きで、練習中のリング全体と 2 人が見え、キャラの高さが 53px → 70px。「練習の設定」を押すと板が 2 人より上に開いた。パンチ・キック・ハイのボタンが押せ、ガードは押している間だけ青いふちが出た。リングの外では 70 度、中では 56 度。Galaxy A06 では、メニューが開き、「ジョブ」をえらぶとメニューが閉じてジョブの画面が開いた。練習中のコーチのひとことは下に出て、「やめる」のあと画角が 70 度にもどった。iPad（第 10 世代）は歩く画面のボタンが、PC は練習中のボタンの場所と画角が前のまま。新しいエラーはない。`rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py` も PASS。
- **確かめ方の注意**: リングの中の画面は、キャラをスクリプトでコーチの横に動かして撮った（歩いて入る操作はしていない）。
- **NOT RUN**: スマホ実機（押しやすさ・重さ）。2 人以上の試合・結果の画面・観戦・応援と大会のボタン。かんたん操作と必殺のボタンを押すこと。「友だちをよぶ」を開くこと。街とロッカー。直したあとの縦向き（ゲームは横向きだけ。直す前は、無理に縦にすると移動と技のボタンが重なった）。`passes` は変えない。
- **残っていること**: 練習の始まりは、自分がモンコン台のそば（リングの外・画面の右下）にいるので、歩き出すまでパンチ・キックのボタンのうしろになる（前から同じ）。
- **人間がスマホ実機で見る 5 項目**: (1) 練習でリングと 2 人がよく見える (2) パンチ・キック・ハイ・ガード・必殺を押しまちがえない (3) 「メニュー」から全部のボタンが開ける (4) 「練習の設定」が開いて閉じる (5) リングに入る・出るときの画角の変わり方で酔わない

## TOWN-011 街の乗り物（車・路線バス・高架の電車 2 路線・空港の飛行機）— Claude 2026-11-29

> オーナー 2026-11-29 20:57 JST「車や西鉄バス、西鉄大牟田線やJR線が常に動いているようにしてください。空港も飛行機が常に発着陸するようにして。」。ブランチ `claude/town-traffic`・PR #107。

- **しくみ**: 道すじと時刻表は `src/shared/TownTrafficLayout.json`（`scripts/gen-town-traffic.py` が作る。`--check` を CI に追加）。サーバーの `TownTraffic` は高架・駅・空港のさくだけ。乗り物はクライアントの `TownTraffic` が `GetServerTimeNow()` で動かす（通信なし・当たりなし・部品 144 個・1 秒に 30 回 BulkMoveTo）。車とバスは前に人がいると止まる。滑走路のさくの中の自分の体はさくの外へ。
- **今の見た目のメッシュ**には駐車中の車と滑走路の飛行機が焼きこんである → `TRAFFIC.PARKED_IN_MESH = true` のあいだは、かさならない道すじ（when = always・parked）と滑走路の手前だけ。Blender の `TRAFFIC_MOVES` で書き出し直し、アップロードして Studio に入れたら false（アップロードはオーナーの OK 待ち）。
- **変更ファイル**: `src/server/TownTraffic.luau`（新）・`src/client/TownTraffic.luau`（新）・`src/shared/TownTrafficLayout.json`（新）・`scripts/gen-town-traffic.py`（新）・`FukuokaTown.luau`・`FukuokaAreas.luau`・`Main.client.luau`・`Config.luau`（`FUKUOKA_TOWN.TRAFFIC`・駅の名前）・`assets/blender/build_fukuoka_town.py`・`ci.yml`・`feature_list.json`。
- **人間が Studio Play で見る 5 項目**: (1) 広場の先の大通りと天神の大通りで車とバスが左側を走る (2) 車の前に立つと止まり、どくと動く (3) JR 風（博多の海ぞい）と西鉄風（天神駅 → だざいふ駅）の電車が駅で止まって行き来する (4) 飛行機が着地 → 向きを変える → 飛び立つ、をくり返す（かたむきがなめらか） (5) スマホ表示で乗り物がボタンにかくれすぎない
- **PASS（Studio の 1 人 Play・オーナーのアカウント・本番の保存先・承認済み）**: 52ee7ca でエラーなし・部品 144・左側通行・夜に窓が光る・車が人の前で止まる（6 台・3.3 studs 手前）・さくの外へ出す（5 か所）。飛行機のかたむきのガクガク・離陸の急な機首上げ・尾翼の向きを直し（707208f）、見直しで 0.2 秒の変化 最大 3.4°（かたむき）・1.9°（機首）。スマホ表示（Galaxy A06・iPhone 16 横・#106 の新しいボタン）で平均 60 コマ/秒（PC の性能）。
- **NOT RUN**: スマホ実機・2 人以上・clear モードの Play。

## P2-MONGKOL-001 修正: 頭の輪が髪にかくれる・うでの輪が板に見える — Claude 2026-11-29

> b8cbaf2 の Play 確認で見つけた見た目の問題。オーナー 2026-11-29「すべておすすめで進めてください。」。ブランチ `claude/project-thread-2cnwm1`。

- **原因**: 頭の輪は頭の大きさだけで決めていたので、髪・ぼうしの内がわに入った。うでの輪は部品の外わくに合わせた箱だったので、細いうででは角が外へ出た。
- **変更ファイル**: `src/server/MongkolService.luau`・`src/shared/Config.luau`（`SMASH.MONGKOL` の `HEAD`・`ARM`）。
  - 頭の輪: 髪・ぼうし（`HairAttachment`・`HatAttachment` で付く物）の外わくの外がわに、だ円で出す。頭より外へ広げるのは 0.35 studs まで（ほかに、すき間の `PAD` 0.04）。高さ（`LIFT`）は 0.18 → 0.3（目にかからないように）。
  - うでの輪: 四角いうでと R6 は前と同じ箱。細いうで（細いほうのはば ÷ 高さが 0.7 より小さい）は、小さな部品 8 つをならべただ円の輪（外わくの 0.9 倍・赤い輪と白い線で 1 本に 16 個）。
  - 髪・ぼうし・体があとから読みこまれて大きさが変わったら、見回り（0.2 秒ごと）で輪を作り直す（外す動きと 1 行は出さない）。
- **Codex の指摘（PR #105・P2 2 件）で直したこと**: (a) はじめは細いうでの輪を `SpecialMesh` の筒で作ったが、筒の断面はまるにしかならない（Studio で 1 × 3 の部品を真上から見て確認。直径 1 のまるになった）→ 小さな部品をならべただ円にした。(b) 輪を着けたあとに読みこまれた髪・ぼうしに合わなかった → 大きさの目印（属性 `Fit`）をくらべて作り直す。うでの輪も同じ。
- **変えていないもの**: 付け外しの条件と時間・当たり・数値（S8）・Remote・保存。部品の数は、細いうでの子だけ、うでの輪が 1 人 4 個から 32 個にふえる（四角いうでと R6 は 4 個のまま）。モンコン台のまるい輪は、前の式と場所・向き・長さの差が 0（Studio で計算）。アップロードはない。
- **人間が Studio Play で見る 5 項目**: (1) 髪・ぼうしのあるアバターで、頭の輪が前・横・後ろから見える (2) 輪が目にかからない (3) うでの輪が板のように外へ出ない (4) 大きなぼうし・髪でも、輪が大きくなりすぎない (5) 練習・試合の始まりで頭の輪が外れ、終わるとうでの輪も外れる
- **PASS（Studio の Edit・一時的に組み立てて削除）**: オーナーのアバターと標準の R15 で、本物の組み立ての処理を呼んで見た。オーナーのアバターでは、頭の輪が髪・ぼうしの外がわに出た（前・ななめ前・後ろ）。標準のうでは箱のまま。うでの輪を直したあと、もう一度見た（細いうでの輪は、前と後ろから、うでを回って見えた）。倍率 0.9 は、直す前の筒で 0.85 と 0.98 を見くらべて決めた。
- **PASS（Studio の 1 人 Play・オーナーのアカウント・本番と同じ保存先・承認済み）**: 着けると頭とうでに輪が出た。練習の始まりで頭の輪が外れて約 0.7 秒で消え、うでの輪はやめてから約 5 秒後（練習が終わるとき）に外れた。サーバーで髪とぼうしを外して着け、あとから戻すと、頭の輪の半径が 0.54 から左右 0.79・前後 0.82 に変わった（外す動きは出ない。大きさが同じ間は作り直さない）。うでの輪は、目印だけを変えると作り直された（体の大きさは変えていない）。新しいエラーはない。どれも、指摘を直したあとに確かめた。`rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py` も PASS。
- **NOT RUN**: 実際におそく読みこまれた髪・ぼうしと体、ほかの髪・ぼうし・体型・R6、技を出したときに頭の輪が外れる動き（Play では、外れたあとに技を出した）、街、2 人以上、スマホ実機。`passes` は変えない。
- **分かっていること**: 髪・ぼうしは外わくの箱で測るので、形によっては輪と髪の間にすき間ができる。うでが部品の中でかたよっているアバターでは、うでの輪の一部がうでにかくれることがある。

## P1-MOTION-005 パンチとキックの動きを本物に近づける（構えつき）— Claude 2026-11-29

> オーナー 2026-11-29（コーディネーター経由）: パンチとキックの動きの質が低い。実際のキックボクシングに近づける。ブランチ `claude/project-thread-8lknqs`。

- **前の問題**: 腕と脚だけが動き、パンチでは脚が棒立ちのまま。技が終わるたびに手を下ろした姿勢（0 度）に戻っていた。キーの間がすべて同じ速さだった。
- **変更ファイル**: `scripts/combat_motion_poses.py`（新）・`src/client/CombatMotionStrikes.luau`（新・書き出し）・`CombatMotionSpecs.luau`（技 9 種を外へ）・`CombatMotion.luau`（位置・なめらかさ・足と上半身の分け・構え）・`CombatMotionConfig.luau`（`STANCE_HOLD` だけ）・`scripts/gen-animation-models.py`・`assets/animations/`・`docs/COMBAT_MOTION_PLAY.md`・`feature_list.json`。
- **変えていないもの**: 凍結値（S8・`WINDUP`・`REACH`・`COOLDOWN`）・当たりの時間・技の順番と左右・サーバー・Remote・保存。当たったときの動きと見せるだけの動きの素材は、作り直しても差分なし。`gloveTouch` の素材ファイルは、リストにあったが未作成だったので一緒にできた（アップロードはしていない）。
- **PASS（Studio の Edit・一時的に組み立てて削除）**: 本物の Animator で 5 つの時点の関節を計算の形とくらべた。当たる瞬間は 0.03 度以内、戻りのとちゅうは 4.5 度以内。足のうらが床の下へ出るのは最大 0.03 studs。軸足（左足）のずれは 0.04〜0.23 studs（ジャブは前へのふみこみを含む）。`playOn` を一時 ID で呼び、ジャブ → ストレートで前の技が止まり構えが残ること、礼で構えが止まること、2 秒後に全部止まることを確かめた。足と床の数字は、ひざげりの蹴る足を少し高くする前に測った（測り直していない）。
- **前後の比較**: 同じキーの数字から作った図と動画（ゲームの画面ではない。体の形は箱で、前の動きの切りかわりは 0.04 秒でつないだ近い形）。
- **アップロード（オーナー承認 2026-11-29 17:36 JST「オッケーです。進めて」）**: 動き 15 個（技 9・足の動き 4・構え 2）を Open Cloud（Assets API・assetType Animation・`.rbxm`）で。作成者はオーナーのアカウント・審査は 15 個とも Approved。ID は `CombatMotionConfig.ANIMATION_IDS`（前の技 9 種の ID も同じ行に残した）。
- **PASS（Studio の 1 人 Play・オーナーのアカウント・承認は上と同じ。本番と同じ保存先）**: アップロードした素材で、見せる技から 9 種すべてが再生され、技のあとに構えが残り、最後の技のあと約 2 秒半までに消えた。歩きながら（16 studs/秒）のストレートでは足の動きが出ず、構えが胸から上だけになり、止まると全身の構えになった。モンコンを着けてキーで J×4・K×3・L を押し、ジャブ → ストレート → フック → アッパー、ロー → ミドル → 前げり、ハイの順に出た（コーチから離れた所でふった。当たりの確認ではない）。ストレートとハイキックの当たる瞬間を止めて画面で見た。
- **Play で分かったこと**: 標準より脚の長いアバターで、当たる瞬間の足のいちばん低い所を立っているときとくらべた。軸足（左足）は最大 0.21 studs 浮き（ハイ）、ストレートとアッパーの後ろ足のつま先は 0.12 studs 下がった。どちらも短い間なので、このままにした。
- **この変更と関係ない不具合（直していない）**: Play の始めに `TourneyUI:55`（`matchState` が nil）のエラーが 1 回出た。main にもある行で、このブランチでは変えていない。`203785492` の警告は前からの既知。
- **NOT RUN**: コーチに当てる確認（ひざげりが近い相手に出ること・当たる瞬間と音）。ふっとばされて復活したあと。2 人以上（ほかの人の画面での見え方）。スマホ実機。公開環境での再生。
- **分かっていること**: 動きながらパンチすると、腰が 0.2〜0.5 studs 下がるぶん、足が床に少し入ることがある。
- **人間が Studio Play で見る 5 項目**: ① パンチ 4 連打の左右と足の返し ② キック 3 連打と近い相手へのひざ蹴り ③ ハイキックで当たる瞬間と音が合うか ④ 歩きながらのパンチで足がすべって見えないか ⑤ 技のあと構え、約 1.2 秒でふだんの立ち方に戻るか。
## P2-THAIDAY-001 ムエタイの日（ジムの行事）— Claude 2026-11-29

> 福岡とムエタイの設計（PR #97・4-4）の 4 件目。ブランチ `claude/p2-thaiday-001`（#98 のあとの main から）。

- **変更ファイル**: `src/server/GymEvents.luau`（新規・ジムの中の行事を作る）・`src/server/WorldClockService.luau`（毎回の見直しで呼ぶ）・`src/shared/WorldClock.luau`（`eventsOn` に一覧を渡せるように）・`src/shared/Config.luau`（`WORLD_CLOCK.GYM_EVENTS`）・`docs/SPEC.md` FR-2C.25・`feature_list.json`。
- **作り**: 花の輪は、リングの 4 つの角のポストの上に小さな玉 12 個を輪にならべる。今のリングは 4 本のポストが 1 つのメッシュ `Ring_Posts` に結合されているので、その外形の角からキャップの半径（0.07m）だけ内側をポストの中心とする（Codex PR #102 P2 で直した。1 本ずつの `Ring_Post_*` 部品にも対応）。板は今月の技のボードの上（同じ向き）。
- **人間が Studio Play で見る 5 項目**（`Config.WORLD_CLOCK.FORCE = { month = 3, day = 17 }` にして）: (1) 4 つのコーナーポストの上に花の輪（ポストからはみ出しすぎ・うまっていないか）。(2) ボードの上に「3月17日は ムエタイの日」（天井・モニターに重ならないか）。(3) FORCE を外す（今日）と出ない。(4) リングで戦うじゃまをしない。(5) スマホで重くない。
- **PASS**: `rojo build`・`luau-compile`・`check-luau-brackets.py`・`check-kids-kanji.py`。
- **NOT RUN**: Studio MCP（PC の Studio はほかのスレッドが使用中）・スマホ実機。

## P2-WAIKRU-001 手の形の直し（ワイの両手をむねの前で合わせる）— Claude 2026-11-29

> #96 で見つけた不具合。標準の R15 で、ワイの両手の中心が 2.47 studs はなれていた（手の幅は 0.98）。ブランチ `claude/project-thread-8lknqs`（#96 のマージのあとの main から）。

- **変更**: `CombatMotionSpecs.luau` の `WAI` の腕の角度だけ（上のうで 35, 0, ±28 → 48, ∓43, ±23・ひじ 115 → 89。上の符号が左手）。手の行き先から計算した。時間・礼の角度・ワイクルーの足上げは変えていない。`gen-animation-models.py` で作り直し、変わったのは wai と waikru だけ。
- **PASS（Studio の Edit・標準の R15・一時 ID）**: 本物の Animator で再生し、ワイの 0.3〜1.0 秒の 3 点と、ワイクルーの手を合わせる 6 点（礼を含む）で、両手の中心は 0.89 studs。手はむねの前にあり、頭の中心から 1.40 studs 以上はなれていた。画面でも見た。`rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`。
- **アップロード（オーナー承認 2026-11-29 17:51 JST「アップロードしてよいです」）**: `wai` `98931571169454`・`waikru` `76509394018581`（審査は 2 つとも Approved）。`ANIMATION_IDS` を差し替えた（前の ID は同じ行に残した）。アップロードした素材を Studio（Edit・標準の R15）で再生し、ワイの 3 点とワイクルーの手を合わせる 6 点で、両手の中心は 0.89 studs。
- **NOT RUN**: Play・標準でない体型・スマホ実機。

## P2-WAIKRU-001 ワイとワイクルー（見せる技）— Claude 2026-11-29

> 福岡とムエタイの設計（PR #97・4-3）の 3 件目。ブランチ `claude/p2-waikru-001`（main から）。

- **変更ファイル**: `src/client/CombatMotionSpecs.luau`（`wai`・`waikru` のキーフレーム、形 `WAI`・`WAI_BOW`）・`src/shared/CombatMotionConfig.luau`（名前・SHOWS）・`src/shared/Config.luau`（`SHOW_MOVES.EXTRA`・`EXTRA_LOCKS`・ヒント・英語）・`src/server/ShowMoveService.luau`（動きごとの間）・`scripts/gen-animation-models.py`（2 つを足し、形の名前を読めるように）・`assets/animations/src/wai`・`waikru`・`wai.rbxm`・`waikru.rbxm`（アップロード用。今ある動きの json は作り直していない）・`docs/SPEC.md` FR-2C.24・`feature_list.json`。
- **入れなかったこと**: 設計の「1 人の練習の始まりにコーチの人形がワイクルーを見せる」は、コーチの人形に動きの素材が無い（P2-BOW-001 と同じ理由）ので入れていない。
- **アップロード（2026-11-29・PR #96 に同居・オーナー承認 17:43 JST「よいです」）**: `wai` `80419230852235`・`waikru` `87081305190522`（Animation・審査は 2 つとも Approved）。`CombatMotionConfig.ANIMATION_IDS` に書いた。
- **見つかったこと（下の「手の形の直し」で直す）**: アップロードした 2 つの素材を Studio（Edit・標準の R15）で再生し、長さ（1.4 秒・6.0 秒）と、左のうで・ひじ・太ももの角度が元の値と合った。ただし、ワイの 0.4 秒で両手の中心が 2.47 studs はなれていて（手の幅は 0.98）、**むねの前で手が合わさっていない**。ワイクルーも同じ手の形（`WAI`）を使う。直すには角度の作り直しと、もう一度のアップロードが要る（オーナーの確認）。ほかの体型では未確認。
- **人間が Studio Play で見る 5 項目**: (1)「技」のパネルの緑のボタンに「ワイ」「ワイクルー」。(2) ワイで手がむねの前で合わさる（手がずれていたら角度を直す）。(3) ワイクルーで 3 回礼してから足を上げてかまえる・約 6 秒。(4) ワイクルーの間は次の見せる技が出ない。(5) モンコン中は出せない。
- **PASS**: `rojo build`・`luau-compile`・`check-luau-brackets.py`・`check-kids-kanji.py`・`gen-animation-models.py`（Rojo 7.7.1 で wai・waikru の .rbxm を作れた）。
- **NOT RUN**: Studio MCP（PC の Studio はほかのスレッドが使用中）・アップロード・スマホ実機。

## P2-LORE-001 コーチのひとこと（1 段目）— Claude 2026-11-29

> 福岡とムエタイの設計（PR #97・4-2）の 2 件目。ブランチ `claude/p2-lore-001`（main から。#98 とは別）。Grok の講評で、ノートとバッジは 2 段目に下げた。

- **変更ファイル**: `src/shared/LoreBook.luau`（新規・ひとことの表 30 行・英語つき）・`src/server/LoreService.luau`（新規・えらぶ・間かく・街の地区の見回り 1 秒）・`src/client/LoreLine.luau`（新規・画面の板）・`src/server/SmashMatchService.luau`（練習の始まりと結果の画面で呼ぶ）・`src/server/Main.server.luau`・`src/client/Main.client.luau`（配線）・`src/shared/Config.luau`（`LORE`・`SMASH.JOB.TEXT.thai`）・`src/shared/JobBook.luau`（`thai`）・`src/client/JobUI.luau`（型のよび方を説明の下に）・`docs/SPEC.md` FR-2C.23・`feature_list.json`。
- **人間が Studio Play で見る 5 項目**: (1) 1 人の練習で「今月の技は〜」の 7 秒ほどあとに、画面の上に「コーチのひとこと」の板（コーチの頭の上にも見出し）。(2) 結果の画面の 3 秒あとに板（90 秒以内に練習の板が出ていれば出ない）。(3) 街で博多・天神・おおほりと百道・だざいふの地区に入ると、その地区の話（その回で 1 回目だけ）。(4) 街のモンコンを着けているあいだ・試合中は出ない。(5) ジョブの画面に「タイでは「ムエマッ」」など・スマホで板の字が読める。
- **Codex の指摘（PR #99・P2 3 件）で直したこと**: (a) 地区・行事の既読を、送れたときだけつける。(b) 送る時に、予約した入場（同じ地区・同じ入り方）のままか確かめる（入場ごとの番号）。(c) 街のモンコンを着けた・対戦が始まった（途中参加も）ときに、出ている板を閉じる（サーバーの "lore_hide" とクライアントの StreetReady の見張り）。
- **PASS**: `rojo build`・`luau-compile`（変えた 9 ファイル）・`check-luau-brackets.py`・`check-kids-kanji.py`。
- **NOT RUN**: Studio MCP（PC の Studio はほかのスレッドが使用中）・Local Server・スマホ実機。

## P2-MONGKOL-001 モンコンとパープラチアット — Claude 2026-11-29

> 福岡とムエタイの設計（PR #97・`docs/phase2/FUKUOKA_MUAYTHAI_DESIGN.md` 4-1）の 1 件目。ブランチ `claude/p2-mongkol-001`。オーナー 2026-11-29「福岡とムエタイの魅力を啓蒙する設計を加えてください」。

- **直したまちがい**: ロッカーの「モンコン」は口の前の形（マウスピース）だった。モンコン台の目印も赤い玉（マウスガードの形）。準備 OK のあいだずっと「モンコンを着けたまま戦う」形だった。本物は、モンコン（頭の輪）を着けてリングに上がり、試合の前に外す。うでのパープラチアットは着けたまま。
- **変更ファイル**: `src/server/MongkolService.luau`（新規・見回り 0.2 秒ごと・見た目だけ）・`src/shared/Config.luau`（`SMASH.MONGKOL`）・`src/server/Main.server.luau`（配線）・`src/server/SmashMatchService.luau`（`coachCharacter()` を足しただけ）・`src/server/GymArena.luau`（台の目印を輪の形に）・`src/shared/LoadoutTypes.luau`（「マウスピース」）・`src/server/GearService.luau`（注だけ）・`docs/SPEC.md` FR-2C.22・`feature_list.json`・`docs/DESIGN.md`。
- **Grok の講評を受けて変えたこと**: うでの輪の色を「グローブの色」から決まった赤に（ゲームの色が本物の意味に見えるため）。
- **人間が Studio Play で見る 5 項目**: (1) モンコン台で準備 OK → 頭に白と赤の輪・両うでに赤い輪。(2) 2 人の試合／1 人の練習の始まりで、頭の輪だけがふわっと上がって消え、少しあと 1 行が出る（3 回まで）。(3) 試合中（リングアウト後も）うでの輪がある・終わると外れる。(4) 街でモンコンを着けると 1.5 秒で頭の輪が外れる・街を出ると全部外れる。(5) ロッカーに「マウスピース」・台の上に輪の目印・スマホで重くない。
- **Codex の指摘（PR #97・#98）で直したこと**: (a) 見回りの間に「準備 OK → すぐ試合」になると頭の輪が一度も出なかった → 着けた姿を 0.5 秒見せてから外す（試合の途中の着け直しでは見せない）。(b) 街で着けてすぐ技を出すと、モンコンを着けたまま戦えた → 技を受け付けた時（`SmashCombatService.onAttack`・当たりの確かめより前）に頭の輪を外し、準備をやめるまで着けない。(c) たおれたとき頭の輪が体と床へ落ちる → すぐ消す。
- **PASS**: `rojo build`・`luau-compile`（変えた 8 ファイル）・`check-luau-brackets.py`・`check-kids-kanji.py`。
- **NOT RUN**: Studio MCP（PC の Studio はほかのスレッドが使用中）・Local Server 2〜4 人・スマホ実機。

## TOWN-009 宝満山（岩はだ・しげみ・山道・札。place r235）— Claude 2026-11-29

> 太宰府（PR #93）で残していた、宝満山の起伏と山道の札。前は、石がきの平らな壁が 9 段重なり、遠くから段々のケーキのように見えた。登り口の鳥居と石段の間に道も無かった。ブランチ `claude/town-009-homan`。オーナー 2026-11-29「すべておすすめで進めてください」。

- **実物**: 正面の登山道は、一の鳥居のあとから山頂近くまで石段が続く。登山の記録には「合目」で場所を書いた物もあるが、数え方は記録によってちがう（検索の結果の要約で確かめた範囲・記事の本文は読んでいない）。
- **Grok の講評**（伏せた要約・仮説）: 壁をななめにするだけでは、遠くからはケーキのまま → 段の横の線をかくす／下は土の色・上は岩／「三段目」のような番号はピンとこない。札は 3 枚（ふもと・なかほど・てっぺん）で短く／登れない斜面を坂のように見せない・登る道は階段だけと分かるように／札や岩で戦う床をせまくしない／夜も道が見えるように。
- **やったこと**（当たりと登る道は変えていない）:
  - 山はだ（`build_fukuoka_town.py`・太宰府と宝満山のメッシュ）: 石がきの平らな壁 → でこぼこの岩はだ。上のふちは当たりと同じ所で、足もとほど外へ出る（最大 0.85）。ふちから草が不ぞろいにたれる。下の段は土の色・上の段は岩の色。段の上の明るすぎた緑をおさえた。
  - 山道（同じメッシュ）: 登り口の坂の上 → 鳥居の下 → 石段の始まり。夜も見える明るい土の色。
  - しげみ 59（くり返し部品 `bush`・見た目だけ）: 段の壁に半分うめて置き、横の線をかくす。外へ出るのは 0.79 まで。しげみの中心は、石段と登り口の坂のまん中から 6.7 以上はなした。`TownPropsLayout.json` の行に、高さ（6 番目・無ければ 0）を足せるようにした。
  - 札 2 枚（`FukuokaAreas`）: 石段の始まり「のぼり道 ここから」・5 段目「なかほど」。てっぺんの札は前からある。板の下のはしは段の上から 5.2（頭より上）・当たりなし。柱は 2 枚とも、段のふちから 1.9 以上内がわ。
- **変えていないもの**: 段の高さと形・石段・坂。歩けるななめの坂は足していない（登る道が変わるため）。「合目」の札は、数え方がそろわず、講評でも番号は伝わりにくいとされたので使っていない。
- **重さ**: まとめたメッシュ 21（太宰府の後半の区切りを外し、ふえないようにした）・三角形 105,720 → **108,044**（上限 110,000・残り 1,956）。くり返し部品 種類 19 → 20（上限 24）・置く数 231 → 290（上限 800）・置いた三角形 46,558 → 54,110（上限 60,000・残り 5,890）。画像なし。
- **Blender**: Blender MCP につながらなかったので、画面なしの Blender で書き出した（`.blend` は保存していない）。書き出した目立つ物の FBX（`town_landmarks`）が 32 バイト小さかったので、頂点の位置と、点・三角形の数をコミット済みの物とくらべた。3 つとも同じだった（色と UV はくらべていない）。FBX はコミット済みの物にもどし、アップロードしていない。
- **アップロード**（Approved）: くり返し部品 v8 `123111785066761`・太宰府と宝満山 `120021699451669`。
- **place**: r235 として保存（公開はしていない・名前には触っていない）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。画面なしの Blender で描いた絵を、遠くと近くから見た。Studio（Edit・一時的に組み立てて撮影し削除・秋）: 遠くから・登り口・石段の下の前後、登り口の近くの夜（後だけ）。札と柱の場所・しげみが 59 とも当たりなし・まとめたメッシュ 21 を確かめた。`PROPS.ENABLED = false` と `USE_MESHES = false` でも組み立てられた（山の当たりの部品は 475 と 443。差の 32 は、メッシュの街だけにある木の幹の当たりの数と同じ）。
- **NOT RUN**: Play（登る・段の上で戦う・岩に体がめりこんで見えないか）・スマホ実機・街全体の `check_town_collision.luau`。

## P2-TRAIN-001 修正: コーチの「歩く」が動かない — Claude 2026-11-29

> #82〜#93 のあとの Play 確認で見つかった不具合。オーナー 2026-11-29「確認はオッケーです。すべておすすめで進めてください。」。ブランチ `claude/project-thread-2cnwm1`。

- **原因**: コーチのループ（`spawnCoach`）が `MoveTo` のあとに `root.CFrame` を書いて向きを変えていた。Play の試しでは、この順だと 3 回とも移動しなかった（0.00 studs）。`MoveTo` だけなら 3 回とも動いた。「歩く」のほか、離れた場所から立ち位置へ戻る動きも止まっていた。
- **変更ファイル**: `src/server/SmashMatchService.luau`（先に向きを変えてから `MoveTo`。処理の順番だけ。数値・Remote・保存は変えない）。
- **人間が Studio Play で見る 5 項目**: (1) 「コーチ：歩く」でコーチが北と南へ行き来する (2) 止まったらこちらを向く（歩くあいだは進む向き） (3) 「ジャンプ」でときどきとぶ (4) 「立つ」のとき、ふっとばされてリングの中に残ったら立ち位置へ戻る (5) コーチが自分からリングの外へ出ない
- **PASS（Studio MCP・1 人・オーナーのアカウント・承認済み）**: 「歩く」を 14 秒記録し、z 815.67〜821.27 を行き来した（止まると練習の子のほうを向く）。「ジャンプ」の高さは y 4.73〜12.24。「立つ」でサーバーから 6 studs ずらすと、立ち位置の近くへ歩いて戻った（技でふっとばしてはいない）。`rojo build` も PASS。
- **NOT RUN**: 技でふっとばしたあとに戻る動き・2 人以上・スマホ実機。`passes` は変えない。

## TOWN-009 太宰府（参道の店・梅の木・夜の灯ろう。place r231）— Claude 2026-11-29

> 6 地区の最後。前は、石の鳥居から太鼓橋までの参道に店が無く、歩いても空いて見えた。ブランチ `claude/town-009-dazaifu`。オーナー 2026-11-27「作って」（くり返し部品の種類 16 → 24 の相談への返事）・2026-11-29「すべておすすめで進めてください」。

- **Grok の講評**（伏せた要約・仮説）: 両側の店とその先の赤い門が、一枚で太宰府と分かる形／入れない店は戸を作らず店先だけ／のれんの色を店ごとに変える／串だんごと焼き餅を字より大きい形で置く／牛の頭はなでられてすりへった色／夜は灯ろうをだいだいの光の列に／冬は梅がいちばん明るい色。
- **やったこと**:
  - くり返し部品に 3 種類（`build_town_props.py`）: 参道の店 2 種（のれん あい色・かき色・字なし。串だんごと焼き餅の形）・梅の木（花は `Season_Plum_*`。横の枝も花のメッシュに入れ、まっすぐな幹だけぶつかる）。
  - 置く場所（`gen_props.py dazaifu`）: 店 6 けん（西 4・東 2）・梅 8 本。東は、宝満山への道（x 25〜58・z 153.5〜159.5）をふさがないように北の 2 けんだけにした。
  - 当たり（`FukuokaAreas.dazaifuShops`・同じ表を読む）: 1 けんに箱 1 つ（高さ 3.2・店先の台とひさしまで）。台に乗ると頭がひさしにめりこむので、講評の「台に乗れる」は入れていない。
  - 参道の両わきの木 4 本を、太宰府のメッシュ・季節の葉・コードの当たりから外した。街のメッシュを使わない設定のときは、前の木 4 本にもどる。
  - 牛の頭をすりへった明るい色に。夜の参道の灯ろうの光（PointLight）を 4 つ足した（合計 11）。
- **入れていないもの**: 宝満山の山道の札と起伏（今ある段々と階段のまま）・散った花びら。
- **重さ**: くり返し部品 種類 16 → 19（上限 24）・置く数 217 → 231（上限 800）・置いた三角形 42,202 → 46,558（上限 60,000）。まとめたメッシュ 21・三角形 108,176 → **105,720**（上限 110,000）。画像なし。
- **Blender**: Blender MCP につながらなかったので、同じスクリプトを画面なしの Blender（`blender.exe --background`）で動かして書き出した。`.blend` は保存していない。途中のコミット aaec362 に入っていた `fukuoka_town.blend` の変更は、この作業に要らないので main の中身にもどした（変更は aaec362 に残っている）。
- **アップロード**（Approved）: くり返し部品 v7 `102710129966954`・太宰府 `92405150933286`・季節の葉 `78443039484876`。
- **place**: r231 として保存（公開はしていない・名前には触っていない）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。画面なしの Blender で店と梅を前・ななめ・うしろから描いた（見たのは前とななめ）。Studio（Edit・一時的に組み立てて撮影し削除）: 参道の目の高さと真上の前後、`diorama_cameras.json` の上からのカメラ（後の秋と、2 月 15 日に固定した冬）、夜。店の当たりの外わくが見た目と合うこと（差は屋根の張り出し 0.55 まで）、宝満山への道に当たりが無いこと、`PROPS.ENABLED = false` で見えない壁が残らないこと、`USE_MESHES = false` で前の木 4 本にもどることを確かめた。
- **NOT RUN**: Play（参道を歩く・戦う・カメラ）・スマホ実機・街全体の `check_town_collision.luau`。

## P2-TOURNEY-001 部屋の中のミニ大会 — Claude 2026-11-28

> 次のフェーズ案 K。オーナー 2026-11-28「おすすめの案から順次作って」。ブランチ `claude/p2-tourney-001`。

- **決め方**（「小学5年生だったらこうするだろう」・Grok の講評）: 友だちと「大会だ！」をやりたい → ボタン 1 つで 3 試合の大会。だれがだれに負けたかが公式になる・早く負けた子が待つ → 勝ちぬきの表はやめ、毎試合全員対戦のまま。ベルトがからかいの的 → 全員にメダル（いちばん多く 1 位の子だけ金）。保存しない。
- **変更ファイル**: `src/client/TourneyUI.luau`（新）・`SmashMatchService`（大会の数え方・メダル・ボタンの受付・SmashState に tourney）・`Remotes.Tourney`・`Main.client`・`Config.SMASH.TOURNEY`・SPEC FR-2C.19・feature_list。
- **人間が Studio Play で見る 5 項目**: (1) 2 人以上でリングの近くにいると右下に「大会」が出て、押すと「大会をはじめるよ」が出る (2) 2 人がモンコンを着けると上のまん中に「大会 1/3」 (3) 結果の画面で「もういちど」を押すと 2/3・3/3 と続く (4) 3 試合目のあと全員のむねにメダル（金は 1 人か同点の子）・だれの名前も出ない (5) 出直すとメダルが消える。
- **PASS**: luau-compile（構文）・`rojo build`・`check-kids-kanji.py`・`check-luau-brackets.py`・`test_guard.py`。**NOT RUN**: Studio Play・2〜4 人・スマホ実機。

## P2-TRIAL-001 チャレンジ戦 — Claude 2026-11-28

> 次のフェーズ案 J。オーナー 2026-11-28「おすすめの案から順次作って」。ブランチ `claude/p2-trial-001`。

- **決め方**（「小学5年生だったらこうするだろう」・ENGAGEMENT_PLAN）: 1 人のときにも「今日はこれをやろう」がほしい → 練習の板にチャレンジのボタン 1 つ。開かないもの・順番があるとやめたくなる → 全部はじめからえらべる。印は自分だけ（見せ比べにしない）。コーチのお題（技を当てる）と重ならないよう、「リングアウトのさせ方」の条件にした。
- **変更ファイル**: `SmashMatchService`（チャレンジの受付・当てた区分の記録・リングアウトの判定）・`SmashCombatService`（onRingout に必殺技の id を足す）・`PlayerData`（版 6・trials）・`TrainUI`（4 つ目のボタン・✓）・`Remotes` のコメント・`Config.SMASH.TRIAL`・SPEC FR-2C.20・feature_list。
- **人間が Studio Play で見る 5 項目**: (1) 1 人の練習で、れんしゅうの設定の板に「チャレンジ：なし」が出る (2) 押すたびに目標が変わり、目標の文が出る（とぶコーチではコーチがジャンプになる） (3) キックだけでコーチをリングアウトさせると「チャレンジクリア！」と ✓ (4) パンチを 1 回でも当ててからキックで出すとクリアしない (5) 横向きのスマホで、板の 4 つのボタンが上のまん中に 1 列で収まる。
- **保存**: PlayerData の版を 6 にして trials を足した。保存のある Play は `docs/PUBLISH_CHECKLIST.md` の保存先・テストアカウントの条件で。
- **PASS**: luau-compile（構文）・`rojo build`・`check-kids-kanji.py`・`check-luau-brackets.py`・`test_guard.py`。**NOT RUN**: Studio Play・スマホ実機。

## P2-WAVE-001 街のしかけ：百道の浜の波 — Claude 2026-11-28

> 次のフェーズ案 E（街のリングのしかけ）の 1 か所目。オーナー 2026-11-28「おすすめの案から順次作って」。ブランチ `claude/p2-wave-001`。

- **決め方**（「小学5年生だったらこうするだろう」・Grok の講評）: 浜に行ったら波がほしい・ジャンプでよけたい → 決まった間かくの波・ジャンプ中は押さない。床のせいで負けると友だちへの非難になる → 波では何も失わない（ふっとばされた回数に入らない）。大濠のボート・博多の山笠は、動く足場・道をふさぐ当たりの点検が重いので、子どもの反応を見てから次の候補に。
- **変更ファイル**: `src/server/TownWaves.luau`（新・場所と看板）・`src/client/TownWaves.luau`（新・波の見た目と自分の体を押す）・`FukuokaTown`・`Main.client`・`Config.FUKUOKA_TOWN.WAVES`・SPEC FR-2C.21・feature_list。
- **人間が Studio Play で見る 5 項目**: (1) 百道の浜の西のはしに看板があり、16 秒ごとに波が寄せて引く (2) 波の中に立っていると陸のほうへ押される (3) ジャンプするとよけられる (4) 街のモンコンを着けていても、波ではモンコンが外れない (5) ラリーのコートと写真の台のあたりで、波の見た目がおかしくないか。
- **PASS**: luau-compile（構文）・`rojo build`・`check-kids-kanji.py`・`check-luau-brackets.py`・`test_guard.py`。**NOT RUN**: Studio Play・2 人以上・スマホ実機。

## P2-RINGNAME-001 リングアウトの技の名前 — Claude 2026-11-28

> オーナー 2026-11-28「おすすめの案から順次作って。リングアウトのときは技の名前を出してよいです。11月24日の決まりは変更してよいです」。Grok の 1 回目の案（全員へ技の名前を 1 まい・数字やほめる文なし）。ブランチ `claude/p2-ringname-001`。

- **変更ファイル**: `src/client/RingName.luau`（新）・`SmashCombatService`（"ringoutPop" に技の id とジョブの id を足す）・`SmashHud`（RingName.show）・`Config.SMASH.RINGNAME`・FINISH のコメント・SPEC FR-2C.15・feature_list。
- **人間が Studio Play で見る 5 項目**: (1) コーチをリングの外へふっとばすと、その場所の上に「ハイキック！」などが 2 秒ほど出る (2) 2 人で、ふっとばされた子の画面にも出る (3) だれの名前も出ない (4) 必殺技でふっとばすと必殺技の名前が出る (5) 「光の演出：OFF」でも字は出て、クッションは出ない。
- **PASS**: luau-compile（構文）・`rojo build`・`check-kids-kanji.py`・`check-luau-brackets.py`・`test_guard.py`。**NOT RUN**: Studio Play・2〜4 人・スマホ実機。

## P2-EASY-001 かんたん操作（れんぞくボタン）— Claude 2026-11-28

> 次のフェーズ案 I。オーナー 2026-11-28「おすすめの案から順次作って」。今もパンチ・キックはそれぞれ続けて押すと順番に技が変わるので、パンチとキックをまたぐ並び（ワンツー → ミドル → ハイ）をボタン 1 つで出せるようにした。ブランチ `claude/p2-easy-001`。

- **決め方**（「小学5年生だったらこうするだろう」）: 初めての子・スマホの子が最初の 1 試合で「かっこいい連続技」を出せる形。ボタンをふやさず、3 つの場所を 1 つの横長ボタンにかえる（ガードのボタンと場所を取り合わない）。ほかの子には分からない（「かんたんの子」という印を作らない）。最初は OFF（今の遊び方を変えない）。
- **変更ファイル**: `Config.SMASH.EASY`・`Config.HELP_UI`（8 行目）・`ClientState`（easy）・`Hud`（遊び方の「かんたん：ON／OFF」）・`SmashHud`（れんぞくボタン）・`SmashCombatService`（easy の技はコンビに数えない）・`Remotes` のコメント・SPEC FR-2C.16・feature_list。
- **人間が Studio Play で見る 5 項目**: (1) 遊び方の「かんたん：OFF」を押すと ON になり、技のボタン 3 つが「れんぞく」1 つになる (2) 続けて押すとジャブ・ストレート・ミドル・ハイが順に出て、コーチに当たる (3) コンビの名前（ワンツー！など）が出ない (4) OFF にすると元の 3 つにもどる (5) スマホで、れんぞく・ガード・必殺のボタンが重ならない。
- **PASS**: luau-compile（構文）・`rojo build`・`check-kids-kanji.py`・`check-luau-brackets.py`・`test_guard.py`。**NOT RUN**: Studio Play・2〜4 人・スマホ実機。

## P2-CHEER-001 観戦席とおうえん — Claude 2026-11-28

> 次のフェーズ案 G。オーナー 2026-11-28「おすすめの案から順次作って」。先に負けた子も、試合の最後まで参加できるように。ブランチ `claude/p2-cheer-001`。

- **決め方**（「小学5年生だったらこうするだろう」・Grok の講評）: 特定の子を応援できると、えこひいき・からかいになる → リング全体だけ。ふっとんだ直後にもり上がると笑われたように感じる → リングアウトの直後 2.5 秒はふえない。連打で画面がうるさい → 1.5 秒に 1 回・上限 10。
- **変更ファイル**: `src/client/CheerUI.luau`（新）・`SmashMatchService`（おうえんの大きさ・受付・試合の切れ目で 0・SmashState に practice）・`Remotes.Cheer`・`SmashHud`（"cheer" を受ける）・`Main.client`・`Config.SMASH.CHEER`・SPEC FR-2C.17・feature_list。
- **人間が Studio Play で見る 5 項目**: (1) 2〜3 人の対戦で、ストック 0 になった子の右下に「おうえん」が出る (2) 押すとリングの上にきらきらが出て、押すほどふえ、しばらくするとへる (3) 戦っている子・練習中は出ない (4) リングアウトの直後に押しても、すぐにはふえない (5) スマホで「モンコンを着ける」ボタンと重ならない。
- **PASS**: luau-compile（構文）・`rojo build`・`check-kids-kanji.py`・`check-luau-brackets.py`・`test_guard.py`。**NOT RUN**: Studio Play・2〜4 人・スマホ実機。

## P2-RALLY-001 リングラリー（百道の浜のボール・退場なしの協力）— Claude 2026-11-28

> 次のフェーズ案 B。Grok の講評（特定の Roblox ゲームにそのまま見える・反応の遅い子が最初に退場する）を受けて、「退場なし・みんなで何回つなげるか」の協力に作り直した。オーナー 2026-11-28「おすすめの案から順次作って」。ブランチ `claude/p2-rally-001`。

- **決め方**（「小学5年生だったらこうするだろう」）: ジムのリングは試合とコーチの練習で使うので、試合の流れを変えないよう、街の百道の浜（ボール遊びが似合う広い砂浜）に置いた。モンコンが無くても遊べるよう、ジャンプして体でぶつかっても打てる（立っているだけでは打たない＝勝手に続かない）。モンコンの技でも打てる（間合いとタイミング＝ジムにつながる）。落としても退場しない。だれが落としたかは出さない。
- **変更ファイル**: `src/server/TownRally.luau`（新・コートと看板）・`src/server/RallyService.luau`（新・ボールの動き・打つ・回数）・`src/client/RallyUI.luau`（新・回数の字）・`SmashCombatService`（技をふったときの知らせ onSwing）・`FukuokaTown`・`Main.server`・`Main.client`・`Config.SMASH.RALLY`・SPEC FR-2C.18・feature_list。
- **人間が Studio Play で見る 5 項目**: (1) 百道の浜（写真の台の東）に輪とボールと看板がある (2) ジャンプしてボールにぶつかると飛び、立っているだけでは打たない (3) 2 人で、ボールが相手の頭の上に飛び、相手がジャンプで返すと「ラリー 1 回！」とふえる (4) 落ちると「おしい！ ◯回つづいたよ」が出て、ボールがまん中にもどる (5) 街のモンコンの技でも打てる。輪・看板がヤシ・パラソル・写真の台と重ならないか。
- **PASS**: luau-compile（構文）・`rojo build`・`check-kids-kanji.py`・`check-luau-brackets.py`・`test_guard.py`。**NOT RUN**: Studio Play・2〜4 人・スマホ実機（置き場所は Config の数字だけで決めた。見て重なるなら `RALLY.SPOT` を動かす）。

## P2-FALL-001 コミカルなふっとび（クッションとけむり）— Claude 2026-11-28

> 次のフェーズの提案書（Claude Doc・2026-11-28）の案 F。オーナー 2026-11-28 10:41 JST「おすすめで進めてください」。Grok の講評 2 回（伏せた要約）で「地区の色は使わない」「空へ回って飛ぶ形は有名作の場外演出に似る」となり、マットにぽよんの形にした。ブランチ `claude/p2-fall-001`。

- **変更ファイル**: `src/client/FallFx.luau`（新）・`src/client/SmashHud.luau`（"ringoutPop" を受ける）・`src/server/SmashCombatService.luau`（リングアウトした場所を全員に送る）・`Config.SMASH.FALLFX`・SPEC FR-2C.11・feature_list。
- **人間が Studio Play で見る 5 項目**: (1) コーチ練習でコーチをリングの外へふっとばすと、リングのすぐ外にクッションがぽよんと出て、白いけむりが出て、すぐ消える (2) 自分がリングアウトしたときも、出た場所に同じものが出る（自分の音は今までどおり） (3) クッションは歩いても当たらない (4) 「遊び方」の「光の演出：OFF」で出ない (5) スマホで重くならない。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`・`luau-compile`（構文）。クラウドの Linux で実行。
- **NOT RUN**: Studio Play・2〜4 人・スマホ実機（クラウドに Studio が無い）。

## P2-TRAIN-001 れんしゅうの設定（コーチの動き・ゲージ・とどく円）— Claude 2026-11-28

> 次のフェーズの提案書（Claude Doc・2026-11-28）の案 C。オーナー 2026-11-28 10:41 JST「おすすめで進めてください」。Grok の講評どおり、初めは「立つ・低いゲージ」、円は「ゲームの中で当たる所」と書いた。ブランチ `claude/p2-train-001`。

- **変更ファイル**: `src/client/TrainUI.luau`（新）・`src/client/SmashHud.luau`（"train" を受ける）・`src/client/Main.client.luau`・`src/server/SmashMatchService.luau`（設定・コーチの歩く／とぶ・TrainSet）・`src/server/SmashCombatService.luau`（setCoachGauge）・`src/shared/Remotes.luau`（TrainSet）・`Config.SMASH.TRAIN`・SPEC FR-2C.12・feature_list。
- **人間が Studio Play で見る 5 項目**: (1) 1 人でモンコンを着けてコーチと練習すると、右に「れんしゅうの設定」が出る (2) 「コーチ：歩く」でコーチが北と南へ行き来し、「ジャンプ」でときどきとぶ（リングから出ない） (3) 「コーチのゲージ：100%」でハイキックを当てると遠くへ飛び、リングアウトして立ち直っても 100% のまま (4) 「とどく円：ON」で足もとに 3 つの輪がついてくる (5) 2 人目が来て対戦になると板が消える・スマホで技のボタンと重ならない。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`・`luau-compile`（構文）。クラウドの Linux で実行。
- **NOT RUN**: Studio Play・スマホ実機（クラウドに Studio が無い）。

## P2-BOW-001 試合の作法（始まりのグローブタッチ・終わりの礼）— Claude 2026-11-28

> 次のフェーズの提案書（Claude Doc・2026-11-28）の案 D。オーナー 2026-11-28 10:41 JST「おすすめで進めてください」。Grok の講評どおり、勝った子だけのポーズは入れず、全員の作法だけにした。ブランチ `claude/p2-bow-001`。

- **変更ファイル**: `src/server/SmashMatchService.luau`（始まりと終わりに動きを出す）・`src/client/CombatMotionSpecs.luau`（gloveTouch の動き）・`src/shared/CombatMotionConfig.luau`（CEREMONY）・`scripts/gen-animation-models.py`（アップロード用の一覧に gloveTouch）・`Config.SMASH.CEREMONY`・SPEC FR-2C.13・feature_list。
- **人間が Studio Play で見る 5 項目**: (1) Local Server 2 人で試合が始まると、2 人ともリングの中心を向いてグローブタッチ (2) その間も技が出せる・タイマーは今までどおり (3) 試合が終わると、結果の画面と同時に 2 人とも礼 (4) コーチとの練習では出ない (5) 観戦席の子は礼をしない。
- **残り**: gloveTouch の動きのアップロード（`python scripts/gen-animation-models.py` → Studio MCP でアップロード → `CombatMotionConfig.ANIMATION_IDS.gloveTouch`）。オーナーの承認が要るので、この PR ではしていない。アップロードまでは公開環境で動かない（礼はアップロードずみなので動く）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`・`luau-compile`（構文）。クラウドの Linux で実行。
- **NOT RUN**: Studio Play・Local Server 2 人（クラウドに Studio が無い）。

## P2-GUARD-001 守り（ガード）とコーチの 1 行 — Claude 2026-11-28

> 次のフェーズ案 A（人気格闘ゲームの「守り」の仕組みだけを取り入れ、名前・見た目はオリジナル。Grok の講評で「有名な丸いシールドに似る」と言われたので、本物のキックボクシングの両手を上げるガードにした）。オーナー 2026-11-28「守りもおすすめで進めて」。ブランチ `claude/p2-guard-001`。

- **決め方**（オーナーの「小学5年生だったらこうするだろうを推測して」）: 止めた技はゲージが増えない（当たっていないと数える）／ハイキックだけがガードをはじく（見て分かる 1 つの決まり。かくれた耐久の数字は 5 年生には分かりにくい）／後ろからは当たる（ずっとガードしているだけでは勝てない）／リングアウトした子に、出直したあとだけコーチが技の名前を 1 行で教える（くやしい直後ではなく、落ち着いてから）。
- **変更ファイル**: `Config.SMASH.GUARD`・`Config.HELP_UI`（遊び方に 1 行）・`Remotes.Guard`・`SmashCombatService`（ガードの状態・正面の判定・止めた技・はじく・とける場面・コーチの 1 行・入力の受付と回数の制限）・`src/client/GuardFx.luau`（新・体のふち・止めた光・「ガード！」）・`SmashHud`（ガードのボタン・キー G・知らせの受け取り）・`Main.client`・SPEC FR-2C.14・feature_list。
- **人間が Studio Play で見る 5 項目**: (1) モンコンを着けると技のボタンの上の左に「ガード」が出て、おしている間だけ体のふちが青くなり歩きがおそくなる (2) コーチ・相手の前からのパンチ・前げりが止まり（ゲージが増えない）、後ろからは当たる (3) ハイキックを受けるとガードがはじかれ、少しの間ガードできない (4) リングアウトして出直すと、少しあとにコーチの 1 行が出る (5) スマホでガードのボタンがほかのボタン・必殺の帯と重ならず、指をずらすととける。
- **PASS**: luau-compile（構文）・`rojo build`・`check-kids-kanji.py`・`check-luau-brackets.py`・`test_guard.py`。**NOT RUN**: Studio Play・2〜4 人・スマホ実機。
- **注**: 新しい動き（両手を上げる形）は作っていない（アップロードがいるため）。ガード中の見た目は体のふちの青い線。

## TOWN-009 百道（ヤシ・板の道・海の上の建物・夜の月の光。place r218）— Claude 2026-11-26

> 実物: シーサイドももちは、長い砂浜とヤシ・浜のうしろの木の板の道・海の上に建つ建物（浜から木の道でわたる）。今のゲームは、砂の帯にヤシ 5 本とパラソル 5 本で、砂がほとんど空いて平らだった。ブランチ `claude/town-009-momochi`（大濠の `claude/town-009-ohori` の上に積んだ）。

- **Grok の講評**（伏せた要約・仮説）: 同じヤシが同じ間かくだとコピーに見える／平らな砂は同じ動きのけんかになる → まん中は空け、はしに足場／試合のないバレーのネットは「できる」と思わせてがっかりさせる（入れない）／海の上の道は 2 人ぶんの幅・低い柵・浅い水・浜へもどる出口を 1 つ／夜は海に月の光の帯（中洲のだいだいと見分ける）。
- **やったこと**:
  - くり返し部品に 2 種類（`build_town_props.py`）: 少し曲がったヤシ（葉は一年中緑・幹だけぶつかる `^Prop_palm_b$`）・夜の海の月の光の帯（`Night_` だけ・`NightColor` 青白）。
  - 置く場所（`gen_props.py momochi`）: ヤシ 9（浜のうしろの板の道ぞい・向きと大きさを 1 本ずつ変えた）・月の光 2。
  - コードの部品（`FukuokaAreas.momochiSeaside`・keep・アップロードなし）: 浜のうしろの板の道（見た目だけ）・ねいす 5（パラソルのとなり・見た目だけ）・海の上の建物（浜から幅 4 の木の道 → 台 16×6.4・白い壁と青い屋根の建物と小さな塔・名前とロゴなし）。台と木の道は上を歩ける。まわりに低い柵（当たりは見えない箱 高さ 1.0・ジャンプでこえられる・見た目は手すり 2 本と柱）。出口は浜へもどる木の道 1 つ。
  - 柵を最初は白い板（高さ 1.0）にしたら壁に見えたので、手すりと柱に変えた。
- **種類の上限**: くり返し部品の種類は 16/16（上限いっぱい）。ねいすと海の上の建物は、種類を使わないようにコードの部品で作った。上限を 24 に上げる案はオーナーの返事待ち。
- **重さ**: くり返し部品 置く数 206 → 217（上限 800）・置いた三角形 40,514 → 42,202（上限 60,000）。まとめたメッシュは変えていない。画像なし。コードの部品 +約 70（柵の柱をふくむ）。
- **アップロード**（Approved）: くり返し部品 v6 `138005848520271`。
- **place**: r218 として保存（公開はしていない・名前には触っていない）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Blender: ヤシを前とななめから見た。Studio（Edit・一時的に組み立てて撮影し削除・秋）: `diorama_cameras.json` の百道の 2 つのカメラ・海の上の建物（昼）・浜から海（夜 20:30）。
- **NOT RUN**: Play（木の道と台を歩く・柵をこえる・海に落ちて上がる）・スマホ実機。
- **Codex（PR #80・1d0c830）P2**: 曲がったヤシは葉と幹が 1 つのメッシュで、`PROPS.SOLID` に入れると Box の当たりが葉の幅まで広がり、板の道に見えない壁ができる。→ ヤシを `SOLID` から外した（見た目だけ）。Blender につながらなかったので、葉を別のメッシュに分けるのは見送った（分ければ幹だけぶつけられる）。
## P2-JOB-001 ジョブチェンジと必殺技 — Claude 2026-11-26

> オーナーの依頼「FF5を模倣してジョブチェンジによってそれぞれの必殺技を使えるようにして」。仕組み（ジョブで必殺技が変わる）だけを取り入れ、名前・技・見た目・音はオリジナル。ブランチ `claude/p2-job-001`。設計 `docs/phase2/JOB_CHANGE_DESIGN.md`。

- **変更ファイル**: `src/shared/JobBook.luau`（新）・`src/server/JobService.luau`（新）・`src/client/JobUI.luau`（新）・`SmashCombatService`（必殺ゲージ・"special"・連続の発と中断）・`PlayerData`（版 5・job）・`StreetFightService`（着け外しでゲージ 0）・`SmashHud`（4 つ目のボタン・V）・`FinishFlash`（必殺技の名前・光の玉）・`Config.SMASH.JOB`・`Remotes.SetJob`・SPEC FR-2C.10 と FR-2C.6 の注・feature_list。
- **人間が Studio Play で見る 5 項目**: (1) 右上の「ジョブ」で 4 まいのカードが出て、押すとジョブが変わる（モンコン中は変えられない） (2) コーチ練習でジョブに合った技を当てると点（●）がたまり、満タンで技のボタンの上に「必殺 OK！」が出て、押すと必殺技の名前が出て、技の並びが自動で出る (3) 必殺技の途中でふっとばされると止まる (4) 入り直してもジョブが残る (5) スマホで「必殺 OK！」のボタンが押せて、ジャンプボタン・技のボタンと重ならない。
- **講評**: Grok（伏せた要約）と Codex（設計レビュー・P0 なし・P1 4 つ）。直した内容は設計書の 12 章。Codex のランチャーは ID の書式（最初の区切りは英字だけ）で P2-JOB-001 を受け付けないので、ラベルを PHASE-2-JOB-001 にして Attempt 1 で動かした。
- **PASS**: check-kids-kanji.py・check-luau-brackets.py・luau-compile（構文）。**NOT RUN**: rojo build（CI）・Studio Play・2〜4 人・スマホ実機。

## TOWN-009 大濠（柳・ボート・桟橋・ジョギングのコース。place r215）— Claude 2026-11-26

> 実物: 大濠公園は、大きな池のまん中を島と橋がつなぎ、島の 1 つに柳がならぶ。水上に赤い六角のあずまや（浮見堂）・スワンのボート・池をまわる 1 周約 2 km のジョギングのコース。今のゲームは、四角い水色の池・白っぽい散歩道・同じ丸い芝生の島 3 つで、平らで空いて見えた。ブランチ `claude/town-009-ohori`。

- **Grok の講評**（伏せた要約・仮説）: 水色一色の四角い池は水たまりに見える／島が同じ丸い芝生だと景色が変わらない／止まったボートは「さわれるのか」まよう・乗れそうに見せすぎない／柳は少ない板でたらす／戦う岸に当たりを置かない（幹だけ）／「大濠」と分かるのは、水上の赤い六角のあずまやと島と橋がいっしょに見えること。
- **やったこと**:
  - くり返し部品に 2 種類を足した（`build_town_props.py`）: 柳（幹＋たれた枝 24 本の帯。葉は `Season_Willow_*` で、柳の季節の色 `Config.WORLD_CLOCK.SEASON_TINTS.*.Willow`＝春は若葉・夏は緑・秋は黄色・冬はかれた色）・手こぎのボート（長さ 4.5・水面にうかぶ高さ）。
  - 置く場所（`gen_props.py ohori`）: 柳 12（まん中の島の西がわに 2 本＝柳の島・池のまわりの散歩道の外がわに 10 本）・ボート 5（桟橋の両わきに 2・池に 3）。柳の幹だけぶつかる（`PROPS.SOLID` に `^Prop_willow$`）。
  - 桟橋（`FukuokaAreas.ohoriMomochi`・コードの部品・上を歩ける）: 北の岸から池へ 7.5 studs・板の材質・杭 6 本。貸しボートの場所は Web で確かめきれなかったので、北の岸は仮。
  - ジョギングのコース（`TownScenery`・`Config.FUKUOKA_TOWN.SCENERY.JOG`）: 散歩道の 4 辺に赤茶色の板と白い線（見た目だけ・8 部品）。
  - 柳の葉を最初はもみじの色（`Season_Maple`）にしたら、秋に赤くなった。`Season_Willow` に分けて作り直した（v4 `111164533611432` は使わない）。
- **重さ**: くり返し部品 種類 12 → 14（上限 16）・置く数 189 → 206（上限 800）・置いた三角形 35,559 → 40,514（上限 60,000）。まとめたメッシュは変えていない（108,176）。画像なし。コードの部品 +14（桟橋 7・コース 8 ほか）。
- **残りの種類**: あと 2 種類で上限 16。百道と太宰府で足りなくなる見こみ（その前にオーナーに相談する）。
- **アップロード**（Approved）: くり返し部品 v5 `109489671397442`。
- **place**: r215 として保存（公開はしていない・名前には触っていない）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Blender: 柳とボートを前とななめから見た。Studio（Edit・一時的に組み立てて撮影し削除・今の日付＝秋の昼）: `diorama_cameras.json` の大濠の 2 つのカメラ・桟橋の近く。
- **NOT RUN**: Play（桟橋を歩く・柳の幹にぶつかる）・スマホ実機。池の形（四角）は変えていない（陸の穴の形を変えると当たりも変わるため）。ボートは動かない。

## TOWN-009 中洲（川ぞいの屋台の列。place r211）— Claude 2026-11-26

> 実物: 中洲の屋台は那珂川ぞいの岸（春吉橋の北側に老舗）と、その南の清流公園に集まる（九州ウォーカーの記事・福岡市の発表で確かめた。細かい区画までは確かめられなかった）。ゲームでは「南の橋（z 38）と北の橋（z 104）の間の、川の東の岸に一列」とした。ブランチ `claude/town-009-nakasu`。

- **Grok の講評**（`scripts/run-grok-critique.ps1`・伏せた要約・答えは仮説）: 9 台が固い壁になると、追いかけっこで川岸に入ったときに引っかかる → 3 台と 5 台に分けて間を空ける／台はひざくらいの高さだけ固く、ジャンプでこえられる／昼も置き、灯りは夕方から／夜は湯気や木の板で、天神・博多と見分けをつける。
- **やったこと**:
  - くり返し部品に 4 種類を足した（`build_town_props.py`）: 屋台 2 種（赤い屋根・青い屋根。台・柱・屋根・なべ・いす 3・車輪・ちょうちん）・川ぞいの手すり（長さ 2）・夜の川面の灯りのすじ（`Night_` だけ）。屋根の下のはしは 5.0（頭にかからない）。屋台の夜の灯りは `Night_Prop_<種類>`（台のおく）と `Night_Lantern_Prop_<種類>`（ちょうちん）。
  - 置く場所（`gen_props.py nakasu`）: 屋台 8 台（z 47・53.5・60 の 3 台と、z 70〜96 の 5 台。間は 2.5 studs、まん中に約 5 studs の空き）・手すり 29（x −62.25・z 43〜99）・川面のすじ 8。屋台の前（いす）は陸の側、うしろは川。
  - 当たりとのれん（`FukuokaAreas.nakasuYatai`・同じ表を読む）: 台の箱（高さ 1.4）と、のれんの字（ラーメン・おでん・やきとり・ぎょうざ。店の名前なし）。くり返し部品を出さない設定のときは、前の 2 台にもどる。
  - 夜: 部品の属性 `NightColor`（`build_town_props.luau` が付ける・`WorldClockService` がその色で光らせる）。ちょうちん＝赤・台のおく＝暗いだいだい・川面＝だいだい。窓と同じ明るい色だと白く飛んだので、Studio の夜の画面で色を決めた。ちょうちんの光（PointLight）を 4 つ足した（`Config.WORLD_CLOCK.LANTERNS`・広場の 3 つと合わせて 7）。
  - 博多のメッシュから、古い屋台 2 台を外した（`build_fukuoka_town.py`）。
- **重さ**: くり返し部品 種類 8 → 12（上限 16）・置く数 144 → 189（上限 800）・置いた三角形 30,403 → 35,559（上限 60,000）。まとめたメッシュ 21・三角形 108,982 → **108,176**（上限 110,000）。画像は増やしていない。
- **アップロード**（Approved）: くり返し部品 v3 `135931484102943`・博多 v10 `89673021788751`。
- **place**: r211 として保存（公開はしていない・名前には触っていない）。
- **当たり（中洲の岸だけ・x −67.5〜−62.5・z 41〜100・1 stud の格子・横のレイ 6 studs）**: 床から 1 の高さ: 見た目に入りこめる 6.5%・見えない壁 1.8%。床から 3: 6.9%・1.8%。入りこめるのは屋台の柱・いす・ちょうちんと手すり（見た目だけ）。街全体の点検（`check_town_collision.luau`）は、まとめたメッシュの分解に時間がかかるので回していない。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Blender: 屋台を前・ななめ・うしろから見た。Studio（Edit・一時的に組み立てて撮影し削除・今の日付＝秋）: `diorama_cameras.json` の中洲の 2 つのカメラ（前後）・陸の側から屋台の列（昼と夜 20:30）。夜は `Config.WORLD_CLOCK.FORCE` を一時的に night にして撮った。
- **NOT RUN**: Play（屋台の間を通る・台に飛びのる）・スマホ実機。湯気（Grok の案）はまだ入れていない。
- **Codex（PR #78・39b3914）P2**: くり返し部品を出さない設定のとき、前の 2 台は当たりとのれんだけになり、見た目が出ない（博多のメッシュからも外したため）。→ `yatai(..., keepLook)` で、その設定のときは台・屋根・柱・ちょうちんも Luau の部品で見せるようにした。Studio（Edit・一時的に組み立てて消した）で、`PROPS.ENABLED = false` のとき中洲の屋台の部品 12 個がすべて見えること、`true` のとき当たりの台 8（透明）とのれん 8 だけになることを確かめた。
- **Codex（30201d7）P2**: 街のメッシュを使わない（`USE_MESHES = false`）・メッシュが無いときは、くり返し部品が置かれないのに 8 台の当たりとのれんだけになっていた。→ `nakasuYatai` の条件に `K.meshMode` を足し、そのときも前の 2 台へ。Studio で `USE_MESHES = false` のとき前の 2 台の部品 12 個が見えることを確かめた。

## TOWN-009 博多 3（駅ビルの屋上の庭。place r204）— Claude 2026-11-26

> Grok の講評（仮説）「博多は、いつも見える大きな駅の屋根」。実物の駅ビルの屋上には、花と緑の広場・小さな電車・展望テラス・鉄道の神社がある（観光の案内のページで確かめた。設計の資料ではない）。これをもとに、上から見たとき「博多駅の屋根」と分かる目印にした。

- **やったこと**: `build_fukuoka_town.py` の `station_roof_garden`。駅ビルの屋上（国土交通省 PLATEAU の屋根の高さ 15.06・L 字の形）に、芝と小道・花だん 5 列・木 4 本・細長い輪の線路（平たい帯）と 3 両の小さな電車・展望テラスの手すり・小さな鳥居。名前・ロゴ・字なし。博多のメッシュの 2 つ目のかたまりに、区切りなしで足した。
- **駅前広場**: 実物の形（ガラスの屋根など）を確かめられる資料が見つからなかったので、今回は作っていない（推測で作らない）。
- **重さ**: まとめたメッシュ 21・三角形 106,660 → **108,982**（上限 110,000）。最初の案（木 7 本・棒の線路）は 110,456 で上限をこえたので、木を 4 本にし、線路を平たい帯にした。
- **アップロード**（Approved）: 博多 `77685691525386`（v9）。
- **place**: 博多を入れかえ、r204 として保存（公開はしていない・名前には触っていない）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Blender: 屋上を上から見た。Studio（Edit・一時的に組み立てて撮影し削除・今の日付）: 屋上の前後と、博多の上からのカメラ。
- **NOT RUN**: Play・スマホ実機。屋上には上がれない（当たりは前のまま）。

## TOWN-009 博多 2（くり返し部品 52 個）— Claude 2026-11-26

> 天神と同じ決まりで、博多の駅前の道ぞいにくり返し部品を置いた。ブランチ `claude/town-009-hakata`。

- **やったこと**: `assets/blender/gen_props.py` を地区ごとに使えるようにした（`district(area, plateau_file)`・地区ごとに決まった乱数の種）。博多: 木 19・ガードレール 15・マンホール 3・自販機 4・自転車 9・バス停 2（52 個）。`src/shared/Config.luau` の `FUKUOKA_TOWN.PROPS.AREAS` に hakata。天神の並びは前と同じ（表の差なし）。
- **重さ**: くり返し部品の置いた三角形 19,700 → 30,403（上限 60,000）・置く数 144（上限 800）。部品の形は天神と同じなので、アップロードなし。まとめたメッシュは変わらず。
- **季節**: 今の日付（11 月）で組み立てると、木の葉は秋の色になることを Studio で確かめた（撮影のために季節を固定していない画面）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Studio（Edit・一時的に組み立てて撮影し削除）: 部品 144 個・博多の大通りの画面・天神の目の高さの画面（どちらも秋）。
- **NOT RUN**: Play・スマホ実機。
- **次**: 博多の駅の正面と駅前広場（形を調べてから）。

## TOWN-009 博多 1（駅前の道。place r202）— Claude 2026-11-26

> 天神と同じ道具で、博多の駅前の道を作り直した。ブランチ `claude/town-009-hakata`（天神の PR #76 の上に重ねた）。

- **やったこと**:
  - `gen_streets.py`: 博多の横断歩道（大通り（南北・x ≒ -110）と東西の通り（z ≒ 118）の T 字路の 3 方向と、駅前の広い交差点の北の入口）・`NO_DASH`（駅前の広い交差点には中央の点線を引かない）・`junction_boxes`（横断歩道を交差点ごとにまとめる。交差点が 2 つあっても、間の道の点線や街灯を消さない）・`SIGN_AREAS`（1 階の看板の帯は天神だけ。講評の「字の無い看板の列をまねしない」）。結果は `assets/design/streets_hakata.json`。
  - `build_fukuoka_town.py`: `STREET_FILES` に博多。博多のメッシュの最後に街灯 15・信号 7（区切りなし）。
  - `assets/studio/build_fukuoka_town.luau`: 地面と博多の番号。
- **変えていないもの**: 当たり・`src/`・駅の建物と駅前の広場（次の段階）・天神の道の表（`streets_tenjin.json` は前のまま）。
- **アップロード**（Approved）: 地面 `87589817464291`・博多 `80452260097030`。
- **place**: 地面と博多を入れかえ、r202 として保存（公開はしていない・名前には触っていない）。
- **重さ**: まとめたメッシュ 21 のまま・三角形 103,655 → 106,660（上限 110,000。**残り 3,340**。このあとの地区は、くり返し部品と、今ある形の置きかえで進める）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Studio（Edit・一時的に組み立てて撮影し削除）: `diorama_cameras.json` の博多の 2 つのカメラと、大通りを南から見た画面を前後で撮影。
- **NOT RUN**: Play・スマホ実機。
- **次**: 博多 2（Grok の講評「博多は、いつも見える大きな駅の屋根」: 駅の正面と駅前の広場）。

## TOWN-009 天神の画面（昼と夜）と、木の葉が白い問題の手直し（place r201）— Claude 2026-11-26

> オーナーが Studio を開き直した（2026-11-26 09:47 JST）あと、天神の画面を昼と夜で撮った。

- **見つけたこと**: くり返し部品の木の葉が、ゲームの中で白く見えた。木の葉に街の質感の画像（`TextureID`）を貼っていたので、`MeshPart.Color`（季節の色）がかからなかった。→ `assets/studio/build_town_props.luau` で、`Season_*` には画像を貼らないようにした（街の季節の木と同じ）。Studio のテンプレートも直し、緑になったことを撮影で確かめた。
- **PASS**: Studio（Edit・一時的に組み立てて撮影し削除）: 昼（春）の天神の 2 つのカメラ・東西の通り。夜（20:30）の天神の 2 つのカメラ・東西の通り（1 階の看板の帯が光る）。
- **place**: `Assets.TownProps` を手直しし、r201 として保存（公開はしていない・名前には触っていない）。
- **NOT RUN**: Play・スマホ実機。

## TOWN-009 天神 Codex の指摘 2 つ（P2）の手直しと、木の葉を頭より上に（place r200）— Claude 2026-11-26

> PR #76 の Codex のレビュー（`789db8a`）の P2 が 2 つ。どちらも正しい指摘だったので直した。

- **P2-1「並木の置き換え時に旧 TreeTrunk の当たりも取り除く」**: Blender の見た目から旧並木を外しても、`FukuokaAreas.tenjin` が旧座標の木を作り続け、見た目の街では見えない幹の当たりだけが残っていた（例: 街の座標 (7.5, 138)）。→ 見た目の街（`K.meshMode`）で、くり返し部品が天神に木を置くとき（`Config.FUKUOKA_TOWN.PROPS` の `ENABLED` と `AREAS` に tenjin）は、旧並木を作らない。当たりは TownProps の木の幹に一本化した。乱数は使っていないので、ほかの地区の並びは変わらない。Studio で、天神の当たりの幹は公園の 4 本だけになったことを確かめた。
- **P2-2「衝突計測の対象に Visual.Props の SOLID 部品も含める」**: `check_town_collision.luau` が `Visual` 全体を当たりから外していたので、ぶつかる自販機・バス停・幹まで「入りこめる」と数えていた。→ 当たりの部品を、見た目の `CanQuery` を変える前に、`Visual` の中のぶつかる部品もふくめて集めるようにした。
- **あわせて直したこと**: 当たりの点検で、木の葉（高さ 1.4 から）が胸の高さで「入りこめる」所をふやしていた。→ 木の葉の下のはしを高さ約 4.9（キャラクターの頭の上）に上げた（`build_town_props.py`・木の高さ 6.2〜7.7）。
- **当たりの点検**（天神・横のレイ・ぶつかる部品を当たりに入れた正しい数え方）: 床から 3 studs で、見た目に入りこめる **1.0%**（天神 2 のあと 1.6%・木の葉を上げる前 2.8%）・床から 1 stud で 0.7%・見えない壁 2.1%。
- **アップロード**（Approved）: くり返し部品 `116694381262400`（v2）。
- **place**: `Assets.TownProps` を作り直し、r200 として保存（公開はしていない・名前には触っていない）。
- **重さ**: くり返し部品の置いた三角形 19,084 → 19,700（上限 60,000）。まとめたメッシュ 21・三角形 103,655 は変わらず。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Studio（Edit）: 部品 92 個・ぶつかる部品 47（自販機 5・バス停 3・幹 39）・天神の旧並木の幹なし・当たりの点検。
- **NOT RUN**: 画面（Studio の撮影が止まっている）・Play・スマホ実機。

## TOWN-009 天神 4（看板の帯を夜に光らせる。place r198）— Claude 2026-11-26

> Grok の講評（天神・仮説）の「夜は、看板と自販機を夜だけ光らせるのが安くて効く」のうち、看板を先にした。

- **やったこと**: `build_fukuoka_town.py` の `shop_sign` で、1 階の看板の帯の中の明るい帯と同じ形の板を、夜の窓の重ね板（`NIGHT_ACC`・`Night_Windows_1`）にも 0.02 前へ足した。昼は見えず（Transparency 1）、夕方と夜だけ `WorldClockService` が Neon の色（`Config.WORLD_CLOCK.PHASES` の `NIGHT_WINDOWS`）で光らせる。新しいメッシュも光源も足していない。
- **まだのこと**: 自販機の正面の灯り（くり返し部品は夜の重ね板に入らないので、別のやり方が要る）・信号の色。
- **アップロード**（Approved）: 夜の重ね板 `126188634468879`（v2）。
- **place**: 夜のメッシュを入れかえ、r198 として保存（公開はしていない・名前には触っていない）。
- **重さ**: まとめたメッシュ 21 のまま・三角形 103,391 → 103,655（夜の重ね板 1,080 → 1,344）・画像は増やしていない。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Studio（Edit）: 夜の重ね板の大きさと位置が前と同じ。
- **NOT RUN**: 夜の画面（Studio の撮影が止まっている）・Play・スマホ実機。

## TOWN-009 天神 3（くり返し部品 92 個。place r197）— Claude 2026-11-26

> 計画 §3（オーナー 07:56 JST「おすすめで進めて」）のくり返し部品の物差しで、天神に小物を置いた。ブランチ `claude/town-009-tenjin`（PR #76）。

- **やったこと**:
  - `assets/blender/build_town_props.py`（新規）: 部品 8 種（木 3 種・自販機・自転車・バス停・ガードレール・マンホール）を作って `assets/meshes/town/town_props.fbx` に書き出す。木の葉は別のメッシュ（`Season_Maple_Prop_*`・白に近い色）にして、WorldClockService が季節の色をかける。三角形は 1 種類 24〜403（上限 500）。`assets/design/town_props_meta.json` に種類ごとの三角形の数。
  - `assets/blender/gen_props.py`（新規）: 置く場所を `src/shared/TownPropsLayout.json` に書く。Grok の講評（計画 §6・仮説）を受けて、戦う所（車道・交差点）には置かない／自販機と自転車は建物のかべぎわへ（自転車は細い歩道に合わせて、かべに沿って一列）／ガードレールは横断歩道の近くだけ（前の案の 111 本 → 20 本）。キャラクターがさわる物は、キャラクターに合う大きさ（自販機 1.35 倍・自転車 1.6 倍など）。**置いた三角形の合計 19,084**（上限 60,000）・置く数 92（上限 800）・種類 8（上限 16）を、書くときに確かめる。
  - `assets/studio/build_town_props.luau`（新規）: `ReplicatedStorage.Assets.TownProps`（種類ごとの Model・基準点 = 足もとのまん中・`RenderFidelity = Automatic`）を組み立てる。
  - `src/server/TownProps.luau`（新規）・`src/server/FukuokaTown.luau`・`src/shared/Config.luau`（`FUKUOKA_TOWN.PROPS`）: 実行時に表の場所へ置く（`Visual.Props` の中）。`PROPS.ENABLED = false` で出さない（スマホで重いときに、まずここを切る）。
  - **当たり**: Grok の講評の案 C（大通りと交差点は通れるまま、歩道の自販機・バス停・木の幹だけぶつける）を `PROPS.SOLID` にした。当たりの形は Box。
  - `assets/blender/build_fukuoka_town.py`: 天神のメッシュから大通りの並木を外した（くり返し部品の木に置きかえ）。
  - `assets/studio/check_town_collision.luau`: Codex の指摘（PR #75）どおり、床から 1 stud の横のレイと、数えなかったメッシュの数を足した（くり返し部品は `Visual` の中なので数に入る）。
- **当たりの点検**（天神・横のレイ 6,568 本・くり返し部品をすべて当たりなしと見なして測った値）: 床から 3 studs で、見た目に入りこめる 103 → 184（1.6% → 2.8%）・床から 1 stud で 18 → 89（0.3% → 1.4%）。このあと自販機・バス停・木の幹をぶつかるようにしたので、実際の入りこめる所はこれより少ない（ぶつかる部品を入れた測り直しは、まだしていない）。
- **アップロード**（Approved）: くり返し部品 `88634142467144`・天神 `76700541655244`（v10）。
- **place**: `Assets.TownProps` を足し、天神を入れかえ、r197 として保存（公開はしていない・名前には触っていない）。
- **重さ**: まとめたメッシュ 21 のまま・三角形 105,233 → 103,391（並木を外したぶん）・くり返し部品の置いた三角形 19,084／60,000・画像は増やしていない。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Studio（Edit・一時的に組み立てて削除）: 部品 92 個が置かれる・木の葉に春の色がつく・当たりの点検。
- **NOT RUN**: **天神 3 の画面**（Studio の撮影が、また何も撮れずに時間切れになった。前と同じ症状で、Studio の開き直しが要る見こみ）・Play（歩道を歩く・ぶつかる部品）・スマホ実機。
- **Grok の講評（天神・仮説）**: 字の無い看板は色のしまに見える／信号と横断歩道だけだと「車を待つの？」と迷う／同じ木が続くと同じ場所に見える／スマホでは白線やマンホールはほぼ見えない／つき出す看板がカメラの前にかぶさることがある。夜は、窓を 2〜3 色で光らせる・看板と自販機を夜だけ光らせる・信号の色を変える、が安い。博多では、字の無い看板の列・飾りのある戦う道・すけた屋根の広がり・天神と同じ木と色のくり返しをまねしない。
- **次**: Studio を開き直して天神の画面を撮る → 夜の看板と自販機の灯り（安い案）を試す → 博多へ。

## TOWN-009 天神 2（1 階の看板の帯・屋根のある商店街・信号と街灯を頭より上に。place r194）— Claude 2026-11-26

> Grok の講評（計画 PR #75 §6・仮説）「天神だと 3 秒で分かるのは、ガラスのビルのかたまり・1 階のカラフルな看板・屋根のある商店街」を受けて、くり返し部品より先にした。ブランチ `claude/town-009-tenjin`（PR #76）。

- **やったこと**:
  - `gen_streets.py`: `shop_signs`（建物のかべ＝道路の面のふちのうち、車道か商店街に近い所に、色の板の位置。範囲の切り口とかどは外す・160 枚）と `arcade`（大通りの東の、歩行者だけの通りの中心の線。PLATEAU の道路の面のボロノイの中心の線から取った点を、手で `ARCADES` に置いた）。
  - `build_fukuoka_town.py`: `shop_sign`（1 階の上の横長の帯・高さ 2.0〜2.65・中に明るい帯／4 枚に 1 枚は、かべから道へつき出すたての看板・高さ 5.4〜7.8）・`arcade_roof`（屋根のある商店街: 柱・アーチの骨 3 studs ごと・すけた屋根・色の旗。屋根のいちばん低い所は 6.0）。看板の色は 8 色、字なし。
  - 信号の腕と灯りを高さ 5.25〜5.75 に、街灯を 5.2 に上げた（キャラクターの頭（約 5）が、車道の上の腕にめりこまないように）。
  - 商店街の屋根の下の面が、Roblox で下から見えなかった（上の面と同じ点で、書き出しでまとめられた）→ 下の面を 0.04 下げて直した。
  - これらは天神の 2 つ目のかたまりに、区切りなしで足した（11,139 三角形・Roblox の上限 20,000）。**まとめたメッシュは 21 のまま**。
- **変えていないもの**: 当たり・`src/`・ほかの地区・季節／朝昼晩／行事。
- **アップロード**（Approved）: 天神 `137542156756362`（v9）。v8 `103187583723073` は屋根の下の面が見えない版で、使っていない。
- **place**: 天神を入れかえ、r194 として保存（公開はしていない・名前には触っていない）。
- **重さ**: まとめたメッシュ 21・三角形 101,917 → 105,233（上限 110,000）・画像は増やしていない。
- **当たりの点検**（天神・横のレイ 6,568 本）: 床から 3 studs で、見た目に入りこめる 95 → 103（1.4% → 1.6%。商店街の柱とかべの看板のぶん）・見えない壁 141（2.1%）。床から 1 stud（Codex の指摘で足した低い所の点検）: 入りこめる 18（0.3%）・見えない壁 132（2.0%）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Blender: 商店街の中と上・看板。Studio（Edit・一時的に組み立てて撮影し削除）: 天神の 2 つのカメラと商店街の中を撮影。
- **NOT RUN**: Play（商店街の中を歩く・たての看板の下を通る）・スマホ実機。
- **次**: 天神 3: くり返し部品（木・自販機・自転車・バス停。かべぎわに。置いた三角形の合計 60,000 まで）。

## TOWN-009 天神 1（道: 車道・歩道・縁石・中央の線・横断歩道・街灯・信号。place r190）— Claude 2026-11-26

> オーナー（2026-11-26 07:39 JST）「この要素を含めて始めてください」。重さの上限は「おすすめで進めて」（07:56 JST・コーディネーター経由で、オーナーの言葉の引用つき）。ブランチ `claude/town-009-tenjin`。計画は PR #75。

- **やったこと**:
  - `assets/blender/gen_streets.py`（新規・ふつうの Python と shapely）: 国土交通省 PLATEAU の道路の面（`tenjin_plateau.json` の roads）を 1 つにまとめ、ふちから 1.3 studs を歩道、内がわを車道にした。細い通り（車道の幅 2.6 未満）は、ぜんぶ歩道（歩行者の通り）。車道の中心の線（ボロノイの辺）を点線に。横断歩道は、大通り（南北）と東西の通りの交差点の 4 方向に手で置いた。街灯（車道のふちから 0.7・11 studs ごと・交差点の近くは置かない）と信号（横断歩道のはし）の場所も計算。結果は `assets/design/streets_tenjin.json`、上から見た確かめ用の絵は `streets_tenjin_preview.png`。
  - `assets/blender/build_fukuoka_town.py`: `build_streets`（車道 = アスファルトの絵を 8 studs ごとに 1 枚・歩道 = しき石の絵を 4 studs ごとに 1 枚で 0.075 高く・縁石の立ち上がりと上の帯・白い点線と横断歩道）を地面のメッシュに。`build_street_furniture`（街灯 `street_lamp`・信号 `traffic_signal`。灯り 3 色と歩行者の信号・文字なし）を天神のメッシュに（地面のメッシュの 9,500 三角形をこえないように分けた）。表の無い地区（博多・百道）の道は前のまま。
  - `assets/studio/build_fukuoka_town.luau`: 地面と天神の番号。
- **変えていないもの**: 当たり（地面は平らなまま・歩道の段差は見た目だけ 0.075 studs）・`src/` のコード・ほかの地区・季節／朝昼晩／行事。
- **アップロード**（Approved）: 地面 `123861077094017`・天神 `121383375653972`。
- **place**: 地面と天神を入れかえ、r190 として保存（公開はしていない・名前には触っていない）。
- **重さ**: 街のまとめたメッシュ 21 のまま・三角形 97,127 → 101,917（上限 110,000）・画像は増やしていない。
- **当たりの点検**（天神だけ・格子 2 studs・目の高さの横のレイ 6,568 本）: 見た目に入りこめる 92 → 95（1.4% のまま。街灯と信号の柱のぶん）・見えない壁 141 → 141（2.1%）・すりぬける屋根 0。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Blender: 交差点を上からと目の高さで見た。Studio（Edit・一時的に組み立てて撮影し削除・春の昼）: `diorama_cameras.json` の天神の 2 つのカメラで前後を撮影・交差点を近くから撮影。
- **できなかったこと**: 地下街の入口。PLATEAU の道路の面のふちが建物にぴったりで、歩道の幅が 1.3 しかなく、置く場所が無い（くり返し部品の段階で、広場や建物のすきまに置けるか見る）。
- **NOT RUN**: Play・スマホ実機。
- **次**: 天神 2: くり返し部品（上限の案のとおり、種類 16・置く数 800・当たりなし・RenderFidelity Automatic）で、木（1 本ずつ形を変える）・自販機・自転車・バス停・植えこみ・看板の形（文字なし）。
## TOWN-009 計画（街のジオラマを本物らしく作り直す）— Claude 2026-11-26

> オーナー（2026-11-26 07:39 JST）「この要素を含めて始めてください」。ブランチ `claude/town-009-diorama-plan`（計画だけの PR）。

- **やったこと**: 計画 `docs/proposals/TOWN_DIORAMA_2026-11-26.md`（今の重さ・道具の使い方・重さの上限の案・地区ごとの段階・守ること）。`feature_list.json` に `TOWN-009`（TOWN-008 は絵地図で使用ずみ）。前後を同じ角度で撮るカメラ `assets/studio/diorama_cameras.json`（6 地区 × 上からと目の高さ）。
- **「前」の画面**: 6 地区 × 2 枚を Studio（Edit・一時的に組み立てて撮影し削除・春の昼）で撮った。スレッドに添付。
- **今の重さ**（Studio の Edit）: 街のまとめたメッシュ 21／21・三角形 97,127／110,000・画像 1024px × 1.75 ぶん／2・街の部品 981（当たり 846）・StreamingEnabled = true。
- **オーナーの返事待ち**: 重さの上限の決め直し（くり返し部品の物差し・画像 1024px × 4 ぶん）。基準のスマホ 1 台。
- **NOT RUN**: Play・スマホ実機。
- **次**: 天神の「上限の中でできる分」（道の材質・白線・縁石・横断歩道）から。

## TOWN-007 段階 4 Codex P2 の手直し（山笠のメッシュを行事の設定に連動。place r187）— Claude 2026-11-25

> PR #69 の Codex のレビュー（`179d869` の分・P2）「山笠メッシュの表示も行事の有効設定に連動させる」への対応。

- **指摘**: 飾り山と舁き山を、いつも出ている目立つ物のメッシュ（`Landmark_Plaza`）に入れたので、`yamakasa` の `enabled = false`・`WORLD_CLOCK.ENABLED = false` にすると、当たりと看板だけが消えて、山の見た目が残り、すりぬけられる。→ そのとおり（正しい指摘）。
- **直したこと**:
  - `build_fukuoka_town.py`: 飾り山と舁き山を、3 つ目の目立つ物のメッシュ `Landmark_Yamakasa`（`YAMAKASA_ACC`）に分けた。形と画像は前と同じ。
  - `src/server/FukuokaTown.luau`: `applyYamakasaMeshes`。山笠のメッシュは、行事の飾りとして `yamakasa` を作ったとき（`Events.yamakasa` があるとき）だけ見せ、ほかは `Transparency = 1`（影もなし）。街を作るときと `refreshEvents` で行事を作り直すときに呼ぶ。属性 `YamakasaVisible` で今の状態が分かる。
  - `assets/studio/build_fukuoka_town.luau`: `Landmarks` v6 の番号。
- **メッシュの数**: 21（上限 20 から 1 つ増えた。コーディネーターから届いた「おすすめどおり 21 に上げて進めて」の範囲。画像は増えていない）。
- **アップロード**: 目立つ物 v6 `115227071110390`（Approved）。
- **place**: `Landmarks` を入れかえ、r187 として保存（公開はしていない・名前には触っていない）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Studio（Edit・一時的に組み立てて確かめ削除）: ふつう → 見える・当たり 2 と看板／`enabled = false` → かくれる・当たりなし／`WORLD_CLOCK.ENABLED = false` → かくれる／`refreshEvents` で yamakasa を外す → かくれる・もどす → 見える。
- **NOT RUN**: Play・スマホ実機。

## TOWN-007 段階 4 目立つ物の質感（7・9・10: 博多駅の正面・百道のドーム・太宰府。place r186）— Claude 2026-11-25

> オーナー（2026-11-25 20:30 JST）「おすすめですすめてくだし」の続き。メッシュの数の上限を 21 に上げる案をスレッドで聞き、コーディネーターから「おすすめどおり進めて（画像は増やさず・三角形は 110,000 以内・スマホで重ければ戻せるように）」と届いた（22:30 JST）。結果として上限は上げずにすんだ。ブランチ `claude/town-007-round`（PR #69 に追加）。

- **やったこと**:
  - `build_fukuoka_town.py`: 2 つ目の目立つ物のメッシュ `Landmark_District`（`LANDMARK2_ACC`）。`KawaraAcc` = こい灰の屋根（色 (70, 68, 76)）の上向きの面に、瓦の絵を自動で貼る（前からある `hip_roof`・`gable` をそのまま使える）。
  - 7 博多駅の正面: `lm_station_front`。1 階のガラスの入口（窓の絵・高さ 0.3〜5.4）・大きなひさし（高さ 5.6〜5.95・奥行き 3.5・小口に白い板の絵）・ひさしの柱（見た目だけ・当たりなし）。はじめひさしを高さ 3.2 にしたら、キャラクター（背の高さ 約 5）の頭がめりこむ高さだったので 5.6 に上げた。2 階より上と時計は前のまま（夜の窓の灯りがあるため）。
  - 9 百道のドーム: 屋根を白い板の絵（つなぎ目とびょう）に。まわりの柱と土台も同じメッシュへ。入口のガラスは今のまま（夜に灯る）。**海のタワーは前のまま**（鏡のガラスが夜に灯るので、目立つ物のメッシュに移すと夜に光らなくなる）。
  - 10 太宰府: 楼門・本殿・回廊・うめの柵を、2 つ目の目立つ物のメッシュへ。楼門と回廊のこい灰の屋根に瓦の絵。本殿の茶色の屋根（ひわだぶき）は瓦ではないので色のまま。太鼓橋は前のまま。
  - `assets/studio/build_fukuoka_town.luau`: 百道・太宰府・`Landmarks` の新しい番号と、戻し方のメモ。
- **変えていないもの**: 当たり（Luau の見えない部品）・`src/` のコード・画像（v3 のまま）・博多・天神・広場・地面のメッシュ。
- **メッシュの数**: 目立つ物のメッシュが 2 つになったが、太宰府のかたまりが 4 → 3 に減ったので、**街は 20 のまま**（上限を 21 に上げていない）。
- **アップロード**（どれも Approved）: 百道 `106781113040719`・太宰府 `74472389891481`・目立つ物 v5 `139931224078297`（v4 `94816765806650` はひさしが低い版で、使っていない）。
- **place**: `Assets.FukuokaTown` の百道・太宰府・`Landmarks` を入れかえ、r186 として保存（公開はしていない・名前には触っていない）。
- **重さ**: 街の三角形 96,835 → 97,127（上限 110,000）・メッシュ 20・画像は変わらず。目立つ物のメッシュは 6,122 と 3,528。
- **戻し方**（スマホで重いとき）: `build_fukuoka_town.luau` の表の番号を「前の版」（百道 `121136280386331`・太宰府 `91333892376094`・博多 `137287869632974`・広場 `136705536902536`）にもどし、`Landmarks` の行を消して流し直す。`TownEvents.luau` は、`HasYamakasa` が無ければ、山笠を前のコードの部品で作る。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Blender: 3 か所を見た。Studio（Edit・一時的に組み立てて撮影し削除）: メッシュ 20・太宰府とドームの前後を撮影。
- **NOT RUN / 一部**: 駅のひさしを高くした最後の版（v5）の撮影は、Studio の撮影がまた時間切れになり、できていない（低い版 v4 の画面はある）。Play（駅の前を歩く・ひさしの下）・スマホ実機も未確認。
- **次**: Codex のレビューの結果を見る。Studio の撮影が直ったら、駅のひさしを撮る。

## TOWN-007 段階 4 目立つ物の質感（8 つ目: 五重の塔。place r183）— Claude 2026-11-25

> オーナー（2026-11-25 20:30 JST）「おすすめですすめてくだし」の続き。7（博多駅の正面）より先に、同じメッシュに入る 8 を進めた（Claude の判断）。ブランチ `claude/town-007-round`（PR #69 に追加）。

- **やったこと**:
  - `build_fukuoka_town.py`: `lm_pagoda`・`lm_hip_roof`。博多の五重の塔（街の座標 (-84, 86)）を、`Hakata_Main` から目立つ物のメッシュ（`Landmark_Plaza_1`）へ移した。段の大きさ・高さ・屋根のそり・相輪は前の `pagoda` と同じ。
  - 質感の画像を v3 に（`assets/textures/town/LandmarksV3`）: 瓦（丸い瓦のすじと段）と、寺の壁（こい朱の柱と梁・明るい朱の板・まん中に格子の戸）を足した。色見本を 16px の 1 段にして場所を空けた。前からある区画の絵は v2 と同じ（画素の差 0）。はじめ板を白いしっくいにしたら、遠くから白い塔に見えたので、朱にした（Blender で確認）。
  - `assets/studio/build_fukuoka_town.luau`: 博多と `Landmarks` の新しい番号・画像 v3。
- **変えていないもの**: 当たり（塔は Luau の見えない部品のまま）・`src/` のコード・ほかのエリアのメッシュ。
- **アップロード**（どれも Approved）: 博多 `128946747743024`・目立つ物 v3 `126502557772718`・色 `119786764508209`・でこぼこ `79608973351249`・つや `83701862207547`。
- **place**: `Assets.FukuokaTown` の博多と `Landmarks` を入れかえ、r183 として保存（公開はしていない・名前には触っていない）。
- **重さ**: 街の三角形 96,901 → 96,835・メッシュ 20 のまま・画像は変わらず。目立つ物のメッシュは三角形 6,122（1 つ 9,500 まで）。
- **見え方**: 格子の戸と瓦のすじが見える。前より少し細かくなった程度で、6 ほど大きな変化ではない。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Blender: 2 方向から見た。Studio（Edit・一時的に組み立てて撮影し削除）: メッシュ 20・前の版と同じ場所で前後を撮影。
- **NOT RUN**: Play・スマホ実機。
- **次**: 7・9・10 は、目立つ物のメッシュの残り（三角形 3,400 ほど）とメッシュの数の上限（20）で、全部は入らない。オーナーに上限の決め直しを聞く。

## TOWN-007 段階 4 目立つ物の質感（6 つ目: 飾り山と舁き山。place r182）— Claude 2026-11-25

> オーナー（2026-11-25 20:30 JST）「おすすめですすめてくだし」の続き。22:20 JST「再開して」。ブランチ `claude/town-007-round`（PR #69 に追加）。

- **やったこと**:
  - `build_fukuoka_town.py`: `lm_kazariyama`・`lm_kakiyama`（と道具の `lm_box`・`lm_eave`）。博多駅の前（街の座標 (-98, 78)・(-98, 70)。`Config.WORLD_CLOCK.EVENTS` の yamakasa と同じ）に、目立つ物のメッシュ（`Landmark_Plaza_1`）へ足した。段の大きさ・高さ・丸太の長さは、前のコードの部品と同じ。
  - 質感の画像を v2 に（`assets/textures/town/LandmarksV2`）: にしきの布 3 色（赤・むらさき・青に、金のひし形のこうしと花の点）と、波のもよう（青海波）を足した。色見本を 32px にして 32 色に。前からある区画の絵は v1 と同じ（画素の差 0 を確かめた）。どれも自分で作った一般のもようで、実物の図がら・人形・面・流（ながれ）の名前・紋は入れていない。
  - `src/server/TownEvents.luau`: 見た目のメッシュに山笠が入っているとき（`Assets.FukuokaTown.Landmarks` の属性 `HasYamakasa = true`・`build_fukuoka_town.luau` が付ける）は、飾り山と舁き山のコードの部品を作らず、**当たりの箱 2 つと看板だけ**にする。メッシュを使わない設定（`USE_MESHES = false`）や、属性の無い古い place では今までどおり。
  - `assets/studio/build_fukuoka_town.luau`: `Landmarks` の新しい番号・画像 v2・`MODEL_ATTRIBUTES`（`HasYamakasa`）。
- **変えていないもの**: 当たり（飾り山: 半分 2.7・高さ 15／舁き山: 半分 1.7・高さ 5.4）・看板・場所。博多の神社の中に、もとからある飾り山の形（`Hakata_Main`）。
- **気をつけること**: 山笠は一年中（オーナーの指示）なので、メッシュに焼きこんだ。もし期間を一年中でなくすときは、メッシュからも外す必要がある（コードの部品のように、期間の外で消えない）。
- **アップロード**（モデルと色は Approved・でこぼことつやは審査中）: 目立つ物 v2 `105619166090847`・色 `113336896037748`・でこぼこ `128142985803459`・つや `105409545744645`。
- **place**: `Assets.FukuokaTown.Landmarks` だけを入れかえ、r182 として保存（公開はしていない・名前には触っていない）。
- **重さ**: 街の三角形 93,809 → 96,901（上限 110,000）・メッシュ 20 のまま（上限いっぱい）・画像は変わらず 1024px の 1.75 枚ぶん。行事の部品は、山笠が 56 → 5 に減った（いつも出ているので、サーバーの部品が 51 個減る）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Blender: 2 方向から見た。Studio（Edit・一時的に組み立てて撮影し削除）: 行事の部品が「当たり 2・看板 3」だけになること・飾り山と舁き山が Blender と同じ位置に見えること・属性を外すと前のコードの部品にもどること（前の画面はこれで撮った）。
- **NOT RUN**: Play（山のまわりの当たり）・スマホ実機・でこぼことつやの画像の審査が通ったあとの見え方。
- **次**: 7〜10（博多駅の正面・五重の塔・海のタワーとドーム・太宰府）。街のメッシュの数が上限いっぱいなので、同じ目立つ物のメッシュに足す（1 つ 9,500 三角形まで・今 5,273）か、上限の決め直しをオーナーに聞く。

## TOWN-007 段階 4 目立つ物の質感（4・5 つ目: 広場の港のタワーと屋台。place r179）— Claude 2026-11-25

> オーナー（2026-11-25 20:30 JST）「おすすめですすめてくだし」の続き。ブランチ `claude/town-007-round`（PR #69 に追加）。

- **やったこと**:
  - 街の「目立つ物」を、色を画像に焼いた別のメッシュ（`Landmark_Plaza_1`・`assets/meshes/town/town_landmarks.fbx`）にまとめる仕組みを足した（`build_fukuoka_town.py` の `BakedAcc`・`lm_quad`・`lm_ring`・`lm_tower`・`lm_yatai`）。Roblox の `SurfaceAppearance` は頂点カラーを使わないので、街のほかのメッシュ（頂点カラー）とは分けた。
  - 質感の画像 1 組（`assets/textures/town/LandmarksV1`・512px × 3 枚・`gen_landmark_textures.py`）。区画は `assets/design/landmark_atlas.json`: 鉄骨の格子・木の板・屋根の布・のれん・展望台の窓・白い板・ちょうちん・石の土台・無地の色見本 16 色。写真・外の素材・ロゴ・文字なし。
  - 港のタワー: 石を積んだ土台・12 角の柱に、すじかい（×）の格子を 6 段・白い輪 4 本・展望台に窓の列と板のつなぎ目・手すりの輪。位置と外わくの大きさは前と同じ（半径 3.2・高さ 23.9）。
  - 屋台（広場の 3 つ）: 板を張った台・布の屋根・のれん 4 枚（あい色に白い帯。文字なし）・骨のあるちょうちん・いす。外わくは前と同じ。中洲の 2 つは今までどおり。
  - `assets/studio/build_fukuoka_town.luau`: `Plaza` の新しい番号・`Landmarks`・`BAKED`（SurfaceAppearance を付けるエリア）。
- **変えていないもの**: 当たり（Luau の見えない部品）・`src/` のコード・街のほかのメッシュ（Plaza 以外は、入れかえの前後で位置と大きさの差なし）。
- **なくなったもの**: 展望台のガラスの輪（`Plaza_Glass` の一部）。夕方と夜に窓として光っていたが、窓の絵にかえたので、**タワーの展望台は夜に光らなくなった**。
- **アップロード**（どれも Approved）: 広場 `88486763645471`・目立つ物 `75233137926149`・色 `121944605808549`・でこぼこ `82069908910903`・つや `75441530199091`。
- **place**: `Assets.FukuokaTown` を作り直し、r179 として保存（公開はしていない・名前には触っていない）。
- **重さ**: 街の三角形 93,553 → 93,809（上限 110,000）・メッシュ 19 → 20（**上限 20 いっぱい**）・画像は 1024px の 1 枚 ＋ 512px の 3 枚（1024px の 1.75 枚ぶん・上限 2 枚）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Blender: 形と画像の当たり方を、近くと遠くから見た。Studio（Edit）: 9 つのアセットが読みこめる・メッシュ 20・`Landmark_Plaza_1` の位置と大きさが Blender と同じ・SurfaceAppearance が付いている・Plaza 以外の部品に差なし・メッシュ 3 つの読みこみ Success。
- **NOT RUN**: **ゲームの中（Studio）での見え方**。Studio の画面の撮影（`screen_capture`）が、何も置いていない状態でも時間切れになった（8 回）。コンソールに「Assistant のプラグインの版が変わったので Studio を再起動してほしい」と出ている。再起動のあとに撮影して確かめる。Play・スマホ実機も未確認。
- **追記（2026-11-25 22:15 JST・オーナーが Studio を開き直したあと）**: `screen_capture` が動くようになり、ゲームの中（Studio の Edit・一時的に組み立てて撮影し削除）で確かめた。**PASS**: タワーの格子・白い輪・展望台の窓・屋台の板と布の屋根とちょうちんが、Blender と同じ向きと位置で見える。前の版の広場（`136705536902536`）を同じ場所に重ねて、前後を撮影した。見え方の気づき: 格子は、すき間の色が暗いので、遠くからは前より暗い赤に見える。屋台ののれんは、Luau の「ラーメン」の看板の後ろにかくれて、正面からはほとんど見えない。place は変えていない（r179 のまま）。
- **気づいたこと**: コンソールに「yamuay2026 joined live editing session」があった。place の版が、Claude の保存のほかにも進んでいる（r175・r177・r178）。
- **次**: Studio の再起動のあとに、タワーと屋台の前後の撮影 → 飾り山・舁き山（`TownEvents.luau` のコード部品）。

## TOWN-007 段階 4 目立つ物の質感（3 つ目: ロッカー・レッグプレス・ベンチ・棚。place r176）— Claude 2026-11-25

> オーナー（2026-11-25 20:30 JST）「おすすめですすめてくだし」の続き。ブランチ `claude/town-007-round`（PR #69 に追加）。

- **やったこと**:
  - `assets/blender/export_v3_machines.py`（新規）: `anchorage_gym.blend` の `GYM_leg_press`・`GYM_locker_block`・`GYM_bench`・`GYM_wall_rack` を、書き出すときにだけ角を丸め（幅 0.6〜3cm）、面をなめらかにつないで `*_v2.fbx` に書き出す。元のオブジェクトは変えない。部品の名前は v1 と同じ。
  - ロッカー（6 つの戸 × 5 台）とレッグプレスのシート・背もたれに、質感の画像 1 組（`assets/textures/gym/MachinesV3`・512px × 3 枚・`gen_gym_textures.py` の `machines()`）を当てた。1 枚を 3 つの区画に分けてある（左半分 = ロッカーの戸: ふちのみぞ・空気ぬきの切れこみ・名札の板（文字なし）・取っ手のくぼみ・ちょうつがい／右上 = 革のぬい目／右下 = 無地）。白に近い色で描き、`SurfaceAppearance.Color` で青・黒をかける。
  - レッグプレス: レールとシートが宙に浮いて見えたので、柱 4 本・シートの柱・背もたれの支え（`Rail_Post_*`・`Rail_SeatPost`・`Rail_BackStay`）を足した。外わく（0.85 × 1.7 × 1.45m）の中。
- **変えていないもの**: 4 つとも、もとからある部品の位置と外わくの大きさ（Blender の中と、Studio のテンプレートの入れかえ前後の両方で差なし）。金属・木の部品の材質（Roblox の材質のまま）。置く場所（`GymPlan.PROPS`）。
- **当たり**: ロッカー・ベンチの板・レッグプレスの台とシートは、メッシュそのものが当たりになる（`GymPlan.SOLID_PARTS`）。外わくは同じで、角が最大 3cm（0.1 studs）丸くなった。テンプレートの `CollisionFidelity` を Box にしたが、Clone した部品では Default と読めたので、効いているかは未確認。足した柱は当たりなし（`SOLID_PARTS` に当たらない名前）。
- **アップロード**（どれも Approved）: レッグプレス `98852611757416`・ロッカー `114893531224574`・ベンチ `109194986134402`・棚 `124729514842940`・色 `111763622562251`・でこぼこ `100035397071375`・つや `123046427953479`。
- **place**: `Assets.GymProps` を作り直し、r176 として保存（公開はしていない・名前には触っていない）。
- **重さ**: ジムの部品 358 → 364（上限 450）。三角形: レッグプレス 2,020・ロッカー 648（× 5 台）・ベンチ 196（× 2）・棚 484。画像はジムで 512px × 9 枚（1024px の 2.25 枚ぶん）。
- **見え方**: ロッカーは、青い 1 枚の板から、戸の形が分かるようになった（いちばん変化が大きい）。レッグプレスは、柱で地面に立って見える。シートのぬい目は、黒いので近くでないと見えない。重りの丸い板 3 枚の並びは、もとの形のまま（まだ簡単な形）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Studio（Edit・一時的に組み立てて撮影し削除）: 入れかえの前後で、もとからある全部の部品の位置と大きさの差なし・材質の当たっていない部品なし・ロッカーとレッグプレスを前後で撮影。
- **NOT RUN**: Play（ロッカーとレッグプレスのまわりを歩く・ぶつかる）・スマホ実機。
- **次**: 広場の港のタワー → 屋台 → 飾り山（街の画像の上限は、今 1024px を 2 枚まで。ここから先は上限の決め直しが要る）。

## TOWN-007 段階 4 目立つ物の質感（2 つ目: リングのコーナーパッド。place r174）— Claude 2026-11-25

> オーナー（2026-11-25 20:30 JST）「おすすめですすめてくだし」の続き。ブランチ `claude/town-007-round`（PR #69 に追加）。

- **やったこと**: リングのコーナーパッド（赤・青・白）に、ビニールレザーの質感の画像 3 枚（色・でこぼこ・つや・512px・くり返して貼れる）を `SurfaceAppearance` で当てた。ふくらんだ段と横のぬい目（糸の点）・細かいしぼ。画像は白に近い色で描き、`SurfaceAppearance.Color` で赤・青・白をかける（3 つで同じ画像を共有）。メッシュには箱の形の UV を付けた（`export_v2_props.py` の `add_box_uv`）。
- **変えていないもの**: リングのマット（無地の布の材質のまま）・台・ロープ・ポスト。入れかえの前後で、全部の部品の大きさと位置が同じ（差なし）。マットと台の位置・大きさ・当たりも同じ。
- **アップロード**: メッシュ `74434425900679`（v4）・色 `130629730644510`・でこぼこ `119351596380672`・つや `91437102874965`（どれも Approved）。
- **place**: `Assets.GymProps.ring` を入れかえ、r174 として保存（公開はしていない・名前には触っていない）。
- **見え方**: ゲームの中（Studio の Edit）で、赤と青のパッドに、ふくらんだ段とぬい目の影が見える。明るい色なので、サンドバッグより分かりやすい。
- **重さ**: 画像 512px × 3 枚（パッド 3 つで共有）。ジムの質感の画像は、サンドバッグと合わせて 512px × 6 枚（1024px の 1.5 枚ぶん）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Studio（Edit・一時的に組み立てて撮影し削除）: 赤と青のパッドを近くから撮影。
- **NOT RUN**: Play（試合・ロープぎわの当たり）・スマホ実機。
- **次**: マシン・ベンチ・ロッカー・棚 → 広場の港のタワー・屋台・飾り山。

## TOWN-007 段階 4 目立つ物の質感（1 つ目: サンドバッグの革。place r173）— Claude 2026-11-25

> オーナー（2026-11-25 20:30 JST）「おすすめですすめてくだし」＝ `docs/proposals/REALISM_CANDIDATES_2026-11-25.md` の「目立つ物だけ作り直す」案。ブランチ `claude/town-007-round`（PR #69 に追加）。

- **やったこと**: サンドバッグの本体（`Bag`）に、革の質感の画像 3 枚（色・でこぼこ・つや・512px）を `SurfaceAppearance` で当てた。画像は `assets/blender/gen_gym_textures.py` が計算で描く（写真・外の素材・ロゴなし）。革のしぼ・ぬい目（縦 1 本・横 2 本と糸の点）・たたかれる高さのすれ。メッシュには、つつの形の UV を付けた（`export_v2_props.py` の `add_cyl_uv`）。形・大きさ・位置は前と同じ。
- **アップロード**: メッシュ `103640874232610`（v4）・色 `84664456821065`（v2）・でこぼこ `70585456720236`・つや `131841474840476`。色の v1（`84447255300195`）は暗すぎて使っていない。
- **place**: `Assets.GymProps.sandbag` を入れかえ、r173 として保存（公開はしていない・名前には触っていない）。
- **見え方（正直に）**: Blender の中では、革のしぼとぬい目がはっきり見える。ゲームの中（Studio の Edit）では、**光の当たる側でしぼと段が見える程度**で、窓を背にした側はほぼ黒いまま。色の最初の版（明るさ 30）ではまったく見えなかったので、明るさを 46 に上げた。色の v2 は撮影の時点で審査中だったので、通ったあとの見え方は未確認。
- **重さ**: 画像 512px × 3 枚（サンドバッグ 4 本で共有）。三角形は前と同じ（1,944 × 4）。
- **PASS**: `rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。Studio（Edit・一時的に組み立てて撮影し削除）: 入れかえの前後で部品の大きさと位置が同じ／サンドバッグ 4 本に `SurfaceAppearance` が付く／近くから撮影。
- **NOT RUN**: Play（サンドバッグをたたいたときの揺れ・ほかの子からの見え方）・スマホ実機。
- **次**: リング（コーナーパッド・ロープ・台。マットは無地のまま）→ マシン・ベンチ・ロッカー・棚 → 広場の港のタワー・屋台・飾り山。

## TOWN-007 段階 3 質感の試し（でこぼことつやの画像は不採用・つやの無い材質は採用。place r171）— Claude 2026-11-25

> オーナー（2026-11-25 19:38 JST）「…もっとリアルの質感と丸みをだして…」の「質感」の分。ブランチ `claude/town-007-round`（PR #69 に追加）。

- **試して不採用にしたこと**: 街の質感の画像（`town_atlas.png`）から、表面のでこぼこ（法線）とつや（粗さ）の画像を計算で作り、`SurfaceAppearance`（ColorMap・NormalMap・RoughnessMap）としてメッシュに当てた。**結果: 建物・屋根・山の色が消えて白くなった**（Studio の Edit で撮影）。この街は色を頂点カラーで付けているが、`SurfaceAppearance` を当てると頂点カラーが効かなくなる。色を画像に焼きこむ作り直しが要るので、今回は使わない。
  - この試しで、Roblox に画像を 2 つ上げた（法線 `140444251929577`・粗さ `83241640450387`）。**どこにも使っていない**。Open Cloud からは消せないので、不要ならオーナーが Creator Hub で保管庫に移す。作った画像とスクリプトはリポジトリに入れていない。
- **採用したこと**: 街のメッシュの材質を `SmoothPlastic` から `Concrete` に（ガラスと夜の窓のほか 14 個）。山や屋根に出ていたプラスチックのような白い照り返しが弱くなる。色は変わらない。画像のアップロードなし・三角形は同じ。`assets/studio/build_fukuoka_town.luau` に書いた。place r171 に保存（公開はしていない）。
- **PASS**: Studio（Edit・一時的に組み立てて撮影し削除）: `SurfaceAppearance` を当てると白くなることを撮影して確かめ、外した／`Concrete` にして、太宰府を前と同じ位置から撮影（色は同じ・照り返しが弱い）。`Assets.FukuokaTown` に `SurfaceAppearance` が残っていないこと（0 個）。
- **NOT RUN**: Play・スマホ実機。夜（窓の灯り・ガラス）と季節の色を、材質を変えたあとに見直すこと（材質を変えたのはガラスと夜の窓のほかなので、変わらないはず＝未確認）。
- **「リアルの質感」について正直な所**: 丸みと、つやの無い材質までで、写真のような質感にはなっていない。次にやるなら、(a) 色を画像に焼きこんで `SurfaceAppearance` を使えるようにする（街のメッシュと画像の作り直し・アップロード）か、(b) 目立つ建物（駅・塔・神社）だけ、色つきの画像つきで作り直す。どちらも大きな作業なので、オーナーに相談する。

## TOWN-007 段階 2 ジムの設備（リング・サンドバッグ・フレーム）の角を丸め、面をなめらかに（Blender → アップロード → place r169）— Claude 2026-11-25

> オーナー（2026-11-25 19:38 JST）「ジム及び福岡の街並みはBlenderを使って、もっとリアルの質感と丸みをだしてポリゴン感を減らしてください。」ブランチ `claude/town-007-round`（PR #69 に追加）。

- **やったこと**: `assets/blender/export_v2_props.py` に、書き出すときだけ角を丸める手順（`RECIPES`）を足した。`anchorage_gym.blend` の中の元の形は変えていない（保存もしていない）。
  - リングの台・ふち・ポスト・コーナーパッド、フレーム、サンドバッグの上下のふち: 角を丸める（ベベル 0.4〜4 cm）。
  - ロープ・くさり・サンドバッグの側面: 面をなめらかにつなぐ（急な角はそのまま）。
  - **リングのマット（試合の床）は形を変えていない**。台は角を 3 cm 丸めただけで、外形の大きさは同じ。
- **試したがやめたこと**: サンドバッグを「細かく分けて丸くする」（subsurf）と、つつがやせて先がとがった形になったので、ふちを丸める方法にした。
- **数字（三角形）**: リング 1,968 → 5,328・サンドバッグ 664 → 1,944（× 4 本）・フレーム 204 → 1,452（× 2 台）。ジムの部品の数は 358 のまま。
- **アップロード（3 つ・どれも Approved）**: リング `94279634743637`・サンドバッグ `70791897551547`・フレーム `100917843386351`。前の番号は `assets/studio/build_gym_props.luau` に残した。
- **place**: `Assets.GymProps` の 3 つを入れかえ、r169 として保存（公開はしていない・名前には触っていない）。
- **PASS**: Blender 5.3 で書き出しがエラーなし・書き出した FBX を読み直して形を見た。Studio（Edit）: 入れかえる前と後で、部品の大きさと位置を比べた（リングのマット 22.01 studs 角・台 22.73 studs 角・フレームは全部同じ。ちがうのはコーナーパッドが 0.03〜0.06 studs 小さいことと、バンドが 0.01 studs）／一時的に組み立てて、リングのマットと台の位置・大きさ・当たりが前と同じ／サンドバッグとリングの角を撮影。`rojo build`・`check-luau-brackets.py`・`check-kids-kanji.py`・`test_guard.py`。
- **NOT RUN**: Studio の Play（試合・ふっとび・リングアウト）・スマホ実機の FPS。
- **まだのもの**: ほかの設備（棚・鏡・マシン・カウンター・ロッカー・ベンチ）の丸み・「リアルの質感」（表面のでこぼことつや）。

## TOWN-007 段階 1 山笠を一年中に・街の丸い形を細かくなめらかに（Blender → アップロード → place r168）— Claude 2026-11-25

> オーナー（2026-11-25 19:38 JST）「確認待ちのものはすべてオッケーです。飾り山と舁山は季節に関係なく博多地区に出すようにしてください。ジム及び福岡の街並みはBlenderを使って、もっとリアルの質感と丸みをだしてポリゴン感を減らしてください。」ブランチ `claude/town-007-round`（main `a12de2b` から・PC で作業）。

- **山笠を一年中**: `Config.WORLD_CLOCK.EVENTS` の山笠を 1/1〜12/31 に。場所は博多駅の前（-98, 78）のまま。同じ場所に出していた、どんたくとおくんちは、南どなり（-98, 58）へ移した。同じ日の行事の上限を 3 → 4（山笠 1 つ＋季節の行事 3 つまで。今の表では最大 3 つ＝ 1/3）。
- **街の丸み（Blender）**: `fukuoka_town_lib.py` に `ROUND = 1.6`。円柱・円すい・玉の分け方（角の数）を 1.6 倍（半径 0.8 studs 未満の小さい物は 1.24 倍）にし、面をなめらかにつないだ。木の葉・山・ドーム・塔・ちょうちん・街灯などが丸くなる。四角い建物（PLATEAU の形）と、宝満山の段（当たりと同じ形）は変えていない。
- **数字**: 街の三角形 59,806 → 93,553（上限 110,000）・見た目のメッシュ 16 → 19（上限 20）・メッシュ 1 個の最大 14,930（公式の上限 20,000）。**上限に近い**ので、これ以上は足さず、重ければ `ROUND` を下げて書き出し直す。
- **アップロード（7 つ・どれも Approved）**: 地面 `114450990006214`・広場 `136705536902536`・天神 `86747947414740`・博多 `137287869632974`・大濠と百道 `121136280386331`・太宰府と宝満山 `91333892376094`・季節の葉 `127082233864118`。夜の窓は変えていない。前の番号は `assets/manifest.json` と `assets/studio/build_fukuoka_town.luau` に残した。
- **place**: `Assets.FukuokaTown` を作り直し（MeshPart 19 個）、r168 として保存（公開はしていない・名前には触っていない）。`docs/PLACE_VERSIONS.md` に 1 行足した。
- **見つけて直したこと**: 広場のメッシュは、作り直したら質感の画像の UV つきになり、画像を貼らないと緑の木が白く見えた。広場にも画像を貼るようにした（`build_fukuoka_town.luau` の `TEXTURED`）。
- **PASS**: `rojo build`（7.7.1）・`python scripts/check-kids-kanji.py`・`python scripts/check-luau-brackets.py`・`python .claude/hooks/test_guard.py`。Blender 5.3 で作り直しと書き出しがエラーなし。Studio（Edit・一時的に組み立てて撮影し削除）: 11/25 は山笠とクリスマス・5/3 はどんたくと山笠・10/23 は山笠と灯明とおくんち・8/20 は山笠だけ／太宰府・博多・広場・大濠を前と同じ位置から撮影。
- **NOT RUN**: Studio の Play・スマホ実機の FPS（三角形が 1.6 倍になった）。新しいメッシュでの当たりの点検のやり直し（丸い形の見た目だけで、当たりは同じ）。どんたく・おくんちの新しい場所の画面。
- **正直な所**: 丸くなったのは木・山・塔などで、ビルは四角いまま。「リアルの質感」（表面のでこぼこ・つや）と、ジムの設備の丸みは、まだこの段階には入っていない（次の段階）。
## P2-HITFEEL-001 「当たった！」を分かりやすく（光の玉と足もとの床の光）— Claude 2026-11-25

> オーナー（2026-11-25 22:16 JST）「こちらで今週1〜3を進めるので、4から先を作って」（磨きこみ案の 4 番）。ブランチ `claude/p2-hitfeel-001`（main `a12de2b` から・クラウドで作業。前のスレッドの途中の差分を引きついだ）。

- **しくみ**: 技が当たると、サーバー（`SmashCombatService.applyHit`）が全員に `CombatEvent` の `hitFlash` を送る。中身は「当たった場所・当てられた体（Model）・強い技か（スマッシュ）」だけ。だれが当てたか・名前・技の id は送らない。新しい Remote はない。
- **見え方（クライアント `HitFeel.luau`）**: (1) 当てられた体の中心で光の玉がぱっとふくらんで 0.16 秒で消える（ふつう 2.4 studs・スマッシュ 3.8 studs）。(2) 足もとの床に丸い光が広がって消える（ふつう 0.28 秒・黄色／スマッシュ 0.42 秒・だいだい色）。床の光は同時に 6 つまで。どちらも 1 回だけ（点めつしない）。消えたらマットは無地にもどる。
- **出さないとき**: 「光の演出：OFF」・ロッカーの画面・カメラから 120 studs より遠い当たり・`Config.SMASH.HITFEEL.ENABLED = false`。
- **マット中央の色の円**: オーナーの決まり「戦う場所は無地のまま」（2026-11-23・`docs/proposals/QUALITY_PASS_2026-11-25.md`）とぶつかるので、`Config.SMASH.HITFEEL.CIRCLE.ENABLED = false` で、作っていない。オーナーが ON と決めたら別の PR で作る。
- **凍結値**: 強さ・ダメージ・ふっとび・時間・当たり・カメラ（S5）は変えていない。
- **変更ファイル**: `src/client/HitFeel.luau`（新規）・`src/client/SmashHud.luau`・`src/server/SmashCombatService.luau`・`src/shared/Config.luau`（`SMASH.HITFEEL`）・`feature_list.json`（`P2-HITFEEL-001`・passes false）。
- **PASS**: `rojo build`（7.7.1）・`python scripts/check-kids-kanji.py`・`python scripts/check-luau-brackets.py`・`luau-compile --null`（変えた 4 ファイルの構文）。
- **NOT RUN**: Studio の Play（別のスレッドが同じ PC の Studio で PR #69 を進めているため使っていない）・2〜4 人・スマホ実機。
- **人間が Play で見る 5 項目**: (1) コーチ人形にジャブを当てると、体に光の玉が出て、足もとが黄色く光ってすぐ消える。(2) スマッシュ（ハイキックなど）は少し大きく、だいだい色。(3) 光が消えたあと、マットに何も残らない。(4) 「遊び方」で「光の演出：OFF」にすると出ない。(5) 4 人で打ち合っても、光でまぶしすぎない・スマホが重くならない。

## 運用: Roblox の名前を「ANCHORAGE SMASH STUDIO v0.1 rN」に（オーナーの指示で 2026-11-23 の決まりを改める）— Claude 2026-11-25

> オーナー（2026-11-25 18:03 JST）「ゲーム名にANCHORAGEが外れて、プレース名からバージョンとリビジョン番号がなくなってます。修正してください。」ブランチ `claude/place-name-with-version`。

- **直す前（Open Cloud で読んだ値）**: 体験名 `SMASH STUDIO`（最後の更新 2026-11-23）・プレース名 `SMASH STUDIO`。これは 2026-11-23 のオーナーの指示（「ゲームタイトルからはバージョン情報を外してください」・PR #30）のとおりの状態で、今日の保存（v162・v165）では名前に触っていない。記録の上では、名前に「ANCHORAGE」が入っていたことは無い（2026-11-18〜23 は `SMASH STUDIO v0.1 rN`）。
- **直した後**: プレース名を `ANCHORAGE SMASH STUDIO v0.1 r165` に（`PATCH /cloud/v2/universes/10777313547/places/99163873058291?updateMask=displayName`・200）。体験名も同じ `ANCHORAGE SMASH STUDIO v0.1 r165` になった（GET で確認）。
- **分かったこと**: 体験名は、ルートのプレース名と同じになる。体験名だけを `ANCHORAGE SMASH STUDIO` に PATCH しても（200）、プレース名を書きかえると同じ名前で上書きされる。**「ゲーム名は番号なし・プレース名は番号つき」のように別々にはできない**。
- **日本語のページの名前**: `MarketplaceService:GetProductInfo` で見ると「スマッシュスタジオ ver 0.1 r165」（Roblox の翻訳の側の名前。番号は追従したが、ANCHORAGE は入っていない）。Claude の道具では直せていない（Creator Hub のローカライズの画面でオーナーが直すか、反映を待つ）。
- **決まりの変更**: `save_place` のあとに、プレース名を `ANCHORAGE SMASH STUDIO v0.1 rN` に書きかえる。`docs/harness/EXAMPLE_ROBLOX.md`・`docs/PUBLISH_CHECKLIST.md`・`docs/PRELAUNCH_STAGE_CHECK_2026-11-23.md` とプロジェクトのメモリを直した。
- **オーナーの答え（2026-11-25 18:57 JST）「番号なしの「ANCHORAGE SMASH STUDIO」に変えて、バージョン情報とリビジョン番号は裏側で管理するようにしてください」**: プレース名を `ANCHORAGE SMASH STUDIO` に書きかえた（200）。体験名も `ANCHORAGE SMASH STUDIO` になった（GET で確認）。番号は `docs/PLACE_VERSIONS.md`（新規）で管理する（`save_place` のたびに 1 行。今日の r162・r165 を書いた）。文書の決まりも「番号なし・保存のあとに名前を書きかえない」に直した。日本語のページの名前は、Roblox の翻訳が元の名前に合わせて作る（「ANCHORAGE SMASH STUDIO v0.1 r165」のときは、少しあとに「アンカレッジ・スマッシュスタジオ ver0.1 r165」になっていた）。番号なしの名前への追従は、まだ見ていない。
- **（上の答えの前に確かめたこと）**: 名前の形（`ANCHORAGE SMASH STUDIO v0.1 rN`）でよいか。ゲームのページに番号が見えること（2026-11-23 に外した理由）を承知のうえか。体験は PUBLIC になっている（Open Cloud の `visibility`）。

## TOWN-008 街を「集める場所」に（広場の絵地図の明かり・地区の色の画面のふち）— Claude 2026-11-25

> オーナー（2026-11-25 22:16 JST）「こちらで今週1〜3を進めるので、4から先を作って」（磨きこみ案の 5 番）。ブランチ `claude/town-008-district-map`（main `a12de2b` から・クラウドで作業）。

- **絵地図**: 扉を出てようこその門をくぐった先（街の座標 x -5.1〜5.7・z 3.7〜11.5）の床に、街の形を 0.03 倍にした紙の色の板。海・川・扉の点（白い丸＝いまここ）と、4 つの地区の色のます。字は無い。向きは街と同じ（地図の上＝おく）。当たりなし・レイに当たらない・影なし・アップロードなし（`src/server/TownMap.luau`・部品 8 つ）。
- **明かり**: その子が「その地区のかけ声」を聞いたことがあると（保存データの calls・TOWN-004）、その子の画面だけ、ますがその地区の色で光る（Neon）。はじめて聞いた瞬間は 0.8 秒でふわっと明るくなる（1 回だけ）。入ったときにもう聞いてある地区は、すぐ光っている。ほかの子の画面は変わらない。順位や「あといくつ」は出さない。
- **画面のふち**: サーバーが 0.5 秒ごとに位置から地区を決め、変わったら本人にだけ `district`（id だけ）を送る。地区に入ると画面のふちがその色でこく出て（0.3 秒）、うすく残る（中にいるあいだ）。出たら消える。「光の演出：OFF」・ロッカーの画面では出さない。
- **地区の色**: 広場の道しるべの帯（TOWN-005）と同じ（天神＝青・博多＝赤・大濠と百道＝水色・太宰府と宝満山＝ピンク）。案の「扉の外に地区ごとの色の帯」は、この帯がもうあるので新しくは作っていない。
- **変更ファイル**: `src/server/TownMap.luau`（新規）・`src/client/DistrictMap.luau`（新規）・`src/server/FukuokaTown.luau`（呼ぶだけ）・`src/server/TownDistricts.luau`（`mapRects`）・`src/server/DistrictCallService.luau`（地区の見なおし）・`src/client/SmashHud.luau`・`src/client/Main.client.luau`・`src/shared/Config.luau`（`FUKUOKA_TOWN.DISTRICT_COLORS`・`MAP`・`EDGE`）・`feature_list.json`（`TOWN-008`）。
- **PASS**: `rojo build`（7.7.1）・`python scripts/check-kids-kanji.py`・`python scripts/check-luau-brackets.py`・`luau-compile --null`（変えた 8 ファイルの構文）。
- **NOT RUN**: Studio の Play と撮影（同じ PC の Studio を別のスレッドが PR #69 で使っているため）・2〜4 人・スマホ実機。絵地図の位置は座標の計算だけで確かめた（ようこその門の柱 x ±8.7・z 3／もどる看板 x -14／道しるべ z 14 以上 と重ならない）。メッシュの広場の小物と重ならないかは見ていない。
- **人間が Play で見る 5 項目**: (1) 扉を出て門をくぐると、足もとに色のますの絵地図がある（白い丸が自分の出てきた扉）。(2) 天神でミドルキックを見せる（かけ声が出る）と、広場の絵地図の天神のますが青く光る。もう一度入っても光ったまま。(3) 天神・博多などの地区に入ると画面のふちがその色になり、出ると消える。(4) 画面のふちがボタンをかくさない・押すのをじゃましない。(5) 「光の演出：OFF」で画面のふちが出ない。

## TOWN-006 段階 3 夜の窓の灯り（天神・博多駅・百道のビル）と、残りの行事 4 個（花火・お月見・中洲まつり・お正月）— Claude 2026-11-25

> オーナー（2026-11-25 15:41 JST）「夜の場合は…街の夜景も再現してください」・（16:49 JST）「進めてよいです。福岡市内の行事を網羅して…」。ブランチ `claude/town-006-night-events`（main `8968d72` から・PC で作業）。

- **マージ後の確かめ（#66・main `8968d72`）**: Studio（Edit・一時的に組み立て）で、日付を 6 つ（11/25・6/20・8/1・10/23・4/1・2/2）に動かして、季節の木の色と行事の入れかわり（`FukuokaTown.refreshEvents`）が動くことを確かめた。入れかわるとき、古い飾りの当たりも残らない。
- **夜の窓の灯り**: Blender（`build_fukuoka_town.py` の `_night_windows`）で、PLATEAU の建物の壁（縦の四角・幅 2.4・高さ 3.6 studs 以上）のます目の 42% に、小さな四角を壁から 0.06 studs 外に重ねた。街ぜんたいで 1 メッシュ（`Night_Windows_1`・窓 540 個・三角形 1,080。博多 241・天神 225・百道 74）。頂点カラーは白に近い色。昼と朝は見せず（`Transparency 1`）、夕方と夜だけ `WorldClockService` が光って見える色（Neon）にする。光源ではない・影なし。
- **アップロードと place**: `town_night.fbx` → `82272688510269`（Approved）。`ReplicatedStorage.Assets.FukuokaTown` に `Night` を足して（MeshPart 16 個）、**place を v165 として保存した（公開はしていない・名前は変えていない）**。main のコード（#66 まで）は `Night_*` を知らないが、素材の側で `Transparency 1` にしてあるので、この PR が入るまでは昼も夜も見えないだけ。
- **残りの行事 4 個**: 夏の花火（8/1〜10・百道の浜の沖の空に光の玉の輪 3 つ・**夜だけ見える**＝属性 `NightOnly`）・お月見（9/20〜10/5・すすきと月見だんご）・中洲のまつり（10/26〜31・みこしとちょうちんの列）・お正月（12/28〜1/7・門松 2 つとしめかざり・ようこその門の両わき）。これで一覧の 17 個のうち 15 個がコードの飾り、2 個（うめ・紅葉）が季節の木の色。
- **数字**: 街の三角形 59,806（上限 110,000）・見た目のメッシュ 16（上限 20）。行事の部品は 13〜57 個（上限 60）。同じ日の行事は 1 年で最大 2 つ。
- **変更ファイル**: `assets/blender/build_fukuoka_town.py`・`assets/blender/fukuoka_town.blend`・`assets/meshes/town/town_night.fbx`（新規）・`assets/studio/build_fukuoka_town.luau`・`assets/manifest.json`・`src/server/WorldClockService.luau`（`applyNightMeshes`・`applyNightOnly`）・`src/server/TownEvents.luau`（4 個）・`src/shared/Config.luau`（`NIGHT_WINDOWS`・行事 4 個）・`docs/proposals/FUKUOKA_EVENTS_2026-11-25.md`。
- **PASS**: `rojo build`（7.7.1）・`python scripts/check-kids-kanji.py`・`python scripts/check-luau-brackets.py`・`python .claude/hooks/test_guard.py`。Blender 5.3 で作り直しと書き出しがエラーなし。Studio（Edit・一時的に組み立てて撮影し削除）: 昼は窓の灯りが見えない・夜は見える（天神の通り・博多駅・上からを撮影）／花火は昼に 54 個が見えず、夜に見える／9/25 お月見・10/28 中洲・1/3 玉せせりとお正月が出る。
- **行事を地区へ（追加）**: 山笠・どんたく・おくんちを博多駅の前（街の座標 -98, 78）へ、さくらまつり・お月見を大濠の池の西の岸（88, 92）へ移した。Studio（Edit）で当たりの部品と重ならないことを箱で確かめ、6/20 の山笠と 4/1 のさくらまつりを置いて撮影した。ほかは広場のまま。
- **NOT RUN**: Studio の Play・2〜4 人・スマホ実機の FPS（夜の光る板 540 個は 1 メッシュだが、Neon の広い面の重さは未計測）。花火・お月見・中洲・お正月の近くでの見え方（撮影していない）。行事を本来の地区へ移すこと。
- **人間が Play で見る 5 項目**: (1) 夜（19 時以降）に天神と博多駅のビルの窓がまばらに光り、昼は見えない。(2) 窓の灯りが壁から浮いて見えない・ちらつかない。(3) 8 月の夜に、浜から花火が見える（昼は見えない）。(4) 年末年始に門のわきの門松が通り道をふさがない。(5) スマホの夜で重くなっていない。

## INTL-001 海外の人向けの表示（ローマ字と短い英語）と、百道の浜のきめポーズ写真の場所 — Claude 2026-11-25

> オーナー（2026-11-25 22:16 JST）「こちらで今週1〜3を進めるので、4から先を作って」（磨きこみ案の 6 番）。ブランチ `claude/intl-photo-001`（main `a12de2b` から・クラウドで作業）。

- **英語の表示**: Roblox の言語の設定が日本語でない人だけ（`Config.INTL.SHOW = "auto"`）、技の名前に英語（例「前げり  Mae-geri (front kick)」）、かけ声にローマ字と意味（例「Tenjin midoru, yoka-bai! = Nice middle kick!」）、きめ技フラッシュに「High kick · Ring out!」をそえる。出る場所: 技を出したときの名前・「技」のページのボタン（名前の下）・きめ技フラッシュの下の行・かけ声の下の行。日本の子の画面は今までどおり。コンビの名前・ノート・案内の文は日本語のまま。
- **かけ声の英語**: サーバーがかけ声の知らせに地区の id を足し（本人がもう聞いた地区・どの技かは送らない）、クライアントがその id で英語を引く。英語の文は Claude の案（かけ声の文と同じく、Ryota さんとコーチの確定待ち）。
- **きめポーズ写真の場所**: 百道の浜（街の座標 x 121・z 7）に白い丸い台（半径 1.8）、波打ちぎわに赤い浜の鳥居（x 129・z 2・高さ 6）、台の後ろに看板「きめポーズ  PHOTO SPOT」。コードの部品だけ・アップロードなし。台に立つと、カメラが浜の陸の側（x 100・高さ 8・z 17）へ 0.6 秒で動き、キャラがカメラの方を向く。向きと画角は、入れたい点（台の上の自分・浜の鳥居・海のタワーの上・海）が全部入るように、画面の縦横の比からクライアントが計算する（画角 40〜100 度。Codex PR #72 P2 で直した。計算では横長 16:9 で約 61 度・たて長 9:16 で約 80 度）。画面の上に「きめポーズの場所／『技』から ポーズを えらぼう」。台を出ると、いつものカメラにもどる。写真をとるのはプレイヤー自身（ゲームは画面をとらない・保存しない・送らない）。ロッカー・街で戦っているときは動かさない。
- **変更ファイル**: `src/client/Intl.luau`（新規）・`src/client/PhotoSpot.luau`（新規）・`src/server/TownPhotoSpot.luau`（新規）・`src/server/FukuokaTown.luau`（呼ぶだけ）・`src/server/DistrictCallService.luau`（知らせに id）・`src/client/DistrictCall.luau`・`src/client/FinishFlash.luau`・`src/client/SmashHud.luau`・`src/client/Hud.luau`・`src/client/Main.client.luau`・`src/shared/Config.luau`（`INTL`・`FUKUOKA_TOWN.PHOTO`）・`feature_list.json`（`INTL-001`）。
- **PASS**: `rojo build`（7.7.1）・`python scripts/check-kids-kanji.py`・`python scripts/check-luau-brackets.py`・`luau-compile --null`（変えた 11 ファイルの構文）。
- **NOT RUN**: Studio の Play と撮影（同じ PC の Studio を別のスレッドが PR #69 で使っているため）。**カメラの向きと台の場所は座標の計算だけ**（ヤシ x 108・150、百道の看板 z 15、砂浜 z 0〜14 をよけた）で、海・タワー・鳥居が本当に 1 枚に入るかは見ていない。英語の人の画面（Studio の言語の設定を英語にして見る）・2〜4 人・スマホ実機。
- **人間が Play で見る 5 項目**: (1) 百道の浜に白い丸い台と赤い鳥居がある。(2) 台に立つと、カメラが動いて、海・海のタワー・鳥居と自分が 1 枚に入る（入らなければ数字を直す）。(3) 台を出ると、いつものカメラにもどる。(4) Roblox の言語を English にすると、「技」のボタンの名前の下に英語、かけ声の下にローマ字と意味が出る。(5) 日本語のときは、今までと同じ画面。

## TOWN-006 段階 2 季節で木の色が変わる（Blender の作り直し → アップロード → place v162 に保存）— Claude 2026-11-25

> オーナー（2026-11-25 16:49 JST）「進めてよいです。…」＝ Claude が聞いた「Roblox に上げて place を保存してよいか」への返事。公開はしていない・名前は変えていない。ブランチ `claude/town-006-world-clock`（PR #66 に追加）。

- **しくみ**: 季節で色が変わる木（さくら・もみじ・うめ）の葉を、エリアのメッシュから外して、街ぜんたいで 3 つのメッシュ（`Season_Sakura_1`・`Season_Maple_1`・`Season_Plum_1`）にまとめた。頂点カラーは白に近い色。ゲームの中で `WorldClockService` が、季節の色（`Config.WORLD_CLOCK.SEASON_TINTS`）を `MeshPart.Color` でかける。1 回のアップロードで 4 つの季節に使える。幹と、季節で変わらない木（緑の木・松・針葉樹）はエリアのメッシュのまま。
- **季節の色（Claude の案）**: 春＝さくらは花の色・もみじは新緑／夏＝みんな緑／秋＝もみじは赤・さくらは色づいた葉／冬＝うめは花の色・さくらともみじはかれ木の色（葉を消すことはできないので、色だけ）。
- **Blender**: `fukuoka_town_lib.py`（`SEASON_ACC`・`SEASON_GROUP`・`SEASON_BASE`）・`build_fukuoka_town.py`（`TOWN_Season` と `town_season.fbx`）。`fukuoka_town.blend` を保存（画像は相対パス）。三角形は合わせて 58,726（上限 110,000）・見た目のメッシュ 13 → 15（上限 20）・メッシュ 1 個の最大 10,386（公式の上限 20,000）。
- **アップロード（Open Cloud・4 つ・どれも Approved）**: 季節の葉 `100459117519482`（新規）・天神 v5 `130412991723447`・大濠と百道 v4 `128469003397074`・太宰府と宝満山 v5 `100448809614322`。前の版の番号は `assets/manifest.json` と `assets/studio/build_fukuoka_town.luau` に残した。地面・広場・博多は変えていない。
- **place**: `assets/studio/build_fukuoka_town.luau` と同じ手順で `ReplicatedStorage.Assets.FukuokaTown` を作り直し（7 つの Model・MeshPart 15 個）、**place を v162 として保存した（公開はしていない）**。保存の前に、確かめ用の一時の街・複製・雲・属性は消した。名前には触っていない。保存した place のスクリプトは、Rojo で同期していたこのブランチ（PR #66・未マージ）のもの。
- **PASS**: `rojo build`（7.7.1）・`python scripts/check-kids-kanji.py`・`python scripts/check-luau-brackets.py`。Blender 5.3 で作り直しと書き出しがエラーなし。Studio（Edit・一時的に組み立てて撮影し削除）: 見た目のメッシュ 15 個・季節のメッシュ 3 個に色がかかる（11 月＝秋・4 月＝春・2 月＝冬に切りかえて、太宰府と宝満山を同じ位置から撮影）。
- **NOT RUN**: Studio の Play・2〜4 人・スマホ実機。夏の見え方（色の表だけ）。新しいメッシュでの当たりの点検のやり直し（葉を別のメッシュへ移しただけで、建物と地面の形は同じはず＝未確認）。季節が変わる日にサーバーが動いているときの切りかわり（60 秒ごとの決め直しで変わるはず＝未確認）。
- **まだ無いもの**: ビルの窓の夜の灯り（天神・博多駅）・行事を本来の地区へ移すこと・目立つ飾りの Blender での作り直し。

## P2-COOP-001（仮）みんなでビッグコーチの設計（設計だけ・コードは変えていない）— Claude 2026-11-25

> オーナー（2026-11-25 22:16 JST）「こちらで今週1〜3を進めるので、4から先を作って」（磨きこみ案の 7 番）。7 番は仕様の追加で手間が大きいので、先に設計を書いた。ブランチ `claude/coop-big-coach-design`（main `a12de2b` から）。

- **文書**: `docs/proposals/BIG_COACH_COOP_2026-11-25.md`。2〜4 人で大きなコーチ人形をふっとばす協力モード。全員対戦は残す。おすすめは案 M（あおの台「みんなで」・1.6 倍の人形・ダメージなしの押しもどし・結果はチームの回数だけ）。
- **凍結値**: S1・S2・S4・S5・S8 の式と数値はそのまま。FR-2C.3 へのモードの追加と、協力モード中は子どもどうしが当たらない読みかえに、オーナーの承認が要る。
- **オーナーに決めてもらうこと**: 作るか（人に遊んでもらった結果を見てから）・入口の形・押しもどしを入れるか・S/M/L・SPEC FR-2C.10 の書き足し。
- **NOT RUN**: 市場調査・Grok の批評・Codex の実現性の確認（作ると決まってから）。feature_list.json には足していない。

## TOWN-006 段階 1 の続き 福岡の行事の一覧と、行事の飾り 10 個（コードの部品・アップロードなし）— Claude 2026-11-25

> オーナー（2026-11-25 16:49 JST）「進めてよいです。福岡市内の行事を網羅してジオラマに再現できるようにして」。前半の「進めてよいです」は、Claude が聞いた「Roblox に上げて place を保存してよいか」への返事（公開はしない・名前は変えない）。ブランチ `claude/town-006-world-clock`（PR #66 に追加）。

- **一覧**: `docs/proposals/FUKUOKA_EVENTS_2026-11-25.md`（新規）。17 個（時期・本来の場所・見た目の案・今置く所・実装の段階）。**時期は Claude が知っている例年の日どりで、今年の公式の日程とは照らし合わせていない**。直すのは `Config.WORLD_CLOCK.EVENTS` の `from`・`to` だけ。
- **足した飾り（10 個）**: 玉せせり・十日えびす・節分・さくらまつり・どんたく・放生会・灯明・おくんち・すもうの九州場所・クリスマス。山笠と合わせて 11 個。箱・円柱・玉だけの自作の形で、実在の団体の名前・紋・ロゴ・顔は無い。看板は一般の言葉（ひらがな中心）。
- **置く所**: まず広場の 2 か所（A = 港のタワーのとなり・B = 魚の市場のとなり）。本来の地区（博多・大濠・天神）へ移すのは、空いた場所をレイで確かめてから（一覧の 2 章）。同じ日に重なるもの（10/23〜24 の灯明とおくんち・11/15〜22 のすもうとクリスマス）は A と B に分けた。
- **軽さ**: 1 つの行事は部品 13〜56 個（上限 60）・光源は足していない（光って見える色の部品だけ）・期間の外では作らない・同じ日は 3 つまで（今の表では最大 2 つ）。
- **変更ファイル**: `src/server/TownEvents.luau`（作り直し）、`src/shared/Config.luau`（`EVENTS` の表・`EVENT_MAX`・`EVENT_PART_MAX`）、`docs/proposals/FUKUOKA_EVENTS_2026-11-25.md`（新規）。
- **PASS**: `rojo build`（7.7.1）・`python scripts/check-kids-kanji.py`・`python scripts/check-luau-brackets.py`。Studio（Edit・一時の床に 11 個を並べて組み立て、撮影のあと削除・place は保存していない）: 11 個ともエラーなし／見える部品で当たりのあるもの 0（当たりは見えない箱だけ）／光源 0／部品の数が上限内／1 年の全部の日で、同じ日の行事は最大 2 つ／2026-11-25 はクリスマスだけ。
- **NOT RUN**: 街の広場に置いたときの見え方（屋台・看板・木との重なり。場所 B は撮っていない）・Play・スマホ実機。形がその行事に見えるか・失礼になっていないかは、人の目で（まだだれも見ていない）。
- **人間が見ること**: 一覧の時期と名前・足りない行事・入れないほうがよい行事・それぞれの形。

## TOWN-006 段階 1 福岡の「今」に合わせる（朝・昼・夕方・夜の光／夜のジムと屋台の灯り／山笠の飾り山と舁き山。アップロードなし）— Claude 2026-11-25

> オーナー（2026-11-25 15:41 JST）「街の季節は、プレイヤーのアクセス時の季節で判断してください。プレイヤーのアクセス時間帯に応じて、朝昼晩も再現できるようにしてください。夜の場合は、ジムの証明も明るく、街の夜景も再現してください。福岡の季節イベントも時期によって実装してください。例えば6月～7月前半は山笠（飾り山、舁山）などです。」設計は `docs/proposals/QUALITY_PASS_2026-11-25.md` 11 章。ブランチ `claude/town-006-world-clock`（`claude/town-005-quality` の `c4c6011` から・PC で作業）。

- **どの時計で決めるか（Claude の案）**: サーバーの時計を日本の時間に直して決める（福岡の今）。端末の時計は使わない。理由: 同じサーバーの子が同じ景色を見る・山笠の期間が世界で同じ・今月の技と同じやり方・端末の時計を変えても変わらない。弱い所: 日本の夜に遊ぶ子はいつも夜を見る。オーナーが端末の時刻を選ぶなら作りを足す（計画書 11-1）。
- **できること**: (1) 時間帯（朝 5〜9 時・昼 9〜17 時・夕方 17〜19 時・夜 19〜5 時）で、太陽の向き・空・明るさ・色味が変わる。60 秒ごとに決め直す。(2) 夕方と夜は、ジムの実光源を強く（夕方 1.15 倍・夜 1.12 倍）、広場の屋台 3 つのちょうちんに光（影なし）。夜は、街の窓の重ね板（ガラス）が灯りの色に光る。(3) 山笠の期間（6 月 1 日〜7 月 15 日）にサーバーが起動すると、広場に飾り山（高さ約 15 studs）と舁き山と「やまかさ の かざり山」の看板。箱・円柱・玉だけの自作の形（部品 56 個・まん中に見えない当たりの箱 1 つずつ）。(4) 季節（春 3〜5 月・夏 6〜8 月・秋 9〜11 月・冬 12〜2 月）を決めて `ReplicatedStorage` の属性で知らせる。
- **まだできないこと（正直に）**: **季節で木の色は変わらない**（木は Blender のメッシュの色。季節で色をかけられる形への作り直しとアップロードが要る）。**天神や博多駅のビルの窓は夜も光らない**（窓が絵の一部で、重ね板が無い）。山笠のほかの行事は無い。行事の飾りは、サーバーの起動時の日付で決まる（動いているサーバーは、期間が始まっても終わっても、作り直すまでそのまま）。
- **夜の明るさ**: 最初の値（露出 +0.2・ジムの光 1.35 倍）は床が白く飛んだので、露出 -0.15（昼と同じ）・1.12 倍にした。外は `OutdoorAmbient` を上げて、まっ暗にしない。
- **PR #65（春に固定）との関係**: オーナーの新しい指示で、季節を固定する案は取り消し。#65 はマージしない（段階 2 で作り直す）。
- **サーバーと通信**: 新しい Remote・保存・クライアントから受け取るものは無い。`ReplicatedStorage` の属性 `WorldSeason`・`WorldPhase`・`WorldEvents`（今は読む側なし）。凍結値（§8-SMASH・S5）に関係しない。`Config.WORLD_CLOCK.ENABLED = false` で今までどおり。`FORCE`（確かめ用）は空。
- **変更ファイル**: `src/shared/WorldClock.luau`（新規）、`src/server/WorldClockService.luau`（新規）、`src/server/TownEvents.luau`（新規）、`src/server/FukuokaTown.luau`（行事の呼び出し）、`src/server/Main.server.luau`（init）、`src/shared/Config.luau`（`WORLD_CLOCK`）、`docs/proposals/QUALITY_PASS_2026-11-25.md`（11 章）、`docs/DESIGN.md`、`feature_list.json`。`docs/SPEC.md` は変えていない（FR-2C.7 への追補はオーナー）。
- **PASS**: `rojo build`（7.7.1）・`python scripts/check-kids-kanji.py`・`python scripts/check-luau-brackets.py`（55 個）・`python .claude/hooks/test_guard.py`。Studio（Edit・一時的に組み立てて撮影し削除・place は保存していない）: 決め方の確かめ 18 個が全部合う（季節 5・時間帯 7・山笠の期間のはじめと終わり 4・日本の時間 2）／6 月 20 日にすると飾り山と舁き山が出る（行事 1・部品 56）／昼・夕方・夜に切りかえて、空・ジムの光・ちょうちんの光が変わる／夜のジムと広場、夕方の広場、昼の飾り山を撮影。
- **NOT RUN**: Studio の Play（60 秒ごとの決め直しのループ・朝の見え方）・2〜4 人・スマホ実機の FPS（夜の光源 3 つと光る板の重さ）。山笠の期間の外で飾りが出ないことは、決め方の確かめ（5 月 31 日・7 月 16 日は 0 件）だけで、街の組み立てでは見ていない。
- **人間が Play で見る 5 項目**: (1) 夜（19 時以降）に入ると、ジムが明るく、窓の外が夜の海と街に見える・床が白く飛ばない。(2) 夜の街が暗すぎず、子どもがこわがらない・屋台のまわりが暖かい色に光る。(3) 夕方・朝・昼で空の色がちがう。試合のカメラでキャラが見にくくならない。(4) 6 月 1 日〜7 月 15 日に、広場に飾り山と舁き山があり、すりぬけない・じゃまにならない。形が山笠に見えるか・失礼な形になっていないか（地元の人の目で）。(5) スマホの夜で重くなっていない。

## TOWN-005 段階 a 街の景色の仕上げ（雲・水の色分け・浜の波・島の影・道しるべ・看板・地面の色。アップロードなし）と、当たりの点検の仕組み — Claude 2026-11-25

> 計画書 `docs/proposals/QUALITY_PASS_2026-11-25.md` 4 章の段階 2 のうち、**新しい素材を上げずにコードだけでできる分**（オーナーの目標 2026-11-24・「おすすめで進めて」＝案 M）。Blender で直す分（春の色・タワー・並木・突き当たりの 1 枚）は段階 b で、アップロードと place の保存はオーナーの確認のあと。ブランチ `claude/town-005-quality`（ジムのブランチ `claude/gym-104-decor` の `f9eb6c7` から・PC で作業）。

- **当たりの点検の仕組み**（`assets/studio/check_town_collision.luau`・新規・Studio の Edit 用）: 街を一時的に組み立て、見た目のメッシュ（`*_Main_*` の 9 個）の当たりの形を一時的に `PreciseConvexDecomposition` にしてから、見た目だけ／当たりだけにレイを飛ばして比べる。上から（2 studs の格子・22,196 点）と、目の高さで横に 4 方向（4 studs の格子・15,468 本・長さ 6 studs）。差が 1.5 studs をこえたら「ずれ」。`ReplicatedStorage.Assets` の元のメッシュは変えない（一時的に複製した街だけ）。
- **今の数字（2026-11-25・飾りを足す前）**: 目の高さの横のレイで、**見た目の壁に入りこめる 256 本（1.7%）・見えない壁 105 本（0.7%）**。地区ごと: 広場・川・道 1.0%／0.0%・天神 1.9%／2.1%・博多 1.4%／0.6%・大濠と百道 2.8%／0.7%・太宰府と宝満山 1.4%／0.6%。上からのレイは高さのずれ 1,546 点（7.0%。天神 20.2%・太宰府と宝満山 8.1%・博多 5.0%）・当たりだけ 202 点（0.9%）・見た目だけ 8 点。**上からの数字の読み方（Claude の見立て）**: 多くは建物のふち（当たりの箱が見た目より 1〜2 studs 小さい・屋根のひさし・山の段）で、歩く人には横の数字のほうが近い。当たりの形は大まかな近似（凸分解）なので、数字は目安。PASS／FAIL の線はまだ決めていない。
- **景色の仕上げ（見た目だけ・`src/server/TownScenery.luau`・新規）**: (1) 海を深い青に。那珂川・大濠の池・太宰府の池に、うすい色の板を重ねて 3 つの水を見分けられるように。(2) 百道の浜に白い波の帯。(3) 広場の床に道しるべの帯（左＝博多の赤・まっすぐ＝天神の青と太宰府のうめ色・右＝大濠と百道の水色。だんだん短くなる 3 つの板）。(4) 湾の向こうに島の影 2 つ（つぶれた玉 5 個）。足した部品は 21 個で、全部「当たりなし・レイに当たらない・影なし」。
- **そのほか**: 空に Roblox の標準の雲（`Config.LIGHTING.CLOUDS`・`EnvironmentLighting`）。地名の門の看板 5 つ（ようこそ・天神・博多・おおほりももち・だざいふ）を細く・高く（道の先の景色をかくさない。文字は変えていない）。街の地面の色を (214, 212, 200) → (178, 176, 166)（屋外で白く飛んでいた）。
- **切りかえ**: `Config.FUKUOKA_TOWN.SCENERY.ENABLED = false` で景色の仕上げを出さず、海と地面の色も今までどおり。`Config.LIGHTING.CLOUDS.ENABLED = false` で雲なし。
- **変えていないもの**: 当たりの部品（828 個のまま・Studio で計数）・街の戦い（FR-2C.8）・地区の区切り（`TownDistricts`）・保存・通信・凍結値。見た目のメッシュ（`Assets.FukuokaTown`）も変えていない。
- **変更ファイル**: `src/server/TownScenery.luau`（新規）、`src/server/FukuokaTown.luau`（海と地面の色・呼び出し）、`src/server/FukuokaAreas.luau`（看板 5 行）、`src/server/EnvironmentLighting.luau`（雲）、`src/shared/Config.luau`（`FUKUOKA_TOWN.SCENERY`・`LIGHTING.CLOUDS`）、`assets/studio/check_town_collision.luau`（新規）、`docs/DESIGN.md`、`feature_list.json`。
- **PASS**: `rojo build`（7.7.1）・`python scripts/check-kids-kanji.py`・`python scripts/check-luau-brackets.py`（52 個）。Studio（Edit・Rojo で同期・一時的に組み立てて撮影し削除・place は保存していない）: 街の組み立てがエラーなし／景色の部品 21 個で当たり・レイ・影のあるもの 0／当たりの部品 828 個のまま／雲が出る／前後の画面を同じ位置から撮影。
- **NOT RUN**: Studio の Play・2〜4 人・スマホ実機の FPS（雲と、すける板が増えた分の重さ）。景色の仕上げを足したあとの当たりの点検のやり直し（当たりの部品を変えていないので、数字は変わらないはず＝未確認）。
- **人間が Play で見る 5 項目**: (1) 扉を出て、門の下から街と空の雲が見え、床の色の帯で左・まっすぐ・右が分かる。(2) 海・池・川の色がちがって見える・浜に白い波の帯がある・海の向こうに島が見える。(3) 地名の看板が読める高さにある（高すぎないか）。(4) 街の戦い・地区のかけ声が今までどおり（帯や板につまずかない）。(5) スマホで重くなっていない（重ければ `SCENERY.ENABLED`・`CLOUDS.ENABLED` を false）。

## GYM-104 ジムの作り込み（明るさ・鏡・マシンの色分け・エプロンの帯・棚のグローブ・小物・壁の目地。アップロードなし）— Claude 2026-11-25

> 計画書 `docs/proposals/QUALITY_PASS_2026-11-25.md` 4 章の段階 1（オーナーの目標 2026-11-24・「おすすめで進めて」＝案 M）。ブランチ `claude/gym-104-decor`（計画のブランチ `claude/project-thread-smdbcw` の `81c818a` から・PC で作業）。

- **変えたこと（見た目だけ）**: (1) 明るさ: `Config.LIGHTING.EXPOSURE` 0.1 → -0.15・コントラスト 0.1 → 0.14・あざやかさ 0.08 → 0.12、ジムの実光源の強さ 1.6 → 1.35（床が白く飛ばない）。**屋外（街）にも同じ明るさがかかる**。(2) 鏡: 白い板に見えていたのを、黒いふちと青みのつやの板に（Glass のままだと室内で真っ白に見えたので SmoothPlastic に。映さない）。(3) マシン: 土台を明るい灰色の鉄・重りを濃い灰色・足の板をしま鋼板に。(4) リングのエプロン（台座の南と東）に濃い緑の帯と「ANCHORAGE」の文字（正面の看板と同じ、ふつうのフォントの文字だけ。マットの上は無地のまま）。(5) 西壁の棚にグローブ（玉 2 つで 1 組）とキックミット。(6) 時計・ラウンドタイマー・観葉植物 2 つ・給水機・ストレッチのマット 2 枚・窓ぎわの床の明るい帯。(7) 壁の縦の目地（0.9m きざみ）と巾木。
- **決まり**: 足した部品は全部「当たりなし・レイに当たらない・影なし」（`GymDecor.luau` の `deco`）。試合・ふっとび・リングアウトの判定、床のすべり、リングの大きさ・位置、光源の数（8・影つき 3）は変えていない。`Config.GYM_PLAN.DECOR = false` で作り込みの部品を出さない。
- **変更ファイル**: `src/server/GymDecor.luau`（新規）、`src/shared/GymPlan.luau`（`DECOR`・`PROP_MATERIALS` に色とつやの上書き・`LIGHTING.brightness`）、`src/server/GymProps.luau`（色・つや・すけ具合の上書きを受ける 9 行）、`src/server/WorldBuilder.luau`（呼び出し）、`src/shared/Config.luau`（`GYM_PLAN.DECOR`・`LIGHTING`）、`docs/DESIGN.md`、`docs/GYM_FLOORPLAN_SPEC.md`、`feature_list.json`。
- **Claude の解釈で決めたこと**: 図面に無い小物（時計・タイマー・植物・マット）の位置は仮置き。窓ぎわの明るい帯は光源ではなく、うすい色の板（太陽の向きを変えると街の見え方も変わるので、時刻は変えなかった）。Blender の写し（`anchorage_gym.blend`）は、この PR では直していない（ゲームのジムはコードで組み立てるので、動作に関係しない）。
- **PASS**: `rojo build`（7.7.1）・`python scripts/check-kids-kanji.py`・`python scripts/check-luau-brackets.py`（51 個）。Studio（Edit・Rojo で同期・サーバーと Shared のモジュールを一時的に複製して組み立て、撮影のあと削除。place は保存していない）: 6 つの組み立て（照明・躯体・設備・ライト・アリーナ・作り込み）がエラーなし／部品 272 → 358（作り込み 86。上限 450）／作り込みの部品で当たり・レイ・影のあるもの 0／光源 8・影つき 3 のまま／リングのマット（22.01 studs 角）と台座（22.73 studs 角）は当たりあり・位置と大きさは `GymPlan.PROPS` のまま（この PR で触っていない）／前後の画面を 4 つの同じ位置から撮影。
- **NOT RUN**: Studio の Play（保存先・テストアカウントの条件の確認が要る）・2〜4 人・スマホ実機の FPS。俯瞰のカメラでエプロンの文字や小物がじゃまにならないか、鏡の見え方、屋外の明るさは、Play では未確認。
- **人間が Play で見る 5 項目**: (1) 出現して、床が白く飛ばず、リング・サンドバッグ・鏡・棚のグローブが見分けられる。(2) 試合の俯瞰カメラで、エプロンの「ANCHORAGE」と棚の小物がじゃまにならない・マットは無地のまま。(3) 小物（植物・給水機・マット・明るい帯）をすりぬけて歩ける・リングのふっとびとリングアウトが今までどおり。(4) 扉から街へ出たとき、屋外が暗すぎない（明るさを下げたため）。(5) スマホで重くなっていない（重ければ `Config.GYM_PLAN.DECOR = false`）。

## QUALITY-PLAN-001 「行ってみたい福岡」品質向上の計画（ジムと街の作り込み・調査と計画だけ）— Claude 2026-11-25

> オーナーの目標（2026-11-24・コーディネーターの作業指示より）「世界の人が『福岡のジムと福岡の街に行ってみたい』と思えるクオリティ。ただし遊べること（スマホでも重くない、当たり判定が合う）を最優先」。進め方は「おすすめで進めて」（指示書より）。ブランチ `claude/project-thread-smdbcw`（main `8e7301c` から・PC で作業）。

- **作ったもの**: `docs/proposals/QUALITY_PASS_2026-11-25.md`（新規）。今の数字と観察・3 案（S／M／L。推奨は M）・上限（ジムの部品 450・街の三角形 110,000・画像 1024px を 2 枚まで）・段階（`GYM-104` → `TOWN-005`）・当たりの点検のやり方・止める場所。`feature_list.json` に `QUALITY-PLAN-001`・`GYM-104`・`TOWN-005` を追加。
- **今の数字（2026-11-25）**: ジムの部品 272（MeshPart 108）・光源 8（影つき 3）。街の部品 897（見た目のメッシュ 13）・見た目の三角形 58,072（Blender で計数）・画像 1 枚（1024px）。
- **確認のしかた**: Studio（Edit）でサーバーのモジュールを一時的に複製してジムと街を組み立て、10 枚を撮影して削除した。place は保存していない。Blender は `anchorage_gym.blend` と `fukuoka_town.blend` を開いて数えただけ（保存していない）。
- **Grok の批評**: 伏せた要約を `scripts/run-grok-critique.ps1` から 1 回（終了コード 0）。「建物の作り直しより、各地区の突き当たりの 1 枚」「目印を道しるべに」「水を 3 つに分ける」「季節を 1 つに」「鏡はふちと光沢だけ」「当たりの点検は飾りを足す前」を採用。マットの色の円は不採用（戦う場所は無地のまま＝オーナー承認 2026-11-23）。画面のふちの色・絵地図の切手・街の的は新しい遊びなので、この計画に入れない（計画書 8 章）。
- **Claude の解釈で決めたこと**: 遊びのルールを変えないので、競合の表（市場調査）は作らない。季節は春にそろえる案。ジムの作り込みはアップロードなし（コードの部品だけ）。街のアップロードと place の保存は、段階ごとにオーナーへ確認してから。
- **変えていないもの**: コード・`docs/SPEC.md`・`docs/SAFETY_MATRIX.md`。凍結値（§8-SMASH・S5）に関係しない。
- **PASS**: `python scripts/check-kids-kanji.py`・`python scripts/check-luau-brackets.py`・`python .claude/hooks/test_guard.py`・`rojo build`（下の PR に結果）。**NOT RUN**: Studio の Play・2〜4 人・スマホ実機（この段階はコードを変えていない）。
- **人間が見ること**: 計画書 2 章の案（推奨 M で進めている）・8 章の季節（春）・13 の「別の企画」に進むか。

## TOWN-004 地区のかけ声（街の地区で「その地区の技」を出すと、博多の言葉のかけ声と地区ごとの光）— Claude 2026-11-24

> オーナー（2026-11-24 22:10 JST）「…設計と実装を進めます。早く子どもたちに遊んでほしいと思える設計にして下しあ」・（22:17 JST）「オススメで進めて」＝設計書 7 章の 5（中身は Claude が案を出し、Ryota さんとコーチが決める）。設計は `docs/phase2/PHASE2_DESIGN.md` 4-3。フェーズ 2 の実装の 4 件目（Q・C・A のあと）。ブランチ `claude/town-004-district-calls`（main `4e09549` から・クラウドで作業）。

- **できること**: (1) 街の地区の中で「その地区の技」を出すと、出した子の画面だけに、博多の言葉の短いかけ声が 1 秒と少し出て、短い音が 1 つ鳴る。(2) 技を出した手や足に、地区ごとの光（天神＝ネオンの色／博多＝ちょうちんの色／大濠と百道＝水しぶき／太宰府と宝満山＝うめの花びら）。近くの子にも見える。(3) その地区のかけ声をはじめて聞いたときだけ、字が金色で「街のかけ声 発見！」＋ファンファーレ。(4) 「技」→「コンビノート」の下に「街のかけ声」。聞いたかけ声だけ、地区の名前と文が出る（まだの地区は出さない・押せない）。はじめて聞いたとき 1 回だけ「街のかけ声がノートにのったよ！」。(5) 街に入ったときの案内のあとに 1 行「街には、地区ごとの かけ声が あるよ」（どの技かは教えない）。
- **出し方は 2 つ**: 見せる技パネルで 1 つの技を出す（1 人でできる・モンコンなし）／街の戦いで当てる（街のモンコン）。つづけて出す技（ワンツー・シャドーなど）とコンビノートのコンビでは出さない（ボタン 1 つでいくつもの地区の技がまとめて当たらないように。Claude の判断）。
- **地区ごとの技とかけ声は Claude の案（確定待ち）**: `src/server/TownDistricts.luau` の `LIST`。天神＝ミドルキック「天神 ミドル、よかばい！」／博多＝ストレート「博多 ストレート、よかね！」／大濠と百道＝前げり「百道 前げり、すごかー！」／太宰府と宝満山＝ハイキック「ほうまんざん ハイキック、高かー！」。PC 側の別セッションの案と同じにした（「宝」は小 6 の漢字なので「ほうまんざん」とひらがなにした）。**Ryota さんとコーチが決めたら、この表だけを直す**（id は保存に残るので変えない）。
- **地区の区切り（新しく作った）**: 街の座標での四角 4 つ。数字は街を作る側と同じもとから取る（`FukuokaTown.LAND`・`FukuokaTown.RIVER`〔那珂川〕・`FukuokaAreas.TENJIN_WINDOW`）。天神 = x -50〜62・z 44〜140／博多 = 川の東（x -170〜-62・z 30〜250）／大濠と百道 = 天神の西（x 62〜190・z -11〜140。浜辺と浅い海も入る）／太宰府と宝満山 = 天神よりおく（x -50〜190・z 140〜250）。ふちから 2 studs 内側だけを地区とする（となりの地区との間に 4 studs の「どこでもない」帯）。扉の前の広場・川・地区の間・ホール・ジムでは出ない。重なったら表の上の行（今の数字では重ならない）。位置 → 街の座標は `FukuokaTown.toTown`（`TownKit` の `K.w` の逆）。
- **サーバーの判定**（`DistrictCallService`）: サーバーが受け付けた技の id と、サーバーが見たキャラクターの位置だけで決める。クライアントから「地区」「かけ声が出た」は受け取らない。新しい Remote は無い（`CombatEvent` に `districtCall`〔本人だけ・文と「はじめて」〕と `districtLight`〔場所と光の種類だけ・全員〕を足した）。同じ子のかけ声は 4 秒に 1 回まで（`Config.FUKUOKA_TOWN.CALLS.COOLDOWN`）。強さ・ダメージ・ふっとび・カメラは変えていない。
- **表の置き場**: 地区の区切り・地区ごとの技・かけ声の文は、サーバーだけに置いた（`Config` はクライアントにも配られるので置かない）。クライアントは、光の種類の名前 4 つと作り方だけを知っている。
- **保存**: `PlayerData` の版を 4 にして `calls`（[地区の id] = true）を足した。重ね方は「合わせた集合」。表に無い id も保存の表には残す。前の版（3）のサーバーが保存しても、知らない項目は残すので `calls` は消えない。DataStore への書き込みは今までどおり自動保存と退出時だけ。保存データを読めなかった回は、ノートにのせない・「発見！」「のったよ」を出さない（かけ声と光は出す）。
- **設計とちがう所（小さい）**: (a) 音は今ある音だけ（かけ声 = お題クリアの音・はじめて = ファンファーレ）。Claude は音を聞けない。(b) うめの花びら・水しぶきは、Roblox に最初から入っているきらきらの絵（`sparkles_main`）の色と動きを変えて作った。花びらの形そのものではない（新しい素材は上げていない）。(c) ノートは `Config.SMASH.COMBO.ENABLED = false` のときはページごと無いので、「街のかけ声」も出ない。
- **変更ファイル**: `src/server/TownDistricts.luau`（新規・地区の区切りと表）、`src/server/DistrictCallService.luau`（新規・判定と知らせ）、`src/client/DistrictCall.luau`（新規・かけ声の字と地区ごとの光）、`src/server/FukuokaTown.luau`・`src/server/FukuokaAreas.luau`（区切りのもとの数字と原点を外から読めるようにしただけ）、`src/server/PlayerData.luau`、`src/server/ShowMoveService.luau`、`src/server/SmashCombatService.luau`（街の命中の入口 4 行）、`src/server/StreetFightService.luau`（案内の 1 行）、`src/server/Main.server.luau`、`src/client/Hud.luau`（ノートの「街のかけ声」）、`src/client/SmashHud.luau`、`src/client/Main.client.luau`、`src/shared/Config.luau`（`Config.FUKUOKA_TOWN.CALLS`・`Config.BADGES.IDS.town_calls = 0`）、`docs/SPEC.md`（FR-2C.9）、`docs/DESIGN.md`、`docs/SAFETY_MATRIX.md`、`docs/BADGES.md`、`feature_list.json`、`.claude/skills/anchorage-server-authority/SKILL.md`。
- **バッジ（任意）**: `town_calls` は番号 0 のまま（何もしない）。作るのはオーナーの操作（`docs/BADGES.md`）。
- **PASS**: `rojo build`（7.7.1・Linux）、`python scripts/check-kids-kanji.py`、`python scripts/check-luau-brackets.py`（50 個）、`python .claude/hooks/test_guard.py`、`python scripts/check-mcp-sync.py`、`luau-compile`（変えた 14 ファイルの文法）、地区の区切りの単体の確かめ（Luau・目印の 12 か所が正しい地区になる／広場・川・地区の間の 7 か所はどの地区でもない／ふちの内と外／街の全体を 1 studs きざみでなめて重なりなし／4 地区の技がみんなちがう／知らない id を捨てる／ノートに技の id を送らない）。
- **NOT RUN**: Studio の Play・2〜4 人・スマホ実機。画面での見え方（かけ声の字・4 つの光・音・ノート）、街の中での地区の切れ目の体感、保存して入り直しても残ることは、まだだれも見ていない。Codex レビューはマージ直前に 1 回の予定。
- **人間が Play で見る 5 項目**: (1) 4 地区でそれぞれ、「技」のパネルからその地区の技を出すと、かけ声と地区ごとの光が出る（天神＝ミドルキック・博多＝ストレート・百道の浜辺＝前げり・太宰府や宝満山＝ハイキック）。ほかの技では出ない。(2) 扉の前の広場・川の橋の上・地区の間の道では出ない。地区をまたいだ所でまちがった声が出ない。(3) 「技」→「コンビノート」の下の「街のかけ声」に聞いた分だけが出る・入り直しても残る。(4) 2 人で街のモンコンを着けて、その地区の技を当てるとかけ声が出る・戦いが止まらない・かけ声の字は相手の画面に出ない（光は見える）。(5) スマホで字が読め、こうげきのボタンをかくさない・「光の演出：OFF」で字と光が出ない。あわせて、博多の言葉として自然か・からかいに聞こえないか。

## P2-COMBO-001 コンビノートとひみつのコンビ（コーチの号令・当てたコンビをサーバーが数えてのこす）— Claude 2026-11-24

> オーナー（2026-11-24 22:10 JST）「…設計と実装を進めます。早く子どもたちに遊んでほしいと思える設計にして下しあ」・（22:17 JST）「オススメで進めて」＝設計書 7 章の 3（数は見せない）・4（最後の技が当たれば成立）・5（中身は Claude が案を出し、Ryota さんとコーチが決める）。設計は `docs/phase2/PHASE2_DESIGN.md` 4-2。フェーズ 2 の実装の 3 件目（Q・C のあと）。ブランチ `claude/p2-combo-001-note`（main `b281003` から・クラウドで作業）。

- **できること**: (1) コンビの最後の技が当たると、当てた子の画面だけに、コーチの号令（例「ワン、ツー、ロー！」）とコンビの名前が 1 秒ほど出て、短い音が 1 つ鳴る。当てた手や足に短い光（0.5 秒・近くの子にも見える）。(2) ひみつのコンビをはじめて当てたときだけ、字が金色で「ひみつのコンビ 発見！」＋ファンファーレ。2 回目からはふつうの号令。(3) はじめてコンビが当たったとき 1 回だけ「コンビノートにのったよ！ 「技」のボタンから見られるよ」。(4) 「技」のパネルに「コンビノート」のページ。当てたことのあるコンビだけ、名前と技の並びが出る（ひみつには［ひみつ］の印）。まだのコンビ・全部の数・残りは出さない。(5) ノートのコンビをおすと、自分のキャラがその並びを見せる（試合の外だけ・当たりなし）。(6) 結果の画面の 1 行に「初めて ◯◯ が当たった！」。
- **コンビの表は Claude の案（確定待ち）**: `src/server/ComboBook.luau`。ふつうのコンビ 10 個（今ある「押すと名前が出る」10 個と同じ並び）と、ひみつのコンビ 5 個（ワンツー・フック・ロー／ロー・ワンツー／ワンツー・ロー・ハイ／ロー・ミドル・ハイ／ワンツー・フック・ハイ）。号令も案。**Ryota さんとコーチが決めたら、この表だけを直す**（id は保存に残るので変えない）。
- **サーバーの判定**（`SmashCombatService`）: サーバーが受け付けた技の id を、攻撃した子ごとに来た順に 4 つまで覚える。前の技から 1.4 秒（`Config.SMASH.COMBO.LINK_SECONDS`）より長くあいたら空にする。受け付けなかった攻撃は入れない。試合の切れ目・ふっとばされたとき・モンコンを外したときに空にする。命中のとき、その攻撃で終わる並びが表に合えば成立（途中は空ぶりでもよい・いちばん長い並びを取る・1 回の攻撃で 2 人に当たっても 1 回）。ジムの戦いだけ数える（街は数えない）。クライアントからコンビの id は受け取らない。新しい Remote は無い（`CombatEvent` に `combo`〔本人だけ〕と `comboLight`〔場所と色だけ・全員〕を足した）。強さ・ダメージ・ふっとびは変えていない。
- **ひみつの並びの置き場**: コンビの表はサーバーだけに置いた（`ReplicatedStorage` に置くと、クライアントから読める）。クライアントへ送るのは、当たったコンビの名前と号令、本人が当てたことのあるコンビの一覧だけ。
- **保存**: `PlayerData` の版を 3 にして `combos`（[コンビの id] = true）を足した。重ね方は「合わせた集合」。表に無い id も保存の表には残す（表を直した後・古いサーバーの保存で消さない）。前の版（2）に戻しても、前の版は知らない項目を残すので `combos` は消えない。
- **設計とちがう所**: (a) 設計書は「結果のときにメモリを更新」だが、**当たったその時にメモリのノートへのせる**ようにした（DataStore への書き込みは今までどおり自動保存と退出時だけ。命中のたびには書かない）。理由: 「コンビノートにのったよ」と出したのに、試合をとちゅうでやめるとノートに無い、とならないように。保存データを読めなかった回は、のせない・「のったよ」「発見！」を出さない。(b) 光は「光の演出：OFF」で消せるように、サーバーが場所と色だけを全員に知らせ、それぞれの画面で出す形にした。(c) 結果の画面の 1 行の順番を、設計書のとおり「じこベスト → はじめてのコンビ → はじめての技」にした（今までは「はじめての技 → じこベスト」）。(d) 声の音源・新しい音は足していない（今ある音だけ。Claude は音を聞けない）。
- **見つけたこと（直していない）**: 今のクライアントは、ハイキックの連打の間かく（1.0 秒）がコンビのつながりの時間（0.9 秒）より長いので、**「ワンツー・ハイ！」「ジャブ・ハイ！」「ロー・ハイ！」は、押したときの名前が今まで一度も出ていなかったはず**（コードの読み取り・Play では未確認）。サーバーの判定は 1.4 秒にしたので、当たれば号令は出る。押したときの名前も出すなら、クライアントの時間を別の PR で直す。また、相手がすぐ近く（4 studs 以内）だとキックがひざげりに変わるので、ローキックで終わるコンビは少し離れないと出ない。
- **変更ファイル**: `src/server/ComboBook.luau`（新規・コンビの表）、`src/client/ComboCall.luau`（新規・号令と光）、`src/server/SmashCombatService.luau`、`src/server/PlayerData.luau`、`src/server/SmashMatchService.luau`（結果の 1 行・バッジ）、`src/server/ShowMoveService.luau`（ノートのコンビを見せる）、`src/client/Hud.luau`（ノートのページ）、`src/client/SmashHud.luau`（知らせを受ける 5 行と require）、`src/client/SmashResult.luau`、`src/client/Main.client.luau`、`src/shared/Config.luau`（`Config.SMASH.COMBO`・`Config.SHOW_MOVES.NOTE`・`Config.BADGES.IDS.first_combo = 0`）、`docs/DESIGN.md`、`docs/SAFETY_MATRIX.md`、`docs/BADGES.md`、`feature_list.json`、`.claude/skills/anchorage-server-authority/SKILL.md`（Remote の表）。
- **バッジ（任意）**: `first_combo` は番号 0 のまま（何もしない）。作るのはオーナーの操作（`docs/BADGES.md`）。
- **PASS**: `rojo build`（7.7.1・Linux）、`python scripts/check-kids-kanji.py`、`python scripts/check-luau-brackets.py`、`python .claude/hooks/test_guard.py`、`python scripts/check-mcp-sync.py`、`luau-compile`（変えた 11 ファイルの文法）、コンビの表の単体の確かめ（Luau・クライアントのボタンの順番をまねて 14 個のコンビが出せること・いちばん長い並びを取ること・知らない id を捨てること）。
- **NOT RUN**: Studio の Play・2〜4 人・スマホ実機。画面での見え方（号令の字・光・音・ノートのページ）、保存して入り直しても残ることは、まだだれも見ていない。
- **人間が Play で見る 5 項目**: (1) コーチにパンチを 2 回つづけて当てると「ワン、ツー！」「ワンツー！」と光が出て、「コンビノートにのったよ」が 1 回出る。(2) 「技」→「コンビノート」に当てたコンビだけが出る・おすとその動きを見せる・入り直しても残る。(3) ひみつのコンビは押しただけでは名前が出ず、当てたときにはじめて金色の「発見！」が出る（例: パンチ・パンチ・パンチ・キックを少し離れて）。(4) 2 人以上で、号令と名前がほかの子の画面に出ない。(5) スマホで号令の字が読め、こうげきのボタンをかくさない・「光の演出：OFF」で字と光が出ない。

## P2-MONTHLY-001 今月の技（ジムのかべのボード・コーチの最初のお題・見せる技パネルの印）— Claude 2026-11-24

> オーナー（2026-11-24 22:17 JST）「オススメで進めて」＝フェーズ 2 設計書 7 章の 8 つとも「おすすめ」。C → A → P の順の 1 件目。ブランチ `claude/p2-monthly-001`（main `cda0006` から）。

- **変更ファイル**: `src/shared/Config.luau`（`Config.MONTHLY_MOVE`）・`src/shared/MonthlyMove.luau`（新規・月から技を決める）・`src/server/MonthlyMoveService.luau`（新規・属性とボード）・`src/server/WorldBuilder.luau`（ボード）・`src/server/Main.server.luau`（起動時に決める）・`src/server/SmashMatchService.luau`（練習の最初のお題・コーチの 1 行）・`src/client/Hud.luau`（パネルの「今月・」）・`docs/phase2/PHASE2_DESIGN.md`（状態を APPROVED に）。
- **しくみ**: サーバーの `os.time()` を日本の時間（+9 時間）に直して月を出し、`Config.MONTHLY_MOVE.TABLE` で技を決める。サーバーの起動と、試合・練習の受け付けのときだけ決め直す（試合の途中は変えない）。`ReplicatedStorage` の属性 `MonthlyMove` で配る。クライアントの時計・外部通信・保存は使わない。クライアントから受け取るものは増やしていない。
- **12 か月の表は Claude の案**（設計書 7 章の 5）。Ryota さんとコーチが決めたら `TABLE` を差しかえる。
- **ボードの位置**: 正面の壁の内側（図面 X 2.90・Y 0.83）、モニター（床から 2.1〜2.7m）の上、2.8〜3.4m。最初の案（2.68m から）はモニターと 2cm 重なったので上げた。
- **PASS**: `rojo build`（7.7.1）・`scripts/check-luau-brackets.py`（44 個）・`scripts/check-kids-kanji.py`・`.claude/hooks/test_guard.py`。Studio（Edit・Rojo で同期ずみ）で、変えた 7 個のスクリプトを `loadstring` で構文確認 → すべて OK。`MonthlyMove` の 12 か月がすべて正しい技の id・UTC 11/30 14:59 → 11 月・15:00 → 12 月（日本の 0 時で切りかわる）・2026-11-24 は「アッパー」(`uppercut`)・存在しない id は無効。
- **NOT RUN**: Studio の Play（ボードの見え方・コーチの 1 行・パネルの印）・Local Server 2〜4 人・スマホ実機・Codex レビュー（マージ直前に 1 回の予定）。
- **人間が Studio Play で見る 5 項目**:
  1. 出現してリングの方（北）を見たとき、正面の壁のモニターの上に「今月の技　アッパー」のボードが見え、モニターと重なっていない。
  2. 1 人で練習を始めると、コーチの頭の上に「今月の技は アッパー！」が 5 秒ほど出て、画面の案内にも同じ 1 行が出る。そのあと最初のお題がアッパーになる。
  3. アッパーを当ててお題をクリアすると、次のお題は今までどおり（まだ当てていない技から 1 つ・アッパー以外）になる。
  4. 見せる技パネルで、アッパーのボタンの名前の前に「今月・」が付いている（★ の印とも並んで読める）。
  5. 2 人の試合では、コーチもお題も出ない（今までどおり）。Output に赤いエラーが出ない。

## PHASE2-DESIGN-001 改訂 2 「早く遊ばせたくなる」見せ場を足す・作る順を Q → A → C → P に — Claude 2026-11-24

> オーナー（2026-11-24 22:10 JST）「ターゲットが遊べないの理解したうえで設計と実装を進めます。早く子どもたちに遊んでほしいと思える設計にして下しあ」。ブランチ `claude/phase2-design-wow`（main `cda0006` から・クラウドで作業）。

- **直したもの**: `docs/phase2/PHASE2_DESIGN.md`。0-1 章「はじめの 10 分」（場面の表）、4-4「Q きめ技フラッシュ」（`P2-FINISH-001`・ふっとばした一しゅんの見せ方）、今月の技・コンビ・地区のかけ声の「見せ場」、作る順（Q → A → C → P）、7 章にオーナーの決定を記録。状態を APPROVED に。
- **Claude の解釈**: オーナーの言葉を「小 5 がまだ入れないと分かったうえで待たずに作る」「おすすめの順で実装に進む」と読んだ。7 章の 3〜8 はおすすめの形で進める。
- **Codex のレビュー**（PR #52・1 回・対象 `96be1f8`）: P1 が 1 件（Q のカメラのよりは凍結値 S5 の変更）・P2 が 1 件（見ている子への知らせは今のコードに無く、やられた子にも出てしまう）。コードで確かめて、Q を「字と光だけ・ふっとばした子の画面だけ・カメラは動かさない」に直した。カメラをよせる版は、S5 の正式な改訂をオーナーが決めてからの別あつかい（設計書 7 章の 9）。
- **変えていないもの**: コード・`docs/SPEC.md`・`docs/SAFETY_MATRIX.md`・`feature_list.json`。
- **PASS**: なし（設計だけ）。**NOT RUN**: `rojo build`・Studio・2〜4 人・スマホ実機・小 5 の試遊。改訂 2 の分は Grok の批評なし。

## P2-FINISH-001 きめ技フラッシュ（ふっとばした一しゅんの見せ場・字と光と音だけ）— Claude 2026-11-24

> オーナー（2026-11-24 22:10 JST）「ターゲットが遊べないの理解したうえで設計と実装を進めます。早く子どもたちに遊んでほしいと思える設計にして下しあ」。設計は `docs/phase2/PHASE2_DESIGN.md` 4-4（改訂 2・PR #52）。フェーズ 2 の最初の実装（作る順 Q → A → C → P の Q）。ブランチ `claude/p2-finish-001-flash`（main `d865adb` から・クラウドで作業）。

- **できること**: 相手（コーチでも）をリングの外へふっとばした一しゅん、**ふっとばした子の画面だけ**に、大きく技の名前（例「ハイキック！」）と小さく「リングアウト！」が 1 秒ほど出る。当てた手や足から、向いている方へ光の線が 1 本のびて 0.6 秒で消える。短い音を 1 つ重ねる（今あるお題クリアの音）。
- **出さないもの**: ふっとばされた子・見ている子の画面には出さない（サーバーの知らせ `ringoutCredit` は、ふっとばした子にしか送っていない）。名前（だれが・だれを）は出さない。**カメラは動かさない**（凍結値 S5 のまま。切りかえスイッチも入れていない）。街の戦いにはリングアウトが無いので出ない。
- **「光の演出：ON／OFF」**: 「遊び方」の画面の下の段に足した（「音：ON／OFF」と同じ形・保存しない）。OFF のあいだは字と光を出さない（音は「音：ON／OFF」にしたがう）。光は 1 回ふわっと出て消えるだけで、点めつしない。設計書は「光のえんしゅつ」と書いているが、「演」は小 5 で習う漢字なので、画面の文言の決まり（小 5 までの漢字は漢字で）に合わせて「光の演出」にした。
- **変更ファイル**: `src/client/FinishFlash.luau`（新規・見せ場の本体）、`src/client/SmashHud.luau`（`ringoutCredit` を受け取る 2 行と require）、`src/client/Hud.luau`（「遊び方」のボタン）、`src/client/ClientState.luau`（`lightFx`）、`src/client/Main.client.luau`、`src/shared/Config.luau`（`Config.SMASH.FINISH`）、`src/server/SmashCombatService.luau`（`ringoutCredit` に `gesture` を足すだけ）、`docs/DESIGN.md`、`docs/SAFETY_MATRIX.md`、`feature_list.json`、`docs/phase2/PHASE2_DESIGN.md`（7 章に決定の 1 行）。
- **サーバーと通信**: 新しい Remote・新しい判定・保存はなし。`ringoutCredit`（サーバー → ふっとばした本人）に、サーバーが覚えている「当てた技の id」（`lastHitBy` の `gesture`。受け付けのときに許可リストで確かめた物・結果の「見える一げき」と同じ）を足しただけ。クライアントは、攻撃の技の id のときだけ名前を出す。凍結値（§8-SMASH・S5）に関係しない。
- **設計とちがう所（小さい）**: 光の線は「ふっとんだ相手の場所」ではなく「自分の向いている方」へのびる（サーバーから場所を送らず、技の id だけにするため）。専用の新しい音は足さず、今ある音を使った（Claude は音を聞けない。合うかは人の耳で）。
- **PASS**: `rojo build`（7.7.1・Linux）、`python scripts/check-kids-kanji.py`、`python scripts/check-luau-brackets.py`、`python .claude/hooks/test_guard.py`、`luau-compile`（変えた 7 ファイルの文法）。
- **NOT RUN**: Studio の Play・2〜4 人・スマホ実機。画面での見え方（字の大きさ・光の線の向き・音）は、まだだれも見ていない。
- **人間が Play で見る 5 項目**: (1) コーチをリングの外へふっとばすと、技の名前と「リングアウト！」と光の線が出て、すぐ消える。(2) そのあと技が今までどおり出せる（操作も試合の時間も止まらない）。(3) 2 人以上で、やられた側と見ている側の画面に出ない。(4) スマホで字が技のボタンをかくさない。(5) 「遊び方」の「光の演出：OFF」で字と光が出ない・「ON」で戻る。あわせて、同じ子ばかりをねらうことをほめる形に見えないか。

## PHASE2-DESIGN-001 フェーズ 2 の設計書（小学 5 年生向け・設計だけ）— Claude 2026-11-24

> オーナー（2026-11-24 21:46 JST）「本プロジェクトのフェーズ2を設計します。ターゲットは小学校5年生です。…」→ コーディネーターの作業指示に「作って」（21:47 JST）。ブランチ `claude/phase2-design`（main `093da15` から・クラウドで作業）。

- **作ったもの**: `docs/phase2/PHASE2_DESIGN.md`（新規）。4 つの目的ごとの気持ちの流れ・案 16 件・優先順位・最初の 3 件（C 今月の技／A コンビノートとひみつのコンビ／P 地区のかけ声）のくわしい設計・ジムの中の施策・測り方・オーナーに決めてほしいこと 8 つ。
- **変えていないもの**: コード・`docs/SPEC.md`・`docs/SAFETY_MATRIX.md`・`feature_list.json`。凍結値（§8-SMASH）に当たる案（90 秒の試合など）と、撤去の決定に当たる案（コーチのミット）は「仕様変更が必要」と分けた。
- **Grok の批評**: 伏せた要約を `scripts/run-grok-critique.ps1` から 1 回（PC・終了コード 0）。B（街のひみつスポット）を最初の 3 件から外す・コーチの号令・ジムの施策の量をしぼる、などを反映（設計書 9 章）。
- **Claude の解釈で決めたこと**: 最初の 3 件の入れかえ（B → P）。コンビは「最後の技が当たればよい」。ひみつの数は見せない。どれもオーナーの選択待ち（設計書 7 章）。
- **Codex のレビュー**（PR #51・`@codex review` 1 回・対象 `9c08486`）: P0・P1 なし、P2 が 3 件（コンビの順番のサーバーとクライアントのずれ・地区の区切りが今のコードに無い・バッジの数の読み方）。3 件ともコードで確かめて設計書に反映（10 章）。反映後の再レビューはしていない。
- **PASS**: なし（設計だけ）。**NOT RUN**: `rojo build`・Studio・2〜4 人・スマホ実機・小 5 の試遊・市場調査（競合 5 本の表）。
- **人間が見ること**: 設計書 7 章の 8 つ。とくに 1（16 歳未満に開く道）と 2（最初の 3 件）。

## HOTFIX main の Config.luau の「}」が 1 つ消えていたのを戻す・CI にかっこの確認を足す — Claude 2026-11-24

> PC の Studio のスレッドの報告（2026-11-24 08:57 JST）: `src/shared/Config.luau` が構文エラー（`Config.FRIENDS` の閉じかっこが無い）で、クライアントもサーバーも読みこめない。ブランチ `claude/hotfix-config-brace`（main から）。

- **原因（Claude のまちがい）**: BADGE-001 のブランチに main を取りこんだとき、`Config.luau` の取りこみの印を消す直し（60fb7c3）で、`Config.FRIENDS` の `}` と空行を落とした。そのまま PR #49 が main に入った（33ecf70）。`rojo build` は Luau の中身を読まないので、CI は通ってしまった。Codex レビューでも見つからなかった。
- **影響**: main の `Config.luau` が読みこめず、ゲーム全体が動かない状態。**公開はされていない**（PC のスレッドの報告）。
- **直し**: `}` と空行を戻した。
- **二度と起こさない手当て**: `scripts/check-luau-brackets.py`（新規）を CI に足した。`src/` の `.luau` について、取りこみの印（`<<<<<<<` など）の残りと、コメント・文字列をのぞいた `( ) { } [ ]` の対応を確かめる。本物の構文チェックではない（Studio の Output の代わりにはならない）が、今回の種類のまちがいは止まる。こわれた main の状態で NG になることを確かめた。
- **PASS**: `python scripts/check-luau-brackets.py --self-test`・`python scripts/check-luau-brackets.py`（41 個）・`rojo build`（7.7.1）・`python scripts/check-kids-kanji.py`・`python .claude/hooks/test_guard.py`。
- **NOT RUN**: Studio の Play（PC のスレッドに確認を頼む）。
## SOUND-001 効果音と BGM（Roblox と契約した会社のプロの音源）— Claude 2026-11-24

> オーナー「おすすめで進めてください」（2026-11-23 21:00 JST）。最初は式で作った自作の音だったが、オーナー「BGM も効果音もクオリティが低いので、プレステ5並みの音響にして」（2026-11-24 04:07 JST）で作り直した。ブランチ `claude/sound-001`。

- **音の出どころを変えた**: 自作の音（`assets/audio/`）をやめて消した。Roblox のクリエイターストアにある、Roblox と契約した会社の音源だけを使う（効果音＝Pro Sound Effects・音楽＝APM Music）。自分では上げない。番号と名前の一覧は `docs/SOUND_CREDITS.md`。ほかのユーザーが上げた音は使わない（検索の上位に、ほかのゲームから取った音がまじっていた）。
- **鳴らし方を良くした**（`src/client/SoundFx.luau`）: 技の音 4 種・軽い当たり 6 種・強い当たり 5 種から、鳴らすたびに 1 つを選び、速さも ±6% ゆらす。BGM は 2 曲（ジムと街・試合中）を 1.2 秒かけて入れかえる。試合の終わりはファンファーレに、はく手と声えんを小さく重ねる。
- **そのほかは前と同じ**: クライアントだけ・サーバーと通信と保存は変えていない・凍結値（§8-SMASH）に関係しない。「遊び方」の画面に「音：ON／OFF」（保存しない）。ほかの人の技と当たりの音は、その人のいる場所で鳴る。
- **PASS**: `rojo build`（7.7.1・Linux）、`python scripts/check-kids-kanji.py`、`python .claude/hooks/test_guard.py`。
- **NOT RUN**: Studio の Play（音が読みこめるか・重なり・音量）・2 人以上・スマホ実機。**Claude は音を聞けないので、名前と長さで選んだ**。聞こえ方（BGM に歌が無いか・当たりの音が痛そうでないか）は人の耳での確認が要る。
- **人間が Play で見る 5 項目**: (1) 技を出すと風を切る音、当たるとグローブの音が 1 回ずつ鳴り、毎回少しちがう。(2) 試合のはじまりにゴング、終わりにファンファーレとはく手。(3) ジムの BGM が、試合が始まると試合の曲になめらかに変わり、終わると戻る。(4) 「遊び方」の「音：OFF」で全部止まり、「音：ON」で戻る。(5) BGM に歌が入っていない・当たりの音がこわくない。

## BADGE-001 記念のバッジ 3 つ（勝ち負けに関係しない・番号を入れるまでは何もしない）— Claude 2026-11-23

> オーナー「おすすめで進めてください」（2026-11-23 21:00 JST。人気の格闘ゲームと比べて足りない機能の 3 番）。ブランチ `claude/badge-001`（main から・クラウドで作業）。

- **入れたもの**: `src/server/BadgeAwards.luau`（新規・サーバーだけ）。Roblox 公式のバッジを 3 つ: 「はじめての試合」（試合〔コーチとの練習も〕を 1 回さいごまで遊んだ）・「福岡の街へおでかけ」（街にはじめて入った）・「9つの技」（9 つの技を全部当てたことがある）。順位・勝ち数・ふっとばした数は使わない。
- **しくみ**: わたすかどうかはサーバーが決める（クライアントからの通信は無い）。先に `UserHasBadgeAsync` で持っているか聞き、持っていなければ `AwardBadge`。同じバッジは 1 回の遊びで 1 回だけ確かめる。失敗しても遊びには関係ない。保存データには足していない（`PlayerData.landedAll` は読むだけ）。
- **呼ぶ場所**: 試合の結果（`SmashMatchService` の `announceResult`）と、街に入ったときの 1 回の案内（`StreetFightService`）。
- **バッジを作成ずみ（2026-11-24）**: オーナーが名前と絵を承認（04:08 JST「そのほかはオッケーです」）→ Creator Hub で 3 つ作成（アクティブ）→ `Config.BADGES.IDS` に番号を入れた（first_match=1115655392555497・town_walk=772727022126840・all_moves=749672823013734）。以下は作る前の記録。
- **（作る前）**: `Config.BADGES.IDS` は全部 0。バッジを作るのは Creator Hub でのオーナーの操作（`docs/BADGES.md` に名前・説明・絵・手順）。絵は `assets/badges/gen_badges.py` が図形だけで描いた 3 枚。
- **文書**: `docs/SPEC.md` FR-3.1 に feature id。`docs/SAFETY_MATRIX.md` に行を追加（判定は空）。
- **PASS**: `rojo build`（7.7.1・Linux）、`python scripts/check-kids-kanji.py`、`python .claude/hooks/test_guard.py`。
- **NOT RUN**: Studio の Play・公開中のゲームでバッジがもらえるか（番号が入ってから）。
- **人間が Play で見る 5 項目**: (1) コーチとの練習を 1 回終えると「はじめての試合」がもらえる。(2) 街に出ると「福岡の街へおでかけ」がもらえる。(3) 9 つの技を全部当てたあとの試合の終わりに「9つの技」がもらえる。(4) 2 回目は何も出ない。(5) Output にエラーが出ない。
## FRIEND-001 「友だちをよぶ」ボタン（Roblox 公式のさそう画面）— Claude 2026-11-23

> オーナー「おすすめで進めてください」（2026-11-23 21:00 JST。人気の格闘ゲームと比べて足りない機能の 2 番）。ブランチ `claude/friends-001`（main から・クラウドで作業）。

- **入れたもの**: 右上の小さなボタンの 5 つ目「友だちをよぶ」（`src/client/Hud.luau`・`Config.FRIENDS`）。押すと Roblox 公式のさそう画面（`SocialService:PromptGameInvite`）が開く。相手を選ぶのも送るのも Roblox の画面の中で、このゲームは名前・相手・文面を受け取らない・保存しない・サーバーへ送らない。さそえないとき（`CanSendGameInviteAsync` が false・失敗）は「今は友だちをよべないよ」と出す。モンコンを着けている間は出さない。連打は 3 秒に 1 回。
- **サーバーは変えていない**。新しい通信・保存も無い。凍結値（§8-SMASH）に関係しない。
- **オーナーの操作（まだ）**: Creator Hub で「プライベートサーバー」を許可して無料（0 Robux）にする（`docs/PUBLISH_CHECKLIST.md` 2 章の 8）。今どうなっているかは Claude からは見えていない。
- **文書**: `docs/SPEC.md` FR-3.3 に feature id を記入。`docs/SAFETY_MATRIX.md` に行を追加（判定は空）。
- **PASS**: `rojo build`（7.7.1・Linux）、`python scripts/check-kids-kanji.py`、`python .claude/hooks/test_guard.py`。
- **NOT RUN**: Studio の Play（Studio ではさそう画面が出ないことがある）・公開中のゲームでの確認・スマホ実機。
- **人間が Play で見る 5 項目**: (1) 右上に「友だちをよぶ」が出て、ほかの 4 つのボタンと重ならない（スマホの横向きでも）。(2) 押すと Roblox のさそう画面が開く。(3) 友だちに届いたさそいから同じサーバーに入れる。(4) モンコンを着けている間はボタンが消える。(5) さそえないアカウントでは「今は友だちをよべないよ」と出る。

## P0-SAFETY-003 「スタッフに知らせる」を ON に（Codex の指摘を反映）— Claude 2026-11-23

> オーナー「Slack通知もONにして」（2026-11-23 18:41 JST）・「進めてください」（ブランチ `claude/slack-on`・19:01）。Slack を見るのはオーナー本人・即時。説明文の追記はオーナー承認済み（「説明文OK」）。

- **Codex（`scripts/run-codex-review.ps1`・ID `SAFETY-P0-003` A1・HEAD `074c5a9`）の判定は「有効化は保留」**。直したこと: (1) 制限を UserId で数え、入り直しても戻らない（60 秒に 1 回・このサーバーで 3 回）。送れなかった分は数えない（Slack の不調でほかの子の枠が減らない）。(2) 送る中身を「選んだ種類」と固定の文だけに（人数・サーバーの番号・試合の状態・時刻をやめた。少人数で照らし合わせて子どもを推測できないように）。(3) 画面で「送っているよ」「送ったよ（すぐ見られないこともあるので Roblox の通報も）」「今は送れなかったよ」「ここではもう知らせたよ」を出し分け、選ぶ前のパネルにも Roblox の通報を案内。(4) Slack が 429 を返したら `Retry-After`（無ければ 30 秒）のあいだ送らない・同時に送るのは 2 つまで・退出した人には知らせない。(5) ログは失敗の種類・HTTP の番号・Slack の短いエラー符号だけ（エラーの文面と秘密は出さない・5 分に 1 回）。
- **規約・文書**: 13 歳未満の体験から外部サービスへ送ることの規約への当てはめは未確認（Codex）。`docs/SAFETY_MATRIX.md` の「外部通信」に例外を書き、2026-11-18 の PASS と分けた（新しい判定は人が書く）。`P0-SAFETY-003` の行に送る項目・送り先・見る人を書いた（Slack の保存期間と閲覧できる人は未記入＝オーナー）。`docs/PUBLISH_CHECKLIST.md` の外部通信の行と説明文の案を更新。`docs/SPEC.md` 5 章「HttpService（MVP）」への例外の書き足しは Claude が編集できないのでオーナー（文案は PR 本文）。
- **オーナーが済ませたこと（Claude が確認）**: Creator Hub の Secrets に `SLACK_REPORT_WEBHOOK`（ドメイン `hooks.slack.com`）を登録（Open Cloud の一覧で確認）・Allow HTTP Requests を ON（Studio で `HttpEnabled=true` を確認）・Studio の Local Secrets に登録。
- **PASS**: `rojo build`。Studio（Play・作成者のアカウント・保存の項目は変えない操作だけ）で、クライアントから `ReportNotify` を送ると、サーバーが `hooks.slack.com` へ送り、「送っているよ…」→結果のお知らせが出る。パネルが作られる（`ENABLED=true`）。
- **Slack への到着（2026-11-23 19:27 JST）**: 最初は Slack が HTTP 404 を返した（Local Secrets の中身の形）。オーナーが Secrets を更新したあと、もう一度送ると「送っているよ…」→「送ったよ…」（Slack が 2xx）・60 秒以内の 2 回目は「少し待ってから」: **PASS（Studio・Local Secrets）**。Slack のチャンネルに届いたかの目での確認はオーナー。MCP の `execute_luau` から直接 HTTP を呼ぶと「Assistant HTTP permissions are not configured」で止まるので、確認はゲームの RemoteEvent 経由で行う。
- **NOT RUN**: 公開中のゲームでの送信・2 人以上・スマホ実機。

## OPS-003 開発ハーネスのルールとテンプレートを、ほかのプロジェクトでも使える形に — Claude 2026-11-23

> オーナー「現在の開発ハーネス体制は他のプロジェクトでも使えるようルール化してください」（2026-11-23 17:06 JST）。ブランチ `claude/harness-rules-template`（main から・クラウドで作業）。文書とテンプレートの追加だけで、ゲームのコード・このリポジトリ自身の `.claude/`・CI は変えていない。

- **追加したファイル**: `docs/harness/README.md`（入口と入れ方）、`HARNESS_RULES.md`（汎用版のルール）、`EXAMPLE_ROBLOX.md`（このプロジェクトでの当てはめと、Roblox に固有の決まり）、`install.py`（テンプレートを別のリポジトリに写す）、`templates/`（`CLAUDE.md`・`AGENTS.md`・マージの手順書・`settings.json`・guard 一式・CI・PR テンプレート・`progress.md`・`feature_list.json` のひな形）。
- **しくみ**: テンプレートの guard は、このリポジトリの `.claude/hooks/guard.py` の判定をそのまま使い、プロジェクトに固有の値（保護ブランチ・リモート・凍結ファイル・受け入れフラグ・直接起動させない CLI）だけを `guard_config.json` に出した。凍結ファイルは Edit／Write でも止めるようにした（元は `settings.json` の deny だけ）。
- **自分の解釈で決めたこと（Claude の解釈）**: (1) 置き場所は `docs/harness/`。(2) フォルダ名を `dot-claude`・`dot-github`、ファイル名を `*.template.md` にした（このリポジトリの中で本物の設定として読み込まれないように）。(3) Codex・Grok の起動スクリプト（Windows 用）と `/team-cycle` はテンプレートに入れず、`EXAMPLE_ROBLOX.md` から場所を案内するだけにした（PR の `@codex review` で足りるプロジェクトが多いため）。(4) 作業 ID は仮に `OPS-003`（`feature_list.json` には足していない）。
- **PASS**: `python docs/harness/templates/dot-claude/hooks/test_guard.py`（457 件 ALL PASS。元の 448 件はそのまま、凍結ファイルと既定の設定の 9 件を追加）。`python .claude/hooks/test_guard.py`（ALL PASS・変えていない）。`python scripts/check-mcp-sync.py`（ALL PASS）。`python scripts/check-kids-kanji.py`（OK）。空のリポジトリに `install.py` で入れて確認: 12 ファイルが写る・`{{PYTHON}}` が置き換わる・入れた先で guard のテストが ALL PASS・`main` の上の編集と `git push origin main` と force push が止まる・作業ブランチの上の編集と `git push -u origin <いまのブランチ>` は通る。
- **NOT RUN**: Windows での `install.py` と guard（Linux のクラウドで確かめた。元の guard は Windows の CI で通っている）。実際の別プロジェクトへの導入。Claude Code の本物のセッションでフックが呼ばれること（フックの入力を手で渡して確かめた）。`rojo build`（コードを変えていないので、CI に任せる）。

## TOWN-003 博多駅・百道も PLATEAU で作り直す・壁の向きの直し（段階 3）— Claude 2026-11-23

> オーナー「他の地区もPLATEAUで作り直してください」（2026-11-23 17:55 JST）。あわせて、PR #41 の Codex の P2（凹んだ形・段のある建物で壁が裏返る）を直す。ブランチ `claude/town-plateau-normals`（PR #41 のマージ後の main から）。

- **データがある所・無い所**: G空間情報センターの一覧で、福岡県の PLATEAU は福岡市・北九州市・大牟田市・久留米市・飯塚市・宗像市・古賀市・うきは市・筑前町だけ。**太宰府市（宝満山も）は無い**ので、オーナーに補い方を相談中（国土地理院の標高データ・基盤地図情報の建物の輪郭など）。福岡市の中でも、百道（福岡タワー・ドームのまわり）は LOD1（箱の形）だけで、福岡タワーは建物として入っていない。ドームは平らな屋根の箱になるので使わない。大濠公園は池と公園で建物がほとんど無いので、今の作り方のまま。扉の前の広場（長浜）は、ジムの実際の場所のまわりを細かく再現しないため、今のまま。
- **変更ファイル**: `assets/blender/plateau_town.py`（`plateau_tenjin.py` を地区ごとの切り取り `PATCHES` に作り直した・天神の結果は前と同じ当たりの箱 102 個）、`assets/design/plateau_hakata.json`・`plateau_momochi.json`（新規）、`src/shared/PlateauLayout.json`（新規・範囲と当たりの箱・駅ビルの西の面）、`assets/design/tenjin_plateau.json`（箱の形の建物の底の面を「地面」に分ける）、`assets/blender/build_fukuoka_town.py`、`src/server/FukuokaAreas.luau`・`FukuokaTown.luau`、FBX・`fukuoka_town.blend`・`assets/manifest.json`。
- **博多駅**: 駅ビルの中心を街の (-145.5, 108) に置き、範囲 x −163〜−86・z 74〜147 の 30 棟（15 棟は LOD2）と道路の面 28。駅ビルは実物の大きさ（約 114 m × 246 m・高さ約 63 m）。前の手作りの駅・駅前の広場（ふん水・ベンチ・街灯）・バスのりば・通りの門は取りのぞき、駅ビルの西の面（博多口）に大きな時計と駅の名前の看板（地名だけ）を付けた。高架の線路と新幹線・五重の塔・運河のまち・お祭りの神社・空港は今のまま。
- **百道**: 福岡タワーの根もとを街の (132, 26) に合わせ、浜ぞいの大通りより南（x 84〜136・z 43〜67）の 10 棟と道路の面 3。タワー・博物館・ドームは手作りのまま。
- **ふつうの建物**: PLATEAU の範囲にかかる建物（博多 6・百道 4）は作らない。乱数は同じだけ使うので、残りの並びは前と同じ（Studio で前の版と位置を照合して一致）。Blender の CSV でも同じ数だけ省く（Luau と同じ判定）。
- **壁の向き（Codex の P2）**: 壁の外向きを「建物の中心から面の中心へ」で決めていたので、凹んだ形・段のある建物（例 `7cae3b87`）で裏返っていた。CityGML の面の頂点の順（外から見て反時計回り）から外向きを求めるようにした。街の座標は x = −東・z = −北 で左右が入れかわるので、向きを逆にする（天神の 1,515 面で、建物の中心から決めた向きと 1,261 面が一致・ちがう 254 面は凹んだ所と段の所）。箱の形（LOD1）の建物の底の面が「屋根」に入っていた（標高が 0 からでないため）のも直した。
- **重さ**: 街全体で三角形 約 6.0 万（目安 12 万）。
- **PASS**: Blender（MCP）で組み立て・博多駅・百道・天神の見た目・FBX 書き出し。`rojo build`。`python scripts/check-kids-kanji.py`。Studio（Edit）でモジュールを複製して一時的に組み立て（`require` のキャッシュを避ける）、PLATEAU の当たり 142 個（天神 102・博多 30・百道 10）・PLATEAU の箱の中に別の当たり 0・ふつうの建物の位置が前の版と一致（太宰府 12/12・大濠と百道 8・博多 14、すべて前の版にある位置）を確認し、削除した。
- **アップロード（オーナー「進めてよいです」2026-11-23 18:13 JST）**: 道 v3 rbxassetid://120999485431227・天神 v4 rbxassetid://104802861878875・博多 v3 rbxassetid://96783217548841・大濠と百道 v3 rbxassetid://126855782795092（審査 Approved）。`ReplicatedStorage.Assets.FukuokaTown` を作り直し、Studio（Edit）で博多駅の見た目（時計・看板・博多口のビル）を画面キャプチャで確認、`save_place` version **132**（名前は変えていない）。
- **宝満山（オーナー「おすすめで大宰府と宝満山もすすめてください」18:02 JST）**: 太宰府市は PLATEAU が無いので、国土地理院の標高タイル（DEM10B・ズーム 14）から山頂のまわりの等高線（標高 200〜760 m の 9 本）を 24 方向で測り、段ごとのでこぼこの比を前の円柱の半径にかけた多角形の段にした（`assets/blender/dem_homan.py` → `src/shared/HomanShape.json`。Luau の当たりと Blender の見た目が同じ表を使う）。実物の高さ（約 860 m ＝ 230 studs）は高すぎるので、1 段 5 studs・9 段（のぼれる高さ）はそのまま。比は 0.8〜1.22 におさえ、太宰府の回廊・道・陸のはしに入らないようにし、段のふちは 2.6 studs 以上・てっぺんは半径 7 以上。当たりは段ごとに 24 枚の三角の板（くさび 2 つずつ・合わせて 432）。山の木は前と同じ数で、位置は表に入れた（乱数は宝満山がいちばん最後なので、ほかの地区の並びは変わらない）。お社・鳥居・登り口の坂・石段は、段の形に合わせて置き直した。
- **太宰府天満宮のまわり**: 地図の建物の輪郭（基盤地図情報）はダウンロードに利用者の登録が要るので使っていない（登録は Claude が作らない）。今の境内（鳥居 → 心字池の 3 つの橋 → 楼門 → 本殿、東に博物館）は実物の並びと同じ順なので、今のまま。建物はくぐれる大きさにするため実物より大きい。
- **宝満山の確認（Studio・Edit）**: 一時的に組み立て、段の当たりを 35,897 点のレイで確かめて、表の多角形との食いちがい 0（つなぎ目のすき間と、二等辺三角形でくさびの向きを誤る点を直したあと）。石段の線にそった高さの上がり方は 1 点ごと最大 0.33 studs。
- **アップロード（オーナー「アップロードしてよいです」2026-11-23 18:20 JST）**: 太宰府と宝満山 v4 rbxassetid://77630638884711（審査 Approved）。`Assets.FukuokaTown.DazaifuHoman` を差し替え、Studio（Edit）で境内と宝満山の見た目を画面キャプチャで確認、`save_place` version **134**（名前は変えていない）。
- **NOT RUN**: Studio の Play・スマホ実機。

## TOWN-003 天神を PLATEAU の実物の形と高さで作り直す（段階 2）— Claude 2026-11-23

> オーナー「リアリティが弱いです。ONEビルや天神ビジネスセンターなど最新の天神の街並みを詳しく再現してください。」→「Blenderやその他のツールを使って全く同じ建物を再現することはできませんか？」→「ダウンロードしてよいです」（2026-11-23）。ブランチ `claude/town-tenjin-real`（PR #41・アップロードがすむまでマージしない）。

- **データ**: 国土交通省 PLATEAU「3D都市モデル 福岡市（2024年度）」の CityGML（建物 bldg・道路 tran、3 次メッシュ 50303301/02/11/12）。ZIP 全体（約 1 GB）は落とさず、HTTP の Range で必要なファイルだけ取り出した（作業用フォルダ・リポジトリには入れない）。ライセンスは PLATEAU Site Policy（CC BY 4.0 相当）。出典「3D都市モデル（Project PLATEAU）福岡市（2024年度）／国土交通省」を `assets/manifest.json`・`src/shared/TenjinLayout.json`・`assets/design/tenjin_plateau.json` に記録。
- **変更ファイル**: `assets/blender/plateau_tenjin.py`（新規・CityGML → 街の座標）、`assets/design/tenjin_plateau.json`（新規・見た目用の面と道路）、`src/shared/TenjinLayout.json`（当たり用の箱 102 個・ワンビル・大名ガーデンシティ・公園）、`assets/blender/build_fukuoka_town.py`（PLATEAU の建物と道路を貼る・天神の中は自分の道・横断歩道・車・街灯を置かない）、`src/server/FukuokaAreas.luau`（PLATEAU の箱を当たりに・`inTenjinWindow`/`inTenjinBuilding`・天神の中の車・街灯・ベンチの当たりを外す・屋台を中洲の側へ）、`src/server/FukuokaTown.luau`（天神の道の当たりを範囲の外だけに）、`assets/meshes/town/*.fbx`・`assets/blender/fukuoka_town.blend`・`assets/manifest.json`。
- **変換**: 天神の通りは東から北へ約 16 度かたむいているので、−16 度まわして街の軸にそろえた。縮尺 26/97 stud/m（水平・高さとも）。天神交差点を街の座標 (0, 104) に置き、範囲 x −50〜62・z 44〜140 に収まる建物だけ（2 m より低いものは省く）。102 棟（69 棟は LOD2 で屋根や段の形まで）・道路の面 86。
- **自分で作る形のまま**: ワンビル（2024 年度版は工事中の形）、大名ガーデンシティ（実物は範囲より西・目印として置く）、けごの公園。前の版の「段々の森のビル」と「赤れんがの館」は、実物は天神の中心より東で PLATEAU の建物と重なるので取りのぞいた。
- **ほかの地区は変わらない**: 天神で使っていた乱数の数は `skipFill` で同じだけ消費するので、博多・大濠と百道・太宰府の並びは前と同じ（乱数の行は差分なし）。
- **重さ**: 天神 三角形 11,239・街全体 63,111（目安 12 万）。質感の画像は 1 枚のまま。
- **PASS**: Blender（MCP）で組み立て・上と斜めからの見た目・FBX 書き出し。`rojo build`。`python scripts/check-kids-kanji.py`。Studio（Edit）で FukuokaAreas・FukuokaTown の構文エラーなし、一時的に街を組み立てて PLATEAU の当たり 102 個を確認し、削除した。PLATEAU の建物と重なる当たりが 3 つ見つかったので直した（赤れんがの館の前のベンチ 2 つ → 取りのぞく・川ぞいの屋台 2 つ → 那珂川の東の岸＝中洲の側 x −64 へ。屋台は乱数を使わないので博多の並びは変わらない）。直したあとの当たりの重なりは、座標の表（TenjinLayout）との照合で 0（Studio の require がキャッシュを返すため、組み立て直しでの確認はしていない）。
- **NOT RUN**: アップロード（天神 v3・道 v2 はオーナーの許可待ち）・Studio の Play（保存先・テストアカウントの条件が未確認）・スマホ実機。アップロードまでは、place の見た目は天神 v2 のまま（当たりは新しい形になるので、PR #41 はアップロードがすむまでマージしない）。

## TOWN-003 福岡の街並みを実物に近づける（段階 1: 質感の画像と天神）— Claude 2026-11-23

> オーナー「Blender を使ってもっと実物のような福岡の街並みを再現することはできませんか？」→「おすすめで進めてよいです。まるで実物かと思うような街並みを再現して」（2026-11-23）。天神から始める。アップロードはオーナーの許可（「進めてよいです」2026-11-23 17:04 JST）。ブランチ `claude/town-tex2`（`claude/town-tex` の続き）。

- **変更ファイル**: `assets/blender/gen_town_atlas.py`（新規・質感の画像をスクリプトで描く）、`assets/textures/town/town_atlas.png`、`assets/blender/fukuoka_town_lib.py`（UV・質感つきの部品 `tquad`/`tbox`/`tplane`・玉の質感・葉の質感の木・`building_real`）、`assets/blender/build_fukuoka_town.py`（天神を質感つき・実物に近い形に）、`assets/meshes/town/town_tenjin.fbx`、`assets/blender/fukuoka_town.blend`、`assets/studio/build_fukuoka_town.luau`（天神 v2・質感の画像を貼る）、`assets/manifest.json`。
- **質感の画像**: 1024×1024 に 16 種（ガラス・マンション・店・れんが・石垣・瓦・木・しっくい・アスファルト・しき石・芝・砂・コンクリート・朱・葉・屋上）。写真の取りこみ・ロゴ・文字・実物の看板なし。白っぽい絵は頂点カラーで色をつける（Roblox でも「頂点カラー × 質感」になることを Studio で確認）。
- **アップロード**: 質感の画像 rbxassetid://125968903864743（assetType Image）・天神 v2 rbxassetid://72737050184786（Model・三角形 11,152）。審査は 2 つとも Approved。`save_place` version **119**（名前は変えていない）。
- **重さ**: 街全体で三角形 約 5.9 万（目安 12 万）・質感の画像 1 枚。
- **PASS**: Blender（MCP）で組み立てと書き出し。Studio（Edit）に一時的に街を組み立てて、天神の質感（ガラスの壁・窓・しき石・芝・葉）と色の出方を画面キャプチャで確認し、削除した（Workspace の属性も消した）。
- **NOT RUN**: Studio の Play・スマホ実機の重さ。ほかの地区（博多・大濠と百道・太宰府・広場・道）はまだ v1（質感なし）。

## TOWN-002 福岡の街ではリングなしで戦える（3 回ふっとばされるとモンコンが外れる）— Claude 2026-11-23

> オーナー「福岡の街並みでも戦えるようにしてください」（16:23 JST）→「街に出るとリングなしで戦闘できるようにして、3 回ふっとばされるとモンコンが外れる挙動でよいです」（16:26 JST）。最初に作った池のリング案（PR #34）はオーナーの指示と違うので閉じた。ブランチ `claude/town-street`（PR #33 のマージ後の main から）。

- **変更ファイル**: `src/server/StreetFightService.luau`（新規・街のモンコン）、`src/server/SmashCombatService.luau`（街のモンコンでも技を出せる・街のモンコンどうしだけ当たる・マットの上かを見ない・ふっとびの強さを知らせる・`setStreet`／`setStreetStats`）、`src/server/FightReadyService.luau`（街の中なら、ボタン・台の操作を StreetFightService に渡す）、`src/server/Main.server.luau`（起動）、`src/shared/Arena.luau`（`inTown`）、`src/server/FukuokaTown.luau`（街の範囲を Workspace の属性に書く）、`src/client/SmashHud.luau`（街ではどこでもボタン・街の文言・「ようい できた 人」を出さない）、`src/client/Hud.luau`・`LockerUI.luau`・`src/server/ShowMoveService.luau`（街のモンコンの間はジムのモンコンと同じ扱い）、`src/shared/Config.luau`（`FUKUOKA_TOWN.STREET`・文言 6 つ）、`docs/SPEC.md`（FR-2C.8）、`feature_list.json`（TOWN-002）。
- **しくみ**: 街の中（見えない壁の内側。ホールとジムは除く）では、緑のボタンでモンコンを着けられる（属性 `StreetReady`）。技・当たり・ゲージ・ふっとびの強さは §8-SMASH のまま（凍結値は変えない）。リングアウトは無い。ふっとびの強さが「まっさらのスマッシュキック（KB 28 × KB_SCALE 2.26）」以上のときを 1 回と数え、3 回でモンコンが外れる（ゲージがたまるほど、弱い技でも数えられる。ジャブ 3 発では外れない）。街のモンコンどうしだけが当たり、ジムの試合（FightReady・180 秒・ストック）とは混ざらない・人数にも数えない。街を出る・キャラクターがいなくなる・自分で外すと外れる。はじめて街に入った人に 1 回だけ案内。HUD の ●○ はのこりの回数。
- **数え方の判断（Claude の解釈）**: オーナーの「3 回ふっとばされる」を、どの当たりでも 1 回にすると、ジャブ 3 発で外れて短すぎるので、ジムでリングの外へ出されるくらいの強さ以上だけ数えることにした（`STREET.LAUNCH_POWER_RATIO` で調整できる・凍結値ではない）。
- **新しい文言**: 小 5 までの漢字・それより上はひらがな（`scripts/check-kids-kanji.py` PASS）。「ミニチュア」は使っていない。
- **PASS**: `rojo build`。`python scripts/check-kids-kanji.py`。Studio（Edit・Rojo で同期）で 11 スクリプトの構文エラーなし。街の範囲の判定（`Arena.inTown`）を一時的に組み立てた街で 9 か所確認（ジムの出現場所・リング・ジムの東のはし・ホール＝街ではない、広場・天神・博多駅・浜辺の坂・宝満山のてっぺん＝街）。確認のあと、組み立てた街と Workspace の属性は消した。
- **NOT RUN**: Studio の Play（保存先・テストアカウントの条件が未確認）・2 人以上（街で戦う・3 回で外れる・ジムの試合と混ざらない）・スマホ実機。
- **Codex の P1 2 件を直した（2026-11-23）**: (1) 結果の画面の「もういちど」（`FightReadyService.request`）に街との切り分けが無く、街の入口がリングから受け付けの距離の内側なので、街のモンコンのままジムの試合に入れた → `request` で街のモンコン・街の中なら断る（「街からは、ジムの試合に入れないよ。ジムにもどってね」）。`setReady(true)` でも街のモンコンの人は断る（最後の守り）。(2) 街のモンコンの成績がジムの試合の成績（ストック・受けたバンプ）を書きかえ、ジムでストックを減らした人が街で着け直すとストック 3 で戻れた → 街の成績（ゲージ・のこり）を別の表に分け、ジムの成績には触らない。外すと街の成績を消して HUD をジムの成績に戻す。確認: `rojo build`・漢字チェック・Studio（Edit）で構文エラーなし（Play は NOT RUN）。
- **Codex の P2 3 件を直した（2026-11-23・PR #36 のマージ後）**: (1) ジムのモンコン（「もういちど」を押したあと）のまま街に入ると、街にいるまま試合に数えられた → 街の見張りで、街に入った人のジムのモンコンを外す（「街に出たので、ジムのモンコンを外したよ」）。`request` の街の確認を「着けている」より前に移し、着けていても外す。(2) 街で当てた技がジムの試合の記録（landed）に入った → 街のモンコンの攻撃では記録しない。(3) ジムで観戦中の人が街で戦っても、カメラがジムのリングを映したまま → 街のモンコンの間は試合のカメラを使わない。確認: `rojo build`・漢字チェック・Studio（Edit）で 5 スクリプトの構文エラーなし（Play は NOT RUN）。
- **人間が Studio Play で見る 5 項目**: (1) 街に出ると案内が出て、緑のボタンでモンコンを着けられる。(2) 2 人で技を当てあえる（リングが無くても）・ゲージがたまる。(3) 強くふっとばされると「のこり◯回」、3 回目で外れる。弱い技だけでは外れない。(4) ジムのホールへ戻ると外れる。ジムで試合中でも、街の 2 人は戦える（試合に入らない）。(5) 街のモンコンの間、ロッカー・「わざ」・あそびかたが出ない（通報は出る）。

## COPY-001 画面の文言を小 5 までの漢字に・「ミニチュアのまち」をなくす — Claude 2026-11-23

> オーナーの指示（2026-11-23 16:23 JST）: 「ミニチュアのまちという言葉は不要です。小学校5年生で習う漢字は使って、すべての表現をブラッシュアップして。」ブランチ `claude/copy-grade5-kanji`（main から・クラウドで作業）。「福岡の街並みでも戦える」は別のスレッドの担当で、この PR では触っていない。

- **変更ファイル**: `src/shared/Config.luau`（遊び方・通報・スタッフに知らせる・見せる技のひとこと・街の看板・試合の文言）、`src/shared/CombatMotionConfig.luau`（前げり・礼）、`src/shared/LoadoutTypes.luau`（色の名前）、`src/client/Hud.luau`・`LockerUI.luau`、`src/server/GymArena.luau`・`StageColliderBuilder.luau`、`scripts/check-kids-kanji.py`（新規）、`.github/workflows/ci.yml`、`docs/SPEC.md`（NFR-3.1・FR-2C.7 ほか）、`docs/SAFETY_MATRIX.md`、`docs/PUBLISH_CHECKLIST.md`（説明文の案）、`docs/RELEASE_CHECKLIST.md`、`.claude/skills/anchorage-kids-safety/SKILL.md`。ほかはコメントの言葉合わせだけ。
- **決まり**: 小 5 までに習う漢字（学年別漢字配当表 2020 年度版の 1〜5 年・835 字）は漢字で書き、小 6 以上の漢字はひらがな。漢字が入ったので、言葉ごとの空白（分かち書き）はやめて、読点と短い文にした。地名は、全部が小 5 までの漢字のものだけ漢字（博多・天神・博多駅・空港・魚市場）。濠・宰・宝・浜が入る地名はひらがなのまま（おおほり・だざいふ・ほうまんざん・ももちのはま）。
- **変えていないもの**: 数値・凍結値（§8-SMASH）・`IDLE_TEXT`（凍結の文言。すべて小 5 までの漢字）・保護者向けの看板 `PARENT_SIGN_TEXT`（法務・店舗の確認済みの文）・ゲーム名「SMASH STUDIO」・安全の決まり（選択肢の id・送る内容は同じ）。
- **PASS**: `python scripts/check-kids-kanji.py`（OK。わざと「挑」を入れると NG になることも確認）、`python .claude/hooks/test_guard.py`（ALL PASS）、`python scripts/check-mcp-sync.py`（ALL PASS）、`rojo build`（7.7.1・Linux）。
- **NOT RUN**: Studio の Play・スマホ実機（文字の大きさ・折り返し）・2 人以上。
- **人間が Studio Play で見る 5 項目**: (1) 右上の「通報」「遊び方」「ロッカー」「技」のボタンの文字が読める (2) 「遊び方」の 7 行がスマホの横向きで切れない (3) モンコンのボタン「準備できた！（モンコンを着ける）」と、試合中の「残り」「ふっ飛び」 (4) 結果の画面「○ 人中 ○ 位」「もう一度」「モンコンを外して散歩」 (5) 街の看板「街へお出かけ」「福岡の街へ ようこそ」「博多」「天神」。

## TOWN-001（つづき 3）宝満山の石段を細かく — Claude 2026-11-23

> オーナーが Studio と Blender を開いた（2026-11-23 15:56 JST）。ブランチ `claude/town-stairs`（PR #29 のブランチの上に重ねた。作業フォルダに `anchorage_gym.blend` の未コミットの変更があり、既存ブランチへの切り替えが guard で止められたため）。

- **変更ファイル**: `assets/blender/build_fukuoka_town.py`（石段を 1 段あたり 10 → 20 に）、`assets/meshes/town/town_dazaifuhoman.fbx`、`assets/blender/fukuoka_town.blend`、`assets/studio/build_fukuoka_town.luau`（ID を v2 に）、`assets/manifest.json`。
- **アップロード**: 太宰府・宝満山の 1 つだけ、Open Cloud（assetType Model）で再アップロード。ID 122279538760492・審査 Approved（v1 は 89289935671880）。三角形 19,989（前 19,269）。
- **Studio**: `ReplicatedStorage.Assets.FukuokaTown` を作り直し、`save_place` version **111**。名前は変えていない（体験名・プレース名とも「SMASH STUDIO」のまま・新しいルール）。
- **PASS**: Blender 5.3（MCP）で書き出し。Studio（Edit）に一時的に組み立てて確認し、削除した。Rojo が同期していなかったので、PR #29 の変更は複製したスクリプトに当ててから組み立てた。結果: 車・街灯・ベンチ・木の幹・ヤシの幹に当たる。扉から広場・大通り・川の 2 つの橋・太宰府の参道は、人の大きさの箱が何にも当たらずに通る。石段の上向きの段差は最大 0.44 studs・頭の上に当たるものなし。画面キャプチャで石段が細かくなったことを確認。
- **NOT RUN**: Studio の Play（保存先・テストアカウントの条件が未確認）・スマホ実機・2 人以上。
- **注意**: place には PR #29 と同じ街の見た目（v2 の石段）が入った。PR #29 とこの PR が main に入るまでは、main のコードでも見た目は v2 の石段になる（当たりの坂の板は同じなので、遊びには影響しない）。

## TOWN-001（つづき 2）車・街灯・ベンチ・木の幹に当たり判定 — Claude 2026-11-23

> PR #25 のあとの改善（オーナー「再開して」2026-11-23 15:30 JST・コーディネーター経由で、残りの当たり判定と石段の改善を続けてよい）。ブランチ `claude/town-colliders`（main から）。

- **変更ファイル**: `src/server/TownKit.luau`（木の幹・ヤシの幹・灯ろうの柱を当たりありに）、`src/server/FukuokaAreas.luau`（`streetColliders`: 車 11 台・バス 3 台・街灯・ベンチの見えない当たり。宝満山の木に幹の当たり）、`src/server/FukuokaTown.luau`（呼び出し）。
- **決めたこと**: 車・バス・街灯・ベンチは見た目が Blender のメッシュにしか無いので、当たりはメッシュがあるとき（meshMode）だけ作る（箱と円柱の街のときに見えない壁にならないように）。位置は `assets/blender/build_fukuoka_town.py` と同じ。葉や屋根などの飾りは今までどおり当たりなし。
- **石段**: まだ直していない。見た目の段を細かくする（1 段あたり 10 → 20）には Blender で書き出し直してアップロードし直す必要があるが、Blender の MCP が接続されていなかった。
- **PASS**: `rojo build`。
- **NOT RUN**: Studio（Edit・Play とも。Studio が開いていなかった）・スマホ実機・2 人以上。
- **人間が Studio Play で見る 3 項目**: (1) 車・バス・街灯・ベンチ・木にぶつかって止まる（すり抜けない）。(2) 歩道や橋の上で、街灯や灯ろうが通り道をふさいでいない。(3) 宝満山の木の幹に引っかかって登れない所がない。
## Roblox の名前から版番号を外す決まりに — Claude 2026-11-23

> オーナー「ゲームタイトルにバージョンが表示されてます。ゲームタイトルからはバージョン情報を外してください」（2026-11-23 15:49 JST）。ブランチ `claude/no-version-title`。

- **原因**: 保存のたびにプレース名を `SMASH STUDIO v0.1 rN` に変える運用が残っていた（PR #22 で体験名だけ固定していた）。ゲームのページにプレース名の番号が見えていた（r108）。
- **変更**: `docs/PUBLISH_CHECKLIST.md`・`docs/PRELAUNCH_STAGE_CHECK_2026-11-23.md` の手順を「体験名もプレース名も `SMASH STUDIO` のまま・保存のあとに名前を変えない」に。プロジェクトのメモリの規則も同じに書き換えた。
- **NOT RUN**: Roblox 上の名前を戻すこと（Studio が接続されていないため。開いたら `open_cloud_invoke` で戻す）。

## P0-SAFETY-003 「スタッフに しらせる」（決まった選択肢だけを Slack へ・既定は OFF）— Claude 2026-11-23

> オーナーの指示（2026-11-23 13:30・13:39 JST）「Slack にメンションするようにして」「プレイヤーの入力内容を Slack に通知するようにして」。ブランチ `claude/project-thread-nuktpc`。

- **作った形**: 「つうほう」の案内に「スタッフに しらせる」ボタン → 4 つの決まった選択肢から 1 つ選ぶ → 運営の Slack にメンション付きで届く。**既定は OFF**（`Config.REPORT_NOTIFY.ENABLED = false`）で、この PR を入れても画面も動作も変わらない。
- **作らなかった形と理由**: プレイヤーが自由に書いた文を送る形。小学生の自由な文には名前・学校・連絡先が入りうるので、ゲームの外へ送ると 13 歳未満の個人情報の収集になる（保護者の同意と法務の確認が要る）。「自由テキストなし」「個人情報を聞かない・保存しない」（SPEC 5 章・SAFETY_MATRIX）にも反する。オーナーに説明して、選択肢の形でよいかを確認中。
- **送る中身**: 選んだ種類・サーバーの人数・試合の状態・サーバーの番号の先頭 8 文字・時刻（UTC）。**プレイヤーの名前・UserId・表示名・自由な文は送らない。**
- **制限**: 1 人 60 秒に 1 回・1 回の入室で 3 回まで・サーバー全体で 1 時間 20 回まで。選択肢の id 以外は捨てる。
- **秘密**: Slack の URL はコードに書かない。Roblox の Secrets（名前 `SLACK_REPORT_WEBHOOK`・ドメイン `hooks.slack.com`・中身は URL の「/services/」より後ろ）に置き、`HttpService:GetSecret` で使う。
- **変更ファイル**: `src/server/ReportNotifyService.luau`（新規）、`src/server/Main.server.luau`、`src/shared/Remotes.luau`（`ReportNotify`）、`src/shared/Config.luau`（`REPORT_NOTIFY`）、`src/client/Hud.luau`（ON のときだけボタンとパネルを作る）、`feature_list.json`（id を追加・`passes` は `false`）。
- **ON にする前にオーナーがすること**: (1) Studio の Experience Settings → Security で Allow HTTP Requests を ON。(2) Creator Hub の Secrets に登録。(3) `docs/SAFETY_MATRIX.md`「外部通信」・`docs/SPEC.md` 5 章「`HttpService`（MVP）」・公開の説明文「外部リンクはありません」を、この通知の分だけ改訂（法務・店舗）。(4) Slack を見る担当と時間を決める（子どもは「しらせた」と思うので、だれも見ていない状態にしない）。(5) `ENABLED = true` にする PR。
- **PASS**: `rojo build`。Studio（Edit）で 6 スクリプトの構文エラーなし。にせの HttpService に差しかえて確認: 既定が OFF／選択肢を送ると 1 回だけ要求が出る・本文に名前と ID が入らない／60 秒以内の 2 回目は「すこし まってから」／自由な文・型ちがいは捨てる。
- **NOT RUN**: 実際の Slack への送信（HTTP の許可と Secret が未設定）。Play・2 人以上・スマホ実機。
- **人間が見る 5 項目（ON にしたあと）**: (1) 「つうほう」→「スタッフに しらせる」→ 選ぶ → Slack にメンション付きで届く。(2) 届いた文に名前や ID が無い。(3) つづけて押しても 60 秒に 1 回。(4) Slack に届かないとき（Secret なし）は「いまは しらせられなかったよ」と出る。(5) スマホの横向きで 4 つの選択肢が読める。

## TOWN-001（つづき）街並みを Blender で作り込んで Studio に取り込み — Claude 2026-11-23

> オーナーの指示（2026-11-23 13:33 JST）: 「福岡ミニチュアの街は Blender でクオリティの高い街並みを再現してから Studio に取り込むようにしてください。仕様書も変更してよいです。」ブランチ `claude/project-thread-ykbtuy`（PR #25）。

- **変更ファイル**: `assets/blender/fukuoka_town_lib.py`（新規・Blender 用の部品）、`assets/blender/build_fukuoka_town.py`（新規・街を組み立てて FBX に書き出す）、`assets/blender/fukuoka_town_layout.csv`（Studio から書き出した、ふつうの建物と山の木の並び）、`assets/blender/fukuoka_town.blend`（街のシーンだけを保存）、`assets/meshes/town/town_*.fbx`（6 つ）、`assets/studio/build_fukuoka_town.luau`（新規・Studio に見た目を組み立てる）、`assets/manifest.json`、`src/server/TownKit.luau`・`FukuokaTown.luau`・`FukuokaAreas.luau`（見た目のメッシュがあるときは当たりだけにする・回廊の当たりを追加）、`src/shared/Config.luau`（`FUKUOKA_TOWN.USE_MESHES`）。
- **作り方**: 見た目は Blender（スクリプトで再現できる）。色は頂点カラーに焼き、テクスチャなし。エリアごとに 1 つの FBX（地面の道・広場・天神・博多・大濠と百道・太宰府と宝満山）。Studio では `ReplicatedStorage.Assets.FukuokaTown` に MeshPart 12 個（三角形 約 5.7 万）。**当たりは今までの Luau の部品**（透明にして残す）。見た目が place に無いとき・`USE_MESHES = false` のときは、今までの箱と円柱の街をそのまま見せる。
- **作り込んだところ**: そった瓦屋根（本殿・楼門・五重の塔・お城のやぐら・通りの門）、太宰府の回廊、まるい太鼓橋のらんかん、石の灯ろう、窓の並ぶビルと屋上の設備、瓦屋根の家と古い町なみ、駅の時計とガラスの正面、流線形の新幹線と高架、飛行機、かざり山、運河のまち、アーケードのまるい屋根、ドームのパネル、三角柱のタワー、六角の浮見堂、スワン、石垣、宝満山の石がきの段々と石段・針葉樹・もみじ、道の白線と横断歩道、車・バス・街灯・ベンチ、広場のしき石。
- **アップロード（オーナーの指示にもとづく）**: Open Cloud（Assets API・assetType Model）で 6 つ。作成者はオーナーのアカウント・審査は 6 つとも Approved。ID は `assets/manifest.json`・`assets/studio/build_fukuoka_town.luau`。会社・店の名前やロゴ、実物の看板・紋は入れていない。
- **Studio**: `build_fukuoka_town.luau` を実行して `ReplicatedStorage.Assets.FukuokaTown` を作成。`save_place` version **108**・プレース名を `SMASH STUDIO v0.1 r108` に更新（200）。体験名は変えていない。
- **仕様書（SPEC）**: オーナーは変更を許可したが、**Claude は `docs/SPEC.md` を編集できない（権限設定で拒否された）**。回避はしていない。書き足す行の案（FR-2C の表・FR-2C.6 の次）:
  `| FR-2C.7 | 歩ける福岡ミニチュアの街（オーナーの指示 2026-11-23）。ジムの窓側の扉から外へ出て、博多・天神・大濠と百道・太宰府天満宮と宝満山の 4 地区を歩いて回れる。見た目は Blender で作って取り込み（ReplicatedStorage.Assets.FukuokaTown）、当たりは Luau の部品。実在の店・会社の名前やロゴは使わず、看板は地名だけ。遊びのルール（§8-SMASH）・保存・通信には関係しない。FR-2C.5・FR-AST.4 の ST-B（Cluster 版の写し・対戦面）とは別物で、ST-B の行は変えない | 扉から出て 4 地区を回れる・街の外へ出られない・スマホで重くない（人間の Play） | TOWN-001 |`
- **PASS**: `rojo build`。Blender 5.3（MCP）で組み立てと書き出し。Studio（Edit）に一時的に組み立てて確認（確認後に削除）: 見た目と当たりの位置が合う・扉から広場まで通れる・回廊に当たる・楼門をくぐれる。画面キャプチャで全景と各エリア。
- **NOT RUN**: Studio の Play（保存先・テストアカウントの条件が未確認）・スマホ実機の FPS・2 人以上。
- **気づいた点**: 車・街灯・ベンチ・木には当たりが無い（すり抜ける）。石段は、当たりが坂の板なので、足が段に少し（最大 0.25 studs）めり込む・浮く。

## TOWN-001 福岡ミニチュアの街（ジムの扉の外・歩いて回れる）— Claude 2026-11-23

> オーナーの指示（2026-11-23・コーディネーター経由）: ジムの窓側の入口から外へ出ると、歩いて回れる福岡のミニチュアの街がある。エリアは博多・天神・大濠と百道・太宰府天満宮と宝満山。実在のロゴや商標は使わず、自分で作った簡単な形。スマホで重くならないこと。ブランチ `claude/project-thread-ykbtuy`（main から）。

- **変更ファイル**: `src/server/TownKit.luau`（新規・箱・円柱・板・屋根・木・鳥居・看板の部品）、`src/server/FukuokaTown.luau`（新規・地面と水・道と橋・外周の壁・ジムの扉を開ける）、`src/server/FukuokaAreas.luau`（新規・広場と 4 エリア）、`src/server/WorldBuilder.luau`（呼び出し 1 か所）、`src/shared/Config.luau`（`FUKUOKA_TOWN`: `ENABLED`・並びの種・看板の文字）、`feature_list.json`（id を追加・`passes` は `false`）。
- **作ったもの**: ジムの窓側の扉（`GlassDoor`）が外へ開き、扉の上に「まちへ おでかけ」。外はホールの床 → 広場（ようこその門・道しるべ・「スタジオへ もどる」・屋台・魚の市場・港の赤いタワー）。向きは、扉を出て左が博多・まっすぐが天神・右が大濠と百道・ずっと奥が太宰府と宝満山（ジムは海ぞい）。
  - 博多: 駅（大きな時計・ひさし・屋上の庭）と白い新幹線、お祭りの神社とかざり山、五重の塔、通りの門、運河のまち、アーケード、川ぞいの屋台、空港と飛行機。
  - 天神: 段々の森のビル、ツインのビルと空中の橋、高いガラスのビル、赤れんがの館、デパート 2 つ、けごの公園とお社、並木。
  - 大濠・百道: 砂浜（海へ歩いて入れる）とヤシ、海のタワー（三角柱）、丸い屋根のドーム、博物館、大濠の池（3 つの島と 4 つの橋・赤い浮見堂・スワン）、お城の石垣とやぐら、さくら。
  - 太宰府・宝満山: 石の鳥居と参道・灯ろう・うめ・うしの像、池の 3 つの橋（まるい・平ら・まるい）、赤い楼門、本殿、青いなみの屋根の博物館、古い町なみ。宝満山は 9 段（1 段 5 studs・高さ 45 studs）で、石の階段でもジャンプでもてっぺんまで登れる。ふもとにお社ともみじ。
- **決めたこと**: 建物は箱・円柱・玉だけで自分で作った形（アップロードなし・外部の素材なし）。看板は地名だけ（ひらがな）で、店・会社の名前やロゴは出さない。川・池・海は深さ 1.4 studs（落ちてもジャンプで上がれる）。街の外へは見えない壁で出られない。遊びのルール・保存・通信には触れていない（リングから 42 studs より離れるとモンコンが外れるのは今までどおり）。`Config.FUKUOKA_TOWN.ENABLED = false` で街なし・扉も閉じたままに戻る。
- **重さ**: 街の部品 687 個（当たりあり 198・影を落とすもの 26・文字の看板 37 面）。光源なし・テクスチャなし・すべて固定。place は StreamingEnabled なので、遠くの部品は端末に送られない。
- **凍結仕様との関係（オーナーの確認が要る）**: SPEC の FR-2C.5・FR-AST.4 は「ST-B＝Cluster 版ジオラマの写し・32×32m・新しいランドマーク 0」。今回はオーナーの指示で、それとは別の「歩ける街」として作った（ST-B の対戦面・敷居・KillPlane は作っていない）。SPEC への書き足しはオーナー（Claude は `docs/SPEC.md` を編集できない）。
- **PASS**: `rojo build`。Studio（Edit）で 5 スクリプトの構文エラーなし。Studio（Edit）にジムの躯体と街を一時的に組み立てて確認（確認後に削除・place は保存していない）: 扉が開く・ジムの中から広場まで人の大きさの箱が何にも当たらずに通る・外周 10 か所で壁に当たる・宝満山の登り口と階段／太宰府の 3 つの橋／川の橋／大濠の橋／砂浜の坂に、歩けない段差がない（上向きの段差は最大 0.41 studs）。画面キャプチャで全景と各エリアを確認。
- **NOT RUN**: Studio の Play（保存先・テストアカウントの条件が未確認のため・`docs/PUBLISH_CHECKLIST.md`）。実際に歩いた感触・スマホ実機の FPS・2 人以上。
- **人間が Studio Play で見る 5 項目**: (1) ジムの窓側の扉から外へ出られて、「スタジオへ もどる」で戻れる。(2) 4 つのエリアを歩いて回れる・看板の字が読める・街の外へ出られない。(3) 宝満山のてっぺんまで階段で登れる（かたむきがきつすぎないか）。(4) 試合中・モンコンを着けたまま外へ出たときの動き（モンコンが外れる・カメラ）に困らないか。(5) スマホで重くないか・街が広すぎて迷わないか。
## FIX-MATCH-RESET モンコンを着けている人がいないとき、のこり時間を戻す — Claude 2026-11-23

> オーナーの指示（2026-11-23）「モンコンを付けてるプレイヤーがいないときは のこり時間をリセットして」。ブランチ `fix/reset-match-when-no-mongkhon`。

- **変更ファイル**: `src/server/SmashMatchService.luau`（`cancelRunning`・`checkAbandoned`。練習だけだった「だれも着けていなければやめる」を対戦にも広げた）、`src/shared/Config.luau`（`SMASH.MATCH.ABANDON_SECONDS = 5`）。
- **動き**: 試合・練習のあいだ、人間のだれもモンコンを着けていない状態が 5 秒つづくと、試合を静かにやめる（結果の画面なし・成績は数えない・保存しない）。のこり時間の表示は消え、次に着けた人たちで 180 秒はじめから。観戦席にいた人は出現場所へ戻る。5 秒以内にだれかが着け直せば、試合はそのまま続く（リングアウトのあとの付け直しのため）。
- **追加の修正（Codex P2・PR #24 のレビュー）**: 全員が外す→だれかが着け直す→すぐまた全員が外す、のとき、最初の待ちが残っていて 5 秒たたずに試合が取り消されていた。人間がモンコンを着けるたびに進む番号（`abandonToken`）で古い待ちを捨て、最後に全員が外れた時点から 5 秒を数え直すようにした（ブランチ `fix/abandon-timer-restart`）。仮想時計のテスト 16 項目 PASS。
- **凍結値**: 180 秒・ストック 3・ダメージなどは変えていない。FR-2C.3「早期終了なし」は、1 人でも着けていれば今までどおり。`docs/SPEC.md` は触っていない（追記するかはオーナーの判断）。
- **確認**: `rojo build` PASS、`luau-compile` PASS、サービスを差し替えた仮想時計のテスト（対戦のリセット・5 秒以内の付け直し・練習・退出まじり）12 項目 PASS。Studio Play・Local Server 2 人は NOT RUN。
- **人間が Play で見る項目**: ①2 人で試合中に 2 人とも外す→約 5 秒でのこり時間が消える ②着け直すと 3:00 から ③リングアウト直後に着け直せば試合が続く ④1 人の練習で外す→今までどおり約 5 秒でコーチが去る ⑤ストック 0 で観戦席にいた人が、リセットで出現場所へ戻る。

## P2-WAZA-001 できた技の印・技のひとこと・コーチのお題 — Claude 2026-11-23

> 企画書（ENGAGE-PLAN-001）の最後の段階（段階 5）。ブランチ `claude/project-thread-nuktpc`（PR #20 のマージ後の main から）。

- **変更ファイル**: `src/server/PlayerData.luau`（本人に送る写しに `landed` を足す・記録が変わったら送り直す・`hasLanded`）、`src/server/SmashCombatService.luau`（有効な命中を `onHitHook` で知らせる）、`src/server/SmashMatchService.luau`（コーチのお題）、`src/client/Hud.luau`（見せる技パネルに★とひとこと）、`src/shared/Config.luau`（文言・ひとこと・お題の秒数・「あそびかた」の 7 行目）。
- **できた技の印**: 試合や練習で当てたことのある技は、見せる技パネルのボタンに「★」が付く。**目印だけ**で、使える技は変わらない（全員が全部使える）。「あと ◯こ」や数は出さない。
- **技のひとこと**: パネルで技を押すと、上に 1 行（例「ミドルキック：よこから まわして ける」）。ゲームの中での見た目の説明だけで、本物の打ち方のコツ・スタジオの案内は書いていない（Codex の指摘・広告の決まり）。
- **コーチのお題**: 1 人の練習が始まって 4 秒後に「コーチの おだい：◯◯ を あててみよう」（まだ当てたことのない技を先に）。コーチに当てたら「おだい クリア！」。45 秒後にまだならもう 1 回だけ知らせる。**技 1 つだけ・順番当てではない・保存しない・できなくても何も起きない**（撤去したシャドー練習に寄せない）。
- **まねの注意**: 「あそびかた」に 1 行「わざは ゲームの なかだけ。ひとに むけて つかわない」。
- **サーバー権威**: 印とお題の判定は、サーバーが数えた有効な命中だけ。クライアントから受け取る値は増やしていない。`landed` は本人にだけ送る。
- **PASS**: `rojo build`。Studio（Edit）で 5 スクリプトの構文エラーなし。15 個のボタンすべてにひとことがあること・お題の文言の組み立て・「あそびかた」が 7 行。
- **NOT RUN**: Studio MCP の Play・2 人以上・スマホ実機。
- **人間が Studio Play で見る 5 項目**: (1) コーチと練習 → お題が出る → その技を当てると「おだい クリア！」。(2) 試合のあと、当てた技のボタンに★が付く（入り直しても残る）。(3) ★が無い技も今までどおり使える。(4) 技を押すとひとことが変わる・字が読める。(5) 「あそびかた」の 7 行がスマホの横向きで読める。

## P1-MOTION-004 見せる技に、れい・ガッツポーズ・はくしゅ・つづけて出す技を追加 — Claude 2026-11-23

> オーナー「新しいアニメーションも足して」（2026-11-23 12:24 JST）。ブランチ `claude/project-thread-nuktpc`（PR #19 のマージ後の main から）。

- **変更ファイル**: `src/client/CombatMotionSpecs.luau`（`bow`・`guts`・`clap` のキーフレーム）、`src/shared/CombatMotionConfig.luau`（`SHOWS`・名前。攻撃の区分は持たせない）、`src/shared/Config.luau`（`SHOW_MOVES.SEQUENCES`・`STEP_GAP`・`EXTRA`・`EXTRA_LOCK`）、`src/server/ShowMoveService.luau`（つづけて出す技を 1 つずつ間をあけて出す・とちゅうで試合に入ったらやめる）、`src/client/Hud.luau`（パネルを 15 個のボタンに: 青＝1 つの技・オレンジ＝つづけて出す技・みどり＝見せるだけ）、`scripts/gen-animation-models.py`（3 つを追加）、`assets/animations/`（`bow`・`guts`・`clap` の `.rbxm` と元データ）、`feature_list.json`（id を追加・`passes` は `false`）。
- **足したもの**: 見せるだけの動き 3 つ（れい＝おじぎ・ガッツポーズ・はくしゅ）と、つづけて出す技 3 つ（ワンツー＝ジャブ→ストレート／ワンツー・フック／シャドー＝ジャブ→ストレート→フック→ローキック→ミドルキック）。つづけて出す技は**今ある動きの組み合わせ**で、新しい素材は要らない。
- **サーバー権威**: id は一覧にあるものだけ。見せるだけの動きは攻撃の区分を持たないので、試合の技（`CombatAttack`）としては受け付けない（`gestureFor` が nil を返すことを確認）。動きのとちゅうは次を受け付けない。
- **アップロード（2026-11-23 12:56 JST・オーナー承認「アップロードしてよい」12:55）**: 新しい動き 3 つを Open Cloud（Assets API・assetType Animation・`.rbxm`）で。作成者はオーナーのアカウント・審査は 3 つとも Approved。ID: `bow` 120148927094975・`guts` 127183445448835・`clap` 111148362230064（`CombatMotionConfig.ANIMATION_IDS`）。
- **PASS**: `rojo build`。`python scripts/gen-animation-models.py`（14 個すべて OK。今までの 11 個の `.rbxm` は変わらず）。Studio（Edit）で 5 スクリプトの構文エラーなし。一覧の id がすべて正しく引けること（名前・動きの長さ・つづけて出す技の合計秒 0.72／1.08／2.32）。ポーズは Studio（Edit）に人形を一時的に置いて、れい・ガッツポーズ・はくしゅ（開く・閉じる）の形を画面キャプチャで確認（人形は削除済み）。
- **NOT RUN**: 動いている様子（Play）・2 人以上・スマホ実機。
- **人間が Studio Play で見る 5 項目**: (1) れい・ガッツポーズ・はくしゅが自然に見える（手が合っているか・おじぎの深さ）。(2) ワンツー・シャドーが順に出る。(3) とちゅうでモンコンを着けると止まる。(4) 相手の画面でも見える・当たらない。(5) スマホの横向きで 15 個のボタンの字が読める。
## v2 モデル（リング・サンドバッグ・フレーム）を Roblox に持ち込み — Claude 2026-11-23

> オーナー承認「アップロードしてよいです」（2026-11-23 12:41 JST）。ブランチ `claude/blender-gym`（PR #21）。

- **アップロード**: `assets/blender/export_v2_props.py` で役割ごとにまとめて FBX に書き出し（リング 8・サンドバッグ 3・フレーム 4 メッシュ）、Open Cloud（assetType Model）で 3 つ。審査 Approved。ID は `assets/manifest.json`・`assets/studio/build_gym_props.luau`。
- **Studio**: `ReplicatedStorage.Assets.GymProps` の ring・sandbag・sandbag_frame を v2 に入れ替え、材質を割り当て。`save_place` version **99**・名前を `SMASH STUDIO v0.1 r99` に更新（200）。
- **コード**: v2 は最終の大きさなので `GymPlan.PROPS` のリングとフレームの `scaleXZ` を外した。**注意: place は保存済みなので、この PR が main に入るまで、main のコードで Play するとリングとフレームが二重に伸びる。**
- **PASS**: `rojo build`。Studio MCP ソロ Play: マット 22.0 studs に FightFloor・当たりあり、リングの上に立てる、コーチと練習が始まる、サンドバッグが技で揺れる（0.43 rad）。画面の三角形 約 3.8 万（前 3.1 万）・ドローコール 75（前 56）・パーツ 316（前 327）。
- **NOT RUN**: スマホ実機の FPS・2 人以上。

## Blender に今のジムを反映・モデルの作り込み（v2）— Claude 2026-11-23

> オーナー「Blender のオブジェクトが更新されていないようですが」「進めてください。Blender でもっとリアルにブラッシュアップして」（2026-11-23 12:26 JST）。ブランチ `claude/blender-gym`。

- **経緯**: ジムはコード（`GymShell` など）から直接 Roblox に作っていて、Blender は古い配置の未保存ファイルのままだった。
- **変更**: `assets/blender/build_gym_scene.py` が、Studio から書き出した配置（`gym_layout_dump.txt`）で Blender のシーンを作り直す。`assets/blender/anchorage_gym.blend` に保存。リング・サンドバッグ・フレームは作り込んだ v2（コーナーパッド 4 つ・金具のカバー・吊りベルトと帯・足と方杖のあるフレーム）。写真素材は `assets/textures/gym` を相対パスで参照。
- **PASS**: Blender 5.3（MCP）で実行・レンダリング 3 枚（`assets/blender/preview_*.jpg`）。v2 の三角形: リング 1,968・サンドバッグ 664・フレーム 204。
- **NOT RUN**: Roblox への持ち込み（FBX のアップロードはオーナーの確認待ち）・スマホでの重さ。

## P1-MOTION-003 見せる技パネル（試合の外で、技の動きだけを見せる）— Claude 2026-11-23

> ステージ再企画の段階 4（承認済み・解禁なし）＝企画書（ENGAGE-PLAN-001）の段階 4。ブランチ `claude/project-thread-nuktpc`（PR #18 のマージ後の main から）。

- **変更ファイル**: `src/server/ShowMoveService.luau`（新規）、`src/server/Main.server.luau`（起動）、`src/server/SmashMatchService.luau`（`isInMatch`）、`src/shared/Remotes.luau`（`ShowMove`）、`src/shared/Config.luau`（`SHOW_MOVES`）、`src/client/Hud.luau`（右上の「わざ」ボタンと左寄せのパネル）。
- **動き**: 右上の「わざ」→ パネルに 9 つの技（ジャブ・ストレート・フック・アッパー・ローキック・ミドルキック・まえげり・ひざげり・ハイキック）。押すと自分のキャラクターがその動きをして、まわりの人にも見える。**当たらない**（当たり判定・ゲージ・ふっとび・サンドバッグに関係しない）。全員が最初から全部使える（解禁なし）。
- **サーバー権威**: クライアントが送るのは技の id だけ（戦闘の `CombatAttack` とは別の `ShowMove`）。サーバーが「一覧の技か」「0.8 秒より短い連打でないか」「モンコンを着けていない・試合に出ていない（観戦席も含む）・キャラクターが元気」を確かめてから、全員に動きを知らせる。自分の画面でも、サーバーの知らせを受けてから動く（先に動かさない）。モンコンを着けるとボタンとパネルは消える。
- **入れていないもの**: 礼・ガッツポーズ・拍手・ワンツーなどの連続（ステージ再企画 4-3 の一覧にある）。新しい動きの素材が要り、アップロードは毎回オーナーの確認なので、今回は今ある 9 つの動きだけ。
- **PASS**: `rojo build`。Studio（Edit）で 7 スクリプトの構文エラーなし。一覧の 9 つの id がすべて、動きの名前・画面の名前・アップロード済みの動きにあることを確認。
- **NOT RUN**: Studio MCP の Play（保存先・テストアカウントの条件が未確認）。2 人以上（ほかの人の画面で見えるか）・スマホ実機。
- **人間が Studio Play で見る 5 項目**: (1) 「わざ」→ 技を押すと自分のキャラクターが動く。(2) 2 人で、相手の画面でも動きが見える・当たらない（ゲージが増えない・ふっとばない）。(3) モンコンを着けると「わざ」ボタンとパネルが消える。観戦席にいる間は出せない。(4) 連打しても 0.8 秒に 1 回だけ。(5) スマホの横向きで、パネルが左に収まり、9 つのボタンの字が読める・「とうほう」を隠さない。

## P2-HILITE-001 みえる いちげき（さいごのリングアウトの技を定型 1 行で）— Claude 2026-11-23

> 企画書（ENGAGE-PLAN-001）の段階 3。ブランチ `claude/project-thread-nuktpc`（PR #16 のマージ後の main から）。

- **変更ファイル**: `src/server/SmashCombatService.luau`（当てた技を「だれに飛ばされたか」の記録に添える・リングアウトが成立したら `hooks.onRingout` で知らせる）、`src/server/SmashMatchService.luau`（試合中のいちばん新しいリングアウトを覚え、結果で `hilite` を送る）、`src/client/SmashResult.luau`（じぶんのきろくと同じ行に出す＝行は増やさない）、`src/shared/Config.luau`（文言 2 つ）。
- **動き**: 結果の画面に「きみの ミドルキック で リングの そとへ！」（自分が決めたとき）か「さいごは ミドルキック で リングの そとへ！」（ほかの人が決めたとき）。**じぶんのきろくの更新がある回は、きろくを優先**（1 行だけ）。リングアウトが無かった試合は出さない。
- **安全**: 名前・相手は送らない・出さない。**ふっとばされた本人には送らない**（2 人の試合なら、決めた人にだけ出る）。試合中のリングアウトだけ（結果のあいだの手合わせは数えない）。値はサーバーが成立させたリングアウトと、受け付けのときに許可リストで確かめた技の id だけ。
- **PASS**: `rojo build`。Studio（Edit）で 4 スクリプトの構文エラーなし。
- **NOT RUN**: Studio MCP の Play（保存先・テストアカウントの条件が未確認）。2 人以上・スマホ実機。
- **人間が Studio Play で見る 5 項目**: (1) コーチをふっとばして試合を終える → 「きみの ◯◯ で リングの そとへ！」（きろくの更新が無い回）。(2) 2 人の試合で、さいごに決めた人にだけ出て、ふっとばされた人には出ない。(3) 3 人以上で、関係のない人には「さいごは ◯◯ で…」。(4) だれもリングアウトしなかった試合では出ない。(5) **同じ子ばかりをねらうことをほめる表示に見えないか**（企画書で人間の確認とした点）。

## P2-RECORD-001 保存の作り直し＋じぶんのきろく — Claude 2026-11-23

> 企画書（ENGAGE-PLAN-001）の段階 2。オーナー「すべてオッケーです。進めてください」（2026-11-23 10:46 JST）。ブランチ `claude/project-thread-nuktpc`。

- **変更ファイル**: `src/server/PlayerData.luau`（書き直し）、`src/server/SmashCombatService.luau`（当てた見た目の技を成績に覚える）、`src/server/SmashMatchService.luau`（結果のときに記録して本人にだけ送る）、`src/client/SmashResult.luau`（1 行足した・題を少し低くして詰めた）、`src/shared/Config.luau`（文言 2 つ）。
- **保存の作り直し（Codex の指摘・High）**: `SetAsync`（表ごと置きかえ）をやめ、`UpdateAsync` で「いま保存されている表」に重ねる。知らない項目は残す・じこベストは大きいほう・技の印は合わせた集合・`clears` は大きいほう（二重に足さない）・装備はこの回の選択・版の番号は下げない。1 人につき書き込みは 1 本ずつで、書き込み中に変わったぶんは終わってからもう 1 回書く（変更の番号 `generation` で、古い保存の成功が新しい変更の印を消さない）。失敗はふだん 2 回・退出時 3 回までやり直す。**退出時・サーバー終了時は、変わったことがある人だけ書く**（以前は変わっていなくても書いていた＝Studio の Play を止めるだけで書き込みが起きていた）。
- **じぶんのきろく**: 保存に `best = { pvp, coach }`（1 試合でふっとばした数のじこベスト。対戦とコーチ練習は別）と `landed`（当てたことのある技の印。許可リストの id だけ）を足した。結果の画面に、本人にだけ 1 行:「はじめて ◯◯ が あたった！」（優先）か「じこベスト こうしん！」。更新が無い回は出さない。他人の記録・順位は出さない。「きょう」は使わない。
- **サーバー権威**: 値はサーバーが数えた有効な命中とリングアウトだけ。クライアントから受け取る値は増やしていない。命中のたびには保存しない（結果のときにメモリを更新・20 秒ごとの保存に乗る）。
- **PASS**: `rojo build`。Studio（Edit）で 5 スクリプトの構文エラーなし。`merge` を取り出して 3 通り確認（古い版 version 1 の表 → `clears` は大きいほう 4・項目が足される／新しい版 version 5・知らない項目 `future` が残る・`best.pvp` 9 が残る・こわれた値（`clears="bad"`・`coach=-3`・許可リスト外の `hack`）は捨てる／保存が無い → そのまま書く）。
- **PR #16 の Codex の指摘（P1）への対応（2026-11-23）**: 自動保存の書き込み中に退出し、その自動保存がやり直しを使い切って失敗すると、保存ループが失敗で終わり、予約された退出時の保存が一度も試されずに片づけられていた。ループの終わりの条件を直した: 書いているあいだに保存を頼まれたら、いまの書き込みが失敗していてももう 1 回書く。退出した人は、予約があるか失敗していれば、いちばん新しい写しを退出時の回数（3 回）で 1 回だけ書いてから片づける。**PASS**: Studio（Edit）で、にせの保存先（失敗する回数を指定できる）に差しかえて 3 通り実行 — 自動保存が 2 回とも失敗 → 退出時の保存が走り、退出直前の変更（clears 2・ハイキックの印）が書かれて片づく／自動保存は成功 → 2 回目の書き込みで新しい変更が書かれる／ずっと失敗 → 2＋3 回で止まって片づく。
- **NOT RUN**: Studio MCP の Play・実際の DataStore への読み書き（保存先・テストアカウントの条件が未確認）。再入室・前の版への戻し。2 人以上・スマホ実機。
- **戻すとき**: この版より前のコードは表ごと置きかえるので、前の版に戻して遊ぶと「じぶんのきろく」は消える（装備と `clears` は残る）。
- **人間が Studio Play で見る 5 項目**: (1) コーチと練習して技を当てる → 結果に「はじめて ◯◯ が あたった！」が出る。(2) もう 1 回同じように遊ぶ → ふっとばした数が増えたら「じこベスト こうしん！」、増えなければ何も出ない。(3) 入り直しても、同じ技では「はじめて」が出ない（保存された）。(4) ロッカーの色と解禁が今までどおり残っている。(5) スマホの横向きで、結果の 4 行と 2 つのボタンが重ならない。
## GYM-103 — ステージの公開前の確認と、コーチののけぞり — Claude 2026-11-23

> オーナー「対応待ちのものを進めてください」（2026-11-23 10:51 JST）。ブランチ `claude/prelaunch-checks`（PR #14 までマージ済みの内容から）。

- **コーチ**: `BodyMotion.play` が、プレイヤーではない R15 のキャラにはサーバーの Animator でアップロード済みのアニメーションを再生する。Studio でジャブ → 軽いのけぞり・ハイキック → 大きいのけぞりを確認。
- **公開前の確認**: `docs/PRELAUNCH_STAGE_CHECK_2026-11-23.md`。Real_Sponsor は部品の名前だけ（画像・文字なし・今の遊ぶ場所では作られない）。ANCHORAGE は正面の壁の文字だけ。三角形 約 3.1 万・ドローコール 56・影つきライト 3・テクスチャ 約 91MB。名前・看板は変えていない。
- **NOT RUN**: スマホ実機の FPS・2 人以上。

## P1-REMATCH-001 友だちとすぐもう 1 回（結果画面の再戦の決まり）— Claude 2026-11-23

> 企画書 `docs/proposals/ENGAGEMENT_PLAN_2026-11-23.md`（ENGAGE-PLAN-001）をオーナーが推奨案で承認（2026-11-23 10:35 JST「企画書は推奨案ですすめて」）。その段階 1。ブランチ `claude/project-thread-nuktpc`（PR #15）。

- **変更ファイル**: `src/server/SmashMatchService.luau`（再戦の待ちの数え方・結果を早く終える `leaveResult`・`onRematch`）、`src/server/FightReadyService.luau`（`request(player, value)`＝着ける・外すをはっきり指定）、`src/shared/Remotes.luau`（`Rematch`）、`src/shared/Config.luau`（`REMATCH_MIN_SECONDS=2`・`REMATCH_INTERVAL=0.3`・文言 2 つ）、`src/client/SmashResult.luau`（2 つのボタンが `Rematch` を送る）、`src/client/Hud.luau`（「あそびかた」が 6 行でも重ならない）、`feature_list.json`（id を 5 つ追加・`passes` は `false`）。
- **動き**: 結果の画面で、直前の試合に出ていた人（まだいる人・「さんぽ」を選んでいない人）の全員が「もういちど」を選ぶと、10 秒を待たずに次の試合（結果から 2 秒は待つ）。1 人ならすぐコーチと練習。そろわなければ今までどおり 10 秒後。凍結値 S1〜S8 は変えていない。
- **サーバー権威**: クライアントは「試合の番号」と「again／leave」だけを送る。番号が合わない・出ていなかった人の入力は待ちの数え方を変えない。着け外しは今までと同じ確認（リングからの距離・人数）。同じ選択の連打は 0.3 秒に 1 回。「もういちど」の直後の「さんぽ」は捨てない（あとの選択が残る）。次の試合の開始は 1 つの結果につき 1 回だけ（token と phase）。
- **PASS**: `rojo build`。Studio（Edit）で、Rojo が同期した 6 つのスクリプトを `loadstring` で読み、構文エラーなしを確認。
- **NOT RUN**: Studio MCP の Play（Play の開始・停止だけでも本番と同じ保存先に書くため。`docs/PUBLISH_CHECKLIST.md` の保存先・テストアカウントの条件を確かめられていない）。2 人以上の Local Server・スマホ実機。
- **人間が Studio Play で見る 5 項目**: (1) 2 人で試合 → 結果で 2 人とも「もういちど」→ 約 2 秒後に次の試合が始まる。(2) 1 人が「もういちど」、もう 1 人が「さんぽ」→ 押した人はすぐコーチと練習になる。(3) 1 人が何も押さない → 10 秒後に今までどおり。(4) 「もういちど」のすぐあとに「さんぽ」を押す → モンコンが外れたままになる。(5) スマホの横向きで 2 つのボタンが同じように押せる・「あそびかた」の 6 行が重ならない。
- **オーナーの作業**: `docs/SPEC.md` §2 に改訂文を書き足す（Claude は SPEC を編集できない設定。文案は企画書 9 章）。

## 図面との照らし合わせ（正面の左右・サンドバッグのフレーム・受付・モニター）— Claude 2026-11-23

> オーナーが図面（ANCHORAGE-Nagahama_20210803.pdf）を送付「忠実に再現してください」（2026-11-23 10:26 JST）。ブランチ `claude/sandbag-fix`（PR #14 に追加）。図面はリポジトリに入れていない（設計者・住所などの情報を含むため）。

- **見つけたずれと修正**（図面の A-23 平面詳細図を 250〜300dpi で画像にして位置を測った。精度 約 ±0.03m）:
  1. **正面の左右が逆**だった。主扉（▼）とガラスは東（サンドバッグの前・X 5.45〜8.30）、リングの前は壁と非常用パネル 2 枚。以前は立面図（ホール側から見た図＝左が東）を逆に読み、扉とガラスが西にあった。`GymPlan.FACADE` を訂正。「ANCHORAGE」の文字は立面図の位置（正面のほぼ中央）に。
  2. **サンドバッグのフレーム**は 2 台とも南北向きで、西の列（バッグ 1・3）と東の列（2・4）を吊るす。以前は東西向き・（1・2）（3・4）の組だった。柱の位置を図面の H 印に合わせた。直前のコミットの `around` と scaleXZ 1.3 は取りやめ。
  3. **受付カウンター**: (7.41,7.34)・長さ 2.0m → (7.10,7.92)・長さ約 3.05m。
  4. **正面のモニター**: (6.14,0.83) → (2.90,0.83)（リングの北の壁）。
- **図面と合っていた**: 部屋の外形・リング（4.5m 角・西壁から 0.31m）・サンドバッグ 4 本の位置・マシン・柱（通り芯 9×D）・更衣室・西壁の棚と鏡。
- **PASS**: `rojo build`。Studio MCP ソロ Play で位置を図面座標に戻して測定: 柱 (6.61,2.12)(7.28,5.69)(8.37,2.76)(9.03,6.32)＝図面の H 印と一致、バッグと柱の間 1.21〜1.23m（ゲーム内＝図面 0.87m × √2）、主扉の中心 X 7.81、カウンター (7.10,7.92)・3.12×0.68m、モニター (2.90,0.83)。画面キャプチャが図面のパース（リング・フレーム 2 台・東のガラス）と同じ並びになった。
- **NOT RUN**: 2 人以上・スマホ実機。展開図（A-25）の高さ方向の細かい照らし合わせ（フレームの高さ・棚の段数など）。

## サンドバッグの位置と、技で揺れるように — Claude 2026-11-23

> オーナーの指示（2026-11-23 10:04 JST）。ブランチ `claude/sandbag-fix`（PR #13 までマージ済みの内容から）。

- **原因**: GYM-101 で水平を √2 倍にしたとき、バッグの位置だけが広がり（フレームの中心から 0.95m → 1.34m）、等倍のフレームの柱（1.25m）と重なった。
- **変更**: バッグは「フレームの中心（√2 倍）＋図面どおりの間隔（1.9m・倍率なし）」に置く（`GymPlan.PROPS` の `around`）。フレームは梁を 1.3 倍に伸ばして柱を外へ（`scaleXZ = 1.3`）。モンコンを着けた本物のプレイヤーの技が届くとサンドバッグが揺れる（`GymArena.strikeBags`・サーバーだけで判定・REACH と CONE_DOT をそのまま使用・見た目だけ）。
- **PASS**: `rojo build`。Studio MCP ソロ Play: バッグと柱の距離 0.30〜0.33m → 0.68〜0.70m。モンコンなしは揺れない・モンコンありのジャブとハイキックで揺れる・背中を向けると揺れない。
- **NOT RUN**: 2 人以上・スマホ実機。

## HUD-MOBILE — スマホで試合が見える画面に — Claude 2026-11-23

> オーナーがスマホで遊んだあとの指示（2026-11-23 09:48 JST）。ブランチ `claude/mobile-hud`（PR #12 までマージ済みの内容から）。

- **変更**: 技のボタンを右下の丸い半透明 3 つ（各 60px）に、情報（残り時間・ふっとび・のこり・技の名前）を上の細い帯に、モンコンのボタンを下の中央の 1 つ（着けたあとは左上の小さな「やめる」）に。「とうほう」「あそびかた」「ロッカー」は右上の小さなボタン（着けている間は「とうほう」だけ）。モンコン台の吹き出しは小さくし、着けている間・試合中は消す。細い画面ではカメラの視野を広げる。Idle の文言（S6）・通報の案内・保護者向けの看板は残した。
- **PASS**: `rojo build`。Studio のデバイスシミュレーター（iPhone 17 Pro・横向き・表示 750×381）でソロ Play。着ける前・着けたあとの画面キャプチャで、画面のまん中が空くこと・丸ボタンがジャンプボタンと重ならないこと・吹き出しが消えることを確認。コンソールにエラーなし。
- **NOT RUN**: スマホ実機・タブレット・2 人以上。ゲームは横向き専用（`LandscapeSensor`）。

## P1-MOTION-002 追補 2 — フックを左・アッパーを右に — Claude 2026-11-23

> オーナーの実機操作のあとの指示（2026-11-23 09:27 JST）「ジャブは左のパンチ、ストレートは右のパンチ、フックは左の横パンチ、アッパーは右の縦パンチ」。ブランチ `claude/punch-sides`（PR #8 マージ後の内容から）。

- **変更**: ジャブ（左）・ストレート（右）は元から指示どおりだったので変えていない。フックを右→左、アッパーを左→右に作り直した（`CombatMotionSpecs.luau`。腰と肩のひねりも左右を入れ替え）。`scripts/gen-animation-models.py` で作り直すと、変わったのはフックとアッパーの 2 つだけ。2 つを再アップロード（作成者はオーナーのアカウント・審査 Approved。オーナーの承認「アニメーションはアップロードしてよいです」の範囲）し、`ANIMATION_IDS` を差し替えた（旧 ID は使わない）。
- **PASS**: `rojo build`。Studio MCP ソロ Play: 当たる瞬間の手の位置（キャラから見て x が負＝左）。ジャブ 左手 (-0.8,0.5,-2.3)・ストレート 右手 (-0.2,0.8,-2.1)・フック 左手 (-0.2,1.4,-1.6)（左から顔の前へ横に回る）・アッパー 右手 (0.8,1.8,-0.7)（右手が下から上へ）。4 つともアップロード済みの ID で再生。
- **NOT RUN**: Roblox のアプリでの確認（人間）。

## P1-MOTION-002 追補 — アニメーション素材のアップロードと連打の間隔 — Claude 2026-11-23

> Codex A1（`docs/REVIEW_2026-11-23_STAGE_A1.md`・PR #10 側に保存）の blocker と major への対応。オーナー承認「アニメーションはアップロードしてよいです」（2026-11-23 09:00 JST）。ブランチは Ryota さんのコマンドで main に追従済み。

- **アップロード**: 技 9 種＋当たったときの動き 2 種＝ 11 個を Open Cloud（Assets API・assetType Animation・`.rbxm`）で。作成者はオーナーのアカウント（users/12007723034）・審査はすべて Approved。ID は `CombatMotionConfig.ANIMATION_IDS`。元データは `assets/animations/`、再生成は `scripts/gen-animation-models.py`。
- **コード**: `CombatMotion` はアップロード済みの ID を優先し、無いときは Studio の中だけ一時 ID。公開環境で ID が無ければ動かないだけ。起動時に先読み。`SmashHud` の連打の間隔をサーバーと同じ数え方に（拒否される入力でコンビネーションが進まない）。
- **PASS**: `rojo build`。Studio MCP ソロ Play: 11 個すべてがアップロード済みの ID で再生され、当たる瞬間の手足の位置が実行時に作った動きと同じ（例: ジャブ 左手 (-0.9,0.5,-2.3)・ミドル 右足 (0.3,-0.8,-2.1)・のけぞり 頭 (0.0,0.8,1.3)）。
- **NOT RUN**: 公開サーバー（Roblox のアプリ）での再生確認（人間。PRIVATE のまま、ゲームに入って技を出せば分かる）。2 人での当たり。

## P1-MOTION-002 — パンチ・キックの技とコンビネーション — Claude 2026-11-23

> オーナーの指示（2026-11-23 08:17 JST）。ブランチ `claude/p1-motion-002`（main から。GYM-101 の PR #7 とは別）。詳細は `docs/COMBAT_MOTION_PLAY.md` 末尾。

- **変更**: `CombatMotionConfig`（見た目の技 9 種・区分の対応・続けて押したときの順番・コンビネーション名・サーバー検証 `gestureFor`）、新規 `CombatMotionSpecs`（技ごとの全身キーフレーム・当たったときの動き）、`CombatMotion`（R15 の全関節に対応・前の技の動きを止めてつなぐ）、`SmashHud`（ボタンから技を選ぶ・ひざ蹴りの判定・技名とコンビネーション名の表示・連打の間隔を COOLDOWN に）、`SmashCombatService`（gesture の検証・Motion に gesture を送る・当たった人ののけぞり）、`Config`（ボタン名「パンチ」「キック」「ハイキック」・あそびかたの文言）。凍結値 S8・REACH・WINDUP・COOLDOWN は不変。
- **PASS**: `rojo build`。Studio MCP ソロ Play: 9 種の技と当たったときの動きを、当たる瞬間で止めて手足の位置を測定（ジャブ・ストレートは手が前・肩の高さ、フックは顔の前を横から、アッパーは下から上、ロー／ミドル／まえげりは足が前の低・中・中の高さ、ひざは前に突き上げ、のけぞりは頭が後ろ）。最初は回し蹴りとフックの向きが逆だったので、測定値で関節の向きを直した。サーバー検証: 正しい組み合わせ（jab+hook・smashKick+highKick・frontKick+knee・gesture なし→lowKick）は全員に届き、区分ちがい（jab+highKick・frontKick+uppercut）と型ちがい（数値）は捨てられた。キー入力（J・K・L）で「ジャブ／ワンツー！／ワンツー・ロー！／ワンツー・フック！／フルコンビネーション！／ローキック／ミドルキック／キックコンビネーション！／ハイキック」の表示を確認。コンソールにエラーなし。
- **NOT RUN**: 2 人での当たり（のけぞりは相手が本物のプレイヤーのときだけ）・Local Server・スマホ実機。公開サーバーでの `RegisterKeyframeSequence` の動作（P1-MOTION-001 から同じ方式。必要なら Animation 素材のアップロードに切り替える＝オーナー確認が要る）。
## GYM-102（3b）— 写真素材の質感（CC0・アップロードあり）— Claude 2026-11-23

> オーナー「おすすめで進めて」（2026-11-23 08:46 JST）＝ ambientCG の写真素材をダウンロードし、Roblox へアップロードする案。ブランチ `claude/gym-102`。

- **素材**: ambientCG（CC0・1K-JPG）`Fabric036`（リングのキャンバス）・`Leather035D`（革。ベージュをグレーに変換）・`Fabric082A`（床のシート）・`PaintedPlaster017`（塗装の壁）・`Concrete034`（天井）。`assets/textures/gym/<名前>/` に albedo・normal（NormalGL）・roughness。出典と `rbxassetid` は `assets/manifest.json`。
- **アップロード**: `upload_image`（一時ローカル HTTP・127.0.0.1・終了後に停止）で 15 枚。写真の明るさ（平均約 185）のままだと Part.Color と掛け合わさって暗くなったので、albedo 5 枚を平均約 238 に明るくして再アップロード（計 20 枚。最初の albedo 5 枚は使っていない）。MaterialService に MaterialVariant 5 つ（GymRingCanvas・GymLeather・GymFloorTarp・GymPaintedWall・GymCeiling）。`save_place` version **75**・プレース名と体験名を `SMASH STUDIO v0.1 r75` に更新（200）。
- **コード**: `GymPlan.SHELL_VARIANTS`（床・天井・塗り壁）と `VARIANT_TINT_LIFT = 0.28`（写真を重ねると色が濃く見えるので、図面の色に見えるよう少し白へ寄せる）・`PROP_MATERIALS` にキャンバス・革の variant（サンドバッグ・台座・パッド・マシンの座面）。床は Plastic＋GymFloorTarp に変更。`MaterialCatalog` に 5 つの名前。
- **PASS**: `rojo build`。Studio MCP ソロ Play: 各パーツに variant が当たっていることを確認。試合カメラとリングの近くから画面キャプチャ（キャンバスの織り目・サンドバッグの革・塗り壁のむら）。
- **NOT RUN**: スマホ実機の FPS と見え方（人間）。
- **未コミットのまま残る Studio 側の変更**: なし（MaterialService は place に保存済み）。
- **実現性確認 A1 への対応（`docs/REVIEW_2026-11-23_STAGE_A1.md`）**: 素材が place に無いときは色を寄せない・床とプロップのすべり・はね方は元の材質のまま（摩擦 0.20 を Studio で確認）。P1-MOTION-002 の blocker（公開環境で `RegisterKeyframeSequence` が使えない）はアニメーションのアップロードが要るのでオーナーの確認待ち。

## GYM-102（3a）— アップロードなしの質感と照明 — Claude 2026-11-23

> オーナー「再起動しました。進めてください」（2026-11-23 08:40 JST・コーディネーター経由「試し遊びを待たずに段階3へ」）。ブランチ `claude/gym-102`（GYM-101 のブランチ `claude/project-thread-25593k` から）。

- **変更**: `GymPlan.MATERIALS`（床 Rubber・更衣室/事務所 Plastic・天井 Concrete・サッシ Metal・柱は既存の MaterialVariant `GymConcreteWall`）と `GymPlan.PROP_MATERIALS`（リングのキャンバス Fabric・台座とコーナーパッド Leather・ロープ Rubber・ポスト Metal＋`GymMetalTrim`・モニター画面 Glass・受付の天板 Marble など）。`GymShell`・`GymProps` が当てる。色は図面の色のまま（Roblox の PBR 材質は Part.Color で色がつく）。`EnvironmentLighting` に影のやわらかさ・露出・色補正・ブルーム（place に最初からある効果を使い、重ねない）。**新しいアップロードはなし**（MaterialVariant は AST-MAT-001 でアップロード済みの 4 つだけ）。
- **PASS**: `rojo build`。Studio MCP ソロ Play: 各パーツの材質が当たっていることを確認（床 Rubber・天井 Concrete・柱 Concrete/GymConcreteWall・マット Fabric・台座 Leather・ポスト Metal/GymMetalTrim・ロープ Rubber・天板 Marble・サッシ Metal）。色補正・ブルームが Lighting にある。試合カメラの位置と、リングの近くからの画面キャプチャで見た目を確認（コーナーパッドの革のしわ・キャンバスの布目が見える）。
- **NOT RUN**: スマホ実機の FPS（人間）。3b（Blender で作るテクスチャ・SurfaceAppearance）はアップロードが要るので、オーナーの確認後。
- **気づき**: 床のクリームは実物どおりでもやや平板。リングの影が床にほとんど落ちない（照明の設定・Lighting の技術は place の設定で、スクリプトから読めなかった）。

## GYM-101 — 広さ 2 倍のグレーボックス — Claude 2026-11-23

> オーナーの選択「全部おすすめで」（2026-11-23 07:57 JST・企画書 `docs/proposals/STAGE_REDESIGN_2026-11-23.md` 7 章）。ブランチ `claude/project-thread-25593k`（PR #7）。

- **変更**: `GymPlan.PLAN_SCALE = √2` と `GymPlan.planVector(X, h, Y)`（水平だけ倍率・高さは等倍）を追加し、図面座標の変換をすべてこれに統一（`GymShell`・`GymProps`・`GymLights`・`GymArena`・`Arena`・`WorldBuilder` の看板）。天井 3.5→4.5m。壁の厚み・扉の幅も水平なので倍率で広がる。設備は人の大きさのまま位置だけ広げ、リングだけ `scaleXZ`（1m を超える水平の辺と位置を √2 倍。ポスト・ロープの太さ・パッドは等倍）。`Config`: `READY_RADIUS_STUDS` 20→28・`READY_TOLERANCE_STUDS` 10→14・`CAMERA_HEIGHT` 9→13・`CAMERA_BACK` 19→27・`KB_SCALE` 1.6→2.26（凍結値 S8・REACH・WINDUP・COOLDOWN は不変）。
- **PASS**: `rojo build`。Studio MCP ソロ Play（Rojo の同期で反映済みを確認）: 部屋 約 64×77 studs・リングの台座 22.7 studs（6.36m）・マット 21.7 studs に `FightFloor` 属性あり（リングアウト判定はマットの大きさを読むので自動で追従）・出現はリングの南（リング中心まで約 20 studs）・モンコン ON → 3 秒でコーチと練習が始まり Scriptable カメラ（高さ 13・南へ 27）でリング全体が画面に収まる。保護者・通報の看板が図面の座標のままで部屋の中央に浮いていたのを発見し、`planVector` に直した。
- **NOT RUN**: リングアウト・ふっとびの距離の実測（コーチは立ち位置へ戻るため測れない）、2 人／4 人の Local Server（人間・「180 秒に何回飛んだか」「空振りに見えたか」「4 人で窮屈か」を見てほしい）、スマホ実機。試合の終わりまでは Play していない（保存が走らないように 1 分ほどで止めた）。
- **気づき（未対応）**: モンコン台の吹き出し「モンコンを つけよう！」が試合中もリングの手前に重なる（既存の動き）。

## Codex レビューの推論の強さを medium に — Claude 2026-11-23

> オーナーの選択（コーディネーター経由）「推論の強さを medium に下げる（モデルは gpt-6.2-sol のまま）」。ブランチ `chore/codex-effort-medium`（main から）。

- **理由**: これまでのレビューは、モデルは gpt-6.2-sol だったが、PC 全体の設定（`~/.codex/config.toml` の `model_reasoning_effort = "high"`）を引き継いで推論の強さが high で動いていた（1 回あたり約 10〜12 万トークン）。sol の軽量版（mini/lite）は存在しない（`~/.codex/models_cache.json` で確認）ので、モデルは変えずに推論の強さだけ下げる。
- **変更**: `scripts/launcher-common.ps1` にモデル `gpt-6.2-sol` と推論の強さ `medium` を固定の定数としてまとめ、`Get-CodexExecArgs` で `codex exec` の引数（`-m gpt-6.2-sol -c model_reasoning_effort=medium -s read-only --ephemeral …`）を作る。ほかのモデル・強さを渡すと止まる。`scripts/run-codex-review.ps1` の `-Model` 引数は削除。`~/.codex/config.toml` は変えていない。`/team-cycle` の指示文に「差分と、そこで変わったファイルだけを見る」を追加。team-cycle・README・AI_TEAM_WORKFLOW・CLAUDE.md・AGENTS.md に推論の強さを追記。
- **PASS**: `scripts/test-launchers.ps1` ALL PASS（36 件・今回 16 件追加: 引数に medium が 1 つだけ入る・モデルは gpt-6.2-sol・ほかのモデル/強さ/大文字違いは拒否・起動スクリプトに -Model 引数がない）、`test_guard.py` ALL PASS、`check-mcp-sync.py` ALL PASS、スクリプト 3 本の構文チェック 0 エラー。
- **NOT RUN**: 起動スクリプトでの実際の Codex 実行（トークン数の変化は次のレビューで確認）。GitHub 側の `@codex review` のモデル・強さはクラウド側の設定で、リポジトリからは変えられない。

## OPS-002 — PR #3 の Codex レビュー（ca89986）の P1 2 件 — Claude 2026-11-23

> オーナー指示「現状を確認してネクストアクションを実施してください」（コーディネーター経由）。PR #3（draft・CI PASS・MERGEABLE）。`@codex review` は付けない（Codex の消費を抑える）。

- **P1-1（再現: exit 0）**: `git push -vf origin HEAD`・`git push -uf origin feat/x`（短いオプションをまとめた force）、`git push --branches`（`--all` の別名）が通った。→ 禁止リストをやめ、add・commit・push のオプションを**許可リスト**に変更。まとめた短いオプションは 1 文字ずつ確認、省略形の長いオプション（`--forc`・`--am`）は拒否。push は `git push [-u|--set-upstream] origin <今のブランチ>` の形だけ（素の `git push`・`origin HEAD` も拒否に変更）。
- **P1-2（再現: exit 0）**: `git -C <main の別ワークツリー> commit`、`--git-dir/--work-tree` 付きの commit、`git -C <別> push` が、プロジェクト側のブランチだけを見て通った。→ 書き込みは**実際に動くワークツリー**（フックの cwd → コマンド内の `cd`/`pushd`/`Set-Location` → `git -C`）で判定し、そこがこのプロジェクトで、かつ feature ブランチであることを必須にした。`--git-dir`/`--work-tree`/`--namespace` と `GIT_DIR=` などの環境変数、行き先が読めない `cd`（変数・`cd -`）は拒否。
- **PASS**: `test_guard.py` ALL PASS（404 ケース・今回 29 件追加、既存 2 件を厳格化に合わせて変更）、OPS-001 の再現スクリプト 2 本 PASS、`check-mcp-sync.py` ALL PASS、`scripts/test-launchers.ps1` ALL PASS。再現した 6 パターンはすべて exit 2。
- **NOT RUN**: GitHub 側 Codex の再レビュー（指示によりコメントしない）。

## HANDOFF 表 D の改訂 — Claude が PR まで出す — Claude 2026-11-22

> オーナー指示 18:41「プルリクまでClaudeで出すようにして」、18:47「10行を消してよい」。ブランチ `chore/team-cycle-ops-002`（未コミット・PR #3 に入る）。

- **guard**: feature ブランチ（main/master/detached 以外）でだけ、`git switch -c`/`checkout -b`、`git add`（`-f` 不可）、`git commit`（`--amend`/`--no-verify` 不可）、今のブランチの `git push`（force・`+refspec`・main・ほかのブランチ・`--delete`・`--tags`・`--all` 不可）、`gh pr create`/`edit`/`comment` を許可。merge・rebase・reset・tag・pull・fetch・`gh pr merge`/`close`/`review`/`ready`・release は今までどおり拒否。
- **settings.json**: deny から commit・push・`gh pr create`/`edit`/`comment` の 10 行を削除（最初の試みは Claude Code の自動モードの安全機能に止められ、オーナーの明示の許可「10行を消してよい」のあとで Edit で削除）。merge・rebase・reset・tag・`gh pr merge`/`close`/`review`・`gh release` の deny は残した。
- **文書**: HANDOFF（表 D・冒頭の注記）、CLAUDE.md（Roles・手順 1 と 5）、AGENTS.md、AI_TEAM_WORKFLOW、HARNESS_CLAUDE、`/pr-draft`（PR を draft で作り `@codex review` をコメントするところまで）、`/team-cycle`、README。Obsidian 40 の役割表への反映はオーナー。
- **PASS**: `test_guard.py` ALL PASS（375 ケース。feature ブランチで許可 11・拒否 28、main で拒否 3 を追加。既存のすり抜けテストは main 上の仮のリポジトリで実行）、OPS-001 の再現スクリプト PASS、settings.json の JSON 検証。
- **NOT RUN**: Claude による実際の commit・push・PR 作成（設定の反映には Claude Code の再起動が必要）。
- **人間に強く推奨**: GitHub の `main` のブランチ保護（PR とレビュー必須・直接の push 禁止・CI 必須）。

## OPS-002 — PR #3 の GitHub 側 Codex レビューへの対応 — Claude 2026-11-22

> PR #3（draft）。CI（GitHub Actions）は dac5a00 で PASS（40 秒）。GitHub 側の Codex が 15eb215 をレビューし、指摘 4 件（P1×2・P2×2）。オーナーが修正のコミットを試みた（18:14）ので、修正の指示と受け取って対応。未コミット。

- **P1 起動スクリプト**: `[mcp_servers.extra] # local server` のような行末コメント付きの表を読み飛ばしていた → コメントを外して判定、サブテーブルだけの書き方（`[mcp_servers.x.env]`）でもサーバー x を無効化、`[mcp_servers]`・`[[mcp_servers…]]`・ルートの dotted key などは停止（fail closed）。オフラインの自己テストで確認（実際のユーザー設定も正しく読める: node_repl・playwright）。
- **P1 guard**: 二重引用符の中の `$( )` とバッククォートが素通りしていた（`echo "$(codex exec --dangerously-bypass-approvals-and-sandbox x)"`）→ 中身を別のコマンドとして検査。単一引用符の中は文字のまま。
- **P2 guard**: `echo frozen > docs/./SPEC.md` のような書き方で保護ファイルの判定をすり抜けていた → パスを正規化（`./`・`//`・`..`・`\`）してから比較。
- **P2 起動スクリプト**: `-OutDir` を変えると同じ試行番号を再予約できた → 予約の台帳を `%LOCALAPPDATA%\anchorage-smash-studio\codex-reservations\` に固定。
- **PASS**: `test_guard.py` ALL PASS（333 ケース・今回 10 件追加）、起動スクリプトの構文チェック 0 エラー、TOML の読み方の自己テスト 9 件。
- **NOT RUN**: 起動スクリプトの実際の実行、GitHub 側 Codex の再レビュー（push 後に `@codex review`）。
- **MCP 名の比較を大文字小文字で区別（オーナー指示 18:37）**: PowerShell の `-notcontains` は大文字小文字を区別しないので、ユーザー設定の `roblox_studio`・`BLENDER` のような別のサーバーを、プロジェクトのサーバーと取り違えて無効にしないところだった。TOML のキーは大文字小文字を区別するので、`-cnotcontains`/`-cnotmatch` に変更。判定を `scripts/launcher-common.ps1` の `Read-CodexMcpServerNames`・`Get-CodexMcpDisableArgs` に分けて、オフラインのテスト `scripts/test-launchers.ps1`（21 件・Codex/Grok は起動しない）を新規追加し、CI にも組み込んだ。ALL PASS。
- **再レビュー（1b3880a）**: CI PASS（42 秒）。GitHub 側 Codex の新しい指摘 1 件 [P1]: `"mcp_servers" = { extra = {...} }`（引用符付きのルートキーとインラインテーブル）を起動スクリプトが見落とす。もう 1 件（guard.py:247）は 15eb215 の古い指摘が新しいコミットに表示されているだけで、1b3880a では解消済み（exit 2 を確認）。
- **対応**: 起動スクリプトの TOML の読み方を、行ごとの正規表現から本物の TOML パーサー（新規 `scripts/list-codex-mcp-servers.py`・Python tomllib）に変更。読めない・形が違う・Python がない・変わった名前のときは停止。9 通りの書き方（引用符付きルートキー・行末コメント・サブテーブルだけ・引用符付きの表名・dotted key・ルートのインライン表・壊れた TOML・形の違い・MCP なし）で確認し、実際のユーザー設定も node_repl・playwright と正しく読めた。PowerShell 5.1 で JSON の配列が 1 つにまとまる癖も直した。

## OPS-002 追補 — CI（GitHub Actions）— Claude 2026-11-22

> オーナー指示 18:02「.github/workflows/ を作って」。ブランチ `chore/team-cycle-ops-002`（未コミット・PR #3 に入る）。

- **追加**: `.github/workflows/ci.yml` — Windows のランナーで `python .claude/hooks/test_guard.py`・`python scripts/check-mcp-sync.py`・Rojo 7.7.1 をリリースから取得して `rojo build`。PR と main への push で動く。権限は `contents: read` だけ。
- **PASS（手元）**: 同じ 3 つのチェックは手元で PASS（test_guard 323 ケース・check-mcp-sync ALL PASS・rojo build）。Rojo 7.7.1 のリリースに `rojo-7.7.1-windows-x86_64.zip` があることを `gh api`（読み取り）で確認。
- **NOT RUN**: GitHub 上での実際の実行（push 後に確認）。Studio・Local Server・スマホは CI の対象外。
- **人間の作業**: `gh auth refresh -h github.com -s workflow`（workflow の権限）→ commit → push。必要なら main のブランチ保護で CI を必須にする。

## OPS-002-A4 の指摘への小さな修正（案 A）— Claude 2026-11-22

> オーナー承認 17:44「A 小さく直してPRへ」。ブランチ `chore/team-cycle-ops-002`（未コミット）。Codex・Grok は動かしていない（OPS-002 の Codex は 4/4 で上限）。この修正は **Codex のレビューを受けていない**（PR 側のレビューで確認する）。

- **guard**: `git reflog expire/delete`・`--output`・`--ext-diff`・`--textconv`・`grep -O`/`--open-files-in-pager`・表示以外の `git -c`（pager・editor・diff ドライバなど）を拒否。gh の `--help` は単純なヘルプ呼び出しのときだけ許可。誤検知を解消（`git config get/list`・`git config --file … --get`・`git log --grep=rename -- docs/SPEC.md`）。保護ファイルへの書き込み判定を、書き込みコマンド・`sed -i`/`perl -pi`・リダイレクト先で判定する方式に変更。
- **起動スクリプト**: 共通部分 `scripts/launcher-common.ps1` を新規。リパースポイント（ジャンクション・シンボリックリンク）を通るパスを拒否、`<ID>-A<n>.reserved` を排他作成して同じ試行番号の再利用を防止、毎回 GUID のフォルダ、起動失敗時もエラーと欠けたファイルを JSON に記録。Codex: 引用符付きの TOML 表名に対応し、解釈できない MCP 定義なら停止。Grok: 1 行目が `# SANITIZED SUMMARY` と完全一致、検証したバイトをそのまま非公開のフォルダに写して Grok に渡し、そのバイトのハッシュを記録。
- **team-cycle**: Claude が直したあとの回は作業ツリーのパッチ（未追跡を含む）をファイルにしてそれをレビュー対象にし、ダイジェストを記録・Codex に 1 行目で報告させて照合（または人間にコミットしてもらってから新しい SHA をレビュー）。すべての試行で終了処理（終了コード・欠けたファイル・ハッシュの記録）。git の情報は `git rev-parse --git-dir --git-common-dir` から取り、`info/exclude`・`hooks/` も含め、NUL 区切りで列挙、削除された追跡ファイルも記録。
- **文書**: AI_TEAM_WORKFLOW（Grok の「許可があれば」の例外を削除）、ENV_SETUP（Grok は任意 → 標準で行いオーナーは飛ばせる）、HARNESS_CODEX（progress.md の主張を根拠にしない・保存は Claude）、提案書の 3〜5 章に「履歴」と明記。README に「guard はうっかりミスを止める柵で、安全の境界ではない」と本当の守り（settings.json・自動承認モードにしない・GitHub のブランチ保護・人間の commit/merge）、閉じていない経路を明記。
- **PASS**: `test_guard.py` ALL PASS（323 ケース）、`check-mcp-sync.py` ALL PASS（WARN 13・ユーザー全体の設定）、OPS-001 の再現スクリプト 2 本 PASS、Codex R2 と Grok R1 の全パターンが exit 2・意図した使い方が exit 0、起動スクリプト 3 本の構文チェック 0 エラー、起動スクリプトの補助関数の自己テスト（TOML の表名・排他予約・内外判定）PASS。
- **NOT RUN**: 新しい起動スクリプトでの Codex/Grok の実行（上限・未承認）、この修正の Codex レビュー、Grok の実際のツール一覧の確認、ジャンクションを使った実地テスト。
- **閉じていない経路**: インタープリタ・スクリプトファイル経由、起動スクリプトや guard 自体の書き換え、保護対象の名前が出てこない変数のコマンド、`xargs`、`env -S`。

## OPS-002 Codex R2 の指摘 A〜E の修正 — Claude 2026-11-22

> オーナー承認 17:14「A〜Eをすべて直す」。ブランチ `chore/team-cycle-ops-002`（未コミット）。ユーザー全体の設定は変えていない。Codex・Grok は動かしていない（OPS-002 の Codex 呼び出しは 3/4 回のまま）。

- **A. guard の作り直し**: git・gh を読み取りの許可リスト方式に変更（それ以外は拒否）。判断できない書き方（`if`/`do` の中・単語の途中の `\`・`git>out` のようにくっついたリダイレクト・`Start-Process`/`Invoke-Command`/`Set-Alias`/`eval` と保護対象の組み合わせ・`& $x`/`& ('co'+'dex')`/`$c push`）を拒否。シェルからの `docs/SPEC.md`・`feature_list.json` への書き込みを拒否。誤検知（`git branch --contains HEAD`・`git tag --list`・`echo 'bash -c git push'`）を解消。Codex と Grok は直接起動を拒否し、信頼済みの起動スクリプト `scripts/run-codex-review.ps1`・`scripts/run-grok-critique.ps1` からだけ（モデル・読み取り専用・`--ephemeral`・標準入力の指示文・リポジトリ外で毎回違う保存先・`CODEX_HOME` を外す・ユーザー全体の Codex MCP を無効化／空のフォルダ・`GROK_*_MCPS_ENABLED=false`・1 ターン・`--permission-mode default`・`# SANITIZED SUMMARY` の要約だけ）。
- **B. team-cycle**: 試行 ID `<ID>-A<n>` を起動前に progress.md に予約（失敗も数える）、起動スクリプト経由、追跡・未追跡・**無視**ファイルのバイトのハッシュと git のメタ情報（refs・stash・`.git/config`・`HEAD`・`index`）を前後で比較（取れなければ失敗扱い）、結果・stdout・stderr を原文のまま保存してハッシュを記録、判定はレビューした SHA と差分のダイジェストに結び付け、PASS のあとの修正は「レビューされていない」として人間へ、凍結仕様・passes・表 D・PUBLIC に関わる指摘や修正は止めて人間へ、どこで終わっても同じ引き渡し。独立性の限界 3 つを明記。
- **C. MCP**: `.codex/config.toml` の clusterControl を無効化（読み取りツールでも一時ファイルを書く）。`check-mcp-sync.py` がユーザー全体の Codex のサーバー・approval_mode、Grok の `permission_mode`、Grok が取り込む Claude/Cursor の MCP を WARN 表示（変更はしない）。
- **D. 文書**: HANDOFF（Codex の起動・結果の保存は Claude・G2 の編集リストの passes を人間だけに）、`harness/HARNESS_CLAUDE.md`、`docs/END_TO_END_GAME_LIFECYCLE.md`、`/concept-brief`、提案書の役割表、AGENTS・CLAUDE・AI_TEAM_WORKFLOW の起動のしかた、`.claude/README.md` の範囲と限界、`docs/ENV_SETUP.md`。
- **E. 例外の記録**: Grok R1 でコード（guard.py 全文と差分）を送った件を `review_feedback/OPS-002_R1_grok.md` に例外として記録。**オーナーが 2026-11-22 17:34 JST に承認**（「Grok の例外の記録を、認める」）。ルールは変えない（今後 Grok には起動スクリプト経由で伏せた要約だけ）。
- **Grok のユーザー設定**: オーナーが 17:14 に変更。`~/.grok/config.toml` の `[ui] permission_mode` が `"default"` になっていることを読み取りで確認（17:15 頃・そのキーだけ表示）。`check-mcp-sync.py` は OK と表示。

## OPS-002 Codex 呼び出し記録（/team-cycle の回数管理）

- 1 回目 2026-11-22 15:22 JST `codex exec -s read-only --ephemeral review --commit 6f36a0d …` — 引数エラー（終了コード 2）・レビューなし
- 2 回目 2026-11-22 15:26 JST `codex exec -s read-only --ephemeral -o … -` — 使用量上限で途中終了（終了コード 1）・判定なし
- 3 回目 2026-11-22 16:58 JST（オーナー許可「Codex を1回使ってよい」）`codex exec -m gpt-6.2-sol -s read-only --ephemeral -o <scratchpad>/OPS-002_codex_r2.md - < <scratchpad>/codex_prompt_OPS-002_r2.txt` — 対象 `5a138c5..30db006`。起動前に記録。結果は下に追記（3/4 回）
  - 結果: 16:58–17:06 JST、終了コード 0、121,667 トークン、判定 **FAIL**（blocker 4・major 7・minor 1）。原文 `review_feedback/OPS-002_R2_codex.md`（SHA-256 a2e96021…20d72）、ログ `review_feedback/OPS-002_R2_codex_raw.log`（6a83349a…86471）。前後でリポジトリ（HEAD・status --ignored・diff・diff --cached・未追跡のハッシュ）は同一。Codex が挙げた guard のすり抜け 18 件と誤検知 3 件を Claude が本物の guard で再現。未修正（オーナー承認待ち）。
- 4 回目 `OPS-002-A4` 2026-11-22 17:36 JST（オーナー許可「Codex を1回使ってよい」）— 起動スクリプト `scripts/run-codex-review.ps1` 経由、対象 `5a138c5..37bd8af`（HEAD 37bd8af）。起動前に予約。結果は下に追記（4/4 回・これで上限）
  - 結果: 17:36–17:41 JST、起動スクリプトは正常に動作（終了コード 0、ユーザー全体の MCP の playwright・node_repl を無効化して起動、結果はリポジトリ外 `%TEMP%/anchorage-codex-review/`）。98,049 トークン。判定 **FAIL**（digest e4681dcd…ed317 に対して。blocker 4・major 7・minor 1）。原文 `review_feedback/OPS-002_A4_codex.md`（SHA-256 0dba712b…69dce）、stdout `…_stdout.log`（2482c8c0…a7818）、stderr `…_stderr.log`（676e2fdf…ae60fe）。起動前後のバイト単位のマニフェスト（179 ファイル＋git の情報）は同一。Claude が本物の guard で再現: reflog expire/delete・`git diff/log --output=`・`git grep -O`・`--ext-diff`・インタープリタ経由・`powershell -File`・`gh … --help` の抜け道が exit 0、`git config get`・`git config --file … --get`・`git log --grep=rename -- docs/SPEC.md` の誤検知が exit 2、起動スクリプトの正規表現が引用符付きの TOML 表名を見落とす。`review_feedback/latest.json` は OPS-001 の Codex のファイル（未コミット）なので更新していない。**未レビューの変更**: 37bd8af のあとに Claude が guard.py の呼び出し演算子の判定（`. $S` の誤検知）を 1 か所直した（この A4 の対象外）。OPS-002 の Codex 呼び出しはこれで 4/4（上限）。

## OPS-002 追補 — MCP を Claude・Codex・Grok・Cursor でそろえる — Claude 2026-11-22

> オーナー指示 16:26「周辺のMCPはClaudeでもCodexでもGrokでも、このワークスペースで使えるように環境を合わせてください」。ブランチ `chore/team-cycle-ops-002`（未コミット・OPS-002 のコミットとは別にする）。ユーザー全体の設定（`~/.codex/config.toml`・`~/.grok/config.toml`）は変えていない。

- **変更**: `.mcp.json` に `clusterControl` を追加（正本、3 サーバー）。`.codex/config.toml` を新規（同じ 3 サーバー、読み取り専用のツールだけ `enabled_tools`）。`.claude/settings.json` に clusterControl（status/screenshot は allow、click/drag/key は ask）。`scripts/check-mcp-sync.py` を新規（4 つの設定の名前・コマンド・引数と、Codex の公開ツールが allow だけかを確認）。guard — Claude が起動する Grok に `GROK_CLAUDE/CURSOR/CODEX_MCPS_ENABLED=false` を必須化（テスト 3 件追加）。`CLAUDE.md`・`.claude/README.md`・`docs/ENV_SETUP.md`（15:59 の Grok の行はそのまま）。`.grok/config.toml` はオーナーが作ったものをそのまま使用。
- **わかったこと（読み取りのみ）**: Grok はリポジトリで起動すると `.claude/settings.json` の 331 ルールと `.claude/hooks`（guard を含む）を読み込む（`grok inspect --json`）。同時に `~/.claude.json`（playwright・notion・freee）と `~/.cursor/mcp.json`（kintone-kerata）の MCP も読み込む。`GROK_*_MCPS_ENABLED=false` または `[compat.claude] mcps = false` で止められる（Grok 本体の文字列から確認）。Codex は MCP サーバーごとに `enabled_tools`/`disabled_tools`/`default_tools_approval_mode`/ツールごとの `approval_mode` を持ち、trusted なプロジェクトの `.codex/config.toml` を読む（Codex 本体の文字列と既存の設定から確認）。
- **PASS**: `py -3 scripts/check-mcp-sync.py` ALL PASS（4 つの設定が一致・Codex の公開ツール 16 個がすべて allow）。`py -3 .claude/hooks/test_guard.py` ALL PASS（218 ケース）。
- **NOT RUN**: Claude Code での clusterControl の実接続（再起動と承認が必要）、Codex が `.codex/config.toml` の MCP を実際に読むか（`codex mcp list` は guard で止めている・モデル実行もしていない）、Grok の MCP での実際のツール呼び出し、`approval_mode` の値の意味（未確認なので使わず `enabled_tools` にした）。
- **人間が確認する 5 項目**: 1) Claude Code を再起動して clusterControl を承認し、ツール一覧に 3 サーバーが出る 2) Cursor/Codex で `codex mcp list` を実行し 3 サーバーが出る 3) Codex の Studio のツールが読み取り系 11 個だけになっている 4) リポジトリで `grok mcp doctor` を実行し 3 サーバーが接続する 5) `py -3 scripts/check-mcp-sync.py` が ALL PASS

## OPS-002 — 役割改訂（企画・設計 Codex＋Grok／実装 Claude）と `/team-cycle`（レビュー段階） — Claude 2026-11-22

> オーナー承認 2026-11-22（「すべておすすめで Claude に任せます」）。提案: `docs/proposals/ROLE_REVISION_2026-11-22.md`。ブランチ `chore/team-cycle-ops-002`（人間が作成）。`src/`・凍結仕様・`docs/SPEC.md`・`feature_list.json`・`passes`・HANDOFF 表 D は変えていない。commit・push・PR は人間。`OPS-002` は仮の作業 ID。

- **変更ファイル**: `HANDOFF.md`（入口の承認記録・設計の担当・レビューの独立・編集権限表 A/C）、`AGENTS.md`（Separation of duties）、`CLAUDE.md`（Roles・Grok の既定化）、`docs/AI_TEAM_WORKFLOW.md`（担当表・同時実行・Automation boundary）、`.claude/hooks/guard.py`（codex/grok の起動フラグの制限）、`.claude/hooks/test_guard.py`（34 ケース追加）、`.claude/commands/team-cycle.md`（新規）、`.claude/README.md`、`docs/proposals/ROLE_REVISION_2026-11-22.md`（APPROVED に更新）、`progress.md`。
- **PASS**: `py -3 .claude/hooks/test_guard.py` ALL PASS（100 ケース。途中で `grok -p "…" --output-format json` を誤って拒否する不具合を 1 件見つけて修正）。`codex exec -s read-only review --help` が構文として受理されること（ヘルプ表示のみ）。
- **FAIL（起動のしかた）→ 修正**: 2026-11-22 15:22 JST、オーナー許可の Codex 1 回目 `codex exec -s read-only --ephemeral review --commit 6f36a0d -o review_feedback/OPS-002_R1_codex.md -`（指示文は標準入力）が「`--commit` と指示文は併用不可」の引数エラーで終了コード 2。レビューは行われず、結果ファイルも作られない。HEAD・`git status`・差分・未追跡ファイルのハッシュは前後で同一（ただし Codex は動く前に終わったので、読み取り専用の効き目の証拠にはならない）。案 A（プロジェクトの会話経由で伝えられたオーナーの選択）で `/team-cycle` を `codex exec -s read-only --ephemeral` + 標準入力の指示文に変更し、`test_guard.py` に例を 3 件追加。
- **Codex レビュー R1（2026-11-22 15:26–15:29 JST・オーナー許可の 2 回目）**: `codex exec -s read-only --ephemeral -o review_feedback/OPS-002_R1_codex.md -`（指示文は標準入力）。起動表示は `sandbox: read-only` / `approval: never`。途中で ChatGPT/Codex の使用量上限に達して終了コード 1、最終判定なし（93,723 トークン）。結果ファイルは空だったので消し、生ログを `review_feedback/OPS-002_R1_codex_raw.log` に保存。前後で HEAD・`git status`・差分・未追跡ファイルのハッシュは同一（Codex は書き込みを試みていないので、書き込みが止められることの証拠ではない）。ログ中で Codex が guard を実際に試し、すり抜けを見つけた（major）。Claude が同じコマンドで再現を確認。
- **R1 の指摘の修正（オーナー承認「1〜3 を直してテストまで行う」）**: `guard.py` — 空白を含む引用文字列を 1 つの置き換えトークンにして値の位置を保つ（OPS-001 R2 の `-H "Accept: …" -f` も解消）、`& ( ) { }`・バッククォート・リダイレクト（`<`・`>`・`2>&1`）を区切りとして扱う、引用符付きの `bash.exe` パスや 1 行に複数あるラッパーも中を調べる、Codex/Grok は禁止の確認をヘルプ判定より先に行い、ヘルプは `--` より前だけ数える、くっついた短いオプション（`-rX`・`-wX`・`-cX`・`-aX`）も見る、Codex の設定の重ね掛け（`-c`/`--config`・`-p`/`--profile`・`--enable`/`--disable`・`--ignore-rules`・`--ignore-user-config`・`-a`/`--ask-for-approval`・`--remote`）はすべて拒否。git/gh の既存ルールにも同じ区切りの扱いが効く（`echo ok & git commit`・`(git push)` を拒否）。
- **PASS**: `py -3 .claude/hooks/test_guard.py` ALL PASS（151 ケース。R1 の 48 ケースを追加）。`review_feedback/OPS-001_guard_repro.py` 6/6 PASS、`review_feedback/OPS-001_rereview_repro.py` 6/6 PASS（修正前は 2 件 FAIL）。正しい使い方（`git status/diff/log`・`2>&1`・`gh api` の GET・`codex exec -s read-only --ephemeral … - < file`・`grok -p "…" --output-format json`）が通ることもテストで確認。
- **Codex のモデル指定（オーナー 2026-11-22 15:59「次回から実行モデルを sol に」）**: `/team-cycle` の起動に `-m gpt-6.2-sol` を追加（`~/.codex/models_cache.json` の sol 系で最新・priority 1。「sol」そのものという ID は無く、候補は gpt-6.2-sol / gpt-6.1-sol / gpt-6-sol / gpt-5.6-sol）。ユーザー設定 `~/.codex/config.toml`（既定 gpt-6-astra）は変えていない。`-m` は guard で許可済み、テスト 2 件追加。
- **閉じていない抜け道**（テキスト検査の限界・README に記載）: `iex`/`Invoke-Expression`、`Start-Process git -ArgumentList …`、インタープリタ経由（`py -c "os.system('git push')"`）、git のエイリアス、変数に入れたコマンド名、スクリプトファイル。
- **Grok R1（Codex の代わり・オーナー指示 15:44「CodexリセットまでGrokで代替して」）**: 15:45–16:03 JST、`grok --prompt-file … --cwd <空のフォルダ> --max-turns 3`、終了コード 0、判定 FAIL（blocker 4・major 9・minor 2）。**Codex のレビューではない。** 送ったのは guard.py 全文と OPS-002 の差分（個人のパス・名前は伏せた）。Grok はツールを使っていない。原文 `review_feedback/OPS-002_R1_grok_raw.json`、要約と再現表 `review_feedback/OPS-002_R1_grok.md`。guard のすり抜け 26 件はすべて Claude が本物の guard で再現。実行中に別の作業で `.grok/config.toml` と `docs/ENV_SETUP.md` の Grok 行が追加された（Claude の Grok ではない・触っていない）。
- **Grok R1 の指摘 1〜6 の修正（オーナー承認 16:07「1〜6を直してテストまで」）**: guard — gh の `-R/--repo/--hostname`、`env/command/time/sudo/start/Start-Process` のオプション、`^`・`$'…'`・バッククォートのエスケープ、`\`/バッククォートの行継続、`-EncodedCommand` 拒否、ラッパーのオプション（`cmd /s /c`・`bash --login -c`・`-ExecutionPolicy Bypass -Command`）、`iex`、`git -c alias.*`・`git config alias.*`・`gh alias`・ref を書く git コマンド、`.cmd/.exe` の名前。Codex は `codex exec -s read-only` だけ（`review`・`resume`・`fork` は拒否、`-m` は可）。Grok は `-p`/`--prompt-file` ＋ `--max-turns 1` ＋ リポジトリ外の `--cwd` が必須、`--prompt-json`・`--agent`・`--sandbox`・`--add-dir`・system prompt の上書きは拒否。文書 — Grok のルールを「伏せた要約だけ・許可があっても広げない」に統一（AGENTS/CLAUDE/AI_TEAM_WORKFLOW）、HANDOFF の Codex の起動の形と表 B の `passes`（人間だけ）を修正（表 D は不変）、提案書の冒頭・4 章・8 章を更新。team-cycle — 毎回の起動前に回数を数えて先に記録、`-o` は作業用フォルダ、前後で `--ignored`・`--cached` も比較、凍結仕様・passes・表 D の指摘は人間へ、どこで止まっても人間の作業一覧を出す。
- **PASS**: `test_guard.py` ALL PASS（215 ケース）、`OPS-001_guard_repro.py` 6/6、`OPS-001_rereview_repro.py` 6/6、Grok の 26 パターンすべて exit 2、意図した 4 コマンドは exit 0。
- **閉じていない抜け道（Grok R1 後）**: インタープリタ経由（`py -c "os.system('git push')"`）、変数に入れたコマンド名（`& $c`）、`xargs` で渡す引数、`env -S "…"`、スクリプトファイル。
- **NOT RUN**: Codex による最後までのレビュー（文書の一貫性・team-cycle の手順・凍結仕様への影響は未レビュー。上限の解除は表示上 16:48 以降）、読み取り専用で書き込みが止められることの確認、`grok -p` の実行、`/team-cycle` の通し実行、企画段階（Grok→Codex→3 案）の自動化（今回は対象外）、Claude クライアント内での hook の実動作、Codex による OPS-002 の独立レビュー、Obsidian 40 の役割表への反映（オーナー）。
- **限界**: guard はテキスト検査。スクリプトファイル経由で codex/grok を起動すると通る。Codex は設計の下書きもするので、レビューは完全には独立しない（レビュー記録に書く）。
- **人間が確認する 5 項目**（ゲームの Play ではなく運用の確認）:
  1. Claude Code を再起動し、`/team-cycle` が一覧に出る
  2. 小さな承認済み ID で `/team-cycle <ID>` を 1 回実行し、Codex が `-s read-only` で起動して `review_feedback/<ID>_codex_r1.md` に原文が残る
  3. Codex がファイルを書き換えていない（`git status` で Codex による変更が無い）
  4. 3 回目でも重大な指摘が残ると止まり、commit・push・Play の前で必ず人間に戻る
  5. `codex exec review --uncommitted`（`-s` なし）を Claude に頼むと guard が拒否する

## OPS-001 — Claude Code 運用基盤（hooks・権限・サブエージェント・コマンド） — Claude 2026-11-22

> コード（`src/`）・凍結値・`feature_list.json`・`passes`・PUBLIC は変えていない。ブランチ `chore/claude-ops-setup-20261122`。commit・push・PR は人間（HANDOFF 表 D）。`OPS-001` は仮の作業 ID で、`feature_list.json` には追加していない。

- **追加**: `.claude/settings.json`（権限）、`.claude/hooks/guard.py`（main での編集禁止・`passes:true` 禁止・git/gh 書き込み禁止）、`session_start.py`、`test_guard.py`、サブエージェント 3（`precheck-reviewer`・`concept-researcher`・`playtest-recorder`）、コマンド 5（`/start-feature` `/concept-brief` `/playtest-evidence` `/pr-draft` `/pdca-weekly`）、`.claude/README.md`。`CLAUDE.md` に案内を追記、`.gitignore` に `settings.local.json` を追加。
- **PASS**: `py -3 .claude/hooks/test_guard.py` ALL PASS（初版 26 → 43 → 66 ケース。43 のうち 12 は自己点検で見つけた迂回: 引用符付きサブコマンド・`& git`・`VAR=x git`・`bash -c`・`cmd /c` など。いずれも初版の guard は通していた）。`rojo build` exit 0。`docs/ENV_SETUP.md` の診断コマンド（`-ExecutionPolicy Bypass`）が exit 0 で動く。
- **Codex レビュー（2026-11-22・`docs/REVIEW_2026-11-22_OPS-001.md`・判定 FAIL: major 3 / minor 1）への対応**（再レビュー待ち。解消したとは言わない）:
  1. **保存先の確認を Play より前へ**: `PlayerData.save` は dirty でなくても `SetAsync` を実行し、退出・サーバー終了で呼ばれる（`src/server/PlayerData.luau:158-165,191-201` を読んで事実と確認）。`playtest-recorder`・`/playtest-evidence`・`docs/PUBLISH_CHECKLIST.md` を、Play の開始・停止の前に保存先を確認し、未確認なら Edit モードの読み取りだけで全 Play シナリオを NOT RUN にする順序へ変更。
  2. **`passes` の値だけの編集**: 再現を確認（`false`→`true` + `replace_all` が exit 0）。Edit/MultiEdit/Write を現ファイルに仮適用して id ごとの `passes` を比べる方式に変更。適用不能・JSON 破損は拒否。
  3. **`gh api` の暗黙 POST**: 再現を確認（`-f`/`-F` が exit 0）。フラグを解析して実効メソッドが GET/HEAD でなければ拒否、GraphQL は常に拒否。
  4. **コミット前の差分**: `precheck-reviewer` と `/pr-draft` が committed・staged・unstaged・untracked を読み、空の committed diff を PASS にしない。
  - 再実行: `test_guard.py` 66 ケース ALL PASS（Codex の再現 `review_feedback/OPS-001_guard_repro.py` も 6/6 PASS）。Claude クライアント内での hook・permissions の実動作は **NOT RUN** のまま。
- **名前の整合**: Codex の `HARNESS_CLAUDE.md` 更新（「Claude 自身の点検を独立レビューと呼ばない」）に合わせ、`independent-reviewer` を **`precheck-reviewer`** に改名。独立レビューは Codex。
- **NOT RUN**: サブエージェント 3 体とコマンド 5 本の**実行**（まだ一度も動かしていない）。`py` ランチャーが無い環境での hook。Codex による `.claude/` の独立レビュー。Studio MCP・Local Server・スマホ（今回の範囲外）。
- **限界**: guard はテキスト検査でサンドボックスではない。引用符・`&`・`env`・`bash -c`/`cmd /c`/`powershell -Command`（3 段まで）は解釈するが、スクリプトファイル経由・`eval`・エイリアスは通る（二重目は `permissions.deny`、三重目は diff レビュー）。hook は自身のエラーで fail open。
- **人間が確認する 5 項目**: ① 新しいセッションで SessionStart の表示が出る ② `main` 上で編集が拒否される ③ `git commit` を Claude に頼むと拒否される ④ `/start-feature <ID>` が宣言書式を出す ⑤ Codex に `.claude/` と環境整備の差分を独立レビューしてもらう。

## Grok にワークスペース MCP を追加 — Grok 2026-11-22

- `.grok/config.toml` に `Roblox_Studio`・`blender`・`clusterControl` を project スコープで追加。`grok mcp list` に 3 件出る。`grok mcp doctor` は 3 件とも handshake PASS（39 / 15 / 5 tools）。
- `clusterControl` は Cursor の `.cursor/mcp.json` にしか無かった。Grok は `.grok/config.toml` を優先して読む。
- Blender の N パネル接続、Cluster の実測、Play は **NOT RUN**。コミットはしていない。

## 環境の現在地を 2026-11-22 体制に合わせた — Grok 2026-11-22

> コード（`src/`）・凍結値・`passes`・PUBLIC は変えていない。人間の依頼「体制をブラッシュアップしたので環境をブラッシュアップして」。

- **確認（PASS）**: Rojo **7.7.1**。`rojo build default.project.json` exit 0。`http://localhost:34872` と `/api/rojo` が 200。Studio MCP は place **99163873058291** / universe **10777313547** / Edit / `studio_id` `41145d72-2aa7-413b-bc42-b368164c8a44`。`.claude/hooks/test_guard.py` は ALL PASS。
- **未接続**: Rojo の live session は `placeId` が空。Studio プラグインの Connect は人間。
- **要再起動**: コンソールが Assistant プラグインの版ずれ（`3e3e2ca` → `c45ba58`）を出し、Studio の再起動を求めている。再起動後の `studio_id` は無効になる。
- **既知のまま**: `rbxassetid://203785492`（リポ外）。DataStore キュー（本番 `SmashStudioProfile_v1`、キー `u_12007723034`）。
- **更新したファイル**: `docs/ENV_SETUP.md` の証拠、`.cursor/mcp.json`（Claude の `.mcp.json` と Roblox_Studio / blender の定義を一致）、`.cursor/rules/roblox-dev.mdc`、`HANDOFF.md` の環境表、`docs/ENV_CHECK_2026-11-22.json`（再実行・終了コード 0）。ハーネス本文は上書きしていない。
- **NOT RUN**: Play シナリオ、Codex 起動、Blender、clusterControl、スマホ、2 人以上の Local Server。

## 公開前の残件（独立レビューの minor 4 件） — Claude 2026-11-22

> 凍結値・`KB_SCALE`・`REACH`・ふっとびの上限は変えていない。`passes` は未変更。公開後は名前を `v1.0 r1` から数える（人間の決定・メモリ `place-title-revision-bump`）。

- **直した 4 件**（`docs/REVIEW_2026-11-19_P1-SMASH-002-004.md` の未修正表から）:
  1. `finish()` が例外で止まると phase が `result` で固まる → 結果の出し方を `announceResult` に分け、1 人ずつ・コーチ片づけ・順位計算を pcall。「idle へ戻す」は必ず予約される（`SmashMatchService.luau`）。
  2. 対戦で参加者が全員抜けても 180 秒続く → `abortIfEmpty`（`PlayerRemoving` から。参加者が 0 人の**対戦**だけ静かに idle へ。1 人でも残れば従来どおり続ける＝早期終了なし・S2。練習は `checkPracticeAbandoned` が従来どおり見る）。
  3. 結果の 10 秒のあいだのリングアウトで、「観戦席で待ってね」の誤案内・ストック 0 のまま → `onEliminated` が `phase == "result"` のときストックを戻し、通常のリングアウトのお知らせにする。
  4. `ToggleFightReady` の `sync` に頻度制限なし → 1 人 1 秒に 1 回（HUD は 2 秒おき）（`FightReadyService.luau`）。
- **検証**: `rojo build` PASS。Studio MCP のソロ Play で、本物の経路（クライアントから Remote で「着ける」）→ 3 秒後にコーチ練習 → 180 秒 → 結果の画面・モンコン解除・警告なし → 10 秒後に idle へ戻り、もう一度着けると 180 秒がはじめから（2:58）。
- **未検証**: ①`finish()` の例外側（pcall の中身）②`abortIfEmpty`（全員退出）③結果中のリングアウトの修正。いずれも 2 人以上の Local Server が要る（MCP の `require` は別のモジュールコピーを作るので、サーバーの状態を直接いじれない）。読み返しのみ。
- **残した minor**: ストックが退出→再入室で戻る件（userId で引き継ぐ設計が要る）・ふっとびの上限（遊び心地。人間の Play 後の BRUSHUP）・ふっとび中も攻撃を出せる（同上）・`Assets.GymProps` が無い place で当たらない試合が始まる・死んだコード・コーチ生成待ち中のモンコン付け外し（nit）。
- **注意（Rojo）**: Studio が Play 中は、Rojo の変更が Studio に反映されない。Play を止めると反映される。変更後に Play するときは、先にいったん止めて反映を待つ。

## スマホ横向きの点検と調整（UI のみ・凍結値は変更なし） — Claude 2026-11-22

> 人間の指示「進めて」（提案 A・C）。Studio の端末エミュレーター（Samsung Galaxy A06・横 705x338／縦 359x718）で Play して点検。`save_place` は保存バージョン **64**。プレース名・体験名の `r64` は 400「has been moderated」で更新できず（r60 のまま・回避せず）。

- **点検で出たもの**: ①縦向きで「あそびかた」「とうほう」がようい パネルの後ろに隠れる（x 215..345 と 12..292 が重なる）②縦向きでお知らせの帯（横 460 固定）が左に切れる ③横向きでようい パネルが画面の 40% 幅を占め、戦闘中の中央の空きは約 17% ④ジャブ・キックが 41px（推奨 44px 未満）。
- **A（設定）**: `StarterGui.ScreenOrientation` を `Sensor` → **`LandscapeSensor`**（横向き固定）。コードではなく place の設定（Rojo の対象外）。Studio で保存済み（v64）。縦向きの ①② はこれで出なくなる。
- **C（コード）**: `src/client/SmashHud.luau` のみ。ようい パネルを `fromScale(0.34, 0.5)` ＋ `UISizeConstraint`（最小 210x150・最大 280x176）に。戦闘パネルの高さを画面の 0.56 → 0.6 に。広い画面（最大値）の見た目は従来どおり。
- **検証（A06 横向き）**: ようい パネル 280x176 → 239x169、ジャブ・キック 41 → 44px、スマッシュ 49 → 52px。戦闘パネルと ロッカー・あそびかた・とうほう は重ならない。Rojo が接続済みで、ディスクの変更が Studio に反映されていた。
- **ゲームの不具合ではなかったもの**: ようい を押すと「あそびかた」が開いて見えたのは、MCP のマウス入力が 1 回のクリックで 2 か所に入るため（2 つ目が あそびかた に当たる）。
- **未確認**: 実機・iPhone/タブレット・2 人の試合・結果画面・ロッカー・観戦席。縦向きの再点検は不要（固定したため）が、`LandscapeSensor` の実機の挙動は未確認。

## 本番公開の準備（点検） — Claude 2026-11-22

> 人間: 「レーティング審査を通過したようです。本番公開に向けて準備して」。**PUBLIC にはしていない**（公開範囲の変更は人間が決めて押す・`PUBLISH_CHECKLIST.md`）。コードは変えていない（git clean）。

- **`save_place`**: `Saved`・保存バージョン **63**（前回記録は 60。Team Create 上で 61〜62 が人間側で保存されていた）。
- **名前の更新は失敗**: プレース名 `SMASH STUDIO v0.1 r63` は 400「has been moderated」。体験名の PATCH は 200 だが GET で `r60` のまま（反映されず）。**どちらも r60 のまま**。モデレーションを回避する言い換えはしていない。
- **Open Cloud 読み取り（2026-11-22）**: `visibility=PRIVATE`・`ageRating=AGE_RATING_UNSPECIFIED`（API では審査通過を確認できない。Creator Hub の画面で確認が要る）・`voiceChatEnabled=false`・デスクトップ/スマホ/タブレット ON・コンソール/VR OFF・`serverSize=50`・説明文あり。
- **コード**: `src` に HttpService・MarketplaceService・TeleportService・外部 URL・Secret なし（grep）。Studio のコンソールにエラーなし（Rojo 未接続の警告と、リポ外の `rbxassetid://203785492` の警告のみ）。
- **残り（人間）**: Creator Hub で年齢レーティングの表示確認 → 2 人以上の試合 Play → スマホ実機 → 看板の法務確認 → サムネイル/アイコン → PUBLIC。

## META-2026-11-19-DOC — ドキュメント同期・独立レビュー更新 — Claude 2026-11-19 17:40（Cursor レビュー反映）

> `passes` は未変更（feature_list の `META-2026-11-19-DOC` も false）。凍結値（180 秒・ストック 3・ジャブ 6/8 ほか）・`KB_SCALE`・`REACH` は変えていない。PUBLIC・`save_place` はしていない。

- **ドキュメント同期**: `HANDOFF.md`（Play 既定表を現状に・`LEGACY_LOBBY`/`SPAWN_IN_CLUSTER` は撤去と明記・次の一手を更新）／`docs/SPEC.md`（MVP を「ジム単体スマブラ」に読み替え・シャドー/バッグ/入場/旧ロビーは撤去・deferred・画面遷移を現状に・§8 の旧値は履歴・§8-SMASH は維持）／`docs/DESIGN.md`（モジュール表と Remotes 表を `src/`・`Main.server` と一致: Remote 9 本・`RequestAction` は `sync` だけ・`Ui` は `notice` だけ）。`feature_list.json`: `META-2026-11-19-DOC` を追加し、撤去済みの P1-BAG-001/002・P1-SHADOW-001・P1-ENT-001/002・P0-GEAR-003・P0-LOBBY-001/002 に `notes`（id は残した）。
- **独立レビュー**（文脈なしのサブエージェント）: overall **conditional**。major 1・minor 8・nit 4。結果は `review_feedback/latest.json` と `docs/REVIEW_2026-11-19_P1-SMASH-002-004.md`。七観点・B1〜B6 は pass。
- **直した major（コードで実在を確認）**: ふっとんでいる最中にモンコンを外すとリングアウト（ストック減り・手柄）をよけられた → ふっとばされた直後 2 秒は外した人も見張る（`SmashCombatService.pendingOut`）。ソロ Play（コーチのスマッシュ直後に外す）でストック 3→2 を確認。**直していない**: 退出→再入室でストックが戻る件・minor 8 件（`finish()` の例外安全・ふっとびの上限など。レビュー md に一覧）。
- **整理**: `PlayerState` を削除（実使用は常に true のガード 8 箇所だけ・挙動は変えない）。SPEC の「8 秒後」を実装の 10 秒に。
- **検証**: `rojo build` PASS。Studio MCP ソロ Play: ジム出現・モンコン台・Remote 9 本・サーバー起動・エラーなし（`ContentId rbxassetid://203785492` の警告はリポ外の ID）。**2 人の試合は Studio MCP では未確認（人間が必須）**。
- **変更ファイル**: HANDOFF.md・docs/SPEC.md・docs/DESIGN.md・feature_list.json・review_feedback/latest.json・docs/REVIEW_2026-11-19_P1-SMASH-002-004.md・progress.md・src/server/SmashCombatService.luau・FightReadyService.luau・SmashMatchService.luau・Main.server.luau・（削除）PlayerState.luau。
- **人間が Play で見る 5 項目**:
  1. **Local Server 2 人以上の試合（必須）**: 2 人ともモンコンを着けると 180 秒が始まり、ジャブ/キック/スマッシュでふっとばし合える・リングアウトでストックが減る・ストック 0 は観戦席で待つ・タイムアップで結果の画面（順位・もういちど）が出る。**ふっとんでいる最中にモンコンを外してもストックが減る**ことも試す（今回の修正）。
  2. **KB の感触**: ジャブ/キック/スマッシュのふっとび距離が小さいジムで気持ちよいか（4 人だと窮屈か）。メモを貼れば BRUSHUP で `KB_SCALE`/`REACH`/`COOLDOWN` だけ調整する。
  3. **UI の重なり**: 右のたたかいパネルとお知らせ・結果画面・「あそびかた」「とうほう」ボタン（狭い画面・スマホ横向き）。
  4. **1 人でコーチ練習**: モンコンを着けて 3 秒でコーチが出る・結果で「ナイスファイト！」・試合を 1 回終えると「あたらしい そうび」が解禁される（ロッカー）。
  5. **観戦と退出**: ストック 0 の人が観戦席で歩けて攻撃・被弾なしか（固定にするかは人間判断）・試合中に退出→再入室したときの様子。

## 年齢アンケートの回答後 — Claude 2026-11-19 09:42

- 人間が年齢レーティングのアンケートに回答。API で読むと `ageRating` が `AGE_RATING_13_PLUS` → **`AGE_RATING_UNSPECIFIED`**（Roblox の判定待ち）。説明文は体験にも反映された。公開範囲は `PRIVATE` のまま。
- 次: レーティングの確定を読み直す → 9+ 以下ならスマホで確認・看板の法務確認 → 人間が「公開してよい」と言ったら `PUBLIC` に切り替える。

## Open Cloud の権限が付いた — 体験の設定を更新 — Claude 2026-11-19 09:38（人間「権限変更したので確認して」）

- **更新できた（読み直して確認）**: ボイスチャット **OFF**（`voiceChatEnabled=false`）／VR **OFF**（`vrEnabled=false`）／体験名・プレース名 **`SMASH STUDIO v0.1 r60`**（保存バージョン 60）／説明文（**プレース側** `places/99163873058291` の `description` に設定した。体験側の `description` は API では空のまま返るが、説明は入り口のプレースのもの）。
- **まだ**: **年齢レーティングは `AGE_RATING_13_PLUS` のまま**（API では変えられない。人間が Creator Hub「公開設定 → コンテンツのレーティング」のアンケートをやり直す）／**公開範囲は `PRIVATE`**（レーティングが 9+ 以下になり、スマホで確認し、保護者向け看板の文面の法務確認が済んでから PUBLIC にする。権限はあるので、人間が OK と言えば私が切り替えられる）。
- 保存のたびの `r{N}` 更新（`place-title-revision-bump`）は、今後できる。

## 「APIサービスを有効化しました」の確認 — Claude 2026-11-19 09:28

- **Studio の Play で、保存データ（DataStore）が使えるようになったことを確認**: 起動時の「保存データを読めません」の警告が消えた。サーバー内で `GetAsync` が成功・ゲーム内の保存データが読み込まれた（`clears=0`・グローブ `red`＝初期値）。使い捨てのキー（`u_probe_roundtrip_delete_me`）で書き込み → 読み込み → 削除もすべて成功（本物の保存データには触れていない）。これで Studio でも解禁（`clears`）・ロッカーの選択が保存・復元される。
- **注意**: この設定は Studio からも**本番と同じ DataStore**（`SmashStudioProfile_v1`）に読み書きする。作成者のアカウントで Studio や実機を遊ぶと、そのアカウントの保存データ（試合を終えた回数・選んだ色）が本番に残る。公開前に「はじめて遊ぶ子」の状態を見たいときは、別のテスト用アカウントを使うか、最初の状態に戻したいときは私に言ってほしい（そのアカウントのキー `u_<UserId>` を消せる）。

## 子どもたちに公開できるようにする — Claude 2026-11-19 08:47（人間「子どもたちに公開できるように修正して」）

- **place の設定を直して保存（保存バージョン 60）**: 自由チャットを place の保存設定でも無効に（ChatWindow・InputBar・BubbleChat を Enabled=false・`CreateDefaultTextChannels=false`・`CreateDefaultCommands=false`。以前は保存された設定が Enabled=true で、実行時のスクリプトだけが止めていた）。Play で TextChannel が 0・試合が従来どおり動くことを確認。
- **コードの安全点検**: HttpService・MarketplaceService・TeleportService・外部 URL・課金・効果音は無い（grep で確認）。
- **私にはできない（権限・人間の操作）**: ボイスチャットを OFF にする（`universe:write` が未許可・API は拒否された）／説明文を書く（同上）／**年齢レーティングを 13+ からやり直す**（Creator Hub のアンケート・API では変えられない）／公開範囲を PUBLIC にする（外に出る変更なので人間が決める）／プレース名 `r60`（`universe.place:write` が未許可）。
- **`docs/PUBLISH_CHECKLIST.md`** を作成: 済んだこと・Creator Hub での操作（年齢レーティング・ボイス OFF・公開範囲・説明文・端末・サムネイル）・MCP Permissions・説明文の案・アンケートの答えの目安・公開直前の最終確認。

## 本番配置（Roblox へ保存）— Claude 2026-11-19 08:32（人間「オッケーです。本番配置してスマホから遊べるようにして」）

- **保存**: 保存前の点検（一時スクリプトの取り残しなし・凍結値 180 秒/ストック 3/FFA 2〜4・GymProps テンプレートあり・Edit 側が最新）→ `save_place` で **Saved（保存バージョン 59）**。プレース名の `r59` への更新は Open Cloud の `universe.place:write` が未許可で**できなかった**（名前は `SMASH STUDIO v0.1` のまま）。
- **体験の設定（Open Cloud で読んだ）**: `visibility: PRIVATE`（非公開）・`ageRating: AGE_RATING_13_PLUS`・`voiceChatEnabled: true`・`mobileEnabled/tabletEnabled/desktopEnabled: true`・`consoleEnabled: false`・`vrEnabled: true`・`description` が空。
- **スマホで遊べるか**: 体験の作成者のアカウントなら、**非公開のままでもスマホの Roblox アプリで遊べる**（ホーム → 自分の体験）。公開はまだ。操作はスマホの画面ボタン（ジャブ・キック・スマッシュ）で成立する設計（Studio のエミュレータでの実機相当の確認は未）。
- **公開（人間の判断・操作が要る）**: ①公開範囲を PUBLIC にする（`universe:write` が未許可・Creator Hub で可）②**年齢レーティングが 13+ のまま**（対象は小学 4〜6 年生。13 歳未満は 13+ の体験を遊べない。Creator Hub のアンケートをやり直す必要があり、API では変えられない）③**ボイスチャットが ON**（「チャット・課金・広告なし」の約束・SAFETY-001 と食い違う。OFF 推奨）④説明文が空⑤法務の確認（保護者向け看板の文面・Config.PARENT_SIGN_TEXT。人間の公開前タスク）。

## 旧ロビー・入場・シャドー・パワーバッグの撤去 — Claude 2026-11-19 08:10（人間「初期実装のロビー、入場、シャドウ、パワーバッグは外してしまってよいです。ハーネス体制で実装＆レビューして」）

> `passes` は未変更。実装 → 独立レビュー → 修正 → Play 確認まで済み。

- **撤去**: `ShadowStudio`・`EntranceShow`・`BagGame`・`LobbyShell`（サーバー）／`EntranceUI`・`BagUI`・`ShadowUI`（クライアント）／`WorldBuilder` の旧ロビー本体／Remote 6 つ（SkipShow・BagHit・ShadowStep・ShowEvent・BagEvent・ShadowEvent）／`Config` の WORLD・SHOW・BAG・SHADOW・COACH_LINES・EMOTES・ロビー用照明・LEGACY_LOBBY・SPAWN_IN_CLUSTER／`Hud` の 20 秒チュートリアル・ビーム・入場の招待・「ロビーへ」。残した: 図面ベースのジム・ロッカー・たたかい/試合/コーチ/モンコン・俯瞰カメラ・結果画面・打撃の動き。Cluster 版は `SPAWN_HERE=false` の代替として残した（ご指示は「初期実装」の分だったため）。
- **独立レビュー**: major 1・minor 5・nit 5。直した: **major: 解禁が進まない**（`clears` を増やすのが BagGame/ShadowStudio だけだった → 新しい子が色を一生解禁できない）→ 推奨案で **試合（コーチとの練習も）を 1 回終えると解禁**（`PlayerData.addClear`・「あたらしい そうび： …」のお知らせ・ロックの文言を「しあいで かいほう」）。確認: 試合後 clears 0→1・ピンクのグローブが選べる／入場ガウン・マスクを外した（`LoadoutTypes`・`GearService`・ロッカーのタブ。`lockerOpen/Close` の送信と GearService の fullMode も不要になり削除）／ロッカーを試合中（モンコン ON）には開けない／ジムが置けない設定のとき簡易の床と出現場所を置く／「あそびかた」を閉じるボタンつきの画面（`Config.HELP_UI`・5 行・画面の割合）に／死んだ分岐・未使用の Config（ALLOW_FALLBACK_STRIKE_BUTTONS・CombatMotionConfig.KEYS・TITLE・NORMAL_WALK_SPEED）・未使用の local・古いコメントを整理／SPEC・DESIGN・SAFETY_MATRIX・HANDOFF に撤去の記録。残した（理由）: `PlayerState`（今は常に lobby。判定は将来の状態のために残した）・保存データの `introSeen`。
- **Studio 確認**: 世界はジムだけ・出現場所 1 つ・下のボタンは「ロッカー」のみ・ロッカーが開く・練習（コーチ）の試合が始まる・試合後に解禁・「あそびかた」の画面が読める・新しいエラーなし。最初の Play は Rojo の同期が反映される前で古い構成が見えたが、Edit 側が更新済みなのを確認してやり直した。

## 「全部推奨で進めてよい」— P1-MOTION-001・P1-SMASH-005・GYM-006 の残り — Claude 2026-11-19 01:05（人間「全部推奨で進めてよいです」）

> `passes` は未変更（人間の Play 確認後だけ）。

- **P1-MOTION-001（打撃の入力と動き）実装・独立レビュー・Studio 確認済み**:
  - **見つけた不具合（前からあった）**: このキャラクターは関節が `Motor6D` ではなく **`AnimationConstraint`**（C0 は読み取り専用）。そのため、サーバーの `BodyMotion`（シャドー・パワーバッグのパンチ/キック/ガード）は**何も動かしていなかった**。
  - **直し方**: `KeyframeSequence` を実行時に作って `Animator` で再生（`src/client/CombatMotion.luau`・外部素材なし・どちらの関節のキャラにも効く）。自分は入力のその場で先に再生、他の人はサーバーの新しい Remote `Motion`（userId・技）を受けて各クライアントが再生。`BodyMotion` は「だれがどの技か」を送るだけにした。**ガードでグローブが顔の前に上がるのを実機で確認**（動きが見えたのはこれが初めて）。
  - **入力**: 左クリック（ジャブ/パンチ・`Config.INPUT.CLICK_JAB`）・Z/X/C（シャドー）・Q/E/Z/X（バッグ）・J/K/L とクリック（モンコン戦）。従来のボタンは残す（`Config.INPUT.ALLOW_FALLBACK_STRIKE_BUTTONS` 既定 true・スマホは常に出る）。`gestureId`（第 2 引数）は許可リストの検査だけで、判定・得点はサーバーが決める。
  - **独立レビュー**: minor 5・nit 1 を直した（動きの補間のため全フレームに Pose／他人宛ての Motion でコーチが動くフォールバックを削除／色のついた UI パネルの空白のクリックが世界のジャブに通る → `UI.frame` を `Active=true`／モンコン戦の攻撃をロビー以外では出さない／シャドーのおてほん中は動かさず、自分宛ての知らせの重複判定に技の名前も使う／シャドーのボタンにキー表示／`docs/COMBAT_MOTION_PLAY.md` を実装に合わせた）。
- **P1-SMASH-005（ST-B）は着手せず（理由を記録）**: 歩道の外縁・KillPlane の高さ・ジオラマ 32×32 の範囲は、`clusterControl` MCP の実測が要る（`docs/CLUSTER_WORLD_PARITY.md` の「Studio 計測 TODO」）。この環境にその MCP が無く、推測で作ると「新規ランドマーク 0」に反するので進めない。実測値をもらえれば進められる。
- **GYM-006 の①質感・②未配置設備（事務所の中・シャワー等）は見送り**: 子どもの目に入りにくく、遊びの面白さに効かない。人間が Play で気になったら指示をもらう。

## 人間待ちを推奨案で進める + P1-SMASH-002（たたかい）— Claude 2026-11-19 00:14（人間「人間の判断が必要なものは推奨案ですべて進めて」）

> `passes` は未変更（人間の Play 確認後だけ）。人間待ちだった項目を推奨案で決め、**P1-SMASH-001 の承認待ちの順序の縛り**も、この指示で外して P1-SMASH-002 に着手した（`passes` は付けない）。

- **推奨案で決めたこと**: モンコン台・保護者の看板の位置は**今の配置で確定**（出現場所のそば・読みやすい位置）。凍結 47/48 の文言は**今の解釈のまま**（Config の TEXT だけ直せば差し替え可）。リングの「ふっとび n%」「のこり ●●●」はひらがな中心。Open Cloud の権限（`universe.place:write`・`universe:write`）は**私には付けられない**ので人間の操作のまま残る（プレース名の `r{N}` は更新できない）。
- **P1-SMASH-002**: `src/server/SmashCombatService.luau`（新規）・`SmashHud` の攻撃ボタン（ジャブ J・キック K・スマッシュ L）・`Config.SMASH.COMBAT`・`Remotes`（`CombatAttack`・`CombatEvent`）。凍結値（ジャブ +6% KB8・キック +10% KB14・スマッシュ +18% KB28・KB×(1+ゲージ/100)・ストック 3）はそのまま。ヒットは両者 FightReady のみ・動きに合わせて少し遅れて当たる・近い相手へ自動で向く（子どもでも当てやすい）・ふっとびはサーバーが一時的に動きを持つ（本人の操作は 0.55 秒だけ効かない）・マットの上に乗ったあとでふっとばされて外へ出たらリングアウト（ストック −1・ゲージ 0・モンコン OFF・出現場所へ戻す・当てた人に手柄）。自分でおりただけではストックは減らない。ストック 0 は暫定で「はじめから」（P1-SMASH-003 が観戦席に置き換える）。血・体力・効果音なし。
- **P1-SMASH-002 の独立レビュー（文脈なしのサブエージェント）**: major 1・minor 5・nit 3。実在を確認して直した:
  - major: 右のたたかいパネルが「あそびかた」「とうほう」を隠していた（通報ボタンが押せなくなる）→ パネルを 2 つのボタンの**左隣**（幅 116・右端から 158px）へ移し、スマホではキー表示（J・K・L）を出さない。Play で 3 つとも見えることを確認。
  - minor: 別の体験（シャドー・バッグ・入場）へ移った人が、ふっとび直後ならリングアウトになる → `PlayerState` が lobby 以外の人は見張りの対象外にし、ヒットも当てない（ダミーで確認：ストック減らず）／ジャブを受けたあと自分でおりただけで減る → 手柄の窓を 4→**2 秒**（ふっとび直後だけ）／マットの外（リングの脇）から打てて、自分はリスクなし → **両者がマットの上のときだけ**当たる（確認：外から打っても bumps=0）／マットが無い place で毎 0.1 秒、全体を探す → 見つからなければ 3 秒は探さない。
  - nit: 攻撃リモートの連打に案内を返しすぎる → 1 秒に 1 回／DESIGN §3 の Remotes 表を実装に合わせた／KB のゲージがヒット後の値であること・戻り先が暫定であることをコメントに残した（S3 の「中央付近・2 秒無敵」は 003 で実装）。
- **P1-SMASH-003（試合）実装・Studio 確認済み（2026-11-19 00:23）**: `src/server/SmashMatchService.luau`（新規）。FightReady が 2 人になった瞬間に 180 秒（途中は早期終了なし）・FFA 2〜4（5 人目は「もう 4 人 たたかってるよ」で拒否）・とちゅう参加はストック 3 ではじめる・ストック 0 は観戦席（南東 (5.3, 9.2)m・青い低いマットと「かんせんせき」の看板。仮置き）へ（モンコン OFF・当たらない・試合が終わるまで着けられない）・リスポーンは中央付近・ゲージ 0・2 秒無敵・モンコン OFF（S3）・タイムアップで順位（リングアウト数が多い順・同点は受けたバンプが少ない順・同成績は同順位）をお知らせ（相手の名前は出さない）・全員のモンコンを外して観戦席の人を出現場所へ戻す・8 秒後に次の試合を受け付ける。`FightReadyService`・`SmashCombatService` とは `setStateProvider`／`setJoinGate`／`onReadyChanged`／`setHooks` でつなぐ。画面は上中央に「のこり 2:57」（サーバーの時計で数えるので人によってずれない）。
- **P1-SMASH-004（俯瞰カメラ・称賛の結果画面・コーチダミー）実装・Studio 確認済み（2026-11-19 00:37）**:
  - `src/server/CoachDummy.luau`（新規）: 1 人でモンコンを着けて 3 秒だれも来なければ、練習の試合（180 秒・S4）が始まり、R15 のマネキンのコーチが立つ（取れなければ四角い人形）。常に FightReady・攻撃しない・立ち位置へ戻る・いちばん近い人のほうを向く。リングアウトされても 2.2 秒で立ち直る（ストックはなくならない）。2 人目が着けたらコーチは去る。人数（「ようい できた人」）には数えない。本物の Player ではない「代役の表」で FightReadyService・SmashCombatService に渡す（通信は本物にだけ）。
  - `src/client/SmashCamera.luau`（新規・S5）: 自分が試合に出ているあいだだけ、リングの南の上（高さ 9・距離 19 studs。天井 12.5 より低い）から固定で見下ろす。終わる・シャドー等へ移ると普通のカメラへ。
  - `src/client/SmashResult.luau`（新規）: 試合が終わると画面の中央に「ナイスファイト！」・順位は小さく（2 人以上のとき）・「ふっとばした かず」・「もういちど」「モンコンを はずして さんぽ」。「もういちど」は結果のあいだに着けておくと、2 人そろえばすぐ次の試合。10 秒+10 秒で自動で消える。
  - 結果のあいだもモンコンを着けられるようにし（観戦だった人の制限も試合終了で解除）、`SmashState` に `participants` を追加。開始の案内は「リングに のぼろう」。
  - Studio: 本物のプレイヤー 1 人 → 3 秒で練習開始・コーチ出現（R15）・カメラが上がる → スマッシュで 5 回リングアウト（コーチは毎回立ち直る）→ タイムアップで結果の画面（ふっとばした かず：5）。
  - **P1-SMASH-004 の独立レビュー**: major 3・minor 5・nit 2。実在を確認して直した:
    - major: 試合のカメラが、ロッカー・入場に移ったときそちらのカメラを壊す → ロビー以外のときは触らない（取り合わない）／練習で先の人が抜けたあと 2 人目が入るとコーチも相手もいない → 練習は「最後の人がモンコンを外して 5 秒」「全員退出」でやめる（確認：phase が idle に戻りコーチも消える）・練習のとちゅうから人が来たら、コーチは去り **180 秒と全員の成績をはじめから**（確認：participants=2・コーチ 0）／コーチの物理の持ち主がプレイヤーに渡るとふっとばせない → `SetNetworkOwner(nil)`。
    - minor: コーチのモデルを取るあいだの合流・例外で phase が running のまま固まる → 時間の見張りを先に始め、コーチ生成は pcall（失敗したら練習をやめる）・モデルを取ったあとに状況を再確認／`SmashWorld` の直接参照をやめた／コーチ（使い捨ての表）が戦闘サービスの辞書に溜まる → `forget` で掃除／モンコンを外した人も固定カメラのまま → モンコンを着けている人・観戦中の人だけ（`SmashState.eliminated` を追加）／「もういちど」を断られても画面が先に閉じる → モンコンが着いてから閉じる／結果の画面が右ボタンにかぶる → 幅を半分に／落ちたコーチの速度を 0 に。
    - 確認で見つけた不具合も直した: 練習を中断した直後の時間見張りが `endsAt=nil` を比べてエラー → 待ったあとにトークンを再確認。
  - **P1-SMASH-003 の独立レビュー**: major 1・minor 4・nit 3。直した: **観戦席が受付の奥の壁（Y=9.22）の真上に重なっていた** → (3.7, 8.9)m・1.2m 角へ移し、当たりのある Part と重ならないことを実測（0 個）・席の真上に着くことを確認／観戦席から戻すとき、シャドー・バッグ・入場へ移った人は動かさない／「しあい はじまり！」が「モンコンを つけたよ」に上書きされる → 0.5 秒遅らせた／退出して入り直すと観戦の制限が消える → userId で覚える（試合が終わると消える）／idle に戻るとき観戦だった人の「のこり」を戻す／退出のあとにも SmashState を送り直す／観戦中の文言を「かんせんせきで まっててね」に。**直さない（理由を記録）**: 観戦中も歩ける・席を離れられる（SPEC S3 の「操作不可」は「攻撃・被弾なし」と読んだ。子どもが 3 分間動けないのは退屈で、モンコン OFF なので試合には影響しない。人間が「固定」を望むなら WalkSpeed/JumpPower を 0 にする）。
  - **正面の「ANCHORAGE」の文字**（推奨案: ロゴ・商標のテクスチャは使わず、ふつうのフォントの文字だけ）: ガラスの上の壁の外（ホール側）と中の両面に SurfaceGui。Play で中から読めることを確認。
  - Studio（ダミー 2 体・時間を縮めて）: 開始 → スマッシュ 3 回でストック 3→2→1→0 ・リングアウトのたびに中央へ・3 回目で観戦席へ・タイムアップで phase=result・モンコン OFF・8 秒後に idle。ゲート: 5 人目・観戦中は拒否・参加者は通る。
- **Studio 確認**: ダミー 2 体で技ごとにふっとぶ距離を測った（`KB_SCALE=1.6`: ジャブ≒2・キック≒7・スマッシュ≒10 studs。中央からスマッシュでリングアウト）。クライアントから `CombatAttack` を送るとゲージが上がる。連打は冷却で止まる。パネルはスマホの横向きでもジャンプボタンに重ならないよう、高さを画面の割合にした。

## GYM-005 配置統合（子どもが喜べるかを軸に）— Claude 2026-11-18 夜（人間「推奨案で進めて。子どもたちが喜べるかどうかを軸に実装して」）

> `passes` は未変更。**既定が変わった**（下の「新しい既定」）。旧ロビー（シャドー・パワーバッグ・入場）も、コードも消さずボタンで行ける。

- **新しい既定**: `Config.GYM_PLAN.SPAWN_HERE = true`（図面ベースのジムが遊ぶ場所）。出現場所は**リングの南の広い床**（図面 (4.6, 7.3)m・北向き）。`Config.SMASH.READY_RADIUS_STUDS = 30 → 20`（推奨案）。Cluster 版（`WORLD_CLUSTER` の GymLobby・z=400）は**作らない**（二重のリング・台を避ける。コードと rbxl のテンプレートは残す）。旧ロビー（`LEGACY_LOBBY=true`）は z=0 付近に残り、HUD の「シャドー」「パワーバッグ」「にゅうじょう」で行ける。「ロビーへ」の戻り先は出現場所（ジム）。**元に戻すには `SPAWN_HERE = false`**（旧ロビー＋Cluster 版）。
- **子どもが喜べるかを軸にした決め方**:
  1. **出現直後の画面**: 主扉の内側（リングの台座が目の前で動けない）はやめ、リングが正面に見える広い床にした。出てすぐ「モンコンを つけよう！」の吹き出し（遠くから見える・1 行）と、左の緑の「ようい かんりょう！」ボタンが見える（リングまで約 14 studs < 範囲 20）。
  2. **サンドバッグをたたく遊び**（`GymArena`）: 4 本それぞれに「たたく」の Prompt。たたくと鎖の上端を軸に減衰して揺れ（約 1.6 studs・1.5 秒で元に戻る）、「ドン！」「パンチ！」「いいね！」「ナイス！」「すごい！」が浮かんで消え、星が散る。連打は 0.35 秒に 1 回。**点数・外部通信・自由テキスト・効果音なし**。
  3. **最初の案内**（サーバーから・1 回だけ）: 3 秒後「ジムへ ようこそ！ リングの そばの みどりの ボタンを おしてみよう」、8 秒後「サンドバッグは「たたく」で たたけるよ！」。保存データの到着を待たない。旧ロビーのバッグへ向かう 20 秒チュートリアルは、ジムに出現したときは出さない。
  4. **モンコン台**: 出現場所の左前（図面 (3.9, 6.4)m・仮置き）。台の上に目印の光るモンコン形。Prompt で着け外し（HUD のボタンと同じ）。
  5. **安全**: 保護者向けの看板（FR-1.3）と通報の案内（FR-4.3）を、図面ベースのジム（更衣室の仕切り壁の北向きの面・X 7.7 と 9.9）にも置いた。旧ロビー奥の看板はジムの人に見えないため。位置は仮（出現時の視野の外）。
- **新規・変更ファイル**: `src/shared/Arena.luau`（どちらのジムが遊ぶ場所かの小さな置き場）・`src/server/GymArena.luau`（台・たたく遊び・リングの印）・`WorldBuilder`（planPrimary・lobbyCF・看板・属性 `SpawnInGym`）・`FightReadyService`（リング基準を Arena から・案内）・`GymShell`（スポーンの向き）・`GymPlan`（`SPAWN`・`RING_CENTER`・`STAND`・照明を 2.2→1.6）・`Config`（`SPAWN_HERE=true`・`READY_RADIUS_STUDS=20`・案内文）・`Hud`（`SpawnInGym` の分岐）。リングの対戦床（`Ring_Mat`）に `FightFloor` 属性（P1-SMASH-002 用）。
- **Play 検証（Studio MCP・設定は既定のまま）**: 出現=(4.60, 7.30)m・北向き・`SpawnInGym=true`・Cluster 版なし・たたく Prompt 4 本・`FightFloor` あり・エラーなし。サンドバッグ: 押すと最大 1.62 studs 揺れ・吹き出しが出て・8 秒後に元の位置と差 0。FightReady: 図面のリングで HUD の「ようい かんりょう！」→「ようい やめる」・36 studs 離れて 2 秒で自動で外れる・モンコン台の Prompt でも着く（輪郭あり）。撮影: 出現直後にリング・サンドバッグ・ガラスの壁・吹き出し・緑のボタンが見える。照明 2.2 は床が白飛びしたので 1.6 に下げた。
- **環境の注意（重要）**: **Rojo のサーバーが途中で止まって**いた（プロセスなし）。私が `rojo serve`（ポート 34872・プロセス 22104）を起動し直したが、**Studio の Rojo プラグインは自動で再接続しない**（人間が Studio で Connect を押す必要がある）。それまでの間、Studio 側のスクリプトには `multi_edit` で同じ修正を直接適用して Play を確認した。**Connect し直すと、Rojo がディスクの内容（同じ）で上書きする**。Connect し忘れても今の Studio のプレースには修正が入っているが、Studio を開き直すと保存済みのプレース（version 37）に戻るので、Connect してから使うこと。
- **簡略・仮置き**: モンコン台の位置は図面にない（仮）。サンドバッグの打撃は遊びだけ（BagGame の 60 秒セッション・点数は旧ロビーのまま）。ふっとび判定・試合は P1-SMASH-002 以降。
- **人間が Studio で確認する項目（GYM-005）**: ①Studio で Rojo の Connect（上）②F5 → ジムの中のリングの南に出る・北にリングが見える・左に緑のボタン・「モンコンを つけよう！」の吹き出し ③サンドバッグの近くで「たたく」→揺れて「ドン！」が出る ④緑のボタン／台の Prompt でモンコンを着ける・リングから離れると外れる ⑤「シャドー」「パワーバッグ」で旧ロビーへ行ける・「ロビーへ」でジムに戻る ⑥看板（保護者向け・通報）が見つかる
- **GYM-005 の独立レビュー（文脈なしのサブエージェント）**: overall **fail**（major 2・minor 4・nit 3）。指摘は実在で、すべて修正した:
  - **major**: 通報の案内板（FR-4.3）が事務所の中（X 9.1〜10.7）で誰にも見えない → 受付の手前の開けた帯（X 6.6〜8.6）に、保護者向け（高さ 1.8〜3.0m）と通報（0.55〜1.75m）を**上下に重ねた**。／「あそびかた」ボタンが旧ロビーのバッグへ向かうビームと入場の招待を出す → `Hud.tutorial()` の先頭で `SpawnInGym` を見て、ジム向けの短い案内だけにした。
  - minor: 看板が出現時の視野の外 → 案内の 3 通目「おうちの かたへの おしらせは うしろの かべに あるよ」（13 秒後）を追加／`REPORT_SIGN_TEXT` と `REPORT_UI` の壊れた文字（「れん」」）と難しい漢字を直した（「とうほう」は SPEC で固定の表記なので変えていない）／旧ロビーへ行くと戻るボタンがない → ジムから 80 studs 以上離れたら、ロビー状態でも「ロビーへ」を出す（サーバーが属性 `GymSpawn` を教える）／`FightFloor` 属性が `SPAWN_HERE=false` でも付く → 図面のジムが遊ぶ場所のときだけ／連打で揺れが急に元へ戻る → 揺れをバネの動き（現在の振れに初速を足す）にして、接続は揺れている間に 1 本だけ。`lastHit` は弱いキーで退出者が残らない。
  - nit: `FindFirstChild("Bag"/"Ring_Mat")` を再帰に／`FightReadyService` が init 時点ですでにいるキャラクターの案内を取り逃がす → `onCharacter` を切り出して既存のキャラにも呼ぶ。
  - 再確認（Play）: 看板は 2 枚が読める位置（出現から 4.2m）・案内 3 通目が届く・サンドバッグを 0.4 秒おきに 3 回たたくと振れが積み上がって（1 回 1.6 → 1.94 studs）ぴたりと元に戻る（隣り合う記録のとびは自然な振動の速さ）・「シャドー」「パワーバッグ」で旧ロビーへ行くと「ロビーへ」が出て、押すとジムへ戻り消える・`FightFloor` が付く・エラーなし。
  - 環境: **Rojo のプラグインは再接続されていた**（修正はディスクから自動で Studio に届いた）。
- **GYM-006 ③性能（Play 計測）**: Part 384（躯体 65・小物 118・ライト 66）・ライト 17（影つき 7 = ジム 3 + 旧ロビー 4。旧ロビーはジムから約 800 studs・影の届く範囲 48 なので、同じ場所で出るのは多くて 4）・ProximityPrompt 9・ParticleEmitter 5。スマホでも問題ない量。コードは変更なし。
- **GYM-006 ④通しの独立レビュー（GYM-001〜005・文脈なしのサブエージェント）**: major なし・minor 2・nit 5。直したもの: 「ロビーへ」の戻り先がモンコン台の上に落ちうる（約 9%）→ 東寄り（x 0〜+3・z −1〜+2）に偏らせた／GymProps テンプレートが無い place でリング・サンドバッグを案内する → Workspace 属性 `GymPropsMissing` と短い案内文（`TEXT.welcome1_noprops`・Hud）／Config のコメントの数値（リングまで約 14 studs・HUD 20・OFF 30）／ベンチの位置とホール床の目安に理由のコメント／SPEC に「実装での補正」（更衣室 10.79・ガラスのカーテンウォール・モニター 6.14,0.83・ベンチ）を追記。直さないもの: 「マッチ未開始　タイマー停止」の漢字（S6 凍結文言・人間が承認済み）／`gym_plan.json` の抽出値（正本は GymPlan.luau、SPEC に補正を明記）／ホール床の斜め切り（ST-B で）。Play で再確認（属性・エラーなし）。
- **次**: GYM-006（質感・未配置の設備・性能・通しの独立レビュー）。P1-SMASH-002（ふっとび）に進める状態だが、P1-SMASH-001 の人間の Play 承認が先（`harness/RESUME.md`）。

## GYM-002 修正・GYM-003 照明・GYM-004 設備 — Claude 2026-11-18 夜（人間「進めてください」の続き）

> 同じ指示の続きで複数 id を連続実施（`progress.md` 明記）。`passes` は未変更。`Config.GYM_PLAN.SPAWN_HERE` は false のまま（出現場所は変えていない）。

- **GYM-002 の独立レビュー（文脈なしのサブエージェント）**: overall **pass**（blocker・major なし・minor 4・nit 3）。指摘はすべて実在で、修正した:
  1. 倉庫の天井が 3.3m（json は 3.5m）→ `Ceiling_Storage` を 3.5m で分けた
  2. 正面ガラスの足もとに 0.3m の溝 → `Threshold`（敷居）を追加
  3. 仕切りの扉の高さ 2.1m の直書き → `GymPlan.HEIGHTS.interiorDoor`・倉庫の扉 0.6m は狭すぎて通れない → 0.7m（2.5 studs）
  4. `lockerWomen.x1=10.79` と json の 10.53 の食い違い → 10.53 は工事区分の赤線（壁ではない）とコメント。ほか: 斜め壁の延長を 0.15→0.05m・スポーンの位置と大きさをリングに重ならないよう（(1.15,1.10)・2 studs）
  - 未修正（GYM-005）: `lobbyCF()` が `GYM_PLAN` を見ない（`SPAWN_HERE=true` にする前に直す）
- **私自身が展開図 A-25 を拡大して見つけた修正**: **斜めの東壁は実体の壁ではなく、床から天井までのガラスのカーテンウォール**（縦マリオン約 1.0m・横の桟 2.5m・黒いサッシ）。`GymPlan.WALLS.eastSlanted` を `glassCurtain` にし、`GymShell.glassCurtain` を追加。リングの台座は 0.47m・ロープは 0.82/1.13/1.45m・サンドバッグは高さ 1.55m（下端 0.38m）・壁の棚は**壁掛け**（奥行き 0.25m・高さ 0.47〜1.54m。展開図の白い台に見えたのはリングの台座）。
- **GYM-004（設備プロップ）**: `assets/meshes/gym/generate_gym_props.py`（Blender）で 10 種を FBX にし、Roblox にアップロード（Model アセット・承認済み・ID は manifest）。`assets/studio/build_gym_props.luau` を Studio で実行して `ReplicatedStorage.Assets.GymProps`（10 種・62 パーツ・未割当 0）を作成。`src/server/GymProps.luau` が `GymPlan.PROPS`（26 か所）の図面座標へ複製して置く。**取り込みで検証**: リング 4.5×1.5×4.5m・北西=赤（x<0・z<0）・南東=青・台座 0.47m・棚 0.23×1.1×4.56m・サンドバッグ下端 0.38m・カウンター高さ 1.06m。当たりは箱形のメッシュだけ（リングの台座とマット・フレームの柱・カウンター・ロッカー・ベンチ・マシンの土台）。
- **GYM-003（照明）**: `src/server/GymLights.luau`。天井伏図どおりのレール 9 本＋スポット 53（見た目・Neon の小さな円柱）＋**実光源 SpotLight 8 灯（影つき 3 灯）**。
- **Play 検証（Studio MCP）**: GymShell 65 パーツ・GymProps 26 か所 121 パーツ・GymLights（スポット 48〜53・実光源 8・影つき 3）・新しいエラーなし。室内の撮影で、照明のある天井とレール・ガラスのカーテンウォール・白い台座と 3 段のロープ・青/赤のコーナーパッド・壁の棚・モニター・鏡が期待どおり。
- **保存**: `save_place` で place version **37** に保存（GymLobby に加えて GymProps が入った）。プレース名・体験名の `r37` への更新は、Open Cloud の権限（`universe.place:write`・`universe:write`）が未許可のため**未実施**（試して拒否された）。
- **簡略・仮置き**: 設備は箱を組んだ低ポリの簡略形（実物の質感は GYM-006）。事務所の中（コールドテーブル・シンク・洗濯機・物販棚）・シャワー・脱衣室・ハンガーラック・壁掛扇・誘導灯は未配置。事務所の仕切りは確かな 3 本だけ。位置の確度は `gym_plan.json` / `gym_props.json` の confidence（label は ±0.3m）。
- **人間が Studio で確認する項目（GYM-002〜004）**: ①`Config.GYM_PLAN.SPAWN_HERE = true` にして Play（主扉の内側に出る）②リング・サンドバッグ 4 本・壁の棚・カウンター・ロッカーが図面（パース）の雰囲気か ③東のガラスの壁が斜めか ④天井のレールとスポットの雰囲気（明るさ）⑤確認後 `SPAWN_HERE = false` に戻す
- **GYM-003/004 の独立レビュー（文脈なしのサブエージェント）**: overall **fail**（major 1・minor 3・nit 5）。指摘は実在で、すべて修正した:
  - **major**: 更衣室のロッカー 5 個・ベンチ 2 個が上げ床（+0.2m）に埋まっていた → `h = GymPlan.HEIGHTS.lockerFloor` を指定（数値確認: ロッカー最下面 0.21m・ベンチ天板 0.65m）
  - minor: 男子の 2 つ目のロッカーが南壁（Y=12.10）にめり込む → y を 11.65 に（最南端 12.09m）／モニター 1 がガラスの前に浮く → 展開図 [1] のとおり非常用パネルの間のセージの壁（X 6.14）／影つきの上限が 3 か所で食い違う → `Config.GYM_PLAN.LIGHT_SHADOWS_MAX = 3` に一本化
  - nit: レールの交点でスポットが重なる・仕切りの壁に埋まる → 重複と仕切りの位置のスポットを除く（53 → 48・重複 0）／倉庫側のレールが天井から浮く → 倉庫（3.5m）と更衣室（3.3m）でレールを分ける／鏡とモニター 2 の重なり → 鏡 3 枚を 2 枚（X 1.8・3.8）にして間にモニター／西壁の鏡と棚の重なり → 鏡を Y 5.95 から／レッグプレスの高さの表記を実寸 1.45m に
  - 再レビューはしていない（修正は機械的で、上の数値と Play・撮影で確認した）。必要なら GYM-006 で通しの独立レビューをする。
- **次**: GYM-005（配置統合）。

## 設計の引き継ぎ・GYM-001/002 — Claude 2026-11-18 夜（人間「設計も Claude で引き継ぐ。設計図面からリアルなジムを素材から作って配置し、スマブラの設計・実装・レビュー・ブラッシュアップをハーネス体制で」）

> 人間の指示で、設計も Claude が担当する。1 セッション 1 id の原則は、人間が「進めてください」と指示した範囲で複数 id を続ける（`GYM-001`〜`002`）。`passes` は未変更。

- **設計（GYM-001・完了）**: 設計（承認）図面 `ANCHORAGE-Nagahama_20210803.pdf`（A3・11 枚）を PyMuPDF で読み、平面詳細図 A-23 のベクター図形・文字座標から店内の寸法を起こした（通り芯 8×E を原点・X=東・Y=南）。
  - 新規: Vault `52_ジム設計図面起点_リアル再現設計`・`53_Claude設計引き継ぎ_ジム版スマブラ設計とハーネス体制`（`00_要件索引` を rev 2）。リポ: `assets/design/gym_plan.json`・`docs/GYM_FLOORPLAN_SPEC.md`。
  - **図面の主な読み取り**: 店内 約 10.3m × 11.3m・天井 3.5m（更衣室 3.3m・上げ床 +0.2m）・東の壁の上半分が斜め・正面は片開き扉 1＋固定ガラス 2＋非常用パネル 2（大半がセージの壁）・**リング 4.5m 角**・サンドバッグ 4 本（H 形フレーム）・壁セージグリーン・床クリーム（ターポリン）・天井濃グレー。
  - **Vault 48（Cluster 版）との違い**（22.5×18m の部屋・リング 5.25m・ターコイズの壁）は 52 に表で記録。**建築は図面を正**とする。座標は鏡像なし（`Roblox = ORIGIN + (X, 高さ, Y)/0.28`）で、Cluster 版（x を反転）とは別規則。
  - **個人情報**: 図面の設計者・店舗の住所・電話・メール・捺印は転記していない。店のロゴ・商標のテクスチャは使わない。正面の「ANCHORAGE」の文字は人間の承認待ち。
  - **ハーネス**: Claude が設計と実装を兼ねるので、**レビューを独立させる**（文脈を渡さないサブエージェントがコードと設計ノートだけを読む）。`HANDOFF.md`（設計の引き継ぎ・編集権限表）・`harness/HARNESS_CLAUDE.md`（設計も担当）・`feature_list.json`（`GYM-001`〜`006` を追加）を更新。
- **実装（GYM-002・躯体シェル）**:
  - `src/shared/GymPlan.luau`（図面データ）・`src/server/GymShell.luau`（床・壁・斜めの東壁・正面の開口・柱・仕切り・天井を実行時に組み立てる。47 Part）・`Config.GYM_PLAN`（`ENABLED=true`・`ORIGIN=(0,0,800)`・`SPAWN_HERE=false`）・`WorldBuilder` に呼び出し 1 か所。
  - **既定では出現場所は変えない**（`SPAWN_HERE=false`）。図面ベースのジムは旧ロビー・Cluster 版と重ならない z=800 に置いてある。見るには `Config.GYM_PLAN.SPAWN_HERE = true`（GYM-005 で FightReady などを移すまで false）。
  - **自己確認（Studio MCP）**: Play で 47 Part・エラーなし。キャラで歩いて確認: ジムの仕切り（Y=10.25）で止まる（Y=10.04）・男子更衣室の扉（X 4.71〜5.49）を通れて上げ床の上に立つ（+0.7 stud）・閉じた正面ガラスで止まる（Y=0.81）・斜めの東壁の内側の面が期待どおり（Y=3.0 で X=9.82 止まり。壁の内側 9.95 ＋体の半分）。外から正面を見ると立面図どおり（セージの壁・黒いサッシ・扉 1＋固定 2・上の壁）。
  - **未実施**: 照明（GYM-003。室内は暗い）・設備プロップ（GYM-004）・事務所の中の壁の細部（ラベル由来のため簡略。`gym_plan.json` に確度を記載）・ホールの外観（GYM-005）。
  - **簡略・仮置き**: 事務所の仕切りは確かな 3 本だけ。扉は更衣室（男・女）と倉庫の 3 か所だけ（図面の開き円弧が見つかったのは更衣室 2 つと非常用パネル 2）。非常用パネルは壁（閉じた状態）。
- **独立レビュー**: 下の「GYM-002 独立レビュー」に結果を書く（依頼済み・結果待ちの間に記録）。
- **人間が Studio で確認する項目（GYM-002）**: ①`Config.GYM_PLAN.SPAWN_HERE = true` にして Play（ジムの主扉の内側に出る。暗い）②歩いて、更衣室の扉を通れる・壁を抜けない・正面のガラスから外に出られない ③上から見て、東の壁が斜め ④F5 を押して戻したら `SPAWN_HERE = false` に戻す（戻さないと土曜のデモの出現場所が変わる）
- **次**: GYM-003（照明）→ GYM-004（設備プロップ・Blender）→ GYM-005（配置統合）。

## P1-SMASH-001 推奨案の反映 — Claude 2026-11-18（人間「人間待ちのものは推奨案ですすめて」）

- **現状の既定 Config**（変更なし・人間の決定 2026-11-18 夜）: `ENABLED=true`・`LEGACY_LOBBY=true`・`SPAWN_IN_CLUSTER=true`・`SHOW_READY_HIGHLIGHT=true`。
- **推奨案で決めたこと**:
  1. **文言**: 今の解釈のまま承認（「ようい かんりょう！／ようい やめる」・Idle は「マッチ未開始　タイマー停止」）。凍結の正しい表記（48 の「ようび完了／ひっこうようび」）が分かれば `Config.SMASH.TEXT` だけを直す。Vault 48 の表記の確認は Cursor へ。
  2. **離れたら OFF**: サーバーが見張り、リング中心から **40 studs（範囲 30＋許容 10）より遠く**なったら FightReady を外す（0.5 秒ごと・通知「リングから はなれたので モンコンを はずしたよ」）。30〜40 studs は HUD が消えても ON のまま（ゆれで外れない）。
  3. **「ロビーへ」の戻り先**: 出現場所にそろえる。ジムを置いていて（出現がジムのとき）はジム入口、`ENABLED=false` や GymLobby が無いときは旧ロビー。
  4. **FightReadyMark**: 残す（決定済み）。GearService には統合しない（別の目的なので、このまま分けておく推奨）。
- **変更ファイル**:
  - `src/shared/Config.luau`（`SMASH.READY_AWAY_CHECK_INTERVAL = 0.5`・`TEXT.notice_left` を追加。文言の注記を「人間が推奨案を承認」に。**既定値は不変**）
  - `src/server/FightReadyService.luau`（`init` に見張りのループ。有効なとき（`ENABLED=true`）だけ動く）
  - `src/server/WorldBuilder.luau`（`lobbyCF` をジム入口に。`gymPlaced()` を追加: ジムを実際に置いたときだけ有効にする。**途中で気づいた不具合を直した**: 最初は `SPAWN_IN_CLUSTER=true` だけで判断していて、`ENABLED=false` でも存在しないジムの座標へ飛ばす状態だった）
  - `progress.md`・`HANDOFF.md`
- **Play 検証（Studio MCP・設定は既定のまま。止める前に放置されていた古い Play を止めた）**:
  - 既定で出現はジム入口 (−1.3, 3.1, 374.5)。旧ロビー（受付・シャドー・バッグ）とジムの両方がある。保護者看板は旧ロビー奥とジム側（スポーンの 64° 左・HUD の外）の 2 枚。エラーなし。
  - 距離 OFF: ON にして 35 studs（40 の内側）へ → 3 秒後も ON。45 studs（外側）へ → 2 秒以内に OFF・輪郭なし・通知が届く。
  - 「ロビーへ」: 旧ロビーのバッグを打ったあとの `toLobby` で、ジム入口 (−5, 3, 374) に戻る。
  - `ENABLED=false`（一時的に切り替えて試し、元に戻した）: 旧ロビーだけ・出現 (1, 4, 77)・`toLobby` も旧ロビー (2, 4, 76)。ジムの座標へ飛ばない。
  - 確認後、`ENABLED`・`LEGACY_LOBBY`・`SPAWN_IN_CLUSTER` が既定（true・true・true）のままで、Studio 側にも `ENABLED = false` が残っていないことを確認。
- **人間が Studio で確認する項目（追加）**: ①ON のまま入口まで戻る（40 studs より遠い）と自動で外れ、通知が出る ②バッグやシャドーから「ロビーへ」を押すとジム入口に戻る ③前の 5 項目は変更なし
- **人間待ち（残り）**: 凍結 47/48 の正しいモンコン HUD 文言（上の 1）。次に進む id の選択（下）。`docs/DESIGN.md` の追記は Cursor。
- **次**: **P1-MOTION-001**（推奨。ボタンではなくエモートで打撃・別セッション・1 id・`harness/PROMPT_CL_P1_SMASH_BRUSHUP.md` の末尾プロンプト）。P1-SMASH-002 は、P1-SMASH-001 の人間 Play 承認（`passes: true`）のあとに進める（Cursor C-2 の優先順どおり）。この指示は P1-SMASH-001 の人間待ちを片づけるもので、次の id には**着手していない**（1 チャット 1 タスクの原則）。

## P1-SMASH-001 ブラッシュアップ — Claude 2026-11-18

- **現状の既定 Config**: `WORLD_CLUSTER.ENABLED=true`・`LEGACY_LOBBY=true`・`SPAWN_IN_CLUSTER=true`・`SHOW_READY_HIGHLIGHT=true`（出現＝ジム入口＋旧ロビーも作る。人間の決定 2026-11-18 夜）。**私は既定を変えていない**。
- **変更ファイル**:
  - `progress.md`（この節・先頭の既定・P1-SMASH-001 / AST-INT-201 節の「既定 false」の古い記述に当時の記録と注記）
  - `HANDOFF.md`（「次の一手」に 3 行。当初は `LEGACY_LOBBY=false` と書いたが、作業中に人間の決定（既定 `LEGACY_LOBBY=true`）が Config・HANDOFF・SPEC に入ったので、**決定に合わせて書き直した**）
  - `src/shared/Config.luau`（`Config.SMASH.SHOW_READY_HIGHLIGHT = true` を追加しただけ。`ENABLED`/`LEGACY_LOBBY`/`SPAWN_IN_CLUSTER` の既定は不変）
  - `src/server/FightReadyService.luau`（`setMark` が `SHOW_READY_HIGHLIGHT=false` のとき輪郭を付けない。FightReady・属性・HUD は変わらない）
  - `src/server/WorldBuilder.luau`（ジムの保護者看板の位置と大きさを `CLUSTER_BOARD_POS_M`・`CLUSTER_BOARD_SIZE` の定数 1 箇所に。位置を (−3.2, −5.0)m → (−6.0, −4.0)m・14×8 → 12×7 studs へ。**置く条件も修正**: 既定（旧ロビーも作る＋出現はジム）だと旧ロビー奥の看板はジムに出た人に見えないため、`LEGACY_LOBBY=false` のときに加えて `SPAWN_IN_CLUSTER=true` のときもジムの入口に置く）
- **決定済み（人間 2026-11-18 夜・私は反映を確認しただけ）**: ①Play 既定＝`ENABLED=true`・`LEGACY_LOBBY=true`・`SPAWN_IN_CLUSTER=true`（レビューの blocker はこの決定で解消のはず。Cursor の再レビュー待ち）②FightReadyMark（ゴールドの輪郭）は**残す**（`SHOW_READY_HIGHLIGHT=true`・切り替えは残してある。GearService への統合は未決）。
- **人間待ちだった 3 点**（文言・離れたら OFF・「ロビーへ」の戻り先）は、**人間が「推奨案で進めて」と指示**したので、すぐ下の節「推奨案の反映」で実装した。
- **Studio Play**: **今回は未実施**。確認しようとしたとき Studio が Play 中（人間の操作中の可能性があるため止めなかった）。`rojo build` は PASS（`brushup.rbxl`）。看板の位置は幾何で確認: 看板 (Roblox) は入口スポーンから +Z を向いたとき**約 64° 左**で、HUD が出るリング近傍（歩いて数歩）では視野の左外になる。Highlight の切り替えはコードの読み合わせのみ。**人間の 5 項目は前の節のまま変更なし**（1. 既定でジムの入口に出る … ）。ただし「看板が HUD と重ならない」を 1 の確認に加えてほしい。
- **やらなかったこと**: P1-SMASH-002・P1-MOTION-001・Config 既定の変更・Highlight の削除・SPEC 大改訂・`save_place`・`passes: true`（文言の変更・距離 OFF は、このあとの「推奨案の反映」で実施）。`MongkhonStand` が無いときの `warn` は `FightReadyService.init` の 1 回だけで連続しない（変更なし）。スポーン直後のカメラがガラス外になる件は、コードで強制せず「Play でスポーン向きを確認」とだけ書いた（上の節）。
- **次**: P1-MOTION-001 か P1-SMASH-002（人間指示待ち。Vault 51_ / `docs/COMBAT_MOTION_PLAY.md`）。

## 既定をジムにした（「準備なしで確認」・旧ロビーは作らない）（Claude Code 2026-11-18・Play 検証済み）

> **【2026-11-18 夜 追記】人間の決定で既定は `LEGACY_LOBBY=true`（旧ロビーも作る）になった**（`Config.luau`・HANDOFF「Play 既定」・SPEC.md に反映済み）。この節の「新しい既定」「旧ロビーは作らない」「失われる体験」は **`LEGACY_LOBBY=false` にしたときの挙動**として読む。
> 人間の指示「準備しなくて以前の実装は破棄して確認できるようにして」。設定を書き換えずに Play するだけで、新しいジムと FightReady が確認できる。**旧ロビーのコードは消していない**（未コミットで取り戻せなくなるため。`Config.WORLD_CLUSTER.LEGACY_LOBBY = true` の 1 行で戻る）。これは P1-SMASH-001 の確認を楽にするための変更で、feature id は増やしていない。

- **この節を書いた時点の既定（`Config.WORLD_CLUSTER`・現在は `LEGACY_LOBBY=true`）**: `ENABLED = true`・`LEGACY_LOBBY = false`・`SPAWN_IN_CLUSTER = true`。Play すると **ジムの入口に出る**。旧ロビー（受付・シャドー・バッグ・ゲート・入場ステージ・LobbyShell）は**作らない**。
- **旧機能を止めたところ（行き先が無いのでそのままだと床の無い所へ飛ぶ・案内だけが出るため）**:
  - `WorldBuilder`: 旧ロビーの組み立てを `buildLegacyLobby` に**コードを変えずに**分けて、条件つきで呼ぶ。`lobbyCF()`（「ロビーへ」の戻り先）はジムの入口。`legacyActive()` と Workspace の属性 `LegacyLobbyActive` を公開。**ジムを置けない（`ENABLED=false` や `GymLobby` が無い）ときは旧ロビーで起動**（空の世界にしない）。
  - `Main.server`: `goShadow`・`goBag`・`startShadow`・`enterShow`・`BagHit`・`ShadowStep` は旧ロビーが無い間は受け付けない（通知「いまは つかえないよ」）。
  - `Hud`: 下のボタンは「ロッカー」だけ（着せ替えはワールドに依存しない）。シャドー・パワーバッグ・にゅうじょうと、バッグへ向かう 20 秒チュートリアル・「はじめての にゅうじょう！」の案内は出さない（代わりに「ジムへ ようこそ！ リングの ちかくで モンコンを つけてみよう」）。
  - `StageColliderBuilder`: 旧ロビーが無いとき `ClusterSpawn` を常に有効にする。
- **保護者向けの看板（FR-1.3）と通報の案内（FR-4.3）を残した**: 旧ロビーの `ParentBoard` は旧ロビーと一緒に消えるため、同じ文面でジムの入口の近く（スポーン前方・左）に置いた（`WorldBuilder.buildClusterBoards`）。法務の確定は引き続き人間の公開前タスク。位置・大きさは仮。
- **Play 検証（Studio MCP・設定は一切変えずに）**: 既定の Play で `SmashWorld` は `ClusterSpawn`・`GymLobby`・`KillPlane`・`MongkhonStand`・`ParentBoard`・`StageColliders` だけ。出現位置はジム入口 (−1.3, 3.1, 374.5)・エラーなし（既知の DataStore と `rbxassetid://203785492` のみ）。旧機能のアクション 6 種を送ってもキャラは動かず、通知が出る。「ロビーへ」はジム入口に戻る。歩いて HUD が出て、FightReady が入る（人数 1・赤いボタン・輪郭）。
- **戻せることの検証**: `LEGACY_LOBBY = true` で Play すると、旧ロビーが従来どおり作られ（受付・シャドー・バッグ・ゲート・ステージ等）、下のボタン 4 つが戻る。確認後 false に戻した。
- **失われる体験（人間の決定による）**: 既定ではシャドー・パワーバッグ・入場演出は遊べない（コードは残っている）。**土曜（2026-11-21）のデモに旧ロビーが要る場合は `LEGACY_LOBBY = true`**（旧ロビー＋ジムの両方。`SPAWN_IN_CLUSTER = false` にすると旧ロビーに出る）。`ENABLED = false` にすると旧実装そのまま。
- **既知の見た目の注意**: 出現直後のカメラがジムの正面ガラスの外側から見ることがある（ガラスは透けるので見える）。**Play でスポーンの向きを確認する**（コードでカメラは強制しない）。保護者看板は HUD と重ならない位置へ移した（先頭のブラッシュアップ節）。
- **古くなった記述の扱い**: 下の P1-SMASH-001 / AST-INT-201 の節の「既定は ENABLED=false」は当時の記録で、現在の既定はこの節のとおり。各節の冒頭に注記を入れた（2026-11-18 ブラッシュアップ）。確認手順は P1-SMASH-001 の節の「人間が Studio で確認する 5 項目」。

## 運用: プレース保存のたびにプレース名の番号を上げる（人間の指示 2026-11-18・2026-11-23 改定）

- **2026-11-23 改定（人間の承認）**: **体験名（ゲーム名）は `SMASH STUDIO` に固定し、保存のたびに書き換えない**。版番号 `rN` を付けるのは**プレース名だけ**。理由: 体験名はプレイヤーに見える公開ページの名前で、Creator Dashboard で `SMASH STUDIO` に直しても、次の `save_place` のあとに `SMASH STUDIO v0.1 r99` へ戻ってしまったため。体験名を変えるのは、人間が指示したときだけ。
- Claude が MCP の `save_place` で保存して `version: N` が返ったら、Roblox の**プレース名だけ**を `SMASH STUDIO v0.1 rN`（N=保存バージョン）に更新する。**体験名には触れない**。ゲーム内の看板（`Config.TITLE`）は変えない。人間が Studio で手動保存したときは上がらない（既知の制約）。
- **現状: 名前の更新は未実施**。Open Cloud の `universe.place:write`・`universe:write` が MCP 権限（Roblox Studio の MCP Permissions）で未許可のため（試して拒否された）。許可されるまで、最後に私が保存したバージョンは **23**（`v0.1 r23` にする予定）。
- 保存バージョンの記録: v18（MaterialVariant）・v22（GymLobby）・v23（左右を本物に合わせた GymLobby）。

## P1-SMASH-001 — モンコン・FightReady（Prompt＋HUD）（Claude Code 2026-11-18・Play 検証済み・人間の確認待ち）

> Cursor C-2（`docs/REVIEW_2026-11-18_AST-INT-201.md`・overall pass・blocker 0）の引き継ぎどおり、**この 1 id だけ**。（**この節は『既定をジムにした』変更より前の記録**。現在の既定は HANDOFF「Play 既定」のとおり `ENABLED=true`・`LEGACY_LOBBY=true`・`SPAWN_IN_CLUSTER=true`（人間の決定 2026-11-18 夜）。当時は `ENABLED` が既定 false だった。）`passes` は未変更。レビューの major 3 件（人間 Play・P0 AC・モンコン台の実測）は人間ゲートでコード差戻しなし。

- **何をしたか**: モンコン（FightReady）の着け外し。**取得は 2 通り**（凍結 47）: リングサイドの ProximityPrompt（`MongkhonStand`）と、リング近傍の HUD のボタン。**同じ操作でトグル**。FightReady の真実はサーバー、クライアントは意図（`"toggle"`/`"sync"`）を送るだけ。
- **変更ファイル**:
  - `src/server/FightReadyService.luau`（新規）— 状態・トグル・自動 OFF・`SmashState` の配信。他 id 用に `isReady`・`setReady(player, bool)`・`readyPlayers()` を公開。`Player` に属性 `FightReady`（true/nil）も付ける（確認・他サービス用）。
  - `src/client/SmashHud.luau`（新規）— リング近傍 HUD（画面の左中央）。Idle 文言・「ようい できた 人：N 人」・トグルボタン。
  - `src/shared/Remotes.luau`（追記）— `ToggleFightReady`（C→S）・`SmashState`（S→C）。
  - `src/shared/Config.luau`（追記）— `Config.SMASH`（今回の分だけ: 文言・範囲 30 studs・許容 10 studs・連打間隔 0.5 秒）。
  - `src/server/Main.server.luau`（2 行）・`src/client/Main.client.luau`（2 行）— require と init の配線のみ。
  - 触っていない: `BagGame`・`ShadowStudio`・`GearService`・`LockerUI`・`LobbyShell`・`WorldBuilder`・`StageColliderBuilder`・`Config.WORLD`。
- **挙動**:
  - **自動 OFF**: キャラクターがいなくなる（リスポーン・退出）・死亡で OFF（S3）。ヒット・リングアウト・ストック 0 での OFF は P1-SMASH-002/003 が `setReady(player, false)` を呼ぶ。
  - **見た目の印**: FightReady 中は周りの人にも見えるゴールドの輪郭（`Highlight`・名前 `FightReadyMark`）。**これは仕様にない私の追加**（モンコンの見た目は既存の `GearService` が常時描画しており、ON/OFF の区別がつかないため）。不要なら消せる。`Config.SMASH.SHOW_READY_HIGHLIGHT`（既定 true）で切り替えられる（残す／削除／GearService に統合は人間待ち）。
  - **受け付けない条件**: PlayerState が lobby 以外（バッグ・シャドー・入場の最中）・リング中心から 40 studs（範囲 30＋許容 10）より遠い・0.5 秒以内の連打・`"toggle"`/`"sync"` 以外の入力。いずれも通知（`Remotes.Ui "notice"`）か無視。
  - **ENABLED=false（旧実装そのまま・現在の既定ではない）**: サーバーは `init` が即 return（何も聞かない）。クライアントの HUD は作られるが `SmashState` が来ないので出ない。既存のロビーは変わらない。
- **Play 検証（Studio MCP・当時の既定が false だったため ENABLED を一時的に true にして実施→false に戻した。現在の既定は true）**:
  - ENABLED=false（当時の既定）: HUD 非表示・GymLobby なし・ログは従来と同じ。
  - ON: ①遠い位置（リング中心 53 studs）でトグル→受け付けない（属性 nil・輪郭なし）②近く（約 16 studs）で HUD が出る（「マッチ未開始　タイマー停止」「ようい できた 人：0 人」緑のボタン）③ボタン→ON（人数 1・赤いボタン「ようい やめる」・輪郭あり）④3 連打→1 回だけ反映・不正入力 3 種（`"hack"`・数値・無引数）は無視 ⑤Prompt（`InputHoldBegin`）で ON→OFF ⑥ON でリスポーン→OFF・輪郭なし ⑦バッグのセッション中（実際に打って PlayerState=bag）はリング近くでも受け付けない ⑧HUD は左中央で、上の「おしらせ」・下のボタン列・右のボタンと重ならない（最初に上中央へ置いて通知と重なったため移動）。
  - ログに新しいエラー・警告なし（既知の DataStore と `rbxassetid://203785492` のみ）。
- **検証の注意**: コマンドバーから `require(...FightReadyService)` したモジュールは、実行中のサーバーとは別のインスタンスになる（状態が共有されない）。確認は `Player:GetAttribute("FightReady")` と `FightReadyMark` で行った。
- **解釈・仮置き（人間／Cursor に確認）**:
  1. **48/47 の「ようび完了／ひっこうようび」は意味を読み取れなかった**。「ようい かんりょう！（モンコンを つける）」／「ようい やめる（モンコンを はずす）」と解釈した（`Config.SMASH.TEXT`）。正しい文言を教えてほしい。
  2. **Idle 文言**: 凍結 S6 は「マッチ未開始_タイマー停止」。下線は読みづらいので空白にした（`Config.SMASH.IDLE_TEXT`）。下線のまま出す場合は 1 行の変更。
  3. **モンコン台の位置は仮置きのまま**（INT-201 のレビュー major）。Prompt は範囲 10 studs。
  4. **リングから離れても FightReady は維持**（凍結に規定がない）。離れたら外す仕様にするか、**人間待ち（選ぶまで実装しない）**。
  5. 対戦・試合はまだ無い: ヒット判定（002）・180 秒マッチ・観戦・ストック（003）・カメラと結果 UI（004）。`SmashState.phase` は常に `"idle"`。
- **提案（docs は Claude の範囲外）**: `docs/DESIGN.md` の Remotes 表に `ToggleFightReady`・`SmashState`、モジュール表に `FightReadyService`・`SmashHud`、`SPEC.md` の FR-2C.1 に実装済みの印。
- **人間が Studio で確認する 5 項目**（**準備なし**。Rojo を Connect した Studio で F5（Play）するだけ。設定は既定のまま）:
  1. Play するとジムの入口に出る（旧ロビーではない）。リングが右前方に見える。下のボタンは「ロッカー」だけ。左のほうに保護者向けの看板がある
  2. 前へ 10 歩ほど歩くと、左中央に HUD（「マッチ未開始　タイマー停止」・緑のボタン）が出る
  3. HUD の緑のボタン →「ようい かんりょう！」。人数が 1 人になりボタンが赤に変わり、キャラにゴールドの輪郭が出る。もう一度押すと外れる
  4. 灰色の台（リング手前）に近づき、Prompt（E キー／タップ）でも同じように切り替わる
  5. リングから離れる（入口まで戻る）と HUD が消える。ON のままリセット（リスポーン）すると自動で外れる
  （2〜5 は MCP で確認済み。旧ロビーが要るとき: `Config.WORLD_CLUSTER.LEGACY_LOBBY = true`。Studio 再起動で `studio_id` が変わる: 今は `5ebc1495-4af2-49be-89eb-7849b0541059`）
- **次**: `P1-SMASH-002`（サーバー Hitbox・バンプ・ノックバック・リングアウト・ストック）。そのとき FightReady の自動 OFF（リングアウト）を `FightReadyService.setReady` で呼ぶ。

## AST-INT-201 — GymLobby 統合・Collider（Claude Code 2026-11-18・Play 検証済み・人間の確認待ち）

> 人間の指示「次に進めて」。前回「WorldBuilder / Config.WORLD_CLUSTER の変更には許可が要る」と伝えたうえでの指示なので、INT-201 の範囲に限って変更した。`passes` は未変更。`Config.WORLD` は**変更していない**。

- **方針（重要）**: 48 は「旧 `Config.WORLD` は写経時に廃止」だが、バッグ・シャドー・ロッカー・入場は旧ロビーの座標に直結していて、土曜（2026-11-21）のデモが壊れる。そこで **`Config.WORLD_CLUSTER.ENABLED` スイッチ（INT-201 当時は既定 false。のちに既定 true へ変更: 先頭の『既定をジムにした』）** にした。false なら従来と完全に同じ。true なら旧ロビーに**加えて**、重ならない別の場所（`Config.CCK.ORIGIN` = (0,0,400)）に GymLobby とコライダーを置く。旧ロビーのバッグ・シャドー等は ORIGIN に移らない（当時の方針。現在の既定は上記）。
- **変更ファイル**:
  - `src/server/GymLobbyLoader.luau`（新規）— `ReplicatedStorage.Assets.GymLobby` を複製して ORIGIN に置く。床 2 枚（48 の `Floor_Gym_Pale_Mat`・`Floor_Front_Dark_Wood_Lobby`）をグレイボックスで足す（モデルに床がないため）。座標変換 `toStuds`（x の符号反転）。
  - `src/server/StageColliderBuilder.luau`（新規）— 見えない Collider（床・壁 4・リング台座/エプロン/対戦床・足場 4）・`ClusterSpawn`（Enabled=false）・`KillPlane`（印のみ）・`MongkhonStand`＋Prompt（Enabled=false の仮置き）。リング・足場の寸法はモデルのパーツから読む（二重管理しない）。対戦床が 5.25m から 5% 超ずれたら `warn`。
  - `src/shared/Config.luau`（追記のみ）— `Config.CCK`・`Config.WORLD_CLUSTER`。
  - `src/server/WorldBuilder.luau`（最小）— require 2 行と、`build` の最後に `if Config.WORLD_CLUSTER.ENABLED then ... end` を足しただけ。
  - 触っていない: `Config.WORLD`・`LobbyShell`・`BagGame`・`ShadowStudio`・`Main.server`・`default.project.json`（`src/server` を既に取り込むため変更不要）。
- **Play 検証（Studio MCP・フラグ OFF と ON の両方）**:
  - **OFF（既定）**: SmashWorld は従来の 14 種のみ（GymLobby なし）。ログは従来と同じ（DataStore と `rbxassetid://203785492` のみ・既知）。
  - **ON**: GymLobby 37 MeshPart はすべて `CanCollide=false`（A6）。リング中心 (−15, 409.29)・対戦床 18.75 studs・上面 y=2.50・`ClusterSpawn` (−1.25, 0.68, 374.46) で +Z 向き・`KillPlane` y=−21.43。新しい警告なし。
  - **当たり**: スポーン位置・対戦床の上に立てる（y≈3.1 / 5.6）。+x・−x・+z・−z に 140 studs 歩いても壁で止まり（x ±38.1・z 430.0 / 370.0）、落下なし。
- **角度メモ（clusterControl は使えなかったため自前）**: スポーン (0.35, −7.15)m から +Z を向くと、リング中心 (4.2, 2.6)m は**右前方 約 21.6°**（水平 9.75m 先・右へ 3.85m）。Roblox でも同じ（スポーン (−1.25, 374.5) から +Z を向いてリング中心 (−15, 409.3) は右前方 21.6°）。
- **仮置き・未了（人間／Cursor）**:
  1. **`MONGKHON_STAND_M` は仮**（リング手前 (4.2, 0, −1.7)m）。48 は Z-Podium の座標が未確定（実測が必要）。Prompt は Enabled=false で、押しても何も起きない。受入「モンコン Prompt がリングサイドに一致」は**位置の実測後**。
  2. 天井・天井灯は GymLobby にない（旧 LobbyShell は旧寸法）。右側のガラス壁（Z-Window）も未モデリング＝**見た目なしの当たりだけ**（P1-SMASH-005）。
  3. `KillPlane`・`FightFloor` の属性は印だけ。リングアウト判定は P1-SMASH-002。`KILL_PLANE_Y_M` の studs 実測は未了。
  4. clusterControl のスクリーンショット照合は未実施。
  5. 見た目の撮影は Play のクライアント視点のみ（床・壁が出ることは確認）。
- **提案（docs は Claude の範囲外のため人間／Cursor へ）**: `docs/DESIGN.md` のモジュール表に `GymLobbyLoader`・`StageColliderBuilder`、Config 表に `CCK`・`WORLD_CLUSTER` を追記。Vault 48 の「Config 追加予定キー」に実装した `ENABLED`・`ROOM_INNER_HALF_M`・`MONGKHON_STAND_M` を反映。
- **人間が Studio で確認する 5 項目**:
  1. `Config.lua` の `WORLD_CLUSTER.ENABLED` が `false` のとき、従来どおりロビーで遊べる（Play #1〜3）
  2. `ENABLED = true` にして Play し、Workspace.SmashWorld に `GymLobby`・`StageColliders`・`ClusterSpawn` があり、旧ロビーの南（z≈400）にジムが見える
  3. コマンドバーなどでキャラを `ClusterSpawn` へ移して歩き、壁で止まる・リングの台に上がれる・床の下に落ちない
  4. スポーンから +Z を向いたとき、リングが右前方に見える（本物のジムと同じ左右）
  5. `MongkhonStand`（灰色の台）の位置がリングサイドとして妥当か（仮置き）
- **次**: `P1-SMASH-001`（CL-1）。そのとき ENABLED をどうするか（旧ロビーを置き換えるか）と、スポーンを `ClusterSpawn` へ切り替えるかを決める。

## AST-MAT-002 / AST-MESH-101 / AST-MESH-102 / AST-STU-201 — ブランド Decal・ST-A リング・ガラス正面・GymLobby（Claude Code 2026-11-18）

> 人間の指示「進められるところはすべて進めて」により、1 セッション 1 id の原則を超えて 4 id を連続実施した。`passes` はすべて未変更。Cursor レビュー待ち。
> **AST-INT-201（WorldBuilder 統合）以降は未着手**（`WorldBuilder` は触っていない）。

### AST-STU-201（Studio に GymLobby を作成済み・人間の Play 確認待ち）
- **人間の決定（2026-11-18）**: ①**左右の向きは本物のジムに合わせる** ②**48 と数字が違う 3 点を認める**（壁厚 0.56m・黄壁の切り詰め・白壁の 0.25m はみ出し。Vault 48 への一行追記は Cursor に依頼。Vault 本文は Claude は触っていない） ③**GymLobby の組み立て手順をリポジトリに残す**（`assets/studio/build_gymlobby.luau`）。
- **座標規則（決定の結果。AST-INT-201 の `Config.WORLD_CLUSTER` もこれに従う）**: Unity/CCK (x, y, z) m → Roblox **(−x, y, z) ÷ 0.28 studs**。**x の符号だけ反転**、z は同じ（−Z がジム正面のまま）。リング中心 CCK (4.2, 0, 2.6)m → Roblox (−15, 0, 9.29) studs。48 の「数値そのまま」規則は採らない。TSV 座標を入力するときは x の符号に注意（A1 の突き合わせも x の符号を反転して行う）。
- **組み立てスクリプト**: `assets/studio/build_gymlobby.luau`（Studio の Edit モードで実行。`InsertService:LoadAsset` で 3 アセットを取得し GymLobby を作り直す。何度実行しても同じ結果。実行して 37 パーツ・未割当 0 を確認済み）。FBX を直したら `generate_st_a.py` → PATCH で同じ assetId を更新 → このスクリプトを再実行。
- **場所**: `ReplicatedStorage.Assets.GymLobby`（place version 23 で保存済み。**Rojo 管理外**＝rbxl 側。`default.project.json` は変更不要で、`ReplicatedStorage` に `$path` がないため Assets は同期で消えないはず）。
- **階層**: `GymLobby`（Model・Pivot=CCK 部屋原点）→ `Ring`（19 MeshPart）／`Pillars`（4）／`GlassShell`（14）。計 37 MeshPart。
- **配置**: GlassShell は原点、Ring と Pillars は CCK リング中心 (4.2, 0, 2.6)m ＝ Roblox (−15, 0, 9.29) studs（上の座標規則）。検証: 赤ポスト(Unity −,−)はリング相対 (+,−)・青ポスト(+,+)は (−,+)・黄壁 x>0・ターコイズ帰り x<0・正面ガラス z<0・奥壁 z>0（すべて期待どおり）。入口から奥を向いた視点で、リングが右側・白壁がその奥の右側に見えることも撮影で確認。
- **全 MeshPart**: `Anchored=true`・`CanCollide=false`・`CanQuery=false`・`CanTouch=false`（A6: 当たりは AST-INT-201 の Luau Collider）。PackageLink は外した複製（アセットとは切り離し）。
- **材質（MaterialVariant を実適用）**: ゴム=GymRubberFloor（台座・エプロン）／金属=GymMetalTrim（黒ポスト 2 本・ヘッダー）／木=GymWoodLobby（ピラー）／コンクリ=GymConcreteWall（左壁・白壁）。その他は単色（ターコイズ #40CCC0・黄 #FFD700・ポスト赤/青・ガラスは Material=Glass・Transparency 0.7）。
- **検証（Studio MCP）**: 対戦床 18.75 studs 四方・赤ポスト(−,−)・青ポスト(+,+)・黄壁<ガラス 0〜5<ターコイズ・ガラスが −Z 側。複製を Workspace に置いて撮影し、リング・ピラー・壁・ガラスが意図どおりなことを確認（撮影後に複製を削除）。
- **未確認**: 本番 Play でロビーに載せた見た目（AST-INT-201 まで載らない）・MaterialVariant が MeshPart で意図どおりタイルされるか（ゴム台座は暗い）・ガラスの透け具合。

### AST-MAT-002（完了・Studio 確認待ち）
- `assets/textures/brand/` に `BrandTurquoise.png`（#40CCC0）・`BrandYellow.png`（#FFD700）・`BrandStripe.png`（45° 斜めストライプ・256px・タイル可）。ロゴ・文字なし。自作（CC0）。
- 3 枚を Roblox にアップロード済み（`rbxassetid` は manifest の `decals[]`）。**`decals[]` は MANIFEST_SCHEMA v1 にない拡張**（`docs/MANIFEST_SCHEMA.md` は触っていない。Cursor にスキーマへの追記を提案）。
- Studio には Decal を載せていない（アセットのみ）。

### AST-MESH-101 / 102（FBX 作成済み・Roblox にアップロード済み・Studio 取り込み確認済み）
Blender 5.3（MCP）で手続き生成。書き出し後に再読込して寸法・三角数を照合済み。Roblox にアップロード（Open Cloud・Model アセット・revision 3・Moderation: Approved）:

| FBX | assetId |
|---|---|
| `st_a_ring.fbx` | `rbxassetid://110726099569720` |
| `st_a_pillars.fbx` | `rbxassetid://129391600529164` |
| `st_a_glass_shell.fbx` | `rbxassetid://111061780084940` |

- **取り込み実測で見つけて直したもの**: ①初回の取り込みは **100 倍**（Roblox は FBX を cm 単位で読み、5.25m→525 studs）→ `GLOBAL_SCALE=1/28` で 1m=3.571 studs に ②**左右**（Roblox は Blender X を −X として取り込む）→ 人間の決定で**本物と左右を合わせる**ため、生成側では X を反転せず、取り込みの反転をそのまま使う（Roblox x = −Unity x）。一度「数値そのまま」にして revision 2 を上げたあと、決定を受けて revision 3 に更新（同じ assetId に上書き・余分なアセットなし）。再取り込みで寸法・左右を検証済み。
- **座標規則**: 上の AST-STU-201 の節の「座標規則」を参照（AST-INT-201 でも使う）。

| ファイル | メッシュ数 | 三角数 | 寸法（m） | 原点 |
|---|---:|---:|---|---|
| `assets/meshes/st_a/st_a_ring.fbx` | 19 | 420 | 6.25×2.15×6.25（対戦床 5.25） | リング中心の床 |
| `assets/meshes/st_a/st_a_pillars.fbx` | 4 | 48 | 9.8×1.1×3.2 | リング中心の床 |
| `assets/meshes/st_a/st_a_glass_shell.fbx` | 14 | 168 | 22.87×3.5×18.33 | CCK 部屋原点（−Z がジム正面） |

- **分割の記録**: リング＋ポスト 4＋ロープ 12（8 角柱）は 1 ファイル。ピラーは別ファイル（位置を Studio で動かせるように）。コライダーは Luau の Part（FBX は見た目専用）。
- **書き出し設定**: Z-up・−Y forward・`apply_unit_scale`・`global_scale=1/28`（X 反転は不要・取り込みで x が反転して本物と同じ左右になる）。Roblox 取り込みで 1m=3.571 studs（5.25m→18.75 studs）を実測確認済み。
- **48 との差（A1 写経寸法）— 人間が 3 点とも承認済み（2026-11-18）。Vault 48 への追記は Cursor に依頼**:
  1. 厚み: 49 の「厚み ≥ 2 studs」に従い、壁シェル（ヘッダー・黄・ターコイズ・左壁・奥壁）は 0.56m。48 の 0.18m と食い違う。外面の位置は 48 に合わせ室内側へ張り出した。
  2. 48 の数値の疑義: ① `Front_Yellow_Reception_Wall_Left`（x=-7.0・幅 8.1）がガラス 0〜1 番と重なるため x=-11.25〜-6.94 に切り詰めた ② `Back_White_Ring_Wall`（x=9.25・幅 4.5）の右端 11.5m が部屋幅 ±11.25m を 0.25m 超える（そのまま）。
  3. 仮定: リング各段の高さ（台座 0.54＋エプロン 0.12＋対戦床 0.04 の積み上げ、床上面 0.70m）・ポスト 0=赤/3=青を対角に・ロープ色（下上=赤・中=白）・**ピラー位置と高さは暫定**（48 が XY 未確定）。
  4. 対戦床の色は #40CCC0 相当の単色。スポンサー画像・ロゴなし（A2）。
- **右ガラス壁 6 枚（Z-Window）は未収録**（P1-SMASH-005）。
- Blender の既存オブジェクト（Cube・Light・Camera）は触っていない。専用コレクション `AST_MESH_101_Ring`・`AST_MESH_101_Pillars`・`AST_MESH_102_GlassShell` に作成。
- **再生成・保存（人間の指示で追加）**: `assets/meshes/st_a/generate_st_a.py`（Blender の Python。3 つの FBX を再生成。仮定した値には `ASSUMED` の印）と、3 コレクションだけを入れた `assets/meshes/st_a/st_a_source.blend`（Cube などは含まない・12 マテリアル・37 オブジェクト）。スクリプトを Blender で実行し直して、メッシュ数・三角数・寸法が同じこと（19/420・4/48・14/168）を確認済み。FBX はその実行で上書き（内容は同等）。

### 経緯（解決済み）
- 初回のアップロードは「承認されたアップロード先ディレクトリ外」で拒否された。人間が Roblox Studio の MCP 権限（MCP Permissions）で `assets` フォルダを承認した後に成功した。回避（コピー・移動）はしていない。
- Studio を再起動するたびに `studio_id` が変わる（`59288f4a-…` → `96aa49cd-…` → `cdd89aa2-7eaf-4f35-8ec5-d1812d53fa73`）。HANDOFF の正本は未更新（人間または Cursor が更新）。

### 人間が Studio で確認する 5 項目（AST-STU-201 / MESH）
1. Explorer で `ReplicatedStorage.Assets.GymLobby` があり、`Ring`・`Pillars`・`GlassShell` の下に MeshPart が入っている（19/4/14）
2. Workspace に GymLobby を複製して置き、対戦床が約 18.75 studs 四方で、赤ポストが左手前・青ポストが右奥、ロープ中段が白
3. ガラス 6 枚が並び、黄・ターコイズの壁・黒ヘッダーと干渉して見えない（ガラスの透け具合も）
4. ピラー 4 本の位置・高さが遊びやすい（**暫定値**）。ゴム台座・ピラー（木）に MaterialVariant のテクスチャが出ている
5. 三角数（合計 636）がモバイルで問題ない。見た目 Mesh は `CanCollide=false`（当たりは AST-INT-201 の Collider）

## AST-LIT-201 — 照明・LobbyShell と AST-MAT の突合（Claude Code 2026-11-18・**一部のみ**）

- **状態**: 突合・manifest プレースホルダ・AC チェックリスト・**LobbyShell の最小修正（人間が編集を許可・適用済）**。`passes` は触っていない。
- **変更ファイル**: `src/server/LobbyShell.luau`（`MaterialCatalog` を require。壁 4 枚と `LobbyCeiling` に `MaterialVariant = GymConcreteWall`）・`assets/manifest.json`（`studio_models[]` に `ReplicatedStorage.Assets.GymLobby` のプレースホルダ）・`progress.md`。
- **検証（MCP Play・2026-11-18）**: `rojo build` PASS。Play で WallW/WallN/LobbyCeiling が Concrete＋`GymConcreteWall`、天井灯 7 灯（上限 8 以内）。スクリーンショットで壁・天井にコンクリの質感、ロビーは暗くなっていない。コンソールのエラーは既知の DataStore（Studio API 未許可）と、本件と無関係の `rbxassetid://203785492`（Asset type does not match）のみ。ゲーム操作（Play #1〜3）は未確認。
- **突合結果（現コード → AST-MAT）**:

  | 現コード | 材質 | 対応する variant | 状況 |
  |---|---|---|---|
  | `LobbyFloor`（WorldBuilder） | Rubber・`C.floor`（150,155,160） | GymRubberFloor | **当てると暗くなる**（下記） |
  | `WallW/E/N/S`・`LobbyCeiling`（LobbyShell） | Concrete | GymConcreteWall | 当てられる（未適用） |
  | `BackWall`（WorldBuilder） | Concrete | GymConcreteWall | WorldBuilder は AST-INT-201 |
  | 木床・金属 | なし | GymWoodLobby・GymMetalTrim | 使う場所なし（MESH/STU 以降） |

- **発見（要判断）**: GymRubberFloor のアルバド平均は RGB 約(42,43,50)。Part.Color は色マップに**乗算**なので、`C.floor` を掛けるとほぼ黒になり、P0 の AC-2「明るい」に反する。ambientCG の Rubber001〜003 も平均 26〜70 で黒系（写真ベースのゴムは黒が自然）。**提案**: ロビー床には GymRubberFloor を当てず、リングのマットなど濃色ゾーン専用にする。ロビー床は現状の Rubber＋Color のまま。
- **適用済の LobbyShell 修正**: ① `MaterialCatalog` の require ② 壁 4 枚と `LobbyCeiling` に `GymConcreteWall`。Concrete のアルバドは平均(205,206,185)でやや黄緑寄りのため、天井がやや灰緑に見える。許容範囲と判断したが、好みは人間が判断。
- **未解決（人間）**: `rbxassetid://203785492` の ContentId エラー（既存。どの Part が参照しているかは未調査）。
- **P0 受入基準チェックリスト（人間 Play）**:
  - [ ] AC-1 スポーンで天井と壁が見える（空・無限遠感が消える）
  - [ ] AC-2 明るい（暗い廊下になっていない）
  - [ ] AC-3 床がゴム/コンクリ感（全面ピカピカの SmoothPlastic ではない）
  - [ ] AC-4 Play #1〜3 が従来どおり（ボタン・距離・シャドー 9 周）
  - [ ] AC-5 目視フリーズなし（天井灯は `CEILING_LIGHT_MAX` 8 灯以下）

## AST-MAT-001 — PBR 共通 4 種（Claude Code 2026-11-18）

- **id**: AST-MAT-001 のみ。`passes` は触っていない（人間の Studio 確認後）。
- **変更ファイル**:
  - `assets/textures/gym/GymRubberFloor/`・`GymConcreteWall/`・`GymWoodLobby/`・`GymMetalTrim/`（各 `albedo.jpg`・`normal.jpg`・`roughness.jpg`、金属のみ `metalness.jpg`。すべて 1024×1024）
  - `assets/manifest.json`（`material_variants[]` 4 件・出典 URL・CC0・`retrieved_at` 入り）
  - `src/shared/MaterialCatalog.luau`（新規・名前の定数のみ。`ASSET_FIRST_PIPELINE` の表と一致）
  - `progress.md`（この節）
  - `default.project.json`: **変更なし**（`src/shared` → `ReplicatedStorage.Shared` で `MaterialCatalog` も入る。`rojo build` PASS）
- **出典（ambientCG・CC0 1.0・1K-JPG）**: ゴム `Rubber004`・コンクリ `Concrete046`・木 `WoodFloor051`・金属 `Metal012`（URL は manifest）。法線は NormalGL（OpenGL +Y）。商標・ロゴのテクスチャなし。
- **base_material**: Rubber / Concrete / WoodPlanks / Metal。`Enum.Material.Rubber` の存在は Studio MCP の `execute_luau`（Server）で確認。
- **未実施**: `generate_material` は試していない（Studio が Play 中で Edit モードが取れず、Play を止めない判断）。AI 生成は本番素材にしない方針のままで、manifest にメモなし。
- **MCP で実施済み（人間の「MCP で実装可能なものはすべて」の指示後・Edit モード・`studio_id` `96aa49cd-aa34-495e-bcfe-030715901f50`）**:
  - 13 枚を `upload_image`（一時ローカル HTTP 経由・終了後に停止）で Roblox へアップロード。`rbxassetid` は `assets/manifest.json` の `roblox_asset_ids` に記録。
  - MaterialService に MaterialVariant 4 つを作成（ColorMap・NormalMap・RoughnessMap、金属のみ MetalnessMap。StudsPerTile=8）。
  - 一時テスト Part で 4 種とも適用されることを `screen_capture` で確認し、Part は削除済み。
  - `save_place`: Roblox に保存（place version 18・Publish はしていない）。
- **注意**: Studio を再起動して `studio_id` が `59288f4a-…` から `96aa49cd-…` に変わっていた。HANDOFF の正本は未更新（人間または Cursor が更新）。
- **未確認（人間）**: 見た目の好み（ゴムが黒で暗い・金属が白っぽい）、StudsPerTile 調整、ロビー実機（床・壁に適用するのは AST-LIT-201 以降）。まだどの Part も variant を使っていない。

### 人間が Studio で確認する 5 項目

1. MaterialService に `GymRubberFloor`・`GymConcreteWall`・`GymWoodLobby`・`GymMetalTrim` の 4 つがあり（MCP で作成済み。Studio を開き直して残っているか確認）、名前が `MaterialCatalog` と完全一致している
2. 各 MaterialVariant の BaseMaterial が Rubber / Concrete / WoodPlanks / Metal になっている
3. テスト Part に当てて、床（ゴム・木）がテカり過ぎず、法線の凹凸が逆（へこみが出っぱりに見える）になっていない
4. `GymMetalTrim` が金属らしく光り、他 3 つが金属っぽくならない（Metalness は金属だけ）
5. StudsPerTile を調整して、タイルの繰り返しが目立たず、スマホ画質でも重くない（1024px・4 セット）

### SurfaceAppearance / MaterialVariant を Studio に載せる手順（5 行）

1. Asset Manager（Bulk Import）で `assets/textures/gym/<名前>/*.jpg` を Image として Roblox にアップロードし、各 `rbxassetid` を控える。
2. Explorer → MaterialService → 右クリック → Insert Object → MaterialVariant。Name を `MaterialCatalog` の名前に、BaseMaterial を manifest の `base_material` に設定。
3. ColorMap=albedo・NormalMap=normal・RoughnessMap=roughness・MetalnessMap=metalness（金属のみ）に `rbxassetid` を貼る。StudsPerTile は 8〜12 から調整。
4. 床・壁の Part の Material を BaseMaterial に、MaterialVariant プロパティを variant 名にする。MeshPart で使う場合は SurfaceAppearance（同じ 4 マップ）を子に追加。
5. MaterialService の変更は rbxl 側に保存される（Rojo では管理されない）。MCP 経由で載せたら、保存・確認内容を `progress.md` に記録する。

### 次セッション提案

- **AST-LIT-201**: 既存の EnvironmentLighting・LobbyShell が今回の床・壁の名前と素材を使うように突合でき、MESH-101/102 の前に照明の基準が決まるため。AST-MAT-002（ブランド色 Decal）は任意で、依存が無い。

## Studio MCP 接続確認（Cursor 2026-11-18 17:50）

- **list_roblox_studios**: `59288f4a-bf7f-4407-805f-8b807b4bd882`（スマッシュスタジオ ver 0.1・99163873058291）
- **Play 中**: Server DataModel で `EnvironmentLighting`・`LobbyShell`・`WorldBuilder` を確認
- **HANDOFF.md** / `ENV_SETUP.md` / Vault `06_`・`49_` リビジョン更新

## 素材起点・実装準備完了（Cursor 2026-11-18 17:30）

- **設計**: Vault `49_` リビジョン 2・`AST-LIT-201`（P0 吸収）・`docs/MANIFEST_SCHEMA.md`・`ENV_SETUP.md`
- **リポ**: `assets/` 初期化・`feature_list.json` 依存関係・`review_feedback/schema.json`
- **G2**: `rojo build` PASS（既報）。**次 Claude id: AST-MAT-001**（`harness/PROMPT_CL_ASSET_ST_A.md`）
- **人間のみ**: `HANDOFF.md` の `studio_id` 記入

## G1b 承認 — スマブラ対戦凍結（人間 2026-11-18）

- **ゲート**: G1b 承認。正本: Obsidian `要件_設計/47_スマブラ型_実装前凍結仕様.md` リビジョン 2。
- **転記済**: `docs/SPEC.md` FR-2C・§8-SMASH、`feature_list.json` P1-SMASH-001〜005、`HANDOFF.md`、`docs/DESIGN.md` Smash Remotes。
- **次の実装**: **AST-MAT-001** から素材トラック → **AST-INT-201** 後 **P1-SMASH-001**。

## P0-ENV-001 — P0 環境アート（照明・室内シェル・床材質）実装（Claude Code）

- **id**: `P0-ENV-001`（`docs/P0_ENVIRONMENT_ART.md`）。`feature_list.json` の `passes` は **false のまま**（人間の Play 確認後）。
- **変更ファイル**
  - 新規 `src/server/EnvironmentLighting.luau` — LightingStyle Realistic・環境スケール 1・明るい Ambient・薄い Atmosphere（既存の Atmosphere を再利用）。
  - 新規 `src/server/LobbyShell.luau` — 不透明な壁 `WallW/E/N/S`（外寸・位置は従来の見えない壁と同一、上は明るいグレー Concrete・下 8 studs はターコイズの腰壁）・`LobbyCeiling`（下面 y=24）・天井灯 **7 灯**（スポーン・受付・シャドー・バッグ・フォトスポット・ゲート 2 つ。上限 8 を `math.min` で保証。Shadows ON は先頭 4 灯）。
  - 変更 `src/server/WorldBuilder.luau` — `EnvironmentLighting.apply()` と `LobbyShell.build(root)` の呼び出し、`invisibleWall` 削除、`LobbyFloor` を Rubber、`BackWall` を Concrete かつ高さ 24（天井にぴったり）、`buildStage` の街灯を Neon 玉 → うすい板 + SurfaceLight（Brightness 0.6）。
  - 変更 `src/shared/Config.luau` — `Config.LIGHTING` を追加のみ（`BAG`／`SHADOW`／`WORLD` の数値は不変）。
  - `default.project.json` は**変更なし**（`src/server` を `$path` で丸ごと同期しているので新モジュールは自動で入る）。
- **検証したこと**: `rojo build`（Rojo 7.7.1）終了コード 0・`rojo sourcemap` で新モジュール 2 つが ModuleScript として入ることを確認。Studio MCP（Edit）で、使うプロパティ（`LightingStyle`／環境スケール／`Atmosphere`／`SpotLight.Face=Bottom`／`SurfaceLight`／`Material.Rubber`）が書けることを、place を変えない形で確認。
- **MCP Play（2026-11-18）**: `docs/PLAYTEST_MCP_P0_2026-11-18.md`。初回は `LightingStyle` 例外でワールド未生成 → **`EnvironmentLighting.luau` に pcall 修正**後再テスト **PASS**（#1〜3 回帰・AC ほぼ満たす）。`passes` は人間の最終 F5 まで `false`。
- **Play #1〜3 再確認項目**（上の「Play で見る項目」の表 #1〜3。AC-1〜5）
  1. **#1 スポーン**: 天井と壁が見える（真っ青な空・無限遠感が消える）。明るい（暗い廊下ではない）。受付・リング・バッグが北向きで見え、ビームと下の 4 ボタンは従来どおり。
  2. **床**: ゴム（Rubber）のマット感。全面ピカピカの SmoothPlastic ではない。
  3. **#2 バッグ**: ボタンで前へ移る → 近づくと UI → パンチ +1・キック +2・0.8 秒に 1 回 → 60 秒で結果。天井・壁で距離やカメラが変わっていない（壁にカメラがめり込まない）。
  4. **#3 シャドー**: 3 周 9 ステップで約 63 秒以上 →「かっこいい！」。リング上のコマンド表示・開始パッド（距離 12）が従来どおり。
  5. **AC-5 パフォーマンス**: 目視でフリーズ・極端なカクつきなし（天井灯 7 灯）。気になれば `Config.LIGHTING.CEILING_LIGHT_SHADOWS` を 2 に下げる。
- **人間向け Studio 手順（5 行）**
  1. このフォルダで `rojo serve`（`C:\Users\aston\tools\rojo\rojo.exe serve`）。
  2. Studio で Baseplate のプレイスを開き、Rojo プラグインで **Connect**。
  3. **F5** で Play。Output に `[SmashStudio] サーバー起動` が出ることを確認。
  4. スポーンで**天井・壁**が見えるか、**明るさ**が十分か（暗ければ `Config.LIGHTING.BRIGHTNESS`／`AMBIENT` を ±20% で調整）を見る。
  5. **床**がゴム感か、シャドー・バッグへ移動して Play #1〜3 が従来どおりかを見る。
- **気づいたこと（直していない）**: 壁 4 枚は従来どおり高さ 80 でロビーと入場ステージ（z < -15）を共有するため、**ステージ側にも不透明な壁（腰壁つき）が立ち、上は空のまま**になる。ステージの天井・内装は P0 の範囲外。見た目が気になれば P1 で相談。
- **やらなかったこと**: MeshPart・Blender・Creator Store 取り込み・入場ステージの室内化・座標／`Config.WORLD` の変更・ゲームロジック／UI の変更（P1 以降）。

## demo-prep-2026-11-18 — デモ前仕上げ（Claude Code）

- **担当・範囲**: Claude Code。`src/**`・`default.project.json` は**変更なし**（直す必要が見つからなかった）。変更ファイル: **`progress.md` のみ**。`passes` はすべて `false` のまま。
- **P0 `rojo build`: 成功（修正なし）**
  - 実行: `C:\Users\aston\tools\rojo\rojo.exe`（Rojo **7.7.1**・`rokit.toml` の固定どおり）で `rojo build default.project.json -o <scratchpad>\smash-build.rbxl` → **終了コード 0**・出力 約 50 KB。警告・エラーなし。出力はリポジトリの外（`.rbxl` はコミットしない）。
  - 構成確認: `rojo sourcemap` で、`Shared`（Config・LoadoutTypes・Remotes）／`Server`（`Main` は Script・残り 9 つは ModuleScript）／`StarterPlayerScripts.Client`（`Main` は LocalScript・残り 7 つは ModuleScript）が意図どおり。パスの直しは不要だった。
  - 上の「MCP Studio Play」の「`rojo build` CLI 未」と、下の「既知の制限・未確認」の「この環境では実行できなかった」は、**この実行で古くなった**（追記のみのルールなので、元の行は残している）。`rokit` 自体は PC に無い（Rojo は上の zip 版を直接使用）。
- **P1 FR-5.10 の経路をコードで再確認（変更なし）**: 入場の終わりのパネル「せんとうそうびに もどす／にゅうじょうそうびの まま」が 1 タップで効く。
  1. `EntranceShow.finishPlayer` が `PlayerState` を lobby に戻し、`setKeepEntrance(false)`（既定は戦闘装備）→ `apply(false)` → `finish` を送る。**lobby に戻してから送る**ので、次の 2 の受付条件を満たす。
  2. `EntranceUI.chooseGear` が `keepGear`／`fightGear` を送る → `Main.server` の許可リストにあり、`state == "lobby"` のときだけ受け付ける → `GearService.setKeepEntrance`。
  3. `GearService.apply` が `fullMode[player] or keepEntrance[player]` のとき入場ガウン・マスクも作る。再入場のたびに `finishPlayer` が既定（戦闘装備）へ戻す。リスポーンしても選んだ見た目は残る（退出まで・SPEC §8-13）。バッグ・シャドー開始（`setFull(false)`）・ロッカーの閉じる（`setFull(false)`）は `keepEntrance` に触れない。
  - 未検証: 実際に押して見た目が変わるところ（人間の Play）。
- **P1 `rbxassetid://203785492`（Asset mismatch ×3）: repo に参照なし**
  - `src/**`・`default.project.json` を `203785492`・`rbxassetid`・`SoundId`・`AnimationId`・`Decal`・`Texture`・`MeshId`・`ContentId` で検索 → **ヒット 0 件**（`docs/` は検索対象外とし、この `progress.md` の記述だけが出る）。コードに Sound・Animation・画像の ID は 1 つも無いので、**自分たちのコードが読み込んでいる ID ではない**。
  - **発生元の候補**（確証なし）:
    1. Studio の Play 用の**テストキャラクター（アバター）の外見の読み込み**（`HumanoidDescription`）。アバターの持ち物の 1 つが「アセットの種類が違う」と警告する。
    2. Roblox 標準の **Animate スクリプト／エモート**（`Humanoid:PlayEmote` は標準のアニメ ID を読む）。ただし MCP の Play では入場（エモート）を完走していないため、可能性は低い。
    3. Studio に入れた**プラグイン**や、Baseplate テンプレートの標準アセット。
  - **切り分け（人間）**: Rojo を Connect していない空の Baseplate で Play して、同じ警告が出るか。出るなら Studio／アバター側で、このプロジェクトとは無関係。出ないなら、Connect 後に何を操作したときに出るかを Output の時刻と合わせて記録する。
  - 修正はしていない（原因が特定できていないものは直さない）。
- **P2 音: スキップ**。`Config` に SE の ID 欄はなく、人間からも ID が渡されていない（SPEC §8-17・音は未実装のまま）。
- **P3（やらない）**: 保護者看板の法務文面・Creator Dashboard の通報説明・FR-3 スタンプ（`P2-FR3-001`）。
- **ほかの変更に気づいたこと（直していない・参考）**: `HANDOFF.md` の「環境」欄に「`rojo init` 未実行」「`rokit install` で入るか未確認」が残っている。今回 `rojo build` が通ったので、Cursor か人間が更新するとよい（`HANDOFF.md` はこのセッションの編集範囲外）。
- **人間が Play で見る 5 項目**（下の「Play で見る項目」の表 #1〜5 に沿う）:
  1. **#1 スポーン**: 北向きで受付・リング・バッグが見える。ようこその帯と黄色いビーム。下に 4 ボタン。
  2. **#2 バッグ**: 「パワーバッグ」で前へ移る → 近づくと UI → パンチ +1・キック +2・0.8 秒に 1 回 → 60 秒で結果（MCP 済・再確認は任意）。
  3. **#3 シャドー**: 3 周 9 ステップで約 63 秒以上（MCP 実測 94.3 秒）→「かっこいい！」（MCP 済・再確認は任意）。
  4. **#4 入場・ロッカー**: 入場を**最後まで**通す（受付 6 秒 → 歩く → エモート → 決めポーズ）。終わりのパネルの**装備 2 択を押して見た目が変わる**。ロッカーの着せ替え。
  5. **#5 安全・スマホ**: 右側「とうほう」の案内と看板、チャットが出ない。**スマホ実機で、バッグ・シャドーのボタンが移動スティック・ジャンプと重ならない**。

## MCP Studio Play（2026-11-18）

- **実施**: Roblox Studio MCP（Play 開始・Client `execute_luau`・`screen_capture`）。詳細は `docs/PLAYTEST_MCP_2026-11-18.md`。
- **OK**: サーバー起動・ロビー UI・バッグ加点（スコア 12）・シャドー 9 周 **94.3 秒**・完了「かっこいい！」・DataStore OFF 警告 1 回のみ。
- **人間承認**: **§8-2** パワーバッグ **クールダウン 0.8 秒**で確定（コード変更なし）。通報は Roblox Report 案内（§8-20）。
- **未**: 入場完走・2 択装備・スマホ実機・`rojo build` CLI。Output に `rbxassetid://203785492` Asset mismatch ×3（要確認）。

## 次にやること

1. **人間**: 入場シーン完走・FR-5.10 2 択・**スマホ実機**（`progress` #4・#5）。MCP で済んだ #1〜3 は再確認任意。
2. **Cursor**: 下の「Cursor レビュー依頼」に従い、`review_feedback/latest.json` に書く。
3. 試遊で数値（近接の距離・クリア点・シャドーの所要時間）を調整する。値は `src/shared/Config.luau`。
4. 音（音の ID は未設定）・保護者看板の文面。**通報**はゲーム内で Roblox Report 案内済み（看板・HUD）。Creator Dashboard 説明は公開前に人間。

## Studio で動かす手順（人間）

1. Rojo 7.x を入れる（`rokit` が無ければ、Rojo の zip を直接ダウンロードして `rojo.exe` を使う）。Studio に Rojo プラグインを入れる。
2. このフォルダ（`anchorage-smash-studio`）で `rojo serve`。
3. Studio で **Baseplate** の新しいプレイスを開き、Rojo プラグインで **Connect**。Baseplate と SpawnLocation はコードが消して作り直す。
4. 保存を試すときは Game Settings → Security → **Enable Studio Access to API Services** を ON（OFF でも遊べるが保存はされない）。
5. **Play（F5）**。サーバーの Output に `[SmashStudio] サーバー起動` が出る。
6. 友だちと入場シーンの並列入場を見るときは Test → Local Server（2 人以上）。

## Play で見る項目（人間）

| # | 見るところ | 期待 |
|---|---|---|
| 1 | スポーン直後 | 北向きで、黄色い受付とリング・バッグが見える。上に「ようこそ…」の帯、黄色いビームがバッグのコーナーへ伸びる。下に 4 つのボタン（シャドー・パワーバッグ・ロッカー・にゅうじょう）。受付のカウンターで E を押すとコーチがやさしく案内する |
| 2 | パワーバッグ | 「パワーバッグ」ボタンでバッグの前へ移る。近づくと「きょうのスコア: 0」とパンチ（+1）・キック（+2）が出る。押すとバッグが揺れ、スコアが増える。0.8 秒はボタンがうすくなり連打しても増えない。最初のこうげきから 60 秒で「おつかれ！」。もういちど／シャドーへ／ロビーへ が同じ大きさ |
| 3 | シャドー | 「シャドー」ボタンでリングへ。黄色いパッドで「はじめる」→ ジャブ → キック → ガードを **3 周（9 ステップ）**。1 ステップは最短 7 秒で、全部で **約 63 秒以上**かかる（60 秒未満で終わったら不具合）。失敗演出なし。終わると「かっこいい！ つぎは パワーバッグへ」 |
| 4 | ロッカー・にゅうじょう | ロッカーで 6 カテゴリ（タブ 2 つ）の着せ替えがすぐ見た目に出る。にゅうじょうは 受付 6 秒 → ガウン・マスクで歩く → エモート → 決めポーズ → 終わりのパネルで **「せんとうそうびに もどす（はじめ）／にゅうじょうそうびの まま」を 1 タップ**で選べて、選んだ見た目になる。スキップ・ロビーへ戻れる |
| 5 | 保存・安全・通報・スマホ | API Services OFF で即入れる（警告 1 行）。チャットは使わない方針。**右側に「とうほう」**→ Roblox Report の 4 ステップ（メール・URL なし）。看板のうらも同じ案内。スマホはバッグ・シャドーボタンが中央寄りでスティックと重ならない |

## Cursor レビュー依頼（C-2）

`harness/HARNESS_CURSOR.md` の 7 観点で、`git diff`（初回は全ファイルが新規）と `docs/SPEC.md` §8・`docs/SAFETY_MATRIX.md` を突き合わせてください。**`passes: true` は書かない。**

特に見てほしい点:

- **SPEC §8 の仮決め**を承認するか差戻すか。とくに ①近接 8 studs（Studio での実測調整）②バッグのセッション開始（最初のこうげき）③SHADOW STUDIO の所要（3 周・最短 63 秒・§8-8）。
- **パリティ**（観点 6）: `Config.BAG` が `SandbagGame.cs` の値（1・2・2.5m≒8・0.8 秒・15°・30°）と一致しているか。
- **サーバー権威**（観点 2）: `BagGame.hit` が点・時刻をクライアントから受け取っていないか。距離・クールダウンの検査。`ShadowStudio.step` の検査。
- **子ども向け文言**（観点 4）: 画面の文字はひらがな中心・カタカナ。**「道場」は使っていない**はず。
- **安全**（観点 1・3）: 課金・外部 URL・自由入力・`HttpService` が無いこと。`SafetyService` と `Main.client` のチャット無効化。
- **憲章**: 失敗してもペナルティ・罵倒なし。バッグは自分のスコアだけで、ランキング・他人の点を出さない。連続日数・「やめたら損」なし。
- **未実装の列挙**（SPEC §8 の 17・19・20・21）を feature_list に id 追加するか。

## 既知の制限・未確認

- **コードは Studio で一度も動かしていない。** 機械の検査（`rojo build`・Luau の解析）も、この環境では実行できなかった。人間が最初に動かして、Output のエラーを貼ってください。
- 音がない（音 ID 未設定）。保護者看板は仮の文面。通報導線・FR-3（スタンプ・日替わり）は未実装。
- **入場の歩行**: サーバーの `Humanoid:MoveTo` で歩かせ、入場中は標準の操作を止める。それでも 1 秒進まなければ、サーバーが位置を少しずつ運ぶ（歩く動きが出ず、すべるように進む）。Studio で最初に確かめる点。
- パンチ・キック・ガードの動きはキャラクターの関節（Motor6D）を一瞬回すだけ。R6 のアバターでは動かない（装備の部品は R6 でも付く）。
- バッグの揺れは「最後に打った人の反対側」へ。複数人が同時に打つと、揺れは重なる（見た目だけ）。
- 入場の並列は「受付 6 秒の間に押した人が最大 4 人」。ひとりで押すと、ひとりで入場する。
- ギアは球・ブロックの部品。Accessory／Layered Clothing ではない。
- 保存は 20 秒ごと・退出時（SetAsync）。バッグの点は保存しない（設計 B-5）。
- 受付コーチは箱と球でできた簡単な姿（神々スタンプ風のキャラクターの 3D 化は未）。

## ログ

### CL-2 2026-11-18 — Cursor レビュー（`review_feedback/latest.json`・`docs/REVIEW_2026-11-18.md`）の差戻し対応

- 担当: Claude Code。`passes` は触っていない（すべて `false`）。**`rojo build`・Studio Play は未実行**（この環境では実行できない。人間が最初に行う）。
- **blocker**
  - **B-1 SHADOW の所要**: `Config.SHADOW` を `ROUNDS=3`・`DEMO_SECONDS=3`・`STEP_GAP_SECONDS=1.5`・新設の `MIN_STEP_SECONDS=7` に。`ShadowStudio.luau` が、早く押しても 1 ステップは 7 秒までは次へ進まない。サーバー側の概算は**最短 9 × 7 ＝ 63 秒**（ふつうは約 63〜70 秒。ゆっくり押す人は 120 秒を超えうる。上限は設けない）。SPEC §8-8 を更新。
  - **B-2 DataStore が使えないときの待ち**: `PlayerData.luau`。`store` が nil、または最初の `GetAsync` が「Studio access」「publish」「403」の失敗なら以後は**リトライなし・即 `defaults()`**（`canSave=false`・警告は 1 回）。それ以外の失敗は最大 3 回・1 秒間隔に短縮。補足: レビューは `store == nil` と書いていたが、Studio の API Services が OFF のときは `GetDataStore` は成功し `GetAsync` が失敗するため、その失敗も即フォールバックにした。
- **major（claude 担当）**
  - **FR-5.10 入場後の装備**: `GearService.setKeepEntrance`（新）・`EntranceShow.finishPlayer`（既定は戦闘装備）・`Main.server.luau`（`keepGear`／`fightGear`）・`EntranceUI.luau`（終わりのパネルに 2 択。1 タップ）。SPEC §8-13 を更新。
  - **バッグ UI モバイル**: `BagUI.luau`。`TouchEnabled` のときは 140×72 のボタンを画面の中央寄り（縦 66%）に置く。同じ重なりがあった `ShadowUI.luau` のボタンも同様に直した（レビュー外・同じ不具合のため）。実機は未確認。
  - **サーバーのクールダウン**: `BagGame.luau` を 0.8 秒厳守に戻した（0.72 をやめた）。クライアントも 0.8 秒。SPEC §8-2 を更新。
- 変更ファイル: `src/shared/Config.luau`・`src/server/PlayerData.luau`・`ShadowStudio.luau`・`BagGame.luau`・`GearService.luau`・`EntranceShow.luau`・`Main.server.luau`・`src/client/BagUI.luau`・`ShadowUI.luau`・`EntranceUI.luau`・`docs/SPEC.md`（§8）・`docs/DESIGN.md`（クールダウンとアクション名の 2 か所だけ。許可範囲外だが、食い違いを避けるため）・`progress.md`。
- 今回やっていない（人間／Cursor）: Studio Play・`rojo build`・FR-4.3 通報導線・FR-3 スタンプ・G1 の正式承認・音声 SE。
- 気をつける点: ①0.8 秒厳守は人間承認済（§8-2 凍結）。②R6 アバターではパンチ・キックの動きが出ない（レビューの minor・未対応）。

### 2026-11-18 — 設計変更（Cluster 体験パリティ）に合わせて再実装

- 担当: Claude Code。人間が「設計を変更したので再実装して」と指示。変更の中身は Obsidian `41_Roblox_ハーネスプロンプト集`（リビジョン 5）・`43_Roblox_Cluster体験パリティ設計`・`42`（Phase 2 へ）・`39` RFP。
- 設計の変更点: MVP が「Cluster の体験の再現（シャドー＋バッグ）」になった。スマブラ型対戦は Phase 2。タイミングゲージ式のミニゲームは廃止。
- `feature_list.json`: 41 の新しい一覧に差し替えた。**`P1-MG-001` は 41 の変更どおり `P1-BAG-001`・`P1-BAG-002`・`P1-SHADOW-001` に置き換わった**（「id の削除禁止」は Cursor 向けの規則で、設計側の変更に従った）。すべて `passes: false`。
- 作り直したもの（変更ファイル）:
  - `src/shared/Config.luau`（数値を SandbagGame.cs パリティに）・`Remotes.luau`（ShadowStep・ShadowEvent を追加）
  - `src/server/WorldBuilder.luau`（受付・リング・バッグ・フォトスポット・ターコイズの壁）・`BagGame.luau`・`ShadowStudio.luau`（新）・`BodyMotion.luau`（新）・`Main.server.luau`・`PlayerData.luau`（ベスト点の保存をやめた）
  - `src/client/BagUI.luau`・`ShadowUI.luau`（新）・`Hud.luau`・`EntranceUI.luau`・`Main.client.luau`
  - `docs/SPEC.md`（§0・§2・FR-2・§6・§8）・`docs/DESIGN.md`（モジュール・Remotes）・`docs/SAFETY_MATRIX.md`
- そのまま残したもの: 入場シーン（EntranceShow）・ロッカー（GearService・LockerUI・LoadoutTypes）・SafetyService・PlayerState・UI。
- feature id: P1-BAG-001・P1-BAG-002・P1-SHADOW-001 を実装（P0-LOBBY-001/002・P0-GEAR-001〜003・P1-ENT-001/002・SAFETY-001 は前回のまま）。
- 検証: 読み返しと、文脈を持たない別のエージェントによるコードの読み合わせのみ。**実行は未。**
- 読み合わせで見つかり、直したもの: ①「パワーバッグ」ボタンで飛んだ先がバッグの「近い」判定の外だった（高さを見ない水平距離に・飛び先を 6 studs に）②結果パネルが別の体験に入っても残る ③ロッカーを開いたまま入場に入るとカメラが競合・装備が戻らない ④クールダウンの許容を 10% に（通信のゆれで正しい打撃を捨てない・SPEC §8-2）⑤`Color3.fromHex` を `fromRGB` に（`#` なしの文字列を受け付けるか未確認だったため）⑥無言で捨てていた要求に一言返す ⑦装備の作り直しを減らす ⑧通知の位置・文言。
- 直していない: バッグの下のボタンが Roblox 標準の左下の操作スティックと重なる可能性（スマホ・要確認）。バッグ UI のボタンはセッション開始で位置が下へ動く（見た目のみ）。

### 2026-11-17（夜）— MVP の実装（人間の指示・G1 前倒し）

- 担当: Claude Code。人間が「土曜に子どもたちへ見せたい。残りのトークンで実装できるところまで」と指示。タイミングゲージ式のミニゲームを含む初版。のちに設計変更で作り直した（上）。
- 読み合わせで見つかり、直したもの: 入場の歩行が止まる恐れ・連打制限の鍵をアクションごとに分ける・入場のあと別の体験を始めるとカメラが残る・リスポーンで入場装備が残る・ロッカーの 4 つ目の色がはみ出す・自動保存ループ中の `dirty` の変更・起動直後のチャット無効化の取りこぼし。

### 2026-11-17 — リポジトリ初期化（ハーネス C-0 相当）

- 担当: Claude Code（人間の依頼で骨格を作成）
- 作ったもの: 設計書 40 の「リポジトリ構成」どおりの骨格。

## G1 承認記録（2026-11-18）

- **署名**: 人間（チャットで「G1 承認」）。Cursor が `docs/`・Vault を同期記録。
- **凍結の正本**: `docs/SPEC.md` **§8 凍結値一覧**（CL-2 反映済み）。§7 に Vault 参照リビジョンを記載。
- **シャドー FR-2A.1**: **案 A 確定**（2026-11-18・「2 案 A」）— ジャブ・キック・ガードを **3 周（計 9 ステップ）**、最短約 63 秒。Obsidian 39 リビジョン 6・43 リビジョン 2。repo の SPEC §2・§3・DESIGN を同期。
- **Play 後にだけ変えてよい**: §8 の #1 近接距離、#6 クリア 30 点、シャドーの `MIN_STEP_SECONDS` / `ROUNDS`（人間が試遊後に判断）。**#2 クールダウン 0.8 秒は凍結済**（2026-11-18）。
- **Play 後の人間署名（追記）**: FR-4.3 通報＝Roblox Report 案内（5）。バッグ CD **0.8 秒厳守**（6）。
- **G1 に含めない（公開前タスク）**: 音声、保護者看板の法務文面、Creator Dashboard 体験説明、Dashboard 年齢・Maturity、G2/G3 の実行証跡（FR-4.3 ゲーム内導線は実装済）。

## G1 チェックリスト

- [x] `docs/SPEC.md` が承認できる粒度（§8 凍結・2026-11-18）
- [x] MVP が Obsidian 43 の Cluster パリティで、SPEC 冒頭に転記されている
- [x] `feature_list.json` に P0 ロビー / P1 バッグ・シャドー / SAFETY の全チケットがあり、すべて `passes: false`
- [x] `docs/SAFETY_MATRIX.md` の判定欄（G1 暫定 PASS・未確認項目は明記）
- [x] `docs/DESIGN.md` に RemoteEvent 一覧と client / server / shared の責務がある（表のみ）
- [x] `docs/PLAYTEST_PLAN.md` を確認済（骨子として G4 前提に採用）
- [x] RFP の FR-5・FR-6 が SPEC に展開されている。**道場**表記なし（コードは確認済み）
- [x] `HANDOFF.md` が `requirements_frozen: true`
