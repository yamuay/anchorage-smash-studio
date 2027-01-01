-- TOWN-019: 1/13 の福岡の街を組み立てる（docs/proposals/TOWN_REPLACE_2026-12-01.md）。見た目と当たりだけ（ゲームの状態・保存・通信にはさわらない）。
-- FukuokaTown.build が、Town13Layout.ENABLED = true のときだけ呼ぶ（陸・海・外の壁・扉は、今までと同じ FukuokaTown のコードが作る）。
-- 置く場所: src/shared/Town13Town.json（scripts/gen-town13-town.py が作る）。当たりの形: src/shared/Town13Colliders.json（部品の基準点から見た studs）。
-- 見た目: ReplicatedStorage.Assets.Town13（assets/studio/build_town13.luau が Studio で作る・1 つの部品 = 1 つの MeshPart。基準点は PivotOffset）。
--   部品が place に無いときは、当たりの箱をそのまま色つきで見せる（街が見えなくならないように）。
-- 名前: 見た目は Brk_<id>（Visual の中）、当たりは Town13_<id>（TOWN-023 のこわせる街が id で探す）。id は公開したあとは変えない。
-- ほかの ID の場所（太宰府・大濠・博多の町）は、Town13Dazaifu などのモジュールがあれば build(K, parent) を呼ぶ。無い物はとばす。
-- 座標は街の座標（TownKit）: x = 扉を出て右が＋・z = 扉から前へが＋。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("Town13Layout"))
local Town = require(Shared:WaitForChild("Town13Town")) :: any
local Shapes = require(Shared:WaitForChild("Town13Colliders")) :: any
local TownKit = require(script.Parent.TownKit)

local rgb = TownKit.rgb

local Town13 = {}

-- ほかの ID が作る場所（あれば呼ぶ）
Town13.AREAS = {
	"Town13Dazaifu", "Town13Ohori", "Town13Hakata", "Town13Play", "Town13Shrines", "Town13Coast",
	"Town13Kamado", "Town13Kasuga", "Town13Tenjin", "Town13River",
	"Town13Highway", -- TOWN-040: 都市高速（環状線ふう）の高架
	"Town13Mall", -- TOWN-MALL-001: 那珂（竹下駅の近く）のショッピングモールと、ロボ「ナカマル」の台のある広場
	"Town13LM100", -- TOWN-LM100: 福岡市のランドマーク 100 の新しい 74 か所（ジムからの距離どおり）
	"Town13Expanded", -- EXPAND-AREAS-001: 春日市・那珂川市・糸島市・糟屋郡の基本エリア
}

-- 見えない壁の外の遠景（行けない所。見た目だけで当たりなし・影なし）。kit = Assets.Town13 の部品・x, z = 街の座標・turn = 向き（度）
-- 海の中道とマリンワールド（TOWN-035・PR #212）: 百道の浜から北を見たとき、湾の向こうに見える細長い砂州
Town13.FAR = {
	{ kit = "t13m_uminaka", x = -85, z = -177, turn = 0 },
	{ kit = "t13m_marine", x = -85, z = -177, turn = 0 },
}

local ROAD = rgb(72, 74, 80) -- LOOK-REAL-001: 実際のアスファルトに近い色（地面より暗く）。前: (96, 99, 106)
local STREET = rgb(88, 90, 96) -- 前: (112, 115, 121)
local PAINT = rgb(236, 236, 230)
local FALLBACK = { landmark = rgb(206, 212, 216), filler = rgb(190, 186, 176), house = rgb(200, 180, 160) } -- 部品が無いときの色
local DASH, GAP_Z = 1.65, 0.3 -- 大通りの線の長さ・横断歩道の白い線の太さ（すき間も同じ）
local FILLER_ROOF = rgb(170, 172, 170)
local WALKWAY = rgb(150, 142, 132) -- LOOK-REAL-001 段階 2: 歩道の敷石（福岡の大通りの、灰色がかった茶色のブロック）
local CURB = rgb(198, 198, 192) -- 縁石（白っぽいコンクリート）

-- 見えない当たり（visible = true なら、部品が無いときの代わりに見せる）
local function solid(part: BasePart, size: Vector3, cf: CFrame, id: string, parent: Instance, color: Color3?)
	part.Name = "Town13_" .. id
	part:SetAttribute("TownId", id)
	part.Anchored = true
	part.CanTouch = false
	part.CastShadow = color ~= nil
	part.Transparency = if color then 0 else 1
	part.Color = color or Color3.new(1, 1, 1)
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = cf
	part.Parent = parent
end

-- 部品 1 つ分の当たり。shapes は Town13Colliders.json の 1 つ分（x = 横・y = 高さ・z = おく。Blender の向き）。
-- 形 = box・cyl・prism・ramp・tri（tri は丘の山はだの三角形。TOWN-LM100 の lm100_*_kit.json の colliders で使う）。
-- base = 部品の基準点と向き。戻り値: 作った数
local function addColliders(id: string, shapes: { any }, base: CFrame, parent: Instance, color: Color3?): number
	local n = 0
	local function add(part: BasePart, size: Vector3, cf: CFrame)
		solid(part, size, base * cf, id, parent, color)
		n += 1
	end
	local function at(x: number, y: number, z: number): Vector3
		return Vector3.new(x, y, -z)
	end
	for _, s in shapes do
		if s.k == "box" then
			local size = Vector3.new(s.x[2] - s.x[1], s.y[2] - s.y[1], s.z[2] - s.z[1])
			local middle = at((s.x[1] + s.x[2]) / 2, (s.y[1] + s.y[2]) / 2, (s.z[1] + s.z[2]) / 2)
			add(Instance.new("Part"), size, CFrame.new(middle) * CFrame.Angles(0, math.rad(s.yaw or 0), 0))
		elseif s.k == "cyl" then
			local part = Instance.new("Part")
			part.Shape = Enum.PartType.Cylinder
			add(part, Vector3.new(s.y[2] - s.y[1], s.d, s.d), CFrame.new(at(s.at[1], (s.y[1] + s.y[2]) / 2, s.at[2])) * CFrame.Angles(0, 0, math.pi / 2))
		elseif s.k == "prism" then -- 三角柱 = くさび 2 つ（yaw = 180 なら、とがった先が反対を向く）
			for _, side in { 1, -1 } do
				local middle = CFrame.new(at(s.at[1], (s.y[1] + s.y[2]) / 2, s.at[2])) * CFrame.Angles(0, math.rad(s.yaw or 0), 0)
				local offset = Vector3.new(side * s.half / 2, 0, 0)
				local cf = middle * CFrame.fromMatrix(offset, Vector3.new(0, side, 0), Vector3.new(side, 0, 0), Vector3.new(0, 0, -1))
				add(Instance.new("WedgePart"), Vector3.new(s.y[2] - s.y[1], s.half, s.depth), cf)
			end
		elseif s.k == "tri" then -- 丘の山はだの三角形（上の面 = a・b・c、下へ t のあつさ）。くさび 2 つ（Town13Dazaifu.luau の tri3 と同じ考え）
			local A, Bv, C = at(s.a[1], s.a[2], s.a[3]), at(s.b[1], s.b[2], s.b[3]), at(s.c[1], s.c[2], s.c[3])
			local ab, ac, bc = Bv - A, C - A, C - Bv
			local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
			if abd >= acd and abd >= bcd then
				C, A = A, C
			elseif acd >= bcd and acd >= abd then
				A, Bv = Bv, A
			end
			ab, ac, bc = Bv - A, C - A, C - Bv
			if ac:Cross(ab).Magnitude > 1e-6 then
				local right = ac:Cross(ab).Unit
				local up = bc:Cross(right).Unit
				local back = bc.Unit
				local height = math.abs(ab:Dot(up))
				local down = (if right.Y > 0 then -right else right) * (s.t / 2)
				add(Instance.new("WedgePart"), Vector3.new(s.t, height, math.abs(ab:Dot(back))), CFrame.fromMatrix((A + Bv) / 2 + down, right, up, back))
				add(Instance.new("WedgePart"), Vector3.new(s.t, height, math.abs(ac:Dot(back))), CFrame.fromMatrix((A + C) / 2 + down, -right, up, -back))
			end
		elseif s.k == "ramp" then
			local a, b = at(s.a[1], s.a[2], s.a[3]), at(s.b[1], s.b[2], s.b[3])
			add(Instance.new("Part"), Vector3.new(s.w, s.t, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -s.t / 2, 0))
		else
			error("知らない当たりの形: " .. tostring(s.k))
		end
	end
	return n
end
Town13.addColliders = addColliders -- TOWN-LM100: Town13LM100 も同じ形（box・cyl・ramp・tri）の当たりを作る

-- 見た目の部品を 1 つ置く。無ければ false
local function put(library: Instance?, kit: string, id: string, base: CFrame, parent: Instance): boolean
	local template = library and library:FindFirstChild(kit)
	if not (template and template:IsA("BasePart")) then
		return false
	end
	local part = template:Clone()
	part.Name = "Brk_" .. id
	part:SetAttribute("TownId", id)
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part:PivotTo(base)
	part.Parent = parent
	return true
end

-- 夜の窓（Night_<kit>）を、建物と同じ場所に置く。昼は見えない（夕方と夜に WorldClockService が光らせる）。
-- 部品が無い種類（家など）は何もしない。名前 Night_Brk_<id> で、TownSmashService が建物といっしょに消す
local function putNight(library: Instance?, kit: string, id: string, base: CFrame, parent: Instance)
	local template = library and library:FindFirstChild("Night_" .. kit)
	if not (template and template:IsA("BasePart")) then
		return
	end
	local part = template:Clone()
	part.Name = "Night_Brk_" .. id
	part:SetAttribute("TownId", id)
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.Transparency = 1
	part:PivotTo(base)
	part.Parent = parent
end

-- 道の面・横の道・大通りの線と横断歩道（どれも見た目だけの薄い板）
local function buildRoads(K, parent: Instance)
	local flat = { collide = false, keep = true, mat = Enum.Material.Asphalt }
	local paint = { collide = false, keep = true }
	for name, r in Layout.ROADS do
		K.box(parent, "Road_" .. name, r.x0, r.x1, 0, 0.06, r.z0, r.z1, ROAD, flat)
	end
	for i, s in ipairs(Town.streets) do
		K.box(parent, "Street_" .. i, s.x - s.w / 2, s.x + s.w / 2, 0, 0.04, s.z0, s.z1, STREET, flat)
	end
	local a = Layout.ROADS.avenue
	local z = Layout.CENTER_Z
	local river = Layout.WATER.river
	local function clear(x: number, margin: number): boolean
		for _, c in ipairs(Town.crossings) do
			if math.abs(x - c) <= margin then
				return false
			end
		end
		return true
	end
	for k = 0, math.floor((a.x1 - a.x0) / (2 * DASH)) - 1 do
		local x = a.x0 + (2 * k + 1) * DASH
		if clear(x, DASH / 2 + 0.7) then
			K.box(parent, "Line", x - DASH / 2, x + DASH / 2, 0.06, 0.075, z - 0.06, z + 0.06, PAINT, paint)
		end
	end
	-- 歩道と縁石（大通りの両がわ）。横の道の口・横断歩道・那珂川（橋の上）では切る
	local W = Layout.SIDEWALK
	local walk = { collide = false, keep = true, mat = Enum.Material.Pavement }
	local curb = { collide = false, keep = true, mat = Enum.Material.Concrete }
	for _, side in ipairs({ -1, 1 }) do
		local edge = (if side < 0 then a.z0 else a.z1) + side * 0.005 -- 建物がわのはし（大通りの面の横の面と重ならないように、少し外へ）
		local inner = (if side < 0 then a.z0 else a.z1) - side * W.w -- 車道がわのはし
		local cuts = { { river.x0 - 1, river.x1 + 1 } }
		for _, c in ipairs(Town.crossings) do
			table.insert(cuts, { c - 0.55 - W.gap, c + 0.55 + W.gap })
		end
		for _, s in ipairs(Town.streets) do
			if (side < 0 and math.abs(s.z1 - a.z0) < 0.01) or (side > 0 and math.abs(s.z0 - a.z1) < 0.01) then
				table.insert(cuts, { s.x - s.w / 2, s.x + s.w / 2 })
			end
		end
		table.sort(cuts, function(p, q)
			return p[1] < q[1]
		end)
		local runs, x = {}, a.x0
		for _, c in ipairs(cuts) do
			if c[1] > x then
				table.insert(runs, { x, c[1] })
			end
			x = math.max(x, c[2])
		end
		if x < a.x1 then
			table.insert(runs, { x, a.x1 })
		end
		local stone = inner + side * W.curb -- 縁石と敷石のさかい（縁石は車道がわのはしに、敷石と重ねずに置く）
		local z0, z1 = math.min(edge, stone), math.max(edge, stone)
		local c0, c1 = math.min(stone, inner), math.max(stone, inner)
		for _, r in ipairs(runs) do
			if r[2] - r[1] > 0.3 then
				K.box(parent, "Sidewalk", r[1], r[2], 0, W.top, z0, z1, WALKWAY, walk)
				K.box(parent, "Curb", r[1], r[2], 0, W.curbTop, c0, c1, CURB, curb)
			end
		end
	end
	local half = (a.z1 - a.z0) / 2 - W.w -- 歩道の分をのぞく
	local stripes = math.floor(half / GAP_Z)
	for _, c in ipairs(Town.crossings) do
		if c < river.x0 - 1 or c > river.x1 + 1 then
			for k = 0, stripes - 1 do
				local at = z + (k - (stripes - 1) / 2) * 2 * GAP_Z
				K.box(parent, "Crossing", c - 0.55, c + 0.55, 0.06, 0.075, at - GAP_Z / 2, at + GAP_Z / 2, PAINT, paint)
			end
		end
	end
end

-- TOWN-038: 滑走路の面（見た目だけの薄い板）。空港のさくの中（Town13TrafficLayout.json の airport・TOWN-022）に、
-- 灰色の滑走路・まん中の白い線・両はしの白いしま。飛行機が走る線（runwayZ）がまん中。当たりなし（飛行機と人の動きは今のまま）
local function buildRunway(K, parent: Instance)
	local ok, traffic = pcall(function()
		return require(Shared:WaitForChild("Town13TrafficLayout", 10)) :: any
	end)
	local ap = ok and type(traffic) == "table" and traffic.airport or nil
	if not (ap and ap.fence and ap.runwayZ) then
		return
	end
	local f, z = ap.fence, ap.runwayZ
	local flat = { collide = false, keep = true, mat = Enum.Material.Asphalt }
	local paint = { collide = false, keep = true }
	local x0, x1 = f.x0 + 2, f.x1 - 2
	K.box(parent, "Runway", x0, x1, 0, 0.05, z - 5, z + 5, ROAD, flat)
	for x = x0 + 8, x1 - 8 - 2.4, 6 do -- まん中の白い線（2.4 の線と 3.6 のすき間）
		K.box(parent, "RunwayLine", x, x + 2.4, 0.05, 0.065, z - 0.15, z + 0.15, PAINT, paint)
	end
	for _, edge in ipairs({ x0 + 1, x1 - 4 }) do -- 両はしの白いしま
		for k = -3, 3 do
			local zz = z + k * 1.3
			K.box(parent, "RunwayThreshold", edge, edge + 3, 0.05, 0.065, zz - 0.4, zz + 0.4, PAINT, paint)
		end
	end
end

-- 那珂川の橋（平らな板。上の面は地面と同じ高さ 0）と赤い手すり（今の街と同じ形）
local function buildBridges(K, parent: Instance)
	local r = Layout.WATER.river
	local x0, x1 = r.x0 - 1, r.x1 + 1
	local red = rgb(214, 70, 60)
	local deco = { collide = false, keep = true }
	for i, b in ipairs(Layout.BRIDGES) do
		local half = b.w / 2
		K.box(parent, "Bridge_" .. i, x0, x1, -0.6, 0, b.z - half, b.z + half, rgb(196, 190, 176), { keep = true, mat = Enum.Material.Concrete })
		for _, side in ipairs({ -half, half }) do
			K.box(parent, "BridgeRail_" .. i, x0, x1, 0.9, 1.3, b.z + side - 0.2, b.z + side + 0.2, red, deco)
			for _, px in ipairs({ x0 + 0.5, (x0 + x1) / 2, x1 - 0.5 }) do
				K.box(parent, "BridgeRailPost_" .. i, px - 0.2, px + 0.2, 0, 1.3, b.z + side - 0.2, b.z + side + 0.2, red, deco)
			end
		end
	end
end

-- K: TownKit・model: 街の Model。戻り値: { landmarks = 見た目を置けたランドマーク, fillers = 見た目を置けたビル, houses = 見た目を置けた店と家, colliders = 当たりの数 }
function Town13.build(K, model: Instance)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local library = assets and assets:FindFirstChild("Town13")
	local visual = K.folder(model, "Visual")
	local colliders = K.folder(model, "Colliders")
	local report = { landmarks = 0, fillers = 0, houses = 0, colliders = 0 }

	-- 夜の窓の見本（今の街の Visual.Night の代わり）。こわれない小さな部品を、海の底より下に置く。WorldClockService が夜だけ光らせ、
	-- TownSmashService が、こわれた建物をもどすときに、窓を今の時間の見え方に合わせるのに使う（Codex PR #186 の P2）
	local ref = Instance.new("Part")
	ref.Name = "Night_Reference"
	ref.Size = Vector3.new(0.1, 0.1, 0.1)
	ref.CFrame = CFrame.new(K.w(0, -20, 0))
	ref.Anchored = true
	ref.CanCollide, ref.CanTouch, ref.CanQuery = false, false, false
	ref.CastShadow = false
	ref.Transparency = 1
	ref.Parent = K.folder(visual, "Night")

	buildRoads(K, K.folder(model, "Roads"))
	buildRunway(K, K.folder(model, "Roads")) -- TOWN-038
	buildBridges(K, K.folder(model, "Bridges"))

	local tall = {} -- id → ビルの屋上の高さ（屋上の台を置くため）
	for _, l in ipairs(Town.landmarks) do
		local base = CFrame.new(K.w(l.x, 0, l.z)) * CFrame.Angles(0, math.rad(l.turn), 0)
		-- HERO-REDBRICK-001: 画像の組が 2 つある名所は、2 つ目のメッシュの名前が属性 Pair にある。片方だけの時は、当たりの形をそのまま見せる。
		-- 前の部品（Pair なし）の時は、2 つ目のメッシュの分の当たり（with）を作らない（見えない石段をのこさない）
		local first = library and library:FindFirstChild(l.kit)
		local pair = first and first:GetAttribute("Pair")
		local second = type(pair) == "string" and library and library:FindFirstChild(pair)
		local whole = pair == nil or (second and second:IsA("BasePart")) == true
		local shown = whole and put(library, l.kit, l.id, base, visual)
		local shapes = {}
		for _, s in ipairs(Shapes[l.kit]) do
			if not (shown and s.with and s.with ~= pair) then
				table.insert(shapes, s)
			end
		end
		if shown then
			report.landmarks += 1
			if pair then
				put(library, pair, l.id, base, visual) -- 同じ名前 Brk_<id> なので、いっしょにこわれる
			end
			putNight(library, l.kit, l.id, base, visual) -- 夜の窓がある名所（空港ターミナル・博多駅・運河のまち・海のタワー）
		end
		report.colliders += addColliders(l.id, shapes, base, colliders, if shown then nil else FALLBACK.landmark)
		if l.water then -- 浮見堂のまわりの水（見た目だけの板）
			local w = l.water
			K.box(visual, "Water_" .. l.id, w.x - w.w / 2, w.x + w.w / 2, 0, 0.06, w.z - w.d / 2, w.z + w.d / 2, rgb(58, 120, 138), { collide = false, keep = true })
		end
	end
	-- 間のビルと、こわせる小さな店・家（どちらも、当たりは箱 1 つ）
	local function single(f, color: Color3): boolean
		local base = CFrame.new(K.w(f.x, 0, f.z)) * CFrame.Angles(0, math.rad(f.turn), 0)
		local shown = put(library, f.kit, f.id, base, visual)
		if shown then
			putNight(library, f.kit, f.id, base, visual)
		end
		-- 当たりは、屋上の面までの箱 1 つ（屋上のふちの低い壁・機械・ひさし・看板は見た目だけ。三角屋根は、屋根の半分の高さまで）
		local r = f.rect
		local size = Vector3.new(r[2] - r[1], f.top, r[4] - r[3])
		solid(Instance.new("Part"), size, CFrame.new(K.w((r[1] + r[2]) / 2, f.top / 2, (r[3] + r[4]) / 2)), f.id, colliders, if shown then nil else color)
		report.colliders += 1
		tall[f.id] = f.top
		return shown
	end
	for _, f in ipairs(Town.fillers) do
		if single(f, FALLBACK.filler) then
			report.fillers += 1
		end
	end
	for _, h in ipairs(Town.houses) do
		if single(h, FALLBACK.house) then
			report.houses += 1
		end
	end
	for _, p in ipairs(Town.rooftops) do -- 屋上の台（ビルといっしょに消えるように、同じ id を付ける）
		local y = tall[p.on] + p.h / 2
		solid(Instance.new("Part"), Vector3.new(p.w, p.h, p.d), CFrame.new(K.w(p.x, y, p.z)), p.on, colliders, FILLER_ROOF)
		report.colliders += 1
	end

	-- 遠景（部品が無ければ何もしない）
	-- TOWN-LM100: 湾の形の陸を広げたら、海の中道は本当の陸と名所（Town13LM100）になるので、遠景の砂州は出さない
	local far = K.folder(visual, "Far")
	local geo = require(Shared:WaitForChild("Town13Geo")) :: any
	for _, f in ipairs(if geo.ENABLED == true then {} else Town13.FAR) do
		local template = library and library:FindFirstChild(f.kit)
		if template and template:IsA("BasePart") then
			local part = template:Clone()
			part.Name = "Far_" .. f.kit
			part.Anchored = true
			part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
			part.CastShadow = false
			part:PivotTo(CFrame.new(K.w(f.x, 0, f.z)) * CFrame.Angles(0, math.rad(f.turn), 0))
			part.Parent = far
		end
	end

	-- ほかの ID の場所
	for _, name in ipairs(Town13.AREAS) do
		local module = script.Parent:FindFirstChild(name)
		if module and module:IsA("ModuleScript") then
			local folder = K.folder(model, name)
			folder:SetAttribute("PartCount", require(module).build(K, folder))
		end
	end
	-- TOWN-LM100: 前からある名所にも名前の小さい板（街をぜんぶ作ったあとで高さを見る）
	require(script.Parent.Town13LM100).bookLabels(K, model)
	model:SetAttribute("Landmarks", report.landmarks)
	model:SetAttribute("Fillers", report.fillers)
	model:SetAttribute("Houses", report.houses)
	if report.landmarks < #Town.landmarks or report.fillers < #Town.fillers or report.houses < #Town.houses then
		warn(("[Town13] 見た目の部品が足りない（ランドマーク %d / %d・ビル %d / %d・店と家 %d / %d）。足りない物は、当たりの形をそのまま見せる。Edit で assets/studio/build_town13.luau を流す"):format(
			report.landmarks, #Town.landmarks, report.fillers, #Town.fillers, report.houses, #Town.houses))
	end
	return report
end

return Town13
