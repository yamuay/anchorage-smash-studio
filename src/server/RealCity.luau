-- TOWN-REALMAP-001: 地図どおりの福岡（国土交通省 PLATEAU 福岡市 2024 年度の建物・道・地形を加工。百道〜博多駅 8.0 × 3.2 km・1 倍 = 実寸）。
-- オーナー 2026-12-31「PLATEAU を使って地図とまったく同じ都市や地形を再現」「街を吹っ飛ばすや、神々が徘徊したり、襲ってきたりする
-- これまでの機能群も新しい街並みに入れるように」。Config.FUKUOKA_TOWN.REALMAP.ENABLED = false（はじめの値）なら何もせず、今までの街のまま。
--
-- 街の部品は ServerStorage.RealCity に入れておき（組み立ては Studio で 1 回だけ）、始まる時に Workspace へ移す（写しは作らない。約 35,500 けん）:
--   Fukuoka（Model）  Ground・Trees・Landmarks・Cells（140 m のます c_<i>_<j> = Atomic の Model。部品の名前 = 建物の id）
--   Far（Model）      遠くから見る軽い形 fc_<i>_<j>（近くのますが届いたらクライアントの RealCityFar がかくす）
--   Safe（StringValue） こわれない建物（神社・お寺など）の id
--   Places（StringValue） 扉の場所と名所の一覧（JSON { door = { x, y, z, yaw }, landmarks = { { id, x, y, r, hero } } }）
--                     street = 道の上の入口（はじめての体験が始まる所）・lift = 屋上のジムと道を行き来するエレベーター（StoreLift が読む）。どちらも無くてよい（STORE-GYMS-001）
--   Areas（Folder）   街の外のジム（大橋・荒江）のまわりの形。RealAreas が置く（無ければ出さない）
--   Traffic（StringValue） 車とバスと電車の道すじ（JSON。RealTraffic が読む）
--   Later（Folder）   扉から遠います（中身は Cells と同じ）。最初の子のキャラが出たあとに、近い順に Cells へ移す（bringLater）
--   Rows（Folder）    建物の四角の表（StringValue）。"#i_j" の行のあとに 1 四角 1 行 "id|x,z,hx,hz,角度,下の高さ,上の高さ"
-- 表と部品は「北が −Z」の向きで作ってある。ジムの扉（長浜）が街の原点に来て、扉の前が −Z になるように、全体を ROOT で動かす。
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local LandmarkBook = require(Shared.LandmarkBook)
local RealLandmarks = require(Shared.RealLandmarks)
local RealTraffic = require(Shared.RealTraffic)

local RealCity = {}

local R = Config.FUKUOKA_TOWN.REALMAP

function RealCity.enabled(): boolean
	return type(R) == "table" and R.ENABLED == true and Config.FUKUOKA_TOWN.ENABLED == true
end

local cells = {} -- [ます] = { { id, line } }（遠くの形の作り直しに使う）
local records = {} -- [id] = 建物（TownSmashService に渡す形）
local list = {}
local root = CFrame.new()
local downFolder: Folder? = nil
local extra: any = {} -- STORE-GYMS-001: Places の street・lift

-- 街の表の座標 → 世界
function RealCity.root(): CFrame
	return root
end

-- STORE-GYMS-001: 長浜のジムは、ビルの屋上にある。表の { x, y, z, yaw } → 世界の位置と向き（yaw = 北から右回りの度・前が −Z）
local function spotCf(q: any): CFrame?
	if type(q) ~= "table" or type(q.x) ~= "number" or type(q.y) ~= "number" or type(q.z) ~= "number" then
		return nil
	end
	return root * CFrame.new(q.x, q.y, q.z) * CFrame.Angles(0, -math.rad(tonumber(q.yaw) or 0), 0)
end

-- ビルの下の、道の上の入口（はじめての体験が始まる所）。屋上のジムでない街・街を出していない時は nil（今までどおり扉の前を使う）
function RealCity.streetDoor(): Vector3?
	local cf = if RealCity.live() then spotCf(extra.street) else nil
	return cf and cf.Position
end

-- エレベーターの 2 つの戸 { low = 下の戸, high = 屋上の戸 }（戸の前の床のまん中・前が −Z）。無ければ nil
function RealCity.lift(): { low: CFrame, high: CFrame }?
	local q = if RealCity.live() then extra.lift else nil
	local low, high = spotCf(type(q) == "table" and q.low), spotCf(type(q) == "table" and q.high)
	return if low and high then { low = low, high = high } else nil
end

-- 1 行を読む。形がおかしければ nil
local function readRow(line: string)
	local id, x, z, hx, hz, a, y0, y1 = string.match(line, "^([^|]+)|([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+)$")
	local n = { tonumber(x), tonumber(z), tonumber(hx), tonumber(hz), tonumber(a), tonumber(y0), tonumber(y1) }
	if id == nil or #n ~= 7 then
		return nil
	end
	local cf = root * CFrame.new(n[1], n[6], n[2]) * CFrame.Angles(0, math.rad(n[5]), 0)
	return id, { center = cf.Position, hx = n[3], hz = n[4], top = cf.Position.Y + n[7] - n[6], ax = cf.RightVector }
end

-- 神社とお寺はこわれない（オーナー 2026-11-30「神社仏閣以外は」）。地図のデータには名前が無く、用途の番号 422（文教厚生 = 学校・病院・
-- 神社・お寺など）でしか分からないので、こわれない側に広めにとる: 高さ 20 m 以下の 422 と、有名な神社・お寺から 130 m の用途不明の低い建物。
-- 一覧は ServerStorage.RealCity.Safe（StringValue・1 行に 1 つの id）
local safe: { [string]: boolean } = {}
local function readSafe(v: Instance?): boolean
	if not (v and v:IsA("StringValue")) then
		return false
	end
	for id in string.gmatch(v.Value, "[^\n]+") do
		safe[id] = true
	end
	return next(safe) ~= nil
end

local function readRows(folder: Instance)
	local bad = 0
	for _, v in ipairs(folder:GetChildren()) do
		if v:IsA("StringValue") then
			local cell = nil
			for line in string.gmatch(v.Value, "[^\n]+") do
				RealCity.breathe()
				if string.sub(line, 1, 1) == "#" then
					cell = string.sub(line, 2)
					cells[cell] = cells[cell] or {}
				elseif cell then
					local id, box = readRow(line)
					if id and box then
						table.insert(cells[cell], { id = id, line = line })
						local b = records[id]
						if b == nil then
							b = { id = id, cell = cell, boxes = {}, parts = {}, colliders = {} }
							records[id] = b
							table.insert(list, b)
						end
						table.insert(b.boxes, box)
					else
						bad += 1
					end
				end
			end
		end
	end
	if bad > 0 then
		warn("[RealCity] 読めない行 " .. bad)
	end
end

-- ます k の「立っている建物の四角」を配る。こわれた建物があるますだけ（クライアントは遠くの形をこれで作り直す）。全部もどったら消す
local function syncCell(k: string, isDown: (string) -> boolean)
	local folder = downFolder
	local rows = cells[k]
	if not folder or not rows then
		return
	end
	local n, keep = 0, {}
	for _, r in ipairs(rows) do
		if isDown(r.id) then
			n += 1
		else
			table.insert(keep, r.line)
		end
	end
	local v = folder:FindFirstChild(k)
	if n == 0 then
		if v then
			v:Destroy()
		end
		return
	end
	if not v then
		local s = Instance.new("StringValue")
		s.Name = k
		s.Value = table.concat(keep, "\n")
		s.Parent = folder
	else
		(v :: StringValue).Value = table.concat(keep, "\n")
	end
end

-- 1 回に何けんもこわれる時（つながるドカーン・大はにわ）に、同じますを何回も作り直さない（まとめて次の回に 1 回）
local dirty: { [string]: boolean } = {}
local waiting = false
function RealCity.changed(id: string, isDown: (string) -> boolean)
	local b = records[id]
	if not b or b.cell == "lm" then
		return -- 名所は、いつも本物が届いていて遠い形が無い（部品が消えるだけでよい）
	end
	dirty[b.cell] = true
	if waiting then
		return
	end
	waiting = true
	task.defer(function()
		waiting = false
		local now = dirty
		dirty = {}
		for k in pairs(now) do
			syncCell(k, isDown)
		end
	end)
end

-- こわせる建物の一覧。{ id, cell, boxes = { 四角 }, parts = { 見た目の部品 }, colliders = { 当たりの部品 } }
function RealCity.buildings()
	return list
end

-- 街の範囲（世界の座標。ななめに置くので、四角を囲む箱）
function RealCity.bounds(): (Vector3, Vector3)
	local Z = R.SIZE
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, x in ipairs({ Z.x0, Z.x1 }) do
		for _, z in ipairs({ Z.z0, Z.z1 }) do
			local p = root * Vector3.new(x, 0, z)
			lo, hi = lo:Min(p), hi:Max(p)
		end
	end
	return lo, hi
end

-- 世界の (x, z) の地面の高さと、水か。街の外・まだ地面が無い所は nil。
-- 神々・大はにわが 1 回に何十回も聞くので、GRID studs のますで覚えておく（地面は動かない）
local GRID = 6
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
local groundOf: { [number]: number } = {}
local waterOf: { [number]: boolean } = {}
function RealCity.ground(x: number, z: number): (number?, boolean)
	local ix, iz = math.round(x / GRID), math.round(z / GRID)
	local key = ix * 65536 + iz
	local y = groundOf[key]
	if y == nil then
		local hit = Workspace:Raycast(Vector3.new(ix * GRID, 1200, iz * GRID), Vector3.new(0, -1600, 0), groundParams)
		y = if hit then hit.Position.Y else -math.huge
		groundOf[key] = y
		if hit and string.sub(hit.Instance.Name, 1, 5) == "water" then
			waterOf[key] = true
		end
	end
	return if y > -math.huge then y else nil, waterOf[key] == true
end

-- 立つ所（足もとの位置）が水の中か。ますで覚えた高さでなく、その場所の本当の水の面で見る（ワープ・大きくなる時の行き先・Codex A1 P2）。
-- 水の板は当たりが無いので、当たる部品をさがすレイでは底に着く。橋の上は水の面より高いので水ではない
function RealCity.wetAt(foot: Vector3): boolean
	local list = groundParams.FilterDescendantsInstances
	if #list == 0 then
		return false
	end
	local city = Workspace:FindFirstChild("Fukuoka")
	local marks = city and city:FindFirstChild("Landmarks")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = list
	local hit = Workspace:Raycast(Vector3.new(foot.X, 1200, foot.Z), Vector3.new(0, -1600, 0), params)
	if hit and (hit.Instance.Name == "AreaSea" or string.find(string.lower(hit.Instance.Name), "water", 1, true)) and foot.Y <= hit.Position.Y + 1 then
		return true
	end
	-- 運河の水（名所の部品）
	for _, d in ipairs(if marks then marks:GetChildren() else {}) do
		if d.Name == "hero_canal_water" and d:IsA("BasePart") then
			local p = d.CFrame:PointToObjectSpace(foot)
			if math.abs(p.X) <= d.Size.X / 2 and math.abs(p.Z) <= d.Size.Z / 2 and p.Y <= d.Size.Y / 2 + 0.5 then
				return true
			end
		end
	end
	return false
end

-- 地図の m（x = 東・y = 北・起点は長浜）と世界の位置。街を出していない時は nil
local M = 1 / 0.28 -- 1 m = 3.5714 studs（実寸）
local ready = false
-- 地面のフォルダー（囲む箱で空きを調べる時に外す。高さは landAt・レイで見る）
function RealCity.groundFolder(): Instance?
	return if ready then groundParams.FilterDescendantsInstances[1] else nil
end

-- EXPAND-AREAS-003: 街と別エリアの地面を全部。坂のくさびは囲む箱が面より上へ出るので、空きを調べる時は全部外す
function RealCity.groundFolders(): { Instance }
	return if ready then table.clone(groundParams.FilterDescendantsInstances) else {}
end

-- 地図どおりの街を本当に出したか（ENABLED = true でも、place に形が無ければ今までの街のまま = false）
function RealCity.live(): boolean
	return ready
end

-- 街の外の別エリア（RealAreas が入れる）。{ id, rect, front, look, spots, district }。Arena.inTown はクライアントでも聞くので、範囲は属性で配る
local areas: { any } = {}
local publishedAreas = 0
function RealCity.clearGroundCache()
	table.clear(groundOf)
	table.clear(waterOf)
end

-- EXPAND-AREAS-002: つないだ地域の地面（近くのますだけが入るフォルダ）
local linkedGroundAdded = false
function RealCity.addLinkedGround(folder: Instance)
	if linkedGroundAdded then
		return
	end
	linkedGroundAdded = true
	local list = groundParams.FilterDescendantsInstances
	table.insert(list, folder)
	groundParams.FilterDescendantsInstances = list
	RealCity.clearGroundCache()
end

function RealCity.addArea(area: any, grounds: { Instance })
	table.insert(areas, area)
	local r = area.rect
	if not area.link then
		publishedAreas += 1
		Workspace:SetAttribute("TownArea" .. publishedAreas, Rect.new(r.x0, r.z0, r.x1, r.z1))
	end
	local list = groundParams.FilterDescendantsInstances
	for _, g in ipairs(grounds) do
		table.insert(list, g)
		for _, p in ipairs(g:GetDescendants()) do
			if p:IsA("BasePart") and p.CanCollide then
				p:SetAttribute("TownCollide", "RealGround")
			end
		end
	end
	groundParams.FilterDescendantsInstances = list
	table.clear(groundOf)
	table.clear(waterOf)
end

function RealCity.areaAt(position: Vector3): any?
	for _, a in ipairs(areas) do
		local r = a.rect
		if a.link then
			local p = root:PointToObjectSpace(position)
			local l = a.link
			if p.X >= l.x0 and p.X <= l.x1 and p.Z >= l.z0 and p.Z <= l.z1 then
				return a
			end
		elseif position.X >= r.x0 and position.X <= r.x1 and position.Z >= r.z0 and position.Z <= r.z1 then
			return a
		end
	end
	return nil
end

function RealCity.area(id: string): any?
	for _, a in ipairs(areas) do
		if a.id == id then
			return a
		end
	end
	return nil
end

-- その名所（LandmarkBook100 の id）がある別エリア
function RealCity.areaOfLandmark(id: string): any?
	for _, a in ipairs(areas) do
		for _, s in ipairs(a.spots) do
			if s.id == id then
				return a
			end
		end
	end
	return nil
end

function RealCity.toMap(position: Vector3): (number?, number?)
	if not ready then
		return nil, nil
	end
	local p = root:PointToObjectSpace(position)
	return p.X / M - 400, -p.Z / M - 400
end

function RealCity.fromMap(x: number, y: number): Vector3?
	if not ready then
		return nil
	end
	local p = root * Vector3.new((x + 400) * M, 0, -(y + 400) * M)
	return Vector3.new(p.X, (RealCity.ground(p.X, p.Z)) or p.Y, p.Z)
end

-- その場所の名所の id（LandmarkBook・LandmarkBook100 の id）
function RealCity.landmarkAt(position: Vector3): string?
	local area = RealCity.areaAt(position)
	if area then
		for _, s in ipairs(area.spots) do
			if (position.X - s.x) ^ 2 + (position.Z - s.z) ^ 2 <= s.r * s.r then
				return s.id
			end
		end
		return nil
	end
	local x, y = RealCity.toMap(position)
	local q = if x and y then RealLandmarks.at(x, y) else nil
	return q and q.id
end

-- 名所の名前の札の場所（見えない小さな部品）。札の見た目とタップはクライアントの LandmarkTags（今までの街と同じ印）
local function buildLabels(parent: Instance, landmarks: Instance?)
	local folder = Instance.new("Folder")
	folder.Name = "LandmarkLabels"
	for _, q in ipairs(RealLandmarks.LIST) do
		local card = LandmarkBook.get(q.id)
		local at = RealCity.fromMap(q.x, q.y)
		if card and at then
			local body = q.hero and landmarks and landmarks:FindFirstChild(q.hero)
			local top = at.Y + 40
			if body and body:IsA("BasePart") then
				at, top = body.Position, body.Position.Y + body.ExtentsSize.Y / 2
			end
			local a = Instance.new("Part")
			a.Name = "RealLabel_" .. q.id
			a.Size = Vector3.one * 0.2
			a.Transparency = 1
			a.Anchored = true
			a.CanCollide, a.CanTouch, a.CanQuery, a.CastShadow = false, false, false, false
			a.Position = Vector3.new(at.X, top + 12, at.Z)
			a:SetAttribute("LandmarkId", q.id)
			a:SetAttribute("LabelText", card.name)
			CollectionService:AddTag(a, "LandmarkTag")
			a.Parent = folder
		end
	end
	folder.Parent = parent
end

-- 街のはしの見えない壁（ジムは街の中にあるので、扉の所に穴はいらない）
local function buildWalls(parent: Instance)
	local Z, H = R.SIZE, R.WALL_HEIGHT
	local cx, cz, w, d = (Z.x0 + Z.x1) / 2, (Z.z0 + Z.z1) / 2, Z.x1 - Z.x0, Z.z1 - Z.z0
	local folder = Instance.new("Folder")
	folder.Name = "Barriers"
	local LONG = 2000 -- 1 つの部品は 2048 studs まで
	local function wall(ax: number, az: number, bx: number, bz: number)
		local len = math.max(math.abs(bx - ax), math.abs(bz - az))
		local n = math.ceil(len / LONG)
		for i = 1, n do
			local t = (i - 0.5) / n
			local p = Instance.new("Part")
			p.Name = "RealCityWall"
			p.Anchored = true
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p.Transparency = 1
			p.Size = if ax == bx then Vector3.new(4, H, len / n) else Vector3.new(len / n, H, 4)
			p.CFrame = root * CFrame.new(ax + (bx - ax) * t, H / 2 - 60, az + (bz - az) * t)
			p.Parent = folder
		end
	end
	wall(cx - w / 2, cz - d / 2, cx + w / 2, cz - d / 2)
	wall(cx - w / 2, cz + d / 2, cx + w / 2, cz + d / 2)
	wall(cx - w / 2, cz - d / 2, cx - w / 2, cz + d / 2)
	wall(cx + w / 2, cz - d / 2, cx + w / 2, cz + d / 2)
	folder.Parent = parent
end

-- 部品 → 建物の id。名所は 1 けんが何枚かの部品なので、属性 B（無ければ名前）。当たりだけの見えない箱は見た目に入れない
local function collect(parent: Instance?)
	for i, p in ipairs(if parent then parent:GetDescendants() else {}) do
		if i % 500 == 0 then
			RealCity.breathe()
		end
		if p:IsA("BasePart") then
			local own = p:GetAttribute("B")
			local b = records[if typeof(own) == "string" then own else p.Name]
			if b then
				if p.CanCollide then
					table.insert(b.colliders, p)
				end
				if p.Transparency < 1 then
					table.insert(b.parts, p)
				end
			end
		end
	end
end

-- 始まる時の重い仕事を小分けにする（1 回の続けた仕事が長いと、サーバーがスクリプトを止める）。0.15 秒ごとに 1 回ゆずる
local slice = 0
function RealCity.breathe()
	if os.clock() - slice > 0.15 then
		task.wait()
		slice = os.clock()
	end
end

-- StringValue の JSON を読む。無い・読めない時は nil
local function readJson(v: Instance?): any?
	if not (v and v:IsA("StringValue")) then
		return nil
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, v.Value)
	return if ok and type(data) == "table" then data else nil
end

-- 扉から遠います（ServerStorage.RealCity.Later）を、最初の子のキャラが出たあとに、近い順に少しずつ出す。
-- はじめから約 17 万この部品が Workspace にあると、できたばかりのサーバーに入った子のキャラが出るまで約 10 秒かかる
-- （写しで測った 2027-01-01: 全部 8.6〜10.5 秒・近くのますだけ 1.4 秒。サーバーが起動して 30 秒たってから入った子は 0.8 秒）。
-- 移すまでの間も、遠い形（Far）は見えていて、こわせる建物の一覧にも入っている
-- 1 コマに出すますの数。サーバーに余裕があればふやし、コマが長くなったらへらす（写しで測った 2027-01-01:
-- 1 ますずつ 19.6 秒・4 ますずつ 9.2 秒・12 ますずつ 7.8 秒だがサーバーが約 15 コマまで落ちる）
local LATER_MAX = 4
local LATER_SLOW, LATER_FAST = 1 / 40, 1 / 52 -- 1 コマがこれより長ければ 1 へらす・短ければ 1 ふやす（秒）
local NEAR_FIRST = 700 -- 人のまわり・ワープの行き先のまわりの、この studs までは先に出す（ます 1 つは 500 studs 四方）
local waitingCells: { any } = {} -- まだ出していないます（扉に近い順）。{ m = ますの Model, p = まん中 }
local cellsHome: Instance? = nil

-- at のまわりの、まだ出していないますを、今すぐ出す。立つ所をさがす前に呼ぶ（まだ無いビルの中に立たせない）
local linkLoader: ((Vector3) -> ())? = nil
function RealCity.onBringNear(f: (Vector3) -> ())
	linkLoader = f
end

-- EXPAND-AREAS-002: 道がつながる所だけ、街のはしの壁を開ける
function RealCity.openGates(gates: { any })
	local city = Workspace:FindFirstChild("Fukuoka")
	local barriers = city and city:FindFirstChild("Barriers")
	if not barriers then
		return
	end
	local Z = R.SIZE
	for _, p in ipairs(barriers:GetChildren()) do
		if p:IsA("BasePart") and p.Name == "RealCityWall" then
			local c = root:PointToObjectSpace(p.Position)
			local cframe = root:ToObjectSpace(p.CFrame)
			local side = nil
			if math.abs(c.Z - Z.z1) < 1 and cframe.RightVector.X > 0.99 then
				side = "S"
			elseif math.abs(c.X - Z.x1) < 1 and cframe.RightVector.X > 0.99 then
				side = "E"
			end
			if side then
				local horizontal = p.Size.X > p.Size.Z
				if (side == "S" and not horizontal) or (side == "E" and horizontal) then
					side = nil
				end
			end
			if side then
				local center = if side == "S" then c.X else c.Z
				local length = if side == "S" then p.Size.X else p.Size.Z
				local pieces = { { center - length / 2, center + length / 2 } }
				local cut = false
				for _, g in ipairs(gates) do
					if g.side == side then
						local a, b = g.at - g.half, g.at + g.half
						local remaining = {}
						for _, iv in ipairs(pieces) do
							if b <= iv[1] or a >= iv[2] then
								table.insert(remaining, iv)
							else
								cut = true
								if a > iv[1] then
									table.insert(remaining, { iv[1], a })
								end
								if b < iv[2] then
									table.insert(remaining, { b, iv[2] })
								end
							end
						end
						pieces = remaining
					end
				end
				if cut then
					for _, iv in ipairs(pieces) do
						local q = p:Clone()
						local mid = (iv[1] + iv[2]) / 2
						local len = iv[2] - iv[1]
						if side == "S" then
							q.Size = Vector3.new(len, p.Size.Y, p.Size.Z)
							q.CFrame = p.CFrame * CFrame.new(mid - center, 0, 0)
						else
							q.Size = Vector3.new(p.Size.X, p.Size.Y, len)
							q.CFrame = p.CFrame * CFrame.new(0, 0, mid - center)
						end
						q.Parent = barriers
					end
					p:Destroy()
				end
			end
		end
	end
end

function RealCity.bringNear(at: Vector3)
	if linkLoader then
		linkLoader(at)
	end
	if #waitingCells == 0 or not cellsHome then
		return
	end
	local rest = {}
	for _, q in ipairs(waitingCells) do
		if math.abs(q.p.X - at.X) <= NEAR_FIRST and math.abs(q.p.Z - at.Z) <= NEAR_FIRST then
			q.m.Parent = cellsHome
		else
			table.insert(rest, q)
		end
	end
	waitingCells = rest
end

local function bringLater(city: Model)
	local function bringNearPeople(): boolean
		local found = false
		for _, player in ipairs(Players:GetPlayers()) do
			if player.Character then
				found = true
				RealCity.bringNear(player.Character:GetPivot().Position)
			end
		end
		return found
	end
	while not bringNearPeople() do
		task.wait(0.2)
	end
	local t0, look = os.clock(), os.clock()
	local perStep = 1
	while #waitingCells > 0 do
		for _ = 1, perStep do
			local q = table.remove(waitingCells, 1)
			if q then
				q.m.Parent = cellsHome
			end
		end
		if os.clock() - look > 0.25 then
			look = os.clock()
			bringNearPeople() -- 13 倍の体は速いので、行く先のビルが先にあるように
		end
		local dt = task.wait()
		if dt > LATER_SLOW then
			perStep = math.max(1, perStep - 1)
		elseif dt < LATER_FAST then
			perStep = math.min(LATER_MAX, perStep + 1)
		end
	end
	city:SetAttribute("LaterSeconds", os.clock() - t0)
end

-- 街を Workspace に出す。戻り値: 街の Model（用意が無ければ nil）。origin = ジムの扉の前の、街の原点（世界の位置・高さは陸の面）
function RealCity.build(origin: Vector3): Model?
	local kit = ServerStorage:FindFirstChild("RealCity")
	-- 街は、組み立てたあと Workspace に置いたまま保存する（約 19 万この部品を始まる時に ServerStorage から移すと、10 秒以上かかる）
	local city = Workspace:FindFirstChild("Fukuoka") or (kit and kit:FindFirstChild("Fukuoka"))
	local far = kit and kit:FindFirstChild("Far")
	local rows = kit and kit:FindFirstChild("Rows")
	if not (city and city:IsA("Model") and far and far:IsA("Model") and rows) then
		warn("[RealCity] ServerStorage.RealCity がそろっていない。今までの街にする")
		return nil
	end
	if not readSafe(kit:FindFirstChild("Safe")) then
		warn("[RealCity] こわれない建物（神社・お寺）の一覧が無い。今までの街にする")
		return nil
	end
	-- D = ジムの扉の前（街の原点）の、表の座標（studs・北が −Z）と、扉の前がむく方角（北から右回りの度）
	local places = readJson(kit:FindFirstChild("Places"))
	local D = places and places.door
	local traffic = kit:FindFirstChild("Traffic")
	if
		not (type(D) == "table" and type(D.x) == "number" and type(D.y) == "number" and type(D.z) == "number" and type(D.yaw) == "number")
		or not RealTraffic.valid(readJson(traffic))
		or not RealLandmarks.load(places.landmarks)
	then
		warn("[RealCity] 扉と名所の場所（Places）か、乗り物の道すじ（Traffic）が無いか、形がおかしい。今までの街にする")
		return nil
	end
	extra = places
	root = CFrame.new(origin) * CFrame.Angles(0, math.rad(D.yaw), 0) * CFrame.new(-D.x, -D.y, -D.z)
	-- 部品は、組み立てる時（scripts/realcity/assemble.luau）にもう向きを合わせてある（約 19 万こを始まる時に動かすと、サーバーが止まる）。
	-- 印（属性 Root）が今の位置とちがえば、組み立てが古い。ずれた街を出さず、今までの街にする
	local baked = city:GetAttribute("Root")
	if typeof(baked) ~= "CFrame" or not baked:FuzzyEq(root, 0.01) then
		warn("[RealCity] 組み立てた位置が今のジムの扉と合わない（組み立て直す）。今までの街にする")
		return nil
	end
	local sent = (traffic :: Instance):Clone()
	sent.Name = RealTraffic.NAME
	sent.Parent = ReplicatedStorage -- 乗り物はクライアントが動かすので、みんなに配る
	local t0 = os.clock()
	readRows(rows)
	local tRows = os.clock() - t0
	local folder = Instance.new("Folder")
	folder.Name = "RealCityDown"
	folder:SetAttribute("Root", root)
	folder.Parent = ReplicatedStorage
	downFolder = folder

	local cellFolder = city:FindFirstChild("Cells")
	local landmarks = city:FindFirstChild("Landmarks")
	local later = kit:FindFirstChild("Later")
	local missing = 0
	collect(cellFolder)
	collect(later)
	collect(landmarks)
	local tParts = os.clock() - t0
	-- 部品が無い建物と、神社・お寺は、こわせる一覧に入れない
	local kept = {}
	local rowsOf: { [string]: { string } } = {}
	for _, b in ipairs(list) do
		if #b.parts == 0 then
			missing += 1
		elseif not safe[b.id] then
			table.insert(kept, b)
		end
	end
	list = kept
	-- クライアントの先読み（TownSmash）が近くの建物の四角を知るための表。ますの Model に入れておくので、近くのますだけが届く
	for _, b in ipairs(list) do
		RealCity.breathe()
		local boxes = {}
		for _, q in ipairs(b.boxes) do
			table.insert(boxes, { q.center.X, q.center.Y, q.center.Z, q.hx, q.hz, q.top, q.ax.X, q.ax.Z })
		end
		rowsOf[b.cell] = rowsOf[b.cell] or {}
		table.insert(rowsOf[b.cell], HttpService:JSONEncode({ id = b.id, b = boxes }))
	end
	if cellFolder then
		for k, lines in pairs(rowsOf) do
			-- 名所（ます "lm"）は、いつも届くフォルダに入れる
			local m = if k == "lm" then landmarks else cellFolder:FindFirstChild("c_" .. k) or (later and later:FindFirstChild("c_" .. k))
			if m then
				local v = Instance.new("StringValue")
				v.Name = "Boxes"
				v.Value = "[" .. table.concat(lines, ",") .. "]"
				v.Parent = m
			end
		end
	end
	local ground = city:FindFirstChild("Ground")
	groundParams.FilterDescendantsInstances = if ground then { ground } else {}
	-- 地面はなだらかなメッシュなので、囲む箱では体と重なって見える。「大きくなれるか」は本当の形で調べる（SizeRules・SIZE.OPEN_GROUND）
	for _, p in ipairs(ground and ground:GetDescendants() or {}) do
		if p:IsA("BasePart") and p.CanCollide then
			p:SetAttribute("TownCollide", "RealGround")
		end
	end
	buildWalls(city)
	local tReady = os.clock() - t0
	-- 約 9 万この部品を 1 回で Workspace に出すと、8 秒ほど止まり、スクリプトの時間切れになる。中身をいったん外し、少しずつ入れる
	local parts = {}
	for _, f in ipairs(if city.Parent == Workspace then {} else city:GetChildren()) do
		for _, m in ipairs(f:GetChildren()) do
			table.insert(parts, { m, f })
			m.Parent = nil
			RealCity.breathe()
		end
	end
	if city.Parent ~= Workspace then
		city.Parent = Workspace
	end
	for _, x in ipairs(parts) do
		x[1].Parent = x[2]
		RealCity.breathe()
	end
	task.wait()
	ready = true
	buildLabels(city, landmarks)
	RealCity.breathe()
	-- 遠い形は、いつも全員に全部届ける（ふつうの配り方だと約 1,000 studs までしか届かず、その先の街が無くなる）。place の設定にたよらず、ここで決める
	far.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	far.Parent = Workspace
	city:SetAttribute("Buildings", #list)
	city:SetAttribute("Missing", missing)
	-- 始まるまでの秒（行を読む・部品を集める・表を作る・Workspace に出す）
	if later and cellFolder then
		cellsHome = cellFolder
		for _, m in ipairs(later:GetChildren()) do
			local p = m:FindFirstChildWhichIsA("BasePart", true)
			local cf = if p then (m :: Model):GetBoundingBox() else CFrame.new(origin)
			table.insert(waitingCells, { m = m, p = cf.Position, d = (cf.Position - origin).Magnitude })
		end
		table.sort(waitingCells, function(a, b)
			return a.d < b.d
		end)
		task.spawn(bringLater, city)
	end
	city:SetAttribute("BuildSeconds", ("%.2f %.2f %.2f %.2f"):format(tRows, tParts, tReady, os.clock() - t0))
	return city
end

return RealCity
