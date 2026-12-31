--!strict
-- TOWN-REAL1X-002: 実寸の街（REAL1X）だけの、1 倍と 13 倍の切りかえ（設計書 3 章・6 章の 1）。決めるのはサーバー。
-- 試作 experiments/real_block/server/SizeService.luau（METAVERSE-SIZE-001・PR #337〜#339 で Codex の指摘を直した版）を本編へ移した。
-- クライアントは Remotes.TownSize へ「切りかえたい」の 1 語（"toggle"）だけを送る。大きさ・速さ・ジャンプはサーバーが決めて、体と属性に書く。
--   Player の属性 BodyScale（1 か 13・今の大きさ）・BodySizing（true = 変わっている最中）・BodySizeLocked（true = 変えられない）
-- ジムの中・スパーの間・神さまとの勝負の間は 1 倍のまま（StreetFightService が forceNormal / resetNow / setLocked を呼ぶ）。
-- 歩く速さは「ふつうの速さ × 大きさの倍率 × 街のモンコンの倍率」。街のモンコンの倍率は StreetFightService が setSpeedMult で教える。
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Arena = require(Shared.Arena) :: any
local Remotes = require(Shared.Remotes) :: any
local TownScale = require(Shared.TownScale) :: any
local SizeRules = require(Shared.SizeRules)
local RealCity = require(script.Parent.RealCity) :: any -- TOWN-REALMAP-001

type State = {
	scale: number, -- 今の大きさ（変わっている最中は、行き先ではなく、もとの大きさ）
	busy: boolean,
	lastAsk: number,
	token: number, -- 体が変わったら、とちゅうの切りかえを止める
	baseHip: number?,
	baseWalk: number?,
	baseJump: number?,
	townJump: boolean, -- TOWN-JUMP-001: 街のジャンプ（体の高さに合わせた高さと重力）を使う所にいる
}

local SizeService = {}

local S: any = TownScale.SIZE
SizeService.GIANT = if S then S.GIANT else 13
local states: { [Player]: State } = {}
local growGuard: ((Player) -> string?)? = nil -- 大きくなってよいか（断る理由の 1 語か nil）。StreetFightService が置く
local speedMult: ((Player) -> number)? = nil -- 街のモンコンの歩く速さの倍率
local beforeChange: { (Player) -> () } = {} -- 大きさが変わり始める前に呼ぶ（ガードをとくなど）
local started = false

local function stateOf(player: Player): State
	local s = states[player]
	if not s then
		s = { scale = 1, busy = false, lastAsk = -math.huge, token = 0, townJump = false }
		states[player] = s
	end
	return s
end

local function tell(player: Player, why: string)
	Remotes.TownSize:FireClient(player, why)
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

-- 体を s 倍にする。足もとの高さは変えない（ScaleTo のあと HipHeight を直し、足に合わせて上下に動かす）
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

local JUMP: any = S and S.JUMP and S.JUMP.ENABLED == true and S.JUMP or nil

-- TOWN-JUMP-001: 街のジャンプの上向きの速さ（s 倍の体）。高さ h = BODY_HEIGHT × BODIES × s、重力 g × s のとき
-- v = √(2 × g·s × h·s) = s × √(2 g × BODY_HEIGHT × BODIES)。空中の時間 2v ÷ (g·s) は s によらず同じ
function SizeService.townJumpPower(s: number): number
	if not JUMP then
		return 0
	end
	return s * math.sqrt(2 * workspace.Gravity * JUMP.BODY_HEIGHT * JUMP.BODIES)
end

-- ジャンプの高さ（と、街のジャンプなら空中の重力の倍率）だけを書く。歩く速さ（ガード中の遅さなど）はさわらない
local function setJump(player: Player, humanoid: Humanoid, state: State, s: number)
	local giant = s > 1
	if JUMP and state.townJump then
		-- 体の高さの BODIES 倍まで上がる速さ。重力の倍率はクライアントの BodyGravity が空中だけ足す（属性 BodyGravity = s）
		humanoid.UseJumpPower = true
		humanoid.JumpPower = SizeService.townJumpPower(s)
		local g = if giant then s else nil
		if player:GetAttribute("BodyGravity") ~= g then
			player:SetAttribute("BodyGravity", g)
		end
		return
	end
	if player:GetAttribute("BodyGravity") ~= nil then
		player:SetAttribute("BodyGravity", nil)
	end
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = (state.baseJump or 7.2) * (if giant then S.JUMP_RATIO else 1)
end

local function setMotion(player: Player, humanoid: Humanoid, state: State, s: number)
	local giant = s > 1
	local mult = if speedMult then speedMult(player) else 1
	humanoid.WalkSpeed = (state.baseWalk or 16) * (if giant then S.WALK_RATIO else 1) * mult
	setJump(player, humanoid, state, s)
end

-- keep（REST-GROW-001・Codex A2 P1）: サーバーの予定で大きくする時だけ渡す。毎コマ、つづけてよいかをたずね、だめなら すぐ 1 倍へもどす。
-- その間は属性 BodyAutoGrow = true（本人の「小さく」のボタンで取り消せる）
local function change(player: Player, state: State, target: number, keep: (() -> boolean)?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not root or not humanoid then
		return
	end
	for _, fn in beforeChange do
		pcall(fn, player)
	end
	state.busy = true
	state.token += 1
	local token = state.token
	local from = state.scale
	if from == 1 then
		-- 1 倍の体の HipHeight を、大きくなる直前に読む（体が出た直後は、アバターの体形がまだ入っていないことがある）
		state.baseHip = humanoid.HipHeight
	end
	local duration = if target > from then S.GROW_TIME else S.SHRINK_TIME
	player:SetAttribute("BodyAutoGrow", if keep then true else nil)
	player:SetAttribute("BodySizing", true)
	-- 変わっている間は体を止める（足もとを固定したまま大きくするため）
	root.Anchored = true
	humanoid.WalkSpeed = 0
	local t0 = os.clock()
	while true do
		RunService.Heartbeat:Wait()
		if state.token ~= token or player.Character ~= character or character.Parent == nil then
			return -- 体が変わった・とちゅうで取り消された（ほかの所で片づける）
		end
		if keep and not keep() then
			SizeService.resetNow(player)
			return
		end
		local t = math.clamp((os.clock() - t0) / duration, 0, 1)
		applyScale(character, state, from + (target - from) * smooth(t))
		if t >= 1 then
			break
		end
	end
	state.scale = target
	setMotion(player, humanoid, state, target)
	root.Anchored = false
	pcall(function()
		root:SetNetworkOwner(player) -- 止めたあと、体の動きを本人にもどす
	end)
	state.busy = false
	player:SetAttribute("BodyAutoGrow", nil)
	player:SetAttribute("BodyScale", target)
	player:SetAttribute("BodySizing", false)
end

-- TOWN-REALMAP-001: 地図どおりの街は道がせまい所が多い。その場に 13 倍の体が入らない時は、近くの入る所をさがして、そこで大きくする
-- （扉を出てすぐの はじめての人が「ここでは せまいよ」で止まらないように）。今までの街では何もしない。
-- 戻り値: その場で入る・近くへ動かせた → true、どこにも入らない → false
local NEAR_STEP, NEAR_MAX, NEAR_TURNS, NEAR_RISE = 10, 120, 16, 10 -- studs・studs・方角の数・足もとの高さの差（studs）
local noRoomUntil: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any -- どこにも入らなかった時、次にさがしてよい時刻
local function makeRoom(player: Player, character: Model, root: BasePart, humanoid: Humanoid): boolean
	if SizeRules.fits(character, S.GIANT, S) then
		return true
	end
	if not RealCity.live() or os.clock() < (noRoomUntil[player] or 0) then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local bodies: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(bodies, other.Character)
		end
	end
	params.FilterDescendantsInstances = bodies
	local footY = SizeRules.footY(root, humanoid)
	local home = character:GetPivot()
	-- 歩いて行けない所（壁や建物の向こう）へは動かさない: ふつうの体の箱を、今の所から行き先まで すべらせる（Codex A2 P2）
	local from = Vector3.new(root.Position.X, footY + 3.5, root.Position.Z)
	local function blocked(foot: Vector3): boolean
		return workspace:Blockcast(CFrame.new(from), Vector3.new(2, 3, 2), foot + Vector3.new(0, 3.5, 0) - from, params) ~= nil
	end
	for r = NEAR_STEP, NEAR_MAX, NEAR_STEP do
		for i = 0, NEAR_TURNS - 1 do
			local a = i * 2 * math.pi / NEAR_TURNS
			local x, z = root.Position.X + math.cos(a) * r, root.Position.Z + math.sin(a) * r
			local hit = workspace:Raycast(Vector3.new(x, footY + NEAR_RISE, z), Vector3.new(0, -2 * NEAR_RISE, 0), params)
			if hit and hit.Normal.Y > 0.9 and Arena.inTown(hit.Position) and not RealCity.wetAt(hit.Position) and SizeRules.fits(character, S.GIANT, S, hit.Position)
				and not blocked(hit.Position) then
				character:PivotTo(home + Vector3.new(hit.Position.X - root.Position.X, hit.Position.Y - footY, hit.Position.Z - root.Position.Z))
				if growGuard == nil or growGuard(player) == nil then
					return true
				end
				character:PivotTo(home) -- ほかの子に近い所には動かさない
			end
		end
	end
	noRoomUntil[player] = os.clock() + 2
	return false
end

-- PLAY-TRACK-001: 本人が「大きく」をおして、サーバーが受けつけた時に呼ぶ関数（サーバーの都合の grow では呼ばない）
local askedGrowHooks = {}
function SizeService.onAskedGrow(fn)
	table.insert(askedGrowHooks, fn)
end

-- REST-GROW-001: 本人がボタンで大きさを変えようとした時（断られた時・小さくする時もふくむ）に呼ぶ関数
local askedHooks: { (Player) -> () } = {}
function SizeService.onAsked(fn: (Player) -> ())
	table.insert(askedHooks, fn)
end

-- 本人のボタンで小さくしない間か: はじめての体験の間（ONBOARD-SIZE-001）・そのあと はじめてのラッシュが終わるまで（RUSH-KEEP-001）。
-- 属性はどちらもサーバーだけが立てる。「やめる」で街のモンコンを外せば FirstGoal も外れる（RushService）
local function keepsBig(player: Player): boolean
	return (S.TRY_KEEP == true and player:GetAttribute("GiantTry") == true)
		or (S.RUSH_KEEP == true and player:GetAttribute("FirstGoal") == true)
		or player:GetAttribute("RushKeep") == true -- RUSH-KEEP-002: 1 回目のラッシュのあと、2 回目が終わるまで（RushService だけが立てる）
end

local function onAsk(player: Player, intent: unknown)
	if intent ~= "toggle" then
		return
	end
	local state = stateOf(player)
	local now = os.clock()
	-- REST-GROW-001: おしたことを、連打よけやできるかどうかを見る前に知らせる（サーバーの予定を必ず取り消せるように・Codex A4 P1）
	for _, fn in ipairs(askedHooks) do
		pcall(fn, player)
	end
	if state.busy and player:GetAttribute("BodyAutoGrow") == true then
		return -- サーバーの予定で大きくなっている最中におした = やめる（次のコマで 1 倍へもどる・Codex A2 P1）
	end
	if state.busy or now - state.lastAsk < S.REQUEST_GAP then
		return -- 連打は数えない
	end
	-- ONBOARD-SIZE-001: はじめての体験の間は、小さくしない（ボタンも出していない。Q キーや古い画面からの送信はここで止める）。
	-- lastAsk を書く前に止める（体験が終わった直後の 1 回目のボタンが、連打あつかいで消えないように・Codex P2）
	if state.scale > 1 and keepsBig(player) then
		return
	end
	state.lastAsk = now
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or not root or humanoid.Health <= 0 or humanoid.PlatformStand or root.Anchored then
		return -- ふっとんでいる最中・止められている体は変えない
	end
	if player:GetAttribute("BodySizeLocked") == true then
		tell(player, "locked")
		return
	end
	local target = if state.scale > 1 then 1 else S.GIANT
	local why = if target > 1 and growGuard then growGuard(player) else nil
	if why then
		tell(player, why)
		return
	end
	if target > 1 and not makeRoom(player, character, root, humanoid) then
		tell(player, "narrow") -- ボタンを灰色にして「ここでは せまいよ」
		return
	end
	if target > 1 then
		for _, fn in ipairs(askedGrowHooks) do
			task.spawn(fn, player)
		end
	end
	task.spawn(change, player, state, target)
end

-- ONBOARD-GIANT-001: サーバーの都合で 13 倍にする（はじめての人の「大きくなってビルをドカーン！」）。
-- クライアントの願い（onAsk）と同じ決まり（変えられない所・growGuard・せまい所）で確かめる。連打の間かくだけは見ない。
-- 大きくなり始めたら nil、だめなら理由の 1 語（"busy" | "body" | "locked" | growGuard の理由 | "narrow"）
-- keep = 大きくなり終わるまで毎コマたずねる関数（change を見る）
function SizeService.grow(player: Player, keep: (() -> boolean)?): string?
	local state = stateOf(player)
	if state.busy then
		return "busy"
	end
	if state.scale > 1 then
		return nil -- もう大きい
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or not root or humanoid.Health <= 0 or humanoid.PlatformStand then
		return "body"
	end
	if player:GetAttribute("BodySizeLocked") == true then
		return "locked"
	end
	local why = if growGuard then growGuard(player) else nil
	if why then
		return why
	end
	if not makeRoom(player, character, root, humanoid) then
		return "narrow"
	end
	state.lastAsk = os.clock()
	task.spawn(change, player, state, S.GIANT, keep)
	return nil
end

local function onCharacter(player: Player, character: Model)
	local state = stateOf(player)
	state.token += 1 -- とちゅうの切りかえを止める
	state.busy = false
	state.scale = 1
	state.baseHip, state.baseWalk, state.baseJump = nil, nil, nil
	state.townJump = false -- 新しい体は、見回り（StreetFightService）が街の中と分かってから街のジャンプにする
	player:SetAttribute("BodyGravity", nil)
	player:SetAttribute("BodyAutoGrow", nil)
	player:SetAttribute("BodyScale", 1)
	player:SetAttribute("BodySizing", false)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid or player.Character ~= character then
		return
	end
	character:WaitForChild("HumanoidRootPart", 10)
	-- ふつうの歩く速さとジャンプ（体が出たときの値。街のモンコンの倍率・ガードはまだかかっていない）
	state.baseWalk = humanoid.WalkSpeed
	state.baseJump = if humanoid.UseJumpPower then (humanoid.JumpPower ^ 2) / (2 * workspace.Gravity) else humanoid.JumpHeight
	state.baseHip = humanoid.HipHeight -- 仮の値（大きくなる直前に読み直す）
end

-- 今の所に 13 倍の体が入るか（かべ・建物。人の体は見ない）。大きくなっている最中にも使える
function SizeService.giantFits(player: Player): boolean
	local character = player.Character
	return character ~= nil and SizeRules.fits(character, S.GIANT, S)
end

-- すぐ 1 倍にする（大きくなる・小さくなる途中なら、そこで取り消す）。ジムから街へ出た所・ジムへ入った所で呼ぶ
function SizeService.resetNow(player: Player)
	local state = states[player]
	local character = player.Character
	if not state or not character or (state.scale == 1 and not state.busy) then
		return
	end
	state.token += 1
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and state.baseHip then
		applyScale(character, state, 1)
		state.scale = 1
		setMotion(player, humanoid, state, 1)
		root.Anchored = false
		pcall(function()
			root:SetNetworkOwner(player)
		end)
	end
	state.scale = 1
	state.busy = false
	player:SetAttribute("BodyAutoGrow", nil)
	player:SetAttribute("BodyScale", 1)
	player:SetAttribute("BodySizing", false)
end

-- 1 秒で 1 倍へ（とちゅうでも、今の大きさから）。25 秒の時間ぎれ・足もとねらいで使う
function SizeService.forceNormal(player: Player)
	local state = states[player]
	local character = player.Character
	if not state or not character or (state.scale == 1 and not state.busy) then
		return
	end
	state.token += 1
	state.scale = character:GetScale()
	task.spawn(change, player, state, 1)
end

-- 今の大きさのふつうの歩く速さとジャンプにもどす（街のモンコンの着け外し・よろけのあと）。変わっている最中は何もしない
function SizeService.restoreMotion(player: Player)
	local state = states[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not state or not humanoid or state.busy then
		return
	end
	setMotion(player, humanoid, state, state.scale)
end

-- TOWN-JUMP-001: 街のジャンプ（体の高さに合わせた高さと重力）を使うか。StreetFightService の見回りが、
-- 街の中で勝負をしていない間は true、ジムの中・スパー・神さま・ロボとの勝負の間は false にする。変わったときだけ体に書く
function SizeService.setTownJump(player: Player, on: boolean)
	if not JUMP then
		return
	end
	local state = states[player]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not state or not humanoid or state.townJump == on or state.baseWalk == nil then
		return -- 体の値をまだ読んでいない（出た直後）なら、次の見回りで
	end
	state.townJump = on
	if not state.busy then
		setJump(player, humanoid, state, state.scale) -- 変わっている最中なら、終わりの setMotion で入る
	end
end

function SizeService.setGrowGuard(fn: (Player) -> string?)
	growGuard = fn
end

function SizeService.setSpeedMult(fn: (Player) -> number)
	speedMult = fn
end

function SizeService.onBeforeChange(fn: (Player) -> ())
	table.insert(beforeChange, fn)
end

-- 今の大きさ（変わっている最中は、もとの大きさ）と、変わっている最中か
function SizeService.scaleOf(player: Player): (number, boolean)
	local state = states[player]
	if not state then
		return 1, false
	end
	return state.scale, state.busy
end

-- true の間は大きさを変えられない（ジムの中・スパーの間）
function SizeService.setLocked(player: Player, locked: boolean)
	local want = if locked then true else nil
	if player:GetAttribute("BodySizeLocked") ~= want then
		player:SetAttribute("BodySizeLocked", want)
	end
end

-- 街を歩く体どうしはすりぬける（当たりの組 TownWalkers）。ジムにもどったら PlayerBodies（リングの中は今までどおり）。
-- 子の体は、ふだん PlayerBodies の組（TownSparService が入れる。コーチ・神さま・ロボとはすりぬける）。
-- TownWalkers は、PlayerBodies とほかの組との当たりの決まりを写して、自分どうしだけすりぬけるようにする。
-- 神さまやスパーの最中の組（PlayerBodies でも TownWalkers でもない組）の部品はさわらない
local BODY = "PlayerBodies"
local copied = false
local function copyRules()
	if copied or not S then
		return
	end
	copied = true
	pcall(function()
		local hasBody = false
		for _, g in PhysicsService:GetRegisteredCollisionGroups() do
			if g.name == BODY then
				hasBody = true
			end
		end
		for _, g in PhysicsService:GetRegisteredCollisionGroups() do
			if hasBody and g.name ~= S.COLLISION_GROUP then
				PhysicsService:CollisionGroupSetCollidable(S.COLLISION_GROUP, g.name, PhysicsService:CollisionGroupsAreCollidable(BODY, g.name))
			end
		end
		PhysicsService:CollisionGroupSetCollidable(S.COLLISION_GROUP, S.COLLISION_GROUP, false)
	end)
end

function SizeService.setWalker(player: Player, on: boolean)
	local character = player.Character
	if not character or not S then
		return
	end
	copyRules()
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			if on and (d.CollisionGroup == "Default" or d.CollisionGroup == BODY) then
				d.CollisionGroup = S.COLLISION_GROUP
			elseif not on and d.CollisionGroup == S.COLLISION_GROUP then
				d.CollisionGroup = BODY
			end
		end
	end
end

function SizeService.enabled(): boolean
	return started
end

function SizeService.init()
	if started or not S then
		return
	end
	started = true
	local ok, err = pcall(function()
		PhysicsService:RegisterCollisionGroup(S.COLLISION_GROUP)
		PhysicsService:CollisionGroupSetCollidable(S.COLLISION_GROUP, S.COLLISION_GROUP, false)
	end)
	if not ok then
		warn("[SizeService] 当たりの組を作れない: " .. tostring(err))
	end
	Remotes.TownSize.OnServerEvent:Connect(onAsk)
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
end

return SizeService
