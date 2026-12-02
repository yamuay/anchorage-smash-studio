-- TOWN-033: 1/13 の新しい街の「博多の寺社」（筥崎宮・住吉神社・楽水園・東長寺）。docs/proposals/town13_shrines/README.md。
-- 櫛田神社は、今の「お祭りの神社」（Town13Hakata）の見た目を差しかえるだけ（t13j_kushida を TOWN-019 が t13h_shrine の名前で組みこむ）なので、ここでは置かない。
--
-- 呼び方: TOWN-019 の組み立て（Town13.luau）が、Town13Layout.ENABLED = true のときだけ Town13Shrines.build(K, parent) を呼ぶ
--   （Town13.AREAS に "Town13Shrines" を足す）。K = TownKit.new(...)（街の座標）・parent = この場所の Folder。戻り値 = 作った部品の数。
--   ほかの区画の物は探さない・消さない。置く場所は、どの区画にも入っていなかった空き地（計画の LOTS に足すのは TOWN-019）:
--   筥崎宮 x -224〜-192・z 0.5〜58 ／ 住吉神社と楽水園 x -224〜-191・z 86〜107.5 ／ 東長寺 x -127〜-90・z 131〜155
--   （TOWN-038: 那珂川から東を 40 だけ左へ動かしたので、ここの x もみんな 40 引いた）
--
-- 見た目は assets/blender/town13_shrines_kit.py の FBX（ReplicatedStorage.Assets.Town13 の MeshPart・基準点 = 足もとのまん中・正面 = Blender の -Y）。
-- メッシュがあれば、当たりは見えない簡単な箱（1 か所 10 こまで）。メッシュが無ければ、その箱を色つきで見せる（今の街と同じやり方）。
-- 地面の板・玉垣・灯ろう・木の幹は、いつも見えるコードの部品（三角形が少ない箱）。木の葉は t13j_crown（画像なし）があれば使う。
-- こわれない（神社・お寺は TownSmash の対象外。Brk_ の名前を付けない）。名前・紋・お札・字は使わない（見える字は作らない）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Town13Shrines = {}

local STONE = Color3.fromRGB(176, 172, 162)
local SAND = Color3.fromRGB(226, 218, 200)
local VERMILION = Color3.fromRGB(200, 70, 56)
local TRUNK = Color3.fromRGB(110, 84, 60)
local LEAF = Color3.fromRGB(74, 120, 70)
local LAMP = Color3.fromRGB(240, 228, 196)
local WALL = Color3.fromRGB(232, 226, 214)

-- 置く物（街の座標・turn = 度。0 = 正面が街の -z）。cols = 当たりの箱（Blender の向きのまま: x0, x1, y0, y1, 高さ z0, z1）
-- 箱は見た目の柱・かべ・建物の本体に合わせた（屋根の軒・高欄・千木などは見た目だけ。門のまん中の通り道は通れる）
Town13Shrines.SITES = {
	-- 筥崎宮（海から参道 → 石の鳥居 → 一の鳥居 → 楼門 → 拝殿と本殿）
	{ kit = "t13j_sumi_torii", name = "Hako_SeaTorii", x = -208, z = 5, turn = 0, color = STONE,
		cols = { { -2.45, -1.95, -0.25, 0.25, 0, 4.4 }, { 1.95, 2.45, -0.25, 0.25, 0, 4.4 } } },
	{ kit = "t13j_hako_torii", name = "Hako_Torii", x = -208, z = 20, turn = 0, color = STONE,
		cols = { { -3.0, -2.2, -0.4, 0.4, 0, 5.6 }, { 2.2, 3.0, -0.4, 0.4, 0, 5.6 } } },
	{ kit = "t13j_hako_romon", name = "Hako_Romon", x = -208, z = 38, turn = 0, color = VERMILION,
		cols = { { -3.4, -1.0, -1.8, 1.8, 0, 5.25 }, { 1.0, 3.4, -1.8, 1.8, 0, 5.25 } } },
	{ kit = "t13j_hako_shaden", name = "Hako_Shaden", x = -208, z = 50, turn = 0, color = WALL,
		cols = { { -4.0, 4.0, -4.5, -0.6, 0, 3.0 }, { -1.2, 1.2, -0.6, 1.3, 0, 2.6 }, { -5.6, 5.6, 1.3, 4.5, 0, 3.3 } } },
	-- 住吉神社（大通りの側に石の鳥居 → 拝殿 → 住吉造の本殿）
	{ kit = "t13j_sumi_torii", name = "Sumi_Torii", x = -215.5, z = 105.6, turn = 180, color = STONE,
		cols = { { -2.45, -1.95, -0.25, 0.25, 0, 4.4 }, { 1.95, 2.45, -0.25, 0.25, 0, 4.4 } } },
	{ kit = "t13j_sumi_shaden", name = "Sumi_Shaden", x = -215.5, z = 96, turn = 180, color = WALL,
		cols = { { -3.0, 3.0, -5.55, -2.3, 0, 2.9 }, { -1.75, 1.75, 0.6, 6.6, 0, 3.3 } } },
	-- 楽水園（博多塀にかこまれた池の庭。門は大通りの側）
	{ kit = "t13j_rakusui", name = "Rakusui", x = -199, z = 96.75, turn = 180, color = STONE,
		cols = {
			{ -7.0, 7.0, 9.9, 10.4, 0, 1.7 }, { -7.0, -6.5, -10.0, 9.9, 0, 1.7 }, { 6.5, 7.0, -10.0, 9.9, 0, 1.7 },
			{ -7.0, -1.5, -10.4, -9.9, 0, 1.7 }, { 1.5, 7.0, -10.4, -9.9, 0, 1.7 }, { 2.9, 5.6, 5.9, 8.6, 0, 2.2 },
		} },
	-- 東長寺（通りの側に朱の山門 → 参道 → 本堂。五重の塔は pagoda_b のまま）
	{ kit = "t13j_tocho_sanmon", name = "Tocho_Sanmon", x = -114, z = 145, turn = -90, color = VERMILION,
		cols = { { -1.65, -1.15, -1.1, 1.1, 0, 3.6 }, { 1.15, 1.65, -1.1, 1.1, 0, 3.6 }, { -4.2, -1.95, -0.25, 0.25, 0, 1.9 }, { 1.95, 4.2, -0.25, 0.25, 0, 1.9 } } },
	{ kit = "t13j_tocho_hondo", name = "Tocho_Hondo", x = -97.5, z = 145, turn = -90, color = WALL,
		cols = { { -5.0, 5.0, -4.0, 4.0, 0, 4.3 }, { -5.8, 5.8, -4.9, 4.6, 0, 0.65 } } },
}

-- 地面の板（見た目だけ・当たりなし）と玉垣・灯ろう（当たりあり・いつも見える）。街の座標 { x0, x1, z0, z1 }
Town13Shrines.GROUND = {
	{ -210, -206, 0.5, 46, SAND }, -- 筥崎宮の参道（海まで）
	{ -222, -194, 41, 57, SAND }, -- 筥崎宮のお庭
	{ -223, -207.5, 87, 107.5, SAND }, -- 住吉神社
	{ -104, -91, 138, 153, SAND }, -- 東長寺
	{ -127, -104, 144, 146, SAND }, -- 東長寺の参道
	{ -206, -192, 86.4, 107.1, Color3.fromRGB(120, 146, 96) }, -- 楽水園の苔
}
Town13Shrines.FENCES = { -- 筥崎宮の玉垣（楼門のところで切れる）
	{ -222, -211.6, 41, 41.4 },
	{ -204.4, -194, 41, 41.4 },
	{ -222, -194, 56.6, 57 },
	{ -222, -221.6, 41.4, 56.6 },
	{ -194.4, -194, 41.4, 56.6 },
}
Town13Shrines.LANTERNS = { { -211, 12 }, { -205, 12 }, { -211, 29 }, { -205, 29 }, { -218.5, 103 }, { -212.5, 103 }, { -110, 147.4 }, { -110, 142.6 } }
-- 木（街の x, z, 大きさ）: 筥崎宮の楠・住吉の楠・楽水園・東長寺
Town13Shrines.TREES = {
	{ -220, 44, 1.6 },
	{ -196, 44, 1.6 },
	{ -220, 55, 1.8 },
	{ -196, 55, 1.8 },
	{ -216, 14, 2.0 },
	{ -200, 28, 1.8 },
	{ -222, 90, 1.7 },
	{ -210, 89, 1.5 },
	{ -197, 104, 1.1 },
	{ -203, 102.5, 1.1 },
	{ -92, 153, 1.5 },
	{ -106, 152, 1.4 },
}

local function meshKit(name: string): BasePart?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local kits = assets and assets:FindFirstChild("Town13")
	local m = kits and kits:FindFirstChild(name)
	if m and m:IsA("BasePart") then
		return m
	end
	return nil
end

local function newPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, visible: boolean, collide: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CanCollide = collide
	p.CanQuery = collide
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Transparency = visible and 0 or 1
	p.Parent = parent
	return p
end

-- 街の座標の軸に平行な箱
local function townBox(K, parent, name, x0, x1, y0, y1, z0, z1, color, collide): Part
	return newPart(parent, name, Vector3.new(x1 - x0, y1 - y0, z1 - z0), CFrame.new(K.w((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)), color, true, collide)
end

function Town13Shrines.build(K, parent: Folder): number
	local n = 0
	local visual = Instance.new("Folder")
	visual.Name = "Visual"
	visual.Parent = parent
	for _, s in ipairs(Town13Shrines.SITES) do
		local pivot = CFrame.new(K.w(s.x, 0, s.z)) * CFrame.Angles(0, math.rad(s.turn), 0)
		local kit = meshKit(s.kit)
		if kit then
			local m = kit:Clone()
			m.Name = s.name
			m.Anchored = true
			m.CanCollide = false
			m.CanQuery = false
			m.CanTouch = false
			m:PivotTo(pivot)
			m.Parent = visual
			n += 1
		end
		-- 当たりの箱: Blender の (x, y, z) は、部品の中で Roblox の (x, z, -y)（assets/studio/build_town13.luau と同じ）
		for i, c in ipairs(s.cols) do
			local size = Vector3.new(c[2] - c[1], c[6] - c[5], c[4] - c[3])
			local offset = CFrame.new((c[1] + c[2]) / 2, (c[5] + c[6]) / 2, -(c[3] + c[4]) / 2)
			local p = newPart(parent, s.name .. "_Col" .. i, size, pivot * offset, s.color, kit == nil, true)
			p:SetAttribute("Site", s.name)
			n += 1
		end
	end
	for i, g in ipairs(Town13Shrines.GROUND) do
		townBox(K, visual, "Shrines_Ground" .. i, g[1], g[2], 0, 0.05, g[3], g[4], g[5], false)
		n += 1
	end
	for i, f in ipairs(Town13Shrines.FENCES) do
		townBox(K, parent, "Hako_Tamagaki" .. i, f[1], f[2], 0, 1.0, f[3], f[4], VERMILION, true)
		n += 1
	end
	for _, l in ipairs(Town13Shrines.LANTERNS) do
		townBox(K, parent, "Shrines_LanternPost", l[1] - 0.22, l[1] + 0.22, 0, 1.5, l[2] - 0.22, l[2] + 0.22, STONE, true)
		townBox(K, visual, "Shrines_LanternHead", l[1] - 0.45, l[1] + 0.45, 1.5, 2.2, l[2] - 0.45, l[2] + 0.45, LAMP, false)
		n += 2
	end
	local crown = meshKit("t13j_crown")
	for _, t in ipairs(Town13Shrines.TREES) do
		local x, z, s = t[1], t[2], t[3]
		townBox(K, parent, "Shrines_TreeTrunk", x - 0.25 * s, x + 0.25 * s, 0, 2.2 * s, z - 0.25 * s, z + 0.25 * s, TRUNK, true)
		local cf = CFrame.new(K.w(x, 3.0 * s, z))
		if crown then
			local c = crown:Clone()
			c.Name = "Shrines_TreeCrown"
			c.Anchored = true
			c.CanCollide = false
			c.CanQuery = false
			c.CanTouch = false
			c.Color = LEAF
			c.Material = Enum.Material.SmoothPlastic
			c.Transparency = 0
			c.Size = Vector3.new(3.0 * s, 2.4 * s, 3.0 * s)
			c:PivotTo(cf)
			c.Parent = visual
		else
			newPart(visual, "Shrines_TreeCrown", Vector3.new(3.0 * s, 2.4 * s, 3.0 * s), cf, LEAF, true, false)
		end
		n += 2
	end
	return n
end

return Town13Shrines
