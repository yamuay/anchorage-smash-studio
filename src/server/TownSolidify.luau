--!strict
-- TOWN-COLLIDE-001: 街を作ったあと、見えているのに体と当たらない（すりぬける）大きな物に当たりをつける。
-- 決まりと数は Config.FUKUOKA_TOWN.COLLIDE（上から格子で「見た目の面」と「体が立てる面」をくらべる）。
--   箱の部品は CanCollide を true にする。メッシュは CanCollide を付けず、細かい形（PreciseConvexDecomposition）の写しを
--   見えない当たりとして置く（2048 まで）か、写しから測った形に沿って見えない箱・板を足す（2048 をこえる入れ物）。
-- 残りを数える台本 assets/studio/check_town_collide.luau も同じ決まり・同じ形の測り方（TownSolidify.sampler / spans）で数える。
-- 呼ぶのは FukuokaTown.build（街を Workspace に入れたあと・別のスレッドで約 40 秒・終わると街に CollideSeconds が付く）。
-- こわせる建物（Brk_<id>）のメッシュに足した箱は、TownSmashService がこわれている間は当たりを消す（TownSolidify.fillsOf）。
-- TOWN-COLLIDE-002: 上の調べ方は約 40 秒かかる（形の読みこみ 約 19 秒・メッシュを調べる 約 12 秒・山の箱 約 8 秒）ので、
--   調べた結果を place の ServerStorage.TownCollideBake に前もって入れておき（assets/studio/bake_town_collide.luau）、
--   起動時は今の街と合っているか（見た目の候補の一覧の印 Sig）を見て、合えば置くだけにする（applyBaked・1 秒もかからない）。
--   合わない・無いときは、前と同じ調べ方にもどる（CollideMode = "scan"・出力に warn）。
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local TownSolidify = {}

local BODY = "PlayerBodies"

local function skipName(name: string, list: { string }): boolean
	for _, k in list do
		if string.find(name, k, 1, true) then
			return true
		end
	end
	return false
end

local function underSkipFolder(d: Instance, town: Instance, folders: { [string]: boolean }): boolean
	local p = d.Parent
	while p and p ~= town do
		if folders[p.Name] then
			return true
		end
		p = p.Parent
	end
	return false
end

local function solid(d: BasePart): boolean
	return d.CanCollide and PhysicsService:CollisionGroupsAreCollidable(d.CollisionGroup, BODY)
end

-- 世界の向きにそろえた箱（AABB）の半分の大きさ
local function extentOf(cf: CFrame, size: Vector3): Vector3
	local half = size / 2
	return Vector3.new(
		math.abs(cf.RightVector.X) * half.X + math.abs(cf.UpVector.X) * half.Y + math.abs(cf.LookVector.X) * half.Z,
		math.abs(cf.RightVector.Y) * half.X + math.abs(cf.UpVector.Y) * half.Y + math.abs(cf.LookVector.Y) * half.Z,
		math.abs(cf.RightVector.Z) * half.X + math.abs(cf.UpVector.Z) * half.Y + math.abs(cf.LookVector.Z) * half.Z
	)
end
local function extent(p: BasePart): Vector3
	return extentOf(p.CFrame, p.Size)
end

-- 見えているのに当たらない部品（直す前の候補）と、2048 をこえる見た目の入れ物
function TownSolidify.candidates(town: Instance, C: any): ({ BasePart }, { BasePart })
	local parts, carriers = {}, {}
	for _, d in town:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 and not solid(d) and not skipName(d.Name, C.SKIP)
			and not underSkipFolder(d, town, C.SKIP_FOLDERS) then
			if d:GetAttribute("TownScaleMesh") then
				table.insert(carriers, d)
			elseif d:IsA("MeshPart") or d:IsA("Part") or d:IsA("WedgePart") or d:IsA("CornerWedgePart") then
				table.insert(parts, d)
			end
		end
	end
	return parts, carriers
end

-- ===== TOWN-COLLIDE-002: 前もって作った当たり（ServerStorage.TownCollideBake） =====
-- 候補の 1 つ 1 つの名札（名前・メッシュ・位置・大きさ）。同じ街なら毎回同じになる
local function keyOf(p: BasePart): string
	local meshId = ""
	if p:IsA("MeshPart") then
		meshId = p.MeshId
	else
		local sm = p:FindFirstChildOfClass("SpecialMesh")
		if sm then
			meshId = sm.MeshId .. string.format("*%.2f,%.2f,%.2f", sm.Scale.X, sm.Scale.Y, sm.Scale.Z)
		end
	end
	local c, z = p.Position, p.Size
	-- 向き（Codex PR #350 P2）: 回したり裏返したりしても位置と大きさは同じなので、回転の 9 つの数も入れる。
	-- 小数のゆれで印が変わらないよう 1/1000 で丸めた整数にする（-0 にならないよう floor）
	local _, _, _, r00, r01, r02, r10, r11, r12, r20, r21, r22 = p.CFrame:GetComponents()
	local rot = table.create(9)
	for i, v in { r00, r01, r02, r10, r11, r12, r20, r21, r22 } do
		rot[i] = tostring(math.floor(v * 1000 + 0.5))
	end
	return string.format("%s|%s|%s|%.1f,%.1f,%.1f|%.1f,%.1f,%.1f|%s", p.Name, p.ClassName, meshId, c.X, c.Y, c.Z, z.X, z.Y, z.Z,
		table.concat(rot, ","))
end

-- 当たりの作り方の設定（Config.FUKUOKA_TOWN.COLLIDE の全部）を、決まった順の 1 行にする（Codex PR #350 P2）。
-- 印に入れるので、MIN_W・SINK・CELL・FIT_TOL・SKIP などを 1 つでも変えると、前もって作った当たりは使わない
local function configKey(v: any): string
	if type(v) == "table" then
		local keys = {}
		for k in v do
			table.insert(keys, k)
		end
		table.sort(keys, function(a, b)
			return tostring(a) < tostring(b)
		end)
		local out = table.create(#keys)
		for i, k in keys do
			out[i] = tostring(k) .. "=" .. configKey(v[k])
		end
		return "{" .. table.concat(out, ";") .. "}"
	elseif type(v) == "number" then
		return string.format("%.6g", v)
	end
	return tostring(v)
end
TownSolidify.configKey = configKey
TownSolidify.keyOf = keyOf

-- 候補を名札の順にならべ、一覧の印（FNV-1a 32 ビット・16 進 8 文字 + 数）を出す。
-- 街の見た目の物か、もともと当たりのある部品が 1 つでも変わる（足す・消す・動かす・回す・メッシュを変える）か、
-- COLLIDE の設定が変わると印が変わり、
-- 前もって作った当たりは使わない
function TownSolidify.ordered(town: Instance, C: any): ({ BasePart }, string)
	local parts, carriers = TownSolidify.candidates(town, C)
	local items = {}
	for _, p in parts do
		table.insert(items, { p = p, k = keyOf(p) })
	end
	for _, p in carriers do
		table.insert(items, { p = p, k = keyOf(p) })
	end
	table.sort(items, function(a, b)
		return a.k < b.k
	end)
	local h = 2166136261
	local function mix(k: string)
		for j = 1, #k do
			h = bit32.bxor(h, string.byte(k, j))
			h = (bit32.lshift(h, 24) + h * 403) % 4294967296 -- h × 16777619（2^53 をこえないよう分けてかける）
		end
	end
	mix(configKey(C) .. "\n") -- 作り方の設定が変わっても印が変わる
	local list = table.create(#items)
	for i, it in items do
		list[i] = it.p
		mix(it.k .. "\n")
	end
	-- TOWN-COLLIDE-003（Codex PR #350 P2）: もともと当たりのある部品（見えないかべ・駅の当たりの箱など）も印に入れる。
	-- 調べるときのレイはこれらに当たるので、1 つでも足す・消す・動かす・回す・形を変えると、どこに当たりを足すかが変わる。
	-- 前は見た目の候補だけだったので、古い前もって作った当たりがそのまま使われた
	local solids = {}
	for _, d in town:GetDescendants() do
		if d:IsA("BasePart") and solid(d) and not d:FindFirstAncestor("CollideFill") then
			local shape = if d:IsA("Part") then tostring(d.Shape) else ""
			table.insert(solids, keyOf(d) .. "|" .. shape)
		end
	end
	table.sort(solids)
	mix("solid " .. #solids .. "\n")
	for _, k in solids do
		mix(k .. "\n")
	end
	return list, string.format("%08x-%d", h, #list)
end

local ownerIdx: { [BasePart]: number } = {} -- 調べている間の、候補の番号（ordered の順）

-- 体が立てる面の高さ（上から）。レイはいつも RAY_TOP から（街の外の見えないかべ Barriers の中から始めると、かべに当たらないため）
local RAY_TOP = 5000
local GRIDS = { 1, 2, 0.5 } -- 部品を見る格子（STEP の何倍か）
local function solidTop(x: number, z: number, _top: number, bottom: number, params: RaycastParams): number
	local r = Workspace:Raycast(Vector3.new(x, RAY_TOP, z), Vector3.new(0, bottom - RAY_TOP, 0), params)
	return if r then r.Position.Y else -math.huge
end

-- 体が落ちる穴か: その点と、まわり 4 方向に gap ずらした点のどれでも、体が立てる面が vy - tol より低い
-- （当たりの箱と箱のつぎ目〔はば 0 の線〕にレイがちょうど当たらないだけの点は、体が落ちないので数えない）
local function gapHole(x: number, z: number, vy: number, tol: number, gap: number, bottom: number, params: RaycastParams): boolean
	for _, d in { Vector3.zero, Vector3.new(gap, 0, 0), Vector3.new(-gap, 0, 0), Vector3.new(0, 0, gap), Vector3.new(0, 0, -gap) } do
		if vy - solidTop(x + d.X, z + d.Z, 0, bottom, params) <= tol then
			return false
		end
	end
	return true
end
TownSolidify.gapHole = gapHole

local function bodyParams(): RaycastParams
	local pc = RaycastParams.new()
	pc.FilterType = Enum.RaycastFilterType.Exclude
	pc.FilterDescendantsInstances = {}
	pc.CollisionGroup = BODY
	pc.RespectCanCollide = true
	pc.IgnoreWater = true
	return pc
end

-- 見た目のふち（のき・ひさしの出っぱり）でない点か: まわり 4 方向に edge だけずらしても見た目に当たる
local function inside(x: number, z: number, top: number, bottom: number, edge: number, pv: RaycastParams): boolean
	for _, d in { Vector3.new(edge, 0, 0), Vector3.new(-edge, 0, 0), Vector3.new(0, 0, edge), Vector3.new(0, 0, -edge) } do
		if not Workspace:Raycast(Vector3.new(x, top, z) + d, Vector3.new(0, bottom - top, 0), pv) then
			return false
		end
	end
	return true
end
TownSolidify.inside = inside

-- 格子の点は世界にそろえる（x = (i + 0.5) × step）。数える台本と同じ点を見るので、台本で見つかる物は必ずここでも見つかる
-- （箱のつぎ目の整数の線の上にも乗りにくい）
local function gridFrom(lo: number, step: number): number
	return (math.floor(lo / step) + 0.5) * step
end
TownSolidify.gridFrom = gridFrom

-- 1 つの部品の、すりぬける広さ（上から step の格子・ふちの edge の帯はのぞく）
local function holesOf(p: BasePart, step: number, tol: number, pc: RaycastParams, edge: number, gap: number): (number, number)
	local q = p.CanQuery
	p.CanQuery = true
	local pv = RaycastParams.new()
	pv.FilterType = Enum.RaycastFilterType.Include
	pv.FilterDescendantsInstances = { p }
	local e = extent(p)
	local c = p.Position
	local top, bottom = c.Y + e.Y + 5, c.Y - e.Y - 5
	local holes, seen = 0, 0
	for x = gridFrom(c.X - e.X, step), c.X + e.X, step do
		for z = gridFrom(c.Z - e.Z, step), c.Z + e.Z, step do
			local r = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, bottom - top, 0), pv)
			if r then
				seen += 1
				if gapHole(x, z, r.Position.Y, tol, gap, bottom - 2000, pc) and inside(x, z, top, bottom, edge, pv) then
					holes += 1
				end
			end
		end
	end
	p.CanQuery = q
	return holes * step * step, seen
end

-- ===== メッシュの見た目の形（Codex PR #349 P1） =====
-- メッシュ（MeshPart と 2048 をこえる入れ物）は、CanCollide を true にしない。当たりの形は CollisionFidelity（Box なら全体の外箱・
-- Default でも大まかな形）なので、くぐる門・本殿の通路・回廊や山の斜面が箱のかべになるため。
-- かわりに同じメッシュから、細かい形（PreciseConvexDecomposition）の写しを AssetService:CreateMeshPartAsync で作って遠くに置き、
-- 列ごとに上からと下からレイをうって、見た目の「中身のある高さの区間」を出す（細かい形は凸の小さな形の集まりなので、
-- 上からのレイで各形の上の面、下からのレイで各形の下の面がわかり、重なりをまとめると区間になる）。
-- 区間と区間のあいだ（門の下・ひさしの下・通路）は空けたまま。区間の上の面に体が立てる当たりが無い所にだけ、
-- 見えない箱（CollideFill）を足す。今ある通路・斜面の当たりはそのまま残る。
-- （EditableMesh は、体験の設定〔Security〕で許可しないとゲームの中で使えないので使わない）
local AssetService = game:GetService("AssetService")
local MAX_HITS = 24
local FAR = Vector3.new(0, -30000, 0) -- 写しを置く所（測ったら消す）
local LIMIT = 2000 -- 写しの大きさの上限（これをこえる物は小さくして置き、測った数を元の大きさにもどす）

export type Sampler = { cf: CFrame, k: number, proxy: MeshPart, params: RaycastParams, center: Vector3, ext: Vector3 }
export type Span = { hi: number, lo: number, ground: boolean }

local proxyCache: { [string]: any } = {}
local function proxyOf(meshId: string): MeshPart?
	local got = proxyCache[meshId]
	if got ~= nil then
		return got or nil
	end
	local ok, mp = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(meshId), {
			CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
		})
	end)
	if ok and mp then
		mp.Anchored, mp.CanCollide, mp.CanQuery, mp.CanTouch, mp.Transparency, mp.CastShadow = true, false, true, false, 1, false
		mp.Name = "CollideProbe"
		proxyCache[meshId] = mp
		return mp
	end
	proxyCache[meshId] = false
	warn("[TownSolidify] cannot read mesh shape (no collision added): " .. meshId .. " " .. tostring(mp))
	return nil
end
-- 先にまとめて読む（1 つ 1 秒ほどかかるので、いくつも同時に）
function TownSolidify.prefetch(ids: { string }, together: number?)
	local n = together or 12
	local i, running = 0, 0
	while i < #ids or running > 0 do
		while running < n and i < #ids do
			i += 1
			local id = ids[i]
			running += 1
			task.spawn(function()
				proxyOf(id)
				running -= 1
			end)
		end
		task.wait()
	end
end
-- 写しを放す
function TownSolidify.release()
	for _, mp in proxyCache do
		if mp then
			mp:Destroy()
		end
	end
	table.clear(proxyCache)
end

local function meshIdOf(p: BasePart): (string?, Vector3?, CFrame)
	if p:IsA("MeshPart") then
		return p.MeshId, p.Size, p.CFrame
	end
	local sm = p:FindFirstChildOfClass("SpecialMesh")
	if not (sm and sm.MeshType == Enum.MeshType.FileMesh and sm.MeshId ~= "") then
		return nil, nil, p.CFrame
	end
	return sm.MeshId, nil, p.CFrame * CFrame.new(sm.Offset) -- 大きさは、写しの元の大きさ × Scale（下で出す）
end
TownSolidify.meshIdOf = meshIdOf

-- 部品の見た目のメッシュの写し（世界の座標 ← 写しの座標）。メッシュでない物・読めない物は nil
function TownSolidify.sampler(p: BasePart, slot: number?): Sampler?
	local meshId, size, cf = meshIdOf(p)
	if not meshId or meshId == "" then
		return nil
	end
	local mp = proxyOf(meshId)
	if not mp then
		return nil
	end
	if not size then
		-- 2048 をこえる入れ物（TownScaler）: 見た目の大きさ = メッシュの元の大きさ × Scale
		local sm = p:FindFirstChildOfClass("SpecialMesh") :: SpecialMesh
		size = mp.MeshSize * sm.Scale
	end
	local real = size :: Vector3
	local k = math.max(1, math.max(real.X, real.Y, real.Z) / LIMIT)
	mp.Size = real / k
	mp.CFrame = cf.Rotation + FAR + Vector3.new((slot or 0) * 3000, 0, 0)
	mp.Parent = Workspace
	local ip = RaycastParams.new()
	ip.FilterType = Enum.RaycastFilterType.Include
	ip.FilterDescendantsInstances = { mp }
	return { cf = cf, k = k, proxy = mp, params = ip, center = cf.Position, ext = extentOf(cf, real) }
end

-- (x, z) の列の見た目の区間（上から順・世界の高さ）。ground = その下に見た目がない（一番下の区間）
function TownSolidify.spans(s: Sampler, x: number, z: number): { Span }
	local cf, k, mp, ip = s.cf, s.k, s.proxy, s.params
	local topW, botW = s.center.Y + s.ext.Y + 1, s.center.Y - s.ext.Y - 1
	local lp = cf:PointToObjectSpace(Vector3.new(x, topW, z)) / k
	local from = mp.CFrame:PointToWorldSpace(lp) -- 写しの上（写しは同じ向きなので、たては たてのまま）
	local depthW = (topW - botW) / k
	local y0 = from.Y
	local events = {} -- { y（写しの高さ）, +1 = 上の面 / -1 = 下の面 }
	-- 上から: 各形の上の面（中から始めたレイはその形に当たらないので、次の形の上の面へ進む）
	local y = y0
	for _ = 1, MAX_HITS do
		local r = Workspace:Raycast(Vector3.new(from.X, y, from.Z), Vector3.new(0, (y0 - depthW) - y, 0), ip)
		if not r then
			break
		end
		table.insert(events, { r.Position.Y, 1 })
		y = r.Position.Y - 0.01
		if y <= y0 - depthW then
			break
		end
	end
	if #events == 0 then
		return {}
	end
	-- 下から: 各形の下の面
	y = y0 - depthW
	for _ = 1, MAX_HITS do
		local r = Workspace:Raycast(Vector3.new(from.X, y, from.Z), Vector3.new(0, y0 - y, 0), ip)
		if not r then
			break
		end
		table.insert(events, { r.Position.Y, -1 })
		y = r.Position.Y + 0.01
		if y >= y0 then
			break
		end
	end
	table.sort(events, function(a, b)
		if a[1] == b[1] then
			return a[2] > b[2]
		end
		return a[1] > b[1]
	end)
	local out: { Span } = {}
	local depth, hi = 0, 0
	local base = mp.CFrame.Position.Y
	local function world(py: number): number
		-- 写しの高さ → 世界の高さ（写しの中心からの差 × k）
		return s.center.Y + (py - base) * k
	end
	for _, e in events do
		if e[2] == 1 then
			if depth == 0 then
				hi = world(e[1])
			end
			depth += 1
		elseif depth > 0 then
			depth -= 1
			if depth == 0 then
				table.insert(out, { hi = hi, lo = world(e[1]), ground = false })
			end
		end
	end
	if depth > 0 then -- 下の面が見つからない（ふつうはない）: 下まで中身ありとみなす
		table.insert(out, { hi = hi, lo = botW, ground = true })
	end
	if #out > 0 then
		out[#out].ground = true
	end
	return out
end

-- 区間の上の面に、体が立てる当たりがあるか（上の面 ± tol・箱のつぎ目は gap ずらした 5 点で見る）
local function covered(x: number, z: number, hi: number, tol: number, gap: number, pc: RaycastParams): boolean
	for _, d in { Vector3.zero, Vector3.new(gap, 0, 0), Vector3.new(-gap, 0, 0), Vector3.new(0, 0, gap), Vector3.new(0, 0, -gap) } do
		if Workspace:Raycast(Vector3.new(x + d.X, hi + tol, z + d.Z), Vector3.new(0, -2 * tol, 0), pc) then
			return true
		end
	end
	return false
end
TownSolidify.covered = covered
-- 一番上の見た目の面に、体が立てる当たりがあるか（数える台本と同じ: 上の RAY_TOP から下へ、一番上の当たりの面が見た目の面 - tol 以上。
-- 箱のつぎ目は gap ずらした 5 点で見る）。見た目が地面などの当たりの下にかくれている所も「当たりあり」
local function coveredTop(x: number, z: number, hi: number, tol: number, gap: number, bottom: number, pc: RaycastParams): boolean
	return not gapHole(x, z, hi, tol, gap, bottom, pc)
end

-- 見えない箱を作る（各辺 MAX 以下・Codex PR #349 P2）。ななめの面は、上の面を見た目の斜面にそろえた板にする
local function makeFill(r: any, sink: number, minT: number, maxSize: number, folder: Instance, owner: BasePart): { BasePart }
	local tag = owner.Name
	local on = owner.Transparency < 0.95 -- こわれて消えている建物（TownSmashService）なら、もどるまで当たりなし
	local made = {}
	local wx, wz = r.x1 - r.x0, r.z1 - r.z0
	local top = r.h - sink
	local function add(size: Vector3, cf: CFrame)
		local b = Instance.new("Part")
		b.Name = "CollideFill"
		b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch = true, on, on, false
		b.Transparency = 1
		b.CastShadow = false
		b.Size = size
		b.CFrame = cf
		b:SetAttribute("TownCollide", tag)
		b:SetAttribute("TownCollideOwner", ownerIdx[owner])
		b.Parent = folder
		table.insert(made, b)
	end
	if r.sx == 0 and r.sz == 0 then
		local h = math.clamp(top - r.lo, minT, maxSize)
		-- はばが MAX をこえれば分ける（つなぐときにも止めているので、ふつうは 1 個）
		local nx, nz = math.ceil(wx / maxSize), math.ceil(wz / maxSize)
		for i = 0, nx - 1 do
			for j = 0, nz - 1 do
				local ax, az = wx / nx, wz / nz
				add(Vector3.new(ax, h, az), CFrame.new(r.x0 + (i + 0.5) * ax, top - h / 2, r.z0 + (j + 0.5) * az))
			end
		end
	else
		local up = Vector3.new(-r.sx, 1, -r.sz).Unit
		local right = Vector3.new(1, r.sx, 0)
		right = (right - up * right:Dot(up)).Unit
		local fwd = right:Cross(up) -- CFrame の Z
		local lx = math.min(wx * math.sqrt(1 + r.sx * r.sx) * 1.02 + 0.2, maxSize)
		local lz = math.min(wz * math.sqrt(1 + r.sz * r.sz) * 1.02 + 0.2, maxSize)
		local t = math.clamp(top - r.lo + (math.abs(r.sx) * wx + math.abs(r.sz) * wz) / 2, minT, maxSize)
		local pos = Vector3.new((r.x0 + r.x1) / 2, top, (r.z0 + r.z1) / 2) - up * (t / 2)
		local _ = fwd
		add(Vector3.new(lx, t, lz), CFrame.fromMatrix(pos, right, up))
	end
	return made
end

-- 平らな箱をつなぐ（同じはばで、となり合い、上の高さのちがいが tol まで・下の高さも近い）。z の向き → x の向きの順。
-- ななめの板はそのまま。どの箱も、つないだ長さが maxLen まで
local function mergeFlat(items: { any }, tol: number, maxLen: number): { any }
	local flat, out = {}, {}
	for _, r in items do
		if r.sx == 0 and r.sz == 0 then
			r.hmin, r.hmax = r.h, r.h
			table.insert(flat, r)
		else
			table.insert(out, r)
		end
	end
	local function join(a: any, b: any): boolean
		local lo = math.min(a.hmin, b.hmin)
		local hi = math.max(a.hmax, b.hmax)
		local loOk = (a.ground and b.ground) or math.abs(a.lo - b.lo) <= tol
		return hi - lo <= tol and loOk
	end
	local function absorb(a: any, b: any)
		a.hmin, a.hmax = math.min(a.hmin, b.hmin), math.max(a.hmax, b.hmax)
		a.h = a.hmax
		a.lo = math.min(a.lo, b.lo)
		a.ground = a.ground and b.ground
	end
	table.sort(flat, function(a, b)
		if a.x0 ~= b.x0 then
			return a.x0 < b.x0
		elseif a.x1 ~= b.x1 then
			return a.x1 < b.x1
		end
		return a.z0 < b.z0
	end)
	local runs = {}
	local cur = nil
	for _, r in flat do
		if cur and cur.x0 == r.x0 and cur.x1 == r.x1 and math.abs(cur.z1 - r.z0) < 1e-3 and r.z1 - cur.z0 <= maxLen and join(cur, r) then
			cur.z1 = r.z1
			absorb(cur, r)
		else
			cur = r
			table.insert(runs, r)
		end
	end
	table.sort(runs, function(a, b)
		if a.z0 ~= b.z0 then
			return a.z0 < b.z0
		elseif a.z1 ~= b.z1 then
			return a.z1 < b.z1
		end
		return a.x0 < b.x0
	end)
	cur = nil
	for _, r in runs do
		if cur and cur.z0 == r.z0 and cur.z1 == r.z1 and math.abs(cur.x1 - r.x0) < 1e-3 and r.x1 - cur.x0 <= maxLen and join(cur, r) then
			cur.x1 = r.x1
			absorb(cur, r)
		else
			cur = r
			table.insert(out, r)
		end
	end
	for _, r in out do
		if r.hmax then
			r.xc, r.zc = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
		end
	end
	return out
end

local fills: { [BasePart]: { BasePart } } = setmetatable({}, { __mode = "k" }) :: any

-- 細かい形の写し（proxy）を、見えない当たりとして部品 p と同じ場所に置く（調べる方式と、前もって作った当たりの方式で同じ）
local function placeShape(proxy: MeshPart, p: BasePart, folder: Instance, S: number, C: any): MeshPart
	local mp = proxy:Clone()
	mp.Name = "CollideShape"
	mp.Size = p.Size
	mp.CFrame = p.CFrame
	-- 今ある斜面の板（宝満山の Homan_Slope など）の上にのる山なみ（C.SLOPE_MESHES）は、写しを SLOPE_SINK 下げる。
	-- 同じ高さで重なると、2 つの面の少しのずれが斜面の段になって登れない。下げると板のある所は板の上を歩き、
	-- 板のない所だけ写しに立つ（見た目より少し下だが TOL の中）
	if skipName(p.Name, C.SLOPE_MESHES or {}) then
		mp.CFrame = p.CFrame - Vector3.new(0, (C.SLOPE_SINK or 0) * S / 13, 0)
	end
	mp.Transparency = 1
	mp.CastShadow = false
	local on = p.Transparency < 0.95
	mp.Anchored, mp.CanCollide, mp.CanQuery, mp.CanTouch = true, on, on, false
	mp:SetAttribute("MeshId", nil) -- 前もって作った写しの印は消す
	mp:SetAttribute("TownCollide", p.Name)
	mp:SetAttribute("TownCollideOwner", ownerIdx[p])
	mp.Parent = folder
	fills[p] = { mp }
	return mp
end
-- こわせる建物（TownSmashService）が、こわれている間に消す当たり
function TownSolidify.fillsOf(p: BasePart): { BasePart }
	return fills[p] or {}
end

-- 1 つのメッシュの、すりぬける所に見えない箱を立てる。戻り値: 立てた箱の数・すりぬける広さ・いちばん長い辺
local function fillMesh(p: BasePart, s: Sampler, folder: Instance, S: number, C: any, pc: RaycastParams, minArea: number): (number, number, number)
	local e, c = s.ext, s.center
	local area = (e.X * 2) * (e.Z * 2) * (13 / S) ^ 2 -- 実寸の街での広さ
	-- 2048 までのメッシュは、細かい形の写しをそのまま当たりにする（下）。すりぬけるかどうかを見るだけなので STEP の格子
	local shape = p:IsA("MeshPart")
	local cellR = if area >= C.BIG_AREA then C.CELL elseif shape or area >= C.MID_AREA then C.CELL_FINE else C.CELL_SMALL
	local cell = cellR * S / 13
	local tol = C.TOL
	local gap = C.GAP or 1
	local mergeTol = C.MERGE_TOL * S / 13
	local sink = C.SINK * S / 13
	local minT = math.max(C.MIN_T * S / 13, 0.2)
	local flatStep = C.FLAT_STEP * S / 13
	local maxSize = C.MAX_SIZE
	local maxSlope = C.MAX_SLOPE
	local edge = C.EDGE * S / 13
	local deep = c.Y - e.Y - 2000 -- 上からのレイの下のはし
	local x0, z0 = gridFrom(c.X - e.X, cell) - cell / 2, gridFrom(c.Z - e.Z, cell) - cell / 2
	local nx = math.max(1, math.ceil((c.X + e.X - x0) / cell))
	local nz = math.max(1, math.ceil((c.Z + e.Z - z0) / cell))
	-- 列ごとの見た目の区間
	local cols: { [number]: { [number]: { Span } } } = {}
	local n = 0
	for ix = 0, nx - 1 do
		local col = {}
		for iz = 0, nz - 1 do
			local sp = TownSolidify.spans(s, x0 + (ix + 0.5) * cell, z0 + (iz + 0.5) * cell)
			if #sp > 0 then
				col[iz] = sp
			end
		end
		cols[ix] = col
		n += nz
		if n > 4000 then
			n = 0
			task.wait()
		end
	end
	local function spansAt(ix: number, iz: number): { Span }?
		local col = cols[ix]
		return col and col[iz]
	end
	-- となりの列で、高さが近い区間の上の面（斜面の向きを出す）
	local function nearHi(ix: number, iz: number, hi: number): number?
		local sp = spansAt(ix, iz)
		if not sp then
			return nil
		end
		local best, bd = nil, maxSlope * cell
		for _, q in sp do
			local d = math.abs(q.hi - hi)
			if d <= bd then
				best, bd = q.hi, d
			end
		end
		return best
	end
	local function slope(hi: number, a: number?, b: number?, w: number): number
		if a and b then
			return (b - a) / (2 * w)
		elseif b then
			return (b - hi) / w
		elseif a then
			return (hi - a) / w
		end
		return 0
	end
	-- 箱を立てない（まん中の点に当たりがある・ふちの帯・はしの外）マスでも、マスの中にすりぬける所が残ることがあるので、
	-- 4 つに分けた小さなマス（2 回まで）ごとに見て、すりぬける小さなマスに平らな箱を足す
	local extra = {}
	local edgeFill = not shape and skipName(p.Name, C.EDGE_FILL or {})
	local refine: (number, number) -> ()
	local function refineAt(x: number, z: number, size: number, depth: number)
		local sp = TownSolidify.spans(s, x, z)
		local q = sp[1]
		if q then
			-- 山なみ（C.EDGE_FILL の名前）の一番小さなマス（2 回分けたあと）は、ふちの帯でも箱を足す（山のはしのがけの上も立てるように。
			-- 町並みでは、のき・ひさしに当たりが付くので足さない）
			local inner = (depth >= 2 and edgeFill)
				or (#TownSolidify.spans(s, x + edge, z) > 0 and #TownSolidify.spans(s, x - edge, z) > 0
					and #TownSolidify.spans(s, x, z + edge) > 0 and #TownSolidify.spans(s, x, z - edge) > 0)
			if inner and not coveredTop(x, z, q.hi, tol, gap, deep, pc) then
				-- 4 すみ近くの見た目の高さから斜面の板を合わせる（斜面でも低い方のすみが沈まない）。
				-- 板からのずれが MERGE_TOL より大きければ、もっと小さなマスに分ける。
				-- 急すぎる所（がけ）とすみが足りない所は平らな箱: 山なみは一番高いすみまで（がけの面もすりぬけない）、町並みはまん中の高さ
				local k = size / 2 - 0.5
				local cs: { number } = {}
				local hi2 = q.hi
				for _, d in { Vector2.new(-k, -k), Vector2.new(k, -k), Vector2.new(-k, k), Vector2.new(k, k) } do
					local c = TownSolidify.spans(s, x + d.X, z + d.Y)[1]
					cs[#cs + 1] = if c then c.hi else math.huge
					if c then
						hi2 = math.max(hi2, c.hi)
					end
				end
				local full = cs[1] < math.huge and cs[2] < math.huge and cs[3] < math.huge and cs[4] < math.huge
				local sx, sz, h = 0, 0, if edgeFill then hi2 else q.hi
				local fit = true
				local worst = 0
				if full then
					sx = ((cs[2] + cs[4]) - (cs[1] + cs[3])) / (4 * k)
					sz = ((cs[3] + cs[4]) - (cs[1] + cs[2])) / (4 * k)
					local mid = (cs[1] + cs[2] + cs[3] + cs[4]) / 4
					worst = math.max(0, q.hi - mid)
					for i, d in { Vector2.new(-k, -k), Vector2.new(k, -k), Vector2.new(-k, k), Vector2.new(k, k) } do
						worst = math.max(worst, math.abs(cs[i] - (mid + sx * d.X + sz * d.Y)))
					end
					if math.abs(sx) > maxSlope or math.abs(sz) > maxSlope then
						sx, sz = 0, 0
						fit = (hi2 - math.min(cs[1], cs[2], cs[3], cs[4])) <= mergeTol
					else
						h = mid + math.max(0, q.hi - mid)
						fit = worst <= mergeTol
						if math.abs(sx) * size <= flatStep and math.abs(sz) * size <= flatStep then
							sx, sz = 0, 0
						end
					end
				end
				if not fit and depth < 2 then
					local hq = size / 4
					for _, d in { Vector2.new(-hq, -hq), Vector2.new(hq, -hq), Vector2.new(-hq, hq), Vector2.new(hq, hq) } do
						refineAt(x + d.X, z + d.Y, size / 2, depth + 1)
					end
					return
				end
				if not fit then -- 一番小さなマスでも合わない: 沈まないよう高い方へ（山なみの平らな箱は一番高いすみまで）
					h = if sx == 0 and sz == 0 then (if edgeFill then hi2 else h) else h + worst
				end
				table.insert(extra, { x0 = x - size / 2, x1 = x + size / 2, z0 = z - size / 2, z1 = z + size / 2,
					h = h, xc = x, zc = z, sx = sx, sz = sz, lo = q.lo, ground = q.ground })
				return
			end
		end
		if depth < 2 then
			local h = size / 4
			for _, d in { Vector2.new(-h, -h), Vector2.new(h, -h), Vector2.new(-h, h), Vector2.new(h, h) } do
				refineAt(x + d.X, z + d.Y, size / 2, depth + 1)
			end
		end
	end
	refine = function(x: number, z: number)
		local h = cell / 4
		for _, d in { Vector2.new(-h, -h), Vector2.new(h, -h), Vector2.new(-h, h), Vector2.new(h, h) } do
			refineAt(x + d.X, z + d.Y, cell / 2, 1)
		end
	end
	-- どの区間がすりぬけるか（ふち〔のき・ひさし〕の帯はのぞく）
	local holeCells = 0
	local holeAt: { Vector2 } = {}
	n = 0
	for ix = 0, nx - 1 do
		for iz = 0, nz - 1 do
			local sp = spansAt(ix, iz)
			if sp then
				local x, z = x0 + (ix + 0.5) * cell, z0 + (iz + 0.5) * cell
				-- ふちの帯は、まわり 4 方向に EDGE ずらした点にも見た目があるかで見る（数える台本と同じ）。
				-- 細かい形の写しをそのまま置くメッシュは、ふちも数える（形が見た目と同じなので、のきに当たりが付いてもよい）
				local inner: boolean? = nil
				local function isInner(): boolean
					if inner == nil then
						inner = shape
							or (#TownSolidify.spans(s, x + edge, z) > 0 and #TownSolidify.spans(s, x - edge, z) > 0
								and #TownSolidify.spans(s, x, z + edge) > 0 and #TownSolidify.spans(s, x, z - edge) > 0)
					end
					return inner :: boolean
				end
				local any = false
				for i, q in sp do
					-- 一番上の面は数える台本と同じ見方（上からの一番上の当たり）。その下の面（通路の床など）は、その面のすぐ上下で見る
					local open = if i == 1 then not coveredTop(x, z, q.hi, tol, gap, deep, pc) else not covered(x, z, q.hi, tol, gap, pc)
					if open and isInner() then
						(q :: any).hole = true
						any = true
					end
				end
				if any then
					holeCells += 1
					table.insert(holeAt, Vector2.new(x, z))
				elseif not shape then
					-- まん中の点は当たりがある（またはふちの帯）でも、マスの中の別の所がすりぬけることがある（今ある当たりがマスの一部だけのとき）
					refine(x, z)
				end
			elseif not shape and (spansAt(ix + 1, iz) or spansAt(ix - 1, iz) or spansAt(ix, iz + 1) or spansAt(ix, iz - 1)) then
				refine(x0 + (ix + 0.5) * cell, z0 + (iz + 0.5) * cell)
			end
		end
		n += nz
		if n > 4000 then
			n = 0
			task.wait()
		end
	end
	-- 細かい形の写しは 1 つの部品ですむので、すりぬける広さが MIN_W の四角の SHAPE_FRAC 倍からでも置く
	-- （数える台本と格子・ふちの取り方が少しちがっても、直していない物が残らないように）
	if (holeCells + #extra / 4) * cell * cell < minArea * (if shape then C.SHAPE_FRAC else 1) then
		return 0, holeCells * cell * cell, 0
	end
	if shape then
		-- 細かい形（PreciseConvexDecomposition）の写しを、見えない当たりとして同じ場所に置く。
		-- 凸の小さな形の集まりなので、門の下・通路・ひさしの下は空き、斜面は斜面のまま（箱のかべにならない）
		local mp = placeShape(s.proxy, p, folder, S, C)
		return 1, holeCells * cell * cell, math.max(mp.Size.X, mp.Size.Y, mp.Size.Z)
	end
	-- 山・丘（区間が 1 つで下に見た目がない列）は、大きな四角で平面に近い所を 1 枚の板にする（4 分木）。
	-- 平面からのずれが FIT_TOL までなら 1 枚（板の数をおさえる）。今ある当たりと重なってもよいので、四角の中に
	-- すりぬけるマスが 1 つでもあれば四角ごと板にする（全部に当たりがあれば何もしない）。それより細かい所は下の「つなぐ」へ
	local fitTol = C.FIT_TOL * S / 13
	local quads = {}
	local function terrainAt(ix: number, iz: number): Span?
		local sp = spansAt(ix, iz)
		if sp and #sp == 1 and sp[1].ground and not (sp[1] :: any).done then
			return sp[1]
		end
		return nil
	end
	local function tryQuad(ix: number, iz: number, size: number): boolean
		-- まん中からの距離で平面を合わせる（格子なので x と z は別々に出せる）
		local cx, cz = (size - 1) / 2, (size - 1) / 2
		local sum, sxh, szh, sxx, n2 = 0, 0, 0, 0, 0
		local lo = math.huge
		local holes = false
		for i = 0, size - 1 do
			for j = 0, size - 1 do
				local q = terrainAt(ix + i, iz + j)
				if not q then
					return false
				end
				holes = holes or (q :: any).hole == true
				sum += q.hi
				sxh += (i - cx) * q.hi
				szh += (j - cz) * q.hi
				sxx += (i - cx) ^ 2
				n2 += 1
				lo = math.min(lo, q.lo)
			end
		end
		local a = sum / n2
		local b = if sxx > 0 then sxh / sxx else 0 -- 1 マスあたり
		local c = if sxx > 0 then szh / sxx else 0
		if math.abs(b / cell) > maxSlope or math.abs(c / cell) > maxSlope then
			return false
		end
		for i = 0, size - 1 do
			for j = 0, size - 1 do
				local q = terrainAt(ix + i, iz + j) :: Span
				if math.abs(q.hi - (a + b * (i - cx) + c * (j - cz))) > fitTol then
					return false
				end
			end
		end
		local sx, sz = b / cell, c / cell
		if math.abs(sx) * cell * size <= flatStep and math.abs(sz) * cell * size <= flatStep then
			sx, sz = 0, 0
		end
		for i = 0, size - 1 do
			for j = 0, size - 1 do
				((terrainAt(ix + i, iz + j) :: Span) :: any).done = true
			end
		end
		if not holes then
			return true -- 全部に当たりがある四角は、そのまま
		end
		table.insert(quads, { x0 = x0 + ix * cell, x1 = x0 + (ix + size) * cell, z0 = z0 + iz * cell, z1 = z0 + (iz + size) * cell,
			h = a, sx = sx, sz = sz, lo = lo, ground = true })
		return true
	end
	local function quad(ix: number, iz: number, size: number)
		if ix >= nx or iz >= nz then
			return
		end
		if size >= 2 and tryQuad(ix, iz, size) then
			return
		end
		if size >= 4 then
			local h = size // 2
			quad(ix, iz, h)
			quad(ix + h, iz, h)
			quad(ix, iz + h, h)
			quad(ix + h, iz + h, h)
		elseif size == 2 then
			-- 2 マスでも合わなければ 1 マスずつ（下の「つなぐ」へ）
		end
	end
	local Q = 1
	while Q * 2 * cell <= maxSize * 0.6 and Q < 64 do
		Q *= 2
	end
	for ix = 0, nx - 1, Q do
		for iz = 0, nz - 1, Q do
			quad(ix, iz, Q)
		end
		task.wait()
	end
	-- のこりのすりぬける区間を z の向きにつなぐ
	local runsByCol: { [number]: { any } } = {}
	n = 0
	for ix = 0, nx - 1 do
		local runs = {}
		local open: { any } = {} -- 前のマスで続いている箱
		for iz = 0, nz - 1 do
			local sp = spansAt(ix, iz)
			local nextOpen = {}
			if sp then
				local x, z = x0 + (ix + 0.5) * cell, z0 + (iz + 0.5) * cell
				for _, q in sp do
					if (q :: any).hole and not (q :: any).done then
						local sx = slope(q.hi, nearHi(ix - 1, iz, q.hi), nearHi(ix + 1, iz, q.hi), cell)
						local sz = slope(q.hi, nearHi(ix, iz - 1, q.hi), nearHi(ix, iz + 1, q.hi), cell)
						local h = q.hi
						if math.abs(sx) > maxSlope or math.abs(sz) > maxSlope then
							-- がけ・かべ: 平らな箱（マスの中の高い方まで）
							h = q.hi + (math.min(math.abs(sx), 4) + math.min(math.abs(sz), 4)) * cell / 2
							sx, sz = 0, 0
						elseif math.abs(sx) * cell <= flatStep and math.abs(sz) * cell <= flatStep then
							sx, sz = 0, 0
						end
						local item = { x0 = x0 + ix * cell, x1 = x0 + (ix + 1) * cell, z0 = z0 + iz * cell, z1 = z0 + (iz + 1) * cell,
							h = h, xc = x, zc = z, sx = sx, sz = sz, lo = q.lo, ground = q.ground }
						local joined = false
						for oi, r in open do
							local pred = r.h + r.sx * (x - r.xc) + r.sz * (z - r.zc)
							local loOk = (r.ground and item.ground) or math.abs(r.lo - item.lo) <= mergeTol
							if math.abs(r.sx - sx) <= 0.05 and math.abs(r.sz - sz) <= 0.05 and math.abs(pred - h) <= mergeTol and loOk
								and item.z1 - r.z0 <= maxSize * 0.7 then
								r.z1 = item.z1
								local nzc = (r.z0 + r.z1) / 2
								local nh = r.h + r.sz * (nzc - r.zc)
								if sx == 0 and sz == 0 then
									nh = math.max(r.h, h) -- 平らな箱は高い方まで
								end
								r.h, r.zc = nh, nzc
								r.lo = math.min(r.lo, item.lo)
								r.ground = r.ground and item.ground
								table.remove(open, oi)
								table.insert(nextOpen, r)
								joined = true
								break
							end
						end
						if not joined then
							table.insert(runs, item)
							table.insert(nextOpen, item)
						end
					end
				end
			end
			open = nextOpen
		end
		runsByCol[ix] = runs
		n += nz
		if n > 4000 then
			n = 0
			task.wait()
		end
	end
	-- x の向きにつなぐ（同じ z のはば・同じ面・下の高さも近い）
	local boxes = {}
	local prev: { [string]: any } = {}
	for ix = 0, nx - 1 do
		local cur = {}
		for _, r in runsByCol[ix] do
			local key = string.format("%.2f:%.2f", r.z0, r.z1)
			local list = prev[key]
			local joined = false
			if list then
				for oi, o in list do
					local pred = o.h + o.sx * (r.xc - o.xc) + o.sz * (r.zc - o.zc)
					local loOk = (o.ground and r.ground) or math.abs(o.lo - r.lo) <= mergeTol
					if math.abs(o.sx - r.sx) <= 0.05 and math.abs(o.sz - r.sz) <= 0.05 and math.abs(pred - r.h) <= mergeTol and loOk
						and r.x1 - o.x0 <= maxSize * 0.7 then
						o.x1 = r.x1
						local nxc = (o.x0 + o.x1) / 2
						local nh = o.h + o.sx * (nxc - o.xc)
						if r.sx == 0 and r.sz == 0 then
							nh = math.max(o.h, r.h)
						end
						o.h, o.xc = nh, nxc
						o.lo = math.min(o.lo, r.lo)
						o.ground = o.ground and r.ground
						table.remove(list, oi)
						cur[key] = cur[key] or {}
						table.insert(cur[key], o)
						joined = true
						break
					end
				end
			end
			if not joined then
				table.insert(boxes, r)
				cur[key] = cur[key] or {}
				table.insert(cur[key], r)
			end
		end
		prev = cur
	end
	for _, r in quads do
		table.insert(boxes, r)
	end
	for _, r in extra do
		table.insert(boxes, r)
	end
	local made, longest = 0, 0
	local list = {}
	local function build(rs: { any })
		for _, r in rs do
			for _, b in makeFill(r, sink, minT, maxSize, folder, p) do
				made += 1
				longest = math.max(longest, b.Size.X, b.Size.Y, b.Size.Z)
				table.insert(list, b)
			end
		end
	end
	build(mergeFlat(boxes, mergeTol, maxSize * 0.7))
	-- 箱を立てたマスも、斜面の板がマスのすみまで見た目に届かないことがあるので、立てたあとに小さなマスで見直して足す
	if not shape then
		table.clear(extra)
		for i, v in holeAt do
			refine(v.X, v.Y)
			if i % 500 == 0 then
				task.wait()
			end
		end
		build(mergeFlat(extra, mergeTol, maxSize * 0.7))
	end
	fills[p] = list
	return made, holeCells * cell * cell, longest
end

-- TOWN-COLLIDE-002: 前もって作った当たり（ServerStorage.TownCollideBake）の入れ物
--   TownCollideBake/Shapes     … 細かい形（PreciseConvexDecomposition）の写しの MeshPart（属性 MeshId・1 メッシュに 1 つ）
--   TownCollideBake/S<倍率>     … 属性 Sig（ordered の印）・Parts（CanCollide にする候補の番号「1,5,…」）・Shapes（写しを置く候補の番号）
--     └ Boxes                  … 見えない箱・板（属性 TownCollideOwner = 候補の番号）
local BAKE = "TownCollideBake"

local function numbers(s: any): { number }
	local out = {}
	if type(s) == "string" then
		for w in string.gmatch(s, "%d+") do
			table.insert(out, tonumber(w) :: number)
		end
	end
	return out
end

-- 前もって作った当たりを置く。今の街と合わない・無いときは何も変えずに false
function TownSolidify.applyBaked(town: Model, list: { BasePart }, sig: string, S: number, C: any, folder: Instance): (boolean, string)
	local root = ServerStorage:FindFirstChild(BAKE)
	local b = root and root:FindFirstChild(string.format("S%g", S))
	if not b then
		return false, "no bake"
	end
	if b:GetAttribute("Sig") ~= sig then
		return false, "sig " .. tostring(b:GetAttribute("Sig")) .. " ~= " .. sig
	end
	local lib: { [string]: MeshPart } = {}
	local shapesFolder = root:FindFirstChild("Shapes")
	if shapesFolder then
		for _, m in shapesFolder:GetChildren() do
			local id = m:GetAttribute("MeshId")
			if m:IsA("MeshPart") and type(id) == "string" then
				lib[id] = m
			end
		end
	end
	local partIdx, shapeIdx = numbers(b:GetAttribute("Parts")), numbers(b:GetAttribute("Shapes"))
	-- 先に全部そろっているかを見る（足りなければ何も変えない）
	for _, i in shapeIdx do
		local p = list[i]
		local id = p and meshIdOf(p)
		if not (p and id and lib[id]) then
			return false, "shape missing " .. tostring(i)
		end
	end
	for _, i in partIdx do
		if not list[i] then
			return false, "part missing " .. tostring(i)
		end
	end
	local boxes = b:FindFirstChild("Boxes")
	if not boxes then
		return false, "no boxes"
	end
	for _, i in partIdx do
		local p = list[i]
		p.CanCollide = true
		p.CanQuery = true
		p:SetAttribute("TownCollide", true)
		p:SetAttribute("TownCollideIdx", i)
	end
	for _, i in shapeIdx do
		local p = list[i]
		placeShape(lib[meshIdOf(p) :: string], p, folder, S, C)
	end
	local n = 0
	for _, src in boxes:GetChildren() do
		local o = list[src:GetAttribute("TownCollideOwner") :: number]
		if o and src:IsA("BasePart") then
			local bx = src:Clone()
			local on = o.Transparency < 0.95
			bx.CanCollide, bx.CanQuery = on, on
			bx:SetAttribute("TownCollide", o.Name)
			bx.Parent = folder
			local f = fills[o]
			if not f then
				f = {}
				fills[o] = f
			end
			table.insert(f, bx)
			n += 1
		end
	end
	town:SetAttribute("CollideParts", #partIdx)
	town:SetAttribute("CollideMeshes", #shapeIdx)
	town:SetAttribute("CollideFill", #shapeIdx + n)
	return true, "ok"
end

-- 調べ終わった街から、前もって作る当たりの中身を取り出す（bake_town_collide.luau が Play の中で呼ぶ。インスタンスだけを読む）。
-- 戻り値: { S, sig, parts = {番号}, shapes = { {o = 番号, id = MeshId} }, boxes = { {o, size = {x,y,z}, cf = {12 の数}} } }
function TownSolidify.collect(town: Model): any
	local folder = town:FindFirstChild("CollideFill")
	assert(folder, "まだ当たりができていない（CollideSeconds を待つ）")
	assert(town:GetAttribute("CollideMode") == "scan", "調べる方式で作った街から取り出す（今は " .. tostring(town:GetAttribute("CollideMode")) .. "）")
	local out = { S = town:GetAttribute("TownScale") or 1, sig = town:GetAttribute("CollideSig"), parts = {}, shapes = {}, boxes = {} }
	for _, d in town:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("TownCollideIdx") then
			table.insert(out.parts, d:GetAttribute("TownCollideIdx"))
		end
	end
	for _, b in folder:GetChildren() do
		local o = b:GetAttribute("TownCollideOwner")
		assert(o, "番号のない当たり: " .. b:GetFullName())
		if b:IsA("MeshPart") then
			table.insert(out.shapes, { o = o, id = b.MeshId })
		elseif b:IsA("BasePart") then
			table.insert(out.boxes, { o = o, size = { b.Size.X, b.Size.Y, b.Size.Z }, cf = { b.CFrame:GetComponents() } })
		end
	end
	table.sort(out.parts)
	return out
end

-- 街（Workspace に入れたあと）に当たりをつける。
-- 戻り値: { parts = 当たりをつけた箱の部品の数, meshes = 箱を足したメッシュの数, fill = 立てた箱の数, names = 直した物の名前 }
function TownSolidify.apply(town: Model)
	local C = Config.FUKUOKA_TOWN.COLLIDE
	if not (C and C.ENABLED == true) then
		return nil
	end
	local t0 = os.clock()
	local S = (town:GetAttribute("TownScale") :: number?) or 1
	local step = C.STEP * S / 13
	local minArea = (C.MIN_W * S / 13) ^ 2
	local pc = bodyParams()
	local list, sig = TownSolidify.ordered(town, C)
	table.clear(ownerIdx)
	for i, p in list do
		ownerIdx[p] = i
	end
	town:SetAttribute("CollideSig", sig)
	local report = { parts = 0, meshes = 0, fill = 0, unread = 0, longest = 0, names = {} :: { string } }
	local folder = Instance.new("Folder")
	folder.Name = "CollideFill"
	-- TOWN-COLLIDE-002: 前もって作った当たりが今の街と合えば、置くだけ
	local okBake, why = TownSolidify.applyBaked(town, list, sig, S, C, folder)
	if okBake then
		folder.Parent = town
		table.clear(ownerIdx)
		town:SetAttribute("CollideMode", "baked")
		town:SetAttribute("CollideSeconds", math.floor((os.clock() - t0) * 100) / 100)
		town:SetAttribute("CollideReadyAt", math.floor(Workspace.DistributedGameTime * 100) / 100) -- サーバーが始まってからの秒
		return report
	end
	-- 出力の文は英語だけ（画面の文ではない・i18n の調べに入れない）
	warn("[TownSolidify] baked collision not usable, scanning the town instead (about 40 s): " .. why
		.. " (fix: rerun assets/studio/bake_town_collide.luau and save the place)")
	folder.Parent = town
	local parts, carriers = TownSolidify.candidates(town, C)
	-- メッシュは同じメッシュの物を続けて見る（読んだメッシュを使い回す）
	local meshes: { BasePart } = {}
	for _, p in carriers do
		table.insert(meshes, p)
	end
	for i, p in parts do
		if p:IsA("MeshPart") then
			table.insert(meshes, p)
			continue
		end
		-- 箱の部品（Part・WedgePart など）: 当たりの形と見た目が同じなので、そのまま CanCollide を true にする。
		-- 格子の点の取り方で広さがゆれるので、STEP の 1 倍・2 倍・半分の 3 つの格子の一番広い数で決める
		local area = 0
		for _, k in GRIDS do
			area = math.max(area, (holesOf(p, step * k, C.TOL, pc, C.EDGE * S / 13, C.GAP or 1)))
			if area >= minArea then
				break
			end
		end
		if area >= minArea then
			p.CanCollide = true
			p.CanQuery = true
			p:SetAttribute("TownCollide", true)
			p:SetAttribute("TownCollideIdx", ownerIdx[p])
			report.parts += 1
			if #report.names < 200 then
				table.insert(report.names, p.Name)
			end
		end
		if i % 50 == 0 then
			task.wait()
		end
	end
	-- 細かい形の写しを先にまとめて作る（同じメッシュは 1 つ）
	local ids, seenId = {}, {}
	for _, p in meshes do
		local id = meshIdOf(p)
		if id and id ~= "" and not seenId[id] then
			seenId[id] = true
			table.insert(ids, id)
		end
	end
	TownSolidify.prefetch(ids)
	for i, p in meshes do
		local s = TownSolidify.sampler(p)
		if not s then
			report.unread += 1
			continue
		end
		local made, _, longest = fillMesh(p, s, folder, S, C, pc, minArea)
		if made > 0 then
			report.meshes += 1
			report.fill += made
			report.longest = math.max(report.longest, longest)
			if #report.names < 200 then
				table.insert(report.names, p.Name)
			end
		end
		if i % 4 == 0 then
			task.wait()
		end
	end
	TownSolidify.release()
	table.clear(ownerIdx)
	town:SetAttribute("CollideMode", "scan")
	town:SetAttribute("CollideParts", report.parts)
	town:SetAttribute("CollideMeshes", report.meshes)
	town:SetAttribute("CollideFill", report.fill)
	town:SetAttribute("CollideUnread", report.unread)
	town:SetAttribute("CollideFillLongest", math.floor(report.longest * 10) / 10)
	town:SetAttribute("CollideSeconds", math.floor((os.clock() - t0) * 10) / 10)
	town:SetAttribute("CollideReadyAt", math.floor(Workspace.DistributedGameTime * 100) / 100)
	return report
end

return TownSolidify
