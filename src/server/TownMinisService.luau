-- GODS-CROWD-001: 街に散らばる小さい神さま 500 体。技を当てると仲間になり、ついて来て、いっしょに戦う（Config.GODS_CROWD の説明を見る）。
-- Ryota 2026-12-23「群衆戦争みたいに小さい神々500匹を街に散在させて、蹴飛ばすと仲間になって一緒に自動で戦ってくれるようにして」。
-- 作り:
--   ・小さい神さまは Roblox の部品ではなく、サーバーが持つ「家の場所・だれの仲間か」だけ。Workspace.TownMinis の Configuration の属性に書く
--     （P = 家の場所・K = 見た目の神さまの id・O = 仲間にした子の UserId・T = 変わった時刻）。属性が変わるのは、仲間になる時と帰る時だけ。
--   ・ついて来る・相手へ走る・はねる動きは、クライアント（client/TownMinis.luau）が自分の画面に作る。サーバーは 1 体ずつの場所を持たない。
--   ・子の技は今までの CombatAttack だけ（SmashCombatService.onSwing で受け付けた技を知る）。当たったか・だれの仲間か・相手の HP は全部ここで決める。
--     クライアントから来る新しい通信はない。保存しない。
--   ・仲間が戦う相手は、大はにわと大きな神さま（TownGiantService）だけ。人には当たらない。相手は属性 CrowdFoe（子に付ける）でクライアントへ知らせる。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)

local SmashCombatService = require(script.Parent.SmashCombatService)
local StreetFightService = require(script.Parent.StreetFightService)
local TownGiantService = require(script.Parent.TownGiantService)
local FukuokaTown = require(script.Parent.FukuokaTown)

local W = Config.GODS_CROWD
local C = Config.SMASH.COMBAT

local TownMinisService = {}

local TICK = 0.5 -- 仲間の戦いを進める間かく（秒）

local folder: Folder? = nil
local minis = {} -- { { node, home, owner } }
local owned = {} -- [player] = { count, awayFor, foe, engageAt, told }

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function rootOf(player): BasePart?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if hrp and hrp:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return hrp
	end
	return nil
end

local function notice(player, text)
	if typeof(player) == "Instance" and player.Parent == Players and type(text) == "string" then
		Remotes.Ui:FireClient(player, "notice", text)
	end
end

-- ---- 置く -------------------------------------------------------------------------------------------------
local function addMini(index: number, home: Vector3, kind: string)
	local node = Instance.new("Configuration")
	node.Name = "Mini_" .. index
	node:SetAttribute("P", home)
	node:SetAttribute("K", kind)
	node.Parent = folder
	table.insert(minis, { node = node, home = home, owner = nil })
end

-- 2026-12-24 PC 確認: standable だけでは、見えない当たりの箱（CollideFill）の中や、メッシュの当たりのすき間（建物の中）に
-- 約 70 体が置かれた（箱の中から出した光はその箱に当たらず、上に重なった別の箱に当たると「高架の下」と思われるため）。
-- 小さい神さまは数が多く、置ける所はほかにいくらでもあるので、「真上に当たりのある物が何もない（空が見える）」と
-- 「体の高さの箱が何にも重ならない」の 2 つも見る（高架の下にも置かない）
local skyParams = RaycastParams.new()
skyParams.FilterType = Enum.RaycastFilterType.Exclude
skyParams.RespectCanCollide = true
local bodyParams = OverlapParams.new()
bodyParams.FilterType = Enum.RaycastFilterType.Exclude
bodyParams.RespectCanCollide = true
bodyParams.MaxParts = 1
local bodyProbe = Instance.new("Part") -- Workspace に入れない（GetPartsInPart の形として使うだけ）
bodyProbe.Anchored = true
bodyProbe.CanCollide, bodyProbe.CanTouch, bodyProbe.CanQuery = false, false, false

local function refreshOpenIgnore()
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	local giants = Workspace:FindFirstChild("TownGiants")
	if giants then
		table.insert(list, giants) -- 歩いている大はにわ・大きな神さまの体は、屋根ではない
	end
	skyParams.FilterDescendantsInstances = list
	bodyParams.FilterDescendantsInstances = list
end

local function openSpot(spot: Vector3): boolean
	local h = W.HEIGHT
	if Workspace:Raycast(spot + Vector3.new(0, 2600, 0), Vector3.new(0, -(2600 - h), 0), skyParams) then
		return false -- 上に建物・高架・屋根がある
	end
	bodyProbe.Size = Vector3.new(2, h - 2, 2)
	bodyProbe.CFrame = CFrame.new(spot + Vector3.new(0, 1 + (h - 2) / 2, 0))
	return #Workspace:GetPartsInPart(bodyProbe, bodyParams) == 0
end

-- 街の見えない当たり（TownSolidify）ができるまで待つ（ふつうは焼いてあるのですぐ。焼いていないときは約 40 秒）
local function waitTownColliders()
	local t0 = os.clock()
	while os.clock() - t0 < 90 do
		local world = Workspace:FindFirstChild("SmashWorld")
		local town = world and world:FindFirstChild("FukuokaTown")
		if town and town:GetAttribute("CollideSeconds") ~= nil then
			return
		end
		task.wait(1)
	end
	warn("[TownMinisService] 街の当たりができるのを待ちきれなかった（そのまま置く）")
end

-- むれで置く。立てる所（TownGiantService.standable＝平らな陸・建物や水や街の外でない）のうち、空が見える所（openSpot）だけ。何コマかに分ける
local function scatter()
	refreshOpenIgnore()
	local x0 = Workspace:GetAttribute("TownMinX")
	local x1 = Workspace:GetAttribute("TownMaxX")
	local z0 = Workspace:GetAttribute("TownMinZ")
	local z1 = Workspace:GetAttribute("TownMaxZ")
	local door = FukuokaTown.toWorld(0, 0)
	if type(x0) ~= "number" or type(x1) ~= "number" or type(z0) ~= "number" or type(z1) ~= "number" or not door then
		warn("[TownMinisService] 街の広さが分からないので、小さい神さまを置けない")
		return
	end
	local kinds = {}
	for _, def in ipairs(Config.TOWN_GODS.GODS) do
		table.insert(kinds, def.id)
	end
	if #kinds == 0 then
		return
	end
	local rng = Random.new(W.SEED)
	local made, groups, tries, work = 0, 0, 0, 0
	local maxTries = W.COUNT * 6
	local function rest()
		work += 1
		if work % 24 == 0 then
			task.wait()
		end
	end
	while made < W.COUNT and tries < maxTries do
		tries += 1
		local at
		if groups < W.NEAR_GROUPS then
			local a = rng:NextNumber(0, 2 * math.pi)
			local r = rng:NextNumber(W.NEAR[1], W.NEAR[2])
			at = door + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		else
			at = Vector3.new(rng:NextNumber(x0, x1), door.Y, rng:NextNumber(z0, z1))
		end
		rest()
		local center = if flat(at - door).Magnitude >= W.DOOR_CLEAR then TownGiantService.standable(at, W.HEIGHT) else nil
		if center and not openSpot(center) then
			center = nil
		end
		if center then
			local want = math.min(rng:NextInteger(W.GROUP[1], W.GROUP[2]), W.COUNT - made)
			local placed = {}
			for _ = 1, want * 4 do
				if #placed >= want then
					break
				end
				local a = rng:NextNumber(0, 2 * math.pi)
				local r = W.GROUP_RADIUS * math.sqrt(rng:NextNumber())
				local p = center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
				local clear = flat(p - door).Magnitude >= W.DOOR_CLEAR
				if clear then
					for _, q in ipairs(placed) do
						if flat(q - p).Magnitude < W.GAP then
							clear = false
							break
						end
					end
				end
				if clear then
					rest()
					local spot = TownGiantService.standable(p, W.HEIGHT)
					if spot and openSpot(spot) then
						table.insert(placed, spot)
					end
				end
			end
			if #placed > 0 then
				groups += 1
				for _, spot in ipairs(placed) do
					made += 1
					addMini(made, spot, kinds[rng:NextInteger(1, #kinds)])
				end
			end
		end
	end
	Workspace:SetAttribute("CrowdTotal", made)
	if made < W.COUNT then
		warn(string.format("[TownMinisService] 小さい神さまは %d 体だけ置けた（ねらいは %d 体）", made, W.COUNT))
	end
end

-- ---- 仲間になる・帰る ---------------------------------------------------------------------------------------
local function setFoe(player, o, id: string?, dist: number?)
	if o.foe == id then
		return
	end
	o.foe = id
	player:SetAttribute("CrowdFoe", id)
	if id then
		o.engageAt = now() + math.clamp((dist or 0) / W.FIGHT.CHARGE_SPEED, 0.3, W.FIGHT.ARRIVE_MAX)
	end
end

local function release(player, tell: boolean?)
	local o = owned[player]
	if not o then
		return
	end
	owned[player] = nil
	local t = now()
	for _, m in ipairs(minis) do
		if m.owner == player then
			m.owner = nil
			m.node:SetAttribute("T", t)
			m.node:SetAttribute("O", nil)
		end
	end
	if player.Parent == Players then
		player:SetAttribute("CrowdCount", nil)
		player:SetAttribute("CrowdFoe", nil)
		if tell then
			notice(player, W.TEXT.home)
		end
	end
end

-- 子の技が、だれの仲間でもない小さい神さまに当たったら、その子の仲間にする（1 発で、とどく所の全員）
local function onSwing(attacker, technique)
	local reachBase = C.REACH[technique]
	if #minis == 0 or reachBase == nil then
		return
	end
	local hrp = rootOf(attacker)
	local char = attacker.Character
	if not hrp or not char or not Arena.inTown(hrp.Position) then
		return
	end
	local o = owned[attacker]
	local count = if o then o.count else 0
	if count >= W.MAX_PER_PLAYER then
		return
	end
	local scale = math.max(char:GetScale(), 1)
	local reach = reachBase * scale + W.RADIUS
	local close = 2 * scale + W.RADIUS -- すぐ足もとは、向きを見ない
	local band = W.LEVEL_BAND + 4 * scale
	local here = hrp.Position
	local feet = here.Y - 3 * scale
	local look = flat(hrp.CFrame.LookVector)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	local t = now()
	local joined = 0
	for _, m in ipairs(minis) do
		if m.owner == nil then
			local d = flat(m.home - here)
			local dist = d.Magnitude
			if dist <= reach and math.abs(m.home.Y - feet) <= band and (dist <= close or look:Dot(d / dist) >= C.CONE_DOT) then
				m.owner = attacker
				m.node:SetAttribute("T", t)
				m.node:SetAttribute("O", attacker.UserId)
				joined += 1
				if count + joined >= W.MAX_PER_PLAYER then
					break
				end
			end
		end
	end
	if joined == 0 then
		return
	end
	if not o then
		o = { count = 0, awayFor = 0, foe = nil, engageAt = 0, told = false }
		owned[attacker] = o
	end
	o.count = count + joined
	attacker:SetAttribute("CrowdCount", o.count)
	-- はじめての「光るビル」の体験の間は、案内の文を上書きしない（終わってから、次に仲間がふえた時に知らせる）
	if not o.told and attacker:GetAttribute("GiantTry") ~= true then
		o.told = true
		notice(attacker, W.TEXT.join)
	end
end

-- ---- 仲間の戦い ---------------------------------------------------------------------------------------------
local function tick(dt: number)
	local F = W.FIGHT
	local t = now()
	for player, o in pairs(owned) do
		if player.Parent ~= Players then
			release(player)
			continue
		end
		local hrp = rootOf(player)
		if not hrp or not Arena.inTown(hrp.Position) then
			setFoe(player, o, nil)
			o.awayFor += dt
			if o.awayFor >= W.AWAY_SECONDS then
				release(player, true)
			end
			continue
		end
		o.awayFor = 0
		local id, dist = nil, nil
		-- 戦うのは、街のモンコンを着けた子の仲間だけ（ひと休み・もどった直後・ほかの勝負・はじめての体験の間は戦わない）
		local can = F.ENABLED
			and StreetFightService.isActive(player)
			and not StreetFightService.isProtected(player)
			and not SmashCombatService.inTownPair(player)
			and player:GetAttribute("GiantTry") ~= true
		if can then
			local char = player.Character
			local big = char ~= nil and char:GetScale() > 1.5
			local range = if big then F.RANGE_BIG else F.RANGE_SMALL
			local foeId, _, foeDist = TownGiantService.crowdFoe(player, hrp.Position, range, o.foe, range * F.KEEP)
			id, dist = foeId, foeDist
		end
		setFoe(player, o, id, dist)
		if id and t >= o.engageAt then
			TownGiantService.crowdHit(player, id, math.min(o.count * F.EACH, F.MAX) * dt, hrp.Position)
		end
	end
end

-- 確認用（Studio のコマンドから）
function TownMinisService.debugState()
	local wild, mine = 0, {}
	for _, m in ipairs(minis) do
		if m.owner then
			mine[m.owner.Name] = (mine[m.owner.Name] or 0) + 1
		else
			wild += 1
		end
	end
	return { total = #minis, wild = wild, owned = mine }
end

-- 確認用: その子に、近い順に n 体を仲間として付ける（技を当てたのと同じ道すじではない。重さの確かめに使う）
function TownMinisService._give(player, n: number): number
	local hrp = rootOf(player)
	if not hrp then
		return 0
	end
	local pool = {}
	for _, m in ipairs(minis) do
		if m.owner == nil then
			table.insert(pool, m)
		end
	end
	table.sort(pool, function(a, b)
		return (a.home - hrp.Position).Magnitude < (b.home - hrp.Position).Magnitude
	end)
	local o = owned[player]
	if not o then
		o = { count = 0, awayFor = 0, foe = nil, engageAt = 0, told = true }
		owned[player] = o
	end
	local t = now()
	local got = 0
	for i = 1, math.min(n, #pool, W.MAX_PER_PLAYER - o.count) do
		pool[i].owner = player
		pool[i].node:SetAttribute("T", t)
		pool[i].node:SetAttribute("O", player.UserId)
		got += 1
	end
	o.count += got
	player:SetAttribute("CrowdCount", o.count)
	return got
end

function TownMinisService.init()
	if not (type(W) == "table" and W.ENABLED == true) or not TownGiantService.active() then
		return -- 実寸の街で大はにわ・大きな神さまが動いているときだけ
	end
	folder = Instance.new("Folder")
	folder.Name = "TownMinis"
	folder.Parent = Workspace
	SmashCombatService.onSwing(onSwing)
	Players.PlayerRemoving:Connect(function(player)
		release(player)
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= TICK then
			local step = acc
			acc = 0
			if next(owned) ~= nil then
				tick(step)
			end
		end
	end)
	-- 街ができてから置く（TownGodsService の大きな神さまと同じ待ち方）
	task.spawn(function()
		local t0 = os.clock()
		while not (FukuokaTown.toWorld(0, 0)) and os.clock() - t0 < 60 do
			task.wait(1)
		end
		waitTownColliders()
		task.wait(5)
		scatter()
	end)
end

return TownMinisService
