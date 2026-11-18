-- AST-INT-201: Studio の Model（ReplicatedStorage.Assets.GymLobby・AST-STU-201）を Workspace に複製して置く。見た目だけ。
-- 当たり判定・スポーン・Prompt・KillPlane は StageColliderBuilder が作る（見た目の MeshPart は CanCollide=false）。
-- Config.WORLD_CLUSTER.ENABLED が true のときだけ WorldBuilder から呼ばれる。
--
-- 座標規則（人間の決定 2026-11-18・本物のジムと左右を合わせる）:
--   Unity/CCK (x, y, z) m -> Roblox ORIGIN + (-x, y, z) / METERS_PER_STUD studs。x の符号だけ反転・z は同じ（-Z がジム正面）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local CCK = Config.CCK

local GymLobbyLoader = {}

-- Unity/CCK のメートル座標 -> Roblox の studs 座標
function GymLobbyLoader.toStuds(v)
	return CCK.ORIGIN + Vector3.new(-v.X, v.Y, v.Z) / CCK.METERS_PER_STUD
end

-- Unity/CCK のメートル寸法 -> studs（寸法は符号なし）
function GymLobbyLoader.sizeToStuds(v)
	return v / CCK.METERS_PER_STUD
end

local function mkFloor(parent, name, sizeM, centerM, color, material, variant)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false -- 見た目だけ。歩く面は StageColliderBuilder の Collider_Floor
	p.CanQuery = false
	p.CanTouch = false
	p.Size = GymLobbyLoader.sizeToStuds(sizeM)
	p.CFrame = CFrame.new(GymLobbyLoader.toStuds(centerM))
	p.Color = color
	p.Material = material
	p.MaterialVariant = variant or ""
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- GymLobby の Model（MESH-101/102）には床がないので、48 の床 2 枚をグレイボックスで足す
local function buildFloors(model)
	local folder = Instance.new("Folder")
	folder.Name = "Floors"
	folder.Parent = model
	-- Floor_Gym_Pale_Mat: 中心 (0,-0.06,0.8)・サイズ (22.5,0.12,14.9)
	mkFloor(
		folder,
		"Floor_Gym_Pale_Mat",
		Vector3.new(22.5, 0.12, 14.9),
		Vector3.new(0, -0.06, 0.8),
		Color3.fromRGB(205, 208, 212),
		Enum.Material.Rubber
	)
	-- Floor_Front_Dark_Wood_Lobby: 中心 (0,-0.045,-7.55)・サイズ (22.5,0.10,3.0)
	mkFloor(
		folder,
		"Floor_Front_Dark_Wood_Lobby",
		Vector3.new(22.5, 0.10, 3.0),
		Vector3.new(0, -0.045, -7.55),
		Color3.fromRGB(190, 150, 120),
		Enum.Material.WoodPlanks,
		"GymWoodLobby"
	)
end

-- parent: SmashWorld。戻り値: 置いた GymLobby の Model（無ければ nil）
function GymLobbyLoader.load(parent)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local template = assets and assets:FindFirstChild("GymLobby")
	if not template then
		warn("[GymLobbyLoader] ReplicatedStorage.Assets.GymLobby がない（AST-STU-201。assets/studio/build_gymlobby.luau を Studio で実行）")
		return nil
	end
	local model = template:Clone()
	model.Name = "GymLobby"
	-- テンプレートの Pivot は CCK 部屋原点。Roblox 側の原点（Config.CCK.ORIGIN）へ置く
	model:PivotTo(CFrame.new(CCK.ORIGIN))
	buildFloors(model)
	model.Parent = parent
	return model
end

return GymLobbyLoader
