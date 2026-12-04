-- TOWN-010（コーチのランドマーク案内）: ランドマークに近づいたときの、コーチの話の板（クライアント・見た目だけ）。
-- サーバーの知らせ Remotes.Ui "landmark"（表の id だけ）を受けて、Shared/LandmarkBook の文を 3 ページで出す:
--   1 ページ目 = そのランドマークの話（歴史）・2 ページ目 = 「なるほど！」の話・3 ページ目 = 「キックボクシングで例えると」
--   （オーナー 2026-12-04「なるほど、のあとにキックボクシングで例えると、を追加するようにして」。カードに kick が無ければ 2 ページ）。
-- 「つぎ」「×」で進める。さわらなくても PAGE_SECONDS で次へ進み、最後のページのあとで消える。
-- 表に無い id は出さない（サーバーから自由な文は来ない）。日本語でない人には、短い英語を下に小さく足す（Config.INTL の決まり）。
-- ロッカーの画面のとき・街のモンコンを着けたとき・試合が始まったとき（"lore_hide"）は閉じる。音は鳴らさない。
-- 出ているあいだは、コーチのひとこと（LoreLine）を出さない（同じ所に重ならないように。ClientState.landmarkOpen）。
-- P2-ZUKAN-001: 福岡ずかん（Config.ZUKAN.IDS）の名所では「パシャ」ボタンも出す（押すとずかんに 1 まい・その回だけ）。ずかんを開くとこの板は閉じる。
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
local Zukan = require(script.Parent.Zukan)

local G = Config.LANDMARK_GUIDE
local T = G and G.TEXT or {}

local LandmarkTalk = {}

local frame, title, body, en, nextBtn, closeBtn, pageLabel, pashaBtn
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
local faceW = 0 -- 左のコーチの顔の場所（顔が無ければ 0。showPage でも使うので上で決める）

-- カードのページのならび（題・本文・英語）。kick（キックボクシングで例えると）があるカードは 3 ページ
local function pagesOf(card)
	local pages = {
		{ title = T.coach .. "：" .. card.name, text = card.story, en = card.en },
		{ title = T.naruhodo, text = card.naruhodo, en = card.en2 },
	}
	if type(card.kick) == "string" and T.kick then
		table.insert(pages, { title = T.kick, text = card.kick, en = card.en3 })
	end
	return pages
end

local function showPage()
	if not current then
		return
	end
	token += 1
	local my = token
	local card = current
	local pages = pagesOf(card)
	local p = pages[page] or pages[#pages]
	title.Text = p.title
	body.Text = p.text
	local enText = p.en
	local showEn = Intl.on() and type(enText) == "string"
	en.Text = showEn and enText or ""
	en.Visible = showEn
	placeBody(showEn)
	pageLabel.Text = page .. " / " .. #pages
	nextBtn.Visible = page < #pages
	local showPasha = false
	if pashaBtn then
		-- P2-ZUKAN-001。3 ページ目（キックボクシングで例えると）は題が長いので「パシャ」は出さない（1・2 ページ目とずかんの中で取れる）
		showPasha = Zukan.canTake(card.id) and page < 3
		pashaBtn.Visible = showPasha
	end
	-- 題の幅: 「パシャ」があるときは、その左まで。ないときは「1 / 3」の左まで広げる
	title.Size = UDim2.new(1, (showPasha and -152 or -104) - faceW, 0, 16)
	frame.Visible = true
	task.delay(G.PAGE_SECONDS, function()
		if token ~= my then
			return
		end
		if page < #pages then
			page += 1
			showPage()
		else
			hide()
		end
	end)
end

-- 置き方: 左上の小さな板（オーナー 2026-12-02 21:45「メッセージパネルがどまんなかにあるので歩きにくいです。
--   モンコン着けると同じ位置にもう少しコンパクトに配置するようにしてください。」）。
--   モンコンを着けたときの「やめる」ボタン（SmashHud・左上 x 10・y 64）と同じ場所。話は街でモンコンを着けていないときだけ出るので、重ならない。
--   画面のまん中と下（歩く・スティック・ボタン）はあける。板そのものはタッチを止めない（Active = false）。止めるのは「つぎ」「×」だけ。
--   前の形（下のまん中・PR #224〜#226）は、まん中で歩きにくかったのでやめた。
--   細い画面でも文が入るように、幅は 300 より細くしない（Codex PR #227 P2: 568×320 で幅 250 だと、英語の行と顔があるときに
--   74 字の文が 11 の字で入らなかった）。英語の行を出すときは、その 1 行ぶん（14）板を高くする。
--   LOCKER-FIT-001（オーナー 2026-12-03「メッセージパネルも画面が大きいときは小さくなってしまうので、画面サイズに合わせて比率で調整してください。」）:
--   中身は今までの大きさ（幅 300〜340・高さ 78〜96）で作り、UIScale で画面に合わせて大きくする。
--   ものさしは画面の短いほうの辺（スマホの横向き ≒ 390 で 1 倍）。板の幅は画面の横幅の MAX_WIDTH_FRACTION まで（タブレットで横に広がりすぎない）。
--   小さい画面では 1 倍より小さくしない（文字が 11 より小さくならない・Codex PR #227 P2 の決まりをそのまま守る）。
--   TEXT_SCALE（オーナー 2026-12-04「文字が小さいのでいまの1.5倍にして」）: 文字と板を、今までの倍率のさらに 1.5 倍にする
--   （板の中の文の入り方は同じまま、全体を大きくする）。板の幅の上限も 0.42 → 0.63（1.5 倍）。画面の横幅 −20 からははみ出さない。
local BASE_SHORT_SIDE = 400 -- この短い辺の画面で 1 倍
local MAX_SCALE = 2.2
local TEXT_SCALE = (G and G.TEXT_SCALE) or 1
local MAX_WIDTH_FRACTION = 0.42 * TEXT_SCALE
local enShown = false
local talkScale
local function place()
	local phone = UI.phone()
	local camera = workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(800, 600)
	local viewW = view.X
	local w = math.clamp(math.floor(viewW * (phone and 0.44 or 0.3)), 300, 340)
	w = math.min(w, viewW - 20) -- とても細い画面では、はみ出さない
	local k = math.clamp(math.min(view.X, view.Y) / BASE_SHORT_SIDE, 1, MAX_SCALE) * TEXT_SCALE
	k = math.max(TEXT_SCALE, math.min(k, viewW * MAX_WIDTH_FRACTION / w))
	k = math.max(1, math.min(k, (viewW - 20) / w)) -- 小さい画面でも横にはみ出さない
	if talkScale then
		talkScale.Scale = k
		UI.scaleText(frame, k) -- 文字も同じ割合で大きくする（しないと板だけ大きくなる。Studio の確認で分かった）
	end
	-- 左上のすきま（10・64）も同じ割合で広げる（やめるボタンの場所はスマホの大きさのまま。大きい画面では板が上の帯にかからないように少し下げる）
	frame.Position = UDim2.new(0, math.floor(10 * k), 0, 64 + math.floor(8 * (k - 1)))
	frame.Size = UDim2.new(0, w, 0, (phone and 82 or 78) + (enShown and 14 or 0))
end


-- 本文の場所（英語の行を出すときは、本文を 1 行ぶん低くする）
function placeBody(showEn)
	if enShown ~= showEn then
		enShown = showEn
		place()
	end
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
	frame.AnchorPoint = Vector2.new(0, 0)
	frame.Parent = UI.gui
	-- 前は UISizeConstraint（最大 340×96）で止めていたが、それだと大きい画面で小さいままなので、UIScale で比率に合わせる（大きさは place で決める）
	talkScale = Instance.new("UIScale")
	talkScale.Parent = frame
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
		face.Size = UDim2.fromOffset(32, 32)
		face.Position = UDim2.new(0, 6, 0.5, 0)
		face.AnchorPoint = Vector2.new(0, 0.5)
		face.Parent = frame
		UI.round(face, 8)
		faceW = 40
	end

	-- 上の行: 「コーチ：博多駅」・1 / 3・つぎ・×（小さく）
	title = UI.label(frame, "", UDim2.new(1, -152 - faceW, 0, 16), UDim2.new(0, 8 + faceW, 0, 3), { color = Color3.fromRGB(200, 120, 20), maxSize = 13 })
	title.TextXAlignment = Enum.TextXAlignment.Left
	pageLabel = UI.label(frame, "", UDim2.new(0, 24, 0, 14), UDim2.new(1, -98, 0, 4), { color = Color3.fromRGB(150, 140, 120), maxSize = 11 })
	-- 本文（2〜3 行。文字は小さい画面でも 11 より小さくしない）
	body = UI.label(frame, "", UDim2.new(1, -16, 1, -24), UDim2.new(0, 8, 0, 21), { color = Color3.fromRGB(30, 40, 70), maxSize = 13 })
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	local minSize = body:FindFirstChildOfClass("UITextSizeConstraint")
	if minSize then
		minSize.MinTextSize = 11
	end
	en = UI.label(frame, "", UDim2.new(1, -16, 0, 12), UDim2.new(0, 8, 1, -15), { color = Color3.fromRGB(90, 100, 120), maxSize = 11 })
	en.TextXAlignment = Enum.TextXAlignment.Left
	placeBody(false)

	-- ボタン（右上・小さめの「つぎ」と「×」。押したときだけタッチを止める）
	nextBtn = UI.button(frame, T.next, UDim2.new(0, 40, 0, 20), UDim2.new(1, -72, 0, 3), UI.colors.orange, function()
		if current and page < #pagesOf(current) then
			page += 1
			showPage()
		end
	end, { maxSize = 12, radius = 8 })
	-- P2-ZUKAN-001: 「パシャ」（ずかんの名所だけ・取ったら消える）
	if Config.ZUKAN and Config.ZUKAN.ENABLED == true then
		pashaBtn = UI.button(frame, Config.ZUKAN.TEXT.pasha, UDim2.new(0, 44, 0, 20), UDim2.new(1, -144, 0, 3), Color3.fromRGB(200, 120, 20), function()
			if current then
				Zukan.take(current.id, frame)
				pashaBtn.Visible = false
			end
		end, { maxSize = 12, radius = 8 })
		pashaBtn.Name = "Pasha"
		pashaBtn.Visible = false
		Zukan.onOpen(hide)
	end
	closeBtn = UI.button(frame, T.close, UDim2.new(0, 24, 0, 20), UDim2.new(1, -28, 0, 3), UI.colors.blue, hide, { maxSize = 12, radius = 8 })
	for _, b in ipairs({ nextBtn, closeBtn, pashaBtn }) do
		local st = b:FindFirstChildOfClass("UIStroke")
		if st then
			st.Thickness = 1.5
		end
	end
	place() -- 文字の部品がそろってから、もう一度大きさを決める（文字の上限も倍率に合わせる）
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
	Zukan.close() -- P2-ZUKAN-001: ずかんとは同時に開かない
	Zukan.seen(id) -- P2-ZUKAN-001: 話を見た名所は、あとからずかんの中で取れる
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
