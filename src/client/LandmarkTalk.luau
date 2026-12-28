-- TOWN-010（ガネーシャのランドマーク案内）: ランドマークの話の板（クライアント・見た目だけ）。
-- TOWN-LM100（オーナー 2026-12-10）: 近づいたら出すのをやめ、名前の札（LandmarkTags）をタップしたら LandmarkTalk.show で出す。
-- サーバーの知らせ Remotes.Ui "landmark"（表の id だけ）を受けて、Shared/LandmarkBook の文を 3 ページで出す:
--   1 ページ目 = そのランドマークの話（歴史）・2 ページ目 = 「なるほど！」の話・3 ページ目 = 「キックボクシングで例えると」
--   （オーナー 2026-12-04「なるほど、のあとにキックボクシングで例えると、を追加するようにして」。カードに kick が無ければ 2 ページ）。
-- 「つぎ」「×」で進める。さわらなくても PAGE_SECONDS で次へ進み、最後のページのあとで消える。
-- 表に無い id は出さない（サーバーから自由な文は来ない）。日本語でない人には、短い英語を下に小さく足す（Config.INTL の決まり）。
-- ロッカーの画面のとき・街のモンコンを着けたとき・試合が始まったとき（"lore_hide"）は閉じる。音は鳴らさない。
-- 出ているあいだは、コーチのひとこと（LoreLine）を出さない（同じ所に重ならないように。ClientState.landmarkOpen）。
-- P2-ZUKAN-001: 福岡ずかん（Config.ZUKAN.IDS）の名所では「パシャ」ボタンも出す（押すとずかんに 1 まい・その回だけ）。ずかんを開くとこの板は閉じる。
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local LandmarkBook = require(Shared.LandmarkBook)
local GodBook = require(Shared.GodBook) -- GOD-TALK-001: 神さまの名前の札のタップでも、同じ板に 3 ページで出す

local ClientState = require(script.Parent.ClientState)
local UI = require(script.Parent.UI)
local SideMenu = require(script.Parent.SideMenu)
local Intl = require(script.Parent.Intl)
local LoreLine = require(script.Parent.LoreLine)
local Zukan = require(script.Parent.Zukan)

local G = Config.LANDMARK_GUIDE
local T = G and G.TEXT or {}

local LandmarkTalk = {}

local frame, title, body, bodyScroll, en, nextBtn, closeBtn, pageLabel, pashaBtn
local current = nil -- いま出しているカード
local waiting = nil -- ロッカーの画面のあいだに届いた id（サーバーはもう「話した」にしているので、閉じたら出す。Codex PR #221 P2）
local waitingTap = false -- waiting が札のタップから来たか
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
local pageShowEn = false -- いまのページに英語の行があるか（showPage が決める）
local scrollPaused = false -- 本文を手で動かして、このページの自動送りを止めているか
local wideHidden = false -- 横長の板を置く空きが無くて、いったんかくしているか（place が決める。空きがもどれば見回りがまた出す）
local enMinH = 0 -- 英語の行を出せる板の高さの下限（横長のときだけ。place が決める）
local curHNow = 268 -- いまの板の高さ（UIScale の前。place が決める）
local wideFolded = false -- 横長の板を、題とボタンの 1 行だけにたたんでいるか（place が決める。空きがとてもせまいときだけ）
-- 英語の行を出すか: そのページにあり、たたんでいなくて、本文 1 行ぶんの高さがとれるとき（Codex PR #457 4 回目 P2）
local function enShown(): boolean
	return pageShowEn and not wideFolded and curHNow >= enMinH
end
local faceW = 0 -- 左のコーチの顔の場所（顔が無ければ 0。showPage でも使うので上で決める）

-- カードのページのならび（題・本文・英語）。kick（キックボクシングで例えると）があるカードは 3 ページ
local function pagesOf(card)
	local pages = {
		-- GOD-TALK-001: 神さまのカードは題を神さまの名前だけにする（「ガネーシャ：ガネーシャ」にならないように）
		{ title = if card.god then card.name else T.coach .. "：" .. card.name, text = card.story, en = card.en },
	}
	if type(card.naruhodo) == "string" then -- LM100-TALK-002 で新しい 74 か所（LandmarkBook100）にも入れた（109 か所すべて 3 ページ）
		table.insert(pages, { title = T.naruhodo, text = card.naruhodo, en = card.en2 })
	end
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
	scrollPaused = false
	local card = current
	local pages = pagesOf(card)
	local p = pages[page] or pages[#pages]
	title.Text = p.title
	bodyScroll.CanvasPosition = Vector2.zero -- 新しいページは上から（本文を入れかえる前にもどす。長さが変わって位置がずれると、手で動かしたとまちがえる）
	body.Text = p.text
	local enText = p.en
	local showEn = Intl.on() and type(enText) == "string"
	en.Text = showEn and enText or ""
	pageShowEn = showEn
	en.Visible = enShown()
	placeBody(en.Visible)
	pageLabel.Text = page .. " / " .. #pages
	nextBtn.Visible = page < #pages
	if pashaBtn then
		pashaBtn.Visible = Zukan.canTake(card.id) -- P2-ZUKAN-001（縦長の板ではボタンの行が別なので、どのページでも出す）
	end
	frame.Visible = not wideHidden
	-- LM-DETAIL-003: 文が長くなったので、字の数に合わせて長く出す（PAGE_SECONDS ＋ 1 字あたり PAGE_PER_CHAR 秒）。
	-- 字の数は、Localizer が訳に置きかえたあとの本文（body.Text）で数える（スペイン語などは日本語より長い。Codex PR #457 P2）。
	-- 置きかえは Text の変更の知らせで行われるので、task.defer で 1 つあとに数える。日本語の本文より短くはしない。
	task.defer(function()
		if token ~= my then
			return
		end
		local chars = math.max(utf8.len(p.text) or 0, utf8.len(body.Text) or 0)
		local wait = G.PAGE_SECONDS + chars * (G.PAGE_PER_CHAR or 0)
		task.delay(wait, function()
			if token ~= my then
				return
			end
			-- 板をかくしている間（横向きで置く空きが無いとき）は進めない。空きがもどったら place がこのページを始めから出し直す
			-- （見えないままページが進んだり、話が閉じたりしないように。Codex PR #457 5 回目 P2）
			if wideHidden or wideFolded then
				return
			end
			if page < #pages then
				page += 1
				showPage()
			else
				hide()
			end
		end)
	end)
end

-- 置き方: 画面の左がわに縦長の板（オーナー 2026-12-04「ランドマーク説明のメッセージボックスは画面左側に縦長に配置するようにして」）。
--   上から: コーチの顔と題（2 行まで）→ ボタンの行（パシャ・1 / 3・つぎ・×）→ 本文 → 英語（日本語でない人だけ）。
--   左上の x 10・y 64 から下へのばす。画面のまん中と右（歩く先・ジャンプ）はあける。
--   板そのものはタッチを止めない（Active = false）。下のほうがスマホの動くスティックの場所と重なっても、スティックはそのまま使える。止めるのはボタンだけ。
--   前の形: 下のまん中（#224〜#226）→ 左上の横長（#227・#228）→ 文字 1.5 倍（#251）。
--   大きさ: 中身は BASE_W × BASE_H で作り、UIScale で画面に合わせる（LOCKER-FIT-001 の決まり。短い辺 400 で 1 倍・最大 2.2 倍、
--   それに TEXT_SCALE = 1.5 をかける）。ただし画面の高さ（上 64・下 10 をのこす）と、画面の横幅の MAX_WIDTH_FRACTION からははみ出さない。
--   文の入り方: 本文の幅 168 で 13 の字なら 1 行 12〜13 字。英語なしで 8 行・英語ありで 6 行入るので、いちばん長い 74 字も入る。
--   LM-DETAIL-003（Ryota 2026-12-27「説明の量が少ないので、パネルいっぱいに詳細を説明するようにして」）: 文を 1 ページ 150 字ほどに
--   ふやしたので、板を 200 × 268 にし（本文 1 行 13〜14 字 × 12 行ほど）、本文は上下にすべらせて読める（ScrollingFrame）。
--   日本語は 1 ページにおさまる長さ。訳（タイ語・スペイン語など）で長くなったときだけ、本文をなぞって続きを読む。
local BASE_W, BASE_H = 200, 268
local TOP_Y = 64
local BASE_SHORT_SIDE = 400 -- この短い辺の画面で 1 倍
local MAX_SCALE = 2.2
local TEXT_SCALE = (G and G.TEXT_SCALE) or 1
local MAX_WIDTH_FRACTION = 0.33
local EN_H = 36 -- 英語の行（3 行まで）の高さ
-- 街のモンコン中は、左上（x 10・y 64・92 × 36）に SmashHud の「やめる」が出るので、その下（y 64 + 36 + 8）から出す
-- （モンコン中に札をタップしたとき、板が「やめる」にかぶって押せなかった。PC の Studio 確認 2026-12-10）
local READY_TOP_Y = 108
-- 横向きのスマホの板（横長・左上）:
--   タッチの画面の横向きでは、左の 4 割 × 下 2/3 が動くスティックの場所（Roblox の DynamicThumbstick）。
--   縦長の板をそこに置くと、本文の ScrollingFrame やボタンが指を取ってしまう。そこで横向きのスマホだけ、板を横長（WIDE_W × WIDE_H）にして、
--   左上（上の帯・「やめる」の下）から、スティックの場所の上までにおさめる。高さをかせぐため、題とボタンを 1 行にならべる。
--   中の部品は右はし・下はしからの位置で置いてあるので、板の形を変えても並び方はくずれない（本文は横に広く、短い行数になり、続きはスクロール）。
--   LM-DETAIL-003（PR #457・2026-12-27）では右上に置いたが、右上には「通報」「メニュー」や、スマホでない画面でたてにならぶ「遊び方」などの
--   ボタンがあり、公開中の版で板が重なって「次」が押せなかった。
--   LM-TALK-LEFT-001（Ryota 2026-12-28「ランドマークや神々の説明パネルがメニューと被って次へを押せません。説明パネルは左側の配置するようにしてください」）:
--   板はどの画面でも左がわ。スマホの横向きだけ横長でスティックの上、ほか（パソコン・タブレット・たて持ち）は前からの左の縦長。
local WIDE_W, WIDE_H = 320, 122
local WIDE_MAX_W_FRACTION = 0.5 -- 板の右のはしは画面の横幅のここまで（上のほうなので、まん中のキャラの頭より上）
local WIDE_STICK_TOP = 1 / 3 -- スティックの場所の上のはし（画面の高さのここから下。スティックの部品が見つからないときに使う）
local WIDE_MIN_SCALE = 0.7
local WIDE_MIN_W, WIDE_MIN_H = 250, 60 -- 空きがせまいときの板のいちばん小さい形（題とボタンの 1 行 36＋本文 1 行＋余白）
local WIDE_GOOD_H, WIDE_TEXT_SCALE = 86, 0.85 -- 本文が 3 行見える板の高さと、そのためにゆるす字の倍率の下限
local WIDE_NARROW_W = 290 -- 横長の板がこれよりせまいときは「1 / 3」をかくして、題の場所をあける
local WIDE_FOLD_SCALE = 0.3 -- たたんだ形の倍率の下限（これでも入らない空きのときは、板をかくす）
local WIDE_EN_MIN_H = 96 -- 英語の行を出せる横長の板の高さ（題 36＋本文 1 行＋英語 36＋余白）。これより低いときは英語の行をかくす
local WIDE_SURE_H = 72 -- スティックの枠が見つからないときに、横長の板にかならず取る高さ（px）
local WIDE_READY_LEFT = 108 -- 街のモンコン中の板の左のはし（左上の「やめる」x 10〜102 の右どなり）
local WIDE_FOLD_H = 38 -- たたんだ形（題とボタンの 1 行だけ）の高さ
local WIDE_LEFT_MARGIN = 8 -- 画面の左のはしからの余白（px）
local EDGE_GAP = 6 -- ほかのボタン・スティックの場所とのすき間
local bodyTop = 70 -- 本文の上のはし（縦長 70・横長 36）
local bodyPad = 8 -- 本文の下の余白（縦長 8・横長 6）
local curW, curH = BASE_W, BASE_H -- いまの板の幅・高さ（UIScale の前）
-- 横長の板にする画面か: タッチの画面の横向き（スマホもタブレットも。左下にスティックが出るので、縦長の板だと下のほうが重なる。
-- Codex PR #464 1 回目 P2: 大きいタッチ画面の縦長の板もスティックにかかる）。マウスだけのパソコンと、たて持ちは縦長の板。
local function touchLandscape(view: Vector2): boolean
	return UserInputService.TouchEnabled and view.X > view.Y
end
-- gui の中の座標での、部品の上のはし
local function relTop(o: GuiObject): number
	return o.AbsolutePosition.Y - UI.gui.AbsolutePosition.Y
end
-- LM-TALK-CLEAR-001: 「左上の横長の形で出ている」を gui の属性 TalkOpen に書く（UI.talkOpen。ラッシュの札・仲間の数がかくれる）
local wideNow = false
local function markTalkOpen()
	UI.gui:SetAttribute("TalkOpen", if frame and frame.Visible and wideNow then true else nil)
end
-- 縦長の板（マウスだけの PC・たて持ち）の上のはしと倍率。
--   ミッションの帯（SmashHud の SmashTimer と、その下の段。下のはしは gui の属性 MissionBottom）が板の横の場所までのびている
--   ときは、板をその下へ下げる（LM-TALK-BAND-001: たて持ちのスマホで、帯が板の下半分にかぶって本文が読めなかった。
--   PR #464 の Studio 確認 2026-12-28 で見つかった。横に広い PC では帯はまん中だけなので、板は前の高さのまま）。
--   3 つめの値: 板の高さ（UIScale の前）。帯の下へ下げたとき、低い窓で板の下が画面の外に出ないように、本文の窓をちぢめる
--   （倍率の下限 0.8 より小さくはしない。Codex PR #465 1 回目 P2）。下げないときは BASE_H のまま（前と同じ）。
local TALL_MIN_H = 104 -- 縦長の板のいちばん小さい高さ（題とボタン 70＋本文 2 行ほど＋余白）
local TALL_EN_MIN_H = 150 -- これより低い縦長の板では英語の行をかくす
local BAND_PARTS = { "SmashTimer", "SmashStats", "SmashMoveName" } -- ミッションの帯の段（SmashHud）
-- 左上に出るボタンと札（「やめる」・スマホの練習メニュー・ラッシュの札・「仲間 ○体」）。縦長の板はこれらの下から出る
local LEFT_BUTTONS = { "SmashHud", "TrainOpenButton", "RushHud", "CrowdHud" }
local TALL_PORTRAIT_TOP = 140 -- たて持ちの板の上のはし（お知らせの帯 Notice y 100〜134 の下。たて持ちは板の右に置く場所が無い）
local function tallPlace(view: Vector2): (number, number, number)
	local function scaleFor(top: number): number
		local k = math.clamp(math.min(view.X, view.Y) / BASE_SHORT_SIDE, 1, MAX_SCALE) * TEXT_SCALE
		k = math.min(k, (view.Y - top - 10) / BASE_H, view.X * MAX_WIDTH_FRACTION / BASE_W)
		return math.max(0.8, k) -- とても小さい画面でも、字が読めないほど小さくしない
	end
	local base = if Players.LocalPlayer:GetAttribute("StreetReady") == true then READY_TOP_Y else TOP_Y
	if UI.narrow() then
		base = math.max(base, TALL_PORTRAIT_TOP)
	end
	local k = scaleFor(base)
	local boardRight = math.floor(10 * k) + BASE_W * k
	local gx, gy = UI.gui.AbsolutePosition.X, UI.gui.AbsolutePosition.Y
	local top = base
	-- 左上のボタンと札（「やめる」の小さい形・スマホの「練習メニュー」・ラッシュの札・「仲間 ○体」）が板の横にかかるときは、
	-- その下から（LM-TALK-CLEAR-001: ジムの練習中は StreetReady が偽でも「やめる」が左上に出る。札は出したまま、板が下へよける）
	for _, name in ipairs(LEFT_BUTTONS) do
		local b = UI.gui:FindFirstChild(name)
		if b and b:IsA("GuiObject") and b.Visible and b.AbsoluteSize.X > 0 and (name ~= "SmashHud" or b.AnchorPoint.X == 0) then
			if b.AbsolutePosition.X - gx < boardRight + EDGE_GAP then
				top = math.max(top, b.AbsolutePosition.Y - gy + b.AbsoluteSize.Y + EDGE_GAP)
			end
		end
	end
	local mission = UI.gui:GetAttribute("MissionBottom")
	if type(mission) == "number" and mission + EDGE_GAP > top then
		-- 見えている段（時計・HP など・技の名前）の左のはしのいちばん左を使う（下の段だけが板にかかることもある。同 P3）
		local bandLeft: number? = nil
		for _, name in ipairs(BAND_PARTS) do
			local part = UI.gui:FindFirstChild(name)
			if part and part:IsA("GuiObject") and part.Visible and part.AbsoluteSize.X > 0 then
				local x = part.AbsolutePosition.X - gx
				bandLeft = if bandLeft then math.min(bandLeft, x) else x
			end
		end
		if bandLeft and bandLeft < boardRight + EDGE_GAP then
			top = math.max(top, mission + EDGE_GAP) -- 帯の下に札があれば、札の下のまま
		end
	elseif UI.narrow() then
		-- たて持ち・せまい窓（帯なし）: お知らせの帯（高さ 34。札が出ていれば札の下に出る）の下から。お知らせ・札・板が重ならない（Codex 2 回目 P2）
		top = math.max(top, UI.noticeY() + 34 + EDGE_GAP)
	end
	if top > base then
		k = scaleFor(top)
	end
	-- 板の下を画面の中に残す（gui の高さまで・下に 10 px）。倍率の下限 0.8 で入らない分は本文の窓をちぢめる（続きはスクロール）。
	-- 下げたときだけでなく、いつも見る（低い窓でモンコン中だと、下げなくても はみ出した。Codex 2 回目 P2）
	local room = (UI.gui.AbsoluteSize.Y - top - 10) / k
	local h = if room >= BASE_H - 0.5 then BASE_H else math.max(room, TALL_MIN_H)
	return top, k, h
end
-- 横長の板の上のはし（gui の中の y）: 上の帯の下。街のモンコン中も同じ高さで、左上の「やめる」の右どなりに置く（wideLeft）。
--   「やめる」の下に置くと、スティックの場所までの高さが 50 px ほどしか無く、本文がスティックの動き始めの場所に入った
--   （写しの place の Studio 確認と Codex PR #464 2 回目 P2）。
local function wideTop(): number
	return math.max(TOP_Y, UI.bandY() + 4)
end
--   「やめる」は街のモンコン中だけでなく、ジムの参加待ち（state.ready）でも左上に出る。属性でなく、見えている「やめる」の
--   板（SmashHud。左上の小さい形は AnchorPoint.X = 0）の右のはしを見てよける（Codex PR #464 3 回目 P2）。
local function wideLeft(): number
	local left = if Players.LocalPlayer:GetAttribute("StreetReady") == true then WIDE_READY_LEFT else WIDE_LEFT_MARGIN
	local panel = UI.gui:FindFirstChild("SmashHud")
	if panel and panel:IsA("GuiObject") and panel.Visible and panel.AnchorPoint.X == 0 and panel.AbsoluteSize.X > 0 then
		local right = panel.AbsolutePosition.X - UI.gui.AbsolutePosition.X + panel.AbsoluteSize.X
		left = math.max(left, right + EDGE_GAP)
	end
	return left
end
-- 横長の板の下のはし（gui の中の y）: スティックの場所の上（すき間 EDGE_GAP）。
--   スティックの部品（TouchGui の DynamicThumbstickFrame）が見えていればその上のはし、無ければ画面の高さの 1/3。
--   SmashGui は画面の上に 58 ほどはみ出している（AbsolutePosition.Y が負）ので、画面の y を gui の中の y に直す。
--   2 つめの値: スティックの枠を本当に測れたか（false = 高さの 1/3 の見こみ）
local function wideBottom(): (number, boolean)
	local camera = workspace.CurrentCamera
	local viewY = camera and camera.ViewportSize.Y or 400
	local bottom = viewY * WIDE_STICK_TOP - UI.gui.AbsolutePosition.Y
	local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local touch = pg and pg:FindFirstChild("TouchGui")
	if touch and touch:IsA("ScreenGui") and touch.Enabled then
		-- 出ているスティックの枠（動くスティック・ふつうのスティック）があれば、その上のはしを使う（Codex PR #464 1 回目 P3）
		local found: number? = nil
		for _, name in ipairs({ "DynamicThumbstickFrame", "ThumbstickFrame" }) do
			local stick = touch:FindFirstChild(name, true)
			if stick and stick:IsA("GuiObject") and stick.Visible and stick.AbsoluteSize.Y > 0 then
				local parent = stick.Parent
				if not (parent and parent:IsA("GuiObject") and not parent.Visible) then
					local y = relTop(stick)
					found = if found then math.min(found, y) else y
				end
			end
		end
		if found then
			return found - EDGE_GAP, true
		end
	end
	return bottom - EDGE_GAP, false
end
-- 板の中のならび（wide = 横長: 題の右にパシャ・1 / 3・次・× を 1 行で。縦長: 題の下の行）
local function placeChrome(wide: boolean)
	bodyTop = wide and 36 or 70
	bodyPad = wide and 6 or 8
	local y = wide and 7 or 42
	-- 横長: 顔を小さく（26）して題とボタンの行を 36 におさめ、本文の場所をかせぐ
	local face = frame and frame:FindFirstChild("CoachFace")
	local fw = faceW
	if face and face:IsA("GuiObject") then
		face.Size = if wide then UDim2.fromOffset(26, 26) else UDim2.fromOffset(32, 32)
		face.Position = if wide then UDim2.new(0, 6, 0, 5) else UDim2.new(0, 6, 0, 6)
		fw = wide and 34 or faceW
	end
	local narrow = wide and curW < WIDE_NARROW_W -- せまい横長: 「1 / 3」をかくし、パシャを右へつめる
	local buttonsW = if not wide then 0 elseif narrow then 132 else 166
	if title then
		title.Size = UDim2.new(1, -14 - fw - buttonsW, 0, wide and 28 or 32)
		title.Position = UDim2.new(0, 8 + fw, 0, wide and 4 or 6)
	end
	if pageLabel then
		pageLabel.Position = UDim2.new(1, -108, 0, y)
		pageLabel.Visible = not narrow
	end
	if nextBtn then
		nextBtn.Position = UDim2.new(1, -74, 0, y)
	end
	if closeBtn then
		closeBtn.Position = UDim2.new(1, -32, 0, y)
	end
	if pashaBtn then
		pashaBtn.Position = if wide then UDim2.new(1, -buttonsW, 0, y) else UDim2.new(0, 8, 0, y)
	end
	if bodyScroll and en then
		placeBody(en.Visible)
	end
end
-- かくしていた板がもどったとき: 同じページを始めから出し直す（読む時間をはかり直す）。
-- 本文を手で動かして自動送りを止めていたページは、止めたまま出す（位置もそのまま）。
local function resumePage()
	if not current then
		return
	end
	if scrollPaused then
		frame.Visible = true
	else
		showPage()
	end
end
local fitBody -- 下で決める（本文の高さを測って、すべらせる長さを決める）
local talkScale
local function place()
	local camera = workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(800, 600)
	wideNow = touchLandscape(view)
	markTalkOpen()
	if wideNow then
		local top = wideTop()
		local bottom, measured = wideBottom()
		local left = wideLeft()
		local guiW = UI.gui.AbsoluteSize.X
		-- 使える幅・高さ（画面の px）。左のはしから、横幅の WIDE_MAX_W_FRACTION まで。上のはしからスティックの場所の上まで。
		local availW = guiW * WIDE_MAX_W_FRACTION - left
		if SideMenu.isOpen() then
			-- 横向きのスマホでメニューを開いている間は、「通報」の左に 3 列のボタンがならぶ（右から 4 列ぶん）。その左までにおさめる
			-- （Studio 確認 2026-12-28: 「技」「図鑑」のボタンが板の右はしと「×」にかぶった。Codex PR #467 3 回目 P2）
			local menuLeft = guiW - SideMenu.RIGHT - 4 * (SideMenu.WIDTH + SideMenu.GAP) + SideMenu.GAP
			availW = math.min(availW, menuLeft - EDGE_GAP - left)
		end
		-- 高さ: スティックの枠を測れたときは、その上までにおさめる（本文やボタンをスティックの動き始めの場所に入れない。Codex PR #464 2 回目 P2）。
		-- 枠がまだ作られていなくて高さの 1/3 の見こみで決めるときだけ、WIDE_SURE_H をかならず取る（見こみが外れても板が消えない。同 1 回目 P1）
		local availH = bottom - top
		if not measured then
			availH = math.max(availH, WIDE_SURE_H)
		end
		-- たたんだ形をいちばん小さくしても入らない空き（0 や負もふくむ）のときは、板をいったんかくす（わり算もしない）。
		-- 話は続いていて、空きがもどると見回り（watchAround）がここをまた通って出す（Codex PR #457 4 回目 P2）
		if availW < WIDE_MIN_W * WIDE_FOLD_SCALE or availH < WIDE_FOLD_H * WIDE_FOLD_SCALE then
			wideHidden = true
			frame.Visible = false
			return
		end
		local back = wideHidden or wideFolded -- かくしていた・たたんでいた板がもどる（たたんでいる間も自動送りは止めてある。Codex PR #464 1 回目 P2）
		wideHidden = false
		local k = math.clamp(math.min(view.X, view.Y) / BASE_SHORT_SIDE, 1, MAX_SCALE) * TEXT_SCALE
		-- 倍率は幅で決める（字を大きくたもつ）。高さが足りない分は、板の高さのほうをちぢめる（本文はスクロールで読む）。
		-- 前は高さで決まった倍率を幅にもかけていて、右上に置いていたころ、モンコン中は幅があまっているのに 0.70〜0.76 倍・字 9〜10 px になった
		-- （5 回目の Studio 確認 2026-12-27）。
		k = math.min(k, availW / WIDE_W)
		-- ただし、本文が 3 行（板の高さ WIDE_GOOD_H）見えるところまでは倍率を下げてよい（字は WIDE_TEXT_SCALE 倍 = 約 11 px より小さくしない）
		-- 幅が足りなくて字が WIDE_TEXT_SCALE 倍より小さくなるときは、倍率を下げる前に板の幅を
		-- 下限（WIDE_MIN_W）までちぢめる
		if k < WIDE_TEXT_SCALE then
			k = math.min(WIDE_TEXT_SCALE, availW / WIDE_MIN_W)
		end
		k = math.min(k, math.max(WIDE_TEXT_SCALE, availH / WIDE_GOOD_H))
		local w = math.min(WIDE_W, math.floor(availW / k))
		local h = math.min(WIDE_H, math.floor(availH / k))
		local folded = false
		if k < WIDE_MIN_SCALE or h < WIDE_MIN_H then
			-- いちばん小さい高さ（WIDE_MIN_H）が入るところまで倍率を下げる（下限 WIDE_MIN_SCALE）。幅もその倍率で使えるだけ。
			k = math.max(WIDE_MIN_SCALE, math.min(k, availH / WIDE_MIN_H))
			w = math.min(WIDE_W, math.floor(availW / k))
			h = math.min(WIDE_H, math.floor(availH / k))
			-- それでも入らないときは、本文をたたんで題とボタンの 1 行だけにし（「次」「×」は押せる）、まだ入らない分だけ倍率を下げる。
			-- こうして、空きがどんなにせまくても、まわりのボタンとキャラにはかけない（Codex PR #457 2 回目・3 回目 P2）
			if w < WIDE_MIN_W or h < WIDE_MIN_H then
				folded = true
				h = WIDE_FOLD_H
				w = math.max(w, WIDE_MIN_W)
				k = math.max(WIDE_FOLD_SCALE, math.min(WIDE_MIN_SCALE, availW / w, availH / h))
			end
		end
		wideFolded = folded
		if bodyScroll then
			bodyScroll.Visible = not folded
		end
		if talkScale then
			talkScale.Scale = k
			UI.scaleText(frame, k)
		end
		curW, curH = w, h
		curHNow, enMinH = h, WIDE_EN_MIN_H
		if en then
			en.Visible = enShown() -- たたんだ・低いときはかくし、広がったらまた出す（placeChrome がこの値で本文の窓を決める）
		end
		if current then
			frame.Visible = true
		end
		frame.AnchorPoint = Vector2.new(0, 0)
		frame.Position = UDim2.new(0, left, 0, top)
		frame.Size = UDim2.new(0, w, 0, h)
		placeChrome(true) -- 中で placeBody → fitBody（本文の高さの測り直し）まで行う
		if back and not folded then
			resumePage()
		end
		return
	end
	local back = wideHidden or wideFolded
	wideFolded = false
	wideHidden = false
	local top, k, h = tallPlace(view)
	curW, curH = BASE_W, h
	curHNow, enMinH = h, TALL_EN_MIN_H
	if bodyScroll then
		bodyScroll.Visible = true
	end
	if en then
		en.Visible = enShown()
	end
	if current and frame then
		frame.Visible = true
	end
	frame.AnchorPoint = Vector2.new(0, 0)
	if talkScale then
		talkScale.Scale = k
		UI.scaleText(frame, k) -- 文字も同じ割合で大きくする（しないと板だけ大きくなる。Studio の確認で分かった）
	end
	frame.Position = UDim2.new(0, math.floor(10 * k), 0, top)
	frame.Size = UDim2.new(0, BASE_W, 0, h)
	placeChrome(false) -- 中で placeBody → fitBody まで行う
	if back then
		resumePage()
	end
end

-- 板が出ている間、まわり（上の帯・「やめる」・スティックの場所・画面の大きさ）の変化を見て、変わったら置き直す。
--   板を開いたあとでモンコンを着けたり外したり、画面の向きが変わったりしても、古い場所のまま残さない（Codex PR #457 2 回目 P2）。
--   横向きのタッチ画面だけ・板が出ている間だけ、0.25 秒ごとに場所の数字を見る（部品は数個なので軽い）。
local watching = false
local function watchAround()
	if watching then
		return
	end
	watching = true
	task.spawn(function()
		local last: string? = nil
		while current do
			local camera = workspace.CurrentCamera
			local view = camera and camera.ViewportSize or Vector2.new(800, 600)
			-- 画面と gui の大きさも見る: 向きを変えた直後の place() は gui の大きさがまだ前の向きのままのことがあり、
			-- たて→横で板が左下に小さく残った（4 回目の Studio 確認 2026-12-27）。大きさが落ち着いたあとで、もう一度置き直す。
			local sig = string.format("%d|%d|%d|%d", view.X, view.Y, UI.gui.AbsoluteSize.X, UI.gui.AbsoluteSize.Y)
			if not touchLandscape(view) then
				local top, k, h = tallPlace(view)
				sig ..= string.format("|%d|%.2f|%d", top, k, h)
			else
				local bottom, measured = wideBottom()
				sig ..= string.format("|%d|%d|%d|%s|%s", wideTop(), bottom, wideLeft(), tostring(measured), tostring(SideMenu.isOpen()))
			end
			if sig ~= last then
				place()
				last = sig
			end
			task.wait(0.25)
		end
		watching = false
	end)
end

-- 本文の場所（英語の行を出すときは、本文の下を英語の行のぶんあける）
function placeBody(showEn)
	bodyScroll.Position = UDim2.new(0, 8, 0, bodyTop)
	-- 窓の高さは 0 より小さくしない（たたんだ形では本文の場所が無い。Codex PR #464 2 回目 P3）
	local windowH = math.max(0, curH - bodyTop - bodyPad - (showEn and EN_H or 0))
	bodyScroll.Size = UDim2.new(1, -12, 0, windowH)
	en.Position = UDim2.new(0, 8, 1, -(EN_H + 4))
	en.Size = UDim2.new(1, -16, 0, EN_H)
	if fitBody then
		fitBody() -- 窓の高さが変わったので、すべらせる長さを決め直す
	end
end

local function build()
	frame = Instance.new("Frame")
	frame.Name = "LandmarkTalk"
	-- LM-TALK-CLEAR-001: 板が出ている間、左上の小さな札（ラッシュ・仲間の数）が かくれるように、出ているかを gui の属性に書く
	frame:GetPropertyChangedSignal("Visible"):Connect(markTalkOpen)
	frame.Destroying:Connect(function()
		UI.gui:SetAttribute("TalkOpen", nil) -- 板だけが消えても、札がかくれたまま残らない（Codex P3）
	end)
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
		face.Position = UDim2.new(0, 6, 0, 6)
		face.Parent = frame
		UI.round(face, 8)
		faceW = 40
	end

	-- いちばん上: 顔の右に「コーチ：博多駅」など（2 行まで）
	title = UI.label(frame, "", UDim2.new(1, -14 - faceW, 0, 32), UDim2.new(0, 8 + faceW, 0, 6), { color = Color3.fromRGB(200, 120, 20), maxSize = 13 })
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextYAlignment = Enum.TextYAlignment.Center
	title.TextWrapped = true
	-- 2 行目: パシャ（左）・1 / 3・つぎ・×（右）
	pageLabel = UI.label(frame, "", UDim2.new(0, 30, 0, 22), UDim2.new(1, -108, 0, 42), { color = Color3.fromRGB(150, 140, 120), maxSize = 11 })
	-- 本文: 上下にすべらせて読める枠（LM-DETAIL-003）。字の大きさは 13 のまま（UIScale で板といっしょに大きくなる）。
	-- 前は字をちぢめて枠に入れていた（TextScaled・11〜13）が、長い文だと字が小さくなりすぎるので、ちぢめずにすべらせる。
	bodyScroll = Instance.new("ScrollingFrame")
	bodyScroll.Name = "BodyScroll"
	bodyScroll.BackgroundTransparency = 1
	bodyScroll.BorderSizePixel = 0
	bodyScroll.ScrollingDirection = Enum.ScrollingDirection.Y
	-- すべらせる長さ（CanvasSize）は fitBody が本文の高さから決める。AutomaticCanvasSize と本文の AutomaticSize をいっしょに使うと、
	-- 本文が窓の高さで止まり、長い訳の下が切れてスクロールもできなかった（PC の Studio 確認 2026-12-27）
	bodyScroll.AutomaticCanvasSize = Enum.AutomaticSize.None
	bodyScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	bodyScroll.ScrollBarThickness = 4
	bodyScroll.ScrollBarImageColor3 = Color3.fromRGB(200, 150, 60)
	bodyScroll.ElasticBehavior = Enum.ElasticBehavior.Never
	bodyScroll.Parent = frame
	-- 本文を手で下へ動かして読んでいるあいだは、そのページの自動送りをやめる（token を進めて、予約した送りを無効にする。Codex PR #457 P2）。
	-- 新しいページでは showPage が CanvasPosition を 0 にもどすので、0 より下へ動いたときだけ人が動かしたとみなす。
	bodyScroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		if current and bodyScroll.CanvasPosition.Y > 0 then
			token += 1
			scrollPaused = true
		end
	end)
	body = Instance.new("TextLabel")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Size = UDim2.new(1, -6, 0, 0)
	body.AutomaticSize = Enum.AutomaticSize.None
	body.Font = Enum.Font.SourceSansBold
	body.TextSize = 13
	body.TextScaled = false
	body.TextWrapped = true
	body.TextColor3 = Color3.fromRGB(30, 40, 70)
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.LineHeight = 1.1
	body.Text = ""
	body.Parent = bodyScroll
	-- 本文の高さを測って、本文の部品とすべらせる長さに入れる（UIScale の前の大きさで測る）。
	-- 本文の幅 = 板の幅 − 12（窓の左右）− 6（すべらせる棒）。タイ語などは別の字形になり行が高くなるので、2 割の余白を足す（下が少し空くだけ）。
	fitBody = function()
		local w = math.max(40, curW - 18)
		local text = body.Text
		local size = TextService:GetTextSize(text, body.TextSize, body.Font, Vector2.new(w, 100000))
		-- 余白: ふつうは 1 行ぶん。タイ語（U+0E00〜0E7F）は別の字形で行が高くなるので 2 割ふやす
		-- （3 回目の Studio 確認: どの言語も 1.2 倍だと下に 2 行ほど空き、1 ページにおさまる文でも棒が出た）
		local thai = false
		for _, c in utf8.codes(text) do
			if c >= 0x0E00 and c <= 0x0E7F then
				thai = true
				break
			end
		end
		local textH = math.ceil(size.Y * body.LineHeight * (thai and 1.2 or 1))
		local h = textH + math.ceil(body.TextSize * body.LineHeight) + 2
		-- 窓（本文の場所）に字がおさまるときは、すべらせない（棒も出ない）
		local window = math.max(0, curH - bodyTop - bodyPad - ((en and en.Visible) and EN_H or 0))
		if textH <= window then
			body.Size = UDim2.new(1, -6, 0, window)
			bodyScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
		else
			body.Size = UDim2.new(1, -6, 0, h)
			bodyScroll.CanvasSize = UDim2.new(0, 0, 0, h + 4)
		end
	end
	body:GetPropertyChangedSignal("Text"):Connect(fitBody) -- Localizer が訳に置きかえたときも測り直す
	en = UI.label(frame, "", UDim2.new(1, -16, 0, EN_H), UDim2.new(0, 8, 1, -(EN_H + 4)), { color = Color3.fromRGB(90, 100, 120), maxSize = 11 })
	en.TextXAlignment = Enum.TextXAlignment.Left
	en.TextYAlignment = Enum.TextYAlignment.Top
	en.TextWrapped = true
	placeBody(false)

	-- ボタン（2 行目の右に「つぎ」と「×」。押したときだけタッチを止める）
	nextBtn = UI.button(frame, T.next, UDim2.new(0, 40, 0, 22), UDim2.new(1, -74, 0, 42), UI.colors.orange, function()
		if current and page < #pagesOf(current) then
			page += 1
			showPage()
		end
	end, { maxSize = 12, radius = 8 })
	-- P2-ZUKAN-001: 「パシャ」（ずかんの名所だけ・取ったら消える）
	if Config.ZUKAN and Config.ZUKAN.ENABLED == true then
		pashaBtn = UI.button(frame, Config.ZUKAN.TEXT.pasha, UDim2.new(0, 52, 0, 22), UDim2.new(0, 8, 0, 42), Color3.fromRGB(200, 120, 20), function()
			if current then
				Zukan.take(current.id, frame)
				pashaBtn.Visible = false
			end
		end, { maxSize = 12, radius = 8 })
		pashaBtn.Name = "Pasha"
		pashaBtn.Visible = false
		Zukan.onOpen(hide)
	end
	closeBtn = UI.button(frame, T.close, UDim2.new(0, 26, 0, 22), UDim2.new(1, -32, 0, 42), UI.colors.blue, hide, { maxSize = 12, radius = 8 })
	for _, b in ipairs({ nextBtn, closeBtn, pashaBtn }) do
		local st = b:FindFirstChildOfClass("UIStroke")
		if st then
			st.Thickness = 1.5
		end
	end
	place() -- 文字の部品がそろってから、もう一度大きさを決める（文字の上限も倍率に合わせる）
end

-- tapped = true: 名前の札を本人がタップした（街のモンコン中でも出す。オーナー 2026-12-10「テキストをタップしてもガネーシャの一言がでない」）
-- GOD-TALK-001: id が名所の表に無ければ、神さまの表（GodBook・名簿の id）を見る（名所の id はみな lm_ で始まるので、かぶらない）
function LandmarkTalk.show(id, tapped: boolean?)
	local landmark = LandmarkBook.get(id)
	local card = landmark or (GodBook.get(id) :: any)
	if not card or not frame then
		return
	end
	if ClientState.mode ~= "lobby" then -- ロッカーの画面のときは出さず、閉じたときに出す（最後に届いた 1 つだけ）
		waiting = id
		waitingTap = tapped == true
		return
	end
	if not tapped and Players.LocalPlayer:GetAttribute("StreetReady") == true then -- 自動で出す話は、街のモンコン中は出さない（タップは出す）
		return
	end
	LoreLine.hide() -- 出ているコーチのひとことは閉じる（同じ所に重ならないように）
	Zukan.close() -- P2-ZUKAN-001: ずかんとは同時に開かない
	if landmark then
		Zukan.seen(id) -- P2-ZUKAN-001: 話を見た名所は、あとからずかんの中で取れる（神さまはずかんに入れない）
	end
	current = card
	watchAround() -- まわりのボタンが変わったら置き直す（板が出ている間だけ）
	page = 1
	ClientState.landmarkOpen = true
	place() -- モンコン中は「やめる」の下へ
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
		if frame then
			place() -- 「やめる」の出る・消えるに合わせて、板の上のはしを動かす
		end
	end)
	ClientState.ModeChanged:Connect(function(mode)
		if mode ~= "lobby" then
			hide()
		elseif waiting then
			local id = waiting
			waiting = nil
			LandmarkTalk.show(id, waitingTap)
		end
	end)
end

return LandmarkTalk
