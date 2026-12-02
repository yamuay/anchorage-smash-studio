-- P2-WAVE-001: 百道の浜の波の場所（見た目と押す動きはクライアントの TownWaves。サーバーは場所を決めて、看板を置くだけ）。
-- 座標は街の座標（TownKit）。FukuokaTown.build が、ラリーのコートのあとに呼ぶ。
-- Workspace の属性: WaveZone（CFrame・まん中・陸のほうを向く）・WaveSize（Vector3・X が浜の横はば・Z が海から陸までの長さ）
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local W = Config.FUKUOKA_TOWN.WAVES
local Town13Play = require(script.Parent.Town13Play)

local TownWaves = {}

function TownWaves.build(K, parent)
	if not W or W.ENABLED ~= true then
		Workspace:SetAttribute("WaveZone", nil)
		Workspace:SetAttribute("WaveSize", nil)
		return
	end
	local z = W.ZONE
	if Town13Play.enabled() then -- TOWN-039: 新しい街では、浜といっしょに Town13Play.BEACH_MOVE だけずらす
		local m = Town13Play.BEACH_MOVE
		z = { x1 = z.x1 + m.x, x2 = z.x2 + m.x, z1 = z.z1 + m.z, z2 = z.z2 + m.z }
	end
	local sea = K.w((z.x1 + z.x2) / 2, 0.1, z.z1)
	local land = K.w((z.x1 + z.x2) / 2, 0.1, z.z2)
	local center = (sea + land) / 2
	local zone = CFrame.lookAt(center, land)
	Workspace:SetAttribute("WaveZone", zone)
	Workspace:SetAttribute("WaveSize", Vector3.new(math.abs(z.x2 - z.x1), 0, (land - sea).Magnitude))
	-- 陸のはしに小さな看板（ぶつからない・レイにも当てない）
	local sign = Instance.new("Part")
	sign.Name = "Wave_Sign"
	sign.Anchored = true
	sign.CanCollide = false
	sign.CanQuery = false
	sign.CanTouch = false
	sign.Size = Vector3.new(5, 1.4, 0.2)
	sign.Color = Color3.fromRGB(250, 248, 240)
	sign.Material = Enum.Material.SmoothPlastic
	sign.CFrame = CFrame.lookAt(land + Vector3.new(0, 2.2, 0) + zone.LookVector * 1.5, land + Vector3.new(0, 2.2, 0)) -- 海のほうを向く（浜にいる子から読める）
	sign.Parent = parent
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(500, 140)
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = W.TEXT.sign
	label.TextColor3 = Color3.fromRGB(40, 60, 90)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = gui
end

return TownWaves
