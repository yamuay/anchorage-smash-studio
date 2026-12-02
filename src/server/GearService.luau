-- ギア・着せ替え（FR-5）。見た目の部品をキャラクターに溶接するだけで、能力値には触らない。
-- 部品はサーバーで作るので、友だちの画面でも同じ装備が見える（FR-5.7）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LoadoutTypes = require(Shared.LoadoutTypes)
local Config = require(Shared.Config)
local PlayerData = require(script.Parent.PlayerData)
local GearLook = require(script.Parent.GearLook)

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

local G = Config.GEAR_REAL
local FB = G and G.FALLBACK or {}

-- GEAR-REAL-001: えらんだ色と、もようのカテゴリ（pattern = of）でえらんだもよう
local function lookOf(loadout, categoryId)
	local entry = LoadoutTypes.pick(loadout, categoryId)
	local color = entry and entry.color or Color3.new(1, 1, 1)
	local pattern = "plain"
	for _, cat in ipairs(LoadoutTypes.CATEGORIES) do
		if cat.pattern == categoryId then
			local p = LoadoutTypes.pick(loadout, cat.id)
			pattern = p and p.id or pattern
		end
	end
	return color, pattern
end

-- メッシュが無いときのグローブ（前の球より作りこんだ部品: 革のこぶし・手首の筒・親指・白いふち）
local function fallbackGlove(folder, base, color, side)
	local material = FB.GLOVE_MATERIAL or Enum.Material.SmoothPlastic
	local fist = newPart("Glove", Vector3.new(1.45, 1.45, 1.45), color, Enum.PartType.Ball)
	fist.Material = material
	attach(folder, base, fist, CFrame.new(0, -base.Size.Y / 2 + 0.05, -0.05))
	local cuff = newPart("GloveCuff", Vector3.new(0.75, 1.1, 1.1), color, Enum.PartType.Cylinder)
	cuff.Material = material
	attach(folder, base, cuff, CFrame.new(0, -base.Size.Y / 2 + 0.75, 0) * CFrame.Angles(0, 0, math.rad(90)))
	local trim = newPart("GloveTrim", Vector3.new(0.12, 1.16, 1.16), FB.TRIM or Color3.new(1, 1, 1), Enum.PartType.Cylinder)
	trim.Material = Enum.Material.SmoothPlastic
	attach(folder, base, trim, CFrame.new(0, -base.Size.Y / 2 + 1.1, 0) * CFrame.Angles(0, 0, math.rad(90)))
	local thumb = newPart("GloveThumb", Vector3.new(0.45, 0.45, 0.45), color, Enum.PartType.Ball)
	thumb.Material = material
	attach(folder, base, thumb, CFrame.new(-side * 0.42, -base.Size.Y / 2 + 0.2, -0.55))
end

function builders.gloves(char, folder, loadout)
	local color, pattern = lookOf(loadout, "gloves")
	for _, info in ipairs({ { { "LeftHand", "Left Arm" }, "Gear_Glove_L", -1 }, { { "RightHand", "Right Arm" }, "Gear_Glove_R", 1 } }) do
		local base = findPart(char, info[1])
		if base then
			local s = G and G.GLOVE_SCALE or 1
			local mesh = string.find(base.Name, "Hand") and GearLook.put(folder, base, info[2], "glove", pattern, color, CFrame.new(), Vector3.new(s, s, s))
			if not mesh then
				fallbackGlove(folder, base, color, info[3])
			end
		end
	end
end

-- メッシュが無いときのトランクス（布の材質・ウエストの白いふち）
local function fallbackTrunks(char, folder, color)
	local material = FB.TRUNKS_MATERIAL or Enum.Material.SmoothPlastic
	local waist = findPart(char, { "LowerTorso" })
	if waist then
		local band = newPart("Waistband", waist.Size + Vector3.new(0.12, 0.15, 0.12), color)
		band.Material = material
		attach(folder, waist, band, CFrame.new())
		local trim = newPart("WaistTrim", Vector3.new(waist.Size.X + 0.16, 0.08, waist.Size.Z + 0.16), FB.TRIM or Color3.new(1, 1, 1))
		attach(folder, waist, trim, CFrame.new(0, waist.Size.Y / 2 + 0.02, 0))
	end
	for _, names in ipairs({ { "LeftUpperLeg", "Left Leg" }, { "RightUpperLeg", "Right Leg" } }) do
		local base = findPart(char, names)
		if base then
			local isUpper = string.find(base.Name, "Upper") ~= nil
			local h = isUpper and base.Size.Y * 0.95 or base.Size.Y * 0.55
			local y = isUpper and 0 or (base.Size.Y / 2 - h / 2)
			local shorts = newPart("Shorts", Vector3.new(base.Size.X + 0.12, h, base.Size.Z + 0.12), color)
			shorts.Material = material
			attach(folder, base, shorts, CFrame.new(0, y, 0))
		end
	end
end

function builders.kickPants(char, folder, loadout)
	local color, pattern = lookOf(loadout, "kickPants")
	local waist = findPart(char, { "LowerTorso" })
	local legs = { findPart(char, { "LeftUpperLeg" }), findPart(char, { "RightUpperLeg" }) }
	local N = G and G.NOMINAL
	-- メッシュはウエストと両足がそろうときだけ（R15）。足りなければ部品で出す
	if waist and legs[1] and legs[2] and N and GearLook.has("Gear_TrunksWaist", "trunks", pattern) then
		local lt = N.lowerTorso
		local sx, sz = waist.Size.X / lt.X, waist.Size.Z / lt.Z
		GearLook.put(folder, waist, "Gear_TrunksWaist", "trunks", pattern, color, CFrame.new(), Vector3.new(sx, (sx + sz) / 2, sz))
		for i, name in ipairs({ "Gear_TrunksLeg_L", "Gear_TrunksLeg_R" }) do
			local leg = legs[i]
			local ul = N.upperLeg
			local s = Vector3.new(leg.Size.X / ul.X, leg.Size.Y / ul.Y, leg.Size.Z / ul.Z)
			GearLook.put(folder, leg, name, "trunks", pattern, color, CFrame.new(), s)
		end
		return
	end
	fallbackTrunks(char, folder, color)
end

function builders.anklePads(char, folder, loadout)
	local color = lookOf(loadout, "anklePads")
	for _, names in ipairs({ { "LeftLowerLeg", "Left Leg" }, { "RightLowerLeg", "Right Leg" } }) do
		local base = findPart(char, names)
		if base then
			local pad = newPart("AnklePad", Vector3.new(base.Size.X + 0.15, 0.5, base.Size.Z + 0.15), color)
			attach(folder, base, pad, CFrame.new(0, -base.Size.Y / 2 + 0.3, 0))
		end
	end
end

function builders.mouthguard(char, folder, loadout)
	local color = lookOf(loadout, "mouthguard")
	local head = findPart(char, { "Head" })
	if head then
		local m = newPart("Mouthguard", Vector3.new(0.55, 0.14, 0.14), color)
		attach(folder, head, m, faceOffset(head, -0.27) * CFrame.new(0, 0, -0.02))
	end
end

-- 戦闘装備（グローブ・トランクス・アンクル・マウスピース）を体に付け直す。見た目だけ。モンコンとパープラチアットは MongkolService
-- （パープラチアットの色ともようは、ここではなく MongkolService がロッカーの選択を読んで付ける）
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
			build(char, folder, data.loadout)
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
