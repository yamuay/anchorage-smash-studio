# progress — セッション記録

> セッションが切れても続きから進められるように、1 セッションごとに追記する（新しいものを上に）。
> 実装セッションの書式: **id・変更ファイル・人間が Studio Play で見る 5 項目**。`passes` は人間の Play 確認後だけ。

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
