-- 設計図面（ANCHORAGE 長浜・A-23 平面詳細／A-24 天井伏／03 正面立面／A-25 展開／A-10 仕上表）から起こしたジムの寸法。データだけ（ロジックなし）。
-- 正本: assets/design/gym_plan.json・Vault アンカレ・スマブラ/要件_設計/52。単位はメートル。
-- 図面座標: 原点 = 通り芯 8×E・X = 東・Y = 南。Roblox の位置 = ORIGIN + GymPlan.planVector(X, 高さ, Y)（水平は PLAN_SCALE 倍・鏡像なし）。
-- 確度: 壁・開口・リングはベクター値（±0.02m）。設備・事務所の中はラベル由来（±0.3m）で、GYM-004 で補う。
local GymPlan = {}

GymPlan.METERS_PER_STUD = 0.28

-- GYM-101（オーナー承認 2026-11-23・docs/proposals/STAGE_REDESIGN_2026-11-23.md）: 図面の水平の座標を √2 倍して、床面積を 2 倍にする。
-- 高さ（天井・扉・設備の取り付け高さ）は倍にしない。設備のプロップは人の大きさのまま置き、位置だけ倍率で広げる（リングだけ水平に拡大）。
-- 1 に戻すと図面どおりの寸法になる。データ（下の表）は図面の値のまま書き、変換は planVector だけで行う
-- GYM-105（オーナー 2026-12-01「設計図面を元に、全く同じジムを再現してください。スケールも一緒で構いません」）: 図面どおり（1 倍）に戻した
GymPlan.PLAN_SCALE = 1

-- 図面座標（m）→ ORIGIN からのずれ（studs）。水平（X・Y）だけ PLAN_SCALE 倍・高さ h は等倍
function GymPlan.planVector(X, h, Y)
	local s = GymPlan.PLAN_SCALE
	return Vector3.new(X * s, h, Y * s) / GymPlan.METERS_PER_STUD
end

GymPlan.HEIGHTS = {
	gym = 3.5, -- ジム全体（A-25 の CH=3,500）。GYM-101 の 4.5m から、GYM-105 で図面の値に戻した
	locker = 3.3, -- 更衣室（展開図）
	lockerFloor = 0.2, -- 更衣室の床は FL+200
	slab = 0.15, -- 天井スラブの見かけの厚み
	baseboard = 0.1, -- 巾木（仕上表）
	opening = 2.7, -- 扉・ガラスの高さ（正面立面図）
	interiorDoor = 2.1, -- 仕切りの扉の高さ（図面に記載なし＝仮定。展開図の扉の見かけから）
}

GymPlan.THICKNESS = {
	facade = 0.30, -- 正面の壁 Y 0.50〜0.80
	outer = 0.20, -- 外周の壁（内側の面から外へ）
	partition = 0.115, -- 仕切り（図面の 115mm）
}

-- 色。GYM-105: 形と寸法は図面、色はオーナーの写真が正（写真は光で色が変わるので、何枚かを見くらべて決めた。写真そのものは使わない）。RGB 0-255
GymPlan.COLORS = {
	wall = { 34, 178, 172 }, -- ターコイズ（写真）
	wallUpper = { 238, 234, 224 }, -- リングのまわりの壁の上の帯（写真のオフホワイト）
	door = { 214, 190, 156 }, -- 更衣室などの扉（写真の明るい木目）
	doorFrame = { 244, 242, 236 }, -- 扉の枠（写真の白）
	panel = { 44, 186, 180 }, -- 非常用進入口・脱着式パネル（壁より少し明るい）
	ceiling = { 238, 236, 228 }, -- オフホワイト（写真）
	gymFloor = { 140, 137, 124 }, -- ターポリン（写真の灰色がかったベージュ。ライトと VARIANT_TINT_LIFT で明るく見えるので、こい目の値。Studio の Edit で確認 2026-12-01）
	vinylFloor = { 190, 192, 190 }, -- 塩化ビニル繊維シート
	concrete = { 170, 170, 166 }, -- 倉庫の RC・柱・ホールの床
	frame = { 28, 28, 32 }, -- 東のガラスの壁のサッシ（黒）
	facadeFrame = { 240, 238, 232 }, -- 正面の扉とガラスの枠（写真の白）
	lockerFloor = { 178, 150, 116 }, -- 更衣室と、その前の上げ床（写真の木の板）
	baseboard = { 190, 160, 120 }, -- 木質系の巾木
}

-- GYM-102（オーナー承認 2026-11-23・実写寄りの質感）: 面ごとの材質。Roblox の PBR 材質（法線・粗さつき）は Part.Color で色をつけられるので、
-- 図面の色（上の COLORS）を保ったまま質感だけ実物に近づける。MaterialVariant は AST-MAT-001 でアップロード済みの 4 つだけを使う（新しいアップロードなし）
GymPlan.MATERIALS = {
	floor = Enum.Material.Plastic, -- ジョイントマット＋ターポリン。GYM-102（3b）で MaterialVariant GymFloorTarp（細かい織り目のシート）を重ねる。色は gymFloor のクリーム
	roomFloor = Enum.Material.Plastic, -- 更衣室・事務所の塩ビシート
	ceiling = Enum.Material.Plaster, -- 写真のオフホワイトの天井（GYM-105。Concrete だと黒っぽく見えた）
	frame = Enum.Material.Metal, -- 黒いサッシ・マリオン（金属の反射）
	columnVariant = "GymConcreteWall", -- 柱（打ち放しコンクリート）
}

-- GYM-102（3b・オーナー承認 2026-11-23「おすすめで進めて」）: 躯体のパーツに重ねる MaterialVariant（ambientCG の CC0 写真素材・assets/manifest.json）。
-- MaterialVariant の色は Part.Color で決まる（明るい灰色の写真をもとに、図面の色をつける）。BaseMaterial がパーツの Material と同じときだけ効く。
-- 上から順に、pattern（パーツ名）か material（パーツの材質）が合った最初のものを当てる
-- 写真素材を重ねると色が暗く・濃く見える（Studio で確認 2026-11-23）。図面の色に見えるよう、variant を重ねたパーツの色をこの割合だけ白へ寄せる
GymPlan.VARIANT_TINT_LIFT = 0.28
GymPlan.SHELL_VARIANTS = {
	{ pattern = "^GymFloor_", variant = "GymFloorTarp" }, -- ジムの床（Plastic）
	{ pattern = "^Ceiling_", variant = "GymPaintedWall" }, -- 天井（Plaster・塗装）
	{ material = Enum.Material.Plaster, variant = "GymPaintedWall" }, -- 壁・仕切り・正面（塗装の壁）
}

-- 設備のプロップのパーツ名 → 材質（テンプレートの材質を上書き）。色はテンプレートのまま。variant は既存の MaterialVariant
GymPlan.PROP_MATERIALS = {
	{ pattern = "^Ring_Mat$", material = Enum.Material.Fabric, variant = "GymRingCanvas" }, -- リングのキャンバス（布・3b の写真素材）
	{ pattern = "^Ring_Platform$", material = Enum.Material.Leather, variant = "GymLeather" }, -- 台座のカバー（ビニールレザー）
	{ pattern = "^Ring_Pad", material = Enum.Material.Leather, variant = "GymLeather" }, -- コーナーパッド
	{ pattern = "^Bag$", material = Enum.Material.Leather, variant = "GymLeather", color = { 34, 44, 98 }, dropSurface = true }, -- サンドバッグ（写真の紺）。dropSurface = 黒い画像（SurfaceAppearance）を、置いた物から外す（外さないと色が変わらない）
	{ pattern = "^Seat$", material = Enum.Material.Leather, variant = "GymLeather" }, -- マシンの座面
	{ pattern = "^Back$", material = Enum.Material.Leather, variant = "GymLeather" }, -- マシンの背もたれ
	{ pattern = "^Ring_Rope", material = Enum.Material.Rubber, color = { 98, 100, 78 } }, -- ロープ（写真のオリーブ色）
	{ pattern = "^Ring_Post", material = Enum.Material.Metal, variant = "GymMetalTrim" }, -- コーナーポスト（金属）
	{ pattern = "^Monitor_Screen$", material = Enum.Material.Glass }, -- 画面（つやのあるガラス）
	{ pattern = "^Monitor_Bezel$", material = Enum.Material.Plastic },
	{ pattern = "^Counter_Body$", material = Enum.Material.Plaster, color = { 246, 208, 44 } }, -- 受付カウンターの腰（写真の黄色）
	{ pattern = "^Counter_Top$", material = Enum.Material.SmoothPlastic, color = { 204, 208, 210 }, reflectance = 0.15 }, -- 天板（写真のステンレス。Metal だと黒っぽく見えた）
	{ pattern = "^Rack_", material = Enum.Material.Metal, color = { 238, 238, 234 } }, -- 西の壁の棚（写真の白い鉄の棚）
	-- GYM-104: color（RGB）・reflectance・transparency があれば、テンプレートの値を上書きする（見た目だけ）
	{ pattern = "^Base$", material = Enum.Material.Metal, color = { 196, 200, 206 } }, -- マシンの土台（明るい灰色の鉄。黒いかたまりに見えないように）
	{ pattern = "^Plate_", material = Enum.Material.Metal, color = { 62, 64, 70 } }, -- マシンの重り（濃い灰色）
	{ pattern = "^FootPlate$", material = Enum.Material.DiamondPlate, color = { 150, 154, 160 } }, -- 足をのせる板（しま鋼板）
	-- 鏡: 黒いふちと光沢だけ（くっきり映さない＝プレイヤーと見間違えない・重くしない。QUALITY_PASS 8 章の 2）
	-- Glass のままだと室内の光で真っ白に見える（Studio で確認 2026-11-25）。つやのある青みの板にする
	{ pattern = "^Mirror_Glass$", material = Enum.Material.SmoothPlastic, color = { 120, 150, 162 }, reflectance = 0.3, transparency = 0 },
	{ pattern = "^Mirror_Frame", material = Enum.Material.Metal, color = { 30, 30, 34 } },
}

-- GYM-104（docs/proposals/QUALITY_PASS_2026-11-25.md）: ジムの作り込みの部品（GymDecor が組み立てる・見た目だけ・当たりなし）。
-- 位置は図面座標（m）。小物の大きさは studs（人の大きさのまま）。図面に無い物の位置は仮置き（Play で見て調整してよい）
GymPlan.DECOR = {
	-- 壁の縦の目地（図面のパースの壁の縦線）。pitch・width・depth は実物の寸法（m）。shade = 壁の色にかける濃さ
	seam = {
		pitch = 0.9,
		width = 0.02,
		depth = 0.012,
		shade = 0.8,
		-- axis "x": X=at の面で Y が from〜to。"y": Y=at の面で X が from〜to。out = 部屋の中へ向かう向き。skip = 物の後ろになる区間
		runs = {
			-- GYM-105: 写真の壁には縦の目地がないので、出さない
		},
	},
	-- 巾木（GymShell は西と東の一部だけ）
	baseboards = {
		{ axis = "y", at = 0.80, from = 0.50, to = 5.45, out = 1 }, -- 正面の壁の内側
		{ axis = "y", at = 10.135, from = 1.15, to = 4.55, out = -1 }, -- 更衣室の仕切りの北の面（倉庫の扉と上げ床の間）
		{ axis = "y", at = 9.11, from = 5.535, to = 6.64, out = -1 }, -- 更衣室の前の壁（受付側）
	},
	-- GYM-105: 壁の上の帯（写真）。リングのまわりの西と北の壁だけ（ほかの壁は、写真で帯があるか確かめられない）。from0 は帯の下の高さ（m）
	upperBand = {
		from0 = 2.7,
		depth = 0.008, -- 「ANCHORAGE」の文字の板（1cm）より薄くして、文字を隠さない
		runs = {
			{ axis = "x", at = 0.50, from = 0.80, to = 10.135, out = 1 },
			{ axis = "y", at = 0.80, from = 0.50, to = 9.55, out = 1 },
		},
	},
	-- GYM-105: 開いたままの扉（見た目だけ・A-23 の扉の弧の向き）。hinge = ちょうつがいの X、swing = 開く向き（+1 = 南・-1 = 北）、
	-- span = 開口（仕切りの X）。base は床の高さ（更衣室は上げ床）
	doors = {
		{ hinge = 0.55, swing = -1, span = { 0.515, 1.13 }, base = 0 }, -- 倉庫
		{ hinge = 5.46, swing = 1, span = { 4.69, 5.49 }, base = GymPlan.HEIGHTS.lockerFloor }, -- 更衣室（男）
		{ hinge = 5.72, swing = 1, span = { 5.69, 6.49 }, base = GymPlan.HEIGHTS.lockerFloor }, -- 更衣室（女）
	},
	-- GYM-105: 図面の手洗い・更衣室のハンガーラックと棚・シャワー（見た目だけ）。形は GymDecor。x0〜y1 は A-23 の外形（m）・高さは仮の値
	fixtures = {
		{ kind = "basin", x0 = 8.62, x1 = 9.37, y0 = 7.23, y1 = 7.61, h = 0.85 },
		{ kind = "hanger", x0 = 1.295, x1 = 1.69, y0 = 11.22, y1 = 12.06, h = 1.7, base = GymPlan.HEIGHTS.lockerFloor },
		{ kind = "shelf", x0 = 1.89, x1 = 3.39, y0 = 11.70, y1 = 12.10, h = 0.7, base = GymPlan.HEIGHTS.lockerFloor },
		{ kind = "shelf", x0 = 7.45, x1 = 8.95, y0 = 10.25, y1 = 10.65, h = 0.7, base = GymPlan.HEIGHTS.lockerFloor },
		{ kind = "hanger", x0 = 9.08, x1 = 9.52, y0 = 10.27, y1 = 11.13, h = 1.7, base = GymPlan.HEIGHTS.lockerFloor },
		{ kind = "shower", x0 = 4.65, x1 = 5.49, y0 = 11.26, y1 = 12.08, h = 2.0, base = GymPlan.HEIGHTS.lockerFloor },
		{ kind = "shower", x0 = 9.66, x1 = 10.50, y0 = 10.28, y1 = 11.13, h = 2.0, base = GymPlan.HEIGHTS.lockerFloor },
	},
	-- GYM-105: リングのマットのふちの水色の帯（写真）。当たりなし・その内側は無地のまま。幅は m
	-- accent = 北と南の帯の両はしの黄色（写真）。accentLength は m
	matEdge = { width = 0.3, color = { 120, 196, 212 }, accent = { 240, 216, 96 }, accentLength = 0.9 },
	-- GYM-105: 受付まわり（写真）。位置と大きさは写真を見て決めた仮の値（図面にない）。stools・globes は X の一覧（m）
	reception = {
		stools = { y = 7.35, h = 0.72, xs = { 6.1, 7.0, 7.9 } },
		globes = { y = 7.92, h = 3.0, size = 0.35, xs = { 6.2, 7.1, 8.0 } },
		greenWall = { x = 8.595, y0 = 9.2, y1 = 9.9, h0 = 1.6, h1 = 2.5 }, -- 受付の東の壁（西向きの面）。奥の壁には保護者向けの看板と通報の案内があるので、かけない
	},
	-- 西壁の棚（PROPS の wall_rack と同じ位置）。length・shelfTops はモデルの値（studs）。pattern を左上から順に当てる
	rack = {
		x = 0.625,
		y = 3.65,
		length = 16.29,
		bays = 6,
		shelfTops = { 1.74, 3.0, 4.28, 5.56 },
		-- GYM-REAL-001: すね当て（shin）とパンチングミット（focus）を足した（Assets.GymKit が無ければ、どちらも今までのミットの箱）
		pattern = { "gloves", "mitt", "gloves", "shin", "empty", "gloves", "focus", "gloves", "mitt" },
		colors = { { 200, 48, 44 }, { 40, 84, 190 }, { 34, 34, 38 }, { 236, 234, 228 }, { 226, 170, 60 } }, -- 赤・青・黒・白・金
	},
	clock = { x = 1.3, y = 0.80, h = 2.95, size = 1.5 }, -- 正面の壁の内側（モニターの西・リングの北西のすみの上）。size は studs。「ANCHORAGE」の文字（X 4.0〜6.0）と重ねない
	timer = { x = 1.3, y = 0.80, h = 2.35 }, -- ラウンドタイマー（時計の下）
	-- 窓ぎわの床の明るい帯（ガラスごしの外の明るさを、うすい色の板で表す。光源は足さない）。length = 壁から部屋の中へ（m）
	sunBands = { length = 2.4, inset = 0.07, color = { 255, 250, 232 }, transparency = 0.82 },
	plants = { { 9.45, 7.0, 1.0 } }, -- {X, Y, 大きさ}。受付のそばの柱の前（主扉の東のすみには、写真のいすとロッカーを置いた）
	water = { x = 10.02, y = 7.42 }, -- 水素水サーバー（A-23: X 9.50〜10.54・Y 7.23〜7.61）
	-- ストレッチ・シャドーコーナーの床のマット（写真にはないので、GYM-105 で出さなくした）
	mats = {},
	-- GYM-105: 写真の小物（見た目だけ・当たりなし）。位置・大きさ・数は写真から決めた仮の値。扇風機の X は A-23 の「壁掛扇」のあたり。
	-- stand = 入口わきの木のいすと白いロッカー、wire = 南の鏡の前の白い棚とダンベル（保護者向けの看板・通報の案内の前には置かない）
	photo = {
		stand = {
			bench = { x0 = 8.45, x1 = 9.1, y0 = 0.85, y1 = 1.2, h = 0.42 },
			locker = { x0 = 9.18, x1 = 9.58, y0 = 1.65, y1 = 2.55, h = 1.8 },
		},
		-- GYM-105（写真 2 回目）: 受付のカウンターの上の黄色い下がり壁（A-23 の「下がり壁」）と、受付の中の黄色い天井。
		-- 下がり壁の下のはし（2.9m）は、保護者向けの看板の上のはし（3.0m）より高い位置から見ても文字をかくさない高さ
		receptionYellow = {
			color = { 246, 208, 44 },
			soffit = { x0 = 5.58, x1 = 8.595, y = 7.65, h0 = 2.9, thickness = 0.1 },
			ceiling = { x0 = 6.64, x1 = 8.595, y0 = 7.70, y1 = 10.135 },
		},
		shoe = { x0 = 6.3, x1 = 7.2, y0 = 0.82, y1 = 1.12, h = 0.9, cols = 4, rows = 3 }, -- 主扉の西の白い靴箱（写真）
		exitSign = { x = 8.7, y = 0.80, h = 2.95, width = 0.36, height = 0.14 }, -- 非常口の表示（写真）。扉の上の「街へお出かけ」の板とは重ねない
		cactus = { x = 10.35, y = 6.6, h = 1.7 }, -- 写真は受付の柱のそば。そこだと出てすぐの画面の手前に映るので、窓ぎわに置く
		wire = { x0 = 1.65, x1 = 2.35, y0 = 9.6, y1 = 9.95, h = 0.9 },
		fans = { { x = 3.72, y = 0.80, h = 2.9, out = 1 }, { x = 4.0, y = 10.135, h = 2.9, out = -1 } },
		labels = {
			{ text = "#男子\n#남자\n#men's", x = 4.56, y = 10.125, h = 1.55, width = 0.22, height = 0.34, face = "Front" },
			{ text = "#女子\n#여자\n#woman", x = 6.5175, y = 9.7, h = 1.55, width = 0.45, height = 0.45, face = "Left" },
		},
	},
	-- リングのエプロン（台座の南と東の面）の帯。文字は正面の看板と同じ（ロゴ・商標の画像は使わない）
	apron = { color = { 120, 196, 212 }, text = "ANCHORAGE", textColor = { 24, 52, 66 } }, -- 色は写真（水色）。文字は水色の上で読めるように濃くした
}

-- 店内の内側の多角形（北=正面の壁の内側の面 Y=0.80）
GymPlan.INTERIOR = { { 0.50, 0.80 }, { 9.55, 0.80 }, { 10.79, 7.60 }, { 10.79, 12.10 }, { 0.50, 12.10 } }

-- 床・天井の分割（多角形 = 長方形 + 直角三角形）。tri は直角の頂点 P と 2 辺（単位ベクトルと長さ）
GymPlan.SLAB = {
	rects = {
		{ x0 = 0.50, x1 = 9.55, y0 = 0.80, y1 = 12.10 },
		{ x0 = 9.55, x1 = 10.79, y0 = 7.60, y1 = 12.10 },
	},
	tri = { p = { 9.55, 7.60 }, a = { 0, -1 }, aLen = 6.80, b = { 1, 0 }, bLen = 1.24 },
}

-- 外周の壁。from/to は内側の面（図面座標）。outward は外向き（-X など）。slanted は斜めの壁
GymPlan.WALLS = {
	{ id = "west", kind = "box", x = { 0.30, 0.50 }, y = { 0.50, 12.30 } },
	{ id = "south", kind = "box", x = { 0.30, 10.99 }, y = { 12.10, 12.30 } },
	{ id = "eastLower", kind = "box", x = { 10.79, 10.99 }, y = { 7.60, 12.30 } },
	-- 斜めの東壁は実体の壁ではなく、床から天井までのガラスのカーテンウォール（展開図 [2]・パース）。縦のマリオン約 1.0m ピッチ・横の桟は 2.5m
	{ id = "eastSlanted", kind = "glassCurtain", from = { 9.55, 0.80 }, to = { 10.79, 7.60 }, thickness = 0.10, mullionSpacing = 1.0, transom = 2.5 },
}

-- 正面の壁（Y 0.50〜0.80）。X 区間と種類
GymPlan.FACADE = {
	y0 = 0.50,
	y1 = 0.80,
	xMin = 0.30,
	xMax = 9.75,
	-- 2026-11-23 図面（A-23 平面詳細図・03 正面立面図）と照らし合わせて直した。以前は立面図（ホール側から見た図＝左が東）の左右を
	-- 逆に読んでいて、主扉とガラスが西（リングの前）にあった。正しくは主扉（▼）とガラスは東（サンドバッグの前）、リングの前は壁と非常用パネル
	walls = { { 0.30, 0.64 }, { 1.64, 3.98 }, { 4.97, 5.45 }, { 8.30, 9.75 } }, -- セージの壁（全高）
	panels = { { 0.64, 1.64 }, { 3.98, 4.97 } }, -- 非常用進入口（脱着式パネル・全高）
	glass = { { 7.31, 8.30 }, { 6.33, 7.31 }, { 5.45, 6.33 } }, -- 主扉 1（東の端）＋ 固定ガラス 2（高さ 2.7）
	frames = { 5.45, 6.33, 7.31, 8.30 }, -- 黒いサッシの縦材の X
	lintel = { 5.45, 8.30 }, -- ガラスの上の壁
	sign = { x = { 4.0, 6.0 }, h = { 2.85, 3.35 } }, -- 「ANCHORAGE」の文字（立面図: 店舗正面のほぼ中央・扉の上の帯）
}

-- 仕切り。axis = "x" のとき X=at の壁（Y が from〜to）、"y" のとき Y=at の壁（X が from〜to）。doors は開口 {a, b}
GymPlan.PARTITIONS = {
	-- GYM-105（2026-12-01）: A-23 を拡大して測り直した（at = 壁の中心）。以前は、更衣室の前の上げ床の線（赤い線）を壁と読み、
	-- 柱を通り芯 D に置くなど、図面とちがう所があった。更衣室の東の壁は、寸法の合計
	-- 690+115+2392.5+1842.5+115+885+115+2890+115+870 = 10,030 から、内側の面が X 10.52
	{ id = "lockerNorth", axis = "y", at = 10.1925, from = 0.50, to = 10.79, doors = { { 0.515, 1.13 }, { 4.69, 5.49 }, { 5.69, 6.49 } }, height = "gym" }, -- 倉庫の扉は図面の幅（0.62m ＝ 2.2 studs。せまいので Play で確かめる）
	{ id = "storageMen", axis = "x", at = 1.2375, from = 10.25, to = 12.10, doors = {}, height = "gym" },
	{ id = "menWomen", axis = "x", at = 5.5875, from = 10.25, to = 12.10, doors = {}, height = "locker" },
	{ id = "menShower", axis = "y", at = 11.1725, from = 3.685, to = 5.53, doors = {}, height = "locker" }, -- 脱衣・シャワーの前の壁
	{ id = "womenScreen", axis = "x", at = 6.585, from = 10.25, to = 11.24, doors = {}, height = "locker" }, -- 女子の入口の目かくし
	{ id = "womenShower", axis = "x", at = 9.5875, from = 10.25, to = 11.30, doors = {}, height = "locker" },
	{ id = "lockerEast", axis = "x", at = 10.655, from = 10.25, to = 12.10, doors = {}, height = "locker", thickness = 0.27 }, -- 内側の面 X 10.52
	{ id = "alcoveNorth", axis = "y", at = 9.1675, from = 5.535, to = 6.64, doors = {}, height = "gym" }, -- 更衣室の前の壁（受付との間）
	{ id = "alcoveEast", axis = "x", at = 6.585, from = 9.11, to = 10.135, doors = {}, height = "gym" },
	{ id = "officeEast", axis = "x", at = 8.6525, from = 7.61, to = 10.135, doors = { { 8.43, 9.14 } }, height = "gym" }, -- 引き戸の開口
	{ id = "columnEast", axis = "x", at = 9.3175, from = 7.61, to = 8.39, doors = {}, height = "gym" }, -- 柱を囲む壁
	{ id = "columnSouth", axis = "y", at = 8.3325, from = 8.71, to = 9.26, doors = {}, height = "gym" },
	{ id = "officeNorth", axis = "y", at = 7.6675, from = 8.71, to = 10.79, doors = {}, height = "gym" },
}

-- 部屋（床の仕上げ・天井高）
GymPlan.ROOMS = {
	lockerMen = { x0 = 1.295, x1 = 5.5875, y0 = 10.25, y1 = 12.10, floor = "lockerFloor", wood = true, raise = true },
	lockerWomen = { x0 = 5.5875, x1 = 10.52, y0 = 10.25, y1 = 12.10, floor = "lockerFloor", wood = true, raise = true },
	storage = { x0 = 0.50, x1 = 1.18, y0 = 10.25, y1 = 12.10, floor = "concrete", raise = false },
	alcove = { x0 = 4.55, x1 = 6.5275, y0 = 9.225, y1 = 10.25, floor = "lockerFloor", wood = true, raise = true }, -- 更衣室の前の上げ床（A-23 の赤い線・FL+200）
	office = { x0 = 6.64, x1 = 8.595, y0 = 7.72, y1 = 10.135, floor = "vinylFloor", raise = false }, -- 受付の中
	-- 奥の事務所の上げ床は +0.2m（A-23・A-25 による。仕上表 A-10 の ±0 とは合わないが、オーナーが 2026-12-02 に実際の高さは +20cm と確認）
	officeBack = { x0 = 8.71, x1 = 10.79, y0 = 8.39, y1 = 10.135, floor = "vinylFloor", raise = true },
	officeBackNorth = { x0 = 9.375, x1 = 10.79, y0 = 7.725, y1 = 8.39, floor = "vinylFloor", raise = true },
}

-- 店内の柱（0.5m 角）。A-23 では通り芯 D から 0.5m 南（GYM-105 で直した。以前は (9.0, 7.5)）
GymPlan.COLUMNS = { { 9.0, 8.0 } }

-- 設備の配置（GYM-004）。prop = ReplicatedStorage.Assets.GymProps の名前（assets/studio/build_gym_props.luau）。
-- x, y = 図面座標（m）。h = 取り付け高さ（m・既定 0）。yaw = 度。上から見て、プロップの東向きの軸が南へ回る向きを正とする。
-- solid = true のとき当たりあり（箱形のメッシュ。見た目と同じ形）。confidence: vector（図面）／elevation（展開図）／label（ラベル由来 ±0.3m）
GymPlan.PROPS = {
	-- GYM-105: モデル（約 6.36m 角）を図面の 4.5m 角にちぢめる（水平だけ）。この下の行の右は、前の倍率のときの説明
	{ prop = "ring", x = 3.06, y = 3.65, scaleXZ = 1 / math.sqrt(2), confidence = "vector" }, -- v2 のモデルはゲーム内の最終の大きさ（約 6.36m 角）で作ってある（伸ばさない） -- scaleXZ: true なら水平に PLAN_SCALE 倍（4.5m → 約 6.4m 角）。数ならその倍率
	-- サンドバッグ: 図面の円 4 つ。2 本ずつが 1 つの H 形フレーム（向きはバッグ同士を結ぶ線＝東から南へ約 20°）
	-- scaleXZ = 1.3: 梁を長くして柱を外へ（柱は中心から 1.25m → 約 1.62m）。図面のバッグの間隔（1.9m＝中心から 0.95m）だと、
	-- もとのフレームでは柱とバッグのすき間が 4cm しかなく、揺れると柱にめり込む。柱とバッグのすき間を約 0.4m にする
	-- 2026-11-23 図面（A-23）と照らし合わせて直した: フレームは 2 台で、どちらも南北（斜めのガラス壁とほぼ平行・東から南へ 79.4°）。
	-- 西の列（バッグ 1・3）と東の列（バッグ 2・4）を 1 台ずつが吊るす。柱（図面の H 印）は列の両端で、柱から柱まで 3.63m・
	-- 柱と手前のバッグの間は 0.87m。以前は東西向きで（バッグ 1・2）（3・4）の組にしていた（図面と違う）。
	-- テンプレートの柱の間は 2.50m。scaleXZ = 3.63 × √2（部屋の倍率）÷ 2.50 ≒ 2.05
	-- v2 のモデル（2026-11-23）は柱の間 3.63 × √2 m で作ってあるので、伸ばさない
	{ prop = "sandbag_frame", x = 6.945, y = 3.905, yaw = 79.4, scaleXZ = 1 / math.sqrt(2), confidence = "vector" }, -- GYM-105: モデル（3.63 × √2 m）を図面の 3.63m に
	{ prop = "sandbag_frame", x = 8.70, y = 4.54, yaw = 79.4, scaleXZ = 1 / math.sqrt(2), confidence = "vector" },
	-- バッグは図面の丸の位置（部屋と同じ倍率で広がる）。フレームも同じ倍率で伸ばすので、柱とは重ならない
	{ prop = "sandbag", x = 6.76, y = 2.97, confidence = "vector" },
	{ prop = "sandbag", x = 8.51, y = 3.60, confidence = "vector" },
	{ prop = "sandbag", x = 7.11, y = 4.83, confidence = "vector" },
	{ prop = "sandbag", x = 8.86, y = 5.48, confidence = "vector" },
	-- 西壁の鉄の棚（リングの真後ろ・壁に接する）
	{ prop = "wall_rack", x = 0.625, y = 3.65, confidence = "elevation" },
	-- 鏡: 西壁（Y 5.7〜9.75）と、ストレッチの南の仕切り（Y=10.19 の面）
	{ prop = "mirror_panel", x = 0.52, y = 6.45, confidence = "elevation" },
	{ prop = "mirror_panel", x = 0.52, y = 7.45, confidence = "elevation" },
	{ prop = "mirror_panel", x = 0.52, y = 8.45, confidence = "elevation" },
	{ prop = "mirror_panel", x = 0.52, y = 9.45, confidence = "elevation" },
	{ prop = "mirror_panel", x = 1.93, y = 10.11, yaw = 90, confidence = "vector" }, -- A-23: X 1.43〜4.43
	{ prop = "mirror_panel", x = 2.93, y = 10.11, yaw = 90, confidence = "vector" },
	{ prop = "mirror_panel", x = 3.93, y = 10.11, yaw = 90, confidence = "vector" },
	-- モニター（正面の壁の内側＝画面は南向き yaw 0・ストレッチの仕切りの北向きの面＝画面は北向き yaw 180）
	{ prop = "monitor", x = 2.90, y = 0.83, h = 2.57, confidence = "vector" }, -- A-23: 正面の壁（X 1.64〜3.98）の内側・リングの北（2026-11-23 に図面の位置へ戻した。6.14 は正面の左右を逆に読んだときの値）
	{ prop = "monitor", x = 2.89, y = 10.06, h = 2.46, yaw = 180, confidence = "label" }, -- 鏡 2 枚の間（画面は北向き＝部屋の中）
	-- マシン（レッグプレス）: 図面の外形 X 1.15〜2.85・Y 6.68〜7.53 に合わせ、長辺を東西に
	{ prop = "leg_press", x = 2.0, y = 7.105, yaw = 90, solid = true, confidence = "vector" },
	-- 受付カウンター（長辺を東西に）
	{ prop = "reception_counter", x = 7.10, y = 7.92, scaleXZ = 1.5, solid = true, confidence = "vector" }, -- A-23: X 5.58〜8.63・Y 7.72〜8.12（長さ約 3.05m）。テンプレートは 2.0m なので 1.5 倍に伸ばす（2026-11-23）
	-- ロッカー: 男子（倉庫との仕切り X=1.31 の東側）・女子（北の仕切り Y=10.25 の南側）
	{ prop = "locker_block", x = 1.52, y = 10.70, h = GymPlan.HEIGHTS.lockerFloor, solid = true, confidence = "label" },
	{ prop = "locker_block", x = 6.87, y = 10.70, h = GymPlan.HEIGHTS.lockerFloor, solid = true, confidence = "vector" }, -- 女子（目かくしの壁の東側）。ほかは図面のハンガーラックと棚（DECOR.fixtures）
	-- ベンチ
	{ prop = "bench", x = 2.93, y = 10.48, h = GymPlan.HEIGHTS.lockerFloor, yaw = 90, solid = true, confidence = "label" }, -- 図面の位置 (2.95,10.52) から 0.3m ほど壁寄せ（ロッカー列の通路をふさがないため）
	{ prop = "bench", x = 8.19, y = 11.87, h = GymPlan.HEIGHTS.lockerFloor, yaw = 90, solid = true, confidence = "label" },
}

-- 照明（GYM-003・天井伏図 A-24）。レールは図面どおりの格子（ジム本体 縦 5 本・横 2 本・ストレッチの上・更衣室の上）。
-- 実物のスポットは約 40 個（このデータでは約 50 の見た目）だが、Roblox では見た目（発光する小さな円柱）にして、実光源は 8 灯だけ（影つきは 3 灯まで）。モバイル配慮
GymPlan.LIGHTING = {
	color = { 255, 244, 226 },
	railColor = { 240, 240, 236 }, -- 写真の白いレール
	railDrop = 0.02, -- 天井から下がる（レールの中心の高さ = 天井 - drop）。FIX-NATURAL-001: 0.04 → 0.02（レールの厚み 0.04 の半分。天井にくっつける・前は 2cm 浮いていた）
	spotSpacing = 1.7, -- FIX-NATURAL-001: 1.2 → 1.7（オーナー 2026-12-04「照明が多かったり」。スポットの数を 3 割ほど減らす。実物の約 40 個より少し少なめ）
	-- レール: 始点・終点（図面座標 m）と天井高の種類（"gym" / "locker"）
	rails = {
		{ x0 = 1.83, y0 = 1.50, x1 = 1.83, y1 = 6.91, ceiling = "gym" },
		{ x0 = 3.56, y0 = 1.50, x1 = 3.56, y1 = 6.91, ceiling = "gym" },
		{ x0 = 5.38, y0 = 1.50, x1 = 5.38, y1 = 6.91, ceiling = "gym" },
		{ x0 = 7.24, y0 = 1.50, x1 = 7.24, y1 = 6.91, ceiling = "gym" },
		{ x0 = 9.02, y0 = 1.50, x1 = 9.02, y1 = 6.91, ceiling = "gym" },
		{ x0 = 1.83, y0 = 1.50, x1 = 9.02, y1 = 1.50, ceiling = "gym" },
		{ x0 = 1.83, y0 = 6.91, x1 = 9.02, y1 = 6.91, ceiling = "gym" },
		{ x0 = 0.71, y0 = 8.69, x1 = 10.00, y1 = 8.69, ceiling = "gym" },
		{ x0 = 0.80, y0 = 11.63, x1 = 1.31, y1 = 11.63, ceiling = "gym" }, -- 倉庫（天井 3.5m）
		{ x0 = 1.31, y0 = 11.63, x1 = 9.90, y1 = 11.63, ceiling = "locker" }, -- 更衣室（天井 3.3m）
	},
	-- 実光源（SpotLight・真下向き）。shadows は影つき（3 灯まで）
	lights = {
		{ x = 3.06, y = 3.65, ceiling = "gym", shadows = true }, -- リング
		{ x = 7.20, y = 3.20, ceiling = "gym", shadows = true }, -- サンドバッグ
		{ x = 7.60, y = 5.20, ceiling = "gym" },
		{ x = 2.90, y = 7.30, ceiling = "gym", shadows = true }, -- マシン
		{ x = 2.90, y = 9.20, ceiling = "gym" }, -- ストレッチ・シャドー
		{ x = 7.40, y = 8.40, ceiling = "gym" }, -- 受付・事務所
		{ x = 3.40, y = 11.20, ceiling = "locker" }, -- 更衣室（男）
		{ x = 8.20, y = 11.20, ceiling = "locker" }, -- 更衣室（女）
	},
	range = 28, -- studs
	angle = 120,
	brightness = 0.65, -- GYM-105: 1.35 → 0.65（部屋がせまく天井が低くなり、光が重なって床が白く飛んだ。Edit で、主な光の値を昼の Play に合わせて確認 2026-12-01）。前の説明: 2.2 だと床が白飛びして目が痛い（GYM-005 の Play で確認）。GYM-104: 1.6 → 1.35（床がまだ白く飛ぶ・人と床の明るさの差をつける。Studio の Edit で確認 2026-11-25）
}

-- 当たりありにするパーツ名（solid = true のプロップの中の箱形のメッシュ）。ほかは見た目だけ
GymPlan.SOLID_PARTS = { "^Locker_", "^Bench_Top$", "^Counter_Body$", "^Base$", "^Seat$", "^Back$" }
-- 当たりありにするパーツ名（プロップに関わらず）: リングの台座とマット・フレームの柱
GymPlan.ALWAYS_SOLID_PARTS = { "^Ring_Platform$", "^Ring_Mat$", "^Frame_Post_" }

-- ホール側（正面の外）の床の目安（モールの共用部）。ST-B（M2）の背景
GymPlan.HALL_STRIP = { x0 = -1.73, x1 = 9.40, y0 = -3.00, y1 = 0.50 } -- 長方形の目安。図面のホールの東端は斜め（y=-3.0 で x≈5.6）なので東側は斜めのガラス壁の外にはみ出す。外からは届かない。ST-B で斜めに切る

-- GYM-005（子どもが楽しいことを軸に決めた）: 出現場所はリングの南の広い床。出てすぐ正面（北）にリングが見え、
-- 近くにモンコン台がある。主扉の内側（北の壁とリングの間 0.6m）に出すと、目の前がリングの台座で動けないので使わない
GymPlan.SPAWN = { 4.6, 7.3 } -- 向きは北（-Y）＝リングの方。SpawnLocation の既定の向き（-Z）のまま
GymPlan.SPAWN_SIZE_M = 1.1 -- スポーンの板（一辺）
GymPlan.RING_CENTER = { 3.06, 3.65 } -- リング中心（FightReady の範囲・ふっとび判定の基準）
GymPlan.STAND = { 3.9, 6.4 } -- モンコン台（リングの南の角・出現場所の左前）。仮置き（図面にない）
-- 観戦席（P1-SMASH-003）。リングが見える南東の空き床（ロッカー・事務所・出現場所・モンコン台と重ならない）。仮置き（図面にない）
GymPlan.SPECTATOR = { 3.4, 9.4 } -- GYM-105: (3.7, 8.9) から移した（出てすぐのカメラと自分の間にあり、スマホで「観戦席」の文字が緑のボタンにかかった）。南の鏡（Y 10.11）・更衣室の前の上げ床（X 4.55〜）・出現場所（4.6,7.3）・モンコン台（3.9,6.4）と重ならない

return GymPlan
