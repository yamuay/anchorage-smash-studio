-- TOWN-001: ジムの外の「福岡の街」。ジムの窓側の扉（GlassDoor）を開けて、歩いて回れる小さな福岡の街を置く。
-- 見た目と当たりだけ（遊びのルール・保存・通信には関係しない）。Config.FUKUOKA_TOWN.ENABLED が true で、図面ベースのジムが遊ぶ場所のときだけ WorldBuilder から呼ぶ。
-- 向き: 扉を出て前（-Z）が南。左（-X）が東＝博多、まっすぐ＝天神、右（+X）が西＝大濠・百道、ずっと奥＝太宰府・宝満山。ジムは海ぞい（長浜）。
-- 建物はすべて自分で作った簡単な形（箱・円柱・玉）。実在の店・会社の名前やロゴは使わない。看板は地名だけ（小 5 までに習う漢字とひらがな）。
-- モバイル配慮: 部品は Anchored・影なし（大きな目印だけ影あり）・光源なし。数は Model の属性 PartCount に入れる。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GymPlan = require(Shared.GymPlan)
local TownKit = require(script.Parent.TownKit)
local FukuokaAreas = require(script.Parent.FukuokaAreas)
local TownScenery = require(script.Parent.TownScenery) -- TOWN-005
local TownPhotoSpot = require(script.Parent.TownPhotoSpot) -- INTL-001
local TownEvents = require(script.Parent.TownEvents) -- TOWN-006
local TownProps = require(script.Parent.TownProps) -- TOWN-009
local TownMaterials = require(script.Parent.TownMaterials) -- TOWN-017
local RealCity = require(script.Parent.RealCity) -- TOWN-REALMAP-001: 地図どおりの街（はじめは OFF）
local TownWaves = require(script.Parent.TownWaves) -- P2-WAVE-001
local TownTraffic = require(script.Parent.TownTraffic) -- TOWN-011
local WorldClock = require(Shared.WorldClock) -- TOWN-006
local Town13Layout = require(Shared.Town13Layout) -- TOWN-019: 1/13 の街（ENABLED = true のときだけ使う）
local Town13Map = require(Shared.Town13Map) -- TOWN-RELAYOUT: 地区ごとに地図どおりへ動かす
local TownScale = require(Shared.TownScale) -- TOWN-REAL1X-001: 街を S 倍（実寸）にする
local TownScaler = require(script.Parent.TownScaler)
local S = TownScale.S -- 1 = 今までの 1/13 の街

local rgb = TownKit.rgb
local T = Config.FUKUOKA_TOWN

local FukuokaTown = {}

-- 街の広さ（街の座標・studs）。x = 左右・z = 扉から前へ
-- TOWN-019: Town13Layout.ENABLED = true なら 1/13 の街の広さと水を使う（false なら今までと同じ）
local NEW = Town13Layout.ENABLED == true
local LAND = if NEW then Town13Layout.LAND else { x0 = -170, x1 = 190, z0 = 0, z1 = 250 }
-- 水（陸に開ける穴）。那珂川・大濠の池・太宰府の心字池
local WATER_HOLES = if NEW then { Town13Layout.WATER.river, Town13Layout.WATER.ohori, Town13Layout.WATER.dazaifu } else {
	{ x0 = -62, x1 = -50, z0 = 0, z1 = 250 },
	{ x0 = 96, x1 = 168, z0 = 72, z1 = 128 },
	{ x0 = 4, x1 = 36, z0 = 172, z1 = 188 },
}
local LAND_TOP, LAND_BOTTOM = 0, -3
-- TOWN-LM100 段階 1: 湾の形に広げた陸（src/shared/Town13Land.json・scripts/gen-town13-lm100.py が作る）。Town13Geo.ENABLED が false なら前のまま
local Town13Geo = require(Shared.Town13Geo)
local BAY = if NEW and Town13Geo.ENABLED == true then require(Shared.Town13Land) :: any else nil
-- TOWN-004: 地区の区切り（TownDistricts）が、街の広さと川の位置を同じ数字から作る（ずれないように）
FukuokaTown.LAND = LAND
FukuokaTown.LAND_TOP = LAND_TOP -- TOWN-GODS-001: 地面の高さ（世界の Y）
FukuokaTown.RIVER = WATER_HOLES[1] -- 那珂川（博多と天神の間）
FukuokaTown.SEA_FRONT = 11 -- 海側の見えない壁（街の座標 z = -11）
FukuokaTown.GYM_FAR = 90 -- FIX-AQUA-BTN-001: ジムとホールの下の奥のはし（街の座標 z = -90）。ここより沖は街
local RealLines = require(Shared.RealLines) -- REAL-RAIL-HWY-001
local RealLinesBuild = require(script.Parent.RealLinesBuild)
local RealAreas = require(script.Parent.RealAreas) -- TOWN-REALMAP-001: 街の外の名所（太宰府・モールなど）
local realMap = false -- TOWN-REALMAP-001: 地図どおりの街を出したか
local builtOrigin = nil -- { x, z }（街の基準点・Roblox の座標）。街を作るまでは nil
local events = nil -- TOWN-006: { K, folder, key }（行事の飾りの置き場と、今出している行事の id を "," でつないだもの）
local yamakasaMeshes = {} -- TOWN-007 段階 4: 見た目のメッシュのうち、山笠（Landmark_Yamakasa_*）の部品

-- 山笠のメッシュを、行事の飾りとして yamakasa を作ったときだけ見せる（WORLD_CLOCK.ENABLED = false・enabled = false・期間の外・
-- 同じ日の行事が EVENT_MAX をこえて作られなかったとき は、かくす。当たりと看板は TownEvents が行事といっしょに作る・消す）
local function applyYamakasaMeshes()
	local on = events ~= nil and events.folder.Parent ~= nil and events.folder:FindFirstChild("yamakasa") ~= nil
	for _, p in ipairs(yamakasaMeshes) do
		if p.Parent then
			p.Transparency = on and 0 or 1
			p.CastShadow = on
		end
	end
	return on
end
local WATER_TOP, SEABED_TOP = -0.8, -2.2 -- 水の深さ 1.4。落ちてもジャンプで上がれる
FukuokaTown.WATER_TOP = WATER_TOP -- GODS-WATER-001: 水の面の高さ（実寸の街でも高さは広げない＝keepHeight）

local COLORS = {
	land = rgb(214, 212, 200), -- 街の地面（明るい石の色）
	road = rgb(120, 124, 132),
	water = rgb(84, 178, 226),
	seabed = rgb(70, 150, 196),
	quay = rgb(176, 176, 170),
}
local WATER_TRANS = 0.3
-- TOWN-005: 海を深い青に（池と川は TownScenery がうすい色の板を重ねて見分ける）。SCENERY.ENABLED = false なら今までの色
local SC = T.SCENERY
if SC and SC.ENABLED ~= false and SC.SEA then
	COLORS.water = rgb(SC.SEA.color[1], SC.SEA.color[2], SC.SEA.color[3])
	COLORS.seabed = rgb(SC.SEA.seabed[1], SC.SEA.seabed[2], SC.SEA.seabed[3])
	WATER_TRANS = SC.SEA.trans
	if SC.LAND then
		COLORS.land = rgb(SC.LAND[1], SC.LAND[2], SC.LAND[3])
	end
end

-- 陸の四角から、水の穴を引いた残りを箱で敷きつめる（行ごとに横へつなげて、部品の数を減らす）。
-- TOWN-RELAYOUT: 陸は Town13Map.landRects()（動かさない街の陸＋地区ごとに動かす陸。空き地は作らない）の 1 枚ずつ
local function buildLandRect(K, parent, R, n0: number, raw: boolean?): number
	local xs, zs = { R[1], R[2] }, { R[3], R[4] }
	for _, h in ipairs(WATER_HOLES) do
		if h.x0 > R[1] and h.x0 < R[2] then
			table.insert(xs, h.x0)
		end
		if h.x1 > R[1] and h.x1 < R[2] then
			table.insert(xs, h.x1)
		end
		if h.z0 > R[3] and h.z0 < R[4] then
			table.insert(zs, h.z0)
		end
		if h.z1 > R[3] and h.z1 < R[4] then
			table.insert(zs, h.z1)
		end
	end
	table.sort(xs)
	table.sort(zs)
	local function inHole(x, z)
		for _, h in ipairs(WATER_HOLES) do
			if x > h.x0 and x < h.x1 and z > h.z0 and z < h.z1 then
				return true
			end
		end
		return false
	end
	local n = n0
	for j = 1, #zs - 1 do
		local z0, z1 = zs[j], zs[j + 1]
		if z1 - z0 > 0.01 then
			local runStart = nil
			for i = 1, #xs - 1 do
				local x0, x1 = xs[i], xs[i + 1]
				local solid = (x1 - x0 > 0.01) and not inHole((x0 + x1) / 2, (z0 + z1) / 2)
				if solid and not runStart then
					runStart = x0
				end
				local last = (i == #xs - 1)
				if runStart and (not solid or last) then
					local runEnd = solid and x1 or x0
					n += 1
					K.box(parent, "Land_" .. n, runStart, runEnd, LAND_BOTTOM, LAND_TOP, z0, z1, COLORS.land, { mat = Enum.Material.Concrete, keep = true, raw = raw })
					runStart = nil
				end
			end
		end
	end
	return n
end

local function buildLand(K, parent)
	local n = 0
	-- MALL-MOVE-SE-001（Codex 指摘）: 動かさない陸（KEEP）は、地区のずれで切って動かさない（raw）。
	-- 南へ動かしたモールの陸が、春日神社の part（動かす前の数字）と数字の上で重なり、その所だけ春日神社といっしょに動いてしまうため
	local keep = {}
	if NEW and Town13Map.ENABLED then
		for _, r in ipairs(Town13Map.KEEP) do
			keep[r] = true
		end
	end
	for _, r in ipairs(if NEW then Town13Map.landRects() else { { LAND.x0, LAND.x1, LAND.z0, LAND.z1 } }) do
		n = buildLandRect(K, parent, r, n, keep[r] == true)
	end
end

-- TOWN-LM100: 今の陸の外の名所の台（四角）と、台どうし・今の陸をつなぐ道と、島への橋（オーナー 2026-12-10「空き地を限りなく減らして」）
local BRIDGE_TOP = 0.35 -- 橋の上の面（陸より少し高い・水の上を歩ける）
local PATH_TOP = LAND_TOP - 0.02 -- 道の上の面（台と重なる両はしで面がちらつかないように、台より少し低い）
local function buildBayLand(K, parent)
	if not BAY then
		return
	end
	for i, r in ipairs(BAY.land) do
		K.box(parent, "LandBay_" .. i, r[1], r[2], LAND_BOTTOM, LAND_TOP, r[3], r[4], COLORS.land, { mat = Enum.Material.Concrete, keep = true, raw = true })
	end
	-- a → b の向きの長い箱（両はしは台に入っている）
	local function strip(name, b, top, color)
		local dx, dz = b.b[1] - b.a[1], b.b[2] - b.a[2]
		local len = math.sqrt(dx * dx + dz * dz)
		local cx, cz = (b.a[1] + b.b[1]) / 2, (b.a[2] + b.b[2]) / 2
		local yaw = math.deg(math.atan2(dz, dx)) -- 部品の x を a → b に向ける（Roblox の Z は街の −z）
		K.box(parent, name, cx - len / 2, cx + len / 2, LAND_BOTTOM, top, cz - b.w / 2, cz + b.w / 2, color, { mat = Enum.Material.Concrete, keep = true, yaw = yaw, raw = true })
	end
	for _, b in ipairs(BAY.paths or {}) do
		strip("BayPath_" .. b.id, b, PATH_TOP, COLORS.land)
	end
	for _, b in ipairs(BAY.bridges) do
		strip("BayBridge_" .. b.id, b, BRIDGE_TOP, COLORS.quay)
	end
end

-- 海・川・池の水（1 枚）と、その下の底。ジムの下の岸壁
local function buildWater(K, parent, hall)
	-- TOWN-LM100: 湾の形に陸を広げたときは、いちばん外の壁（BAY.outer）の内がわぜんぶ（1 辺 2,048 studs まで）
	local w = if BAY then BAY.outer else { -430, 450, -230, 480 }
	K.box(parent, "Seabed", w[1], w[2], SEABED_TOP - 1, SEABED_TOP, w[3], w[4], COLORS.seabed, { keep = true, raw = true })
	K.box(parent, "Water", w[1], w[2], SEABED_TOP, WATER_TOP, w[3], w[4], COLORS.water, { collide = false, trans = WATER_TRANS, keep = true, raw = true })
	-- ジムとホールの下（床の下 0.72 まで）。ジムが水の上に浮いて見えないように
	K.box(parent, "GymQuay", hall.x0 - 2, 18, LAND_BOTTOM, -0.72, -82, 0, COLORS.quay, { mat = Enum.Material.Concrete, keep = true })
end

-- 四角 r から四角 c を引いた残り（{ x0, x1, z0, z1 } の配列・0〜4 こ）
local function minusRect(r: { number }, c: { number }): { { number } }
	if not (r[1] < c[2] and c[1] < r[2] and r[3] < c[4] and c[3] < r[4]) then
		return { r }
	end
	local out = {}
	if r[3] < c[3] then
		table.insert(out, { r[1], r[2], r[3], c[3] })
	end
	if c[4] < r[4] then
		table.insert(out, { r[1], r[2], c[4], r[4] })
	end
	local z0, z1 = math.max(r[3], c[3]), math.min(r[4], c[4])
	if r[1] < c[1] then
		table.insert(out, { r[1], c[1], z0, z1 })
	end
	if c[2] < r[2] then
		table.insert(out, { c[2], r[2], z0, z1 })
	end
	return out
end

-- TOWN-LM100: 湾の形の陸の見えない壁。いちばん外の 4 枚・遠い海のます（BAY.walls）・今の陸の前の海の壁（z −11）。
-- 遠い海のますからは、今の陸と前の浅い海（z −11 まで）とジムの下を切りぬく。z −11 の壁からは、足す陸（港のふ頭・百道の先）を切りぬく
local function buildBayBarriers(unseen, hall)
	local o = BAY.outer
	local relayout = Town13Map.ENABLED
	unseen("Barrier_OuterL", o[1] - 1, o[1], o[3] - 1, o[4] + 1)
	unseen("Barrier_OuterR", o[2], o[2] + 1, o[3] - 1, o[4] + 1)
	unseen("Barrier_OuterN", o[1], o[2], o[3] - 1, o[3])
	unseen("Barrier_OuterS", o[1], o[2], o[4], o[4] + 1)
	local cut = {
		{ hall.x0 - 3, 19, -FukuokaTown.GYM_FAR, 0 }, -- ジムとホールの下（GymQuay と同じ広さ＋すき間）
	}
	if not relayout then
		table.insert(cut, { LAND.x0, LAND.x1, -FukuokaTown.SEA_FRONT, LAND.z1 }) -- 今の陸と前の浅い海
	end
	local n = 0
	for _, r in ipairs(BAY.walls) do
		local parts = { r }
		for _, c in ipairs(cut) do
			local nextParts = {}
			for _, p in ipairs(parts) do
				for _, q in ipairs(minusRect(p, c)) do
					table.insert(nextParts, q)
				end
			end
			parts = nextParts
		end
		for _, p in ipairs(parts) do
			n += 1
			unseen("Barrier_Bay_" .. n, p[1], p[2], p[3], p[4])
		end
	end
	-- TOWN-RELAYOUT: 地区を海の中へ動かしたので、陸の前の海の壁（z −11）は作らない（海の壁は陸から 1 ます〔40〕より遠い海だけ）
	if relayout then
		return
	end
	-- 今の陸の前の海の壁（前と同じ z −12〜−11）。足す陸の上は切りぬく（港のふ頭・百道の先へ歩いて行ける）
	local front = { { LAND.x0 - 2, hall.x0 - 1, -12, -11 }, { hall.x1 + 1, LAND.x1 + 2, -12, -11 } }
	-- 切りぬく所: 台と、道・橋の外わく（ななめの道は外わくで切る）
	local holes = table.clone(BAY.land)
	for _, list in ipairs({ BAY.paths or {}, BAY.bridges }) do
		for _, b in ipairs(list) do
			local h = b.w / 2
			table.insert(holes, { math.min(b.a[1], b.b[1]) - h, math.max(b.a[1], b.b[1]) + h, math.min(b.a[2], b.b[2]) - h, math.max(b.a[2], b.b[2]) + h })
		end
	end
	for i, f in ipairs(front) do
		local parts = { f }
		for _, land in ipairs(holes) do
			local nextParts = {}
			for _, p in ipairs(parts) do
				for _, q in ipairs(minusRect(p, land)) do
					table.insert(nextParts, q)
				end
			end
			parts = nextParts
		end
		for j, p in ipairs(parts) do
			unseen(("Barrier_SeaFront_%d_%d"):format(i, j), p[1], p[2], p[3], p[4])
		end
	end
end

-- ホール（ジムの正面の外の床）のふちの低い壁と、街の外へ出られない見えない壁
local function buildBarriers(K, parent, hall)
	local wall = rgb(206, 200, 184)
	local top = 120
	local function unseen(name, x0, x1, z0, z1)
		-- 湾の形の陸の壁（Town13Land.json）は、もう動かしたあとの座標
		K.box(parent, name, x0, x1, LAND_BOTTOM, top, z0, z1, wall, { trans = 1, keep = true, raw = BAY ~= nil })
	end
	-- ホールのふち（東・西・ジムの西の角）。見える低い壁＋見えない高い壁
	local back = hall.z0 - 1.6 -- 正面の壁の厚みの中まで
	K.box(parent, "HallWall_E", hall.x1, hall.x1 + 1, 0, 4, hall.z0, 0, wall, { keep = true })
	K.box(parent, "HallWall_W", hall.x0 - 1, hall.x0, 0, 4, hall.z0, 0, wall, { keep = true })
	K.box(parent, "HallWall_SW", hall.x0 - 1, hall.gymWest, 0, 4, back, hall.z0, wall, { keep = true })
	unseen("Barrier_HallE", hall.x1, hall.x1 + 1, back, 0)
	unseen("Barrier_HallW", hall.x0 - 1, hall.x0, back, 0)
	unseen("Barrier_HallSW", hall.x0 - 1, hall.gymWest, back, hall.z0)
	if BAY then
		buildBayBarriers(unseen, hall)
		return
	end
	-- 街の外周。海側は浜辺で少し水に入れるように、岸から 11 studs 沖に置く
	unseen("Barrier_SeaRight", hall.x1 + 1, LAND.x1 + 2, -12, -11)
	unseen("Barrier_SeaLeft", LAND.x0 - 2, hall.x0 - 1, -12, -11)
	unseen("Barrier_Left", LAND.x0 - 2, LAND.x0 - 1, -12, LAND.z1 + 3)
	unseen("Barrier_Right", LAND.x1 + 1, LAND.x1 + 2, -12, LAND.z1 + 3)
	unseen("Barrier_Far", LAND.x0 - 2, LAND.x1 + 2, LAND.z1 + 2, LAND.z1 + 3)
end

-- 道（薄い板・見た目だけ）と、川にかかる橋
local function buildRoads(K, parent)
	local function road(name, x0, x1, z0, z1, lift)
		K.box(parent, name, x0, x1, 0, lift, z0, z1, COLORS.road, { collide = false })
	end
	-- TOWN-003: 天神の中（x -50〜62・z 44〜140）と博多駅のまわり（x -163〜-86・z 74〜147）の道は、
	-- PLATEAU の道路の面（Blender の見た目）を使うので、ここでは作らない
	road("Road_Avenue", -5, 5, 30, 44, 0.08) -- 広場 → 天神
	road("Road_AvenueSouth", -5, 5, 140, 150, 0.08) -- 天神 → 太宰府
	road("Road_Showa", -165, 146, 34, 42, 0.1) -- 博多 ↔ 天神 ↔ 百道
	road("Road_Kokutai", -86, -50, 100, 108, 0.1) -- 博多駅 ↔ 天神
	road("Road_KokutaiWest", 62, 92, 100, 108, 0.1) -- 天神 ↔ 大濠
	road("Road_Hakata", -112, -104, 42, 74, 0.08)
	road("Road_West", 72, 80, 14, 135, 0.08)
	road("Road_Dazaifu", -5, 60, 142, 150, 0.1) -- 太宰府の入口 → 宝満山の登り口
	-- 橋（川の穴の上・平らな板。上の面が地面と同じ高さ）と赤い手すり
	for i, z in ipairs({ 38, 104 }) do
		K.box(parent, "Bridge_" .. i, -63, -49, -0.6, 0, z - 4, z + 4, rgb(196, 190, 176))
		for _, side in ipairs({ -4, 4 }) do
			K.box(parent, "BridgeRail_" .. i, -63, -49, 0.9, 1.3, z + side - 0.2, z + side + 0.2, rgb(214, 70, 60), { collide = false })
			for _, px in ipairs({ -62.5, -56, -49.5 }) do
				K.box(parent, "BridgeRailPost_" .. i, px - 0.2, px + 0.2, 0, 1.3, z + side - 0.2, z + side + 0.2, rgb(214, 70, 60), { collide = false })
			end
		end
	end
end

-- ジムの窓側の扉を開ける（外へ 90 度）。開いた扉は当たりなし。戻り値: 開けられたか
local function openGymDoor(root)
	local shell = root:FindFirstChild("GymShell")
	local facade = shell and shell:FindFirstChild("Facade")
	local door = facade and facade:FindFirstChild("GlassDoor")
	if not (door and door:IsA("BasePart")) then
		warn("[FukuokaTown] ジムの扉（GymShell.Facade.GlassDoor）が見つからない。街は作るが、ジムから出られない")
		return false
	end
	local half = door.Size.X / 2
	local hinge = door.CFrame * CFrame.new(-half, 0, 0) -- GYM-105: 西のふち（A-23 の扉の弧。ジムの中＝南へ開く）
	door.CFrame = hinge * CFrame.Angles(0, math.rad(-90), 0) * CFrame.new(half, 0, 0)
	door.CanCollide = false
	door.Name = "GlassDoor_Open"
	return true
end

-- 扉の上（ジムの中の面）の小さな案内
local function buildExitSign(root)
	local F = GymPlan.FACADE
	local door = F.glass[1] -- 主扉（東の端）
	local mps = GymPlan.METERS_PER_STUD
	local center = Config.GYM_PLAN.ORIGIN + GymPlan.planVector((door[1] + door[2]) / 2, 3.1, F.y1 + 0.02)
	local part = Instance.new("Part")
	part.Name = "TownExitSign"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Size = Vector3.new((door[2] - door[1]) * GymPlan.PLAN_SCALE / mps, 0.5 / mps, 0.1)
	part.CFrame = CFrame.new(center)
	part.Color = rgb(255, 250, 236)
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = root
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back -- +Z＝ジムの中から見える面
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = T.TEXT.exitSign or T.TEXT.exit
	label.TextColor3 = rgb(40, 60, 90)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = gui
end

-- TOWN-REAL1X-001: 作るときに Workspace に書いた位置（写真の場所・波の場所）を、街といっしょに S 倍の位置へ直す
local function scaleWorkspaceSpots(ox: number, oz: number, model: Model)
	-- TOWN-REAL1X-002: 写真の台は 1/13 の街と同じ大きさ（1 倍の体に合わせる）。カメラも台から同じ近さ。
	-- 1 枚に入れる点は、台に近い点（足もと・頭・浜の鳥居）は同じ近さ、遠い点（海のタワー・海）は 13 倍の位置
	local PH = T.REAL1X and T.REAL1X.PHOTO
	local spot0 = Workspace:GetAttribute("PhotoSpot")
	if PH and PH.KEEP and typeof(spot0) == "Vector3" then
		local moved = TownScaler.point(spot0, ox, oz)
		local spot1 = Vector3.new(moved.X, spot0.Y, moved.Z)
		local function keep(v: Vector3): Vector3
			return spot1 + (v - spot0)
		end
		Workspace:SetAttribute("PhotoSpot", spot1)
		local cam = Workspace:GetAttribute("PhotoCamera")
		if typeof(cam) == "Vector3" then
			Workspace:SetAttribute("PhotoCamera", keep(cam))
		end
		local i = 1
		while typeof(Workspace:GetAttribute("PhotoFrame" .. i)) == "Vector3" do
			local f = Workspace:GetAttribute("PhotoFrame" .. i)
			local d = f - spot0
			local near = Vector3.new(d.X, 0, d.Z).Magnitude <= PH.NEAR
			Workspace:SetAttribute("PhotoFrame" .. i, if near then keep(f) else TownScaler.point(f, ox, oz))
			i += 1
		end
		local folder = model:FindFirstChild("PhotoSpot", true)
		if folder then
			TownScaler.shrinkFolder(folder, Vector3.new(spot1.X, 0, spot1.Z), 1 / S) -- 台・鳥居・看板を、台の足もとを中心に 1/13 の街の大きさへ
		end
	else
		for _, name in ipairs({ "PhotoSpot", "PhotoCamera" }) do
			local v = Workspace:GetAttribute(name)
			if typeof(v) == "Vector3" then
				Workspace:SetAttribute(name, TownScaler.point(v, ox, oz))
			end
		end
		local i = 1
		while typeof(Workspace:GetAttribute("PhotoFrame" .. i)) == "Vector3" do
			Workspace:SetAttribute("PhotoFrame" .. i, TownScaler.point(Workspace:GetAttribute("PhotoFrame" .. i), ox, oz))
			i += 1
		end
		local r = Workspace:GetAttribute("PhotoRadius")
		if type(r) == "number" then
			Workspace:SetAttribute("PhotoRadius", r * S)
		end
	end
	local zone = Workspace:GetAttribute("WaveZone")
	if typeof(zone) == "CFrame" then
		Workspace:SetAttribute("WaveZone", zone.Rotation + TownScaler.point(zone.Position, ox, oz))
	end
	local size = Workspace:GetAttribute("WaveSize")
	if typeof(size) == "Vector3" then
		Workspace:SetAttribute("WaveSize", size * S)
	end
end

-- parent: SmashWorld。戻り値: 街の Model（作らなかったら nil）
function FukuokaTown.build(parent)
	if not T.ENABLED then
		return nil
	end
	-- 街の基準点: x = 主扉の中心・z = ホールの床の北のふち
	local origin = Config.GYM_PLAN.ORIGIN
	local F, HS = GymPlan.FACADE, GymPlan.HALL_STRIP
	local door = F.glass[1]
	local ox = origin.X + GymPlan.planVector((door[1] + door[2]) / 2, 0, 0).X
	local oz = origin.Z + GymPlan.planVector(0, 0, HS.y0).Z
	local K = TownKit.new(ox, oz)
	-- Blender で作った見た目（ReplicatedStorage.Assets.FukuokaTown・assets/studio/build_fukuoka_town.luau）があれば、
	-- ここで作る部品は当たりだけにする。無ければ、今までどおり箱と円柱の街をそのまま見せる
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local meshes = T.USE_MESHES and not NEW and assets and assets:FindFirstChild("FukuokaTown") or nil
	-- 1/13 の街: 見た目の部品（Assets.Town13）は Town13 が 1 つずつ置く。コードで作る物は見せる（足りない物が見えなくならないように）
	K.meshMode = meshes ~= nil
	-- ホールの床の範囲（街の座標）。gymWest = ジムの西の壁の外の面
	local hall = {
		x0 = origin.X + GymPlan.planVector(HS.x0, 0, 0).X - ox,
		x1 = origin.X + GymPlan.planVector(HS.x1, 0, 0).X - ox,
		z0 = oz - (origin.Z + GymPlan.planVector(0, 0, HS.y1).Z), -- 負の値（扉の側）
		gymWest = origin.X + GymPlan.planVector(F.xMin, 0, 0).X - ox,
	}

	local model = Instance.new("Model")
	model.Name = "FukuokaTown"
	model:SetAttribute("OriginX", ox)
	model:SetAttribute("OriginZ", oz)
	model:SetAttribute("TownScale", S) -- TOWN-REAL1X-001: 1 = 1/13 の街・13 = 実寸
	builtOrigin = { x = ox, z = oz }
	-- TOWN-002: 街の範囲（リングなしで戦える場所・Arena.inTown）。見えない壁の内側ぜんぶ（浜辺・海も）から、
	-- ホール（扉の前の床）とジムを除く。ホールは x が HallMinX〜HallMaxX で、z が TownHallZ より手前（ジムの側）
	local front = Config.FUKUOKA_TOWN.STREET and Config.FUKUOKA_TOWN.STREET.ZONE_FRONT or 1
	if BAY then
		-- TOWN-LM100: いちばん外の壁の内がわぜんぶ。ジムの下は街に入れない（GymMinX〜GymMaxX で、海の壁 z −11 より奥）
		local o = BAY.outer
		-- TOWN-REAL1X-001: 街の範囲は S 倍（ホールとジムの範囲は 1 倍のまま）
		Workspace:SetAttribute("TownMinX", ox + o[1] * S)
		Workspace:SetAttribute("TownMaxX", ox + o[2] * S)
		Workspace:SetAttribute("TownMinZ", oz - o[4] * S)
		Workspace:SetAttribute("TownMaxZ", oz - o[3] * S)
		Workspace:SetAttribute("TownSeaZ", oz + (FukuokaTown.SEA_FRONT + 1) * S)
		-- FIX-TOWN-GATES-001: ジムの下の帯（GymMinX〜GymMaxX）は、街が 1 倍のときだけ。実寸の街（S 倍）ではジムは 1 倍のままで、
		-- ジムとホールはホールの帯（HallMinX〜HallMaxX・HallFarZ まで）にぜんぶ入る。S 倍した帯は海だけを「街ではない」にしていて、
		-- 大きい体で海を歩いて入ると、小さくもどって「やめる」「小さく」が消えた（Studio 確認 2026-12-28）
		if S == 1 then
			Workspace:SetAttribute("GymMinX", ox + (hall.x0 - 3))
			Workspace:SetAttribute("GymMaxX", ox + 19)
			-- FIX-AQUA-BTN-001: ジムの下の範囲に、奥のはし（見えない壁から切りぬいた z −90・buildBayBarriers の cut と同じ）を付ける。
			-- はしが無いと、ジムのまっすぐ沖（x がジムのはばの中）は外の壁まで全部「街ではない」になり、
			-- 海の水族館（lm_marineworld・x −36.8・z −255.8）の東がわで「たたかう！」「大きく」が出なかった
			Workspace:SetAttribute("GymFarZ", oz + FukuokaTown.GYM_FAR)
		end
	else
		Workspace:SetAttribute("TownMinX", ox + (LAND.x0 - 2) * S)
		Workspace:SetAttribute("TownMaxX", ox + (LAND.x1 + 2) * S)
		Workspace:SetAttribute("TownMinZ", oz - (LAND.z1 + 3) * S)
		Workspace:SetAttribute("TownMaxZ", oz + 12 * S) -- 海側の見えない壁（街の座標 z = -11）まで
	end
	Workspace:SetAttribute("HallMinX", ox + hall.x0 - 1)
	local gymEast = origin.X + GymPlan.planVector(11.2, 0, 0).X - ox -- ジムの東のはし（斜めのガラス壁の外・図面 X 10.99）。ホールより東に出ている
	Workspace:SetAttribute("HallMaxX", ox + math.max(hall.x1, gymEast) + 1)
	Workspace:SetAttribute("TownHallZ", oz - front)
	-- FIX-TOWN-GATES-001: ホールとジムの帯にも奥のはし（ジムのうしろの壁〔原点から約 54 studs〕より先・1 倍の studs）。
	-- はしが無いと、帯のまっすぐ沖は外の壁まで「街ではない」になる（1 倍の街では、海の水族館の東がわが入っていた）
	Workspace:SetAttribute("HallFarZ", oz + FukuokaTown.GYM_FAR)

	-- TOWN-REALMAP-001: 地図どおりの街。形は RealCity が出し、ここでは扉と街の範囲だけを作る（1/13 の図面の道・建物・乗り物・行事は作らない）
	if RealCity.enabled() then
		local city = RealCity.build(Vector3.new(ox, LAND_TOP, oz))
		if city then
			local lo, hi = RealCity.bounds()
			Workspace:SetAttribute("TownMinX", lo.X)
			Workspace:SetAttribute("TownMaxX", hi.X)
			Workspace:SetAttribute("TownMinZ", lo.Z)
			Workspace:SetAttribute("TownMaxZ", hi.Z)
			Workspace:SetAttribute("TownSeaZ", nil)
			realMap = true
			Workspace:SetAttribute("RealMapLive", true) -- 画面のがわ（大きくなるボタン・遊び方の出典）が見る
			model:SetAttribute("RealMap", true)
			model:SetAttribute("MeshMode", true)
			model:SetAttribute("PartCount", 0)
			model:SetAttribute("DoorOpen", openGymDoor(parent))
			model:SetAttribute("CollideSeconds", 0) -- 建物の当たりは始めからある（小さい神さまは、これを見てから置く）
			-- 前の街で焼いた印が place に残っていても、乗り物・記念写真・波・山笠を前の街の場所に出さない
			for _, name in ipairs({ "TrafficOrigin", "TrafficMode", "PhotoSpot", "PhotoCamera", "PhotoRadius", "WaveZone", "WaveSize", "RallyCenter" }) do
				Workspace:SetAttribute(name, nil)
			end
			-- 車とバス（道すじ = RealCity が出した ReplicatedStorage.RealTrafficLayout）。乗り物はクライアントが動かす。TrafficOrigin は最後に書く
			if Config.FUKUOKA_TOWN.TRAFFIC and Config.FUKUOKA_TOWN.TRAFFIC.ENABLED == true then
				-- REAL-RAIL-HWY-001: 西鉄・JR・新幹線・都市高速の高架を置き、乗り物の表に足す（失敗したら、今までの乗り物だけ）
				Workspace:SetAttribute("TrafficLines", if RealLinesBuild.build(city) then RealLines.NAME else nil)
				Workspace:SetAttribute("TrafficRoot", RealCity.root())
				Workspace:SetAttribute("TrafficLayout", "RealTrafficLayout")
				Workspace:SetAttribute("TrafficMode", "clear")
				Workspace:SetAttribute("TrafficOrigin", RealCity.root().Position)
			end
			buildExitSign(parent)
			model.Parent = parent
			model:SetAttribute("Areas", RealAreas.build(FukuokaTown.fitRealSize))
			task.spawn(FukuokaTown.runWaterRescue)
			return model
		end
	end

	-- 地図どおりの街を使わない時（OFF・用意が足りない）は、Workspace に置いてある地図の街をどける。2 つの街が重ならないように
	local unused = Workspace:FindFirstChild("Fukuoka")
	if unused then
		unused:Destroy()
	end

	local ground = K.folder(model, "Ground")
	buildLand(K, ground)
	buildBayLand(K, ground)
	buildWater(K, ground, hall)
	if not NEW then
		buildRoads(K, ground)
	end
	buildBarriers(K, K.folder(model, "Barriers"), hall)

	local rng = Random.new(T.SEED)
	FukuokaAreas.plaza(K, K.folder(model, "Plaza"), T.TEXT, rng, NEW)
	if NEW then
		require(script.Parent.Town13).build(K, model) -- TOWN-019: 道・橋・ランドマーク・間のビルと、ほかの ID の場所
	else
		FukuokaAreas.tenjin(K, K.folder(model, "Tenjin"), T.TEXT, rng)
		FukuokaAreas.hakata(K, K.folder(model, "Hakata"), T.TEXT, rng)
		FukuokaAreas.ohoriMomochi(K, K.folder(model, "OhoriMomochi"), T.TEXT, rng)
		FukuokaAreas.dazaifuHoman(K, K.folder(model, "DazaifuHoman"), T.TEXT, rng)
		FukuokaAreas.streetColliders(K, K.folder(model, "StreetColliders"))
	end

	local n = 0
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	model:SetAttribute("PartCount", n)
	-- TOWN-005: 景色の仕上げ（水の色分け・浜の波・広場の道しるべ・島の影。見た目だけ）。PartCount（当たりと看板の数）には入れない
	TownScenery.build(K, K.folder(model, "Scenery"), { top = WATER_TOP, holes = WATER_HOLES })
	-- TOWN-008: 広場の床の絵地図（見た目だけ）。TownMap は TownDistricts を通してこのモジュールを読むので、ここで読む（読みこみの輪をさける）
	require(script.Parent.TownMap).build(K, K.folder(model, "TownMap"), { land = LAND, river = FukuokaTown.RIVER, seaFront = FukuokaTown.SEA_FRONT })
	-- TOWN-006: 季節の行事の飾り（その日が期間の中のときだけ。サーバーの時計・日本の時間）
	if Config.WORLD_CLOCK and Config.WORLD_CLOCK.ENABLED == true then
		local ids = WorldClock.stateAt(os.time()).events
		events = { K = K, folder = K.folder(model, "Events"), key = table.concat(ids, ",") }
		TownEvents.build(K, events.folder, ids)
	end
	-- INTL-001: 百道の浜のきめポーズ写真の場所（台・浜の鳥居・看板。カメラはクライアント）
	TownPhotoSpot.build(K, K.folder(model, "PhotoSpot"))
	TownWaves.build(K, K.folder(model, "Waves")) -- P2-WAVE-001: 百道の浜の波の場所と看板（波そのものはクライアント）
	TownTraffic.build(K, K.folder(model, "Traffic"), meshes ~= nil or NEW) -- TOWN-011: 高架・駅・空港のさく（乗り物はクライアント）
	if meshes then
		-- 見た目のメッシュ（エリアごとの Model。基準点は街の原点に合わせてある）を、街の基準点に置く
		local visual = meshes:Clone()
		visual.Name = "Visual"
		local count = 0
		for _, area in ipairs(visual:GetChildren()) do
			if area:IsA("Model") then
				area:PivotTo(CFrame.new(ox, 0, oz))
			end
		end
		yamakasaMeshes = {}
		for _, d in ipairs(visual:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
				d.CanQuery = false
				count += 1
				if string.find(d.Name, "^Landmark_Yamakasa") then
					table.insert(yamakasaMeshes, d)
				end
			end
		end
		visual.Parent = model
		model:SetAttribute("YamakasaVisible", applyYamakasaMeshes())
		-- TOWN-009: くり返し部品（見た目だけ）。Visual の中に置くので、木の葉は WorldClockService が季節の色をかける
		model:SetAttribute("PropCount", TownProps.build(visual, ox, oz))
		model:SetAttribute("MeshCount", count)
	end
	if NEW then -- TOWN-019: 1/13 の街の見た目は Town13 が置いた。くり返し部品（並木・参道の店など）を、同じ Visual に足す
		model:SetAttribute("YamakasaVisible", false)
		local visual = model:FindFirstChild("Visual")
		if visual then
			model:SetAttribute("PropCount", TownProps.build(visual, ox, oz))
		end
	end
	TownMaterials.apply(model) -- TOWN-017: 模型らしい材質（見た目だけ・見た目のメッシュと水を置いたあと）
	model:SetAttribute("MeshMode", meshes ~= nil or NEW)
	if S ~= 1 then
		-- TOWN-REAL1X-001: できた街を、扉の中心（街の原点・高さ 0）から S 倍に広げる（長い箱は先に切る）。
		-- 作るときの数字（K.w・表）は 1/13 のまま。世界の位置にするときだけ S をかける（toWorld・属性・クライアントの W）
		local report = TownScaler.apply(model, ox, oz)
		if report then
			model:SetAttribute("ScaleSplit", report.split)
			model:SetAttribute("ScalePieces", report.pieces)
		end
		scaleWorkspaceSpots(ox, oz, model)
		-- TOWN-REAL1X-002: 屋台など人の大きさの物を、1 倍の子に合う大きさへもどす（Config REAL1X.PROPS）
		local PR = T.REAL1X and T.REAL1X.PROPS
		if PR then
			model:SetAttribute("ScaleFitProps", TownScaler.fitProps(model, S, PR.FACTOR, PR.GROUPS))
		end
		-- TOWN-SIZE-001: 人の大きさの物（町家・家・神社・灯ろう・木・自販機・山笠など）を実物の大きさにそろえる（Config REAL1X.FIT）
		FukuokaTown.fitRealSize(model, ox, oz)
		-- Codex PR #340 P1: 水と水の底は、深さを S 倍にしない（1/13 の街と同じ 1.4 の深さ・底は陸の 2.2 下）。
		-- 前は底が Y −28.6 まで下がり、1 倍の体では川・池・海から陸へ上がれなかった。水の上の色の板と浜の白い波も水面にもどす
		model:SetAttribute("ScaleKeepHeight", TownScaler.keepHeight(model, S, { "Seabed", "Water", "BeachFoam" }, { "WaterTint_" }))
		-- ストリーミングの目標の遠さ（place の 1024 studs）は、1/13 の街ならほぼ全部が入ったが、S 倍の街では近くの数ブロックだけになり、
		-- 遠くの名所が消える。街は今までどおり全部読みこむ（部品の数・メモリは 1/13 の街と同じ）
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end
	model.Parent = parent
	-- TOWN-COLLIDE-001: 見えているのにすりぬける大きな物（山・名所・ビル）に当たりをつける（Workspace に入れたあと・レイで測る）。
	-- メッシュの細かい形を読むのに時間がかかるので、サーバーの始まりを止めないよう別に動かす（終わると街の属性 CollideSeconds が付く）
	task.spawn(function()
		local ok, err = pcall(require(script.Parent.TownSolidify).apply, model)
		if not ok then
			warn("[TownSolidify] " .. tostring(err))
		end
	end)

	model:SetAttribute("DoorOpen", openGymDoor(parent))
	buildExitSign(parent)
	if S ~= 1 then
		task.spawn(FukuokaTown.runWaterRescue) -- Codex PR #340 P1: 水の中に長くいる子を、近くの陸へもどす
	end
	return model
end

-- Codex PR #340 P1（TOWN-REAL1X-001 だけ）: 水の中（FukuokaTown.inWater）に RESCUE_SECONDS より長くいる子を、近くの陸へもどす。
-- 水は浅くしたのでふつうはジャンプで上がれるが、岸が高い所（岸壁・橋のたもと）でも、こまらないように。4 秒は、ジャンプで上がる子をじゃましない長さ。
-- 陸 = 上から下へのレイが、地面の高さ（LAND_TOP）の近くで当たりのある部品に当たり、そこが水の中でない所。近い所から順に探す
local RESCUE_SECONDS = 4
local RESCUE_CHECK = 1
local function landNear(position: Vector3, ignore: { Instance }): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	for r = 6, 900, 6 do
		local n = math.clamp(math.floor(r / 3), 12, 48)
		for i = 0, n - 1 do
			local a = i / n * 2 * math.pi
			local x, z = position.X + math.cos(a) * r, position.Z + math.sin(a) * r
			local ground = FukuokaTown.landAt(Vector3.new(x, 0, z)) -- TOWN-REALMAP-001: 地図どおりの街は、場所ごとの高さ（今までの街は LAND_TOP = 0）
			local hit = Workspace:Raycast(Vector3.new(x, ground + 60, z), Vector3.new(0, -80, 0), params)
			if hit and hit.Position.Y >= ground - 0.5 and hit.Position.Y <= ground + 4 then
				if not FukuokaTown.inWater(hit.Position + Vector3.new(0, 3, 0)) then
					return hit.Position
				end
			end
		end
	end
	return nil
end

function FukuokaTown.runWaterRescue()
	local Players = game:GetService("Players")
	local wet: { [Player]: number } = {}
	Players.PlayerRemoving:Connect(function(player)
		wet[player] = nil
	end)
	while builtOrigin do
		task.wait(RESCUE_CHECK)
		for _, player in ipairs(Players:GetPlayers()) do
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			if root and humanoid and humanoid.Health > 0 and not root.Anchored and FukuokaTown.inWater(root.Position) then
				wet[player] = (wet[player] or 0) + RESCUE_CHECK
				if wet[player] >= RESCUE_SECONDS then
					wet[player] = nil
					local ignore = {}
					for _, p in ipairs(Players:GetPlayers()) do
						if p.Character then
							table.insert(ignore, p.Character)
						end
					end
					local stand = landNear(root.Position, ignore)
					if stand then
						root.AssemblyLinearVelocity = Vector3.zero
						char:PivotTo(CFrame.new(stand + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2 + 0.3, 0)) * root.CFrame.Rotation)
					end
				end
			else
				wet[player] = nil
			end
		end
	end
end

-- TOWN-004: Roblox の位置 → 街の座標（x = 扉を出て右が＋・z = 扉から前へが＋。TownKit の K.w の逆）。街を作っていなければ nil
-- TOWN-006: 行事の期間に入った・終わったとき（サーバーが日をまたいで動いているとき）に、飾りと当たりを作り直す。
-- WorldClockService.refresh から呼ぶ。行事の一覧が前と同じなら何もしない。戻り値: 作り直したら true
-- TOWN-SIZE-001: 13 倍に広げた街の、人の大きさの物を実物の大きさにそろえる（Config REAL1X.FIT・表は docs/proposals/town_size_001）。
-- こわせる建物の f は属性 Fit_<id>（TownSmashService がこわせる四角を同じ f 倍にする）。数は属性 FitBuildings・FitModels・FitGroups・FitHeights
function FukuokaTown.fitRealSize(model: Model, ox: number, oz: number)
	local FIT = T.REAL1X and T.REAL1X.FIT
	if S == 1 or not (FIT and FIT.ENABLED == true) then
		return
	end
	local ok, layout = pcall(function()
		return require(Shared:WaitForChild(if NEW then "Town13SmashLayout" else "TownSmashLayout", 10)) :: any
	end)
	if ok and type(layout) == "table" and type(layout.buildings) == "table" then
		local factors = TownScaler.fitBuildings(model, layout.buildings, FIT.BUILDINGS or {}, function(d)
			local cx, cz = (d.x0 + d.x1) / 2, (d.z0 + d.z1) / 2
			cx, cz = Town13Map.shift(cx, cz) -- TOWN-RELAYOUT: 地区ごとに動かした場所（TownSmashService と同じ）
			return Vector3.new(ox + cx * S, (d.y0 or 0) * S, oz - cz * S), (d.x1 - d.x0) / 2 * S, (d.z1 - d.z0) / 2 * S
		end, 1.6 * S)
		local n = 0
		for id, f in factors do
			model:SetAttribute("Fit_" .. id, f)
			n += 1
		end
		model:SetAttribute("FitBuildings", n)
	end
	model:SetAttribute("FitModels", TownScaler.fitModels(model, FIT.MODELS or {}))
	model:SetAttribute("FitGroups", TownScaler.fitGroups(model, FIT.GROUPS or {}))
	model:SetAttribute("FitHeights", TownScaler.fitHeights(model, FIT.HEIGHT or {}))
end

function FukuokaTown.refreshEvents(ids: { string }): boolean
	if not events or not events.folder.Parent then
		return false
	end
	local key = table.concat(ids, ",")
	if key == events.key then
		return false
	end
	events.folder:ClearAllChildren()
	TownEvents.build(events.K, events.folder, ids)
	if S ~= 1 and builtOrigin then
		TownScaler.scale(events.folder, builtOrigin.x, builtOrigin.z, S) -- TOWN-REAL1X-001: 作り直した飾りも S 倍
		local FIT = T.REAL1X and T.REAL1X.FIT
		if FIT and FIT.ENABLED == true then -- TOWN-SIZE-001: 作り直した山笠も実物の大きさに
			TownScaler.fitGroups(events.folder, FIT.GROUPS or {})
			TownScaler.fitModels(events.folder, FIT.MODELS or {})
		end
	end
	events.key = key
	local town = events.folder.Parent
	local on = applyYamakasaMeshes()
	if town then
		town:SetAttribute("YamakasaVisible", on)
	end
	return true
end

-- TOWN-SPAR-001: その体（HumanoidRootPart の位置）が水の中か。水は当たりのない見た目の箱なので、水の穴か陸の外（海）にいて、
-- 体が陸の上より低いときを水の中とする（橋の上・浜の上は陸より高いので入らない）
function FukuokaTown.inWater(rootPosition: Vector3): boolean
	if realMap then
		local y, wet = RealCity.ground(rootPosition.X, rootPosition.Z)
		return y ~= nil and wet and rootPosition.Y <= y + 1.8
	end
	local x, z = FukuokaTown.toTown(rootPosition)
	if x == nil or z == nil then
		return false
	end
	if rootPosition.Y > LAND_TOP + 1.8 then
		return false
	end
	-- TOWN-RELAYOUT: 作った陸（動かしたあと）の上か。上なら、動かす前の点で水の穴を見る
	local rx, rz = FukuokaTown.toTownRaw(rootPosition)
	local on, ux, uz = Town13Map.onLand(rx :: number, rz :: number)
	if not NEW then
		on = not (x < LAND.x0 or x > LAND.x1 or z < LAND.z0 or z > LAND.z1)
		ux, uz = x, z
	end
	if not on then
		return not FukuokaTown.onBayLand(rx :: number, rz :: number)
	end
	x, z = ux, uz
	for _, h in ipairs(WATER_HOLES) do
		if x > h.x0 and x < h.x1 and z > h.z0 and z < h.z1 then
			return true
		end
	end
	return false
end

-- その場所の地面の高さ（世界の Y）。今までの街は、どこも平らな LAND_TOP。地図どおりの街は、土地の高さがちがう（水の所は水の面）
function FukuokaTown.landAt(position: Vector3): number
	if realMap then
		return RealCity.ground(position.X, position.Z) or LAND_TOP
	end
	return LAND_TOP
end

-- その場所の水の面の高さ（世界の Y）
function FukuokaTown.waterAt(position: Vector3): number
	return if realMap then FukuokaTown.landAt(position) else WATER_TOP
end

function FukuokaTown.isRealMap(): boolean
	return realMap
end

-- TOWN-LM100: 街の座標（x, z・動かしたあと）が、今の陸の外の名所の台・道・島への橋の上か（湾の形の陸を使わないときは false）
function FukuokaTown.onBayLand(x: number, z: number): boolean
	if not BAY then
		return false
	end
	for _, r in ipairs(BAY.land) do
		if x >= r[1] and x <= r[2] and z >= r[3] and z <= r[4] then
			return true
		end
	end
	local strips = table.clone(BAY.bridges)
	for _, b in ipairs(BAY.paths or {}) do
		table.insert(strips, b)
	end
	for _, b in ipairs(strips) do
		local ax, az, bx, bz = b.a[1], b.a[2], b.b[1], b.b[2]
		local vx, vz = bx - ax, bz - az
		local t = math.clamp(((x - ax) * vx + (z - az) * vz) / math.max(vx * vx + vz * vz, 1e-6), 0, 1)
		local px, pz = ax + vx * t - x, az + vz * t - z
		if px * px + pz * pz <= (b.w / 2) ^ 2 then
			return true
		end
	end
	return false
end

-- TOWN-GODS-001: 街の座標（x, z）→ 世界の位置（Y は地面の高さ LAND_TOP）。街を作る前は nil。
-- TOWN-RELAYOUT: 街の座標は「動かす前」の数字（TownKit の K.w と同じ）。地区ごとのずれを足す
function FukuokaTown.toWorld(x: number, z: number): Vector3?
	if not builtOrigin then
		return nil
	end
	if realMap then
		return FukuokaTown.rawToWorld(x, z) -- 1/13 の図面のずれは使わない（扉からの遠さだけ）
	end
	local sx, sz = Town13Map.shift(x, z)
	return Vector3.new(builtOrigin.x + sx * S, LAND_TOP, builtOrigin.z - sz * S) -- TOWN-REAL1X-001: S 倍

end

-- TOWN-GODS-MORE-001: 動かしたあとの街の座標（名所の台・Town13LM100.json と同じ数字）→ 世界の位置（toTownRaw の逆）。街を作る前は nil
function FukuokaTown.rawToWorld(x: number, z: number): Vector3?
	if not builtOrigin then
		return nil
	end
	local at = Vector3.new(builtOrigin.x + x * S, LAND_TOP, builtOrigin.z - z * S)
	return Vector3.new(at.X, FukuokaTown.landAt(at), at.Z)
end

-- 世界の位置 → 動かしたあとの街の座標（ずれを引かない・名所の台や Town13Land.json と同じ数字）
function FukuokaTown.toTownRaw(position: Vector3): (number?, number?)
	if not builtOrigin then
		return nil, nil
	end
	return (position.X - builtOrigin.x) / S, (builtOrigin.z - position.Z) / S -- TOWN-REAL1X-001: S 倍の逆
end

-- 世界の位置 → 動かす前の街の座標（toWorld の逆）
function FukuokaTown.toTown(position: Vector3): (number?, number?)
	local x, z = FukuokaTown.toTownRaw(position)
	if x == nil or z == nil then
		return nil, nil
	end
	if realMap then
		return x, z
	end
	return Town13Map.unshift(x, z)
end

return FukuokaTown
