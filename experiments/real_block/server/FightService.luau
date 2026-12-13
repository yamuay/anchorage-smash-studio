--!strict
-- METAVERSE-HP-001: 実寸の街の試作だけの HP と戦い（設計書 6 章の 3「HP と戦い」）。決めるのはサーバー。
-- 本編の SmashCombatService・今の街・リングは使わない・変えない。技の数字は Spec.FIGHT（本編の Config.COMBAT を写した値）。
-- クライアントが送るのは意図だけ: ("fight")＝たたかうの入り切り・("attack", 技の名前)・("again")＝「もう一回」（守りを解く）。
-- 当たったか・ダメージ・ふっとび・ひと休みは、ぜんぶサーバーが自分の位置と状態で決める。
-- Player の属性（クライアントの表示に使う。保存しない）:
--   RealBlockFighting（たたかう中）・RealBlockHP（0〜100）・RealBlockGiantEnd（たたかう中の 13 倍が終わるサーバーの時刻）・
--   RealBlockCoolEnd（1 倍でいる時間が終わる時刻）・RealBlockWobble（足もとに当たった回数・6 秒のうち）・RealBlockProtected（守られている）
-- 名前・数・順位は、だれにも送らない（だれがだれをひと休みさせたかも）。Humanoid.Health はさわらない。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SizeRules = require(ReplicatedStorage:WaitForChild("RealBlock"):WaitForChild("SizeRules"))

type State = {
	fighting: boolean,
	hp: number,
	resting: boolean,
	safeUntil: number, -- この時刻まで当たらない（もどったあと）
	immuneUntil: number,
	nextAttack: number,
	lastToggle: number,
	giantUsed: number, -- たたかう中に 13 倍でいた秒（25 秒まで）
	coolUntil: number, -- この時刻まで 1 倍（大きくなれない）
	footHits: { number },
	wobbling: boolean,
	healAt: number?, -- あんしん区画でたたかうを外した時刻
	inExit: boolean,
}

type Flight = { root: BasePart, dir: Vector3, speed: number, t0: number, token: number, att: Attachment, force: VectorForce }

local FightService = {}

local F: any = nil
local SizeService: any = nil
local remote: RemoteEvent? = nil
local states: { [Player]: State } = {}
-- 守り（180 秒）: blocks[打つ子の UserId][守られた子の UserId] = 解ける時刻。
-- UserId ごとに持つので、どちらかが出て入り直しても消えない。外れるのは期限か、守られた子の「もう一回」だけ（Codex P2・PR #338）
local blocks: { [number]: { [number]: number } } = {}
-- 打たれたあとの制限: 最後に当てられたサーバーの時刻（UserId ごと）。たたかうの入り切り・入り直しとは別に持つ（Codex P2・PR #338）
local hitAtByUser: { [number]: number } = {}
local flights: { [Player]: Flight } = {}
local knockToken: { [Player]: number } = {}
local spawnCFrame = CFrame.identity
local exitCFrame = CFrame.identity
local effects: Folder? = nil

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function stateOf(player: Player): State
	local s = states[player]
	if not s then
		s = {
			fighting = false, hp = F.HP, resting = false, safeUntil = 0, immuneUntil = 0, nextAttack = 0, lastToggle = -math.huge,
			giantUsed = 0, coolUntil = 0, footHits = {}, wobbling = false, healAt = nil, inExit = false,
		}
		states[player] = s
	end
	return s
end

local function bodyOf(player: Player): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not root or not humanoid then
		return nil, nil, nil
	end
	return character, root, humanoid
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function inSafe(position: Vector3): boolean
	return flat(position - spawnCFrame.Position).Magnitude <= F.SAFE_RADIUS
end

local function inExit(position: Vector3): boolean
	local p = exitCFrame:PointToObjectSpace(position)
	local half = F.GYM_EXIT.size / 2
	-- 高さは見ない（13 倍の体のまん中は門より高いので、高さで切ると 13 倍が通りぬける）
	return math.abs(p.X) <= half.X and math.abs(p.Z) <= half.Z and p.Y >= -2
end

local function giantOf(player: Player): boolean
	local character = player.Character
	return character ~= nil and character:GetScale() > 1.5
end

local function attackOf(player: Player): number
	return if giantOf(player) then F.ATTACK[13] else F.ATTACK[1]
end

local function defenseOf(player: Player): number
	return if giantOf(player) then F.DEFENSE[13] else F.DEFENSE[1]
end

local function send(player: Player, kind: string, data: any?)
	(remote :: RemoteEvent):FireClient(player, kind, data)
end

local function setFighting(player: Player, state: State, on: boolean)
	state.fighting = on
	player:SetAttribute("RealBlockFighting", on)
	player:SetAttribute("RealBlockHP", state.hp)
	if on then
		state.healAt = nil
	end
end

local function setHP(player: Player, state: State, hp: number)
	state.hp = math.clamp(hp, 0, F.HP)
	player:SetAttribute("RealBlockHP", state.hp)
end

-- 見た目だけの部品（当たりなし・すぐ消える）
local function flash(position: Vector3, size: number, color: Color3, seconds: number)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.45
	p.Size = Vector3.one * size
	p.Position = position
	p.Parent = effects
	task.delay(seconds, function()
		p:Destroy()
	end)
end

-- 白いけむり（リングアウトと同じ考え。みんなに見えるのは、これだけ）
local function puff(position: Vector3, size: number)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.Position = position
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.Lifetime = NumberRange.new(0.8, 1.3)
	e.Speed = NumberRange.new(3 * size, 7 * size)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.2 * size), NumberSequenceKeypoint.new(1, 4 * size) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.new(1, 1, 1))
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Parent = p
	p.Parent = effects
	e:Emit(24)
	task.delay(2, function()
		p:Destroy()
	end)
end

------------------------------------------------------------------ ふっとび（本編の P2-FLY-001 と同じやり方）
local function endFlight(player: Player)
	local f = flights[player]
	if f then
		flights[player] = nil
		f.att:Destroy()
		f.force:Destroy()
	end
end

local function launch(player: Player, root: BasePart, humanoid: Humanoid, dir: Vector3, speed: number, up: number, stun: number)
	if root.Anchored then
		return -- 大きさが変わっている最中の体は飛ばさない（固定中）
	end
	knockToken[player] = (knockToken[player] or 0) + 1
	local token = knockToken[player]
	endFlight(player)
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	humanoid.PlatformStand = true
	root.AssemblyLinearVelocity = dir * speed + Vector3.new(0, up, 0)
	local att = Instance.new("Attachment")
	att.Name = "RealBlockFly"
	att.Parent = root
	local force = Instance.new("VectorForce")
	force.Name = "RealBlockFly"
	force.Attachment0 = att
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Force = Vector3.new(0, root.AssemblyMass * Workspace.Gravity * F.FLY.FLOAT, 0)
	force.Parent = root
	flights[player] = { root = root, dir = dir, speed = speed, t0 = os.clock(), token = token, att = att, force = force }
	task.delay(stun, function()
		if knockToken[player] ~= token then
			return
		end
		endFlight(player)
		if humanoid.Parent then
			humanoid.PlatformStand = false
		end
		if root.Parent and player.Parent and not root.Anchored then
			pcall(function()
				root:SetNetworkOwner(player)
			end)
		end
	end)
end

local function steer()
	local t = os.clock()
	for player, f in flights do
		if not f.root.Parent or knockToken[player] ~= f.token then
			endFlight(player)
			continue
		end
		local speed = f.speed - F.FLY.DECEL * (t - f.t0)
		if speed <= 0 or f.root.Anchored then
			endFlight(player)
			continue
		end
		local v = f.root.AssemblyLinearVelocity
		f.root.AssemblyLinearVelocity = Vector3.new(f.dir.X * speed, v.Y, f.dir.Z * speed)
	end
end

------------------------------------------------------------------ ひと休み（HP 0）
local function rest(victim: Player, vs: State, by: Player?)
	local character, root = bodyOf(victim)
	vs.resting = true
	setFighting(victim, vs, false)
	vs.footHits = {}
	victim:SetAttribute("RealBlockWobble", 0)
	victim:SetAttribute("RealBlockGiantEnd", nil)
	endFlight(victim)
	if by then -- ひと休みさせた子は、その相手に 180 秒当てられない（守られた側だけを守る）
		blocks[by.UserId] = blocks[by.UserId] or {}
		blocks[by.UserId][victim.UserId] = now() + F.PROTECT_SECONDS
		victim:SetAttribute("RealBlockProtected", true)
	end
	send(victim, "rest") -- 「ひと休み！」は本人の画面だけ
	if character and root then
		puff(root.Position, math.max(1, character:GetScale() * 0.6))
		-- みんなの画面からは、けむりの中で消える（体はそのまま止めておく。Health は 0 にしない）
		root.Anchored = true
		for _, d in character:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.Transparency = 1
			end
		end
	end
	task.delay(F.REST_SECONDS, function()
		if victim.Parent ~= Players then
			return
		end
		setHP(victim, vs, F.HP)
		vs.resting = false
		vs.safeUntil = now() + F.RESPAWN_SAFE
		hitAtByUser[victim.UserId] = nil -- ひと休みのあとは 8 秒の制限を残さない
		victim:LoadCharacter() -- 出現場所（ジムの前に当たる所）へ。新しい体は 1 倍から（SizeService の onCharacter）
	end)
end

------------------------------------------------------------------ 技
-- 打つ子 attacker が技 move を出したとき、当たる相手を 1 人選ぶ（いちばん近い子）
local function findTarget(attacker: Player, move: string): (Player?, boolean)
	local aChar, aRoot, aHum = bodyOf(attacker)
	if not aChar or not aRoot or not aHum then
		return nil, false
	end
	local aScale = aChar:GetScale()
	local aFoot = SizeRules.footY(aRoot, aHum)
	local look = flat(aRoot.CFrame.LookVector)
	look = if look.Magnitude > 1e-3 then look.Unit else Vector3.zAxis
	local best: Player?, bestDist, bestFoot = nil, math.huge, false
	local t = now()
	for _, victim in Players:GetPlayers() do
		if victim == attacker then
			continue
		end
		local vs = states[victim]
		local vChar, vRoot, vHum = bodyOf(victim)
		if not vs or not vChar or not vRoot or not vHum then
			continue
		end
		-- 命中のときにもたしかめる: たたかう・ひと休み中でない・あんしん区画でない・守り（180 秒）・もどったあと 3 秒
		if not vs.fighting or vs.resting or t < vs.safeUntil or os.clock() < vs.immuneUntil or inSafe(vRoot.Position) then
			continue
		end
		local list = blocks[attacker.UserId]
		local block = list and list[victim.UserId]
		if block and t < block then
			continue
		end
		local vScale = vChar:GetScale()
		local offset = flat(vRoot.Position - aRoot.Position)
		local reach = F.REACH[move] * aScale + F.BODY_RADIUS * math.max(0, vScale - 1)
		local dist = offset.Magnitude
		if dist > reach then
			continue
		end
		if dist > 0.5 and look:Dot(offset.Unit) < F.CONE_DOT then
			continue
		end
		-- 高さの帯が重なるか（打つ子の体の高さ ＋ VERTICAL と、相手の体の高さ）
		local vFoot = SizeRules.footY(vRoot, vHum)
		local aLow, aHigh = aFoot - F.VERTICAL, aFoot + F.BODY_HEIGHT * aScale + F.VERTICAL
		local vLow, vHigh = vFoot, vFoot + F.BODY_HEIGHT * vScale
		if aHigh < vLow or aLow > vHigh then
			continue
		end
		if dist < bestDist then
			best, bestDist = victim, dist
			-- 足もとねらい: 1 倍の子が 13 倍のひざより下に当てた（打つ子の体のまん中が、ひざより低い）
			bestFoot = aScale < 1.5 and vScale > 1.5 and aRoot.Position.Y < vFoot + F.KNEE * F.BODY_HEIGHT * vScale
		end
	end
	return best, bestFoot
end

local function wobble(victim: Player, vs: State)
	if vs.wobbling then
		return
	end
	vs.wobbling = true
	vs.footHits = {}
	local _, _, humanoid = bodyOf(victim)
	if humanoid then
		humanoid.WalkSpeed = 0 -- 1 秒よろける（たおれない・しりもちなし）
	end
	send(victim, "wobble")
	task.delay(F.WOBBLE_SECONDS, function()
		vs.wobbling = false
		victim:SetAttribute("RealBlockWobble", 0)
		-- もどす速さは、よろける前に読んだ値ではなく、いまの大きさのふつうの速さ（大きさのしくみが決める）。
		-- 縮む途中は WalkSpeed が一時的に 0 なので、前の値を写すと、よろけのあと歩けなくなった（Codex P2・PR #338）
		if humanoid and humanoid.Parent then
			SizeService.restoreMotion(victim)
		end
		if victim.Parent == Players and not vs.resting then
			vs.coolUntil = now() + F.COOL_SECONDS
			vs.giantUsed = 0
			victim:SetAttribute("RealBlockCoolEnd", vs.coolUntil)
			victim:SetAttribute("RealBlockGiantEnd", nil)
			SizeService.forceNormal(victim) -- 1 秒で 1 倍へ
		end
	end)
end

local function hit(attacker: Player, victim: Player, move: string, foot: boolean)
	local vs = states[victim]
	local aChar, aRoot = bodyOf(attacker)
	local vChar, vRoot, vHum = bodyOf(victim)
	if not vs or not aChar or not aRoot or not vChar or not vRoot or not vHum then
		return
	end
	local atk, def = attackOf(attacker), defenseOf(victim)
	setHP(victim, vs, vs.hp - F.DAMAGE[move] * atk / def)
	hitAtByUser[victim.UserId] = now()
	vs.immuneUntil = os.clock() + F.HIT_IMMUNE
	vs.healAt = nil
	flash(vRoot.Position, 2 * math.max(1, vChar:GetScale() * 0.4), Color3.fromRGB(255, 225, 120), 0.12)
	-- 最後に打ち合った相手の頭の上に HP（両方の画面に、相手の分だけ）
	send(attacker, "foe", victim)
	send(victim, "foe", attacker)
	if vs.hp <= 0 then
		rest(victim, vs, attacker)
		return
	end
	-- 足もとねらい
	if foot then
		local t = os.clock()
		table.insert(vs.footHits, t)
		local keep = {}
		for _, at in vs.footHits do
			if t - at <= F.FOOT_WINDOW then
				table.insert(keep, at)
			end
		end
		vs.footHits = keep
		victim:SetAttribute("RealBlockWobble", #keep)
		if #keep >= F.FOOT_HITS then
			wobble(victim, vs)
		end
	end
	-- ふっとび: 本編の式（P2-FLY-001・街の値）のゲージのかわりに 100 − HP。攻め ÷ 守りの比は 1.3 まで
	local g = (F.HP - vs.hp) / 100
	local ratio = math.min(atk / def, F.RATIO_MAX)
	local Y = F.FLY
	local dist = math.min(Y.DIST_MAX, F.KB[move] * Y.DIST_PER_KB * (1 + g) * (1 + Y.GROW * g) * Y.TOWN_RATIO * ratio)
	local speed = math.sqrt(2 * Y.DECEL * dist)
	local stun = math.clamp(speed / Y.DECEL + Y.STUN_PAD, Y.STUN_MIN, Y.STUN_MAX)
	local up = math.min(Y.UP_MAX, Y.UP_BASE + Y.UP_RATIO * speed)
	local dir = flat(vRoot.Position - aRoot.Position)
	dir = if dir.Magnitude > 0.01 then dir.Unit else Vector3.zAxis
	if not vs.wobbling then
		launch(victim, vRoot, vHum, dir, speed, up, stun)
	end
end

local function onAttack(player: Player, move: unknown)
	if type(move) ~= "string" or F.DAMAGE[move] == nil then
		return
	end
	local s = stateOf(player)
	local clock = os.clock()
	local character, root, humanoid = bodyOf(player)
	if not s.fighting or s.resting or clock < s.nextAttack or not character or not root or not humanoid then
		return
	end
	local _, busy = SizeService.scaleOf(player)
	if busy or root.Anchored or humanoid.PlatformStand or inSafe(root.Position) then
		return -- 大きさが変わっている・ふっとんでいる・あんしん区画の中は打てない
	end
	local giant = character:GetScale() > 1.5
	s.nextAttack = clock + F.COOLDOWN[move] + (if giant then F.GIANT_WINDUP else 0)
	local windup = F.WINDUP[move] + (if giant then F.GIANT_WINDUP else 0) -- 13 倍は出始めが 0.45 秒おそい
	send(player, "swing", { move = move, windup = windup })
	task.delay(windup, function()
		local c2, r2 = bodyOf(player)
		if c2 ~= character or not r2 or s.resting or not s.fighting then
			return
		end
		local scale = character:GetScale()
		local reachPoint = r2.Position + flat(r2.CFrame.LookVector).Unit * F.REACH[move] * scale * 0.6
		flash(reachPoint, 1.2 * scale, Color3.new(1, 1, 1), 0.1)
		if inSafe(r2.Position) then
			return
		end
		local victim, foot = findTarget(player, move)
		if victim then
			hit(player, victim, move, foot)
		end
	end)
end

local function onToggle(player: Player)
	local s = stateOf(player)
	local clock = os.clock()
	if s.resting or clock - s.lastToggle < F.TOGGLE_GAP then
		return
	end
	s.lastToggle = clock
	local _, root = bodyOf(player)
	setFighting(player, s, not s.fighting)
	if not s.fighting then
		player:SetAttribute("RealBlockGiantEnd", nil)
		if root and inSafe(root.Position) then
			s.healAt = now() -- あんしん区画でたたかうを外すと、3 秒で 100
		end
	end
end

local function onAgain(player: Player)
	-- 守られた子が「もう一回」: その子を守っている全部の守りを解く（だれが相手かは送らない）
	for _, list in blocks do
		list[player.UserId] = nil
	end
	player:SetAttribute("RealBlockProtected", nil)
end

-- SizeService がたずねる: 大きくなってよいか。だめなら理由の 1 語
local function growGuard(player: Player): string?
	local s = stateOf(player)
	local _, root = bodyOf(player)
	if not root then
		return "wait"
	end
	if s.inExit or inExit(root.Position) then
		return "locked"
	end
	if inSafe(root.Position) then
		return "safe"
	end
	local t = now()
	if t < s.coolUntil then
		return "wait"
	end
	-- 下の 2 つは、自分がたたかう中かどうかに関係なく調べる（「やめる→大きく→たたかう」ですりぬけないように・Codex P2・PR #338）
	local hitAt = hitAtByUser[player.UserId]
	if hitAt and t - hitAt < F.HIT_LOCK_SECONDS then
		return "wait" -- 当てられて 8 秒（たたかうを外していても・入り直しても）
	end
	-- たたかう中の相手が技のとどく距離にいる（大きくなった自分に、相手のいちばん長い技がとどく所）
	for _, other in Players:GetPlayers() do
		local os2 = states[other]
		local oChar, oRoot = bodyOf(other)
		if other ~= player and os2 and os2.fighting and not os2.resting and oChar and oRoot then
			local reach = F.REACH.smashKick * oChar:GetScale() + F.BODY_RADIUS * (SizeService.GIANT - 1)
			if flat(oRoot.Position - root.Position).Magnitude <= reach then
				return "wait"
			end
		end
	end
	return nil
end

-- 0.1 秒ごとの見回り: ジムの出口・13 倍の時間・回復・守りの時間ぎれ・足もとの回数のへり
local function patrol(dt: number)
	local t = now()
	local clock = os.clock()
	for _, player in Players:GetPlayers() do
		local s = states[player]
		local character, root = bodyOf(player)
		if not s or not character or not root or s.resting then
			continue
		end
		local scale, busy = SizeService.scaleOf(player)
		-- ジムの出口: 中にいる間は 1 倍（大きくなる途中も取り消す）。ここから出た子は、必ず 1 倍で始まる
		s.inExit = inExit(root.Position)
		SizeService.setLocked(player, s.inExit)
		if s.inExit and (scale ~= 1 or busy) then
			SizeService.resetNow(player)
		end
		-- たたかう中の 13 倍は 25 秒まで → 40 秒は 1 倍
		if s.fighting and scale > 1 and not busy then
			s.giantUsed += dt
			player:SetAttribute("RealBlockGiantEnd", t + math.max(0, F.GIANT_SECONDS - s.giantUsed))
			if s.giantUsed >= F.GIANT_SECONDS then
				s.giantUsed = 0
				s.coolUntil = t + F.COOL_SECONDS
				player:SetAttribute("RealBlockCoolEnd", s.coolUntil)
				player:SetAttribute("RealBlockGiantEnd", nil)
				SizeService.forceNormal(player)
			end
		elseif player:GetAttribute("RealBlockGiantEnd") ~= nil then
			player:SetAttribute("RealBlockGiantEnd", nil)
		end
		if s.coolUntil > 0 and t >= s.coolUntil then
			s.coolUntil = 0
			player:SetAttribute("RealBlockCoolEnd", nil)
		end
		-- 回復: あんしん区画でたたかうを外して 3 秒（区画を出たら取り消す）
		if s.healAt then
			if s.fighting or not inSafe(root.Position) then
				s.healAt = nil
			elseif t - s.healAt >= F.HEAL_SECONDS then
				s.healAt = nil
				setHP(player, s, F.HP)
			end
		end
		-- 足もとの回数: 6 秒より前の分を消す
		if #s.footHits > 0 and not s.wobbling then
			local keep = {}
			for _, at in s.footHits do
				if clock - at <= F.FOOT_WINDOW then
					table.insert(keep, at)
				end
			end
			if #keep ~= #s.footHits then
				s.footHits = keep
				player:SetAttribute("RealBlockWobble", #keep)
			end
		end
	end
	-- 守りの時間ぎれ（出ていった子の分も、期限までは残す。入り直した子には印をもう一度つける）
	local still: { [number]: boolean } = {}
	for attackerId, list in blocks do
		for victimId, untilTime in list do
			if t >= untilTime then
				list[victimId] = nil
			else
				still[victimId] = true
			end
		end
		if next(list) == nil then
			blocks[attackerId] = nil
		end
	end
	for _, player in Players:GetPlayers() do
		local want = if still[player.UserId] then true else nil
		if player:GetAttribute("RealBlockProtected") ~= want then
			player:SetAttribute("RealBlockProtected", want)
		end
	end
	-- 打たれたあとの制限の時間ぎれ
	for userId, at in hitAtByUser do
		if t - at >= F.HIT_LOCK_SECONDS then
			hitAtByUser[userId] = nil
		end
	end
end

-- 出現場所のまわり（あんしん区画の輪）とジムの出口の見た目（当たりなし・見た目だけ）
local function buildZones(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "RealBlockZones"
	local function part(name: string, size: Vector3, cf: CFrame, color: Color3, transparency: number): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Transparency = transparency
		p.Parent = folder
		return p
	end
	-- あんしん区画のふち（緑の細い線を 48 本）
	local center = spawnCFrame.Position
	local n = 48
	local seg = 2 * math.pi * F.SAFE_RADIUS / n
	for i = 0, n - 1 do
		local a = (i + 0.5) / n * 2 * math.pi
		local pos = center + Vector3.new(math.cos(a) * F.SAFE_RADIUS, 0.08, math.sin(a) * F.SAFE_RADIUS)
		part("SafeEdge", Vector3.new(seg * 0.7, 0.1, 0.35), CFrame.lookAt(pos, pos + Vector3.new(-math.sin(a), 0, math.cos(a))) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(90, 220, 120), 0.3)
	end
	-- ジムの出口（門の形と床の板。中に入ると 1 倍）
	local size = F.GYM_EXIT.size
	local base = exitCFrame
	part("ExitFloor", Vector3.new(size.X, 0.1, size.Z), base * CFrame.new(0, 0.06, 0), Color3.fromRGB(120, 190, 255), 0.6)
	for _, side in { -1, 1 } do
		part("ExitPost", Vector3.new(0.8, size.Y, 0.8), base * CFrame.new(side * size.X / 2, size.Y / 2, 0), Color3.fromRGB(235, 235, 240), 0)
	end
	local beam = part("ExitBeam", Vector3.new(size.X + 0.8, 1.6, 0.8), base * CFrame.new(0, size.Y, 0), Color3.fromRGB(40, 90, 160), 0)
	beam.Material = Enum.Material.SmoothPlastic
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = Enum.Font.GothamBold
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Text = F.TEXT.exit
		label.Parent = gui
		gui.Parent = beam
	end
	local fx = Instance.new("Folder")
	fx.Name = "Effects"
	fx.Parent = folder
	effects = fx
	folder.Parent = parent
end

-- 確かめ（tests/hp_test.server.luau）だけが読む: その UserId の子を守っている守りが解ける、いちばん遅い時刻と、最後に当てられた時刻。何も変えない
function FightService.guardOf(userId: number): (number?, number?)
	local last: number? = nil
	for _, list in blocks do
		local untilTime = list[userId]
		if untilTime and (last == nil or untilTime > last) then
			last = untilTime
		end
	end
	return last, hitAtByUser[userId]
end

function FightService.start(spec: any, sizeService: any, spawn: CFrame, parent: Instance)
	if remote then
		return
	end
	F = spec.FIGHT
	SizeService = sizeService
	SizeService.GIANT = spec.SIZE.GIANT
	spawnCFrame = spawn
	local flatSpawn = CFrame.new(spawn.Position.X, spawn.Position.Y - 0.1, spawn.Position.Z)
	exitCFrame = flatSpawn * CFrame.new(F.GYM_EXIT.offset)
	buildZones(parent)

	local event = Instance.new("RemoteEvent")
	event.Name = "RealBlockFight"
	event.Parent = ReplicatedStorage:WaitForChild("RealBlock")
	remote = event
	event.OnServerEvent:Connect(function(player: Player, kind: unknown, arg: unknown)
		if kind == "fight" then
			onToggle(player)
		elseif kind == "attack" then
			onAttack(player, arg)
		elseif kind == "again" then
			onAgain(player)
		end
	end)
	SizeService.setGrowGuard(growGuard)

	local function watch(player: Player)
		local s = stateOf(player)
		player:SetAttribute("RealBlockHP", s.hp)
		player:SetAttribute("RealBlockFighting", false)
		player.CharacterAdded:Connect(function()
			-- もどったとき・体が変わったとき: たたかうは外れ、1 倍から（SizeService）。HP はそのまま（ひと休みのあとは 100）
			local st = stateOf(player)
			endFlight(player)
			st.footHits = {}
			st.wobbling = false
			player:SetAttribute("RealBlockWobble", 0)
			if st.fighting then
				setFighting(player, st, false)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		-- 守り（blocks）と打たれたあとの制限（hitAtByUser）は UserId ごとなので、ここでは消さない（期限で消える）
		endFlight(player)
		knockToken[player] = nil
	end)

	RunService.Heartbeat:Connect(steer)
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(0.1)
			local c = os.clock()
			patrol(c - last)
			last = c
		end
	end)
	Workspace:SetAttribute("RealBlockFightOn", true)
end

return FightService
