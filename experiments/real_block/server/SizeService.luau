--!strict
-- METAVERSE-SIZE-001: 実寸の街の試作だけの、1 倍と 13 倍の切りかえ（設計書 3 章・6 章の 1）。決めるのはサーバー。
-- クライアントは「切りかえたい」という意図（"toggle" の 1 語）だけを送る。大きさ・速さ・ジャンプはサーバーが決めて、体と属性に書く。
--   Player の属性 RealBlockScale（1 か 13・今の大きさ）・RealBlockSizing（true = 変わっている最中）・RealBlockSizeLocked（true = 変えられない）
-- 戦い（HP・攻め守りの倍率・足もとねらい）は server/FightService（METAVERSE-HP-001）。歩く体はみんな、当たりの組 Spec.SIZE.COLLISION_GROUP ですりぬける。
-- 本編に入れるときのフック: SizeService.resetNow(player)（ジムを出た所）・forceNormal(player)・setLocked(player, bool)（README の「本編に入れるとき」）
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SizeRules = require(ReplicatedStorage:WaitForChild("RealBlock"):WaitForChild("SizeRules"))

type State = {
	scale: number, -- 今の大きさ（変わっている最中は、行き先ではなく、もとの大きさ）
	busy: boolean,
	lastAsk: number,
	token: number, -- 体が変わったら、とちゅうの切りかえを止める
	baseHip: number?,
	baseWalk: number?,
	baseJump: number?,
}

local SizeService = {}

local S: any = nil
local remote: RemoteEvent? = nil
local states: { [Player]: State } = {}
-- METAVERSE-HP-001: 大きくなってよいかを、ほかのしくみ（FightService）がたずねる所。断る理由（クライアントへ送る 1 語）か nil を返す
local growGuard: ((Player) -> string?)? = nil

local function stateOf(player: Player): State
	local s = states[player]
	if not s then
		s = { scale = 1, busy = false, lastAsk = -math.huge, token = 0 }
		states[player] = s
	end
	return s
end

local function partsOf(character: Model)
	local function put(part: Instance)
		if part:IsA("BasePart") then
			part.CollisionGroup = S.COLLISION_GROUP
		end
	end
	for _, d in character:GetDescendants() do
		put(d)
	end
	character.DescendantAdded:Connect(put) -- あとから着く帽子なども
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

-- 体を s 倍にする。足もとの高さは変えない（TownGodsService の setScale と同じやり方: ScaleTo のあと HipHeight を直し、足に合わせて上下に動かす）
local function applyScale(character: Model, state: State, s: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or not state.baseHip then
		return
	end
	local footY = SizeRules.footY(root, humanoid)
	character:ScaleTo(s)
	humanoid.HipHeight = (state.baseHip :: number) * s
	local want = footY + humanoid.HipHeight + root.Size.Y / 2
	character:PivotTo(character:GetPivot() + Vector3.new(0, want - root.Position.Y, 0))
end

local function setMotion(humanoid: Humanoid, state: State, s: number)
	local giant = s > 1
	humanoid.WalkSpeed = (state.baseWalk or 16) * (if giant then S.WALK_RATIO else 1)
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = (state.baseJump or 7.2) * (if giant then S.JUMP_RATIO else 1)
end

local function change(player: Player, state: State, target: number)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not root or not humanoid then
		return
	end
	state.busy = true
	state.token += 1
	local token = state.token
	local from = state.scale
	if from == 1 then
		-- 1 倍のときの値を、大きくなる直前に読む（体が出た直後は、アバターの体形がまだ入っておらず HipHeight 2.0 と出た・2026-12-13 の Play）
		state.baseHip = humanoid.HipHeight
		state.baseWalk = humanoid.WalkSpeed
		state.baseJump = if humanoid.UseJumpPower
			then (humanoid.JumpPower ^ 2) / (2 * workspace.Gravity)
			else humanoid.JumpHeight
	end
	local duration = if target > from then S.GROW_TIME else S.SHRINK_TIME
	player:SetAttribute("RealBlockSizing", true)
	player:SetAttribute("RealBlockSizeTarget", target)
	-- 変わっている間は体を止める（足もとを固定したまま大きくするため。物理でずれたり、床にめりこんだりしない）
	root.Anchored = true
	humanoid.WalkSpeed = 0
	local started = os.clock()
	while true do
		RunService.Heartbeat:Wait()
		if state.token ~= token or player.Character ~= character or character.Parent == nil then
			return -- 体が変わった（ほかの所で片づける）
		end
		local t = math.clamp((os.clock() - started) / duration, 0, 1)
		applyScale(character, state, from + (target - from) * smooth(t))
		if t >= 1 then
			break
		end
	end
	state.scale = target
	setMotion(humanoid, state, target)
	root.Anchored = false
	pcall(function()
		root:SetNetworkOwner(player) -- 止めたあと、体の動きを本人にもどす
	end)
	state.busy = false
	player:SetAttribute("RealBlockScale", target)
	player:SetAttribute("RealBlockSizing", false)
end

local function onAsk(player: Player, intent: unknown)
	if intent ~= "toggle" then
		return
	end
	local state = stateOf(player)
	local now = os.clock()
	if state.busy or now - state.lastAsk < S.REQUEST_GAP then
		return -- 連打は数えない
	end
	state.lastAsk = now
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 or not state.baseHip then
		return
	end
	if player:GetAttribute("RealBlockSizeLocked") == true then
		(remote :: RemoteEvent):FireClient(player, "locked")
		return
	end
	local target = if state.scale > 1 then 1 else S.GIANT
	local why = if target > 1 and growGuard then growGuard(player) else nil
	if why then
		(remote :: RemoteEvent):FireClient(player, why)
		return
	end
	if target > 1 and not SizeRules.fits(character, target, S) then
		(remote :: RemoteEvent):FireClient(player, "narrow") -- ボタンを灰色にして「ここでは せまいよ」
		return
	end
	task.spawn(change, player, state, target)
end

local function onCharacter(player: Player, character: Model)
	local state = stateOf(player)
	state.token += 1 -- とちゅうの切りかえを止める
	state.busy = false
	state.scale = 1
	state.baseHip, state.baseWalk, state.baseJump = nil, nil, nil
	player:SetAttribute("RealBlockScale", 1)
	player:SetAttribute("RealBlockSizing", false)
	partsOf(character)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid or player.Character ~= character then
		return
	end
	character:WaitForChild("HumanoidRootPart", 10)
	state.baseHip = humanoid.HipHeight -- 仮の値（大きくなる直前に読み直す）
end

-- 本編に入れるときのフック: ジムに入る・スパーを始めるときに呼ぶ。1 倍にもどす（すぐ・とちゅうでも）
function SizeService.forceNormal(player: Player)
	local state = states[player]
	local character = player.Character
	if not state or not character or (state.scale == 1 and not state.busy) then
		return
	end
	state.token += 1 -- とちゅうの切りかえを止め、今の大きさから 1 倍へ
	state.scale = character:GetScale()
	task.spawn(change, player, state, 1)
end

-- METAVERSE-HP-001（Ryota 2026-12-13「ジムを出ると、プレイヤーは1倍サイズから始まるようにして」）:
-- すぐ 1 倍にする（大きくなる・小さくなる途中なら、そこで取り消す）。ジムの出口・出現場所で呼ぶ。本編ではジムの扉・ホールから街へ出た所で呼ぶ
function SizeService.resetNow(player: Player)
	local state = states[player]
	local character = player.Character
	if not state or not character or (state.scale == 1 and not state.busy) then
		return
	end
	state.token += 1 -- とちゅうの切りかえ（change のくり返し）を止める
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and state.baseHip then
		applyScale(character, state, 1)
		setMotion(humanoid, state, 1)
		root.Anchored = false
		pcall(function()
			root:SetNetworkOwner(player)
		end)
	end
	state.scale = 1
	state.busy = false
	player:SetAttribute("RealBlockScale", 1)
	player:SetAttribute("RealBlockSizing", false)
end

-- METAVERSE-HP-FIX-001: 今の大きさのふつうの歩く速さとジャンプにもどす（よろけのあとなど・Codex P2・PR #338）。
-- 変わっている最中は何もしない（change が終わる所で、行き先の大きさの速さを入れる）
function SizeService.restoreMotion(player: Player)
	local state = states[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not state or not humanoid or state.busy then
		return
	end
	setMotion(humanoid, state, state.scale)
end

-- METAVERSE-HP-001: 大きくなる前にたずねる関数を置く（1 つだけ）
function SizeService.setGrowGuard(fn: (Player) -> string?)
	growGuard = fn
end

-- METAVERSE-HP-001: 今の大きさ（変わっている最中は、もとの大きさ）と、変わっている最中か
function SizeService.scaleOf(player: Player): (number, boolean)
	local state = states[player]
	if not state then
		return 1, false
	end
	return state.scale, state.busy
end

-- 本編に入れるときのフック: true の間は大きさを変えられない（ジムの中・スパーの間）
function SizeService.setLocked(player: Player, locked: boolean)
	player:SetAttribute("RealBlockSizeLocked", if locked then true else nil)
end

function SizeService.start(spec: any)
	if remote then
		return
	end
	S = spec.SIZE
	pcall(function()
		PhysicsService:RegisterCollisionGroup(S.COLLISION_GROUP)
	end)
	PhysicsService:CollisionGroupSetCollidable(S.COLLISION_GROUP, S.COLLISION_GROUP, false)

	local event = Instance.new("RemoteEvent")
	event.Name = "RealBlockSize"
	event.Parent = ReplicatedStorage:WaitForChild("RealBlock")
	remote = event
	event.OnServerEvent:Connect(onAsk)

	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	game:GetService("Workspace"):SetAttribute("RealBlockSizeOn", true) -- クライアントがボタンを出す合図
end

return SizeService
