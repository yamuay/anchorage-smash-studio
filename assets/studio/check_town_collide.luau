--!nocheck
-- TOWN-COLLIDE-001: 街の「見えているのに当たりがなく、すりぬける」所を数える Studio 用スクリプト。
-- 実行場所: Roblox Studio の 1 人 Play 中（MCP の execute_luau・datamodel_type=Server）。ゲームでは使わない（Rojo 管理外）。
--   街は Play で組み立てられるので Edit では使えない。実寸の街（REAL1X）でも 1/13 の街でも使える（大きさは TownScale 属性から読む）。
--
-- 測り方（studs）:
--   街の上から STEP きざみの格子（世界にそろえた点 (i + 0.5) × STEP・TownSolidify と同じ点）で、上から下へレイを 2 回うつ。
--     見た目のレイ: 見えている（Transparency < 0.95）のに体（PlayerBodies）と当たらない部品だけに当たるレイ（SKIP の名前はのぞく）。
--     当たりのレイ: 体と同じ当たりの組（PlayerBodies）・CanCollide を守る（体が立てる面）。
--   見た目の面が、当たりの面より TOL より上にある点を「すりぬける点」と数え、見た目の部品ごとに足す。
--   当たりのレイは上の Y 5000 から（街の外の見えないかべ Barriers の中から始めると、かべに当たらないため）。
--   当たりの箱と箱のつぎ目（はば 0 の線）にレイがちょうど当たらないだけの点は数えない: その点とまわり 4 方向に GAP（1 studs）ずらした
--   5 点のどれでも当たりの面が低いときだけ、すりぬける点（体のはば 2 studs 以上の穴）。
--   ふち（のき・ひさし・かべの外の面）の帯はのぞく: まわり 4 方向に EDGE ずらしても同じ見た目に当たる点だけ（大きな入れ物は写しで見る）。
--   メッシュ（MeshPart と 2048 studs をこえる TownScaleMesh の入れ物）は、TownSolidify と同じ測り方: 同じメッシュの細かい形
--   （PreciseConvexDecomposition）の写しを遠くに置いて上と下からレイをうち、一番上の区間の上の面を見た目の面とする
--   （TownSolidify.sampler / spans）。前の測り方（当たりの形 Default）より実物の面に近い。
-- 「すりぬける物」の決まり（TOWN-COLLIDE-001 の基準・Config.FUKUOKA_TOWN.COLLIDE と同じ）:
--   すりぬける点の広さ（点の数 × STEP²）が、13 倍の体の幅 MIN_W の四角（MIN_W²。1/13 の街では S / 13 倍）以上の部品。
--   人の大きさの小物・木・水・光・くぐる門などは、すりぬけてよいので SKIP（名前の一部）と SKIP_FOLDERS で外す。
--   PASS = すりぬける物 0 個。
-- 戻り値: 文字列（数・すりぬける物の一覧〔広い順〕・地区のフォルダごとの数）。最初の行が「すりぬける物 N 個」。

local C = require(game:GetService("ReplicatedStorage").Shared.Config).FUKUOKA_TOWN.COLLIDE -- 決まりは TownSolidify と同じ
local STEP = _G.TOWN_COLLIDE_STEP or C.STEP -- 格子（studs・実寸の街・直すときと同じ）。細かく見るときは _G.TOWN_COLLIDE_STEP。1/13 の街では STEP * S / 13
local TOL = C.TOL -- 見た目の面が当たりの面よりこれだけ上なら、すりぬける点（1 倍の体の背たけ 5 より上。どちらの街でも同じ）
local BODY13_W = C.MIN_W -- 13 倍の体の幅（studs）。すりぬける広さがこの四角以上なら「すりぬける物」
local LIST_MAX = _G.TOWN_COLLIDE_LIST or 80
local SKIP = C.SKIP -- すりぬけてよい物（名前の一部）。木・草・水・光・線・旗・小物・くぐる門など
local SKIP_FOLDERS = C.SKIP_FOLDERS -- 調べない入れ物（その下は全部）

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local world = workspace:FindFirstChild("SmashWorld")
local town = world and world:FindFirstChild("FukuokaTown")
assert(town, "Workspace.SmashWorld.FukuokaTown が無い（1 人 Play の中で流す）")
local S = town:GetAttribute("TownScale") or 1
local BODY = "PlayerBodies"
local step = STEP * S / 13 -- 1/13 の街では、同じ場所の数になるように 1/13 の格子

local function skipName(n: string): boolean
	for _, k in SKIP do
		if string.find(n, k, 1, true) then
			return true
		end
	end
	return false
end
local function underSkipFolder(d: Instance): boolean
	local p = d.Parent
	while p and p ~= town do
		if SKIP_FOLDERS[p.Name] then
			return true
		end
		p = p.Parent
	end
	return false
end
local function solid(d: BasePart): boolean
	return d.CanCollide and PhysicsService:CollisionGroupsAreCollidable(d.CollisionGroup, BODY)
end

-- 見た目の部品を集める（CanQuery は調べる間だけ true にして、最後にもどす）
local TS = require(game:GetService("ServerScriptService").Server.TownSolidify)
local visuals, meshes, restore = {}, {}, {}
for _, d in town:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 0.95 and not solid(d) and not skipName(d.Name) and not underSkipFolder(d) then
		if d:GetAttribute("TownScaleMesh") or d:IsA("MeshPart") then
			table.insert(meshes, d)
		else
			table.insert(visuals, d)
			if not d.CanQuery then
				restore[d] = true
				d.CanQuery = true
			end
		end
	end
end

-- メッシュは 1 つずつ細かい形の写しを遠くに置く（測ったら消す）
local proxies = {} -- { carrier（見た目の部品）, s（TownSolidify の Sampler） }
do
	local ids, seen = {}, {}
	for _, d in meshes do
		local id = TS.meshIdOf(d)
		if id and id ~= "" and not seen[id] then
			seen[id] = true
			table.insert(ids, id)
		end
	end
	TS.prefetch(ids)
end
for i, d in meshes do
	local s = TS.sampler(d, i)
	if s then
		local c = s.proxy:Clone()
		c.Parent = workspace
		local ip = RaycastParams.new()
		ip.FilterType = Enum.RaycastFilterType.Include
		ip.FilterDescendantsInstances = { c }
		s.proxy, s.params = c, ip
		table.insert(proxies, { carrier = d, s = s })
	end
	if i % 20 == 0 then
		task.wait()
	end
end
TS.release()

local chars = {}
for _, pl in Players:GetPlayers() do
	if pl.Character then
		table.insert(chars, pl.Character)
	end
end
local pv = RaycastParams.new()
pv.FilterType = Enum.RaycastFilterType.Include
pv.FilterDescendantsInstances = visuals
local pc = RaycastParams.new()
pc.FilterType = Enum.RaycastFilterType.Exclude
pc.FilterDescendantsInstances = chars
pc.CollisionGroup = BODY
pc.RespectCanCollide = true
pc.IgnoreWater = true

-- メッシュを上から見た 512 studs の升に入れておく（点ごとに全部を見ないため）
local BUCKET = 512
local buckets = {}
for _, e in proxies do
	local s = e.s
	for bx = math.floor((s.center.X - s.ext.X) / BUCKET), math.floor((s.center.X + s.ext.X) / BUCKET) do
		for bz = math.floor((s.center.Z - s.ext.Z) / BUCKET), math.floor((s.center.Z + s.ext.Z) / BUCKET) do
			local key = bx .. ":" .. bz
			buckets[key] = buckets[key] or {}
			table.insert(buckets[key], e)
		end
	end
end
local function meshTop(e, x, z)
	local s = e.s
	if math.abs(x - s.center.X) > s.ext.X or math.abs(z - s.center.Z) > s.ext.Z then
		return nil
	end
	local sp = TS.spans(s, x, z)
	return sp[1] and sp[1].hi or nil
end

-- 見た目の一番上の面（メッシュもふくむ）
local function visualTop(x: number, z: number, top: number, bottom: number)
	local best, inst = nil, nil
	local r = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, bottom - top, 0), pv)
	if r then
		best, inst = r.Position.Y, r.Instance
	end
	for _, e in buckets[math.floor(x / BUCKET) .. ":" .. math.floor(z / BUCKET)] or {} do
		local y = meshTop(e, x, z)
		if y and (not best or y > best) then
			best, inst = y, e.carrier
		end
	end
	return best, inst
end

-- 調べる広さ: 見た目の部品のある範囲
local mn, mx = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
local function grow(p)
	local half = p.Size / 2
	local cf = p.CFrame
	local ext = Vector3.new(
		math.abs(cf.RightVector.X) * half.X + math.abs(cf.UpVector.X) * half.Y + math.abs(cf.LookVector.X) * half.Z,
		math.abs(cf.RightVector.Y) * half.X + math.abs(cf.UpVector.Y) * half.Y + math.abs(cf.LookVector.Y) * half.Z,
		math.abs(cf.RightVector.Z) * half.X + math.abs(cf.UpVector.Z) * half.Y + math.abs(cf.LookVector.Z) * half.Z
	)
	mn = mn:Min(cf.Position - ext)
	mx = mx:Max(cf.Position + ext)
end
for _, v in visuals do
	grow(v)
end
for _, e in proxies do
	mn = mn:Min(e.s.center - e.s.ext)
	mx = mx:Max(e.s.center + e.s.ext)
end
local top, bottom = mx.Y + 5, mn.Y - 5

-- ふち（のき・ひさし・かべの外の面）の帯でない点か: まわり 4 方向に EDGE だけずらしても同じ見た目に当たる（TownSolidify と同じ）
local edge = C.EDGE * S / 13
local function interior(x, z, inst, top, bottom)
	for _, e in proxies do
		if e.carrier == inst then -- メッシュは写しで見る
			for _, d in { Vector3.new(edge, 0, 0), Vector3.new(-edge, 0, 0), Vector3.new(0, 0, edge), Vector3.new(0, 0, -edge) } do
				if not meshTop(e, x + d.X, z + d.Z) then
					return false
				end
			end
			return true
		end
	end
	local one = RaycastParams.new()
	one.FilterType = Enum.RaycastFilterType.Include
	one.FilterDescendantsInstances = { inst }
	for _, d in { Vector3.new(edge, 0, 0), Vector3.new(-edge, 0, 0), Vector3.new(0, 0, edge), Vector3.new(0, 0, -edge) } do
		if not workspace:Raycast(Vector3.new(x, top, z) + d, Vector3.new(0, bottom - top, 0), one) then
			return false
		end
	end
	return true
end

-- 体が立てる面（上の 5000 から・見た目より上の当たり・街の外の見えないかべ Barriers の上も数える）
local function solidAt(x, z)
	local r = workspace:Raycast(Vector3.new(x, 5000, z), Vector3.new(0, bottom - 2000 - 5000, 0), pc)
	return r and r.Position.Y or -math.huge
end
local GAP = C.GAP or 1
local function gapHole(x, z, vy)
	for _, d in { Vector3.new(GAP, 0, 0), Vector3.new(-GAP, 0, 0), Vector3.new(0, 0, GAP), Vector3.new(0, 0, -GAP) } do
		if vy - solidAt(x + d.X, z + d.Z) <= TOL then
			return false
		end
	end
	return true
end

local per = {} -- inst -> { hole = n, seen = n, x, z, dy }
local samples, holes = 0, 0
local n = 0
-- 格子の点は世界にそろえる（x = (i + 0.5) × step・TownSolidify と同じ点）
local function gridFrom(lo)
	return (math.floor(lo / step) + 0.5) * step
end
-- 見た目の部品の上から見た四角の中の点だけ見る（同じ点は 1 回）
local boxes = {}
for _, v in visuals do
	local half = v.Size / 2
	local cf = v.CFrame
	local ex = math.abs(cf.RightVector.X) * half.X + math.abs(cf.UpVector.X) * half.Y + math.abs(cf.LookVector.X) * half.Z
	local ez = math.abs(cf.RightVector.Z) * half.X + math.abs(cf.UpVector.Z) * half.Y + math.abs(cf.LookVector.Z) * half.Z
	table.insert(boxes, { cf.Position.X - ex, cf.Position.X + ex, cf.Position.Z - ez, cf.Position.Z + ez })
end
for _, e in proxies do
	local s = e.s
	table.insert(boxes, { s.center.X - s.ext.X, s.center.X + s.ext.X, s.center.Z - s.ext.Z, s.center.Z + s.ext.Z })
end
local done = {}
for _, bx in boxes do
for x = gridFrom(bx[1]), bx[2], step do
	for z = gridFrom(bx[3]), bx[4], step do
		local key = math.floor(x / step) * 1000003 + math.floor(z / step)
		if done[key] then
			continue
		end
		done[key] = true
		local vy, inst = visualTop(x, z, top, bottom)
		if vy then
			samples += 1
			local e = per[inst]
			if not e then
				e = { hole = 0, seen = 0, dy = 0 }
				per[inst] = e
			end
			e.seen += 1
			local sy = solidAt(x, z)
			if vy - sy > TOL and gapHole(x, z, vy) and interior(x, z, inst, top, bottom) then
				holes += 1
				e.hole += 1
				local dy = math.min(vy - sy, 9999)
				if dy > e.dy then
					e.dy, e.x, e.z = dy, x, z
				end
			end
		end
		n += 1
		if n % 2000 == 0 then
			task.wait()
		end
	end
end
end

for d in restore do
	d.CanQuery = false
end
for _, e in proxies do
	e.s.proxy:Destroy()
end

local area = step * step
local minArea = (BODY13_W * S / 13) ^ 2
local list = {}
for inst, e in per do
	if e.hole * area >= minArea then
		table.insert(list, { inst = inst, e = e })
	end
end
table.sort(list, function(a, b)
	return a.e.hole > b.e.hole
end)
local out = {
	("すりぬける物 %d 個（すりぬける広さ ≥ %.0f studs²）・街の大きさ %s 倍・格子 %.1f studs・差 %.0f studs 超・見た目の部品 %d 個（大きな入れ物 %d）・見た目の点 %d・すりぬける点 %d"):format(
		#list, minArea, tostring(S), step, TOL, #visuals, #proxies, samples, holes),
}
local byFolder = {}
for i, it in list do
	local path = it.inst:GetFullName():gsub("^Workspace%.SmashWorld%.FukuokaTown%.", "")
	local folder = path:match("^([^%.]+)") or path
	byFolder[folder] = (byFolder[folder] or 0) + 1
	if i <= LIST_MAX then
		table.insert(out, ("%s %s cc=%s 広さ %.0f（%.0f%%）・高さの差 最大 %.0f・場所 (%.0f, %.0f)"):format(
			path, it.inst.ClassName, tostring(it.inst.CanCollide), it.e.hole * area, it.e.hole / it.e.seen * 100, it.e.dy, it.e.x, it.e.z))
	end
end
local fs = {}
for k, v in byFolder do
	table.insert(fs, k .. " " .. v)
end
table.sort(fs)
table.insert(out, "フォルダごと: " .. table.concat(fs, " / "))
return table.concat(out, "\n")
