-- GYM-004: 設備のプロップ（ReplicatedStorage.Assets.GymProps・Blender で作った FBX から Studio で組み立てたもの）を、
-- 図面の座標（GymPlan.PROPS）に複製して置く。見た目が主。当たりは箱形のメッシュだけ（リングの台座・柱・カウンター・ロッカー等）。
-- 座標: Roblox 位置 = ORIGIN + (X, 高さ, Y) / 0.28。各プロップの Pivot は底の中心で、局所の x=東・z=南（鏡像なし）。
-- Config.GYM_PLAN.ENABLED が true のとき WorldBuilder が GymShell のあとに呼ぶ。GymProps が無ければ warn だけして何もしない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GymPlan = require(Shared.GymPlan)

local MPS = GymPlan.METERS_PER_STUD

local GymProps = {}

local function matches(name, patterns)
	for _, pattern in ipairs(patterns) do
		if string.find(name, pattern) then
			return true
		end
	end
	return false
end

-- parent: SmashWorld。戻り値: GymProps の Folder（テンプレートが無ければ nil）
function GymProps.build(parent)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local templates = assets and assets:FindFirstChild("GymProps")
	if not templates then
		warn("[GymProps] ReplicatedStorage.Assets.GymProps がない（assets/studio/build_gym_props.luau を Studio で実行）")
		return nil
	end
	local origin = Config.GYM_PLAN.ORIGIN
	local folder = Instance.new("Folder")
	folder.Name = "GymProps"
	local missing = {}
	for i, pl in ipairs(GymPlan.PROPS) do
		local template = templates:FindFirstChild(pl.prop)
		if not template then
			missing[pl.prop] = true
		else
			local clone = template:Clone()
			clone.Name = ("%s_%02d"):format(pl.prop, i)
			local pos = origin + Vector3.new(pl.x, pl.h or 0, pl.y) / MPS
			-- 上から見て東向きの軸が南へ回る向きを正にする。Roblox の Angles(0, r, 0) は東向きを北へ回すので符号を逆にする
			clone:PivotTo(CFrame.new(pos) * CFrame.Angles(0, -math.rad(pl.yaw or 0), 0))
			for _, d in ipairs(clone:GetDescendants()) do
				if d:IsA("BasePart") then
					local solid = matches(d.Name, GymPlan.ALWAYS_SOLID_PARTS) or (pl.solid == true and matches(d.Name, GymPlan.SOLID_PARTS))
					d.CanCollide = solid
					d.CanQuery = solid
				end
			end
			clone.Parent = folder
		end
	end
	for name in pairs(missing) do
		warn("[GymProps] テンプレートに " .. name .. " がない")
	end
	folder.Parent = parent
	return folder
end

return GymProps
