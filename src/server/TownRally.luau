-- P2-RALLY-001: 百道の浜のラリーのコート（見た目だけ。ぶつからない・レイにも当てない）。
-- 座標は街の座標（TownKit）。FukuokaTown.build が、写真の場所のあとに呼ぶ。
-- コートのまん中（Roblox の位置）を Workspace の属性 RallyCenter に書く（RallyService とクライアントが読む）
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local R = Config.SMASH.RALLY
local Town13Play = require(script.Parent.Town13Play)

local TownRally = {}

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

function TownRally.build(K, parent)
	if not R or R.ENABLED ~= true then
		Workspace:SetAttribute("RallyCenter", nil)
		return nil
	end
	local deco = { keep = true, collide = false } -- メッシュの街でも見える・ぶつからない
	local s = R.SPOT
	if Town13Play.enabled() then -- TOWN-039: 新しい街では、浜といっしょに Town13Play.BEACH_MOVE だけずらす
		s = { x = s.x + Town13Play.BEACH_MOVE.x, z = s.z + Town13Play.BEACH_MOVE.z }
	end
	local d = R.COURT_RADIUS * 2
	-- 砂の上の輪（外の色の輪・内の砂の色で、ふちだけ見える）
	K.cyl(parent, "Rally_Ring", s.x, s.z, 0.02, 0.08, d, rgb(R.COLOR), deco)
	K.cyl(parent, "Rally_Inner", s.x, s.z, 0.02, 0.1, d - 0.6, Color3.fromRGB(236, 216, 168), deco)
	local center = K.w(s.x, 0.1, s.z)
	-- 小さな看板（遊び方を 1 行。地面に立つ板・ぶつからない）
	local sign = Instance.new("Part")
	sign.Name = "Rally_Sign"
	sign.Anchored = true
	sign.CanCollide = false
	sign.CanQuery = false
	sign.CanTouch = false
	sign.Size = Vector3.new(5, 1.4, 0.2)
	sign.Color = Color3.fromRGB(250, 248, 240)
	sign.Material = Enum.Material.SmoothPlastic
	sign.CFrame = CFrame.new(center + Vector3.new(0, 2.2, R.COURT_RADIUS + 0.8)) * CFrame.Angles(0, math.pi, 0)
	sign.Parent = parent
	-- FIX-NATURAL-001: 板の下に柱を 2 本（前は柱がなく、板が砂の上の宙に浮いていた）。浜は海へ下がる坂なので、柱は砂の中まで長めにのばす
	for _, side in ipairs({ -1, 1 }) do
		local post = Instance.new("Part")
		post.Name = "Rally_SignPost"
		post.Anchored = true
		post.CanCollide = false
		post.CanQuery = false
		post.CanTouch = false
		post.Size = Vector3.new(0.18, 3.6, 0.18)
		post.Color = Color3.fromRGB(150, 110, 76)
		post.Material = Enum.Material.Wood
		-- 板の下のふち（中心の高さ - 0.7）から下へ 3.6
		post.CFrame = sign.CFrame * CFrame.new(side * 2.1, -0.7 - 1.8, 0.15)
		post.Parent = parent
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(500, 140)
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = R.TEXT.sign
	label.TextColor3 = Color3.fromRGB(40, 60, 90)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = gui
	Workspace:SetAttribute("RallyCenter", center)
	return center
end

return TownRally
