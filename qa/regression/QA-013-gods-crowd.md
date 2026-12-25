# QA-013 小さい神さま 500 体が仲間になって、いっしょに戦う

> 確認の台本（[決まり](README.md)）。**下書き: まだ 1 回も回していない。** はじめて回したときに、手順と合格の条件を実際の画面に合わせて直す。

- **もとの作業 ID:** GODS-CROWD-001
- **確かめること（ゴール）:** 街に小さい神さま 500 体が出て、技を当てると仲間になって ついて来て、大はにわ・大きな神さまと戦う。500 体でもスマホで重くならない。
- **前の準備:** 作業ブランチで `rojo build` が成功している。Play の前に、保存先とテスト用アカウントの条件（`docs/PUBLISH_CHECKLIST.md`）を確かめる。Ryota さんの 1 人 Studio Play の許可（2026-11-30「なんどでも遊んでよいです」）を使うときは、その言葉を記録に書く。`Config.GODS_CROWD.ENABLED` が true。
- **道具:** AI（Studio MCP・デバイスのエミュレーター）

## 手順

1. Play を始め、`Workspace` の属性 `CrowdState` が `"done"` になるまで待つ（上限 700 秒。180 秒をこえたら、その時の `CrowdState` を記録して待ちつづける。置くのにかかった秒は属性 `CrowdPlaceSeconds`、待ちもふくめた秒は `CrowdStartSeconds`）。`CrowdState` の意味: `"waiting"` = 街の当たりができるのを待っている（焼いた当たりならすぐ・焼いていなければ約 40 秒）／`"waitingColliders"` = 90 秒すぎても当たりができない／`"failedColliders"` = 600 秒待っても当たりができないので置かなかった（FAIL）／`"placing"` = 置いている／`"done"` = 500 体ぜんぶ置けた／`"partial"` = 足りない（FAIL・`CrowdTotal` を記録）／`"noTown"` = 街の広さが分からない（FAIL）。焼いた当たりの place と、当たりをその場で作る place の両方で 1 回ずつ見る。サーバーで `require(game.ServerScriptService.Server.TownMinisService).debugState()` を読み、`total` と `wild` を記録する。コンソールの `[TownMinisService]` の行を記録する。
2. 街で、いちばん近いむれ（`Workspace.TownMinis` の属性 `P`）まで行き、1 倍でパンチ、13 倍でキックを当てる。属性 `O` が自分の UserId になった数と、左上の「仲間 ○体」を記録し、画面を撮る（飛んで来る所・ついて来る所）。
3. 街のモンコンを着けた 13 倍で、大きな神さまから 300 studs ほどの所に立つ。自分の属性 `CrowdFoe` が入り、その相手（`Workspace.TownGiants`）の `Hp` が自分で打たなくてもへることを記録し、画面を撮る。
4. 重さ: サーバーで `TownMinisService._give(player, 500)` を呼び、500 体を仲間にして 60 秒 走り回る。サーバーの 1 こまの p95 と、エミュレーター（iPhone・Galaxy A06 の横向き）でクライアントの 1 こまの p95 を、仲間 0 体のときとくらべて記録する。
4b. 歩き回り（GODS-CROWD-002）: 仲間でない むれの近くで 30 秒見る。歩いては止まること・建物や高架の中へ入らないこと・はねながら歩くことを画面で撮る。サーバーで、属性 `W1` を持つ `Workspace.TownMinis` の子の数（歩き先のある子）を記録する。技を当てた子が、あお向けにたおれ、起き上がって 1 回転してから走って来ることを撮る（神さまの形と光の玉の両方）。
4c. ばらばらの動き（GODS-CROWD-003）: 仲間 20 体ほどで、止まって 20 秒見る。神さまの形の子が それぞれちがう時に ちがう所へ歩いては止まること（同じ形のまま動かない・全員が同じ時に動くのは FAIL）を、2 秒ごとの画面か 場所の記録で残す。つぎに大きな神さまに近づき、仲間が ばらばらに走り出し（全員が同じ時に同じ形で走らない）、着いてから相手のまわりを回り、ときどき とびかかることを撮る。`CrowdFoe` が一瞬消えた時に、仲間が子の所へもどって また走る（行ったり来たり）が起きないことを見る。相手の HP のへり方は手順 3 と同じ（見た目だけの変更のため）。
5. ジムへもどって 10 秒待つ。「仲間 ○体」が消え、`debugState().wild` が 1 の数にもどることを見る。Play を止める。

## 合格の条件

- `total` が 500（置けなかった数の warn が出ていない）。扉の前 450 studs に 1 体もいない。建物の中・水の上にいない（3 か所のむれを画面で見る）。
- 技が当たった子だけが仲間になる。「仲間 ○体」の数が属性 `O` の数と同じ。
- 相手の HP が、1 秒に 仲間の数 × 0.1（上限 25）ほどへる。人（ほかの子）の HP はへらない。
- 仲間 500 体で、サーバーの p95 が仲間 0 体のときより 3 ms より大きく悪くならない。クライアントの p95 が A06 の表示で 33 ms（30 こま／秒）をこえない。
- コンソールに error が 0 行。

## AI では確かめられないこと（NOT RUN として残す）

- 仲間がふえるのが楽しいか・はじめての「光るビル」の体験のじゃまにならないか（人）。2 人以上（ほかの子の仲間が見える・取り合いにならない）。スマホ実機の重さ。

## 記録

| 日付 | 版／SHA | 結果（PASS / FAIL / NOT RUN） | 証拠 | 回した役 |
|---|---|---|---|---|
| 2026-12-24 | 71d6f56 | **FAIL** 手順 1: クライアントが毎こま error（`TownMinis:95` L.HEIGHT が nil）で神さまの形が出ない。置いた 500 体のうち約 100 体が建物の当たりの中（72 体）・高架や駅の屋根の下（29 体）。直しは cf49aba | コンソール・上からのレイと体の箱の数え・C:/tmp/gods-crowd-20261224/s1-00-before-fix-mini12-in-building-area.jpg | AI（Studio MCP・1 人 Play・Ryota さんの許可「なんどでも遊んでよいです」・アカウント yamuay2026・保存なし） |
| 2026-12-24 | cf49aba | **PASS** 手順 1: total 500・wild 500・CrowdTotal 500・`[TownMinisService]` の warn なし・扉から最短 468 studs（450 より内に 0）・真上に当たりのある物 0・体の高さの箱の重なり 0・水の上 0。※ execute_luau の require は別の写しなので、Play 中に入れた Script から本物のモジュールを呼んだ | コンソール・C:/tmp/gods-crowd-20261224/s2-01-group-before.jpg | AI（同上） |
| 2026-12-24 | cf49aba | **PASS** 手順 2: 1 倍のジャブで 1 体（属性 O = 1・「仲間 1体」・「小さい神さまが仲間になった！」）、13 倍の前げりで 7 体のむれ全部（O = 7・「仲間 7体」）。飛んで来る瞬間の画面は撮れていない（NOT RUN） | C:/tmp/gods-crowd-20261224/s2-02-joined-1x.jpg・s2-03-joined-13x.jpg | AI（同上） |
| 2026-12-24 | cf49aba | **PASS** 手順 3: 街のモンコン・13 倍で CrowdFoe = Giant_31（土はにわ）。自分で打たずに 7.7 秒で HP 119 → 114（1 秒 0.65・ねらい 7 × 0.1 = 0.7）。ほかの子の HP は 1 人のため NOT RUN | C:/tmp/gods-crowd-20261224/s3-01-crowd-fight.jpg | AI（同上） |
| 2026-12-24 | cf49aba | **PASS** 手順 4（60 秒ずつ・13 倍で走り回る・Stats.HeartbeatTimeMs）: サーバー p95 は 仲間 0 → 500 で PC 0.253 → 0.357／0.475 ms・A06 0.181 → 0.190 ms・iPhone 0.259 → 0.315 ms（+3 ms の基準より下）。クライアント 1 こまの p95: **Galaxy A06 横 19.77 → 19.94 ms**（14 体＋光 96）・iPhone 16 横 20.23 → 26.77 ms（33 ms より下）。LOOK の FULL・SHOW は下げていない。**PC（36 体＋光 224・1192×510）は 19.99 → 33.15 ms、2 回目 54.64 ms（37 fps）とゆれが大きい**。同じ所で仲間の絵を出す／消すを交互に 10 秒ずつ 3 回: 出す 81.6・19.9・33.9 ms／消す 69.6・20.0・20.1 ms、TownMinis の毎こまの Lua は 1.8 ms（p95 2.8 ms）。ウェーブ・ラッシュも同じ時に動いていたので、PC の差は仲間だけのせいと決められない | C:/tmp/gods-crowd-20261224/s4-01-pc-500-following.jpg・s4-02-a06-500.jpg・s4-03-a06-500b.jpg・s4-04-iphone16-500.jpg | AI（同上・Studio のエミュレーター。実機ではない） |
| 2026-12-24 | cf49aba | **PASS** 手順 5: 13 倍から 1 倍にしてホール（扉の前の床）へ。6 秒で CrowdCount なし・wild 500 にもどる・「仲間 ○体」は見えない・「仲間の神さまは、もとの所へ帰ったよ」が出た。13 倍のままホールへ PivotTo すると街の中にもどされ、帰らない（これは体が入らないため） | コンソール | AI（同上） |
| 2026-12-24 | cf49aba | コンソールの error: ゲームの物は 0 行（203785492 の ContentId の警告はコードの外・前からある）。**Codex A1 は FAIL**（P1 3・P2 4・`review_feedback/GODS-CROWD-001_A1_codex.md`）で未対応。2 人以上・スマホ実機・楽しいか・光るビルの体験のじゃまにならないか（人）は NOT RUN | `review_feedback/GODS-CROWD-001_A1_codex.md` | AI（同上） |
| 2026-12-24 | 817a304 | **PASS** 手順 1（焼いた当たりの place）: CrowdState は Play 直後に `done`・CrowdTotal 500・`Workspace.TownMinis` 500 個・CrowdPlaceSeconds 0.6・CrowdStartSeconds 5.6・CollideSeconds 0.09。この機能の error 0 行。公開用の保存のため 1 分で止めた | Studio MCP の 1 人 Play（Ryota さん 2026-11-30「なんどでも遊んでよいです」）・保存なし | Claude |
| 2026-12-24 | 045a91b | **PASS** 手順 1（焼いた当たりの place）: `done`・CrowdTotal 500・debugState total 500・wild 500・CrowdPlaceSeconds 0.6・CrowdStartSeconds 5.6。当たりをその場で作る place の回と 3 か所のむれの画面は NOT RUN | 同上 | Claude |
| 2026-12-24 | 045a91b | **PASS** 手順 2: FightReady にして 1 倍のジャブで 1 体（属性 O = 1・「仲間 1体」）、13 倍の前げりで 2 体ふえて 3 体（「仲間 3体」）。HUD と属性 O の数は同じ | C:/tmp/gods-crowd-20261224/045a91b_kick13_recruit.jpg | Claude |
| 2026-12-24 | 045a91b | **PASS** 手順 3: 13 倍・仲間 500 体で CrowdFoe が入り、自分で打たずに Giant_32（HP 21 → 0）を倒し、つぎの Giant_15 が 5 秒で HP 113 → 14（1 秒 約 20〜25・上限 25 の中）。はじめの約 3 秒は着くまで HP が変わらない。自分の HP は 100 のまま | C:/tmp/gods-crowd-20261224/045a91b_crowd_fight.jpg | Claude |
| 2026-12-24 | 045a91b | **PASS** 手順 4（60 秒ずつ・1 倍で走り回る）: サーバー p95（Stats.HeartbeatTimeMs）は 仲間 0 → 500 で 0.169 → 0.180 ms。クライアントの 1 こまの p95 は A06 横 19.62 → 19.54（走りながら 19.94・最大 22.5）ms、iPhone 16 横 19.94 → 20.01（最大 29.8〜30.7）ms。どれも 33 ms の中。エミュレーターなので実機の重さは NOT RUN | C:/tmp/gods-crowd-20261224/045a91b_a06_500.jpg・045a91b_iphone_500.jpg | Claude |
| 2026-12-24 | 045a91b | **PASS** 手順 5: ホール (28,4,830) へ行き、6 秒で CrowdCount なし・debugState wild 500 にもどった。コンソールの error はゲームの物 0 行（203785492 の ContentId の行は前からある）。2 人以上と実機は NOT RUN | 同上 | Claude |
| 2026-12-24 | ae75b17 | **PASS** 手順 1（焼いた当たりの place）: CrowdState は Play 直後に `done`・CrowdTotal 500・debugState total 500・wild 500・CrowdPlaceSeconds 1.0・CrowdStartSeconds 6.0。属性 `W1` を持つ子 496（W2 489・W3 479）・家から歩き先は 18.0〜39.9 studs（中央 28.9） | Studio MCP の 1 人 Play（Ryota さん 2026-11-30「なんどでも遊んでよいです」）・保存なし | Claude |
| 2026-12-24 | ae75b17 | **PASS** 手順 4b: 自分から 150 studs 内の神さまの形 13 体を 30 秒（2 秒ごと）見て、12 体が歩いた（歩いた区間 118・止まった区間 77）。家と歩き先の線 1464 本のうち、高さ 6 studs でかべに当たる線は 0（高さ 2・4 では、大きな地面の当たりと高さ 4.2 の細い板に 9 本当たる＝段差の上をはねて歩く）。歩き先の真上 200 studs 内に屋根 0。ジャブを当てた子は 約 9 studs 押され、あお向け（たおれ 89〜94 度）で 約 0.65 秒ねて、12 studs はね上がりながら回って起き上がり、走って来た（属性 O・「仲間 1体」）。止まって見た 5 秒では、形が 8 studs 以上 1 コマで飛ぶことは 0 | C:/tmp/gods-crowd2-20261224/down_emote.mp4・down_emote_tiles.jpg・ae75b17_wander_t0.jpg | Claude |
| 2026-12-24 | ae75b17 | **PASS** 手順 2: 1 倍のジャブで 1 体（たおれて起き上がってから仲間に）、13 倍の前げりで 7 体（「仲間 7体」＝属性 O の数） | 同上 | Claude |
| 2026-12-24 | ae75b17 | **PASS** 手順 3: 13 倍・FightReady・仲間 500 体で CrowdFoe = Giant_31。自分で打たずに 4 秒で HP 160 → 98。とちゅうで CrowdFoe が 1 秒ずつ nil になり、さいごは Giant_2 に変わった（相手が はなれたため・要観察） | C:/tmp/gods-crowd2-20261224/ae75b17_crowd_fight.jpg | Claude |
| 2026-12-24 | ae75b17 | **PASS** 手順 4（60 秒ずつ・1 倍で走り回る）: サーバー p95 は 0 → 500 で 0.191 → 0.170（iPhone 中は 0.315）ms。クライアント p95 は A06 横 19.86 → 19.96（最大 44.6）ms、iPhone 16 横 19.65 → 20.01（最大 29.9）ms。33 ms の中。実機は NOT RUN | C:/tmp/gods-crowd2-20261224/ae75b17_a06_500.jpg | Claude |
| 2026-12-24 | ae75b17 | **PASS** 手順 5: 13 倍から 1 倍にしてホールへ。6 秒で CrowdCount なし・wild 500。コンソールの error はゲームの物 0 行。当たりをその場で作る place・2 人以上・実機は NOT RUN | 同上 | Claude |
| 2026-12-24 | 7138d5e | **PASS** 手順 1（焼いた当たりの place）: `done`・CrowdTotal 500・CrowdPlaceSeconds 0.9・CrowdStartSeconds 5.9。属性 `W1` を持つ子 496（W2 488・W3 478） | Studio MCP の 1 人 Play（Ryota さん 2026-11-30「なんどでも遊んでよいです」）・保存なし | Claude |
| 2026-12-24 | 7138d5e | **PASS** 手順 4b: 家と歩き先の線 1462 本を高さ 1.5・2・3・4・4.5・6 studs で調べ、かべに当たる線は どの高さでも 0（ae75b17 では高さ 2〜4 で 9 本）。近くの 13 体のうち 12 体が 30 秒で歩いては止まった（歩いた区間 122・止まった区間 73）。たおれる動きと 2・3・4・5 は ae75b17 の結果のまま（このコミットは置く所のサーバーの確かめだけを変えた）。コンソールの error はゲームの物 0 行 | 同上 | Claude |
