-- ギア・着せ替え（FR-5）。見た目の部品をキャラクターに溶接するだけで、能力値には触らない。
-- 部品はサーバーで作るので、友だちの画面でも同じ装備が見える（FR-5.7）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LoadoutTypes = require(Shared.LoadoutTypes)
local PlayerData = require(script.Parent.PlayerData)

local GearService = {}

local FOLDER_NAME = "SmashGear"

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

local function categoryColor(loadout, categoryId)
	local entry = LoadoutTypes.getColor(categoryId, loadout[categoryId])
	return entry and entry.color or Color3.new(1, 1, 1)
end

-- 戦闘装備（グローブ・キックパンツ・アンクル・マウスピース）を体に付け直す。見た目だけ。モンコンとパープラチアットは MongkolService
function GearService.apply(player)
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
		local build = builders[cat.id]
		if build then
			build(char, folder, categoryColor(data.loadout, cat.id))
		end
	end
	folder.Parent = char
end

local function onCharacterAdded(player, char)
	char:WaitForChild("HumanoidRootPart", 10)
	char:WaitForChild("Head", 10)
	task.wait(0.4)
	if player.Character == char then
		GearService.apply(player)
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
end

return GearService
