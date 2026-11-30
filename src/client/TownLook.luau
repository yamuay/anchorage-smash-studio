-- TOWN-017: 街の「本物の模型」の見え方（docs/harness/MINIATURE_PROMPT.md）。クライアントだけ・見た目だけ（当たり・強さ・カメラの位置・通信・保存なし）。
--   ・カメラが街にあるときだけ、色を模型の塗料のように少し落ちつかせ、影のふちをやわらかく、つや（空の写りこみ）をひかえめにする。
--     ジムの中では前と同じ（ジムの光は変えない）。朝・昼・夕・夜の光（WorldClockService）の上に重ねるだけ
--   ・遠くをぼかす（被写界深度）のは、きめポーズの写真の台に立っているときだけ。戦う画面には入れない。小さい画面（スマホ）にも入れない
-- 数値は Config.FUKUOKA_TOWN.LOOK。ENABLED = false で前と同じ。
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Arena = require(Shared.Arena)

local LOOK = Config.FUKUOKA_TOWN.LOOK

local TownLook = {}

local CHECK = 0.25 -- カメラが街にあるかを見る間かく（秒）
local grade: ColorCorrectionEffect? = nil
local blur: DepthOfFieldEffect? = nil
local shown: string? = nil -- 今の見え方（"off" か時間帯の名前）
local saved: { softness: number, specular: number }? = nil -- 街に入る前の値（もどすため）

local function apply(key: string)
	if not grade or key == shown then
		return
	end
	shown = key
	local G = (key ~= "off") and (LOOK.GRADE[key] or LOOK.GRADE.day) or nil
	TweenService:Create(grade, TweenInfo.new(LOOK.FADE_SECONDS), {
		Saturation = G and G.saturation or 0,
		Contrast = G and G.contrast or 0,
		TintColor = G and G.tint or Color3.new(1, 1, 1),
	}):Play()
	if G and not saved then
		saved = { softness = Lighting.ShadowSoftness, specular = Lighting.EnvironmentSpecularScale }
		Lighting.ShadowSoftness = LOOK.SHADOW_SOFTNESS
		Lighting.EnvironmentSpecularScale = LOOK.ENV_SPECULAR_SCALE
	elseif not G and saved then
		Lighting.ShadowSoftness = saved.softness
		Lighting.EnvironmentSpecularScale = saved.specular
		saved = nil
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
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < CHECK then
			return
		end
		accumulator = 0
		local camera = Workspace.CurrentCamera
		if camera and Arena.inTown(camera.CFrame.Position) then
			local phase = ReplicatedStorage:GetAttribute("WorldPhase")
			apply(if type(phase) == "string" then phase else "day")
		else
			apply("off")
		end
	end)
end

return TownLook
