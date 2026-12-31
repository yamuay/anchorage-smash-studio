-- GODS-CROWD-001: 街の小さい神さま 500 体の見た目（Config.GODS_CROWD の説明を見る）。決めるのはサーバー（server/TownMinisService）。
-- サーバーが送るのは「家の場所 P・見た目 K・だれの仲間か O・変わった時刻 T」（Workspace.TownMinis の属性）と、子に付く属性
-- CrowdCount（仲間の数）・CrowdFoe（仲間が向かう相手＝Workspace.TownGiants の子の名前）だけ。
-- ここで作るもの（自分の画面だけ・物理なし・サーバーへは何も送らない）:
--   ・近い順に FULL 体は神さまの形（ReplicatedStorage.TownGodLooks の見本を小さく写す）、SHOW 体までは光の玉、その先はかかない。
--   ・仲間は、その子のまわりにうずまきの形でならんで ついて来る。相手がいれば相手のまわりへ走って、はねて戦う。
--     GODS-CROWD-003（LOOK.ROAM）: 1 体ずつ子のまわりを ぶらぶら歩き、相手へは ばらばらに走り出して ゆれながら走り、
--     着いたら相手のまわりを回って前後し、ときどき とびかかる（見た目だけ。サーバーの HP をへらす時刻は変えない）。
--   ・だれの仲間でもない子は、家と歩き先の間を歩き回る（GODS-CROWD-002・shared/MiniWander＝サーバーと同じ式）。
--   ・技が当たって仲間になった時は、押されて あお向けにたおれ、ぴょんと起き上がって 1 回転してから走って来る（GODS-CROWD-002）。
--   ・左上に「仲間 ○体」の 1 行（ラッシュの札・ランクの札の下）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local MiniWander = require(Shared.MiniWander)

local UI = require(script.Parent.UI)
local GodShadow = require(script.Parent.GodShadow)
local MotionClips = require(script.Parent.MotionClips) -- MOTION-BIO-001: プレイヤーと同じ動きのデータ

local W = Config.GODS_CROWD
local L = W and W.LOOK
local DOWN = L and L.DOWN
local DOWN_TIME = if DOWN then DOWN.FALL + DOWN.LIE + DOWN.UP else 0
local GB = Config.TOWN_GIANTS and Config.TOWN_GIANTS.BODY
-- GODS-CROWD-003: 仲間が 1 体ずつ ばらばらに動く（ENABLED = false で前と同じ）
local ROAM = if L and type(L.ROAM) == "table" and L.ROAM.ENABLED == true then L.ROAM else nil
-- GODS-SHADOW-001: だれの仲間でもない子は、歩きながらシャドー・たまにとなりの子とスパー（見た目だけ。ENABLED = false で前と同じ）
local SH = if type(Config.GODS_SHADOW) == "table" and Config.GODS_SHADOW.ENABLED == true then Config.GODS_SHADOW else nil
local SHM = SH and SH.MINI
local SPM = if SHM and SHM.SPAR.ENABLED == true then SHM.SPAR else nil
-- GODS-SHADOW-002: 仲間の子も歩く形とシャドー（ALLY.ENABLED = false で GODS-SHADOW-001 と同じ＝仲間はふつうの形）
local SHA = if SHM and type(SHM.ALLY) == "table" and SHM.ALLY.ENABLED == true then SHM.ALLY else nil

local TownMinis = {}

local GOLDEN = 2.399963 -- うずまきの角（ラジアン）
local RESELECT = 0.4 -- かく子をえらび直す間かく（秒）
local BALL_COLORS = {
	Color3.fromRGB(255, 214, 90), Color3.fromRGB(120, 220, 255), Color3.fromRGB(255, 150, 190), Color3.fromRGB(160, 240, 150),
	Color3.fromRGB(255, 170, 90), Color3.fromRGB(190, 170, 255), Color3.fromRGB(255, 255, 255), Color3.fromRGB(110, 240, 220),
	Color3.fromRGB(255, 120, 120), Color3.fromRGB(230, 230, 120),
}

local recs = {} -- [node] = rec
local list = {} -- { rec }
local shown = {} -- { rec }（今 かいている子）
local slots = {} -- [userId] = 次の番号（仲間になった順のならび）
local kindColor = {} -- [kind] = Color3
local kindCount = 0
local protos = {} -- [kind] = { model, offset }
local fullPool = {} -- [kind] = { { model, root, offset } }
local fullPooled = 0 -- 置き場の形の合計（Codex A4 P2: 種類ごとの上限だけでなく、合計にも上限）
local ballPool = {} -- { Part }
local looksFolder: Folder? = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
local rayNext = 1
local fullMax, showMax = 14, 110
local hud, hudLabel, hudScale = nil, nil, nil
local hudCount = -1
local pairUp: (number) -> () -- GODS-SHADOW-001（下で作る）
local lastFoe = {} -- [userId] = { id, untilT, pos, r }（GODS-CROWD-003: 相手の知らせ・相手の場所が一瞬消えても、すぐには もどらない）

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function colorOf(kind: string): Color3
	local c = kindColor[kind]
	if not c then
		kindCount += 1
		c = BALL_COLORS[(kindCount - 1) % #BALL_COLORS + 1]
		kindColor[kind] = c
	end
	return c
end

-- ---- 体（神さまの形・光の玉） --------------------------------------------------------------------------------
local function protoOf(kind: string)
	local p = protos[kind]
	if p then
		return p
	end
	local store = ReplicatedStorage:FindFirstChild("TownGodLooks")
	local tpl = store and store:FindFirstChild(kind)
	if not (tpl and tpl:IsA("Model")) then
		return nil
	end
	local want = tpl:GetAttribute("Parts")
	local n = 0
	for _, d in ipairs(tpl:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	if not (typeof(want) == "number" and n >= want) then
		return nil -- 部品がぜんぶとどいてから
	end
	local model = tpl:Clone()
	local root = model:FindFirstChild("HumanoidRootPart")
	local _, box = model:GetBoundingBox()
	if not (root and root:IsA("BasePart")) or box.Y < 0.5 then
		model:Destroy()
		return nil
	end
	model.Name = "MiniGod"
	model.PrimaryPart = root
	model:ScaleTo(W.HEIGHT / box.Y)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = d == root -- 根だけ止めて、ほかは関節でついてくる（TownGiants の神さまと同じ）
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			d.Massless = true
			d.CastShadow = false
		end
	end
	local cf, scaled = model:GetBoundingBox()
	p = { model = model, offset = root.Position.Y - (cf.Position.Y - scaled.Y / 2) }
	protos[kind] = p
	return p
end

local function takeFull(kind: string)
	local pool = fullPool[kind]
	if pool and #pool > 0 then
		fullPooled -= 1
		return table.remove(pool)
	end
	local p = protoOf(kind)
	if not p then
		return nil
	end
	local model = p.model:Clone()
	return { model = model, root = model.PrimaryPart, offset = p.offset, joints = if SH then GodShadow.jointsOf(model) else nil, posed = false }
end

local function takeBall(kind: string): Part
	local part = table.remove(ballPool)
	if not part then
		part = Instance.new("Part")
		part.Name = "MiniLight"
		part.Shape = Enum.PartType.Ball
		part.Material = Enum.Material.Neon
		part.Size = Vector3.one * L.BALL
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		part.CastShadow = false
	end
	part.Color = colorOf(kind)
	return part
end

local function drop(rec)
	-- GODS-SHADOW-001: かかなくなった子は、スパーと近づきのずれをすてる（相手の組みもほどく・Codex A2 P2）
	local sp = rec.spar
	if sp and sp.other.spar and sp.other.spar.other == rec then
		sp.other.spar = nil
	end
	rec.spar, rec.sparOff = nil, nil
	-- 使い回しの置き場は、かく上限（FULL・SHOW）の分までだけ持つ（Codex A2/A3 P2: 地区を回ると種類ごとに たまりつづけた）
	if rec.rep == "full" then
		local pool = fullPool[rec.kind] or {}
		fullPool[rec.kind] = pool
		if #pool < math.max(2, math.ceil(fullMax / 4)) and fullPooled < math.max(4, math.ceil(fullMax / 2)) then
			rec.body.model.Parent = nil
			table.insert(pool, rec.body)
			fullPooled += 1
		else
			rec.body.model:Destroy()
		end
	elseif rec.rep == "ball" then
		if #ballPool < showMax then
			rec.body.Parent = nil
			table.insert(ballPool, rec.body)
		else
			rec.body:Destroy()
		end
	end
	rec.rep, rec.body = nil, nil
end

local function give(rec, want: string)
	if rec.rep == want then
		return
	end
	if want == "full" then
		local body = takeFull(rec.kind)
		if not body then
			want = "ball" -- 見本がまだとどいていない
			if rec.rep == "ball" then
				return
			end
		else
			drop(rec)
			rec.rep, rec.body = "full", body
			body.model.Parent = looksFolder
			return
		end
	end
	drop(rec)
	rec.rep, rec.body = "ball", takeBall(rec.kind)
	rec.body.Parent = looksFolder
end

-- ---- サーバーの属性 -----------------------------------------------------------------------------------------
local function readOwner(rec)
	local o = rec.node:GetAttribute("O")
	local owner = if typeof(o) == "number" then o else nil
	if owner == rec.owner then
		return
	end
	rec.owner = owner
	rec.spar, rec.sparOff = nil, nil -- GODS-SHADOW-001: 仲間になった・帰った時は、スパーと近づきのずれをすてる（Codex A1 P2）
	local t = rec.node:GetAttribute("T")
	if owner then
		local n = (slots[owner] or 0) + 1
		slots[owner] = n
		rec.slot = n
		rec.joinT = if typeof(t) == "number" then t else 0
		rec.offA, rec.nextT, rec.foe, rec.arrived = nil, 0, nil, false -- GODS-CROWD-003: 行き先は新しい子のまわりで えらび直す
		-- たおれる所（技が当たった時に歩いていた所）と、押される向き（子からはなれる向き）
		local at = MiniWander.at(rec.spots, rec.index, rec.joinT, W.WANDER)
		rec.downAt = at
		rec.pos, rec.y = at, at.Y
		rec.gy = at.Y
		local player = Players:GetPlayerByUserId(owner)
		local hrp = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local away = if hrp and hrp:IsA("BasePart") then flat(at - hrp.Position) else Vector3.zero
		rec.downDir = if away.Magnitude > 0.01 then away.Unit else Vector3.zAxis
	else
		rec.pos = rec.home -- もとの所へ帰る
		rec.y = rec.home.Y
		rec.joinT = 0
	end
end

local function add(node: Instance)
	if not node:IsA("Configuration") or recs[node] then
		return
	end
	task.spawn(function()
		local tries = 0
		while node.Parent and (node:GetAttribute("P") == nil or node:GetAttribute("K") == nil) and tries < 50 do
			tries += 1
			task.wait(0.1)
		end
		local home, kind = node:GetAttribute("P"), node:GetAttribute("K")
		if not node.Parent or recs[node] or typeof(home) ~= "Vector3" or typeof(kind) ~= "string" then
			return
		end
		local index = tonumber(string.match(node.Name, "%d+")) or 0
		local spots = { home }
		for i = 1, 8 do
			local wp = node:GetAttribute("W" .. i)
			if typeof(wp) ~= "Vector3" then
				break
			end
			table.insert(spots, wp)
		end
		local rec = {
			node = node, home = home, kind = kind, owner = nil, slot = 0, joinT = 0, index = index, spots = spots,
			downAt = home, downDir = Vector3.zAxis,
			pos = home, y = home.Y, gy = nil, phase = (index * 0.618) % 1 * 2 * math.pi, yaw = index * 1.7, yaw0 = index * 1.7,
			rep = nil, body = nil, dist = math.huge, arrived = false,
		}
		if ROAM then
			-- GODS-CROWD-003: 1 体ずつの数（番号から決まる。どの子の画面でも同じ子は同じくせで動く）
			local rng = Random.new(index * 7919 + 17)
			local function pick(r): number
				return rng:NextNumber(r[1], r[2])
			end
			rec.rng = rng
			rec.speedK = pick(ROAM.SPEED)
			rec.delay = pick(ROAM.DELAY)
			rec.orbit = pick(ROAM.ORBIT) * (if rng:NextNumber() < 0.5 then -1 else 1)
			rec.leapP = pick(ROAM.LEAP)
			rec.wobF = rng:NextNumber(1.6, 3.2)
			rec.wobA = rng:NextNumber(0.5, 1)
			rec.dartF = rng:NextNumber(1.2, 2.6)
			rec.hopF = rng:NextNumber(8, 12)
			rec.offA = nil -- 行き先: うずまきからの角（大きさは毎コマ今の子の大きさで出す・Codex A1 P3）
			rec.offK = 1
			rec.offJ = 0
			rec.nextT = 0
			rec.foe = nil
			rec.goT = 0
			rec.foeT = 0 -- 相手が決まった時刻
			rec.due = nil -- ふつうの仲間が着くころ（この時までに着くよう、おくれた子は速く走る・Codex A1 P2）
			rec.arriveT = 0 -- はじめて着いた時刻（回る角はここから数える・Codex A1 P2）
		end
		recs[node] = rec
		table.insert(list, rec)
		readOwner(rec)
		node:GetAttributeChangedSignal("O"):Connect(function()
			readOwner(rec)
		end)
	end)
end

local function remove(node: Instance)
	local rec = recs[node]
	if not rec then
		return
	end
	recs[node] = nil
	drop(rec)
	local i = table.find(list, rec)
	if i then
		table.remove(list, i)
	end
end

-- ---- GODS-SHADOW-001: スパーの 2 体をえらぶ（かいている神さまの形の子だけ・2 体とも止まっていて RANGE の中）
local function stopped(rec, now: number): boolean
	if rec.owner ~= nil or rec.rep ~= "full" or rec.dist > SHM.ANIM_DIST then
		return false
	end
	local _, walk = MiniWander.at(rec.spots, rec.index, now, W.WANDER)
	return walk == nil
end

pairUp = function(now: number)
	local cand = {}
	for _, rec in ipairs(shown) do
		if stopped(rec, now) then
			cand[rec] = true
		end
	end
	-- 今のスパーは、2 体とも止まっている間だけ続ける
	for _, rec in ipairs(shown) do
		local sp = rec.spar
		if sp and not (cand[rec] and cand[sp.other] and sp.other.spar and sp.other.spar.other == rec) then
			rec.spar = nil
		end
	end
	local w = math.floor(now / SPM.PERIOD)
	for _, a in ipairs(shown) do
		if cand[a] and not a.spar then
			local best, bestD = nil, SPM.RANGE
			for _, b in ipairs(shown) do
				if b ~= a and cand[b] and not b.spar then
					local d = flat(b.pos - a.pos).Magnitude
					if d < bestD then
						best, bestD = b, d
					end
				end
			end
			if best then
				local lo, hi = math.min(a.index, best.index), math.max(a.index, best.index)
				if ((lo * 7919 + hi * 104729 + w * 31) % 100) / 100 < SPM.CHANCE then
					local pair = (lo * 31 + hi) % 9973
					a.spar = { other = best, t0 = now, first = a.index == lo, pair = pair }
					best.spar = { other = a, t0 = now, first = best.index == lo, pair = pair }
				end
			end
		end
	end
end

-- ---- かく子をえらぶ（近い順） --------------------------------------------------------------------------------
local function reselect(focus: Vector3)
	local phone = UI.phone()
	fullMax = if phone then L.FULL.phone else L.FULL.pc
	showMax = if phone then L.SHOW.phone else L.SHOW.pc
	local ignore = { looksFolder }
	local live = {} -- [userId] = その子（体がある）までの距離
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
			local hrp = p.Character:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then
				live[p.UserId] = flat(hrp.Position - focus).Magnitude
			end
		end
	end
	local giantLooks = Workspace:FindFirstChild("TownGiantLooks")
	if giantLooks then
		table.insert(ignore, giantLooks)
	end
	rayParams.FilterDescendantsInstances = ignore
	-- 仲間が 1 体もいなくなった子の番号は、1 からやり直す
	local has = {}
	local near = {}
	for _, rec in ipairs(list) do
		if rec.owner then
			has[rec.owner] = true
		end
		-- 仲間は「その子までの距離 + ならびの番号」で近さを決める（まだ走って来ていない仲間も、近い子の仲間なら かく）
		local d
		if rec.owner then
			local od = live[rec.owner]
			d = if od then od + math.sqrt(rec.slot) * L.SPACING else math.huge
		else
			rec.pos = (MiniWander.at(rec.spots, rec.index, Workspace:GetServerTimeNow(), W.WANDER)) -- 歩き回っている今の場所
			d = flat(rec.pos - focus).Magnitude
		end
		rec.dist = d
		if d <= L.VIEW then
			table.insert(near, rec)
		elseif rec.rep then
			drop(rec)
		end
	end
	for id in pairs(slots) do
		if not has[id] then
			slots[id] = nil
		end
	end
	for id in pairs(lastFoe) do
		if not has[id] then
			lastFoe[id] = nil
		end
	end
	table.sort(near, function(a, b)
		return a.dist < b.dist
	end)
	table.clear(shown)
	for i, rec in ipairs(near) do
		if i <= showMax then
			give(rec, if i <= fullMax then "full" else "ball")
			table.insert(shown, rec)
		elseif rec.rep then
			drop(rec)
		end
	end
	if SPM then
		pairUp(Workspace:GetServerTimeNow())
	end
end

-- ---- 毎コマ -----------------------------------------------------------------------------------------------
local ballParts, ballCFs = {}, {}

local function update(dt: number, now: number)
	local giants = Workspace:FindFirstChild("TownGiants")
	local owners = {} -- [userId] = { pos, feet, scale, speed, look, foePos, foeR } または false
	table.clear(ballParts)
	table.clear(ballCFs)
	local rays = 0
	local count = #shown
	for i, rec in ipairs(shown) do
		local pos, y = rec.pos, rec.y
		local hop, yaw, spin, tilt = 0, rec.yaw, 0, 0
		local shadowPose = nil -- GODS-SHADOW-001
		local downPose = nil -- MOTION-BIO-001: たおれて起き上がる間の形
		local down = now - rec.joinT
		if rec.owner and down >= 0 and down < DOWN_TIME then
			-- GODS-CROWD-002: たおれて起き上がる（子からはなれる向きに押されて あお向け → ねる → ぴょんと起きて 1 回転）
			local back = rec.downDir
			yaw = math.atan2(back.X, back.Z) -- 子の方を向いたまま、うしろ（+Z）へたおれる（X まわりに + でせなかがわへ）
			if down < DOWN.FALL then
				local u = down / DOWN.FALL
				pos = rec.downAt + back * DOWN.BACK * (1 - (1 - u) * (1 - u))
				tilt = math.pi / 2 * u * u
				downPose = MotionClips.sample("flyBack", down) -- 胴が先に折れ、手足がおくれてつく
				hop = 4 * u * (1 - u) * 3
			elseif down < DOWN.FALL + DOWN.LIE then
				local u = (down - DOWN.FALL) / DOWN.LIE
				pos = rec.downAt + back * DOWN.BACK
				tilt = math.pi / 2 + math.sin(u * math.pi * 3) * 0.08 * (1 - u) -- たおれて少しゆれる
				downPose = GodShadow.chain(MotionClips.sample("flyBack", DOWN.FALL), MotionClips.sample("lie", 0), math.min(1, (down - DOWN.FALL) / 0.18))
			else
				local u = (down - DOWN.FALL - DOWN.LIE) / DOWN.UP
				pos = rec.downAt + back * DOWN.BACK
				tilt = math.pi / 2 * math.max(0, 1 - u * 2.5) -- すぐ立ち上がって
				hop = 4 * u * (1 - u) * L.KICK_UP -- ぴょんと はねて
				spin = u * 2 * math.pi -- 1 回転
				-- 丸まってはね起き → ひざで受けて着地 → ガード
				if u < 0.6 then
					downPose = GodShadow.chain(MotionClips.sample("lie", 0), MotionClips.sample("flyTuck", 0.24), u / 0.35)
				else
					downPose = GodShadow.chain(MotionClips.sample("flyTuck", 0.24), MotionClips.sample("land", MotionClips.length("land") * (u - 0.6) / 0.4), (u - 0.6) / 0.25)
				end
			end
			y = rec.downAt.Y
			if SHA and rec.rep == "full" and rec.dist <= SHM.ANIM_DIST then
				shadowPose = downPose
			end
		elseif rec.owner then
			local o = owners[rec.owner]
			if o == nil then
				o = false
				local player = Players:GetPlayerByUserId(rec.owner)
				local char = player and player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if player and char and hrp and hrp:IsA("BasePart") then
					local scale = math.max(char:GetScale(), 1)
					o = {
						pos = hrp.Position, feet = hrp.Position.Y - 3 * scale, scale = scale,
						speed = flat(hrp.AssemblyLinearVelocity).Magnitude, look = hrp.CFrame.LookVector,
					}
					local foe = player:GetAttribute("CrowdFoe")
					local node = if giants and typeof(foe) == "string" then giants:FindFirstChild(foe) else nil
					local fp = node and node:GetAttribute("P")
					if typeof(fp) == "Vector3" then
						local size = node:GetAttribute("Size")
						o.foePos = fp
						o.foeId = foe
						o.foeR = (if GB then GB.RADIUS else 18) * (if typeof(size) == "number" then size else 1)
						if ROAM then
							-- 見えている間は、相手の名前・場所・大きさと期限を覚えておく（表は使い回す・Codex A3）
							local hold = lastFoe[rec.owner]
							if hold then
								hold[1], hold[2], hold[3], hold[4] = foe, now + ROAM.FOE_HOLD, fp, o.foeR
							else
								lastFoe[rec.owner] = { foe, now + ROAM.FOE_HOLD, fp, o.foeR }
							end
						end
					elseif ROAM then
						-- 知らせか場所が一瞬消えた: 期限の間だけ、覚えている相手のまわりにいる（Codex A2 P3）。
						-- ちがう相手の知らせが来ている時は、覚えているのを使わない
						local hold = lastFoe[rec.owner]
						if hold and now < hold[2] and (foe == nil or foe == hold[1]) then
							-- 知らせだけが消えて相手が見えるなら、相手の今の場所を使う（期限はのばさない・Codex A3 P3）
							local seen = giants and giants:FindFirstChild(hold[1])
							local sp = seen and seen:GetAttribute("P")
							if typeof(sp) == "Vector3" then
								hold[3] = sp
							end
							o.foePos, o.foeId, o.foeR = hold[3], hold[1], hold[4]
						else
							lastFoe[rec.owner] = nil
						end
					end
				end
				owners[rec.owner] = o
			end
			if o then
				local root = math.sqrt(rec.slot)
				local center, base, speed, target
				local fighting = false
				if ROAM then
					-- 相手が変わったら、1 体ずつ少しずつおくれて走り出す
					if o.foeId ~= rec.foe then
						rec.foe = o.foeId
						rec.foeT = now
						rec.goT = now + rec.delay
						rec.due = nil
						rec.arrived = false
					end
					fighting = o.foePos ~= nil and now >= rec.goT
				else
					fighting = o.foePos ~= nil
				end
				if fighting then
					center, base = o.foePos, o.foePos.Y
					local a = rec.slot * GOLDEN
					local r = o.foeR * 0.7 + L.SPACING * 0.75 * root
					speed = W.FIGHT.CHARGE_SPEED
					if ROAM then
						speed *= rec.speedK
						if rec.arrived then
							-- 着いた時から回り始め、前後のはばも 0 から少しずつ（着いた直後に行き先が大きく飛ばない）
							local since = now - rec.arriveT
							a += since * rec.orbit -- 相手のまわりを回る
							local ramp = math.min(1, since / 0.8)
							r = math.max(o.foeR * 0.55, r + math.sin(since * rec.dartF) * o.foeR * ROAM.DART * ramp) -- 前に出たり下がったり
						end
					end
					target = Vector3.new(center.X + math.cos(a) * r, 0, center.Z + math.sin(a) * r)
					if ROAM and not rec.arrived then
						-- おくれて出た子・おそい子も、ふつうの仲間（おくれ 0・速さ 1 倍）が着くころには着くように速く走る
						-- （サーバーが HP をへらし始める時刻に合わせる・ゆれの分 1.15 倍。上限は CHARGE_SPEED の 2 倍）
						local gap0 = flat(target - pos).Magnitude
						if rec.due == nil then
							-- サーバーの見つもりと同じく、上限は ARRIVE_MAX 秒
							rec.due = rec.foeT + math.min(gap0 / W.FIGHT.CHARGE_SPEED, W.FIGHT.ARRIVE_MAX)
						end
						-- 分母は のこりの時間と 1 コマの大きいほう（期限をすぎたら上限の速さのまま・Codex A3 P2）
						local need = gap0 * 1.15 / math.max(rec.due - now, dt, 1 / 120)
						speed = math.max(speed, math.min(need, W.FIGHT.CHARGE_SPEED * 2))
					end
				elseif ROAM then
					-- 子のまわりを ぶらぶら: うずまきの自分の場所のあたりに行き先をえらび、着いたら少し休んで また えらぶ
					center, base = o.pos, o.feet
					if rec.offA == nil or now >= rec.nextT then
						local rng = rec.rng
						rec.offA = rec.slot * GOLDEN + rng:NextNumber(-ROAM.TURN, ROAM.TURN)
						rec.offK = rng:NextNumber(1 - ROAM.SPREAD, 1 + ROAM.SPREAD)
						rec.offJ = rng:NextNumber(0, L.SPACING)
						rec.nextT = now + rng:NextNumber(ROAM.REST[1], ROAM.REST[2])
					end
					-- 距離は毎コマ今の子の大きさで出す（1 倍と 13 倍を切りかえても、前の大きさの所へ行かない）
					local r = L.RING0 * o.scale + L.SPACING * root * rec.offK + rec.offJ
					target = Vector3.new(center.X + math.cos(rec.offA) * r, 0, center.Z + math.sin(rec.offA) * r)
					local far = flat(target - pos).Magnitude
					if o.speed > 4 or far > L.SPACING * 4 * math.max(1, math.sqrt(o.scale)) then
						speed = math.max(L.RUN, o.speed * 1.3) * rec.speedK -- 子が動いている・はなれた: 走って追いつく
					else
						speed = ROAM.STROLL * math.sqrt(o.scale) * rec.speedK -- ぶらぶら歩く
					end
				else
					local a = rec.slot * GOLDEN
					center, base = o.pos, o.feet
					local r = L.RING0 * o.scale + L.SPACING * root
					speed = math.max(L.RUN, o.speed * 1.3)
					target = Vector3.new(center.X + math.cos(a) * r, 0, center.Z + math.sin(a) * r)
				end
				local to = target - flat(pos)
				local gap = to.Magnitude
				local move = speed * dt
				local moving = gap > 1
				local dir = if gap > 0 then to / gap else Vector3.zero
				if gap > 2500 or gap <= move then
					pos = Vector3.new(target.X, pos.Y, target.Z)
				else
					if ROAM and gap > L.SPACING then
						-- 左右にゆれながら走る（1 体ずつ ゆれの速さと大きさがちがう）
						local side = Vector3.new(-dir.Z, 0, dir.X)
						local w = math.sin(now * rec.wobF + rec.phase) * ROAM.WEAVE * rec.wobA
						dir = (dir + side * w).Unit
					end
					pos += dir * move
				end
				if fighting then
					if ROAM then
						-- 一度着いたら、回ったり前後したりで少しはなれても「着いた」のまま（はなれすぎたら走り直す）
						local was = rec.arrived
						rec.arrived = gap < L.SPACING * (if was then 5 else 2)
						if rec.arrived and not was then
							rec.arriveT = now
						elseif not rec.arrived and was then
							-- 走り直す（相手が大きく動いた）。サーバーが足す待ちは 120 studs ÷ CHARGE_SPEED 秒までなので、それまでに着くよう急ぐ（Codex A2 P2）
							rec.foeT = now
							rec.due = now + 120 / W.FIGHT.CHARGE_SPEED
						end
					else
						rec.arrived = gap < L.SPACING * 2
					end
				else
					rec.arrived = false
				end
				-- 地面の高さ（1 コマに RAYS 体ずつ順番に調べる。分からない間は、子の足もと・相手の足もとの高さ）
				if rays < L.RAYS and (i - rayNext) % count < L.RAYS then
					rays += 1
					local hit = Workspace:Raycast(Vector3.new(pos.X, base + 30, pos.Z), Vector3.new(0, -260, 0), rayParams)
					rec.gy = if hit then hit.Position.Y else nil
				end
				local gy = rec.gy or base
				y += (gy - y) * math.min(1, dt * 10)
				-- 向き: 動いている向き・相手の方・子と同じ向き（ROAM: 休んでいる間は、子の方を見たり まわりを見たりする）
				local face
				if ROAM and rec.arrived and o.foePos then
					face = flat(o.foePos - pos)
				elseif moving then
					face = if ROAM then dir else to
				elseif o.foePos then
					face = flat(o.foePos - pos)
				elseif ROAM then
					face = flat(o.pos - pos)
				else
					face = flat(o.look)
				end
				if face.Magnitude > 0.01 then
					yaw = math.atan2(-face.X, -face.Z)
				end
				if ROAM and not moving and not rec.arrived then
					yaw += math.sin(now * 0.7 + rec.phase) * 0.8
				end
				if rec.arrived then
					if ROAM then
						-- LEAP 秒ごとに とびかかる（前へかたむいて高く）。その間は小さく はねる
						local u = ((now + rec.phase) / rec.leapP) % 1
						if u < 0.28 then
							local k = math.sin(u / 0.28 * math.pi)
							hop = k * L.HOP_FIGHT * ROAM.LEAP_UP
							tilt = -0.5 * k
						else
							hop = math.abs(math.sin(now * rec.hopF + rec.phase)) * L.HOP_FIGHT * 0.6
						end
					else
						hop = math.abs(math.sin(now * 9 + rec.phase)) * L.HOP_FIGHT
					end
				elseif moving then
					hop = math.abs(math.sin(now * (if ROAM then rec.hopF else 11) + rec.phase)) * L.HOP
				else
					hop = math.abs(math.sin(now * 3 + rec.phase)) * 0.5
				end
				-- GODS-SHADOW-002（オーナー 2026-12-27「小さい神々は徘徊するときに歩くエモートがありません。小さい神々も大きい神々と
				-- 同じように歩いて、シャドウボクシングするようにしてください」）: 仲間も、歩く・走る間は足を前後にふって歩き、
				-- 子のまわりで ぶらぶらする間はパンチを打ちながら歩き、止まるとステップしてシャドー。相手に着いたら、パンチ・キックを打ちこむ
				if SHA and rec.rep == "full" and rec.dist <= SHM.ANIM_DIST then
					-- 歩く・走るは、このコマで実際に動いた量から決める（目的地にすぐ追いつくと、のこりの差は 1 studs より小さく、
					-- 前は「止まっている」と読んで、形を止めたまま すべって動いた。PC の確認と Codex A1 P2）
					local stepD = flat(pos - rec.pos).Magnitude
					local v = if stepD > 200 or dt <= 0 then 0 else stepD / dt -- ワープ・走り直しの一とびは数えない
					rec.vSm = (rec.vSm or 0) + (v - (rec.vSm or 0)) * math.min(1, dt * 8)
					local pose
					if rec.arrived and fighting then
						-- 相手に着いた子は、回る・前後に動いても打ちこみを先にする（Codex A1 P2）
						pose = GodShadow.shadow(rec.index, now, SHM.BEAT * SHA.FIGHT_BEAT, false, 0, true)
					elseif rec.vSm > SHA.WALK then
						-- 向きも動いた向きへ（前は「止まっている」と読んで子の方を向いたまま横へすべった）
						local d = flat(pos - rec.pos)
						if d.Magnitude > 0.05 and d.Magnitude < 200 then
							yaw = math.atan2(-d.X, -d.Z)
						end
						-- 足の速さは動いた量に合わせる（体の高さの 0.7 倍で半歩）
						rec.walkPh = (rec.walkPh or rec.phase) + math.min(stepD, 80 * dt) / (W.HEIGHT * 0.7) * math.pi
						if rec.vSm > SHA.RUN then
							pose = GodShadow.run(rec.walkPh) -- 走る: うでを大きく前後にふる（ひじを曲げる）
						else
							pose = GodShadow.shadow(rec.index, now, SHM.BEAT, true, SH.REST) -- 歩く: パンチを打ちながら
							GodShadow.gait(pose, rec.walkPh, 0.6, 0.7)
						end
					else
						-- 止まっている: ステップしながらシャドー
						pose = GodShadow.shadow(rec.index, now, SHM.BEAT, false, SH.REST, true)
					end
					shadowPose = pose
				end
			end
		else
			-- だれの仲間でもない: 家と歩き先の間を歩き回る（GODS-CROWD-002・サーバーと同じ式）。止まっている間は、ゆっくり向きを変えて小さくはねる
			local at, walk = MiniWander.at(rec.spots, rec.index, now, W.WANDER)
			pos, y = at, at.Y
			if walk and walk.Magnitude > 0.01 then
				rec.yaw0 = math.atan2(-walk.X, -walk.Z)
				yaw = rec.yaw0
				hop = math.abs(math.sin(now * 8 + rec.phase)) * L.HOP * 0.6
			else
				yaw = rec.yaw0 + math.sin(now * 0.4 + rec.phase) * 0.6
				hop = math.abs(math.sin(now * 2.2 + rec.phase)) * 0.8
			end
			-- GODS-SHADOW-001: 歩きながらシャドー（歩く間はパンチ・止まるとキックもまぜてステップ）。スパーの相手がいれば向き合って打ち合う
			if SHM and rec.rep == "full" and rec.dist <= SHM.ANIM_DIST then
				local want = Vector3.zero
				local sp = rec.spar
				local o = sp and sp.other
				local oat, owalk
				if o and not walk and o.owner == nil then
					oat, owalk = MiniWander.at(o.spots, o.index, now, W.WANDER)
				end
				local pose
				if o and oat and not walk and not owalk and flat(oat - at).Magnitude <= SPM.RANGE + 2 then
					local face = flat(oat - at)
					local d = face.Magnitude
					if d > 0.01 then
						yaw = math.atan2(-face.X, -face.Z)
						want = face / d * math.min(SPM.STEP, math.max(0, (d - SPM.APART) / 2)) -- 少し近づいて向き合う（見た目だけ）
					end
					pose = GodShadow.spar(now, sp.t0, sp.first, sp.pair, SHM.BEAT, rec.index)
				else
					pose = GodShadow.shadow(rec.index, now, SHM.BEAT, walk ~= nil, SH.REST)
					if walk then
						GodShadow.gait(pose, now * 8 + rec.phase, 0.6, 0.7) -- はねる速さに合わせて足を前後に
					else
						hop = 0
					end
				end
				-- スパーの近づきは、なめらかに出入りする
				rec.sparOff = (rec.sparOff or Vector3.zero):Lerp(want, math.min(1, dt * 6))
				local fwd = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
				local side = Vector3.new(-fwd.Z, 0, fwd.X)
				pos += rec.sparOff + fwd * ((pose.lunge + (pose.fwd or 0)) * W.HEIGHT) + side * ((pose.side or 0) * W.HEIGHT)
				hop += ((pose.hop or 0) - pose.drop) * W.HEIGHT
				shadowPose = pose
			else
				rec.sparOff = nil -- 動かさない間（遠い・光の玉）は、ずれを残さない
			end
		end
		rec.pos, rec.y, rec.yaw = pos, y, yaw
		if rec.rep == "full" then
			local cf
			if tilt ~= 0 or spin ~= 0 then
				-- 足もとを中心にたおす（ねている間は体の半分が地面にうまらないよう、少し上げる）・起き上がりは その場で 1 回転
				local lift = math.abs(math.sin(tilt)) * W.RADIUS * 0.6
				cf = CFrame.new(pos.X, y + hop + lift, pos.Z) * CFrame.Angles(0, yaw + spin, 0) * CFrame.Angles(tilt, 0, 0)
					* CFrame.new(0, rec.body.offset, 0)
			elseif shadowPose then
				local b = shadowPose.body
				cf = CFrame.new(pos.X, y + hop + rec.body.offset, pos.Z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(b.X, b.Y, b.Z)
			else
				cf = CFrame.new(pos.X, y + hop + rec.body.offset, pos.Z) * CFrame.Angles(0, yaw, 0)
			end
			rec.body.root.CFrame = cf
			-- GODS-SHADOW-001: 関節の形（シャドーでない時は、一度だけふつうの形へもどす）
			local joints = rec.body.joints
			if joints then
				if shadowPose then
					GodShadow.apply(joints, shadowPose)
					rec.body.posed = true
				elseif rec.body.posed then
					GodShadow.apply(joints, nil)
					rec.body.posed = false
				end
			end
		elseif rec.rep == "ball" then
			table.insert(ballParts, rec.body)
			table.insert(ballCFs, CFrame.new(pos.X, y + hop + L.BALL * 0.5 + 1, pos.Z))
		end
	end
	if count > 0 then
		rayNext = (rayNext + L.RAYS - 1) % count + 1
	end
	if #ballParts > 0 then
		Workspace:BulkMoveTo(ballParts, ballCFs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- ---- 左上の「仲間 ○体」 --------------------------------------------------------------------------------------
local function placeHud()
	if not hud then
		return
	end
	local gui = UI.gui
	local x, y, k = 10, UI.bandY(), if UI.phone() then 0.8 else 1
	for _, name in ipairs({ "RushHud", "RankHud" }) do
		local above = gui:FindFirstChild(name)
		if above and above:IsA("GuiObject") and above.Visible then
			x = above.AbsolutePosition.X - gui.AbsolutePosition.X
			y = above.AbsolutePosition.Y - gui.AbsolutePosition.Y + above.AbsoluteSize.Y + 4
			local s = above:FindFirstChildOfClass("UIScale")
			k = s and s.Scale or k
			break
		end
	end
	hud.Position = UDim2.fromOffset(x, y)
	hudScale.Scale = k
end

local function updateHud()
	local n = Players.LocalPlayer:GetAttribute("CrowdCount")
	n = if typeof(n) == "number" and n > 0 then math.floor(n) else 0
	if n == 0 then
		if hud then
			hud.Visible = false
		end
		hudCount = 0
		return
	end
	if not hud then
		hud = UI.frame(UI.gui, UDim2.fromOffset(150, 28), UDim2.fromOffset(10, UI.bandY()), UI.colors.panel, { radius = 10, transparency = 0.1 })
		hud.Name = "CrowdHud"
		hud.Active = false
		UI.stroke(hud, UI.colors.orange, 2)
		hudScale = Instance.new("UIScale")
		hudScale.Parent = hud
		hudLabel = UI.label(hud, "", UDim2.new(1, -12, 1, -4), UDim2.fromOffset(6, 2), { color = UI.colors.ink, maxSize = 18 })
		UI.onLayout(placeHud)
		-- LM-TALK-CLEAR-001: 名所・神々の説明の板が出ている間は かくす（板の名前の行に重なった）。とじたら出し直す
		UI.onTalk(function()
			if hud then
				hud.Visible = hudCount > 0 and not UI.talkOpen()
				if hud.Visible then
					task.defer(placeHud) -- ラッシュの札が先にもどってから、その下に置く
				end
			end
		end)
	end
	if n ~= hudCount then
		hudCount = n
		hudLabel.Text = string.format(W.TEXT.hud, n)
	end
	hud.Visible = not UI.talkOpen()
	placeHud()
end

function TownMinis.init()
	if not (type(W) == "table" and W.ENABLED == true and type(L) == "table") then
		return
	end
	looksFolder = Instance.new("Folder")
	looksFolder.Name = "TownMiniLooks"
	looksFolder.Parent = Workspace
	task.spawn(function()
		local folder = Workspace:WaitForChild("TownMinis", 120)
		if not folder then
			return
		end
		for _, node in ipairs(folder:GetChildren()) do
			add(node)
		end
		folder.ChildAdded:Connect(add)
		folder.ChildRemoved:Connect(remove)
	end)
	local sinceSelect, sinceHud = math.huge, math.huge
	RunService:BindToRenderStep("TownMinis", Enum.RenderPriority.Camera.Value - 1, function(dt)
		sinceHud += dt
		if sinceHud >= 0.25 then
			sinceHud = 0
			updateHud()
		end
		if #list == 0 then
			return
		end
		sinceSelect += dt
		if sinceSelect >= RESELECT then
			sinceSelect = 0
			local char = Players.LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local cam = Workspace.CurrentCamera
			local focus = if hrp and hrp:IsA("BasePart") then hrp.Position elseif cam then cam.CFrame.Position else nil
			if focus then
				reselect(focus)
			end
		end
		if #shown > 0 then
			update(dt, Workspace:GetServerTimeNow())
		end
	end)
end

return TownMinis
