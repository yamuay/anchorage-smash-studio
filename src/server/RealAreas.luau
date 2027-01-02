-- TOWN-REALMAP-001: 地図どおりの街（百道〜博多駅）の外にある名所の「別エリア」。街の外の壁のずっと東に、1 つずつ離して置く。
-- 行き方はワープの門（RankBook.warps）。太宰府・宝満山とモールはだれでも、ほかは今までと同じランクで開く。
-- 形・当たり・ロボの台は、今までの街の区画のモジュール（Town13Dazaifu・Town13Kamado・Town13Mall・Town13LM100）をそのまま使い、
-- 街ごとではなく、その区画だけを 1/13 で作ってから TownScaler で実寸（S 倍）にする。地面の板・外の見えない壁・まわりの海はここで作る。
-- 街の範囲・地区・名所・地面の高さは RealCity.areas に入れておき、ほかの仕組み（神々・はにわ・戦い・ランク）は今までの問い合わせのまま動く。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LandmarkBook = require(Shared.LandmarkBook)
local Town13Layout = require(Shared.Town13Layout)
local Town13Map = require(Shared.Town13Map)
local TownScale = require(Shared.TownScale)
local Places = require(Shared.Town13LM100) :: any
local RealCity = require(script.Parent.RealCity)
local TownKit = require(script.Parent.TownKit)
local TownScaler = require(script.Parent.TownScaler)
local Town13Dazaifu = require(script.Parent.Town13Dazaifu)
local Town13Kamado = require(script.Parent.Town13Kamado)
local Town13LM100 = require(script.Parent.Town13LM100)
local Town13Mall = require(script.Parent.Town13Mall)
local Town13Expanded = require(script.Parent.Town13Expanded)
local RealConnected = require(script.Parent.RealConnected)
local RealLinkMap = require(Shared.RealLinkMap)
local RealLandmarks = require(Shared.RealLandmarks)

local RealAreas = {}

local S = TownScale.S
local MARGIN = 10 -- 区画のまわりに足す陸（1/13 の studs）
local GAP_X, STEP_X, STEP_Z = 5000, 6500, 5000 -- 街の壁からの遠さ・エリアの間（studs）
local PIECE = 2000 -- 1 つの部品は 2048 studs まで
local WALL = 900

local GRASS = Color3.fromRGB(118, 142, 92)
local PAVE = Color3.fromRGB(170, 166, 158)
local SAND = Color3.fromRGB(196, 182, 146)
local SEA = Color3.fromRGB(52, 104, 140)

-- landmark = Town13LM100 の名所 1 つのエリア。hill = 当たりの形も地面として数える（山・島の丘）
local LIST = {
	{ id = "dazaifu", col = 0, row = 0 },
	{ id = "mall", col = 0, row = 1 },
	{ id = "aqua", landmark = "lm_marineworld", col = 0, row = -1, sea = true },
	{ id = "noko", landmark = "lm_nokonoshima", col = 0, row = 2, hill = true, sea = true },
	{ id = "abura", landmark = "lm_aburayama", col = 0, row = -2, hill = true },
	{ id = "shika", landmark = "lm_shiomi", col = 1, row = 0, hill = true, sea = true },
	{ id = "genkai", landmark = "lm_genkaijima", col = 1, row = 1, hill = true, sea = true },
	{ id = "sefuri", landmark = "lm_sefuri", col = 1, row = -1, hill = true },
	-- STORE-GYMS-001: 街の範囲の外にあるジム 2 店。まわりの町の形は place の ServerStorage.RealCity.Areas.<id>（組み立ては assets/studio/real_city/stores.luau）
	{ id = "ohashi", store = "lm_anc_ohashi", col = 1, row = 2 },
	{ id = "arae", store = "lm_anc_arae", col = 1, row = -2 },
	-- EXPAND-AREAS-001: 地図どおりの街の外にある市・郡。はじめからワープで行ける
	{ id = "kasugaCity", expanded = true, col = 2, row = 0 },
	{ id = "nakagawaCity", expanded = true, col = 2, row = 1 },
	{ id = "itoshimaCity", expanded = true, col = 2, row = -1, sea = true },
	{ id = "kasuyaDistrict", expanded = true, col = 2, row = 2 },
}

local DAZAIFU_SPOTS = { "lm_tenmangu", "lm_kamado_ge", "lm_homan", "lm_kamado_jo" } -- LandmarkBook の id

local buildings = {}
local robotSpot: Vector3? = nil

local function part(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- 上の面が top の平らな板（世界の四角・大きければ切る）
local function slab(parent: Instance, name: string, r: any, top: number, thick: number, color: Color3, material: Enum.Material, solid: boolean)
	local nx, nz = math.ceil((r.x1 - r.x0) / PIECE), math.ceil((r.z1 - r.z0) / PIECE)
	local w, d = (r.x1 - r.x0) / nx, (r.z1 - r.z0) / nz
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			local p = part(parent, name, CFrame.new(r.x0 + (i + 0.5) * w, top - thick / 2, r.z0 + (j + 0.5) * d), Vector3.new(w, thick, d), color, material)
			p.CanCollide = solid
		end
	end
end

-- r から穴 h をぬいた四角（4 つまで）
local function without(r: any, h: any?): { any }
	if not h then
		return { r }
	end
	local out = {
		{ x0 = r.x0, x1 = h.x0, z0 = r.z0, z1 = r.z1 },
		{ x0 = h.x1, x1 = r.x1, z0 = r.z0, z1 = r.z1 },
		{ x0 = h.x0, x1 = h.x1, z0 = r.z0, z1 = h.z0 },
		{ x0 = h.x0, x1 = h.x1, z0 = h.z1, z1 = r.z1 },
	}
	return out
end

local function walls(parent: Instance, r: any)
	local function side(cx: number, cz: number, w: number, d: number)
		local n = math.ceil(math.max(w, d) / PIECE)
		for i = 0, n - 1 do
			local t = (i + 0.5) / n - 0.5
			local alongX = w > d
			local p = part(parent, "AreaWall", CFrame.new(cx + (if alongX then t * w else 0), WALL / 2 - 20, cz + (if alongX then 0 else t * d)),
				Vector3.new(if alongX then w / n else w, WALL, if alongX then d else d / n), GRASS, Enum.Material.SmoothPlastic)
			p.Transparency = 1
			p.CanQuery = false
		end
	end
	local cx, cz, w, d = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2, r.x1 - r.x0, r.z1 - r.z0
	side(cx, r.z0 - 2, w + 8, 4)
	side(cx, r.z1 + 2, w + 8, 4)
	side(r.x0 - 2, cz, 4, d + 8)
	side(r.x1 + 2, cz, 4, d + 8)
end

-- こわせる建物（属性 TownId の部品を 1 けんにまとめる）。どれがこわせるかは区画のモジュールが決めている（神社・山はこわれない）
local function collectBuildings(model: Instance, areaId: string)
	local allowed = {}
	if areaId == "dazaifu" then
		for _, b in ipairs(Town13Dazaifu.BREAKABLES) do
			allowed[b.id] = true
		end
	end
	local byId = {}
	for _, d in ipairs(model:GetDescendants()) do
		local id = if d:IsA("BasePart") then d:GetAttribute("TownId") else nil
		if type(id) == "string" then
			if d:GetAttribute("Smashable") == true then
				allowed[id] = true
			end
			byId[id] = byId[id] or { parts = {}, colliders = {} }
			if d.CanCollide then
				table.insert(byId[id].colliders, d)
			end
			-- 見えている当たりの箱（部品が読めない時のかわりの建物）は、見た目にも入れる。こわれた時に箱だけ残らない（PR 489 P2）
			if d.Transparency < 1 or not d.CanCollide then
				table.insert(byId[id].parts, d)
			end
		end
	end
	local rows = {} -- クライアントの先読みが使う四角の表（RealCity の Boxes と同じ形・Codex A4 P2）
	for id, b in pairs(byId) do
		if allowed[id] then
			local boxes = {}
			for _, p in ipairs(if #b.colliders > 0 then b.colliders else b.parts) do
				local up = p.CFrame.UpVector
				-- 立っている箱だけ（寝かせた円柱・坂は、囲む四角にする）
				local size, right = p.Size, p.CFrame.RightVector
				if math.abs(up.Y) < 0.99 then
					size, right = p.ExtentsSize, Vector3.xAxis
				end
				table.insert(boxes, { center = p.Position - Vector3.new(0, size.Y / 2, 0), hx = size.X / 2, hz = size.Z / 2, top = p.Position.Y + size.Y / 2, ax = right })
			end
			if #b.parts == 0 then -- 見た目のメッシュが無い時は、当たりの箱がそのまま見た目
				b.parts = b.colliders
			end
			table.insert(buildings, { id = id, cell = "area", boxes = boxes, parts = b.parts, colliders = b.colliders })
			local flat = {}
			for _, q in ipairs(boxes) do
				table.insert(flat, { q.center.X, q.center.Y, q.center.Z, q.hx, q.hz, q.top, q.ax.X, q.ax.Z })
			end
			table.insert(rows, { id = id, b = flat })
		end
	end
	local v = Instance.new("StringValue")
	v.Name = "Boxes"
	v.Value = HttpService:JSONEncode(rows)
	v.Parent = model
end

function RealAreas.buildings(): { any }
	return buildings
end

function RealAreas.robotSpot(): Vector3?
	return robotSpot
end

-- STORE-GYMS-001: ジムのまわりの町。組み立てずみの形（まん中 = ジムのビル・地面の高さ 0・北が −Z・実寸）を置く
--   属性 Half（歩ける四角の半分・studs）・Far（遠くの見た目の半分）・Front（着く所）・Radius（名所の輪）・LabelY（名前の札の高さ）
local function buildStore(row: any, parent: Instance, hi: Vector3)
	local kit = ServerStorage:FindFirstChild("RealCity")
	local all = kit and kit:FindFirstChild("Areas")
	local src = all and all:FindFirstChild(row.id)
	assert(src and src:IsA("Model"), "形が無い（組み立てていない place）")
	local half, far, front = src:GetAttribute("Half"), src:GetAttribute("Far"), src:GetAttribute("Front")
	local radius, labelY = src:GetAttribute("Radius"), src:GetAttribute("LabelY")
	assert(type(half) == "number" and type(far) == "number" and typeof(front) == "Vector3" and type(radius) == "number" and type(labelY) == "number", "属性がおかしい")
	local card = LandmarkBook.get(row.store) :: any
	assert(card, "名所の文が無い")
	local target = Vector3.new(hi.X + GAP_X + row.col * STEP_X, 0, row.row * STEP_Z)
	local model = src:Clone() :: Model
	model.Name = "Area_" .. row.id
	model.WorldPivot = CFrame.new()
	model:PivotTo(CFrame.new(target))
	RealCity.breathe()
	local rect = { x0 = target.X - half, x1 = target.X + half, z0 = target.Z - half, z1 = target.Z + half }
	local wide = { x0 = target.X - far, x1 = target.X + far, z0 = target.Z - far, z1 = target.Z + far }
	local ground = Instance.new("Folder")
	ground.Name = "AreaGround"
	ground.Parent = model
	slab(ground, "AreaLand", rect, 0, 4, PAVE, Enum.Material.Concrete, true)
	local around = Instance.new("Folder")
	around.Name = "AreaAround"
	around.Parent = model
	walls(around, rect)
	for _, r in ipairs(without(wide, rect)) do
		slab(around, "AreaBackdrop", r, 0, 1, PAVE, Enum.Material.Concrete, false)
	end
	-- 名前の札（近づくと出て、おすと説明が出る。RealCity.buildLabels と同じ印）
	-- ワープで着いた子の画面に入るように、ビルの正面の低い所に出す
	local label = part(model, "RealLabel_" .. row.store, CFrame.new(target + front * 0.62 + Vector3.new(0, labelY, 0)), Vector3.one * 0.2, PAVE, Enum.Material.SmoothPlastic)
	label.Transparency = 1
	label.CanCollide, label.CanQuery = false, false
	label:SetAttribute("LandmarkId", row.store)
	label:SetAttribute("LabelText", card.name)
	CollectionService:AddTag(label, "LandmarkTag")
	collectBuildings(model, row.id)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model.Parent = parent
	RealCity.addArea({ id = row.id, rect = rect, front = target + front, look = -front.Unit, spots = { { id = row.store, x = target.X, z = target.Z, r = radius } } }, { ground })
end

local function buildArea(row: any, parent: Instance, hi: Vector3, fit: (Model, number, number) -> ())
	-- 1/13 の図面での四角（動かしたあとの座標）
	local x0, x1, z0, z1
	local place = nil
	if row.expanded then
		local r = Town13Expanded.REAL_RECT
		x0, x1, z0, z1 = r.x0, r.x1, r.z0, r.z1
	elseif row.landmark then
		for _, r in ipairs(Places.landmarks) do
			if r.id == row.landmark then
				place = r
			end
		end
		if not place then
			return
		end
		x0, x1, z0, z1 = place.rect[1], place.rect[2], place.rect[3], place.rect[4]
	elseif row.id == "mall" then
		local r = Town13Layout.LOTS.mall.rect
		x0, x1, z0, z1 = r.x0, r.x1, r.z0, r.z1
	else
		local dx, dz = Town13Map.offsetOf("dazaifu")
		x0, x1, z0, z1 = -46 + dx, 160 + dx, 165 + dz, 284 + dz -- Town13Districts の dazaifu の body
	end
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	-- K の (cx, cz) が 0 になる向き（図面の z は Roblox の −Z）
	local ox, oz = -cx, cz
	local K = TownKit.new(ox, oz)
	local target = Vector3.new(hi.X + GAP_X + row.col * STEP_X, 0, row.row * STEP_Z)
	local model = Instance.new("Model")
	model.Name = "Area_" .. row.id
	if row.expanded then
		local folder = K.folder(model, "Town13Expanded")
		model:SetAttribute("PartCount", Town13Expanded.buildReal(K, folder, row.id))
		model:SetAttribute("AreaId", row.id)
	elseif row.landmark then
		Town13LM100.build(K, K.folder(model, "Town13LM100"), { [row.landmark] = true })
	elseif row.id == "mall" then
		Town13Mall.build(K, K.folder(model, "Town13Mall"))
	else
		Town13Dazaifu.build(K, K.folder(model, "Town13Dazaifu"))
		Town13Kamado.build(K, K.folder(model, "Town13Kamado"))
		local only = {}
		for _, id in ipairs(DAZAIFU_SPOTS) do
			only[id] = true
		end
		Town13LM100.bookLabels(K, model, only) -- 名所の名前の札（近づくと出て、おすと説明が出る）
	end
	RealCity.breathe()
	TownScaler.apply(model, 0, 0)
	fit(model, ox * S, oz * S)
	model.WorldPivot = CFrame.new()
	model:PivotTo(CFrame.new(target))
	-- 夜の窓は街の時計がつながっていないので出さない
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 6) == "Night_" then
			d:Destroy()
		end
	end

	-- 地面・壁・海（世界の大きさで作る）
	local hw, hd = ((x1 - x0) / 2 + MARGIN) * S, ((z1 - z0) / 2 + MARGIN) * S
	local rect = { x0 = target.X - hw, x1 = target.X + hw, z0 = target.Z - hd, z1 = target.Z + hd }
	local function toWorld(p: Vector3): Vector3
		return Vector3.new(p.X * S, p.Y, p.Z * S) + target
	end
	local ground = K.folder(model, "AreaGround")
	local hole = nil
	if row.id == "dazaifu" then
		local w = Town13Layout.WATER.dazaifu
		local a, b = toWorld(K.w(w.x0, 0, w.z0)), toWorld(K.w(w.x1, 0, w.z1))
		hole = { x0 = math.min(a.X, b.X), x1 = math.max(a.X, b.X), z0 = math.min(a.Z, b.Z), z1 = math.max(a.Z, b.Z) }
		slab(ground, "water_pond", hole, -0.4, 0.4, SEA, Enum.Material.Glass, false)
		slab(ground, "AreaPondFloor", hole, -1.8, 2, PAVE, Enum.Material.Slate, true)
	end
	local color, material = GRASS, Enum.Material.Grass
	if row.id == "mall" or row.id == "aqua" then
		color, material = PAVE, Enum.Material.Concrete
	end
	if row.hill and row.sea then
		-- 島: まわりはひざ下の浅い海（歩ける）・島の形に近い丸い浜だけ陸
		slab(ground, "AreaShallow", rect, -1, 4, SAND, Enum.Material.Sand, true)
		slab(ground, "AreaSea", rect, -0.6, 0.2, SEA, Enum.Material.SmoothPlastic, false)
		for k = 1, 14 do
			local t = k * math.pi / 30
			local ax, az = (hw - 60) * math.cos(t), (hd - 60) * math.sin(t)
			slab(ground, "AreaLand", { x0 = target.X - ax, x1 = target.X + ax, z0 = target.Z - az, z1 = target.Z + az }, -(k - 1) * 0.01, 3, SAND, Enum.Material.Sand, true)
		end
	else
		for _, r in ipairs(without(rect, hole)) do
			slab(ground, "AreaLand", r, 0, 4, color, material, true)
		end
	end
	local around = K.folder(model, "AreaAround")
	walls(around, rect)
	local far = { x0 = target.X - hw - 1500, x1 = target.X + hw + 1500, z0 = target.Z - hd - 1500, z1 = target.Z + hd + 1500 }
	for _, r in ipairs(without(far, rect)) do
		slab(around, "AreaBackdrop", r, if row.sea then (if row.hill then -0.6 else -3) else -0.2, 1, if row.sea then SEA else GRASS, if row.sea then Enum.Material.SmoothPlastic else Enum.Material.Grass, false)
	end

	-- 名所の輪
	local spots = {}
	local function spot(id: string, at: Vector3, r: number)
		table.insert(spots, { id = id, x = at.X, z = at.Z, r = r })
	end
	local front: Vector3
	if row.expanded then
		front = toWorld(K.wr(cx, 0, z0 - 4))
	elseif place then
		spot(place.id, toWorld(K.wr(place.x, 0, place.z)), math.max(x1 - x0, z1 - z0) / 2 * S)
		front = toWorld(K.wr(cx, 0, z0 - 4))
	elseif row.id == "mall" then
		front = toWorld(K.wr(cx, 0, z0 - 4))
		local R = Town13Mall.ROBOT
		local at = toWorld(K.w(R.x, 0, R.z) + Town13Mall.offset())
		robotSpot = Vector3.new(at.X, R.y * S, at.Z)
	else
		for _, id in ipairs(DAZAIFU_SPOTS) do
			local card = LandmarkBook.get(id) :: any
			for _, a in ipairs(card and card.at or {}) do
				spot(id, toWorld(K.w(a[1], 0, a[2])), card.r * S)
			end
		end
		front = toWorld(K.w(20, 0, 171))
	end
	table.sort(spots, function(a, b)
		return a.r < b.r -- 重なる時は小さい（細かい）ほう
	end)
	collectBuildings(model, row.id)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model.Parent = parent
	local grounds: { Instance } = { ground }
	if row.hill then
		table.insert(grounds, (model:FindFirstChild("Town13LM100") :: Instance):FindFirstChild("Colliders") :: Instance)
	elseif row.id == "dazaifu" then
		table.insert(grounds, (model:FindFirstChild("Town13Dazaifu") :: Instance):FindFirstChild("Homan") :: Instance)
	end
	RealCity.addArea({
		id = row.id, rect = rect, front = front, spots = spots,
		district = if row.id == "dazaifu" then "d_dazaifu" else nil,
		look = if row.expanded then Vector3.new(0, 0, -1) else nil,
	}, grounds)
end

-- LM-REAL-COVER-001: 街と別エリアを全部出したあとに、名所の札が 1 つも漏れていないかを見る。place の一覧（ServerStorage.RealCity.Places）は
-- Git に無く CI では見られないので、ここで本当に置いた札（しまってあるますの中もふくむ）を数える。
-- 漏れがあれば警告を出し、Workspace の属性 LandmarkGaps に残す（公開前の確認で見る。空なら漏れなし）
local function checkLabels()
	local shown: { [string]: boolean } = {}
	local count = 0
	for _, p in ipairs(CollectionService:GetTagged("LandmarkTag")) do
		local id, text = p:GetAttribute("LandmarkId"), p:GetAttribute("LabelText")
		if type(id) == "string" and type(text) == "string" and text ~= "" and p:IsA("BasePart") then
			if not shown[id] then
				count += 1
			end
			shown[id] = true
		end
	end
	local gaps = RealLandmarks.gaps(shown, function(id)
		local card = LandmarkBook.get(id)
		return card ~= nil and card.story ~= ""
	end)
	Workspace:SetAttribute("LandmarkLabels", count)
	Workspace:SetAttribute("LandmarkGaps", table.concat(gaps, " / "))
	if #gaps > 0 then
		warn(("[Landmarks] 名所の札の漏れ %d か所: %s"):format(#gaps, table.concat(gaps, " / ")))
	end
end

-- 地図の街を出したあとに 1 回。fit = 人の大きさの物を実物の大きさにそろえる（FukuokaTown.fitRealSize）。戻り値: できたエリアの数
function RealAreas.build(fit: (Model, number, number) -> ()): number
	if Town13Layout.ENABLED ~= true then
		return 0
	end
	local folder = Instance.new("Folder")
	folder.Name = "RealAreas"
	folder.Parent = Workspace
	local _, hi = RealCity.bounds()
	hi = RealConnected.legacyHi(LIST, hi)
	local n = 0
	for _, row in ipairs(LIST) do
		if RealLinkMap.has(row.id) then
			continue
		end
		-- 1 つのエリアが作れなくても、街とほかのエリアは出す（そのワープは「今はワープできない」になる）
		local ok, err
		if row.store then
			ok, err = pcall(buildStore, row, folder, hi)
		else
			ok, err = pcall(buildArea, row, folder, hi, fit)
		end
		if ok then
			n += 1
			Workspace:SetAttribute("RealArea_" .. row.id, true) -- ワープの門（RankBook.warps）が見る
		else
			warn("[RealAreas] " .. row.id .. ": " .. tostring(err))
		end
		RealCity.breathe()
	end
	local ok, result = pcall(RealConnected.build, LIST, folder, fit, collectBuildings)
	if ok then
		n += result
	else
		warn("[RealAreas] connected: " .. tostring(result))
	end
	checkLabels()
	return n
end

return RealAreas
