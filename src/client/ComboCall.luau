-- P2-COMBO-001: コーチの号令（docs/phase2/PHASE2_DESIGN.md 4-2）。コンビの最後の技が当たった一しゅんの見せ場。
-- クライアントだけ・見た目と音だけ。強さ・時間・当たりは変えない。「どのコンビが当たったか」はサーバーが決めて知らせる。
--   ・号令と名前（例「ワン、ツー、ロー！」「ワンツー・ロー！」）: 当てた本人の画面だけ（サーバーの知らせ "combo" は本人にしか来ない）。
--     1 秒ほど、ぽんと出てすっと消える。技のボタン（右下）はかくさない。短い音を 1 つ重ねる。
--   ・ひみつのコンビをはじめて当てたときだけ: 字が金色になり「ひみつのコンビ 発見！」と、短いファンファーレ。2 回目からは、ふつうの号令。
--   ・光: 当てた手や足に 0.5 秒ほど（1 回ふわっと出て消えるだけ・点めつしない）。近くの子にも見える（サーバーの知らせ "comboLight" は
--     場所と色だけ。だれのコンビか・名前は来ない）。
-- 「遊び方」の「光の演出：OFF」（ClientState.lightFx）のあいだは、字と光を出さない（音は「音：ON／OFF」にしたがう）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local SoundFx = require(script.Parent.SoundFx)

local player = Players.LocalPlayer
local K = Config.SMASH.COMBO

local ComboCall = {}

local MAX_TEXT = 40 -- サーバーから来た字の長さの上限（決まった名前と号令だけのはず。長すぎる物は出さない）

local holder, scale, callLabel, nameLabel, callStroke, nameStroke
local token = 0 -- 新しい号令が来たら、前の号令の「消す」を止める
local fades = {}

local function outline(label)
	local stroke = Instance.new("UIStroke") -- 白や金の字に紺のふち（どんな背景でも読める）
	stroke.Color = UI.colors.ink
	stroke.Thickness = 3
	stroke.Parent = label
	return stroke
end

local function build()
	-- きめ技フラッシュ（FinishFlash）と同じ場所: 上の帯のすぐ下（場所は出すときに UI.placeBanner が決める・HUD-CLEAR-001）。押せない（下のクリック＝ジャブをじゃましない）
	holder = UI.frame(UI.gui, UDim2.new(0.86, 0, 0, 84), UDim2.new(0.5, 0, 0.2, 70), nil, { anchor = Vector2.new(0.5, 0) })
	holder.Name = "ComboCall"
	holder.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 84)
	limit.Parent = holder
	scale = Instance.new("UIScale")
	scale.Parent = holder
	callLabel = UI.label(holder, "", UDim2.new(1, 0, 0, 52), UDim2.fromOffset(0, 0), { color = UI.colors.white, maxSize = 48 })
	callStroke = outline(callLabel)
	nameLabel = UI.label(holder, "", UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 54), { color = UI.colors.white, maxSize = 26 })
	nameStroke = outline(nameLabel)
end

local function setFade(alpha)
	callLabel.TextTransparency = alpha
	nameLabel.TextTransparency = alpha
	callStroke.Transparency = alpha
	nameStroke.Transparency = alpha
end

-- きめ技フラッシュが出ているあいだは、そちらを先に見せる（同じ場所なので重ねない）
local function finishShowing()
	local flash = UI.gui:FindFirstChild("FinishFlash")
	return flash ~= nil and flash:IsA("GuiObject") and flash.Visible
end

-- 号令を消す（きめ技フラッシュが出るとき）
function ComboCall.hide()
	token += 1
	for _, tween in fades do
		tween:Cancel()
	end
	table.clear(fades)
	if holder then
		holder.Visible = false
	end
end

local function showText(call, name, gold)
	if not holder or finishShowing() then
		return
	end
	token += 1
	local mine = token
	for _, tween in fades do
		tween:Cancel() -- 前の号令の「消す」が動いていたら止める（止めないと新しい字まで消える）
	end
	table.clear(fades)
	callLabel.Text = call
	nameLabel.Text = name
	callLabel.TextColor3 = gold and UI.colors.gold or UI.colors.white
	nameLabel.TextColor3 = gold and UI.colors.gold or UI.colors.white
	setFade(0)
	holder.Visible = true
	local k = UI.placeBanner(holder) -- HUD-CLEAR-001: 上の帯のすぐ下（キャラをかくさない）。横向きのスマホは小さく
	-- 少し大きいところから、すっと元の大きさへ（1 回だけ。点めつしない）
	scale.Scale = 1.4 * k
	TweenService:Create(scale, TweenInfo.new(K.POP_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = k }):Play()
	local seconds = gold and K.CALL_SECONDS * 1.6 or K.CALL_SECONDS -- 「発見！」は字が多いので、少し長く
	task.delay(math.max(seconds - K.FADE_SECONDS, K.POP_SECONDS), function()
		if mine ~= token then
			return
		end
		local info = TweenInfo.new(K.FADE_SECONDS, Enum.EasingStyle.Sine)
		fades = {
			TweenService:Create(callLabel, info, { TextTransparency = 1 }),
			TweenService:Create(nameLabel, info, { TextTransparency = 1 }),
			TweenService:Create(callStroke, info, { Transparency = 1 }),
			TweenService:Create(nameStroke, info, { Transparency = 1 }),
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

local function cleanText(value)
	if typeof(value) ~= "string" or value == "" or utf8.len(value) == nil or utf8.len(value) > MAX_TEXT then
		return nil
	end
	return value
end

-- 自分のコンビが当たった。data: { name, call, first, secret }（サーバーが決めた名前と号令。当てた本人にしか来ない）
function ComboCall.show(data)
	if not K.ENABLED or typeof(data) ~= "table" then
		return
	end
	local call, name = cleanText(data.call), cleanText(data.name)
	if not call or not name then
		return
	end
	local gold = data.secret == true -- ひみつのコンビをはじめて当てた
	if gold and K.FIRST_SECRET_SOUND ~= "" then
		SoundFx.play(K.FIRST_SECRET_SOUND)
	elseif K.SOUND ~= "" then
		SoundFx.play(K.SOUND) -- 短い音を 1 つ（「音：OFF」なら鳴らない）
	end
	if not ClientState.lightFx or ClientState.mode ~= "lobby" then
		return -- 「光の演出：OFF」・ロッカーの画面のときは字を出さない
	end
	local line = string.format(K.TEXT.name, name)
	if gold then
		line = K.TEXT.secret_found .. " " .. line
	end
	showText(call, line, gold)
end

-- だれかのコンビが当たった場所に、短い光（きらきら）を 1 回。data: { position, gold }。当たりはない・自分の画面にだけ作る
function ComboCall.light(data)
	if not K.ENABLED or not ClientState.lightFx or typeof(data) ~= "table" or typeof(data.position) ~= "Vector3" then
		return
	end
	local position = data.position
	if position ~= position then
		return -- こわれた値（NaN）
	end
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - position).Magnitude > K.LIGHT_RANGE then
		return -- 遠い光は出さない
	end
	local gold = data.gold == true
	local part = Instance.new("Part")
	part.Name = "ComboLight"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.Position = position
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(K.LIGHT_SECONDS * 0.6, K.LIGHT_SECONDS)
	emitter.Speed = NumberRange.new(4, 9)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, gold and 1.6 or 1.2), NumberSequenceKeypoint.new(1, 0) })
	emitter.Color = gold and ColorSequence.new(Color3.fromRGB(255, 225, 90), Color3.fromRGB(255, 180, 40))
		or ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 220, 255))
	emitter.LightEmission = 0.7
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Parent = part
	part.Parent = Workspace
	emitter:Emit(gold and 16 or 10)
	task.delay(K.LIGHT_SECONDS + 0.2, function()
		part:Destroy()
	end)
end

function ComboCall.init()
	if not K.ENABLED then
		return
	end
	build()
end

return ComboCall
