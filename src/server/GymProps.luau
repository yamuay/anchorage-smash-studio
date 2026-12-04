-- GYM-004: 設備のプロップ（ReplicatedStorage.Assets.GymProps・Blender で作った FBX から Studio で組み立てたもの）を、
-- 図面の座標（GymPlan.PROPS）に複製して置く。見た目が主。当たりは箱形のメッシュだけ（リングの台座・柱・カウンター・ロッカー等）。
-- 座標: Roblox 位置 = ORIGIN + GymPlan.planVector(X, 高さ, Y)（GYM-101: 水平は √2 倍）。各プロップの Pivot は底の中心で、局所の x=東・z=南（鏡像なし）。
-- プロップ自体は人の大きさのまま。scaleXZ = true のもの（リング）だけ水平に PLAN_SCALE 倍する。
-- Config.GYM_PLAN.ENABLED が true のとき WorldBuilder が GymShell のあとに呼ぶ。GymProps が無ければ warn だけして何もしない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GymPlan = require(Shared.GymPlan)

local MPS = GymPlan.METERS_PER_STUD

local GymProps = {}

local STRETCH_MIN_STUDS = 1 / MPS -- 水平に 1m より長い辺だけ伸ばす（マット・台座・ロープの長さ）。ポストの太さ・ロープの太さ・コーナーパッドはそのまま

-- GYM-101: モデルを Pivot を中心に水平だけ s 倍する。各パーツの水平の位置を s 倍し、水平で長い辺（STRETCH_MIN_STUDS 超）の大きさを s 倍。
-- 高さ方向（位置・大きさ）は変えない。パーツの局所の軸が水平かどうかは、Pivot から見た向きで判定する（リングのパーツはすべて軸に平行）
local function stretchXZ(model, s)
	local pivot = model:GetPivot()
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			local rel = pivot:ToObjectSpace(d.CFrame)
			local p = rel.Position
			local size = d.Size
			local axes = { rel.RightVector, rel.UpVector, -rel.LookVector }
			local comps = { size.X, size.Y, size.Z }
			for i = 1, 3 do
				if math.abs(axes[i].Y) < 0.01 and comps[i] > STRETCH_MIN_STUDS then
					comps[i] *= s
				end
			end
			d.Size = Vector3.new(comps[1], comps[2], comps[3])
			d.CFrame = pivot * (CFrame.new(p.X * s, p.Y, p.Z * s) * rel.Rotation)
		end
	end
end

-- GYM-102: パーツ名で材質を上書き（GymPlan.PROP_MATERIALS。最初に一致したもの）。色はテンプレートのまま
local function applyMaterial(part)
	-- GYM-REAL-001: 実物らしいメッシュと質感（assets/studio/build_gym_kit.luau）の部品は、見本の見た目のまま（上書きしない）
	if part:GetAttribute("KeepLook") == true then
		return
	end
	for _, rule in ipairs(GymPlan.PROP_MATERIALS) do
		if string.find(part.Name, rule.pattern) then
			-- 見た目だけ変える。すべり・はね方はテンプレートのまま（リングのマットの上のふっとびを変えない・Codex GYM-101 A1）
			local physics = part.CustomPhysicalProperties or PhysicalProperties.new(part.Material)
			part.Material = rule.material
			part.MaterialVariant = rule.variant or ""
			part.CustomPhysicalProperties = physics
			-- GYM-105: 画像の色で、上書きの色が見えない部品は、置いた物からだけ画像を外す（テンプレートはそのまま）
			if rule.dropSurface then
				local surface = part:FindFirstChildOfClass("SurfaceAppearance")
				if surface then
					surface:Destroy()
				end
			end
			-- GYM-104: 色・つや・すけ具合の上書き（見た目だけ）
			if rule.color then
				part.Color = Color3.fromRGB(rule.color[1], rule.color[2], rule.color[3])
			end
			if rule.reflectance then
				part.Reflectance = rule.reflectance
			end
			if rule.transparency then
				part.Transparency = rule.transparency
			end
			return
		end
	end
end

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
			local pos = origin + GymPlan.planVector(pl.x, pl.h or 0, pl.y)
			if pl.around then
				-- 等倍の設備（フレーム）に付くもの: 中心だけ倍率をかけ、中心からの間隔は図面どおり（倍率なし）
				pos = origin + GymPlan.planVector(pl.around[1], pl.h or 0, pl.around[2]) + Vector3.new(pl.x - pl.around[1], 0, pl.y - pl.around[2]) / MPS
			end
			-- GYM-REAL-001: 図面の大きさで作り直した見本（属性 FinalSize = true）は伸ばさない
			if pl.scaleXZ and template:GetAttribute("FinalSize") ~= true then
				stretchXZ(clone, pl.scaleXZ == true and GymPlan.PLAN_SCALE or pl.scaleXZ) -- テンプレートの Pivot（底の中心）のまま伸ばしてから置く
			end
			-- 上から見て東向きの軸が南へ回る向きを正にする。Roblox の Angles(0, r, 0) は東向きを北へ回すので符号を逆にする
			clone:PivotTo(CFrame.new(pos) * CFrame.Angles(0, -math.rad(pl.yaw or 0), 0))
			for _, d in ipairs(clone:GetDescendants()) do
				if d:IsA("BasePart") then
					applyMaterial(d)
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
