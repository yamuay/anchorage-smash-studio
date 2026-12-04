# TOWN-010 コーチのランドマーク案内（2026-12-02）

オーナー 2026-12-02 17:25 JST「各ランドマークに近づいたら、コーチからランドマークを詳しく説明をするようにして。福岡のランドマークをもっと深く知れるように。歴史も含めて、なるほど、と思えるエピソードを添えてください。」

設計 `docs/phase2/FUKUOKA_MUAYTHAI_DESIGN.md` 4-5（街のものしり看板・あとまわしの候補）を、看板ではなく「近づくとコーチが話す」形で作った。

## しくみ

| 場所 | 役目 |
|---|---|
| `src/shared/LandmarkBook.luau` | 35 か所のランドマークの名前・場所（街の座標の円）・話（1 ページ目 = 歴史、2 ページ目 = なるほど）・短い英語 |
| `src/server/LandmarkGuideService.luau` | 1 秒ごとに、街にいる人の位置を見る。円の中に 2 回続けていたら id だけを送る（Remotes.Ui "landmark"）。1 回の遊びで同じ所は 1 回だけ、1 人に 25 秒に 1 つまで。試合中・街のモンコン中は出さない |
| `src/client/LandmarkTalk.luau` | 画面の上のまん中の板。「コーチ：〇〇」→「なるほど！」の 2 ページ。「つぎへ」「とじる」、さわらなければ 11 秒で進む |
| `Config.LANDMARK_GUIDE` | ENABLED・間かく・秒・ボタンの字 |

- 保存・ごほうび・クイズ・数えること・新しい Remote はない。サーバーから自由な文は送らない。
- `Town13Layout.ENABLED = false`（古い街）のときは何もしない。
- コーチのひとこと（LoreLine）とは同じ所に重ならないように、話が出ているあいだはひとことを出さない。
- 円がいくつも重なる所（宝満山と山頂の上宮、浜と海の中道、博多港のタワーと魚市場、天神と地下街）は、円の小さい物を先に出す。

## 事実の確かめ（2026-12-02）

文は Claude が書き、2 つの手分けで 1 つずつ公式サイト・市や県のサイト・Wikipedia などで確かめた。
確かめられなかった数字・説は文から外した（例: 博多駅の移転距離 600 m、東長寺の五重塔の年、柳橋の市場の始まりの年と舟の話、筥崎宮の 923 年、宮地嶽神社の石段の数、太鼓橋の意味）。

| id | 主な事実 | 出典 |
|---|---|---|
| lm_station | 1889 開業・1963 移転・2011 駅ビル・屋上の鉄道神社とミニ電車 | city.fukuoka.lg.jp（博多区 陸海空 博多駅）・crossroadfukuoka.jp/spot/11835 |
| lm_canal | 1996 年、鐘紡の工場あと地 | city.fukuoka.lg.jp（キャナルシティ博多） |
| lm_yatai | 約 100 軒・2013 年に全国初の屋台の条例・1970 年代は 400 軒以上 | city.fukuoka.lg.jp/keizai/yatai/charm/yataiQA.html |
| lm_kushida | 757 年と伝わる・1241 年 聖一国師の水まき | 櫛田神社の由緒（一般の資料） |
| lm_sumiyoshi | 本殿 1623 年 黒田長政・重要文化財・前は海 | tabi-mag.jp/fu0165 |
| lm_rakusui | 明治の博多の商人の別荘・博多塀 | crossroadfukuoka.jp/spot/10009 |
| lm_tochoji | 806 年 空海・木造の大仏 10.8 m（日本最大級） | city.fukuoka.lg.jp（東長寺） |
| lm_redbrick | 1909 年・東京駅と同じ設計者（辰野金吾） | 一般の資料（要の点のみ） |
| lm_hakozaki | 約 1100 年前・「敵国降伏」は醍醐天皇の字を写したもの | tabi-mag.jp/fu0358 |
| lm_airport | 地下鉄 約 5 分・高さの制限・2025 年 2 本目の滑走路 | ja.wikipedia.org/wiki/福岡空港 |
| lm_fishmarket | 細い麺は市場の人を待たせないため・替え玉は長浜で生まれたといわれる | tabi-mag.jp/fu0363 |
| lm_porttower | 1964 年・100 m・展望室は無料 | 一般の資料 |
| lm_yanagibashi | 100 年近く・プロも買いに来る | city.fukuoka.lg.jp/ucf/ufc-practical-example_10.html |
| lm_tenjin / lm_chikagai | 水鏡天満宮を 1612 年に移す・地下街 1976 年・約 600 m・19 世紀ヨーロッパふう | gltjp.com/ja/directory/item/13975 |
| lm_castle | 1601 年から 7 年・名前は備前国福岡（岡山県） | 一般の資料 |
| lm_ohori | 1929 年・西湖がお手本・約 2 km | 一般の資料 |
| lm_artmuseum | 1979 年・2019 年リニューアル・草間彌生の南瓜・ダリの絵（2 枚のうち大きいほう） | shift.jp.org・marquette.edu |
| lm_yusentei | 1754 年 黒田継高の別荘 | crossroadfukuoka.jp/spot/12433 |
| lm_tower | 234 m・1989 年・約 8000 枚・展望室 123 m・階段 577 段・70 秒 | ja.wikipedia.org/wiki/福岡タワー |
| lm_dome | 1993 年・日本初の開く屋根・3 枚のうち 2 枚が回る・約 20 分・約 1 万 2000 t | ja.wikipedia.org/wiki/福岡ドーム |
| lm_ezo | 2020 年・屋上の 3 つの遊び | crossroadfukuoka.jp/spot/12066 |
| lm_citymuseum | 金印 1784 年 志賀島の田んぼ・一辺約 2.35 cm・西暦 57 年 | ja.wikipedia.org/wiki/漢委奴国王印 |
| lm_beach | 1274 年 百道原の戦い・防塁は 1276 年 | tabi-mag.jp/fu0269 |
| lm_uminaka | 約 8 km の砂州・水族館 | ja.wikipedia.org/wiki/海の中道 |
| lm_tenmangu | 道真の墓の上・牛が動かなくなった伝え | ja.wikipedia.org/wiki/太宰府天満宮 |
| lm_kamado_ge / lm_kamado_jo | 鬼門を守る・上宮は 683 年 心蓮の伝え・竈門山の名の説 | crossroadfukuoka.jp/spot/10326・ja.wikipedia.org/wiki/宝満山 |
| lm_homan | 829 m・修験の山・坊が 370 あったといわれる | ja.wikipedia.org/wiki/宝満山 |
| lm_kasuga | 春日市の名のもと・1 月 14 日の婿押し（国の重要無形民俗文化財） | ja.wikipedia.org/wiki/春日神社_(春日市) |
| lm_futami | しめ縄 約 30 m・毎年 4 月末〜5 月に張り替え・夏至のころの夕日 | crossroadfukuoka.jp/event/11217 |
| lm_keya | 玄武岩の柱状節理の洞窟・国の天然記念物 | ja.wikipedia.org/wiki/芥屋の大門 |
| lm_shiraito | 落差 24 m・そうめん流し・アジサイ | crossroadfukuoka.jp/spot/10063 |
| lm_munakata | 三宮・沖ノ島 約 8 万点・2017 年 世界遺産 | ja.wikipedia.org/wiki/宗像大社 |
| lm_miyajidake | 光の道（2 月・10 月）・約 3 t の大しめ縄・大太鼓・大鈴 | crossroadfukuoka.jp/feature/miyajidake |

## まだのこと

- Studio Play とスマホ（エミュレーター）で、板の読みやすさと、各ランドマークの円の大きさを確かめる（NOT RUN）。
- 文の中身はオーナーとコーチの確認待ち（`LandmarkBook` の文だけを直せばよい）。

## 3 ページ目「キックボクシングで例えると」と文字 1.5 倍（2026-12-04）

- オーナー 2026-12-04「文字が小さいのでいまの1.5倍にして。なるほど、のあとにキックボクシングで例えると、を追加するようにして」。
- `LandmarkBook` の 35 か所に `kick`（3 ページ目の文・63 字まで）と `en3`（短い英語）を足した。ランドマークの事実（1・2 ページ目に書いたこと）に、キックボクシングの基本（構え・ガード・ストレート・ローキック・こしの回転・ラウンドの間の休み・ミット打ち・なわとびなど）を重ねたたとえで、新しい歴史の事実は入れていない。
- 文はオーナーとコーチの確認待ち（キックボクシングの言い方・ジムの教え方に合っているか）。
- 文字の大きさは `Config.LANDMARK_GUIDE.TEXT_SCALE = 1.5`。板の中の文の入り方は同じまま、UIScale で板ごと 1.5 倍にする。幅の上限は画面の横幅の 0.63、画面の横幅 −20 からははみ出さない。

## 板を画面の左がわに縦長に（2026-12-04）

- オーナー 2026-12-04「ランドマーク説明のメッセージボックスは画面左側に縦長に配置するようにして」。
- 中身は 184×212 で作り（上から 顔と題 2 行・ボタンの行・本文・英語）、UIScale で画面に合わせる（短い辺 400 で 1 倍・最大 2.2 倍 × TEXT_SCALE 1.5）。画面の高さ（上 64・下 10）と横幅の 30% からははみ出さない。
- 「パシャ」はボタンの行の左に置いたので、3 ページ目でも出す（#251 で 3 ページ目だけ消していたのをもどした）。
- スマホでは板の下のほうが動くスティックの場所と重なる。板はタッチを止めないのでスティックは使えるが、見え方は実機で確かめる。
