-- ロビー・サンドバッグ・入場ステージをコードで作る（Studio での配置作業なしで遊べるように）。
-- 明るいスタジオ。暗い地下・流血・武器はなし。「道場」ではなく「スタジオ」。
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local WorldBuilder = {}

local W = Config.WORLD
local rng = Random.new()

local function mk(parent, name, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function signText(part, face, text, textColor, pixelsPerStud)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud or 25
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = textColor or Color3.new(1, 1, 1)
	label.TextScaled = true
	label.TextWrapped = true
	label.Font = Enum.Font.SourceSansBold
	label.Parent = gui
	return label
end

function WorldBuilder.lobbyCF()
	local p = W.LOBBY + Vector3.new(rng:NextInteger(-8, 8), 4, rng:NextInteger(-4, 4))
	return CFrame.lookAt(p, p + Vector3.new(0, 0, -1))
end

local function makeGate(parent, name, label, color, pos, action, onGate)
	local model = Instance.new("Model")
	model.Name = "Gate_" .. name
	model.Parent = parent
	local light = color:Lerp(Color3.new(1, 1, 1), 0.35)
	local pad = mk(model, "Pad", Vector3.new(14, 0.3, 10), CFrame.new(pos.X, 0.15, pos.Z), light)
	mk(model, "PostL", Vector3.new(1.2, 12, 1.2), CFrame.new(pos.X - 7, 6, pos.Z - 4), color)
	mk(model, "PostR", Vector3.new(1.2, 12, 1.2), CFrame.new(pos.X + 7, 6, pos.Z - 4), color)
	local top = mk(model, "Top", Vector3.new(16, 4, 1.4), CFrame.new(pos.X, 12, pos.Z - 4), color)
	signText(top, Enum.NormalId.Back, label, Color3.new(1, 1, 1), 30)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "はいる"
	prompt.ObjectText = label
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = pad
	prompt.Triggered:Connect(function(player)
		onGate(player, action)
	end)
	return model
end

local function carpet(parent, a, b, width, color)
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local cf = CFrame.lookAt(Vector3.new(mid.X, 0.12, mid.Z), Vector3.new(b.X, 0.12, b.Z))
	mk(parent, "Carpet", Vector3.new(width, 0.2, len), cf, color)
	mk(parent, "CarpetCorner", Vector3.new(width, 0.2, width), CFrame.new(b.X, 0.12, b.Z), color)
end

local function buildBagStations(root, stations)
	local arena = Instance.new("Folder")
	arena.Name = "BagArena"
	arena.Parent = root
	local colors = {
		Color3.fromRGB(230, 70, 70),
		Color3.fromRGB(60, 130, 230),
		Color3.fromRGB(250, 200, 40),
		Color3.fromRGB(70, 190, 100),
	}
	local len = 8
	mk(
		arena,
		"ArenaFloor",
		Vector3.new(36, 0.2, 64),
		CFrame.new(W.BAG_X + 4, 0.1, 32),
		Color3.fromRGB(70, 90, 140)
	)
	for i, z in ipairs(W.BAG_Z) do
		local color = colors[i]
		mk(
			arena,
			"StationPad" .. i,
			Vector3.new(7, 0.2, 7),
			CFrame.new(W.BAG_STAND_X, 0.25, z),
			color
		)
		mk(arena, "PostA" .. i, Vector3.new(0.6, 10.6, 0.6), CFrame.new(W.BAG_X, 5.3, z - 3.5), color)
		mk(arena, "PostB" .. i, Vector3.new(0.6, 10.6, 0.6), CFrame.new(W.BAG_X, 5.3, z + 3.5), color)
		mk(arena, "Beam" .. i, Vector3.new(0.6, 0.6, 7.6), CFrame.new(W.BAG_X, 10.3, z), color)
		local sign = mk(arena, "Sign" .. i, Vector3.new(0.3, 2.2, 4), CFrame.new(W.BAG_X, 12.8, z), color)
		signText(sign, Enum.NormalId.Right, tostring(i) .. "ばん", Color3.new(1, 1, 1), 40)

		local pivot = CFrame.new(W.BAG_X, 10, z)
		local rest = pivot * CFrame.new(0, -len / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
		local bag = mk(
			arena,
			"Bag" .. i,
			Vector3.new(len, 3, 3),
			rest,
			Color3.fromRGB(190, 60, 60),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Rate = 0
		emitter.Lifetime = NumberRange.new(0.3, 0.6)
		emitter.Speed = NumberRange.new(12, 20)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Size = NumberSequence.new(0.7, 0)
		emitter.LightEmission = 1
		emitter.Parent = bag

		local stand = Vector3.new(W.BAG_STAND_X, 3.5, z)
		stations[i] = {
			stand = CFrame.lookAt(stand, stand + Vector3.new(-1, 0, 0)),
			bag = bag,
			pivot = pivot,
			rest = rest,
			len = len,
			emitter = emitter,
		}
	end
end

local function buildStage(root)
	local stage = Instance.new("Folder")
	stage.Name = "Stage"
	stage.Parent = root
	local red = Color3.fromRGB(205, 50, 70)
	local wps = Config.SHOW_WAYPOINTS

	for i = 1, #wps - 1 do
		carpet(stage, wps[i], wps[i + 1], 26, red)
	end
	carpet(stage, wps[#wps], Vector3.new(0, 0, -94), 26, red)

	-- 入場ゲート（道すじの始まり）
	local gatePos = wps[1]
	local gold = Color3.fromRGB(240, 190, 60)
	mk(stage, "TunnelPostL", Vector3.new(1.4, 14, 1.4), CFrame.new(gatePos.X - 15, 7, gatePos.Z), gold)
	mk(stage, "TunnelPostR", Vector3.new(1.4, 14, 1.4), CFrame.new(gatePos.X + 15, 7, gatePos.Z), gold)
	local arch = mk(stage, "TunnelTop", Vector3.new(32, 4, 1.6), CFrame.new(gatePos.X, 14, gatePos.Z), gold)
	signText(arch, Enum.NormalId.Back, "にゅうじょうゲート", Color3.fromRGB(120, 30, 40), 30)

	-- リング
	local size = W.RING_SIZE
	local ringTop = mk(
		stage,
		"Ring",
		Vector3.new(size, 1, size),
		CFrame.new(W.RING),
		Color3.fromRGB(70, 110, 220)
	)
	-- 円盤（軸を縦にするため Z まわりに 90 度）
	mk(
		stage,
		"RingCenter",
		Vector3.new(0.1, 24, 24),
		CFrame.new(W.RING.X, 1.05, W.RING.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(245, 245, 250),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	local half = size / 2 - 1
	local cornerColors = {
		Color3.fromRGB(230, 70, 70),
		Color3.fromRGB(60, 130, 230),
		Color3.fromRGB(250, 200, 40),
		Color3.fromRGB(70, 190, 100),
	}
	local n = 0
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			n += 1
			mk(
				stage,
				"RingPost",
				Vector3.new(1.2, 6, 1.2),
				CFrame.new(W.RING.X + sx * half, 4, W.RING.Z + sz * half),
				cornerColors[n]
			)
		end
	end
	for _, y in ipairs({ 2.6, 4.2 }) do
		for _, sx in ipairs({ -1, 1 }) do
			mk(
				stage,
				"RopeSide",
				Vector3.new(0.3, 0.3, size - 2),
				CFrame.new(W.RING.X + sx * half, y + 1, W.RING.Z),
				Color3.fromRGB(235, 235, 245)
			)
		end
		mk(
			stage,
			"RopeBack",
			Vector3.new(size - 2, 0.3, 0.3),
			CFrame.new(W.RING.X, y + 1, W.RING.Z - half),
			Color3.fromRGB(235, 235, 245)
		)
	end
	local banner = mk(
		stage,
		"Banner",
		Vector3.new(50, 12, 1),
		CFrame.new(W.RING.X, 9, W.RING.Z - size / 2 - 3),
		Color3.fromRGB(40, 60, 130)
	)
	signText(banner, Enum.NormalId.Back, Config.TITLE, Color3.new(1, 1, 1), 20)

	-- ライト
	for _, sx in ipairs({ -1, 1 }) do
		mk(stage, "LampPole", Vector3.new(1, 14, 1), CFrame.new(sx * 34, 7, -98), Color3.fromRGB(90, 90, 110))
		local bulb = mk(
			stage,
			"LampBulb",
			Vector3.new(3, 3, 3),
			CFrame.new(sx * 34, 15, -98),
			Color3.fromRGB(255, 245, 200),
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		local pl = Instance.new("PointLight")
		pl.Brightness = 2
		pl.Range = 45
		pl.Parent = bulb
	end
	return ringTop
end

-- onGate(player, action): ゲートの ProximityPrompt から呼ばれる
function WorldBuilder.build(onGate)
	for _, child in ipairs(Workspace:GetChildren()) do
		if child.Name == "Baseplate" or child:IsA("SpawnLocation") or child.Name == "SmashWorld" then
			child:Destroy()
		end
	end

	Lighting.ClockTime = 14
	Lighting.Brightness = 3
	Lighting.Ambient = Color3.fromRGB(120, 120, 135)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 165)

	local root = Instance.new("Folder")
	root.Name = "SmashWorld"
	root.Parent = Workspace

	-- 床・見えない壁
	mk(root, "Floor", Vector3.new(260, 2, 250), CFrame.new(0, -1, -30), Color3.fromRGB(238, 228, 208))
	local wall = Color3.new(1, 1, 1)
	local function invisibleWall(name, size, pos)
		local p = mk(root, name, size, CFrame.new(pos), wall)
		p.Transparency = 1
		p.CanQuery = false
	end
	invisibleWall("WallW", Vector3.new(2, 80, 250), Vector3.new(-131, 40, -30))
	invisibleWall("WallE", Vector3.new(2, 80, 250), Vector3.new(131, 40, -30))
	invisibleWall("WallN", Vector3.new(262, 80, 2), Vector3.new(0, 40, -156))
	invisibleWall("WallS", Vector3.new(262, 80, 2), Vector3.new(0, 40, 96))

	-- スポーン
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(14, 1, 14)
	spawn.CFrame = CFrame.new(W.LOBBY.X, 0.5, W.LOBBY.Z)
	spawn.Color = Color3.fromRGB(90, 200, 190)
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = root

	-- 看板
	local title = mk(root, "TitleBoard", Vector3.new(64, 12, 1.2), CFrame.new(0, 22, 12), Color3.fromRGB(40, 60, 130))
	signText(title, Enum.NormalId.Back, Config.TITLE, Color3.new(1, 1, 1), 20)

	local parentBoard =
		mk(root, "ParentBoard", Vector3.new(1, 8, 14), CFrame.new(40, 4.5, 72), Color3.fromRGB(250, 245, 230))
	signText(parentBoard, Enum.NormalId.Left, Config.PARENT_SIGN_TEXT, Color3.fromRGB(50, 50, 70), 45)

	-- ゲート
	local gates = Instance.new("Folder")
	gates.Name = "Gates"
	gates.Parent = root
	makeGate(gates, "bag", "パワーバッグ", Color3.fromRGB(230, 90, 70), W.GATES.bag, "startBag", onGate)
	makeGate(gates, "show", "にゅうじょう", Color3.fromRGB(240, 170, 40), W.GATES.show, "enterShow", onGate)
	makeGate(gates, "locker", "ロッカールーム", Color3.fromRGB(70, 130, 230), W.GATES.locker, "openLocker", onGate)

	-- ロッカーの飾り
	local lockerColors = {
		Color3.fromRGB(70, 130, 230),
		Color3.fromRGB(90, 190, 220),
		Color3.fromRGB(70, 130, 230),
		Color3.fromRGB(90, 190, 220),
		Color3.fromRGB(70, 130, 230),
	}
	for i, c in ipairs(lockerColors) do
		mk(root, "Locker", Vector3.new(3, 8, 2.2), CFrame.new(W.GATES.locker.X - 9 + (i - 1) * 4.5, 4, 30), c)
	end

	local stations = {}
	buildBagStations(root, stations)
	buildStage(root)

	return { stations = stations }
end

return WorldBuilder
