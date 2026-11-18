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
	atmosphere.Offset = 0
	atmosphere.Color = L.ATMOSPHERE_COLOR
	atmosphere.Decay = L.ATMOSPHERE_DECAY
	atmosphere.Glare = L.ATMOSPHERE_GLARE
	atmosphere.Haze = L.ATMOSPHERE_HAZE
end

return EnvironmentLighting
