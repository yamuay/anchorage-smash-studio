-- GYM-005: 図面ベースのジムを「子どもが遊べる場所」にする仕掛け。見た目の躯体・設備（GymShell・GymProps・GymLights）の上に載せる。
--   1) モンコン台（MongkhonStand）＋ Prompt ＋ 目立つ吹き出し（FightReadyService が Prompt を有効にする）
--   2) サンドバッグをたたくと揺れる遊び（ProximityPrompt「たたく」。点数・外部通信・自由テキストなし。効果音は使わない）
--   3) リングの対戦床に印（FightFloor 属性。P1-SMASH-002 のリングアウト判定用）
-- 座標: Roblox 位置 = Config.GYM_PLAN.ORIGIN + GymPlan.planVector(X, 高さ, Y)（水平は √2 倍）。Config.GYM_PLAN.ENABLED が true のとき WorldBuilder が呼ぶ。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GymPlan = require(Shared.GymPlan)
local Arena = require(Shared.Arena)

local MPS = GymPlan.METERS_PER_STUD

local GymArena = {}

local HIT_WORDS = { "ドン！", "パンチ！", "いいね！", "ナイス！", "すごい！" } -- 子ども向けの短い言葉（ひらがな・カタカナ）
local HIT_COOLDOWN = 0.35 -- 連打しても 0.35 秒に 1 回（プレイヤーごと）
local SWING_KICK = 4.8 -- たたいたときの初速（ラジアン/秒）。最大の振れ幅は約 0.55 ラジアン（約 31°）
local SWING_OMEGA = 2 * math.pi * 1.1 -- 揺れの速さ（1.1 往復/秒）
local SWING_DAMPING = 0.38 -- 減衰（約 2 秒で止まる）
local SWING_MAX = 0.85 -- 連打しても振れ幅はこの角度まで
local CHAIN_TOP_HEIGHT = 2.55 -- 鎖の上端（床から・m）。サンドバッグの Pivot は床の中心

local function planToWorld(X, h, Y)
	return Config.GYM_PLAN.ORIGIN + GymPlan.planVector(X, h, Y)
end

-- モンコン台。灰色の台＋目印の赤いモンコン形＋吹き出し。Prompt は無効のまま作る（FightReadyService が有効にする）
local function buildStand(parent)
	local pos = planToWorld(GymPlan.STAND[1], 0, GymPlan.STAND[2])
	local stand = Instance.new("Part")
	stand.Name = "MongkhonStand"
	stand.Anchored = true
	stand.Size = Vector3.new(0.6, 0.9, 0.6) / MPS
	stand.Color = Color3.fromRGB(150, 155, 160)
	stand.Material = Enum.Material.SmoothPlastic
	stand.CFrame = CFrame.new(pos + Vector3.new(0, stand.Size.Y / 2, 0))
	stand:SetAttribute("PlaceholderFor", "P1-SMASH-002") -- 位置は図面にない仮置き（Z-Podium）
	stand.Parent = parent

	-- 目印: 台の上のモンコン。玉は吹き出しの付け先（P2-MONGKOL-001 から見えない・輪は下で作る）
	local guard = Instance.new("Part")
	guard.Name = "MongkhonIcon"
	guard.Anchored = true
	guard.CanCollide = false
	guard.CanQuery = false
	guard.Shape = Enum.PartType.Ball
	guard.Size = Vector3.new(0.34, 0.2, 0.34) / MPS
	guard.Color = Color3.fromRGB(255, 120, 150)
	guard.Material = Enum.Material.Neon
	guard.CFrame = CFrame.new(pos + Vector3.new(0, stand.Size.Y + guard.Size.Y / 2 + 0.05, 0))
	guard.Parent = parent
	-- P2-MONGKOL-001: 目印を本物のモンコン（頭にかける輪）の形にする（マウスガードの形はまちがい・設計 3 章 M1）。
	-- 赤い玉は見えなくして、吹き出しの付け先にだけ使う。輪は台の上（高い所）に置く＝床に置かない（M4）
	local MG = Config.SMASH.MONGKOL
	if MG and MG.ENABLED == true then
		guard.Transparency = 1
		local ring = Instance.new("Model")
		ring.Name = "MongkhonRing"
		local MongkolService = require(script.Parent.MongkolService)
		MongkolService.buildRing(ring, guard.CFrame, guard.Size.X * 0.55, MG.HEAD.THICK * 1.3, MG.HEAD.SEGMENTS, nil)
		ring.Parent = parent
	end

	-- 吹き出し（遠くからも見える）。固定の短い言葉だけ
	local gui = Instance.new("BillboardGui")
	gui.Name = "MongkhonHint"
	gui.Adornee = guard
	gui.Size = UDim2.fromOffset(170, 36) -- 「モンコンを つけよう！」が 1 行に収まる幅（スマホで大きすぎたので 250x56 から小さく。着けたあと・試合中はクライアントが消す）
	gui.StudsOffset = Vector3.new(0, 2.2, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 45
	gui.Parent = guard
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(255, 250, 240)
	label.BackgroundTransparency = 0.05
	label.Text = "モンコンを着けよう！"
	label.TextColor3 = Color3.fromRGB(30, 40, 70)
	label.Font = Enum.Font.SourceSansBold
	label.TextScaled = true
	label.Parent = gui
	Instance.new("UICorner", label).CornerRadius = UDim.new(0, 14)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(250, 200, 40)
	stroke.Thickness = 3
	stroke.Parent = label

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MongkhonPrompt"
	prompt.ActionText = Config.SMASH.TEXT.prompt_action
	prompt.ObjectText = Config.SMASH.TEXT.prompt_object
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Enabled = false -- FightReadyService が有効にする
	prompt.Parent = stand
	return stand
end

-- 観戦席（P1-SMASH-003）。ストック 0 の人が、試合が終わるまで見ている場所。低い青いマットと看板（固定の短い言葉）
local function buildSpectatorSeat(parent)
	local pos = Arena.spectatorPosition()
	if not pos then
		return
	end
	local seat = Instance.new("Part")
	seat.Name = "SpectatorSeat"
	seat.Anchored = true
	seat.Size = Vector3.new(1.2, 0.25, 1.2) / MPS
	seat.Color = Color3.fromRGB(70, 130, 230)
	seat.Material = Enum.Material.SmoothPlastic
	seat.CFrame = CFrame.new(pos + Vector3.new(0, seat.Size.Y / 2, 0))
	seat:SetAttribute("PlaceholderFor", "P1-SMASH-003") -- 位置は図面にない仮置き
	seat.Parent = parent
	local gui = Instance.new("BillboardGui")
	gui.Name = "SpectatorHint"
	gui.Adornee = seat
	gui.Size = UDim2.fromOffset(150, 40)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.MaxDistance = 50
	gui.Parent = seat
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(255, 250, 240)
	label.BackgroundTransparency = 0.05
	label.Text = Config.SMASH.TEXT.spectate_label
	label.TextColor3 = Color3.fromRGB(30, 40, 70)
	label.Font = Enum.Font.SourceSansBold
	label.TextScaled = true
	label.Parent = gui
	Instance.new("UICorner", label).CornerRadius = UDim.new(0, 12)
end

local bags = {} -- 揺らせるサンドバッグ: { position = 吊るしてある位置（床の中心）, hitBy = function(player) }

-- サンドバッグ 1 本を「たたくと揺れる」ようにする。揺れは鎖の上端を軸にした減衰振動（サーバーが Pivot を動かす）
local function makeSwingable(model)
	local bag = model:FindFirstChild("Bag", true) -- FBX の読み込みで段が挟まっても見つかるように再帰で探す
	if not bag then
		return
	end
	local base = model:GetPivot()
	local top = base.Position + Vector3.new(0, CHAIN_TOP_HEIGHT / MPS, 0)
	local lastHit = setmetatable({}, { __mode = "k" }) -- [player] = os.clock()。退出したプレイヤーは自動で消える（弱いキー）
	-- 揺れの状態: 回転ベクトル（軸×角度）と角速度。たたくたびに初速を足すので、揺れの途中で連打しても、
	-- 今の振れから続けて大きくなるだけで、急に元の位置へ戻らない。接続は揺れている間だけ 1 本
	local rot = Vector3.zero
	local vel = Vector3.zero
	local conn = nil

	-- 近づいて「たたく」
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HitPrompt"
	prompt.ActionText = "たたく"
	prompt.ObjectText = "サンドバッグ"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = bag

	-- 星のきらきら（一瞬だけ・テクスチャは Roblox 標準）
	local attachment = Instance.new("Attachment")
	attachment.Position = Vector3.new(0, 0.3 / MPS, 0)
	attachment.Parent = bag
	local sparks = Instance.new("ParticleEmitter")
	sparks.Rate = 0
	sparks.Lifetime = NumberRange.new(0.4, 0.7)
	sparks.Speed = NumberRange.new(8, 14)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 140, 60))
	sparks.LightEmission = 0.8
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Parent = attachment

	local function step(dt)
		-- 減衰つきのバネ: 加速度 = -ω²·回転 - 2ζω·角速度
		local acc = -(SWING_OMEGA * SWING_OMEGA) * rot - 2 * SWING_DAMPING * SWING_OMEGA * vel
		vel += acc * dt
		rot += vel * dt
		local angle = rot.Magnitude
		if angle > SWING_MAX then
			rot = rot.Unit * SWING_MAX
		end
		if rot.Magnitude < 0.002 and vel.Magnitude < 0.02 then
			rot, vel = Vector3.zero, Vector3.zero
			model:PivotTo(base) -- 元の位置にぴたりと戻す
			if conn then
				conn:Disconnect()
				conn = nil
			end
			return
		end
		local axis = rot.Unit
		model:PivotTo(CFrame.new(top) * CFrame.fromAxisAngle(axis, rot.Magnitude) * CFrame.new(-top) * base)
	end

	local function swing(dirFromPlayer)
		-- 回転軸: 底が dirFromPlayer（手前から奥）の向きへ振れる向き（dir × 上）
		local axis = dirFromPlayer:Cross(Vector3.yAxis)
		if axis.Magnitude < 1e-3 then
			axis = Vector3.xAxis
		end
		vel += axis.Unit * SWING_KICK
		if not conn then
			conn = RunService.Heartbeat:Connect(step)
		end
	end

	local function popWord()
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(120, 44)
		gui.StudsOffset = Vector3.new(0, 1.5, 0)
		gui.AlwaysOnTop = true
		gui.Adornee = bag
		gui.Parent = bag
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = HIT_WORDS[math.random(#HIT_WORDS)]
		label.TextColor3 = Color3.fromRGB(255, 225, 80)
		label.TextStrokeColor3 = Color3.fromRGB(120, 40, 20)
		label.TextStrokeTransparency = 0
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.Parent = gui
		TweenService:Create(gui, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, 3.2, 0) }):Play()
		TweenService:Create(label, TweenInfo.new(0.7), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.delay(0.8, function()
			gui:Destroy()
		end)
	end

	-- たたかれた（「たたく」ボタン・モンコンを着けた人の技）。位置はサーバーが見ているキャラの位置。戻り値: 揺らしたか
	local function hitBy(player)
		local now = os.clock()
		if lastHit[player] and now - lastHit[player] < HIT_COOLDOWN then
			return false
		end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then
			return false
		end
		lastHit[player] = now
		local d = base.Position - hrp.Position
		local dir = Vector3.new(d.X, 0, d.Z)
		dir = dir.Magnitude > 0.01 and dir.Unit or Vector3.zAxis
		swing(dir)
		popWord()
		sparks:Emit(10)
		return true
	end

	prompt.Triggered:Connect(hitBy)
	table.insert(bags, { position = base.Position, hitBy = hitBy })
end

-- モンコンを着けた人の技がサンドバッグに届いたら揺らす（SmashCombatService が、技が当たる瞬間に呼ぶ）。
-- 判定はサーバーだけ: サーバーが見ているキャラの位置と向きで、届く距離（reach・studs）と正面の向き（coneDot）を確かめる。
-- 見た目だけ（ゲージ・ストック・試合には関係しない）。戻り値: 揺らした本数
function GymArena.strikeBags(player, reach, coneDot)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return 0
	end
	local look = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	local count = 0
	for _, entry in ipairs(bags) do
		local d = entry.position - hrp.Position
		local flat = Vector3.new(d.X, 0, d.Z)
		if flat.Magnitude <= reach and math.abs(d.Y) <= 6 and (flat.Magnitude < 0.5 or flat.Unit:Dot(look) >= coneDot) then
			if entry.hitBy(player) then
				count += 1
			end
		end
	end
	return count
end

-- parent: SmashWorld。propsFolder: GymProps の Folder（GymProps.build の戻り値・無ければ nil）
function GymArena.build(parent, propsFolder)
	table.clear(bags)
	if propsFolder then
		for _, m in ipairs(propsFolder:GetChildren()) do
			if m.Name:find("^sandbag_%d") then
				makeSwingable(m)
			elseif m.Name:find("^ring_") and Arena.planPrimary() then
				local mat = m:FindFirstChild("Ring_Mat", true)
				if mat then
					mat:SetAttribute("FightFloor", true) -- P1-SMASH-002: ここから外れたらリングアウト
				end
			end
		end
	end
	-- モンコン台は、図面ベースのジムが遊ぶ場所のときだけ（Cluster 版にはその台がある）
	if Arena.planPrimary() then
		buildStand(parent)
		buildSpectatorSeat(parent)
	end
end

return GymArena
