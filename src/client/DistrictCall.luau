-- TOWN-004: 地区のかけ声（docs/phase2/PHASE2_DESIGN.md 4-3）。街の地区の中で「その地区の技」を出した一しゅんの見せ場。
-- クライアントだけ・見た目と音だけ。強さ・時間・当たりは変えない。「どの地区で・どのかけ声か」はサーバーが決めて知らせる
-- （このファイルは、地区の区切りも、どの地区がどの技かも知らない）。
--   ・かけ声（例「天神 ミドル、よかばい！」）: 出した本人の画面だけ（サーバーの知らせ "districtCall" は本人にしか来ない）。
--     1 秒と少し、ぽんと出てすっと消える。技のボタン（右下）はかくさない。短い音を 1 つ重ねる。
--   ・その地区のかけ声をはじめて聞いたときだけ: 字が金色になり、下に「街のかけ声 発見！」と、短いファンファーレ。
--   ・光: 技を出した手や足に、地区ごとの光（1 回ふわっと出て消えるだけ・点めつしない）。近くの子にも見える
--     （サーバーの知らせ "districtLight" は場所と光の種類だけ。だれのかけ声か・文は来ない）。
--     neon = ネオンの色／lantern = ちょうちんの色／splash = 水しぶき／plum = うめの花びら。
--     Roblox に最初から入っている部品（パーティクル）だけで作る。新しい素材は上げていない。実在の祭り・店の名前やロゴは無い。
-- カメラは動かさない（S5 のまま）。「遊び方」の「光の演出：OFF」（ClientState.lightFx）のあいだは、字と光を出さない（音は「音：ON／OFF」にしたがう）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local SoundFx = require(script.Parent.SoundFx)
local Intl = require(script.Parent.Intl) -- INTL-001

local K = Config.FUKUOKA_TOWN.CALLS

local DistrictCall = {}

local MAX_TEXT = 40 -- サーバーから来た字の長さの上限（決まった文だけのはず。長すぎる物は出さない）
local SPARK = "rbxasset://textures/particles/sparkles_main.dds" -- Roblox に最初から入っている絵

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- 地区ごとの光。count = 1 回に出すつぶの数。出すのは 1 回だけ（Rate = 0・Emit）
local STYLES = {
	-- 天神: ネオンの色（ピンク → 水色 → むらさき）。四方へぱっと広がる
	neon = {
		count = 18,
		colors = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rgb(255, 80, 200)),
			ColorSequenceKeypoint.new(0.5, rgb(80, 230, 255)),
			ColorSequenceKeypoint.new(1, rgb(170, 110, 255)),
		}),
		size = { 1.5, 0.2 },
		speed = { 6, 12 },
		spread = 180,
		accel = Vector3.new(0, 0, 0),
		drag = 2,
		emission = 1,
		rot = 0,
	},
	-- 博多: ちょうちんの色（あたたかい赤とだいだい）。ゆっくり上へのぼる
	lantern = {
		count = 12,
		colors = ColorSequence.new(rgb(255, 170, 60), rgb(240, 70, 50)),
		size = { 1.9, 0.6 },
		speed = { 2, 5 },
		spread = 50,
		accel = Vector3.new(0, 5, 0),
		drag = 1,
		emission = 0.8,
		rot = 0,
	},
	-- おおほり・ももち: 水しぶき（白と水色）。上へはねて、下へ落ちる
	splash = {
		count = 22,
		colors = ColorSequence.new(rgb(255, 255, 255), rgb(110, 200, 255)),
		size = { 0.9, 0.3 },
		speed = { 12, 18 },
		spread = 35,
		accel = Vector3.new(0, -40, 0),
		drag = 0,
		emission = 0.5,
		rot = 0,
	},
	-- だざいふ・ほうまんざん: うめの花びら（うすいピンクと白）。ふわっと広がって、回りながらゆっくり落ちる
	plum = {
		count = 16,
		colors = ColorSequence.new(rgb(255, 190, 215), rgb(255, 245, 248)),
		size = { 1.0, 0.7 },
		speed = { 3, 7 },
		spread = 180,
		accel = Vector3.new(0, -5, 0),
		drag = 3,
		emission = 0.25,
		rot = 160,
	},
}

local holder, scale, callLabel, subLabel, callStroke, subStroke
local token = 0 -- 新しいかけ声が来たら、前のかけ声の「消す」を止める
local fades = {}

local function outline(label)
	local stroke = Instance.new("UIStroke") -- 白や金の字に紺のふち（どんな背景でも読める）
	stroke.Color = UI.colors.ink
	stroke.Thickness = 3
	stroke.Parent = label
	return stroke
end

local function build()
	-- 号令（ComboCall）・きめ技フラッシュ（FinishFlash）と同じ場所: 上の帯のすぐ下（UI.placeBanner・HUD-CLEAR-001）。押せない
	holder = UI.frame(UI.gui, UDim2.new(0.86, 0, 0, 84), UDim2.new(0.5, 0, 0.2, 70), nil, { anchor = Vector2.new(0.5, 0) })
	holder.Name = "DistrictCall"
	holder.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 84)
	limit.Parent = holder
	scale = Instance.new("UIScale")
	scale.Parent = holder
	callLabel = UI.label(holder, "", UDim2.new(1, 0, 0, 52), UDim2.fromOffset(0, 0), { color = UI.colors.white, maxSize = 44 })
	callStroke = outline(callLabel)
	subLabel = UI.label(holder, "", UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 54), { color = UI.colors.gold, maxSize = 26 })
	subStroke = outline(subLabel)
end

local function setFade(alpha)
	callLabel.TextTransparency = alpha
	subLabel.TextTransparency = alpha
	callStroke.Transparency = alpha
	subStroke.Transparency = alpha
end

-- 同じ場所に出る見せ場（きめ技フラッシュ・コーチの号令）が出ているあいだは、そちらを先に見せる（重ねない）
local function otherShowing()
	for _, name in ipairs({ "FinishFlash", "ComboCall" }) do
		local other = UI.gui:FindFirstChild(name)
		if other ~= nil and other:IsA("GuiObject") and other.Visible then
			return true
		end
	end
	return false
end

local function showText(call, first, en)
	if not holder or otherShowing() then
		return
	end
	token += 1
	local mine = token
	for _, tween in fades do
		tween:Cancel() -- 前のかけ声の「消す」が動いていたら止める（止めないと新しい字まで消える）
	end
	table.clear(fades)
	callLabel.Text = call
	callLabel.TextColor3 = first and UI.colors.gold or UI.colors.white
	subLabel.Text = first and K.TEXT.found or ""
	-- INTL-001: 英語の人には、かけ声のローマ字と意味を下の行に（「発見！」のときは英語の「発見」をそえる）
	if en then
		subLabel.Text = first and (K.TEXT.found .. "  " .. (Intl.text("found") or "") .. "  " .. en) or en
	end
	setFade(0)
	holder.Visible = true
	local k = UI.placeBanner(holder) -- HUD-CLEAR-001: 上の帯のすぐ下（キャラをかくさない）。横向きのスマホは小さく
	-- 少し大きいところから、すっと元の大きさへ（1 回だけ。点めつしない）
	scale.Scale = 1.4 * k
	TweenService:Create(scale, TweenInfo.new(K.POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = k }):Play()
	local seconds = (first or en) and K.CALL_SECONDS * 1.5 or K.CALL_SECONDS -- 「発見！」・英語の行は字が多いので、少し長く
	task.delay(math.max(seconds - K.FADE_SECONDS, K.POP_SECONDS), function()
		if mine ~= token then
			return
		end
		local info = TweenInfo.new(K.FADE_SECONDS, Enum.EasingStyle.Sine)
		fades = {
			TweenService:Create(callLabel, info, { TextTransparency = 1 }),
			TweenService:Create(subLabel, info, { TextTransparency = 1 }),
			TweenService:Create(callStroke, info, { Transparency = 1 }),
			TweenService:Create(subStroke, info, { Transparency = 1 }),
		}
		for _, tween in fades do
			tween:Play()
		end
		task.delay(K.FADE_SECONDS, function()
			if mine == token then
				holder.Visible = false
			end
		end)
	end)
end

-- 自分が「その地区の技」を出した。data: { call, first }（サーバーが決めた文。出した本人にしか来ない）
function DistrictCall.show(data)
	if not K or not K.ENABLED or typeof(data) ~= "table" then
		return
	end
	local call = data.call
	if typeof(call) ~= "string" or call == "" or utf8.len(call) == nil or utf8.len(call) > MAX_TEXT then
		return
	end
	local first = data.first == true -- その地区のかけ声をはじめて聞いた
	if first and K.FIRST_SOUND ~= "" then
		SoundFx.play(K.FIRST_SOUND)
	elseif K.SOUND ~= "" then
		SoundFx.play(K.SOUND) -- 短い音を 1 つ（「音：OFF」なら鳴らない）
	end
	if not ClientState.lightFx or ClientState.mode ~= "lobby" then
		return -- 「光の演出：OFF」・ロッカーの画面のときは字を出さない
	end
	showText(call, first, Intl.call(data.id)) -- INTL-001: data.id はサーバーが決めた地区の id（英語を引くだけ）
end

-- だれかのかけ声の場所に、地区ごとの光を 1 回。data: { position, light }。当たりはない・自分の画面にだけ作る
function DistrictCall.light(data)
	if not K or not K.ENABLED or not ClientState.lightFx or typeof(data) ~= "table" or typeof(data.position) ~= "Vector3" then
		return
	end
	local style = typeof(data.light) == "string" and STYLES[data.light] or nil
	if not style then
		return -- 知らない光の種類は出さない
	end
	local position = data.position
	if position ~= position then
		return -- こわれた値（NaN）
	end
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - position).Magnitude > K.LIGHT_RANGE then
		return -- 遠い光は出さない
	end
	local part = Instance.new("Part")
	part.Name = "DistrictLight"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.CFrame = CFrame.new(position) -- 向きは世界のまま（つぶは上の面から出る＝上へはねる・のぼる）
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Lifetime = NumberRange.new(K.LIGHT_SECONDS * 0.6, K.LIGHT_SECONDS)
	emitter.Speed = NumberRange.new(style.speed[1], style.speed[2])
	emitter.SpreadAngle = Vector2.new(style.spread, style.spread)
	emitter.Acceleration = style.accel
	emitter.Drag = style.drag
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, style.size[1]), NumberSequenceKeypoint.new(1, style.size[2]) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.1), NumberSequenceKeypoint.new(1, 1) })
	emitter.Color = style.colors
	emitter.LightEmission = style.emission
	if style.rot ~= 0 then
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-style.rot, style.rot)
	end
	emitter.Texture = SPARK
	emitter.Parent = part
	part.Parent = Workspace
	emitter:Emit(style.count)
	task.delay(K.LIGHT_SECONDS + 0.2, function()
		part:Destroy()
	end)
end

function DistrictCall.init()
	if not K or not K.ENABLED then
		return
	end
	build()
end

return DistrictCall
