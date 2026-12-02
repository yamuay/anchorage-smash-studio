-- TOWN-010（コーチのランドマーク案内）: 1/13 の新しい街のランドマークと、コーチが話す文の表。
-- サーバー（LandmarkGuideService）は場所を見て id を送るだけで、文はクライアント（LandmarkTalk）がこの表から出す
-- （サーバーから自由な文は来ない）。中身は Claude の案（2026-12-02。出典は docs/proposals/town010_landmark_coach/README.md）。
-- オーナーとコーチが直すときは、この表の文だけを差しかえる。id は変えない。
--
-- name: 板の上に出す名前。story: 1 ページ目（どんな所か・歴史）。naruhodo: 2 ページ目（「なるほど！」の話）。
-- en / en2: 海外の人向けの短い英語（Config.INTL の決まりで、日本語でない人にだけ小さく出す）。
-- at: 場所（街の座標 { x, z } のならび。どれかの円の中に入ったら出す）・r: 円の半径（studs）。
--   場所は src/shared/Town13Town.json（ランドマーク）・Town13Layout.LOTS（区画）・各区画のモジュール（Town13Shrines など）の数字から取った。
--   いくつもの円に入っているときは、r の小さい物（細かい場所）を先に出す。
-- 字は小 5 までの漢字ルール（scripts/check-kids-kanji.py）。地名は全部の字が小 5 までなら漢字、ちがえばひらがな。
-- 会社・お店の名前（商品の名前）は入れない（街の見た目と同じく、ふつうの名前でよぶ）。
-- 1 ページはスマホで 3 行ほど（およそ 75 字まで）。
local LandmarkBook = {}

export type Card = {
	id: string,
	name: string,
	story: string,
	naruhodo: string,
	en: string?,
	en2: string?,
	at: { { number } },
	r: number,
}

LandmarkBook.LIST = {
	-- ---- 博多の側（那珂川の東） ----
	{
		id = "lm_station", name = "博多駅", at = { { -155.4, 90 } }, r = 20,
		story = "博多駅ができたのは1889年。九州で初めての鉄道の駅の一つだよ。今の駅ビルは、九州新かん線が全部つながった2011年にできたんだ。",
		naruhodo = "じつは駅は1963年に、今の場所へ引っこしたよ。今の駅ビルの屋上には、鉄道の神社と、子どもが乗れる小さな電車があるんだ。",
		en = "Hakata Station opened in 1889. Today's building opened in 2011 with the Kyushu Shinkansen.",
		en2 = "The station moved here in 1963. Its roof has a railway shrine and mini trains for kids.",
	},
	{
		id = "lm_canal", name = "運河のまち", at = { { -104.7, 79 } }, r = 18,
		story = "1996年に、工場のあと地にできた大きな商業しせつ。建物の間を、人の手で作った運河が流れているよ。",
		naruhodo = "運河では、音楽に合わせて水がふき上がるショーがあるよ。町の中に「川」を作って、歩くのが楽しくなるようにしたんだ。",
		en = "A big shopping complex built in 1996 on an old factory site, with a man-made canal.",
		en2 = "Fountains dance to music over the canal.",
	},
	{
		id = "lm_yatai", name = "なかすの屋台", at = { { -86.6, 14 }, { -86.6, 46 }, { -86.6, 94 } }, r = 9,
		story = "福岡には、夜だけ出る屋台がおよそ100けん。2013年、福岡市は全国で初めて、屋台のための決まり（条れい）を作ったよ。",
		naruhodo = "屋台は毎日、夕方に道に組み立てて、お店が終わると全部かたづけるよ。1970年代には、400けんより多くあったんだ。",
		en = "About 100 night food stalls. In 2013 Fukuoka made Japan's first city rules for them.",
		en2 = "Stalls are set up every evening and packed away after closing. There were over 400 in the 1970s.",
	},
	{
		id = "lm_kushida", name = "くしだ神社", at = { { -150, 26 } }, r = 18,
		story = "博多の人に「おくしださん」とよばれる神社。757年にできたと伝わるよ。7月の博多ぎおん山かさは、この神社のお祭りなんだ。",
		naruhodo = "山かさは1241年、おぼうさんが台に乗って水をまき、病気をはらったのが始まりと伝わるよ。だから今も、走る山に水をかけるんだ。",
		en = "Kushida Shrine, said to date from 757, holds the Hakata Gion Yamakasa festival.",
		en2 = "Legend says the festival began in 1241 when a monk sprinkled water to drive away illness.",
	},
	{
		id = "lm_sumiyoshi", name = "すみよし神社", at = { { -215.5, 98 } }, r = 10,
		story = "とても古い、海と旅の神さまの神社。今の本でんは1623年に、福岡のとの様がたて直したもので、国の大切な文化ざいだよ。",
		naruhodo = "むかしは、このすぐ前まで海だったよ。船で出かける人が、ここで海の安全をいのったんだ。",
		en = "An ancient shrine to the gods of the sea; the main hall was rebuilt in 1623.",
		en2 = "Long ago the sea came right up to here, and sailors prayed for safe voyages.",
	},
	{
		id = "lm_rakusui", name = "楽水園", at = { { -199, 96.75 } }, r = 7,
		story = "明治時代に、博多の商人が作った別そうの庭。今は、池のある日本の庭と、お茶をいただける場所になっているよ。",
		naruhodo = "庭をかこむ「博多べい」は、むかしの戦で焼けたかわらや石を、土のかべにぬりこんで作ったもの。町のふっこうのしるしなんだ。",
		en = "A garden built in the Meiji era as a Hakata merchant's villa.",
		en2 = "Its 'Hakata walls' reuse tiles and stones burned in old wars.",
	},
	{
		id = "lm_tochoji", name = "東長寺", at = { { -99.5, 140 } }, r = 12,
		story = "806年、空海というおぼうさんが、中国から帰ってきてすぐに開いたお寺だよ。しゅ色の五重のとうが目じるしなんだ。",
		naruhodo = "お寺の中には、木で作ったすわった大仏があるよ。高さはおよそ10.8メートル。木の大仏では、日本でも最大級の大きさだよ。",
		en = "A temple founded in 806 by the monk Kukai, marked by a red five-story pagoda.",
		en2 = "Inside sits a wooden Buddha about 10.8 m tall, one of Japan's largest.",
	},
	{
		id = "lm_redbrick", name = "赤れんがの館", at = { { -93.2, 124 } }, r = 8,
		story = "1909年に、会社の九州の店としてたてられた赤れんがの建物。今は、だれでも入れる文化の館になっているよ。",
		naruhodo = "この建物を考えた人は、東京駅を考えた人と同じ人。赤と白のしまもようが、東京駅とにているんだ。",
		en = "A red-brick building from 1909, now a public cultural hall.",
		en2 = "It was designed by the same architect as Tokyo Station.",
	},
	{
		id = "lm_hakozaki", name = "はこざき宮", at = { { -208, 35 } }, r = 20,
		story = "日本の三大八まん宮の一つといわれる神社。1100年ほど前にできたよ。9月の「放生会」のお祭りには、出店がたくさんならぶよ。",
		naruhodo = "モンゴルの大軍がせめてきたあと、むかしの天のうの字「てき国こうふく」を大きくうつしたがくが、門にかけられたよ。参道は海までまっすぐなんだ。",
		en = "One of Japan's three great Hachiman shrines, about 1,100 years old.",
		en2 = "After the Mongol invasions, a big plaque praying for victory was hung on its gate.",
	},
	{
		id = "lm_airport", name = "福岡空港", at = { { -153, 135 }, { -181.5, 125 } }, r = 18,
		story = "博多駅から地下鉄でおよそ5分。町のまん中にこんなに近い空港は、世界でもめずらしいよ。2025年には2本目の走路ができたんだ。",
		naruhodo = "空港が近いので、飛行機の通り道のまわりでは、高いビルをたてられないよ。だから天神や博多には、高すぎるビルが少ないんだ。",
		en = "Just about 5 minutes by subway from Hakata Station; a second runway opened in 2025.",
		en2 = "Because planes fly low over the city, downtown buildings have height limits.",
	},
	-- ---- ジムのそば・那珂川の西 ----
	{
		id = "lm_fishmarket", name = "ながはまの魚市場", at = { { -48, 18 } }, r = 14,
		story = "ジムのすぐとなりにある、福岡の魚市場。朝早くから、げんかいなだなどでとれた魚が集まって、せりが行われるよ。",
		naruhodo = "ながはまのラーメンのめんが細いのは、いそがしい市場の人を待たせないように、すぐゆであがるようにしたから。「かえ玉」もながはまで生まれたといわれるよ。",
		en = "Fukuoka's fish market, right next to the gym.",
		en2 = "Nagahama ramen has thin noodles so busy market workers could eat fast.",
	},
	{
		id = "lm_porttower", name = "博多港のタワー", at = { { -62, 6 } }, r = 6,
		story = "1964年にできた、高さ100メートルの港のタワー。上の部屋からは、博多の港と町を見わたせるよ。",
		naruhodo = "上の部屋には、お金をはらわずに入れるよ。港を出入りする大きな船を、上から見られるんだ。",
		en = "A 100 m port tower built in 1964.",
		en2 = "Its observation room is free to enter.",
	},
	{
		id = "lm_yanagibashi", name = "やなぎばしの市場", at = { { -60, 59.25 } }, r = 9,
		story = "100年近く前から続く「博多の台所」。魚・野菜・おかずの店が、細い通りにならんでいるよ。",
		naruhodo = "朝早くから、プロの料理人もげんかいなだの魚を買いに来るよ。町の人とプロが、同じ店で買い物をする市場なんだ。",
		en = "'Hakata's kitchen', a market almost 100 years old.",
		en2 = "Professional chefs and local families shop at the same stalls.",
	},
	-- ---- 天神・大濠・城あと ----
	{
		id = "lm_tenjin", name = "天神", at = { { 5, 115 } }, r = 16,
		story = "九州でいちばんにぎやかな町。名前は、学問の神さま「天神さま」をまつるお宮から来ているよ。",
		naruhodo = "1612年ごろ、福岡のとの様が、川のそばのお宮を今の場所へうつしたよ。それで、あたりが「天神町」とよばれるようになったんだ。",
		en = "Kyushu's busiest downtown, named after the shrine of Tenjin, god of learning.",
		en2 = "Around 1612 the lord moved the shrine here, and the area became 'Tenjin-cho'.",
	},
	{
		id = "lm_chikagai", name = "天神の地下街", at = { { -10.3, 110 } }, r = 6,
		story = "1976年にできた、天神の地面の下の大きな通り。長さはおよそ600メートル。雨の日でもぬれずに歩けるよ。",
		naruhodo = "中は、むかしのヨーロッパの町をイメージして作られているよ。石だたみのゆかと、くらめの明かりがその工夫なんだ。",
		en = "An underground street of shops opened in 1976.",
		en2 = "It was designed to look like an old European town.",
	},
	{
		id = "lm_castle", name = "福岡城あと", at = { { 62.5, 140 } }, r = 14,
		story = "1601年から7年ほどかけて、黒田長政というとの様がきずいた城。石がきと、やぐらが今ものこっているよ。",
		naruhodo = "「福岡」という名前は、黒田家のふるさと、今の岡山県の「福岡」から取ったもの。町の名前が、岡山から来ていたんだ。",
		en = "A castle built from 1601 by the lord Kuroda Nagamasa.",
		en2 = "The name 'Fukuoka' came from the Kuroda family's home town in today's Okayama.",
	},
	{
		id = "lm_ohori", name = "おおほり公園", at = { { 130, 103 } }, r = 40,
		story = "福岡城のほりだった入りえを使って作った、大きな池の公園。1929年に開かれたよ。池のまわりは、およそ2キロ。",
		naruhodo = "この公園は、中国の西湖という湖をお手本にしているよ。池の中の島を、橋でつないで歩けるようにしたんだ。",
		en = "A park opened in 1929 around the old castle moat; the pond is about 2 km around.",
		en2 = "It was modeled on West Lake in China, with islands linked by bridges.",
	},
	{
		id = "lm_artmuseum", name = "福岡市美術館", at = { { 205, 175 } }, r = 15,
		story = "1979年にできた美術館。2019年に新しくなったよ。日本と世界の、古い物から新しい物まで作品がそろっているよ。",
		naruhodo = "入口の前には、水玉もようの大きなカボチャの作品があるよ。中には、ダリという画家が同じ題で2まいかいた絵の、大きいほうがあるんだ。",
		en = "An art museum opened in 1979 and renewed in 2019.",
		en2 = "A big polka-dot pumpkin sculpture stands outside; inside is the larger of two versions of a Dali painting.",
	},
	{
		id = "lm_yusentei", name = "ゆうせんてい公園", at = { { 240, 184 } }, r = 15,
		story = "1754年に、福岡のとの様が作った別そう。池のまわりを歩いて楽しむ日本の庭だよ。",
		naruhodo = "大広間にすわって、たたみから庭をながめながら、お茶をいただけるよ。との様と同じながめが楽しめるんだ。",
		en = "A villa garden made by a Fukuoka lord in 1754.",
		en2 = "You can sip tea in the hall and enjoy the lord's view of the garden.",
	},
	-- ---- 百道 ----
	{
		id = "lm_tower", name = "百道のタワー", at = { { 269, 100.9 } }, r = 10,
		story = "高さ234メートル。1989年の大きな博らん会に合わせてできた、海ぞいのタワーとしては日本でいちばん高いタワーだよ。",
		naruhodo = "かべは8000まいほどの鏡のようなガラス。上の部屋（123メートル）まで、階だんなら577だん、エレベーターなら70秒ほどだよ。",
		en = "A 234 m seaside tower built for the 1989 Asia-Pacific Expo.",
		en2 = "About 8,000 mirror-glass panels. The 123 m deck is 577 steps up, or about 70 seconds by elevator.",
	},
	{
		id = "lm_dome", name = "ドーム", at = { { 219, 69 } }, r = 30,
		story = "1993年にできた野球場。日本で初めての、屋根が開くドームだよ。",
		naruhodo = "屋根は3まいに分かれていて、そのうち2まいが回って開くよ。開くのにおよそ20分。屋根の重さは、およそ1万2000トンもあるんだ。",
		en = "A ballpark opened in 1993: Japan's first dome with a roof that opens.",
		en2 = "Two of its three roof panels swing open in about 20 minutes. The roof weighs about 12,000 tons.",
	},
	{
		id = "lm_ezo", name = "ドームのとなりの遊びのビル", at = { { 268.5, 58 } }, r = 12,
		story = "2020年にできた、遊びとエンタメのビル。中には、ゲームや体を動かす遊び場がたくさんあるよ。",
		naruhodo = "屋上には、ビルのはしを歩いたり、つつのすべり台ですべったり、かべを登ったりできる遊びがあるよ。",
		en = "An entertainment building next to the dome, opened in 2020.",
		en2 = "On the roof you can walk the edge, ride a tube slide, or climb a wall.",
	},
	{
		id = "lm_citymuseum", name = "福岡市博物館", at = { { 265.9, 138 } }, r = 16,
		story = "福岡の歴史がわかる博物館。いちばんのたからは、国ほうの「金印」。王さまに送られたしるしだよ。",
		naruhodo = "金印は1784年、しかのしまの田んぼで農民が見つけたよ。一辺わずか2.3センチほどなのに、およそ2000年前の物なんだ。",
		en = "Fukuoka's history museum, home to the national treasure Gold Seal.",
		en2 = "A farmer found the 2.3 cm Gold Seal in 1784; it is about 2,000 years old.",
	},
	{
		id = "lm_beach", name = "ももちのはま", at = { { 232, 10 } }, r = 40,
		story = "1980年代に、海をうめ立てて作ったすなはま。夏は海水浴、ふだんは海ぞいの散歩でにぎわうよ。",
		naruhodo = "およそ750年前、このあたりの「百道原」で、さむらいがモンゴルの大軍と戦ったよ。近くには、戦いの2年後に作った石のかべがのこっているんだ。",
		en = "A man-made beach built in the 1980s.",
		en2 = "About 750 years ago, samurai fought the Mongol army on this shore.",
	},
	{
		id = "lm_uminaka", name = "海の中道", at = { { 200, -7 }, { 232, -7 }, { 264, -7 } }, r = 6,
		story = "海の向こうに細長く見えるのが海の中道。九州と、しかのしまをつなぐ、およそ8キロのすなの道だよ。水族館もあるよ。",
		naruhodo = "このすなの道は、波と風が運んだすなが、長い時間をかけてつもってできたもの。人が作った道ではないんだ。",
		en = "Across the bay: Uminonakamichi, an 8 km sand bar to Shikanoshima, with an aquarium.",
		en2 = "Waves and wind piled up the sand over a very long time.",
	},
	-- ---- 太宰府・宝満山・春日 ----
	{
		id = "lm_tenmangu", name = "だざいふ天満宮", at = { { 20, 205 } }, r = 22,
		story = "学問の神さま、すがわらの道真をまつる神社。道真のおはかの上にたてられたよ。受験の前に、たくさんの人がおまいりに来るんだ。",
		naruhodo = "道真のなきがらを運ぶ牛車の牛が、とちゅうで動かなくなったので、そこにおはかを作ったと伝わるよ。だから牛の像がたくさんあるんだ。",
		en = "The shrine of Sugawara no Michizane, god of learning, built over his grave.",
		en2 = "Legend says the ox carrying his body stopped here, so there are many ox statues.",
	},
	{
		id = "lm_kamado_ge", name = "かまど神社（下宮）", at = { { 50.6, 206 } }, r = 9,
		story = "ほうまんざんのふもとにある神社。むかしのだざいふの役所を、北東の悪い方角から守るために、山でお祭りをしたのが始まりと伝わるよ。",
		naruhodo = "ほうまんざんは、むかし「かまど山」とよばれていたよ。山にかかる雲が、かまどからのぼるけむりのように見えたから、という説があるんだ。",
		en = "A shrine at the foot of Mt. Homan, said to guard the old government office.",
		en2 = "It was once called 'Kamado-yama'; one theory says its clouds looked like smoke from a stove.",
	},
	{
		id = "lm_homan", name = "ほうまんざん", at = { { 100, 224 } }, r = 42,
		story = "高さ829メートル。むかしから、山ぶしが修行をした山だよ。今も多くの人が、石だんを登ってちょう上をめざすんだ。",
		naruhodo = "むかしは山の中に、山ぶしがとまる「ぼう」が370もあったといわれるよ。山全体が、修行の町のようだったんだ。",
		en = "Mt. Homan, 829 m, where mountain monks once trained.",
		en2 = "Once there were said to be 370 lodgings for monks on the mountain.",
	},
	{
		id = "lm_kamado_jo", name = "かまど神社（上宮）", at = { { 100, 224 } }, r = 7,
		story = "ほうまんざんのちょう上の、大きな岩の上にある神社。ここまで登ってきた人だけが、おまいりできるよ。",
		naruhodo = "上宮は683年、おぼうさんがこの山で女神のすがたを見たことから始まったと伝わるよ。晴れた日は、遠くの海まで見えるんだ。",
		en = "The upper shrine on the summit rock of Mt. Homan.",
		en2 = "Said to have begun in 683 when a monk saw a goddess here.",
	},
	{
		id = "lm_kasuga", name = "春日神社", at = { { -59, 180 }, { -59, 235 } }, r = 18,
		story = "春日市にある古い神社。春日市という町の名前も、この神社から来ているよ。",
		naruhodo = "1月14日の夜の「むこおし」では、前の年に結こんした男の人たちが、冷たい池に飛びこんでおし合うよ。国の大切な文化ざいなんだ。",
		en = "An old shrine that gave Kasuga City its name.",
		en2 = "On January 14, newly married men jump into a cold pond and push each other: a national cultural property.",
	},
	-- ---- 糸島 ----
	{
		id = "lm_futami", name = "ふたみがうら", at = { { 300, -4 } }, r = 14,
		story = "海の中に二つの岩がならび、大きなしめなわでつながれているよ。手前には、白い鳥居が立っているんだ。",
		naruhodo = "夏のころ、二つの岩の間に夕日がしずむよ。しめなわは長さおよそ30メートル。毎年、みんなでかけかえるんだ。",
		en = "Two sacred rocks in the sea joined by a huge rope, with a white torii.",
		en2 = "In summer the sun sets between the rocks; the 30 m rope is replaced every year.",
	},
	{
		id = "lm_keya", name = "けやの大門", at = { { 326, 0 } }, r = 12,
		story = "海にむかって口を開けた、大きなほらあな。六角形の柱のような岩が、たくさんならんでいるよ。国の天然記念物なんだ。",
		naruhodo = "この柱の形は、火山のマグマが冷えて固まるときに、ちぢんでわれてできたもの。自然がつくった形なんだ。",
		en = "A huge sea cave of hexagonal rock columns, a natural monument.",
		en2 = "The columns formed as volcanic lava cooled and cracked.",
	},
	{
		id = "lm_shiraito", name = "白糸のたき", at = { { 330, 190 } }, r = 14,
		story = "山の中にある、高さ24メートルのたき。白い糸のように水が落ちるので、この名前がついたよ。",
		naruhodo = "夏は、すずしいたきのそばで「そうめん流し」が楽しめるよ。あじさいの花の名所でもあるんだ。",
		en = "A 24 m waterfall that falls like white threads.",
		en2 = "In summer people enjoy flowing noodles beside the falls.",
	},
	-- ---- 宗像・福津 ----
	{
		id = "lm_munakata", name = "むなかた大社", at = { { -262, 175 } }, r = 18,
		story = "海の神さまの3人の女神をまつる神社。陸と大島と、遠い海の沖ノ島に、それぞれお宮があるよ。2017年に世界いさんになったよ。",
		naruhodo = "沖ノ島からは、むかしのおそなえ物がおよそ8万点も見つかったよ。それで「海の正倉院」とよばれているんだ。",
		en = "A shrine to three sea goddesses, part of a World Heritage site since 2017.",
		en2 = "About 80,000 ancient offerings were found on Okinoshima island.",
	},
	{
		id = "lm_miyajidake", name = "みやじだけ神社", at = { { -262, 10 } }, r = 18,
		story = "長い石だんの上にある神社。重さおよそ3トンの大しめなわ・大だいこ・大すずの、三つの「日本一」があるといわれているよ。",
		naruhodo = "2月と10月の数日だけ、夕日が参道の先の海に、まっすぐしずむよ。光が一本の道のように見えるので「光の道」とよばれるんだ。",
		en = "A shrine atop long stone steps, with a giant rope, drum and bell.",
		en2 = "A few days in February and October, the sunset lines up with the path: the 'Road of Light'.",
	},
}

local byId: { [string]: Card } = {}
for _, card in ipairs(LandmarkBook.LIST) do
	if byId[card.id] then
		warn("[LandmarkBook] id が重なっている: " .. card.id)
	end
	byId[card.id] = card
end

function LandmarkBook.get(id: any): Card?
	return type(id) == "string" and byId[id] or nil
end

return LandmarkBook
