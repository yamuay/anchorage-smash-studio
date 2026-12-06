-- TOWN-SIGNAL-001: 「タオルとどけ」の砂時計・みんなで届けた数・「やめる」・結果の板（本人の画面だけ）。
-- 入るのは広場の台の ProximityPrompt（サーバーが受ける）。ここから送るのは TownSignal の意図（"leave"・"again"・"sync"）だけ。
-- 入っているか・のこりの秒・みんなの数・結果はサーバーの知らせ "state" で来る。1 人ずつの数・名前・順位は来ない（出さない）。
-- 形は TownTailUI と同じ（しっぽ取りとは同時に遊べないので、砂時計は同じ場所）。
-- 置き場所は HUD-CLEAR-001 の決まり: 砂時計は上の帯のすぐ下・結果の板は画面の左がわ（自分のキャラをかくさない）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)

local T = Config.TOWN_SIGNAL

local TownSignalUI = {}

local player = Players.LocalPlayer

local state = { playing = false, basket = 0, canAgain = false }
local leftAt = nil -- 砂時計が 0 になる os.clock()
local done = nil -- { basket }（みんなで届けた数）
local doneAt = 0
local timerPill, timerLabel, quitButton = nil, nil, nil
local resultPanel, resultScale, titleLabel, mineLabel, againButton, endButton = nil, nil, nil, nil, nil, nil

local function fmt(seconds)
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function updateTimer()
	if not timerPill or not timerPill.Visible then
		return
	end
	local left = leftAt and (leftAt - os.clock()) or 0
	timerLabel.Text = "⏳ " .. fmt(left) .. "  " .. string.format(T.TEXT.count, state.basket)
end

-- かごの上の「とどけた ○か所」の札（みんなに見える）。遊んでいる子の画面では、上の砂時計に同じ数があり、
-- 台から旗の方を向くと札が「ここ！」の方向に重なるので、自分の画面だけで字をかくす（サーバーは Visible をさわらない・Studio 確認 2026-12-06）
local function hideCountWhilePlaying()
	local world = workspace:FindFirstChild("SmashWorld")
	local town = world and world:FindFirstChild("FukuokaTown")
	local signal = town and town:FindFirstChild("Signal")
	local post = signal and signal:FindFirstChild("Signal_Post")
	local gui = post and post:FindFirstChild("SignalCount")
	local label = gui and gui:FindFirstChildWhichIsA("TextLabel")
	if label then
		label.Visible = not state.playing
	end
end

local function refresh()
	if not timerPill then
		return
	end
	hideCountWhilePlaying()
	timerPill.Visible = state.playing
	quitButton.Visible = state.playing
	resultPanel.Visible = (not state.playing) and done ~= nil
	if done then
		titleLabel.Text = T.TEXT.done
		if done.basket <= 0 then
			mineLabel.Text = T.TEXT.zero -- 「0か所」とは出さない
		else
			mineLabel.Text = string.format(T.TEXT.all, done.basket)
		end
		againButton.Visible = state.canAgain
	end
	updateTimer()
end

function TownSignalUI.init()
	if not (T and T.ENABLED) then
		return
	end
	-- 砂時計とみんなの数（画面の上のまん中・小さく）と「やめる」
	timerPill = UI.frame(UI.gui, UDim2.fromOffset(230, 34), UDim2.new(0.5, 0, 0, 112), UI.colors.panel, { anchor = Vector2.new(0.5, 0), radius = 12, transparency = 0.1 })
	timerPill.Name = "TownSignalTimer"
	timerPill.Visible = false
	timerLabel = UI.label(timerPill, "", UDim2.new(1, -12, 1, -4), UDim2.fromOffset(6, 2), { maxSize = 20 })
	quitButton = UI.button(UI.gui, T.TEXT.quit, UDim2.fromOffset(72, 34), UDim2.new(0.5, 120, 0, 112), UI.colors.ink, function()
		Remotes.TownSignal:FireServer("leave")
	end, { maxSize = 16 })
	quitButton.Name = "TownSignalQuit"
	quitButton.Visible = false

	-- 結果の板（本人だけ・左がわ）。「もう一度」と「終わる」は同じ大きさ
	resultPanel = UI.frame(UI.gui, UDim2.fromOffset(280, 172), UDim2.new(0, 10, 0, 108), UI.colors.panel, { radius = 16, transparency = 0.05 })
	resultPanel.Name = "TownSignalResult"
	resultPanel.Visible = false
	resultScale = Instance.new("UIScale")
	resultScale.Parent = resultPanel
	titleLabel = UI.label(resultPanel, "", UDim2.new(1, -20, 0, 34), UDim2.fromOffset(10, 6), { maxSize = 24 })
	mineLabel = UI.label(resultPanel, "", UDim2.new(1, -20, 0, 62), UDim2.fromOffset(10, 42), { maxSize = 30, color = UI.colors.red })
	againButton = UI.button(resultPanel, T.TEXT.again, UDim2.new(0.5, -14, 0, 46), UDim2.new(0, 10, 1, -56), UI.colors.red, function()
		-- 板はここでは消さない。入れたらサーバーの知らせ（playing）で消える。
		-- 入れなかったとき（台から遠い・送る間かくが短い）に板が消えると、もう一度おせなくなる（r369 の確認）
		Remotes.TownSignal:FireServer("again")
	end, { maxSize = 20 })
	endButton = UI.button(resultPanel, T.TEXT.stop, UDim2.new(0.5, -14, 0, 46), UDim2.new(0.5, 4, 1, -56), UI.colors.ink, function()
		done = nil
		Remotes.TownSignal:FireServer("leave")
		refresh()
	end, { maxSize = 20 })

	UI.onLayout(function()
		-- お知らせの帯（Hud の Notice・高さ 34）が上の帯のすぐ下（UI.bandY）に出るので、その下に置く。
		-- Studio 確認 2026-12-05: 同じ高さに置くと「取った！」「取られた！」が砂時計にかくれて読めなかった
		local top = UI.bandY() + 40
		timerPill.Position = UDim2.new(0.5, 0, 0, top)
		quitButton.Position = UDim2.new(0.5, 120, 0, top)
		local k = UI.leftColumnScale(280, 172, 108, 0.42, 1.6)
		-- タッチの画面では、左下の歩くスティックの上（下から 112）までにおさめる
		-- （Studio 確認 2026-12-05: Galaxy A06 の横 705×338 で「もう一度」がスティックの輪にかぶっていた）
		local camera = workspace.CurrentCamera
		if UserInputService.TouchEnabled and camera then
			k = math.min(k, math.max(0.6, (camera.ViewportSize.Y - 112 - 108) / 172))
		end
		resultScale.Scale = k
		UI.scaleText(resultPanel, k)
	end)

	Remotes.TownSignal.OnClientEvent:Connect(function(event, data)
		if event ~= "state" or typeof(data) ~= "table" then
			return
		end
		state.playing = data.playing == true
		state.basket = typeof(data.count) == "number" and data.count or 0
		state.canAgain = data.canAgain == true
		local left = typeof(data.left) == "number" and data.left or nil
		leftAt = (state.playing and left) and (os.clock() + left) or nil
		if typeof(data.done) == "table" and typeof(data.done.count) == "number" then
			done = { basket = data.done.count }
			doneAt = os.clock()
		elseif state.playing or not state.canAgain then
			done = nil -- 入り直した・「もう一度」の時間がすぎた
		end
		refresh()
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.25 then
			acc = 0
			updateTimer()
			-- 「もう一度」は、サーバーが受けてくれるあいだだけ出す
			-- その時間がすぎたら、結果の板も消す（出しっぱなしにしない・Codex #265 P2）
			if done and os.clock() - doneAt > T.AGAIN_WINDOW - 1 then
				done = nil
				state.canAgain = false
				refresh()
			end
		end
	end)
	-- ほかの遊びに移ったら、結果の板を消す（街のスパーの結果の板と同じ場所なので、のこすと重なる・Codex #265 P2）:
	-- モンコン（街・ジム）を着けた・画面がふつうの画面でなくなった（試合・ロッカーなど）
	local function dismiss()
		-- しっぽ取りに入ったときも消す（同じ場所に結果の板が出るので、のこすと 2 枚が重なる・Codex #270 P2）
		if done and (player:GetAttribute("StreetReady") == true or player:GetAttribute("FightReady") == true or player:GetAttribute("TailPlaying") == true or ClientState.mode ~= "lobby") then
			done = nil
			refresh()
		end
	end
	player:GetAttributeChangedSignal("StreetReady"):Connect(dismiss)
	player:GetAttributeChangedSignal("FightReady"):Connect(dismiss)
	player:GetAttributeChangedSignal("TailPlaying"):Connect(dismiss)
	ClientState.ModeChanged:Connect(dismiss)
	Remotes.TownSignal:FireServer("sync")
	refresh()
end

return TownSignalUI
