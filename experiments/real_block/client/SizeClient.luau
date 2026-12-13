--!strict
-- METAVERSE-SIZE-001: 「大きく／小さく」ボタン（パソコンは Q）・カメラの遠さ・本人だけの画面のゆれ・距離でへる足音。
-- 送るのは「切りかえたい」の 1 語（"toggle"）だけ。大きさを決めるのはサーバー（server/SizeService）。保存も記録もしない。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local SizeClient = {}

function SizeClient.init(spec: any)
	local S = spec.SIZE
	local shared = ReplicatedStorage:WaitForChild("RealBlock")
	local SizeRules = require(shared:WaitForChild("SizeRules")) :: any
	local remote = shared:WaitForChild("RealBlockSize", 30) :: RemoteEvent?
	if not remote then
		return
	end
	local player = Players.LocalPlayer

	------------------------------------------------------------------ ボタン
	local gui = Instance.new("ScreenGui")
	gui.Name = "RealBlockSizeGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local button = Instance.new("TextButton")
	button.Name = "SizeButton"
	button.AnchorPoint = Vector2.new(1, 1)
	button.Size = UDim2.fromOffset(78, 78)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 17
	button.TextColor3 = Color3.new(1, 1, 1)
	button.AutoButtonColor = true
	button.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 3
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = 0.2
	stroke.Parent = button
	local key = Instance.new("TextLabel")
	key.Name = "Key"
	key.BackgroundTransparency = 1
	key.AnchorPoint = Vector2.new(0.5, 0)
	key.Position = UDim2.new(0.5, 0, 1, 2)
	key.Size = UDim2.fromOffset(78, 16)
	key.Font = Enum.Font.GothamBold
	key.TextSize = 13
	key.TextColor3 = Color3.new(1, 1, 1)
	key.TextStrokeTransparency = 0.4
	key.Text = "Q"
	key.Parent = button
	local note = Instance.new("TextLabel")
	note.Name = "Note"
	note.AnchorPoint = Vector2.new(1, 1)
	note.Position = UDim2.new(1, 0, 0, -8)
	note.Size = UDim2.fromOffset(170, 30)
	note.BackgroundColor3 = Color3.new(0, 0, 0)
	note.BackgroundTransparency = 0.3
	note.Font = Enum.Font.GothamBold
	note.TextSize = 16
	note.TextColor3 = Color3.new(1, 1, 1)
	note.Visible = false
	note.Parent = button
	local noteCorner = Instance.new("UICorner")
	noteCorner.CornerRadius = UDim.new(0, 8)
	noteCorner.Parent = note
	gui.Parent = player:WaitForChild("PlayerGui")

	-- スマホはジャンプのボタンの左上（技のボタンを置く所の近く）、パソコンは右下
	local function place()
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			button.Position = UDim2.new(1, -150, 1, -118)
			key.Visible = false
		else
			button.Position = UDim2.new(1, -24, 1, -40)
			key.Visible = true
		end
	end
	place()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)

	-- METAVERSE-HP-001: ボタンのまわりの 12 この点の輪。たたかう中の 13 倍は「のこり」（へっていく）、
	-- そのあと 1 倍でいる間は「もどるまで」（ふえていく）を見せる。数字は出さない（設計書 3 章）
	local dots: { Frame } = {}
	for i = 1, 12 do
		local a = (i - 1) / 12 * 2 * math.pi
		local dot = Instance.new("Frame")
		dot.Name = "Dot" .. i
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Size = UDim2.fromOffset(9, 9)
		dot.Position = UDim2.new(0.5 + 0.62 * math.sin(a), 0, 0.5 - 0.62 * math.cos(a), 0)
		dot.BorderSizePixel = 0
		dot.Visible = false
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = dot
		dot.Parent = button
		dots[i] = dot
	end
	local GIANT_SECONDS = spec.FIGHT and spec.FIGHT.GIANT_SECONDS or 25
	local COOL_SECONDS = spec.FIGHT and spec.FIGHT.COOL_SECONDS or 40
	RunService.Heartbeat:Connect(function()
		local t = Workspace:GetServerTimeNow()
		local giantEnd = player:GetAttribute("RealBlockGiantEnd")
		local coolEnd = player:GetAttribute("RealBlockCoolEnd")
		local lit, color = -1, Color3.new(1, 1, 1)
		if type(giantEnd) == "number" then
			lit = math.ceil(math.clamp((giantEnd - t) / GIANT_SECONDS, 0, 1) * 12) -- のこり
			color = Color3.fromRGB(255, 200, 60)
		elseif type(coolEnd) == "number" and coolEnd > t then
			lit = math.floor(math.clamp(1 - (coolEnd - t) / COOL_SECONDS, 0, 1) * 12) -- もどるまで
			color = Color3.fromRGB(150, 220, 255)
		end
		for i, dot in dots do
			dot.Visible = lit >= 0
			dot.BackgroundColor3 = if i <= lit then color else Color3.fromRGB(60, 60, 60)
			dot.BackgroundTransparency = if i <= lit then 0 else 0.4
		end
	end)

	local narrowUntil = 0 -- サーバーに断られたあと、灰色にしておく時間
	local refusal = "narrow" -- 最後に断られた理由
	local roomy = true -- 先に調べた「あき」（見た目だけ。決めるのはサーバー）

	local function scale(): number
		local v = player:GetAttribute("RealBlockScale")
		return if type(v) == "number" then v else 1
	end
	local function sizing(): boolean
		return player:GetAttribute("RealBlockSizing") == true
	end

	-- METAVERSE-HP-001: 出現場所のまわり（あんしん区画）では大きくなれない（決めるのはサーバー。ここは先に灰色にするだけ）
	local inSafe = false
	local function refresh()
		local giant = scale() > 1
		local narrow = not giant and (os.clock() < narrowUntil or not roomy or inSafe)
		local locked = player:GetAttribute("RealBlockSizeLocked") == true
		button.Text = if giant then "小さく" else "大きく"
		local grey = narrow or locked or sizing()
		button.BackgroundColor3 = if grey
			then Color3.fromRGB(120, 120, 120)
			elseif giant then Color3.fromRGB(40, 130, 220)
			else Color3.fromRGB(230, 120, 30)
		button.BackgroundTransparency = if grey then 0.35 else 0.1
		button.TextTransparency = if grey then 0.35 else 0
		note.Visible = narrow or locked
		note.Text = if locked then "いまは かえられないよ"
			elseif inSafe or (os.clock() < narrowUntil and refusal == "safe") then "ここでは 大きく なれないよ"
			elseif os.clock() < narrowUntil and refusal == "wait" then "いまは 大きく なれないよ"
			else "ここでは せまいよ"
	end

	local function ask()
		if sizing() then
			return
		end
		remote:FireServer("toggle")
	end

	-- 入力: Input Action System（Q と、このボタン）。使えないときは、ボタンと Q を直接つなぐ
	local ok = pcall(function()
		local context = Instance.new("InputContext")
		context.Name = "RealBlockSizeInput"
		local action = Instance.new("InputAction")
		action.Name = "ToggleSize"
		action.Parent = context
		local keyBinding = Instance.new("InputBinding")
		keyBinding.Name = "Keyboard"
		keyBinding.KeyCode = Enum.KeyCode.Q
		keyBinding.Parent = action
		local touchBinding = Instance.new("InputBinding")
		touchBinding.Name = "Button"
		touchBinding.UIButton = button
		touchBinding.Parent = action
		action.Pressed:Connect(ask)
		context.Parent = gui
	end)
	if not ok then
		button.Activated:Connect(ask)
		UserInputService.InputBegan:Connect(function(input, processed)
			if not processed and input.KeyCode == Enum.KeyCode.Q then
				ask()
			end
		end)
	end

	remote.OnClientEvent:Connect(function(why: unknown)
		if why == "narrow" or why == "safe" or why == "wait" then -- METAVERSE-HP-001: safe = あんしん区画・wait = 当てられた・相手が近い・1 倍でいる時間
			refusal = why :: string
			narrowUntil = os.clock() + 2
			refresh()
			task.delay(2.05, refresh)
		elseif why == "locked" then
			refresh()
		end
	end)
	player:GetAttributeChangedSignal("RealBlockScale"):Connect(refresh)
	player:GetAttributeChangedSignal("RealBlockSizing"):Connect(refresh)
	player:GetAttributeChangedSignal("RealBlockSizeLocked"):Connect(refresh)
	refresh()

	-- 1 倍のとき、0.4 秒ごとに足もとのあきを調べ、入らない所ではボタンを先に灰色にする
	task.spawn(function()
		while gui.Parent do
			local character = player.Character
			local was, wasSafe = roomy, inSafe
			roomy = true
			inSafe = false
			if character and scale() == 1 and not sizing() then
				roomy = SizeRules.fits(character, S.GIANT, S)
				local spawn = Workspace:FindFirstChild("RealBlockSpawn", true) :: BasePart?
				local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if spec.FIGHT and spawn and root then
					local d = root.Position - spawn.Position
					inSafe = Vector2.new(d.X, d.Z).Magnitude <= spec.FIGHT.SAFE_RADIUS
				end
			end
			if roomy ~= was or inSafe ~= wasSafe then
				refresh()
			end
			task.wait(0.4)
		end
	end)

	------------------------------------------------------------------ カメラ
	-- 変わっている間は、カメラの遠さを大きさに合わせて動かす（体の中にカメラが入らないように）。終わったら、範囲を大きさに合わせる
	local function setRange(minimum: number, maximum: number)
		player.CameraMaxZoomDistance = math.max(maximum, player.CameraMinZoomDistance)
		player.CameraMinZoomDistance = minimum
		player.CameraMaxZoomDistance = maximum
	end
	local perScale: number? = nil -- 変わり始めたときの「遠さ ÷ 大きさ」
	local function rangeFor(s: number)
		setRange(S.CAMERA_MIN * s, math.min(S.CAMERA_MAX * s, S.CAMERA_CAP))
	end
	RunService.RenderStepped:Connect(function()
		local character = player.Character
		local camera = Workspace.CurrentCamera
		if not character or not camera then
			return
		end
		if sizing() then
			local now = character:GetScale()
			if not perScale then
				-- 頭からカメラまで（camera.Focus は、2026-12-13 の Play で頭から約 2.7 studs の所を返し、使えなかった）
				local head = character:FindFirstChild("Head") :: BasePart?
				local distance = if head then (camera.CFrame.Position - head.Position).Magnitude else 12.5 * now
				-- METAVERSE-HP-001: 1 倍で 8 studs より近くならないようにする（13 倍でビルの間にいるとカメラが体の近くまでよっていて、
				-- 足もとねらいや 25 秒で 1 倍にもどったとき、カメラが髪の中に入った・2026-12-13 の Play）
				perScale = math.max(distance / math.max(now, 1e-3), S.CAMERA_MIN * 16)
			end
			local zoom = (perScale :: number) * now
			setRange(zoom, zoom)
		elseif perScale then
			perScale = nil
			rangeFor(scale())
		end
	end)
	player.CharacterAdded:Connect(function()
		perScale = nil
		rangeFor(1)
	end)
	-- METAVERSE-HP-001: ジムの出口では、変わる時間なしで、すぐ 1 倍になる（SizeService.resetNow）。カメラの遠さも、すぐ 1 倍の近さへ
	player:GetAttributeChangedSignal("RealBlockScale"):Connect(function()
		if not sizing() and not perScale then
			local s = scale()
			setRange(12.5 * s, 12.5 * s)
			task.defer(rangeFor, s)
		end
	end)

	------------------------------------------------------------------ 大きい体の動き（アニメーションの位置の直し）
	-- 2026-12-13 の Play: ScaleTo で 13 倍にすると、アニメーションの位置（Root の Transform の移動）が 13 × 13 倍になり、
	-- 足が床の下 16〜28 studs まで下がった（アニメーションを止めると足は床の上 0.0）。関節は AnimationConstraint（Avatar Joint Upgrade）。
	-- そこで、どの人の体も、大きさが 1 でないあいだは、毎コマ物理の前に、関節の移動だけを大きさで割る
	-- （回転は変えない。best practices の「PreSimulation で Transform を書く」やり方。1 倍では何もしない）。
	-- 測った値: 13 倍で足の下 = 1.01 studs（1 倍の 0.08 × 13 ≒ 1.04 と同じ）。Roblox がこの二重の倍率を直したら、この直しは外す
	local joints: { [Model]: { AnimationConstraint } } = {}
	local function jointsOf(character: Model): { AnimationConstraint }
		local list = joints[character]
		if not list then
			local found: { AnimationConstraint } = {}
			for _, d in character:GetDescendants() do
				if d:IsA("AnimationConstraint") then
					table.insert(found, d)
				end
			end
			list = found
			joints[character] = found
			character.Destroying:Connect(function()
				joints[character] = nil
			end)
		end
		return list
	end
	-- Codex PR #337 P2: Animator が評価を省いたコマ（遠い人・見えていない人など）では、Transform は前のコマにこちらが書いた値のまま。
	-- そこでまた割ると、大きさで 2 回割ることになる。前のコマに書いた値と同じなら、そのコマは割らない（評価されたコマだけ直す）
	local written: { [AnimationConstraint]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
	local function same(a: CFrame, b: CFrame): boolean
		return (a.Position - b.Position).Magnitude < 1e-5 and a.Rotation:FuzzyEq(b.Rotation, 1e-5)
	end
	RunService.PreSimulation:Connect(function()
		for _, other in Players:GetPlayers() do
			local character = other.Character
			if character and character.Parent then
				local s = character:GetScale()
				if math.abs(s - 1) > 1e-3 then
					for _, joint in jointsOf(character) do
						local t = joint.Transform
						local last = written[joint]
						if last and same(t, last) then
							continue -- このコマは Animator が評価していない（もう直してある）
						end
						if t.Position.Magnitude > 1e-4 then
							local fixed = t.Rotation + t.Position / s
							joint.Transform = fixed
							written[joint] = fixed
						else
							written[joint] = nil
						end
					end
				end
			end
		end
	end)

	------------------------------------------------------------------ ゆれと足音
	-- 聞く耳はカメラ（AudioListener → 音の出口）。足音は 13 倍の体ごとに 1 つ（AudioPlayer → AudioEmitter）
	local listener = Instance.new("AudioListener")
	listener.Name = "RealBlockEars"
	local output = Instance.new("AudioDeviceOutput")
	output.Name = "RealBlockSpeaker"
	output.Parent = listener
	local wire = Instance.new("Wire")
	wire.SourceInstance = listener
	wire.TargetInstance = output
	wire.Parent = listener
	local function hangEars()
		local camera = Workspace.CurrentCamera
		if camera then
			listener.Parent = camera
		end
	end
	hangEars()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hangEars)

	type Feet = { emitter: AudioEmitter, sound: AudioPlayer, root: BasePart, wait: number }
	local feet: { [Model]: Feet } = {}
	local function feetOf(character: Model): Feet?
		local f = feet[character]
		if f and f.root.Parent then
			return f
		end
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return nil
		end
		local emitter = Instance.new("AudioEmitter")
		emitter.Name = "RealBlockStep"
		emitter:SetDistanceAttenuation({ [0] = 1, [S.STEP_HEAR.near] = 1, [S.STEP_HEAR.far] = 0 })
		local sound = Instance.new("AudioPlayer")
		sound.Asset = S.STEP_SOUND
		sound.PlaybackSpeed = 0.55
		sound.Volume = 1.4
		sound.Parent = emitter
		local link = Instance.new("Wire")
		link.SourceInstance = sound
		link.TargetInstance = emitter
		link.Parent = emitter
		emitter.Parent = root
		f = { emitter = emitter, sound = sound, root = root, wait = S.STEP_TIME * 0.5 }
		feet[character] = f
		character.Destroying:Connect(function()
			feet[character] = nil
		end)
		return f
	end

	local stepParams = RaycastParams.new()
	stepParams.FilterType = Enum.RaycastFilterType.Exclude
	stepParams.RespectCanCollide = true

	local shake = 0 -- のこりのゆれ（studs）
	local function thump(character: Model, strength: number)
		local f = feetOf(character)
		if f then
			f.sound.TimePosition = 0
			f.sound:Play()
		end
		if character == player.Character then
			shake = math.max(shake, S.SHAKE * strength)
		end
	end

	RunService.RenderStepped:Connect(function(dt: number)
		for _, other in Players:GetPlayers() do
			local character = other.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local big = (other:GetAttribute("RealBlockScale") or 1) :: number > 1 and other:GetAttribute("RealBlockSizing") ~= true
			if character and humanoid and big then
				-- Codex PR #337 P2: MoveDirection はほかの人の画面では 0 のままなので、根っこの水平の速さと、足の下に床があるかで決める
				local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local walking = false
				if root then
					local v = root.AssemblyLinearVelocity
					if Vector2.new(v.X, v.Z).Magnitude > S.STEP_MIN_SPEED and math.abs(v.Y) < S.STEP_MAX_FALL then
						stepParams.FilterDescendantsInstances = { character }
						local reach = humanoid.HipHeight + root.Size.Y / 2 + S.STEP_FLOOR_GAP * character:GetScale()
						walking = Workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), stepParams) ~= nil
					end
				end
				local f = feetOf(character)
				if f then
					if walking then
						f.wait -= dt
						if f.wait <= 0 then
							f.wait = S.STEP_TIME
							thump(character, 1)
						end
					else
						f.wait = S.STEP_TIME * 0.5
					end
				end
			end
		end
		-- 本人の画面のゆれ（Humanoid.CameraOffset を少しだけ動かし、すぐもどす）
		local own = player.Character
		local humanoid = own and own:FindFirstChildOfClass("Humanoid")
		if humanoid then
			if shake > 0.01 then
				humanoid.CameraOffset = Vector3.new((math.random() - 0.5) * shake, (math.random() - 0.5) * shake, 0)
				shake *= math.exp(-dt * 14)
			elseif humanoid.CameraOffset ~= Vector3.zero then
				humanoid.CameraOffset = Vector3.zero
				shake = 0
			end
		end
	end)

	-- 本人が 13 倍で着地したら、大きくゆれる
	local function watch(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if not humanoid then
			return
		end
		humanoid.StateChanged:Connect(function(_, new)
			if new == Enum.HumanoidStateType.Landed and scale() > 1 and not sizing() then
				thump(character, 2)
			end
		end)
	end
	player.CharacterAdded:Connect(watch)
	if player.Character then
		task.spawn(watch, player.Character)
	end
end

return SizeClient
