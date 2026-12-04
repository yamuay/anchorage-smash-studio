-- P2-FINISH-001: きめ技フラッシュ（docs/phase2/PHASE2_DESIGN.md 4-4）。相手をリングの外へふっとばした一しゅんの見せ場。
-- クライアントだけ・見た目と音だけ。強さ・時間・当たりは変えない（試合は止めない・のばさない）。
-- 出すのは、ふっとばした子の画面だけ: 大きく技の名前（例「ハイキック！」）＋小さく「リングアウト！」＋当てた手や足から光の線 1 本＋短い音 1 つ。
-- ふっとばされた子・見ている子の画面には出さない（サーバーの知らせ "ringoutCredit" は、ふっとばした子にしか来ない。SmashHud が受けて show を呼ぶ）。
-- カメラは動かさない（凍結値 S5 のまま）。名前（だれが・だれを）は受け取らない・出さない。光は 1 回ふわっと出て消えるだけ（点めつしない）。
-- 「遊び方」の「光の演出：OFF」（ClientState.lightFx）のあいだは、字と光を出さない（音は「音：ON／OFF」にしたがう）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local CombatMotionConfig = require(Shared.CombatMotionConfig)
local JobBook = require(Shared.JobBook) -- P2-JOB-001: 必殺技の名前

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local SoundFx = require(script.Parent.SoundFx)
local Intl = require(script.Parent.Intl) -- INTL-001

local player = Players.LocalPlayer
local F = Config.SMASH.FINISH
local J = Config.SMASH.JOB -- P2-JOB-001

local FinishFlash = {}

local holder, scale, nameLabel, subLabel, nameStroke, subStroke
local token = 0 -- 新しい見せ場が来たら、前の見せ場の「消す」を止める
local fades = {} -- 動いている「消す」Tween（新しい見せ場で止める。Codex PR #53 P2）
local lightPart = nil -- いま出ている光の線（1 本だけ）

-- 画面に出せる技の名前か（攻撃の技だけ。知らない id は出さない）
local function moveName(gesture)
	if typeof(gesture) ~= "string" or CombatMotionConfig.CLASS_OF[gesture] == nil then
		return nil
	end
	return CombatMotionConfig.NAMES[gesture]
end

local function outline(label)
	local stroke = Instance.new("UIStroke") -- 白や金の字に紺のふち（どんな背景でも読める）
	stroke.Color = UI.colors.ink
	stroke.Thickness = 3
	stroke.Parent = label
	return stroke
end

local function build()
	-- 上の帯のすぐ下（場所は出すときに UI.placeBanner が決める・HUD-CLEAR-001。前は 0.2+70 で、横向きのスマホでは戦う 2 人にかかった）。押せない（下のクリック＝ジャブをじゃましない）
	holder = UI.frame(UI.gui, UDim2.new(0.86, 0, 0, 92), UDim2.new(0.5, 0, 0.2, 70), nil, { anchor = Vector2.new(0.5, 0) })
	holder.Name = "FinishFlash"
	holder.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 92)
	limit.Parent = holder
	scale = Instance.new("UIScale")
	scale.Parent = holder
	nameLabel = UI.label(holder, "", UDim2.new(1, 0, 0, 62), UDim2.fromOffset(0, 0), { color = UI.colors.gold, maxSize = 58 })
	nameStroke = outline(nameLabel)
	subLabel = UI.label(holder, "", UDim2.new(1, 0, 0, 26), UDim2.fromOffset(0, 64), { color = UI.colors.white, maxSize = 24 })
	subStroke = outline(subLabel)
end

local function setFade(alpha)
	nameLabel.TextTransparency = alpha
	subLabel.TextTransparency = alpha
	nameStroke.Transparency = alpha
	subStroke.Transparency = alpha
end

-- 字を出す（大きく技の名前・下に小さく「リングアウト！」）。seconds・sub は必殺技の名前を出すとき（P2-JOB-001）だけ変える
local function showText(name, gesture, seconds, sub)
	seconds = seconds or F.SECONDS
	if not holder then
		return
	end
	token += 1
	local mine = token
	for _, tween in fades do
		tween:Cancel() -- 前の見せ場の「消す」が動いていたら止める（止めないと新しい字まで消える）
	end
	table.clear(fades)
	nameLabel.Text = string.format(F.TEXT.name, name)
	subLabel.Text = sub or F.TEXT.sub
	-- INTL-001: 英語の人には、技の英語と「Ring out!」をそえる
	local en, ringout = Intl.move(gesture), Intl.text("ringout")
	if sub == nil and en and ringout then
		subLabel.Text = F.TEXT.sub .. "  " .. en .. " · " .. ringout
	end
	setFade(0)
	holder.Visible = true
	local k = UI.placeBanner(holder) -- HUD-CLEAR-001: 上の帯のすぐ下（キャラをかくさない）。横向きのスマホは小さく
	-- 少し大きいところから、すっと元の大きさへ（1 回だけ。点めつしない）
	scale.Scale = 1.5 * k
	TweenService:Create(scale, TweenInfo.new(F.POP_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = k }):Play()
	task.delay(math.max(seconds - F.FADE_SECONDS, F.POP_SECONDS), function()
		if mine ~= token then
			return
		end
		local info = TweenInfo.new(F.FADE_SECONDS, Enum.EasingStyle.Sine)
		fades = {
			TweenService:Create(nameLabel, info, { TextTransparency = 1 }),
			TweenService:Create(subLabel, info, { TextTransparency = 1 }),
			TweenService:Create(nameStroke, info, { Transparency = 1 }),
			TweenService:Create(subStroke, info, { Transparency = 1 }),
		}
		for _, tween in fades do
			tween:Play()
		end
		task.delay(F.FADE_SECONDS, function()
			if mine == token then
				holder.Visible = false
			end
		end)
	end)
end

-- 当てた手や足から、自分の向いている方へ、光の線を 1 本。ふわっと出て LIGHT_SECONDS で消える（自分の画面だけ・当たりはない）
local function showLight(gesture)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local limb = char:FindFirstChild(F.LIMB[gesture] or "")
	if not limb or not limb:IsA("BasePart") then
		limb = root
	end
	local from = limb.Position
	local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	local at = from + look * F.LIGHT_STUDS + Vector3.new(0, F.LIGHT_STUDS * 0.2, 0) -- 少し上へ（ふっとんだ方へのびるように見える）
	if lightPart then
		lightPart:Destroy() -- 1 本だけ（重ねて明るくしない）
	end
	local part = Instance.new("Part")
	part.Name = "FinishLight"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.CFrame = CFrame.new(from)
	local a0 = Instance.new("Attachment")
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Parent = part
	a1.WorldPosition = at
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.FaceCamera = true
	beam.Width0 = F.LIGHT_WIDTH
	beam.Width1 = F.LIGHT_WIDTH * 0.25
	beam.LightEmission = 0.7
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 240, 170), Color3.fromRGB(255, 200, 80))
	beam.Transparency = NumberSequence.new(0.25)
	beam.Parent = part
	part.Parent = Workspace
	lightPart = part
	task.spawn(function()
		local started = os.clock()
		while part.Parent do
			local t = (os.clock() - started) / F.LIGHT_SECONDS
			if t >= 1 then
				break
			end
			beam.Transparency = NumberSequence.new(0.25 + 0.75 * t) -- だんだんうすく（1 回だけ）
			RunService.RenderStepped:Wait()
		end
		part:Destroy()
		if lightPart == part then
			lightPart = nil
		end
	end)
end

-- ふっとばした子の見せ場。gesture: サーバーが覚えていた「当てた技の id」。
-- specialId: 必殺技の発でふっとばしたときの、ジョブの id（P2-JOB-001。字を必殺技の名前にする。光は当てた技のまま）
function FinishFlash.show(gesture, specialId)
	if not F.ENABLED then
		return
	end
	if F.SOUND ~= "" then
		SoundFx.play(F.SOUND) -- 短い音を 1 つ（「音：OFF」なら鳴らない）
	end
	if not ClientState.lightFx or ClientState.mode ~= "lobby" then
		return -- 「光の演出：OFF」・ロッカーの画面のときは出さない
	end
	local name = moveName(gesture)
	if not name then
		return -- 技が分からないときは、今までどおり、お知らせだけ
	end
	local job = J.ENABLED and JobBook.get(specialId) or nil
	showText(job and job.special or name, gesture)
	showLight(gesture)
end

-- P2-JOB-001: 必殺技を出した子の画面に、必殺技の名前を大きく（下の行は空ける）。jobId はサーバーが本人にだけ送るジョブの id
function FinishFlash.special(jobId)
	local job = J.ENABLED and JobBook.get(jobId) or nil
	if not job then
		return
	end
	if J.SOUND ~= "" then
		SoundFx.play(J.SOUND) -- 短い音を 1 つ（「音：OFF」なら鳴らない）
	end
	if not ClientState.lightFx or ClientState.mode ~= "lobby" then
		return -- 「光の演出：OFF」・ロッカーの画面のときは字を出さない
	end
	showText(job.special, nil, J.FLASH_SECONDS, "")
end

-- P2-JOB-001: だれかが必殺技を出した場所に、ジョブの色の光の玉を 1 回（ふわっと出て消える・点めつしない・当たりはない）。
-- 届くのは位置と色だけ（だれか・ジョブの id は来ない）。形を確かめ、遠い光は出さない
function FinishFlash.specialLight(data)
	if not J.ENABLED or not ClientState.lightFx or typeof(data) ~= "table" then
		return
	end
	if typeof(data.position) ~= "Vector3" or typeof(data.color) ~= "Color3" then
		return
	end
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - data.position).Magnitude > J.LIGHT_RANGE then
		return
	end
	local part = Instance.new("Part")
	part.Name = "SpecialLight"
	part.Shape = Enum.PartType.Ball
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = data.color
	part.Transparency = 0.5
	part.Size = Vector3.one * 3
	part.Position = data.position
	part.Parent = Workspace
	local info = TweenInfo.new(J.LIGHT_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
	TweenService:Create(part, info, { Size = Vector3.one * 9, Transparency = 1 }):Play()
	task.delay(J.LIGHT_SECONDS + 0.05, function()
		part:Destroy()
	end)
end

function FinishFlash.init()
	if not F.ENABLED then
		return
	end
	build()
end

return FinishFlash
