-- TOWN-021: 1/13 の新しい街の「博多の町」（区画 hakataOld と nakasu）。docs/proposals/TOWN_REPLACE_2026-12-01.md 4 章。
-- お祭りの神社（玉垣・大きな鳥居・北の門・拝殿・本殿・灯ろう・大きな木）、商店街のアーケード（すけた屋根・柱・北と南の店・入口の看板）、
-- こわせる町家 8 けん（Brk_<id>）、中洲の川ぞいの屋台 10 台（夜に灯りがつく Night_*）・柳（Season_Willow_*）・手すり。
-- 清道旗・走る舁き山・勢い水はクライアント（TownYamakasa）、飾り山と舁き山の置物と季節の行事は TownEvents（場所は Town13Events）。
--
-- 置く場所と大きさは src/shared/Town13YamakasaLayout.json の hakata（scripts/gen-town13-yamakasa.py が作り、舁き山のコース・行事・
-- ほかの区画・ほかの建物とぶつからないことを確かめる）。このファイルの数（台・屋根の大きさ）は、その台本の obstacles_of と同じ。
-- 呼び方: TOWN-019 の組み立て（Town13.luau）が、Town13Layout.ENABLED = true のときだけ Town13Hakata.build(K, parent) を呼ぶ。
--   K = TownKit.new(...)（街の座標）・parent = この区画の Folder。戻り値 = 作った部品の数。ほかの区画の物は探さない・消さない。
--
-- 見た目（メッシュ・ちょうちん・柳の葉）は街の直下の Visual.Town13Hakata、町家は Visual.Breakables.Brk_<id> に置く（WorldClock・TownSmash が探す所）。
-- 見た目のメッシュ（assets/blender/town13_hakata_kit.py の FBX。TOWN-019 が上げて ReplicatedStorage.Assets.Town13Hakata に、
-- kit の名前の Model で置く・基準点 = 足もとのまん中・正面 = 街の -z（北）を向いた向き）があれば、それを置き、
-- そのメッシュがおおう部品は当たりだけ（透明）にする。無ければ、ここの箱と円柱で見た目も作る（今の街と同じやり方）。
-- 名前・ロゴ・写真は使わない。店の看板は一般の言葉だけ。
-- TOWN-028（2026-12-02）: 見た目を実物らしく作り直した（town13_hakata_kit.py の 2 回目）。新しく、中洲の屋台（t13h_yatai_a・b と夜の灯り
-- Night_t13h_yatai_a・b）と、神社の石の灯ろう（t13h_toro）のメッシュがあれば使う。無ければ今までどおり（屋台は TownProps の部品・灯ろうは箱）。
-- 当たり・置く場所・数・名前（Brk_・Night_・TownId・NightLight）は変えない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local Town13Hakata = {}

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local WOOD = Color3.fromRGB(150, 110, 76)
local RED = Color3.fromRGB(214, 62, 52)
local WHITE_WALL = Color3.fromRGB(246, 240, 228)
local DARK_ROOF = Color3.fromRGB(70, 68, 74)
local LAMP = Color3.fromRGB(255, 170, 90)

-- 屋台のちょうちんの、夕方と夜の光の場所（Config.WORLD_CLOCK.LANTERNS.points に足す案。街の座標 {x, 高さ, z}）。
-- Config は TOWN-019 だけが直すので、ここに書いて PR で知らせる。光源は少しだけ（4 つ）
Town13Hakata.LANTERN_POINTS = { { -88.4, 3.6, 11.2 }, { -88.4, 3.6, 39.2 }, { -88.4, 3.6, 87.2 }, { -88.4, 3.6, 100.2 } } -- TOWN-038: 40 だけ左へ

local function countParts(root: Instance): number
	local n = 0
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

-- 見た目のメッシュ（Model か MeshPart。無ければ nil）。TOWN-019 の Assets.Town13（1 つの部品 = 1 つの MeshPart）か、Assets.Town13Hakata から探す
local function meshKit(name: string): PVInstance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	for _, folderName in ipairs({ "Town13Hakata", "Town13" }) do
		local kits = assets and assets:FindFirstChild(folderName)
		local m = kits and kits:FindFirstChild(name)
		if m and (m:IsA("Model") or m:IsA("BasePart")) then
			return m :: PVInstance
		end
	end
	return nil
end

-- メッシュを街の座標 (x, z) に置く。turn = 度（0 = 正面が街の -z）。rename があれば、部品の名前の頭をかえる（こわせる建物の Brk_<id>）
local function placeMesh(K, parent: Instance, kit: PVInstance, name: string, x: number, z: number, turn: number, rename: string?): PVInstance
	local m = kit:Clone()
	m.Name = name
	m:PivotTo(CFrame.new(K.w(x, 0, z)) * CFrame.Angles(0, math.rad(turn), 0))
	local all = m:GetDescendants()
	table.insert(all, m)
	for _, d in ipairs(all) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			if rename then
				-- 夜の窓と季節の葉の名前（Night_・Season_）はそのまま前に残す: Night_Brk_<id>
				local night = string.find(d.Name, "^Night_") ~= nil
				local glass = string.find(d.Name, "_Glass") ~= nil
				d.Name = (night and "Night_" or "") .. rename .. (glass and "_Glass" or "")
			end
		end
	end
	m.Parent = parent
	return m
end

-- ---- 部品の種類ごとの作り方（台本の obstacles_of と同じ大きさ）-------------------------------------------------------

local BUILD = {}

function BUILD.ground(K, parent, it)
	K.box(parent, it.name, it.x0, it.x1, 0, 0.05, it.z0, it.z1, rgb(it.c), { collide = false, keep = true })
end

function BUILD.wall(K, parent, it)
	-- 玉垣（朱の低いさく）。見た目もコードの部品（メッシュにしない・keep）
	K.box(parent, it.name, it.x0, it.x1, 0, it.y1, it.z0, it.z1, rgb(it.c), { keep = true })
	local cap = 0.12
	K.box(parent, it.name .. "_Cap", it.x0 - 0.05, it.x1 + 0.05, it.y1, it.y1 + cap, it.z0 - 0.05, it.z1 + 0.05, DARK_ROOF, { collide = false, keep = true })
end

function BUILD.torii(K, parent, it)
	K.torii(parent, it.name, it.x, it.z, it.w, it.h, RED, it.along)
	-- しめなわ（白い横の綱）。メッシュの無いときだけ（見た目）
	if it.along == "x" then
		K.box(parent, it.name .. "_Rope", it.x - 0.18, it.x + 0.18, it.h * 0.62, it.h * 0.62 + 0.3, it.z - it.w / 2, it.z + it.w / 2, Color3.fromRGB(236, 226, 190), { collide = false })
	else
		K.box(parent, it.name .. "_Rope", it.x - it.w / 2, it.x + it.w / 2, it.h * 0.62, it.h * 0.62 + 0.3, it.z - 0.18, it.z + 0.18, Color3.fromRGB(236, 226, 190), { collide = false })
	end
end

function BUILD.shrine(K, parent, it)
	K.shrine(parent, it.name, it.x, it.z, it.w, it.d, it.h, 0, WHITE_WALL, DARK_ROOF, it.ridge)
	-- 正面（西 = +x）の朱の柱と、さいせん箱（見た目）
	local fx = it.x + it.w / 2
	for _, dz in ipairs({ -it.d / 2 + 0.3, it.d / 2 - 0.3 }) do
		K.cyl(parent, it.name .. "_Pillar", fx + 0.05, it.z + dz, 0.6, 0.6 + it.h, 0.45, RED, { collide = false })
	end
	K.box(parent, it.name .. "_Front", fx, fx + 0.08, 0.6 + it.h * 0.75, 0.6 + it.h, it.z - it.d / 2, it.z + it.d / 2, RED, { collide = false })
end

function BUILD.lantern(K, parent, it, ctx)
	-- TOWN-028: 石の灯ろうのメッシュがあれば見た目はメッシュ（K.meshMode = true なので、ここの箱は柱の当たりだけになる）
	if ctx.toro then
		placeMesh(K, ctx.visual, ctx.toro, "Toro", it.x, it.z, 0)
	end
	K.lantern(parent, it.x, it.z)
end

function BUILD.tree(K, parent, it)
	-- K.tree の葉は Season_ の名前ではないので、季節の色は付かない（今の街の神社の木と同じ）
	K.tree(parent, it.x, it.z, it.kind, it.s)
end

function BUILD.arcade(K, parent, it)
	local roof = Color3.fromRGB(214, 236, 244)
	K.box(parent, "Arcade_Roof", it.x0 - 2, it.x1 + 2, it.y, it.y + 0.3, it.z0 - 0.4, it.z1 + 0.4, roof, { collide = false, trans = 0.4 })
	-- 屋根の骨（アーチの代わりに、柱の上の横の梁）
	for _, x in ipairs(it.posts) do
		K.box(parent, "Arcade_Beam", x - 0.15, x + 0.15, it.y - 0.3, it.y, it.z0 - 0.4, it.z1 + 0.4, Color3.fromRGB(190, 192, 198), { collide = false })
		for _, z in ipairs({ it.z0 - 0.2, it.z1 + 0.2 }) do
			K.cyl(parent, "Arcade_Post", x, z, 0, it.y, 0.4, Color3.fromRGB(200, 200, 204), { collide = false })
		end
	end
	-- 床（石だたみ。見た目だけ）
	K.box(parent, "Arcade_Floor", it.x0, it.x1, 0, 0.04, it.z0, it.z1, Color3.fromRGB(222, 210, 190), { collide = false, keep = true })
end

function BUILD.shop(K, parent, it)
	local body = K.box(parent, it.name, it.x0, it.x1, 0, it.h, it.z0, it.z1, rgb(it.c))
	if body then
		body:SetAttribute("Arcade", true) -- アーケードの店（TOWN-023 の一覧には入れない。TOWN-SMASH-ALL-003 で商店街ごと 1 けんとして吹っ飛ぶ）
	end
	-- 正面の上のひさしと、看板（一般の言葉）。正面 s = 南（+z）を向く・n = 北（-z）を向く
	local front = (it.face == "s") and it.z1 or it.z0
	local out = (it.face == "s") and 1 or -1
	K.box(parent, it.name .. "_Awning", it.x0 + 0.2, it.x1 - 0.2, 2.9, 3.1, math.min(front, front + out * 0.9), math.max(front, front + out * 0.9), rgb(it.c):Lerp(Color3.new(0.6, 0.1, 0.1), 0.45), { collide = false })
	K.box(parent, it.name .. "_Door", it.x0 + 1.2, it.x1 - 1.2, 0, 2.6, math.min(front, front + out * 0.05), math.max(front, front + out * 0.05), Color3.fromRGB(120, 140, 160), { collide = false, refl = 0.1 })
	K.sign(parent, it.name .. "_Sign", (it.x0 + it.x1) / 2, 3.7, front + out * 0.25, it.x1 - it.x0 - 1.0, 0.9, it.text, { bg = Color3.fromRGB(250, 246, 236), fg = Color3.fromRGB(150, 50, 44) })
end

function BUILD.sign(K, parent, it)
	K.sign(parent, it.name, it.x, it.y - it.h / 2, it.z, it.w, it.h, it.text, { yaw = it.yaw, bg = Color3.fromRGB(196, 40, 44), fg = Color3.fromRGB(255, 250, 236) })
end

function BUILD.signpost(K, parent, it)
	local text = it.text
	if text == "@hakata" then
		local T = Config.FUKUOKA_TOWN
		text = (T and T.TEXT and T.TEXT.hakata) or "博多"
	end
	K.signPost(parent, it.name, it.x, it.z, it.w, it.h, it.y, text, { yaw = it.yaw })
end

function BUILD.house(K, parent, it, ctx)
	-- 町家: 白い壁・こい色の切妻の屋根・格子（茶の帯）。当たりは体の箱だけ（区画のフォルダ・名前 Town13_<id>・属性 TownId）。
	-- 見た目（メッシュか、メッシュが無いときの屋根・格子・夜の窓）は、街の Visual.Breakables の Model「Brk_<id>」の中に、
	-- 部品の名前 Brk_<id>・夜の窓 Night_Brk_<id>（属性 TownId）で置く。TownSmashService と WorldClockService はそこだけを探す（PR #176 の P2 と同じ）
	local cx, cz = (it.x0 + it.x1) / 2, (it.z0 + it.z1) / 2
	local model = ctx.houseModel :: Model
	local body = K.box(parent, "Town13_" .. it.id, it.x0, it.x1, 0, it.h, it.z0, it.z1, rgb(it.c))
	if body then
		body:SetAttribute("TownId", it.id) -- メッシュが無いときは、この箱が体の見た目も兼ねる（こわれたら TownSmashService が四角の中の当たりの箱を消す）
	end
	K.gable(model, "Brk_" .. it.id, cx, cz, it.h, it.x1 - it.x0 + 0.8, it.z1 - it.z0 + 0.8, 1.8, rgb(it.roof), "z")
	K.box(model, "Brk_" .. it.id, it.x1, it.x1 + 0.06, 0.4, 2.2, it.z0 + 1, it.z1 - 1, Color3.fromRGB(122, 86, 58), { collide = false }) -- 1 階の格子（正面 = 西）
	K.box(model, "Brk_" .. it.id, it.x0 - 0.1, it.x1 + 0.1, 2.4, 2.6, it.z0 - 0.1, it.z1 + 0.1, rgb(it.roof), { collide = false }) -- 1 階の小さな屋根
	-- 夜の窓（2 階の正面）。夕方と夜だけ光る（WorldClockService の Night_*）
	local win = K.box(model, "Night_Brk_" .. it.id, it.x1, it.x1 + 0.07, it.h - 1.3, it.h - 0.5, cz - 1.6, cz + 1.6, Color3.fromRGB(96, 90, 84), { collide = false })
	if win then
		win.Transparency = 1
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			-- 切妻の屋根は名前のうしろに _a・_b が付くので、Brk_<id> にそろえる（TownSmashService が id を読めるように）
			d.Name = string.find(d.Name, "^Night_") and ("Night_Brk_" .. it.id) or ("Brk_" .. it.id)
			d:SetAttribute("TownId", it.id)
		end
	end
end

-- 屋台: 当たりの台（高さ 1.4・ジャンプでこえられる）と、のれんの字。見た目は、上げてあるくり返し部品（Assets.TownProps の yatai_a・yatai_b）を
-- 使い回す。無ければ箱の屋台。ちょうちんは Night_（夕方と夜に光る・色は属性 NightColor）
function BUILD.yatai(K, parent, it, ctx)
	local yaw = it.yaw
	local r = math.rad(yaw)
	local fx, fz = math.sin(r), -math.cos(r) -- 前（客の側）
	local cx, cz = it.x - fx * 0.05, it.z - fz * 0.05
	local props = ctx.props
	local template = props and props:FindFirstChild(it.kind)
	local names = ctx.yataiNames
	local label = names[(it.n - 1) % #names + 1]
	local kitName = (it.kind == "yatai_b") and "t13h_yatai_b" or "t13h_yatai_a"
	local yataiKit = meshKit(kitName)
	if yataiKit then
		-- TOWN-028: 新しい街だけの屋台のメッシュ（前 = 客の側 = くり返し部品と同じ向き・基準点 = 足もとのまん中）。
		-- 夜の灯り（ちょうちんと台のおくの明かり）は別の MeshPart（Night_）。光源の印 NightLight は、この 1 つだけ（屋台 10 台で 10 こ）
		placeMesh(K, ctx.visual, yataiKit, "Yatai_" .. it.n, it.x, it.z, yaw)
		local nightKit = meshKit("Night_" .. kitName)
		if nightKit then
			local lamp = placeMesh(K, ctx.visual, nightKit, "Night_YataiLamp_" .. it.n, it.x, it.z, yaw)
			local all = lamp:GetDescendants()
			table.insert(all, lamp)
			for _, d in ipairs(all) do
				if d:IsA("BasePart") then
					d.Name = "Night_YataiLamp"
					d:SetAttribute("NightColor", LAMP)
					d:SetAttribute("NightLight", true)
				end
			end
		end
		local counter = K.box(parent, "Yatai_Counter", cx - 2.1, cx + 2.1, 0, 1.4, cz - 0.9, cz + 0.9, WOOD, { yaw = yaw, keep = true })
		if counter then
			counter.Transparency = 1
		end
	elseif template and template:IsA("Model") then
		local m = template:Clone()
		m.Name = "Yatai_" .. it.n
		m:PivotTo(CFrame.new(K.w(it.x, 0, it.z)) * CFrame.Angles(0, math.rad(yaw), 0))
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		m.Parent = ctx.visual -- 街の Visual（ちょうちんの Night_* を WorldClockService が見る）
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") and string.find(d.Name, "^Night_") then
				d:SetAttribute("NightLight", true) -- くり返し部品のちょうちん（build_town_props.luau の Night_*）
			end
		end
		local counter = K.box(parent, "Yatai_Counter", cx - 2.1, cx + 2.1, 0, 1.4, cz - 0.9, cz + 0.9, WOOD, { yaw = yaw, keep = true })
		if counter then
			counter.Transparency = 1
		end
	else
		local o = { yaw = yaw, keep = true }
		local deco = { collide = false, keep = true, yaw = yaw }
		K.box(parent, "Yatai_Counter", cx - 2.1, cx + 2.1, 0, 1.4, cz - 0.9, cz + 0.9, WOOD, o)
		-- 屋根（台の上・前へ少し出る）と柱（うしろの 2 本）。yaw -90 なので、局所の x が街の z
		K.box(parent, "Yatai_Roof", it.x - 1.6, it.x + 1.6, 3.6, 3.95, it.z - 2.5, it.z + 2.5, (it.kind == "yatai_a") and Color3.fromRGB(206, 70, 60) or Color3.fromRGB(80, 120, 190), { collide = false, keep = true })
		for _, dz in ipairs({ -2.0, 2.0 }) do
			K.box(parent, "Yatai_Post", it.x + 0.75, it.x + 0.95, 1.4, 3.6, it.z + dz - 0.1, it.z + dz + 0.1, WOOD, deco)
		end
		-- 客のいす（前・低い）
		for _, dz in ipairs({ -1.3, 0, 1.3 }) do
			K.cyl(parent, "Yatai_Stool", it.x - 1.7, it.z + dz, 0, 0.8, 0.6, Color3.fromRGB(196, 60, 50), { collide = false, keep = true })
		end
		local lamp = K.ball(ctx.visual, "Night_YataiLamp", it.x - 1.5, 3.2, it.z + 2.3, 0.9, Color3.fromRGB(232, 64, 50), { collide = false, keep = true })
		if lamp then
			lamp:SetAttribute("NightColor", LAMP)
			lamp:SetAttribute("NightLight", true) -- TOWN-023: 夕方と夜に光らせる印
		end
	end
	local sx, sz = it.x + fx * 1.32, it.z + fz * 1.32
	K.sign(parent, "Yatai_Noren", sx, 4.55, sz, 3.7, 0.8, label, { bg = Color3.fromRGB(46, 58, 102), fg = Color3.fromRGB(250, 246, 236), yaw = yaw })
end

function BUILD.willow(K, parent, it, ctx)
	local props = ctx.props
	local template = props and props:FindFirstChild("willow")
	if template and template:IsA("Model") then
		local m = template:Clone()
		m.Name = "Willow"
		if it.s ~= 1 then
			m:ScaleTo(it.s)
		end
		m:PivotTo(CFrame.new(K.w(it.x, 0, it.z)) * CFrame.Angles(0, math.rad((it.z * 37) % 360), 0))
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
		m.Parent = ctx.visual -- 街の Visual（葉の Season_Willow_* を WorldClockService が見る）
		K.cyl(parent, "Willow_Trunk", it.x, it.z, 0, 3.0, 0.7, WOOD, { trans = 1, keep = true })
	else
		-- 箱の柳（幹と、たれた葉）。葉の名前は Season_Willow_*（季節の色）
		K.cyl(parent, "Willow_Trunk", it.x, it.z, 0, 3.0, 0.7, Color3.fromRGB(122, 92, 66), { keep = true })
		K.blob(ctx.visual, "Season_Willow_Leaf", it.x, 3.6, it.z, 3.2, 2.0, 3.2, Color3.fromRGB(150, 210, 110), { keep = true })
		K.blob(ctx.visual, "Season_Willow_Hang", it.x, 2.4, it.z, 2.4, 2.6, 2.4, Color3.fromRGB(140, 200, 100), { keep = true })
	end
end

function BUILD.rail(K, parent, it)
	-- 川のふちの手すり（高さ 1.0）。柱は 4 studs おき
	K.box(parent, "Rail_Top", it.x - 0.12, it.x + 0.12, 0.9, 1.0, it.z0, it.z1, Color3.fromRGB(200, 196, 186), { keep = true })
	K.box(parent, "Rail_Hit", it.x - 0.15, it.x + 0.15, 0, 0.9, it.z0, it.z1, Color3.fromRGB(200, 196, 186), { trans = 1, keep = true })
	local z = it.z0
	while z <= it.z1 + 1e-6 do
		K.box(parent, "Rail_Post", it.x - 0.1, it.x + 0.1, 0, 0.9, z - 0.1, z + 0.1, Color3.fromRGB(190, 186, 176), { collide = false, keep = true })
		z += 4
	end
end

-- 見た目のメッシュ（kit）と、それがおおう部品の名前
local MESHES = {
	{ kit = "t13h_shrine", name = "Shrine_Mesh", x = -157.5, z = 26, turn = 90, covers = { "Shrine_Haiden", "Shrine_Honden" } },
	{ kit = "t13h_torii_big", name = "Shrine_ToriiMesh", x = -129, z = 26, turn = 90, covers = { "Shrine_Torii" } },
	{ kit = "t13h_torii_gate", name = "Shrine_NorthGateMesh", x = -137, z = 9.2, turn = 0, covers = { "Shrine_NorthGate" } },
	{ kit = "t13h_arcade", name = "Arcade_Mesh", x = -111.2, z = 26, turn = 0, covers = { "Arcade", "@shop" } },
}

Town13Hakata.ARCADE_ID = "t13arcade" -- TOWN-SMASH-ALL-003: 商店街を吹っ飛ばすときの id

function Town13Hakata.build(K, parent: Folder): number
	local ok, layout = pcall(function()
		return require(Shared:WaitForChild("Town13YamakasaLayout", 10)) :: any
	end)
	if not ok or type(layout) ~= "table" or type(layout.hakata) ~= "table" then
		warn("[Town13Hakata] Town13YamakasaLayout を読めない。博多の町は作らない")
		return 0
	end
	local T = Config.FUKUOKA_TOWN
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local ctx = {
		props = assets and assets:FindFirstChild("TownProps"),
		yataiNames = (T and T.TEXT and (T.TEXT.yatai or { T.TEXT.ramen })) or { "ラーメン" },
	}
	local covered: { [string]: boolean } = {}
	-- 見た目は街（FukuokaTown）の直下の Visual に置く（WorldClockService の Night_*・Season_* と、TownSmashService の Visual.Breakables は、
	-- そこだけを探す。Codex PR #176 の P2・TOWN-020 の #178 と同じ形）。この区画のフォルダには当たりと看板だけ
	local town = parent.Parent or parent
	local townVisual = town:FindFirstChild("Visual") or K.folder(town, "Visual")
	local visual = K.folder(townVisual, "Town13Hakata")
	local breakables = townVisual:FindFirstChild("Breakables") or K.folder(townVisual, "Breakables")
	ctx.visual = visual
	ctx.toro = meshKit("t13h_toro")
	for _, m in ipairs(MESHES) do
		local kit = meshKit(m.kit)
		if kit then
			placeMesh(K, visual, kit, m.name, m.x, m.z, m.turn)
			for _, c in ipairs(m.covers) do
				covered[c] = true
			end
		end
	end
	local houseKits = { machiya_a = meshKit("t13h_machiya_a"), machiya_b = meshKit("t13h_machiya_b") }
	local nightKits = { machiya_a = meshKit("Night_t13h_machiya_a"), machiya_b = meshKit("Night_t13h_machiya_b") }
	local saved = K.meshMode
	local hits = K.folder(parent, "Parts")
	local count = 0
	for _, it in ipairs(layout.hakata) do
		local fn = BUILD[it.k]
		if fn then
			local meshed = covered[it.name or ""] == true or (it.k == "shop" and covered["@shop"] == true) or (it.k == "lantern" and ctx.toro ~= nil)
			if it.k == "house" then
				local model = Instance.new("Model")
				model.Name = "Brk_" .. it.id
				model.Parent = breakables
				ctx.houseModel = model
				local kit = houseKits[it.kit]
				if kit then
					-- 町家のメッシュは 8 × 8 の大きさで作ってある（基準点 = 足もとのまん中・正面 = 西を向ける turn 90）
					local cx, cz = (it.x0 + it.x1) / 2, (it.z0 + it.z1) / 2
					placeMesh(K, model, kit, "Brk_" .. it.id, cx, cz, 90, "Brk_" .. it.id)
					local night = nightKits[it.kit]
					if night then -- 夜の窓が別の MeshPart のとき（Assets.Town13 の 1 部品 = 1 MeshPart）
						placeMesh(K, model, night, "Night_Brk_" .. it.id, cx, cz, 90, "Brk_" .. it.id)
					end
					for _, d in ipairs(model:GetDescendants()) do
						if d:IsA("BasePart") then
							d:SetAttribute("TownId", it.id)
						end
					end
					meshed = true
				end
			end
			K.meshMode = meshed -- メッシュがあれば、ここで作る部品は当たりだけ（keep の部品は見せる）
			fn(K, hits, it, ctx)
			count += 1
		end
	end
	K.meshMode = saved
	-- TOWN-SMASH-ALL-003（Ryota 2026-12-15「神社仏閣以外のすべての建物は吹っ飛ばせるようにしてください」）:
	-- 商店街（アーケードの屋根・柱・両がわの店・看板・メッシュ）を 1 けんとして吹っ飛ばせるようにする（属性 TownId と Smashable。
	-- TownSmashService の ②'' が集める）。床の石だたみ（Arcade_Floor）は地面なので残す。お祭りの神社・鳥居・門・灯ろうはこわれない
	-- 名前はどれも Arcade_ で始まる（Town13YamakasaLayout.json の hakata の arcade・shop・sign と、メッシュ Arcade_Mesh）
	local function isArcade(d: BasePart): boolean
		if d.Name == "Arcade_Floor" then
			return false
		end
		return string.find(d.Name, "^Arcade_") ~= nil or d:GetAttribute("Arcade") == true or d:FindFirstAncestor("Arcade_Mesh") ~= nil
	end
	for _, root in ipairs({ hits, visual }) do
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("BasePart") and isArcade(d) then
				d:SetAttribute("TownId", Town13Hakata.ARCADE_ID)
				d:SetAttribute("Smashable", true)
			end
		end
	end
	parent:SetAttribute("ItemCount", count)
	parent:SetAttribute("VisualCount", countParts(visual)) -- 町家の見た目（Visual.Breakables）はほかの区画と同じフォルダなので数えない
	local parts = countParts(parent)
	parent:SetAttribute("PartCount", parts)
	return parts
end

return Town13Hakata
