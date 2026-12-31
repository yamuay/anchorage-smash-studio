--!nocheck
-- HERO-CHARS-001: ReplicatedStorage.HeroLooks（ナカマルと大はにわ 5 種類の見本）を組み立てる Studio 用スクリプト。
-- 実行場所: Roblox Studio の Edit モード（コマンドバーか Studio MCP の execute_luau）。ゲーム実行時には使わない（Rojo 管理外。結果は place に保存する）。
-- 何度流しても HeroLooks を作り直す。部品が足りないときは、何も変えずに止まる。
-- SurfaceAppearance の画像はゲームの中のスクリプトでは書きかえられないので、見本を place に置き、ゲームは写して使う。
-- 見本がないとき、ゲームは前の体で出す（TownRobotService・TownGiants）。
-- 元の形と画像: assets/meshes/hero_chars/・assets/textures/hero_chars/（2026-12-31 アップロード・14 こ全部 Approved）
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ROBOT = { model = 117340456912249, color = 138950160230442, normal = 80428133168666, rough = 72262293173341, metal = 74111937392876 }
local HANIWA = {
	model = 133312315449337, normal = 91114190668677, rough = 105436133938100, metal = 132774036086314,
	colors = { clay = 105998334838304, stone = 116539824936733, thunder = 130728024198553, boss = 70445410911409, king = 100548431814922 },
	extra = { stone = { "stoneBody", "stoneHead" }, thunder = { "thunderBody" }, king = { "kingBody", "kingHead" } },
}
local BASE = { "legL", "legR", "armL", "armR", "body", "head" }
-- ナカマルの部品: 体 15（画像つき）・目 2・足もとの目印 1
local ROBOT_NAMES = { "Head__eye", "UpperTorso__eye", "Origin_Marker_TownRobot" }
for _, name in ipairs({ "LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }) do
	table.insert(ROBOT_NAMES, name .. "__hero")
end
local HANIWA_NAMES = { "Origin_Marker_Haniwa" }
for _, list in ipairs({ BASE, HANIWA.extra.stone, HANIWA.extra.thunder, HANIWA.extra.king }) do
	for _, name in ipairs(list) do
		table.insert(HANIWA_NAMES, name .. "__hero")
	end
end

-- names の部品が 1 こずつそろっていることを確かめて返す（欠ける・重なる・知らない名前があれば、place を変える前に止まる）
local function meshesOf(id: number, names)
	local out = {}
	for _, d in ipairs(InsertService:LoadAsset(id):GetDescendants()) do
		if d:IsA("MeshPart") then
			assert(table.find(names, d.Name), "FAIL: 知らない部品 " .. d.Name)
			assert(not out[d.Name], "FAIL: 部品が重なっている " .. d.Name)
			out[d.Name] = d
		end
	end
	for _, name in ipairs(names) do
		assert(out[name], "FAIL: 部品がない " .. name)
	end
	return out
end

local function dress(source, set, color: number?)
	local p = source:Clone()
	p:ClearAllChildren()
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Color, p.TextureID = Color3.new(1, 1, 1), ""
	if color then
		local s = Instance.new("SurfaceAppearance")
		s.ColorMap, s.NormalMap = "rbxassetid://" .. color, "rbxassetid://" .. set.normal
		s.RoughnessMap, s.MetalnessMap = "rbxassetid://" .. set.rough, "rbxassetid://" .. set.metal
		s.Parent = p
	end
	return p
end

local folder = Instance.new("Folder")
folder.Name = "HeroLooks"

local robotParts = meshesOf(ROBOT.model, ROBOT_NAMES)
local robot = Instance.new("Model")
robot.Name = "Robot"
for name, d in pairs(robotParts) do
	local isHero = string.find(name, "__hero$") ~= nil
	dress(d, ROBOT, if isHero then ROBOT.color else nil).Parent = robot -- 目（__eye）は色が変わるので画像なし
end
robot.Parent = folder

local parts = meshesOf(HANIWA.model, HANIWA_NAMES)
local marker = parts.Origin_Marker_Haniwa
for kind, color in pairs(HANIWA.colors) do
	local m = Instance.new("Model")
	m.Name = "Haniwa_" .. kind
	local names = table.clone(BASE)
	table.move(HANIWA.extra[kind] or {}, 1, #(HANIWA.extra[kind] or {}), #names + 1, names)
	for _, name in ipairs(names) do
		dress(parts[name .. "__hero"], HANIWA, color).Parent = m
	end
	dress(marker, HANIWA, nil).Parent = m
	m.Parent = folder
end

local old = ReplicatedStorage:FindFirstChild("HeroLooks")
if old then
	old:Destroy()
end
folder.Parent = ReplicatedStorage
print(string.format("PASS: HeroLooks を作った（ナカマル %d 部品・大はにわ %d 種類）", #ROBOT_NAMES, #folder:GetChildren() - 1))
