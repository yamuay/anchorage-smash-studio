--!strict
-- METAVERSE-HP-001: 実寸の街の試作だけの、たたかうボタン・技のボタン・HP の帯・相手の HP・「ひと休み！」・「もう一回」・足もとの輪。
-- 送るのは意図だけ（"fight"・"attack" と技の名前・"again"）。当たったか・HP・ふっとびはサーバー（server/FightService）が決める。保存も記録もしない。
-- 名前・数・順位は出さない。たたかう中の子の頭の上には赤い輪（だれと当たるかが見て分かるように・本編のモンコンのかわり。
-- 頭に巻く形は、帽子や髪にかくれて見えなかった・2026-12-13 の Play）
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local FightClient = {}

function FightClient.init(spec: any)
	local F = spec.FIGHT
	local T = F.TEXT
	local shared = ReplicatedStorage:WaitForChild("RealBlock")
	local remote = shared:WaitForChild("RealBlockFight", 30) :: RemoteEvent?
	if not remote then
		return
	end
	local player = Players.LocalPlayer

	local gui = Instance.new("ScreenGui")
	gui.Name = "RealBlockFightGui"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets

	local function roundButton(name: string, text: string, size: number, color: Color3, key: string): TextButton
		local b = Instance.new("TextButton")
		b.Name = name
		b.AnchorPoint = Vector2.new(1, 1)
		b.Size = UDim2.fromOffset(size, size)
		b.BackgroundColor3 = color
		b.BackgroundTransparency = 0.1
		b.Font = Enum.Font.GothamBold
		b.TextSize = if utf8.len(text) and (utf8.len(text) :: number) > 4 then 13 else 16
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Text = text
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = b
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Thickness = 3
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Transparency = 0.2
		stroke.Parent = b
		local k = Instance.new("TextLabel")
		k.Name = "Key"
		k.BackgroundTransparency = 1
		k.AnchorPoint = Vector2.new(0.5, 0)
		k.Position = UDim2.new(0.5, 0, 1, 2)
		k.Size = UDim2.fromOffset(size, 16)
		k.Font = Enum.Font.GothamBold
		k.TextSize = 13
		k.TextColor3 = Color3.new(1, 1, 1)
		k.TextStrokeTransparency = 0.4
		k.Text = key
		k.Parent = b
		b.Parent = gui
		return b
	end

	local fightButton = roundButton("FightButton", T.fight, 70, Color3.fromRGB(70, 170, 90), "R")
	local moves = {
		{ id = "jab", key = Enum.KeyCode.Z, label = "Z", color = Color3.fromRGB(70, 140, 230) },
		{ id = "frontKick", key = Enum.KeyCode.X, label = "X", color = Color3.fromRGB(60, 170, 110) },
		{ id = "smashKick", key = Enum.KeyCode.C, label = "C", color = Color3.fromRGB(235, 140, 40) },
	}
	local moveButtons: { [string]: TextButton } = {}
	for _, m in moves do
		moveButtons[m.id] = roundButton("Move_" .. m.id, T[m.id], 62, m.color, m.label)
	end

	-- 自分の HP（左上の緑の帯・たたかう中だけ）
	local hpFrame = Instance.new("Frame")
	hpFrame.Name = "MyHP"
	hpFrame.Position = UDim2.fromOffset(14, 58)
	hpFrame.Size = UDim2.fromOffset(200, 18)
	hpFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	hpFrame.BackgroundTransparency = 0.3
	hpFrame.Visible = false
	local hpCorner = Instance.new("UICorner")
	hpCorner.CornerRadius = UDim.new(0, 9)
	hpCorner.Parent = hpFrame
	local hpStroke = Instance.new("UIStroke")
	hpStroke.Color = Color3.new(1, 1, 1)
	hpStroke.Thickness = 2
	hpStroke.Parent = hpFrame
	local hpFill = Instance.new("Frame")
	hpFill.Name = "Fill"
	hpFill.BackgroundColor3 = Color3.fromRGB(80, 220, 100)
	hpFill.Size = UDim2.fromScale(1, 1)
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 9)
	fillCorner.Parent = hpFill
	hpFill.Parent = hpFrame
	hpFrame.Parent = gui

	-- 「もう一回」（守られている子だけ。押すと守りが解け、また当たるようになる）
	local again = Instance.new("TextButton")
	again.Name = "AgainButton"
	again.AnchorPoint = Vector2.new(0, 0)
	again.Position = UDim2.fromOffset(14, 86)
	again.Size = UDim2.fromOffset(120, 40)
	again.BackgroundColor3 = Color3.fromRGB(240, 170, 40)
	again.Font = Enum.Font.GothamBold
	again.TextSize = 18
	again.TextColor3 = Color3.new(1, 1, 1)
	again.Text = T.again
	again.Visible = false
	local againCorner = Instance.new("UICorner")
	againCorner.CornerRadius = UDim.new(0, 10)
	againCorner.Parent = again
	again.Parent = gui

	-- 「ひと休み！」（本人の画面だけ）
	local restLabel = Instance.new("TextLabel")
	restLabel.Name = "Rest"
	restLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	restLabel.Position = UDim2.fromScale(0.5, 0.4)
	restLabel.Size = UDim2.fromOffset(360, 80)
	restLabel.BackgroundTransparency = 1
	restLabel.Font = Enum.Font.GothamBlack
	restLabel.TextSize = 54
	restLabel.TextColor3 = Color3.new(1, 1, 1)
	restLabel.TextStrokeTransparency = 0.2
	restLabel.Text = T.rest
	restLabel.Visible = false
	restLabel.Parent = gui

	gui.Parent = player:WaitForChild("PlayerGui")

	-- 置き場所: スマホはジャンプのボタンのまわり、パソコンは右下の「大きく」の左と上
	local function place()
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		if touch then
			fightButton.Position = UDim2.new(1, -236, 1, -36)
			moveButtons.jab.Position = UDim2.new(1, -24, 1, -200)
			moveButtons.frontKick.Position = UDim2.new(1, -96, 1, -224)
			moveButtons.smashKick.Position = UDim2.new(1, -168, 1, -246)
		else
			fightButton.Position = UDim2.new(1, -116, 1, -44)
			moveButtons.jab.Position = UDim2.new(1, -24, 1, -172)
			moveButtons.frontKick.Position = UDim2.new(1, -100, 1, -172)
			moveButtons.smashKick.Position = UDim2.new(1, -176, 1, -172)
		end
		for _, b in { fightButton, moveButtons.jab, moveButtons.frontKick, moveButtons.smashKick } do
			(b:FindFirstChild("Key") :: TextLabel).Visible = not touch
		end
	end
	place()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)

	local function fighting(): boolean
		return player:GetAttribute("RealBlockFighting") == true
	end

	local function refresh()
		local on = fighting()
		fightButton.Text = if on then T.stop else T.fight
		fightButton.BackgroundColor3 = if on then Color3.fromRGB(190, 60, 60) else Color3.fromRGB(70, 170, 90)
		for _, b in moveButtons do
			b.Visible = on
		end
		hpFrame.Visible = on
		local hp = player:GetAttribute("RealBlockHP")
		local frac = if type(hp) == "number" then math.clamp(hp / F.HP, 0, 1) else 1
		hpFill.Size = UDim2.fromScale(frac, 1)
		hpFill.Visible = frac > 0
		hpFill.BackgroundColor3 = if frac > 0.5 then Color3.fromRGB(80, 220, 100) elseif frac > 0.25 then Color3.fromRGB(240, 200, 50) else Color3.fromRGB(240, 90, 70)
		again.Visible = player:GetAttribute("RealBlockProtected") == true
	end
	for _, name in { "RealBlockFighting", "RealBlockHP", "RealBlockProtected" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()

	-- 入力（Input Action System。使えないときは、ボタンとキーを直接つなぐ）
	local function bind(name: string, key: Enum.KeyCode, button: GuiButton, fn: () -> ())
		local ok = pcall(function()
			local context = Instance.new("InputContext")
			context.Name = "RealBlockFight_" .. name
			local action = Instance.new("InputAction")
			action.Name = name
			action.Parent = context
			local kb = Instance.new("InputBinding")
			kb.KeyCode = key
			kb.Parent = action
			local tb = Instance.new("InputBinding")
			tb.UIButton = button
			tb.Parent = action
			action.Pressed:Connect(fn)
			context.Parent = gui
		end)
		if not ok then
			button.Activated:Connect(fn)
			UserInputService.InputBegan:Connect(function(input, processed)
				if not processed and input.KeyCode == key then
					fn()
				end
			end)
		end
	end
	bind("Fight", Enum.KeyCode.R, fightButton, function()
		remote:FireServer("fight")
	end)
	for _, m in moves do
		bind("Move_" .. m.id, m.key, moveButtons[m.id], function()
			if fighting() then
				remote:FireServer("attack", m.id)
			end
		end)
	end
	again.Activated:Connect(function()
		remote:FireServer("again")
	end)

	------------------------------------------------------------------ 相手の HP（最後に打ち合った相手の頭の上に 5 秒・自分の画面だけ）
	local foe: Player? = nil
	local foeUntil = 0
	local board = Instance.new("BillboardGui")
	board.Name = "RealBlockFoeHP"
	board.Size = UDim2.fromOffset(90, 12)
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.Enabled = false
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	back.BackgroundTransparency = 0.2
	back.Parent = board
	local backStroke = Instance.new("UIStroke")
	backStroke.Color = Color3.new(1, 1, 1)
	backStroke.Thickness = 1.5
	backStroke.Parent = back
	local foeFill = Instance.new("Frame")
	foeFill.BackgroundColor3 = Color3.fromRGB(80, 220, 100)
	foeFill.BorderSizePixel = 0
	foeFill.Size = UDim2.fromScale(1, 1)
	foeFill.Parent = back
	board.ResetOnSpawn = false
	board.Parent = player:WaitForChild("PlayerGui") -- Adornee つきの BillboardGui は PlayerGui の直下で出る（ScreenGui の中では出ない）

	------------------------------------------------------------------ はちまき（たたかう中の子）と足もとの輪（足もとねらいの回数）
	local bands: { [Player]: BillboardGui } = {}
	local rings: { [Player]: { BasePart } } = {}
	local holder = Instance.new("Folder")
	holder.Name = "RealBlockFightLocal"
	holder.Parent = Workspace.CurrentCamera or Workspace

	local function clearRings(p: Player)
		for _, r in rings[p] or {} do
			r:Destroy()
		end
		rings[p] = nil
	end

	RunService.RenderStepped:Connect(function()
		local clock = os.clock()
		for _, other in Players:GetPlayers() do
			local character = other.Character
			local head = character and character:FindFirstChild("Head") :: BasePart?
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local visible = head ~= nil and head.Transparency < 1
			-- たたかう中の印（頭の上の赤い輪・すべての人の画面）
			local onFight = other:GetAttribute("RealBlockFighting") == true and visible
			local band = bands[other]
			if onFight and head then
				if not band then
					local b = Instance.new("BillboardGui")
					b.Name = "FightMark"
					b.Size = UDim2.fromOffset(26, 26)
					b.AlwaysOnTop = false
					b.LightInfluence = 0
					local ring = Instance.new("Frame")
					ring.Size = UDim2.fromScale(1, 1)
					ring.BackgroundTransparency = 1
					local rc = Instance.new("UICorner")
					rc.CornerRadius = UDim.new(0.5, 0)
					rc.Parent = ring
					local rs = Instance.new("UIStroke")
					rs.Color = Color3.fromRGB(230, 40, 40)
					rs.Thickness = 5
					rs.Parent = ring
					ring.Parent = b
					b.Parent = holder
					bands[other] = b
					band = b
				end
				local hb = band :: BillboardGui
				hb.Adornee = head
				hb.StudsOffsetWorldSpace = Vector3.new(0, head.Size.Y * 1.7, 0)
			elseif band then
				band:Destroy()
				bands[other] = nil
			end
			-- 足もとの輪（6 秒のうちに当たった回数だけ。3 回で 1 倍にもどる）
			local count = other:GetAttribute("RealBlockWobble")
			local n = if type(count) == "number" and visible then math.floor(count) else 0
			local list = rings[other]
			if n > 0 and root and humanoid and character then
				-- 輪 1 つ = 細い板 SEGMENTS まい（Cylinder の部品は円ばんになり、輪に見えなかった・2026-12-13 のスマホ表示）
				local SEGMENTS = 20
				if not list or #list ~= n * SEGMENTS then
					clearRings(other)
					local made = {}
					for k = 1, n * SEGMENTS do
						local r = Instance.new("Part")
						r.Name = "Wobble"
						r.Anchored = true
						r.CanCollide, r.CanTouch, r.CanQuery = false, false, false
						r.CastShadow = false
						r.Material = Enum.Material.Neon
						r.Color = Color3.fromRGB(255, 210, 60)
						r.Parent = holder
						made[k] = r
					end
					rings[other] = made
					list = made
				end
				local scale = character:GetScale()
				local foot = root.Position.Y - (humanoid.HipHeight + root.Size.Y / 2)
				local center = Vector3.new(root.Position.X, 0, root.Position.Z)
				for k, r in list :: { BasePart } do
					local i = (k - 1) // SEGMENTS + 1 -- 何番目の輪か
					local j = (k - 1) % SEGMENTS
					local radius = (1.3 + 0.7 * i) * scale
					local a = (j + 0.5) / SEGMENTS * 2 * math.pi
					local pos = center + Vector3.new(math.cos(a) * radius, foot + 0.12 * scale * i, math.sin(a) * radius)
					r.Size = Vector3.new(0.18 * scale, 0.12 * scale, 2 * math.pi * radius / SEGMENTS * 0.8)
					r.Transparency = 0.25 + 0.25 * math.sin(clock * 8 + i)
					r.CFrame = CFrame.lookAt(pos, pos + Vector3.new(-math.sin(a), 0, math.cos(a)))
				end			elseif list then
				clearRings(other)
			end
		end
		for p, b in bands do
			if p.Parent ~= Players then
				b:Destroy()
				bands[p] = nil
			end
		end
		-- 相手の HP
		local f = foe
		local fChar = f and f.Character
		local fHead = fChar and fChar:FindFirstChild("Head") :: BasePart?
		if f and fChar and fHead and clock < foeUntil and fHead.Transparency < 1 and f:GetAttribute("RealBlockFighting") == true then
			board.Adornee = fHead
			board.StudsOffsetWorldSpace = Vector3.new(0, fHead.Size.Y * 1.4, 0)
			local hp = f:GetAttribute("RealBlockHP")
			local frac = if type(hp) == "number" then math.clamp(hp / F.HP, 0, 1) else 1
			foeFill.Size = UDim2.fromScale(frac, 1)
			foeFill.BackgroundColor3 = if frac > 0.5 then Color3.fromRGB(80, 220, 100) elseif frac > 0.25 then Color3.fromRGB(240, 200, 50) else Color3.fromRGB(240, 90, 70)
			board.Enabled = true
		else
			board.Enabled = false
		end
	end)

	remote.OnClientEvent:Connect(function(kind: unknown, data: unknown)
		if kind == "foe" and typeof(data) == "Instance" and (data :: Instance):IsA("Player") then
			foe = data :: Player
			foeUntil = os.clock() + F.FOE_SECONDS
		elseif kind == "rest" then
			restLabel.Visible = true
			task.delay(F.REST_SECONDS + 0.4, function()
				restLabel.Visible = false
			end)
		end
	end)
end

return FightClient
