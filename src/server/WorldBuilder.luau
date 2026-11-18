-- ロビー・シャドーのリング・サンドバッグ・入場ステージをコードで作る（Studio での配置作業なしで遊べるように）。
-- 空間は Cluster のジムに合わせる: ターコイズの壁・黄色の受付・ネイビーのバッグ・グレーのマット。
-- 明るいスタジオ。暗い地下・流血・武器はなし。「道場」ではなく「スタジオ」。
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local EnvironmentLighting = require(script.Parent.EnvironmentLighting)
local LobbyShell = require(script.Parent.LobbyShell)
local GymLobbyLoader = require(script.Parent.GymLobbyLoader)
local StageColliderBuilder = require(script.Parent.StageColliderBuilder)
local GymShell = require(script.Parent.GymShell)
local GymProps = require(script.Parent.GymProps)
local GymLights = require(script.Parent.GymLights)
local GymArena = require(script.Parent.GymArena)
local Arena = require(Shared.Arena)

local WorldBuilder = {}

local W = Config.WORLD
local C = Config.COLORS
local L = Config.LIGHTING
local rng = Random.new()

-- ジムの保護者看板（buildClusterBoards）の位置と大きさ。ここ 1 箇所だけで調整する。
-- 位置は Unity/CCK のメートル。スポーン（0.35, -7.15）から +Z を向いたとき、視野の左端の外（約 64°左）に置き、
-- 左中央の HUD（SmashHud）と画面上で重ならないようにしてある。リング側へ歩けば視野の左外に残る。Play で見て調整してよい
local CLUSTER_BOARD_POS_M = Vector3.new(-6.0, 0, -4.0)
local CLUSTER_BOARD_SIZE = Vector3.new(12, 7, 1) -- studs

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

local function prompt(part, actionText, objectText, action, onGate, distance)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = actionText
	p.ObjectText = objectText
	p.HoldDuration = 0
	p.MaxActivationDistance = distance or 12
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.Parent = part
	p.Triggered:Connect(function(player)
		onGate(player, action)
	end)
	return p
end

function WorldBuilder.lobbyCF()
	if Arena.planPrimary() then
		-- 図面ベースのジムが遊ぶ場所のとき: 「ロビーへ」の戻り先も出現場所（リングの南の床）。北（リングの方）を向く
		local sp = Arena.spawnPosition()
		-- 東寄り（0〜+3）・南北 -1〜+2 studs。西側のモンコン台（x 12.9〜15.0・z 21.8〜23.9 studs）の真上・内側に落ちない（GYM-006 レビュー）
		local p = sp + Vector3.new(rng:NextInteger(0, 3), 4, rng:NextInteger(-1, 2))
		return CFrame.lookAt(p, p + Vector3.new(0, 0, -1))
	end
	if WorldBuilder.gymPlaced() and ((not WorldBuilder.legacyActive()) or Config.WORLD_CLUSTER.SPAWN_IN_CLUSTER == true) then
		-- 出現場所がジムのとき（旧ロビーが無い、または SPAWN_IN_CLUSTER=true）: 「ロビーへ」の戻り先もジムの入口（ClusterSpawn の近く）。
		-- +Z（リングの方）を向く。人間が推奨案を承認 2026-11-18（出現場所と戻り先をそろえる）
		local p = GymLobbyLoader.toStuds(Config.WORLD_CLUSTER.SPAWN_M) + Vector3.new(rng:NextInteger(-4, 4), 4, 0)
		return CFrame.lookAt(p, p + Vector3.new(0, 0, 1))
	end
	local p = W.LOBBY + Vector3.new(rng:NextInteger(-8, 8), 4, rng:NextInteger(-4, 4))
	return CFrame.lookAt(p, p + Vector3.new(0, 0, -1))
end

-- 入口ゲート（ロッカールーム・にゅうじょう）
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
	prompt(pad, "はいる", label, action, onGate, 14)
	return model
end

-- 受付（黄色いカウンターと、神々スタンプ風のコーチ。実在スタッフの肖像は使わない）
local function buildReception(root, onGate)
	local folder = Instance.new("Folder")
	folder.Name = "Reception"
	folder.Parent = root
	local p = W.RECEPTION
	local counter = mk(folder, "Counter", Vector3.new(24, 4, 4), CFrame.new(p.X, 2, p.Z), C.yellow)
	mk(folder, "CounterTop", Vector3.new(25, 0.5, 5), CFrame.new(p.X, 4.25, p.Z), Color3.new(1, 1, 1))
	local board = mk(folder, "Board", Vector3.new(12, 2.4, 0.4), CFrame.new(p.X, 10, p.Z - 4), C.turquoise)
	signText(board, Enum.NormalId.Back, "うけつけ", Color3.new(1, 1, 1), 40)

	-- コーチ（カウンターの向こう側で、スポーンのほうを向く）
	local z = p.Z - 4
	local skin = Color3.fromRGB(255, 214, 170)
	mk(folder, "CoachLegs", Vector3.new(2.2, 2.4, 1), CFrame.new(p.X, 1.2, z), C.navy)
	mk(folder, "CoachBody", Vector3.new(2.6, 2.6, 1.3), CFrame.new(p.X, 3.7, z), C.turquoise)
	mk(folder, "CoachArmL", Vector3.new(0.8, 2.4, 0.8), CFrame.new(p.X - 1.8, 3.6, z), C.turquoise)
	mk(folder, "CoachArmR", Vector3.new(0.8, 2.4, 0.8), CFrame.new(p.X + 1.8, 3.6, z), C.turquoise)
	mk(
		folder,
		"CoachGloveL",
		Vector3.new(1.3, 1.3, 1.3),
		CFrame.new(p.X - 1.8, 2.2, z),
		Color3.fromRGB(230, 60, 60),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	mk(
		folder,
		"CoachGloveR",
		Vector3.new(1.3, 1.3, 1.3),
		CFrame.new(p.X + 1.8, 2.2, z),
		Color3.fromRGB(230, 60, 60),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	mk(
		folder,
		"CoachHead",
		Vector3.new(2, 2, 2),
		CFrame.new(p.X, 6.0, z),
		skin,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	mk(folder, "CoachBand", Vector3.new(2.2, 0.5, 2.2), CFrame.new(p.X, 6.6, z), C.yellow)
	for _, side in ipairs({ -1, 1 }) do
		mk(
			folder,
			"CoachEye",
			Vector3.new(0.3, 0.45, 0.2),
			CFrame.new(p.X + side * 0.5, 6.1, z + 0.92),
			Color3.fromRGB(30, 30, 40)
		)
	end
	mk(folder, "CoachSmile", Vector3.new(0.9, 0.18, 0.2), CFrame.new(p.X, 5.5, z + 0.93), Color3.fromRGB(200, 80, 80))

	prompt(counter, "はなす", "コーチ", "coach", onGate, 14)
end

-- シャドーボクシングのリング（ShadowZone と開始パッド）
local function buildShadowRing(root, onGate)
	local folder = Instance.new("Folder")
	folder.Name = "ShadowRing"
	folder.Parent = root
	local p = W.SHADOW_RING
	local size = W.SHADOW_SIZE
	local half = size / 2

	mk(folder, "Floor", Vector3.new(size, 1, size), CFrame.new(p.X, 0.5, p.Z), Color3.fromRGB(235, 240, 242))
	-- ふち（ターコイズ）
	mk(folder, "EdgeN", Vector3.new(size, 0.6, 1.2), CFrame.new(p.X, 1.2, p.Z - half + 0.6), C.turquoise)
	mk(folder, "EdgeS", Vector3.new(size, 0.6, 1.2), CFrame.new(p.X, 1.2, p.Z + half - 0.6), C.turquoise)
	mk(folder, "EdgeW", Vector3.new(1.2, 0.6, size), CFrame.new(p.X - half + 0.6, 1.2, p.Z), C.turquoise)
	mk(folder, "EdgeE", Vector3.new(1.2, 0.6, size), CFrame.new(p.X + half - 0.6, 1.2, p.Z), C.turquoise)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			mk(folder, "Post", Vector3.new(1.2, 5, 1.2), CFrame.new(p.X + sx * (half - 0.6), 3.5, p.Z + sz * (half - 0.6)), C.turquoise)
		end
	end
	for _, y in ipairs({ 3, 4.6 }) do
		for _, sx in ipairs({ -1, 1 }) do
			mk(folder, "RopeSide", Vector3.new(0.3, 0.3, size - 2), CFrame.new(p.X + sx * (half - 0.6), y, p.Z), Color3.new(1, 1, 1))
		end
		mk(folder, "RopeBack", Vector3.new(size - 2, 0.3, 0.3), CFrame.new(p.X, y, p.Z - half + 0.6), Color3.new(1, 1, 1))
	end

	local sign = mk(folder, "Sign", Vector3.new(20, 3.2, 0.5), CFrame.new(p.X, 10, p.Z - half), C.turquoise)
	signText(sign, Enum.NormalId.Back, "シャドーボクシング", Color3.new(1, 1, 1), 40)

	-- 開始パッド（円盤。軸を縦にするため Z まわりに 90 度）
	local pad = mk(
		folder,
		"ShadowPad",
		Vector3.new(0.15, 8, 8),
		CFrame.new(p.X, 1.08, p.Z) * CFrame.Angles(0, 0, math.rad(90)),
		C.yellow,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	prompt(pad, "はじめる", "シャドーボクシング", "startShadow", onGate, 12)
end

-- サンドバッグのコーナー（バッグは 1 台）
local function buildBag(root)
	local folder = Instance.new("Folder")
	folder.Name = "BagCorner"
	folder.Parent = root
	local b = W.BAG_POS
	local len = W.BAG_LENGTH

	mk(folder, "Mat", Vector3.new(28, 0.2, 28), CFrame.new(b.X, 0.1, b.Z), Color3.fromRGB(85, 90, 130))
	-- ここで うちはじめ、の目じるし（ビームの行き先）
	mk(folder, "Pad", Vector3.new(6, 0.25, 6), CFrame.new(b.X - 7, 0.25, b.Z), C.yellow)
	mk(folder, "PostA", Vector3.new(0.6, 10.6, 0.6), CFrame.new(b.X, 5.3, b.Z - 3.5), C.navy)
	mk(folder, "PostB", Vector3.new(0.6, 10.6, 0.6), CFrame.new(b.X, 5.3, b.Z + 3.5), C.navy)
	mk(folder, "Beam", Vector3.new(0.6, 0.6, 7.6), CFrame.new(b.X, W.BAG_PIVOT_Y + 0.3, b.Z), C.navy)
	local sign = mk(folder, "Sign", Vector3.new(14, 2.8, 0.5), CFrame.new(b.X, 14, b.Z - 4.5), C.turquoise)
	signText(sign, Enum.NormalId.Back, "パワーバッグ", Color3.new(1, 1, 1), 40)

	local pivotPos = Vector3.new(b.X, W.BAG_PIVOT_Y, b.Z)
	local rest = CFrame.new(pivotPos) * CFrame.new(0, -len / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
	local bag = mk(
		folder,
		"Bag",
		Vector3.new(len, 3, 3),
		rest,
		C.navy,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	-- 黄色のおび（見分けやすく）
	local band = mk(
		folder,
		"BagBand",
		Vector3.new(0.5, 3.15, 3.15),
		rest * CFrame.new(0, 0, 0),
		C.yellow,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	band.CanCollide = false -- バッグと同じ CFrame で一緒に揺らす（BagGame.swing）

	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.3, 0.6)
	emitter.Speed = NumberRange.new(12, 20)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new(0.7, 0)
	emitter.LightEmission = 1
	emitter.Parent = bag

	return { part = bag, band = band, pivotPos = pivotPos, rest = rest, emitter = emitter }
end

-- フォトスポット（Phase 1 は任意。ロゴの前で写真を撮る）
local function buildPhotoSpot(root)
	local folder = Instance.new("Folder")
	folder.Name = "PhotoSpot"
	folder.Parent = root
	local p = W.PHOTO_SPOT
	local wall = mk(folder, "Backdrop", Vector3.new(22, 12, 1), CFrame.new(p.X, 6, p.Z - 4), C.turquoise)
	signText(wall, Enum.NormalId.Back, "ANCHORAGE", Color3.new(1, 1, 1), 30)
	for _, side in ipairs({ -1, 1 }) do
		mk(
			folder,
			"BigGlove",
			Vector3.new(3.4, 3.4, 3.4),
			CFrame.new(p.X + side * 8, 1.7, p.Z - 1),
			Color3.fromRGB(230, 60, 60),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
	end
	mk(folder, "Mark", Vector3.new(8, 0.2, 5), CFrame.new(p.X, 0.2, p.Z + 1), C.yellow)
end

-- 入場ステージ（スタジオの奥。FR-6）
local function buildStage(root)
	local stage = Instance.new("Folder")
	stage.Name = "Stage"
	stage.Parent = root
	local red = Color3.fromRGB(205, 50, 70)
	local wps = Config.SHOW_WAYPOINTS

	local function carpet(a, b, width)
		local mid = (a + b) / 2
		local len = (b - a).Magnitude
		local cf = CFrame.lookAt(Vector3.new(mid.X, 0.12, mid.Z), Vector3.new(b.X, 0.12, b.Z))
		mk(stage, "Carpet", Vector3.new(width, 0.2, len), cf, red)
		mk(stage, "CarpetCorner", Vector3.new(width, 0.2, width), CFrame.new(b.X, 0.12, b.Z), red)
	end
	for i = 1, #wps - 1 do
		carpet(wps[i], wps[i + 1], 26)
	end
	carpet(wps[#wps], Vector3.new(0, 0, -94), 26)

	local gatePos = wps[1]
	local gold = Color3.fromRGB(240, 190, 60)
	mk(stage, "TunnelPostL", Vector3.new(1.4, 14, 1.4), CFrame.new(gatePos.X - 15, 7, gatePos.Z), gold)
	mk(stage, "TunnelPostR", Vector3.new(1.4, 14, 1.4), CFrame.new(gatePos.X + 15, 7, gatePos.Z), gold)
	local arch = mk(stage, "TunnelTop", Vector3.new(32, 4, 1.6), CFrame.new(gatePos.X, 14, gatePos.Z), gold)
	signText(arch, Enum.NormalId.Back, "にゅうじょうゲート", Color3.fromRGB(120, 30, 40), 30)

	local size = W.RING_SIZE
	mk(stage, "Ring", Vector3.new(size, 1, size), CFrame.new(W.RING), Color3.fromRGB(70, 110, 220))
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
			mk(stage, "RingPost", Vector3.new(1.2, 6, 1.2), CFrame.new(W.RING.X + sx * half, 4, W.RING.Z + sz * half), cornerColors[n])
		end
	end
	for _, y in ipairs({ 2.6, 4.2 }) do
		for _, sx in ipairs({ -1, 1 }) do
			mk(stage, "RopeSide", Vector3.new(0.3, 0.3, size - 2), CFrame.new(W.RING.X + sx * half, y + 1, W.RING.Z), Color3.fromRGB(235, 235, 245))
		end
		mk(stage, "RopeBack", Vector3.new(size - 2, 0.3, 0.3), CFrame.new(W.RING.X, y + 1, W.RING.Z - half), Color3.fromRGB(235, 235, 245))
	end
	local banner = mk(stage, "Banner", Vector3.new(50, 12, 1), CFrame.new(W.RING.X, 9, W.RING.Z - size / 2 - 3), Color3.fromRGB(40, 60, 130))
	signText(banner, Enum.NormalId.Back, Config.TITLE, Color3.new(1, 1, 1), 20)

	for _, sx in ipairs({ -1, 1 }) do
		mk(stage, "LampPole", Vector3.new(1, 14, 1), CFrame.new(sx * 34, 7, -98), Color3.fromRGB(90, 90, 110))
		-- Neon の玉はまぶしいので、うすい灯の板 + 弱い SurfaceLight（下向き）にする
		local bulb = mk(
			stage,
			"LampBulb",
			Vector3.new(4, 0.6, 4),
			CFrame.new(sx * 34, 14.3, -98),
			Color3.fromRGB(255, 245, 200)
		)
		local sl = Instance.new("SurfaceLight")
		sl.Face = Enum.NormalId.Bottom
		sl.Angle = 150
		sl.Brightness = L.STAGE_LAMP_BRIGHTNESS
		sl.Range = L.STAGE_LAMP_RANGE
		sl.Parent = bulb
	end
end

-- 旧ロビー（P0〜P1: 受付・シャドー・バッグ・ゲート・入場ステージ）。コードは変えずに関数へ分けただけ。
-- Config.WORLD_CLUSTER.LEGACY_LOBBY が true のとき、またはジムを置けないときだけ build から呼ばれる（人間の決定 2026-11-18）
local function buildLegacyLobby(root, onGate)
	-- 床（ロビーはグレーのゴムマット。暗くしない）・壁と天井（LobbyShell）・奥のかべ
	local wallZ = W.WALL_Z
	mk(
		root,
		"LobbyFloor",
		Vector3.new(260, 2, 96 - wallZ),
		CFrame.new(0, -1, (96 + wallZ) / 2),
		C.floor,
		Enum.Material.Rubber
	)
	mk(root, "StageFloor", Vector3.new(260, 2, wallZ + 156), CFrame.new(0, -1, (wallZ - 156) / 2), Color3.fromRGB(238, 228, 208))
	LobbyShell.build(root) -- 不透明な壁（外寸は従来の見えない壁と同じ）・天井・天井灯
	-- 奥のかべは天井にぴったり届く高さにする（すきまから向こうが見えないように）
	mk(
		root,
		"BackWall",
		Vector3.new(262, L.CEILING_Y, 2),
		CFrame.new(0, L.CEILING_Y / 2, wallZ),
		C.turquoise,
		Enum.Material.Concrete
	)

	-- スポーン（北向き。受付とリングが見える）
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(14, 1, 14)
	spawn.CFrame = CFrame.new(W.LOBBY.X, 0.5, W.LOBBY.Z)
	spawn.Color = C.yellow
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = root

	-- 看板
	local title = mk(root, "TitleBoard", Vector3.new(70, 12, 1), CFrame.new(0, 12, wallZ + 1.5), C.navy)
	signText(title, Enum.NormalId.Back, Config.TITLE, Color3.new(1, 1, 1), 20)
	local parentBoard =
		mk(root, "ParentBoard", Vector3.new(1, 8, 14), CFrame.new(40, 4.5, 76), Color3.fromRGB(250, 245, 230))
	signText(parentBoard, Enum.NormalId.Left, Config.PARENT_SIGN_TEXT, Color3.fromRGB(50, 50, 70), 45)
	signText(parentBoard, Enum.NormalId.Right, Config.REPORT_SIGN_TEXT, Color3.fromRGB(70, 50, 50), 38)

	-- ゲート（ロッカールーム・にゅうじょう）
	local gates = Instance.new("Folder")
	gates.Name = "Gates"
	gates.Parent = root
	makeGate(gates, "show", "にゅうじょう", Color3.fromRGB(240, 170, 40), W.GATES.show, "enterShow", onGate)
	makeGate(gates, "locker", "ロッカールーム", Color3.fromRGB(70, 130, 230), W.GATES.locker, "openLocker", onGate)
	for i = 1, 5 do
		mk(
			root,
			"Locker",
			Vector3.new(3, 8, 2.2),
			CFrame.new(W.GATES.locker.X - 9 + (i - 1) * 4.5, 4, W.GATES.locker.Z - 12),
			(i % 2 == 1) and Color3.fromRGB(70, 130, 230) or Color3.fromRGB(90, 190, 220)
		)
	end

	buildReception(root, onGate)
	buildShadowRing(root, onGate)
	local bag = buildBag(root)
	buildPhotoSpot(root)
	buildStage(root)
	return bag
end

-- 保護者向けの看板（FR-1.3）と通報の案内（FR-4.3）。旧ロビーを作らないとき、ジムの入口の近くに置く
-- （旧ロビーの ParentBoard と同じ文面。法務の確定は人間の公開前タスク）
local function buildClusterBoards(root, plan)
	if plan then
		-- 図面ベースのジム: 出現場所（リングの南）のそば。受付の手前の開けた帯（X 6.6〜8.6）の更衣室の仕切り壁（Y=10.19）の北向きの面に、
		-- 2 枚を上下に重ねる（東側 X 8.72 より先は事務所の中で、誰も見に行けない）。出現時の視野の外（スポーンの南東）なので、
		-- FightReadyService の最初の案内の 3 通目で場所を教える。位置・大きさは Play で見て調整してよい
		local GymPlan = require(Shared.GymPlan)
		local mps = GymPlan.METERS_PER_STUD
		local function board(name, xCenter, hCenter, width, height, text, textColor, pixelsPerStud)
			local center = Config.GYM_PLAN.ORIGIN + Vector3.new(xCenter, hCenter, 10.17) / mps
			local part = mk(
				root,
				name,
				Vector3.new(width, height, 0.05) / mps,
				CFrame.new(center), -- Front が北（-Z）向き＝ジムの中から見える面
				Color3.fromRGB(250, 245, 230)
			)
			part.CanCollide = false
			signText(part, Enum.NormalId.Front, text, textColor, pixelsPerStud)
		end
		board("ParentBoard", 7.6, 2.4, 2.0, 1.2, Config.PARENT_SIGN_TEXT, Color3.fromRGB(50, 50, 70), 45) -- 高さ 1.8〜3.0m
		board("ReportBoard", 7.6, 1.15, 2.0, 1.2, Config.REPORT_SIGN_TEXT, Color3.fromRGB(70, 50, 50), 45) -- 高さ 0.55〜1.75m
		return
	end
	local pos = GymLobbyLoader.toStuds(CLUSTER_BOARD_POS_M) -- Roblox では x が反転する
	local board = mk(
		root,
		"ParentBoard",
		CLUSTER_BOARD_SIZE,
		CFrame.new(pos.X, pos.Y + CLUSTER_BOARD_SIZE.Y / 2, pos.Z),
		Color3.fromRGB(250, 245, 230)
	)
	signText(board, Enum.NormalId.Front, Config.PARENT_SIGN_TEXT, Color3.fromRGB(50, 50, 70), 45)
	signText(board, Enum.NormalId.Back, Config.REPORT_SIGN_TEXT, Color3.fromRGB(70, 50, 50), 38)
end

-- 旧ロビーの組み立てが行われたか。Main（受け付ける操作）・WorldBuilder.lobbyCF が見る。Hud へは Workspace の属性で伝える
local legacyActive = true
-- ジムを実際に置いたか。ENABLED=false や GymLobby が無いときは false（lobbyCF が存在しないジムの座標へ飛ばさないため）
local gymWasPlaced = false

function WorldBuilder.legacyActive()
	return legacyActive
end

function WorldBuilder.gymPlaced()
	return gymWasPlaced
end

-- onGate(player, action): ProximityPrompt から呼ばれる（coach・startShadow・enterShow・openLocker）
function WorldBuilder.build(onGate)
	for _, child in ipairs(Workspace:GetChildren()) do
		if child.Name == "Baseplate" or child:IsA("SpawnLocation") or child.Name == "SmashWorld" then
			child:Destroy()
		end
	end

	-- 明るい室内ジムのライティング（Lighting・Atmosphere。P0-ENV-001）
	EnvironmentLighting.apply()

	local root = Instance.new("Folder")
	root.Name = "SmashWorld"
	root.Parent = Workspace

	-- 何を作るか。ジムを使う（ENABLED）かつ GymLobby がある → ジムが主。旧ロビーは LEGACY_LOBBY が true のときだけ。
	-- ジムを使えない（ENABLED=false・GymLobby が無い）→ 旧ロビーで起動（空の世界にしない）
	local K = Config.WORLD_CLUSTER
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	-- 図面ベースのジムが遊ぶ場所のとき（Arena.planPrimary）は、Cluster 版（GymLobby）を作らない（二重のリング・台を避ける。コードは残す）
	local planPrimary = Arena.planPrimary()
	local gymAvailable = K.ENABLED and not planPrimary and assets ~= nil and assets:FindFirstChild("GymLobby") ~= nil
	if K.ENABLED and not planPrimary and not gymAvailable then
		warn("[WorldBuilder] ReplicatedStorage.Assets.GymLobby がないので旧ロビーで起動する（assets/studio/build_gymlobby.luau）")
	end
	-- 図面ベースのジムが主のときも、旧ロビーは LEGACY_LOBBY が true なら作る（シャドー・パワーバッグ・入場のボタンの行き先）。
	-- 旧ロビーを作らない設定（LEGACY_LOBBY=false）で、ジムも置けない（Cluster 版なし・図面ベースなし）ときだけ旧ロビーで起動する
	legacyActive = K.LEGACY_LOBBY == true or not (gymAvailable or planPrimary)
	Workspace:SetAttribute("LegacyLobbyActive", legacyActive) -- クライアント（Hud）がボタン・チュートリアルを決めるのに使う
	-- ジムに出現するか（Hud が、旧ロビーのバッグへ向かうチュートリアルを出さず、ジム向けの案内にするのに使う）
	Workspace:SetAttribute("SpawnInGym", planPrimary or (gymAvailable and (K.SPAWN_IN_CLUSTER == true or not legacyActive)))
	Workspace:SetAttribute("GymSpawn", planPrimary and Arena.spawnPosition() or nil) -- クライアント（Hud）が「ジムから遠い＝旧ロビーにいる」を知るのに使う

	local bag = nil
	if legacyActive then
		bag = buildLegacyLobby(root, onGate)
	end

	-- AST-INT-201: Cluster 写経の ST-A（GymLobby）
	if gymAvailable then
		local gym = GymLobbyLoader.load(root)
		if gym then
			gymWasPlaced = true
			StageColliderBuilder.build(root, gym)
			-- 出現場所がジムのとき（旧ロビーを作らない、または SPAWN_IN_CLUSTER=true）は、入口の近くに保護者看板が要る。
			-- 旧ロビーの ParentBoard は旧ロビーの奥にあって、ジムに出た人には見えない
			if (not legacyActive) or K.SPAWN_IN_CLUSTER == true then
				buildClusterBoards(root)
			end
		end
	end

	-- GYM-002: 設計図面から起こしたジムの躯体。旧ロビー・Cluster 版とは別の場所（Config.GYM_PLAN.ORIGIN）に置く
	if Config.GYM_PLAN.ENABLED then
		GymShell.build(root)
		local props = GymProps.build(root) -- GYM-004: 設備のプロップ（テンプレートが無ければ warn だけ）
		-- テンプレートが無い place ではリング・サンドバッグが出ない。案内の文言をそれ抜きにするための印（FightReadyService・Hud）
		Workspace:SetAttribute("GymPropsMissing", props == nil)
		GymLights.build(root) -- GYM-003: レール・スポット（見た目）＋実光源 8 灯
		GymArena.build(root, props) -- GYM-005: モンコン台・サンドバッグの遊び・リングの印
		if planPrimary then
			buildClusterBoards(root, true) -- 保護者向けの看板（FR-1.3）と通報の案内（FR-4.3）は、出現場所のそばに必要（図面ベースのジム側）
		end
	end

	return { bag = bag }
end

return WorldBuilder
