-- TOWN-010（コーチのランドマーク案内）: ランドマークに近づいたときの、コーチの話の板（クライアント・見た目だけ）。
-- サーバーの知らせ Remotes.Ui "landmark"（表の id だけ）を受けて、Shared/LandmarkBook の文を 2 ページで出す:
--   1 ページ目 = そのランドマークの話（歴史）・2 ページ目 = 「なるほど！」の話。
-- 「つぎへ」「とじる」で進める。さわらなくても PAGE_SECONDS で次へ進み、2 ページ目のあとで消える。
-- 表に無い id は出さない（サーバーから自由な文は来ない）。日本語でない人には、短い英語を下に小さく足す（Config.INTL の決まり）。
-- ロッカーの画面のとき・街のモンコンを着けたとき・試合が始まったとき（"lore_hide"）は閉じる。音は鳴らさない。
-- 出ているあいだは、コーチのひとこと（LoreLine）を出さない（同じ所に重ならないように。ClientState.landmarkOpen）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local LandmarkBook = require(Shared.LandmarkBook)

local ClientState = require(script.Parent.ClientState)
local UI = require(script.Parent.UI)
local Intl = require(script.Parent.Intl)
local LoreLine = require(script.Parent.LoreLine)

local G = Config.LANDMARK_GUIDE
local T = G and G.TEXT or {}

local LandmarkTalk = {}

local frame, title, body, en, nextBtn, closeBtn, pageLabel
local current = nil -- いま出しているカード
local waiting = nil -- ロッカーの画面のあいだに届いた id（サーバーはもう「話した」にしているので、閉じたら出す。Codex PR #221 P2）
local page = 1
local token = 0

local function hide()
	token += 1
	current = nil
	ClientState.landmarkOpen = false
	if frame then
		frame.Visible = false
	end
end

local placeBody -- 下で決める（本文の場所）

local function showPage()
	if not current then
		return
	end
	token += 1
	local my = token
	local card = current
	if page == 1 then
		title.Text = T.coach .. "：" .. card.name
		body.Text = card.story
	else
		title.Text = T.naruhodo
		body.Text = card.naruhodo
	end
	local enText = page == 1 and card.en or card.en2
	local showEn = Intl.on() and type(enText) == "string"
	en.Text = showEn and enText or ""
	en.Visible = showEn
	placeBody(showEn)
	pageLabel.Text = page .. " / 2"
	nextBtn.Visible = page == 1
	frame.Visible = true
	task.delay(G.PAGE_SECONDS, function()
		if token ~= my then
			return
		end
		if page == 1 then
			page = 2
			showPage()
		else
			hide()
		end
	end)
end

-- 置き方（オーナー 2026-12-02 18:55「パネルが大きくて画面移動しにくい。下に添えるように」）:
--   画面の下のまん中に、低い帯で出す。ただし、いちばん下のまん中は「モンコンを着ける」ボタン（SmashHud・下から 14〜84）の場所なので、
--   その上（下から ABOVE_HUD）に出す（Studio のスマホ表示で、ボタンが板の下にかくれたため。PR #224 の確認）。
--   スマホの横向きは、移動のスティック（左下）と技・ジャンプのボタン（右下）の間の横はばにする。
--   板そのものはタッチを止めない（Active = false）ので、板の上からでもカメラを回せる。止めるのは「つぎへ」「とじる」だけ。
local ABOVE_HUD = 92
local NARROW = 360 -- スマホ横で、スティックとジャンプの間の横はばがこれより細いときは、横いっぱいの形にする
local function place()
	local phone, wide = UI.phone()
	local camera = workspace.CurrentCamera
	local viewW = camera and camera.ViewportSize.X or 800
	if phone and wide and viewW - 370 >= NARROW then
		frame.Position = UDim2.new(0.5, -62, 1, -ABOVE_HUD)
		frame.Size = UDim2.new(1, -370, 0, 76)
	elseif phone and wide then
		-- 細いスマホ横（568×320 など）: スティックとジャンプの間では 200 ぐらいしかなく、長い話が入らない（Codex PR #224 P2）。
		-- ボタンの上（スティックとジャンプより上）に、横いっぱい・少し高めで出す
		-- ジャンプのボタン（ふつうの置き方で 下から 20〜90 ぐらい）とのすき間が 2 px ほどしかなかったので、10 だけ上げる（iPhone 7 横の確認）
		frame.Position = UDim2.new(0.5, 0, 1, -(ABOVE_HUD + 10))
		frame.Size = UDim2.new(1, -24, 0, 84)
	elseif phone then
		frame.Position = UDim2.new(0.5, 0, 1, -170)
		frame.Size = UDim2.new(1, -24, 0, 70)
	else
		frame.Position = UDim2.new(0.5, 0, 1, -ABOVE_HUD)
		frame.Size = UDim2.new(0.5, 0, 0, 72)
	end
end

local faceW = 0 -- 左のコーチの顔の場所（顔が無ければ 0）

-- 本文の場所（英語の行を出すときは、本文を 1 行ぶん低くする）
function placeBody(showEn)
	local left = 8 + faceW
	body.Position = UDim2.new(0, left, 0, 21)
	body.Size = UDim2.new(1, -left - 8, 1, showEn and -37 or -24)
	en.Position = UDim2.new(0, left, 1, -15)
	en.Size = UDim2.new(1, -left - 8, 0, 12)
end

local function build()
	frame = Instance.new("Frame")
	frame.Name = "LandmarkTalk"
	frame.BackgroundColor3 = Color3.fromRGB(255, 250, 240)
	frame.BackgroundTransparency = 0.12
	frame.BorderSizePixel = 0
	frame.Active = false -- 板の上のタッチ・ドラッグはカメラへ通す（ボタンだけが止める）
	frame.Visible = false
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Parent = UI.gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 84)
	limit.Parent = frame
	UI.onLayout(place)
	UI.round(frame, 10)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(250, 200, 40)
	stroke.Thickness = 1.5
	stroke.Parent = frame

	-- 左にコーチの顔（Config.COACH_LOOK.PORTRAIT がある place だけ。COACH-LOOK-001 の画像。無ければ文字だけ）
	local look = Config.COACH_LOOK
	if look and look.ENABLED == true and look.PORTRAIT then
		local face = Instance.new("ImageLabel")
		face.Name = "CoachFace"
		face.BackgroundColor3 = Color3.fromRGB(255, 236, 190)
		face.BorderSizePixel = 0
		face.Image = "rbxassetid://" .. tostring(look.PORTRAIT)
		face.ScaleType = Enum.ScaleType.Fit
		face.Size = UDim2.fromOffset(40, 40)
		face.Position = UDim2.new(0, 6, 0.5, 0)
		face.AnchorPoint = Vector2.new(0, 0.5)
		face.Parent = frame
		UI.round(face, 8)
		faceW = 48
	end

	-- 上の行: 「コーチ：博多駅」・1 / 2・つぎへ・とじる（小さく）
	title = UI.label(frame, "", UDim2.new(1, -150 - faceW, 0, 16), UDim2.new(0, 8 + faceW, 0, 3), { color = Color3.fromRGB(200, 120, 20), maxSize = 14 })
	title.TextXAlignment = Enum.TextXAlignment.Left
	pageLabel = UI.label(frame, "", UDim2.new(0, 30, 0, 14), UDim2.new(1, -140, 0, 4), { color = Color3.fromRGB(150, 140, 120), maxSize = 11 })
	-- 本文（2〜3 行。文字は小さい画面でも 11 より小さくしない）
	body = UI.label(frame, "", UDim2.new(1, -16, 1, -24), UDim2.new(0, 8, 0, 21), { color = Color3.fromRGB(30, 40, 70), maxSize = 15 })
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	local minSize = body:FindFirstChildOfClass("UITextSizeConstraint")
	if minSize then
		minSize.MinTextSize = 11
	end
	en = UI.label(frame, "", UDim2.new(1, -16, 0, 12), UDim2.new(0, 8, 1, -15), { color = Color3.fromRGB(90, 100, 120), maxSize = 11 })
	en.TextXAlignment = Enum.TextXAlignment.Left
	placeBody(false)

	-- ボタン（右上・小さめ。押したときだけタッチを止める）
	nextBtn = UI.button(frame, T.next, UDim2.new(0, 50, 0, 20), UDim2.new(1, -108, 0, 3), UI.colors.orange, function()
		if current and page == 1 then
			page = 2
			showPage()
		end
	end, { maxSize = 12, radius = 8 })
	closeBtn = UI.button(frame, T.close, UDim2.new(0, 50, 0, 20), UDim2.new(1, -55, 0, 3), UI.colors.blue, hide, { maxSize = 12, radius = 8 })
	for _, b in ipairs({ nextBtn, closeBtn }) do
		local st = b:FindFirstChildOfClass("UIStroke")
		if st then
			st.Thickness = 1.5
		end
	end
end

function LandmarkTalk.show(id)
	local card = LandmarkBook.get(id)
	if not card or not frame then
		return
	end
	if ClientState.mode ~= "lobby" then -- ロッカーの画面のときは出さず、閉じたときに出す（最後に届いた 1 つだけ）
		waiting = id
		return
	end
	if Players.LocalPlayer:GetAttribute("StreetReady") == true then -- 街のモンコン中は出さない
		return
	end
	LoreLine.hide() -- 出ているコーチのひとことは閉じる（同じ所に重ならないように）
	current = card
	page = 1
	ClientState.landmarkOpen = true
	showPage()
end

function LandmarkTalk.init()
	if not G or G.ENABLED ~= true then
		return
	end
	build()
	Remotes.Ui.OnClientEvent:Connect(function(event, data)
		if event == "landmark" and typeof(data) == "string" then
			LandmarkTalk.show(data)
		elseif event == "lore_hide" then
			hide() -- サーバー: 試合（2 人以上）が始まった
		end
	end)
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal("StreetReady"):Connect(function()
		if player:GetAttribute("StreetReady") == true then
			hide()
		end
	end)
	ClientState.ModeChanged:Connect(function(mode)
		if mode ~= "lobby" then
			hide()
		elseif waiting then
			local id = waiting
			waiting = nil
			LandmarkTalk.show(id)
		end
	end)
end

return LandmarkTalk
