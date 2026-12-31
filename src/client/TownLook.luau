-- TOWN-017 / TOWN-LIGHT-001: 街の光と色。クライアントだけ・見た目だけ（当たり・強さ・カメラの位置・通信・保存なし）。
--   ・カメラが街にあるときだけ、時間帯（朝・昼・夕方・夜）ごとの太陽の向き・光・もや・光のにじみ・色を当てる（Config の LOOK.LIGHT と LOOK.GRADE）。
--     ジムに入ると、サーバーが決めたもとの値（SkyLight.base と、街に入る前に覚えた値）にもどす。ジムの光は変えない
--   ・遠くをぼかす（被写界深度）のは、きめポーズの写真の台に立っているときだけ。戦う画面には入れない。小さい画面（スマホ）にも入れない
--   ・大ドカーンの一しゅんだけ、画面を弱くぼかす（pulse・LOOK.PULSE）。「光の演出：OFF」では出さない
-- 数値は Config.FUKUOKA_TOWN.LOOK。ENABLED = false で全部なし。LIGHT.ENABLED = false で、光は TOWN-017 のときと同じ。
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Arena = require(Shared.Arena)
local SkyLight = require(Shared.SkyLight)
local Remotes = require(Shared.Remotes)
local ClientState = require(script.Parent.ClientState)

local LOOK = Config.FUKUOKA_TOWN.LOOK
local LIGHT = LOOK and LOOK.LIGHT
local PULSE = LOOK and LOOK.PULSE

local TownLook = {}

local CHECK = 0.25 -- カメラが街にあるかを見る間かく（秒）
local grade: ColorCorrectionEffect? = nil
local blur: DepthOfFieldEffect? = nil
local motion: BlurEffect? = nil
local pulseTween: Tween? = nil
local shown: string? = nil -- 今の見え方（"off" か時間帯の名前）
local saved: { [Instance]: { [string]: any } } = {} -- 街に入る前の値（もどすため）。空 = ジムの見え方のまま

-- 時間帯で変わる 5 つの値は SkyLight.base からもどす（街にいる間に時間帯が変わると、覚えた値は古くなるため）
local PHASED = { ClockTime = true, Brightness = true, Ambient = true, OutdoorAmbient = true, ExposureCompensation = true }

local function phaseNow(): string
	local phase = ReplicatedStorage:GetAttribute("WorldPhase")
	return if type(phase) == "string" then phase else "day"
end

-- 変えるものごとの値 { [Instance] = { 名前 = 値 } }。無い効果は作らない（重さを増やさない）
local function targets(phase: string): { [Instance]: { [string]: any } }
	local out: { [Instance]: { [string]: any } } = {}
	if not (LIGHT and LIGHT.ENABLED == true) then
		out[Lighting] = { ShadowSoftness = LOOK.SHADOW_SOFTNESS, EnvironmentSpecularScale = LOOK.ENV_SPECULAR_SCALE }
		return out
	end
	local V = LIGHT[phase] or LIGHT.day
	out[Lighting] = V.Lighting
	for _, class in ipairs({ "Atmosphere", "BloomEffect", "SunRaysEffect", "Sky" }) do
		local e = Lighting:FindFirstChildOfClass(class)
		if e and V[class] then
			out[e] = V[class]
		end
	end
	local sky = Lighting:FindFirstChildOfClass("Sky")
	local photo = LIGHT.SKY[phase]
	if sky and photo then
		-- 空の写真（HDRI から作った 6 枚）。写真に雲があるので、動く雲は重ねない
		local values = table.clone(out[sky] or {})
		for face, id in pairs(photo.FACES) do
			values["Skybox" .. face] = id
		end
		values.SkyboxOrientation = photo.TURN
		out[sky] = values
		local terrain = Workspace:FindFirstChildOfClass("Terrain")
		local clouds = terrain and terrain:FindFirstChildOfClass("Clouds")
		if clouds then
			out[clouds] = { Enabled = false }
		end
	end
	return out
end

local function setAll(phase: string)
	local all = targets(phase)
	-- 前の時間帯だけが変えていた値（夕方の空の写真など）は、もとの値にもどす
	for inst, keep in pairs(saved) do
		for name, value in pairs(keep) do
			if not (all[inst] and all[inst][name] ~= nil) then
				(inst :: any)[name] = value
				keep[name] = nil -- もどした値は忘れる（同じものがまた付いたら、はじめから当て直す）
			end
		end
		if next(keep) == nil then
			saved[inst] = nil
		end
	end
	for inst, values in pairs(all) do
		local keep = saved[inst]
		if not keep then
			keep = {}
			saved[inst] = keep
		end
		for name, value in pairs(values) do
			if keep[name] == nil then
				keep[name] = (inst :: any)[name]
			end
			(inst :: any)[name] = value
		end
	end
end

local function restore()
	local base = SkyLight.base(phaseNow())
	for inst, values in pairs(saved) do
		for name, value in pairs(values) do
			if inst == Lighting and PHASED[name] and base and Config.WORLD_CLOCK.ENABLED == true then
				(inst :: any)[name] = base[name]
			else
				(inst :: any)[name] = value
			end
		end
	end
	table.clear(saved)
end

-- 街にいる間にサーバーが時間帯の光を当て直すと、その値がこの画面にも届く。ちがっていたら当て直す
local function drifted(phase: string): boolean
	if not (LIGHT and LIGHT.ENABLED == true) then
		return false
	end
	-- あとから届いた・入れかわった空やもやには、まだ街の値が入っていない
	-- 逆に、空が消えて、もう変えない雲なども、もとにもどす
	local all = targets(phase)
	for inst in pairs(all) do
		if not saved[inst] then
			return true
		end
	end
	for inst, keep in pairs(saved) do
		for name in pairs(keep) do
			if not (all[inst] and all[inst][name] ~= nil) then
				return true
			end
		end
	end
	-- サーバーが書く 5 つを全部くらべる（別々に届いて、ジムと街の値がまざるのをふせぐ）
	local V = (LIGHT[phase] or LIGHT.day).Lighting
	for name in pairs(PHASED) do
		local now, want = (Lighting :: any)[name], V[name]
		if typeof(want) == "Color3" then
			if math.abs(now.R - want.R) + math.abs(now.G - want.G) + math.abs(now.B - want.B) > 0.01 then
				return true
			end
		elseif want ~= nil and math.abs(now - want) > 0.01 then
			return true
		end
	end
	return false
end

local function apply(key: string)
	if not grade then
		return
	end
	if key == shown then
		if key ~= "off" and drifted(key) then
			setAll(key)
		end
		return
	end
	shown = key
	local G = (key ~= "off") and (LOOK.GRADE[key] or LOOK.GRADE.day) or nil
	TweenService:Create(grade, TweenInfo.new(LOOK.FADE_SECONDS), {
		Saturation = G and G.saturation or 0,
		Contrast = G and G.contrast or 0,
		TintColor = G and G.tint or Color3.new(1, 1, 1),
	}):Play()
	if G then
		setAll(key)
	else
		restore()
	end
end

-- きめポーズの写真の台（PhotoSpot）から呼ぶ。distance = カメラから台までの距離（studs）。nil で切る
function TownLook.setPhoto(distance: number?)
	if not blur then
		return
	end
	local camera = Workspace.CurrentCamera
	local small = not camera or math.min(camera.ViewportSize.X, camera.ViewportSize.Y) < LOOK.PHOTO_BLUR.MIN_SCREEN
	if distance == nil or small then
		blur.Enabled = false
		return
	end
	blur.FocusDistance = distance
	blur.Enabled = true
end

-- 今、街の見え方になっているか（TownAir が使う）
function TownLook.phase(): string?
	return if shown ~= nil and shown ~= "off" then shown else nil
end

-- ぼかしを、とちゅうでもすぐ止める（ジムにもどった・「光の演出：OFF」にした）
local function stopPulse()
	if pulseTween then
		pulseTween:Cancel()
		pulseTween = nil
	end
	if motion and motion.Enabled then
		motion.Enabled = false
		motion.Size = 0
	end
end

-- 大きな場面の一しゅんだけ、画面を弱くぼかしてすぐもどす（動きのブレの代わり。Roblox に動きのブレの機能は無い）。
-- 続けて呼ばれても重ならない（はじめからやり直すだけ・COOLDOWN 秒は出さない＝ちらつかない）
local lastPulse = -math.huge
function TownLook.pulse()
	local b = motion
	local camera = Workspace.CurrentCamera
	if not b or not ClientState.lightFx or not (camera and Arena.inTown(camera.CFrame.Position)) or os.clock() - lastPulse < PULSE.COOLDOWN then
		return
	end
	lastPulse = os.clock()
	if pulseTween then
		pulseTween:Cancel()
	end
	b.Size = PULSE.SIZE
	b.Enabled = true
	local tween = TweenService:Create(b, TweenInfo.new(PULSE.SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = 0 })
	pulseTween = tween
	tween.Completed:Connect(function(playback)
		if playback == Enum.PlaybackState.Completed then
			b.Enabled = false
		end
	end)
	tween:Play()
end

function TownLook.init()
	if not (LOOK and LOOK.ENABLED == true and Config.FUKUOKA_TOWN.ENABLED == true) then
		return
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "TownLookGrade"
	cc.Parent = Lighting
	grade = cc
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "TownLookPhotoBlur"
	dof.Enabled = false
	dof.FarIntensity = LOOK.PHOTO_BLUR.FAR
	dof.NearIntensity = LOOK.PHOTO_BLUR.NEAR
	dof.InFocusRadius = LOOK.PHOTO_BLUR.RADIUS
	dof.Parent = Lighting
	blur = dof
	if PULSE and PULSE.ENABLED == true then
		local b = Instance.new("BlurEffect")
		b.Name = "TownLookPulse"
		b.Size = 0
		b.Enabled = false
		b.Parent = Lighting
		motion = b
		-- 大ドカーンの知らせ（RUSH-BLAST-001・今までの "notice"）が届いた時だけ。新しい通信は足さない
		local blast = Config.SMASH_RUSH and Config.SMASH_RUSH.TEXT and Config.SMASH_RUSH.TEXT.blast
		Remotes.Ui.OnClientEvent:Connect(function(event, data)
			if event == "notice" and blast ~= nil and data == blast then
				TownLook.pulse()
			end
		end)
	end
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		if motion and motion.Enabled then -- ぼかしの間だけ、毎回見る（0.35 秒なので、下の間かくではおそい）
			local eye = Workspace.CurrentCamera
			if not ClientState.lightFx or not (eye and Arena.inTown(eye.CFrame.Position)) then
				stopPulse()
			end
		end
		accumulator += dt
		if accumulator < CHECK then
			return
		end
		accumulator = 0
		local camera = Workspace.CurrentCamera
		local town = camera ~= nil and Arena.inTown(camera.CFrame.Position)
		apply(if town then phaseNow() else "off")
	end)
end

return TownLook
