-- P2-RALLY-001: リングラリーの回数の字（クライアントだけ）。サーバーの知らせ "rally"（回数・きょうのいちばん）と "rallyMiss"（落ちた）を受ける。
-- 知らせはコートの近くの子にしか来ない。みんなの回数だけで、だれが打った・落としたかは来ない・出さない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)

local R = Config.SMASH.RALLY

local RallyUI = {}

local pill, label, bestLabel, pillScale = nil, nil, nil, nil
local token = 0

local function show(text, best, seconds)
	if ClientState.mode ~= "lobby" then
		return
	end
	label.Text = text
	bestLabel.Text = best > 0 and string.format(R.TEXT.best, best) or ""
	pillScale.Scale = UI.placeBanner(pill) -- HUD-CLEAR-001: 上の帯のすぐ下。横向きのスマホは小さく（前は y=100 で、スマホでは頭にかかった）
	pill.Visible = true
	token += 1
	local my = token
	task.delay(seconds, function()
		if my == token then
			pill.Visible = false
		end
	end)
end

function RallyUI.init()
	if not R or R.ENABLED ~= true then
		return
	end
	pill = UI.frame(UI.gui, UDim2.fromOffset(240, 52), UDim2.new(0.5, 0, 0, 100), UI.colors.panel, { anchor = Vector2.new(0.5, 0), radius = 14, transparency = 0.15 })
	pill.Name = "RallyCount"
	pill.Active = false
	pill.Visible = false
	label = UI.label(pill, "", UDim2.new(1, -12, 0, 30), UDim2.fromOffset(6, 2), { color = UI.colors.orange, maxSize = 24 })
	bestLabel = UI.label(pill, "", UDim2.new(1, -12, 0, 18), UDim2.fromOffset(6, 32), { color = UI.colors.ink, maxSize = 14 })
	pillScale = Instance.new("UIScale")
	pillScale.Parent = pill
	Remotes.Ui.OnClientEvent:Connect(function(event, data)
		if typeof(data) ~= "table" then
			return
		end
		local count = typeof(data.count) == "number" and math.max(0, math.floor(data.count)) or 0
		local best = typeof(data.best) == "number" and math.max(0, math.floor(data.best)) or 0
		if event == "rally" then
			if count > 0 then
				show(string.format(R.TEXT.count, count), best, 3)
			end
		elseif event == "rallyMiss" then
			show(string.format(R.TEXT.miss, count), best, 2.5)
		end
	end)
end

return RallyUI
