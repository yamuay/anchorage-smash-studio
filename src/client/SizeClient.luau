--!strict
-- TOWN-REAL1X-002: 実寸の街だけの「大きく／小さく」ボタン（パソコンは Q）・カメラの遠さ・本人だけの画面のゆれ・距離でへる足音・
-- 大きな体のアニメーションの直し。試作 experiments/real_block/client/SizeClient.luau（METAVERSE-SIZE-001）を本編へ移した。
-- 送るのは Remotes.TownSize へ「切りかえたい」の 1 語（"toggle"）だけ。大きさを決めるのはサーバー（SizeService）。保存も記録もしない。
-- ボタンは街の中（Arena.inTown）だけに出す。ジムの中・スパーの間はサーバーが「変えられない」（BodySizeLocked）にする
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local SizeClient = {}

function SizeClient.init()
	local Shared = ReplicatedStorage:WaitForChild("Shared")
	local TownScale = require(Shared:WaitForChild("TownScale")) :: any
	local S = TownScale.SIZE
	if not S then
		return -- 実寸の街でない・大きさの切りかえを使わない（今までどおり）
	end
	local FT = TownScale.FIGHT
	local SizeRules = require(Shared:WaitForChild("SizeRules")) :: any
	local Arena = require(Shared:WaitForChild("Arena")) :: any
	local remote = (require(Shared:WaitForChild("Remotes")) :: any).TownSize :: RemoteEvent
	local TX = S.TEXT
	local player = Players.LocalPlayer

	------------------------------------------------------------------ ボタン
	local gui = Instance.new("ScreenGui")
	gui.Name = "TownSizeGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	local button = Instance.new("TextButton")
	button.Name = "SizeButton"
	button.AnchorPoint = Vector2.new(1, 1)
	button.Size = UDim2.fromOffset(78, 78)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 17
	-- I18N-FIT-001: 字をボタンに合わせてちぢめる（上限は今までの 17）。インドネシア語の Membesar（幅 82）が
	-- ボタン（PC 78・スマホ 64）からはみ出した（Studio 確認 2026-12-15）。日本語の「大きく」「小さく」は 17 のまま入る
	button.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = 17
	fit.MinTextSize = 9
	fit.Parent = button
	local pad = Instance.new("UIPadding") -- 丸いふちに字が当たらないように、左右を少しあける
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = button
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

	-- 右の列のボタン（通報〜ジョブ、はば 92）の左どなりのまん中。スマホはジャンプのボタンより上
	-- FIX-HUD-OVERLAP-001: 高さの低い横向きのスマホ（Galaxy A06 など）では、ボタンの下のはし（まわりの点の輪もふくむ）が、
	-- 街のモンコンの「必殺 ○○○」の帯（SmashHud の SpecialCharge。右から 163・下から 186 に、はば 133・高さ 20）に重なった（確認 2026-12-29）。
	-- 上には上の帯とミッションの帯があって上げられないので、その帯の左のはしより左へ よせる（高さは前と同じ）。
	-- 重ならない画面（パソコン・タブレット・たて持ち・高さのある横向き）は前と同じ場所
	local PILL_LEFT, PILL_TOP = 163, 186 -- SmashHud の places[chargePill] = corner(163, 186) と同じ数
	local RING = 12 -- 点の輪がボタンのはしから外へ出る長さ（0.62 × 64 ＋ 4.5 − 32）
	local function place()
		button.AnchorPoint = Vector2.new(1, 0.5)
		if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
			local h = gui.AbsoluteSize.Y
			local low = h > 0 and h <= 500 and h * 0.42 + 32 + RING + 4 > h - PILL_TOP
			button.Size = UDim2.fromOffset(64, 64)
			button.Position = UDim2.new(1, if low then -(PILL_LEFT + RING + 6) else -112, 0.42, 0)
			key.Visible = false
		else
			button.Size = UDim2.fromOffset(78, 78)
			button.Position = UDim2.new(1, -116, 0.45, 0)
			key.Visible = true
		end
		note.Position = UDim2.new(0, -8, 0.5, 15) -- ボタンの左に出す
		note.AnchorPoint = Vector2.new(1, 1)
	end
	place()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place) -- FIX-HUD-OVERLAP-001: 画面の向き・大きさが変わったら置き直す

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
	local GIANT_SECONDS = FT and FT.GIANT_SECONDS or 25
	local COOL_SECONDS = FT and FT.COOL_SECONDS or 40
	RunService.Heartbeat:Connect(function()
		local t = Workspace:GetServerTimeNow()
		local giantEnd = player:GetAttribute("BodyGiantEnd")
		local coolEnd = player:GetAttribute("BodyCoolEnd")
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
		local v = player:GetAttribute("BodyScale")
		return if type(v) == "number" then v else 1
	end
	local function sizing(): boolean
		return player:GetAttribute("BodySizing") == true
	end

	-- REST-GROW-001: サーバーの予定で大きくなっている最中（ボタンで取り消せる）
	local function auto(): boolean
		return player:GetAttribute("BodyAutoGrow") == true
	end

	-- ONBOARD-SIZE-001・RUSH-KEEP-001: はじめての体験の間と、はじめてのラッシュが終わるまでは、小さくしない（サーバーの SizeService と同じ条件）
	local function keepsBig(): boolean
		return scale() > 1
			and ((S.TRY_KEEP == true and player:GetAttribute("GiantTry") == true) or (S.RUSH_KEEP == true and player:GetAttribute("FirstGoal") == true)
				or player:GetAttribute("RushKeep") == true) -- RUSH-KEEP-002
	end

	local inTown = false -- 街の中だけボタンを出す（決めるのはサーバー）
	local function refresh()
		local giant = scale() > 1
		-- まちがえて 1 倍にもどらないように、keepsBig の間はボタンを出さない（サーバーも受けつけない）
		gui.Enabled = (inTown or giant or sizing()) and not keepsBig()
		local narrow = not giant and (os.clock() < narrowUntil or not roomy)
		local locked = player:GetAttribute("BodySizeLocked") == true
		button.Text = if giant or auto() then TX.shrink else TX.grow
		local grey = not auto() and (narrow or locked or sizing())
		button.BackgroundColor3 = if grey
			then Color3.fromRGB(120, 120, 120)
			elseif giant or auto() then Color3.fromRGB(40, 130, 220)
			else Color3.fromRGB(230, 120, 30)
		button.BackgroundTransparency = if grey then 0.35 else 0.1
		button.TextTransparency = if grey then 0.35 else 0
		note.Visible = narrow or locked
		note.Text = if locked then TX.locked
			elseif os.clock() < narrowUntil and refusal == "wait" then TX.wait
			else TX.narrow
	end

	local function ask()
		if sizing() and not auto() then
			return
		end
		if keepsBig() then -- ボタンを出していない間は、Q キーでも送らない
			return
		end
		remote:FireServer("toggle")
	end

	-- 入力: Input Action System（Q と、このボタン）。使えないときは、ボタンと Q を直接つなぐ
	local ok = pcall(function()
		local context = Instance.new("InputContext")
		context.Name = "TownSizeInput"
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
		if why == "narrow" or why == "wait" then -- wait = 当てられた・相手が近い・1 倍でいる時間
			refusal = why :: string
			narrowUntil = os.clock() + 2
			refresh()
			task.delay(2.05, refresh)
		elseif why == "locked" then
			refresh()
		end
	end)
	player:GetAttributeChangedSignal("BodyScale"):Connect(refresh)
	player:GetAttributeChangedSignal("BodySizing"):Connect(refresh)
	player:GetAttributeChangedSignal("BodySizeLocked"):Connect(refresh)
	player:GetAttributeChangedSignal("GiantTry"):Connect(refresh)
	player:GetAttributeChangedSignal("FirstGoal"):Connect(refresh)
	player:GetAttributeChangedSignal("RushKeep"):Connect(refresh)
	refresh()

	-- 0.4 秒ごとに、街の中かと、1 倍のときの足もとのあきを調べ、入らない所ではボタンを先に灰色にする
	task.spawn(function()
		while gui.Parent do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local was, wasTown = roomy, inTown
			roomy = true
			inTown = root ~= nil and Arena.inTown(root.Position)
			if character and inTown and scale() == 1 and not sizing() then
				-- TOWN-REALMAP-001: 地図どおりの街では、サーバーが近くの広い所をさがすので、先に灰色にしない
				roomy = Workspace:GetAttribute("RealMapLive") == true or SizeRules.fits(character, S.GIANT, S)
			end
			if roomy ~= was or inTown ~= wasTown then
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
	-- 1 倍のときは、ゲームのもとの範囲（StarterPlayer の値）にもどす
	local baseMin, baseMax = player.CameraMinZoomDistance, player.CameraMaxZoomDistance
	local function rangeFor(s: number)
		if s <= 1 then
			setRange(baseMin, baseMax)
		else
			setRange(S.CAMERA_MIN * s, math.min(S.CAMERA_MAX * s, S.CAMERA_CAP))
		end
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
	player:GetAttributeChangedSignal("BodyScale"):Connect(function()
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
	listener.Name = "TownSizeEars"
	local output = Instance.new("AudioDeviceOutput")
	output.Name = "TownSizeSpeaker"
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
		emitter.Name = "TownSizeStep"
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
			local big = (other:GetAttribute("BodyScale") or 1) :: number > 1 and other:GetAttribute("BodySizing") ~= true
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
