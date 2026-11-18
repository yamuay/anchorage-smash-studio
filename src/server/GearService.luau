-- ギア・着せ替え（FR-5）。見た目の部品をキャラクターに溶接するだけで、能力値には触らない。
-- 部品はサーバーで作るので、友だちの画面でも同じ装備が見える（FR-5.7）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LoadoutTypes = require(Shared.LoadoutTypes)
local PlayerData = require(script.Parent.PlayerData)

local GearService = {}

local FOLDER_NAME = "SmashGear"
local fullMode = {} -- [player] = true なら入場装備も表示（ロッカー・入場シーンの間）
local keepEntrance = {} -- [player] = true なら入場のあとも入場装備のまま（FR-5.10。見た目のみ）

local function findPart(char, names)
	for _, name in ipairs(names) do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			return p
		end
	end
	return nil
end

local function newPart(name, size, color, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Massless = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Anchored = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	return p
end

local function attach(folder, base, part, offset)
	part.CFrame = base.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = base
	weld.Part1 = part
	weld.Parent = part
	part.Parent = folder
end

local function faceOffset(head, dy)
	local att = head:FindFirstChild("FaceFrontAttachment")
	local pos = att and att.Position or Vector3.new(0, 0, -head.Size.Z / 2)
	return CFrame.new(pos + Vector3.new(0, dy, 0))
end

local builders = {}

function builders.gloves(char, folder, color)
	for _, names in ipairs({ { "LeftHand", "Left Arm" }, { "RightHand", "Right Arm" } }) do
		local base = findPart(char, names)
		if base then
			local g = newPart("Glove", Vector3.new(1.45, 1.45, 1.45), color, Enum.PartType.Ball)
			attach(folder, base, g, CFrame.new(0, -base.Size.Y / 2 + 0.05, 0))
		end
	end
end

function builders.kickPants(char, folder, color)
	local waist = findPart(char, { "LowerTorso" })
	if waist then
		local band = newPart("Waistband", waist.Size + Vector3.new(0.12, 0.15, 0.12), color)
		attach(folder, waist, band, CFrame.new())
	end
	for _, names in ipairs({ { "LeftUpperLeg", "Left Leg" }, { "RightUpperLeg", "Right Leg" } }) do
		local base = findPart(char, names)
		if base then
			local isUpper = string.find(base.Name, "Upper") ~= nil
			local h = isUpper and base.Size.Y * 0.95 or base.Size.Y * 0.55
			local y = isUpper and 0 or (base.Size.Y / 2 - h / 2)
			local shorts = newPart("Shorts", Vector3.new(base.Size.X + 0.12, h, base.Size.Z + 0.12), color)
			attach(folder, base, shorts, CFrame.new(0, y, 0))
		end
	end
end

function builders.anklePads(char, folder, color)
	for _, names in ipairs({ { "LeftLowerLeg", "Left Leg" }, { "RightLowerLeg", "Right Leg" } }) do
		local base = findPart(char, names)
		if base then
			local pad = newPart("AnklePad", Vector3.new(base.Size.X + 0.15, 0.5, base.Size.Z + 0.15), color)
			attach(folder, base, pad, CFrame.new(0, -base.Size.Y / 2 + 0.3, 0))
		end
	end
end

function builders.mouthguard(char, folder, color)
	local head = findPart(char, { "Head" })
	if head then
		local m = newPart("Mouthguard", Vector3.new(0.55, 0.14, 0.14), color)
		attach(folder, head, m, faceOffset(head, -0.27) * CFrame.new(0, 0, -0.02))
	end
end

function builders.entranceRobe(char, folder, color)
	local torso = findPart(char, { "UpperTorso", "Torso" })
	if not torso then
		return
	end
	local cape = newPart("RobeCape", Vector3.new(torso.Size.X * 1.1, 3.1, 0.16), color)
	attach(folder, torso, cape, CFrame.new(0, torso.Size.Y / 2 - 1.5, torso.Size.Z / 2 + 0.12))
	local trim = newPart("RobeTrim", Vector3.new(torso.Size.X * 1.1, 0.2, 0.2), Color3.fromRGB(240, 190, 60))
	attach(folder, torso, trim, CFrame.new(0, torso.Size.Y / 2 - 3.0, torso.Size.Z / 2 + 0.12))
	for _, side in ipairs({ -1, 1 }) do
		local s = newPart("RobeShoulder", Vector3.new(0.95, 0.3, torso.Size.Z + 0.35), color)
		attach(folder, torso, s, CFrame.new(side * (torso.Size.X / 2 + 0.05), torso.Size.Y / 2, 0))
	end
end

function builders.entranceMask(char, folder, color)
	local head = findPart(char, { "Head" })
	if head then
		local band = newPart("MaskBand", Vector3.new(1.3, 0.4, 0.14), color)
		band.Transparency = 0.15
		attach(folder, head, band, faceOffset(head, 0.12) * CFrame.new(0, 0, -0.03))
	end
end

local function categoryColor(loadout, categoryId)
	local entry = LoadoutTypes.getColor(categoryId, loadout[categoryId])
	return entry and entry.color or Color3.new(1, 1, 1)
end

-- full = true で入場ガウン・入場マスクも出す（入場シーン・ロッカールームの確認）
function GearService.apply(player, full)
	if full ~= nil then
		fullMode[player] = full
	end
	local char = player.Character
	local data = PlayerData.get(player)
	if not char or not data then
		return
	end
	local old = char:FindFirstChild(FOLDER_NAME)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, cat in ipairs(LoadoutTypes.CATEGORIES) do
		if cat.group == "fight" or fullMode[player] or keepEntrance[player] then
			local build = builders[cat.id]
			if build then
				build(char, folder, categoryColor(data.loadout, cat.id))
			end
		end
	end
	folder.Parent = char
end

-- 入場のあとの選択（FR-5.10）。true なら入場ガウン・マスクのまま、false なら戦闘装備だけ（既定）
function GearService.setKeepEntrance(player, keep)
	local value = keep and true or nil
	if keepEntrance[player] == value then
		return
	end
	keepEntrance[player] = value
	GearService.apply(player)
end

-- すでに同じ表示なら何もしない（部品を作り直さない）
function GearService.setFull(player, full)
	if (fullMode[player] or false) == full then
		return
	end
	GearService.apply(player, full)
end

local function onCharacterAdded(player, char)
	char:WaitForChild("HumanoidRootPart", 10)
	char:WaitForChild("Head", 10)
	task.wait(0.4)
	if player.Character == char then
		GearService.apply(player, false) -- リスポーン後は戦闘装備だけ（ロッカーを開いたまま死んでも残さない）
	end
end

function GearService.init()
	local function hook(player)
		player.CharacterAdded:Connect(function(char)
			task.spawn(onCharacterAdded, player, char)
		end)
		if player.Character then
			task.spawn(onCharacterAdded, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in ipairs(Players:GetPlayers()) do
		hook(player)
	end
	PlayerData.Loaded:Connect(function(player)
		GearService.apply(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		fullMode[player] = nil
		keepEntrance[player] = nil
	end)
end

return GearService
