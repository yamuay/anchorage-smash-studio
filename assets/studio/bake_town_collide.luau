--!nocheck
-- TOWN-COLLIDE-002: 街の当たり（TownSolidify が約 40 秒かけて調べて作る物）を前もって作り、place の
-- ServerStorage.TownCollideBake に入れる Studio 用スクリプト。ゲームでは使わない（Rojo 管理外）。
-- 起動時、TownSolidify は今の街の見た目の候補の一覧の印（Sig）がこの入れ物の Sig と同じなら、置くだけにする（1 秒もかからない）。
-- 街の形（建物・メッシュ・もともと当たりのある部品・位置・Config の COLLIDE）を変えたら、作り直して place を保存する。作り直さないと、起動時に
-- 「前もって作った当たりが使えない」と warn が出て、前と同じ調べ方（約 40 秒）にもどる（こわれはしない）。
--
-- 使い方（Roblox Studio・MCP の execute_luau。3 回に分けて流す）:
--   1. Edit で  _G.TOWN_COLLIDE_BAKE_STEP = "start"   にして、このファイルの中身を流す。
--        倍率ごとの入れ物（S13・S1）を一時的に外し（Play で置くだけにならず、かならず調べ直すため）、
--        StudioTestService:ExecutePlayModeAsync で Play を始める（すぐもどる）。外した入れ物は finish（または "restore"）でもどす。
--   2. Server で _G.TOWN_COLLIDE_BAKE_STEP = "collect" にして流す。
--        街を調べ終わる（CollideSeconds が付く）のを待ち、TownSolidify.collect の中身を StudioTestService:EndTest でわたす（Play が止まる）。
--   3. Edit で  _G.TOWN_COLLIDE_BAKE_STEP = "finish"  にして流す。
--        受けとった中身から ServerStorage.TownCollideBake を作る（細かい形の写しは CreateMeshPartAsync・PreciseConvexDecomposition）。
--   そのあと 1 人 Play で、街の属性 CollideMode が "baked"・check_town_collide.luau が 0 個を確かめ、place を保存する。
--   1/13 の街（REAL1X.ENABLED = false）の分は S1、実寸の街は S13 の入れ物に入る（両方あってよい・ほかの倍率の入れ物はそのまま）。
--   Play が失敗したときは、Edit で _G.TOWN_COLLIDE_BAKE_STEP = "restore" にして流すと、外した入れ物をもどす。

local step = _G.TOWN_COLLIDE_BAKE_STEP
local STS = game:GetService("StudioTestService")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")

-- 外した入れ物をもどす（keep の名前の物は、新しく作った物があるのでもどさない）
local function restore(keep: string?): number
	local root = ServerStorage:FindFirstChild("TownCollideBake")
	local n = 0
	for _, b in _G.TownCollideBakeStash or {} do
		if root and b.Name ~= keep and not root:FindFirstChild(b.Name) then
			b.Parent = root
			n += 1
		else
			b:Destroy()
		end
	end
	_G.TownCollideBakeStash = nil
	return n
end

if step == "start" then
	assert(not RunService:IsRunning(), "Edit で流す")
	assert(not _G.TownCollideBakeStash, "前の作り直しが終わっていない（finish か restore を先に流す）")
	local root = ServerStorage:FindFirstChild("TownCollideBake")
	-- 倍率ごとの入れ物を外す（Edit の require は前の Config を返すことがあるので、今の倍率は Play の中の collect で決める）
	local stash = {}
	if root then
		for _, b in root:GetChildren() do
			if b:IsA("Folder") and string.match(b.Name, "^S[%d%.]+$") then
				b.Parent = nil
				table.insert(stash, b)
			end
		end
	end
	_G.TownCollideBakeStash = stash
	_G.TownCollideBakeResult = nil
	task.spawn(function()
		local ok, r = pcall(function()
			return STS:ExecutePlayModeAsync({ townCollideBake = true })
		end)
		_G.TownCollideBakeResult = { ok = ok, r = r }
	end)
	return "Play を始めた（外した入れ物 " .. #stash .. " 個）。次は Server で collect"
elseif step == "collect" then
	local world = workspace:WaitForChild("SmashWorld", 60)
	local town = world:WaitForChild("FukuokaTown", 60)
	local t0 = os.clock()
	while not town:GetAttribute("CollideSeconds") and os.clock() - t0 < 180 do
		task.wait(1)
	end
	assert(town:GetAttribute("CollideSeconds"), "当たりができない（180 秒）")
	local TS = require(game:GetService("ServerScriptService").Server.TownSolidify)
	local data = TS.collect(town)
	local msg = string.format("S=%g sig=%s parts=%d shapes=%d boxes=%d scan=%.1f 秒", data.S, tostring(data.sig), #data.parts,
		#data.shapes, #data.boxes, town:GetAttribute("CollideSeconds"))
	task.delay(0.5, function()
		STS:EndTest(data)
	end)
	return msg .. "。次は Edit で finish"
elseif step == "restore" then
	assert(not RunService:IsRunning(), "Edit で流す")
	return "もどした入れ物 " .. restore(nil) .. " 個"
elseif step == "finish" then
	assert(not RunService:IsRunning(), "Edit で流す")
	local res = _G.TownCollideBakeResult
	assert(res, "まだ Play から中身が来ていない")
	if not (res.ok and type(res.r) == "table" and res.r.sig) then
		local n = restore(nil)
		error("Play から中身が来なかった（外した入れ物 " .. n .. " 個はもどした）: " .. tostring(res.r))
	end
	local data = res.r
	local AssetService = game:GetService("AssetService")
	local root = ServerStorage:FindFirstChild("TownCollideBake")
	if not root then
		root = Instance.new("Folder")
		root.Name = "TownCollideBake"
		root.Parent = ServerStorage
	end
	local lib = root:FindFirstChild("Shapes")
	if not lib then
		lib = Instance.new("Folder")
		lib.Name = "Shapes"
		lib.Parent = root
	end
	local have = {}
	for _, m in lib:GetChildren() do
		have[m:GetAttribute("MeshId")] = true
	end
	-- 細かい形の写し（同じメッシュは 1 つ）
	local need, seen = {}, {}
	for _, s in data.shapes do
		if not have[s.id] and not seen[s.id] then
			seen[s.id] = true
			table.insert(need, s.id)
		end
	end
	local failed = {}
	local running, i = 0, 0
	while i < #need or running > 0 do
		while running < 12 and i < #need do
			i += 1
			local id = need[i]
			running += 1
			task.spawn(function()
				local ok, mp = pcall(function()
					return AssetService:CreateMeshPartAsync(Content.fromUri(id), {
						CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
					})
				end)
				if ok and mp then
					mp.Name = "Shape"
					mp.Anchored, mp.CanCollide, mp.CanQuery, mp.CanTouch, mp.Transparency, mp.CastShadow = true, false, false, false, 1, false
					mp:SetAttribute("MeshId", id)
					mp.Parent = lib
				else
					table.insert(failed, id)
				end
				running -= 1
			end)
		end
		task.wait()
	end
	assert(#failed == 0, "形を読めないメッシュ: " .. table.concat(failed, ", "))
	-- 倍率ごとの入れ物
	local name = string.format("S%g", data.S)
	if root:FindFirstChild(name) then
		root[name]:Destroy()
	end
	local b = Instance.new("Folder")
	b.Name = name
	local boxes = Instance.new("Folder")
	boxes.Name = "Boxes"
	boxes.Parent = b
	for k, r in data.boxes do
		local p = Instance.new("Part")
		p.Name = "CollideFill"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, true, true, false
		p.Transparency = 1
		p.CastShadow = false
		p.Size = Vector3.new(r.size[1], r.size[2], r.size[3])
		p.CFrame = CFrame.new(table.unpack(r.cf))
		p:SetAttribute("TownCollideOwner", r.o)
		p.Parent = boxes
		if k % 500 == 0 then
			task.wait()
		end
	end
	local shapeIdx = {}
	for _, s in data.shapes do
		table.insert(shapeIdx, s.o)
	end
	table.sort(shapeIdx)
	local partIdx = {}
	for _, o in data.parts do
		table.insert(partIdx, tostring(o))
	end
	local sIdx = {}
	for _, o in shapeIdx do
		table.insert(sIdx, tostring(o))
	end
	b:SetAttribute("Sig", data.sig)
	b:SetAttribute("Parts", table.concat(partIdx, ","))
	b:SetAttribute("Shapes", table.concat(sIdx, ","))
	b:SetAttribute("BakedAt", DateTime.now():ToIsoDate())
	b.Parent = root
	_G.TownCollideBakeResult = nil
	local back = restore(name)
	return string.format("%s を作った: sig=%s parts=%d shapes=%d boxes=%d 新しい写し=%d（全部で %d）・もどした入れ物 %d 個", name, data.sig,
		#partIdx, #sIdx, #data.boxes, #need, #lib:GetChildren(), back)
end
error("_G.TOWN_COLLIDE_BAKE_STEP を start / collect / finish / restore にして流す")
