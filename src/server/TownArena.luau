-- TOWN-002: 福岡の街並みのリング（大濠の池に浮かぶリング）。ジムのリングと同じ試合のしくみ（モンコン・3 分・ストック 3・ダメージ）で戦える。
-- 凍結値（SPEC §8-SMASH）は変えない。リングの見た目はジムのリング（ReplicatedStorage.Assets.GymProps.ring）をそのまま複製する。
-- リングの外は池の水。ふっとばされて池に落ちたらリングアウト（判定はジムと同じ SmashCombatService の matBounds）。
-- 試合は同時に 1 つだけ。どちらのリングで試合をするかは FightReadyService が決める（Arena.register で登録しておく）。
-- 座標は街の座標（TownKit: x = 扉を出て右・z = 扉から前）。FukuokaTown.build から呼ぶ。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GymPlan = require(Shared.GymPlan)
local Arena = require(Shared.Arena)
local GymProps = require(script.Parent.GymProps)
local GymArena = require(script.Parent.GymArena)
local TownKit = require(script.Parent.TownKit)

local rgb = TownKit.rgb

local TownArena = {}

local function matches(name, patterns)
	for _, pattern in ipairs(patterns) do
		if string.find(name, pattern) then
			return true
		end
	end
	return false
end

-- K: TownKit.new(...)・parent: 街の Model の中の Folder・text: Config.FUKUOKA_TOWN.TEXT。戻り値: リングの Model（作れなかったら nil）
function TownArena.build(K, parent, text)
	local R = Config.FUKUOKA_TOWN.RING
	if not (R and R.ENABLED) then
		return nil
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local templates = assets and assets:FindFirstChild("GymProps")
	local template = templates and templates:FindFirstChild("ring")
	if not template then
		warn("[TownArena] ReplicatedStorage.Assets.GymProps.ring が無いので、街のリングは作らない")
		return nil
	end
	local cx, cz = R.CENTER[1], R.CENTER[2]
	local half = R.HALF -- リングの台の半分の幅（studs）。台そのものは 22.7 studs 角

	-- 池に浮かぶ台（リングの真下だけ。ふちから外へ落ちると水の中）
	local wood = rgb(150, 112, 78)
	K.box(parent, "TownRing_Pontoon", cx - half, cx + half, -2.2, 0, cz - half, cz + half, wood, { mat = Enum.Material.WoodPlanks, keep = true })
	-- 岸（池の東の散歩道）からリングへの橋と、リングにのぼる段
	local deck = rgb(204, 192, 170)
	local x0 = cx + half
	K.box(parent, "TownRing_Walkway", x0, R.SHORE_X, -0.4, 0, cz - 2, cz + 2, deck, { mat = Enum.Material.WoodPlanks, keep = true })
	-- 段はリングの台のふち（中心から 11.37）の下まで入れる（すき間に足が落ちない）。段 0.9 → 台の上 1.68
	K.box(parent, "TownRing_Step", cx + 11.2, x0 + 1.4, 0, 0.9, cz - 2, cz + 2, deck, { mat = Enum.Material.WoodPlanks, keep = true })
	for _, side in ipairs({ -2, 2 }) do
		K.box(parent, "TownRing_Rail", x0, R.SHORE_X, 0.9, 1.2, cz + side - 0.15, cz + side + 0.15, rgb(214, 62, 52), { collide = false, keep = true })
	end

	-- リング（ジムのリングの複製）。Pivot は台の底の中心
	local ring = template:Clone()
	ring.Name = "TownRing"
	ring:PivotTo(CFrame.new(K.w(cx, 0, cz)))
	local mat
	for _, d in ipairs(ring:GetDescendants()) do
		if d:IsA("BasePart") then
			GymProps.applyMaterial(d)
			local solid = matches(d.Name, GymPlan.ALWAYS_SOLID_PARTS)
			d.CanCollide = solid
			d.CanQuery = solid
			d.CanTouch = false
			d.Anchored = true
			if d.Name == "Ring_Mat" then
				mat = d
			end
		end
	end
	ring.Parent = parent
	if not mat then
		warn("[TownArena] リングに Ring_Mat が無いので、街のリングでは試合をしない")
		return ring
	end
	mat:SetAttribute("FightFloor", true) -- ここから外れたらリングアウト（P1-SMASH-002 と同じ）
	mat:SetAttribute("ArenaId", "town")

	-- モンコン台と観戦席（ジムと同じ見た目）。どちらも池の東の散歩道の上
	GymArena.buildStandAt(parent, K.w(R.STAND[1], 0, R.STAND[2]))
	GymArena.buildSpectatorSeatAt(parent, K.w(R.SPECTATOR[1], 0, R.SPECTATOR[2]))
	K.signPost(parent, "Sign_TownRing", R.SIGN[1], R.SIGN[2], 12, 1.8, 6, text.ring, { yaw = 90, fg = rgb(190, 60, 50) })

	Arena.register({
		id = "town",
		center = K.w(cx, 0, cz),
		floor = mat,
		spectator = K.w(R.SPECTATOR[1], 0, R.SPECTATOR[2]),
		exit = K.w(R.EXIT[1], 0, R.EXIT[2]),
	})
	return ring
end

return TownArena
