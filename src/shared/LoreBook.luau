-- P2-LORE-001: コーチのひとことの表（設計 docs/phase2/FUKUOKA_MUAYTHAI_DESIGN.md 4-2・6 章）。
-- ムエタイと福岡の本当の話を 1 行ずつ。サーバー（LoreService）は id をえらんで送るだけで、文はクライアントがこの表から出す
-- （サーバーから自由な文は来ない）。中身は Claude の案（出典は設計 9 章）。オーナーとコーチが決めたら、この表だけ差しかえる。
-- id は（2 段目でノートに保存するので）一度出したら変えない。
-- where: 出る場所の印。"gym" = 1 人の練習の始まり・結果の画面。"d_..." = 街の地区（TownDistricts の id）。
--        それ以外 = 行事の id（Config.WORLD_CLOCK.EVENTS の id）。行事のあいだに街へ出ると、先に出る（一年中の山笠には使わない＝毎回それになるため。季節は months で）
-- months: この月は、ほかより先に出す（任意）
-- en: 海外の人向けの短い英語（Config.INTL の決まりで、日本語でない人にだけ小さく出す）
-- 字は小 5 までの漢字ルール（scripts/check-kids-kanji.py）。地名は全部の字が小 5 までなら漢字、ちがえば全部ひらがな。
local LoreBook = {}

LoreBook.LIST = {
	-- ムエタイ（ジム）
	{ id = "mt_country", kind = "muaythai", where = { "gym" }, text = "ムエタイは、タイの国のスポーツ。キックボクシングは、ムエタイをもとに日本で生まれたよ", en = "Muay Thai is Thailand's national sport. Kickboxing in Japan grew from it." },
	{ id = "mt_eight", kind = "muaythai", where = { "gym" }, text = "ムエタイは「8つの手足の武道」。パンチ・ひじ・ひざ・キックを使うよ（このゲームでは、ひじは使わないよ）", en = "Muay Thai is the 'art of eight limbs': fists, elbows, knees and kicks (no elbows in this game)." },
	{ id = "mt_waikru", kind = "muaythai", where = { "gym" }, text = "ワイクルーは、試合の前のおどり。先生や家族に「ありがとう」を伝えるよ", en = "The Wai Kru is a pre-fight dance to thank teachers and family." },
	{ id = "mt_kru", kind = "muaythai", where = { "gym" }, text = "タイの言葉で、先生は「クルー」。ワイクルーは「先生へのあいさつ」という意味だよ", en = "'Kru' means teacher. Wai Kru means greeting the teacher." },
	{ id = "mt_mongkol", kind = "muaythai", where = { "gym" }, text = "モンコンは、頭にかける大切な輪。本物の試合では、始まる前に先生が外してくれるよ", en = "The Mongkol is a sacred headband. In a real fight, the teacher removes it before it starts." },
	{ id = "mt_mongkol_floor", kind = "muaythai", where = { "gym" }, text = "モンコンは大切な物だから、ゆかに置かないよ", en = "The Mongkol is never put on the floor." },
	{ id = "mt_prajiad", kind = "muaythai", where = { "gym" }, text = "パープラチアットは、うでにまく布。試合のあいだも、ずっと着けているよ", en = "Pra Jiad armbands stay on during the whole fight." },
	{ id = "mt_wai", kind = "muaythai", where = { "gym" }, text = "タイのあいさつ「ワイ」は、むねの前で両手を合わせるよ", en = "The Thai greeting 'wai': palms together in front of the chest." },
	{ id = "mt_round", kind = "muaythai", where = { "gym" }, text = "タイの伝統的な試合は、3分のラウンドが5回。間に2分休むよ（ほかの大会や子どもの試合は、もっと短いこともあるよ）", en = "Traditional fights in Thailand: five 3-minute rounds with 2-minute breaks (other events and kids' bouts can be shorter)." },
	{ id = "mt_music", kind = "muaythai", where = { "gym" }, text = "本物の試合では、笛と太こと小さなシンバルの音楽が流れるよ。試合が進むと、速くなるんだ", en = "Live music of pipe, drums and small cymbals plays during real fights, getting faster as it goes." },
	{ id = "mt_rope", kind = "muaythai", where = { "gym" }, text = "ムエタイの選手は、リングに入るとき、いちばん上のロープの上をこえるよ", en = "Muay Thai fighters enter the ring over the top rope." },
	{ id = "mt_teep", kind = "muaythai", where = { "gym" }, text = "前げりは、タイの言葉で「ティープ」。足のうらで相手をおして、近づかせない技だよ", en = "The front kick is called 'teep': a push with the sole of the foot." },
	{ id = "mt_respect", kind = "muaythai", where = { "gym" }, text = "試合のあとは、相手と先生にあいさつ。勝っても負けても「ありがとう」", en = "After the fight, greet your opponent and their teacher: win or lose, say thanks." },
	{ id = "mt_day", kind = "muaythai", where = { "gym" }, months = { 3 }, text = "3月17日は、タイの「ムエタイの日」だよ", en = "March 17 is National Muay Thai Day in Thailand." },
	{ id = "mt_1966", kind = "muaythai", where = { "gym" }, text = "日本のキックボクシングは、1966年に始まったよ", en = "Kickboxing in Japan started in 1966." },
	-- 福岡（街の地区）
	{ id = "fk_two_towns", kind = "fukuoka", where = { "d_hakata", "d_tenjin" }, text = "なか川の東が博多、西が福岡。むかしは2つの町だったよ", en = "East of the Naka River was Hakata, west was Fukuoka: once two towns." },
	{ id = "fk_kazari", kind = "fukuoka", where = { "d_hakata" }, text = "やまかさには、見せる「かざり山」と、かついで走る「かき山」があるよ", en = "Yamakasa has display floats (kazari-yama) and racing floats (kaki-yama)." },
	{ id = "fk_oiyama", kind = "fukuoka", where = { "d_hakata" }, months = { 6, 7 }, text = "やまかさの「追い山」は、7月15日の朝4時59分にスタート！", en = "The Oiyama race starts at 4:59 a.m. on July 15." },
	{ id = "fk_allyear", kind = "fukuoka", where = { "d_hakata" }, text = "博多には、一年中かざり山を見られる場所があるよ", en = "In Hakata you can see a display float all year round." },
	{ id = "fk_tenjin", kind = "fukuoka", where = { "d_tenjin" }, text = "天神の名前は、近くのお宮の「天神さま」から来ているよ", en = "Tenjin is named after the shrine god 'Tenjin-sama' nearby." },
	{ id = "fk_yatai", kind = "fukuoka", where = { "d_tenjin", "d_hakata" }, text = "福岡には、夜に出る屋台が100ぐらいあるよ。なか川のそばにも、ならぶよ", en = "Fukuoka has about 100 night food stalls (yatai), some along the river." },
	{ id = "fk_ohori", kind = "fukuoka", where = { "d_west" }, text = "おおほり公園の池は、むかしのお城のほりだったよ。まわりは、およそ2キロ", en = "Ohori Park's pond was once the castle moat. It's about 2 km around." },
	{ id = "fk_beach", kind = "fukuoka", where = { "d_west" }, text = "ももちのはまは、人の手で作られたすなはまだよ", en = "Momochi beach is man-made." },
	{ id = "fk_tower", kind = "fukuoka", where = { "d_west" }, text = "百道のタワーの高さは、234メートルだよ", en = "The tower in Momochi is 234 m tall." },
	{ id = "fk_dazaifu", kind = "fukuoka", where = { "d_dazaifu" }, text = "だざいふのお宮は、学問の神さま。うめの花で有名だよ", en = "Dazaifu's shrine honors the god of learning and is famous for plum blossoms." },
	{ id = "fk_tobiume", kind = "fukuoka", where = { "d_dazaifu" }, months = { 2 }, text = "うめの木が、京都から一ばんで飛んできた、という言い伝えがあるよ", en = "Legend says a plum tree flew there from Kyoto in one night." },
	{ id = "fk_homan", kind = "fukuoka", where = { "d_dazaifu" }, text = "ほうまんざんの高さは、829メートル。だざいふのそばの山だよ", en = "Mt. Homan, near Dazaifu, is 829 m high." },
	{ id = "fk_ken", kind = "fukuoka", where = { "d_dazaifu" }, text = "だざいふも ほうまんざんも、福岡県にあるよ。福岡市の中ではないよ", en = "Dazaifu and Mt. Homan are in Fukuoka Prefecture, outside Fukuoka City." },
	{ id = "fk_yoka", kind = "fukuoka", where = { "d_tenjin", "d_hakata", "d_west", "d_dazaifu" }, text = "博多の言葉で「よか」は「いいね」。「すいとう」は「好きだよ」", en = "In Hakata dialect, 'yoka' means good and 'suito' means I like it." },
	-- 福岡（行事のあいだ）
	{ id = "fk_dontaku", kind = "fukuoka", where = { "dontaku" }, text = "「どんたく」は、オランダの言葉の「日曜日」がもとだといわれているよ", en = "'Dontaku' is said to come from the Dutch word for Sunday." },
}

local byId = {}
for _, card in ipairs(LoreBook.LIST) do
	byId[card.id] = card
end

function LoreBook.get(id)
	return type(id) == "string" and byId[id] or nil
end

function LoreBook.has(card, place)
	for _, w in ipairs(card.where) do
		if w == place then
			return true
		end
	end
	return false
end

return LoreBook
