-- TOWN-MALL-001: 1/13 の新しい街の「ショッピングモール」（博多区那珂・竹下駅の近くの大きな商業施設のふんいき）と、前の広場のロボの台。
-- Ryota 2026-12-09「ららぽーと福岡をジオラマに追加して、ガンダムも配置して…」。
-- プロジェクトの決まり（FUKUOKA LANDMARKS・2026-12-01）どおり、許可は取らず、ロゴ・看板の名前・特徴的な形はまねない。
-- 公開された数字（店の棟 地上 5 階・立体駐車場 地上 7 階）から「5 階の横長の白い棟・まん中の大きなガラスの入口とひさし・木の色のたてルーバー・
-- 西のかどのガラスの塔・屋上の駐車場・うしろの立体駐車場・前の広場とだ円の芝生」という形にした（Ryota 2026-12-09「すべてのランドマークは本物のように
-- クオリティの高いものを Blender で再現して取り込むようにして」→ 見た目は Blender の assets/blender/town13_mall_kit.py・t13s_mall.fbx）。
-- 見た目: ReplicatedStorage.Assets.Town13 の Model「Town13Mall」（t13s_mall.fbx・基準点 = 街の基準点・画像の組 dazaifu）があれば街の直下の Visual に置き、
--   ここで作る建物の箱は当たりだけ（見えない）にする。無ければ、箱をそのまま色つきで見せる（メッシュのない街と同じやり方）。
--   広場の敷石・ロボの台・入口の上の看板は、どちらのときも Luau の部品（当たりと見た目）。
-- 広場の台に立つロボは TownRobotService（TOWN-ROBOT-001・オリジナルのロボ「ナカマル」）が置く。ここは台と広場だけ。
-- 呼ぶのは TOWN-019 の Town13.luau（Town13.AREAS に "Town13Mall" を足すと build が呼ばれる）。Town13Layout.ENABLED が false なら何も作らない。
-- 置き場所（MALL-MOVE-SE-001 の前）: 南の道（z 156〜163・x −110 まで）の先の空き地（x −111〜−74・z 164〜242）。今は MOVE の所。那珂川〔z 〜155.5 で終わる〕の南のはしの先、空港の区画〔x 〜−112〕の西、
--   春日神社〔x −72〜〕の東。博多駅の南で春日の手前という、実物（竹下駅の近く）と同じならび。ほかの区画・車の道すじ・高架・飛行機の通り道〔x −457〜−158〕とは重ならない。
-- 部品はすべて Anchored・CanTouch なし。棟と立体駐車場は吹っ飛ばせる（TOWN-SMASH-ALL-003・下の SMASH）。新しい Remote・保存はない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Town13Layout = require(Shared:WaitForChild("Town13Layout"))
local Config = require(Shared:WaitForChild("Config")) -- MALL-ROBOT-REAL-001: WORLD_CLOCK.PHASES（夜のライト）
local TownKit = require(script.Parent.TownKit)

local rgb = TownKit.rgb

local Town13Mall = {}

-- 置き場所（動かす前の街の座標）。x0 が東（博多の側）・x1 が西（那珂川の側）・z0 が北（南の道の側）。
-- この下の LOT・ROBOT・COLLIDERS と見た目の FBX（t13s_mall.fbx）は、動かす前の場所の数字のまま。作ったあとで MOVE だけずらす。
Town13Mall.LOT = { x0 = -111.0, x1 = -74.0, z0 = 164.0, z1 = 242.0 }

-- MALL-MOVE-SE-001（Ryota 2026-12-12「モールごと南東へ移動させて」）: 博多駅のすぐ南に見えたので、本物（博多駅から南へ約 2.3 km）に近づけて
-- 都市高速の環状線〔z 248〕の南へ。区画は Town13Layout.LOTS.mall（x −103〜−66・z 256〜334）。南の道からは歩道（LOTS.mallWalk）で高架の下をくぐる。
-- 動かす前の数字が春日神社の地区（Town13Districts の part・x −72〜）に入らないよう、地区のずれ（K.w）は使わず、ここで同じ量だけずらす
Town13Mall.MOVE = Town13Layout.MALL_MOVE

-- 動かす前の街の座標 → 動かしたあとの街の座標
function Town13Mall.moved(x: number, z: number): (number, number)
	return x + Town13Mall.MOVE.dx, z + Town13Mall.MOVE.dz
end

-- Roblox の位置で足す量（街の z は Roblox の −Z）
function Town13Mall.offset(): Vector3
	return Vector3.new(Town13Mall.MOVE.dx, 0, -Town13Mall.MOVE.dz)
end

-- ロボの台の上（TownRobotService が読む）。y = 台の上の面。ロボは北（南の道・ジムの側）を向いて立つ
Town13Mall.ROBOT = { x = -92.5, z = 175.0, y = 0.35 }

-- 当たりの箱 { 名前, x0, x1, y0, y1, z0, z1 }（y = 高さ）。assets/meshes/town13/t13s_kit.json の colliders と同じ（town13_mall_kit.py が確かめる）
Town13Mall.COLLIDERS = {
	{ "Mall_Body", -110.0, -75.0, 0.0, 9.0, 187.0, 226.0 },
	{ "Mall_Tower", -78.5, -74.6, 0.0, 11.3, 186.4, 192.0 },
	{ "Mall_Canopy", -101.0, -84.0, 3.5, 3.8, 183.4, 187.0 },
	{ "Mall_Parapet", -110.0, -75.0, 9.0, 9.5, 187.0, 187.35 },
	{ "Mall_Parapet", -110.0, -75.0, 9.0, 9.5, 225.65, 226.0 },
	{ "Mall_Parapet", -110.0, -109.65, 9.0, 9.5, 187.35, 225.65 },
	{ "Mall_Parapet", -75.35, -75.0, 9.0, 9.5, 187.35, 225.65 },
	{ "Mall_Parking", -110.0, -88.0, 0.0, 11.79, 228.5, 241.0 },
	{ "Mall_Door", -96.55, -94.45, 0.0, 1.68, 184.95, 187.0 }, -- MALL-ROBOT-REAL-001: 入口の回転ドア（すりぬけないように）
	{ "Mall_Door", -90.55, -88.45, 0.0, 1.68, 184.95, 187.0 },
}

-- メッシュが無いときの色（当たりの箱をそのまま見せる）
local FALLBACK = {
	Mall_Body = rgb(232, 226, 214),
	Mall_Tower = rgb(120, 168, 196),
	Mall_Canopy = rgb(240, 238, 232),
	Mall_Parapet = rgb(240, 238, 232),
	Mall_Parking = rgb(196, 196, 192),
}

local PAVE = rgb(196, 188, 174) -- 広場の敷石
local PAVE2 = rgb(176, 168, 156)
local PAD = rgb(170, 174, 178)
local DARK = rgb(72, 76, 84)

local function lib(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	return assets and assets:FindFirstChild("Town13")
end

local function count(folder: Instance): number
	local n = 0
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

-- 広場の敷石とロボの台（どちらのときも見せる・当たりあり）
local function plaza(K, parent: Folder)
	local L = Town13Mall.LOT
	K.box(parent, "Plaza", L.x0, L.x1, 0, 0.06, L.z0, 186.9, PAVE, { keep = true, mat = Enum.Material.Slate })
	for i = 0, 5 do
		local z = 165.5 + i * 3.4
		K.box(parent, "Plaza_Band", -98.5, L.x1 - 0.5, 0.06, 0.075, z, z + 0.5, PAVE2, { collide = false, keep = true })
	end
	local R = Town13Mall.ROBOT
	K.cyl(parent, "RobotPad", R.x, R.z, 0, 0.2, 9, PAD, { keep = true, mat = Enum.Material.Concrete })
	K.cyl(parent, "RobotPad_Top", R.x, R.z, 0.2, R.y, 7.4, DARK, { keep = true, mat = Enum.Material.Metal })
	for i = 0, 7 do -- 台のまわりの小さな光（見た目だけ）
		local a = i * math.pi / 4
		K.cyl(parent, "RobotPad_Light", R.x + math.cos(a) * 4.1, R.z + math.sin(a) * 4.1, 0.2, 0.3, 0.4, rgb(255, 214, 120),
			{ collide = false, keep = true, mat = Enum.Material.Neon })
	end
	-- MALL-ROBOT-REAL-001: 実物大のロボの像らしい台（Ryota 2026-12-11「2つとも進めて」）。
	-- 台のまわりの低い石のふち（当たりなし・上に乗れる高さにしない）と、ななめ前の 4 つのライトの箱。
	-- ライトの箱の SpotLight は、夕方と夜だけ（WorldPhase の LANTERNS と同じ）ロボを下から照らす。影なし・4 つだけ。
	K.cyl(parent, "RobotPad_Rim", R.x, R.z, 0, 0.12, 10.4, PAVE2, { collide = false, keep = true, mat = Enum.Material.Slate })
	for i = 0, 3 do
		local a = math.pi / 4 + i * math.pi / 2
		local lx, lz = R.x + math.cos(a) * 5.9, R.z + math.sin(a) * 5.9
		local box = K.box(parent, "RobotPad_Uplight", lx - 0.35, lx + 0.35, 0, 0.35, lz - 0.35, lz + 0.35, DARK,
			{ collide = false, keep = true, mat = Enum.Material.Metal })
		if box then
			-- 台のまん中の、ロボの胸くらいの高さ（約 6 studs）へ向ける
			local target = K.w(R.x, 6, R.z)
			box.CFrame = CFrame.lookAt(box.Position, target)
			local light = Instance.new("SpotLight")
			light.Name = "RobotUplight"
			light.Face = Enum.NormalId.Front
			light.Angle = 50
			light.Range = 16
			light.Brightness = 2.5
			light.Color = Color3.fromRGB(255, 236, 210)
			light.Shadows = false
			light.Enabled = false
			light.Parent = box
		end
	end
	-- 入口の上の看板（名前はなく「ショッピングモール」とだけ）
	K.sign(parent, "Mall_Sign", -92.5, 7.75, 186.4, 7.0, 0.8, "ショッピングモール", { bg = rgb(250, 248, 242), fg = rgb(60, 80, 110) })
end

-- MALL-ROBOT-REAL-001: ロボを照らす SpotLight を、夕方と夜（Config.WORLD_CLOCK.PHASES[今].LANTERNS）だけ点ける。
-- 今の時間帯は WorldClockService が ReplicatedStorage の属性 WorldPhase に書く。区画を作り直したら、前のつなぎを切る
local uplightConn: RBXScriptConnection? = nil
function Town13Mall.watchUplights(parent: Instance)
	if uplightConn then
		uplightConn:Disconnect()
		uplightConn = nil
	end
	local lights = {}
	for _, d in ipairs(parent:GetDescendants()) do
		if d:IsA("SpotLight") and d.Name == "RobotUplight" then
			table.insert(lights, d)
		end
	end
	if #lights == 0 then
		return
	end
	local function apply()
		local wc = Config.WORLD_CLOCK
		local phase = ReplicatedStorage:GetAttribute("WorldPhase")
		local on = wc ~= nil and wc.PHASES ~= nil and type(phase) == "string" and (wc.PHASES[phase] or {}).LANTERNS == true
		for _, l in ipairs(lights) do
			l.Enabled = on
		end
	end
	apply()
	local conn = ReplicatedStorage:GetAttributeChangedSignal("WorldPhase"):Connect(apply)
	uplightConn = conn
	-- 区画が消されたまま作り直されないときも、つなぎを残さない（Codex 指摘）
	parent.Destroying:Connect(function()
		conn:Disconnect()
		if uplightConn == conn then
			uplightConn = nil
		end
	end)
end

-- TOWN-SMASH-ALL-003（Ryota 2026-12-15「神社仏閣以外のすべての建物は吹っ飛ばせるようにしてください」）:
-- モールの棟と立体駐車場を、それぞれ 1 けんとして吹っ飛ばせるようにする（属性 TownId と Smashable。TownSmashService の ②'' が集める）。
-- 広場の敷石・ロボの台・ロボ（TownRobotService）は建物ではないので付けない
Town13Mall.SMASH = {
	t13mall = true, -- ショッピングモールの棟（入口の看板もいっしょ）
	t13mallpark = true, -- うしろの立体駐車場
}
local function smashIdOf(name: string): string?
	if name == "Mall_Parking" or string.find(name, "^Town13Mall_Parking") then
		return "t13mallpark"
	end
	if name == "Mall_Sign" or string.find(name, "^Mall_") or string.find(name, "^Town13Mall_Building") then
		return "t13mall"
	end
	return nil
end
local function tagSmash(root: Instance)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			local id = smashIdOf(d.Name)
			if id then
				d:SetAttribute("TownId", id)
				d:SetAttribute("Smashable", true)
			end
		end
	end
end
Town13Mall.smashIdOf = smashIdOf

-- K = TownKit（TOWN-019 の組み立てが作る）・parent = この区画の Folder。戻り値 = このフォルダに作った部品の数
function Town13Mall.build(K: any, parent: Folder): number
	if Town13Layout.ENABLED ~= true then
		return 0
	end
	local l = lib()
	local mesh = l and l:FindFirstChild("Town13Mall")
	if mesh and not (mesh:IsA("Model") or mesh:IsA("BasePart")) then
		mesh = nil
	end
	local mesh0 = K.meshMode
	local ok, err = pcall(function()
		K.meshMode = false
		plaza(K, K.folder(parent, "MallPlaza"))
		K.meshMode = mesh ~= nil -- メッシュがあれば、建物の箱は当たりだけ（見えない）
		local f = K.folder(parent, "MallBuilding")
		for _, b in ipairs(Town13Mall.COLLIDERS) do
			K.box(f, b[1], b[2], b[3], b[4], b[5], b[6], b[7], FALLBACK[b[1]] or FALLBACK.Mall_Body)
		end
	end)
	K.meshMode = mesh0
	if not ok then
		error(err, 0)
	end
	-- MALL-MOVE-SE-001: 動かす前の場所に作った部品を、MOVE だけずらす
	local off = Town13Mall.offset()
	for _, d in ipairs(parent:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CFrame += off
		end
	end
	Town13Mall.watchUplights(parent)
	local building = parent:FindFirstChild("MallBuilding")
	if building then
		tagSmash(building)
	end
	local plazaFolder = parent:FindFirstChild("MallPlaza")
	local sign = plazaFolder and plazaFolder:FindFirstChild("Mall_Sign")
	if sign then
		-- 入口の上の看板も棟といっしょに消える（看板の下の部品も含めて）
		for _, d in ipairs({ sign, table.unpack(sign:GetDescendants()) }) do
			if d:IsA("BasePart") then
				d:SetAttribute("TownId", "t13mall")
				d:SetAttribute("Smashable", true)
			end
		end
	end
	if mesh then
		-- 置き場所は街（FukuokaTown）の直下の Visual（Town13Kasuga と同じ）
		local town = parent.Parent or parent
		local visual = town:FindFirstChild("Visual") or K.folder(town, "Visual")
		local m = mesh:Clone()
		m:PivotTo(CFrame.new(K.w(0, 0, 0) + off))
		tagSmash(m)
		m.Parent = visual
	end
	return count(parent)
end

return Town13Mall
