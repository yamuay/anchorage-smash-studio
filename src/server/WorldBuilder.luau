-- 遊ぶ場所（設計図面から起こしたジム）をコードで作る。旧ロビー・シャドー・パワーバッグ・入場は 2026-11-19 の人間の指示で撤去した。
-- 図面ベースのジム（Config.GYM_PLAN・既定）が遊ぶ場所。Config.GYM_PLAN.SPAWN_HERE=false のときだけ、Cluster 版（GymLobby）を置く。
-- 明るいスタジオ。暗い地下・流血・武器はなし。「道場」ではなく「スタジオ」。
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local EnvironmentLighting = require(script.Parent.EnvironmentLighting)
local GymLobbyLoader = require(script.Parent.GymLobbyLoader)
local StageColliderBuilder = require(script.Parent.StageColliderBuilder)
local GymShell = require(script.Parent.GymShell)
local GymProps = require(script.Parent.GymProps)
local GymLights = require(script.Parent.GymLights)
local GymArena = require(script.Parent.GymArena)
local GymDecor = require(script.Parent.GymDecor) -- GYM-104
local FukuokaTown = require(script.Parent.FukuokaTown)
local MonthlyMoveService = require(script.Parent.MonthlyMoveService) -- P2-MONTHLY-001
local Arena = require(Shared.Arena)

local WorldBuilder = {}

local rng = Random.new()

-- ジムの保護者看板（buildClusterBoards）の位置と大きさ（Cluster 版）。ここ 1 箇所だけで調整する。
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

-- 「ロビー」に戻る先（出現場所）。ジムが遊ぶ場所のとき出現場所（リングの南の床）・Cluster 版ならその入口。北（リングの方）を向く
function WorldBuilder.lobbyCF()
	if Arena.planPrimary() then
		local sp = Arena.spawnPosition()
		-- 東寄り（0〜+3）・南北 -1〜+2 studs。西側のモンコン台（x 12.9〜15.0・z 21.8〜23.9 studs）の真上・内側に落ちない（GYM-006 レビュー）
		local p = sp + Vector3.new(rng:NextInteger(0, 3), 4, rng:NextInteger(-1, 2))
		return CFrame.lookAt(p, p + Vector3.new(0, 0, -1))
	end
	if WorldBuilder.gymPlaced() then
		-- Cluster 版: ジムの入口（ClusterSpawn の近く）。+Z（リングの方）を向く
		local p = GymLobbyLoader.toStuds(Config.WORLD_CLUSTER.SPAWN_M) + Vector3.new(rng:NextInteger(-4, 4), 4, 0)
		return CFrame.lookAt(p, p + Vector3.new(0, 0, 1))
	end
	local p = Vector3.new(rng:NextInteger(-8, 8), 5, rng:NextInteger(-4, 4)) -- ジムが置けなかったとき（警告済み）。空の世界でも落ちないように
	return CFrame.lookAt(p, p + Vector3.new(0, 0, -1))
end

-- 保護者向けの看板（FR-1.3）と通報の案内（FR-4.3）。ジムの入口の近くに置く（法務の確定は人間の公開前タスク）
local function buildClusterBoards(root, plan)
	if plan then
		-- 図面ベースのジム: 出現場所（リングの南）のそば。受付の奥（X 6.64〜8.595）の更衣室の仕切り壁の北向きの面に、
		-- 2 枚を上下に重ねる（東側 X 8.72 より先は事務所の中で、誰も見に行けない）。出現時の視野の外（スポーンの南東）なので、
		-- FightReadyService の最初の案内の 3 通目で場所を教える。位置・大きさは Play で見て調整してよい
		local GymPlan = require(Shared.GymPlan)
		local mps = GymPlan.METERS_PER_STUD
		-- GYM-105: 壁の面は GymPlan の仕切り（lockerNorth）から計算する。数字で書くと、壁を動かしたときに看板が壁に埋まる（Codex PR #141 P2）
		local wallFace
		for _, p in ipairs(GymPlan.PARTITIONS) do
			if p.id == "lockerNorth" then
				wallFace = p.at - (p.thickness or GymPlan.THICKNESS.partition) / 2
			end
		end
		assert(wallFace, "[WorldBuilder] お知らせの板を付ける仕切り lockerNorth が GymPlan にない")
		local BOARD_THICKNESS, BOARD_GAP = 0.05, 0.01 -- m。看板の裏と壁の面のすき間
		local boardY = wallFace - BOARD_GAP - BOARD_THICKNESS / 2
		local function board(name, xCenter, hCenter, width, height, text, textColor, pixelsPerStud)
			local center = Config.GYM_PLAN.ORIGIN + GymPlan.planVector(xCenter, hCenter, boardY)
			local part = mk(
				root,
				name,
				Vector3.new(width, height, BOARD_THICKNESS) / mps,
				CFrame.new(center), -- Front が北（-Z）向き＝ジムの中から見える面
				Color3.fromRGB(250, 245, 230)
			)
			part.CanCollide = false
			signText(part, Enum.NormalId.Front, text, textColor, pixelsPerStud)
		end
		board("ParentBoard", 7.595, 2.4, 1.84, 1.2, Config.PARENT_SIGN_TEXT, Color3.fromRGB(50, 50, 70), 45) -- 高さ 1.8〜3.0m
		board("ReportBoard", 7.595, 1.15, 1.84, 1.2, Config.REPORT_SIGN_TEXT, Color3.fromRGB(70, 50, 50), 45) -- 高さ 0.55〜1.75m
		-- P2-MONTHLY-001: 今月の技のボード（正面の壁の内側・リングの北・モニターの上）。文字は南向き（Back 面＝ジムの中）。
		-- 中身（技の名前）は MonthlyMoveService が書く。位置・大きさは Config.MONTHLY_MOVE.BOARD（Play で見て調整してよい）
		local mm = Config.MONTHLY_MOVE
		if mm and mm.ENABLED == true and mm.BOARD then
			local b = mm.BOARD
			local center = Config.GYM_PLAN.ORIGIN + GymPlan.planVector(b.x, b.h, b.y)
			local part = mk(root, "MonthlyMoveBoard", Vector3.new(b.width, b.height, 0.05) / mps, CFrame.new(center), Color3.fromRGB(255, 248, 225))
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			local label = signText(part, Enum.NormalId.Back, "", Color3.fromRGB(30, 40, 70), 45)
			MonthlyMoveService.attachBoard(label)
		end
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

-- ジムを実際に置いたか（Cluster 版）。lobbyCF が存在しないジムの座標へ飛ばさないための印
local gymWasPlaced = false

function WorldBuilder.gymPlaced()
	return gymWasPlaced
end

function WorldBuilder.build()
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

	-- 図面ベースのジムが遊ぶ場所のとき（Arena.planPrimary）は、Cluster 版（GymLobby）を作らない（二重のリング・台を避ける）
	local K = Config.WORLD_CLUSTER
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local planPrimary = Arena.planPrimary()
	local gymAvailable = K.ENABLED and not planPrimary and assets ~= nil and assets:FindFirstChild("GymLobby") ~= nil
	if not planPrimary and not gymAvailable then
		warn("[WorldBuilder] 遊ぶ場所のジムがない（Config.GYM_PLAN.SPAWN_HERE=false で、Cluster 版の GymLobby も無い）。簡易の床に出す")
		-- 空の世界に落ち続けないよう、簡易の床と出現場所だけ置く
		local floor = mk(root, "FallbackFloor", Vector3.new(60, 2, 60), CFrame.new(0, -1, 0), Config.COLORS.floor)
		floor.Material = Enum.Material.Concrete
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "FallbackSpawn"
		spawn.Anchored = true
		spawn.Size = Vector3.new(8, 1, 8)
		spawn.CFrame = CFrame.new(0, 0.5, 0)
		spawn.Neutral = true
		spawn.Duration = 0
		spawn.Parent = root
	end
	-- ジムに出現するか（Hud・FightReadyService の最初の案内が見る）
	Workspace:SetAttribute("SpawnInGym", planPrimary or gymAvailable)

	-- AST-INT-201: Cluster 写経の ST-A（GymLobby）。SPAWN_HERE=false のときだけ
	if gymAvailable then
		local gym = GymLobbyLoader.load(root)
		if gym then
			gymWasPlaced = true
			StageColliderBuilder.build(root, gym)
			buildClusterBoards(root) -- 保護者看板（FR-1.3）をジムの入口の近くに
		end
	end

	-- GYM-002: 設計図面から起こしたジムの躯体
	if Config.GYM_PLAN.ENABLED then
		GymShell.build(root)
		local props = GymProps.build(root) -- GYM-004: 設備のプロップ（テンプレートが無ければ warn だけ）
		-- テンプレートが無い place ではリング・サンドバッグが出ない。案内の文言をそれ抜きにするための印（FightReadyService・Hud）
		Workspace:SetAttribute("GymPropsMissing", props == nil)
		GymLights.build(root) -- GYM-003: レール・スポット（見た目）＋実光源 8 灯
		GymArena.build(root, props) -- GYM-005: モンコン台・サンドバッグの遊び・リングの印
		if Config.GYM_PLAN.DECOR ~= false then
			GymDecor.build(root, props) -- GYM-104: 作り込みの部品（見た目だけ・当たりなし）
		end
		if planPrimary then
			buildClusterBoards(root, true) -- 保護者向けの看板（FR-1.3）と通報の案内（FR-4.3）は、出現場所のそばに必要
			-- TOWN-001: ジムの外の福岡の街（窓側の扉を開けて、その先に置く）。見た目と当たりだけ
			if Config.FUKUOKA_TOWN.ENABLED then
				FukuokaTown.build(root)
			end
		end
	end

	return {}
end

return WorldBuilder
