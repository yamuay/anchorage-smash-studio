-- P1-SMASH-004: 試合が終わったときの称賛の画面（SPEC・Vault 47「結果 UI」）。全員「ナイスファイト！」基調・順位は小さく・
-- 「もう一度」「モンコンを外して散歩」の 1 タップ。表示と入力だけ（順位はサーバーが決めて matchEnd で教える）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local CombatMotionConfig = require(Shared.CombatMotionConfig)
local GoodPointBook = require(Shared.GoodPointBook) -- P2-GOODPOINT-001

local UI = require(script.Parent.UI)
local SoundFx = require(script.Parent.SoundFx) -- SOUND-001
local Intl = require(script.Parent.Intl) -- P2-GOODPOINT-001: 日本語でない人には短い英語も

local player = Players.LocalPlayer
local S = Config.SMASH
local T = S.TEXT
local TOP_CLEAR = 40 -- P2-GOODPOINT-001: 吹き出しの上のはしを、上の帯（SmashHud の時計・のこり）より下に

local SmashResult = {}

local panel, rankLabel, ringoutLabel, recordLabel, scale
local goodFrame, goodLabel -- P2-GOODPOINT-001: 結果の板の上の、コーチの「よかった1つ」
local state = nil
local showToken = 0
local pressedAgain = false -- 「もう一度」を押した。サーバーが受け付けて ready になるまで画面は残す（断られたら、お知らせが見える）
local roundId = 0 -- P1-REMATCH-001: この結果の試合の番号（サーバーが matchEnd で教える。意図に添えて返すだけ）

local function isReady()
	return state ~= nil and typeof(state.ready) == "table" and state.ready[tostring(player.UserId)] == true
end

local function hide()
	showToken += 1
	pressedAgain = false
	if panel then
		panel.Visible = false
	end
end

local function show(data)
	showToken += 1
	local token = showToken
	roundId = typeof(data.roundId) == "number" and data.roundId or 0
	local total = typeof(data.total) == "number" and data.total or 1
	local rank = typeof(data.rank) == "number" and data.rank or 1
	rankLabel.Text = total > 1 and string.format(T.result_rank, total, rank) or ""
	ringoutLabel.Text = string.format(T.result_ringouts, typeof(data.ringouts) == "number" and data.ringouts or 0)
	-- P2-RECORD-001: じぶんのきろく（1 行だけ。更新が無い回は出さない）。はじめて当てた技を先に出す
	local record = typeof(data.record) == "table" and data.record or nil
	local firstName = record and typeof(record.first) == "string" and CombatMotionConfig.NAMES[record.first] or nil
	-- P2-COMBO-001: はじめて当てたコンビの名前（サーバーが決めた名前。足す行は 1 試合に 1 行までなので、同じ行のどれか 1 つ）。
	-- 順番は設計書 4-2 のとおり: じこベスト → はじめてのコンビ → はじめての技
	local comboName = record and typeof(record.combo) == "string" and record.combo ~= "" and utf8.len(record.combo) ~= nil and utf8.len(record.combo) <= 40 and record.combo or nil
	if record and record.best == true then
		recordLabel.Text = T.record_best
	elseif comboName then
		recordLabel.Text = string.format(S.COMBO.TEXT.record_first, comboName)
	elseif firstName then
		recordLabel.Text = string.format(T.record_first, firstName)
	else
		-- P2-HILITE-001: きろくの更新が無い回は、さいごのリングアウトの技を同じ行に出す（行は増やさない）
		local hilite = typeof(data.hilite) == "table" and data.hilite or nil
		local moveName = hilite and typeof(hilite.gesture) == "string" and CombatMotionConfig.NAMES[hilite.gesture] or nil
		if moveName then
			recordLabel.Text = string.format(hilite.mine == true and T.hilite_mine or T.hilite_other, moveName)
		else
			recordLabel.Text = ""
		end
	end
	-- P2-GOODPOINT-001: コーチの「よかった1つ」（サーバーが選んだ id だけ・文は表から。知らない id は出さない）
	local good = typeof(data.goodPoint) == "string" and GoodPointBook.BY_ID[data.goodPoint] or nil
	if goodFrame then
		if good then
			local en = Intl.on() and good.en or nil
			goodLabel.Text = en and (good.text .. "\n" .. en) or good.text
			goodFrame.Visible = true
		else
			goodFrame.Visible = false
		end
	end
	-- 低い横向きのスマホ（高さ 360px など）では、吹き出しが上の帯（時計・のこり。上から 8〜32px）にかかるので、板ごと下へずらす
	local shift = 0
	if goodFrame and goodFrame.Visible then
		local h = UI.gui.AbsoluteSize.Y
		local panelH = math.clamp(h * 0.62, 190, 280)
		local bubbleTop = h * 0.5 - panelH / 2 - 8 - 48
		local phone, wide = UI.phone()
		local clear = (phone and not wide) and 72 or TOP_CLEAR -- せまい画面では、のこりの帯が時計の下（40〜68px）に来る
		local room = h - (h * 0.5 + panelH / 2) - 4 -- 下にずらせる余り
		shift = math.clamp(clear - bubbleTop, 0, math.max(0, room))
	end
	panel.Position = UDim2.new(0.5, 0, 0.5, shift)
	panel.Visible = true
	scale.Scale = 0.6
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(S.MATCH.RESULT_SECONDS + 10, function()
		if token == showToken then
			hide() -- ほうっておいても消える
		end
	end)
end

function SmashResult.init()
	-- 画面の中央。小さな画面でも収まる大きさ（上限つき）
	panel = UI.frame(UI.gui, UDim2.new(0.5, 0, 0.62, 0), UDim2.new(0.5, 0, 0.5, 0), UI.colors.panel, { anchor = Vector2.new(0.5, 0.5), radius = 22, transparency = 0.02 })
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(420, 280)
	limit.MinSize = Vector2.new(240, 190) -- 幅の半分まで。右の「遊び方」「通報」にかぶらない
	limit.Parent = panel
	scale = Instance.new("UIScale")
	scale.Parent = panel
	UI.stroke(panel, UI.colors.gold, 4)
	panel.Visible = false
	panel.Name = "SmashResult"

	-- 上から: 題・順位・ふっとばした数・じぶんのきろく（P2-RECORD-001 で 1 行足したぶん、題を少し低くして詰めた）
	UI.label(panel, T.result_title, UDim2.new(1, -24, 0.21, 0), UDim2.new(0, 12, 0.03, 0), { color = UI.colors.red, maxSize = 40 })
	rankLabel = UI.label(panel, "", UDim2.new(1, -24, 0.1, 0), UDim2.new(0, 12, 0.24, 0), { color = UI.colors.blue, maxSize = 22 })
	ringoutLabel = UI.label(panel, "", UDim2.new(1, -24, 0.1, 0), UDim2.new(0, 12, 0.34, 0), { color = UI.colors.ink, maxSize = 22 })
	recordLabel = UI.label(panel, "", UDim2.new(1, -24, 0.11, 0), UDim2.new(0, 12, 0.45, 0), { color = UI.colors.green, maxSize = 22 })
	UI.button(panel, T.result_again, UDim2.new(1, -32, 0.18, 0), UDim2.new(0, 16, 0.58, 0), UI.colors.green, function()
		if isReady() then
			hide()
		else
			pressedAgain = true
			Remotes.Rematch:FireServer(roundId, "again") -- もういちど: モンコンを着ける（出ていた全員がそろえば、すぐ次の試合）。着いたら閉じる
		end
	end, { maxSize = 26 })
	UI.button(panel, T.result_walk, UDim2.new(1, -32, 0.18, 0), UDim2.new(0, 16, 0.79, 0), UI.colors.blue, function()
		Remotes.Rematch:FireServer(roundId, "leave") -- さんぽ: 外す（着けていなくても「待たなくていい」と伝える）
		hide()
	end, { maxSize = 24 })

	-- P2-GOODPOINT-001: 結果の板のすぐ上に、コーチの顔と 1 行の吹き出し（板といっしょに出て、板を閉じるまで残る・押せない）
	if Config.GOODPOINT and Config.GOODPOINT.ENABLED then
		goodFrame = UI.frame(panel, UDim2.new(1, 0, 0, 48), UDim2.new(0, 0, 0, -8), Color3.fromRGB(255, 250, 235), { anchor = Vector2.new(0, 1), radius = 14, transparency = 0.02 })
		goodFrame.Name = "GoodPoint"
		goodFrame.Active = false
		goodFrame.Visible = false
		UI.stroke(goodFrame, UI.colors.gold, 2)
		local faceW = 8
		local look = Config.COACH_LOOK
		if look and look.ENABLED == true and look.PORTRAIT then
			local face = Instance.new("ImageLabel")
			face.Name = "CoachFace"
			face.BackgroundColor3 = Color3.fromRGB(255, 236, 190)
			face.BorderSizePixel = 0
			face.Image = "rbxassetid://" .. tostring(look.PORTRAIT)
			face.ScaleType = Enum.ScaleType.Fit
			face.Size = UDim2.fromOffset(36, 36)
			face.Position = UDim2.new(0, 6, 0.5, 0)
			face.AnchorPoint = Vector2.new(0, 0.5)
			face.Parent = goodFrame
			UI.round(face, 8)
			faceW = 48
		end
		goodLabel = UI.label(goodFrame, "", UDim2.new(1, -faceW - 8, 1, -6), UDim2.fromOffset(faceW, 3), { color = UI.colors.ink, maxSize = 20 })
		goodLabel.TextXAlignment = Enum.TextXAlignment.Left
	end

	Remotes.SmashState.OnClientEvent:Connect(function(newState)
		if typeof(newState) == "table" then
			state = newState
			if newState.phase == "running" or (pressedAgain and isReady()) then
				hide() -- つぎの試合が始まった・モンコンが着いたら閉じる
			end
		end
	end)
	Remotes.CombatEvent.OnClientEvent:Connect(function(event, data)
		if event == "matchEnd" and typeof(data) == "table" then
			SoundFx.play("fanfare") -- SOUND-001
			SoundFx.play("cheer") -- はく手と声えん（小さく重ねる）
			show(data)
		end
	end)
end

return SmashResult
