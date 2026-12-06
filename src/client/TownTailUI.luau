-- TOWN-TAIL-001: 街のしっぽ取りの砂時計・自分の数・「やめる」・結果の板（本人の画面だけ）。
-- 入るのは広場の台の ProximityPrompt（サーバーが受ける）。ここから送るのは TownTail の意図（"leave"・"again"・"sync"）だけ。
-- 入っているか・のこりの秒・自分の数・結果はサーバーの知らせ "state" で来る。相手の数・名前・順位は来ない（出さない）。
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

local T = Config.TOWN_TAIL

local TownTailUI = {}

local player = Players.LocalPlayer

local state = { playing = false, basket = 0, canAgain = false }
local leftAt = nil -- 砂時計が 0 になる os.clock()
local done = nil -- { basket, solo }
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
	timerLabel.Text = "⏳ " .. fmt(left) .. "  " .. string.format(T.TEXT.basket, state.basket)
end

local function refresh()
	if not timerPill then
		return
	end
	timerPill.Visible = state.playing
	quitButton.Visible = state.playing
	resultPanel.Visible = (not state.playing) and done ~= nil
	if done then
		titleLabel.Text = T.TEXT.done
		-- 1 人（コーチと）の回は自分の数。2 人以上の回は、みんなのかごの数だけ
		if done.basket <= 0 then
			mineLabel.Text = T.TEXT.zero -- 「0本」とは出さない
		else
			mineLabel.Text = string.format(done.solo and T.TEXT.mine or T.TEXT.all, done.basket)
		end
		againButton.Visible = state.canAgain
	end
	updateTimer()
end

-- 小さな紙ふぶき（取った所・コーチが出る所）。場所と色はサーバーの知らせ。この画面だけに作り、すぐ消える
local function burst(position, color)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = CFrame.new(position)
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.Transparency = NumberSequence.new(0, 1)
	e.Size = NumberSequence.new(0.35, 0.15)
	e.Lifetime = NumberRange.new(0.5, 0.9)
	e.Speed = NumberRange.new(6, 11)
	e.Acceleration = Vector3.new(0, -24, 0)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-200, 200)
	e.Rate = 0
	e.Parent = p
	p.Parent = workspace
	e:Emit(14)
	task.delay(1.2, function()
		p:Destroy()
	end)
end

function TownTailUI.init()
	if not (T and T.ENABLED) then
		return
	end
	-- 砂時計と自分の数（画面の上のまん中・小さく）と「やめる」
	timerPill = UI.frame(UI.gui, UDim2.fromOffset(230, 34), UDim2.new(0.5, 0, 0, 112), UI.colors.panel, { anchor = Vector2.new(0.5, 0), radius = 12, transparency = 0.1 })
	timerPill.Name = "TownTailTimer"
	timerPill.Visible = false
	timerLabel = UI.label(timerPill, "", UDim2.new(1, -12, 1, -4), UDim2.fromOffset(6, 2), { maxSize = 20 })
	quitButton = UI.button(UI.gui, T.TEXT.quit, UDim2.fromOffset(72, 34), UDim2.new(0.5, 120, 0, 112), UI.colors.ink, function()
		Remotes.TownTail:FireServer("leave")
	end, { maxSize = 16 })
	quitButton.Name = "TownTailQuit"
	quitButton.Visible = false

	-- 結果の板（本人だけ・左がわ）。「もう一度」と「終わる」は同じ大きさ
	resultPanel = UI.frame(UI.gui, UDim2.fromOffset(280, 172), UDim2.new(0, 10, 0, 108), UI.colors.panel, { radius = 16, transparency = 0.05 })
	resultPanel.Name = "TownTailResult"
	resultPanel.Visible = false
	resultScale = Instance.new("UIScale")
	resultScale.Parent = resultPanel
	titleLabel = UI.label(resultPanel, "", UDim2.new(1, -20, 0, 34), UDim2.fromOffset(10, 6), { maxSize = 24 })
	mineLabel = UI.label(resultPanel, "", UDim2.new(1, -20, 0, 62), UDim2.fromOffset(10, 42), { maxSize = 30, color = UI.colors.red })
	againButton = UI.button(resultPanel, T.TEXT.again, UDim2.new(0.5, -14, 0, 46), UDim2.new(0, 10, 1, -56), UI.colors.red, function()
		-- 板はここでは消さない。入れたらサーバーの知らせ（playing）で消える。
		-- 入れなかったとき（台から遠い・送る間かくが短い）に板が消えると、もう一度おせなくなる（r369 の確認）
		Remotes.TownTail:FireServer("again")
	end, { maxSize = 20 })
	endButton = UI.button(resultPanel, T.TEXT.stop, UDim2.new(0.5, -14, 0, 46), UDim2.new(0.5, 4, 1, -56), UI.colors.ink, function()
		done = nil
		Remotes.TownTail:FireServer("leave")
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

	Remotes.TownTail.OnClientEvent:Connect(function(event, data, color)
		if event == "burst" then
			-- 「光の演出：OFF」の子には出さない
			if ClientState.lightFx and typeof(data) == "Vector3" and typeof(color) == "Color3" then
				burst(data, color)
			end
			return
		end
		if event ~= "state" or typeof(data) ~= "table" then
			return
		end
		state.playing = data.playing == true
		state.basket = typeof(data.basket) == "number" and data.basket or 0
		state.canAgain = data.canAgain == true
		local left = typeof(data.left) == "number" and data.left or nil
		leftAt = (state.playing and left) and (os.clock() + left) or nil
		if typeof(data.done) == "table" and typeof(data.done.basket) == "number" then
			done = { basket = data.done.basket, solo = data.done.solo == true }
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
		-- タオルとどけに入ったときも消す（同じ場所に結果の板が出るので、のこすと 2 枚が重なる・Codex #270 P2）
		if done and (player:GetAttribute("StreetReady") == true or player:GetAttribute("FightReady") == true or player:GetAttribute("SignalPlaying") == true or ClientState.mode ~= "lobby") then
			done = nil
			refresh()
		end
	end
	player:GetAttributeChangedSignal("StreetReady"):Connect(dismiss)
	player:GetAttributeChangedSignal("FightReady"):Connect(dismiss)
	player:GetAttributeChangedSignal("SignalPlaying"):Connect(dismiss)
	ClientState.ModeChanged:Connect(dismiss)
	Remotes.TownTail:FireServer("sync")
	refresh()
end

return TownTailUI
