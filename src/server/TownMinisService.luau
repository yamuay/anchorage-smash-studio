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
local MiniWander = require(Shared.MiniWander)

local SmashCombatService = require(script.Parent.SmashCombatService)
local StreetFightService = require(script.Parent.StreetFightService)
local TownGiantService = require(script.Parent.TownGiantService)
local FukuokaTown = require(script.Parent.FukuokaTown)
local TownGodsService = require(script.Parent.TownGodsService) -- GODS-UNIQUE-002: 新しい神さまの見本を近くだけ置いてもらう
local GodRoster = require(Shared.GodRoster) -- GODS-UNIQUE-002: 小さい神さまにも名簿の 116 柱
local GodBodies = require(Shared.GodBodies)
local ROSTER_ON = Config.TOWN_GODS and Config.TOWN_GODS.ROSTER and Config.TOWN_GODS.ROSTER.ENABLED == true

local W = Config.GODS_CROWD
local C = Config.SMASH.COMBAT

local TownMinisService = {}

local TICK = 0.5 -- 仲間の戦いを進める間かく（秒）

local folder: Folder? = nil
local minis = {} -- { { node, home, index, spots, owner } }
local owned = {} -- [player] = { count, awayFor, foe, engageAt, told, coming = { { n, at } } }
-- Codex A1 P2: 仲間になったばかりの子は、家から飛んで走って来るまで戦いに数えない（クライアントの見た目と同じ速さで見つもる）
-- 着く所は、子のまわりのうずまきのならび（クライアントの RING0 × 大きさ + SPACING × √番号）。いちばん外の番号 n で見つもる
local function formation(scale: number, n: number): number
	return W.LOOK.RING0 * scale + W.LOOK.SPACING * math.sqrt(math.max(n, 1))
end
-- GODS-CROWD-002: 技が当たると、たおれて起き上がってから走り出す（クライアントの LOOK.DOWN と同じ秒）
local DOWN = W.LOOK.DOWN
local DOWN_TIME = DOWN.FALL + DOWN.LIE + DOWN.UP
local function arriveAt(t: number, from: Vector3, to: Vector3, extra: number?): number
	local d = to - from
	return t + DOWN_TIME + (Vector3.new(d.X, 0, d.Z).Magnitude + DOWN.BACK + (extra or 0)) / W.LOOK.RUN
end
-- だれの仲間でもない子の、今の場所（shared/MiniWander・クライアントの見た目と同じ式）
local function whereNow(m, t: number): Vector3
	return (MiniWander.at(m.spots, m.index, t, W.WANDER))
end
-- この回（dt 秒）のへらす量。前からいる仲間は相手に着いてから（engageAt）、とちゅうで入った組はその組が着いてから（c.at）戦う。
-- 着く時刻で区切った間ごとに「着いている数 × EACH（上限 MAX）× 間の長さ」を足す（Codex A3/A4 P2: 上限は間ごとにかける）。
-- dt より前に着いた組は消す
local function crowdDamage(o, t: number, dt: number, each: number, cap: number): number
	local from = math.max(t - dt, o.engageAt)
	local notYet = 0 -- from の時に、まだ着いていない数
	local cuts = {}
	for i = #o.coming, 1, -1 do
		local c = o.coming[i]
		if c.at > from then
			notYet += c.n
			if c.at < t then
				table.insert(cuts, c)
			end
		end
		if c.at <= t - dt then
			table.remove(o.coming, i)
		end
	end
	if from >= t then
		return 0
	end
	local ready = math.max(0, o.count - notYet)
	table.sort(cuts, function(a, b)
		return a.at < b.at
	end)
	local damage, at = 0, from
	for _, c in ipairs(cuts) do
		damage += math.min(ready * each, cap) * (c.at - at)
		ready += c.n
		at = c.at
	end
	return damage + math.min(ready * each, cap) * (t - at)
end
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true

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
-- spots = { 家, 歩き先… }（GODS-CROWD-002）。歩き先は属性 W1・W2…（クライアントが同じ式で歩かせる）
local function addMini(index: number, spots: { Vector3 }, kind: string)
	local node = Instance.new("Configuration")
	node.Name = "Mini_" .. index
	node:SetAttribute("P", spots[1])
	node:SetAttribute("K", kind)
	for i = 2, #spots do
		node:SetAttribute("W" .. (i - 1), spots[i])
	end
	node.Parent = folder
	table.insert(minis, { node = node, home = spots[1], index = index, spots = spots, owner = nil, readyAt = 0 })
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

local probe: () -> Part -- 下で作る（形だけの部品）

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
	table.insert(list, probe())
	skyParams.FilterDescendantsInstances = list
	bodyParams.FilterDescendantsInstances = list
end

-- Codex A2 P2: GetPartBoundsInBox は回った大きな当たりの箱の「外わくの箱」で見るので、空いている所まで止めてしまう。
-- 当たりを持たない形だけの部品を Workspace に 1 つ置き（CanQuery/CanCollide/CanTouch なし・透明）、GetPartsInPart で本当の形と重なるかを見る
local bodyProbe: Part? = nil
probe = function(): Part
	if not bodyProbe then
		local p = Instance.new("Part")
		p.Name = "CrowdSpotProbe"
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.Transparency = 1
		p.Size = Vector3.new(W.RADIUS * 2, W.HEIGHT - 2, W.RADIUS * 2)
		p.CFrame = CFrame.new(0, -5000, 0)
		p.Parent = Workspace
		bodyProbe = p
	end
	return bodyProbe :: Part
end

local SKY = 2600 -- 上を見る高さ（studs）
local function openSpot(spot: Vector3): boolean
	local h = W.HEIGHT
	-- 上に建物・高架・屋根がない（まん中のレイで速く落とし、体のはばの柱で全部を見る。Codex A3 P2: 5 本のレイのすき間のひさしを見のがさない）
	if Workspace:Raycast(spot + Vector3.new(0, SKY, 0), Vector3.new(0, -(SKY - h), 0), skyParams) then
		return false
	end
	-- 足もと 1 stud の上から空まで、体のはばの柱 1 本で見る（Codex A4 P2: 体の箱と空の箱の間にすき間があった）
	local p = probe()
	-- Codex A5 P2: 部品の大きさは 1 辺 2048 までなので、柱は 2000 studs まで（それより上は、まん中のレイだけで見る）
	local column = math.min(SKY - 1, 2000)
	p.Size = Vector3.new(W.RADIUS * 2, column, W.RADIUS * 2)
	p.CFrame = CFrame.new(spot + Vector3.new(0, 1 + column / 2, 0))
	local hit = #Workspace:GetPartsInPart(p, bodyParams) > 0
	p.CFrame = CFrame.new(0, -5000, 0)
	return not hit
end

-- GODS-CROWD-002: 歩き先をえらぶ。家から RADIUS の所で、立てる・空が見える（openSpot）・家との高さの差が CLIMB まで・
-- 家との間（体のまん中の高さ）にかべがない・まん中の所も立てる所。家と歩き先の間だけを歩くので、かべの中へは入らない
local function wanderSpots(home: Vector3, rng: Random, door: Vector3): { Vector3 }
	local spots = { home }
	local V = W.WANDER
	if not (type(V) == "table" and V.ENABLED == true) then
		return spots
	end
	-- Codex A1 P2: かべは 3 つの高さ（ひざ・こし・胸）で、地面は 4 分の 1 ごとに見る（低い手すり・細い水路を通りぬけない）
	local LEVELS = { 1.5, 3, W.HEIGHT * 0.5 }
	local function clearPath(spot: Vector3): boolean
		for _, h in ipairs(LEVELS) do
			local up = Vector3.new(0, h, 0)
			if Workspace:Raycast(home + up, spot - home, skyParams) then
				return false
			end
		end
		for _, f in ipairs({ 0.25, 0.5, 0.75 }) do
			local want = home:Lerp(spot, f)
			local g = TownGiantService.standable(want, W.HEIGHT)
			if not g or math.abs(g.Y - want.Y) > V.CLIMB then
				return false
			end
		end
		return true
	end
	for _ = 1, V.TRIES do
		if #spots > V.SPOTS then
			break
		end
		local a = rng:NextNumber(0, 2 * math.pi)
		local r = rng:NextNumber(V.RADIUS[1], V.RADIUS[2])
		local p = home + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		if flat(p - door).Magnitude >= W.DOOR_CLEAR then
			local spot = TownGiantService.standable(p, W.HEIGHT)
			if spot and math.abs(spot.Y - home.Y) <= V.CLIMB and openSpot(spot) then
				if clearPath(spot) then
					table.insert(spots, spot)
				end
			end
		end
	end
	return spots
end

-- 街の見えない当たり（TownSolidify）ができるまで待つ（ふつうは焼いてあるのですぐ。焼いていないときは約 40 秒）
-- Codex A1 P2: 待ちきれなくても、当たりがそろう前には置かない（建物の中に置かないため）。90 秒ごとに warn する。
-- Codex A4 P2: COLLIDER_WAIT 秒すぎたら置かずに終わる（false・CrowdState = "failedColliders"）
local COLLIDER_WAIT = 600
local function waitTownColliders(): boolean
	local t0 = os.clock()
	local warned = 0
	while true do
		local world = Workspace:FindFirstChild("SmashWorld")
		local town = world and world:FindFirstChild("FukuokaTown")
		if town and town:GetAttribute("CollideSeconds") ~= nil then
			return true
		end
		if os.clock() - t0 >= COLLIDER_WAIT then
			warn("[TownMinisService] 街の当たりができないので、小さい神さまを置かない")
			return false
		end
		if os.clock() - t0 >= 90 * (warned + 1) then
			warned += 1
			Workspace:SetAttribute("CrowdState", "waitingColliders") -- 90 秒すぎても当たりができない（ふつうの待ち "waiting" と分ける）
			warn("[TownMinisService] 街の当たりができるのを待っている（まだ置かない）")
		end
		task.wait(1)
	end
end

-- GODS-UNIQUE-002: 小さい神さまの見た目の表。名簿が ON のときは名簿の 116 柱（今の 10 体＋Blender の 106 柱）を
-- まぜて 1 周ずつ使う（500 体なら 1 柱 4〜5 体・同じ神さまばかりにならない）。OFF のときは前と同じ今の 10 体
local function miniKinds(): { string }
	local kinds = {}
	if ROSTER_ON then
		local meshy = {}
		for _, def in ipairs(Config.TOWN_GODS.GODS) do
			meshy[def.id] = true
		end
		local bodies = (GodBodies :: any).bodies or {}
		for _, row in ipairs((GodRoster :: any).gods or {}) do
			if (row.body == "meshy" and meshy[row.id]) or (row.body == "kit" and bodies[row.id]) then
				table.insert(kinds, row.id)
			end
		end
		-- 名簿のならびのままだと、近くのむれが同じ宗教の神さまばかりになるので、決まった種でまぜる
		local mix = Random.new(W.SEED + 1)
		for i = #kinds, 2, -1 do
			local j = mix:NextInteger(1, i)
			kinds[i], kinds[j] = kinds[j], kinds[i]
		end
	else
		for _, def in ipairs(Config.TOWN_GODS.GODS) do
			table.insert(kinds, def.id)
		end
	end
	return kinds
end

-- GODS-UNIQUE-002: Blender の体の見本（TownGodLooks）は近くに子がいる時だけ置かれる。子のまわりの小さい神さま
-- （仲間ぜんぶと、仲間でない近い順に LOOK.FULL.pc 体）の見た目を、TownGodsService に「置いておいて」とたのむ（2 秒ごと）
local function wantLooksLoop()
	if not (ROSTER_ON and TownGodsService.wantLooks) then
		return
	end
	local reach = W.LOOK and W.LOOK.VIEW or 1500
	local take = (W.LOOK and W.LOOK.FULL and W.LOOK.FULL.pc) or 36
	while true do
		task.wait(2)
		local t = now()
		local ids, seen = {}, {}
		for _, player in ipairs(Players:GetPlayers()) do
			local root = rootOf(player)
			if root then
				local near = {}
				for _, m in ipairs(minis) do
					if m.owner == player then
						-- Codex A1 P2: 仲間は子のすぐそばにいて、画面ではどれが形になるか分からないので、仲間の種類はぜんぶたのむ（多くて 116 柱）
						local k = m.node:GetAttribute("K")
						if typeof(k) == "string" and not seen[k] then
							seen[k] = true
							table.insert(ids, k)
						end
					elseif m.owner == nil then
						local d = flat(whereNow(m, t) - root.Position).Magnitude
						if d < reach then
							table.insert(near, { d = d, k = m.node:GetAttribute("K") })
						end
					end
				end
				table.sort(near, function(a, b)
					return a.d < b.d
				end)
				for i = 1, math.min(take, #near) do
					local k = near[i].k
					if typeof(k) == "string" and not seen[k] then
						seen[k] = true
						table.insert(ids, k)
					end
				end
			end
		end
		if #ids > 0 then
			TownGodsService.wantLooks(ids)
		end
	end
end

-- むれで置く。立てる所（TownGiantService.standable＝平らな陸・建物や水や街の外でない）のうち、空が見える所（openSpot）だけ。何コマかに分ける
local function scatter(): string
	refreshOpenIgnore()
	local x0 = Workspace:GetAttribute("TownMinX")
	local x1 = Workspace:GetAttribute("TownMaxX")
	local z0 = Workspace:GetAttribute("TownMinZ")
	local z1 = Workspace:GetAttribute("TownMaxZ")
	local door = FukuokaTown.toWorld(0, 0)
	if type(x0) ~= "number" or type(x1) ~= "number" or type(z0) ~= "number" or type(z1) ~= "number" or not door then
		warn("[TownMinisService] 街の広さが分からないので、小さい神さまを置けない")
		return "noTown"
	end
	local kinds = miniKinds()
	if #kinds == 0 then
		return "noTown"
	end
	local rng = Random.new(W.SEED)
	local made, groups, tries, work, nearTries = 0, 0, 0, 0, 0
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
		-- 扉の近くは NEAR_GROUPS むれまで。ためす回数も NEAR_GROUPS × 8 回まで（Codex A4 P2: 近くで回数を使い切らない）
		if groups < W.NEAR_GROUPS and nearTries < W.NEAR_GROUPS * 8 then
			nearTries += 1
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
			-- Codex A4 P2: 残りが GROUP[1] より少なくならないように大きさを決める（最後のむれも 8 体から）
			local left = W.COUNT - made
			local want = math.min(rng:NextInteger(W.GROUP[1], W.GROUP[2]), left)
			if left - want > 0 and left - want < W.GROUP[1] then
				want = if left <= W.GROUP[2] then left else left - W.GROUP[1]
			end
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
					-- となりとの間は、このむれの中と、もう置いたむれの両方で見る（Codex A2 P2: むれどうしが重なっていた）
					for _, q in ipairs(placed) do
						if flat(q - p).Magnitude < W.GAP then
							clear = false
							break
						end
					end
					if clear then
						for _, m in ipairs(minis) do
							if flat(m.home - p).Magnitude < W.GAP then
								clear = false
								break
							end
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
			-- むれは GROUP[1] 体から（Codex A2〜A4 P2）。置いたあとの残りが 1〜7 体になるなら、残りが GROUP[1] 体になるまで へらす
			local rem = left - #placed
			if rem > 0 and rem < W.GROUP[1] then
				for _ = 1, W.GROUP[1] - rem do
					table.remove(placed)
				end
			end
			if #placed >= math.min(W.GROUP[1], left) then
				groups += 1
				for _, spot in ipairs(placed) do
					made += 1
					rest()
					-- 前と同じ順に乱数を使う（歩き先 → 種類。Codex A1 P2: 順がちがうと名簿 OFF でも歩き先と種類がずれた）
					local spots = wanderSpots(spot, rng, door)
					local pick = rng:NextInteger(1, #kinds)
					addMini(made, spots, if ROSTER_ON then kinds[(made - 1) % #kinds + 1] else kinds[pick])
				end
			end
		end
	end
	Workspace:SetAttribute("CrowdTotal", made)
	if made < W.COUNT then
		warn(string.format("[TownMinisService] 小さい神さまは %d 体だけ置けた（ねらいは %d 体）", made, W.COUNT))
		return "partial"
	end
	return "done"
end

-- ---- 仲間になる・帰る ---------------------------------------------------------------------------------------
-- 仲間が相手のまわりへ着く時刻（子から相手までの道のり + 相手のまわりのならびの広がり ÷ 走る速さ）。
-- Codex A2 P2: 相手が MOVED より動いたら、着く時刻を見つもり直す
local MOVED = 120
local function setFoe(player, o, id: string?, dist: number?, foePos: Vector3?)
	local t = now()
	if o.foe == id then
		if id and foePos and o.foePos and flat(foePos - o.foePos).Magnitude > MOVED then
			o.foePos = foePos
			o.engageAt = math.max(o.engageAt, t + math.min(MOVED / W.FIGHT.CHARGE_SPEED, W.FIGHT.ARRIVE_MAX))
		end
		return
	end
	o.foe, o.foePos = id, foePos
	player:SetAttribute("CrowdFoe", id)
	if id then
		-- いちばん遠い仲間: 子のうしろのならび（RING0 + うずまき）から、相手の向こうがわのならび（体のはば + うずまき）まで（Codex A3 P2）
		local spread = W.LOOK.SPACING * math.sqrt(math.max(o.count, 1))
		local far = (dist or 0) + 2 * spread + 2 * W.LOOK.RING0 * 13
		o.engageAt = t + math.clamp(far / W.FIGHT.CHARGE_SPEED, 0.3, W.FIGHT.ARRIVE_MAX)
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

-- Codex A1〜A3 P2: 技を受け付けた時の体（SmashCombatService の onSwing の 3 つ目）が、当たりの時の体とちがえば仲間にしない。
-- 1 発ごとに渡されるので、あとの技に上書きされない。仲間にできる技は「街の中で受け付けたどの技も」（モンコンなし・1 倍のジャブでもよい決まり）
-- 子の技が、だれの仲間でもない小さい神さまに当たったら、その子の仲間にする（1 発で、とどく所の全員）
local function onSwing(attacker, technique, body, acceptedAt: Vector3?)
	local reachBase = C.REACH[technique]
	if #minis == 0 or reachBase == nil then
		return
	end
	local hrp = rootOf(attacker)
	local char = attacker.Character
	if not hrp or not char or not Arena.inTown(hrp.Position) then
		return
	end
	if body ~= char or attacker:GetAttribute("BodySizing") == true then
		return -- 受け付けた後に体が入れかわった・大きさが変わっている最中
	end
	-- Codex A4 P2: 技を受け付けた時にも街の中だったこと（街の外で出した技が、街に入ってから当たっても仲間にしない）。
	-- モンコン（13 倍の権利）は見ない: 仲間にできる技は「街の中で受け付けたどの技も」の決まり（1 倍のジャブでもよい）
	if not acceptedAt or not Arena.inTown(acceptedAt) then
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
	local joined, lastAt = 0, t
	wallParams.FilterDescendantsInstances = { char, Workspace:FindFirstChild("TownGiants") :: Instance }
	for _, m in ipairs(minis) do
		if m.owner == nil then
			local at = whereNow(m, t) -- GODS-CROWD-002: 歩き回っている今の場所で見る（クライアントの見た目と同じ式）
			local d = flat(at - here)
			local dist = d.Magnitude
			-- Codex A1 P2: かべ（当たりのある物）の向こうの子は仲間にしない（胸の高さから、小さい神さまの体のまん中へ）
			local seen = dist <= reach
				and math.abs(at.Y - feet) <= band
				and (dist <= close or look:Dot(d / dist) >= C.CONE_DOT)
			if seen then
				local eye = Vector3.new(here.X, feet + math.min(3 * scale, 20), here.Z)
				local body = at + Vector3.new(0, W.HEIGHT * 0.5, 0)
				seen = Workspace:Raycast(eye, body - eye, wallParams) == nil
			end
			if seen then
				lastAt = math.max(lastAt, arriveAt(t, at, here, formation(scale, count + joined + 1)))
				if o and o.foe and o.foePos then
					-- Codex A4 P2: 戦っている最中に入った組は、子のうしろでなく相手のまわりへ走るので、相手までの道で見つもる
					local far = flat(o.foePos - at).Magnitude + 2 * W.LOOK.SPACING * math.sqrt(count + joined + 1)
					lastAt = math.max(lastAt, t + DOWN_TIME + math.clamp(far / W.FIGHT.CHARGE_SPEED, 0.3, W.FIGHT.ARRIVE_MAX))
				end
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
		o = { count = 0, awayFor = 0, foe = nil, engageAt = 0, told = false, coming = {} }
		owned[attacker] = o
	end
	o.count = count + joined
	table.insert(o.coming, { n = joined, at = lastAt })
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
		local id, dist, pos = nil, nil, nil
		-- 戦うのは、街のモンコンを着けた子の仲間だけ（ひと休み・もどった直後・ほかの勝負・はじめての体験の間は戦わない）
		local can = F.ENABLED
			and StreetFightService.isActive(player)
			and not StreetFightService.isProtected(player)
			and not SmashCombatService.inTownPair(player)
			and player:GetAttribute("GiantTry") ~= true
			and player:GetAttribute("BodySizing") ~= true -- Codex A1 P2: 大きさが変わっている最中は、相手を放して、変わり終えてから えらび直す
		if can then
			local char = player.Character
			local scale = if char then math.max(char:GetScale(), 1) else 1
			local range = if scale > 1.5 then F.RANGE_BIG else F.RANGE_SMALL
			local foeId, foePos, foeDist = TownGiantService.crowdFoe(player, hrp, range, o.foe, range * F.KEEP)
			id, dist, pos = foeId, foeDist, foePos
		end
		setFoe(player, o, id, dist, pos)
		-- 着いてからの時間の分だけへらす（Codex A2〜A4 P2）。上限は 1 秒に MAX を、着く時刻で区切った間ごとに
		local damage = if id then crowdDamage(o, t, dt, F.EACH, F.MAX) else 0
		if id and damage > 0 then
			TownGiantService.crowdHit(player, hrp, id, damage)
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
		o = { count = 0, awayFor = 0, foe = nil, engageAt = 0, told = true, coming = {} }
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
		Workspace:SetAttribute("CrowdState", "waiting") -- QA-013 はこの属性が "done" になるのを待つ（Codex A2 P2）
		if not waitTownColliders() then
			Workspace:SetAttribute("CrowdState", "failedColliders")
			return
		end
		task.wait(5)
		Workspace:SetAttribute("CrowdState", "placing")
		local t1 = os.clock()
		local result = scatter()
		Workspace:SetAttribute("CrowdPlaceSeconds", math.floor((os.clock() - t1) * 10) / 10)
		Workspace:SetAttribute("CrowdStartSeconds", math.floor((os.clock() - t0) * 10) / 10) -- Codex A5 P3: 待ちもふくめた、置き終わるまでの秒
		-- "done" = COUNT 体ぜんぶ・"partial" = 足りない（warn あり）・"noTown" = 街の広さが分からない
		Workspace:SetAttribute("CrowdState", result)
		wantLooksLoop()
	end)
end

return TownMinisService
