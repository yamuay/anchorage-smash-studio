-- TOWN-034: 1/13 の新しい街の「天神・大濠・城跡」のランドマーク（福岡城跡・舞鶴公園、福岡市美術館ふう、友泉亭公園ふう、天神地下街の入口）。
-- 見た目は assets/blender/town13_tenjin_kit.py の FBX（ReplicatedStorage.Assets.Town13 の Town13Tenjin・Town13TenjinGreen・Town13TenjinSeason。
-- 基準点 = 街の基準点。TOWN-019 が上げて assets/studio/build_town13.luau の AREAS に足す）。ここは当たり（簡単な箱）と、メッシュの無いときの見た目。
-- 赤れんがの館の作り直し（t13t_redbrick）は、ランドマークの redbrick_b の部品を入れかえるだけ（当たり・置く場所は今のまま）なので、ここでは作らない。
-- 大濠の池・浮見堂・お城のやぐら・天神の大きなビルは、ほかの ID（ここでは作らない・さわらない）。
--
-- 呼び方: TOWN-019 の組み立て（Town13.luau）が、Town13Layout.ENABLED = true のときだけ Town13Tenjin.build(K, parent) を呼ぶ
--   （Town13.AREAS に "Town13Tenjin" を足してもらう）。K = TownKit（街の座標）・parent = このフォルダ。戻り値 = このフォルダに作った部品の数。
-- 見た目のメッシュは街の直下の Visual に置く（WorldClockService が季節の葉 Season_* を探す所）。メッシュがそろっていれば、作るあいだだけ
-- K.meshMode = true にして、ここの部品は見えない当たりだけにする（太宰府・大濠と同じ）。
-- こわせる建物の Brk_ の名前・夜の窓（Night_）・新しい Remote・保存・見える字は、作らない（吹っ飛ぶ建物は TownId と Smashable・下の SMASH）。神社・会社・お店の名前・ロゴ・紋も使わない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Town13Layout = require(Shared:WaitForChild("Town13Layout"))
local TownKit = require(script.Parent.TownKit)

local rgb = TownKit.rgb

local Town13Tenjin = {}

Town13Tenjin.MESHES = { "Town13Tenjin", "Town13TenjinGreen", "Town13TenjinSeason" }

-- 使う場所の外わく（街の座標 { x0, x1, z0, z1 }）。town13_tenjin_kit.py の SITES と同じ。TOWN-019 の重ならない確かめ（gen-town13-*.py）に足してもらう
Town13Tenjin.SITES = {
	castle = { 55.6, 69.4, 138.3, 153.4 }, -- 城跡（お城のやぐら yagura のすぐうしろ・西鉄ふうの高架の柱の手前）
	museum = { 192, 218, 166, 184 }, -- 美術館（大濠の池の区画の南東のかどの外）
	garden = { 225, 255, 170, 198 }, -- 友泉亭（大濠の南）
	entrance1 = { -11.6, -9.0, 109.3, 110.6 }, -- 地下街の入口（大通りの歩道）
	entrance2 = { -4.2, -1.6, 109.3, 110.6 },
	entrance3 = { -11.6, -9.0, 119.4, 120.7 },
}

local STONE = rgb(196, 192, 182)
local WHITE = rgb(244, 240, 230)
local TILE = rgb(78, 80, 88)
local DARK = rgb(60, 62, 68)
local GRASS = rgb(126, 176, 104)
local BRICK = rgb(176, 112, 76)
local GLASS = rgb(150, 190, 210)
local METAL = rgb(200, 202, 206)
local WATER = rgb(70, 140, 175)
local GOLD = rgb(222, 184, 80)

local function countParts(root: Instance): number
	local n = 0
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local function meshTemplates(): { Instance }?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local lib = assets and assets:FindFirstChild("Town13")
	if not lib then
		return nil
	end
	local out = {}
	for _, name in ipairs(Town13Tenjin.MESHES) do
		local m = lib:FindFirstChild(name)
		if not (m and (m:IsA("Model") or m:IsA("BasePart"))) then
			return nil
		end
		table.insert(out, m)
	end
	return out
end

-- TOWN-SMASH-ALL-003（Ryota 2026-12-15「神社仏閣以外のすべての建物は吹っ飛ばせるようにしてください」）:
-- 美術館の棟・友泉亭の大広間と茶室・地下街の入口（3 つで 1 けん）を吹っ飛ばせるようにする（属性 TownId と Smashable。TownSmashService の ②'' が集める）。
-- 見た目は town13_tenjin.fbx の別の MeshPart（Town13Tenjin_Museum・_GardenHall・_Chika）。前の 1 つにまとまったメッシュのままなら、
-- 見た目が見つからないので、こわれない（当たりだけ付けても ②'' と ④ で外れる）。城跡（石垣・門・塀）・庭・池は建物ではないので付けない
Town13Tenjin.SMASH = {
	t13museum = { mesh = "Town13Tenjin_Museum", parts = { Museum_WingA = true, Museum_WingB = true, Museum_Lobby = true } }, -- 美術館の棟
	t13garden = { mesh = "Town13Tenjin_GardenHall", parts = { Garden_Hall = true, Garden_HallRoof = true, Garden_Tea = true } }, -- 庭の大広間と茶室
	t13chika = { mesh = "Town13Tenjin_Chika", parts = { Chika_Entrance = true } }, -- 地下街の入口 3 つ
}
local function tagSmash(root: Instance)
	local all = root:GetDescendants()
	table.insert(all, root)
	for _, d in ipairs(all) do
		if d:IsA("BasePart") then
			for id, s in pairs(Town13Tenjin.SMASH) do
				if s.parts[d.Name] or string.find(d.Name, "^" .. s.mesh) then
					d:SetAttribute("TownId", id)
					d:SetAttribute("Smashable", true)
				end
			end
		end
	end
end

-- 見た目のメッシュを街の Visual に置く（基準点 = 街の基準点）。区画のフォルダの中には置かない（季節の色をかける所が Visual だけのため）
local function placeVisual(K, parent: Instance, templates: { Instance })
	local town = parent.Parent or parent
	local visual = town:FindFirstChild("Visual") or K.folder(town, "Visual")
	local origin = CFrame.new(K.w(0, 0, 0))
	for _, t in ipairs(templates) do
		local m = t:Clone()
		if m:IsA("Model") or m:IsA("BasePart") then
			(m :: PVInstance):PivotTo(origin)
		end
		tagSmash(m)
		m.Parent = visual
	end
end

-- ---- 福岡城跡・舞鶴公園（本丸の石垣・天守台・小天守台・石段・門・塀） ----
local function castle(K, f, withTrees: boolean)
	local s = Town13Tenjin.SITES.castle
	K.box(f, "Castle_Honmaru", s[1], s[2], 0, 1.92, s[3], s[4], STONE)
	K.box(f, "Castle_Grass", s[1] + 0.42, s[2] - 0.42, 1.92, 1.95, s[3] + 0.42, s[4] - 0.42, GRASS, { collide = false })
	K.box(f, "Castle_Tenshudai", 59.2, 65.8, 1.92, 4.6, 143.2, 149.8, STONE)
	K.box(f, "Castle_Kotenshu", 66.0, 68.5, 1.92, 3.7, 144.1, 147.9, STONE)
	for i = 0, 2 do -- 石段 3 段（メッシュと同じ）
		K.box(f, "Castle_Step", 61.6, 63.4, 1.92, 1.92 + (4.6 - 1.92) * (i + 1) / 3, 140.2 + 0.93 * i, 143.3, STONE)
	end
	K.box(f, "Castle_Gate", 55.9, 57.85, 1.92, 3.85, 147.0, 151.0, WHITE)
	K.box(f, "Castle_GateRoof", 55.7, 57.9, 3.85, 4.5, 146.9, 151.1, TILE, { collide = false })
	K.box(f, "Castle_WallE", 68.55, 68.85, 1.92, 2.52, 138.6, 152.6, WHITE)
	K.box(f, "Castle_WallS", 56.4, 68.85, 1.92, 2.52, 152.6, 152.9, WHITE)
	if withTrees then
		for _, p in ipairs({ { 57.6, 140.4 }, { 65.8, 140.0 }, { 60.6, 152.0 }, { 64.6, 152.0 } }) do
			K.tree(f, p[1], p[2], "sakura", 0.4, 1.92)
		end
	end
end

-- ---- 福岡市美術館ふう（台・石段・2 つの棟・ガラスのロビー・広場のオブジェ） ----
local function museum(K, f, withTrees: boolean)
	K.box(f, "Museum_Plaza", 192.5, 217.5, 0, 0.05, 166, 169.6, STONE, { collide = false })
	K.box(f, "Museum_Podium", 193.5, 216.5, 0, 0.55, 169.0, 183.5, STONE)
	for i = 0, 2 do
		K.box(f, "Museum_Step", 202.0, 208.0, 0, 0.55 * (i + 1) / 3, 167.6 + 0.47 * i, 169.0, STONE)
	end
	K.box(f, "Museum_WingA", 194.2, 204.5, 0.55, 3.75, 170.6, 183.0, BRICK)
	K.box(f, "Museum_WingB", 207.5, 216.2, 0.55, 3.15, 172.0, 183.0, BRICK)
	K.box(f, "Museum_Lobby", 204.4, 207.6, 0.55, 2.55, 171.4, 181.6, GLASS, { trans = 0.3 })
	K.box(f, "Museum_Art", 196.4, 197.9, 0.05, 2.0, 167.0, 168.4, GOLD)
	if withTrees then
		for _, x in ipairs({ 193.6, 199.8, 210.4, 216.4 }) do
			K.tree(f, x, 167.5, "round", 0.45)
		end
	end
end

-- ---- 友泉亭公園ふう（白い塀・門・大広間・茶室・池） ----
local function garden(K, f, withTrees: boolean)
	local x0, x1, z0, z1, t = 225, 255, 170, 198, 0.4
	K.box(f, "Garden_Lawn", x0 + t, x1 - t, 0, 0.03, z0 + t, z1 - t, GRASS, { collide = false })
	local walls = { { x0, x0 + t, z0, z1 }, { x1 - t, x1, z0, z1 }, { x0 + t, x1 - t, z1 - t, z1 }, { x0 + t, 238.6, z0, z0 + t }, { 241.4, x1 - t, z0, z0 + t } }
	for _, w in ipairs(walls) do
		K.box(f, "Garden_Wall", w[1], w[2], 0, 0.85, w[3], w[4], WHITE)
	end
	for _, x in ipairs({ 238.75, 241.25 }) do -- 門の柱（見た目だけ。通れる）
		K.box(f, "Garden_GatePost", x - 0.15, x + 0.15, 0, 1.25, z0 + 0.05, z0 + 0.35, DARK, { collide = false })
	end
	K.box(f, "Garden_GateRoof", 238.1, 241.9, 1.25, 1.6, z0 - 0.45, z0 + 0.85, TILE, { collide = false })
	K.box(f, "Garden_Hall", 227.0, 238.0, 0, 1.35, 187.0, 195.5, WHITE)
	K.box(f, "Garden_HallRoof", 226.6, 238.4, 1.35, 2.2, 186.6, 195.9, TILE, { collide = false })
	K.box(f, "Garden_Tea", 240.0, 243.6, 0, 0.95, 191.6, 195.0, WHITE)
	K.box(f, "Garden_Pond", 236.0, 251.0, 0.03, 0.07, 176.5, 184.5, WATER, { collide = false })
	if withTrees then
		for _, p in ipairs({ { 231.0, 175.0 }, { 252.0, 172.6 }, { 253.0, 186.6 } }) do
			K.tree(f, p[1], p[2], "maple", 0.4)
		end
	end
end

-- ---- 天神地下街の入口（ガラスの屋根の小さな入口。中へは入れない＝箱 1 つの当たり） ----
local function entrances(K, f)
	for i = 1, 3 do
		local s = Town13Tenjin.SITES["entrance" .. i]
		K.box(f, "Chika_Entrance", s[1] + 0.05, s[2] - 0.05, 0, 1.25, s[3] + 0.05, s[4] - 0.05, METAL, { trans = 0.2 })
	end
end

-- K = TownKit（TOWN-019 の組み立てが作る）・parent = このフォルダ。戻り値 = このフォルダに作った部品の数（見た目のメッシュは Visual に置くので入れない）
function Town13Tenjin.build(K: any, parent: Folder): number
	if Town13Layout.ENABLED ~= true then
		return 0
	end
	local templates = meshTemplates()
	local mesh0 = K.meshMode
	K.meshMode = templates ~= nil
	local ok, err = pcall(function()
		local withTrees = templates == nil -- メッシュがあるときは、木もメッシュ（K.tree の幹の当たりは作らない）
		castle(K, K.folder(parent, "Castle"), withTrees)
		museum(K, K.folder(parent, "Museum"), withTrees)
		garden(K, K.folder(parent, "Garden"), withTrees)
		entrances(K, K.folder(parent, "Chika"))
	end)
	K.meshMode = mesh0
	if not ok then
		error(err, 0)
	end
	tagSmash(parent)
	if templates then
		placeVisual(K, parent, templates)
	end
	return countParts(parent)
end

return Town13Tenjin
