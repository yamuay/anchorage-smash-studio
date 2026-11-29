--!strict
-- TOWN-009: 街のくり返し部品（街路樹・自販機・自転車・バス停・ガードレール・マンホール）を置く。ほとんど見た目だけ。
-- Config.FUKUOKA_TOWN.PROPS.SOLID に当たる部品（歩道の自販機・バス停・木の幹）だけぶつかる（当たりの形は Box）。
-- 置く場所は src/shared/TownPropsLayout.json（assets/blender/gen_props.py が書く・地区ごとに [種類, x, z, 向き（度）, 大きさ, 高さ（無ければ 0）]）、
-- 形は ReplicatedStorage.Assets.TownProps（assets/studio/build_town_props.luau が Studio で組み立てる・種類ごとの Model・基準点 = 足もとのまん中）。
-- 決まり（docs/proposals/TOWN_DIORAMA_2026-11-26.md §3）: 種類 24 まで（オーナー 2026-11-27 に 16 → 24）・置く数 800 まで・置いた三角形の合計 60,000 まで（gen_props.py が確かめる）。
-- 置き場所: 街の見た目（FukuokaTown.Visual）の中の Props。木の葉（Season_Maple_*）は、WorldClockService が季節の色をかける。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Layout = require(Shared:WaitForChild("TownPropsLayout")) :: any

local TownProps = {}

-- 部品の足もとの高さ（歩道の上 = 0.14・車道の上 = 0.065。Blender の build_streets と同じ）。部品の形は高さ 0 を足もとに作ってある
local BASE_Y = 0.0

-- visual: FukuokaTown.Visual（Folder）・ox, oz: 街の基準点（Roblox の座標）。戻り値: 置いた数
function TownProps.build(visual: Instance, ox: number, oz: number): number
	local P = Config.FUKUOKA_TOWN.PROPS
	if not (P and P.ENABLED == true) then
		return 0
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local templates = assets and assets:FindFirstChild("TownProps")
	if not templates then
		warn("[TownProps] ReplicatedStorage.Assets.TownProps がない（assets/studio/build_town_props.luau を Studio で実行）")
		return 0
	end
	local folder = Instance.new("Folder")
	folder.Name = "Props"
	local count, missing = 0, {}
	local max = P.MAX or 800
	for _, area in ipairs(P.AREAS or {}) do
		local rows = Layout[area]
		if type(rows) == "table" then
			for _, row in ipairs(rows) do
				if count >= max then
					break
				end
				local kind, x, z, yaw, s, y = row[1], row[2], row[3], row[4] or 0, row[5] or 1, row[6] or BASE_Y
				local template = templates:FindFirstChild(kind)
				if not template then
					missing[kind] = true
				else
					local clone = (template :: Model):Clone()
					if s ~= 1 then
						clone:ScaleTo(s)
					end
					-- 街の座標 (x, z) → Roblox (ox + x, y, oz - z)。向きは gen_props.py の yaw_facing（Roblox の Angles(0, yaw, 0) と同じ向き）
					clone:PivotTo(CFrame.new(ox + x, y, oz - z) * CFrame.Angles(0, math.rad(yaw), 0))
					for _, d in ipairs(clone:GetDescendants()) do
						if d:IsA("BasePart") then
							local solid = false
							for _, pattern in ipairs(P.SOLID or {}) do
								if string.find(d.Name, pattern) then
									solid = true
									break
								end
							end
							d.Anchored = true
							d.CanCollide = solid
							d.CanQuery = solid
							d.CanTouch = false
						end
					end
					clone.Parent = folder
					count += 1
				end
			end
		end
	end
	for kind in pairs(missing) do
		warn("[TownProps] 形がない: " .. tostring(kind))
	end
	folder:SetAttribute("PropCount", count)
	folder.Parent = visual
	return count
end

return TownProps
