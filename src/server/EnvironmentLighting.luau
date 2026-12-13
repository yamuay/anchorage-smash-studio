-- P0 環境アート: Lighting と Atmosphere を明るい室内ジム向けにそろえる（見た目だけ。ゲーム状態には触らない）。
-- 数値は Config.LIGHTING。WorldBuilder.build の先頭から 1 回呼ぶ。
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local L = Config.LIGHTING

local EnvironmentLighting = {}

function EnvironmentLighting.apply()
	-- Studio Play では LightingStyle 書き込みが拒否されることがある（PluginOrOpenCloud 不足）。他プロパティは続行する。
	local style = Enum.LightingStyle[L.STYLE]
	if style then
		pcall(function()
			Lighting.LightingStyle = style
		end)
	end
	Lighting.EnvironmentDiffuseScale = L.ENV_DIFFUSE_SCALE
	Lighting.EnvironmentSpecularScale = L.ENV_SPECULAR_SCALE
	Lighting.ClockTime = L.CLOCK_TIME
	Lighting.Brightness = L.BRIGHTNESS
	Lighting.Ambient = L.AMBIENT
	Lighting.OutdoorAmbient = L.OUTDOOR_AMBIENT

	-- Baseplate には Atmosphere が最初から入っている。重ねず、あるものを使う（1 つだけ）
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		atmosphere = Instance.new("Atmosphere")
		atmosphere.Parent = Lighting
	end
	atmosphere.Density = L.ATMOSPHERE_DENSITY
	atmosphere.Offset = L.ATMOSPHERE_OFFSET or 0
	atmosphere.Color = L.ATMOSPHERE_COLOR
	atmosphere.Decay = L.ATMOSPHERE_DECAY
	atmosphere.Glare = L.ATMOSPHERE_GLARE
	atmosphere.Haze = L.ATMOSPHERE_HAZE
	-- TOWN-REAL1X-001: 実寸（S 倍）の街では、もやをうすく（遠くが S 倍遠いので）
	local town = Config.FUKUOKA_TOWN
	local real = town and town.ENABLED == true and town.REAL1X
	if real and real.ENABLED == true and real.ATMOSPHERE then
		atmosphere.Density = real.ATMOSPHERE.DENSITY or atmosphere.Density
		atmosphere.Haze = real.ATMOSPHERE.HAZE or atmosphere.Haze
	end

	-- GYM-102: 影のやわらかさ・露出・色補正・ブルーム（1 つずつ。あれば使う）
	Lighting.ShadowSoftness = L.SHADOW_SOFTNESS
	Lighting.ExposureCompensation = L.EXPOSURE
	-- place に最初からある効果（Baseplate の Bloom など）を使い、重ねない（同じ種類は 1 つだけ）
	local function effect(className, name)
		local e = Lighting:FindFirstChildOfClass(className)
		if not e then
			e = Instance.new(className)
			e.Name = name
			e.Parent = Lighting
		end
		return e
	end
	local cc = effect("ColorCorrectionEffect", "GymColorCorrection")
	cc.Brightness = L.COLOR_CORRECTION.BRIGHTNESS
	cc.Contrast = L.COLOR_CORRECTION.CONTRAST
	cc.Saturation = L.COLOR_CORRECTION.SATURATION
	cc.TintColor = L.COLOR_CORRECTION.TINT
	-- LOOK-REAL-001: place にある太陽の光の筋を使う（無ければ作らない・重さを増やさない）
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays and L.SUN_RAYS then
		rays.Intensity = L.SUN_RAYS.INTENSITY
		rays.Spread = L.SUN_RAYS.SPREAD
	end
	local bloom = effect("BloomEffect", "GymBloom")
	bloom.Intensity = L.BLOOM.INTENSITY
	bloom.Size = L.BLOOM.SIZE
	bloom.Threshold = L.BLOOM.THRESHOLD

	-- TOWN-005: 空の雲（街の外の景色）。Terrain の下に 1 つだけ（あれば使う）
	local C = L.CLOUDS
	local terrain = game:GetService("Workspace"):FindFirstChildOfClass("Terrain")
	if C and C.ENABLED and terrain then
		local clouds = terrain:FindFirstChildOfClass("Clouds")
		if not clouds then
			clouds = Instance.new("Clouds")
			clouds.Name = "TownClouds"
			clouds.Parent = terrain
		end
		clouds.Cover = C.COVER
		clouds.Density = C.DENSITY
		clouds.Color = C.COLOR
	end
end

return EnvironmentLighting
