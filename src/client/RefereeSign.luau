-- P2-REFEREE-001: レフェリーの合図（オーナー 2026-12-03「おすすめの案で進めてください」・提案 proposals-2026-12-03 の③）。
-- クライアントだけの見た目。時間・勝ち負け・ダメージ・ふっとび（§8-SMASH）・カメラ（S5）は変えない。新しい通信なし（SmashState の phase・round を読むだけ）。
-- ジムの 2 人以上の試合（1 人の練習・スパー・街では出さない）に出ている子（観戦席の子をふくむ）だけ:
--   試合が始まったとき（phase が running になり、round が新しい）: 画面の上（時計の下・まん中はふさがない）に「ファイト！」の板を 1 秒。
--   試合が時間で終わったとき（running → result）: 同じ場所に「ストップ！」の板を 1 秒。
-- コーチを待たせない・試合の始まりはサーバーのまま（S1）。ゴングの音は今のまま（音は足さない）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local Intl = require(script.Parent.Intl)

local player = Players.LocalPlayer
local R = Config.SMASH.REFEREE

local RefereeSign = {}

local plate, label, sub, scale
local token = 0
local lastPhase = nil
local startedRound = nil -- 「ファイト！」を出した試合の番号
local stoppedRound = nil -- 「ストップ！」を出した試合の番号
local runningRound = nil -- いま running の試合の番号（終わりの合図を出してよい試合）

local function myKey()
	return tostring(player.UserId)
end

-- この子に出すか（ジムの 2 人以上の試合に出ている・観戦席をふくむ）
local function involved(state)
	if typeof(state) ~= "table" or state.practice == true or state.spar == true then
		return false
	end
	if typeof(state.fighters) ~= "number" or state.fighters < 2 then
		return false -- 1 人の練習・スパー（コーチは人数に入らない）には出さない
	end
	local inMatch = typeof(state.participants) == "table" and state.participants[myKey()] == true
	if not (inMatch and ClientState.mode == "lobby") then
		return false
	end
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	return not (hrp and Arena.inTown(hrp.Position))
end

-- 試合が始まってすぐか（endsAt と duration から。分からないときは出す）
local function justStarted(state)
	if typeof(state.endsAt) ~= "number" or typeof(state.duration) ~= "number" then
		return true
	end
	local elapsed = state.duration - (state.endsAt - Workspace:GetServerTimeNow())
	return elapsed <= R.FRESH
end

local function build()
	plate = Instance.new("Frame")
	plate.Name = "RefereeSign"
	plate.AnchorPoint = Vector2.new(0.5, 0)
	plate.Position = UDim2.new(0.5, 0, 0, R.TOP) -- 出すときに UI.placeBanner が置き直す（HUD-CLEAR-001）
	plate.Size = UDim2.fromOffset(220, 58)
	plate.BackgroundColor3 = UI.colors.ink
	plate.BackgroundTransparency = 0.15
	plate.Visible = false
	plate.ZIndex = 20
	plate.Parent = UI.gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = plate
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 3
	stroke.Parent = plate
	scale = Instance.new("UIScale")
	scale.Parent = plate
	label = UI.label(plate, "", UDim2.new(1, 0, 0, 40), UDim2.new(0.5, 0, 0, 4), {
		anchor = Vector2.new(0.5, 0),
		color = Color3.new(1, 1, 1),
		maxSize = 34,
	})
	label.ZIndex = 21
	sub = UI.label(plate, "", UDim2.new(1, 0, 0, 14), UDim2.new(0.5, 0, 1, -4), {
		anchor = Vector2.new(0.5, 1),
		color = Color3.fromRGB(220, 220, 220),
		maxSize = 13,
	})
	sub.ZIndex = 21
end

local function show(text, en, color)
	if not plate then
		build()
	end
	label.Text = text
	label.TextColor3 = color
	sub.Text = en or ""
	sub.Visible = en ~= nil
	plate.Visible = true
	local k = UI.placeBanner(plate) -- HUD-CLEAR-001: 上の帯のすぐ下。横向きのスマホは小さく（前は y=104 で、スマホでは戦う 2 人にかかった）
	scale.Scale = 0.6 * k
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = k }):Play()
	token += 1
	local my = token
	task.delay(R.SECONDS, function()
		if my == token and plate then
			plate.Visible = false
		end
	end)
end

local function onState(state)
	if typeof(state) ~= "table" then
		return
	end
	local phase = state.phase
	local round = state.round
	if phase == "running" then
		runningRound = round
		-- 新しい試合は round で見分ける（1 人の練習の途中で 2 人目が来ると、phase は running のまま round だけ変わる。Codex PR #246 P2）。
		-- 途中から「出る子」になった場合に試合の半ばで出さないよう、始まって FRESH 秒のうちだけ
		if round ~= nil and startedRound ~= round and justStarted(state) and involved(state) then
			startedRound = round
			show(R.TEXT.fight, Intl.text("fight"), Color3.fromRGB(R.FIGHT_COLOR[1], R.FIGHT_COLOR[2], R.FIGHT_COLOR[3]))
		end
	elseif phase == "result" then
		-- 時間で終わったときだけ（running のあとの result）。同じ試合で 1 回
		if lastPhase == "running" and runningRound ~= nil and stoppedRound ~= runningRound and involved(state) then
			stoppedRound = runningRound
			show(R.TEXT.stop, Intl.text("stop"), Color3.fromRGB(R.STOP_COLOR[1], R.STOP_COLOR[2], R.STOP_COLOR[3]))
		end
	end
	lastPhase = phase
end

function RefereeSign.init()
	if not R or not R.ENABLED then
		return
	end
	Remotes.SmashState.OnClientEvent:Connect(onState)
end

return RefereeSign
