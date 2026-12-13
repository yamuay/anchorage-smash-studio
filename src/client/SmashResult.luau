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
local LoreBook = require(Shared.LoreBook) -- BRUSH-LORE-001

local UI = require(script.Parent.UI)
local SoundFx = require(script.Parent.SoundFx) -- SOUND-001
local Intl = require(script.Parent.Intl) -- P2-GOODPOINT-001: 日本語でない人には短い英語も
local ClientState = require(script.Parent.ClientState) -- HUD-CLEAR-001
local LoreLine = require(script.Parent.LoreLine) -- HUD-CLEAR-001: 結果の板が左にあるあいだ、コーチのひとことは下の帯へ

local player = Players.LocalPlayer
local S = Config.SMASH
local T = S.TEXT
-- HUD-CLEAR-001（オーナー 2026-12-04「パネルやメッセージでプレイヤーが隠れないようにしてください」）:
--   前は画面のまん中（最大 420×280）で、試合のあとカメラがふつうに戻ると自分のキャラにかぶっていた。
--   いまは画面の左がわ（ランドマークの話の板と同じ側）。左上の「やめる」（y=64〜100）の下から。
--   中身は BASE_W × BASE_H で作り、UIScale で画面に合わせる（上の吹き出しのぶんも高さに入れる）。
local BASE_W, BASE_H = 260, 220
local BUBBLE_H = 56 -- 吹き出し 48 ＋ すきま 8
local LORE_BUBBLE = 84 -- BRUSH-LORE-001: ムエタイの話を出すときの吹き出しの高さ（2〜4 行）
local bubbleH = 48 -- いまの吹き出しの高さ
local TOP_Y = 108

local SmashResult = {}

local panel, rankLabel, ringoutLabel, recordLabel, scale
local apBadge -- ANCHOR-P-001: 板の右上のすみの「+10P」（本人だけ・増えなかった回は出さない）
local goodFrame, goodLabel -- P2-GOODPOINT-001: 結果の板の上の、コーチの「よかった1つ」
local state = nil
local showToken = 0
local pressedAgain = false -- 「もう一度」を押した。サーバーが受け付けて ready になるまで画面は残す（断られたら、お知らせが見える）
local walkButton -- PLAY-REVIEW-001: 「モンコンを外して散歩」（モンコンが外れているときは「散歩する」）
local roundId = 0 -- P1-REMATCH-001: この結果の試合の番号（サーバーが matchEnd で教える。意図に添えて返すだけ）

local function isReady()
	return state ~= nil and typeof(state.ready) == "table" and state.ready[tostring(player.UserId)] == true
end

-- PLAY-REVIEW-001: スパーで負けたあとなど、モンコンがもう外れているのに「モンコンを外して散歩」と出ていた
local function updateWalk()
	if walkButton then
		walkButton.Text = isReady() and T.result_walk or T.result_walk_off
	end
end

local function setOpen(open)
	if ClientState.resultOpen ~= open then
		ClientState.resultOpen = open
		LoreLine.relayout()
	end
end

local function hide()
	showToken += 1
	pressedAgain = false
	if panel then
		panel.Visible = false
	end
	setOpen(false)
end

-- 左がわに置く（倍率を返す）
local function place()
	local bubble = goodFrame ~= nil and goodFrame.Visible
	local extra = bubble and (BUBBLE_H - 48 + bubbleH) or 0
	local k = UI.leftColumnScale(BASE_W, BASE_H + extra, TOP_Y, 0.42, 1.6)
	panel.Position = UDim2.new(0, 10, 0, TOP_Y + math.floor(extra * k))
	UI.scaleText(panel, k)
	return k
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
	-- ANCHOR-P-001: この試合で増えたアンカレP（サーバーが数えた数だけ）
	if apBadge then
		local gain = typeof(data.ap) == "number" and data.ap == data.ap and math.floor(data.ap) or 0
		apBadge.Visible = gain > 0 and gain < 10000
		apBadge.Text = string.format(Config.ANCHOR_P.TEXT.result, gain)
	end
	-- P2-GOODPOINT-001: コーチの「よかった1つ」（サーバーが選んだ id だけ・文は表から。知らない id は出さない）
	local good = typeof(data.goodPoint) == "string" and GoodPointBook.BY_ID[data.goodPoint] or nil
	-- BRUSH-LORE-001: 決まった文の回は、サーバーがえらんだムエタイの話（LoreBook の id）を同じ吹き出しに出す（知らない id は使わない）
	local lore = good and good.key == nil and LoreBook.get(data.lore) or nil
	if lore then
		good = lore
	end
	bubbleH = lore and LORE_BUBBLE or 48
	if goodFrame then
		goodFrame.Size = UDim2.new(1, 0, 0, bubbleH)
		if good then
			local en = Intl.on() and good.en or nil
			goodLabel.Text = en and (good.text .. "\n" .. en) or good.text
			goodFrame.Visible = true
		else
			goodFrame.Visible = false
		end
	end
	updateWalk()
	local k = place()
	panel.Visible = true
	setOpen(true)
	scale.Scale = 0.6 * k
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = k }):Play()
	task.delay(S.MATCH.RESULT_SECONDS + 10, function()
		if token == showToken then
			hide() -- ほうっておいても消える
		end
	end)
end

function SmashResult.init()
	-- 画面の左がわ（HUD-CLEAR-001。大きさは place で決める）
	panel = UI.frame(UI.gui, UDim2.fromOffset(BASE_W, BASE_H), UDim2.new(0, 10, 0, TOP_Y), UI.colors.panel, { radius = 22, transparency = 0.02 })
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
	-- ANCHOR-P-001: 右上のふちに半分かかる小さな札（行は増やさない。上のコーチの吹き出し〔下はし −8〕にはかからない）
	if Config.ANCHOR_P and Config.ANCHOR_P.ENABLED then
		apBadge = UI.label(panel, "", UDim2.new(0, 76, 0, 26), UDim2.new(1, -8, 0, 0), { anchor = Vector2.new(1, 0.3), color = UI.colors.ink, maxSize = 22 })
		apBadge.Name = "AnchorPGain"
		apBadge.BackgroundTransparency = 0
		apBadge.BackgroundColor3 = Color3.fromRGB(255, 236, 160)
		apBadge.ZIndex = 3
		UI.round(apBadge, 10)
		UI.stroke(apBadge, UI.colors.gold, 2)
		apBadge.Visible = false
	end
	UI.button(panel, T.result_again, UDim2.new(1, -32, 0.18, 0), UDim2.new(0, 16, 0.58, 0), UI.colors.green, function()
		if isReady() then
			hide()
		else
			pressedAgain = true
			Remotes.Rematch:FireServer(roundId, "again") -- もういちど: モンコンを着ける（出ていた全員がそろえば、すぐ次の試合）。着いたら閉じる
		end
	end, { maxSize = 26 })
	walkButton = UI.button(panel, T.result_walk, UDim2.new(1, -32, 0.18, 0), UDim2.new(0, 16, 0.79, 0), UI.colors.blue, function()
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

	UI.onLayout(function()
		if panel.Visible then
			scale.Scale = place()
		end
	end)

	Remotes.SmashState.OnClientEvent:Connect(function(newState)
		if typeof(newState) == "table" then
			state = newState
			updateWalk()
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
