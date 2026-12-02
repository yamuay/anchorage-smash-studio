-- TOWN-010（コーチのランドマーク案内）: ランドマークに近づいたときの、コーチの話の板（クライアント・見た目だけ）。
-- サーバーの知らせ Remotes.Ui "landmark"（表の id だけ）を受けて、Shared/LandmarkBook の文を 2 ページで出す:
--   1 ページ目 = そのランドマークの話（歴史）・2 ページ目 = 「なるほど！」の話。
-- 「つぎへ」「とじる」で進める。さわらなくても PAGE_SECONDS で次へ進み、2 ページ目のあとで消える。
-- 表に無い id は出さない（サーバーから自由な文は来ない）。日本語でない人には、短い英語を下に小さく足す（Config.INTL の決まり）。
-- ロッカーの画面のとき・街のモンコンを着けたとき・試合が始まったとき（"lore_hide"）は閉じる。音は鳴らさない。
-- 左にコーチ（ガネーシャ）の顔を出す（COACH-LOOK-001・Config.COACH_LOOK.PORTRAIT）。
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

local function build()
	frame = Instance.new("Frame")
	frame.Name = "LandmarkTalk"
	frame.BackgroundColor3 = Color3.fromRGB(255, 250, 240)
	frame.BackgroundTransparency = 0.04
	frame.BorderSizePixel = 0
	frame.Active = true -- 板の空白のクリックを、下の世界へ通さない
	frame.Visible = false
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Parent = UI.gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(620, 132)
	limit.Parent = frame
	-- お知らせ（y=100〜134）の下。スマホの横向きは画面が低いので、少し上につめて、高さをおさえる
	UI.onLayout(function()
		local phone = UI.phone()
		frame.Position = UDim2.new(0.5, 0, 0, phone and 112 or 140)
		frame.Size = UDim2.new(phone and 0.9 or 0.82, 0, 0, phone and 118 or 132)
	end)
	UI.round(frame, 12)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(250, 200, 40)
	stroke.Thickness = 2
	stroke.Parent = frame

	title = UI.label(frame, "", UDim2.new(1, -185, 0, 20), UDim2.new(0, 10, 0, 4), { color = Color3.fromRGB(200, 120, 20), maxSize = 17 })
	title.TextXAlignment = Enum.TextXAlignment.Left
	pageLabel = UI.label(frame, "", UDim2.new(0, 40, 0, 16), UDim2.new(1, -170, 0, 6), { color = Color3.fromRGB(150, 140, 120), maxSize = 13 })
	-- 本文（3 行まで。文字は小さい画面でも 12 より小さくしない）
	body = UI.label(frame, "", UDim2.new(1, -20, 1, -48), UDim2.new(0, 10, 0, 26), { color = Color3.fromRGB(30, 40, 70), maxSize = 18 })
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	local minSize = body:FindFirstChildOfClass("UITextSizeConstraint")
	if minSize then
		minSize.MinTextSize = 12
	end
	en = UI.label(frame, "", UDim2.new(1, -20, 0, 14), UDim2.new(0, 10, 1, -18), { color = Color3.fromRGB(90, 100, 120), maxSize = 12 })
	en.TextXAlignment = Enum.TextXAlignment.Left

	-- COACH-LOOK-001: 左にコーチ（ガネーシャ）の顔。番号が無ければ出さず、文字は今までの位置のまま
	local look = Config.COACH_LOOK
	if look and look.ENABLED == true and look.PORTRAIT then
		local face = Instance.new("ImageLabel")
		face.Name = "CoachFace"
		face.BackgroundColor3 = Color3.fromRGB(255, 236, 190)
		face.BorderSizePixel = 0
		face.Image = "rbxassetid://" .. tostring(look.PORTRAIT)
		face.ScaleType = Enum.ScaleType.Fit
		face.Parent = frame
		UI.round(face, 10)
		UI.onLayout(function()
			local s = UI.phone() and 40 or 52 -- スマホは板が低いので小さく
			local shift = s + 8
			face.Size = UDim2.fromOffset(s, s)
			face.Position = UDim2.fromOffset(8, 28)
			title.Position = UDim2.new(0, 10, 0, 4)
			body.Position = UDim2.new(0, 10 + shift, 0, 26)
			body.Size = UDim2.new(1, -20 - shift, 1, -48)
			en.Position = UDim2.new(0, 10 + shift, 1, -18)
			en.Size = UDim2.new(1, -20 - shift, 0, 14)
		end)
	end

	-- ボタン（右上。指で押せる大きさ）
	nextBtn = UI.button(frame, T.next, UDim2.new(0, 56, 0, 24), UDim2.new(1, -124, 0, 3), UI.colors.orange, function()
		if current and page == 1 then
			page = 2
			showPage()
		end
	end, { maxSize = 14, radius = 10 })
	closeBtn = UI.button(frame, T.close, UDim2.new(0, 56, 0, 24), UDim2.new(1, -62, 0, 3), UI.colors.blue, hide, { maxSize = 14, radius = 10 })
	for _, b in ipairs({ nextBtn, closeBtn }) do
		local s = b:FindFirstChildOfClass("UIStroke")
		if s then
			s.Thickness = 2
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
