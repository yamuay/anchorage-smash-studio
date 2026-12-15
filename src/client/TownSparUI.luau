-- TOWN-SPAR-001: 街でコーチをよぶボタン・強さの小さな板・砂時計・結果の板（本人の画面だけ）。
-- 送るのは TownSpar の意図（"call" と強さの id・"stop"・"again"・"sync"）だけ。始まるか・勝ち負け・のこりはサーバーの知らせ "state" で来る。
-- 強さと ✓ は本人にしか見えない（ほかの子には、コーチが来ていることだけが見える）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local GoodPointBook = require(Shared.GoodPointBook) -- P2-GOODPOINT-001

local UI = require(script.Parent.UI)
local Intl = require(script.Parent.Intl)
local ClientState = require(script.Parent.ClientState)

local SP = Config.SPAR
local TS = SP and SP.TOWN

local TownSparUI = {}

local player = Players.LocalPlayer
local state = { running = false, coming = false, paused = false, cleared = {} }
local leftAt = nil -- 砂時計が 0 になる os.clock()（止まっているあいだは nil）
local leftFrozen = nil
local picked = nil
local pickerOpen = false
local callButton, picker, levelButtons, goButton, closeButton = nil, nil, {}, nil, nil
local timerPill, timerLabel, stopButton = nil, nil, nil
local resultPanel, resultLabel, goodLabel, againButton, endButton = nil, nil, nil, nil, nil
local resultScale = nil -- HUD-CLEAR-001
local done = nil

local function streetOn()
	return player:GetAttribute("StreetReady") == true and ClientState.mode == "lobby"
end

local function levelText(id)
	local text = SP.TEXT.name[id] or id
	if state.cleared and state.cleared[id] then
		text ..= SP.TEXT.done_mark
	end
	return text
end

local function refresh()
	if not callButton then
		return
	end
	local on = streetOn()
	local busy = state.running or state.coming
	-- E2E-FIX-001: 神さまの総攻撃のあいだは出さない（サーバーは総攻撃の最中によばないので、押しても何も起きなかった）
	local raid = player:GetAttribute("GodRaid") == true
	-- ONBOARD-HIT-002: はじめの一発の案内（FirstHitGuide・属性 OnboardNew）が出ている間は出さない。
	-- 案内の字がこのボタンと同じ場所（技のボタンの左）に出て、字が読めなかった（保存前の確認 2026-12-15）。最初の技を出せば、すぐ出る
	local guide = player:GetAttribute("OnboardNew") == true and Config.ONBOARD ~= nil and Config.ONBOARD.HIT_GUIDE == true
	callButton.Visible = on and not busy and not raid and not guide and done == nil
	picker.Visible = callButton.Visible and pickerOpen
	for id, b in pairs(levelButtons) do
		b.Text = levelText(id)
		b.BackgroundColor3 = (picked == id) and UI.colors.red or UI.colors.ink
	end
	timerPill.Visible = on and busy
	stopButton.Visible = timerPill.Visible
	resultPanel.Visible = on and done ~= nil
	if done then
		resultLabel.Text = done.text or ""
		local good = done.goodPoint and GoodPointBook.BY_ID[done.goodPoint] or nil
		local en = good and Intl.on() and good.en or nil
		goodLabel.Text = good and ("ガネーシャ：" .. good.text .. (en and ("\n" .. en) or "")) or ""
	end
end

local function fmt(seconds)
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function updateTimer()
	if not timerPill or not timerPill.Visible then
		return
	end
	if state.coming then
		timerLabel.Text = "⏳ " .. fmt(TS.DURATION)
		return
	end
	local left = leftFrozen
	if leftAt then
		left = leftAt - os.clock()
	end
	local text = "⏳ " .. fmt(left or 0)
	if state.paused then
		text ..= "  " .. TS.TEXT.paused
	end
	timerLabel.Text = text
end

function TownSparUI.init()
	if not (TS and TS.ENABLED and SP.ENABLED) then
		return
	end
	-- 「コーチをよぶ」: 技のボタンの左（スマホはジャンプボタンのぶんもあける）
	local touch = UserInputService.TouchEnabled
	local function place()
		local phone = UI.phone()
		local jumpSpace = touch and (phone and 104 or 190) or 14
		callButton.Position = UDim2.new(1, -(jumpSpace + 60 * 3 + 8 * 2 + 10), 1, -18)
		picker.Position = UDim2.new(1, -(jumpSpace + 60 * 3 + 8 * 2 + 10), 1, -72)
		-- HUD-CLEAR-001: 砂時計と「おわる」は上の帯のすぐ下（前は y=112 で、横向きのスマホでは自分の頭にかかった）
		local top = UI.bandY()
		timerPill.Position = UDim2.new(0.5, 0, 0, top)
		stopButton.Position = UDim2.new(0.5, 100, 0, top)
		-- 結果の板は画面の左がわ（前は画面のまん中より少し上で、自分のキャラにかぶった）。左上の「やめる」の下から
		local k = UI.leftColumnScale(280, 164, 108, 0.42, 1.6)
		resultScale.Scale = k
		UI.scaleText(resultPanel, k)
	end
	callButton = UI.button(UI.gui, TS.TEXT.call, UDim2.fromOffset(84, 50), UDim2.new(), UI.colors.red, function()
		pickerOpen = not pickerOpen
		picked = picked or state.level or SP.LEVELS[1]
		refresh()
	end, { anchor = Vector2.new(1, 1), maxSize = 18 })
	callButton.Name = "TownSparCall"
	callButton.Visible = false

	picker = UI.frame(UI.gui, UDim2.fromOffset(176, 196), UDim2.new(), UI.colors.panel, { anchor = Vector2.new(1, 1), radius = 14, transparency = 0.08 })
	picker.Name = "TownSparPicker"
	picker.Visible = false
	for i, id in ipairs(SP.LEVELS) do
		levelButtons[id] = UI.button(picker, "", UDim2.new(1, -16, 0, 36), UDim2.fromOffset(8, 8 + (i - 1) * 42), UI.colors.ink, function()
			picked = id
			refresh()
		end, { maxSize = 18 })
	end
	goButton = UI.button(picker, TS.TEXT.go, UDim2.new(0.5, -12, 0, 40), UDim2.new(0, 8, 1, -48), UI.colors.red, function()
		if picked then
			pickerOpen = false
			Remotes.TownSpar:FireServer("call", picked)
			refresh()
		end
	end, { maxSize = 20 })
	closeButton = UI.button(picker, TS.TEXT.close, UDim2.new(0.5, -12, 0, 40), UDim2.new(0.5, 4, 1, -48), UI.colors.ink, function()
		pickerOpen = false
		refresh()
	end, { maxSize = 18 })

	-- 砂時計（画面の上のまんなか・小さく）と「おわる」
	timerPill = UI.frame(UI.gui, UDim2.fromOffset(190, 34), UDim2.new(0.5, 0, 0, 112), UI.colors.panel, { anchor = Vector2.new(0.5, 0), radius = 12, transparency = 0.1 })
	timerPill.Name = "TownSparTimer"
	timerPill.Visible = false
	timerLabel = UI.label(timerPill, "", UDim2.new(1, -12, 1, -4), UDim2.fromOffset(6, 2), { maxSize = 20 })
	stopButton = UI.button(UI.gui, TS.TEXT.stop, UDim2.fromOffset(72, 34), UDim2.new(0.5, 100, 0, 112), UI.colors.ink, function()
		Remotes.TownSpar:FireServer("stop")
	end, { maxSize = 16 })
	stopButton.Visible = false

	-- 結果の板（本人だけ）
	resultPanel = UI.frame(UI.gui, UDim2.fromOffset(280, 164), UDim2.new(0, 10, 0, 108), UI.colors.panel, { radius = 16, transparency = 0.05 })
	resultScale = Instance.new("UIScale")
	resultScale.Parent = resultPanel
	resultPanel.Name = "TownSparResult"
	resultPanel.Visible = false
	resultLabel = UI.label(resultPanel, "", UDim2.new(1, -20, 0, 46), UDim2.fromOffset(10, 6), { maxSize = 26 })
	goodLabel = UI.label(resultPanel, "", UDim2.new(1, -20, 0, 40), UDim2.fromOffset(10, 54), { maxSize = 18, color = UI.colors.green })
	againButton = UI.button(resultPanel, TS.TEXT.again, UDim2.new(0.5, -14, 0, 46), UDim2.new(0, 10, 1, -56), UI.colors.red, function()
		done = nil
		Remotes.TownSpar:FireServer("again")
		refresh()
	end, { maxSize = 20 })
	endButton = UI.button(resultPanel, TS.TEXT.stop, UDim2.new(0.5, -14, 0, 46), UDim2.new(0.5, 4, 1, -56), UI.colors.ink, function()
		done = nil
		Remotes.TownSpar:FireServer("stop")
		refresh()
	end, { maxSize = 20 })

	UI.onLayout(place)

	Remotes.TownSpar.OnClientEvent:Connect(function(event, data)
		if event ~= "state" or typeof(data) ~= "table" then
			return
		end
		state.running = data.running == true
		state.coming = data.coming == true
		state.paused = data.paused == true
		state.level = typeof(data.level) == "string" and data.level or state.level
		state.cleared = typeof(data.cleared) == "table" and data.cleared or {}
		local left = typeof(data.left) == "number" and data.left or nil
		if state.running and left and not state.paused then
			leftAt, leftFrozen = os.clock() + left, nil
		else
			leftAt, leftFrozen = nil, left
		end
		if typeof(data.done) == "table" and typeof(data.done.text) == "string" then
			done = { text = data.done.text, outcome = data.done.outcome, goodPoint = typeof(data.done.goodPoint) == "string" and data.done.goodPoint or nil }
		elseif state.running or state.coming then
			done = nil
		elseif data.done == nil and not state.running and not state.coming then
			done = nil -- コーチが帰った
		end
		refresh()
		updateTimer()
	end)
	player:GetAttributeChangedSignal("OnboardNew"):Connect(refresh) -- ONBOARD-HIT-002
	player:GetAttributeChangedSignal("StreetReady"):Connect(function()
		if not streetOn() then
			pickerOpen = false
		end
		refresh()
	end)
	player:GetAttributeChangedSignal("GodRaid"):Connect(function()
		if player:GetAttribute("GodRaid") == true then
			pickerOpen = false
		end
		refresh()
	end)
	ClientState.ModeChanged:Connect(refresh)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.25 then
			acc = 0
			updateTimer()
		end
	end)
	Remotes.TownSpar:FireServer("sync")
	refresh()
end

return TownSparUI
