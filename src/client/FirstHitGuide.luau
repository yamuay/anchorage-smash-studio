-- ONBOARD-HIT-001: はじめての人（サーバーの属性 OnboardNew が true）に、最初の技を出すまで、技のボタンを光るふちと字で指し示す。
-- 見た目だけ（本人の画面だけ）。何も送らない。消すのはサーバー（最初の技を受け取ると OnboardNew を false にする）。
-- ボタンは SmashHud が作る（かんたん操作は EasyButton・ふだんは Attack_jab）。見えているほうに付ける。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local UI = require(script.Parent.UI)

local FirstHitGuide = {}

local O = Config.ONBOARD
local player = Players.LocalPlayer
local ring, label, stroke = nil, nil, nil

-- そのボタンが本当に画面に出ているか（親の板が消えていれば出ていない）
local function shown(gui)
	local node = gui
	while node and node:IsA("GuiObject") do
		if not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil
end

local function target()
	local panel = UI.gui and UI.gui:FindFirstChild("SmashFightPanel", true)
	if not panel then
		return nil
	end
	local easy = UI.gui:FindFirstChild("EasyButton", true)
	if easy and shown(easy) then
		return easy
	end
	local jab = UI.gui:FindFirstChild("Attack_jab", true)
	if jab and shown(jab) then
		return jab
	end
	return nil
end

local function build()
	ring = Instance.new("Frame")
	ring.Name = "FirstHitGuide"
	ring.BackgroundTransparency = 1
	ring.Size = UDim2.new(1, 12, 1, 12)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Active = false -- 押せない（下のボタンをじゃましない）
	ring.ZIndex = 5
	UI.round(ring, 36)
	stroke = UI.stroke(ring, UI.colors.orange, 5)
	local text = UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled and O.TEXT.first_hit_key or O.TEXT.first_hit
	local pill = UI.frame(ring, UDim2.fromOffset(210, 30), UDim2.new(0.5, 0, 0, -8), UI.colors.orange, { anchor = Vector2.new(0.5, 1), radius = 15 })
	pill.Active = false
	pill.ZIndex = 5
	label = UI.label(pill, text, UDim2.new(1, -12, 1, -4), UDim2.fromOffset(6, 2), { color = UI.colors.white, maxSize = 18 })
	label.ZIndex = 6
end

function FirstHitGuide.init()
	if not (O and O.HIT_GUIDE == true) then
		return
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		local want = player:GetAttribute("OnboardNew") == true
		if not want then
			if ring then
				ring.Parent = nil
			end
			return
		end
		acc += dt
		if not ring then
			build()
		end
		-- 0.25 秒ごとに、見えているボタンへ付けなおす（かんたん操作の切りかえ・スマホの並べかえにも合う）
		if acc >= 0.25 or ring.Parent == nil then
			acc = 0
			local t = target()
			if ring.Parent ~= t then
				ring.Parent = t
			end
		end
		if stroke and ring.Parent then
			stroke.Transparency = 0.15 + 0.45 * (0.5 + 0.5 * math.sin(os.clock() * 6)) -- 光るふちが、ゆっくり点めつ
		end
	end)
end

return FirstHitGuide
