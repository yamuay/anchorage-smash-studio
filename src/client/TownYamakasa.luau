-- TOWN-013: 博多の町を駆け巡る舁き山（かきやま）。博多祇園山笠の「追い山」の形をまねる（クライアントだけ・通信なし・当たりなし）。
-- 道すじと時刻表は src/shared/TownYamakasaLayout.json（scripts/gen-town-yamakasa.py が作り、建物・木・車の道とぶつからないことを確かめる）。
-- TOWN-021: 1/13 の新しい街（Town13Layout.ENABLED = true）では Town13YamakasaLayout.json（scripts/gen-town13-yamakasa.py）。形は同じ。
-- 街の基準点は TownTraffic と同じ Workspace の属性 TrafficOrigin。位置は Workspace:GetServerTimeNow() で決まる（だれの画面でもだいたい同じ）。
--
-- 1 つの山の行列（山笠ナビ「舁き棒」「山笠台」「後押し」「先走り」「勢い水」「役割を示すたすき」などで調べた形）:
--   舁き棒 6 本（左右 3 本ずつ・外から一番棒・二番棒・三番棒。一番棒は少し高い）。棒鼻に金の口金
--   台上がり: 台の上の表（前）と見送り（うしろ）に 3 人ずつ。赤い「鉄砲」（指揮の棒）をふって舁き手をはげます
--   鼻取り: 表と見送りの左右の棒鼻に 1 人ずつ（4 人）。山の向きを決める
--   舁き手: 6 本の棒を肩でかつぐ（20 人）。後押し: 見送りのうしろから押す（2 列・6 人）
--   先走り: 山の前を走る子ども 2 人。ふり返って招き板をふり、山を呼びこむ
--   勢い水: コースのわきの水係が、山が来ると水をかける（腰より下か、上へふりまく。水平にはかけない）
--   清道旗: お祭りの神社の東。山はこのまわりを回る（櫛田入りふう）
-- 着るもの: 水法被（山ごとの色）と締め込み（白か紺）。法被で上半身をおおう（小学生向けに品よく）。実在の流の名前・柄は使わない。
-- 重さ: 山 1 つ 190 部品ほど × 2。カメラが博多から遠いとかくして動かさない。1 秒に RATE 回だけまとめて動かす（BulkMoveTo）。
-- TOWN-028: 1/13 の新しい街（Town13Layout.ENABLED = true）で、ReplicatedStorage.Assets.Town13 に舁き山のメッシュ（t13h_kakiyama と、
-- 山ごとの色の t13h_kakiyama_Paint。assets/blender/town13_yamakasa_kit.py）があれば、舁き棒・山台・山（人形）の部品の代わりにメッシュを使う。
-- 人（舁き手・台上がり・鼻取り・後押し・先走り・水係）・清道旗・かけ声・動き・止まる判定は変えない。無いときと false のときは今のまま。
-- YAMAKASA-SWAP（オーナー 2026-12-04「舁き手が表や見送りから変わる様子も入れて」「表と見送りが分かるように棒を見えるようにして」）:
--   舁き棒 6 本はメッシュの有無にかかわらずコードの部品で長さ 4.8（本物 約 5.5 m）にし、こい木の色と 12 の鼻環で表と見送りへはっきり出す。
--   舁き手は本物と同じ 28 の場所（山笠ナビ「舁き手」: 6 本の棒の表と見送りに 2 人ずつ = 24・きゅうり舁き 4）。
--   走りながら交代する（山笠ナビ「舁き手」「棒に付く」・古ノ一「山廻り」・ameblo の追い山の見物記）:
--     1) 次の舁き手が山のわきを走ってきて、片手を挙げて「入るよ」と合図する
--     2) 棒についている舁き手の後ろから肩をたたく（表の三番棒の台下だけは前から入る）
--     3) たたかれた人はすぐ棒をはなれ、表は前か横へ、見送りは横へぬけて、山のうしろへ下がっていく
--     4) 次の人が肩を入れる（舁き縄をかけた手を棒へ）。一番棒は入りやすいので交代が多い
--     5) ときどき入る人がおくれて棒があく → その側の台上がりが鉄砲で棒をたたき「付け！付け！」と呼ぶ
--   後押しも順々に入れかわる（前の列の 1 人が横へぬけ、うしろの列の人が前へ、新しい人がうしろの列へ）。
--   交代を待つ人は山のまわりを並走しない（古ノ一「山の周りに無意味に並走」は危ない）→ 入る直前に、外の道すじ（はば 1.33）だけを走る。
--   子ども向け: ころぶ・ぶつかる・下じきの表現はしない。人と人は当たりなし。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local TownScale = require(Shared.TownScale) -- TOWN-REAL1X-001

local ClientState = require(script.Parent.ClientState)

local T = Config.FUKUOKA_TOWN
local YR = T and T.YAMAKASA_RUN

local TownYamakasa = {}

local Layout = nil
local folder: Folder? = nil
local origin: Vector3? = nil
local line = nil -- コースの折れ線（Roblox の座標）
local yamas = {}
local stations = {}
local allParts: { BasePart } = {}
local allCFrames: { CFrame } = {}
local waitTime = 0 -- 前に人がいて止まっていた時間の合計（自分の画面の中だけ）
local blocked = false
local centerXZ = Vector3.zero
local kakiKit: BasePart? = nil -- TOWN-028: 新しい街の舁き山のメッシュ（無ければ nil = 今の部品）
local kakiPaint: BasePart? = nil
local ballKit: BasePart? = nil -- TOWN-028（重さ）: 新しい街の軽い玉 t13_ball（直径 1・80 三角形）。無ければ nil = Roblox の Ball の Part（約 430 三角形）

local GROUND_Y = 0.06
local SKIN = Color3.fromRGB(232, 190, 150)
local WOOD_BAR = Color3.fromRGB(176, 122, 70) -- YAMAKASA-SWAP: 杉の棒を、こい木の色に（前は人のはだの色に近くて棒が見えなかった）
local ROPE = Color3.fromRGB(200, 170, 110) -- 鼻縄（わら・麻）
local WOOD_DAI = Color3.fromRGB(140, 96, 60)
local BRASS = Color3.fromRGB(214, 170, 70)
local TEPPO = Color3.fromRGB(214, 36, 40)
local BOARD = Color3.fromRGB(214, 180, 128)
local STRIDE = 0.55 -- 1 歩（studs）
local BALL = Enum.PartType.Ball
local CYL = Enum.PartType.Cylinder

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- TOWN-REAL1X-001: 山笠の動きは 1/13 の数字のまま計算し、部品を置くときだけ街の原点を中心に S 倍の位置・大きさにする
local TS = TownScale.S
local function toWorldCF(cf: CFrame): CFrame
	if TS == 1 then
		return cf
	end
	local o = origin :: Vector3
	return cf.Rotation + (o + (cf.Position - o) * TS)
end
local function toMini(v: Vector3): Vector3
	if TS == 1 then
		return v
	end
	local o = origin :: Vector3
	return o + (v - o) / TS
end

local function W(x: number, y: number, z: number): Vector3
	local o = origin :: Vector3
	return Vector3.new(o.X + x, o.Y + y, o.Z - z)
end

local function newPart(size: Vector3, color: Color3, shape: Enum.PartType?, mat: Enum.Material?): BasePart
	local ball = ballKit
	if shape == BALL and ball then
		-- TOWN-028（重さ）: 玉は軽いメッシュの写しにする（大きさ・色・材質・当たりなし・影なしは同じ）
		local m = ball:Clone()
		for _, c in ipairs(m:GetChildren()) do
			c:Destroy() -- 画像（SurfaceAppearance）などは付けない
		end
		m.Anchored = true
		m.CanCollide = false
		m.CanQuery = false
		m.CanTouch = false
		m.CastShadow = false
		m.Locked = true
		m.Transparency = 0
		m.Material = mat or Enum.Material.SmoothPlastic
		m.Color = color
		m.Size = size * TS
		m.CFrame = CFrame.new(0, -500, 0)
		m.Parent = folder
		return m
	end
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Locked = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Color = color
	p.Size = size * TS
	if shape then
		p.Shape = shape
	end
	p.CFrame = CFrame.new(0, -500, 0)
	p.Parent = folder
	return p
end

-- ---- 人 1 人（足もとが原点・-Z が前）------------------------------------------------------------------------------
-- kind: "run"（走る）/ "sit"（台の上にすわる）/ "stand"（立つ・水係）。o.legs = 2 で足を 2 本（前を走る人）
-- 返す fig: { root = 山の中の位置, parts = { { part, local, swing } }, phase, lean, kind }
local function makeFigure(team, root: CFrame, kind: string, o)
	o = o or {}
	local s = o.scale or 1
	local fig = { root = root, parts = {}, phase = o.phase or 0, lean = o.lean or 0, kind = kind, scale = s }
	local function add(size: Vector3, local_: CFrame, color: Color3, shape: Enum.PartType?, swing: number?)
		local p = newPart(size * s, color, shape)
		table.insert(fig.parts, { p, CFrame.new(local_.Position * s) * local_.Rotation, swing or 0 })
		return p
	end
	local happi, shime = rgb(team.happi), rgb(team.shime)
	if kind == "sit" then
		-- すわった足（前へのびる）。腰は台の上
		add(Vector3.new(0.34, 0.16, 0.46), CFrame.new(0, 0.6, -0.2), SKIN)
	elseif o.legs == 2 then
		add(Vector3.new(0.15, 0.6, 0.17), CFrame.new(-0.09, 0.3, 0), SKIN, nil, 1) -- 足（ひざから下までまっすぐ・ふる）
		add(Vector3.new(0.15, 0.6, 0.17), CFrame.new(0.09, 0.3, 0), SKIN, nil, -1)
	else
		add(Vector3.new(0.34, 0.6, 0.17), CFrame.new(0, 0.3, 0), SKIN, nil, 0.5)
	end
	add(Vector3.new(0.38, 0.14, 0.22), CFrame.new(0, 0.66, 0), shime) -- 締め込み
	add(Vector3.new(0.42, 0.48, 0.25), CFrame.new(0, 0.96, 0), happi) -- 水法被（腰の上まで）
	fig.head = add(Vector3.new(0.3, 0.3, 0.3), CFrame.new(0, 1.35, 0), SKIN, BALL)
	if o.tenugui then
		-- 手ぬぐい（はちまき）。頭の玉より少し大きい円柱を、頭のまん中の高さに横向きに置く＝頭のまわりの輪に見える
		add(Vector3.new(0.06, 0.315, 0.315), CFrame.new(0, 1.37, 0) * CFrame.Angles(0, 0, math.pi / 2), rgb(o.tenugui), CYL)
	end
	if o.arm then
		-- YAMAKASA-SWAP: 右うで（肩を中心に前へ回す。fig.armA = 0 は下・1.5 は前・2.2 は棒をにぎる・3.0 は上＝合図）
		fig.armA = o.arm
		fig.armTo = o.arm
		add(Vector3.new(0.1, 0.42, 0.1), CFrame.new(0.26, 0.96, 0), happi)
		fig.parts[#fig.parts][3] = "arm"
	end
	if o.teppo then
		-- 鉄砲（赤い指揮の棒）。右の肩から上へ。ふる（swing = "wave"）
		fig.teppo = add(Vector3.new(0.07, 0.75, 0.07), CFrame.new(0.27, 1.5, 0), TEPPO)
		fig.parts[#fig.parts][3] = "wave"
	end
	if o.board then
		-- 招き板（先走りの子どもが両手で持って前後にふる）
		add(Vector3.new(0.36, 0.42, 0.05), CFrame.new(0, 1.55, -0.22), BOARD)
		fig.parts[#fig.parts][3] = "board"
	end
	if o.bucket then
		fig.bucket = add(Vector3.new(0.26, 0.26, 0.26), CFrame.new(0.1, 0.95, -0.3) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(150, 110, 70), CYL)
		fig.parts[#fig.parts][3] = "bucket"
	end
	return fig
end

-- ---- 山 1 つ ------------------------------------------------------------------------------------------------------
local BAR_X = { 1.0, 0.65, 0.3 } -- 一番棒・二番棒・三番棒（左右）
local BAR_Y = 1.2
local BAR_LEN = 4.8 -- YAMAKASA-SWAP: 本物の舁き棒 約 5.5 m（山笠ナビ「舁き棒」）。人の高さ 1.5 = 約 1.7 m なので 4.8 studs
local BAR_DIA = 0.15 -- メッシュの棒（0.12）より少し太くして上にかぶせる
local LANE = 1.33 -- 交代で出入りする人が走る外の道すじ（行列のはば RIG.half 1.55 の中・gen-town13-yamakasa.py が確かめる）
local Z_HANA, Z_DAI, Z_KYURI = 1.95, 1.0, 0.3 -- 棒鼻・台下・きゅうり（一番棒のまん中・山の足と足のあいだ）の前後の位置
local KAKI_X = { 1.2, 0.83, 0.47 } -- 一番棒・二番棒・三番棒にとりつく人の横の位置（一番棒は外の肩）
local OSHI_Z = { 2.68, 3.0 } -- 後押しの列（前の列は見送りの棒鼻に手をかける）
local ARM_HOLD, ARM_UP, ARM_TAP, ARM_PUSH, ARM_DOWN = 2.2, 3.0, 1.5, 1.45, 0.25

local function makeYama(team, index: number)
	local y = { fixed = {}, figs = {}, lead = {}, index = index }
	local function fixed(size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?, mat: Enum.Material?)
		local p = newPart(size, color, shape, mat)
		table.insert(y.fixed, { p, cf })
		return p
	end
	local kit = kakiKit
	if kit then
		-- TOWN-028: メッシュの舁き山。メッシュの正面（Blender の -Y）は、部品の中で +Z を向くので、行列の前（-Z）へ 180 度まわす。
		-- 基準点（PivotOffset）= 足もとのまん中 = 行列の基準（base）と同じ
		local turn = CFrame.Angles(0, math.pi, 0)
		local function meshFixed(src: BasePart, color: Color3?)
			local p = src:Clone()
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Locked = true
			if color then
				for _, c in ipairs(p:GetChildren()) do
					if c:IsA("SurfaceAppearance") then
						c:Destroy() -- 山ごとの色の所は画像なし
					end
				end
				p.Material = Enum.Material.SmoothPlastic
				p.Color = color
				p.Transparency = 0
			end
			local offset = turn * p.PivotOffset:Inverse()
			p.Size *= TS -- TOWN-REAL1X-001（位置は動かすときに S 倍にする）
			p.CFrame = CFrame.new(0, -500, 0)
			p.Parent = folder
			table.insert(y.fixed, { p, offset })
		end
		meshFixed(kit, nil)
		if kakiPaint then
			meshFixed(kakiPaint, rgb(team.skirt))
		end
	else
		-- 山台と、山（水引の幕・段・波・武者人形・のぼり・松）。本物の山の題材はまねない（この街だけの形）
		fixed(Vector3.new(1.45, 0.28, 1.45), CFrame.new(0, BAR_Y + 0.2, 0), WOOD_DAI, nil, Enum.Material.Wood)
		fixed(Vector3.new(1.2, 0.32, 0.66), CFrame.new(0, 1.66, 0.05), rgb(team.skirt))
		fixed(Vector3.new(0.86, 0.5, 0.6), CFrame.new(0, 2.07, 0.08), rgb(team.tier))
		fixed(Vector3.new(0.55, 0.42, 0.5), CFrame.new(-0.36, 2.45, -0.02), Color3.fromRGB(236, 246, 252), BALL) -- 波（白）
		fixed(Vector3.new(0.5, 0.38, 0.46), CFrame.new(0.38, 2.42, 0.0), Color3.fromRGB(120, 190, 230), BALL) -- 波（水色）
		fixed(Vector3.new(0.9, 0.95, 0.6), CFrame.new(0, 3.05, 0.3), rgb(team.pine), BALL) -- 松（うしろ）
		fixed(Vector3.new(0.44, 0.6, 0.32), CFrame.new(0, 2.88, -0.08), rgb(team.armor)) -- 武者人形のよろい
		fixed(Vector3.new(0.3, 0.3, 0.3), CFrame.new(0, 3.35, -0.08), SKIN, BALL)
		fixed(Vector3.new(0.38, 0.13, 0.38), CFrame.new(0, 3.53, -0.08), rgb(team.tier), nil, Enum.Material.Metal) -- かぶと
		fixed(Vector3.new(0.06, 1.55, 0.06), CFrame.new(0.32, 3.5, -0.08), Color3.fromRGB(70, 56, 44)) -- のぼりの竿
		fixed(Vector3.new(0.2, 0.2, 0.2), CFrame.new(0.32, 4.3, -0.08), BRASS, BALL, Enum.Material.Metal)
	end

	-- YAMAKASA-SWAP: 舁き棒 6 本（メッシュがあってもコードの部品をかぶせる）。左右 3 本ずつ・外から一番棒・二番棒・三番棒。
	-- 一番棒は二番棒より、二番棒は三番棒より 1 cm 高い（山笠ナビ「舁き棒」）。両はしの棒鼻に真ちゅうの鼻環（12）
	for _, side in ipairs({ -1, 1 }) do
		for i, bx in ipairs(BAR_X) do
			local by = BAR_Y + (3 - i) * 0.012
			fixed(Vector3.new(BAR_DIA, BAR_DIA, BAR_LEN), CFrame.new(side * bx, by, 0), WOOD_BAR, nil, Enum.Material.Wood)
			for _, e in ipairs({ -1, 1 }) do
				fixed(Vector3.new(0.18, 0.18, 0.1), CFrame.new(side * bx, by, e * (BAR_LEN / 2 + 0.03)), BRASS, nil, Enum.Material.Metal)
			end
		end
		-- 鼻縄（左右の一番棒の棒鼻から、鼻取りの手へ）
		for _, e in ipairs({ -1, 1 }) do
			local a = Vector3.new(side * BAR_X[1], BAR_Y + 0.024, e * (BAR_LEN / 2 + 0.05))
			local b = Vector3.new(side * 1.12, 1.0, e * 2.5)
			fixed(Vector3.new(0.04, 0.04, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), ROPE)
		end
	end

	-- 山笠台の足 4 本（山笠ナビ「きゅうり舁き」: きゅうり = 一番棒のまん中・台の足と足のあいだ）。舁いているので地面から少しうく
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			fixed(Vector3.new(0.12, BAR_Y + 0.06 - 0.25, 0.12), CFrame.new(sx * 0.62, (BAR_Y + 0.06 + 0.25) / 2, sz * 0.62), WOOD_DAI, nil, Enum.Material.Wood)
		end
	end

	-- 鼻取り（表と見送りの、左右の一番棒の棒鼻の先。鼻縄を持つ）
	for _, e in ipairs({ -1, 1 }) do
		for _, side in ipairs({ -1, 1 }) do
			table.insert(y.figs, makeFigure(team, CFrame.new(side * 1.12, 0, e * 2.62), "run", { legs = 2, arm = 1.2, phase = math.random() * 6 }))
		end
	end
	-- 舁き手 28 の場所（山笠ナビ「舁き手」）: 6 本の棒の表と見送りに 2 人ずつ（棒鼻と台下）= 24 と、一番棒のまん中のきゅうり舁き 4。
	-- y.slots[k] = { pos, fig, side, bar, omote, at（"hana" / "dai" / "kyuri" / "oshi"）, busy }
	y.slots = {}
	local function slot(x: number, z: number, info)
		info.pos = Vector3.new(x, 0, z)
		info.fig = makeFigure(team, CFrame.new(x, 0, z), "run", { arm = info.at == "oshi" and ARM_PUSH or ARM_HOLD, lean = info.at == "oshi" and 0.35 or 0, phase = math.random() * 6 })
		table.insert(y.slots, info) -- 棒の人は y.figs に入れない（update が slot ごとに動かす・交代中は交代の側で動かす）
	end
	for _, side in ipairs({ -1, 1 }) do
		for bar, kx in ipairs(KAKI_X) do
			local stagger = (bar - 2) * 0.12 -- となりの棒の人と前後に少しずらす（かさならない）
			for _, e in ipairs({ -1, 1 }) do
				slot(side * kx, e * (Z_HANA + stagger), { side = side, bar = bar, omote = e < 0, at = "hana" })
				slot(side * kx, e * (Z_DAI + math.abs(stagger)), { side = side, bar = bar, omote = e < 0, at = "dai" })
			end
		end
		for _, e in ipairs({ -1, 1 }) do
			slot(side * KAKI_X[1], e * Z_KYURI, { side = side, bar = 1, omote = e < 0, at = "kyuri" })
		end
	end
	-- 後押し（見送りのうしろ・2 列 × 3 人。前の列は見送りの棒鼻に、うしろの列は前の人の腰に手をかける）
	y.oshi = {}
	for row, z in ipairs(OSHI_Z) do
		y.oshi[row] = {}
		for col, x in ipairs({ -0.4, 0, 0.4 }) do
			slot(x + (row - 1) * 0.08, z, { side = (x < 0) and -1 or 1, bar = 0, omote = false, at = "oshi", row = row })
			y.oshi[row][col] = y.slots[#y.slots]
		end
	end
	-- 交代を待つ人（ふだんはかくしておく）。交代で入り、ぬけた人がここへもどる
	y.pool = {}
	for _ = 1, 3 do
		local fig = makeFigure(team, CFrame.new(), "run", { arm = ARM_DOWN, phase = math.random() * 6 })
		fig.hidden = true
		table.insert(y.pool, fig)
	end
	y.swaps = {}
	y.swapClock = 0
	y.nextSwap = 0.6 + index * 0.4
	y.swapCount = 0
	-- 台上がり（表は前を向き、見送りはうしろを向いてすわる）。鉄砲をふる
	local daiTop = BAR_Y + 0.34
	for _, e in ipairs({ -1, 1 }) do
		for _, x in ipairs({ -0.45, 0, 0.45 }) do
			local yaw = (e == -1) and 0 or math.pi
			local fig = makeFigure(team, CFrame.new(x, daiTop - 0.6, e * 0.58) * CFrame.Angles(0, yaw, 0), "sit", { tenugui = team.tenugui, teppo = true, phase = math.random() * 6 })
			table.insert(y.figs, fig)
			if x == 0 then
				if e == -1 then
					y.caller = fig -- 表のまん中（棒さばき）
				else
					y.callerBack = fig -- 見送りのまん中（棒さばき）
				end
			end
		end
	end
	-- 先走りの子ども（招き板）
	for _, x in ipairs({ -0.45, 0.45 }) do
		table.insert(y.lead, makeFigure(team, CFrame.new(x, 0, 0), "run", { legs = 2, scale = 0.78, board = true, phase = math.random() * 6 }))
	end
	-- 台上がりのかけ声「オイサ！」（近くの人だけに見える）と、棒があいたときの「付け！付け！」（表と見送りの棒さばき）
	local function shout(fig, text, stroke: Color3)
		local gui = Instance.new("BillboardGui")
		gui.Name = "Shout"
		gui.Size = UDim2.fromScale(2.6, 0.9)
		gui.StudsOffset = Vector3.new(0, 1.1 * TS, 0)
		gui.MaxDistance = 70 * TS
		gui.LightInfluence = 0
		gui.Enabled = false
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Text = text
		label.TextScaled = true
		label.Font = Enum.Font.GothamBlack
		label.TextColor3 = Color3.fromRGB(255, 255, 255)
		label.TextStrokeColor3 = stroke
		label.TextStrokeTransparency = 0
		label.Parent = gui
		gui.Adornee = fig.head
		gui.Parent = fig.head
		return gui
	end
	local text = T.TEXT and T.TEXT.kakiyamaShout
	if y.caller and type(text) == "string" then
		y.shout = shout(y.caller, text, Color3.fromRGB(150, 20, 24))
	end
	local call = T.TEXT and T.TEXT.kakiyamaCall
	if type(call) == "string" then
		y.call = {}
		if y.caller then
			y.call[true] = shout(y.caller, call, Color3.fromRGB(30, 60, 140))
		end
		if y.callerBack then
			y.call[false] = shout(y.callerBack, call, Color3.fromRGB(30, 60, 140))
		end
	end
	return y
end

-- 水係（勢い水）と清道旗（動かない・作るときに 1 回だけ置く）
local function makeStation(w, team)
	local face = Vector3.new(w.face[1], 0, -w.face[2])
	local pos = W(w.x, GROUND_Y, w.z)
	local base = CFrame.lookAt(pos, pos + face)
	local fig = makeFigure(team, CFrame.new(), "stand", { bucket = true })
	local st = { fig = fig, base = base, s = w.s, cool = 0, throw = 0 }
	-- 水しぶき（白っぽい水色の小さなつぶ。上へふりまいて、山の上に落ちる）
	local att = Instance.new("Attachment")
	att.Parent = fig.bucket
	local em = Instance.new("ParticleEmitter")
	em.Rate = 0
	em.Lifetime = NumberRange.new(0.5, 0.8)
	em.Speed = NumberRange.new(6 * TS, 8 * TS)
	em.SpreadAngle = Vector2.new(18, 18)
	em.Acceleration = Vector3.new(0, -28 * TS, 0)
	em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2 * TS), NumberSequenceKeypoint.new(1, 0.08 * TS) })
	em.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	em.Color = ColorSequence.new(Color3.fromRGB(200, 236, 255))
	em.LightEmission = 0.3
	em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	em.EmissionDirection = Enum.NormalId.Front
	em.Parent = att
	st.emitter = em
	st.attachment = att
	return st
end

local function makeFlag(fx: number, fz: number)
	local p = W(fx, 0, fz)
	local pole = newPart(Vector3.new(0.16, 6.4, 0.16), Color3.fromRGB(88, 66, 48))
	pole.CFrame = toWorldCF(CFrame.new(p + Vector3.new(0, 3.2, 0)))
	local banner = newPart(Vector3.new(0.05, 3.8, 0.85), Color3.fromRGB(250, 248, 240))
	banner.CFrame = toWorldCF(CFrame.new(p + Vector3.new(0, 4.1, 0.5)))
	local band = newPart(Vector3.new(0.06, 0.4, 0.86), Color3.fromRGB(204, 34, 40))
	band.CFrame = toWorldCF(CFrame.new(p + Vector3.new(0, 5.8, 0.5)))
	local top = newPart(Vector3.new(0.34, 0.34, 0.34), BRASS, BALL, Enum.Material.Metal)
	top.CFrame = toWorldCF(CFrame.new(p + Vector3.new(0, 6.55, 0)))
	local stand = newPart(Vector3.new(1.0, 0.3, 1.0), Color3.fromRGB(170, 166, 158))
	stand.CFrame = toWorldCF(CFrame.new(p + Vector3.new(0, 0.15, 0)))
end

-- ---- コース --------------------------------------------------------------------------------------------------------
local function makeLine(pts)
	local xs, zs, cum = {}, {}, { 0 }
	for i, p in ipairs(pts) do
		local v = W(p[1], 0, p[2])
		xs[i], zs[i] = v.X, v.Z
	end
	table.insert(xs, xs[1])
	table.insert(zs, zs[1])
	for i = 2, #xs do
		local dx, dz = xs[i] - xs[i - 1], zs[i] - zs[i - 1]
		cum[i] = cum[i - 1] + math.sqrt(dx * dx + dz * dz)
	end
	return { xs = xs, zs = zs, cum = cum, length = cum[#cum] }
end

local function pointAt(s: number): (number, number)
	local cum = line.cum
	s %= line.length
	local lo, hi = 1, #cum
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if cum[mid] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local seg = cum[hi] - cum[lo]
	local t = seg > 0 and (s - cum[lo]) / seg or 0
	return line.xs[lo] + (line.xs[hi] - line.xs[lo]) * t, line.zs[lo] + (line.zs[hi] - line.zs[lo]) * t
end

local function placeBetween(sFront: number, sBack: number, y: number): CFrame
	local fx, fz = pointAt(sFront)
	local bx, bz = pointAt(sBack)
	local mid = Vector3.new((fx + bx) / 2, y, (fz + bz) / 2)
	local dir = Vector3.new(fx - bx, 0, fz - bz)
	if dir.Magnitude < 1e-4 then
		return CFrame.new(mid)
	end
	return CFrame.lookAt(mid, mid + dir)
end

-- 時刻 t の山の位置（時刻表を線でつなぐ）と、それまでに進んだ道のり（足の動きに使う）
local function sAt(t: number): (number, number)
	local tab, dt, period = Layout.s, Layout.dt, Layout.period
	local lap = math.floor(t / period)
	local u = t - lap * period
	local k = math.floor(u / dt)
	local n = #tab
	local a = tab[k % n + 1]
	local b = tab[(k + 1) % n + 1]
	if k + 1 >= n then
		b = Layout.length -- 1 周の終わり → 次の周の始め
	end
	local s = a + (b - a) * (u / dt - k)
	return s, s + lap * Layout.length
end

local function clearAll()
	if folder then
		folder:Destroy()
	end
	folder = nil
	yamas, stations, allParts, allCFrames = {}, {}, {}, {}
	line = nil
end

local function build()
	clearAll()
	local f = Instance.new("Folder")
	f.Name = "TownYamakasaLocal"
	folder = f
	line = makeLine(Layout.course)
	local teams = YR.TEAMS
	for i = 1, Layout.count do
		local y = makeYama(teams[(i - 1) % #teams + 1], i)
		y.offset = Layout.period * (i - 1) / Layout.count
		table.insert(yamas, y)
	end
	for i, w in ipairs(Layout.water) do
		local st = makeStation(w, teams[(i - 1) % #teams + 1])
		table.insert(stations, st)
	end
	makeFlag(Layout.flag[1], Layout.flag[2])
	local cx, cz = 0, 0
	for _, p in ipairs(Layout.course) do
		cx += p[1]
		cz += p[2]
	end
	centerXZ = W(cx / #Layout.course, 0, cz / #Layout.course)
	f.Parent = Workspace
end


-- ---- 舁き手の交代（YAMAKASA-SWAP）----------------------------------------------------------------------------------
local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- 時間 u（0〜1）の a〜b の区間で p から q へ
local function seg(u: number, a: number, b: number, p: Vector3, q: Vector3): Vector3
	return p:Lerp(q, smooth((u - a) / (b - a)))
end

local function setFade(fig, alpha: number)
	-- 出てくる・消えるときだけ使う（LocalTransparencyModifier は部品ごと・自分の画面だけ）
	alpha = math.clamp(alpha, 0, 1)
	if fig.fade == alpha then
		return
	end
	fig.fade = alpha
	for _, e in ipairs(fig.parts) do
		e[1].LocalTransparencyModifier = alpha
	end
end

local function takePool(y)
	local fig = table.remove(y.pool)
	if fig then
		fig.hidden = false
		fig.parked = false
		setFade(fig, 1)
	end
	return fig
end

local function toPool(y, fig)
	fig.hidden = true
	fig.parked = false
	fig.lean = 0
	fig.armA = ARM_DOWN
	table.insert(y.pool, fig)
end

-- 舁き手の交代を 1 つ始める（棒の場所をえらぶ。一番棒は入りやすいので交代が多い・古ノ一「山廻り」）
local function startKaki(y, empty: boolean)
	local pick, total = {}, 0
	for _, sl in ipairs(y.slots) do
		if not sl.busy and sl.at ~= "oshi" then
			local w = (sl.bar == 1) and 3 or ((sl.bar == 2) and 1.5 or 1)
			total += w
			table.insert(pick, { sl, total })
		end
	end
	if total <= 0 then
		return false
	end
	local r = math.random() * total
	local sl = pick[#pick][1]
	for _, e in ipairs(pick) do
		if r <= e[2] then
			sl = e[1]
			break
		end
	end
	local nf = takePool(y)
	if not nf then
		return false
	end
	local P = sl.pos
	local L = sl.side * LANE
	local fromFront = sl.omote and sl.bar == 3 and sl.at == "dai" -- 表の三番棒の台下だけは前から入り、前へ出る
	local tz = fromFront and (P.Z - 0.34) or (P.Z + 0.32) -- 肩をたたく所（ふつうは舁き手の後ろ）
	local startZ = sl.omote and math.max(-2.7, P.Z - 1.0) or math.min(3.1, P.Z + 1.4) -- 表は前で待って入る・見送りはうしろから追いつく
	sl.busy = true
	table.insert(y.swaps, {
		kind = "kaki",
		slot = sl,
		new = nf,
		old = sl.fig,
		u = 0,
		empty = empty,
		S = Vector3.new(L, 0, startZ),
		A = Vector3.new(L, 0, tz),
		T = Vector3.new(P.X, 0, tz),
		P = P,
		X1 = Vector3.new(L, 0, (sl.omote or fromFront) and (P.Z - 0.25) or P.Z), -- 表は前か横へ・見送りは横へぬける
		X2 = Vector3.new(L, 0, 3.1), -- そのまま山のうしろへ下がる
	})
	return true
end

-- 後押しの入れかわり（前の列の 1 人が横へぬけ、うしろの列の人が前へ、新しい人がうしろの列へ・山笠ナビ「後押し」）
local function startOshi(y)
	local col = math.random(1, 3)
	local front, back = y.oshi[1][col], y.oshi[2][col]
	if front.busy or back.busy then
		return false
	end
	local nf = takePool(y)
	if not nf then
		return false
	end
	front.busy, back.busy = true, true
	local side = (col == 1) and -1 or 1
	table.insert(y.swaps, {
		kind = "oshi",
		front = front,
		back = back,
		new = nf,
		old = front.fig,
		mover = back.fig,
		u = 0,
		X1 = Vector3.new(side * LANE, 0, front.pos.Z),
		X2 = Vector3.new(side * LANE, 0, 3.1),
		N0 = back.pos + Vector3.new(side * 0.5, 0, 0.15),
	})
	return true
end

-- 交代の 1 こまぶん。返すのは「その側の棒があいている」か（台上がりが呼ぶ）
local function stepSwap(y, sw, du: number)
	sw.u = math.min(1, sw.u + du)
	local u = sw.u
	local nf, of = sw.new, sw.old
	if sw.kind == "oshi" then
		local mv = sw.mover
		of.root = CFrame.new(u < 0.35 and seg(u, 0, 0.35, sw.front.pos, sw.X1) or seg(u, 0.35, 1, sw.X1, sw.X2))
		of.lean = (u < 0.2) and 0.35 or 0
		of.armA = u < 0.2 and ARM_PUSH or ARM_DOWN
		setFade(of, (u - 0.88) / 0.12)
		mv.root = CFrame.new(seg(u, 0.3, 0.6, sw.back.pos, sw.front.pos))
		nf.root = CFrame.new(seg(u, 0.35, 0.7, sw.N0, sw.back.pos))
		nf.lean = 0.35
		nf.armA = ARM_PUSH
		setFade(nf, 1 - (u - 0.35) / 0.12)
		if u >= 1 then
			sw.front.fig, sw.back.fig = mv, nf
			mv.root = CFrame.new(sw.front.pos)
			nf.root = CFrame.new(sw.back.pos)
			setFade(nf, 0)
			sw.front.busy, sw.back.busy = false, false
			toPool(y, of)
			sw.done = true
		end
		return nil
	end
	-- 舁き手: 0〜0.3 合図しながら近づく → 0.3〜0.42 後ろから肩をたたく → 0.42〜0.58 入れかわる → 0.58〜1 ぬけた人が下がる
	local leaveA, leaveB = 0.42, 0.58
	local inA = 0.42
	if sw.empty then
		leaveA, leaveB = 0.18, 0.32 -- 入る人がおくれて、先に棒があく
	end
	if u < 0.3 then
		nf.root = CFrame.new(seg(u, 0, 0.3, sw.S, sw.A))
		nf.armA = ARM_UP -- 片手を挙げて「入るよ」の合図
	elseif u < inA then
		nf.root = CFrame.new(seg(u, 0.3, inA, sw.A, sw.T))
		nf.armA = sw.empty and ARM_UP or ARM_TAP -- 後ろから肩をたたく
	else
		nf.root = CFrame.new(seg(u, inA, 0.58, sw.T, sw.P))
		nf.armA = ARM_HOLD -- 肩を入れ、舁き縄をかけた手で棒をにぎる
	end
	setFade(nf, 1 - u / 0.08)
	if u < leaveA then
		of.root = CFrame.new(sw.P)
		of.armA = ARM_HOLD
	elseif u < leaveB then
		of.root = CFrame.new(seg(u, leaveA, leaveB, sw.P, sw.X1))
		of.armA = ARM_DOWN
	else
		of.root = CFrame.new(seg(u, leaveB, 1, sw.X1, sw.X2))
		of.armA = ARM_DOWN
	end
	setFade(of, (u - 0.88) / 0.12)
	if not sw.handed and u >= 0.58 then
		sw.handed = true
		sw.slot.fig = nf
	end
	if u >= 1 then
		nf.root = CFrame.new(sw.P)
		setFade(nf, 0)
		sw.slot.busy = false
		toPool(y, of)
		sw.done = true
		return nil
	end
	if sw.empty and u > leaveB - 0.04 and u < 0.58 then
		return sw.slot.omote
	end
	return nil
end

local function stepSwaps(y, dt: number, canStart: boolean)
	-- 止まって待つあいだ（canStart = false）は新しい交代を始めない。始まっている交代は最後まで進める
	-- （とちゅうで止めると、半分すけた人が残る・PR #259 の Studio 確認）
	if canStart then
		y.swapClock += dt
	end
	if canStart and y.swapClock >= y.nextSwap and #y.swaps < (YR.SWAP_MAX or 2) and #y.pool > 0 then
		y.nextSwap = y.swapClock + (YR.SWAP_EVERY or 0.9) * (0.7 + math.random() * 0.6)
		y.swapCount += 1
		if y.swapCount % (YR.OSHI_EVERY or 4) == 0 then
			startOshi(y)
		else
			startKaki(y, y.swapCount % (YR.SWAP_EMPTY_EVERY or 5) == 0)
		end
	end
	local du = dt / (YR.SWAP_TIME or 2.4)
	local callOmote, callBack = false, false
	for i = #y.swaps, 1, -1 do
		local sw = y.swaps[i]
		local side = stepSwap(y, sw, du)
		if side == true then
			callOmote = true
		elseif side == false then
			callBack = true
		end
		if sw.done then
			table.remove(y.swaps, i)
		end
	end
	y.calling = { [true] = callOmote, [false] = callBack }
end

-- ---- 動かす --------------------------------------------------------------------------------------------------------
local function pushFigure(fig, base: CFrame, dist: number, now: number, moving: boolean)
	local ph = dist / STRIDE * math.pi + fig.phase
	local root = base * fig.root
	if fig.kind == "run" then
		local bob = moving and math.abs(math.sin(ph)) * 0.06 * fig.scale or 0
		root = root * CFrame.new(0, bob, 0) * CFrame.Angles(-fig.lean - (moving and 0.12 or 0), 0, 0)
	end
	local legSwing = moving and math.sin(ph) * 0.55 or 0
	for _, e in ipairs(fig.parts) do
		local part, local_, swing = e[1], e[2], e[3]
		local cf
		if swing == "arm" then
			local pivot = CFrame.new(local_.Position.X, 1.17 * fig.scale, 0)
			cf = root * pivot * CFrame.Angles(fig.armA or 0, 0, 0) * CFrame.new(0, -0.21 * fig.scale, 0)
		elseif swing == "wave" then
			-- 鉄砲: 肩を中心に前後にふる（走っているときは大きく）。棒があいたとき（fig.bang）は前の棒を何度もたたく
			local a = math.sin(now * 5 + fig.phase) * (moving and 0.7 or 0.25)
			if fig.bang then
				a = 0.9 + math.abs(math.sin(now * 12)) * 0.9
			end
			local pivot = CFrame.new(local_.Position.X, 1.15 * fig.scale, 0)
			cf = root * pivot * CFrame.Angles(a - 0.3, 0, 0) * CFrame.new(0, local_.Position.Y - 1.15 * fig.scale, 0)
		elseif swing == "board" then
			local a = fig.waving and math.sin(now * 9 + fig.phase) * 0.5 or 0
			local pivot = CFrame.new(0, 1.1 * fig.scale, 0)
			cf = root * pivot * CFrame.Angles(a, 0, 0) * pivot:Inverse() * local_
		elseif swing == "bucket" then
			local a = fig.throw or 0 -- 0〜1（かける動き）
			local pivot = CFrame.new(0, 1.1, 0)
			cf = root * pivot * CFrame.Angles(a * 1.6, 0, 0) * pivot:Inverse() * local_
		elseif swing ~= 0 and legSwing ~= 0 then
			local pivot = CFrame.new(local_.Position.X, 0.6 * fig.scale, 0)
			cf = root * pivot * CFrame.Angles(legSwing * swing, 0, 0) * CFrame.new(0, local_.Position.Y - 0.6 * fig.scale, local_.Position.Z) * local_.Rotation
		else
			cf = root * local_
		end
		table.insert(allParts, part)
		table.insert(allCFrames, cf)
	end
end

local lastNow: number? = nil
local PARK = CFrame.new(0, -500, 0)

local function update(now: number)
	table.clear(allParts)
	table.clear(allCFrames)
	local stepDt = lastNow and math.clamp(now - lastNow, 0, 0.25) or 0
	lastNow = now
	local t = now - waitTime
	local y0 = (origin :: Vector3).Y + GROUND_Y
	local span = Layout.span
	local lead = Layout.lead
	local moving = not blocked
	for _, y in ipairs(yamas) do
		local s, dist = sAt(t + y.offset)
		local base = placeBetween(s + span, s - span, y0)
		y.cf = base
		y.s = s
		for _, e in ipairs(y.fixed) do
			table.insert(allParts, e[1])
			table.insert(allCFrames, base * e[2])
		end
		-- 交代（走っているときだけ新しく始める。止まっても、始まった交代は最後まで進める）
		if y.swaps then
			stepSwaps(y, stepDt, moving)
		end
		for _, fig in ipairs(y.figs) do
			pushFigure(fig, base, dist, now, moving)
		end
		if y.pool then
			for _, sl in ipairs(y.slots) do
				if not sl.busy then
					sl.fig.root = CFrame.new(sl.pos)
					pushFigure(sl.fig, base, dist, now, moving)
				end
			end
			for _, sw in ipairs(y.swaps) do
				-- 交代で動いている人（入る人・ぬける人・後押しで前へ出る人）
				pushFigure(sw.new, base, dist, now, moving)
				pushFigure(sw.old, base, dist, now, moving)
				if sw.mover then
					pushFigure(sw.mover, base, dist, now, moving)
				end
			end
			for _, fig in ipairs(y.pool) do
				if not fig.parked then
					fig.parked = true
					for _, e in ipairs(fig.parts) do
						table.insert(allParts, e[1])
						table.insert(allCFrames, PARK)
					end
				end
			end
			-- 台上がり: その側の棒があいていたら、鉄砲で棒をたたき「付け！付け！」と呼ぶ
			local calling = y.calling or {}
			if y.caller then
				y.caller.bang = calling[true] == true
			end
			if y.callerBack then
				y.callerBack.bang = calling[false] == true
			end
			if y.call then
				for k, gui in pairs(y.call) do
					gui.Enabled = calling[k] == true
				end
			end
		end
		-- 先走り: 4 秒のうち 1.6 秒はふり返って招き板をふりながら下がり、残りは前へ走ってもどる
		local cyc = ((t + y.offset) % 4) / 4
		local back = cyc < 0.4
		local ahead
		if back then
			ahead = lead.ahead - lead.wave * (cyc / 0.4)
		else
			ahead = lead.ahead - lead.wave * (1 - (cyc - 0.4) / 0.6)
		end
		local sl = s + ahead
		local lcf = placeBetween(sl + 0.3, sl - 0.3, y0)
		y.leadPathCF = lcf -- 進む向きのまま（止まる判定に使う。ふり返る前）
		if back then
			lcf = lcf * CFrame.Angles(0, math.pi, 0)
		end
		for _, fig in ipairs(y.lead) do
			fig.waving = back
			pushFigure(fig, lcf, dist * 1.2, now, moving and not back)
		end
		y.leadCF = lcf
		-- かけ声（走っているときだけ・山ごとに少しずらす）
		if y.shout then
			local callingOmote = y.calling ~= nil and y.calling[true] == true
			y.shout.Enabled = moving and not callingOmote and ((now + y.index * 0.5) % YR.SHOUT_EVERY) < YR.SHOUT_EVERY * 0.5
		end
	end
	for _, st in ipairs(stations) do
		pushFigure(st.fig, st.base, 0, now, false)
	end
	if TS ~= 1 then
		for i, cf in ipairs(allCFrames) do
			allCFrames[i] = toWorldCF(cf)
		end
	end
	Workspace:BulkMoveTo(allParts, allCFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- 勢い水: 山が近くに来たら、水係が手おけで水をかける（上へふりまく）
local function updateWater(dt: number)
	for _, st in ipairs(stations) do
		st.cool -= dt
		if st.throw > 0 then
			st.throw = math.max(0, st.throw - dt * 2.5)
		end
		st.fig.throw = math.sin(math.min(1, st.throw) * math.pi)
		if st.cool <= 0 then
			local p = st.base.Position
			for _, y in ipairs(yamas) do
				if y.cf and (y.cf.Position - p).Magnitude < YR.WATER_RANGE then
					st.throw = 1
					st.cool = 1.3
					-- 山のほうへ、ななめ上に向ける（水平にはかけない・山笠ナビ「勢い水」）。Front = アタッチメントの -Z
					local toward = (y.cf.Position - p) * Vector3.new(1, 0, 1)
					if toward.Magnitude > 0.01 then
						local at = st.attachment.WorldPosition
						st.attachment.WorldCFrame = CFrame.lookAt(at, at + toward.Unit * 0.55 + Vector3.yAxis)
					end
					st.emitter:Emit(16)
					break
				end
			end
		end
	end
end

-- 先走りの子ども・山の前に人（だれでも）が立っていたら、山がみんな止まって待つ（ひかない・自分の画面の中だけ）
local function checkBlocked()
	local roots = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			table.insert(roots, toMini(hrp.Position))
		end
	end
	local ahead = YR.STOP_AHEAD or 2.5
	local front = Layout.lead.ahead + ahead
	local b = false
	for _, y in ipairs(yamas) do
		if y.cf then
			for _, pos in ipairs(roots) do
				local rel = y.cf:PointToObjectSpace(pos)
				local fwd = -rel.Z
				if fwd > 1.5 and fwd < front and math.abs(rel.X) < 2.6 and math.abs(rel.Y) < 6 then
					b = true
					break
				end
				-- 曲がり角では先走りが山の正面からずれるので、先走りの前も見る（Codex の指摘・PR #110）
				if y.leadPathCF then
					local lr = y.leadPathCF:PointToObjectSpace(pos)
					local lf = -lr.Z
					if lf > -1.0 and lf < ahead and math.abs(lr.X) < 1.8 and math.abs(lr.Y) < 6 then
						b = true
						break
					end
				end
			end
		end
		if b then
			break
		end
	end
	blocked = b
end

function TownYamakasa.init()
	if not YR or YR.ENABLED ~= true then
		return
	end
	-- TOWN-021: 1/13 の新しい街（Town13Layout.ENABLED = true）では、新しい博多の町のコース（Town13YamakasaLayout.json・
	-- scripts/gen-town13-yamakasa.py）を使う。false のときは、今までどおり TownYamakasaLayout.json（今の街と同じ）
	local layoutName = "TownYamakasaLayout"
	local okT, T13 = pcall(function()
		return require(Shared:WaitForChild("Town13Layout", 10)) :: any
	end)
	if okT and type(T13) == "table" and T13.ENABLED == true then
		layoutName = "Town13YamakasaLayout"
		-- TOWN-028: 舁き山のメッシュ（TOWN-019 が Assets.Town13 に入れる）。無ければ今の部品
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local kits = assets and assets:FindFirstChild("Town13")
		local body = kits and kits:FindFirstChild("t13h_kakiyama")
		local paint = kits and kits:FindFirstChild("t13h_kakiyama_Paint")
		kakiKit = (body and body:IsA("BasePart")) and body or nil
		kakiPaint = (kakiKit and paint and paint:IsA("BasePart")) and paint or nil
		local ball = kits and kits:FindFirstChild("t13_ball")
		ballKit = (ball and ball:IsA("MeshPart")) and ball or nil
	end
	local ok, layout = pcall(function()
		return require(Shared:WaitForChild(layoutName, 10))
	end)
	if not ok or type(layout) ~= "table" then
		warn("[TownYamakasa] " .. layoutName .. " を読めない。舁き山は出さない")
		return
	end
	Layout = layout
	local function refresh()
		local o = Workspace:GetAttribute("TrafficOrigin")
		-- TOWN-REALMAP-001: 地図どおりの街には、1/13 の街の道すじの舁き山を出さない
		if typeof(o) == "Vector3" and Workspace:GetAttribute("TrafficLayout") ~= "RealTrafficLayout" then
			origin = o
			build()
		else
			origin = nil
			clearAll()
		end
	end
	Workspace:GetAttributeChangedSignal("TrafficOrigin"):Connect(refresh)
	refresh()

	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local rate = 1 / math.max(5, (touch and YR.RATE_TOUCH or YR.RATE) or 30)
	local acc, blockAcc = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		if not folder or not origin then
			return
		end
		local cam = Workspace.CurrentCamera
		local near = cam ~= nil and (toMini(cam.CFrame.Position) - centerXZ).Magnitude < (YR.FAR or 260)
		if ClientState.mode ~= "lobby" or not near then
			if folder.Parent then
				folder.Parent = nil
			end
			return
		elseif not folder.Parent then
			folder.Parent = Workspace
		end
		if blocked then
			waitTime += dt
		end
		blockAcc += dt
		if blockAcc >= 0.1 then
			blockAcc = 0
			checkBlocked()
		end
		updateWater(dt)
		acc += dt
		if acc >= rate then
			acc = math.min(acc - rate, rate) -- あまりを次へ持ちこす（0 にもどすと 60 こまの画面で 20 回が 15 回になる）
			update(Workspace:GetServerTimeNow())
		end
	end)
end

return TownYamakasa
