-- TOWN-010（コーチのランドマーク案内）: 1/13 の新しい街のランドマークと、コーチが話す文の表。
-- サーバー（LandmarkGuideService）は場所を見て id を送るだけで、文はクライアント（LandmarkTalk）がこの表から出す
-- （サーバーから自由な文は来ない）。中身は Claude の案（2026-12-02。出典は docs/proposals/town010_landmark_coach/README.md）。
-- オーナーとコーチが直すときは、この表の文だけを差しかえる。id は変えない。
--
-- name: 板の上に出す名前。story: 1 ページ目（どんな所か・歴史）。naruhodo: 2 ページ目（「なるほど！」の話）。
-- kick: 3 ページ目「キックボクシングで例えると」（オーナー 2026-12-04「なるほど、のあとにキックボクシングで例えると、を追加するようにして」）。
-- en / en2 / en3: 海外の人向けの短い英語（Config.INTL の決まりで、日本語でない人にだけ小さく出す）。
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
	naruhodo: string?,
	en: string?,
	en2: string?,
	kick: string?,
	en3: string?,
	at: { { number } },
	r: number,
}

LandmarkBook.LIST = {
	-- ---- 博多の側（那珂川の東） ----
	{
		id = "lm_station", name = "博多駅", at = { { -155.4, 90 } }, r = 20,
		story = "博多駅ができたのは1889年。九州で初めての鉄道の駅の一つだよ。今の駅ビルは、九州新幹線が全部つながった2011年にできたんだ。",
		naruhodo = "じつは駅は1963年に、今の場所へ引っこしたよ。今の駅ビルの屋上には、鉄道の神社と、子どもが乗れる小さな電車があるんだ。",
		en = "Hakata Station opened in 1889. Today's building opened in 2011 with the Kyushu Shinkansen.",
		en2 = "The station moved here in 1963. Its roof has a railway shrine and mini trains for kids.",
		kick = "博多駅は、九州の電車が集まる出発の場所。キックボクシングなら「構え」だよ。どの技も、まず構えから始まるんだ。",
		en3 = "Like a fighting stance: every technique starts from your stance.",
	},
	{
		id = "lm_canal", name = "運河のまち", at = { { -104.7, 79 } }, r = 18,
		story = "1996年に、工場のあと地にできた大きな商業しせつ。建物の間を、人の手で作った運河が流れているよ。",
		naruhodo = "運河では、音楽に合わせて水がふき上がるショーがあるよ。町の中に「川」を作って、歩くのが楽しくなるようにしたんだ。",
		en = "A big shopping complex built in 1996 on an old factory site, with a man-made canal.",
		en2 = "Fountains dance to music over the canal.",
		kick = "運河の水のショーは、音楽に合わせて動くよ。キックボクシングでも、リズムに合わせてステップをふむと、動きが軽くなるんだ。",
		en3 = "Like footwork: step to a rhythm and you move lighter.",
	},
	{
		id = "lm_yatai", name = "中洲の屋台", at = { { -86.6, 14 }, { -86.6, 46 }, { -86.6, 94 } }, r = 9,
		story = "福岡には、夜だけ出る屋台がおよそ100けん。2013年、福岡市は全国で初めて、屋台のための決まり（条例）を作ったよ。",
		naruhodo = "屋台は毎日、夕方に道に組み立てて、お店が終わると全部かたづけるよ。1970年代には、400けんより多くあったんだ。",
		en = "About 100 night food stalls. In 2013 Fukuoka made Japan's first city rules for them.",
		en2 = "Stalls are set up every evening and packed away after closing. There were over 400 in the 1970s.",
		kick = "屋台は毎日組み立てて、毎日かたづけるよ。キックボクシングも同じ。毎日の準備運動とストレッチが、強さのもとなんだ。",
		en3 = "Like warming up and stretching every day: that's where strength comes from.",
	},
	{
		id = "lm_kushida", name = "櫛田神社", at = { { -150, 26 } }, r = 18,
		story = "博多の人に「お櫛田さん」とよばれる神社。757年にできたと伝わるよ。7月の博多祇園山笠は、この神社のお祭りなんだ。",
		naruhodo = "山笠は1241年、おぼうさんが台に乗って水をまき、病気をはらったのが始まりと伝わるよ。だから今も、走る山に水をかけるんだ。",
		en = "Kushida Shrine, said to date from 757, holds the Hakata Gion Yamakasa festival.",
		en2 = "Legend says the festival began in 1241 when a monk sprinkled water to drive away illness.",
		kick = "重い山を、みんなで声をかけ合ってかついで走るよ。キックボクシングのジムも、仲間と声をかけ合うから、きつい練習もがんばれるんだ。",
		en3 = "Like gym teammates cheering each other through hard training.",
	},
	{
		id = "lm_sumiyoshi", name = "住吉神社", at = { { -215.5, 98 } }, r = 10,
		story = "とても古い、海と旅の神さまの神社。今の本でんは1623年に、福岡のとの様が建て直したもので、国の大切な文化財だよ。",
		naruhodo = "昔は、このすぐ前まで海だったよ。船で出かける人が、ここで海の安全をいのったんだ。",
		en = "An ancient shrine to the gods of the sea; the main hall was rebuilt in 1623.",
		en2 = "Long ago the sea came right up to here, and sailors prayed for safe voyages.",
		kick = "船で出かける人は、ここで安全をいのったよ。キックボクシングでも、試合の前に礼をして、気持ちを整えるんだ。",
		en3 = "Like bowing before a fight to calm your mind.",
	},
	{
		id = "lm_rakusui", name = "楽水園", at = { { -199, 96.75 } }, r = 7,
		story = "明治時代に、博多の商人が作った別そうの庭。今は、池のある日本の庭と、お茶をいただける場所になっているよ。",
		naruhodo = "庭を囲む「博多べい」は、昔の戦で焼けたかわらや石を、土のかべにぬりこんで作ったもの。町の復興の印なんだ。",
		en = "A garden built in the Meiji era as a Hakata merchant's villa.",
		en2 = "Its 'Hakata walls' reuse tiles and stones burned in old wars.",
		kick = "博多べいは、焼けたかわらを使って作り直したかべ。キックボクシングも、負けた試合から学んで、もっと強い自分を作るんだ。",
		en3 = "Like learning from a lost fight to build a stronger you.",
	},
	{
		id = "lm_tochoji", name = "東長寺", at = { { -99.5, 140 } }, r = 12,
		story = "806年、空海というおぼうさんが、中国から帰ってきてすぐに開いたお寺だよ。しゅ色の五重のとうが目印なんだ。",
		naruhodo = "お寺の中には、木で作ったすわった大仏があるよ。高さはおよそ10.8メートル。木の大仏では、日本でも最大級の大きさだよ。",
		en = "A temple founded in 806 by the monk Kukai, marked by a red five-story pagoda.",
		en2 = "Inside sits a wooden Buddha about 10.8 m tall, one of Japan's largest.",
		kick = "大仏は、どっしりすわっているよ。キックボクシングでも、こしを少し落としてどっしり構えると、おされてもぐらつかないんだ。",
		en3 = "Like a low, steady stance: push all you want, it won't wobble.",
	},
	{
		id = "lm_redbrick", name = "赤れんがの館", at = { { -93.2, 124 } }, r = 8,
		story = "1909年に、会社の九州の店として建てられた赤れんがの建物。今は、だれでも入れる文化の館になっているよ。",
		naruhodo = "この建物を考えた人は、東京駅を考えた人と同じ人。赤と白のしまもようが、東京駅と似ているんだ。",
		en = "A red-brick building from 1909, now a public cultural hall.",
		en2 = "It was designed by the same architect as Tokyo Station.",
		kick = "赤と白のしまもようは、東京駅と似ているよ。キックボクシングも、うまい人の動きをよく見てまねして、自分の技にしていくんだ。",
		en3 = "Like copying a skilled fighter's moves until they become yours.",
	},
	{
		id = "lm_hakozaki", name = "筥崎宮", at = { { -208, 35 } }, r = 20,
		story = "日本の三大八まん宮の一つといわれる神社。1100年ほど前にできたよ。9月の「放生会」のお祭りには、出店がたくさんならぶよ。",
		naruhodo = "モンゴルの大軍がせめてきたあと、昔の天のうの字「てき国こうふく」を大きく写した額が、門にかけられたよ。参道は海まで真っすぐなんだ。",
		en = "One of Japan's three great Hachiman shrines, about 1,100 years old.",
		en2 = "After the Mongol invasions, a big plaque praying for victory was hung on its gate.",
		kick = "参道は海まで真っすぐ。キックボクシングのストレートも、かたから相手まで真っすぐ打つと、一番速く強く当たるんだ。",
		en3 = "Like a straight punch: straight from the shoulder is fastest and strongest.",
	},
	{
		id = "lm_airport", name = "福岡空港", at = { { -153, 135 }, { -181.5, 125 } }, r = 18,
		story = "博多駅から地下鉄でおよそ5分。町の真ん中にこんなに近い空港は、世界でもめずらしいよ。2025年には2本目の走路ができたんだ。",
		naruhodo = "空港が近いので、飛行機の通り道の周りでは、高いビルを建てられないよ。だから天神や博多には、高すぎるビルが少ないんだ。",
		en = "Just about 5 minutes by subway from Hakata Station; a second runway opened in 2025.",
		en2 = "Because planes fly low over the city, downtown buildings have height limits.",
		kick = "空港が近いから、ビルを高くしすぎないよ。キックボクシングでも、ハイキックばかりでなく、ローキックで低くねらうのも大事なんだ。",
		en3 = "Like mixing low kicks in, not only high kicks.",
	},
	-- ---- ジムのそば・那珂川の西 ----
	{
		id = "lm_fishmarket", name = "長浜の魚市場", at = { { -48, 18 } }, r = 14,
		story = "ジムのすぐとなりにある、福岡の魚市場。朝早くから、玄界灘などで取れた魚が集まって、せりが行われるよ。",
		naruhodo = "長浜のラーメンのめんが細いのは、いそがしい市場の人を待たせないように、すぐゆであがるようにしたから。「かえ玉」も長浜で生まれたといわれるよ。",
		en = "Fukuoka's fish market, right next to the gym.",
		en2 = "Nagahama ramen has thin noodles so busy market workers could eat fast.",
		kick = "市場の人は、すばやく動くよ。キックボクシングでも、打ったらすぐ手を顔の前にもどして、ガードするのが大切なんだ。",
		en3 = "Like snapping your hand back to guard right after a punch.",
	},
	{
		id = "lm_porttower", name = "博多港のタワー", at = { { -62, 6 } }, r = 6,
		story = "1964年にできた、高さ100メートルの港のタワー。上の部屋からは、博多の港と町を見わたせるよ。",
		naruhodo = "上の部屋には、お金をはらわずに入れるよ。港を出入りする大きな船を、上から見られるんだ。",
		en = "A 100 m port tower built in 1964.",
		en2 = "Its observation room is free to enter.",
		kick = "タワーの上からは、港全体が見わたせるよ。キックボクシングでも、相手だけでなくリング全体を見ると、動き方がわかるんだ。",
		en3 = "Like seeing the whole ring, not just your opponent.",
	},
	{
		id = "lm_yanagibashi", name = "柳橋の市場", at = { { -60, 59.25 } }, r = 9,
		story = "100年近く前から続く「博多の台所」。魚・野菜・おかずの店が、細い通りにならんでいるよ。",
		naruhodo = "朝早くから、プロの料理人も玄界灘の魚を買いに来るよ。町の人とプロが、同じ店で買い物をする市場なんだ。",
		en = "'Hakata's kitchen', a market almost 100 years old.",
		en2 = "Professional chefs and local families shop at the same stalls.",
		kick = "プロも町の人も、同じ店で買い物をするよ。キックボクシングのジムでも、プロも子どもも、同じミットで練習するんだ。",
		en3 = "Like pros and kids training on the same pads at the gym.",
	},
	-- ---- 天神・大濠・城あと ----
	{
		id = "lm_tenjin", name = "天神", at = { { 5, 115 } }, r = 16,
		story = "九州で一番にぎやかな町。名前は、学問の神さま「天神さま」を祭るお宮から来ているよ。",
		naruhodo = "1612年ごろ、福岡のとの様が、川のそばのお宮を今の場所へ移したよ。それで、あたりが「天神町」とよばれるようになったんだ。",
		en = "Kyushu's busiest downtown, named after the shrine of Tenjin, god of learning.",
		en2 = "Around 1612 the lord moved the shrine here, and the area became 'Tenjin-cho'.",
		kick = "天神は、人が集まる真ん中の町。キックボクシングでも、リングの真ん中にいると、どこへでも動けて有利なんだ。",
		en3 = "Like holding the center of the ring: you can move anywhere.",
	},
	{
		id = "lm_chikagai", name = "天神の地下街", at = { { -10.3, 110 } }, r = 6,
		story = "1976年にできた、天神の地面の下の大きな通り。長さはおよそ600メートル。雨の日でもぬれずに歩けるよ。",
		naruhodo = "中は、昔のヨーロッパの町をイメージして作られているよ。石だたみのゆかと、暗めの明かりがその工夫なんだ。",
		en = "An underground street of shops opened in 1976.",
		en2 = "It was designed to look like an old European town.",
		kick = "地下街は、雨の日でもぬれずに歩ける屋根の下。キックボクシングのガードも、相手の技から自分を守る屋根なんだ。",
		en3 = "Like your guard: a roof that keeps punches off you.",
	},
	{
		id = "lm_castle", name = "福岡城あと", at = { { 62.5, 140 } }, r = 14,
		story = "1601年から7年ほどかけて、黒田長政というとの様が築いた城。石がきと、やぐらが今も残っているよ。",
		naruhodo = "「福岡」という名前は、黒田家のふるさと、今の岡山県の「福岡」から取ったもの。町の名前が、岡山から来ていたんだ。",
		en = "A castle built from 1601 by the lord Kuroda Nagamasa.",
		en2 = "The name 'Fukuoka' came from the Kuroda family's home town in today's Okayama.",
		kick = "城は石がきで守りを固めたよ。キックボクシングでも、まずはしっかりガード。守りが強いと、思いきってせめられるんだ。",
		en3 = "Like a solid guard: strong defense lets you attack boldly.",
	},
	{
		id = "lm_ohori", name = "大濠公園", at = { { 130, 103 } }, r = 40,
		story = "福岡城のほりだった入りえを使って作った、大きな池の公園。1929年に開かれたよ。池の周りは、およそ2キロ。",
		naruhodo = "この公園は、中国の西湖という湖をお手本にしているよ。池の中の島を、橋でつないで歩けるようにしたんだ。",
		en = "A park opened in 1929 around the old castle moat; the pond is about 2 km around.",
		en2 = "It was modeled on West Lake in China, with islands linked by bridges.",
		kick = "池の中の島は、橋でつながっているよ。キックボクシングも、パンチとキックを「つなぐ」連続技で、技が生きてくるんだ。",
		en3 = "Like combos: linking punches and kicks makes them work.",
	},
	{
		id = "lm_artmuseum", name = "福岡市美術館", at = { { 205, 175 } }, r = 15,
		story = "1979年にできた美術館。2019年に新しくなったよ。日本と世界の、古い物から新しい物まで作品がそろっているよ。",
		naruhodo = "入口の前には、水玉もようの大きなカボチャの作品があるよ。中には、ダリという画家が同じ題で2まいかいた絵の、大きいほうがあるんだ。",
		en = "An art museum opened in 1979 and renewed in 2019.",
		en2 = "A big polka-dot pumpkin sculpture stands outside; inside is the larger of two versions of a Dali painting.",
		kick = "美術館には、いろいろな作品があるよ。キックボクシングも、人によって得意な技がちがう。自分だけの戦い方を作ろう。",
		en3 = "Like art: every fighter builds their own style.",
	},
	{
		id = "lm_yusentei", name = "友泉亭公園", at = { { 240, 184 } }, r = 15,
		story = "1754年に、福岡のとの様が作った別そう。池の周りを歩いて楽しむ日本の庭だよ。",
		naruhodo = "大広間にすわって、たたみから庭をながめながら、お茶をいただけるよ。との様と同じながめが楽しめるんだ。",
		en = "A villa garden made by a Fukuoka lord in 1754.",
		en2 = "You can sip tea in the hall and enjoy the lord's view of the garden.",
		kick = "庭をゆっくりながめると、心が落ち着くよ。キックボクシングでも、ラウンドの間の休みに、深く息をして心を落ち着けるんだ。",
		en3 = "Like the rest between rounds: breathe deep and calm down.",
	},
	-- ---- 百道 ----
	{
		id = "lm_tower", name = "百道のタワー", at = { { 269, 100.9 } }, r = 10,
		story = "高さ234メートル。1989年の大きな博らん会に合わせてできた、海ぞいのタワーとしては日本で一番高いタワーだよ。",
		naruhodo = "かべは8000まいほどの鏡のようなガラス。上の部屋（123メートル）まで、階だんなら577だん、エレベーターなら70秒ほどだよ。",
		en = "A 234 m seaside tower built for the 1989 Asia-Pacific Expo.",
		en2 = "About 8,000 mirror-glass panels. The 123 m deck is 577 steps up, or about 70 seconds by elevator.",
		kick = "上の部屋まで、階だんなら577だん。キックボクシングの選手も、階だんや坂を走って、最後まで動ける体を作るんだ。",
		en3 = "Like fighters running stairs to last every round.",
	},
	{
		id = "lm_dome", name = "ドーム", at = { { 219, 69 } }, r = 30,
		story = "1993年にできた野球場。日本で初めての、屋根が開くドームだよ。",
		naruhodo = "屋根は3まいに分かれていて、そのうち2まいが回って開くよ。開くのにおよそ20分。屋根の重さは、およそ1万2000トンもあるんだ。",
		en = "A ballpark opened in 1993: Japan's first dome with a roof that opens.",
		en2 = "Two of its three roof panels swing open in about 20 minutes. The roof weighs about 12,000 tons.",
		kick = "ドームの屋根は、回って開くよ。キックボクシングのキックも、こしをくるっと回すと、足に大きな力がつたわるんだ。",
		en3 = "Like a kick: turn your hips and power flows to your leg.",
	},
	{
		id = "lm_ezo", name = "ドームのとなりの遊びのビル", at = { { 268.5, 58 } }, r = 12,
		story = "2020年にできた、遊びとエンタメのビル。中には、ゲームや体を動かす遊び場がたくさんあるよ。",
		naruhodo = "屋上には、ビルのはしを歩いたり、つつのすべり台ですべったり、かべを登ったりできる遊びがあるよ。",
		en = "An entertainment building next to the dome, opened in 2020.",
		en2 = "On the roof you can walk the edge, ride a tube slide, or climb a wall.",
		kick = "屋上では、バランスをとる遊びができるよ。キックボクシングでも、かた足でしっかり立てることが、キックのひみつなんだ。",
		en3 = "Like balance: standing firm on one leg is the secret of a kick.",
	},
	{
		id = "lm_citymuseum", name = "福岡市博物館", at = { { 265.9, 138 } }, r = 16,
		story = "福岡の歴史がわかる博物館。一番のたからは、国ほうの「金印」。王さまに送られた印だよ。",
		naruhodo = "金印は1784年、志賀島の田んぼで農民が見つけたよ。一辺わずか2.3センチほどなのに、およそ2000年前の物なんだ。",
		en = "Fukuoka's history museum, home to the national treasure Gold Seal.",
		en2 = "A farmer found the 2.3 cm Gold Seal in 1784; it is about 2,000 years old.",
		kick = "金印は小さいのに、とても大切なたから。キックボクシングでも、小さなフェイント一つが、試合を大きく変えることがあるんだ。",
		en3 = "Like a small feint that can change a whole fight.",
	},
	{
		id = "lm_beach", name = "百道浜", at = { { 232, 10 } }, r = 40,
		story = "1980年代に、海をうめ立てて作ったすなはま。夏は海水浴、ふだんは海ぞいの散歩でにぎわうよ。",
		naruhodo = "およそ750年前、このあたりの「百道原」で、さむらいがモンゴルの大軍と戦ったよ。近くには、戦いの2年後に作った石のかべが残っているんだ。",
		en = "A man-made beach built in the 1980s.",
		en2 = "About 750 years ago, samurai fought the Mongol army on this shore.",
		kick = "すなはまを走ると、足がしずんで大変だよ。だからキックボクシングの選手は、すなはまを走って足をきたえることがあるんだ。",
		en3 = "Like fighters running on sand to build strong legs.",
	},
	{
		id = "lm_uminaka", name = "海の中道", at = { { 200, -7 }, { 232, -7 }, { 264, -7 } }, r = 6,
		story = "海の向こうに細長く見えるのが海の中道。九州と、志賀島をつなぐ、およそ8キロのすなの道だよ。水族館もあるよ。",
		naruhodo = "このすなの道は、波と風が運んだすなが、長い時間をかけて積もってできたもの。人が作った道ではないんだ。",
		en = "Across the bay: Uminonakamichi, an 8 km sand bar to Shikanoshima, with an aquarium.",
		en2 = "Waves and wind piled up the sand over a very long time.",
		kick = "すなの道は、長い時間をかけて積もってできたよ。キックボクシングの強さも、毎日の練習が少しずつ積もってできるんだ。",
		en3 = "Like strength built little by little, practice after practice.",
	},
	-- ---- 太宰府・宝満山・春日 ----
	{
		id = "lm_tenmangu", name = "太宰府天満宮", at = { { 20, 205 } }, r = 22,
		story = "学問の神さま、菅原道真を祭る神社。道真のお墓の上に建てられたよ。受験の前に、たくさんの人がおまいりに来るんだ。",
		naruhodo = "道真のなきがらを運ぶ牛車の牛が、とちゅうで動かなくなったので、そこにお墓を作ったと伝わるよ。だから牛の像がたくさんあるんだ。",
		en = "The shrine of Sugawara no Michizane, god of learning, built over his grave.",
		en2 = "Legend says the ox carrying his body stopped here, so there are many ox statues.",
		kick = "学問の神さまにおまいりするよ。キックボクシングも、頭を使うスポーツ。相手の動きをよく見て、作戦を考えるんだ。",
		en3 = "Like a thinking sport: watch your opponent and make a plan.",
	},
	{
		id = "lm_kamado_ge", name = "竈門神社（下宮）", at = { { 50.6, 206 } }, r = 9,
		story = "宝満山のふもとにある神社。昔の太宰府の役所を、北東の悪い方角から守るために、山でお祭りをしたのが始まりと伝わるよ。",
		naruhodo = "宝満山は、昔「竈門山」とよばれていたよ。山にかかる雲が、かまどから上るけむりのように見えたから、という説があるんだ。",
		en = "A shrine at the foot of Mt. Homan, said to guard the old government office.",
		en2 = "It was once called 'Kamado-yama'; one theory says its clouds looked like smoke from a stove.",
		kick = "神社は、悪い方角から役所を守ったよ。キックボクシングでも、相手がせめてくる方に、先にガードを置いておくんだ。",
		en3 = "Like putting your guard where the attack will come.",
	},
	{
		id = "lm_homan", name = "宝満山", at = { { 100, 224 } }, r = 42,
		story = "高さ829メートル。昔から、山ぶしが修行をした山だよ。今も多くの人が、石だんを登ってちょう上を目指すんだ。",
		naruhodo = "昔は山の中に、山ぶしがとまる「ぼう」が370もあったといわれるよ。山全体が、修行の町のようだったんだ。",
		en = "Mt. Homan, 829 m, where mountain monks once trained.",
		en2 = "Once there were said to be 370 lodgings for monks on the mountain.",
		kick = "山ぶしは、この山で修行をしたよ。キックボクシングの選手も、走ったり、縄とびをしたりして、体と心をきたえるんだ。",
		en3 = "Like fighters training body and mind with running and jump rope.",
	},
	{
		id = "lm_kamado_jo", name = "竈門神社（上宮）", at = { { 100, 224 } }, r = 7,
		story = "宝満山のちょう上の、大きな岩の上にある神社。ここまで登ってきた人だけが、おまいりできるよ。",
		naruhodo = "上宮は683年、おぼうさんがこの山で女神のすがたを見たことから始まったと伝わるよ。晴れた日は、遠くの海まで見えるんだ。",
		en = "The upper shrine on the summit rock of Mt. Homan.",
		en2 = "Said to have begun in 683 when a monk saw a goddess here.",
		kick = "上宮は、登りきった人だけがおまいりできるよ。キックボクシングも、最後のラウンドまであきらめない人が、勝ちをつかむんだ。",
		en3 = "Like the last round: those who never give up win.",
	},
	{
		id = "lm_kasuga", name = "春日神社", at = { { -59, 180 }, { -59, 235 } }, r = 18,
		story = "春日市にある古い神社。春日市という町の名前も、この神社から来ているよ。",
		naruhodo = "1月14日の夜の「むこおし」では、前の年に結こんした男の人たちが、冷たい池に飛びこんでおし合うよ。国の大切な文化財なんだ。",
		en = "An old shrine that gave Kasuga City its name.",
		en2 = "On January 14, newly married men jump into a cold pond and push each other: a national cultural property.",
		kick = "むこおしでは、みんなでおし合うよ。キックボクシングでも、相手とぶつかったときは、こしを落として、おし負けないようにするんだ。",
		en3 = "Like dropping your hips so you don't get pushed back.",
	},
	-- ---- 糸島 ----
	{
		id = "lm_futami", name = "二見ヶ浦", at = { { 300, -4 } }, r = 14,
		story = "海の中に二つの岩がならび、大きなしめなわでつながれているよ。手前には、白い鳥居が立っているんだ。",
		naruhodo = "夏のころ、二つの岩の間に夕日がしずむよ。しめなわは長さおよそ30メートル。毎年、みんなでかけかえるんだ。",
		en = "Two sacred rocks in the sea joined by a huge rope, with a white torii.",
		en2 = "In summer the sun sets between the rocks; the 30 m rope is replaced every year.",
		kick = "二つの岩は、しめなわでつながっているよ。キックボクシングも、練習相手とペアを組んで、おたがいに強くなっていくんだ。",
		en3 = "Like training partners who make each other stronger.",
	},
	{
		id = "lm_keya", name = "芥屋の大門", at = { { 326, 0 } }, r = 12,
		story = "海にむかって口を開けた、大きなほらあな。六角形の柱のような岩が、たくさんならんでいるよ。国の天然記念物なんだ。",
		naruhodo = "この柱の形は、火山のマグマが冷えて固まるときに、ちぢんでわれてできたもの。自然がつくった形なんだ。",
		en = "A huge sea cave of hexagonal rock columns, a natural monument.",
		en2 = "The columns formed as volcanic lava cooled and cracked.",
		kick = "六角形の柱が、きれいにならんでいるよ。キックボクシングの練習も、同じ形を何回もくり返すと、きれいなフォームになるんだ。",
		en3 = "Like repeating the same move until your form is clean.",
	},
	{
		id = "lm_shiraito", name = "白糸の滝", at = { { 330, 190 } }, r = 14,
		story = "山の中にある、高さ24メートルのたき。白い糸のように水が落ちるので、この名前がついたよ。",
		naruhodo = "夏は、すずしいたきのそばで「そうめん流し」が楽しめるよ。あじさいの花の名所でもあるんだ。",
		en = "A 24 m waterfall that falls like white threads.",
		en2 = "In summer people enjoy flowing noodles beside the falls.",
		kick = "たきの水は、休まず落ち続けるよ。キックボクシングのミット打ちも、止まらずに打ち続けると、スタミナがつくんだ。",
		en3 = "Like non-stop pad work that builds stamina.",
	},
	-- ---- 宗像・福津 ----
	{
		id = "lm_munakata", name = "宗像大社", at = { { -262, 175 } }, r = 18,
		story = "海の神さまの3人の女神を祭る神社。陸と大島と、遠い海の沖ノ島に、それぞれお宮があるよ。2017年に世界いさんになったよ。",
		naruhodo = "沖ノ島からは、昔のおそなえ物がおよそ8万点も見つかったよ。それで「海の正倉院」とよばれているんだ。",
		en = "A shrine to three sea goddesses, part of a World Heritage site since 2017.",
		en2 = "About 80,000 ancient offerings were found on Okinoshima island.",
		kick = "三つのお宮が、海をこえてつながっているよ。キックボクシングも、ジャブ・ストレート・キックをつなげると、強い連続技になるんだ。",
		en3 = "Like jab, straight, kick: linked together they make a strong combo.",
	},
	{
		id = "lm_miyajidake", name = "宮地嶽神社", at = { { -262, 10 } }, r = 18,
		story = "長い石だんの上にある神社。重さおよそ3トンの大しめなわ・大だいこ・大すずの、三つの「日本一」があるといわれているよ。",
		naruhodo = "2月と10月の数日だけ、夕日が参道の先の海に、真っすぐしずむよ。光が一本の道のように見えるので「光の道」とよばれるんだ。",
		en = "A shrine atop long stone steps, with a giant rope, drum and bell.",
		en2 = "A few days in February and October, the sunset lines up with the path: the 'Road of Light'.",
		kick = "光の道が見えるのは、一年に数日だけ。キックボクシングでも、チャンスは一しゅん。よく見て待って、そのときに技を出すんだ。",
		en3 = "Like a fight's chances: wait, watch, and strike at the moment.",
	},
}

local byId: { [string]: Card } = {}
for _, card in ipairs(LandmarkBook.LIST) do
	if byId[card.id] then
		warn("[LandmarkBook] id が重なっている: " .. card.id)
	end
	byId[card.id] = card
end

-- TOWN-LM100: 新しい 74 か所（LandmarkBook100）も同じ形で返す（at・r は無い。名前の札をタップしたときだけ出す）
local Book100 = require(script.Parent.LandmarkBook100)

function LandmarkBook.get(id: any): Card?
	if type(id) ~= "string" then
		return nil
	end
	return byId[id] or (Book100.get(id) :: any)
end

return LandmarkBook
