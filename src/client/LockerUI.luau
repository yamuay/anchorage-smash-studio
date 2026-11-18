-- ロッカールーム（FR-5.5）。タブで「たたかうそうび／にゅうじょうそうび」を切り替え、
-- 色のボタンを 1 回おせば着せ替え完了（タブ切替＋色で 2 タップ以内）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LoadoutTypes = require(Shared.LoadoutTypes)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)

local player = Players.LocalPlayer

local LockerUI = {}

local TABS = {
	{ group = "fight", label = "たたかうそうび" },
	{ group = "entrance", label = "にゅうじょうそうび" },
}

local panel, list, tabButtons
local currentGroup = "fight"
local camConnection
local modeConnection
local notifyFn = function() end

function LockerUI.setNotify(fn)
	notifyFn = fn
end

local function textColorFor(color)
	local lum = 0.3 * color.R + 0.59 * color.G + 0.11 * color.B
	return lum > 0.6 and UI.colors.ink or UI.colors.white
end

local function refresh()
	if not panel then
		return
	end
	for _, child in ipairs(list:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for _, tab in ipairs(TABS) do
		tabButtons[tab.group].BackgroundColor3 = (tab.group == currentGroup) and UI.colors.orange or Color3.fromRGB(150, 155, 175)
	end
	local profile = ClientState.profile
	if not profile then
		return
	end

	local order = 0
	for _, cat in ipairs(LoadoutTypes.CATEGORIES) do
		if cat.group == currentGroup then
			order += 1
			local row = UI.frame(list, UDim2.new(1, -8, 0, 128), nil, Color3.fromRGB(235, 238, 250), { radius = 12 })
			row.LayoutOrder = order
			UI.label(row, cat.label, UDim2.new(1, -16, 0, 34), UDim2.fromOffset(8, 4), { maxSize = 26 })
			local swatches = UI.frame(row, UDim2.new(1, -16, 0, 80), UDim2.fromOffset(8, 40), nil)
			local layout = Instance.new("UIListLayout")
			layout.FillDirection = Enum.FillDirection.Horizontal
			layout.Padding = UDim.new(0, 8)
			layout.Parent = swatches

			for _, entry in ipairs(cat.colors) do
				local unlocked = LoadoutTypes.isUnlocked(entry, profile.clears)
				local selected = profile.loadout[cat.id] == entry.id
				local label = entry.name
				if selected then
					label = "✓ " .. label
				elseif not unlocked then
					label = "ロック\nあそぶと\nかいほう"
				end
				local swatch = UI.button(
					swatches,
					label,
					UDim2.fromOffset(84, 80),
					nil,
					unlocked and entry.color or Color3.fromRGB(120, 124, 140),
					function()
						if unlocked then
							Remotes.SetLoadout:FireServer(cat.id, entry.id)
						else
							notifyFn("シャドーを クリアするか、バッグで がんばると つかえるよ")
						end
					end,
					{ color = unlocked and textColorFor(entry.color) or UI.colors.white, maxSize = 22, radius = 10 }
				)
				local stroke = swatch:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Thickness = selected and 6 or 2
					stroke.Color = selected and UI.colors.ink or UI.colors.white
				end
			end
		end
	end
end

local function build()
	panel = UI.frame(
		UI.gui,
		UDim2.new(0, 420, 1, -24),
		UDim2.new(1, -12, 0.5, 0),
		UI.colors.panel,
		{ anchor = Vector2.new(1, 0.5), radius = 16 }
	)
	panel.Visible = false
	UI.stroke(panel, UI.colors.orange, 4)
	local limit = Instance.new("UISizeConstraint") -- 小さい画面でも右側に収める
	limit.MaxSize = Vector2.new(420, math.huge)
	limit.Parent = panel

	UI.label(panel, "ロッカールーム", UDim2.new(1, -20, 0, 36), UDim2.fromOffset(10, 6), { maxSize = 30 })

	tabButtons = {}
	for i, tab in ipairs(TABS) do
		tabButtons[tab.group] = UI.button(
			panel,
			tab.label,
			UDim2.new(0.5, -14, 0, 46),
			UDim2.new((i - 1) * 0.5, (i == 1) and 10 or 4, 0, 46),
			UI.colors.orange,
			function()
				currentGroup = tab.group
				refresh()
			end,
			{ maxSize = 24 }
		)
	end

	list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Size = UDim2.new(1, -20, 1, -160)
	list.Position = UDim2.fromOffset(10, 98)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 8
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	UI.button(
		panel,
		"とじる",
		UDim2.new(1, -20, 0, 52),
		UDim2.new(0, 10, 1, -58),
		UI.colors.green,
		function()
			LockerUI.close()
		end,
		{ maxSize = 30 }
	)

	ClientState.ProfileChanged:Connect(refresh)
end

-- 画面とカメラを片づける。モードが locker でなくなったとき（閉じた・別の体験が始まった）に必ず通る
local function cleanup()
	if camConnection then
		camConnection:Disconnect()
		camConnection = nil
	end
	if modeConnection then
		modeConnection:Disconnect()
		modeConnection = nil
	end
	-- 入場シーンが始まったときは、入場のカメラを壊さないようカメラに触れない
	if ClientState.mode ~= "show" then
		local camera = Workspace.CurrentCamera
		camera.CameraType = Enum.CameraType.Custom
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			camera.CameraSubject = hum
		end
	end
	if panel then
		panel.Visible = false
	end
	Remotes.RequestAction:FireServer("lockerClose") -- どう抜けても、入場装備の表示を戻す
end

function LockerUI.open()
	if ClientState.mode ~= "lobby" then
		return
	end
	if not panel then
		build()
	end
	ClientState.setMode("locker")
	currentGroup = "fight"
	panel.Visible = true
	refresh()
	Remotes.RequestAction:FireServer("lockerOpen")

	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camConnection = RunService.RenderStepped:Connect(function()
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root then
			local eye = root.Position + root.CFrame.LookVector * 9 + Vector3.new(0, 1.4, 0)
			camera.CFrame = CFrame.lookAt(eye, root.Position + Vector3.new(0, 0.6, 0))
		end
	end)
	modeConnection = ClientState.ModeChanged:Connect(function(mode)
		if mode ~= "locker" then
			cleanup()
		end
	end)
end

function LockerUI.close()
	if ClientState.mode ~= "locker" then
		return
	end
	ClientState.setMode("lobby") -- cleanup（lockerClose の送信を含む）は ModeChanged から呼ばれる
end

return LockerUI
