-- 数値と座標の置き場（両側が読む）。ロジックの真実はここに置かない。
-- 設計の正本: Vault 52（ジム設計図面起点）・53（ジム版スマブラ設計）。旧ロビー・シャドー・パワーバッグ・入場は 2026-11-19 に撤去した。
local Config = {}

-- 色（Cluster / ZEPETO 設計のカラーを踏襲）
Config.COLORS = {
	turquoise = Color3.fromRGB(0x40, 0xCC, 0xC0), -- #40CCC0 メイン壁・リングのふち
	yellow = Color3.fromRGB(0xFF, 0xD7, 0x00), -- #FFD700 受付
	navy = Color3.fromRGB(0x1A, 0x1A, 0x4E), -- #1A1A4E サンドバッグ
	floor = Color3.fromRGB(150, 155, 160), -- グレーマット（暗くしない）
}

-- TOWN-LIGHT-001: 街の空の写真（Bk = +Z・Ft = -Z・Lf = +X・Rt = -X の向き。Studio で 1 枚ずつ確かめた）
local SKY_DAY = {
	Ft = "rbxassetid://111539594396887", Bk = "rbxassetid://107556592125554", Lf = "rbxassetid://135209997274114",
	Rt = "rbxassetid://119527936454889", Up = "rbxassetid://76405578502294", Dn = "rbxassetid://76130022979686",
}
local SKY_EVENING = {
	Ft = "rbxassetid://90473189324179", Bk = "rbxassetid://137442483124665", Lf = "rbxassetid://77222652700049",
	Rt = "rbxassetid://75184006273267", Up = "rbxassetid://77144104206090", Dn = "rbxassetid://135704976977513",
}

-- 環境アート P0（P0-ENV-001・docs/P0_ENVIRONMENT_ART.md）。見た目だけ -----------
-- 数値は Play で ±20% 調整してよい。明るい室内ジム（地下・洞窟・ホラー調にしない）。
Config.LIGHTING = {
	STYLE = "Realistic", -- Enum.LightingStyle.Realistic
	CLOCK_TIME = 14,
	-- LOOK-REAL-001（2026-12-03・オーナー「実物らしく」）: 環境光（Ambient）を少し下げ、日の光を少し強く。光の当たる面と陰の差が出て、のっぺりしない。
	-- 前: BRIGHTNESS 2.5・AMBIENT (140, 145, 155)・OUTDOOR_AMBIENT (160, 165, 175)・ENV_SPECULAR_SCALE 1
	BRIGHTNESS = 3.2,
	AMBIENT = Color3.fromRGB(122, 124, 132),
	OUTDOOR_AMBIENT = Color3.fromRGB(132, 138, 150),
	ENV_DIFFUSE_SCALE = 1,
	ENV_SPECULAR_SCALE = 0.8,
	-- Atmosphere。LOOK-REAL-001: 遠くの山とビルがうすく青くかすむ（実際の街の見え方）ように、もや（Haze）を強く。近くの見やすさは変えない。
	-- 前: DENSITY 0.25・COLOR (199, 210, 220)・DECAY (120, 130, 145)・GLARE 0・HAZE 0.5・OFFSET 0
	ATMOSPHERE_DENSITY = 0.36,
	ATMOSPHERE_OFFSET = 0.1,
	ATMOSPHERE_COLOR = Color3.fromRGB(200, 214, 228),
	ATMOSPHERE_DECAY = Color3.fromRGB(110, 124, 146),
	ATMOSPHERE_GLARE = 0.25,
	ATMOSPHERE_HAZE = 1.6,
	-- LOOK-REAL-001: 太陽の光の筋（place にある SunRaysEffect を使う。無ければ作らない）。前: place のまま（0.01・0.1）
	SUN_RAYS = { INTENSITY = 0.05, SPREAD = 0.5 },
	-- GYM-102: 室内の写真のような仕上げ（明るさは保つ。子どもが見やすいことを優先し、強い効果はかけない）
	SHADOW_SOFTNESS = 0.18, -- 影のふちを少しやわらかく（LOOK-REAL-001: 0.35 → 0.18。日の光の影をくっきり）
	EXPOSURE = -0.15, -- GYM-104: 0.1 → -0.15。クリーム色の床と街の地面が白く飛ばないように（Studio の Edit で確認 2026-11-25。Play・スマホは人）
	COLOR_CORRECTION = { BRIGHTNESS = 0.02, CONTRAST = 0.18, SATURATION = 0.1, TINT = Color3.fromRGB(255, 252, 246) }, -- わずかに暖かい室内灯（GYM-104: コントラスト 0.1 → 0.14・あざやかさ 0.08 → 0.12。LOOK-REAL-001: コントラスト 0.18・あざやかさ 0.1）
	BLOOM = { INTENSITY = 0.35, SIZE = 24, THRESHOLD = 1.6 }, -- 照明の器具だけが少し光る（白い床が白飛びしない）
	-- TOWN-005: 空の雲（Roblox の標準の雲・Terrain の下に 1 つ。アップロードなし）。ENABLED = false で出さない。画質の低い端末では Roblox が自動で消す
	CLOUDS = { ENABLED = true, COVER = 0.52, DENSITY = 0.3, COLOR = Color3.fromRGB(255, 255, 255) },
}


-- TOWN-006（オーナーの指示 2026-11-25 15:41 JST）: 福岡の「今」に合わせて、季節・時間帯・季節の行事を切りかえる。見た目だけ。
-- 決めるのはサーバーの時計（日本の時間）。クライアントの時計は使わない（WorldClock・WorldClockService）。ENABLED = false で今までの昼の光のまま
Config.WORLD_CLOCK = {
	ENABLED = true,
	UTC_OFFSET_HOURS = 9, -- 日本の時間（福岡）
	CHECK_SECONDS = 60, -- 決め直す間かく（時間帯が変わったときだけ見た目が変わる）
	WORLD_NAME = "SmashWorld",
	-- 時間帯のはじまりの時（日本の時間）。朝 5〜9 時・昼 9〜17 時・夕方 17〜19 時・夜 19〜5 時
	PHASE_HOURS = { morning = 5, day = 9, evening = 17, night = 19 },
	-- 時間帯ごとの光。書いていない値は Config.LIGHTING（昼）のまま。夜も子どもが見やすい明るさにする（暗くこわくしない）。
	-- GYM_LIGHT_SCALE = ジムの実光源の強さの倍率・WINDOWS = 街の窓の灯りの色（あると窓が光る）・LANTERNS = 屋台のちょうちんの光
	PHASES = {
		morning = { CLOCK_TIME = 7.3, BRIGHTNESS = 2.3, OUTDOOR_AMBIENT = Color3.fromRGB(170, 168, 172), TINT = Color3.fromRGB(255, 246, 236) },
		day = { CLOCK_TIME = 14 },
		-- NIGHT_SHARE（FIX-NATURAL-001・オーナー 2026-12-04「照明が多かったり」）: 間のビル（Night_Brk_f*）のうち、窓の灯りをつける割合。
		-- 前は全部のビルの全部の窓が同時に光り、まだ明るい夕方でも街じゅうが光って見えた。夕方は少し・夜は半分強（ランドマークは今までどおり全部）
		evening = { CLOCK_TIME = 17.7, BRIGHTNESS = 2.2, OUTDOOR_AMBIENT = Color3.fromRGB(178, 152, 142), TINT = Color3.fromRGB(255, 236, 216), EXPOSURE = -0.1, GYM_LIGHT_SCALE = 2, LANTERNS = true, NIGHT_WINDOWS = Color3.fromRGB(255, 206, 140), NIGHT_SHARE = 0.3 },
		night = {
			CLOCK_TIME = 20.5,
			BRIGHTNESS = 1.8,
			AMBIENT = Color3.fromRGB(138, 138, 144),
			OUTDOOR_AMBIENT = Color3.fromRGB(136, 146, 180), -- 外も、子どもが見やすい明るさ（まっ暗にしない）
			EXPOSURE = -0.15,
			TINT = Color3.fromRGB(246, 246, 250),
			GYM_LIGHT_SCALE = 2, -- 夜はジムの照明を明るく（オーナーの指示）。GYM-105: もとの明るさを 0.65 に下げたので 1.12 → 2（0.65 × 2 = 1.3）。1.12 では暗く青く見え、1.3 では床が白く飛ばなかった（夜の Play で確認 2026-12-01）
			WINDOWS = Color3.fromRGB(255, 214, 140), -- 街の夜景（窓の灯り）
			NIGHT_WINDOWS = Color3.fromRGB(255, 220, 150), -- ビルの窓の灯りの重ね板（Night_*）の色
			NIGHT_SHARE = 0.6, -- 間のビルのうち窓が光る割合（FIX-NATURAL-001）
			LANTERNS = true,
		},
	},
	-- TOWN-006 段階 2: 季節の木の色（見た目のメッシュ Season_Sakura・Season_Maple・Season_Plum にかける色）。
	-- さくら: 春は花・夏は葉・秋は色づいた葉・冬はかれ木の色。もみじ: 秋に赤。うめ: 冬（2 月ごろ）に花。
	-- 柳（TOWN-009 大濠・くり返し部品の Season_Willow_*）: 春は明るい若葉・夏は緑・秋は黄色・冬はかれた色
	SEASON_TINTS = {
		spring = { Sakura = Color3.fromRGB(250, 200, 216), Maple = Color3.fromRGB(150, 204, 104), Plum = Color3.fromRGB(104, 168, 96), Willow = Color3.fromRGB(176, 216, 112) },
		summer = { Sakura = Color3.fromRGB(86, 156, 84), Maple = Color3.fromRGB(78, 148, 80), Plum = Color3.fromRGB(88, 150, 86), Willow = Color3.fromRGB(98, 168, 82) },
		autumn = { Sakura = Color3.fromRGB(214, 150, 84), Maple = Color3.fromRGB(226, 92, 52), Plum = Color3.fromRGB(176, 160, 96), Willow = Color3.fromRGB(210, 192, 96) },
		winter = { Sakura = Color3.fromRGB(176, 160, 150), Maple = Color3.fromRGB(170, 150, 136), Plum = Color3.fromRGB(250, 226, 236), Willow = Color3.fromRGB(168, 160, 124) },
	},
	-- 屋台のちょうちんの光（広場の屋台 3 つ＋中洲の川ぞいの屋台の列に 4 つ（TOWN-009 中洲・屋台 2 台に 1 つ）＋太宰府の参道の石灯ろうに 4 つ（TOWN-009 太宰府・夜は門までだいだいの光の列）・街の座標 { x, 高さ, z }）。影なし
	LANTERNS = {
		color = Color3.fromRGB(255, 170, 110),
		range = 16,
		brightness = 1.4,
		points = { { -21.1, 2.6, 23.6 }, { -14.1, 2.6, 23.6 }, { -7.1, 2.6, 23.6 }, { -65.8, 3.6, 50.2 }, { -65.8, 3.6, 66.0 }, { -65.8, 3.6, 79.7 }, { -65.8, 3.6, 92.7 }, { 13.2, 2.2, 161.5 }, { 26.8, 2.2, 161.5 }, { 13.2, 2.2, 168 }, { 26.8, 2.2, 168 } },
	},
	-- 季節の行事（from〜to は { 月, 日 }・日本の時間）。飾りは TownEvents がコードの部品で作る（実在の団体の名前・紋・ロゴは出さない）。
	-- 一覧と、時期の確かさ（例年の日どり・今年の公式の日程とは照らし合わせていない）は docs/proposals/FUKUOKA_EVENTS_2026-11-25.md。
	-- spot = 行事の場所のまん中・sign = 看板の位置（街の座標 { x, z }）。広場の A = 港のタワーのとなり (-24, 14.5)・B = 魚の市場のとなり (31, 21)。
	-- 地区の場所（2026-11-25 に Studio で、当たりの部品と重ならないことと、上からの見え方を確かめた）: 博多駅の前 (-98, 78)・大濠の池の西の岸 (88, 92)。
	-- 同じ日に重なる行事は、A と B に分ける。enabled = false で出さない
	EVENT_MAX = 4, -- 同じ日に出す行事の数の上限（一年中の山笠 1 つ＋季節の行事 3 つまで）
	EVENT_PART_MAX = 60, -- 1 つの行事の部品の上限（こえたら warn。山笠は飾り山と舁き山で 56）
	EVENTS = {
		{ id = "tamaseseri", from = { 1, 3 }, to = { 1, 3 }, spot = { 31, 21 }, sign = { 31, 25.7 }, text = "玉せせり" },
		{ id = "ebisu", from = { 1, 8 }, to = { 1, 11 }, spot = { -24, 14.5 }, sign = { -24, 19.2 }, text = "十日えびす" },
		{ id = "setsubun", from = { 2, 1 }, to = { 2, 3 }, spot = { -24, 14.5 }, sign = { -24, 19.2 }, text = "節分" },
		{ id = "sakura", from = { 3, 25 }, to = { 4, 7 }, spot = { 88, 92 }, sign = { 88, 96.7 }, text = "桜祭り" }, -- 大濠の池の西の岸
		{ id = "dontaku", from = { 5, 1 }, to = { 5, 5 }, spot = { -98, 58 }, sign = { -98, 62.7 }, text = "どんたく" }, -- 博多駅の前（山笠の南どなり）
		-- 山笠: 6 月 1 日〜7 月 15 日（オーナーの指示「6 月〜7 月前半」）。kazari = 飾り山・kaki = 舁き山
		{ id = "yamakasa", from = { 1, 1 }, to = { 12, 31 }, kazari = { -98, 78 }, kaki = { -98, 70 }, sign = { -98, 82.7 }, text = "山笠 の かざり山" }, -- 博多駅の前。オーナーの指示（2026-11-25 19:38 JST）「飾り山と舁山は季節に関係なく博多地区に出す」＝一年中
		-- 夏の花火: 夜だけ見える（百道の浜の沖の空）。at = { x, 高さ, z }
		{ id = "hanabi", from = { 8, 1 }, to = { 8, 10 }, bursts = { { 120, 46, -60 }, { 150, 58, -80 }, { 96, 38, -74 } }, spot = { 136, 7 }, sign = { 136, 11 }, text = "夏の 花火" },
		{ id = "hojoya", from = { 9, 12 }, to = { 9, 18 }, spot = { -24, 14.5 }, sign = { -24, 19.2 }, text = "放生会" },
		{ id = "tsukimi", from = { 9, 20 }, to = { 10, 5 }, spot = { 88, 92 }, sign = { 88, 96.7 }, text = "お月見" }, -- 大濠の池の西の岸
		{ id = "tomyo", from = { 10, 15 }, to = { 10, 25 }, spot = { -24, 14.5 }, sign = { -24, 19.2 }, text = "灯明" },
		{ id = "okunchi", from = { 10, 23 }, to = { 10, 24 }, spot = { -98, 58 }, sign = { -98, 62.7 }, text = "おくんち" }, -- 博多駅の前（山笠の南どなり）
		{ id = "nakasu", from = { 10, 26 }, to = { 10, 31 }, spot = { 31, 21 }, sign = { 31, 25.7 }, text = "中洲の 祭り" },
		{ id = "sumo", from = { 11, 8 }, to = { 11, 22 }, spot = { 31, 21 }, sign = { 31, 25.7 }, text = "すもうの 九州場所" },
		{ id = "christmas", from = { 11, 15 }, to = { 12, 25 }, spot = { -24, 14.5 }, sign = { -24, 19.2 }, text = "クリスマス" },
		-- 年の終わりと正月: 門松 2 つとしめかざり（ようこその門の両わき）
		{ id = "shogatsu", from = { 12, 28 }, to = { 1, 7 }, spot = { 0, 5.5 }, sign = { -24, 19.2 }, text = "お正月" },
	},
	-- P2-THAIDAY-001: ジムの中の行事（GymEvents が作る・見た目だけ）。街の行事（EVENTS）とは別の一覧。
	-- muaythai_day: 3 月 17 日はタイの「ムエタイの日」（ナイカノムトムの日）。その前後に、コーナーポストの上に黄色い花の輪と小さな板。
	-- 国旗・王室の絵・仏像は使わない（設計 3 章 M15）。enabled = false で出さない
	GYM_EVENTS = {
		{
			id = "muaythai_day",
			from = { 3, 14 },
			to = { 3, 20 },
			text = "3月17日は ムエタイの日",
			GARLAND = { COUNT = 12, BALL = 0.07, PAD = 0.04, DOWN = 0.05, MAX_POSTS = 4, POST_R = 0.06, CAP_R = 0.07, COLORS = { { 255, 200, 40 }, { 250, 150, 30 } } }, -- 大きさは m（Play で見て合わせてよい）
			SIGN = { height = 0.24, GAP = 0.04, color = { 255, 236, 160 }, fg = { 150, 70, 20 } }, -- 今月の技のボードの上（m）
		},
	},
	-- 確かめ用（ふだんは空）。例: { phase = "night" }・{ month = 6, day = 20 }・{ hour = 7 }
	FORCE = {},
}

-- 子ども向けの文面（FR-1.3 の保護者向け看板。公開前に法務・店舗の確認が要る）
Config.PARENT_SIGN_TEXT =
	"【おうちの方へ】このゲームは無料です。チャット・課金・広告はありません。1回は数分で終わり、体を動かす楽しさを知っていただくための体験です。"

-- FR-4.3: Roblox 公式の通報（Report）の案内。メール・URL・外部リンクは出さない
Config.REPORT_SIGN_TEXT =
	"【こまったとき】変な言葉やこわい遊びを見たら、Roblox の「Report（通報）」を使ってね。画面の左上のメニューのボタン → プレイヤーを選ぶ → Report。このスタジオからメールやリンクは出しません。"

-- 「遊び方」の画面（小 5 までに習う漢字は漢字で・短く）。閉じるボタンつき
Config.HELP_UI = {
	title = "遊び方",
	lines = {
		"1. リングのそばの緑のボタンで、モンコンを着ける",
		"2. リングに上がって、パンチ・キック・ハイキックで戦う。続けておすとコンビネーション！",
		"3. 相手をリングの外へふっ飛ばそう！ ストックは 3 つ",
		"4. 一人ならガネーシャと練習。二人以上なら 3 分の試合",
		-- ANCHOR-HELP-001（オーナー 2026-12-07「メニューの遊び方にアンカレPを追加して」）: 前の「試合が終わると、新しいそうびがもらえるよ」は
		-- 解禁が 1・3・5 回目だけなので 6 回目からは正しくなかった → アンカレP（FR-3.4）とあわせて、いつでも正しい文にした
		-- ANCHOR-P-GODS-001: 街の神さまに勝ったときもたまるので、それも足した（行の数は 9 のまま。スマホで字が小さくならないよう、前の行より短くした）
		"5. 試合・来た日・神さまとのけいこでアンカレPがたまる。ロッカーで色と交かんしよう", -- GODS-KEIKO-001: 「勝つ」→「けいこ」（同じ長さ）
		"6. みんなが「もう一度」をおすと、すぐ次の試合！",
		"7. ガードのボタン（G）をおしている間は、前からの技を防げる。ハイキックはガードをはじく",
		"8. 「かんたん：ON」なら、連続ボタンを続けておすだけでワンツー・ミドル・ハイ",
		"9. 技はゲームの中だけ。人に向けて使わない",
	},
	note = "モンコンを着けて技を出すと、サンドバッグがゆれるよ！",
	-- TOWN-REALMAP-001: 地図のデータの出典（いちばん下に小さく出す。地図どおりの街を使う時だけ）
	credits = {
		"街: 国土交通省 3D都市モデル PLATEAU 福岡市 令和6年度 を加工して作成",
		"地面の高さ: 国土地理院 標高タイル を加工して作成",
	},
	-- EXPAND-AREAS-003: つないだ 4 地区に実際の道と建物を置いた place では、2 行目をこちらにする
	credit_towns = "地面・道・建物: 国土地理院 標高タイル・最適化ベクトルタイル を加工して作成",
}

-- P1-MOTION-003: 見せる技（試合の外で、技の動きだけを見せる。当たらない）。全員が最初から全部使える（解禁なし）
Config.SHOW_MOVES = {
	button = "技", -- 右上の小さなボタン
	title = "見せる技（当たらないよ）",
	close = "とじる",
	-- 並び順。id は CombatMotionConfig.CLASS_OF にあるものだけ（サーバーの許可リストを兼ねる）
	ORDER = { "jab", "straight", "hook", "uppercut", "lowKick", "middleKick", "teep", "knee", "highKick" },
	-- P1-MOTION-004: つづけて出す技（今ある動きの組み合わせ）。id はこの表の中だけの名前。steps は ORDER にある技
	SEQUENCES = {
		{ id = "oneTwo", name = "ワンツー", steps = { "jab", "straight" } },
		{ id = "oneTwoHook", name = "ワンツー・フック", steps = { "jab", "straight", "hook" } },
		{ id = "shadow", name = "シャドー", steps = { "jab", "straight", "hook", "lowKick", "middleKick" } },
	},
	-- つづけて出すときの、次の技までの間（秒）。技の強さの区分ごと（動きの長さより少し長く）
	STEP_GAP = { jab = 0.36, frontKick = 0.62, smashKick = 0.95 },
	-- P1-MOTION-004: 見せるだけの動き（あいさつ・よろこび）。id は CombatMotionConfig.SHOWS にあるものだけ
	EXTRA = { "bow", "guts", "clap", "wai", "waikru" }, -- P2-WAIKRU-001: ワイ・ワイクルーを足した
	EXTRA_LOCK = 1.2, -- 秒。見せるだけの動きのあいだは、次を受け付けない（動きの長さ）
	EXTRA_LOCKS = { wai = 1.4, waikru = 6.2 }, -- P2-WAIKRU-001: 長い動きは、その長さのあいだ次を受け付けない
	-- P2-WAZA-001: 当てたことのある技の目印（ボタンの名前の前に付ける。色だけに頼らない）。使える・使えないは分けない
	mark = "★",
	hint_default = "★は試合で当てた技",
	-- 技のひとこと（ゲームの中での見た目の説明だけ。本物の打ち方のコツ・スタジオの案内は書かない）
	HINTS = {
		jab = "ジャブ：前の手を真っすぐのばす",
		straight = "ストレート：後ろの手を真っすぐのばす",
		hook = "フック：横から回すパンチ",
		uppercut = "アッパー：下から上へつき上げる",
		lowKick = "ローキック：低いキック",
		middleKick = "ミドルキック：横から回すキック",
		teep = "前げり：足のうらで前へおす",
		knee = "ひざげり：ひざを前に上げる",
		highKick = "ハイキック：高く回すキック",
		oneTwo = "ワンツー：ジャブとストレートを続ける",
		oneTwoHook = "ワンツー・フック：3 つ続ける",
		shadow = "シャドー：一人で技を続ける",
		bow = "礼：始めと終わりのあいさつ",
		guts = "ガッツポーズ：やったね！のポーズ",
		clap = "はくしゅ：ナイス！を送ろう",
		wai = "ワイ：タイのあいさつ。むねの前で両手を合わせる",
		waikru = "ワイクルー：試合の前に、先生と家族に感謝するおどり（ゲームの形は、かんたんにしたもの）",
	},
	INTERVAL = 0.8, -- 秒。これより短い間隔の連打は捨てる（サーバー・クライアントとも）
	-- P2-COMBO-001: コンビノート（見せる技パネルの「コンビ」のページ）。当てたことのあるコンビだけ出す。
	-- まだのコンビは、わくも「？」も出さない。全部でいくつあるか・あといくつかも出さない
	NOTE = {
		button = "コンビノート", -- 技のページから開くボタン
		back = "技にもどる",
		title = "コンビノート",
		hint = "おすと、その動きを見せられるよ",
		empty = "試合で技を続けて当てると、ここにのるよ",
		secret = "ひみつ", -- ひみつのコンビの印（色だけに頼らない）
		step_join = " → ", -- 技の並びのつなぎ
	},
}

-- P2-LORE-001: コーチのひとこと（docs/phase2/FUKUOKA_MUAYTHAI_DESIGN.md 4-2・1 段目）。ムエタイと福岡の本当の話を 1 行ずつ。
-- 文の表は Shared/LoreBook（Claude の案・オーナーとコーチの確定待ち）。出す場面: 1 人の練習の始まり・結果の画面・街の地区に入ったとき・行事のあいだ。
-- 戦っているあいだは出さない。クイズ・ごほうび・保存なし（ノートとバッジは 2 段目）。false で出さない
Config.LORE = {
	ENABLED = true,
	COOLDOWN = 90, -- 1 人に、この秒に 1 つまで
	CHECK_SECONDS = 1, -- 街の地区の見回りの間かく
	DISTRICT_DELAY = 4.5, -- 地区に入ってから出すまでの秒（地区の色のふち・街の案内のあと）
	-- BRUSH-TEXT-001: 1 人の練習の始まりには出さない（字が重なってコーチの体がかくれていた）。true で前と同じ（7 秒後に出す）
	PRACTICE = false,
	-- BRUSH-LORE-001: 結果の画面の「よかった1つ」が決まった文になった回は、その吹き出しにジムのムエタイの話を出す
	-- （練習の始まりに出さなくなった gym だけの話の、出る場所。吹き出しは 1 つのまま）。false で前と同じ（決まった文）
	IN_GOODPOINT = true,
	PRACTICE_DELAY = 7, -- PRACTICE = true のとき、今月の技の 1 行のあとに出すまでの秒
	RESULT_DELAY = 3, -- 結果の画面が出てから出すまでの秒
	SECONDS = 7, -- 画面に出している秒
	TEXT = {
		title = "ガネーシャの一言",
	},
}

-- TOWN-010（コーチのランドマーク案内・オーナー 2026-12-02）: 1/13 の新しい街のランドマークに近づくと、コーチがそのランドマークの
-- 歴史と「なるほど」の話をする。文と場所の表は Shared/LandmarkBook。1 回の遊びで同じランドマークは 1 回だけ。
-- 戦っているあいだ・街のモンコンのあいだは出さない。保存・ごほうび・クイズなし。false で出さない
Config.LANDMARK_GUIDE = {
	ENABLED = true,
	-- AUTO: 近くにしばらくいると出す（前の決まり）。オーナー 2026-12-10「ランドマークにしばらく滞在するのではなく、
	--   ランドマークのテキストをタップする出すようにして」で false（名前の札 LandmarkTags をタップしたときだけ出す）
	AUTO = false,
	TAG_MAX = 110, -- 名前の札が見える遠さのいちばん外（studs）
	-- 名前の札は、キャラがこの遠さ（studs・水平）より近い名所だけ出す（オーナー 2026-12-10「ランドマークのテキストが多くて見にくいので、
	-- プレイヤーが近づいたらテキストを浮かべてください」）。出るときは下からふわっと上がる。少し遠ざかるまで消さない（TAG_NEAR + TAG_HYST）
	TAG_NEAR = 45,
	TAG_HYST = 8,
	CHECK_SECONDS = 1, -- 見回りの間かく（円の中に 2 回続けていたら出す＝およそ 1〜2 秒立ち止まる・歩いている）
	GAP = 25, -- 1 人に、この秒に 1 つまで（前の話を読み終わる前に次が出ないように）
	TEXT_SCALE = 1.5, -- 話の板の文字（と板）の大きさ（オーナー 2026-12-04「文字が小さいのでいまの1.5倍にして」）
	PAGE_SECONDS = 7, -- 1 ページを出しておく秒（オーナー 2026-12-02 21:48「7秒で次に行くようにして」。「つぎ」で先へ進める）
	-- LM-DETAIL-003（オーナー 2026-12-27「パネルいっぱいに詳細を説明するようにして」）: 文が 1 ページ 150 字ほどになったので、
	-- 1 字あたりこの秒を PAGE_SECONDS に足して出しておく（150 字で 7 + 18 = 25 秒）。「次」で先へ進める
	PAGE_PER_CHAR = 0.12,
	TEXT = {
		coach = "ガネーシャ",
		naruhodo = "なるほど！",
		kick = "キックボクシングで例えると", -- 3 ページ目の題（オーナー 2026-12-04）
		next = "次", -- 左上の小さな板に合わせて短く（2026-12-02）
		close = "×", -- 「✕」(U+2715) は字の形が無く四角に見えたので「×」(U+00D7)（2026-12-02 Studio で確認）
	},
}

-- P2-ZUKAN-001: 福岡ずかん（オーナー 2026-12-03「おすすめの案で進めてください」・提案 proposals-2026-12-03 の⑤）。
-- 名所のコーチの話（LANDMARK_GUIDE）の板に「パシャ」→ ずかんに 1 まい（その回の遊びのあいだだけ・保存しない・数や順位は出さない）。
-- IDS = ずかんに入れる名所（LandmarkBook の id・カードはこの順にならぶ）。最初は博多駅だけ（P2-ZUKAN-001）、
-- P2-ZUKAN-002（オーナー 2026-12-04「図鑑カードも広げて」）で LandmarkBook の 35 か所ぜんぶに広げた。
-- カードの表（子ども向けのひとこと）と裏（大人向けの歴史・行き方）の文は src/shared/ZukanCards.luau。
Config.ZUKAN = {
	ENABLED = true,
	IDS = {
		"lm_station", "lm_canal", "lm_yatai", "lm_kushida", "lm_sumiyoshi", "lm_rakusui", "lm_tochoji",
		"lm_redbrick", "lm_hakozaki", "lm_airport", "lm_fishmarket", "lm_porttower", "lm_yanagibashi", "lm_tenjin",
		"lm_chikagai", "lm_castle", "lm_ohori", "lm_artmuseum", "lm_yusentei", "lm_tower", "lm_dome", "lm_ezo",
		"lm_citymuseum", "lm_beach", "lm_uminaka", "lm_tenmangu", "lm_kamado_ge", "lm_homan", "lm_kamado_jo",
		"lm_kasuga", "lm_futami", "lm_keya", "lm_shiraito", "lm_munakata", "lm_miyajidake",
	},
	TEXT = {
		pasha = "図鑑へ",
		got = "図鑑に 1 まい！",
		button = "図鑑",
		title = "福岡図鑑",
		back = "もどる",
		close = "×",
		flip = "うらを見る", -- カードの表 → 裏（歴史と行き方）
		front = "表を見る",
		go = "行き方：",
	},
}

-- COACH-LOOK-001: コーチの見た目（オーナーの別のゲーム「アンカレッジの神々のキック」のガネーシャ・オーナーのキャラクター）。
-- 2026-12-02 アップロード（オーナーのアカウント・審査 Approved・元データ assets/meshes/coach/ と assets/textures/coach/）。
-- PARTS_MODEL（15 個の R15 の部品）と TEXTURE はいっしょに入れかえる（UV がその画像に合わせてある）。ENABLED = false で今までのマネキンにもどる。
Config.COACH_LOOK = {
	ENABLED = true,
	PARTS_MODEL = 79853607026292, -- Model「Coach_Ganesha_R15_skin」（15 部品・骨つき・1.2 万三角形・高さ 5.5 studs）
	TEXTURE = 92428057051959, -- HERO-CHARS-001: 作りこんだ色の画像（1024・同じ並びの UV。前は 104893387984112）
	PORTRAIT = 83623060289903, -- 名所の話の板の顔（256・Decal 95781215944073 の中身）
}

-- GEAR-REAL-001（オーナー 2026-12-02「グローブ、モンコン、パープラチアット、トランクスも実物のような質感を。バリエーションも増やして」）:
-- 装備のメッシュと画像（assets/blender/gear_kit.py・assets/meshes/gear/gear_kit.fbx・assets/textures/gear/）。見た目だけで、当たり・ふっとび・保存の形は変えない。
-- 見本は ReplicatedStorage.Assets.Gear（assets/studio/build_gear.luau が作る）: メッシュ 8 つ（MeshPart・SurfaceAppearance なし）と、
-- Looks.<物>.<柄> の SurfaceAppearance（AlphaMode Overlay = 画像の透明な所はプレイヤーがえらんだ色）。
-- 見本が無い・足りないとき（アップロード前・ENABLED = false）は、今までより作りこんだ部品（球・筒・Leather/Fabric）で出す（GearService・MongkolService）。
-- 向き: 取りこんだメッシュの中では Blender の (x, y, z) = Roblox の (x, z, -y)。Studio で親指が前・モンコンのしっぽが後ろに見えなければ TURN を true に、
-- 左右の手でグローブの親指が外がわに出ていれば SWAP_LR を true にする（PC のスレッドが Studio で確かめる）。
Config.GEAR_REAL = {
	ENABLED = true,
	TURN = false, -- true: メッシュを上下の軸で 180 度回して付ける
	SWAP_LR = false, -- true: 左右のメッシュを入れかえる（グローブ・トランクスの足・パープラチアット）
	-- メッシュの名前（FBX の中の名前と同じ）。center = 原点から見た中心（studs・Roblox の向き。gear_kit.json の roblox_center）
	MESHES = {
		Gear_Glove_R = { center = Vector3.new(0, -0.3, -0.1086) },
		Gear_Glove_L = { center = Vector3.new(0, -0.3, -0.1086) },
		Gear_TrunksWaist = { center = Vector3.new(0, 0.15, 0) },
		Gear_TrunksLeg_R = { center = Vector3.new(0, 0.18, 0) },
		Gear_TrunksLeg_L = { center = Vector3.new(0, 0.18, 0) },
		-- MONGKOL-FIT-001（オーナー 2026-12-04「モンコンを着けるとプレイヤーの頭の後ろにズレている」）: Studio で調べると、
		--   取りこんだモンコンのメッシュは しっぽが -Z（前）にあり、上の「向き」の見こみと前後が逆だった（輪のまん中が 0.7 ほど後ろへずれ、しっぽが顔の前に出ていた）。
		--   そこでモンコンだけ turn = true（上下の軸で 180 度回して付ける）にし、center はメッシュの中の向き（しっぽ = -Z）で書く
		--   Gear_Mongkol2 = 作り直した形（前が低く後ろが高い輪・前の布の巻き・後ろへ長い尾）。Gear_Mongkol = 前の形（place に新しい見本が入るまでの代わり）
		-- MONGKOL-FIT-002: tilt = メッシュに入れた輪のかたむき（度）、tiltFix = 付けるときに前を上げてもどす角度（Studio で前の布が目にかかったので 12 → 6 度に見せる）
		Gear_Mongkol2 = { center = Vector3.new(0, 0.0527, -0.4267), turn = true, tilt = 12, tiltFix = 6 },
		Gear_Mongkol = { center = Vector3.new(0, -0.025, -0.27), turn = true },
		Gear_PraJiad_R = { center = Vector3.new(0.0495, -0.1983, 0) },
		Gear_PraJiad_L = { center = Vector3.new(-0.0495, -0.1983, 0) },
	},
	-- メッシュを作ったときの体の大きさ（R15 の標準の体）。実際の体とくらべて、のばす
	NOMINAL = {
		lowerTorso = Vector3.new(2, 0.4, 1),
		upperLeg = Vector3.new(1, 1.217, 1),
		mongkolRadius = 0.66, -- 頭の輪の真ん中の半径
		praJiadRadius = 0.585, -- うでの輪の真ん中の半径（うでの半分 0.5 ＋ 0.085）
		praJiadArmPad = 0.085,
	},
	GLOVE_SCALE = 1, -- グローブの大きさ（前の球 1.45 とほぼ同じ）
	-- 柄の名前（画像の名前 <物>_<柄>.png と同じ）。モンコンは着けるたびに、この中から 1 つと PALETTE から 1 色をえらぶ
	MONGKOL_PATTERNS = { "white", "gold", "black" },
	COACH_PRAJIAD = { color = "white", pattern = "plain" }, -- コーチの人形のうでの輪
	FALLBACK = {
		GLOVE_MATERIAL = Enum.Material.Leather,
		TRUNKS_MATERIAL = Enum.Material.Fabric,
		TRIM = Color3.fromRGB(250, 248, 240), -- 部品で出すときの白いふち
	},
}

-- P2-MONTHLY-001: 今月の技（フェーズ2の設計 4-1・オーナーの選択 2026-11-24「オススメで」）。
-- 月ごとに 1 つの技を、ジムのかべのボードと見せる技パネルに出し、1 人の練習ではコーチがお題に出す。表示が変わるだけで、
-- その月だけのごほうびは無い（どの技も、いつでも同じように使える）。今月がどの技かは、サーバーの時計（日本の時間）と下の表で
-- サーバーが決める（クライアントの時計・外部通信は使わない）。月が変わったら、次の試合・練習の受け付けのときに切りかえる。
Config.MONTHLY_MOVE = {
	ENABLED = true,
	UTC_OFFSET_HOURS = 9, -- 日本の時間
	-- 12 か月の表（月 → 技の id。id は SHOW_MOVES.ORDER にあるものだけ。無い id の月はボードに出さない）。
	-- **Claude の案（2026-11-24）。中身は Ryota さんとコーチが、ジムのクラスの予定と合わせて決める（設計 7 章の 5）。**
	-- 案の考え方: 4 月（新学年）に基本のジャブから始め、パンチ → キック → ひざ → ハイキックの順。1〜3 月はふり返り。
	TABLE = {
		[4] = "jab",
		[5] = "straight",
		[6] = "lowKick",
		[7] = "middleKick",
		[8] = "teep",
		[9] = "hook",
		[10] = "knee",
		[11] = "uppercut",
		[12] = "highKick",
		[1] = "jab",
		[2] = "straight",
		[3] = "middleKick",
	},
	board_title = "今月の技", -- ジムのかべのボード（技の名前だけ。現実のジム・クラスにふれる文は書かない）
	tag = "今月", -- 見せる技パネルの、その技のボタンの前に付ける小さな字
	coach_line = "今月の技は %s！", -- 1 人の練習で、コーチが最初に言う 1 行（%s は技の名前）
	-- ボード（図面座標 m）: 正面の壁（X 1.64〜3.98）の内側・リングの北、モニター（床から 2.1〜2.7m）の上で 0.1m あける（2.8〜3.4m）。文字は南向き（ジムの中から見える）
	BOARD = { x = 2.90, h = 2.0, y = 0.83, width = 2.0, height = 0.5 }, -- GYM-105: モニターを図面の高さ（下のはし 2.57m）にしたので、その下へ
	ATTRIBUTE = "MonthlyMove", -- ReplicatedStorage の属性（今月の技の id。無ければ ""）
}

-- P2-MOBILE-001: スマホだけに出すボタンの字
Config.MOBILE = {
	TEXT = {
		menu = "メニュー",
		menu_close = "とじる",
		train_open = "ガネーシャと\n練習", -- BRUSH-COACH-001: 板の題に合わせた。PLAY-REVIEW-001: 横はば 92 では「練」と「習」の間で切れたので、ことばの切れ目で 2 行に
		train_close = "とじる",
	},
}

Config.REPORT_UI = {
	title = "Roblox で通報",
	sub = "変な人や言葉を見つけたとき",
	steps = {
		"1. まず、おうちの人に言ってね",
		"2. 画面の左上のメニューのボタンをおす",
		"3. Report（通報）を選ぶ",
		"4. プレイヤー名と、悪かったことを選んで送る",
	},
	note = "このゲームには、メールやリンクはありません。",
}

-- P0-SAFETY-003: 「スタッフに知らせる」（通報の案内から、決まった選択肢を 1 つ選ぶと、運営の Slack に知らせる）。
-- **既定は OFF。** ON にする前に、オーナーが HTTP の許可・Secret の登録・保護者向けの説明の確認を済ませる（src/server/ReportNotifyService.luau の冒頭）。
-- 自由に書く欄は作らない。プレイヤーの名前・ID は Slack に送らない（REPORT-WHO-001: Roblox の中の記録にだけ残し、Slack には受付番号）。
Config.REPORT_NOTIFY = {
	ENABLED = true, -- 2026-11-23 オーナー「Slack通知もONにして」。HTTP の許可と Secret の登録が無いと「今は知らせられなかったよ」になるだけ
	SECRET_NAME = "SLACK_REPORT_WEBHOOK", -- Creator Hub の Secrets の名前（中身は Slack の Webhook の URL の「/services/」より後ろ）
	URL_PREFIX = "https://hooks.slack.com/services/",
	MENTION = "<!here>", -- Slack のメンション（例: <!here>・<!channel>・<@メンバーの ID>）
	PLAYER_INTERVAL = 60, -- 秒。1 人がつづけて送れる間隔
	PLAYER_MAX = 3, -- 1 人がこのサーバーで送れる数（UserId で数える。入り直しても戻らない）
	SERVER_MAX_PER_HOUR = 20, -- サーバー全体で 1 時間に送る上限（送れなかった分は数えない）
	MAX_IN_FLIGHT = 2, -- 同時に送る数の上限
	PAUSE_ON_429 = 30, -- 秒。Slack が 429 を返し、待つ秒数が分からないとき
	-- REPORT-WHO-001: だれが押したかの記録（Roblox の DataStore だけ。Slack には出さない）
	RECORD_STORE = "StaffReports_v1", -- Creator Hub のデータストアで見る名前。キーは受付番号（例 20261214-K7MX）
	RECORD_DAYS = 30, -- 記録を残す日数。これより古い日の番号は、サーバーが起きたときに消す
	RECORD_MAX_OTHERS = 30, -- 記録に入れる「同じサーバーにいた人」の上限
	CLEANUP_START_DELAY = 90, -- 秒。サーバーが起きてから古い記録を消しはじめるまで
	CLEANUP_PAGE = 50, -- 古い記録を消すとき、1 回に一覧で取るキーの数
	RECORD_TRIES = 3, -- 受付番号が同じ日にもう使われていたとき、別の番号でやり直す回数
	CLEANUP_GAP = 6, -- 秒。消す・一覧を取る 1 回ごとの間（DataStore の上限を使いすぎない）
	-- 選択肢（label: 子どもの画面・staff: Slack に出す運営向けの文）
	REASONS = {
		{ id = "words", label = "変な名前や言葉を見た", staff = "へんな名前・ことばを見た" },
		{ id = "target", label = "しつこくねらわれた", staff = "しつこくねらわれた" },
		{ id = "scary", label = "こわい・いやなことがあった", staff = "こわい・いやなことがあった" },
		{ id = "other", label = "その他、こまった", staff = "その他困った" },
	},
	-- REPORT-CARE-001（オーナー 2027-01-02「1と2を作る」）: 種類をえらんだあとに「何のことか」を 1 つだけたずねる。
	-- きっかけ: 種類だけでは、何について押したのかが運営に分からなかった。
	-- 答えなくても SECONDS 秒たつ・とじる・ぬけると、「答えなし」で今までどおり送る（通報を落とさない）。CANCEL を選んだ時だけ送らない。
	-- ENABLED = false でたずねない（すぐ送る）
	ASK = {
		ENABLED = true,
		SECONDS = 20, -- 答えを待つ長さ
		-- label: 子どもの画面・staff: Slack に出す運営向けの文
		TARGETS = {
			{ id = "player", label = "ほかのプレイヤー", staff = "ほかのプレイヤー" },
			{ id = "foe", label = "神さま・はにわ・ガネーシャ", staff = "ゲームの相手（神さま・はにわ・コーチ）" },
			{ id = "screen", label = "画面の文字や そうさ", staff = "画面の文字・そうさ" },
			{ id = "cancel", label = "まちがえておした（送らない）" }, -- CANCEL
		},
		CANCEL = "cancel", -- この id は「送らない」
		SKIP = "skip", -- 「とじる」（答えなしで、すぐ送る）
		title = "何のことか、教えてね",
		sub = "当てはまるものを 1 つ選んでね",
		note = "答えなくても、スタッフにはとどくよ",
		close = "とじる",
		text_cancelled = "送らなかったよ。こまったら、いつでも知らせてね",
	},
	-- REPORT-CARE-001: REASONS の種類を選んだ子を、その場で守る。「やめる」と同じくモンコンを外し（人・神さま・はにわの技が当たらなくなる）、
	-- SECONDS 秒は街の乗り物にもふっとばされない。自分で「たたかう！」をおすと、守りは終わる（守られたまま戦えない）。
	-- 送る回数の上限をこえていても守る。ENABLED = false で前と同じ
	PROTECT = {
		ENABLED = true,
		SECONDS = 180,
		REASONS = { scary = true, target = true },
		text = "だいじょうぶ。%d分間は、だれの技も当たらないよ。「たたかう！」をおすと、また戦えるよ",
	},
	QUEUE_SECONDS = 35, -- 同時に送る数（MAX_IN_FLIGHT）が空く・Slack の「待って」（429）が終わるのを待つ長さ
	CLOSE_SECONDS = 20, -- サーバーが閉じるとき、送り終わるのを待つ長さの上限
	open_button = "スタッフに知らせる",
	title = "スタッフに知らせる",
	sub = "当てはまるものを 1 つ選んでね",
	note = "送った人の名前は、スタッフだけが見られるよ。こまったら Roblox の通報も使ってね",
	close = "とじる",
	text_sending = "スタッフに送っているよ…",
	text_sent = "スタッフに送ったよ。番号は %s。すぐに見られないこともあるから、Roblox の通報も使ってね。おうちの人にも言ってね",
	text_failed = "今は知らせられなかったよ。Roblox の通報（Report）を使ってね",
	text_wait = "少し待ってから、もう一度おしてね",
	text_limit = "ここでは、もう知らせたよ。Roblox の通報（Report）を使ってね",
}

-- Cluster 写経（AST-INT-201・Vault 48）。Config.WORLD とは別に足したもの。WORLD は変更していない -----------
-- 座標規則（人間の決定 2026-11-18・本物のジムと左右を合わせる）:
--   Unity/CCK (x, y, z) m -> Roblox ORIGIN + (-x, y, z) / METERS_PER_STUD studs。x の符号だけ反転・z は同じ（-Z がジム正面）。
Config.CCK = {
	METERS_PER_STUD = 0.28, -- 1m ≒ 3.571 studs（48）
	-- GymLobby を置く Roblox 側の原点（図面ベースのジム ORIGIN z=800 と重ならない場所）。SPAWN_HERE=false のときだけ使う
	ORIGIN = Vector3.new(0, 0, 400),
}

-- P2-JUMP-001: 3 段ジャンプ（オーナー 2026-11-30「ジャンプは3段ジャンプまでできるようにして」）。ジムのリングでも街でも同じ。
-- 地面からのジャンプのあと、空中で EXTRA 回まで、もう一度とべる（パソコン・スマホのジャンプボタン・コントローラー）。クライアントの AirJump だけ。
-- ダメージ・ゲージ・ふっとびの数値（§8-SMASH の凍結値）とリングアウトの判定は変えない。ENABLED = false で今までの 1 回だけのジャンプ
Config.AIR_JUMP = {
	ENABLED = true,
	EXTRA = 2, -- 空中でとべる回数（地面のジャンプと合わせて 3 段）
	POWER_RATIO = 1, -- 空中のジャンプの強さ（地面のジャンプの何倍か）。1 = 地面と同じ高さまで上がる
	GAP = 0.25, -- 秒。押しっぱなしで一気に 3 回とばないよう、1 回ごとにこれだけあける
}

Config.WORLD_CLUSTER = {
	-- true（既定・人間の決定 2026-11-18「以前の実装は破棄」）: Cluster のジム（GymLobby）とコライダーを置く。
	-- false: Cluster 版のジムを置かない。GymLobby が ReplicatedStorage.Assets に無いときも置けない（WorldBuilder が warn する）
	ENABLED = true,
	SPAWN_M = Vector3.new(0.35, 0.05, -7.15), -- 48: Yaw 0°（+Z 向き）
	RING_CENTER_M = Vector3.new(4.2, 0, 2.6),
	RING_FIGHT_SIZE_M = 5.25, -- コライダー真実（Ring_Top_Real_Sponsor_Mat_Texture）
	ROOM_INNER_HALF_M = Vector3.new(10.81, 0, 8.56), -- 当たりの壁の位置。GymLobby の壁（厚 0.56m）の内側の面
	STA_Z_MIN_M = -6.0, -- ST-A 南限（M1 対戦・モンコンはここより +Z 側）
	STB_ENTER_Z_M = -8.7, -- ST-B 開始（AST-INT-301 で使う。ここでは未使用）
	SIDEWALK_CENTER_M = Vector3.new(0, -0.055, -12.25), -- AST-INT-301 で使う（未使用）
	SIDEWALK_SIZE_M = Vector3.new(29, 0.1, 7.5), -- AST-INT-301 で使う（未使用）
	KILL_PLANE_Y_M = -6.0, -- 落下 KO（床上面からのオフセットの実測は未了）
	-- 仮置き: 48 は Z-Podium（灰色台座）の座標が未確定。リング手前（スポーン側）に置く。MCP/clusterControl で実測して差し替える
	MONGKHON_STAND_M = Vector3.new(4.2, 0, -1.7),
}

-- 設計図面から起こしたジム（GYM-002〜・Vault 52/53）。座標: Roblox = ORIGIN + GymPlan.planVector(X, 高さ, Y)（GYM-101: 水平は √2 倍。X=東・Y=南・鏡像なし。正面が -Z）。
-- Config.WORLD_CLUSTER（Cluster 版・x を反転）とは別の規則。置き換えは GYM-005。
Config.GYM_PLAN = {
	-- true（既定）: 図面ベースのジム躯体（GymShell）を ORIGIN に置く。Cluster 版（ORIGIN z=400）と重ならない場所
	ENABLED = true,
	-- GYM-105: 図面の 1 倍に戻すと扉が動くので、街の原点（39.42, 784.85）が変わらないように、ジムの原点のほうを動かした。
	-- 街の原点 = 主扉の中心の X（図面 7.805m）と、ホールの北のふちの Y（図面 -3.00m）。前は (0, 0, 800) で √2 倍だった
	ORIGIN = Vector3.new(7.805 * (math.sqrt(2) - 1) / 0.28, 0, 800 - 3 * (math.sqrt(2) - 1) / 0.28),
	-- true（既定・GYM-005・人間が推奨案で進める指示 2026-11-18）: 図面ベースのジムを遊ぶ場所の中心にする。出現場所がジム（リングの南の床）になり、
	-- FightReady・モンコン台・ふっとび判定の基準がこのジムのリングになる。Cluster 版（WORLD_CLUSTER の ORIGIN z=400）は作らない（コードは残す）。
	-- false にすると Cluster 版のジムが遊ぶ場所になる（旧ロビーは 2026-11-19 に撤去した）
	SPAWN_HERE = true,
	LIGHT_SHADOWS_MAX = 3, -- ジムの影つき SpotLight の上限（モバイル配慮）
	-- GYM-104: ジムの作り込みの部品（壁の目地・棚のグローブ・時計・観葉植物など。見た目だけ・当たりなし）。false で出さない（重いときの切りかえ）
	DECOR = true,
	-- LOOK-REAL-001: 壁の縦のパネルの目地（オーナー「目地を入れて」2026-12-03）。910 mm ごとの細い半透明の線の画像を、
	-- ターコイズの壁（Wall_*・FacadeWall_*）の縦の 4 面に貼る。部品は増えない（Texture だけ）。false で出さない
	WALL_SEAM = {
		ENABLED = true,
		TEXTURE = "rbxassetid://72611069692068", -- 256x32・左の 3px が濃い線（Approved・2026-12-03）
		PANEL_M = 0.91, -- パネルの幅（実物の m）
	},
}

-- TOWN-001: ジムの外の「福岡の街」（歩いて回れる小さな福岡の街。オーナーの指示 2026-11-23）。
-- 見た目と当たりだけ（遊びのルール・保存・通信には関係しない）。ジムの窓側の扉を開けて、その先に置く（FukuokaTown）。
-- 看板は地名だけ（小 5 までに習う漢字は漢字で、それ以外はひらがな）。実在の店・会社の名前やロゴは出さない
Config.FUKUOKA_TOWN = {
	ENABLED = true, -- false にすると街を作らず、扉も閉じたまま（今までどおりジムだけ）
	-- YATAI-PLACE-003（Ryota 2026-12-14「ジムを出て屋台が点在しているので、屋台は博多と中洲のみに集めてください」）:
	-- false で、扉の前の広場（FukuokaAreas.plaza）に屋台 3 台を置かない。屋台は中洲の列（Town13Hakata・10 台）だけ。true で前と同じ
	PLAZA_YATAI = false,
	-- TOWN-COLLIDE-001（Ryota 2026-12-13「当たり判定がなくすり抜ける建物や山があるので、すり抜けるところはないようにして。」）:
	-- 街を作ったあと（S 倍に広げたあと）、見えているのに体（PlayerBodies）と当たらない大きな物に当たりをつける（サーバーの TownSolidify）。
	-- 上から STEP の格子で「見た目の面」と「体が立てる面」をくらべ、見た目が TOL より上にある点（すりぬける点）の広さが
	-- MIN_W × MIN_W（13 倍の体の幅）以上の物だけ直す。数は実寸の街（studs）。1/13 の街では S / 13 倍にする（TOL だけは同じ・体は 1 倍）。
	--   箱の部品（Part・WedgePart など）: 当たりの形と見た目が同じなので、その部品の CanCollide を true にする。
	--   メッシュ（MeshPart と 2048 studs をこえる TownScaleMesh の入れ物）: CanCollide は付けない（Codex PR #349 P1: 当たりの形は
	--     CollisionFidelity〔Box なら全体の外箱〕なので、くぐる門・通路・斜面が箱のかべになる）。かわりに同じメッシュの細かい形
	--     （AssetService:CreateMeshPartAsync・PreciseConvexDecomposition。ゲームの中では EditableMesh が使えないため）の写しを遠くに置いて
	--     上と下からレイをうち、列ごとの「中身のある高さの区間」を出して、区間の上の面に体の当たりが無い所にだけ見えない当たり（CollideFill）を足す。
	--     区間のあいだ（門の下・ひさしの下・通路）は空けたまま。今ある通路・斜面の当たりは残す。
	--     格子（マス）は上から見た広さで決める: BIG_AREA studs² 以上（山なみ）は CELL、MID_AREA 以上は CELL_FINE、ほか（門・社殿など）は CELL_SMALL。
	--     斜面（マスの中の高さの差が FLAT_STEP をこえ、かたむきが MAX_SLOPE まで）は、上の面を斜面にそろえた板（歩いて登れる）。
	--     それより急な所（がけ・かべ）は平らな箱。上の面は見た目より SINK 下。板の厚さは MIN_T 以上。
	--     2048 までのメッシュ（MeshPart）は、細かい形（PreciseConvexDecomposition）の写しを見えない当たりとしてそのまま置く
	--     （すりぬける広さが MIN_W の四角の SHAPE_FRAC 倍から・ふちもふくめて数える）。箱を立てるのは 2048 をこえる入れ物だけ。
	--     山・丘（区間が 1 つで下に見た目がない所）は、平面からのずれが FIT_TOL までの大きな四角を 1 枚の板にする（板の数をおさえる）。
	--     となりのマスと同じ面（高さの差が MERGE_TOL まで）で、下の高さも近ければつなぐ。どの箱も各辺 MAX_SIZE 以下（Codex PR #349 P2: 2048 の上限）。
	--   ふち（のき・ひさし）の EDGE の帯だけがすりぬける物は直さない（建物の当たりの箱が、のきより少し小さいだけ）。
	--   当たりの箱と箱のつぎ目（はば 0 の線）は、体が落ちないので数えない: すりぬける点は、まわり 4 方向に GAP ずらしても当たりの面が低い点だけ。
	-- SKIP（名前の一部）と SKIP_FOLDERS の物は今のまま（木・草・水・光・線・旗・小物・人の大きさの物・くぐる門やアーケード・乗り物）。
	-- ENABLED = false で前と同じ（見た目だけの物はすりぬける）。残りを数える台本は assets/studio/check_town_collide.luau（同じ決まり）
	-- TOWN-COLLIDE-002: 上の調べ方は約 40 秒かかるので、結果を place の ServerStorage.TownCollideBake に前もって入れておき、起動時は置くだけ
	-- （0.1 秒もかからない）。街の見た目・この COLLIDE の数を変えたら assets/studio/bake_town_collide.luau で作り直して place を保存する
	-- （作り直さないと、起動時に warn が出て約 40 秒の調べ方にもどる）
	COLLIDE = {
		ENABLED = true,
		STEP = 8,
		TOL = 6,
		MIN_W = 26,
		EDGE = 6,
		GAP = 1,
		CELL = 32,
		CELL_FINE = 8,
		CELL_SMALL = 4,
		BIG_AREA = 5000000,
		MID_AREA = 400000,
		MERGE_TOL = 4,
		SINK = 1,
		MIN_T = 1,
		FLAT_STEP = 1,
		MAX_SLOPE = 1.5,
		MAX_SIZE = 2000,
		FIT_TOL = 3,
		SHAPE_FRAC = 0.25,
		-- 今ある斜面の板（宝満山）の上にのる山なみ（名前の一部）: 細かい形の写しを SLOPE_SINK 下げて置く（同じ高さで重なると斜面に段ができる）
		SLOPE_MESHES = { "Dazaifu_Main_2", "Dazaifu_Main_4" },
		SLOPE_SINK = 3,
		EDGE_FILL = { "Dazaifu_Main" }, -- 山なみ（名前の一部）: はしのがけの上のふちの帯にも箱を足す
		SKIP = {
			"Water", "Wave", "Leaf", "Leaves", "Tree", "Grass", "Flower", "Bush", "Hedge", "Season", "Sakura", "Momiji", "Ginkgo",
			"Light", "Lamp", "Neon", "Glass", "Window", "Night_", "Line", "Crossing", "Curb", "Sidewalk", "Road_", "Runway",
			"Flag", "Banner", "Sign", "Label", "Name", "Map_", "Photo", "Cloud", "Steam", "Smoke", "Fx", "Shadow",
			"Lantern", "Chochin", "Wire", "Cable", "Fence", "Rope", "Shimenawa",
			"palm", "Palm", "lounger", "bush", "Gift", "Kazariyama", "Yamakasa", "Toro", "Post", "Catenary",
			"Arcade", "Romon", "Sanmon", "Torii", "Gate", "BackToGym", "Ferry_",
		},
		SKIP_FOLDERS = { LandmarkNames = true, TownMap = true, Waves = true, NightLights = true, Scenery = true, Events = true },
	},
	-- TOWN-REAL1X-001（Ryota 2026-12-13「いまの街並みを1倍のものと入れ替えてください。いつでも戻せるようにしておいて」）:
	-- 1/13 の街をまるごと SCALE 倍に広げ、1 倍の体で歩ける実寸の街にする（中心はジムの扉＝街の原点・ジムは 1 倍のまま）。
	-- ENABLED = false で今までの 1/13 の街とまったく同じ。TILE = 広げる前に、これより長い箱を切る長さ（広げたあと 2048 studs の上限をこえないように）
	-- ATMOSPHERE = 13 倍の街のもや（遠くが 13 倍遠くなるので、1/13 の街の 0.36・1.6 のままだと、となりの地区まで白くかすむ）。見た目だけ
	-- TOWN-REALMAP-001（オーナー 2026-12-31）: 地図どおりの福岡（百道〜博多駅 8.0 × 3.2 km・1 倍 = 実寸・server/RealCity）。
	-- ENABLED = false で今までの街のまま（ServerStorage.RealCity が無い place でも、今までの街のまま）。
	-- ジムの扉の場所・名所の場所・乗り物の道すじは、地図のデータから作った物なので、コードに入れない（ServerStorage.RealCity の Places・Traffic）
	-- SIZE = 街の範囲（表の座標・studs）。まわりに見えない壁を立てる
	REALMAP = {
		ENABLED = true,
		SIZE = { x0 = -14285, x1 = 14285, z0 = -5714, z1 = 5714 },
		CONNECTED = true, -- EXPAND-AREAS-002: 大橋・荒江・4 つの市と郡を、地図の位置に置いて道でつなぐ
		WALL_HEIGHT = 900,
	},
	REAL1X = {
		ENABLED = true,
		SCALE = 13,
		TILE = 150,
		ATMOSPHERE = { DENSITY = 0.26, HAZE = 0.9 },
		-- TOWN-REAL1X-002（段階 2・設計書「実寸の福岡メタバース」3 章・6 章の 1）: 街の中だけ、1 倍と 13 倍を切りかえる。
		-- 決めるのはサーバー（SizeService）。クライアントは TownSize へ "toggle" の 1 語だけ送る。ジムの中・スパーの間は 1 倍のまま（変えられない）。
		-- ジムを出て街に入ったら、かならず 1 倍から（Ryota 2026-12-13「ジムを出ると、プレイヤーは1倍サイズから始まるようにして」）。
		-- 数は試作（experiments/real_block の RealBlockSpec.SIZE）と同じ。ENABLED = false でボタンも出ず、今の街と同じ
		SIZE = {
			ENABLED = true,
			GIANT = 13, -- 大きい方の倍率
			GROW_TIME = 1.5, -- 大きくなるのにかける秒
			SHRINK_TIME = 1, -- 小さくなるのにかける秒
			REQUEST_GAP = 0.6, -- 同じ人の願いを受ける間かく（連打の制限・サーバー）
			-- 13 倍の歩く速さ（1 倍の何倍か）。TOWN-WALK-001（Ryota 2026-12-14「大きいときに歩くスピードが遅いので修正してください。」）:
			-- 前の 3.6（√13）では体の 13 倍に対して 1 秒に進む体の数が 1 倍の約 1/4 で、ふつうの Animate の足の動きも約 1/4 のおそさになっていた。
			-- ジャンプ（TOWN-JUMP-001）と同じく「1 倍の動きをそのまま 13 倍」にそろえる（1 秒に進む体の数が 1 倍と同じ）
			WALK_RATIO = 13,
			JUMP_RATIO = 13, -- 13 倍のジャンプの高さ（体に合わせて 13 倍）
			FLOOR_SKIP = 1, -- あきを調べる箱の下のはしを、足もとからこれだけ上げる
			FOOT_MARGIN = 1.3, -- あきを調べる四角 = かべに当たる部品のはば × これ
			-- FIX-HUD-OVERLAP-001: 囲む箱ではなく本当の形であきを調べる「広場の当たり」（前もって作った当たりの元のメッシュの名前）。
			-- モールの広場（木・ベンチ・街灯・花だんを 1 つにまとめたメッシュ）は、囲む箱が広場の全部をおおうので、どこでも「ここではせまいよ」になり、
			-- 広場のロボ ナカマル（札「大きくなって当てると動きだす！」・ROBOT-GIANT-FIT-001）の前で大きくなれなかった（確認 2026-12-29）。
			-- ここに名前のない部品（建物・ほかの当たり）は前と同じ調べ方のまま。空の表にすると前とまったく同じ
			OPEN_GROUND = { "Town13Mall_Plaza", "RealGround" }, -- RealGround = 地図どおりの街の地面（TOWN-REALMAP-001）
			CAMERA_MIN = 0.5, -- カメラの近さの下限（1 倍のとき。大きさをかける）
			CAMERA_MAX = 128, -- カメラの遠さの上限（1 倍のとき。大きさをかける。ただし CAMERA_CAP まで）
			CAMERA_CAP = 800,
			STEP_TIME = 0.62, -- 13 倍の足音の間かく（秒）
			SHAKE = 2, -- 本人の画面のゆれ（studs・1 歩ごと。着地は 2 倍）
			STEP_SOUND = "rbxasset://sounds/action_jump_land.mp3", -- Roblox に入っている音（アップロードなし）
			STEP_HEAR = { near = 120, far = 900 }, -- 足音: near までは同じ大きさ、far で聞こえなくなる
			STEP_MIN_SPEED = 8,
			STEP_MAX_FALL = 15,
			STEP_FLOOR_GAP = 0.5,
			COLLISION_GROUP = "TownWalkers", -- 街を歩く体どうしは、すりぬける（13 倍の体が 1 倍の子を押しのけない）
			-- TOWN-JUMP-001（Ryota 2026-12-13「小さいときにジャンプ力が低く、大きいときは重力が低くなっているので統一してください。」）:
			-- 実寸の街では、1 倍も 13 倍も「体の高さの BODIES 倍の高さ・同じ空中の時間」のジャンプにそろえる。
			-- 1 倍 = BODY_HEIGHT × BODIES studs。13 倍 = その 13 倍の高さで、空中だけ自分の体に重力の 13 倍の力（クライアントの BodyGravity）。
			-- 13 倍は 1 倍の動きをそのまま 13 倍にした動きになる（上がる速さ ×13・重さ ×13 → 空中の時間は 1 倍と同じ）。3 段ジャンプも同じ高さ。
			-- 使うのは街の中で、スパー・神さま・ロボとの勝負をしていない間だけ。ジム・勝負の間は今までのジャンプ（Workspace.Gravity は変えない）。
			-- ENABLED = false で前と同じ（1 倍はふつうのジャンプ・13 倍は高さ 13 倍で重力はそのまま）
			JUMP = {
				ENABLED = true,
				BODIES = 2.0, -- ジャンプの高さ = 体の高さのこの倍（1 段）
				BODY_HEIGHT = 5, -- 1 倍の体の高さ（studs）
			},
			-- ONBOARD-SIZE-001（オーナー 2026-12-22 の改善ループ）: はじめての体験（属性 GiantTry）の間は「小さく」を受けつけず、ボタンも出さない。
			-- 行動の記録（版 744・体験が始まった 23 回）で、6 回が体験の間にボタンで 1 倍にもどり（1 倍ではビルを 1 発でこわせない）、
			-- 体験が終わっていた。体験が終われば今までどおり使える。false で前と同じ
			TRY_KEEP = true,
			-- RUSH-KEEP-001（オーナー 2026-12-23 任務書「初回完走率 50%」・12/25 朝の確認）: 体験のあと、はじめてのラッシュが終わるまで（属性 FirstGoal・
			-- 長くても 90 秒）も「小さく」を受けつけず、ボタンも出さない。行動の記録（版 892・はじめてのラッシュ 54 回）で、15 回が帰らずに回だけ切れて、
			-- 15 回とも「大きく」をおした記録があった（1 倍にもどるとラッシュは終わる）。false で前と同じ
			RUSH_KEEP = true,
			-- RUSH-KEEP-002（オーナー 2026-12-23 任務書「再開率 30%」・12/26 15:00 の確認）: はじめてのラッシュが始まってから、時間いっぱいまで続けた子は、
			-- 2 回目のラッシュが終わるまで（始めなければこの秒まで）も「小さく」を受けつけず、ボタンも出さない（属性 RushKeep）。
			-- 行動の記録（版 962）で、1 回目を終えた子の一部が 3〜4 秒で 1 倍になっていた。その時にかくれていたボタンが出るので、おしてしまうと見た（仮説）。
			-- いちばん長くて、1 回目が始まってから 90 秒（15 秒 ＋ 45 秒の直前に始めた 2 回目の 30 秒）。
			-- 自分で小さくなりたい子も、その間は小さくなれない（「やめる」はいつでも押せて、すぐ外れる）。0 で前と同じ
			RUSH_KEEP_AFTER = 45,
			TEXT = {
				grow = "大きく",
				shrink = "小さく",
				narrow = "ここではせまいよ",
				wait = "今は大きくなれないよ",
				locked = "今はかえられないよ",
			},
		},
		-- TOWN-REAL1X-002: 実寸の街だけの HP100 の戦い（設計書 6 章の 3）。今の街の「3 回ふっとばされると外れる」（FR-2C.8）の代わり（Ryota 承認）。
		-- 技の数字・ふっとびの式は今のまま（Config.SMASH.COMBAT・凍結値 S1〜S8 は変えない）。リング・ジムの試合・街のスパー・神さまは今のまま
		FIGHT = {
			ENABLED = true,
			HP = 100, -- 街のモンコンを着けたときの HP（Humanoid.Health ではなく、サーバーの別の値）
			ATTACK = { [1] = 1.0, [13] = 1.9 }, -- 自分の攻め（大きさごと）
			DEFENSE = { [1] = 1.0, [13] = 1.3 }, -- 相手の守り
			RATIO_MAX = 1.3, -- ふっとびにかける「攻め ÷ 守り」の上限
			BODY_HEIGHT = 5, -- 1 倍の体の高さ（studs・足もとねらいのひざの高さに使う）
			GIANT_WINDUP = 0.45, -- 13 倍の技の出始めのおそさ（秒・足す）
			-- P2-RAPID-001（Ryota 2026-12-23「プレイヤーのパンチやキックを素早く連発できるようにして」）:
			-- 街のモンコン（実寸の街の HP の戦い）の間だけ、次の技を出せるまでの間をこの秒にする（1 倍も 13 倍も同じ）。
			-- 前は Config.SMASH.COMBAT.COOLDOWN（0.35・0.6・1.0）＋ 13 倍は GIANT_WINDUP（0.45）＝ 13 倍のパンチは 0.8 秒に 1 回だった。
			-- 変えないもの: ジムのリングの間かく（§8-SMASH の COOLDOWN）・1 発のダメージ・ふっとび・届く距離・当たるまでの遅れ（WINDUP と、
			-- 13 倍の人への当たりの GIANT_WINDUP）・必殺技の間かく・コーチや神さまの打つ速さ。
			-- GAP は、技の見た目が当たる所（WINDUP 0.08・0.15・0.3）より長くする（当たる前に次の動きで消さない）。
			-- ENABLED = false で前と同じ
			RAPID = {
				ENABLED = true,
				GAP = { jab = 0.2, frontKick = 0.35, smashKick = 0.55 },
			},
			GIANT_SECONDS = 25, -- 街のモンコンの間の 13 倍の上限（秒）
			COOL_SECONDS = 40, -- そのあと 1 倍でいる秒
			-- SOLO-GIANT-001（Ryota 2026-12-17「長く遊べる機能を追加して公開し、最短でリーチ100を達成するPDCAを回してください」）:
			-- 記録（12/12〜12/17）では、外から来た人の 9 割が、ほかの人のいない街で 1 人で遊んでいる。はじめての体験（13 倍でビルを 5 こ）の
			-- すぐあと、25 秒で 1 倍にもどされて 40 秒は大きくなれず、ここで帰る人が多い（2 分以内に帰る人 約 8 割）。
			-- 13 倍の時間の上限は、人どうしの戦いで大きい子が勝ちつづけないための決まりなので、街のモンコンを着けた子が
			-- 自分 1 人の間は数えない（ほかの子が着けたら、のこりの秒から今までどおり数える）。false で前と同じ
			GIANT_FREE_ALONE = true,
			-- PEACE-GIANT-001（オーナー 2026-12-23 18:27 JST 任務書で承認）: ほかの子がいても、人どうしで打ち合っていない間は 13 倍の時間を数えない。
			-- プレイヤーに当てた・当てられた（ガードで止めた・止められたもふくむ）あと SECONDS 秒は、今までどおり数える（25 秒 → 40 秒は 1 倍）。
			-- HP・守り・ふっとび・足もとねらいは変えない。ENABLED = false で前と同じ
			PEACE_GIANT = { ENABLED = true, SECONDS = 10 },
			HIT_LOCK_SECONDS = 8, -- 当てられてから大きくなれない秒
			KNEE = 0.3, -- ひざの高さ（体の高さに対する割合）
			FOOT_HITS = 3, -- 1 倍の子が 13 倍のひざより下にこの回数を
			FOOT_WINDOW = 6, -- この秒のうちに当てると
			WOBBLE_SECONDS = 1, -- 相手はこの秒よろけて、1 倍にもどる
			REST_SECONDS = 2, -- HP 0（ひと休み）からジムの前へもどるまで
			RESPAWN_SAFE = 3, -- もどったあと当たらない秒
			-- SOLO-REST-001（2026-12-17 18 時の確認）: 版 657 の公開後、はじめての体験を 5 こ終える人は 33% → 約 7 割にふえたが、
			-- 3〜4 分で帰る人が多い（23 回のうち 5 回が 3.1〜4.0 分・5 分以上は 1 回）。Studio の確認では、13 倍になって 40〜60 秒で
			-- 大はにわ・神さまに HP を 0 にされ、モンコンが外れてジムの前へもどされる回があった。
			-- 大はにわ・神さま（人でない相手）に HP を 0 にされたときは、ジムへもどさず、その場で 1 倍にもどして HP を全部もどす
			-- （街のモンコンは着けたまま・RESPAWN_SAFE 秒は当たらない）。人どうしのひと休みは今までどおり。false で前と同じ
			FOE_REST_IN_PLACE = true,
			-- REST-GROW-001（オーナー 2026-12-23 18:27 JST 任務書で承認）: 大はにわ・神さまに負けて、その場で 1 倍になった子は、
			-- WAIT 秒たったらサーバーがまた 13 倍にする。大きくなれない時（せまい・近くにほかの子がいる・人に当てられてすぐ）は
			-- RETRY 秒おきに TRIES 回まで やり直して、だめならやめる（「大きく」のボタンはいつでも使える）。
			-- 人に負けた時・モンコンを外した時・街を出た時・自分で「大きく」をおした時はしない。ENABLED = false で自動で大きくするのをやめる
			REST_GROW = { ENABLED = true, WAIT = 3, RETRY = 1, TRIES = 5 },
			PROTECT_SECONDS = 180, -- ひと休みさせた子は、その相手にこの秒当てられない
			FOE_SECONDS = 5, -- 最後に打ち合った相手の頭の上に HP を出す秒（自分の画面だけ）
			TEXT = {
				on = "モンコンを着けたよ！HPが0になるとひと休み",
				rest = "ひと休み！ジムの前からまた遊ぼう",
				rest_here = "ひと休み！小さくなって HP が全部もどったよ。「大きく」でまた行こう！", -- SOLO-REST-001
				hp = "HP %d",
			},
		},
		-- TOWN-REAL1X-002: 13 倍にすると大きすぎる、人の大きさの物（1/13 の街でも 1 倍の子に合わせて作った物）。
		-- 13 倍にしたあと、名前が anchor に合う部品のまわり（with に合う部品）を、その足もとを中心に小さくもどす。
		-- 大きさ = 1/13 の街の大きさ × FACTOR（屋台の屋根が 1 倍の子の頭より上になる高さ・長浜の屋台で約 8 studs）
		PROPS = {
			-- TOWN-SIZE-001: 1.6 → 2.0（屋根の上 約 2.2 m → 約 2.8 m・実物の屋台の高さ。Ryota 2026-12-14「屋台の大きさが他の建物と比べて小さい」）
			-- YATAI-SCALE-002: 2.0 → 2.6（屋根の上 約 2.8 m → 約 3.6 m・のれんの下 約 3.0 m・カウンター 約 1.0 m。Ryota 2026-12-14 16:18
			-- 「屋台が小さいです。他の建物と同じスケールにしてください」。2 階建ての家 7〜9 m とならべて、平屋のお店の大きさに見えるように）
			FACTOR = 2.6,
			GROUPS = {
				-- pack（YATAI-SCALE-002）: 13 倍の間かく（約 84 studs）でばらばらだった中洲の屋台を、列のまん中へ間かく k 倍につめる
				-- （link studs より近い屋台を 1 つの列に。84 × 0.2 ≈ 17 studs = 4.7 m・屋根のはば約 3.6 m の屋台が肩を並べる）
				{ anchor = "^Yatai_%d+$", with = { "^Yatai_", "^Night_YataiLamp" }, pack = { link = 120, k = 0.2 } }, -- 中洲の屋台（Town13Hakata の見た目・当たり・のれん）
				{ anchor = "^lm_nagahamayatai$", with = { "nagahamayatai" } }, -- 長浜の屋台（名所 100 の見た目・当たり・名前の札）
				{ anchor = "^Yatai_Counter$", with = { "^Yatai_" } }, -- 広場の屋台（Luau の箱）
			},
		},
		-- TOWN-REAL1X-002: 写真の台（台・鳥居・看板）は 1/13 の街と同じ大きさにもどし、カメラも台から同じ近さに置く（1 倍の体に合わせる）。
		-- 1 枚に入れる点のうち、台から NEAR（1/13 の街の studs）より近い点（足もと・頭・浜の鳥居）は同じ近さ、遠い点（海のタワー・海）は 13 倍の位置
		PHOTO = { KEEP = true, NEAR = 15 },
		-- TOWN-SIZE-002（Ryota 2026-12-14「建物などオブジェクトサイズをすべて見直して統一してください。」・TOWN-SIZE-001 のつづき）:
		-- 走る乗り物を実物の大きさにする（1 stud = 0.28 m）。1/13 の街の乗り物は 5 studs の子に合わせて、はばと高さが実物の約 3 倍・
		-- 長さが約 1.5〜2 倍だった（13 倍の街で 車 長さ 9.5 m・はば 5.3 m、電車 1 両 30 m・はば 9 m）。
		-- { はば, 高さ, 長さ } の倍率。見た目（TownTraffic）・止まる判定・当たり（TownSmashService のふっとび・こわす）に同じ値を使う。
		-- 走る道すじ・速さ・時刻は変えない。ENABLED = false で前と同じ大きさ
		VEHICLE_FIT = {
			ENABLED = true,
			car = { 0.32, 0.34, 0.46 }, -- 5.3 × 3.9 × 9.5 m → 1.7 × 1.4 × 4.4 m
			bus = { 0.38, 0.39, 0.65 }, -- 6.5 × 7.9 × 16 m → 2.5 × 3.1 × 10.4 m
			train = { 0.34, 0.41, 0.69 }, -- 1 両 8.9 × 8.9 × 29.8 m → 3.0 × 3.7 × 20.6 m（JR・西鉄・大牟田線ふう）
			shinkansen = { 0.34, 0.41, 0.69 }, -- 1 両 37 m → 25.6 m
			plane = { 0.54, 0.54, 0.54 }, -- 長さ 73 m・つばさ 66 m → 39 m・36 m（2 つのエンジンの旅客機）
		},
		-- TOWN-SIZE-001（Ryota 2026-12-14「屋台の大きさが他の建物と比べて小さいです。建物などオブジェクトサイズをすべて見直して統一してください。」）:
		-- 1/13 の街では、人の大きさの物（町家・家・神社・鳥居・灯ろう・山笠・木・自販機など）を 5 studs の子に合わせて実物の 2〜4 倍に作っていた。
		-- 13 倍にすると実物よりずっと大きいので、13 倍にしたあと、それぞれの足もとを中心に f 倍にして実物の大きさにそろえる。
		-- 基準は街の地図と同じ 1 stud = 0.28 m（ドーム・タワー・名所 100・天神のビルは、はじめからこの大きさなので変えない）。
		-- f は「今の高さ（13 倍の街で測った値・assets/studio/audit_town_sizes.luau）→ 実物の高さ」の比。表は docs/proposals/town_size_001/README.md。
		-- ENABLED = false で前と同じ大きさ（屋台は PROPS.FACTOR のまま）
		FIT = {
			ENABLED = true,
			-- こわせる建物（Town13SmashLayout.json の id）。見た目 Brk_<id>・夜の窓・当たり（Town13_<id>・属性 TownId）と、with に合う
			-- 四角の中の部品を、四角の足もと（まん中・y0）を中心に f 倍。こわせる四角（TownSmashService）も同じ f 倍（属性 Fit_<id>）
			BUILDINGS = {
				{ id = "^hk%d+$", f = 0.38 }, -- 博多の町家 21〜23 m → 8〜9 m（2 階建て）
				{ id = "^h%d+$", f = 0.62 }, -- 家と店 11〜14 m → 7〜9 m（4 階の店 21 m → 13 m）
				{ id = "^dh%d+$", f = 0.5 }, -- 太宰府の家 13〜18 m → 7〜9 m
				{ id = "^oh%d+$", f = 0.47 }, -- 大濠の家 14〜19 m → 7〜9 m
				{ id = "^ohboat$", f = 0.5 }, -- 大濠のボートの家 15 m → 7.5 m
				{ id = "^seahouse$", f = 0.25, with = { "^SeaHouse" } }, -- 海の家 23 m → 6 m
			},
			-- Model ごと（基準点 = 足もと）。くり返し部品（Visual.Props）と博多の柳
			MODELS = {
				{ name = "^tree_[abc]$", f = 0.75 }, -- 街路樹 11〜14 m → 8〜10 m
				{ name = "^[Ww]illow$", f = 0.36, with = { "^Willow_Trunk$" } }, -- 柳 25 m → 9 m（Model の外の見えない幹の当たりも）
				{ name = "^plum$", f = 0.22 }, -- 梅 25 m → 5.4 m
				{ name = "^bush$", f = 0.25 }, -- 植えこみ 5.5 m → 1.4 m
				{ name = "^vending$", f = 0.58 }, -- 自販機 3.1 m → 1.8 m
				{ name = "^busstop$", f = 0.57 }, -- バス停の屋根 4.6 m → 2.6 m
				{ name = "^guardrail$", f = 0.6 }, -- ガードレール 1.3 m → 0.8 m
				{ name = "^bicycle$", f = 0.75 }, -- 自転車 長さ 2.5 m → 1.9 m
				{ name = "^manhole$", f = 0.4 }, -- マンホール 1.5 m → 0.6 m
				{ name = "^shop_[ab]$", f = 0.38 }, -- 参道の店 21 m → 8 m
				{ name = "^boat_row$", f = 0.22 }, -- 手こぎボート 長さ 17 m → 3.7 m
			},
			-- 見た目のメッシュ（anchor）と、そのまわり（足もとの四角の 1.4 倍 + 2 studs）の with に合う当たり・飾りをいっしょに f 倍
			GROUPS = {
				{ anchor = "^Toro$", with = { "^LanternPost$", "^LanternHead$" }, f = 0.26 }, -- 石の灯ろう 9.8 m → 2.5 m
				{ anchor = "^Shrines_LanternPost$", with = { "^Shrines_LanternHead$" }, f = 0.3 }, -- 筥崎宮などの灯ろう 8 m → 2.4 m
				{ anchor = "^Shrine_ToriiMesh$", with = { "^Shrine_Torii" }, f = 0.33 }, -- 博多の神社の大鳥居 29 m → 9.6 m
				{ anchor = "^Shrine_NorthGateMesh$", with = { "^Shrine_NorthGate" }, f = 0.3 }, -- 北の鳥居 26.5 m → 8 m
				{ anchor = "^Shrine_Mesh$", with = { "^Shrine_Haiden", "^Shrine_Honden" }, f = 0.6 }, -- 拝殿・本殿 21 m → 12 m
				{ anchor = "^Arcade_Mesh$", with = { "^Arcade_Shop%d+$", "^Arcade_Shop%d+_", "^Arcade_Roof", "^Arcade_Beam", "^Arcade_Floor", "^Arcade$" }, f = 0.45 }, -- アーケード 27 m → 12 m
				{ anchor = "^Hako_SeaTorii$", with = { "^Hako_SeaTorii_Col" }, f = 0.42 }, -- 筥崎宮の海の鳥居 19 m → 8 m
				{ anchor = "^Hako_Torii$", with = { "^Hako_Torii_Col" }, f = 0.42 }, -- 一の鳥居 24 m → 10 m
				{ anchor = "^Hako_Romon$", with = { "^Hako_Romon_Col" }, f = 0.5 }, -- 楼門 29 m → 14 m
				{ anchor = "^Hako_Shaden$", with = { "^Hako_Shaden_Col" }, f = 0.7 }, -- 拝殿と本殿 17 m → 12 m
				{ anchor = "^Sumi_Torii$", with = { "^Sumi_Torii_Col" }, f = 0.42 }, -- 住吉神社の鳥居 19 m → 8 m
				{ anchor = "^Sumi_Shaden$", with = { "^Sumi_Shaden_Col" }, f = 0.55 }, -- 住吉神社 22 m → 12 m
				{ anchor = "^Tocho_Sanmon$", with = { "^Tocho_Sanmon_Col" }, f = 0.6 }, -- 東長寺の山門 19 m → 11 m
				{ anchor = "^Tocho_Hondo$", with = { "^Tocho_Hondo_Col" }, f = 0.55 }, -- 東長寺の本堂 31 m → 17 m
				{ anchor = "^t13b_palm", with = { "^PalmTrunk$", "^PalmLeaf$" }, f = 0.4 }, -- 浜のヤシ 25 m → 10 m
				{ anchor = "^t13b_lounger$", with = { "^Lounger_" }, f = 0.2 }, -- 浜のねいす 長さ 11 m → 2.2 m
				{ anchor = "^Kakiyama_Mesh$", with = { "^Kakiyama_" }, f = 0.38 }, -- 行事の舁き山 14.6 m → 5.5 m
				{ anchor = "^Kazariyama_Mesh$", with = { "^Kazariyama_" }, f = 0.25 }, -- 飾り山 51 m → 13 m
			},
			-- 高さだけ f 倍（長い柵・らんかん。長さはそのまま）。足もとは、names に合う部品の、親のフォルダごとのいちばん下
			HEIGHT = {
				{ names = { "^Rail_Top$", "^Rail_Post$", "^Rail_Hit$" }, f = 0.33 }, -- 中洲の川ぞいのらんかん 3.3 m → 1.1 m（横木・柱・当たりを同じ地面から）
				{ name = "^Tamagaki_", f = 0.36 }, -- 博多の神社の玉垣 3.3 m → 1.2 m
				{ name = "^Hako_Tamagaki", f = 0.36 }, -- 筥崎宮の玉垣 3.6 m → 1.3 m
			},
		},
		-- TOWN-VEHICLE-SIZE-001（Ryota 2026-12-13「小さいときは車などの乗り物に当たるとふっとばされるようにして。」）:
		-- 実寸の街で 1 倍の子が、走っている車・バス・電車に当たると、乗り物の進む向き（と少し上）へふっとぶ。当たりはサーバーが
		-- 乗り物の時刻表（TownSmashService）で決める。HP・ゲージ・回数は減らない（ふっとぶだけ）。
		-- その子には車・電車が止まらない（前は人の前で止まった）。13 倍の子・ジム・スパーや神さま・ロボとの勝負の間・ひと休み中・
		-- もどった直後の子には前と同じ（止まる・ふっとばない）。止まっている乗り物（駅・人の前で待っている）ではふっとばない。
		-- ENABLED = false で前と同じ（乗り物は人の前で止まる）
		VEHICLE_BUMP = {
			ENABLED = true,
			MIN_SPEED = 2, -- これより遅い乗り物ではふっとばない（1/13 の街の studs/秒・車は 6〜8）
			PAD = 0.15, -- 乗り物の四角のまわりのゆとり（1/13 の街の studs・1 倍の体のはば 約 0.15）
			DIST = 30, -- ふっとぶ横の長さ（studs）。TUMBLE.ENABLED = false のときだけ使う（001 の動き）
			UP = 30, -- 上へ出る速さ（studs/秒）。TUMBLE.ENABLED = false のときだけ使う
			COOLDOWN = 4, -- ふっとんだあと、この秒は乗り物に当たっても何もしない（002: 飛んで・ころがって・起き上がるまでをふくめて 2 → 4）
			-- TOWN-VEHICLE-SIZE-002（Ryota 2026-12-14「乗り物にはねられたときのアクションが弱いです。大きく吹っ飛びひっくり返るようにして。」）:
			-- マンガのように大きく山なりに飛んで、空中で前か横に 1〜2 回転し、着地してから少しころがって、自分で起き上がる。
			-- 体はサーバーが動かす（全員の画面で同じに回って見える）。HP・ゲージ・回数は今までどおり減らない。けが・血・痛い音はなし。
			-- 上に高架や屋根があると、その下までしか上がらない。かべに当たると横に飛ぶのをやめる（FLY と同じ）。ENABLED = false で 001 の動き
			TUMBLE = {
				ENABLED = true,
				DIST = { car = 85, bus = 100, train = 115 }, -- ふっとぶ横の長さ（studs）
				HEIGHT = { car = 22, bus = 25, train = 28 }, -- いちばん高い所（studs・1 倍の体 5 studs の約 4〜6 倍）
				SPEED_REF = 7, -- 乗り物の速さの目安（1/13 の街の studs/秒）。これより速い乗り物ほど少し遠く高く
				SPEED_MIN = 0.85, -- 速さによる倍率の下限
				SPEED_MAX = 1.2, -- 速さによる倍率の上限
				-- 空中で回る回数（どれかをえらぶ）。1 と 4 分の 1 回はうつぶせ、1 と 4 分の 3 回はあお向けで着地する
				TURNS = { 1.25, 1.75 },
				SIDE_CHANCE = 0.35, -- 横に回る（側転）割合。のこりは前に回る
				CEIL_GAP = 4, -- 上の天井（高架・屋根）から、この studs だけ下でとめる
				WALL_CHECK = 40, -- 飛ぶ向き（進む向き＋道の外）のこの studs 先までにビルのかべがあれば、道ぞい（進む向き）へ飛ばす
				ROLL = 0.9, -- 着地してから、あお向けかうつぶせで ころがる秒（そのあと自分で起き上がる）
				ROLL_SPIN = 0.35, -- 着地したとき、空中で回る速さをこの割合にゆるめる（ころがりすぎない）
				GET_UP = 0.8, -- 起き上がりを始めてからこの秒たっても横になっていたら、その場でまっすぐ立たせる
			},
		},
	},
	SEED = 2026, -- ふつうの建物と山の木の並び（毎回同じ並びになる。変えたら Blender 用の配置データも書き出し直す）
	-- true: Blender で作った見た目（ReplicatedStorage.Assets.FukuokaTown）があれば使い、コードの箱は当たりだけにする。
	-- false か、見た目が place に無いとき: コードの箱と円柱の街をそのまま見せる
	USE_MESHES = true,
	-- TOWN-009（docs/proposals/TOWN_DIORAMA_2026-11-26.md §3）: くり返し部品（TownProps・見た目だけ・当たりなし）。
	-- ENABLED = false で出さない（スマホで重いときに、まずここを切る）。AREAS = 置く地区（src/shared/TownPropsLayout.json の地区の名前）・MAX = 置く数の上限
	-- SOLID = ぶつかる部品の名前（パターン）。Grok の講評（2026-11-26・仮説）の案 C: 大通りと交差点は通れるまま、歩道の自販機・バス停・木の幹だけ
	-- ぶつける（すりぬけるとこわれて見えるため）。当たりの形は Box（Studio の build_town_props.luau で決める）。木の葉・自転車・ガードレール・マンホールは当たりなし
	PROPS = { ENABLED = true, AREAS = { "tenjin", "hakata", "nakasu", "ohori", "momochi", "dazaifu", "homan" }, MAX = 800, SOLID = { "^Prop_vending$", "^Prop_busstop$", "^Prop_tree_", "^Prop_willow$", "^Prop_plum$" } }, -- 百道の曲がったヤシ（palm_b）は葉と幹が 1 つのメッシュなので、ぶつからない（Box だと葉の幅まで当たりになる・Codex の指摘 PR #80）
	-- TOWN-017（docs/harness/MINIATURE_PROMPT.md）: 「本物の模型」の見え方。見た目だけ（当たり・強さ・カメラの位置は変えない・アップロードなし）。ENABLED = false で切る
	LOOK = {
		ENABLED = true,
		-- 素材の棚（src/server/TownMaterials.luau・街の部品だけ・内蔵の材質だけ）: つや消しの塗装・けばのある木・レジンの水。
		-- 木は Grass にしない（絵が緑なので、秋の赤と掛け合わさって暗くにごる・Studio の Play で確認 2026-11-30）
		MATERIALS = { PAINT = Enum.Material.Plaster, LEAVES = Enum.Material.Fabric, WATER = Enum.Material.Foil, WATER_REFLECTANCE = 0.1, GROUND = Enum.Material.Pavement, SAND = Enum.Material.Sand }, -- TOWN-LIGHT-001: 水は Foil（内蔵のでこぼこで、さざ波に見える・前: Glass）・地面はしき石（前: Concrete）・砂浜は砂（前: SmoothPlastic）
		-- 光と色（src/client/TownLook.luau・カメラが街にあるときだけ。ジムの中は変えない）。WorldClockService の時間帯の光の上に重ねる。
		-- 落ちつかせても暗くしない（明るさは変えない）。屋台と塔の赤・市場の屋根の青は明るいまま（Grok の講評・仮説）
		GRADE = {
			-- LOOK-REAL-001（2026-12-03）: 「模型」から「実物の街」へ。色を落とすのを半分以下にし、コントラストは少し足す。前: 朝 -0.18／-0.03・昼 -0.2／-0.04・夕 -0.12／-0.03・夜 -0.1／-0.02
			morning = { saturation = -0.03, contrast = 0.04, tint = Color3.fromRGB(255, 250, 242) },
			day = { saturation = -0.08, contrast = 0.03, tint = Color3.fromRGB(255, 250, 241) },
			evening = { saturation = -0.04, contrast = 0.04, tint = Color3.fromRGB(255, 248, 238) },
			night = { saturation = 0, contrast = 0.04, tint = Color3.fromRGB(250, 250, 255) },
		},
		-- TOWN-LIGHT-001（オーナー 2026-12-31「いまの街並みに以下を足して仕上げてください」・12 項目）: 街にいるときだけの光（src/client/TownLook.luau）。
		-- ジムの光は変えない。値は写しの place の Play で、朝・昼・夕方・夜を見くらべて決めた。ENABLED = false で TOWN-017 の光
		-- GeographicLatitude -10 = 昼の太陽の高さが約 56 度（福岡の 1 年のまん中くらい）で、海（北）の反対側から照らす。
		LIGHT = {
			ENABLED = true,
			-- 空の写真（オーナー 2026-12-31「1 はい」）: Poly Haven の HDRI（CC0）を、太陽の方角をゲームの太陽に合わせて 6 枚の画像にした
			-- （scripts/make_town_sky.py・assets/manifest.json）。TURN = 横に回す角度（朝は昼の写真を、朝の太陽の方角まで回す）。夜は今までの空
			SKY = {
				morning = { FACES = SKY_DAY, TURN = Vector3.new(0, -97.7, 0) },
				day = { FACES = SKY_DAY, TURN = Vector3.zero },
				evening = { FACES = SKY_EVENING, TURN = Vector3.zero },
			},
			morning = {
				Lighting = { GeographicLatitude = -10, ClockTime = 7.6, Brightness = 3, ColorShift_Top = Color3.fromRGB(36, 20, 0), ExposureCompensation = 0.1, Ambient = Color3.fromRGB(98, 96, 102), OutdoorAmbient = Color3.fromRGB(130, 126, 130), EnvironmentDiffuseScale = 0.5, EnvironmentSpecularScale = 1, ShadowSoftness = 0.35 },
				Atmosphere = { Density = 0.24, Offset = 0.1, Color = Color3.fromRGB(222, 217, 212), Decay = Color3.fromRGB(138, 133, 140), Glare = 0.2, Haze = 1.1 },
				BloomEffect = { Intensity = 0.4, Size = 28, Threshold = 1.6 },
				SunRaysEffect = { Intensity = 0.09, Spread = 0.7 },
			},
			day = {
				Lighting = { GeographicLatitude = -10, ClockTime = 14.6, Brightness = 3.4, ColorShift_Top = Color3.fromRGB(16, 10, 0), ExposureCompensation = 0.05, Ambient = Color3.fromRGB(104, 101, 98), OutdoorAmbient = Color3.fromRGB(140, 134, 126), EnvironmentDiffuseScale = 0.35, EnvironmentSpecularScale = 1, ShadowSoftness = 0.25 },
				Atmosphere = { Density = 0.24, Offset = 0.1, Color = Color3.fromRGB(208, 216, 222), Decay = Color3.fromRGB(126, 134, 146), Glare = 0.2, Haze = 0.9 },
				BloomEffect = { Intensity = 0.35, Size = 24, Threshold = 1.6 },
				SunRaysEffect = { Intensity = 0.06, Spread = 0.6 },
			},
			evening = {
				Lighting = { GeographicLatitude = -10, ClockTime = 17.2, Brightness = 3.2, ColorShift_Top = Color3.fromRGB(40, 22, 0), ExposureCompensation = 0.05, Ambient = Color3.fromRGB(96, 88, 92), OutdoorAmbient = Color3.fromRGB(126, 116, 118), EnvironmentDiffuseScale = 0.45, EnvironmentSpecularScale = 1, ShadowSoftness = 0.35 },
				Atmosphere = { Density = 0.24, Offset = 0.1, Color = Color3.fromRGB(226, 206, 190), Decay = Color3.fromRGB(140, 116, 112), Glare = 0.25, Haze = 1 },
				BloomEffect = { Intensity = 0.45, Size = 28, Threshold = 1.5 },
				SunRaysEffect = { Intensity = 0.09, Spread = 0.7 },
				Sky = { StarCount = 0 }, -- まだ明るい空に星を出さない
			},
			-- 夜も、子どもが見やすい明るさ（暗くこわくしない）
			night = {
				Lighting = { GeographicLatitude = -10, ClockTime = 20.5, Brightness = 2.6, ColorShift_Top = Color3.fromRGB(0, 0, 0), ExposureCompensation = 0.45, Ambient = Color3.fromRGB(122, 122, 138), OutdoorAmbient = Color3.fromRGB(148, 150, 170), EnvironmentDiffuseScale = 0.5, EnvironmentSpecularScale = 1, ShadowSoftness = 0.35 },
				Atmosphere = { Density = 0.24, Offset = 0.1, Color = Color3.fromRGB(116, 122, 146), Decay = Color3.fromRGB(78, 80, 102), Glare = 0, Haze = 1 },
				BloomEffect = { Intensity = 0.4, Size = 28, Threshold = 1.6 },
			},
		},
		-- TOWN-LIGHT-001: 動きのブレの代わり。大ドカーンの一しゅんだけ、画面を弱くぼかす（TownLook.pulse）。走る時やカメラを回す時には使わない（画面酔いをさける）
		PULSE = { ENABLED = true, SIZE = 9, SECONDS = 0.35, COOLDOWN = 3 },
		-- TOWN-LIGHT-001: 空気のつぶ・光の筋・葉のすけ・屋上の部品（src/client/TownAir.luau・本人の画面だけ・当たりなし）。ENABLED = false で全部なし
		AIR = {
			ENABLED = true,
			CHECK = 0.1, -- つぶと葉を直す間かく（秒）
			SLOW_CHECK = 0.5, -- 光の筋と屋上を直す間かく（秒）
			MOTES = {
				RATE = 9, SIZE = 0.16, ALPHA = 0.35, AHEAD = 24, BOX = { 50, 24, 50 }, -- 1 秒に出す数・大きさ・すけ方・カメラからの距離・出る範囲（studs）
				SEASON = { spring = Color3.fromRGB(255, 206, 222), summer = Color3.fromRGB(255, 246, 206), autumn = Color3.fromRGB(255, 196, 128), winter = Color3.fromRGB(244, 248, 255) },
				NIGHT = Color3.fromRGB(255, 224, 160),
			},
			SHAFT = {
				COUNT = 6, -- 同時に出す帯の上限
				TEXTURE = "rbxassetid://110712510973710",
				TREE_RANGE = 220, TREE_LENGTH = 46, TREE_WIDTH = { 7, 13 }, TREE_ALPHA = 0.5, SUN_CHECK = 700, TREE_COLOR = Color3.fromRGB(255, 226, 170), MIN_SLOPE = 0.45,
				LAMP = "Night_HwyLamp", LAMP_RANGE = 700, LAMP_LENGTH = 46, LAMP_WIDTH = { 5, 34 }, LAMP_ALPHA = 0.45, LAMP_COLOR = Color3.fromRGB(255, 220, 160),
			},
			LEAF = { RANGE = 260, COUNT = 30, MAX_SIZE = 40, AMOUNT = 0.6, GAIN = { 1.5, 1.4, 0.8 } }, -- AMOUNT = 太陽をまっすぐ見たときの強さ・GAIN = 赤・緑・青にかける数
			ROOF = {
				ID = "^f%d+$", -- 属性 TownId がこの形のビル（名所でない、間のビル）だけ
				RANGE = 1000, BUILDINGS = 16, PER_CHECK = 2, RETRY = 5, MIN = 3, MAX = 6, INSET = 0.72,
				UNIT = { 11, 7, 6 }, UNIT_COLOR = Color3.fromRGB(188, 190, 188), TANK = { 10, 9 }, TANK_COLOR = Color3.fromRGB(206, 202, 190), TANK_SHARE = 0.25,
			},
		},
		FADE_SECONDS = 0.8, -- ジムと街を行き来したときに、色がなめらかに変わる秒
		SHADOW_SOFTNESS = 0.4, -- 外の日の光の影（ジムの中は Config.LIGHTING の値のまま）。LOOK-REAL-001: 0.8（撮影スタジオのやわらかい影）→ 0.4
		ENV_SPECULAR_SCALE = 0.55, -- 空の写りこみ（ガラスのビルが空を映す）。LOOK-REAL-001: 0.35 → 0.55
		-- きめポーズの写真の台だけ、遠くを少しぼかす（戦う画面には入れない）。MIN_SCREEN = 画面の短い辺がこれより小さいと（スマホ）ぼかさない（px）
		PHOTO_BLUR = { FAR = 0.3, NEAR = 0.1, RADIUS = 16, MIN_SCREEN = 500 },
	},
	-- TOWN-005（docs/proposals/QUALITY_PASS_2026-11-25.md）: 景色の仕上げ（TownScenery・見た目だけ・当たりなし・アップロードなし）。ENABLED = false で出さない
	SCENERY = {
		ENABLED = true,
		-- 海（街のまわりの大きな水の板）。深い青にして、池・川と見分けがつくように（今までは全部同じ水色）
		-- TOWN-017: レジン（つやのある深い色の樹脂）のように、少し緑がかった深い色に。前: color { 44, 112, 168 }・trans 0.2・seabed { 36, 88, 136 }
		SEA = { color = { 28, 84, 104 }, trans = 0.12, seabed = { 24, 60, 78 } },
		-- 街の地面（建物や道の無い所の石の色）。今までの (214, 212, 200) は屋外で白く飛んで見えたので、落ち着いた灰色に
		LAND = { 138, 136, 128 }, -- LOOK-REAL-001: 実際の街の地面（アスファルトとコンクリート）に近い、暗めの灰色に。ビルが地面から浮いて見えない。前: { 178, 174, 160 }（TOWN-017）
		-- 水面に重ねるうすい色の板（那珂川・大濠の池・太宰府の池）
		WATER = {
			river = { color = { 38, 104, 118 }, trans = 0.25 }, -- TOWN-017 の前: { 96, 176, 210 }・0.3
			ohori = { color = { 40, 112, 100 }, trans = 0.2 }, -- 前: { 98, 182, 162 }・0.25
			dazaifu = { color = { 44, 92, 74 }, trans = 0.2 }, -- 前: { 84, 150, 122 }・0.25
		},
		-- 百道の浜の白い波の帯（街の座標）
		FOAM = { x0 = 84, x1 = 188, z0 = -4.2, z1 = -2.6, color = { 250, 252, 255 }, trans = 0.3 },
		-- 広場の床の道しるべの帯。色は地区の色（博多＝ちょうちんの赤・天神＝青・太宰府＝うめの色・大濠と百道＝水色）。dashes = { 中心, 長さ }
		GUIDE_Y = 0.13, -- 広場のしき石（見た目のメッシュ・0.11 まで）のすぐ上
		GUIDES = {
			{ id = "Hakata", axis = "x", at = 14, width = 1.6, color = { 214, 70, 60 }, dashes = { { -9, 2.6 }, { -12.2, 2.0 }, { -14.9, 1.4 } } },
			{ id = "Tenjin", axis = "z", at = -1.1, width = 1.6, color = { 70, 130, 200 }, dashes = { { 23, 2.6 }, { 26.2, 2.0 }, { 28.9, 1.4 } } },
			{ id = "Dazaifu", axis = "z", at = 1.1, width = 1.6, color = { 232, 120, 150 }, dashes = { { 23, 2.6 }, { 26.2, 2.0 }, { 28.9, 1.4 } } },
			{ id = "West", axis = "x", at = 14, width = 1.6, color = { 90, 190, 210 }, dashes = { { 9, 2.6 }, { 12.2, 2.0 }, { 14.9, 1.4 } } },
		},
		-- TOWN-009 大濠: 池をまわるジョギングのコース（実物は 1 周約 2 km の赤茶色のコース）。散歩道（幅 3）の上に、赤茶色の板と白い線を重ねる（見た目だけ）。
		-- ring = 散歩道の外わく（街の座標）・w = 幅・y = 高さ（散歩道のしき石 0.05 のすぐ上）
		JOG = { color = { 172, 92, 72 }, line = { 244, 242, 236 }, ring = { x0 = 93, x1 = 171, z0 = 69, z1 = 131 }, w = 3, y = 0.06 },
		-- 湾の向こうの島の影（街の外。つぶれた玉を 2〜3 個重ねて、山の形にする。つやのない草の材質）
		ISLANDS = {
			{ id = "Near_1", x = 112, y = 2, z = -182, sx = 120, sy = 36, sz = 60, color = { 74, 112, 92 } },
			{ id = "Near_2", x = 70, y = 1, z = -178, sx = 92, sy = 22, sz = 50, color = { 80, 118, 96 } },
			{ id = "Near_3", x = 152, y = 1, z = -186, sx = 84, sy = 18, sz = 46, color = { 70, 108, 90 } },
			{ id = "Far_1", x = -170, y = 0, z = -216, sx = 200, sy = 24, sz = 56, color = { 112, 140, 146 } },
			{ id = "Far_2", x = -236, y = 0, z = -212, sx = 116, sy = 14, sz = 44, color = { 118, 146, 152 } },
		},
	},
	-- INTL-001: きめポーズ写真の場所（磨きこみ案の 6 番・オーナー 2026-11-25 22:16 JST「4から先を作って」）。見た目とカメラだけ。
	-- 百道の浜の上の丸い台。立つと、カメラが「海・海のタワー・浜の鳥居」が入る向きに動き、キャラがカメラの方を向く。台を出るといつものカメラにもどる。
	-- 写真（スクリーンショット）をとるのはプレイヤー自身（このゲームは画面をとらない・保存しない・送らない）。試合のカメラ（S5）とは別（街だけ）。
	-- 座標は街の座標（TownKit）: x = 扉を出て右が＋・z = 扉から前へが＋。CAMERA と LOOK は y も街の高さ
	PHOTO = {
		ENABLED = true, -- false で、台・鳥居・看板を作らず、カメラも動かさない
		SPOT = { x = 121, z = 7 }, -- 台の中心（浜の砂の上・ヤシ〔x 108・150〕と百道の看板〔z 15〕の間）
		RADIUS = 1.8, -- 台の半径。この中に立つと写真のカメラになる
		CAMERA = { x = 100, y = 8, z = 17 }, -- カメラの位置（浜の陸の側・博物館のガラス〔z 19.7〕の前・ヤシから 9 studs はなす）
		-- 1 枚に入れたい点（街の座標）。クライアントが、画面の縦横の比に合わせて、向きと画角（FieldOfView）を決める（Codex PR #72 P2）
		FRAME = {
			{ x = 121, y = 0, z = 7 }, -- 台の上の足もと
			{ x = 121, y = 5.5, z = 7 }, -- 台の上の頭
			{ x = 129, y = 6.6, z = 2 }, -- 浜の鳥居の上
			{ x = 132, y = 30, z = 26 }, -- 海のタワーの上（三角の柱の上のはし・アンテナは入らなくてよい）
			{ x = 140, y = 0, z = -8 }, -- 海（波打ちぎわの先）
		},
		FOV_MIN = 40, -- 画角の下限と上限（度・縦）。たて長の画面で上限をこえるときは、上限のまま（タワーの上が少し切れる）
		FOV_MAX = 100,
		MARGIN = 1.12, -- 点の外がわに足すゆとり（倍）
		TORII = { x = 129, z = 2, width = 5, height = 6, color = { 214, 64, 52 } }, -- 浜の鳥居（波打ちぎわ・カメラに正面を向ける）
		SIGN = { x = 121, z = 9.6, w = 4.4, h = 1.3, yTop = 3.4 }, -- 台の後ろの小さな看板
		SIGN_TEXT = "きめポーズ  PHOTO SPOT",
		CAMERA_SECONDS = 0.6, -- カメラが写真の向きへ動く秒
		TEXT = {
			title = "きめポーズの場所", -- 台に立ったとき、画面の上に出す
			hint = "「技」から ポーズを 選ぼう",
		},
	},
	-- TOWN-002: 街ではリングなしで戦える（オーナーの指示 2026-11-23）。技・ゲージ・ふっとびは §8-SMASH のまま（凍結値は変えない）。
	-- リングアウトの代わりに、強く「ふっとばされた」回数が OUTS になったらモンコンが外れる。ジムの試合（180 秒）とは別で、人数にも数えない
	-- P2-WAVE-001: 街のしかけ・百道の浜の波（次のフェーズ案 E・オーナー 2026-11-28「おすすめの案から順次作って」）。
	-- 浜の西のはしに、決まった間かくで波が寄せて、波の中にいる子を陸のほうへやさしく押す。
	-- 全員が同じ時刻に同じ波を見る（サーバーの時計で決まる・通信なし）。押すのは自分の体だけ（各クライアント）。
	-- 街の戦いの「ふっとばされた回数」には数えない（数えるのは技の当たりだけ・サーバー）。ダメージ・ゲージ・ふっとびの数値（S8）は変えない。
	-- Grok の指摘（床のせいで負けると友だちへの非難になる）をうけて、波では何も失わない形にした
	WAVES = {
		ENABLED = true, -- false で波を作らない（前と同じ）
		ZONE = { x1 = 86, x2 = 124, z1 = -5, z2 = 7 }, -- 街の座標。z1 が海のはし・z2 が陸のはし
		PERIOD = 16, -- 波の間かく（秒）
		IN = 2.2, -- 寄せてくる秒
		HOLD = 0.6, -- いちばん奥で止まる秒
		OUT = 2.0, -- 引いていく秒
		PUSH = 14, -- 寄せてくる波の中にいるときの、陸へ向かう速さ（studs/秒）。人の歩く速さ（16）より少しおそい
		HEIGHT = 6, -- 地面からこの高さより上（ジャンプ中）は押さない
		COLOR = { 70, 150, 210 },
		FOAM = { 245, 250, 255 },
		TEXT = { sign = "ときどき 波が来るよ！" },
	},
	-- TOWN-011: 街の乗り物（オーナー 2026-11-29「車や西鉄バス、西鉄大牟田線やJR線が常に動いているように。空港も飛行機が常に発着陸するように」）。
	-- 道すじは src/shared/TownTrafficLayout.json（scripts/gen-town-traffic.py が作って確かめる）。サーバーは高架・駅・空港のさくだけを作り、
	-- 乗り物はクライアントだけが動かす（Workspace:GetServerTimeNow() で全員ほぼ同じ所・通信なし・当たりなし＝人とぶつからない）。
	-- 実在の会社の名前・ロゴ・マークは入れない（色と形で「それっぽく」）。
	TRAFFIC = {
		ENABLED = true, -- false で高架もさくも乗り物も作らない（前と同じ）
		-- 今の見た目のメッシュ（Blender）には、道に止まっている車と、滑走路のまん中の飛行機が焼きこんである。
		-- true のあいだは、それとかさならない道すじ（when = always・parked）だけを走らせ、飛行機は滑走路の手前だけで止まって向きを変える。
		-- Blender（assets/blender/build_fukuoka_town.py の TRAFFIC_MOVES）から書き出し直して Studio に入れ直したら false にする（全部の道と滑走路ぜんぶを使う）
		PARKED_IN_MESH = false, -- 2026-11-30: 駐車中の車と飛行機を消したメッシュ（地面・博多）に入れかえた（オーナー「止まっている車と飛行機はなくしてください。アップロードまですすめて」）
		-- 2026-11-30 オーナー「JRの電車や新幹線も動くように」: 博多駅のうしろの高架で JR ふうの電車と新幹線ふうの電車を走らせる。
		-- 見た目のメッシュ（博多）に止まっている新幹線が焼きこんであるあいだは false（かさなるので）。止まっている新幹線を消したメッシュに入れかえたら true
		HAKATA_TRAINS = true, -- TOWN-015 v2: 止まっている新幹線を消した博多のメッシュに入れかえた（2026-11-30）
		RATE = 30, -- 乗り物を動かす回数（1 秒に・スマホの重さを考えて画面のこま数より少なく）
		STOP_AHEAD = 4, -- 車とバスの前（この studs 以内）に人がいたら、その道の車がみんな止まって待つ（ひかない）
		NIGHT = { from = 18, to = 6 }, -- この時刻（Lighting.ClockTime）のあいだ、電車とバスの窓に明かり
		CAR_COLORS = { { 220, 80, 70 }, { 70, 130, 200 }, { 250, 250, 250 }, { 240, 190, 70 }, { 90, 170, 120 }, { 60, 62, 70 }, { 230, 120, 160 } },
		PLANE_TAILS = { { 60, 124, 204 }, { 214, 70, 60 } }, -- 飛行機のしっぽの色（2 機）。会社のマークは入れない
	},
	-- TOWN-013: 博多の町を駆け巡る舁き山（追い山ふう）。オーナー 2026-11-30 09:50 JST「博多の町は舁山が駆け巡っているのも再現してください。
	-- 舁き手や台上がり、後押しなど忠実に再現してください。」。道すじは src/shared/TownYamakasaLayout.json（scripts/gen-town-yamakasa.py が作って確かめる）。
	-- クライアントだけ（サーバーの時計・通信なし・当たりなし）。前に人が立つと止まって待つ（車と同じ）。一年中（飾り山・舁き山の置物と同じ）
	YAMAKASA_RUN = {
		ENABLED = true, -- false で走る舁き山・清道旗・勢い水を出さない（前と同じ）
		RATE = 30, -- 動かす回数（1 秒に）。タッチの画面（スマホ・タブレット）は RATE_TOUCH
		RATE_TOUCH = 20,
		FAR = 260, -- カメラがコースの真ん中からこれより遠いと、部品をかくして動かさない（天神・太宰府などでは重くしない）
		STOP_AHEAD = 2.5, -- 先走りの子どもの前（この studs 以内）に人がいたら、山がみんな止まって待つ
		SHOUT_EVERY = 1.4, -- 台上がりの「オイサ！」の出る間かく（秒・走っているときだけ）
		WATER_RANGE = 3.6, -- 山がこの距離まで来たら、水係が勢い水をかける
		-- YAMAKASA-SWAP: 走りながらの舁き手の交代（src/client/TownYamakasa.luau の先頭の説明）
		SWAP_EVERY = 0.9, -- 次の交代を始めるまでの秒（山 1 つ・走っているときだけ数える）
		SWAP_TIME = 2.4, -- 1 回の交代の長さ（秒）。合図 → 肩をたたく → ぬける → 肩を入れる → ぬけた人がうしろへ下がる
		SWAP_MAX = 2, -- 山 1 つで同時に動く交代の数
		SWAP_EMPTY_EVERY = 5, -- この回数に 1 回、入る人がおくれて棒があき、台上がりが「付け！付け！」と呼ぶ
		OSHI_EVERY = 4, -- この回数に 1 回は後押しの入れかわり
		-- 山ごとの色（本物の流（ながれ）の柄や名前は使わない・色だけ）。happi = 水法被・shime = 締め込み（白か紺）・tenugui = 台上がりの手ぬぐい
		TEAMS = {
			{ happi = { 36, 58, 128 }, shime = { 248, 248, 244 }, tenugui = { 250, 250, 250 }, skirt = { 196, 32, 40 }, tier = { 232, 188, 76 }, armor = { 186, 40, 40 }, pine = { 70, 132, 74 } },
			{ happi = { 232, 230, 220 }, shime = { 40, 50, 92 }, tenugui = { 204, 40, 44 }, skirt = { 36, 48, 120 }, tier = { 246, 246, 240 }, armor = { 44, 74, 160 }, pine = { 92, 150, 88 } },
		},
	},
	STREET = {
		ENABLED = true,
		OUTS = 3, -- この回数ふっとばされたら外れる（オーナーの指示「3 回」）
		LAUNCH_POWER_RATIO = 1.0, -- ふっとびの強さが「まっさらのスマッシュキック（KB.smashKick × KB_SCALE）× この倍率」以上なら 1 回と数える（遊び心地の調整用）
		CHECK_INTERVAL = 0.5, -- 街を出たかを見張る間隔（秒）
		SPEED_MULT = 4, -- TOWN-015: 街のモンコンを着けているあいだの歩く速さの倍率（オーナー 2026-11-30「戦闘モードは移動速度も2倍にして」→ 2026-12-07 に 3 倍 → 2026-12-11 に 5 倍 → SPEED-4X-001 2026-12-24「たたかうときのプレイヤーのスピードが早すぎるみたいなので、今の5倍から4倍にして。神々も。」で 4 倍へ）。ジムの試合（リング）は変えない
		ZONE_FRONT = 1, -- 街のはじまり（扉の前の広場の、ホール側のふちから前へ studs）。これより手前（ホール・ジム）は街ではない
	},
	-- TOWN-015: 街のモンコンを着けているときだけ、パンチ・キックで乗り物と建物を吹っ飛ばせる（TownSmashService・クライアントの TownSmash）。
	-- オーナー 2026-11-30「乗り物は 1 発、建物は 10 発で吹っ飛ぶ。ダメージ受けてるときは点滅。吹っ飛んだものは消えて 5 分後に復活」。
	-- 建物 = ふつうの家・小さなビル 1 けん（src/shared/TownSmashLayout.json・scripts/gen-town-smash.py）。人が集まる場所と舁き山はこわれない
	SMASH = {
		ENABLED = true, -- false で前と同じ（何もこわれない）
		BUILDING_HITS = 10, -- 建物は、この回数たたくと吹っ飛ぶ（乗り物は 1 回）
		-- TOWN-GIANT-SMASH-001（Ryota 2026-12-14「大きいときは乗り物と同じように建物も1発で吹っ飛ぶようにしてください。」）:
		-- 実寸の街で 13 倍の体（サーバーの属性 BodyScale > 1）のときは、建物も 1 回で吹っ飛ぶ。1 倍は今のまま BUILDING_HITS 回。false で前と同じ
		GIANT_ONE_HIT = true,
		RESPAWN = 300, -- 吹っ飛んだ物がもどるまでの秒（5 分）。建物は、中に人がいるあいだは待つ
		RESET = 30, -- この秒たたかれなかった建物は、もとにもどる（あと 10 回から）
		BUILDING_REACH_RATIO = 0.6, -- 建物の壁までとどく距離 = 技の REACH × これ（ジャブ 3.3・前げり 3.9・スマッシュキック 4.5 studs）
		FACING_DOT = 0.3, -- 建物のほうを向いているか（1 = 真正面）。壁のすぐそば（1.2 studs 以内）は向きを見ない
		VEHICLE_REACH_EXTRA = 1.5, -- 乗り物までとどく距離 = 技の REACH ＋ これ ＋ 乗り物の長さの半分
		-- TOWN-REAL1X-002（Codex PR #341 P2）: 実寸の街（REAL1X）だけ、乗り物の高さを、まん中ではなく上下のはばとのきょりで調べる（地上の飛行機のまん中は Y 22 で、横の子が高さの調べを通らなかった）。
		-- 乗り物の高さの半分（1/13 の街の studs・Studio で測った見た目の高さ: 車とバス 28.3・電車 32.2・飛行機 48.1 studs〔13 倍〕）。REAL1X = false では使わない（前と同じ、まん中とのきょり）
		-- car = 車だけの高さの半分（TOWN-SIZE-002: はねられる当たり〔TownSmashService.bumpPlayers〕だけに使う。road の 1.1 はバスの高さ 28.3 studs〔13 倍〕で、
		-- 車〔13.9 studs = 3.9 m〕の 2 倍あった。実物の大きさの倍率 0.34 をかけても当たりが屋根の 2 倍の高さに残り、車の屋根の 1.8 m 上を跳んでもふっとんだ）
		VEHICLE_HALF_HEIGHT = { road = 1.1, rail = 1.25, plane = 1.9, car = 0.55 },
		ROAD_TOLERANCE = 1.8, -- 車とバス: 画面の位置が、道すじからこの studs 以内か
		ROAD_VEHICLE_SLACK = 5, -- 車とバス: 申し出た番号の車の、サーバーで出した位置とのずれ（通信の遅れ・止まり始めのずれの分）
		MOVING_TOLERANCE = 6, -- 電車と飛行機: サーバーの時計で出した位置とのずれ（通信の遅れの分）
		CLAIM_WINDOW = 1.0, -- サーバーが技を受け付けてから、この秒のうちに届いた「当たった」だけ使う
		CLAIM_INTERVAL = 0.2, -- 「当たった」を受け付ける間かく（連打の通信を捨てる）。街の RAPID が OFF のときはこれ（前と同じ）
		-- P2-RAPID-002（Codex PR #425 P1）: 街の RAPID が ON のときは間かくで捨てず、1 人 1 秒にこの件数までを受ける
		-- （技ごとの番号で 1 回ずつ照らし合わせるので〔CLAIM_PENDING〕、ゆれでかたまって届いた知らせも捨てない）
		CLAIM_PER_SECOND_RAPID = 12,
		CLAIM_PENDING = 6, -- P2-RAPID-002（Codex P1）: 1 人がまだ「当たった」を受けていない技を、番号ごとにいくつまで持つか（古いものから捨てる・CLAIM_WINDOW 秒で消える）
		FLASH = { times = 3, period = 0.09 }, -- 建物の点滅（回数・1 回の明るい時間の秒）
		FLY_SECONDS = 1.6, -- 吹っ飛ぶ動きの長さ（そのあと見えなくなる）
		-- TOWN-015 v2: メッシュの一覧（TownSmashLayout.json）のほかに、こわせる建物。luau = true は Luau の部品だけでできている物（四角の中の部品を消す）
		EXTRA_BUILDINGS = {
			{ id = "seahouse", label = "海の家", luau = true, x0 = 162.3, x1 = 169.7, z0 = -9.6, z1 = -5.2, y0 = 0.45, y1 = 6.8 },
		},
		-- くり返し部品（TownProps）のうち、こわせる建物の形（お店・屋台）
		PROP_BUILDINGS = { shop_a = "お店", shop_b = "お店", yatai_a = "屋台", yatai_b = "屋台" },
		TEXT = {
			left = "あと%d回", -- 建物をたたいたとき、上に出る（小 5 までの漢字）
		},
		-- SMASH-CHAIN-001（オーナー 2026-12-23「つながるドカーンを追加します。神々やプレイヤーもふっ飛ばされて、ビルに当たるとそのビルも吹っ飛ぶようにします。」）:
		-- A ビル→ビル: なぐって吹っ飛んだビルが、飛ぶ向きの前のビルに当たり、そのビルも吹っ飛ぶ（次がある時だけ、低くまっすぐ飛んで当たった所ではね上がる）。
		-- B 神さま→ビル: 13 倍の子の技でふっとんだ大きな神さま（30 体だけ）が、飛ぶ道すじのビルに当たると吹っ飛ぶ。
		-- C プレイヤー→ビル: ふっとんだ子（1 倍も 13 倍も・ジムとリングの外）がビルに当たると吹っ飛ぶ（子は止まらずに飛び続ける）。
		-- B と C で吹っ飛んだビルも、A と同じく次のビルへつながる。決めるのはサーバー（新しい Remote・保存はなし）。
		-- 1 回のきっかけで吹っ飛ぶビルは MAX けんまで（A はなぐったビルを数えずそのあと MAX けん・B と C は体が当たったビルも入れて MAX けん）。
		-- 点: ラッシュ中なら、きっかけの子に 1 けん 10 点（ラッシュは始めない）。ランクのパワーとミッションは数えない。
		-- はじめての体験（属性 GiantTry）の子がきっかけの時と、その子から TRY_CLEAR studs 以内のビルにはつながらない。
		-- ラッシュの「大ドカーン」が動いている間の子からは、つながらない（大ドカーンで吹っ飛んだビルからも始めない）。
		-- ENABLED = false で全部前と同じ。BUILDING・GOD・PLAYER で A・B・C を別々に切れる
		CHAIN = {
			ENABLED = true,
			BUILDING = true, -- A
			GOD = true, -- B
			PLAYER = true, -- C
			MAX = 3, -- 1 回のきっかけで、つながって吹っ飛ぶビルの数の上限
			-- 次のビルを選ぶ: 飛ぶ向きの前で、はしからはしまで RANGE studs 以内・飛ぶ物のはば＋左右 ANGLE 度の中の、いちばん近いビル。
			-- RANGE と TRY_CLEAR は実寸の街（13 倍）の studs。1/13 の街では 1/13 にする（TownSmashService が直す）
			RANGE = 150,
			ANGLE = 25,
			-- 次がある時、吹っ飛ぶビルの写しが低くまっすぐ進む速さ（街の倍率をかける前・クライアントの fly と同じ数）と、
			-- 次のビルが吹っ飛ぶまでの秒の下と上（写しが当たる時刻。距離 ÷ 速さ を この間におさめる）
			RUN_SPEED = 26,
			RUN_LIFT = 3, -- まっすぐ進む間の高さ（街の倍率をかける前・studs）
			DELAY_MIN = 0.12,
			DELAY_MAX = 0.45,
			TRY_CLEAR = 600, -- studs。はじめての体験の子からこの中のビルには、つながらない
			-- 重さ: 同時に飛んでいる「つながった」ビルの写しがこの数をこえたら、こえた分は写しを出さずに消す（みんなの画面）
			MAX_COPIES = 8,
			-- C: 飛んでいる子の体の前を見る長さ（秒・今の横の速さ × これ）と、体の半径（体の大きさ 1 倍あたり・studs）
			PROBE_SECONDS = 0.08,
			BODY_RADIUS = 1.6,
			TEXT = {
				count = "%d連さ！", -- 2 けん以上こわれた時、きっかけの子の画面だけに出す（数はそのきっかけでこわれたビルの合計）
			},
		},
	},
	TEXT = {
		exit = "街へお出かけ", -- ジムの中・扉の上
		exitSign = "街へ\nお出かけ", -- E2E-FIX-001: 扉の上の札は横はばがせまく、1 行だと「街へお出か／け」と 1 字だけ折り返したので、2 行に分ける
		welcome = "福岡の街へ ようこそ",
		guide = "左 ＝ 博多\n真っすぐ ＝ 天神\n右 ＝ 大濠・百道\nずっと先 ＝ 太宰府・宝満山",
		toGym = "スタジオへもどる",
		hakata = "博多",
		tenjin = "天神",
		west = "大濠・百道",
		ohori = "大濠公園",
		momochi = "百道浜",
		dazaifu = "太宰府",
		homan = "宝満山 登り口",
		summit = "宝満山のてっぺん！",
		homanStart = "登り道 ここから", -- TOWN-009 宝満山: 石段の始まりの札
		homanMiddle = "中ほど", -- 石段のとちゅう（5 段目）の札
		station = "博多駅",
		airport = "空港",
		tenjinStation = "天神駅", -- TOWN-011: 高架の電車の駅の名前の板（2 つの線が天神駅でつながる・2026-11-30）
		ohoriStation = "大濠公園駅",
		futsukaichiStation = "二日市駅", -- 大牟田線ふうの線の南のはし
		kakiyamaShout = "オイサ！", -- TOWN-013: 走る舁き山の台上がりのかけ声（本物の追い山のかけ声）
		kakiyamaCall = "付け！付け！", -- YAMAKASA-SWAP: 棒があいたとき台上がりが舁き手をよぶ声（山笠ナビ「棒に付く」の「付け！付け！」）
		market = "魚市場",
		ramen = "ラーメン",
		-- TOWN-009 中洲: 川ぞいの屋台ののれん（ふつうの食べ物の名前だけ・店の名前なし）
		yatai = { "ラーメン", "おでん", "焼き鳥", "ぎょうざ" },
		-- TOWN-002（5 年生までの漢字・それより上はひらがな）
		street_on = "モンコンを着けたよ！ %d回ふっとばされると外れるよ",
		street_launched = "ふっとばされた！ 残り%d回",
		street_out = "%d回ふっとばされたので、モンコンを外したよ",
		street_left = "街を出たので、モンコンを外したよ",
		street_welcome = "街では、リングがなくても戦えるよ！ 緑のボタンでモンコンを着けよう",
		street_idle = "街では、リングなしで戦えるよ",
		street_no_match = "街からは、ジムの試合に入れないよ。ジムにもどってね",
		ring_left_town = "街に出たので、ジムのモンコンを外したよ",
	},
	-- TOWN-004: 地区のかけ声（docs/phase2/PHASE2_DESIGN.md 4-3）。街の 4 地区それぞれに「その地区の技」が 1 つあり、
	-- 地区の中でその技を出す（見せる技でも、街の戦いで当てても）と、博多の言葉の短いかけ声と、地区ごとの光が出る。
	-- 見た目と記録だけ（強さは変えない）。**どの地区がどの技か・かけ声の文・地区の区切りは、ここには置かない**
	-- （サーバーだけが読める src/server/TownDistricts.luau。この Config はクライアントにも配られる）
	CALLS = {
		-- BRUSH-CUT-001（2026-12-07・Ryota「…このゲームを批評してブラッシュアップしてください。不要な機能は削除して構いません」）: 止めた。
		-- どの技で声が出るかをどこにも書いていないので、ほとんどの子には何も起きず、起きても画面の字が 1 つ増えるだけだったため。
		-- コード・保存の印（PlayerData の calls）・地区の表は残すので、true にもどせば前と同じに出る。止めているあいだ、広場の絵地図の地区は全部点ける（DistrictMap）
		ENABLED = false, -- false で、かけ声・光・ノートへの記録をしない（前の画面と同じ）
		EDGE = 2, -- 地区の四角のふちから、この studs だけ内側を地区とする（ふちで声が出たり出なかったりしないように）
		COOLDOWN = 4, -- 同じ子のかけ声は、この秒に 1 回まで（連打で画面と音がうるさくならないように）
		WELCOME_DELAY = 3.2, -- 街に入ったときの案内のあと、「かけ声があるよ」の 1 行を出すまでの秒
		CALL_SECONDS = 1.4, -- かけ声を出している秒（ぽんと出て、すっと消える）
		POP_SECONDS = 0.12, -- 字が大きく出てくる秒
		FADE_SECONDS = 0.3, -- 字が消える秒
		LIGHT_SECONDS = 1.0, -- 光が消えるまでの秒（1 回ふわっと出て消えるだけ・点めつしない）
		LIGHT_RANGE = 120, -- この studs より遠い光は出さない（クライアント）
		SOUND = "clear", -- かけ声に重ねる短い音（Config.SOUND.IDS の名前。今ある音を使う。"" で鳴らさない）
		FIRST_SOUND = "fanfare", -- その地区のかけ声をはじめて聞いたときだけ（今ある音。"" で鳴らさない）
		TEXT = {
			welcome = "街には、地区ごとの かけ声が あるよ", -- 街に入ったときの案内に足す 1 行（どの技かは教えない）
			found = "街のかけ声 発見！", -- その地区のかけ声をはじめて聞いたときだけ、かけ声の下に出す
			note_added = "街のかけ声がノートにのったよ！ 「技」のボタンから見られるよ", -- はじめて聞いたとき、1 回だけ
			note_title = "街のかけ声", -- コンビノートの下の見出し
		},
	},
	-- TOWN-008: 街を「集める場所」に（磨きこみ案の 5 番・オーナー 2026-11-25 22:16 JST「4から先を作って」）。見た目だけ。
	-- 強さ・ダメージ・ふっとび・カメラは変えない。保存データは今ある calls（TOWN-004）をそのまま使う（新しい保存なし・新しい Remote なし）。
	-- 地区の色。広場の床の道しるべの帯（SCENERY.GUIDES・TOWN-005）と同じ色にそろえる（帯・絵地図・画面のふちが同じ色＝字を読まなくても分かる）
	DISTRICT_COLORS = {
		d_tenjin = { 70, 130, 200 }, -- 天神＝青（GUIDES.Tenjin）
		d_hakata = { 214, 70, 60 }, -- 博多＝赤（GUIDES.Hakata）
		d_west = { 90, 190, 210 }, -- 大濠・百道＝水色（GUIDES.West）
		d_dazaifu = { 232, 120, 150 }, -- 太宰府・宝満山＝ピンク（GUIDES.Dazaifu）
	},
	-- 広場の床の絵地図。街の形を小さくした板の上に、4 つの地区の色のます。字は無い。
	-- その子が「その地区のかけ声」を聞いたことがあると、その子の画面だけ、ますに明かりがつく（ほかの子の画面は変わらない・順位や数は出さない）
	MAP = {
		ENABLED = true, -- false で、絵地図を作らない（前の広場と同じ）
		DOOR_X = 0, -- 絵地図の「扉の点」を置く街の座標 x（扉の正面）
		DOOR_Z = 4, -- 絵地図の「扉の点」を置く街の座標 z（扉を出て 4 studs 先）。絵地図は街と同じ向き（おく＝地図の上）
		SCALE = 0.03, -- 街の 1 stud を絵地図の何 studs にするか（街 360×250 → 絵地図 約 10.8×7.5）
		Y = 0.14, -- 板の上の高さ（広場のしき石 0.11 と道しるべの帯 0.13〜0.17 の間）
		GAP = 0.15, -- ますとますのすき間（studs）
		BASE = { 246, 238, 218 }, -- 板の色（紙の色）
		SEA = { 90, 150, 200 }, -- 海の色（扉の後ろ）
		RIVER = { 120, 180, 220 }, -- 川の色
		DOOR = { 255, 255, 255 }, -- 扉の点（「いまここ」）
		DIM_MIX = 0.6, -- 明かりがつく前のますの色: 地区の色を、紙の色にこの割合でまぜる
		LIGHT_SECONDS = 0.8, -- 明かりがつくときに、ふわっと明るくなる秒（1 回だけ・点めつしない）
	},
	-- 地区に入ったときの画面のふち（その地区の色）。入ったときに少しこく出て、地区の中にいるあいだはうすく残る。出たら消える。
	-- 「光の演出：OFF」・ロッカーの画面では出さない。サーバーが位置から地区を決めて、本人にだけ知らせる（クライアントは地区の区切りを知らない）
	EDGE = {
		ENABLED = true, -- false で、画面のふちの色を出さない
		CHECK_SECONDS = 0.5, -- サーバーが地区を見なおす間かく
		WIDTH = 0.09, -- ふちの太さ（画面の短い辺に対する割合）
		ENTER_ALPHA = 0.35, -- 入ったときの、いちばんこいところのすけ具合（0 = すけない）
		STAY_ALPHA = 0.72, -- 地区の中にいるあいだのすけ具合
		ENTER_SECONDS = 0.3, -- こくなるまでの秒
		SETTLE_SECONDS = 1.2, -- うすくなるまでの秒
		LEAVE_SECONDS = 0.5, -- 出たときに消えるまでの秒
	},
}

-- FRIEND-001: 「友だちをよぶ」（FR-3.3）。Roblox 公式のさそう画面（SocialService:PromptGameInvite）を開くだけ。
-- 相手を選ぶのも、さそいを送るのも Roblox の画面の中（このゲームは名前・相手・文面を受け取らない・保存しない・サーバーへ送らない）
Config.FRIENDS = {
	ENABLED = true,
	button = "友達をよぶ", -- 右上の小さなボタン
	cannot = "今は友達をよべないよ", -- Roblox の設定などで、さそえないとき
	INTERVAL = 3, -- 連打しても 3 秒に 1 回だけ開く
}

-- INTL-001: 海外の人向けの表示（磨きこみ案の 6 番）。技の名前とかけ声に、ローマ字と短い英語を小さく足す。
-- 出すのは Roblox の言語の設定が日本語でない人だけ（SHOW = "auto"）。日本の子の画面は今までどおり。見た目だけ（強さ・保存・通信は変えない）。
-- かけ声の英語は、かけ声の文（TownDistricts・Claude の案で確定待ち）に合わせた Claude の案。文が決まったら、ここも合わせて直す
Config.INTL = {
	ENABLED = true,
	SHOW = "auto", -- "auto" = 日本語でない人だけ・"always" = みんな・"never" = 出さない
	MOVES = {
		jab = "Jab",
		straight = "Straight",
		hook = "Hook",
		uppercut = "Uppercut",
		lowKick = "Low kick",
		middleKick = "Middle kick",
		teep = "Mae-geri (front kick)",
		knee = "Hiza-geri (knee)",
		highKick = "High kick",
		bow = "Rei (bow)",
		guts = "Guts pose",
		clap = "Hakushu (clap)",
		wai = "Wai (Thai greeting)",
		waikru = "Wai Kru (pre-fight thanks)",
	},
	-- 地区の id → かけ声のローマ字と意味（TownDistricts の id と同じ）
	CALLS = {
		d_tenjin = "Tenjin midoru, yoka-bai! = Nice middle kick!",
		d_hakata = "Hakata sutoreeto, yoka ne! = Good straight!",
		d_west = "Momochi mae-geri, sugoka! = Awesome front kick!",
		d_dazaifu = "Homanzan haikikku, takaka! = So high!",
	},
	TEXT = {
		ringout = "Ring out!",
		tometa = "Blocked it!", -- P2-TOMETA-001
		fight = "Fight!", -- P2-REFEREE-001
		stop = "Stop!", -- P2-REFEREE-001
		last30 = "Last 30 seconds!", -- P2-LAST30-001
		last_stand = "Final round!", -- P2-LAST30-001
		last_watch = "Watch till the end!", -- P2-LAST30-001
		found = "New town call!",
		photo = "Photo spot! Pick a pose from 「技」 (Moves)",
	},
}

-- I18N-001: 7 つの言語（英語・韓国語・簡体字・繁體字・タイ語・インドネシア語・ベトナム語）で遊べるようにする（オーナー 2026-12-08
--   「以下言語に対応できるようにしてください。英語 / 韓国語 / 簡体字 / 繁體字 / タイ語 / インドネシア語 / ベトナム語」）。
-- 画面の字を、Roblox の言語の設定（日本語でない人）か「遊び方」の言語えらびに合わせて置きかえる（client/Localizer.luau）。
-- 訳の元は i18n/*.json、ゲームが読む表は src/shared/LangData/*.json（scripts/i18n.py が作る）。見た目だけ（強さ・保存・通信は変えない）。
-- 日本語の人の画面は今までどおり。訳を足すときは i18n/*.json に 1 行足して python scripts/i18n.py。
Config.I18N = {
	ENABLED = true,
	FORCE = nil, -- 確かめ用: "en"・"th" などにすると、Roblox の言語の設定にかかわらずその言語で始まる（ふだんは nil）
}

-- BADGE-001: Roblox 公式のバッジ（FR-3.1）。勝ち負けに関係しない記念だけ。IDS は Creator Hub で作ったバッジの番号。
-- 0 のものは何もしない。バッジは 2026-11-24 に Creator Hub で作成ずみ（3 つともアクティブ）。名前・説明・絵は docs/BADGES.md
Config.BADGES = {
	ENABLED = true,
	IDS = {
		first_match = 1115655392555497, -- 試合（コーチとの練習も）を 1 回さいごまで遊んだ
		town_walk = 772727022126840, -- 福岡の街に出た
		all_moves = 749672823013734, -- 9 つの技を全部当てたことがある
		town_calls = 0, -- TOWN-004: 街の 4 地区の全部でかけ声を聞いた（任意）。0 のあいだは何もしない。Creator Hub でバッジを作るのはオーナー（docs/BADGES.md）
		first_combo = 0, -- P2-COMBO-001: コンビを 1 回当てた（任意）。0 のあいだは何もしない。Creator Hub でバッジを作るのはオーナー（docs/BADGES.md）
	},
}

-- P1-MOTION-001: 打撃の入力（docs/COMBAT_MOTION_PLAY.md）。スマホは画面のボタン、パソコンはキー（J・K・L／Z・X・C）と左クリック
Config.INPUT = {
	CLICK_JAB = true, -- 左クリックでジャブ／パンチ（画面のボタンの上でないとき）
	-- FEEL-001（さわり心地）: クライアントだけ。強さ・当たり・間（COOLDOWN）・サーバーの受け付けは変えない。
	PRESS_FIRE = true, -- 技のボタンは「指をはなした時」でなく「押した瞬間」に出す（false で前と同じ: はなした時）
	PRESS_SQUASH = 0.88, -- 技のボタンを押したとき、この大きさまで一瞬へこんでもどる（1 でへこまない）
	-- 先行入力: 次の技を出せるまで残りこの秒以内に押した技は、捨てずにおぼえて、出せるようになった瞬間に 1 回だけ出す。
	-- 0 で前と同じ（早すぎた入力は捨てる）。何回押しても出るのは最後の 1 回だけ（連打で技がたまらない）
	BUFFER = 0.15,
	-- おぼえた入力を送るのは、出せるようになってからこの秒あと（通信のおくれが縮んだ時に、サーバーの間より早く届いて捨てられないように）
	BUFFER_PAD = 0.04,
}

-- SOUND-001: 効果音と BGM（クライアントだけ・見た目と同じかざり）。
-- 音は Roblox のクリエイターストアにある、Roblox と契約した会社の音源だけを使う（自分では上げない）:
--   効果音 = Pro Sound Effects（作成者 ProSoundEffects）、音楽 = APM Music（作成者 APMOfficial）。出どころの一覧は docs/SOUND_CREDITS.md。
-- IDS は音の番号。番号をいくつか並べると、鳴らすたびにその中から 1 つを選ぶ（同じ音のくり返しに聞こえない）。0 や空は鳴らさない
Config.SOUND = {
	ENABLED = true,
	IDS = {
		swing = { 9120728815, 9120728883, 9120729007, 9120729339 }, -- 技を出した音（Whoosh Heavy Punches）
		hit_light = { 9113573976, 9113576289, 9113568795, 9113575800, 9113575851, 9113574645 }, -- 軽く当たった音（Boxing Hits＝グローブ）
		hit_heavy = { 9117969584, 9117969687, 9117969717, 9117969878, 9117969892 }, -- 強く当たった音（Punch Kit Beefy Hit）
		ringout = { 9119198150 }, -- リングの外へ（Slide Whistle）
		bell = { 9113421646 }, -- 試合のはじまりのゴング（Bell Rings）
		fanfare = { 1844584698 }, -- 試合の終わり（APM「Winner」5 秒）
		cheer = { 9120974402 }, -- 試合の終わりのはく手と声えん（Wrestling Crowd・ファンファーレに小さく重ねる）
		clear = { 9126073001 }, -- お題クリア（Bell Tone Ding）
		click = { 9119717529 }, -- ボタン（Switch Click）
		bgm_lobby = { 1843599021 }, -- ジムと街の BGM（APM「Fun Arcade」）
		bgm_match = { 1841067508 }, -- 試合中の BGM（APM「Starburst」）
		drum = {}, -- P2-LAST30-001: 残り 10 秒からの太鼓の合図（Pro Sound Effects の太鼓を PC で選んで番号を入れる。空のあいだは click で代わりに鳴らす）
	},
	VOLUME = { swing = 0.4, hit_light = 0.7, hit_heavy = 0.85, ringout = 0.55, bell = 0.6, fanfare = 0.6, cheer = 0.3, clear = 0.5, click = 0.25, bgm_lobby = 0.4, bgm_match = 0.45, drum = 0.5 },
	SCREEN = { "swing", "hit_light", "hit_heavy", "ringout", "bell", "fanfare", "cheer", "clear", "click", "drum" }, -- 画面の音として先に用意しておくもの
	PITCH_SPREAD = 0.06, -- 技と当たりの音は、鳴らすたびに速さを ±6% ゆらす（自然に聞こえる）
	PITCHED = { swing = true, hit_light = true, hit_heavy = true },
	MIN_GAP = 0.08, -- 同じ音を重ねない間隔（秒）
	HIT_GAP = 0.12, -- 同じ 1 発の当たりの音を 2 回鳴らさない
	MUSIC_FADE = 1.2, -- BGM の入れかえにかける秒
	LOAD_CHECK_AFTER = 12, -- この秒数たっても読みこめない音があれば、Output に知らせる
	ROLLOFF_MIN = 12, -- ほかの人の音: ここまでは同じ大きさ（studs）
	ROLLOFF_MAX = 70, -- ここより遠いと聞こえない
	TEXT = { on = "音：ON", off = "音：OFF" },
}

-- P2-SPAR-001: コーチとのスパー（ジムのリング）。オーナー 2026-12-03 のカード「全部OK、1→2→3の順に作る」（設計 docs/proposals/BATTLE_FUN_1to3_2026-12-03.md 3 章・
-- 5 章の S4 の例外をふくむ承認）。1 人の練習の板で強さをえらんで「はじめる」を押したときだけ、コーチが打ってくる（初めは今までどおり打たない）。
-- 強さの差は「打つ前の合図の長さ（tell）」「打ったあとのすき（recover）」「攻める間かく（gap）」だけ。1 発のダメージ・ふっとび・届く距離・発生・間かくは
-- その技の §8-SMASH の凍結値のまま（コーチはハイキック・ひざ・必殺技を使わない）。コーチのガードは「同じ技を 2 回続けて当てると、次の 1 発を止める」（ふつう・つよい）。
-- 勝ち負け: コーチを COACH_STOCKS 回リングアウト＝クリア・自分のストック 0＝おしい・時間切れはのこりのストック比べ（同じなら引き分け）。クリアは強さごとに ✓（保存・本人だけ）。
-- 2 人目がモンコンを着けたら、今までどおり練習をやめて 2 人の試合へ（スパーも止まる）。false で前と同じ（板にスパーが出ない）
Config.SPAR = {
	ENABLED = true,
	LEVELS = { "easy", "normal", "hard" }, -- 板に 3 つならべる（押すと、その強さですぐ始まる・BRUSH-COACH-001）
	READY = 3, -- 「よーい」の秒（このあいだコーチは打たない）
	COACH_STOCKS = 3, -- スパーのときだけのコーチのストック
	APPROACH = 0.85, -- この割合 × ジャブの届く距離まで近づいたら止まる
	TELL_COLOR = { 255, 220, 80 }, -- 合図の光の色（体のふち）
	GUARD_COLOR = { 90, 170, 255 }, -- コーチがガードしているときの体のふち
	GUARD_SECONDS = 2.5, -- 同じ技 2 回で手を上げてから、この秒たっても次が来なければ下ろす
	-- SPAR-LEVEL-002（オーナー 2026-12-07「コーチのレベルがつよいでも弱いです。いまのつよいをよわいにして、ふつう、つよいのレベルをもっと上げてください」）:
	-- easy は前の hard とまったく同じ数。normal・hard は合図・すき・間かくを短くし、頭のよさ（読みのガード・打ち返し・3 発の続け・追いかけ・
	-- まん中がわへの回りこみ・ふちをさける・ガードの横へ回る・しめの前げり）を足す。1 発のダメージ・ふっとび・届く距離・発生・技の間かく（S8）は変えない。
	-- 合図（黄色いふちと「！」）はどの強さでも必ず出す。意味は SparCoach.luau の上の説明
	LEVEL = {
		-- ONBOARD-FIGHT-001（2026-12-14・Ryota「原因を分析して対策して」）: はじめて来た人の 1 戦目だけのやさしいスパー。
		-- LEVELS に入れないので、板には出ず・えらべず・クリアの印も保存しない。easy より合図と間かくを長く、続けて打たず、コーチのストックを 2 にする（ONBOARD-FIGHT-002 で 1）
		-- （Studio で何もしないと約 50 秒で負けたので、間かく 2.0 → 3.0・合図 0.8 → 1.0・続け打ちなしにした・2026-12-14）
		-- ONBOARD-FIGHT-002（2026-12-15 朝の確認）: 公開後 7 日のファネルで、1 戦目を始めた 37 人のうち 23 人（62%）が終わる前にぬけた。
		-- いちばん大きいぬけ口なので、コーチのストックを 2 → 1 にして 1 戦目を約半分の長さにする（ダメージ・ふっとびの凍結値は変えない）
		intro = { tell = 1.0, recover = 0.9, gap = 3.0, guard = false, combo = 0, chain = 0, coachStocks = 1, moves = { { "jab", "jab" }, { "frontKick", "teep" } } },
		easy = { tell = 0.55, recover = 0.5, gap = 1.3, guard = true, combo = 0.4, chain = 1, moves = { { "jab", "jab" }, { "frontKick", "teep" }, { "frontKick", "middleKick" } } },
		normal = {
			tell = 0.4, punishTell = 0.3, recover = 0.35, gap = 0.9, guard = true, combo = 0.6, chain = 2,
			react = 0.3, reactHold = 0.5, punish = 0.45, chase = true, corner = true, edge = true, guardWait = 1.0,
			finisher = 90, speed = 16.5, tick = 0.07,
			moves = { { "jab", "jab" }, { "jab", "straight" }, { "frontKick", "teep" }, { "frontKick", "middleKick" } },
		},
		hard = {
			tell = 0.3, punishTell = 0.22, recover = 0.22, gap = 0.6, guard = true, combo = 0.85, chain = 2,
			react = 0.55, reactHold = 0.6, recoverGuard = true, punish = 0.85, chase = true, corner = true, edge = true, flank = true,
			finisher = 70, speed = 18, tick = 0.05,
			moves = { { "jab", "jab" }, { "jab", "straight" }, { "jab", "hook" }, { "frontKick", "teep" }, { "frontKick", "middleKick" } },
		},
	},
	-- 続けて打つときの 2 発目・3 発目（easy は 2 発目だけ＝前の hard と同じ ジャブ → ストレート）
	CHAIN = { { "jab", "straight" }, { "frontKick", "middleKick" } },
	RING_MARGIN = 3, -- edge: コーチはリングのふちからこの studs より内がわにいる（ジムだけ）
	TEXT = {
		level = { none = "スパー：なし", easy = "スパー：易しい", normal = "スパー：ふつう", hard = "スパー：強い" },
		name = { easy = "易しい", normal = "ふつう", hard = "強い" },
		start = "スパーを始める",
		running = "スパー中",
		section = "スパー（ガネーシャが打ってくる）", -- BRUSH-COACH-001: 板の段の名前。強さのボタンを押すと、すぐ始まる
		section_short = "スパー", -- BRUSH-COACH-001: 低い画面（横向きのスマホ）の段の名前
		-- PLAY-REVIEW-001: ✓ は「えらんでいる」に見えた（ロッカーの ✓ は「えらんでいる色」）。クリアの印は、技の板の ★ と同じ「できた」の印にする
		done_mark = " ★",
		ready = "よーい…",
		go = "始め！ ガネーシャの体が光ったら、来るよ！",
		win = "スパー クリア！",
		lose = "おしい！ もう1回？",
		ringout_keep = "リングの外へ！ のこり %d 回。そのままリングにもどろう", -- SPAR-KEEP-001: スパーでリングアウトしたとき（モンコンは着けたまま）
		draw = "引き分け！",
		next = "次は「%s」にちょう戦！",
		guard_up = "ガネーシャ：同じ技ばかりだと、止めるよ！",
	},
	-- TOWN-SPAR-001: 福岡の街でもコーチをよべる（オーナー 2026-12-03「街並みに出ても相手してもらえるようにして」・設計 版2 3-3）。
	-- 街のモンコンのあいだだけ「コーチをよぶ」。その子とコーチの 2 人だけが当たる（ほかの子の技は当たらない・コーチの体は人とぶつからない）。
	-- リングアウトはないので、強くふっとばした回数（街の戦いと同じ決まり）で決める。負けてもモンコンは外さない。false で街にコーチは来ない
	-- CUT-TOWNSPAR-001（オーナー 2026-12-23「ガネーシャをよぶの機能はなくしてしまってよいです」）: 取りやめ。ENABLED = false で、
	-- 「ガネーシャをよぶ」のボタン・強さの板・砂時計・結果の板は作られず、サーバーも「よぶ」を受けない。ジムのスパー（ガネーシャと練習）は今までどおり。
	-- 当たりの組（TownSparCoach・PlayerBodies）は神さまたちが使うので、切っていても TownSparService が作る。true にもどすと、前のとおりに動く
	TOWN = {
		ENABLED = false,
		MAX_COACHES = 4, -- 1 つのサーバーで同時に来られるコーチ（帰るとちゅうも数える）
		RECALL_WAIT = 10, -- コーチが帰ってから、よび直せるまでの秒
		DURATION = 180, -- 砂時計（秒）。水にいるあいだは止まる
		WARN_AT = 30, -- のこりこの秒で「そろそろおしまい」（本人だけ）
		OUTS = 3, -- この回数 強くふっとばしたら勝ち（ふっとばされたら負け）
		DROP_HEIGHT = 30, -- コーチがとんでくる高さ
		LAND_DIST = 7, -- 子の前のこの距離に下りる
		HELLO = 1, -- 着地して手をふるあいだ（打たない）
		REAPPEAR_DIST = 70, -- これより遠くへはなれたら、子のそばに出直す
		STUCK_SECONDS = 3, -- 近づけないまま、この秒たったら出直す
		AWAY_LEAVE = 15, -- 水・コートにこの秒いたら「またね！」で帰る
		AGAIN_DELAY = 3, -- 「もういちど」から始まるまで
		REQUEST_INTERVAL = 0.8, -- 1 人がボタンを送れる間かく
		TEXT = {
			call = "ガネーシャを\nよぶ",
			go = "よぶ",
			close = "とじる",
			hello = "さあ、こい！",
			warn = "そろそろおしまい",
			win_at = "%sでスパー クリア！",
			win = "スパー クリア！",
			again = "もう一度",
			stop = "終わる",
			busy = "今、ガネーシャは他の子と練習中！ 少し待ってね",
			wait = "ガネーシャは休けい中。少し待ってね",
			bye = "またね！",
			paused = "ガネーシャは待っているよ",
			left = "残り",
		},
	},
}

-- TOWN-GODS-001（2026-12-07・オーナーの依頼「神々のキックの神さまを街にうろつかせて、攻撃したら追いかけて戦ってくる」）:
-- オーナーの別のゲーム「アンカレッジの神々のキック」の神さまが、1/13 の街の 4 つの地区を歩く（2026-12-07 に 10 体へ）。街のモンコンの子が技を当てると
-- 「勝負だ！」とその子だけを相手に戦い（街のスパーと同じ SparCoach の頭・合図の「！」あり）、OUTS 回ふっとばした方の勝ち。
-- 1 発のダメージ・ふっとび・届く距離・発生・間かく（§8-SMASH）は変えない。負けてもモンコンは外れない・保存するのは総攻撃のアンカレPだけ（ANCHOR-P-GODS-001）。
-- 勝負が終わると、神さまはおじぎ（手を合わせる）をして、また歩きだす。ほかの子の技は、勝負中の 2 人に当たらない。
-- 神さまは「修行中の神さま」としてあつかい、たおれる・消える・こわれる見せ方はしない（ふっとぶだけ）。false で街に神さまは出ない
Config.TOWN_GODS = {
	ENABLED = true,
	-- 総攻撃（オーナー 2026-12-07「神々1人を攻撃すると全員襲ってくるようにしてください。」）: 1 体をたたくと、ほかの神さまも集まってきて、その子と勝負する。
	-- 強くふっとばすの決まりは街の戦いと同じ（STREET.LAUNCH_POWER_RATIO）。保存するのはアンカレPだけ（倒すたびと全員のボーナス・ANCHOR_P.GODS_P_EACH）
	GOD_OUTS = 1, -- 神さまは、この回数 強くふっとばされたら「まいった！」でぬける（HITS_TO_BEAT があるときは使わない）
	-- TOWN-GODS-004（オーナー 2026-12-11「神様は1発攻撃するごとに1.5倍の大きさになって、5発で倒せるようにして。」）:
	-- 子の技が神さまに 1 発当たるごとに、神さまの体が GROW_PER_HIT 倍ずつ大きくなる（重ねがけ・足は地面のまま）。HITS_TO_BEAT 発目で「いい技だ！」でぬける。
	-- 総攻撃を始めた 1 発目も数える。大きさは勝負が終わる（ぬける・おしまい）ともとにもどる。1 発のダメージ・ふっとび・届く距離（§8-SMASH）は変えない。
	-- 大きい体にも技がとどくように、当たる高さの差だけは体の大きさに合わせる（SmashCombatService.resolveHit）。nil で前と同じ（GOD_OUTS）
	HITS_TO_BEAT = 5,
	GROW_PER_HIT = 1.5,
	KID_OUTS = 5, -- 子がこの回数 強くふっとばされたら、神さまたちの勝ち
	DURATION = 150, -- 勝負の長さ（秒）。過ぎたら「時間切れ」で、勝った数を知らせる
	ACTIVE = 3, -- 同時に打ってくる神さまは、子に近い順にこの数まで（ほかは輪になって順番を待つ＝囲んでたたき続けない）
	RING = 11, -- 順番待ちの神さまが立つ、子からの距離
	ARRIVE_GAP = 2, -- 2 体目からは、この秒ごとに 1 体ずつ、近い神さまから集まる
	WALK_JOIN = 45, -- これより近い神さまは歩いて来る。遠い神さま（ほかの地区）は、白いけむりで子の近くに出る
	ARRIVE_DIST = 13, -- けむりで出る所の、子からの距離
	BREATHER = 1.5, -- 子が強くふっとばされたら、起き上がるまで神さま全員がこの秒 打たない
	FLY_GRACE = 6, -- ふっとばされて（子でも神さまでも）この秒のあいだに遠くはなれたら、神さまは白いけむりで子の近くへ出直す
	POP_TRIES = 5, -- けむりで出る所が子のまわりに見つからないとき、この回数で呼ぶのをやめる
	STOP_HINT_DELAY = 4, -- 始まってからこの秒で「やめたいときは…」を知らせる
	AWAY_SECONDS = 15, -- 子が水の中にいるあいだは、神さまは待ち、時間も止まる。この秒 続いたら「またね」でおしまい
	RUN_SECONDS = 6, -- 子が自分で走って全員から GIVE_UP_DIST より遠くへはなれ、この秒 続いたら「またね」でおしまい（にげればやめられる）
	HELLO = 1.2, -- 「勝負だ！」と言ってから打ち始めるまで（不意打ちにしない）
	GIVE_UP_DIST = 60, -- 子がこれより遠くへはなれて（ふっとんでいる最中は数えない）
	GIVE_UP_SECONDS = 3, -- この秒 続いたら「またね」でおしまい（追いかけっこを続けない）
	STUCK_SECONDS = 4, -- 近づけないまま（屋根の上など）この秒たったら「またね」でおしまい
	REST = 4, -- 勝負のあと、おじぎをしてまた歩きだすまで
	REMATCH_WAIT = 12, -- 同じ子が同じ神さまとまた勝負できるまでの秒
	WALK_SPEED = 8, -- 歩くときの速さ（勝負中は SPAR.LEVEL の speed）
	-- TOWN-GODS-003（オーナー 2026-12-11「稽古をつける神様の動きは3倍にして」）: 神さまの動く速さ（歩く・勝負中に近づく・追いかける）を
	-- この倍にする。歩く足の動きも同じだけ速く見せる。合図・技の COOLDOWN・1 発のダメージ・ふっとび・届く距離（§8-SMASH）は変えない。ジムと街のスパーのコーチは変えない
	MOVE_MULT = 3,
	-- TOWN-GODS-002（オーナー 2026-12-07「神々の攻撃速度を早く」）: 勝負中の神さまの「すき」と「攻める間かく」を SPAR.LEVEL のこの倍にする（0.5 = 半分）。
	-- 合図（黄色いふちと「！」の長さ）・技の COOLDOWN・1 発のダメージ・ふっとび・届く距離（§8-SMASH）は変えない。ジムのスパーと街のスパーは変えない
	ATTACK_PACE = 0.5,
	WANDER_STEP = 22, -- 次に歩く所は、今の所からこの studs 以内
	WANDER_PAUSE = { 2, 5 }, -- 着いてから次に歩きだすまで（秒の はば）
	HOME_LEASH = 90, -- 生まれた所からこれより遠くへ行ったら（ふっとんだ・落ちた）、白いけむりで生まれた所へもどる
	-- GODS-UNIQUE-001（オーナー 2026-12-26「出現する神は一意にして、ヒンズー教の神々と神道の神々をすべて出現させたい」）:
	-- 名簿 src/shared/GodRoster.json（116 柱・1 行 1 柱）の場所に、1 柱ずつ 1 か所だけ出す（MORE は使わない＝同じ神さまが 2 か所に出ない）。
	-- 体は今の 10 体（GODS）と、Blender で作った 106 柱（src/shared/GodBodies.json・2026-12-26 に上げた漫画ふうの顔）。
	-- false = 前と同じ（GODS の地区＋MORE の名所の 30 体）。調べる台本: scripts/check-gods-unique.py（CI）
	ROSTER = {
		ENABLED = true, -- GODS-UNIQUE-001: 106 柱の体を上げ、Studio の 1 人 Play で 116 柱・重なり 0 を確かめたので ON（2026-12-26）
		BOOK_RING = 14, -- book（LandmarkBook の名所）のまわり: 名所の半径 r の外から、この studs（1/13 の街の数）の輪
		-- 遠い神さまの体は作らない（116 柱を全部作るとスマホが重い）。クライアント: カメラから NEAR studs より近いと体を作り、FAR より遠いと消す。
		-- サーバー: Blender の体の見本（TownGodLooks）は、子が NEAR（＋歩く広さ）より近い時だけ置き、はなれて KEEP 秒で消す
		LAZY = { NEAR = 3000, FAR = 3800, KEEP = 120 },
		-- GODS-TAG-001: 神さまの名前と HP の札が見える遠さ（自分の体からの studs）。116 柱になって、A06 横で遠くの札が横一列に重なり、
		-- 上の「ランク」「やめる」の帯にかぶったため。前はカメラから 2200 まで全部（この行を消すと前と同じ）。合図の「！」と技の名前・大はにわの札は変えない
		TAG_DIST = 900,
	},
	GODS = {
		-- id は内部の名前だけ（保存しない）。district は Town13Play.DISTRICT_RECTS の id。level は SPAR.LEVEL の id
		{
			id = "krishna", name = "クリシュナ", district = "d_tenjin", level = "easy",
			model = 136597308082538, -- Model「TownGod_Krishna_R15_4k」（15 部品・骨つき・4,000 三角形。10 体で重くならないよう 6,000 から減らした・2026-12-07）
			texture = 82747427384256, -- HERO-CHARS-001: 作りこんだ色の画像（1024・同じ並びの UV。前は 131253332862953）
		},
		{
			id = "garuda", name = "ガルーダ", district = "d_hakata", level = "normal",
			model = 127172935902626, -- Model「TownGod_Garuda_R15_4k」（15 部品・骨つき・4,000 三角形。10 体で重くならないよう 6,000 から減らした・2026-12-07）
			texture = 135698207003857, -- HERO-CHARS-001: 作りこんだ色の画像（1024・同じ並びの UV。前は 124182282564152）
		},
		{
			id = "susanoo", name = "スサノオ", district = "d_west", level = "hard",
			model = 93745700438849, -- Model「TownGod_Susanoo_R15_4k_noblade」（4,000 三角形・腰の刀を外した。凍結仕様の「武器」NG・Codex #280 P1）
			texture = 94360657951185, -- HERO-CHARS-001: 作りこんだ色の画像（1024・同じ並びの UV。前は 137179756724021）
		},
		-- 2026-12-07 オーナー「すべての神々が出現するようにしてください」: 神々のキックの残りの 7 体（同じ作り方・4,000 三角形）
		{
			id = "lakshmi", name = "ラクシュミー", district = "d_tenjin", level = "easy",
			model = 73629679844722, -- Model「TownGod_Lakshmi_R15_4k」（15 部品・骨つき・4,000 三角形。10 体で重くならないよう 6,000 から減らした・2026-12-07）
			texture = 104425142863002, -- HERO-CHARS-001: 作りこんだ色の画像（1024・同じ並びの UV。前は 110896846204046）
		},
		{
			id = "ganesha", name = "ガネーシャ", district = "d_tenjin", level = "easy",
			model = 133515335752816, -- Model「TownGod_Ganesha_R15_4k」（ジムのコーチ〔1.2 万三角形〕と同じ元の FBX から、4,000 三角形で作り直した）
			texture = 92659332090192, -- HERO-CHARS-001: 作りこんだ色の画像（1024・同じ並びの UV。前は 104893387984112）
		},
		{
			id = "kali", name = "カーリー", district = "d_hakata", level = "hard",
			model = 104680270246268, -- Model「TownGod_Kali_R15_4k_noblade」（4,000 三角形・手の小刀 10 本を外した。凍結仕様の「武器」NG・Codex #280 P1）
			texture = 93525044414815, -- HERO-CHARS-001: 作りこんだ色の画像（1024・同じ並びの UV。前は 71103859046073）
		},
		{
			id = "amaterasu", name = "アマテラス", district = "d_west", level = "normal",
			model = 125746265904533, -- Model「TownGod_Amaterasu_R15_4k」（15 部品・骨つき・4,000 三角形。10 体で重くならないよう 6,000 から減らした・2026-12-07）
			texture = 91984647545866, -- HERO-CHARS-001: 作りこんだ色の画像（1024・同じ並びの UV。前は 101580346025965）
		},
		{
			id = "shiva", name = "シヴァ", district = "d_dazaifu", level = "hard",
			model = 134938693036140, -- Model「TownGod_Shiva_R15_4k」（15 部品・骨つき・4,000 三角形。10 体で重くならないよう 6,000 から減らした・2026-12-07）
			texture = 99985897008320, -- HERO-CHARS-001: 作りこんだ色の画像（1024・同じ並びの UV。前は 137773042833874）
		},
		{
			id = "vishnu", name = "ヴィシュヌ", district = "d_dazaifu", level = "normal",
			model = 120801361105366, -- Model「TownGod_Vishnu_R15_4k」（15 部品・骨つき・4,000 三角形。10 体で重くならないよう 6,000 から減らした・2026-12-07）
			texture = 79080965370798, -- HERO-CHARS-001: 作りこんだ色の画像（1024・同じ並びの UV。前は 125738135336792）
		},
		{
			id = "brahma", name = "ブラフマー", district = "d_dazaifu", level = "normal",
			model = 74943659612540, -- Model「TownGod_Brahma_R15_4k」（15 部品・骨つき・4,000 三角形。10 体で重くならないよう 6,000 から減らした・2026-12-07）
			texture = 86855670677252, -- HERO-CHARS-001: 作りこんだ色の画像（1024・同じ並びの UV。前は 136815386450231）
		},
	},
	-- TOWN-GODS-GIANT-001（オーナー 2026-12-15「神々も大はにわと同じく巨大化させて、大きいときだけ襲ってくるようにして。」）:
	-- 実寸の街（HP の戦い・TOWN_GIANTS が動いているとき）では、神さま 30 体も大はにわと同じ大きさ（13 倍の子と同じくらい）で自分の場所を歩き回り、
	-- 街のモンコンを着けた 13 倍の子だけに近づいて、大はにわと同じ決まり（赤い輪と「！」の合図 → パンチ・ふみつけ。輪の外・ジャンプ・ガードでよける）で打つ。
	-- 1 倍の子・モンコンなしの子は打たない（足もとに 3 回当てるとよろけるのは大はにわと同じ）。体はサーバーの数字だけで、見た目はクライアントが作る
	-- （server/TownGiantService の「住んでいる大きな体」・client/TownGiants）。ウェーブの数には入らない。
	-- HP が 0 になると「いい技だ！」でふっとび（アンカレP GODS_P_EACH・ランクのパワー god・HP +HEAL_ON_DOWN）、RESPAWN 秒あとに白いけむりで自分の場所へもどる。
	-- このときは、前の「1 体に当てると全員でけいこ」（総攻撃・1 倍の体）は動かない。ENABLED = false で前と同じ（1 倍の神さまと総攻撃）。保存はアンカレPとランクだけ（前と同じ）
	GIANT = {
		ENABLED = true,
		RESPAWN = 45, -- 技が決まってから、自分の場所へもどるまで（秒）
		WAKE = 2000, -- 子がこの studs より遠いときは、立って待つ（30 体が動きつづけない）
		SPOT_TRIES = 40, -- 立てる所をさがす回数（1 回の出なおしごと）
		RETRY = 10, -- 立てる所がないとき、この秒あとにまたさがす
		-- 強さ（GODS の level ごと）。数の読み方は TOWN_GIANTS.KINDS と同じ（punch・stomp = { 合図の秒, HP をへらす数, 輪の半径 }）
		LEVELS = {
			easy = { size = 1.0, hp = 200, speed = 100, wander = 45, punch = { 1.0, 12, 46 }, stomp = { 1.2, 15, 80 }, cooldown = { 2.2, 3.4 } },
			normal = { size = 1.15, hp = 300, speed = 115, wander = 50, punch = { 0.95, 14, 52 }, stomp = { 1.2, 17, 92 }, cooldown = { 2.0, 3.0 } },
			hard = { size = 1.3, hp = 420, speed = 130, wander = 55, punch = { 0.9, 16, 58 }, stomp = { 1.1, 20, 105 }, cooldown = { 1.8, 2.8 } },
		},
		TEXT = {
			hint = "モンコンを着けて大きくなると、神さまがけいこをつけてくれるよ",
			stagger = "足もとに当てた！ 神さまがよろけた",
			out = "%sに技が決まった！ いいけいこだったね",
			out_p = "%sに技が決まった！ アンカレP +%d",
		},
		-- GODS-CHASE-001（Ryota 2026-12-23「襲ってくる神々のスピードも5倍にして、建物の上もジャンプして追ってくるようにして」）:
		--   ・速さ: 子をねらって追う間（と、自分の場所へ帰る間）の速さを LEVELS の speed × SPEED にする（歩き回る wander・合図の長さ・HP をへらす数は前と同じ）
		--   ・建物の上: 前は平らな地面しか歩けず、屋根・高架の上の子は「届かない」とあきらめていた。追う間は建物・高架・山の上にも立てる。
		--     高さが JUMP_MIN より大きく変わる所へは、ジャンプする（状態 "jump"・その間は打たない・歩かない・子の技も当たらない）。
		--     道すじは「まっすぐ上がる → 横へ → 下りる」で、その道すじに物があれば飛ばない（今の段を歩いてふちへ行く・回り道をさがす）。
		--     子が屋根の上なら屋根へ飛び乗り、子が下りれば飛び下りる。道をふさぐ建物も飛びこえて来る。打てるのは前と同じ「同じ段」（TOWN_GIANTS.LEVEL_BAND）だけ
		--   ・歩き回る間は前と同じ地面だけ（屋根の上に残った神さまは、歩いて下りる）。乗っていた建物が吹っ飛ばされたら下へ飛び下りる
		--   ・屋根の上の神さまには、下の子の技は届かない（子の頭 + STEP_OVER より上の足もとには当たらない）
		--   ・子に当てたあとは、どの神さまもその子を REST 秒待つ（速くなった分、ふっとんだ子が起き上がって動く間を残す）
		-- 大はにわ（ウェーブ）・1 倍の神さま・§8 の凍結値は変えない。新しい Remote・保存なし。ENABLED = false で前と同じ（ROOF = false で、速さと当てたあとの待ちだけ）
		CHASE = {
			ENABLED = true,
			SPEED = 4, -- 追う・帰る速さの倍率（GODS-CHASE-001 で 5 → SPEED-4X-001 オーナー 2026-12-24「今の5倍から4倍にして。神々も。」で 4）
			ROOF = true, -- 建物の上へジャンプして追う
			JUMP_MIN = 12, -- これより高さが変わる所へはジャンプ（studs）。これ以下は歩いて上り下り
			JUMP_TIME = { 0.45, 1.1 }, -- ジャンプの長さ（秒・いちばん短い, いちばん長い）
			JUMP_PER = 600, -- 高さの差がこの studs ふえるごとに、ジャンプが 1 秒長くなる
			CLEAR = 14, -- ジャンプは、高いほうの所よりこの studs 上まで上がってから横へ動く（屋根のふち・手すりをこえる）
			JUMP_BODY = 8, -- ジャンプの道すじを確かめる箱のはば（studs）
			DETOUR_GAP = 0.5, -- 子の真上・真下で飛べないとき、回り道をさがす間かく（秒）
			DETOUR_SECONDS = 3, -- 回り道にかける長さの上限（秒）
			SLOPE = 0.3, -- 立てる面のかたむき（面の上向き法線の Y がこれより小さい＝かべのような面には立たない）
			STEP_CHECK = 16, -- 速い一歩を、この studs ごとに区切って立てるか確かめる（間の細い建物を通りぬけない）
			STEP_PARTS = 5, -- 1 歩で確かめる区切りの上限（サーバーが重い回でも、1 歩は STEP_CHECK × これまで）
			JUMP_GAP = 0.5, -- 着地してから、次のジャンプまで（秒・ジャンプの間は子の技が当たらないので、続けて飛ばない）
			REST = 4, -- 子に当てたあと、神さまたちがその子を追う・打つのを待つ秒（PC の確認: 待ちなしだと、立ったままの子が 37 秒で 11 回打たれた）
			-- GODS-CHASE-002（GODS-CHASE-001 の PC 確認 5 回目と Codex A6 の残りの直し）:
			WALK_BODY = 2, -- 速い一歩の通りぬけを見る、体の高さの細い箱のはば（studs。前は 2 本の光で、その間のはりを通りぬけた）
			DETOUR_ALONG = 6, -- 回り道で、今の段の所から子の段の所をさがす長さ（STEP_CHECK の何こ分。前は 4）
			DETOUR_FAR = 240, -- 屋根・高架の上で近くに飛べる所がないとき、今の段をたどってふちをさがす長さ（studs・はば 320 の高架のまん中から両方のふちに届く）
			DETOUR_FAR_STEP = 24, -- ふちをさがす間かく（studs）
			DETOUR_PER_TICK = 2, -- 1 回（tick）に回り道をさがす神さまの数の上限（重さ）
			DETOUR_BAD = 5, -- 回り道で着けなかったふちを、えらばない秒
			LEVEL_GIVE = 6, -- GODS-CHASE-003: 子の近く（LEVEL_NEAR studs まで）で段がちがうままこの秒たったら、いったんあきらめる（屋根の上なら走って下りてから、またねらう）
			LEVEL_NEAR = 300,
			WAIT_GIVE = 8, -- GODS-CHASE-004: ねらったまま進めずに待つ（まわりがいっぱい・遠くで待ちがくり返される）のがこの秒続いたら、いったんあきらめて歩き回る
			REST_NEAR = 1.5, -- 待ち（REST）の間も、同じ段で技のきょりのこの倍より遠い神さまは地面を歩いて近づく（段がちがう神さまは、待ちの間もジャンプ・回り道で子の段へ来る。打つのは待ちのあと）
			-- GODS-WATER-001（オーナー 2026-12-30「神々が川や海、池など水のところを進めません。ジャンプして飛び越えてこれるようにしてください。」）:
			-- 前は、水の上を「行けない所」として一歩を止めていたので、川・池・海の向こうや水の中の子へ来られなかった。
			-- 追う間と自分の場所へ帰る間は、水の手前から向こう岸へ山なりに飛びこえる。MAX より広い水（池・海）は、浅い水の中に着いて続けて飛ぶ。
			-- 水の中の子のそばにも着いて打つ。歩き回る間は、前と同じく水へは行かない。大はにわ（ウェーブ）は変えない。ENABLED = false で前と同じ
			WATER = {
				ENABLED = true,
				MAX = 300, -- 1 回で飛ぶ長さの上限（studs。那珂川のはばは約 156）
				MIN = 40, -- これより近い所へは飛ばない（水の中なら歩く）
				STEP = 20, -- 着く所をさがす間かく
				ARC = 0.22, -- 山なりの高さ = 長さ × これ（ARC_LOW〜ARC_HIGH studs）。上に高架などがある時は ARC_LOW でためす
				ARC_LOW = 14,
				ARC_HIGH = 70,
				TURNS = { 0, 30, -30 }, -- まっすぐがだめな時にためす向き（度）
				TIME = 0.3, -- 飛んでいる秒 = TIME + 長さ / PER（300 で約 1 秒。追う速さ 400〜520 と同じくらい）
				PER = 440,
				GAP = 0.5, -- 着いてから次に飛ぶまで（秒）。建物へのジャンプ（JUMP_GAP・SPEC FR-2C.55）と同じ。この間は子の技が当たる
				RETRY = 0.3, -- 飛べる所がなかった時、次にさがすまで（秒）
				BODY = 16, -- 道すじと着く所を確かめる箱のはば（studs。建物へのジャンプは JUMP_BODY）
				HOME_WAIT = 12, -- ねらう子がいないまま、この秒 水から上がれなければ、白いけむりで自分の場所へ（秒）
				HOME_STUCK = 3, -- GODS-WATER-002: 水の中・水の上の台から帰る道がなく、この秒 1 歩も進めなければ、待たずに白いけむりで自分の場所へ
				PER_TICK = 3, -- 1 回（tick）に飛ぶ所をさがす神さまの数の上限（重さ。こえた分は次の回）
			},
		},
		-- GODS-FIGHT-001（Ryota 2026-12-16「神々とのバトルは、アクションが分かりにくくてすぐ飽きてしまいます。もっと激しくパンチやキックを打って、
		-- お互い大きく吹っ飛ぶようにしてください。」）: 大きな神さまとの戦いを、見て分かるパンチとキックの打ち合いにする。
		--   ・神さまの技: 前は「うでを頭の上へふりかぶって下ろす」1 つだけだった。ジャブ・ストレート・フック・アッパー・前げり・ミドルキック・
		--     ハイキック（と前からのふみつけ）を、かまえ（合図の間）→ 一しゅんで打ちぬく → もどる、の大きな動きで見せる。合図の間は頭の上に技の名前。
		--     打った所には衝げきの輪（見た目だけ）。合図の長さ・赤い輪の大きさと場所・HP をへらす数（LEVELS）は前と同じ（よけ方も前と同じ）
		--   ・子のふっとび: 神さまに打たれた 13 倍の子は、乗り物にはねられたときと同じ「山なりに飛んで空中で回り、ころがって起き上がる」で大きく飛ぶ。
		--     HP がへっているほど遠く高く（スマブラのように）。ガード中・HP 0 でひと休みになるときは前と同じ（飛ばない）
		--   ・神さまのふっとび: 13 倍の子の技が当たると、神さまも当てられた向きへ山なりに大きくふっとぶ（のけぞって 1 回転・着地して起き上がる）。
		--     神さまの HP がへっているほど遠く。合図の間は、前げりとスマッシュキックが合図を止めてふっとばせる（パンチでは止まらない＝前と同じ）。
		--     着地してから FLY.GAP 秒はふっとばない（お手玉にして打ち返せなくしない）
		-- 人どうしの戦い・ジム・§8 の凍結値・大はにわ（ウェーブ）は変えない。新しい Remote・保存なし。ENABLED = false で前と同じ
		FIGHT = {
			ENABLED = true,
			-- 赤い輪が前の地面のとき（前の punch）に出す技（同じ技が 2 回続かないように えらぶ）。前げり・キックの割合は KICK_CHANCE
			PUNCHES = { "jab", "straight", "hook", "uppercut" },
			KICKS = { "teep", "middleKick", "highKick" },
			KICK_CHANCE = 0.45,
			-- 打たれた子のふっとび（13 倍の子 高さ約 65 studs）。距離 = DIST × 技の倍率 ×（1 + LOST × へった HP の割合）（上限 MAX）、
			-- いちばん高い所 = HEIGHT × 技の倍率 ×（1 + LOST_UP × へった HP の割合）。MOVE = { 距離の倍率, 高さの倍率, 横に回るか }
			KNOCK = {
				DIST = 240,
				HEIGHT = 55,
				LOST = 1.3,
				LOST_UP = 0.6,
				MAX = 620,
				MOVE = {
					jab = { 0.8, 0.8, false },
					straight = { 1.0, 0.9, false },
					hook = { 1.0, 0.8, true },
					uppercut = { 0.7, 1.7, false },
					teep = { 1.25, 0.8, false },
					middleKick = { 1.1, 0.9, true },
					highKick = { 1.3, 1.1, true },
					stomp = { 0.7, 1.4, false },
				},
				TURNS = { 1.25, 1.75 }, -- 空中で回る回数（乗り物にはねられたときと同じ）
				ROLL = 0.7, -- 着地してから ころがる秒
				ROLL_SPIN = 0.35,
				GET_UP = 0.8,
				CEIL_GAP = 8, -- 高架・屋根の、この studs 下まで
				WALL_CHECK = 160, -- 飛ぶ向きのこの studs 先までにビルのかべがあれば短くなる（FLY と同じ止まり方）
			},
			-- 神さまのふっとび（子の技の id = Config.SMASH.COMBAT.REACH のキー）。距離 = DIST × (1 + LOST × へった HP の割合)（上限 MAX）。
			-- 落ちる所が立てない所（川・海・ジムの扉の前）なら、短くして（TRY の割合）さがす。だめならふっとばない（前のように少し止まる）
			FLY = {
				-- Studio（2026-12-16）: 70/150/260 では jab が体 1 つ分ほどで小さく見えた → 120/210/340
				DIST = { jab = 120, frontKick = 210, smashKick = 340 },
				LOST = 1.5,
				MAX = 650,
				TRY = { 1, 0.75, 0.5, 0.3 },
				TIME = 0.55, -- 飛んでいる秒 = TIME + 距離 / TIME_PER
				TIME_PER = 600,
				ARC = 0.35, -- いちばん高い所 = 距離 × ARC（ARC_MIN〜ARC_MAX studs）
				ARC_MIN = 30,
				ARC_MAX = 200,
				LAND = 0.5, -- 着地してから起き上がるまで（打たない・歩かない）
				GAP = 2.0, -- 起き上がってから、この秒は 13 倍の技でもふっとばない（少し止まるだけ）
				-- 合図の間でもふっとばして、合図を止める技。Studio（2026-12-16）: スマッシュキックだけでは、13 倍の技が出るまでの 0.45 秒の間に
				-- 合図が始まり、42 秒で神さまは 1 回しかふっとばなかった（子は 8 回）→ 前げりも。パンチでは止めない（連打で何もできなくしない）
				BREAK = { smashKick = true, frontKick = true },
			},
			STOMP_LABEL = "ふみつけ", -- ふみつけの合図のときに頭の上に出す名前（ほかの技は CombatMotionConfig.NAMES）
			-- GODS-FAST-001（Ryota 2026-12-27「神々と戦うアクションが遅いです。パンチやキックなど攻撃は連打できるようにして、当たりや吹っ飛びも素早くしてください。
			-- …自然な動きでスマブラ風に戦って吹っ飛ぶ感を模倣してください。」）: 大きな神さまとの戦いのテンポを上げる。ほかのゲームのキャラ・技の名前・見た目・音はまねない
			-- （速いテンポ・当たった一しゅんの止まり・ぐんと飛んでからゆるむ飛び方、という手ざわりの考え方だけ）。
			--   ・子の連打: 13 倍の子の技が当たるたびに、神さまが短くのけぞって止まる（前は 0.35 秒止まると 0.8 秒は止まらず、連打の多くは何も起きて見えなかった）
			--   ・神さまのふっとび: 当たった一しゅん HITSTOP 秒止まってから、ぐんと速く飛び出して終わりにゆるむ（前は同じ速さでふわっと 0.75〜1.6 秒）。
			--     着地 → 起き上がり → 次にふっとべるまでも短く（前 0.5 + 2.0 秒）。お手玉にしないため GAP は残す
			--   ・神さまの技: 合図（赤い輪）の長さ・打ったあと・次の技までを短く（打ち合いのテンポ）。HP をへらす数・輪の大きさ・よけ方は前と同じ
			--   ・打たれた子: 道すじの高さを低めにして空中の秒を短く・ころがりも短く（とぶ距離は前と同じ）
			-- 大はにわ（ウェーブ）・1 倍の神さま・人どうし・ジム・§8 の凍結値は変えない。新しい Remote・保存・画面の文なし。ENABLED = false で前と同じ
			FAST = {
				ENABLED = true,
				WINDUP = 0.6, -- 合図の長さの倍率（easy のパンチ 1.0 → 0.6 秒・ふみつけ 1.2 → 0.72 秒。13 倍の子は 4 倍の速さで動けるので輪の外へ出られる）
				RECOVER = 0.4, -- 打ったあと動き出すまで（前 0.7 秒）
				COOLDOWN = 0.55, -- 次の技までの倍率（easy 2.2〜3.4 → 1.2〜1.9 秒）
				HELLO = 0.5, -- 13 倍の子に当てられてから打ち始めるまで（前 TOWN_GIANTS.HELLO 1.2 秒）
				REST = 2.8, -- 子に当てたあと、神さまたちがその子を待つ秒（前 CHASE.REST 4 秒。子が早く起き上がる分を短く。PC 確認: 2.2 では 2〜3 体に囲まれると立って約 1.5 秒で次が来た → 2.8）
				FLINCH = 0.16, -- 子の技が当たるたびに止まる秒（前 TOWN_GIANTS.FLINCH 0.35）
				FLINCH_GAP = 0.02, -- 止まったあと、この秒は止まらない（前 0.8。0.2 秒の連打で、当たるたびにのけぞる。合図は前と同じく止まらない。PC 確認: 0.06 では届く間かくのゆれ 0.19〜0.23 秒で一発おきになった → 0.02）
				-- 連打でずっと止めておけないように: ROW_WINDOW 秒の間をあけずに ROW 回のけぞったら、ARMOR 秒はのけぞらない（その間に神さまが打ち返す）
				ROW = 3,
				ROW_WINDOW = 0.5,
				ARMOR = 0.9,
				FLY = {
					HITSTOP = 0.1, -- 当たった一しゅん、空中へ出る前に止まる秒（サーバーの飛ぶ秒に入れる。PC 確認: 0.07 は画面に届くまでに終わって見えなかった → 0.1。クライアントは同じ秒でかき、受け取った時から少しふるえる）
					TIME = 0.2, -- 飛んでいる秒 = HITSTOP + TIME + 距離 / TIME_PER（340 studs で 0.61 秒・前 1.12 秒）
					TIME_PER = 1100,
					ARC = 0.24, -- いちばん高い所 = 距離 × ARC（前 0.35。低く速く飛ぶ）
					LAND = 0.22, -- 着地してから起き上がるまで（前 0.5）
					GAP = 0.9, -- 起き上がってから、この秒はふっとばない（前 2.0。お手玉にしない）
					FIRST_SWING = 6, -- SWING_MAX が切れたあとも、この秒までは ふっとんだあとの最初の合図を止めない（REST の待ちで打つのがおくれた分。PC 2 回目）
					SWING_MAX = 3, -- ふっとんだあと、神さまが 1 回打つまではふっとばない（着地して起き上がってからこの秒まで。打てる子がいなくても とける。Codex #458 A1 P1）
				},
				KNOCK = {
					HEIGHT = 0.65, -- 打たれた子の高さの倍率（空中の秒が約 0.8 倍・とぶ距離は前と同じ）
					ROLL = 0.35, -- 着地してから ころがる秒（前 0.7）
				},
			},
		},
	},
	-- TOWN-GODS-MORE-001（オーナー 2026-12-13「神様たちがもっと多くいる世界にして」）: 実寸の広い街のどこでも神さまに出会えるように、
	-- 同じ 10 体の神さまを、名所のまわり（lm = Town13LM100.json の id）と動かした地区（area = Town13Districts.json の key）にも出す。
	-- 前からの 10 体（GODS）と合わせて 30 体（1 体の神さまが 3 か所）。見た目・強さ・1 発の強さ（§8-SMASH）は前と同じ。保存しない
	MORE = {
		-- 天神のまわり
		{ id = "ganesha", lm = "lm_kego" }, -- 警固神社
		{ id = "krishna", lm = "lm_cityhall" }, -- 市役所の前
		{ id = "lakshmi", lm = "lm_zoo" }, -- 動植物園
		{ id = "susanoo", lm = "lm_nishikoen" }, -- 西公園
		-- 港・博多のまわり
		{ id = "garuda", lm = "lm_bayside" }, -- ベイサイド
		{ id = "kali", lm = "lm_marinemesse" }, -- マリンメッセ
		{ id = "vishnu", lm = "lm_higashikoen" }, -- 東公園
		{ id = "brahma", lm = "lm_machiya" }, -- 博多町家
		-- 東区と島
		{ id = "amaterasu", lm = "lm_marineworld" }, -- 海の中道の水族館
		{ id = "shiva", lm = "lm_uminakapark" }, -- 海の中道の公園
		{ id = "susanoo", lm = "lm_kashiigu" }, -- 香椎宮
		{ id = "krishna", lm = "lm_islandpark" }, -- アイランドシティの公園
		-- 早良・西
		{ id = "lakshmi", lm = "lm_nishijin" }, -- 西新
		{ id = "ganesha", lm = "lm_momiji" }, -- 紅葉八幡宮
		{ id = "kali", lm = "lm_meinohama" }, -- 姪浜
		{ id = "garuda", lm = "lm_outlet" }, -- アウトレット
		-- 動かした地区（百道・糸島・宗像）
		{ id = "amaterasu", area = "momochi" }, -- 百道の浜
		{ id = "shiva", area = "futami" }, -- 二見ヶ浦
		{ id = "vishnu", area = "munakata" }, -- 宗像大社
		{ id = "brahma", area = "miyajidake" }, -- 宮地嶽神社
	},
	SPAWN_RETRY = 10, -- 家にする立てる所が見つからなかった神さまは、この秒あとにまたさがす（Codex #352 P2）
	LM_RING = 14, -- 名所の外わくから、この（街の座標の）はばの輪の中を歩く
	RAID_MAX = 10, -- 総攻撃に来るのは、当てた神さまと、子に近い順にこの数まで（前の 10 体と同じ勝負の長さ・アンカレPの数）
	WAKE_DIST = 1500, -- だれもこの studs より近くにいない神さまは、その場で立って待つ（サーバーを軽く・見えない所で歩かない）
	TEXT = {
		tag = "%s", -- 名前札
		hint = "当てると全員でけいこ！", -- 名前札の下の小さい字（幅 120 なので短く）。GODS-TEXT-001: 1 体に当てると全員の総攻撃になるので、そのとおりに（前は「技を当てるとスパー！」）
		challenge = "けいこをつけてやろう！", -- GODS-KEIKO-001（Ryota 2026-12-08 のカード「「けいこ」の言葉に変える」）: 本物の神さまを「たおす」でなく、けいこをつけてもらう言い方に
		start = "神さま全員とけいこ！ %d回ふっとばされたら終わり", -- GODS-TEXT-001: スマホで 2 行に折り返さない長さに（勝ちの決まりは HUD ののこりの数で分かる）
		stop_hint = "やめたいときは「やめる」ボタンをおしてね", -- GODS-TEXT-001: 画面のボタンの字（PC「準備をやめる」・スマホ「やめる」）に合わせた
		join_say = "いくぞ！", -- 2 体目から、集まってきたときのふきだし
		out_say = "いい技だ！",
		grow_say = "まだまだ！ あと%d発", -- TOWN-GODS-004: 当たって大きくなったときのふきだし（のこりの発数）
		out = "%sに技が決まった！ のこり%d体",
		out_p = "%sに技が決まった！ のこり%d体　アンカレP +%d", -- ANCHOR-P-GODS-001: 倒すたびに P が入ったとき
		win_say = "つよいね！",
		win = "神さま全員に技が決まった！ すごい！",
		win_some = "集まった神さま全員に技が決まった！ %d体に決めたよ", -- 来られなかった神さまがいたとき
		lose_say = "まだまだ！ またおいで",
		lose = "けいこはここまで！ %d体に技が決まったよ。またおいで",
		time_say = "いいけいこだった！",
		time = "時間切れ！ %d体に技が決まった！",
		bye_say = "またね！",
		bye = "神さまたちは帰っていった",
		guard_up = "%s：同じ技ばかりだと、止めるよ！",
	},
}

-- GODS-CROWD-001（オーナー 2026-12-23「群衆戦争みたいに小さい神々500匹を街に散在させて、蹴飛ばすと仲間になって一緒に自動で戦ってくれるようにして」）:
-- 実寸の街に、小さい神さま COUNT 体を むれ（GROUP）で置く。子の技（今までの CombatAttack。パンチでもキックでも）が当たると、ぴょんと飛んで その子の仲間になり、
-- あとをついて来る。仲間は、街のモンコンを着けたその子の近くの大はにわ・大きな神さまへ自分で走って行って戦う（HP をへらす）。
-- ほかのゲームの見た目・名前はまねない（仕組みだけ）。見た目は今の街の神さま 10 体（Config.TOWN_GODS.GODS）の小さい写し。
-- 作り: 小さい神さまは部品ではなく、サーバーが持つ「家の場所・だれの仲間か」だけ（Workspace.TownMinis の Configuration の属性 P・K・O・T）。
-- ついて来る・走る・はねる動きは、ぜんぶクライアント（client/TownMinis）が自分の画面に作る（サーバーは 1 体ずつの場所を送らない＝500 体でも通信がふえない）。
-- 近い順に FULL 体だけ神さまの形、SHOW 体まで光の玉、その先はかかない（スマホで重くしない）。
-- 仲間が相手の HP をへらすのはサーバー（TownMinisService → TownGiantService.crowdHit）。1 秒に 仲間の数 × EACH（上限 MAX）。
-- 人には当たらない（人どうしの戦いには入らない）・建物はこわさない・ほかの子の仲間は取れない。街を出て AWAY_SECONDS 秒・退室で、もとの所へ帰る。
-- 新しい Remote・保存・ごほうびなし。§8 の凍結値・人どうしの戦い・ジムは変えない。ENABLED = false で前と同じ（1 体も出ない）
Config.GODS_CROWD = {
	ENABLED = true,
	COUNT = 500, -- 街ぜんぶの数
	SEED = 20261223, -- 置く場所の乱数の種（サーバーごとに同じならび）
	GROUP = { 8, 16 }, -- 1 つのむれの数（はば）
	GROUP_RADIUS = 70, -- むれの広がり（studs・13 倍の子の技 1 発で何体かに当たる広さ）
	GAP = 9, -- むれの中で、となりとの間（studs）
	NEAR_GROUPS = 16, -- このむれの数までは、ジムの扉の近く（NEAR の輪の中）に置く。のこりは街ぜんぶにばらまく
	NEAR = { 450, 2600 }, -- 扉からの距離（studs）。内がわは、はじめての「光るビル」の体験のじゃまをしないように空ける
	DOOR_CLEAR = 450, -- 扉の前からこの距離には置かない
	HEIGHT = 9, -- 体の高さ（studs。1 倍の子の約 1.6 倍＝13 倍の子の画面でも見える大きさ）
	RADIUS = 3, -- 当たりの半径（studs）
	LEVEL_BAND = 10, -- 子の足もととの高さの差が これ + 4 × 子の大きさ より大きいと当たらない（studs）
	MAX_PER_PLAYER = 500, -- 1 人が仲間にできる数
	AWAY_SECONDS = 6, -- 子が街の外（ジム）にいる時間がこの秒 続いたら、仲間はもとの所へ帰る
	FIGHT = {
		ENABLED = true,
		RANGE_BIG = 380, -- 13 倍の子: この studs の中の相手へ向かう
		RANGE_SMALL = 130, -- 1 倍の子
		KEEP = 1.4, -- 今の相手は、RANGE のこの倍までは追いつづける（行ったり来たりしない）
		EACH = 0.1, -- 仲間 1 体が 1 秒にへらす相手の HP（13 倍のジャブ 1 発は約 11）
		-- 仲間になったばかりの子は、たおれて起き上がり（LOOK.DOWN の合計秒）、今の所から走って来るまで（+ 距離 / LOOK.RUN 秒）数えない。たおしたごほうびは、その相手に自分の技も当てた子だけ（Codex A1 P1）
		MAX = 25, -- 仲間ぜんぶで 1 秒にへらす HP の上限（250 体で上限。子が自分で打つより強くしない）
		CHARGE_SPEED = 260, -- 相手へ走る速さ（studs/秒）。着くまでの間は HP をへらさない
		ARRIVE_MAX = 3, -- 着くまでの待ちの上限（秒）
	},
	-- GODS-CROWD-002（オーナー 2026-12-24「小さい神々500体は止まっているので、大きい神々と同じように徘徊するようにして」）:
	-- だれの仲間でもない子は、家と歩き先（置く時にサーバーがえらぶ・SPOTS か所まで）の間を「歩いて、止まって、また歩く」。
	-- 場所の式は shared/MiniWander（サーバーとクライアントが同じ式で同じ場所を出す＝場所を送らない）。ENABLED = false で前と同じ（家で止まる）
	WANDER = {
		ENABLED = true,
		RADIUS = { 18, 40 }, -- 家から歩き先までの距離（studs のはば）
		SPOTS = 3, -- 歩き先の数（1 体ごと）
		TRIES = 8, -- 歩き先をさがす回数（1 体ごと）
		CLIMB = 4, -- 家との高さの差がこれより大きい所は歩き先にしない（studs）
		PERIOD = 14, -- 家 → 歩き先 → 家 の 1 回の秒（歩くのは 3.5 秒 × 2。のこりは止まる）
	},
	-- 見た目（クライアントだけ）
	LOOK = {
		FULL = { pc = 36, phone = 14 }, -- 神さまの形でかく数（近い順）
		SHOW = { pc = 260, phone = 110 }, -- 光の玉もふくめて かく数（近い順）
		VIEW = 1500, -- これより遠い子はかかない（studs）
		BALL = 5, -- 光の玉の大きさ（studs）
		RING0 = 3.2, -- 仲間が ついて来るときの、子からのいちばん内がわの距離（× 子の大きさ）
		SPACING = 8.5, -- 仲間どうしの間（studs）
		RUN = 60, -- ついて来る速さの下の数（studs/秒。子が速ければ子の 1.3 倍）
		HOP = 2.2, -- 走るときに はねる高さ（studs）
		HOP_FIGHT = 5, -- 戦うときに はねる高さ
		-- GODS-CROWD-002（オーナー 2026-12-24「攻撃を受けると倒れて仲間になるエモートを追加してください」）:
		-- 技が当たると、子からはなれる向きに BACK studs 押されて あお向けにたおれ（FALL 秒）、LIE 秒ねて、ぴょんと起き上がって（UP 秒）
		-- 1 回転してから仲間になって走って来る。サーバーはこの合計秒を、仲間が戦い始めるまでの待ちに足す
		DOWN = { FALL = 0.25, LIE = 0.6, UP = 0.5, BACK = 6 },
		KICK_UP = 12, -- 起き上がるときに はねる高さ（studs）
		RAYS = 10, -- 1 コマに地面の高さを調べる数（順番に）
		-- GODS-CROWD-003（オーナー 2026-12-25「プレイヤーの仲間になった神々は、プレイヤーの周りをそれぞれが徘徊するようにしてください。
		-- 敵の神々に向かっていくときもそれぞれの小さな神々が動いて単調な動きにならないようにしてください」）:
		-- 見た目だけ（クライアントだけ・サーバーの数・HP をへらす時刻は変えない）。1 体ずつ自分の数（速さ・出る時・ゆれ・回る向き）を持つ。
		-- ・子のまわり: うずまきの自分の場所のあたりで、REST 秒ごとに行き先をえらび直して ぶらぶら歩く（子が止まっている間は STROLL の速さ）。
		-- ・相手へ: DELAY 秒ずつ ばらばらに走り出し、WEAVE の分だけ左右にゆれながら走る。着いたら相手のまわりを ORBIT で回り、
		--   DART の分だけ前に出たり下がったりして、LEAP 秒ごとに とびかかる。
		-- ENABLED = false で前と同じ（うずまきにならんで ついて来る・相手のまわりで その場ではねる）
		ROAM = {
			ENABLED = true,
			STROLL = 16, -- 子が止まっている間に ぶらぶら歩く速さ（studs/秒・× 子の大きさの平方根）
			REST = { 1.2, 3.8 }, -- 行き先をえらび直すまでの秒（はば）
			TURN = 0.9, -- うずまきの自分の角から、行き先がずれる角（ラジアン・±）
			SPREAD = 0.45, -- うずまきの自分の距離から、行き先がずれる割合（±）
			SPEED = { 0.85, 1.2 }, -- 1 体ずつの速さの倍（はば）
			DELAY = { 0, 0.5 }, -- 相手が決まってから走り出すまでの秒（はば。サーバーの「着くまで」の見つもりより短く）
			WEAVE = 0.45, -- 走るときの左右のゆれ（進む向きに対する横の割合）
			ORBIT = { 0.15, 0.6 }, -- 相手のまわりを回る速さ（ラジアン/秒のはば・右回りと左回りは 1 体ずつ）
			DART = 0.3, -- 相手へ前に出たり下がったりする はば（× 相手の体の半径）
			LEAP = { 1.4, 3 }, -- とびかかる間かく（秒のはば）
			LEAP_UP = 1.6, -- とびかかる高さ（× HOP_FIGHT）
			FOE_HOLD = 1.5, -- 相手の知らせが一度消えても、この秒は前の相手のまわりにいる（行ったり来たりしない）
		},
	},
	TEXT = {
		join = "小さい神さまが仲間になった！ いっしょに戦ってくれるよ",
		hud = "仲間 %d体",
		home = "仲間の神さまは、もとの所へ帰ったよ",
	},
}

-- GODS-SHADOW-001（オーナー 2026-12-27「徘徊している神々は、徘徊しながらシャドウボクシングするようにしてください。
-- ステップを踏みながらパンチやキック、たまに神々同士でスパーリングしているところも機能として増やして。」）:
-- 歩き回っている神さま（大きな神さま・だれの仲間でもない小さい神さま）は、ステップを踏みながらシャドーをする
-- （歩く間は上の体でパンチ・止まるとキックもまぜて左右・前後へステップ）。たまに 2 体が向き合ってスパー（打つ・受けるを 1 拍ずつかわる）。
-- 形を作るのはクライアント（client/GodShadow）だけ。当たり・HP・おそう決まり・小さい神さまの場所の式（MiniWander）は変えない。
-- 大きな神さまのスパーの相手えらびだけサーバー（TownGiantService の歩き回る所）: 止まる時に、近くの止まっている神さまのとなりへ歩いて行き、
-- 2 体とも TIME 秒そこで止まる（子が来たら、今までどおり子をおそう）。ENABLED = false で前と同じ（SPAR だけ切るのは GIANT.SPAR / MINI.SPAR）
Config.GODS_SHADOW = {
	ENABLED = true,
	REST = 0.25, -- 1 拍休んで かまえたままステップする割合
	GIANT = {
		BEAT = 1.1, -- 1 拍の秒（× 大きさの平方根）
		WALK_MAX = 120, -- これより速く走っている間（子を追う）はシャドーしない（studs/秒）
		SHOW_DIST = 420, -- スパーの相手がこれより遠い時は、ひとりでシャドー（studs）
		SPAR = {
			ENABLED = true,
			CHANCE = 0.4, -- 歩き回って止まる時に、スパーの相手をさがす割合
			SEEK = 650, -- この studs の中の、止まっている神さまをさがす
			GAP = 1.9, -- 2 体のまん中どうしの間（× 2 体の当たりの半径の合計。パンチ・キックが相手の前にとどく所で向き合う）
			TIME = { 7, 12 }, -- いっしょに止まってスパーする秒（はば）
			COOLDOWN = 20, -- スパーが終わってから、またスパーの相手をさがすまでの秒（同じ 2 体がすぐ組みなおさない）
		},
	},
	MINI = {
		BEAT = 0.75, -- 1 拍の秒
		ANIM_DIST = 320, -- これより遠い小さい神さまは、体の形を動かさない（studs・重さのため）
		SPAR = {
			ENABLED = true,
			RANGE = 16, -- 2 体とも止まっていて、この studs の中にいるとスパーするかも
			CHANCE = 0.55, -- PERIOD 秒ごとに、その 2 体がスパーする割合
			PERIOD = 6,
			STEP = 3, -- 向き合うときに相手へ近づく見た目のずれ（studs・技が当たったかはサーバーの場所のまま）
			APART = 6, -- 2 体の間（studs）
		},
		-- GODS-SHADOW-002（オーナー 2026-12-27「小さい神々は徘徊するときに歩くエモートがありません。小さい神々も大きい神々と同じように
		-- 歩いて、シャドウボクシングするようにしてください」）: 仲間の子も、歩く・走る間は足をふって歩き、ぶらぶらする間はパンチを打ちながら歩き、
		-- 止まるとステップしてシャドー、相手に着いたらパンチ・キックを打ちこむ（見た目だけ・HP をへらす決まりは変えない）
		ALLY = {
			ENABLED = true,
			WALK = 3, -- このコマで実際に動いた速さがこれより速いと歩く形（studs/秒・ならした値）
			RUN = 40, -- これより速く動く間は、走る形（うでを大きくふる）（studs/秒・ならした値）
			FIGHT_BEAT = 0.7, -- 相手に着いた子の 1 拍（× MINI.BEAT）
		},
	},
}

-- TOWN-ROBOT-001: 街の南のショッピングモール（Town13Mall）の広場に立つ、オリジナルの大きなロボの像「ナカマル」
-- （Ryota 2026-12-09「ららぽーと福岡をジオラマに追加して、ガンダムも配置して…1発攻撃したら動いてプレイヤーと対戦できるようにして」。
-- 実在のロボット作品の形・名前・色はまねない＝オリジナルのロボにした）。ふだんは台の上で止まっている。街のモンコンの子が技を 1 発当てると
-- 目が光って動きだし、その子と 1 対 1 で勝負する（街の神さまと同じ決まり。1 発の強さ・ふっとび・届く距離は §8-SMASH のまま）。
-- ROBOT_OUTS 回 強くふっとばしたら子の勝ち、子が KID_OUTS 回ふっとばされたらロボの勝ち、DURATION 秒で時間切れ。負けてもモンコンは外れない。保存しない。
Config.TOWN_ROBOT = {
	ENABLED = true,
	-- 見た目の部品の Model（assets/meshes/town13/t13r_robot.fbx を Roblox に上げた番号・assets/blender/town13_robot_kit.py が作る）。
	-- nil・読みこめないときは、TownRobotService が箱と玉で作った同じ色の体で出す
	MODEL = 103220322844942, -- MALL-ROBOT-REAL-001: 2026-12-11 に作りこんだ版を上げた（Approved）。前の 72859648347881 は使わない
	SCALE = 2, -- 人の大きさで作った体を、この倍にする（約 10 studs。1/13 の街で、実物大のロボの像〔約 20 m〕と同じくらい）
	-- ROBOT-GIANT-FIT-001（Ryota 2026-12-24「ナカマルもプレイヤーの大きいサイズに合わせてください。」）:
	-- 実寸の街で 1 倍と 13 倍を切りかえられるとき（FUKUOKA_TOWN.REAL1X.SIZE）は、体を SCALE ではなく 13 倍の子と同じ大きさ
	-- （REAL1X.SIZE.GIANT 倍・約 65 studs）にして、勝負の相手は 13 倍の子だけにする（大はにわ・大きな神さまと同じ）。
	-- 下の走る速さ・ジャンプ・はぐれの距離（1 倍の子が相手のときに決めた数）は、ここでは GIANT 倍にして使う。
	-- 1 倍の子が当てたときは need_giant を知らせるだけ（勝負は始めない）。false で前と同じ（SCALE 倍・1 倍の子とも勝負）
	FIT_GIANT = true,
	-- ロボの人の大きさの体は約 5.15 studs、ふつうの子の体は約 6 studs（Studio: 13 倍のロボ 67・13 倍の子 77）。13 倍の子と同じ背にするため、この倍もかける
	FIT_GIANT_HEIGHT = 1.15,
	LEVEL = "normal", -- 打ち方の強さ（SPAR.LEVEL の id）
	ATTACK_PACE = 0.8, -- すき・攻める間かくを SPAR.LEVEL のこの倍に（大きいロボは神さま〔0.5〕より少しゆっくり）
	ROBOT_OUTS = 3, -- ロボは、この回数 強くふっとばされたら「まいった！」
	KID_OUTS = 3, -- 子がこの回数 強くふっとばされたら、ロボの勝ち
	DURATION = 120, -- 勝負の長さ（秒）
	WAKE = 1.6, -- 当てられてから、目が光って打ち始めるまで（不意打ちにしない）
	BREATHER = 1.5, -- 子が強くふっとばされたら、起き上がるまで打たない
	AWAY_SECONDS = 15, -- 子が水の中にいるあいだは止まる。この秒 続いたら「またね」
	-- ROBOT-CHASE-001: 勝負のあいだは、子を追いかける（モールの広場にとどまらない）。街のモンコンの子は速い（WalkSpeed 約 80）ので、
	-- はなれたら走り、もっとはなれたら大ジャンプで子の近くへ。やめたいときは「やめる」ボタン（やめ方はこれまでと同じ）
	CHASE_FROM = 14, -- 子が体のはしからこれより遠いと、走る（近いときは SPAR.LEVEL の speed で、打つ間合いを取る）
	CHASE_SPEED = 44, -- 走る速さ
	LEAP_DIST = 36, -- 子がこれより遠い（中心どうし・水平）ままだと、大ジャンプで子の近くへ
	LEAP_AFTER = 1, -- この秒 遠いままなら、とぶ
	LEAP_COOLDOWN = 1.5, -- 1 回とんだら、次にとべるまでの秒
	LEAP_LEAD_MAX = 80, -- 走っている子の、おりるころの位置を見こす長さの上限（studs）
	LEAP_TIME = 0.9, -- とんでいる秒（体は固定して、山なりに動かす。とんでいる間は打たない）
	LEAP_HEIGHT = 16, -- 山の高さ（studs・遠いほど高く、LEAP_HEIGHT_MAX まで）
	LEAP_HEIGHT_MAX = 40,
	LEAP_NEAR = 7, -- 子からこの距離の、立てる所におりる
	GIVE_UP_DIST = 120, -- 子がこれより遠いまま（とべる所がない・乗り物で遠くなど）RUN_SECONDS 続いたら「またね」
	RUN_SECONDS = 10,
	STUCK_SECONDS = 4, -- ロボが前へ進めない・落ちた・遠くへとんだまま、この秒で子の近くへ出直す（屋根の上の子は STUCK_SECONDS×2 で「またね」）
	FLY_GRACE = 6, -- ふっとばされてこの秒のあいだに遠くはなれたら、ロボは子の近くへ出直す
	REST = 6, -- 勝負のあと、台にもどって止まるまで
	REMATCH_WAIT = 10, -- 同じ子がまた勝負できるまでの秒
	TEXT = {
		name = "ナカマル",
		tag = "ロボ ナカマル", -- 名前札
		hint = "当てると動きだす！", -- 名前札の下の小さい字
		wake_say = "ピピッ…起動！",
		challenge = "勝負だ！",
		chase_say = "まてー！", -- 大ジャンプで追いかけるとき（ROBOT-CHASE-001）
		start = "ロボ ナカマルと勝負！ %d回ふっとばしたら勝ち",
		stop_hint = "やめたいときは「やめる」ボタンをおしてね", -- 神さまと同じ文
		hit = "ロボに技が決まった！ あと%d回",
		out_say = "ガガッ…まだまだ！",
		win_say = "まいった！ きみは強い！",
		win = "ロボ ナカマルに勝った！ すごい！",
		lose_say = "まだまだ！ またおいで", -- 神さまと同じ文
		lose = "ロボの勝ち！ %d回ふっとばしたよ。またおいで",
		time_say = "いい勝負だった！",
		time = "時間切れ！ ロボを%d回ふっとばしたよ",
		bye_say = "またね！",
		bye = "ロボ ナカマルは広場にもどった",
		guard_up = "%s：同じ技ばかりだと、止めるよ！", -- 神さまと同じ型
		need_giant = "大きくなると、ロボ ナカマルと勝負できるよ！", -- ROBOT-GIANT-FIT-001: 1 倍の子が当てたとき
		hint_giant = "大きくなって当てると動きだす！", -- ROBOT-GIANT-FIT-001: FIT_GIANT のときの名前札の下の字
	},
}

-- P2-GOODPOINT-001: 試合のあとのコーチの「よかった1つ」（オーナー 2026-12-03「全部OK、1→2→3の順に作る」・設計 docs/proposals/BATTLE_FUN_1to3_2026-12-03.md 2 章）。
-- 結果の画面の上に、コーチの顔と 1 行（本人の画面だけ・結果の画面を閉じるまで）。文は Shared/GoodPointBook（事実どおり・比べない・数を言わない）。
-- サーバーが試合のあいだに数えた印（空中で当てた・コンビ・もどって当てた・今月の技・ガードで止めた・必殺技・パンチとキック・最後まで）から 1 つ。
-- 出す回は、結果の画面の 3 秒後のコーチのひとこと（FR-2C.23）を出さない。保存しない。強さ（§8-SMASH）は変えない。false で前と同じ
Config.GOODPOINT = {
	ENABLED = true,
}

-- SMASH KICK RING（G1b 凍結・SPEC §8-SMASH）。今回 P1-SMASH-001（モンコン・FightReady）の分だけ。
-- ジャブ・キックの数値・180 秒・ストック 3 などは P1-SMASH-002/003 で足す。
Config.SMASH = {
	-- Idle の文言（S6）。前は凍結の「マッチ未開始_タイマー停止」（下線は空白・人間が承認 2026-11-18）。
	-- PLAY-REVIEW-002: 小 5 には分かりにくいので、オーナー 2026-12-13「提案の内容で修正してよいです」で「まだ試合の前だよ」に変えた
	IDLE_TEXT = "まだ試合の前だよ",
	-- リング近傍 HUD を出す・FightReady を切り替えられる範囲（リング中心からの水平距離 studs）
	-- HUD-PROMPT-CUT-001（Ryota 2026-12-14「最初のモンコンを着ける・外すは、下にたたかうボタンがあるので削除して」）:
	-- false で、モンコン台に近づくと出る「モンコン台／モンコンを着ける／外す」（ProximityPrompt・E キー）を出さない。true で前と同じ
	STAND_PROMPT = false,
	-- HUD-STAND-CUT-001（Ryota 2026-12-14「モンコンを着けようとモンコン台も削除して」）:
	-- false で、リングのそばのモンコン台（灰色の台・台の上の輪・札「モンコンを着けよう！」）を作らない。true で前と同じ
	STAND = false,
	READY_RADIUS_STUDS = 20, -- GYM-105: 図面の広さに戻したので、GYM-101 の前の 20 へ（出現場所からリング中心まで約 14 studs。出てすぐ HUD が出る）
	READY_TOLERANCE_STUDS = 10, -- サーバーは通信のゆれを見込んで、この分だけ遠くても受け付ける（GYM-105: 14→10）
	READY_TOGGLE_INTERVAL = 0.5, -- 連打しても 0.5 秒に 1 回だけ（サーバー・クライアントとも）
	-- 離れたら FightReady を OFF にする（人間が推奨案を承認 2026-11-18）。リング中心から READY_RADIUS_STUDS + READY_TOLERANCE_STUDS
	-- （既定 30 studs）より遠くなったらサーバーが外す。この間隔（秒）で見張る。HUD が消える 20 studs〜30 studs の間は ON のまま（ゆれで外れない）
	READY_AWAY_CHECK_INTERVAL = 0.5,
	-- FightReady 中のゴールド輪郭（FightReadyMark）。人間の決定 2026-11-18 夜: **残す**（既定 true）。false で非表示のみ。
	SHOW_READY_HIGHLIGHT = true,
	-- P2-BOW-001: 試合の作法（次のフェーズ案 D・オーナー 2026-11-28「おすすめで進めてください」）。見た目だけ。
	-- 試合（2 人以上）が始まったとき、出る子は全員リングの中心を向いてグローブタッチの動き。終わったら、結果の画面と同時に全員が礼。
	-- 勝った子だけがポーズをえらぶ形は入れない（Grok の講評「からかいに使われる」）。時間（S1）・当たり・カメラ（S5）は変えない。
	-- 動きの途中でも技は出せる（止めない・待たせない）。コーチとの練習では出さない（コーチは動きの素材が無い）。
	CEREMONY = {
		ENABLED = true, -- false で出さない（前と同じ）
		START_MOTION = "gloveTouch", -- 始まりの動き（CombatMotionConfig.CEREMONY）
		START_DELAY = 0.6, -- 始まってから動きを出すまでの秒（ゴングと「試合開始」の字のあと）
		END_MOTION = "bow", -- 終わりの動き（見せる技と同じ礼）
		BUSY_SECONDS = 0.8, -- この秒数のうちに技を出した子には、作法の向き・動きを出さない（当たりの向きを変えないため。WINDUP の最大 0.3 秒より長く）
	},
	-- P2-MONGKOL-001: モンコンとパープラチアット（docs/phase2/FUKUOKA_MUAYTHAI_DESIGN.md 4-1）。見た目だけ（MongkolService）。
	-- 本物のムエタイの順番: モンコン（頭の輪）を着けてリングに上がり、試合の前に外す。うでのパープラチアットは戦うあいだも着けたまま。
	-- P2-MONGKOL-002（オーナー 2026-11-30）: ゲームでは戦っているあいだ（準備 OK・試合・練習・街のモンコン）頭の輪もうでの輪も着けたまま。
	-- やめると頭の輪はふわっと外れる。頭の輪の色は、着けるたびに PALETTE から前とちがう色になる。
	-- 当たり・ふっとび（S8）・時間（S1）・カメラ（S5）・保存・通信は変えない。false で出さない（前と同じ）
	MONGKOL = {
		ENABLED = true,
		TICK = 0.2, -- 見回りの間かく（秒）
		HEAD = {
			COLORS = { { 250, 248, 240 }, { 200, 40, 44 } }, -- モンコン台の輪の 2 色（白と赤を交互に＝よったひもに見せる）。頭の輪の白いひもは 1 つ目
			-- P2-MONGKOL-002: 頭の輪の色（白いひもと交互に）。着けるたびに、前とちがう色を 1 つえらぶ
			PALETTE = {
				{ 200, 40, 44 }, -- 赤
				{ 30, 90, 200 }, -- 青
				{ 240, 190, 30 }, -- 金
				{ 40, 160, 70 }, -- 緑
				{ 235, 100, 170 }, -- ピンク
				{ 130, 60, 190 }, -- むらさき
				{ 245, 130, 30 }, -- オレンジ
				{ 60, 190, 230 }, -- 水色
				{ 40, 40, 48 }, -- 黒
				{ 150, 90, 50 }, -- 茶
			},
			SEGMENTS = 14, -- 輪の部品の数
			THICK = 0.16, -- ひもの太さ（studs）
			PAD = 0.04, -- 頭のはしから外へ出す分
			LIFT = 0.3, -- 頭の中心から、頭の高さのこの割合だけ上（おでこの高さ）
			TAIL = 0.45, -- （使っていない。MONGKOL-FIT-001 で尾は TAIL_BACK の後ろへのびる形にした）
			HAIR_ATTACHMENTS = { "HairAttachment", "HatAttachment" }, -- この Attachment で付く髪・ぼうしの外がわに輪を出す
			HAIR_MAX = 0.35, -- 髪・ぼうしに合わせて、頭より外へ広げるいちばん大きい分（studs）
			-- MONGKOL-FIT-001（オーナー 2026-12-04「額に巻くように」）: 前（額）だけは髪で広げず、頭の前の面からこれだけ前に輪のひものまん中を置く
			--   （大きな髪で前に 0.36 も浮いていた）。横と後ろは今までどおり髪の外がわに出す
			FRONT_PAD = 0.02, -- MONGKOL-FIT-002: 0.07 だと太いひもが額から 0.2 ほど前へ浮いた（Studio）。ひものまん中を額の面のすぐ前に
			FRONT_Y = 0.3, -- MONGKOL-FIT-002: 新しい形（Gear_Mongkol2）の前のひものまん中の高さ（頭の中心から、頭の高さのこの割合だけ上＝おでこ。目にかからない）
			TILT = 12, -- 輪のかたむき（度）。前（額）が低く、後ろが高い（本物は額から後頭部の上へななめにかかる）。部品の輪のとき使う（メッシュは形に入っている）
			TAIL_BACK = 0.95, -- 部品の輪のときの、後ろへのびる尾の長さ（メッシュがないとき）
		},
		ARM = {
			COLOR = { 200, 40, 44 }, -- うでの輪の色（赤）。GEAR-REAL-001（オーナー 2026-12-02「バリエーションも増やして」）からはロッカーでえらぶ（LoadoutTypes praJiad）。これはデータがまだ無いときの色
			STRIPE = { 250, 248, 240 }, -- 白い細い線
			COACH = { 250, 248, 240 }, -- コーチの人形のうでの輪（白）
			HEIGHT = 0.26,
			PAD = 0.1,
			BOXY = 0.7, -- 上のうでの細いほうのはば ÷ 高さがこれ以上なら四角いうで（箱の輪）。小さければ細いうで（だ円の輪）。R6 のうでは箱
			SEGMENTS = 8, -- 細いうでの輪 1 つの部品の数（赤い輪と白い線で、うで 1 本に 2 つ）
			THICK = 0.08, -- 細いうでの輪の、内から外への厚み
			SLIM_FIT = 0.9, -- 細いうでの輪: 部品の外わくのこの割合（うでは外わくより細い）
		},
		LIFT = { UP = 2.2, SECONDS = 0.6, NEAR = 30 }, -- 外れるとき: 上がる高さ・秒・モンコン台がこの studs より近ければ台のほうへよせる
	},
	-- P1-SMASH-002: 戦闘（サーバー Hitbox・バンプ・ふっとび・リングアウト・ストック）。凍結値は Vault 47 / SPEC §8-SMASH S8。
	-- 人間が「推奨案ですべて進めて」と指示（2026-11-19）。「ふっとび n%」はゲージ（大きいほど遠くへ飛ぶ。体力ではない）。
	COMBAT = {
		STOCKS = 3, -- S2 凍結
		DAMAGE = { jab = 6, frontKick = 10, smashKick = 18 }, -- ゲージが増える量（%）。S8 凍結
		KB = { jab = 8, frontKick = 14, smashKick = 28 }, -- 基本のふっとび。実際は KB * (1 + ゲージ/100)。S8 凍結
		KB_SCALE = 1.6, -- ジムで使う、KB の 1 あたりの studs/秒（遊び心地の調整用。凍結値ではない）。GYM-105: リングを図面の 4.5m 角に戻したので、
		-- 端に届く割合が変わらないよう、GYM-101 の前の 1.6 に戻した（2.26 = 1.6×√2 だった）。KB・ダメージ（S8）は変えない
		KB_SCALE_TOWN = 2.26, -- 街（リングなし）で使う値。街の遊び心地を変えないよう、今までの値のまま
		KB_UP = 0.35, -- 水平の強さに対する上向きの割合（S7「攻撃者→被弾者の水平＋少し上」）
		KB_STUN = 0.55, -- ふっとんでいる間、操作できない秒数（その間だけサーバーが動きを持つ）。FLY.ENABLED = false のときだけ使う
		-- P2-FLY-001（オーナー 2026-12-08「ダメージを受けたときの吹っ飛び方をもっと大きくしてください。本物のスマブラみたいに」）:
		-- ゲージがたまるほど、ぐんと遠くまで飛ぶ。ダメージ（DAMAGE）・基本のふっとび（KB）の数値は変えない。
		-- 飛ぶ距離（studs）= KB × DIST_PER_KB × (1 + ゲージ/100) × (1 + GROW × ゲージ/100)（街は × TOWN_RATIO・上限 DIST_MAX）。
		-- 前の式 KB × (1 + ゲージ/100) に、ゲージで大きくなる倍率を 1 つかけた形。ゲージ 0 のときは前の式と同じ形。
		-- 飛んでいるあいだはサーバーが横の速さを持ち、DECEL でへらしていく（床のまさつで止まらない）。重力は FLOAT の分だけ軽くして、ふわっと長く飛ぶ。
		-- 目安（ジム・リングの中心から外まで約 9.5 studs）: ジャブ 6% ≈ 1.2 / ハイキック 18% ≈ 5.8 / ハイキック 60% ≈ 12.8 / ハイキック 100% ≈ 21.8 / ハイキック 150% ≈ 36（街はこの 2 倍）
		-- 街のモンコンの「強くふっとばされた」の数え方（STREET.LAUNCH_POWER_RATIO）は前の式の強さのままで数える（3 回で外れる早さを変えない）
		FLY = {
			ENABLED = true, -- false で前のふっとび（KB_SCALE・KB_UP・KB_STUN）にもどる
			GROW = 2.0, -- ゲージで大きくなる倍率の強さ（0 なら前の式と同じのび方）
			DIST_PER_KB = 0.13, -- KB の 1 あたりの飛ぶ距離（studs・ジム）
			TOWN_RATIO = 2.0, -- 街（リングなし）は、この倍だけ遠くへ（街は歩く速さが 3 倍で広いので、ジムより大きく飛ばす）
			DIST_MAX = 80, -- 飛ぶ距離の上限（studs。ゲージがとても大きくても街の外へ消えない）
			DECEL = 44, -- 横の速さがへる速さ（studs/秒²）。小さいほど速さがゆっくりへり、長く飛ぶ
			UP_BASE = 6, -- 上向きの速さ（studs/秒）= UP_BASE + UP_RATIO × 横の速さ（上限 UP_MAX）
			UP_RATIO = 0.4,
			UP_MAX = 26, -- ジムの天井（マットから約 9 studs）にぶつからない高さ（約 3.8 studs まで上がる）
			UP_MAX_TOWN = 40, -- 街は天井がないので高く（約 9 studs まで上がる）
			FLOAT = 0.55, -- 飛んでいるあいだ、重力をこの割合だけ軽くする（ふわっと長く飛ぶ）
			STUN_MIN = 0.35, -- 操作できない秒数 = 飛ぶ秒数 + STUN_PAD（STUN_MIN〜STUN_MAX）。弱い技は短く・強くふっとぶほど長く
			STUN_PAD = 0.1,
			STUN_MAX = 1.5,
			WALL_GRACE = 0.1, -- 飛びはじめてこの秒より後に、横の速さが WALL_RATIO より落ち、前にかべがあれば、横の速さを持つのをやめる
			WALL_RATIO = 0.5,
			WALL_PROBE = 3, -- かべかどうかを、飛ぶ向きのこの studs 先まで見て確かめる（床に落ちた時の落ちこみは、かべにしない）
			-- P2-FLY-002（オーナー 2026-12-23「プレイヤーがダメージを受けたときに動きが遅くなるので、素早く吹っ飛んで起き上がれるようにして」）:
			-- 飛ぶ道すじ（距離・高さ）は同じまま、かかる時間だけを TIME 倍にちぢめる（速さ ÷ TIME・へる速さと重さ ÷ TIME²）。
			-- 飛び終わったら、体がたおれていても、サーバーがその場でまっすぐ立たせてから本人へ返す（ねたまま動けない間をなくす）。
			-- ダメージ・基本のふっとび（S8）・飛ぶ距離・リングアウトの決まりは変えない。乗り物・神さまにはねられたときの
			-- 「空中で回って ころがって起き上がる」も、同じ形のまま早くなる。ENABLED = false で前の速さにもどる
			QUICK = {
				ENABLED = true,
				TIME = 0.6, -- 飛んでいる秒数の倍率（1 で前と同じ。小さいほど速い）
				STUN_MIN = 0.2, -- 操作できない秒数 = 飛ぶ秒数 + STUN_PAD（STUN_MIN〜STUN_MAX）。前は 0.35〜1.5
				STUN_PAD = 0.05,
				STUN_MAX = 0.9,
				STAND = true, -- 操作がもどるとき、体がかたむいていたら、その場でまっすぐ立たせる
				STAND_GRACE = 1.0, -- 操作がもどってからこの秒までに本人の Humanoid がたおれたら、すぐ起き上がる（クライアントの TumbleGetUp）
				-- はねられて着地したあと ころがる秒数（街の乗り物 0.9 秒・神さま 0.7 秒）も TIME 倍（道すじを前と同じにするため、別の倍率にしない）
				GET_UP = 0.05, -- ころがったあと、起き上がるのを待つ秒数の上限（前は 0.8 秒）。すぎたら その場でまっすぐ立たせる
			},
		},
		MAX_GAUGE = 999,
		COOLDOWN = { jab = 0.35, frontKick = 0.6, smashKick = 1.0 }, -- 連打しても、この間隔に 1 回
		-- P2-RAPID-001（Ryota 2026-12-23「プレイヤーのパンチやキックを素早く連発できるようにして」・同日のカード「ジムのリングの試合でも…速く連発できるようにしますか」に
		-- 「ジムのリングも速くする」＝ §8-SMASH の技の間かくの変更をオーナーが承認）: ジムの試合・練習・スパーで、本物のプレイヤーが手で出す技の間をこの秒にする。
		-- 上の COOLDOWN は消さない: 必殺技の発と発の間・コーチの続け打ちの間は COOLDOWN のまま（速くするのはプレイヤーの手の技だけ）。
		-- 街のモンコンの間は FUKUOKA_TOWN…FIGHT.RAPID（同じ数字）。ENABLED = false でジムは前と同じ（COOLDOWN）
		RAPID = {
			ENABLED = true,
			GAP = { jab = 0.2, frontKick = 0.35, smashKick = 0.55 },
			-- P2-RAPID-002（Codex P1）: あとの技が前の技より先に当たらないよう、前の技の当たりからこの秒はあけて当てる（SizeRules.orderGap・街もジムも）。
			-- ハイキックのあとのジャブは 0.2 → 0.25 秒になる。ほかの組み合わせは GAP のほうが長いので変わらない
			ORDER_PAD = 0.03,
			-- FEEL-002: 間の終わりよりこの秒以内だけ早く届いた本物のプレイヤーの技は、捨てずに予約して間がちょうど終わった時に出す
			-- （通信のおくれのゆれで 1 発消えないように）。間は短くならない・予約は 1 人 1 つ・ガードで取り消し。0 で前と同じ（捨てる）
			GRACE = 0.08,
		},
		WINDUP = { jab = 0.08, frontKick = 0.15, smashKick = 0.3 }, -- 動き（見た目）に合わせて、当たるまでの遅れ（秒）
		REACH = { jab = 5.5, frontKick = 6.5, smashKick = 7.5 }, -- 当たる距離（水平・studs。キャラ中心どうし）
		VERTICAL = 5, -- 当たる高さの差（studs）
		CONE_DOT = -0.2, -- 正面からの角度（1=真正面・0=真横）。広めにして、子どもでも当てやすく
		AIM_ASSIST = 1.25, -- いちばん近い相手がこの倍率の距離にいれば、そちらを向いてから当てる
		HIT_IMMUNE = 0.2, -- 同じ人が続けて当たらない秒数
		CREDIT_WINDOW = 2, -- 当てられてから、この秒数のうちにマットの外へ出たらリングアウト（手柄は当てた人）。自分でおりただけの人は減らさない
		OUT_MARGIN = 1.5, -- マットのふちから、この studs より外へ出たらリングの外
		FEET_BELOW = 0.6, -- RING-GAP-001: マットの外で、足がマットの上面よりこの studs 以上低ければ、ふちから OUT_MARGIN の中でもリングの外（リングとかべのすき間）
		CHECK_INTERVAL = 0.1, -- リングアウトを見張る間隔（秒）
		RESPAWN_OFFSET_X = 3, -- マットが無い place でのリスポーン先（出現場所）の東寄せ
		RESPAWN_INVULN = 2, -- S3 凍結: リスポーン後の無敵（秒）
	},
	-- P2-GUARD-001: 守り（ガード）（次のフェーズ案 A・オーナー 2026-11-28「守りもおすすめで進めて」「決めてほしいことは小学5年生だったらこうするだろうを推測して進めて」）。
	-- ガードのボタン（キー G）をおしている間、両手を上げて前からの技を受け止める（ゲージは増えない・ふっとばない）。歩きはおそくなる。
	-- ハイキック（smashKick 区分）を受けると、その 1 発は止めるがガードがはじかれ、少しの間ガードできない（見て分かる 1 つの決まり）。
	-- 後ろ・横からの技はふせげない。技を出すとガードはとける。無敵のステップは入れない（Grok の講評）。
	-- ダメージ・ふっとびの数値（S8）は変えない（当たった技はそのまま。止めた技は当たっていない、と数える。オーナーの言葉を受けて Claude がこう読んだ）。
	-- 止めた技は、コンビ・必殺ゲージ・コーチのお題・当てた技の印に数えない。コーチ（練習の人形）はガードしない。
	-- P2-GUARD-001 の続き: リングアウトした子が出直したあと、本人の画面にだけ、コーチが「今の技」の名前とガードを 1 行で教える（間をあけて・くり返しすぎない）。
	GUARD = {
		ENABLED = true, -- false でガードのボタンを出さない・受け付けない（前と同じ）
		WALK_RATIO = 0.45, -- ガード中の歩く速さ（ふだんの何倍か）
		FRONT_DOT = 0.25, -- 正面からの角度（1 = 真正面・0 = 真横）。これより前から来た技だけ止める
		BREAK_SECONDS = 1.2, -- ハイキックではじかれたあと、ガードできない秒
		TOGGLE_INTERVAL = 0.12, -- ガードの入り切りは、この秒数に 1 回だけ受ける（サーバー）
		TIP_INTERVAL = 30, -- コーチの 1 行を、同じ子に出す間かく（秒）
		TIP_DELAY = 2.4, -- リングアウトしてから 1 行を出すまでの秒（出直して落ち着いてから）
		OUTLINE = { 120, 200, 255 }, -- ガード中の体のふちの色（クライアント・全員に見える）
		-- P2-TOMETA-001（オーナー 2026-12-03「おすすめの案で進めてください」・提案 proposals-2026-12-03 の①の最小）:
		-- 自分のガードが技を止めたとき、本人の画面にだけ「とめた！」。Y = 画面の高さの割合（「ガード！」0.32 より下）。SECONDS = 出ている時間
		TOMETA = { ENABLED = true, SECONDS = 0.5 }, -- 字の場所は上の帯のすぐ下（UI.placeBanner・HUD-CLEAR-001。前の Y = 0.42 はキャラにかかった）
		TEXT = {
			button = "ガード",
			blocked = "ガード！",
			stopped = "止めた！", -- P2-TOMETA-001: 自分のガードが技を止めたとき（本人の画面だけ）
			broken = "ハイキックでガードがはじかれた！",
			coach_tip = "ガネーシャ：今のは%s！ ガードで防げるよ",
		},
	},
	-- P1-SMASH-003: 試合（S1 180 秒・FightReady≥2 で開始・早期終了なし・FFA 2〜4・ストック 0 は観戦席）
	MATCH = {
		DURATION = 180, -- S1 凍結
		MIN_READY = 2, -- この人数が FightReady になった瞬間に始まる
		MAX_PLAYERS = 4, -- FFA 2〜4
		RESULT_SECONDS = 10, -- 結果の画面を出しておく秒数（そのあいだに「もういちど」を押した人は、次の試合へ）
		REMATCH_MIN_SECONDS = 2, -- P1-REMATCH-001: 結果を出してから、この秒数は次を始めない（結果を見る時間）
		REMATCH_INTERVAL = 0.3, -- 「もういちど」「さんぽ」の連打は、この秒数に 1 回だけ受ける（サーバー）
		CHALLENGE_DELAY = 4, -- P2-WAZA-001: 練習が始まってから、コーチがお題を出すまでの秒
		CHALLENGE_REMIND = 45, -- お題がまだなら、この秒数のあとにもう 1 回だけ知らせる
		ABANDON_SECONDS = 5, -- モンコンを着けている人が この秒数 1 人もいなければ、試合・練習をやめて のこり時間を戻す（付け直す人のための待ち）
		PRACTICE_DELAY = 3, -- 1 人でモンコンを着けて、この秒数だれも来なければ、コーチと練習（S4）
		COACH_SPOT_OFFSET = 3.5, -- コーチの立つ位置（マットの中心から東へ・studs）
		COACH_CHECK_INTERVAL = 0.7, -- コーチが立ち位置へ戻る・こちらを向く見張りの間隔（秒）
		CAMERA_HEIGHT = 9, -- 俯瞰カメラの高さ（リング中心から・studs。GYM-105: 13→9。天井 3.5m＝12.5 studs より低く）
		CAMERA_BACK = 19, -- リング中心から南へ離れる距離（studs。GYM-105: 27→19。見下ろす角度はほぼ同じ）
		PHONE_FOV = 56, -- P2-MOBILE-001: 横向きのスマホで、自分がリングの近くにいるときの画角（度）。位置・きょりは上の 2 つのまま（S5）。0 で前と同じ 70 度
		TICK = 0.25,
	},
	-- P2-REFEREE-001: レフェリーの合図（オーナー 2026-12-03「おすすめの案で進めてください」・提案 proposals-2026-12-03 の③）。
	-- ジムの 2 人以上の試合だけ。始まりに「ファイト！」・時間で終わったら「ストップ！」を画面の上に SECONDS 秒。TOP = 画面の上からの位置（時計とストックの札の下）
	REFEREE = {
		ENABLED = true,
		TOP = 104,
		SECONDS = 1,
		FRESH = 3, -- 試合が始まってこの秒のうちだけ「ファイト！」（途中から出る子になったときに出さない）
		FIGHT_COLOR = { 255, 214, 90 },
		STOP_COLOR = { 255, 120, 110 },
		TEXT = { fight = "ファイト！", stop = "ストップ！" },
	},
	-- P2-LAST30-001: ラスト30秒の盛り上げ（オーナー 2026-12-03「全部OK、1→2→3の順に作る」・設計 docs/proposals/BATTLE_FUN_1to3_2026-12-03.md 1 章）。
	-- ジムの 2 人以上の試合だけ（ふつうの 1 人の練習・街では出さない）。クライアントだけの見た目と音。時間・ダメージ・ふっとび（§8-SMASH）は変えない。
	-- 残り AT 秒: まん中に「ラスト30秒！」・画面のふちに細い赤い帯（試合が終わるまで）・上の時計を大きく赤く・試合の BGM を少し速く・ジムのライトをゆっくり赤 ↔ 白。
	-- 残り BEAT_AT 秒から太鼓の合図（FAST_AT 秒からは 2 倍の速さ）。大きな数字のカウントダウンは出さない（有名な格闘ゲームの実況に近いので）。
	-- 試合に出ている子が全員ストック 1（サーバーが SmashState.lastStand で教える）: 「さいごの勝負！」（1 試合に 1 回）。観戦席の子には大きな字を出さない。
	-- 「光の演出：OFF」: ライトの色と帯の明るさの動きを止める（字と音と、動かない帯は出す）
	LAST30 = {
		ENABLED = true, -- false で前と同じ
		AT = 30, -- 残りこの秒で始まる
		BEAT_AT = 10, -- 残りこの秒から太鼓の合図
		FAST_AT = 5, -- 残りこの秒から合図を 2 倍の速さに
		BANNER_SECONDS = 1.5, -- 真ん中の字を出している秒
		MUSIC_SPEED = 1.1, -- 試合の BGM の速さ（終わったら 1.0 にもどす）
		EDGE_COLOR = { 230, 60, 60 }, -- 画面のふちの帯の色
		EDGE_WIDTH = 6, -- 帯の太さ（ピクセル）
		LIGHT_COLOR = { 255, 120, 110 }, -- ジムのライトが近づく色（白とのあいだを行き来する）
		LIGHT_PERIOD = 2, -- ライトの色が 1 往復する秒（点めつしない）
		TIMER_SCALE = 1.25, -- 上の時計の大きさ
		BEAT_SOUND = "drum", -- 合図の音（Config.SOUND.IDS の名前）
		BEAT_FALLBACK = "click", -- drum の番号が空のあいだの代わりの音
		TEXT = {
			banner = "ラスト30秒！",
			last_stand = "最後の勝負！",
			watch = "最後まで見ててね", -- 観戦席の子（小さく）
		},
	},
	-- P2-TRAIN-001: れんしゅう部屋の設定（次のフェーズ案 C・オーナー 2026-11-28「おすすめで進めてください」）。
	-- 1 人でコーチと練習しているときだけ、画面の右に小さな板が出る: コーチの動き（立つ・歩く・ジャンプ）、コーチのゲージ（0・50・100%）、
	-- 自分の足もとの「とどく円」（ゲームの中で当たる範囲・クライアントだけ）。点数・保存・順位はない。お手本どおりに押させる形にはしない。
	-- コーチの初めの動きは今までどおり「立つ・ゲージ 0」（S4 のまま）。ダメージ・ふっとびの数値（S8）は変えない（ゲージの値を置くだけ）。
	TRAIN = {
		ENABLED = true, -- false で板を出さない（前と同じ）
		MOVES = { "stand", "walk", "jump" }, -- 押すたびにこの順で変わる
		GAUGES = { 0, 50, 100 }, -- 押すたびにこの順で変わる（%）
		WALK_STEP = 3.5, -- 歩く: 立ち位置から北と南へ、この studs ずつ行き来する
		WALK_SECONDS = 2.4, -- 歩く: 向きを変えるまでの秒
		JUMP_SECONDS = 1.6, -- ジャンプ: この秒ごとに 1 回とぶ
		SET_INTERVAL = 0.3, -- 押す連打は、この秒数に 1 回だけ受ける（サーバー）
		RING = { -- とどく円（自分の足もとの細い輪。技の区分ごとの REACH）
			COLORS = { jab = { 120, 200, 255 }, frontKick = { 140, 230, 150 }, smashKick = { 255, 190, 90 } },
			WIDTH = 0.25,
			TRANSPARENCY = 0.35,
		},
		TEXT = {
			move = { stand = "ガネーシャ：立つ", walk = "ガネーシャ：歩く", jump = "ガネーシャ：ジャンプ" },
			gauge = "ガネーシャのゲージ：%d%%",
			ring_on = "とどく円：ON",
			ring_off = "とどく円：OFF",
			ring_note = "円はゲームの中で当たる所（青＝パンチ・緑＝キック・だいだい＝ハイキック）",
			title = "練習の設定",
			-- BRUSH-COACH-001: 板を「えらぶボタン」に。スパー・チャレンジは全部ならべて見せ、コーチの動き・ゲージ・円は「こまかい設定」の中
			coach_title = "ガネーシャと練習", -- 板の題
			more = "こまかい設定", -- 押すとコーチの動き・ゲージ・とどく円が出る
			more_close = "こまかい設定をとじる",
		},
		SHORT_SCREEN = 520, -- 画面の高さがこれより低いときは、板を上の真ん中に横 1 列で出す（右下の必殺のボタンと重ならないように）
	},
	-- P2-TRIAL-001: チャレンジ戦（次のフェーズ案 J・オーナー 2026-11-28「おすすめの案から順次作って」）。
	-- 1 人でコーチと練習しているとき、れんしゅうの設定の板の「チャレンジ」を押すたびに、条件つきの目標が変わる（なし → キックだけ → …）。
	-- 条件どおりにコーチをリングアウトさせると「チャレンジクリア！」と出て、板のその目標に ✓ がつく（保存する・本人にしか見えない）。
	-- 全部はじめからえらべる・順番も解禁もない・ごほうびも「あと ◯」もない（ENGAGEMENT_PLAN の「開かないもの」の×をさける）。
	-- 判定はサーバー（コーチへの当たりとリングアウトの記録だけ）。ダメージ・ふっとびの数値（S8）は変えない
	TRIAL = {
		ENABLED = true, -- false で板にチャレンジのボタンを出さない（前と同じ）
		LIST = { "none", "kick", "punch", "special", "jump" }, -- 押すたびにこの順で変わる
		TEXT = {
			label = {
				none = "チャレンジ：なし",
				kick = "チャレンジ：キックだけ",
				punch = "チャレンジ：パンチだけ",
				special = "チャレンジ：必殺技",
				jump = "チャレンジ：飛ぶガネーシャ",
			},
			goal = {
				kick = "キックだけでガネーシャをリングアウトさせよう",
				punch = "パンチだけでガネーシャをリングアウトさせよう",
				special = "必殺技でガネーシャをリングアウトさせよう",
				jump = "ジャンプするガネーシャをリングアウトさせよう",
			},
			done_mark = " ★", -- PLAY-REVIEW-001: ✓ → ★（スパーと同じ）
			clear = "チャレンジクリア！",
			section = "チャレンジ（もう一度おすと やめる）", -- BRUSH-COACH-001: 板の段の名前
			section_short = "チャレンジ", -- BRUSH-COACH-001: 低い画面の段の名前
			short = { kick = "キックだけ", punch = "パンチだけ", special = "必殺技", jump = "飛ぶガネーシャ" }, -- BRUSH-COACH-001: 板のボタン
		},
	},
	-- P2-RINGNAME-001: リングアウトの技の名前（オーナー 2026-11-28「リングアウトのときは技の名前を出してよいです。11月24日の決まりは変更してよいです」）。
	-- リングアウトした場所の上に、ふっとばした技の名前を短く出す。部屋の全員に見える（ふっとばされた子にも）。だれがだれを、は出さない。
	-- 数字・ほめる文・順位は出さない（Grok の案）。字だけなので「光の演出：OFF」でも出す（ロッカーの画面のときは出さない）。
	RINGNAME = {
		ENABLED = true, -- false で出さない（前と同じ）
		SECONDS = 1.8, -- 名前を出している秒
		HEIGHT = 7, -- リングアウトした場所の何 studs 上に出すか
		RANGE = 200, -- これより遠いリングアウトは出さない
		COLOR = { 255, 255, 255 },
		TEXT = "%s！",
	},
	-- P2-EASY-001: かんたん操作（次のフェーズ案 I・オーナー 2026-11-28「おすすめの案から順次作って」）。
	-- 「遊び方」で「かんたん操作：ON」にすると、技のボタン 3 つが大きな「れんぞく」ボタン 1 つになり、続けて押すだけで決まった並びが出る。
	-- 1 発ずつの技・数値・間かく（§8-SMASH の凍結値）は今のまま（サーバーは今と同じ道で受ける）。新しい技は足さない（FR-2C.6）。
	-- この並びはコンビ（コンビノート・ひみつのコンビ）に数えない（Grok の講評:「見つけた」喜びがうすれる）。ほかの子には分からない（印なし）。保存しない
	EASY = {
		ENABLED = true, -- false で「かんたん操作」のボタンを出さない（前と同じ）
		SEQ = { -- { 区分, 見た目の技 }。ワンツー → ミドル → ハイ
			{ "jab", "jab" },
			{ "jab", "straight" },
			{ "frontKick", "middleKick" },
			{ "smashKick", "highKick" },
		},
		WINDOW = 1.6, -- 前に押してから、この秒より間があくと最初（ジャブ）にもどる（ハイの前の待ち 1.0 秒より長く）
		TEXT = {
			button = "連続",
			toggle_on = "かんたん：ON",
			toggle_off = "かんたん：OFF",
		},
	},
	-- P2-CHEER-001: 観戦席とおうえん（次のフェーズ案 G・オーナー 2026-11-28「おすすめの案から順次作って」）。
	-- 試合のあいだ、リングの近くにいて試合に出ていない子（観戦席の子・モンコンを着けていない子）は「おうえん」ボタンを押せる。
	-- 押すとリング全体の上にきらきらがふえる（だれか 1 人への応援ではない・文は送れない・名前は出ない）。
	-- からかいに見えないよう、リングアウトの直後しばらくは、おうえんがふえない。押せる回数もしぼる（Grok の講評）。保存しない
	CHEER = {
		ENABLED = true, -- false でボタンを出さない・受け付けない（前と同じ）
		INTERVAL = 1.5, -- 同じ子のおうえんは、この秒に 1 回まで（サーバー）
		MAX = 10, -- おうえんの大きさの上限
		DECAY_SECONDS = 2, -- この秒ごとに、おうえんの大きさが 1 へる
		QUIET_AFTER_RINGOUT = 2.5, -- リングアウトのあと、この秒はおうえんがふえない
		RANGE = 140, -- リングの中心からこの studs より遠い子は押せない（ジムの中だけ）
		AREA = { 26, 1, 26 }, -- きらきらが出る広さ（リングの上）
		HEIGHT = 9, -- きらきらが出る高さ（リングの中心から上）
		RATE_PER_LEVEL = 3, -- おうえんの大きさ 1 あたりの、1 秒に出るきらきらの数
		COLOR = { 255, 220, 120 },
		TEXT = { button = "おうえん" },
	},
	-- P2-TOURNEY-001: 部屋の中のミニ大会（次のフェーズ案 K・オーナー 2026-11-28「おすすめの案から順次作って」）。
	-- ジムのリングの近くでだれかが「大会」を押すと、次の対戦から ROUNDS 試合が「大会」になる（試合の時間・ストック・数値は今のまま＝S1・S2・S8）。
	-- 小学5年生が友だちとやりたい「大会だ！」の形。ただし Grok の指摘（だれがだれに負けたかが公式になる・ベルトがからかいの的）をうけて、
	-- 勝ちぬきの表は作らない（だれも途中で外れない・名前は出さない）。全試合が全員対戦（FR-2C.3）のまま。終わると出た子全員にその場だけのメダル
	-- （いちばん多く 1 位になった子は金・ほかの子は青）。保存しない・部屋を出る／出直すと消える。
	TOURNEY = {
		ENABLED = true, -- false で「大会」ボタンを出さない（前と同じ）
		ROUNDS = 3, -- 大会の試合の数
		START_WAIT = 90, -- 押してからこの秒のあいだに 1 試合目が始まらなければ、大会はやめる
		PRESS_INTERVAL = 1.0, -- ボタンの連打の制限（秒）
		RANGE = 140, -- ジムのリングの真ん中からこの studs の中の子だけ押せる
		MIN_PLAYERS = 2, -- 部屋にこの人数以上いるときだけ押せる
		MEDAL = {
			GOLD = { 255, 200, 60 },
			BLUE = { 90, 170, 255 },
			SIZE = 0.9, -- メダルの大きさ（studs・むねの前）
		},
		TEXT = {
			button = "大会",
			pill = "大会 %d/%d",
			pill_wait = "大会：モンコンを着けてね",
			start = "大会を始めるよ！ %d 試合。モンコンを着けてね",
			next_round = "大会：次の試合へ。「もう一度」をおしてね",
			champion = "大会チャンピオン！ 金のメダル",
			medal = "大会おしまい！ メダルをどうぞ",
			canceled = "大会はおしまい",
		},
	},
	-- P2-FINISH-001: きめ技フラッシュ（ふっとばした一しゅんの見せ場。クライアントだけ・見た目と音だけ）。
	-- 強さ・時間・当たりは変えない（§8-SMASH の凍結値に関係しない）。名前は出さない。
	-- （2026-11-24 の「ふっとばされた子の画面には出さない」は、2026-11-28 にオーナーが変えてよいとした。大きな字はふっとばした子だけのまま、技の名前は P2-RINGNAME-001 で全員に小さく出す）
	-- 出すのは、ふっとばした子の画面だけ。カメラは動かさない（凍結値 S5「ステージ中心・固定距離」のまま。カメラをよせる版は S5 の正式な改訂が先）。
	-- 光は 1 回ふわっと出て消えるだけ（点めつしない）。「遊び方」の「光の演出：OFF」で、字と光が出なくなる。
	FINISH = {
		ENABLED = true, -- false で、きめ技フラッシュを全部出さない（前の画面と同じ）
		SECONDS = 1.0, -- 字を出している秒（ふわっと出て、ふわっと消える）
		POP_SECONDS = 0.12, -- 字が大きく出てくる秒（押してから 0.1 秒ほどで気持ちよさを返す）
		FADE_SECONDS = 0.3, -- 字が消える秒
		LIGHT_SECONDS = 0.6, -- 光の線が消えるまでの秒（1 回だけ・点めつしない）
		LIGHT_WIDTH = 0.9, -- 光の線の太さ（studs・手や足の側）
		LIGHT_STUDS = 14, -- 光の線の長さ（studs。当てた手や足から、自分の向いている方へのびる）
		SOUND = "clear", -- 重ねる短い音（Config.SOUND.IDS の名前。今ある音を使う。"" で鳴らさない）
		-- 光の線が出る体の部品（技ごと）。無い技・部品は体の中心から
		LIMB = {
			jab = "LeftHand",
			straight = "RightHand",
			hook = "LeftHand",
			uppercut = "RightHand",
			lowKick = "RightFoot",
			middleKick = "RightFoot",
			teep = "RightFoot",
			knee = "RightLowerLeg",
			highKick = "RightFoot",
		},
		TEXT = {
			name = "%s！", -- 大きく出す技の名前（%s は CombatMotionConfig.NAMES）
			sub = "リングアウト！", -- その下に小さく
			light_on = "光の演出：ON", -- 「遊び方」のボタン（保存しない・「音：ON／OFF」と同じ形）
			light_off = "光の演出：OFF",
		},
	},
	-- P2-FALL-001: コミカルなふっとび（次のフェーズ案 F・オーナー 2026-11-28「おすすめで進めてください」）。見た目だけ。
	-- リングアウトした場所（リングのすぐ外）に、白いけむりがふわっと出て消える（水色のクッションは 2026-11-30 に消した）。
	-- 強さ・時間・当たり・ふっとびの向き（S7）・カメラ（S5）は変えない。サーバーは「リングアウトした場所」だけを全員に送る（だれか・名前は送らない）。
	-- 全員同じ見た目・地区の色は使わない（Grok の講評 2026-11-28「地区の子が散った印になる」）。「空へ回って飛ぶ」形はとらない（有名作の場外演出に似る）。
	-- 音は足さない（リングの外へ出た子には、今までどおりの音が鳴る）。「遊び方」の「光の演出：OFF」・ロッカーの画面のときは出さない。
	FALLFX = {
		ENABLED = true, -- false で、けむりを出さない（前の画面と同じ）
		RANGE = 160, -- この studs より遠いリングアウトは出さない（クライアント）
		FLOOR_SEARCH = 90, -- リングアウトした場所から下へ床を探す長さ（空中でのリングアウトでも床に出す）
		-- 水色のクッションは消した（オーナー 2026-11-30 14:11 JST「コーチをふっとばすと水色の水たまりみたいなものができる。いらない」）
		DUST_HEIGHT = 0.8, -- けむりを出す高さ（床から studs）
		DUST = { COUNT = 14, COLOR = { 255, 255, 255 }, SIZE = 2.2, SECONDS = 0.9 }, -- 白いけむり（Roblox 標準の画像）
	},
	-- P2-HITFEEL-001: 「当たった！」を画面で分かりやすく（オーナー 2026-11-25 22:16 JST「4から先を作って」）。見た目だけ。
	-- 強さ・時間・当たり・カメラは変えない（§8-SMASH の凍結値に関係しない）。サーバーは「当たった場所・当たった体・強い技か」を全員に知らせるだけ
	-- （だれが当てたか・名前は送らない）。光は 1 回ふわっと出て消えるだけ（点めつしない）。「遊び方」の「光の演出：OFF」で出なくなる。
	HITFEEL = {
		ENABLED = true, -- false で、当たりの光を全部出さない（前の画面と同じ）
		RANGE = 120, -- この studs より遠い当たりは出さない（クライアント）
		-- 当たった所の光の玉（当てられた体の前でぱっとふくらんで消える）
		FLASH = {
			SECONDS = 0.16, -- 消えるまでの秒
			SIZE = { light = 2.4, heavy = 3.8 }, -- はじめの大きさ（studs）。heavy = スマッシュ（ハイ・ひざ など）
			GROW = 1.7, -- 消えるまでに、この倍までふくらむ
			TRANSPARENCY = 0.35, -- はじめのすけ具合（0 = すけない）
			COLOR = { 255, 244, 200 },
		},
		-- 当てられた子の足もとの床の光（丸い光が広がって消える。消えたあと、マットは無地にもどる）
		FLOOR = {
			SECONDS = { light = 0.28, heavy = 0.42 },
			SIZE = { light = 4, heavy = 6 }, -- はじめの直径（studs）
			GROW = { light = 1.6, heavy = 2.2 },
			TRANSPARENCY = 0.45,
			COLOR = { light = { 255, 236, 150 }, heavy = { 255, 170, 80 } },
			DROP = 3, -- 床が見つからないとき、体の中心からこの studs 下に出す
			MAX_LIVE = 6, -- 同時に出す数の上限（4 人が打ち合っても、床が光でうまらない）
		},
		-- FEEL-001: ヒットストップ（見た目だけ）。当たった瞬間、当てた自分の技の動きと、当てられた体の動きを一瞬止める。
		-- 止めるのは打撃の動き（CombatMotion の動き）だけ。体の位置・ふっとび・当たり・時間はサーバーのままで、止まらない。
		-- 自分の技は、サーバーの「当たった」の知らせが来た時に、まだ動きのとちゅうのときだけ止める（通信のおくれで、終わった動きは止めない）
		HITSTOP = {
			ENABLED = true, -- false で止めない（前と同じ）
			SECONDS = { light = 0.05, heavy = 0.09 }, -- 止める秒（heavy = スマッシュ）。0.1 秒をこえない（もたつかない）
		},
		-- FEEL-002: 当たった時の小さな画面のゆれ（見た目だけ・自分の画面だけ）。taken = 自分が当てられた、dealt = 自分の強い技（ハイ）が当たった。
		-- 単位は studs（体が大きいときは体の大きさの倍・MAX_SCALE まで）。DECAY が大きいほど早くおさまる。「光の演出：OFF」でゆらさない
		SHAKE = {
			ENABLED = true, -- false でゆらさない（前と同じ）
			TAKEN = { light = 0.12, heavy = 0.35 },
			DEALT_HEAVY = 0.15,
			DECAY = 18,
			MAX_SCALE = 13,
		},
		-- マットの中央の大きな色の円。**既定は OFF**: 「戦う場所は無地のまま」（オーナー承認 2026-11-23・QUALITY_PASS 4 番で不採用）と
		-- ぶつかるので、オーナーが ON と決めるまで出さない。ON のときは、当たるたびに円がふわっと明るくなる（PULSE）
		CIRCLE = {
			ENABLED = false,
			RATIO = 0.56, -- マットの短い辺に対する円の直径
			EDGE = { 40, 58, 52 }, -- 円のふちの色（エプロンの帯と同じ）
			FILL = { 214, 226, 220 }, -- 円の中の色
			EDGE_RATIO = 0.9, -- 中の円の直径（ふちの円に対して）
			PULSE = { SECONDS = 0.35, MIN_GAP = 0.4, COLOR = { 255, 236, 150 }, MIX = 0.5 }, -- MIN_GAP: 続けて光らせない秒（1 秒に 3 回より少なく）
		},
	},
	-- P2-COMBO-001: コンビノートとひみつのコンビ（docs/phase2/PHASE2_DESIGN.md 4-2）。見た目と記録だけ。
	-- 強さ・ダメージ・ふっとびは変えない（§8-SMASH の凍結値に関係しない）。コンビの表（並び・名前・号令）はサーバーの ComboBook（ひみつの並びをここに置かない）。
	-- 「当たった」はサーバーが決める: サーバーが受け付けた技の並びだけを見て、最後の技が当たったら成立（途中は空ぶりでもよい）。
	-- 号令と名前は当てた本人の画面だけ。光は近くの子にも見える（だれのコンビか・名前は送らない）。「光の演出：OFF」で字と光が出なくなる。
	COMBO = {
		ENABLED = true, -- false で、コンビの判定・号令・ノートへの記録をしない（前の画面と同じ）
		-- サーバーが技をつなげて数える時間（秒）。前に受け付けた技からこれより長くあいたら、並びを空にして数え直す。
		-- クライアントの COMBO_WINDOW（0.9 秒）に通信のおくれの余ゆうを足した値。ハイキックは連打の間かくが 1.0 秒なので、それより長くする
		-- （0.9 秒のままだと「…・ハイ」のコンビが 1 つも当たらない）。ゆるい側にたおす（設計書 4-2）
		LINK_SECONDS = 1.4,
		CALL_SECONDS = 1.0, -- 号令を出している秒（ぽんと出て、すっと消える）
		POP_SECONDS = 0.12, -- 字が大きく出てくる秒
		FADE_SECONDS = 0.25, -- 字が消える秒
		LIGHT_SECONDS = 0.5, -- 当てた手や足の光が消えるまでの秒（1 回だけ・点めつしない）
		LIGHT_RANGE = 120, -- この studs より遠い光は出さない（クライアント）
		SOUND = "hit_heavy", -- 号令に重ねる短い音（Config.SOUND.IDS の名前。今ある音を使う。"" で鳴らさない）
		FIRST_SECRET_SOUND = "fanfare", -- ひみつのコンビをはじめて当てたときだけ（今ある音。"" で鳴らさない）
		TEXT = {
			name = "%s！", -- 号令の下に出すコンビの名前
			secret_found = "ひみつのコンビ 発見！", -- ひみつのコンビをはじめて当てたときだけ
			note_added = "コンビノートにのったよ！ 「技」のボタンから見られるよ", -- はじめてコンビが当たったとき、1 回だけ
			record_first = "初めて %s が当たった！", -- 結果の画面（%s はコンビの名前）
		},
	},
	-- P2-JOB-001: ジョブチェンジと必殺技（docs/phase2/JOB_CHANGE_DESIGN.md）。ジョブの表は Shared/JobBook。
	-- 必殺技の 1 発ごとの強さ・届く距離・発生・間隔は、その技の区分の凍結値（上の COMBAT・§8-SMASH S8）のまま。ここに強さの値は置かない。
	-- 必殺ゲージはサーバーだけが持つ（保存しない）。4 ジョブとも最初から無料でえらべる（解禁・課金なし。FR-2C.6）。
	JOB = {
		ENABLED = true, -- false で、必殺技ボタン・ゲージ・ジョブの画面を全部出さない（前と同じ遊び）
		-- 満タンの回数と、どの技でためるかはジョブごと（JobBook の charge・fills）。必殺技の発は数えない
		SET_INTERVAL = 0.5, -- ジョブを変える意図は、この秒数に 1 回だけ受ける（サーバー）
		FLASH_SECONDS = 0.8, -- 必殺技の名前を出す秒（出した子の画面だけ・点めつしない）
		LIGHT_SECONDS = 0.6, -- ジョブの色の光が消えるまでの秒（1 回だけ）
		LIGHT_RANGE = 120, -- この studs より遠い光は出さない（クライアント）
		SOUND = "clear", -- 必殺技を出したときの短い音（Config.SOUND.IDS の名前。今ある音。"" で鳴らさない）
		TEXT = {
			button = "必殺", -- 丸いボタン（満タンのときだけ光る）
			charge = "必殺 %s", -- ゲージ（上の帯の下・%s は ●○ の点）
			charge_full = "必殺 OK！",
			job_button = "ジョブ", -- ジョブの画面を開くボタン（モンコンを外しているときだけ）
			title = "ジョブを選ぼう",
			special_label = "必殺技：%s",
			thai = "タイでは「%s」", -- P2-LORE-001: ムエタイの選手の型のよび方（JobBook の thai）
			current = "今のジョブ",
			close = "とじる",
			changed = "ジョブを %s にしたよ！",
			need_off = "モンコンを外すと、ジョブを変えられるよ",
			need_full = "技を当てて、必殺ゲージをためよう",
			special_name = "%s！", -- 必殺技の名前を大きく
		},
	},
	-- 画面の文言（小 5 までに習う漢字は漢字で、小 6 以上の漢字はひらがな。オーナーの指示 2026-11-23）。48 の「ようび完了／ひっこうようび」は意味を読み取れないため、下のように解釈した。
	-- 人間が推奨案（この解釈のまま）を承認 2026-11-18。凍結の正しい文言が分かったらここだけを直す
	TEXT = {
		ready_on = "準備できた！\n（モンコンを着ける）",
		ready_off = "準備をやめる\n（モンコンを外す）",
		-- ONBOARD-30S-001（オーナー 2026-12-12「中で」）: 前は「モンコンを着ける」。英語で「Put on Mongkol」になり、戦えると分からなかった。
		-- 押すと何が起きるかを一言で（モンコンの説明は台の上の札「モンコンを着けよう！」と、着けたときのお知らせにある）
		ready_on_short = "たたかう！", -- 小さい画面用の短い文言（スマホで試合が見えるように・オーナーの指示 2026-11-23）
		ready_off_short = "やめる",
		count = "準備できた人：%d 人",
		notice_on = "モンコンを着けたよ！ 準備 OK",
		notice_off = "モンコンを外したよ",
		notice_far = "リングの近くでおしてね",
		welcome1 = "ジムへようこそ！ リングのそばの緑のボタンをおしてみよう",
		welcome1_noprops = "ジムへようこそ！ モンコン台のそばで緑のボタンをおしてみよう", -- リング・サンドバッグが無い place 用
		welcome2 = "モンコンを着けて技を出すと、サンドバッグがゆれるよ！",
		welcome3 = "おうちの方へのお知らせは、後ろのかべにあるよ",
		notice_left = "リングからはなれたので、モンコンを外したよ",
		notice_busy = "今は使えないよ",
		-- P1-SMASH-002（小 5 までの漢字・ひらがな・カタカナ。相手の名前は出さない）
		gauge = "ふっ飛び %d%%",
		stocks = "残り",
		attack_jab = "パンチ", -- P1-MOTION-002: 続けて押すと ジャブ → ストレート → フック → アッパー
		attack_kick = "キック", -- 続けて押すと ローキック → ミドルキック → まえげり。相手がすぐ近くなら ひざげり
		attack_smash = "ハイキック", -- スマッシュ（いちばん強い）
		attack_smash_short = "ハイ", -- 丸いボタン用
		notice_ringout = "リングの外へふっ飛んだ！ モンコンを着けて、もう一度",
		notice_ringout_credit = "ナイス！ リングの外へふっ飛ばしたよ",
		notice_eliminated = "全部ふっ飛んだ！ またチャレンジしよう",
		notice_need_ready = "モンコンを着けると戦えるよ",
		-- P1-SMASH-003
		timer = "残り %d:%02d",
		unlocked = "新しいそうび： ", -- 試合を終えて解禁された色（ロッカーで選べる）
		match_start = "試合開始！ リングに上がろう",
		practice_start = "ガネーシャと練習！ リングに上がろう",
		challenge = "ガネーシャのお題：%s を当ててみよう", -- P2-WAZA-001（%s は技の名前）。できなくても何も起きない
		challenge_monthly = "今月の技：%s をガネーシャに当ててみよう", -- BRUSH-TEXT-001: 練習の最初のお題（今月の技）。帯はこの 1 つだけ
		challenge_clear = "お題クリア！ ナイス %s！",
		result_title = "ナイスファイト！",
		result_rank = "%d 人中 %d 位",
		result_ringouts = "ふっ飛ばした数：%d",
		record_best = "自分の新記録！", -- P2-RECORD-001: 結果の画面に、じぶんだけに出す 1 行
		record_first = "初めて %s が当たった！", -- %s は技の名前（CombatMotionConfig.NAMES）
		hilite_mine = "君の %s でリングの外へ！", -- P2-HILITE-001: さいごのリングアウトの技（%s は技の名前）。名前は出さない
		hilite_other = "最後は %s でリングの外へ！",
		result_again = "もう一度",
		result_walk = "モンコンを外して散歩",
		result_walk_off = "散歩する", -- PLAY-REVIEW-001: モンコンがもう外れているとき（スパーで負けたあとなど）
		rematch_wait = "みんながそろったら、すぐ始まるよ", -- P1-REMATCH-001: 「もう一度」を押して、ほかの人を待っているとき
		match_full = "もう 4 人が戦っているよ。次の試合を待ってね",
		match_wait_result = "試合の結果を見てね。少し待ってね",
		eliminated_wait = "試合が終わるまで、観戦席で待っていてね",
		spectate_label = "観戦席",
		notice_rank = "ナイスファイト！ %d 位だったよ",
		result_solo = "ナイスファイト！",
		prompt_action = "モンコンを着ける／外す",
		prompt_object = "モンコン台",
	},
}

-- ANCHOR-P-001: アンカレP（段1）。提案 docs/proposals/ANCHORAGE_P_2026-12-07.md（版2）・オーナー 2026-12-07「版2のおすすめで段1から作る」。
-- 数えるのも保存するのもサーバーだけ（PlayerData の ap・帳面は AnchorPLedger）。見た目だけの品と交換する（強さ・§8-SMASH は変えない）。
-- Robux では買えない・くじなし・順位なし・ほかの子の P は見えない・交換やプレゼントなし。
-- 来た日スタンプは通算（休んでも減らない・連続日数は数えない＝憲章どおり）。ENABLED = false で、たまらない・出ない・交換所も出ない。
Config.ANCHOR_P = {
	ENABLED = true,
	DAILY_CAP = 200, -- 遊びでたまる P の 1 日（日本の時間）の上限。来た日スタンプ・はじめての物は数えない
	MATCH_P = 10, -- ジムの試合・コーチ練習・ミニ大会・ジムのスパーを 1 試合終えた（勝ち負けで変えない）
	MATCH_MIN_SECONDS = 30, -- その子がその試合に 30 秒以上いた（とちゅう参加は参加した時から数える）
	WAZA_P = 5, -- はじめて当てた技（9 種類・1 つずつ）。今まで当てたことのある技も、段1 を入れたとき 1 回だけ P にする
	VISIT_P = 20, -- 来た日スタンプ（日本の時間の 1 日に 1 回）
	VISIT_AFTER = 60, -- 来て何秒でスタンプか（待つ秒数は画面に出さない）
	SEVEN = 7, -- スタンプ何こごとにおまけか
	SEVEN_P = 50,
	BUY_INTERVAL = 1, -- 交換は 1 人 1 秒に 1 回まで
	-- ANCHOR-P-NOTICE-001（オーナー 2026-12-07「アンカレPが付与されたことを通知するようにして」）: 自分の P が増えたら（試合・はじめての技・来た日・神さまなど、どの入り方でも）、
	-- 右上の P を GAIN_SECONDS 秒だけ「アンカレP 155　+5」にして、ぽんと大きくして光らせる。試合やモンコンを着けている間（ふだんは P をかくす）も、この間は出す。
	-- スマホでお知らせの帯やメニューと重なるときは、それが消えてから出す。数は ProfileSync の ap.balance（サーバーが送った数）を比べるだけ
	GAIN_SECONDS = 3,
	-- ANCHOR-P-GODS-001（オーナー 2026-12-07「神様を倒すたびにアンカレPが付与され、全員倒したらボーナスのアンカレPが付与されるようにしてください。」）:
	-- 街の神さまの総攻撃で、神さまを 1 体倒すたびに GODS_P_EACH（負け・時間切れでも倒した分は入る）。全員に勝ったら GODS_BONUS をおまけ。
	-- 10 体全員なら 5×10＋30＝80P（試合 8 回ぶん）。どちらも 1 日の上限 DAILY_CAP に数える
	GODS_P_EACH = 5,
	GODS_BONUS = 30,
	GODS_BONUS_MIN = 5, -- ボーナスは、この数以上の神さまに勝って全員に勝ったときだけ（ほかの子と勝負中で 1 体しか来なかった回にボーナスを出さない）
	TEXT = {
		hud = "アンカレP %d", -- 右上の自分の数（本人だけ）
		hud_gain = "アンカレP %d　+%d", -- ANCHOR-P-NOTICE-001: P が増えたとき、右上に少しのあいだ出す（本人だけ・増えた数を足して出す）
		result = "+%dP", -- 結果の画面のすみ（本人だけ）
		visit = "来た日スタンプ！ アンカレP +%d", -- 来た日（1 日 1 回・本人だけ）
		seven = "スタンプ %dこ！ アンカレP +%d", -- 7 こごと
		full = "今日のアンカレPは満タン！ 遊びはそのままどうぞ", -- 遊びの上限になった（その日 1 回だけ）
		locker = "アンカレP %d　来た日スタンプ %dこ", -- ロッカーの上の行
		gods = "全員に技が決まった！ ボーナスもあわせて アンカレP +%d", -- 総攻撃で全員に勝った（本人だけ・最後の 1 体の分とボーナスを合わせた数・ANCHOR-P-GODS-001）
		gods_end = "技が決まった神さまの分 アンカレP +%d", -- 勝ったけれどボーナスがない回（来られなかった神さまがいた）に、最後の 1 体の分を知らせる（本人だけ）
		price = "%dP\n交かん", -- 交換できる色のボタン（まだ交換していない）
		short = "あと %dP で交かんできるよ", -- 足りないとき（ロッカーの中だけ）
		bought = "交かんしたよ！ %s", -- 交換できた
		fail = "いまは交かんできないよ。少しあとでためしてね", -- 保存できないとき・こみ合っているとき
	},
}

-- BRUSH-MARKER-001: 街の遊びの台の上に、遠くから見える目印（本人の画面だけ・クライアントの見た目だけ。決めごとは変えない）。
-- オーナー 2026-12-07「…このゲームを批評してブラッシュアップしてください」の批評（問題 4: 遊びの台が見つからない）。
-- 台の場所はサーバーが書いた Workspace の属性（PhotoSpot）をそのまま使う。近く（NEAR より内）では消す（台の看板が見えるので）。
-- 街のモンコン中（戦っているあいだ）は出さない。ENABLED = false で出さない
Config.PLAY_BEACON = {
	ENABLED = true,
	NEAR = 26, -- この studs より近いと消す
	FAR = 450, -- この studs より遠いと消す
	CHECK = 0.5, -- 見回りの秒
	LIST = {
		{ attr = "PhotoSpot", text = "写真の台", en = "Photo", color = { 214, 64, 52 }, height = 13 },
	},
}

-- STORE-GYMS-001（オーナー 2027-01-01）: 長浜のジムはビルの屋上。赤い戸の前に立つと、下の道と屋上を行き来する（StoreLift・場所は place のデータ）
Config.STORE_GYMS = {
	KEEP = { "hero_hakata", "hero_ohashi", "hero_arae" }, -- 神さま・大はにわにふみつぶされないビル（子の技ではこわれる）
	LIFT = {
		CHECK = 0.2, -- 見回りの間（秒）
		GAP = 2, -- 続けて乗れない時間（秒）
		WIDTH = 9, -- 戸の前の、動く所の幅と奥行き（studs）
		DEPTH = 5,
		SIGN_HEIGHT = 12.5,
		SIGN_DISTANCE = 220,
		TEXT = { up = "ジムへ上がる", down = "街へおりる" },
	},
}

-- NEXT-RING-001（Ryota 2026-12-18「なぜ遊ぶ時間が増えないのか、原因を探って改善方法を調べて、機能改善ループを回して、最短でリーチ100人を達成させてください」）:
-- 街で 13 倍の間は、いつも「次にねらうビル」に光る輪と ▼ を出す（サーバーの GuideRingService・見た目は はじめての体験と同じ GiantTryUI）。
-- 調べ: 輪が出ている はじめての体験（5 こ）は半分以上が終わりまで続けるが、輪が消えたあとは 1〜2 分で帰る人が多い。
-- 強さ・当たり・ごほうびは変えない（輪を出すだけ）。ENABLED = false で前と同じ（輪は体験の間だけ）
-- NAV-10MIN-001（オーナー 2026-12-23「プレイ時間が10分を超えるまで、次にやることと向かうところのナビゲーションが出るようにしてください」
-- 「ナビゲーションの赤い矢印が出ると、次の行動につながりやすいです。」）:
-- 入ってから SECONDS 秒の間、上の細い帯に「次にやること」を 1 つ出し、向かう所（街への扉・次の光るビル）を赤い矢印・きょり・赤い線で示す。
-- 本人の画面だけの見た目（クライアントの NavGuide・SmashHud の帯）。サーバーが足すのは、Workspace の属性 NavTownDoor（扉の先の街の中の場所）と、本人の属性 GiantFightUntil（今のウェーブの大はにわと打ち合っている時刻。帯の文の順番にだけ使う）の 2 つ。
-- 新しい Remote・保存・解析の印・ごほうびなし。時間で引きとめる文は出さない（10 分は、案内を出す長さ）。ENABLED = false で前と同じ
Config.NAV_GUIDE = {
	ENABLED = true,
	SECONDS = 600, -- 入ってから、案内を出す長さ（秒）
	-- NAV-LIMIT-001（オーナー 2026-12-24「ナビゲーションの矢印の表示は5分間だけにして、半分のサイズにしてください。」）:
	-- 入ってからこの秒がすぎたら、矢印（放物線・▼・板の中の小さい矢印ときょり）を全部消す。「次にやること」の文は SECONDS まで出す。nil なら SECONDS まで矢印も出す
	ARROW_SECONDS = 300,
	CHECK = 0.25, -- 文を見直す間（秒）
	NEAR = 30, -- 光る輪のビルまでこれより近ければ、矢印を出さない（studs）
	DOOR_IN = 2, -- 扉の矢印の目当てを、街の入口から中へこれだけ入った所に置く（街の地図の 1 目もり）
	NEAR_DOOR = 1, -- 街への扉は、街に入るまで矢印を出す（studs。街に入ると次の案内に変わる・Codex A2 P2）
	METERS_PER_STUD = 0.28, -- きょりの数字（1 stud = 0.28 m・TOWN-SIZE-001）
	BEAM = true, -- 足もとから向かう所への赤い線
	BEAM_WIDTH = 0.8, -- 線の太さ（1 倍の時。13 倍の時は 13 倍）
	-- NAV-ARC-001（オーナー 2026-12-24「このような目立つ矢印を放物線を描くようにナビゲーションするようにしてください。最初のミッションも分かりやすくパネルを目立たせてください。」）:
	-- 赤い線の代わりに、足もとから行き先まで、大きな赤い矢印を画面の上の放物線にならべる（クライアントの NavTrail・本人の画面だけ）。
	-- ENABLED = false で前と同じ（BEAM の赤い線）
	ARC = {
		ENABLED = true,
		STYLE = "chevron", -- NAV-ICON-001: 矢印の形。"chevron" = 光る 2 重の山形・"bars" = 前の板 3 まいの矢印
		COUNT = 8, -- 矢印の数の上限（近い時は数をへらす・3 本まで）
		GAP = 1.12, -- 矢印と矢印の間（矢印の長さの何倍か）
		-- NAV-LIMIT-001: 大きさ 3 つを半分に（前は 0.15・44・96）
		SIZE = 0.075, -- 矢印の長さ = 画面の短い辺 × これ
		MIN_PX = 22, -- 矢印の長さの下限と上限（画面の点）
		MAX_PX = 48,
		BOW = 0.28, -- 放物線のふくらみ = 行き先までの画面の長さ × これ
		MIN_BOW = 0.24, -- ふくらみの下限 = 画面の高さ × これ（まっすぐ前の行き先でも、弓なりに見える）
		LEAD = 0.12, -- 道のりのこれだけ先から始める（自分の体をかくさない）
		SPEED = 0.9, -- 1 秒に、矢印何本ぶん流すか（ゆっくり）
	},
	-- NAV-ARC-001: ログイン直後から神さまと戦うまで（STEPS の間）、「次にやること」を大きなミッションのパネルで出す。ENABLED = false で前と同じ細い帯
	PANEL = { ENABLED = true },
	TEXT = {
		to_town = "とびらから 街へ出よう！",
		mongkol = "緑のボタンで モンコンを着けよう",
		grow = "「大きく」をおして 大きくなろう！", -- NO-13X-TEXT-001: 画面に「13倍」は出さない（大きい・小さいの2段だけ）
		cool = "あと%d秒で また大きくなれるよ",
		smash = "次の光るビルを ドカーン！",
		dist = "%dm",
		-- FIRST-STEPS-001
		fight_button = "下の「たたかう！」を おしてね！",
		god_go = "矢印の先の 神さまと 戦おう！",
		god_hit = "パンチとキックで 神さまを たおそう！",
		rush_go = "ラッシュ あと%d秒！ 光るビルを ドカーン！", -- RUSH-FOCUS-001
		rush_god = "ラッシュ あと%d秒！ 神さまを ふっとばそう！", -- RUSH-GOD-001
		rush_boss = "あと%d秒！ ボスを たおそう！", -- RUN-10MIN-001
		back = "おかえり！ 赤い矢印の方へ 進もう！",
	},
	-- FIRST-STEPS-001（オーナー 2026-12-24「ログイン直後に何していいのか分からないので、ログイン直後に、大きくなって神々と戦うまでを矢印でナビゲーションするようにしてください。」）:
	-- 入ってから、はじめて神さまと戦うまで（長くて SECONDS 秒）は、リングのそばの文「まだ試合の前だよ」より先に、
	-- 街へ出る → 「たたかう！」 → 「大きく」 → 神さま、の順に 1 つずつ赤い矢印で案内する。
	-- ボタンの番は、そのボタンの上に赤い ▼。場所の番は、その場所の上にも赤い ▼。はじめての体験の間は、輪のビルへ赤い矢印。
	-- 本人の画面だけ・サーバーへ何も送らない。ENABLED = false で前と同じ
	STEPS = {
		ENABLED = true,
		SECONDS = 300, -- 長くてこの秒まで（すぎたら、上のふつうの案内にもどる）
		TIP_PX = 26, -- 押すボタンの上の ▼ の大きさ（画面の点。NAV-LIMIT-001 で半分に・前は 52）
		PIN_PX = 45, -- 扉・神さまの上の ▼ の大きさ（同じ・前は 90）
		NEAR_GOD = 130, -- 神さまにこれより近ければ「たおそう」に変える（studs・13 倍のキックが約 60）
		ARROW_NEAR = 60, -- これより近い間は、赤い矢印と線を消す（▼ は残す。13 倍のキックがとどくくらい）
		FAR_GOD = 190, -- 「たおそう」を出したあとは、これより遠くなるまで変えない（ふちで文がちらちらしないように）
		FIGHT_NEAR = 90, -- 時間を数える横のきょり（13 倍の技が神さまの体にとどくくらい）
		FIGHT_HIGH = 60, -- 時間を数える高さの差（屋上と地上では数えない）
		FIGHT = 12, -- 神さまのすぐ近くにこの秒いた（か、近くの神さまがたおれた）ら、ここまでの案内は終わり
		-- RUSH-FOCUS-001（オーナー 2026-12-23 18:27 JST 任務書「最初に引っかかった 1 か所だけを次の直しにする」）:
		-- 案内の間にラッシュが始まったら、終わるまで、大きなパネル・矢印・▼ を「次の光るビル」にそろえる（終わったら神さまにもどる）。
		-- 行動の記録（版 843〜878・12/24）で、はじめてのラッシュを終わりまで続けた子が 21 人中 5 人だった。前は、ラッシュ中もパネルと矢印が神さまを指していた。
		-- 神さまがすぐ近くに来ても変えない（PC 1 回目の確認: 神さまはすぐ追って来るので、近い時に変えると、始まって 1.3 秒で神さまの文にもどった）。false で前と同じ
		RUSH_FIRST = true,
		-- RUSH-NEXT-001（オーナー 2026-12-23 任務書の「再開率 30%」・12/28 21:00 の確認）: 1 回目のラッシュを時間いっぱいまで続けたあと、
		-- 次の回が始まるまで（長くて 45 秒・属性 RushKeep の間）は、パネル・矢印・▼ を「次の光るビル」のままにする（神さまへ変えない）。
		-- 行動の記録（版 1063）で、1 回目を終わりまで続けた 5 人が 5 人とも 3〜7 秒で帰った。その時の画面（PC の Studio 12/28）は、
		-- 左の札が「次のビルで もう1回」、上のパネルが「矢印の先の 神さまと 戦おう！」で、ビルの ▼ が消え、神さまは 70〜110 m 先だった（帰った理由は仮説）。
		-- 2 回目が始まれば今までどおり神さま（RUSH-GOD-001）。false で前と同じ
		RUSH_NEXT = true,
		KEEP = 0.65, -- 今の目当てより、きょりがこの倍より近い神さまがいたら目当てを変える（ちらちら変わらないように）
	},
	-- NAV-STORY-001（オーナー 2026-12-29「リーチ100には10分以上のプレイ継続が必要です。入室から15分以上のプレイシナリオを初期ログインのプレイヤーに
	-- ナビゲーションするようにしてください。3時間ごとのPDCAでも評価・改善できるようにして」）:
	-- はじめての人（保存の introSeen が false だった入室）に、入ってからの 15 分あまりを、決まった順のミッションで 1 つずつ案内する（上のパネルに「ミッション3　…　1/3」・行き先へ赤い矢印）。
	-- 数えるのはサーバーの StoryService（属性 StoryAt・StoryHave・StoryNeed）。入室の間だけで保存しない。ごほうび・点・期限はない（いつやめても損をしない）。
	-- この間は、左上のミッションの行を出さず（目当てを 1 つにする）、案内の文と矢印を SECONDS 秒まで出す（ふだんは文 600 秒・矢印 300 秒）。
	-- 街へ出る・「たたかう！」・「大きく」・ラッシュの間の案内は今までどおりで、大きくなったあとの目当てだけをミッションが決める。
	-- 1 つ終えるたびに行動の記録に印 st1〜st9 が付く（3 時間ごとの確認で、どのミッションで帰ったかを見る）。
	-- 見こみの長さ（仮説）: 1〜3 で約 3 分・4 で約 2 分・5 で約 1 分・6 で約 3 分・7 で約 2 分・8 で約 4 分・9 で約 2 分 = 約 17 分。
	-- ENABLED = false で前と同じ
	STORY = {
		ENABLED = true,
		SECONDS = 1500, -- 入ってから、ミッションの案内（文と矢印）を出す長さ（秒・ミッションが残っている間だけ）
		-- kind はサーバーが数える出来事（PlayTrackService.mark の英字）。text は下の TEXT の名前。
		-- 行き先: building・rushDone・rushAgain は光る輪のビル／god はいちばん近い神さま／ほかは文だけ
		CHAPTERS = {
			{ kind = "building", need = 3, text = "building" },
			{ kind = "rushDone", need = 1, text = "rush" },
			{ kind = "rushAgain", need = 1, text = "again" },
			{ kind = "god", need = 1, text = "god" },
			{ kind = "vehicle", need = 3, text = "vehicle" },
			{ kind = "landmark", need = 2, text = "landmark" },
			{ kind = "building", need = 15, text = "building" },
			{ kind = "god", need = 3, text = "god" },
			{ kind = "rushDone", need = 2, text = "rush" },
		},
		TEXT = {
			-- 文の中の数は、ミッションの番号・できた数・いる数の順
			building = "ミッション%d　光るビルを ドカーン！ %d/%d",
			rush = "ミッション%d　ラッシュを 終わりまで 続けよう！ %d/%d",
			again = "ミッション%d　ビルをこわして もう1回 ラッシュ！ %d/%d",
			god = "ミッション%d　神さまを たおそう！ %d/%d",
			vehicle = "ミッション%d　車やバスを ふっとばそう！ %d/%d",
			landmark = "ミッション%d　名所へ 行ってみよう！ %d/%d",
			clear = "ミッション%d クリア！",
			all_clear = "ミッション ぜんぶクリア！ すきに遊ぼう！",
		},
	},
}

Config.NEXT_RING = {
	ENABLED = true,
	CHECK = 0.5, -- 見回りの秒（こわしたあと、次の輪が出るまでの長さの上限）
	SEARCH_DIST = 900, -- 今いる所から、次のビルをさがす広さ（studs・はじめての体験の SEARCH_DIST と同じ）
	KEEP_DIST = 420, -- 今の輪のビルから、これより遠くへ行ったら近いビルへ付けかえる（studs）
}

-- SMASH-RUSH-001（オーナー 2026-12-21「期限内にリーチ100を達成するPDCAを回してください」）: ドカーン・ラッシュ。
-- はじめての体験のあと、街で 13 倍の子がビル・乗り物・大はにわをたおすと始まる短い回（サーバーの RushService・画面は RushHud）。
-- 点を数えて「○点！」で 1 回終わり、次にこわすと もう 1 回。ごほうび・保存なし（ベストは入室の間だけ）・強さや当たりは変えない。
-- ENABLED = false で前と同じ
Config.SMASH_RUSH = {
	ENABLED = true,
	SECONDS = 90, -- 1 回の長さ（秒）
	-- RUSH-SHORT-001（オーナー 2026-12-23「あと5日以内にリーチ数100を達成できるように機能改善ループを回してください」）:
	-- その子の 1 回目だけ短くする（秒）。行動の記録（版 748・ラッシュを始めた約 20 人）では、始めて 15〜45 秒で帰り、
	-- 終わりの点（「○点！」「次のビルで もう1回」）を見た子が 1 人もいなかった。nil か SECONDS 以上なら前と同じ（1 回目も SECONDS）
	-- RUN-STAGE1-001（オーナー 2026-12-29「3時間ごとの改善ループを回してください」）: 30 → 15 秒。版 1083・1087・1096 の記録で、はじめての人の初回ラッシュ 59 回のうち
	-- 終わりまで続いたのは 34 回。退出した 21 回のうち 10 回は、始めて 15 秒以上続け、始めた後にも何かをこわしていた（ビル・乗り物・大はにわ）。帰った理由は記録からは分からない。
	-- 仮説: ステージ 1 の目標（ビル 1 こ）は、ビルで始めた回なら始めた 1 こで
	-- もう達成していて、そのあと新しい目標が出ないので帰る。早くクリア画面とパワーえらびまで進める。前にもどす時: 30 に
	FIRST_SECONDS = 15,
	-- RUSH-TEAM-001（オーナー 2026-12-23「たくさんのプレイヤーを同時接続させることで、プレイ時間を伸ばすことはできませんか？」）:
	-- 同じサーバーで 2 人以上が同時にラッシュ中の間、札に「みんなで ○点」（ラッシュ中の子の点の合計）も出す。
	-- だれかがラッシュを始めたら、街で 13 倍でラッシュの外にいる子に「いっしょに」のお知らせを 1 回（TEAM_INVITE_GAP 秒に 1 回まで）。
	-- 名前は出さない・くらべない（合計だけ）・ごほうびなし・保存なし・点の決まりは変えない。false で前と同じ
	TEAM = true,
	TEAM_INVITE_GAP = 45, -- 秒。同じ子に「いっしょに」のお知らせを出す間かく
	TEAM_INVITE_SHOW = 6, -- 秒。「いっしょに」をラッシュの札の行に出しておく長さ（みんなで使うお知らせの行は使わない）
	AFTER_TRY = 6, -- はじめての体験が終わってから、回を始められるまで（秒・ほめる文と「土はにわが来た！」を読む間）
	HOLD = 3, -- 回が終わってから、次の回を始められるまで（秒・結果の字を読む間）
	-- RUSH-FIRST-START-001（オーナー 2026-12-29「3時間ごとの改善ループを回してください」）: その子がまだ 1 回もラッシュをしていない間だけ、始まりやすくする。
	-- 版 1098 の写しの Studio で、3 こ目のあとに自分でビルをこわしたのにラッシュが始まらない回があった（連鎖でこわれた・6 秒の待ちの間にこわした）。
	-- CHAIN = 自分の技がきっかけなら、つながって（連鎖で）こわれたビルでも始める。BANKED = AFTER_TRY 秒の間に自分でこわしていたら、待ちが終わった時に始める
	-- 2 回目からの始まり方・点・ランクの数え方は変えない。ENABLED = false で前と同じ
	FIRST_START = { ENABLED = true, CHAIN = true, BANKED = true },
	-- RUSH-LINK-001（オーナー 2026-12-23 18:27 JST 任務書で承認）: 回と回をつなぐ。
	-- ・回を始められない間（HOLD 秒・AFTER_TRY 秒）に 13 倍でこわした分も捨てずに取っておき、次の回の点に足す（1 倍にもどる・街を出る・モンコンを外すと消える）
	-- ・2 回目からの長さも SECONDS 秒にする（上の SECONDS = 90 のかわり。1 回目は FIRST_SECONDS のまま）
	-- ENABLED = false で前と同じ
	LINK = { ENABLED = true, SECONDS = 30 },
	-- RUSH-BLAST-001（オーナー 2026-12-23 任務書「初回完走率 50%」・12/25 18:00 の確認）: ラッシュの間に自分でビルを EVERY こ こわすごとに、
	-- そのまわりのビルも順番に吹っ飛ぶ「大ドカーン」。行動の記録（版 907〜915・はじめてのラッシュ 38 回）で、とちゅうで帰った 17 回の
	-- まん中は始まって 16 秒だった。30 秒の間ずっと「1 こずつこわす」だけなので、10 秒ごろに大きな山を作る（仮説）。
	-- 数えるのは自分でこわしたビルだけ（まきこまれたビルは次の数に入れない＝止まらずに続くことはない）。まきこまれたビルはラッシュの点だけに足し、
	-- ランク・ミッションには数えない。いつも同じ決まりで起きる（くじではない）。false で前と同じ
	BLAST = {
		ENABLED = true,
		EVERY = 3, -- 自分でこわしたビルの数
		RADIUS = 240, -- studs。こわしたビルのまん中から、まわりのビルのはしまで（Studio 12/25: 160 では 14 回中 2 回が 0 こ・いちばん近いビルまで約 220）
		MAX = 3, -- 1 回にまきこむビルの数の上限（重さと、次のビルが遠くならないため）
		DELAY = 0.35, -- 自分のビルが吹っ飛んでから、1 こ目がまきこまれるまで（秒）
		GAP = 0.2, -- まきこまれるビルとビルの間（秒）
		RESPAWN = 60, -- まきこまれたビルがもどるまで（秒・自分でこわしたビルの 300 より早い＝街が空にならない）
		TRY_CLEAR = 200, -- studs。はじめての体験の子がこれより近いビルは、まきこまない
	},
	-- RUSH-PEAK-001（オーナー 2026-12-25 レポート「16歳未満開放のための、リーチ100最短の機能提案」の機能 1）: ラッシュの星・歓声・終わりのゴング。
	-- 回が始まると、本人のラッシュの札に星が STARS こ出る。その回の間に自分でビルか乗り物をこわすたびに 1 こ光る（回を始めたこわしも 1 こ目・
	-- まきこまれたビルと大はにわは数えない・STARS こで止まる）。STARS こ目の時だけ、試合の歓声（SOUND の cheer）を 1 回（同じ回で 2 回鳴らさない・ゴングは鳴らさない）。
	-- 時間いっぱいまで続けて終わった回だけ、試合のゴング（SOUND の bell）を鳴らして点を出す（とちゅうで終わった回は鳴らさない）。
	-- 星の数と「時間いっぱい」はサーバーが今の "rush" の知らせに付けて本人にだけ送る（クライアントからは何も送らない・保存なし・解析の印なし）。
	-- 点・秒・大ドカーンは変えない。点めつ・画面のゆれ・スロー・声で秒を数えることはしない。false で前と同じ
	PEAK = {
		ENABLED = true,
		STARS = 3, -- 星の数（光らせる上限）
		STAR_W = 78, -- 札の右に足す星のはば（点）
	},
	-- RUSH-GOD-001（オーナー 2026-12-23 任務書の順番「m05」・12/26 6:00 の確認）: 2 回目からのラッシュでは、パネルと矢印の目当てを神さまにする。
	-- 神さまをふっとばすたびに POINTS.god_fly、たおすと POINTS.god の点も入る（Studio 12/26: 30 秒で 1 体たおすのは 3 回とも無理だったので、目当ては「ふっとばす」）。行動の記録（版 928・はじめての入室 50 回）で、初回完走は 15/27 で目安をこえたが、
	-- 5 分以上は 2/50。1 回目を終えた 15 人は、そのあと まん中 39 秒で帰っていた。2 回目も同じ「光るビル」だけで、神さまをたおしても点が入らなかった（仮説）。
	-- 1 回目の間の目当て（光るビルだけ・RUSH-FOCUS-001）は変えない。ENABLED = false で前と同じ
	GOD = { ENABLED = true },
	-- RUSH-STAGE-001（オーナー 2026-12-29「Robloxの人気ゲームを分析・解析して、このゲームに取り込んでリーチ100を最短で達成する機能を設計してください」・
	-- 設計書の 1 番。進行役が「おすすめがあるなら承認なしで進めて」（オーナー 2026-12-09）で PR 作りへ）: ラッシュを「ステージ」の続き物にする。
	-- 行動の記録（版 1063・1068）で、ラッシュを時間いっぱいまで続けた子は、終わって 3〜10 秒で帰る回が多かった。「ラッシュ終わり！」とゴングが
	-- 遊びの終わりに見える（仮説）。人気の上位のゲームは、短い回がすぐ次へ続き、終わりを見せない。
	-- 決まり（先にまとめ）: 次へ続くのは「時間いっぱいまで続けた・自分でビルか乗り物をこわした（その回の間か、その前の待つ間）・10 番目をクリアした回でない・
	-- HP をもどせた」回だけ。点（大はにわ・神さまの点もふくむ）はクリアかどうかを決めるだけで、続くかどうかは上の 4 つで決まる
	-- ・時間いっぱいまで続けて GOAL 点以上なら「ステージ○ クリア！」で番号が 1 つ進む。GOAL 点に足りなければ「おしい！」で同じステージをもう 1 回
	-- ・どちらも GAP 秒あとに、次の回がひとりでに始まる（その前にビルをこわしても始まる）。札に「ステージ○ まで ○秒」
	-- ・自分でビル・乗り物を 1 こもこわさなかった回（その回の間にも、その前の待つ間にも。0 点・大はにわや神さまの点だけ）は進まず、ひとりでにも始まらない
	--   （前と同じ「次のビルで もう1回」）。立っているだけでは続かない（Codex A1 P1）
	-- ・とちゅうで終わった回（1 倍にもどった・街を出た…）は進まない・ひとりでに始まらない
	-- ・HEAL: クリア・おしい の時と、次の回が始まる時に HP を全部もどす。GUARD: 次の回までの間、歩く神さまは手を出さない（今ある introBridge）
	-- ・終わりの音は歓声（cheer）。ゴング（bell）は鳴らさない
	-- ・COUNT 番目をクリアしたら「全ステージ クリア！」とゴングで区切り。ひとりでには続かない。次にビルをこわすとステージ 1 から（Codex A1 P2）
	-- ・「自分でこわした」= その回の間か、その前の待つ間にこわしたビル・乗り物。大はにわ・神さまの点は、点には入るが、クリア・おしい・
	--   rushAgain・回の始まりには数えない（前に当てた分を ほかの子がたおしても入るため・Codex A2 P1）
	-- ・HP をもどせない子（たおれている・ひと休み中）には、次の回をひとりでに始めない。待つ間にモンコンを外した・小さくなった・街を出た・
	--   街の 1 対 1 が始まった時は、その場で予定を消す（着け直しても始まらない）
	-- 点の決まり・秒・強さ・当たり・保存は変えない（ステージの番号は入室の間だけ）。くじ・ごほうびなし。ENABLED = false で前と同じ
	STAGE = {
		ENABLED = true,
		COUNT = 10, -- 「全ステージ クリア！」を出す番号（印 sg は 10 まで用意してある）
		GAP = 5, -- 秒。回が終わってから、次の回がひとりでに始まるまで（HOLD より長く）
		GOAL = 10, -- 点。クリアに要る点（どのステージも同じ・ビル 1 こ分）
		GOALS = {}, -- ステージごとに変える時だけ書く（例 { [5] = 60 }）。書いていない番号は GOAL
		HEAL = true,
		GUARD = true,
		WAIT = 3, -- 秒が 0 になっても始められない時（大きさが変わっている最中など）に待つ長さ。こえたら、ひとりでには始めない。1 未満は 3 と見る
	},
	-- RUN-10MIN-001（オーナー 2026-12-30「どの機能を取り入れたらリーチ数を伸ばせそうか詳細に調べて、最短でリーチ100を達成できるように設計してください」→
	-- 判断のカードで「『10分の冒険』を先に作る」）: ステージごとに目標を変え、間にパワーを 1 つえらぶ（前半）。5 番目のボスは BOSS = true の時だけ。
	-- 記録（12/29 13:25 より後の 180 回）で、5 分以上は 5.0%・10 分以上は 1.7% で、同じ 30 秒をくり返すステージ化の前とほとんど変わらなかった（仮説: 目標も自分の強さも変わらない）。
	-- 決まり:
	-- ・ステージ 1 は今までと同じ（ビル 1 こで目標たっせい・長さも同じ）。前の版とくらべられるように、変えるのはクリアのあとだけ
	-- ・回は今までどおり時間いっぱいまで続く。目標をたっせいしていればクリア。ボスは、たおしたら BOSS_LEFT 秒で終わる。
	--   表に left がある目標（ステージ 2 と EASY・RUN-STAGE2-002）は、たっせいしたら left 秒で終わる
	-- ・クリアしたら PICK 秒の間に 3 つのパワーから 1 つ（いつも同じ 3 つ・くじではない）。えらばなければ DEFAULT 番
	-- ・失敗しても何もへらない。同じステージで EASY_AFTER 回続けて失敗したら、目標をやさしいもの（EASY）に変える（神さま・ボスに会えない所で止まらない）
	-- ・パワーが効くのは、ラッシュの回の間の、ビル・神さま・大はにわだけ。人どうしの強さ・速さは変えない（だから「速く」は入れない）
	-- ・パワーと番号は入室の間だけ。保存・お金・くじ・期限なし。最後のクリアで区切り、パワーは 0 にもどる
	-- kind: building = 自分でこわしたビル／sweep = つながった・まきこんだビル／god = 自分がふっとばした神さま／score = その回の点／boss = 自分のボス
	-- ENABLED = false で前と同じ（STAGE の 10 ステージ）
	RUN = {
		ENABLED = true,
		BOSS = false, -- ボスのステージ（下の表の 5 番目）を入れるか。立つ所と強さを Studio で確かめてから true にする。false なら 4 ステージで区切り
		STAGES = {
			{ kind = "building", need = 1 },
			-- RUN-STAGE2-001（オーナー 2026-12-29「3時間ごとの改善ループを回してください」）: ステージ 2 を「まきこみ 3 こ」から「ビル 2 こ」に。版 1087 の記録（12/30 15:28〜20:49）で、
			-- はじめての人はステージ 1 をクリアした 9 回のうち、ステージ 2 のクリアが 0 回だった。
			-- まきこみは、自分でこわしたビルを数えず、確実に起きるのは 3 こ目の大ドカーンだけ（BLAST.EVERY）なので、1〜2 こ こわした子の札が進まなかった（仮説）。
			-- 前にもどす時: ここを { kind = "sweep", need = 3, seconds = 40 }・EASY.need = 3・EASY_AFTER = 2 に
			-- RUN-STAGE2-002（オーナー 2026-12-29「3時間ごとの改善ループを回してください」）: left = 目標をたっせいしてから回が終わるまでの秒（のこりがもっと短ければ、そのまま）。
			-- 版 1098〜1106 の記録で、はじめての人がステージ 2 で自分でこわし始めた 20 回のうち、クリアは 5 回。12 回は、こわし始めて 3〜39 秒で帰っていた。
			-- 前は 2 こ こわしても 40 秒たつまで「クリア！」が出なかった（帰った理由は記録からは分からない。「待ちが長いから帰る」は仮説）。
			-- 10 秒 = 2 こ目のあとの知らせ「つぎの ビルで 大ドカーン！」を見て、3 こ目をこわす間を残す。left を消すと前と同じ（40 秒いっぱい）
			{ kind = "building", need = 2, seconds = 40, left = 10 },
			{ kind = "god", need = 3, seconds = 45 },
			{ kind = "score", need = 150, seconds = 45 }, -- Studio（1 人・歩き・0.7 秒に 1 回打つスクリプト・パワー 3 つ）で 20 秒 215 点・45 秒 545 点。80 点は 11 秒で届いた
			{ kind = "boss", need = 1, seconds = 75 },
		},
		EASY = { kind = "building", need = 1, seconds = 30, left = 10 }, -- left は RUN-STAGE2-002（上のステージ 2 と同じ）。 RUN-STAGE2-001: 3 → 1（ステージ 2 の 2 こより やさしく）
		EASY_AFTER = 1, -- RUN-STAGE2-001: 2 → 1（1 回届かなければ、次はやさしい目標）
		PICK = 10, -- 秒。パワーをえらぶ時間（introBridge の上限 10 秒まで）
		PICK_GO = 3, -- 秒。えらんでから次のステージまで
		DEFAULT = 2,
		BOSS_LEFT = 4, -- 秒。ボスをたおしてから回が終わるまで
		STRONG = 0.4, -- 「強く」1 つごとに、神さま・大はにわにへらす HP がこの割合ふえる
		WIDE = 2, -- 「広く」1 つごとに、大ドカーンでまきこむビルがふえる数
		WIDE_MAX = 7, -- 1 回にまきこむビルの上限（重さ）
		CHAIN = 2, -- 「つながる」1 つごとに、つながって吹っ飛ぶビルがふえる数
		CHAIN_MAX = 9,
	},
	-- RUSH-LAST-HP-001（オーナー 2026-12-29「3時間ごとの改善ループを回してください」・12/29 の Studio の確認で 2 回、ラッシュの間に大はにわと神さまに
	-- 何度もふっとばされて HP が 0 近くまで下がった。RUSH-STAGE-001 は「HP をもどせない子（たおれている・ひと休み中）には次の回を始めない」ので、
	-- 回の間にたおれると、ステージの続きがそこで切れる）: ラッシュの回の間は、大はにわ・神さまの技で HP が FLOOR より下がらない（0 にならない・たおれない）。
	-- HP の帯はへるのが見える（はらはらは残す）。回のあとは、次がひとりでに始まるのを待つ間だけ下の WAIT にしたがう。人どうしの戦いは変えない。
	-- 敵の強さ・技・当たり・点・秒・保存は変えない。足した文なし。ENABLED = false で前と同じ
	-- WAIT（RUN-WAIT-HP-001）= 次のステージを待つ間（パワーをえらぶ間）も守る。false なら回の間だけ
	LAST_HP = { ENABLED = true, FLOOR = 1, WAIT = true },
	RESULT = 10, -- 終わったあと、札に「ベスト」を出しておく秒
	CHECK = 0.5, -- 終わり・街の外を見る間かく（秒）
	SCORE_MAX = 99990, -- 点の上限（札の幅におさめる）
	POINTS = { building = 10, vehicle = 5, foe = 50, god = 50, god_fly = 10 }, -- 建物・乗り物・大はにわ（土はにわもふくむ）・大きな神さまをたおした／ふっとばした（RUSH-GOD-001）
	TEXT = {
		go = "ドカーン・ラッシュ スタート！",
		go_god = "ラッシュ スタート！ 神さまを ふっとばすと 10点！", -- RUSH-GOD-001（2 回目から。点は POINTS.god_fly と同じ数）
		hud = "ラッシュ あと%d秒　%d点",
		blast_next = "つぎの ビルで 大ドカーン！", -- RUSH-BLAST-001
		blast = "大ドカーン！ まわりの ビルも ふっとんだ！", -- RUSH-BLAST-001
		done = "ラッシュ終わり！ %d点",
		new_best = "新記録！ %d点",
		again = "ベスト %d点　次のビルで もう1回",
		hud_team = "ラッシュ あと%d秒　%d点　みんなで%d点", -- RUSH-TEAM-001
		team_invite = "ほかの子が ラッシュ中！ ビルをこわして いっしょに点をためよう", -- RUSH-TEAM-001
		-- RUSH-STAGE-001
		stage_go = "ステージ%d スタート！",
		stage_hud = "ステージ%d あと%d秒　%d点",
		stage_hud_team = "ステージ%d あと%d秒　%d点　みんなで%d点",
		stage_clear = "ステージ%d クリア！ %d点",
		stage_retry = "おしい！ %d点　もう1回 ステージ%d",
		stage_all = "全ステージ クリア！ %d点",
		stage_next = "ステージ%d まで %d秒",
		-- RUN-10MIN-001（go_ = 始まりのお知らせ・hud_ = 札）
		run_go_building = "ステージ%d！ ビルを %dこ ドカーン！",
		run_go_sweep = "ステージ%d！ ビルを つなげて %dこ まきこもう！",
		run_go_god = "ステージ%d！ 神さまを ふっとばそう！",
		run_go_score = "ステージ%d！ %d点 とろう！",
		run_go_boss = "ステージ%d！ 大はにわの ボスを たおそう！",
		run_hud_building = "ステージ%d ビル %d/%d　あと%d秒",
		run_hud_sweep = "ステージ%d まきこみ %d/%d　あと%d秒",
		run_hud_god = "ステージ%d 神さま %d/%d　あと%d秒",
		run_hud_score = "ステージ%d %d/%d点　あと%d秒",
		run_hud_boss = "ステージ%d ボス　あと%d秒",
		run_met = "目標 クリア！ のこりも ドカーン！",
		run_boss_down = "ボスを たおした！",
		run_all = "ぼうけん クリア！ すごい！ %d点",
		pick_title = "パワーを 1つ えらぼう！　次は ステージ%d",
		pick_strong = "強く\n神さま・はにわに\n強くなる",
		pick_wide = "広く\n大ドカーンが\n広がる",
		pick_chain = "つながる\nビルが もっと\nつながる",
		pick_auto = "%d秒で「広く」に なるよ",
	},
}

-- PLAY-LOG-001: だれが・いつ遊んだかの記録（運営用・オーナーの Google スプレッドシートの roblox_play_log へ）。
-- オーナー 2026-12-09「いつ、だれが、まで分解してログを残すことはできないの？」→ 提案（ID と名前と時刻だけ・見るのはオーナーだけ）に「それでお願いします」。
-- 送るのは 入った時刻・出た時刻（日本時間）・遊んだ時間・UserId・ユーザー名・国と地域（2 文字の符号・PLAY-LOG-002 オーナー 2026-12-12「roblox_play_log に追加して」）・
-- アカウント作成からの日数・言語・Premium か・年齢確認を済ませたか（PLAY-LOG-006 オーナー 2026-12-25。年齢・性別は Roblox が渡さないので送らない）・
-- 本人確認を済ませたか・入ってきた道すじの区分（PLAY-LOG-007 オーナー 2026-12-25。招待した人の ID などは送らない）だけ。Secret が登録されるまでは警告が出るだけ（遊びは変わらない）
Config.PLAY_LOG = {
	ENABLED = true,
	IN_STUDIO = false, -- Studio でも送る（確かめるときだけ true。Studio はローカルの Secrets が要る）
	SECRET_NAME = "PLAY_LOG_URL", -- Creator Hub の Secrets の名前（中身は Web アプリの URL の「/macros/s/」より後ろ。…/exec?k=合いことば）
	URL_PREFIX = "https://script.google.com/macros/s/",
	FLUSH = 60, -- 秒。たまった記録を送る間隔
	MAX_BATCH = 50, -- 1 回に送る行の数
	MAX_QUEUE = 2000, -- 送れずにためておく行の上限（超えたら古いものから捨てる）
	MAX_BACKOFF = 600, -- 秒。失敗が続いたときの最大の待ち
	CLOSE_WAIT = 10, -- 秒。サーバーが閉じるとき、送っている途中の分を待つ上限
	-- PLAY-STEPS-001（オーナー 2026-12-21 カード「シートにも残す」）: 1 回の遊びの行動のまとめ（名前・ID・国なし・時刻は日と時まで）を、
	-- 同じ送り先の別のシート roblox_play_steps にも送る。false で送らない（前と同じ）
	-- オーナー 2026-12-21 16:40 カード「行動の記録は、遊んだ長さから人を見分けられることがあります。それでも残しますか」に
	-- 「残す（見るのは自分だけ）」＝残る限界を知った上での決定
	STEPS = true,
	STEPS_MAX = 50, -- 1 行に入れる「した事」の数の上限（印は今 41 種類。受け側 Code.gs の上限 50 と同じにする・Codex A5 P2）
	STEPS_TRIES = 3, -- 同じ行動の束を送る回数の上限（こえたら捨てる。だれが・いつ の記録の送りをじゃましない）
	STEPS_KEEP_GOING = true, -- PLAY-STEPS-SEND-001: 答えを読めない束があっても、ほかの行動の束の送りを止めない（false で前と同じ）
	STEPS_PER_FLUSH = 10, -- ふつうの送り 1 回（FLUSH 秒ごと）で送る行動の束の上限（だれが・いつ の送りの分を残す）
	CLOSE_HARD = 27, -- 秒。サーバーが閉じるとき、行動の記録の答えを待つのをやめる時間（Roblox が待つのは 30 秒まで）
	STEPS_CLOSE = 20, -- 秒。サーバーが閉じるとき、行動の記録を送ってよいのは閉じはじめてからこの秒まで
	-- PLAY-STEPS-003（オーナー 2026-12-25「機能をもっとよくするために各プレイヤーの動作までログに残して分析することはできますか？
	-- 数秒単位のプレイヤーの振る舞いをトラッキングして機能改善したいです。」→ 任務書で形を決めて承認）:
	-- 行動の記録の 1 行に、様子が変わった秒のならび・はじめてのラッシュの終わった理由・ラッシュの破壊の数・技とビルの回数を足す。
	-- 名前・UserId・表示名・国・座標・チャット・端末は入れない。roblox_play_log には足さない。
	-- false で、送る中身もシートの行も前と同じ 6 項目（STEPS = false なら今までどおり何も送らない）
	STEPS_DETAIL = true,
	STEPS_FLOW_MAX = 40, -- 様子のならびの上限（こえたら、切った秒を other で 1 つ・最後の様子を 1 つ残す）
	-- 様子のならびに入れてよい英字（PlayTrackService の stateOf と同じ。other は切った印）
	STEPS_FLOW_STATES = { "none", "try", "townSpar", "town13", "town1", "match", "ready", "townWalk", "gym", "other" },
	-- ラッシュの終わった理由（はじめてのラッシュだけ・1 つ）。入れてよい英字の表（ならびは順番ではない）。
	-- 同時に当たる時の順番は RushService の whyOut・firstWhy（full → pair → noBody → unequip → leaveTown → shrink → quit → other。Codex A3 P3）
	STEPS_RUSH_END = { "full", "shrink", "leaveTown", "unequip", "pair", "noBody", "quit", "other" },
	STEPS_RUSH_AT = { 5, 10, 15, 20, 30 }, -- ラッシュが始まってから、この秒までの破壊の数（累計）
	STEPS_COUNT = { "attack", "building" }, -- その回の回数を数える「した事」（PLAY_TRACK.ACTS の印と同じ出来事）
	STEPS_BATCH = 5, -- 行動の記録の 1 つの束の行の数の上限（受け口の 1 つのプロパティ 約 9KB に入れるため）
}

-- PLAY-TRACK-001（オーナー 2026-12-19「プレイヤーがどのような行動でプレイが続くのかトラッキングできるようにして、
-- 機能を追加したり改善することで1週間で達成するプランにして。」）: どんな行動をした人が長く遊ぶかを、
-- Roblox の解析のカスタムイベントで見る（中身に名前・ID は入れない・外へは送らない。運営の「イベントを表示」の画面では
-- 1 件ずつ User ID つきで見える＝前からある Onboard… のイベントと同じ）。ENABLED = false で何も送らない
Config.PLAY_TRACK = {
	ENABLED = true,
	IN_STUDIO = false, -- false = Studio では AnalyticsService を呼ばない。true は確かめるときだけ（Roblox は公開したサーバーの分しか受け取らない）
	CHECK = 2, -- 秒。今していることを見る間かく
	EARLY = 60, -- 秒。ここまでにした事を「early」、あとを「late」と分ける（PlayKept の When）
	-- この係が 1 分に送る数の目安 = RATE_BASE + RATE_PER × 人数（Roblox の上限 120 + 20 × 人数の 4 割。前からあるイベントの分を残す）。
	-- 人数が変わらない間は、どの 1 分もこの数をこえない。人数が急にへった時は、へる前の人数の分まで出ることがある
	RATE_BASE = 48,
	RATE_PER = 8,
	RATE_RESERVE = 0.3, -- PlayDo・PlayKept が使わずに残す割合（PlayAt・PlayLeave のため）
	SECONDS_MAX = 7200, -- PlayLeave の値（遊んだ秒）の上限
	-- 入ってからこの秒まで残ったら PlayAt を 1 回（{ 秒, 名前, それまでにした事 PlayKept も送るか }）。
	-- PlayKept は 1・3・5 分だけ（10 分は PlayAt で足りる・送る数をへらす）
	MARKS = {
		{ 30, "s30" },
		{ 60, "m01", true },
		{ 120, "m02" },
		{ 180, "m03", true },
		{ 300, "m05", true },
		{ 600, "m10" },
		{ 1200, "m20" },
	},
	-- 遊んだ長さの区切り（この秒より短い → 名前）
	LEN = { { 30, "a_0-30s" }, { 60, "b_30-60s" }, { 120, "c_1-2m" }, { 180, "d_2-3m" }, { 300, "e_3-5m" }, { 600, "f_5-10m" } },
	LEN_OVER = "g_10m+",
	-- 数える「した事」（この表にある英字だけ送る）
	ACTS = {
		attack = true, -- 最初の技が出た（サーバーが受けつけた技）
		tryStart = true, -- はじめての体験が始まった
		trySmash = true, -- 体験の 1 こ目のビルをこわした
		tryCombo = true, -- 体験の COMBO こ（今は 3 こ。版 977 までは 5 こ）を終えた（COMBO = 1 の設定では出ない。そのときは trySmash だけ）
		tryToGym = true, -- 体験が始まらず、かわりにジムのモンコンが着いた（そのあとガネーシャ戦が始まったかは見ない）
		building = true, -- ビルをこわした
		vehicle = true, -- 乗り物をふっとばした
		grow = true, -- 自分で「大きく」をおして、サーバーが受けつけた（大きくなり終えたかは見ない・体験でサーバーが大きくした分は入らない）
		haniwa = true, -- 大はにわ・大きな神さまをたおすのに加わった（当てた子で、たおれた時にまだいる子みんな）
		god = true, -- 神さまに勝った
		rest = true, -- 街で HP 0（ひと休み）
		match = true, -- ジムの対戦・練習を 1 回終えた（30 秒以上いて 1 回は当てた回だけ＝ランクのパワーと同じ条件）
		sparWin = true, -- スパーに勝った
		landmark = true, -- 街で名所に入った（その回ではじめて・前に来た名所でも。ランクの準備ができたあとの分だけ）
		warp = true, -- ワープを使った
		mission = true, -- ミッションを 1 つ終えた（「大きくなろう」は数えない＝体験の自動の分でもできるため）。
		-- 「ビルを 3 こ」などは体験の 5 こドカーンの途中でもできるので、tryCombo と重なる。「自分からミッションをした」とは読まない
		rankUp = true, -- ランクが上がった
		foeCome = true, -- NEXT-FOE-001: はじめての体験のあと、目の前に弱い土はにわが出た（haniwa は神さまもふくむので、この 1 体をたおした数そのものではない）
		rushStart = true, -- SMASH-RUSH-001: はじめてのドカーン・ラッシュが始まった
		rushDone = true, -- SMASH-RUSH-001: ラッシュを 1 回、終わりの点が出るまで続けた
		rushAgain = true, -- SMASH-RUSH-001: 2 回目のラッシュを始めた（RUSH-STAGE-001: ひとりでに始まった回は、自分でビル・乗り物をこわした時に付ける。待つ間にこわした分もふくむ＝「自分でもう 1 回」のまま）
		rushTeam = true, -- RUSH-TEAM-001: ほかの子と同時にラッシュ中になり、札に「みんなで ○点」が出た（1 回の入室で 1 回だけ）
		-- NAV-STORY-001: 案内のミッション（Config.NAV_GUIDE.STORY.CHAPTERS の番号）を 1 つ終えた
		st1 = true,
		st2 = true,
		st3 = true,
		st4 = true,
		st5 = true,
		st6 = true,
		st7 = true,
		st8 = true,
		st9 = true,
		-- RUSH-STAGE-001: ラッシュのステージ（番号）をクリアした
		sg1 = true,
		sg2 = true,
		sg3 = true,
		sg4 = true,
		sg5 = true,
		sg6 = true,
		sg7 = true,
		sg8 = true,
		sg9 = true,
		sg10 = true,
	},
}

-- ONBOARD-30S-001（オーナー 2026-12-12「中で」）: はじめて来た人（保存の introSeen が false）を、すぐにコーチとの練習へ入れる。
-- 出現して AUTO_DELAY 秒たったら、サーバーがその子のモンコンを着けて、リングの中（コーチの正面）へ運ぶ。
-- そのあとは今までどおり、PRACTICE_DELAY（§8-SMASH・3 秒）だれも来なければコーチと練習（S4・コーチは攻めない）。
-- 左上の「やめる」でいつでもやめられる（今までと同じボタン）。だれかがモンコンを着けている・試合中・街にいるときは何もしない。
-- 始めたら introSeen を true にして保存する（次からは自動で始めない）。false で前と同じ（自分でボタンを押す）
Config.ONBOARD = {
	ENABLED = true,
	AUTO_DELAY = 2, -- 出現してから、自動で着けるまでの秒
	PROFILE_WAIT = 8, -- 保存データが届くのを待つ長さ（秒）。届かなければ自動では始めない
	RING_SPOT_WEST = 4, -- リングの中で立たせる位置（リングの中心から西へ・studs。コーチは東に 3.5 で、こちらを向く）
	COUNTDOWN = true, -- 1 人で着けたあと、練習が始まるまでの「3・2・1」を画面に出す（すべての人・見た目だけ）
	-- 自動で着けた子が練習しているあいだ（外す・ぬける・その回の結果が出るまで）は、ほかの子はモンコンを着けられない（Codex P1）。
	-- ただし長くても PROTECT_SECONDS 秒まで。そのあとは、ふつうどおり着けて対戦に入れる（小5は 3 分は待てない・2026-12-12）
	PROTECT_SECONDS = 30,
	-- ONBOARD-FIGHT-001（2026-12-14）: 広告で来た人の 77% が 2 分以内にぬけていた（12/11〜12/14 の記録）。
	-- 打ってこないコーチとの練習ではなく、手かげんしたコーチとのほんとうのスパー（Config.SPAR.LEVEL.intro）から始める。
	-- nil にすると前と同じ練習
	SPAR_LEVEL = "intro",
	-- ONBOARD-FIGHT-001: はじめて来た人が、どこまで進んだかを Roblox の解析の「ファネル」に出す（AnalyticsService。名前や ID は送らない）
	FUNNEL = true,
	HIT_GUIDE = true, -- ONBOARD-HIT-001: はじめての人に、最初の技を出すまで技のボタンを指し示す。出したらカスタムイベント OnboardFirstAttack を 1 回
	FUNNEL_PLAYED_SECONDS = 300, -- この秒まで遊び続けたら、カスタムイベント OnboardPlayed5Min を 1 回送る（ファネルの段ではない）
	-- ONBOARD-FIRST10-001: 5 分のほかに、この秒まで遊び続けたら 1 回ずつ送るカスタムイベント（はじめての人だけ・名前や ID は送らない）。
	-- 2026-12-16 の調べ: 「エンゲージメントの高いプレイヤー」に数えられた 2 人は、外から来て 10 分以上遊んだ 2 人だけだった
	-- （5〜8 分の 9 人は数えられていない）。10 分まで遊んだ人の数を、次の手を決める物差しにする
	PLAYED_EVENTS = { { 60, "OnboardPlayed1Min" }, { 120, "OnboardPlayed2Min" }, { 600, "OnboardPlayed10Min" } },
	-- ONBOARD-LOAD-001（Ryota 2026-12-16「公開から10件ほどアクセスがありましたが、全くプレイ時間が増えません。ログを分析して10分以上のプレイが増えるようにしてください」）:
	-- 記録（12/12〜12/16・外の人 270 回）では、はじめの案内を 4 回作りかえても「30 秒以内に帰る 約 25%・1 分以内 約 53%」が動かなかった。
	-- 7 日の数でも、キャラが出た 114 人のうち最初の技を出したのは約 48 人。今までの案内は「キャラが出て AUTO_DELAY 秒」で
	-- サーバーが始めていたので、画面の読みこみ（おそいスマホでは数十秒）が終わる前に、体験の 25 秒が進んでいた。
	-- そこで、本人の画面の読みこみが終わった合図（Remotes.ClientReady・値なし）を待ってから AUTO_DELAY 秒を数える。
	-- WAIT_SECONDS 秒待っても合図が来なければ、今までどおり始める。ENABLED = false で前と同じ（キャラが出てから数える）。
	-- 解析: 合図が来た人数 EVENT と、入ってから合図までの秒 SECONDS_EVENT（合計 ÷ 人数 = 平均の秒・上限 SECONDS_MAX）。
	-- はじめての人だけ・名前や ID は送らない
	READY = {
		ENABLED = true,
		WAIT_SECONDS = 60,
		-- ONBOARD-START-001: 版 1005・1007・1020 の記録で、はじめての子 29 人のうち 3 人がジムに 25〜50 秒いたのに、体験が始まる前に帰った。
		-- 合図が来なくても、キャラが出てからこの秒で体験を始める（画面が見えた時には、もう輪のビルの前にいる）。
		-- 画面が見えるまで、お手本（SHOW_FIRST）と案内のくり返し（NUDGE）は使わずに残す。0 で前と同じ（WAIT_SECONDS まで待つ）
		START_AFTER = 12,
		EVENT = "OnboardLoaded",
		SECONDS_EVENT = "OnboardLoadSeconds",
		SECONDS_MAX = 120,
	},
	-- ONBOARD-GIANT-001（Ryota 2026-12-14「コーチと対戦はガネーシャと対戦にして、A案を進めてください」・提案 feature-ideas-2026-12-14 の A
	-- 「はじめてのドカーン」を Grok/Codex の講評どおり 1 戦目の前に出す形）: はじめての人に、ガネーシャとの 1 戦目の前に 2 つからえらんでもらう。
	--   「街で大きくなって ビルをドカーン！」= 街（ジムの扉の前の通り）へ運んで 13 倍にし、光る輪のビルを 1 発で吹っ飛ばす体験（約 20 秒）
	--   「ガネーシャと対戦」= 今までの 1 戦目（手かげんしたスパー）
	-- CHOICE_SECONDS 秒えらばなければ、ガネーシャと対戦（今までの流れ）。体験のあと「ジムでガネーシャと対戦」「このまま街を歩く」をえらぶ
	-- （AFTER_SECONDS 秒えらばなければ、そのまま街）。実寸の街（REAL1X の大きさの切りかえ）が無い place では出さない。ENABLED = false で前と同じ
	-- ONBOARD-FIRST10-001（Ryota 2026-12-16「平均が2分未満…最短で100人にリーチできる機能をリサーチし、設計・実装してください」）:
	-- 7 日の数（12/16 4:00）: はじめての 114 人のうち、ガネーシャ戦を始めた 93 人の 55% が終わる前にぬけ、5 分遊んだのは 5 人。
	-- 街の体験をえらんだ 14 人は、12 人（86%）がビルを吹っ飛ばすところまで行った。最初の技は、ほとんどの人が出している。
	-- そこで FIRST = "giant" のときは、問い（どっちで遊ぶ？）を出さずに、すぐ街の体験へ運ぶ（リングがふさがっていても始められる）。
	-- 体験は 1 こで終わらせず、COMBO こまで続ける（1 こ吹っ飛ばすたびに、次に近いビルに光る輪。体験の間は 13 倍の 25 秒を数えない）。
	-- 終わったら問い（次はどうする？）を出さず、そのまま街で左上のミッション（RETAIN-RANK-001）へつなぐ。
	-- FIRST = "choice" で前と同じ（問いを出す・1 こで終わり・終わりの問いあり）。COMBO = 1 で 1 こだけ
	GIANT = {
		ENABLED = true,
		FIRST = "giant",
		-- NEXT-GOAL-001（オーナー 2026-12-23 任務書「体験のあと『次の光るビル』へ迷わせない」）:
		-- 体験が終わったあとの目当てを「次の光るビル」1 つにする。(1) ほめる文を「次の光るビルも ドカーン！」に（前は「次は左上のミッションだ！」）
		-- (2) その子のはじめてのラッシュが終わるまで、左上のミッションの行（RankHud）と「土はにわが来た！」の知らせを出さない
		-- （土はにわは今までどおり来る。ミッションは見えない間も数える。ランクの板・ランクの帯はそのまま）。
		-- かくすのは、体験が終わってから MAX 秒まで。1 倍にもどった・街を出た・モンコンを外した時も、そこで出す。Config.RANK.CHAIN の順番は変えない。
		-- ENABLED = false で前と同じ
		NEXT_GOAL = { ENABLED = true, MAX = 90, GRACE = 3 },
		-- ONBOARD-EARLY-001（オーナー 2026-12-23 任務書「入室 → trySmash が 80% 未満なら直す」）:
		-- 行動の記録（12/23・版 753 と 764・はじめての 24 回）で、体験が始まらなかった子が 5 回あった。自動で始まる前（入って 3〜10 秒）に、
		-- 自分でジムのモンコンを着けた・街へ歩いて出た子は、体験に入れなかった。その子たちも体験へつなぐ:
		-- (1) ジムのモンコンを着けただけで、まだ練習も試合も始まっていなくて、ほかの子が着けていない時は、外して体験へ
		-- (2) もう街にいて 1 倍の時は、そのまま体験へ（街のモンコンを着けていてもよい。勝負の間・たおされて待つ間はしない）
		-- 自分で着けて外した子（やめた子）には始めない。false で前と同じ
		EARLY = true,
		EARLY_GRACE = 1.5, -- ジムのモンコンを着けてから体験へ運ぶまでの秒（この間に外せば、運ばない。練習が始まる 3 秒より短く）
		-- FIRST-COMBO-001（オーナー 2026-12-26「3時間ごとの改善ループを回し続けてください」）: 版 977 では、1 こ目をこわした 22 人のうち
		-- 5 この輪を終えたのは 13 人（59%）。とちゅうで帰った子の多くは、入って 15〜35 秒で、もう 1〜4 けんこわしていた。
		-- 輪を 5 こから 3 こにして、ラッシュ（いちばんもり上がる所）へ早くつなぐ。COMBO = 5・COUNT_ALL = false で前と同じ
		COMBO = 3,
		-- ONBOARD-RETRY-001（オーナー 2026-12-26「3時間ごとの改善ループを回し続けてください」）: 版 979 では、はじめての 26 人のうち 1 こ目をこわしたのは
		-- 19 人（73%・目安 80%）。体験そのものが始まらない子が 3 人いた（ジムの対戦になった 2 人・何も起きず 30 秒で帰った 1 人）。
		-- サーバーができたばかりで街の用意が終わっていない・立つ所が無い時は、この秒まで 1 秒ごとにやり直す。0 で前と同じ（1 回だけ）
		START_WAIT = 12,
		COUNT_ALL = true, -- 1 発で 2 けん以上こわしたら、その数だけ進める（つながったビルは数えない）
		CHOICE_SECONDS = 10,
		TRY_SECONDS = 25, -- 大きくなってから、ビルをなぐるのを待つ長さ（街のモンコンの 13 倍の上限 25 秒と同じ）
		-- ONBOARD-WAIT-001（オーナー 2026-12-22「3時間に1回、アクセス状況を確認して機能改善する改善ループを回してください」）:
		-- 行動の記録（版 738・はじめての 24 回）では、体験が始まった人の約半分が 1 こ目のビルをこわせないまま 25 秒で体験が終わり、
		-- 輪と光が消えて土はにわが出ていた（技を 1 回も出していない人・25 秒をすぎてから最初の技を出した人がいた）。
		-- 1 こ目のビルだけは、この秒まで待つ（輪・光・案内のくり返し・体験の守りはそのまま続く）。TRY_SECONDS 以下なら前と同じ
		-- のばした分（25 秒をすぎたあと）は、街のモンコンの子がほかにいない間だけ。みんなのウェーブも待たせない（属性 GiantTryLong）
		TRY_SECONDS_FIRST = 75,
		AFTER_SECONDS = 12,
		GROW_RETRY_SECONDS = 5, -- 大きくなれない（近くに街のモンコンの子がいる など）ときに、やり直す長さ。だめならジムへもどしてガネーシャ戦（Codex PR #365 P2）
		SEARCH_DIST = 900, -- 扉の前から、ねらうビルをさがす広さ（studs・13 倍の街）
		TRY_BUILDINGS = 24, -- 近い順に、この数のビルまで立つ場所をさがす
		-- ONBOARD-CROWD-001（2026-12-19 朝の確認）: 新しい広告で同じ時間に来る人がふえたら、読みこめた人のうち体験が始まる割合が 87% → 71% に下がった。
		-- 2 人目は 1 人目（街のモンコン・13 倍）のすぐそばに運ばれ、「相手の技がとどく所では大きくなれない」決まりで大きくなれず、
		-- 5 秒でジムのガネーシャ戦へもどされていた（PC の 3 人の Local Server で再現）。
		-- 立たせる所は、街のモンコンを着けたほかの子（運んでいる途中の子もふくむ）から この studs 以上はなれたビルの前にする。
		-- そういう所が無ければ、本当に大きくなれない距離（相手が 13 倍で約 110・1 倍で約 20 studs）の外まで近づける。
		-- ほかの子がいるときだけ、さがすビルを TRY_BUILDINGS_CROWD まで広げる。CROWD_GAP は「なるべく」の数字（無ければ、大きくなれる所まで近づく）。CROWD_GAP = 0 で前と同じ（よけない・予約しない・えらび直さない）
		TRY_BUILDINGS_CROWD = 60,
		CROWD_GAP = 320,
		STAND_GAP = 28, -- ビルのかべから立つ所までの studs（13 倍のジャブがとどく 42.9 より短く、体の半分 約 17 より長く）
		-- ONBOARD-AIM-001（2026-12-17 朝の確認）: 版 651 の公開後、体験が始まった約 39 人のうち、1 こ目を吹っ飛ばせたのは約 24 人（62%）。
		-- 最初の技は読みこめた人の約 83% が出している＝技は出すが、向きや距離が合わずに当たっていない人がいる。
		-- 体験の間（属性 GiantTry）だけ、建物への当たりは向きを見ず、とどく距離を REACH 倍にする（サーバーが決める・強さや乗り物は変えない）。
		-- ENABLED = false で前と同じ
		ASSIST = { ENABLED = true, REACH = 1.6 },
		-- ONBOARD-SEE-001（オーナー 2026-12-21「期限内にリーチ100を達成するPDCAを回してください」）: 体験の輪のビルを、13 倍の自分の体ごしにも
		-- 見える光（Highlight・AlwaysOnTop）でつつむ（本人の画面だけ・見た目だけ）。FILL = 光のこさ（0 = こい・1 = なし）
		SEE = { ENABLED = true, FILL = 0.35, COLOR = { 60, 220, 255 } }, -- COLOR = 光の色（水色。金色は体・輪とまぎれた）
		NUDGE_MAX = 3, -- 1 つの輪で、くり返す回数の上限（docs/SAFETY_MATRIX.md ONBOARD-SEE-001）
		NUDGE = 7, -- その輪のビルをまだこわしていない子に、同じ案内「光る輪のビルを…」をもう一度出す間かく（秒）。0 で出さない（前と同じ）
		-- FIRST-SMASH-001（オーナー 2026-12-26「3時間ごとの改善ループを回し続けてください」）: 版 979 では、体験が始まったはじめての 46 人のうち
		-- 9 人が 1 こ目をこわさずに帰り、そのうち 6 人は技を 1 回も出していなかった（入って 5〜25 秒）。何が起きるゲームかを先に見せる:
		-- 大きくなって AFTER 秒たっても技を出していない子に 1 回だけ、前の方のビルを 1 けん吹っ飛ばして見せ、SAY 秒あとに今ある案内を出す。
		-- だれの手がらにもならない（ランク・ラッシュ・記録の trySmash に数えない）。輪のビルはこわさない。ENABLED = false で前と同じ
		-- DIST = 子からの距離の上限（studs）、FRONT〜SIDE = 先にえらぶ「少し横」の向き（内積・1 がまん前。まん前は体にかくれるので、横に無い時だけ）、CLEAR = 体験中のほかの子がこれより近いビルはえらばない、RESPAWN = もどるまでの秒
		-- 技を送ってからサーバーに届くまでの間（通信のおくれ）に時刻が来ると、技とお手本が続けて起きることがある（害はない）
		SHOW_FIRST = { ENABLED = true, AFTER = 3, SAY = 1, DIST = 420, FRONT = 0.5, SIDE = 0.95, CLEAR = 200, RESPAWN = 60 },
		GROUND_DIFF = 12, -- 立つ所の地面の高さが、扉の前の地面からこれ以上ちがえば使わない（屋根や川の上に立たせない）
		TEXT = {
			title = "どっちで遊ぶ？",
			giant = "街で大きくなって\nビルをドカーン！",
			ganesha = "ガネーシャと対戦",
			auto = "%d秒たつと ガネーシャと対戦になるよ",
			target = "光る輪のビルを、パンチかキックでなぐろう！",
			smashed = "ドカーン！ 1発でふっとんだ！",
			target_n = "光る輪のビルをなぐろう！ %d/%d", -- ONBOARD-FIRST10-001: 上の帯（何こ目か）
			combo = "ドカーン！ %d/%d 次の光る輪へ！",
			combo_done = "すごい！ %dこ ドカーン！ 次は左上のミッションだ！",
			combo_done_god = "すごい！ %dこ ドカーン！ 次は 神さまと 戦おう！", -- FIRST-STEPS-001: NAV_GUIDE.STEPS と大きな神さまが有効な時はこちら
			combo_done_next = "すごい！ %dこ ドカーン！ 次の光るビルも ドカーン！", -- NEXT-GOAL-001: NEXT_GOAL.ENABLED の時はこちら
			after_title = "次はどうする？",
			to_gym = "ジムで\nガネーシャと対戦",
			walk = "このまま\n街を歩く",
			after_auto = "%d秒たつと このまま街を歩くよ",
			no_spot = "今は街に行けないので、ガネーシャと対戦しよう！",
			ring_busy = "リングはほかの子が使っているよ。少し待ってね",
		},
	},
	TEXT = {
		start = "ガネーシャと練習しよう！ やめるときは「やめる」をおしてね",
		start_spar = "ガネーシャと対戦！ 1回ふっとばしたら勝ち。やめるときは「やめる」をおしてね",
		wait = "はじめての子がガネーシャと練習中だよ。少し待ってね", -- ほかの子が着けようとしたとき
		-- ONBOARD-HIT-001（Ryota 2026-12-15「現在の広告予算内で100人を達成する機能を追加実装して」）: 広告で来た 135 人の平均が 1.7 分。
		-- はじめての人が最初の技を出すまで、技のボタンを光るふちと字で指し示す（本人の画面だけ・Config.ONBOARD.HIT_GUIDE = false で出さない）
		first_hit = "ここをおして パンチ！",
		first_hit_key = "J キーか ここをおして パンチ！",
	},
}

-- TOWN-GIANT-001（Ryota 2026-12-15「福岡市内の街に…巨人たちが徘徊して、大きくなったプレイヤーを襲って戦えるようにして。
-- 世界の人が30分以上、楽しく戦えるゲームにしてほしい」）: 実寸の街を歩き回る、オリジナルの大きなはにわ「大はにわ」。
-- ほかの作品の巨人（見た目・名前・設定）はまねない（権利と Roblox の規約。ロボ「ナカマル」と同じ考え）。九州の古墳のはにわから作った、
-- 丸いつつの体・丸い目と口の、こわくない土の人形。人の形の生き物ではない。たおれると「まいった！」で光になって土にかえる。
-- しくみ（サーバーが全部決める・クライアントから来る新しい通信はない・保存しない）:
--   ・大はにわは街の地面を歩き回り、こわせる建物をふみつぶす。街のモンコンを着けた 13 倍の子を見つけると近づいて打つ（1 倍の子・モンコンなしの子は打たない）。
--   ・打つ前に必ず合図（地面の赤い輪と頭の上の「！」・WINDUP 秒）。輪の外へ出ればよけられる。ふみつけはジャンプでもよけられる。ガードでへらせる。
--   ・子の技（今までの CombatAttack）が大はにわに当たると HP がへる。強さ = Config.SMASH.COMBAT.DAMAGE × 大きさの攻め（REAL1X.FIGHT.ATTACK・§8 の数は変えない）。
--   ・1 倍の子が足もとに FOOT_HITS 回当てると大はにわがよろける（友だちと力を合わせる役）。
--   ・ウェーブ: 全部たおすと「クリア！」で街のモンコンの子の HP が全部もどり、BREAK 秒あとに次のウェーブ（数と強さが上がる）。BOSS_EVERY 回ごとに大王。
--   ・大はにわと戦っている間は、13 倍の時間の上限（FIGHT.GIANT_SECONDS）を数えない（HOLD_SECONDS）。人どうしの戦いの決まりは変えない。
-- ENABLED = false で大はにわは出ない（前と同じ街）。実寸の街の HP の戦い（REAL1X.FIGHT）が動いているときだけ出る。距離は実寸の街の studs
Config.TOWN_GIANTS = {
	ENABLED = true,
	TICK = 0.1, -- サーバーが考える間かく（秒）
	MAX_ALIVE = 5, -- 同時に歩く大はにわの上限（スマホでも重くならない数）
	FIRST_DELAY = 20, -- 街にだれかが来てから、はじめのウェーブまで（秒）
	-- RUSH-CLEAR-001（オーナー 2026-12-23 任務書「初回ラッシュに敵の集団を割りこませない」）:
	-- はじめてのドカーン・ラッシュ（その子の 1 回目）の最中の子がいる間、はじめのウェーブ（ウェーブ 1）だけを待たせる。
	-- 行動の記録（版 748）で、ラッシュを始めた約 20 人が 15〜45 秒で帰り、終わりの点を見た子が 0 だった。体験のあと FIRST_DELAY 秒で
	-- ウェーブ 1 が始まるので、30 秒のラッシュの途中に土はにわの集団が来ていた。
	-- AFTER = ラッシュが終わってからウェーブ 1 までの秒。MAX = 待たせ始めてからの上限（秒・起点はサーバーで 1 つ。あとから来た子の分でのびない）。
	-- もう始まっているウェーブ・ウェーブ 2 からあと・敵の強さは変えない。ENABLED = false で前と同じ
	RUSH_CLEAR = { ENABLED = true, AFTER = 8, MAX = 60 },
	BREAK = 15, -- ウェーブのあいだの休み（秒）
	EMPTY_RESET = 60, -- 街にだれもいないまま、この秒たったら全部消してウェーブ 1 にもどす
	BOSS_EVERY = 5, -- この回ごとに大王のウェーブ
	COUNT_BASE = 2, -- ウェーブ 1 の数
	COUNT_STEP = 2, -- このウェーブ数ごとに 1 体ふえる（MAX_ALIVE まで）
	HP_PER_WAVE = 0.06, -- ウェーブが 1 つ進むごとに HP がこの割合ふえる
	HP_WAVE_MAX = 2.5, -- その上限（倍）
	HP_PER_PLAYER = 0.5, -- 街のモンコンの子が 1 人ふえるごとに、大王の HP がこの割合ふえる
	SPAWN_NEAR = { 320, 700 }, -- 出る所は、子からこの距離のあいだ（studs）
	SPAWN_TRIES = 40,
	KEEP_OUT = 300, -- ジムの扉の前（もどる所）からこの距離には入らない
	FAR = 1800, -- どの子からもこれより遠いまま
	FAR_SECONDS = 20, -- この秒たったら、白いけむりで子の近くへ出直す
	STEP_OVER = 25, -- これより低い物（木・屋台・さく）はまたいで歩く（studs）
	SMASH_BUILDINGS = true, -- 歩く先のこわせる建物をふみつぶす（5 分でもどる・だれの手がらにもならない）
	AGGRO = 800, -- この距離の中の、街のモンコンの 13 倍の子をねらう
	LOSE = 1300, -- ねらった子がこれより遠くへはなれたら、あきらめる
	WANDER_STEP = { 150, 420 }, -- 歩き回る 1 回の距離
	WANDER_PAUSE = { 1.5, 4 }, -- 着いてから次に歩きだすまで（秒）
	STUCK_SECONDS = 5, -- 進めないままこの秒たったら、べつの所へ歩く（ねらいをやめる）
	GIVE_UP = 8, -- あきらめてから、また同じ子をねらうまで（秒）
	HELLO = 1.2, -- ねらいを決めてから打ち始めるまで（不意打ちにしない）
	BREATHER = 2.2, -- 子に当てたあと、どの大はにわもその子をこの秒 打たない（続けて当てない）
	GUARD_RATIO = 0.3, -- ガード中に受けるダメージの割合（ふっとばない）
	KNOCK = { DIST = 60, UP = 40 }, -- 当てられた子のふっとび（studs）
	FLINCH = 0.35, -- 子の技が当たった大はにわが止まる秒
	PUSH = { jab = 0, frontKick = 10, smashKick = 26 }, -- 当たった大はにわが下がる距離（studs）
	FOOT_HITS = 3, -- 1 倍の子が足もとにこの回数を
	FOOT_WINDOW = 6, -- この秒のうちに当てると
	STAGGER = 2.5, -- 大はにわはこの秒よろける（打てない・動けない）
	STAGGER_GAP = 4, -- よろけがおわってから、この秒は足もとの当たりを数えない（ずっとよろけさせられないように）
	FOOT_DAMAGE = 0.3, -- 1 倍の子の技が大はにわにへらす HP の割合（1 倍は打たれないので、たおす役は 13 倍の子）
	FLINCH_GAP = 0.8, -- 子の技で止まったあと、この秒は止まらない（何人かで続けて当てても、ずっと止めておけないように）
	LEVEL_BAND = 30, -- 子の足と大はにわの足もとの高さの差がこれより大きい（高架・屋根の上）と、技は当たらず、ねらいつづけない（studs）
	HOLD_NEAR = 150, -- 13 倍の時間を止めるのは、ねらわれた子が、打たれるきょり ＋ これの近さ・同じ段のときだけ（studs）
	TRY_CLEAR = 600, -- はじめての「ドカーン！」の子からこの距離の建物は、大はにわがふみつぶさない（studs）
	SPACING = 1.1, -- 大はにわどうしは、体の半径の合計 × これより近づかない（重なって札が読めなくならないように）
	HEAL_ON_DOWN = 25, -- たおすたびに、手つだった子の HP がこれだけもどる
	HOLD_SECONDS = 8, -- 大はにわに当てた・ねらわれた子は、この秒のあいだ 13 倍の時間を数えない
	HINT_GAP = 90, -- 「モンコンを着けて大きくなると…」の案内を同じ子に出す間かく（秒）
	HINT_DIST = 500, -- 案内を出す近さ
	FADE = 2.2, -- たおれてから消えるまで（秒・クライアントの見た目）
	-- 種類。size = 体の倍率（1 = 高さ 70 studs＝13 倍の子と同じくらい）。speed = 歩く速さ（studs/秒・13 倍の子はもっと速いので、にげられる）
	-- punch / stomp = { 合図の秒, ダメージ（守りで割る前）, 輪の半径 }。punch は前の地面、stomp は足もと。cooldown = 次に打つまで（秒）
	KINDS = {
		clay = { name = "土はにわ", size = 1.0, hp = 160, speed = 95, wander = 45, color = { 201, 132, 84 }, trim = { 150, 88, 54 },
			punch = { 1.0, 12, 46 }, stomp = { 1.2, 15, 80 }, cooldown = { 2.2, 3.4 }, from = 1, weight = 6 },
		stone = { name = "岩はにわ", size = 1.3, hp = 320, speed = 70, wander = 35, color = { 138, 142, 148 }, trim = { 92, 104, 96 },
			punch = { 1.2, 16, 58 }, stomp = { 1.4, 20, 105 }, cooldown = { 2.8, 4.0 }, from = 2, weight = 3 },
		thunder = { name = "かみなりはにわ", size = 0.9, hp = 220, speed = 165, wander = 70, color = { 236, 196, 64 }, trim = { 120, 92, 30 },
			punch = { 0.8, 11, 42 }, stomp = { 1.0, 13, 72 }, cooldown = { 1.6, 2.6 }, from = 3, weight = 3 },
		-- NEXT-FOE-001: はじめての体験のすぐあとに 1 体だけ出る、小さくて弱い土はにわ（first = true はウェーブのくじに入らない）
		first = { name = "土はにわ", size = 0.85, hp = 60, speed = 80, wander = 40, color = { 201, 132, 84 }, trim = { 150, 88, 54 },
			punch = { 1.2, 6, 40 }, stomp = { 1.4, 8, 68 }, cooldown = { 3.0, 4.2 }, first = true },
		-- RUN-10MIN-001: ラッシュのステージ 5 のボス。その子の前に 1 体（first = true でウェーブのくじ・ウェーブの HP のふえ方に入らない）
		runboss = { name = "はにわボス", size = 1.5, hp = 360, speed = 85, wander = 40, color = { 226, 178, 70 }, trim = { 40, 70, 150 },
			punch = { 1.2, 10, 60 }, stomp = { 1.5, 14, 110 }, cooldown = { 2.6, 3.8 }, first = true },
		king = { name = "大はにわ大王", size = 1.9, hp = 900, speed = 85, wander = 40, color = { 226, 178, 70 }, trim = { 150, 40, 40 },
			punch = { 1.2, 18, 85 }, stomp = { 1.5, 24, 150 }, cooldown = { 2.4, 3.4 }, boss = true },
	},
	-- NEXT-FOE-001（Ryota 2026-12-19「プレイヤーがどのような行動でプレイが続くのかトラッキングできるようにして、機能を追加したり改善することで
	-- 1週間で達成するプランにして。」）: はじめての体験が終わったら、すぐ目の前に弱い土はにわ（KINDS.first）を 1 体だけ出す。
	-- 調べ（版 698・12/19 9 時〜21 時・行動の記録）: 30 秒まで残った 62 回 → 1 分 47 → 2 分 20 → 3 分 9。体験の 5 こは全員が 1 分までに終えていて
	-- （24 回のうち 30 秒まで 17・1 分まで 7）、13 倍のまま帰った 30 回のうち 15 回が 1〜2 分。つまり体験が終わったあとの「次の相手」が来る前に帰っている
	-- （前は、体験が終わって FIRST_DELAY 秒あとにウェーブ 1 が 320〜700 studs 先に出て、土はにわは HP 160＝ジャブ 14 発）。
	-- 出すのは OnboardService（体験が終わった時・自分で「やめる」をおした子には出さない）。打ってよい子の決まり（fightable）は大はにわと同じ。
	-- この 1 体がいる間（LIFE 秒まで）は、はじめのウェーブを待たせる（たおしたら WAVE_AFTER 秒あと）。ウェーブの数・わくには入らない。
	-- 体験で 1 こもこわせなかった子（時間切れ）にも出す（相手のほうから来るので、当てやすいかを見るため）。新しい Remote・保存なし。ENABLED = false で前と同じ
	FIRST_FOE = {
		ENABLED = true,
		DIST = { 150, 220, 300 }, -- 子の前のこの距離を、近い順に（studs。13 倍の子の高さは約 65）
		ANGLES = { 0, 30, -30, 60, -60, 100, -100, 180 }, -- 向いている方からの角度（度）を、この順に
		CLEAR = 150, -- ほかの子からこの距離より近い所には出さない
		SKIP_NEAR = 500, -- もう大はにわがこの距離の中にいたら出さない（神さまは数えない。出た時から LIFE 秒、神さまはこの子をねらわない）
		HELLO = 3, -- 出てから打ち始めるまで（秒。知らせを読む間）
		LIFE = 90, -- ウェーブを待たせるのは、はじめに出た時からこの秒まで（のびない）。この秒をすぎたら、白いけむりで消える
		MAX = 2, -- はじめての 1 体は、街ぜんたいで同時にこの数まで
		BRIDGE = 4, -- NEXT-FOE-002: 体験が終わってから 1 体が出るまで（ほめる文の 2 秒）も、この秒は神さまが手を出さない
		KEEP = 10, -- ただし、さいごに当てられてからこの秒は消えない（戦っているとちゅうで消さない）
		WAVE_AFTER = 8, -- この 1 体がいる間は、はじめのウェーブをこの秒より先へのばす
		TEXT = { come = "土はにわが来た！ パンチとキックでたおそう！" }, -- A06 で 2 行目が「う！」だけになったので短くした
	},
	BODY = { HEIGHT = 70, RADIUS = 18, REACH = 62 }, -- size 1 の体の高さ・当たりの半径・パンチがとどく前の距離（studs）
	TEXT = {
		wave = "ウェーブ %d！ 大はにわが %d体 現れた",
		boss = "ウェーブ %d！ 大はにわ大王が現れた",
		clear = "ウェーブ %d クリア！ HPが全部もどったよ",
		down = "%sをたおした！ 合計 %d体",
		hint = "モンコンを着けて大きくなると、大はにわと戦えるよ",
		stagger = "足もとに当てた！ 大はにわがよろけた",
		hud = "ウェーブ %d　残り %d体",
		hud_break = "次のウェーブまで休もう",
	},
}

-- RETAIN-RANK-001（2026-12-14・Ryota「世界中の子どもたちが1時間以上ハマって楽しめる機能を実装してください」）:
-- ドカーン・ランクとミッション。遊ぶと「パワー」がたまり、ランク（1〜MAX）が上がるたびに見た目かワープの門がふえる。
-- 左にいつもミッションが出る（はじめは決まった道・そのあとは決まった順の表。くじではない）。企画書 docs/proposals/retain_1h/。
-- パワーを足すのはサーバーの出来事だけ（RankService）。1 日の上限なし（アンカレP とは別）。休んでも減らない・連続日数なし・期限なし。
-- ほかの子のランクの数・パワー・順位は送らない（オーラとドカーンの色の見た目だけほかの子にも見える）。対戦の強さ（§8-SMASH）は変えない。
-- 保存は PlayerData の rank（版 9）。保存できない回もその回の中ではランクが上がる（保存はしない）。false で全部出ない
Config.RANK = {
	ENABLED = true,
	MAX = 50,
	-- 次のランクまでのパワー = BASE + STEP ×（いまのランク − 1）。見こみ: 2 は 1 分たらず・5 は約 6 分・10 は約 20 分・15 は約 50 分
	BASE = 50,
	STEP = 25,
	XP = {
		building = 10, -- 建物を吹っ飛ばした（さいごの 1 発の子）
		vehicle = 4, -- 乗り物を吹っ飛ばした
		god = 25, -- 街の神さまを 1 体たおした
		godsAll = 100, -- 神さま全員に勝った
		match = 20, -- ジムの試合・練習・スパーを 1 回終えた（アンカレP の 10P と同じ条件）
		sparWin = 40, -- スパーに勝った（ジム・街）
		landmark = 15, -- はじめて来た名所（保存・1 か所 1 回）
		grow = 5, -- 大きくなった（GROW_GAP 秒に 1 回まで）
		mission = 50, -- ミッションができた
	},
	GROW_GAP = 60,
	-- TRY-QUIET-001（2026-12-30）: はじめての体験の間は、名所に入ってもパワー・ミッション・お知らせを出さない（false で前と同じ）
	TRY_QUIET = true,
	LANDMARK_CHECK = 1.5, -- 名所の近くにいるかを見る間かく（秒）
	LANDMARK_PAD = 4, -- 名所の外わく（Town13LM100 の rect・1/13 の数字）を、このぶん広げた中にいたら「来た」
	WARP_GAP = 8, -- ワープの門を使える間かく（秒・1 人）
	WARP_FADE = 0.4, -- ワープの前のまっ白（秒・本人の画面）
	POP_SECONDS = 1.1, -- 「+10」の字を出している秒
	BANNER_SECONDS = 3.2, -- ランクアップの板を出している秒
	AURA_RATE = 8, -- オーラのつぶの数（1 秒）
	-- ランクで ふえる物（rank = そのランクになったとき）。kind: aura（体のまわりの光・ほかの子にも見える）/ burst（建物を吹っ飛ばしたときの色）/
	-- warp（ワープの門・lm は Town13LM100 の id）/ title（称号・本人だけ）。名前の文は TEXT.names
	REWARDS = {
		{ rank = 2, kind = "burst", id = "red", color = { 255, 80, 60 } },
		{ rank = 3, kind = "warp", id = "port", lm = "lm_bayside" },
		{ rank = 4, kind = "aura", id = "gold", color = { 255, 210, 60 } },
		{ rank = 5, kind = "title", id = "t5" },
		{ rank = 6, kind = "warp", id = "zoo", lm = "lm_zoo" },
		{ rank = 7, kind = "burst", id = "blue", color = { 70, 150, 255 } },
		{ rank = 8, kind = "aura", id = "sky", color = { 120, 210, 255 } },
		{ rank = 9, kind = "warp", id = "nishijin", lm = "lm_nishijin" },
		{ rank = 10, kind = "title", id = "t10" },
		{ rank = 11, kind = "burst", id = "green", color = { 90, 220, 110 } },
		{ rank = 12, kind = "warp", id = "aqua", lm = "lm_marineworld" },
		{ rank = 13, kind = "aura", id = "pink", color = { 255, 140, 200 } },
		{ rank = 14, kind = "title", id = "t14" },
		{ rank = 15, kind = "warp", id = "noko", lm = "lm_nokonoshima" },
		{ rank = 16, kind = "burst", id = "purple", color = { 170, 100, 255 } },
		{ rank = 17, kind = "aura", id = "green", color = { 110, 235, 140 } },
		{ rank = 18, kind = "warp", id = "abura", lm = "lm_aburayama" },
		{ rank = 19, kind = "title", id = "t19" },
		{ rank = 20, kind = "burst", id = "gold", color = { 255, 200, 40 } },
		{ rank = 22, kind = "aura", id = "rainbow", rainbow = true },
		{ rank = 24, kind = "warp", id = "shika", lm = "lm_shiomi" },
		{ rank = 26, kind = "title", id = "t26" },
		{ rank = 28, kind = "burst", id = "rainbow", rainbow = true },
		{ rank = 30, kind = "aura", id = "fire", color = { 255, 120, 30 } },
		{ rank = 33, kind = "warp", id = "genkai", lm = "lm_genkaijima" },
		{ rank = 36, kind = "title", id = "t36" },
		{ rank = 40, kind = "aura", id = "star", color = { 255, 255, 255 } },
		{ rank = 45, kind = "warp", id = "sefuri", lm = "lm_sefuri" },
		{ rank = 50, kind = "title", id = "t50" },
	},
	-- ミッション。はじめは CHAIN の順（決まった道）。CHAIN が終わったら POOL を順にくり返し、まわるたびに数をふやす（need × (1 + まわった回数 // 2)・NEED_MAX まで）。
	-- kind はサーバーが数える出来事（RankService.event）の名前だけ
	CHAIN = {
		{ kind = "grow", need = 1 },
		{ kind = "building", need = 3 },
		{ kind = "vehicle", need = 2 },
		{ kind = "landmark", need = 1 },
		{ kind = "god", need = 1 },
		{ kind = "building", need = 10 },
		{ kind = "match", need = 1 },
		{ kind = "landmark", need = 3 },
		{ kind = "sparWin", need = 1 },
		{ kind = "warp", need = 1 },
	},
	POOL = {
		{ kind = "building", need = 8 },
		{ kind = "landmark", need = 2 },
		{ kind = "vehicle", need = 5 },
		{ kind = "god", need = 2 },
		{ kind = "match", need = 1 },
		{ kind = "building", need = 12 },
		{ kind = "warp", need = 1 },
		{ kind = "sparWin", need = 1 },
		{ kind = "landmark", need = 3 },
	},
	NEED_MAX = 30,
	SLOTS = 3, -- いっしょに出すミッションの数（スマホは画面に 1 つ・板を開くと 3 つ）
	TEXT = {
		pill = "ランク %d",
		max = "ランク %d（さいこう！）",
		gain = "+%d",
		rankup = "ランクアップ！ ランク %d",
		mission_done = "ミッション クリア！ +%d",
		missions = "ミッション",
		next_line = "次のランクで：%s（ランク %d）",
		warps = "ワープの門",
		warp_locked = "%s\nランク %d で使える",
		warp_busy = "今はワープできないよ",
		warp_wait = "少し待ってね",
		warp_fight = "「やめる」をおすと ワープできるよ",
		close = "とじる",
		names = {
			burst_red = "赤のドカーン",
			burst_blue = "青のドカーン",
			burst_green = "緑のドカーン",
			burst_purple = "むらさきのドカーン",
			burst_gold = "金のドカーン",
			burst_rainbow = "にじ色のドカーン",
			aura_gold = "金のオーラ",
			aura_sky = "空色のオーラ",
			aura_pink = "もも色のオーラ",
			aura_green = "緑のオーラ",
			aura_rainbow = "にじ色のオーラ",
			aura_fire = "ほのおのオーラ",
			aura_star = "星のオーラ",
			warp_port = "港へワープ",
			warp_zoo = "動物園へワープ",
			warp_nishijin = "西新へワープ",
			warp_aqua = "水族館へワープ",
			warp_noko = "能古島へワープ",
			warp_abura = "油山へワープ",
			warp_shika = "志賀島へワープ",
			warp_genkai = "げんかい島へワープ",
			warp_sefuri = "せふり山へワープ",
			warp_gym = "ジムの前へワープ",
			warp_dazaifu = "太宰府へワープ",
			warp_mall = "モールへワープ",
			warp_ohashi = "大橋へワープ", -- STORE-GYMS-001
			warp_arae = "荒江へワープ",
			warp_kasugaCity = "春日市へワープ", -- EXPAND-AREAS-001
			warp_nakagawaCity = "那珂川市へワープ",
			warp_itoshimaCity = "糸島市へワープ",
			warp_kasuyaDistrict = "糟屋郡へワープ",
			title_t5 = "ドカーン見習い",
			title_t10 = "ビルこわし",
			title_t14 = "福岡たんけん家",
			title_t19 = "神さまハンター",
			title_t26 = "スマッシュ名人",
			title_t36 = "街のヒーロー",
			title_t50 = "福岡のレジェンド",
		},
		mission = {
			grow = "大きくなろう！",
			building = "ビルを %d けん ふっとばそう",
			vehicle = "車や電車を %d 台 ふっとばそう",
			landmark = "名所を %d か所 見つけよう",
			god = "神さまを %d 体 たおそう",
			match = "ジムで試合を %d 回しよう",
			sparWin = "ガネーシャとのスパーに勝とう",
			warp = "ワープの門を使おう",
		},
		hint = {
			grow = "街で「大きく」をおす",
			building = "「たたかう！」でパンチ・キック",
			vehicle = "「たたかう！」でパンチ・キック",
			landmark = "名前の札のある所へ行こう",
			god = "街を歩く神さまをたたこう",
			match = "ジムのリングで「たたかう！」",
			sparWin = "ジムの「ガネーシャと練習」から",
			warp = "ランクをタップしてワープ",
		},
	},
}

return Config
