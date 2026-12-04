-- P2-TOURNEY-001: 部屋の中のミニ大会のボタンと「大会 1/3」の字（クライアントだけ。大会を始める・数えるのはサーバー）。
-- (1) 対戦が動いていないとき（待っている・結果の画面・1 人の練習）、ジムのリングの近くにいて、モンコンを着けていない子に「大会」ボタン
--     （右下。「おうえん」と同じ場所。おうえんは対戦のあいだだけなので、同時には出ない）。押すとサーバーへ意図だけ送る（値なし）。
-- (2) 大会のあいだは、上のまん中（お知らせの下）に「大会 2/3」（何試合目か）。名前・勝ち数は出さない（サーバーからも来ない）。
--     お知らせ（Hud の toast・y=100〜134）と重ならないよう、その下に出す（Codex PR #90 P2）。1 人の練習のあいだは出さない（板と重なるため）
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)

local TO = Config.SMASH.TOURNEY

local TourneyUI = {}

local player = Players.LocalPlayer
local matchState = nil
local button, pill, pillLabel = nil, nil, nil
local lastPress = -math.huge

local function canStart()
	local st = matchState
	if not st or st.tourney ~= nil or ClientState.mode ~= "lobby" then
		return false
	end
	if not (st.phase == "idle" or st.phase == "result" or (st.phase == "running" and st.practice == true)) then
		return false
	end
	if player:GetAttribute("FightReady") == true then
		return false -- 技のボタンが出ている
	end
	if #Players:GetPlayers() < TO.MIN_PLAYERS then
		return false
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local center = Arena.ringCenter()
	return hrp ~= nil and center ~= nil and (hrp.Position - center).Magnitude <= TO.RANGE
end

local function refresh()
	if button then
		button.Visible = canStart()
	end
	if pill then
		local t = matchState and matchState.tourney
		-- 試合の状態がまだ届いていない（nil）ときも止まらない（ModeChanged が先に来たとき。PC の Play で 1 回出た）
		local practicing = matchState ~= nil and matchState.phase == "running" and matchState.practice == true
		local show = typeof(t) == "table" and typeof(t.round) == "number" and typeof(t.rounds) == "number" and ClientState.mode == "lobby" and not practicing
		pill.Visible = show
		if show then
			pillLabel.Text = t.round >= 1 and string.format(TO.TEXT.pill, math.floor(t.round), math.floor(t.rounds)) or TO.TEXT.pill_wait
		end
	end
end

local function press()
	local now = os.clock()
	if now - lastPress < TO.PRESS_INTERVAL or not canStart() then
		return
	end
	lastPress = now
	Remotes.Tourney:FireServer()
end

function TourneyUI.init()
	if not TO or TO.ENABLED ~= true then
		return
	end
	local touch = UserInputService.TouchEnabled
	local camera = Workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(800, 400)
	local jumpSpace = touch and ((math.min(view.X, view.Y) <= 500) and 104 or 190) or 14
	button = UI.button(UI.gui, TO.TEXT.button, UDim2.fromOffset(150, 60), UDim2.new(1, -jumpSpace, 1, -(18 + 60 + 12)), UI.colors.orange, press, { anchor = Vector2.new(1, 1), maxSize = 22, radius = 30 })
	button.BackgroundTransparency = 0.2
	button.Name = "TourneyButton"
	button.Visible = false

	pill = UI.frame(UI.gui, UDim2.fromOffset(200, 30), UDim2.new(0.5, 0, 0, 140), UI.colors.panel, { anchor = Vector2.new(0, 0), radius = 12, transparency = 0.15 })
	pill.Name = "TourneyRound"
	pill.Active = false
	pill.Visible = false
	pillLabel = UI.label(pill, "", UDim2.new(1, -12, 1, -4), UDim2.fromOffset(6, 2), { color = UI.colors.orange, maxSize = 18 })
	-- HUD-CLEAR-001: 上の帯のいちばん上の段の、時計（とふっとび）の右どなり（前は y=140 のまん中で、横向きのスマホでは自分の頭にかかった）。
	--   パソコン・タブレット: 時計（幅 170）の右。横向きのスマホ: 時計とふっとびを横にならべた帯（まん中から ±153）の右
	--   せまい画面（たて持ちのスマホなど）は、右のはし（10 あける）からはみ出さない幅にちぢめる（Codex PR #255 P2: はば 504 未満で右がはみ出した）
	UI.onLayout(function()
		local _, wide = UI.phone()
		local left = wide and 160 or 92
		-- 画面の大きさが変わった瞬間は UI.gui.AbsoluteSize がまだ古いので、カメラの ViewportSize を使う（PR #256 の Studio 確認）
		local camera = workspace.CurrentCamera
		local viewX = camera and camera.ViewportSize.X or 800
		local w = math.min(wide and 130 or 160, math.floor(viewX / 2 - left - 10))
		pill.Position = UDim2.new(0.5, left, 0, 8)
		pill.Size = UDim2.fromOffset(math.max(70, w), wide and 24 or 28)
	end)

	Remotes.SmashState.OnClientEvent:Connect(function(st)
		if typeof(st) == "table" then
			matchState = st
			refresh()
		end
	end)
	ClientState.ModeChanged:Connect(refresh)
	player:GetAttributeChangedSignal("FightReady"):Connect(refresh)
	-- 歩いてリングに近づいた・はなれた、人数が変わった、をときどき見る
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.25 then
			acc = 0
			refresh()
		end
	end)
end

return TourneyUI
