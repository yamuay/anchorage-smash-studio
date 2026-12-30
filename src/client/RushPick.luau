-- RUN-10MIN-001: ステージの間に出る「パワーを 1つ えらぼう！」の板（本人の画面だけ・ボタン 3 つ）。
-- 出す・消すはサーバーの知らせ（Remotes.Ui の "rush"）で決まる: { s = "end", pick = { power = { 数, 数, 数 }, next }, nextIn } で出し、
-- "run"・"off"・"picked"・pick の付かない "end" で消す。送るのは番号 1 つ（Remotes.RushPick: 1〜3）だけで、受け取るか・どう効くかはサーバーが決める。
-- えらばなければ、時間が来た時にサーバーがいつもの 1 つにする。くじ・お金・保存なし。点めつなし
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)

local R = Config.SMASH_RUSH
local T = R and R.TEXT
local W, H = 520, 176

local RushPick = {}

local panel, title, autoLabel, scaler = nil, nil, nil, nil
local starLabels = {}
local closeAt = nil -- 出している間: 時間切れになる時（この画面の時計）
local shownLeft = nil

local function hide()
	closeAt = nil
	if panel then
		panel.Visible = false
	end
end

local function send(index: number)
	if closeAt == nil then
		return
	end
	Remotes.RushPick:FireServer(index)
	hide() -- 2 回送らない
end

-- 上の帯とお知らせの下に置く（画面のまん中の自分の体を、なるべくかくさない）。スマホは右のボタンの列をあける
local function place()
	if not panel then
		return
	end
	local camera = Workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(800, 600)
	local top = UI.noticeY() + 38
	local left, right = 16, 16
	if UI.phone() then
		right = if view.X > view.Y then 170 else 16
		-- 「大きく／小さく」のボタン（SizeClient）と、まわりの点の輪にかからない所まで（機種で場所がちがうので、今の場所を見る）
		local sizeGui = Players.LocalPlayer.PlayerGui:FindFirstChild("TownSizeGui")
		local size = sizeGui and sizeGui:FindFirstChild("SizeButton")
		if view.X > view.Y and size and size:IsA("GuiObject") and size.AbsoluteSize.X > 0 then
			right = math.max(right, UI.gui.AbsolutePosition.X + view.X - size.AbsolutePosition.X + 12 + 8)
		end
	end
	local room = view.X - left - right
	local k = math.max(0.3, math.min(1, room / W, view.Y * 0.4 / H))
	scaler.Scale = k
	panel.Position = UDim2.fromOffset(left + room / 2, top)
	UI.scaleText(panel, k)
end

local function build()
	panel = UI.frame(UI.gui, UDim2.fromOffset(W, H), UDim2.fromOffset(0, 0), UI.colors.panel, { anchor = Vector2.new(0.5, 0), radius = 16, transparency = 0.1 })
	panel.Name = "RushPick"
	panel.Visible = false
	panel.ZIndex = 20
	UI.stroke(panel, UI.colors.gold, 3)
	scaler = Instance.new("UIScale")
	scaler.Parent = panel
	title = UI.label(panel, "", UDim2.new(1, -20, 0, 30), UDim2.fromOffset(10, 6), { maxSize = 26 })
	title.ZIndex = 21
	local colors = { UI.colors.orange, UI.colors.blue, UI.colors.orange }
	local texts = { T.pick_strong, T.pick_wide, T.pick_chain }
	for i = 1, 3 do
		local button = UI.button(panel, texts[i], UDim2.fromOffset(160, 100), UDim2.fromOffset(10 + (i - 1) * 170, 40), colors[i], function()
			send(i)
		end, { maxSize = 24 })
		button.Name = "Pick" .. i
		button.ZIndex = 21
		-- 今までにえらんだ数（★ の数）
		local star = UI.label(button, "", UDim2.new(1, -8, 0, 18), UDim2.new(0, 4, 1, -20), { color = UI.colors.gold, maxSize = 18 })
		star.ZIndex = 22
		starLabels[i] = star
	end
	autoLabel = UI.label(panel, "", UDim2.new(1, -20, 0, 24), UDim2.fromOffset(10, 146), { maxSize = 20 })
	autoLabel.ZIndex = 21
	UI.onLayout(place)
	UI.gui:GetAttributeChangedSignal("MissionBottom"):Connect(place)
end

local function show(pick, seconds: number)
	if not panel then
		build()
	end
	local power = if type(pick.power) == "table" then pick.power else {}
	for i, star in ipairs(starLabels) do
		star.Text = string.rep("★", math.clamp(math.floor(tonumber(power[i]) or 0), 0, 9))
	end
	title.Text = string.format(T.pick_title, math.max(1, math.floor(tonumber(pick.next) or 1)))
	closeAt = os.clock() + math.clamp(seconds, 1, 30)
	shownLeft = nil
	place()
	panel.Visible = true
end

function RushPick.init()
	if not (type(R) == "table" and R.ENABLED == true and type(R.RUN) == "table" and R.RUN.ENABLED == true) then
		return
	end
	Remotes.Ui.OnClientEvent:Connect(function(event, data)
		if event ~= "rush" or type(data) ~= "table" or data.s == "invite" then
			return
		end
		local seconds = tonumber(data.nextIn)
		if data.s == "end" and type(data.pick) == "table" and seconds and seconds > 0 then
			show(data.pick, seconds)
		else
			hide()
		end
	end)
	RunService.Heartbeat:Connect(function()
		if closeAt == nil then
			return
		end
		local left = math.max(0, math.ceil(closeAt - os.clock()))
		if left <= 0 then
			hide()
			return
		end
		panel.Visible = not UI.talkOpen()
		if left ~= shownLeft then
			shownLeft = left
			autoLabel.Text = string.format(T.pick_auto, left)
		end
	end)
end

return RushPick
