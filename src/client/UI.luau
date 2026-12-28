-- 画面部品の道具。ボタンは大きく（スマホで押しやすく）、文字は小 5 までに習う漢字とひらがな。
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local TextService = game:GetService("TextService")

local SoundFx = require(script.Parent.SoundFx) -- SOUND-001: ボタンの音

local player = Players.LocalPlayer

local UI = {}

UI.colors = {
	ink = Color3.fromRGB(30, 40, 70),
	white = Color3.new(1, 1, 1),
	panel = Color3.fromRGB(255, 250, 240),
	orange = Color3.fromRGB(255, 140, 40),
	blue = Color3.fromRGB(60, 130, 230),
	red = Color3.fromRGB(230, 70, 70),
	green = Color3.fromRGB(70, 190, 100),
	gold = Color3.fromRGB(250, 200, 40),
	dim = Color3.fromRGB(20, 25, 45),
}

local gui = Instance.new("ScreenGui")
gui.Name = "SmashGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 10
gui.Parent = player:WaitForChild("PlayerGui")
UI.gui = gui

-- P2-MOBILE-001: スマホの画面か（タッチの画面で、短いほうの辺が 500px 以下。タブレットとパソコンは false）。
-- 2 つ目の値は「横向きで、横にじゅうぶん広いか」（上の帯を横にならべる・メニューを横に開く・試合の画角）
function UI.phone()
	local camera = Workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(800, 400)
	local phone = UserInputService.TouchEnabled and math.min(view.X, view.Y) <= 500
	return phone, phone and view.X >= 560 and view.X > view.Y
end

-- 画面の大きさ・向きが変わるたびに、置き方を決め直す（始めにも 1 回呼ぶ）
function UI.onLayout(fn)
	fn()
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fn)
	end
end

-- LOCKER-FIT-001: UIScale をかけた板の中の文字の上限・下限（UITextSizeConstraint）を k 倍する。
--   UITextSizeConstraint は UIScale をかけたあとの画面の大きさで効くので、そのままだと板だけ大きくなり、文字は大きくならない。
--   元の値は属性 BaseMaxText・BaseMinText に覚えておき、何回呼んでも「元の値 × k」になる。
function UI.scaleText(root, k)
	for _, c in ipairs(root:GetDescendants()) do
		if c:IsA("UITextSizeConstraint") then
			local baseMax = c:GetAttribute("BaseMaxText")
			if baseMax == nil then
				baseMax = c.MaxTextSize
				c:SetAttribute("BaseMaxText", baseMax)
			end
			local baseMin = c:GetAttribute("BaseMinText")
			if baseMin == nil then
				baseMin = c.MinTextSize
				c:SetAttribute("BaseMinText", baseMin)
			end
			c.MaxTextSize = math.clamp(math.floor(baseMax * k + 0.5), 1, 100)
			c.MinTextSize = math.clamp(math.floor(baseMin * k + 0.5), 1, c.MaxTextSize)
		end
	end
end

-- HUD-CLEAR-001: 画面のまん中（自分のキャラ）をかくさないための置き場の決まり（オーナー 2026-12-04
--   「パネルやメッセージでプレイヤーが隠れないようにしてください。全体的に確認して修正して」）。
--   ・ひとりでに出る大きな字（号令・きめ技・地区のかけ声・ラスト30秒・ファイト！・止めた！など）は、上の帯の下（UI.bandY）から下へ、
--     短く出す。横向きのスマホは UI.bannerScale で小さくする（下のはしが画面の高さの 1/3 ほどまで）。
--   ・読む板（コーチのひとこと・結果・ずかんなど）は、ランドマークの話の板（PR #252）と同じく画面の左がわに置く（UI.leftColumn）。
--   ・画面のまん中から下（キャラのいる所）には、ひとりでに出る字や板を置かない。
function UI.bandY()
	local _, wide = UI.phone()
	-- NAV-ARC-001: 大きなミッションのパネルが出ている間は、その下から（SmashHud が gui の属性 MissionBottom に書く）
	local mission = gui:GetAttribute("MissionBottom")
	return math.max(wide and 66 or 100, if type(mission) == "number" then mission else 0) -- 横向きのスマホは上の帯が 1 段（y=8〜64）。ほかは 3 段（y=8〜94）
end

-- LM-TALK-CLEAR-001: 名所・神々の説明の板（LandmarkTalk）が、タッチの横向きの「左上の横長の形」で出ているか。
-- その間だけ、同じ左上に出る小さな札（ラッシュの札・「仲間 ○体」）は かくす（板の題や「次」のボタンに重なった。
-- 公開前の確認 2026-12-28。横向きのスマホには、札と板をならべる場所が無い）。
-- 縦長の板（パソコン・たて持ち）のときは札を出したままにして、板の方が札の下から出る（LandmarkTalk.tallPlace）。
-- LandmarkTalk が gui の属性 TalkOpen を書く。札は UI.onTalk で変わり目を受け取る。
function UI.talkOpen(): boolean
	return gui:GetAttribute("TalkOpen") == true
end
function UI.onTalk(fn)
	gui:GetAttributeChangedSignal("TalkOpen"):Connect(fn)
end

-- LM-TALK-CLEAR-001: お知らせの帯（Hud の Notice・高さ 34）の上のはし（gui の中の y）。
--   横向きのスマホ 70・ほか 100。たて持ち（ミッションの帯が無いとき）は、左上の札（ラッシュの札・「仲間 ○体」）が
--   出ていれば その下（たて持ちは札の横にお知らせを置く幅が無く、文が札に重なった。Codex P2）。
--   説明の板（LandmarkTalk）は、たて持ちではこの帯のさらに下から出る。
-- たて持ち、または横幅のせまい窓（左上の札の横に、お知らせを置く幅が無い画面）
function UI.narrow(): boolean
	return gui.AbsoluteSize.X < gui.AbsoluteSize.Y or gui.AbsoluteSize.X < 600
end
function UI.noticeY(): number
	local _, wide = UI.phone()
	local y = if wide then 70 else 100
	if UI.narrow() and type(gui:GetAttribute("MissionBottom")) ~= "number" then
		for _, name in ipairs({ "RushHud", "CrowdHud" }) do
			local chip = gui:FindFirstChild(name)
			if chip and chip:IsA("GuiObject") and chip.Visible and chip.AbsoluteSize.Y > 0 then
				y = math.max(y, chip.AbsolutePosition.Y - gui.AbsolutePosition.Y + chip.AbsoluteSize.Y + 4)
			end
		end
	end
	return y
end

function UI.bannerScale()
	local phone = UI.phone()
	return phone and 0.72 or 1
end

-- 左がわに出ている板（コーチの話・結果・ずかん）の右のはし（画面の x）。出ていなければ 0
-- PLAY-REVIEW-001: コーチとの練習の板（TrainPanel）も入れた（左に出ている間は、お知らせの帯がその板にかからない幅にちぢむ）
-- RETAIN-RANK-001: ランクの札と板も左の板（ひとりでに出る帯は、これをよけて まん中に置く。Codex P2）
local LEFT_PANELS = { "LandmarkTalk", "LoreLine", "SmashResult", "TownSparResult", "Zukan", "TrainPanel", "RankHud", "RankPanel" }
function UI.leftPanelRight()
	local right = 0
	for _, name in ipairs(LEFT_PANELS) do
		local p = gui:FindFirstChild(name)
		local x = p and p:IsA("GuiObject") and p.Visible and (p.AbsolutePosition.X - gui.AbsolutePosition.X) or nil
		if x and x < gui.AbsoluteSize.X * 0.3 then
			right = math.max(right, x + p.AbsoluteSize.X)
		end
	end
	return right
end

-- 左の板をよけた、まん中に置くものの幅の上限（板が無ければ want のまま）。k はその部品の UIScale
function UI.widthBesideLeft(want, k)
	local right = UI.leftPanelRight()
	if right <= 0 then
		return want
	end
	return math.min(want, (gui.AbsoluteSize.X - 2 * (right + 8)) / (k or 1))
end

-- 上の帯の下・まん中に置き直して、その画面での倍率を返す（出すたびに呼ぶ。画面の向きが変わっても合う）
--   ・お知らせの帯（Hud の "Notice"。コーチのお題など）が出ているときは、その下に少し小さく出す（字どうしを重ねない）
--   ・左に板が出ているときは、その板にかからない幅にちぢめる（まん中に置いたまま。左右に同じだけあける）
function UI.placeBanner(holder)
	local k = UI.bannerScale()
	local y = UI.bandY()
	local notice = gui:FindFirstChild("Notice")
	if notice and notice:IsA("GuiObject") and notice.Visible and notice ~= holder then
		-- AbsolutePosition は画面の上のはし（IgnoreGuiInset の SmashGui では gui.AbsolutePosition.Y が −58 など）からなので、gui の中の y に直す
		y = math.max(y, notice.AbsolutePosition.Y - gui.AbsolutePosition.Y + notice.AbsoluteSize.Y + 4)
		k *= 0.85
	end
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, y)
	-- 幅: 元の大きさ（はじめて呼んだときに覚える）と、左の板をよけた幅の小さいほう
	local base = holder:GetAttribute("BannerBaseSize")
	if typeof(base) ~= "UDim2" then
		base = holder.Size
		holder:SetAttribute("BannerBaseSize", base)
	end
	local viewX = gui.AbsoluteSize.X
	local w = base.X.Scale * viewX + base.X.Offset
	local limit = holder:FindFirstChildOfClass("UISizeConstraint")
	if limit then
		w = math.min(w, limit.MaxSize.X)
	end
	w = UI.widthBesideLeft(w, k)
	holder.Size = UDim2.new(0, math.max(120, math.floor(w)), base.Y.Scale, base.Y.Offset)
	return k
end

-- 左がわの板の倍率。中身は baseW × baseH で作り、UIScale にこの値を入れる（LOCKER-FIT-001 の決まり）。
--   短い辺 400 で 1 倍（最大 maxScale）。ただし上 top・下 10 をのこした高さと、画面の横幅の widthFraction からははみ出さない。
function UI.leftColumnScale(baseW, baseH, top, widthFraction, maxScale)
	local camera = Workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(800, 600)
	local k = math.clamp(math.min(view.X, view.Y) / 400, 1, maxScale or 2.2)
	if view.X < view.Y then
		-- たて持ち（細い画面）: 横はほぼいっぱいにして、高さを画面の上の 45% までにする（キャラは画面のまん中より下）
		k = math.min(k, (view.X - 20) / baseW, (view.Y * 0.45 - top) / baseH)
	else
		k = math.min(k, (view.Y - top - 10) / baseH, view.X * (widthFraction or 0.4) / baseW)
	end
	return math.max(0.6, k)
end

-- PLAY-REVIEW-001: 何行かならんだ字（TextScaled）の大きさを、いちばん長い行に合わせてそろえる。
--   TextScaled は行ごとに入るいちばん大きな字にするので、「遊び方」の 9 行が 16〜20 の大きさにばらばらだった。
--   どの行も入る大きさ（TextService で測る）の小さいほうを、全部の行の上限（UITextSizeConstraint.MaxTextSize）にする。
--   板の大きさ・字（言語の置きかえ）が変わるたびに測り直す。maxSize: もとの上限
function UI.sameTextSize(labels, maxSize)
	local busy = false
	local function fit()
		if busy then
			return
		end
		busy = true
		local size = maxSize
		for _, l in ipairs(labels) do
			local w, h = l.AbsoluteSize.X, l.AbsoluteSize.Y
			if w > 1 and h > 1 and l.Text ~= "" then
				local best = 8
				for s = maxSize, 8, -1 do
					local ok, v = pcall(TextService.GetTextSize, TextService, l.Text, s, l.Font, Vector2.new(w, 1e5))
					if ok and v.Y <= h and v.X <= w then
						best = s
						break
					end
				end
				size = math.min(size, best)
			end
		end
		for _, l in ipairs(labels) do
			local c = l:FindFirstChildOfClass("UITextSizeConstraint")
			if c then
				c.MaxTextSize = math.max(size, c.MinTextSize)
			end
		end
		busy = false
	end
	for _, l in ipairs(labels) do
		l:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		l:GetPropertyChangedSignal("Text"):Connect(fit)
	end
	fit()
end

function UI.round(inst, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 12)
	c.Parent = inst
	return c
end

function UI.stroke(inst, color, thickness)
	local s = Instance.new("UIStroke")
	s.Color = color or UI.colors.white
	s.Thickness = thickness or 3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

-- color が nil なら透明
function UI.frame(parent, size, pos, color, opts)
	opts = opts or {}
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos or UDim2.new()
	f.AnchorPoint = opts.anchor or Vector2.new(0, 0)
	f.BorderSizePixel = 0
	if color then
		f.Active = true -- 色のついたパネルの空白のクリックは、下の世界（打撃のクリック）へ通さない
		f.BackgroundColor3 = color
		f.BackgroundTransparency = opts.transparency or 0
	else
		f.BackgroundTransparency = 1
	end
	if opts.radius then
		UI.round(f, opts.radius)
	end
	f.Parent = parent
	return f
end

local function styleText(inst, opts)
	inst.TextColor3 = opts.color or UI.colors.ink
	inst.Font = Enum.Font.SourceSansBold
	inst.TextScaled = true
	inst.TextWrapped = true
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = opts.maxSize or 36
	c.MinTextSize = 8
	c.Parent = inst
end

function UI.label(parent, text, size, pos, opts)
	opts = opts or {}
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos or UDim2.new()
	l.AnchorPoint = opts.anchor or Vector2.new(0, 0)
	l.Text = text
	styleText(l, opts)
	l.Parent = parent
	return l
end

function UI.button(parent, text, size, pos, color, onClick, opts)
	opts = opts or {}
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos or UDim2.new()
	b.AnchorPoint = opts.anchor or Vector2.new(0, 0)
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.AutoButtonColor = true
	b.Text = text
	opts.color = opts.color or UI.colors.white
	styleText(b, opts)
	UI.round(b, opts.radius or 14)
	UI.stroke(b, UI.colors.white, 3)
	b.Parent = parent
	if not opts.silent then
		b.Activated:Connect(function()
			SoundFx.play("click") -- SOUND-001
		end)
	end
	if onClick then
		b.Activated:Connect(onClick)
	end
	return b
end

return UI
