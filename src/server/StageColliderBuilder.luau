-- AST-INT-201: GymLobby（見た目）に合わせた当たり判定・スポーン・Prompt・KillPlane だけを作る。
-- 見た目の MeshPart は CanCollide=false なので、歩く面・壁・リング・足場はここで見えない Part を作る（A6: 分離）。
-- ゲームロジック（ヒット判定・リングアウト・Ready）は P1-SMASH-* の担当で、ここには書かない。
-- Config.WORLD_CLUSTER.ENABLED が true のときだけ WorldBuilder から呼ばれる。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GymLobbyLoader = require(script.Parent.GymLobbyLoader)

local K = Config.WORLD_CLUSTER
local CCK = Config.CCK
local toStuds, sizeToStuds = GymLobbyLoader.toStuds, GymLobbyLoader.sizeToStuds

local StageColliderBuilder = {}

local WALL_THICKNESS = 2 -- studs（すり抜け防止）
local WALL_HEIGHT = 14 -- studs（約 4m。ジャンプで越えない高さ）

local function collider(parent, name, size, cf)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = true
	p.CanQuery = true
	p.CanTouch = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- 見た目の MeshPart と同じ箱の当たりを作る（寸法・位置はモデルから読む。二重管理しない）
local function colliderFromVisual(parent, visual, name)
	return collider(parent, name, visual.Size, visual.CFrame)
end

local function findPart(model, name)
	local p = model:FindFirstChild(name, true)
	if not p then
		warn("[StageColliderBuilder] GymLobby に " .. name .. " がない")
	end
	return p
end

-- 部屋の壁（モデルの壁の内側の面に合わせる。右側のガラス壁は未モデリング＝見た目なしの当たりだけ）
local function buildWalls(folder)
	local hx, hz = K.ROOM_INNER_HALF_M.X, K.ROOM_INNER_HALF_M.Z
	local center = toStuds(Vector3.new(0, 0, 0))
	local sx, sz = hx / CCK.METERS_PER_STUD, hz / CCK.METERS_PER_STUD
	local y = WALL_HEIGHT / 2
	collider(folder, "Collider_WallW", Vector3.new(WALL_THICKNESS, WALL_HEIGHT, sz * 2 + WALL_THICKNESS * 2), CFrame.new(center.X + sx + WALL_THICKNESS / 2, y, center.Z))
	collider(folder, "Collider_WallE", Vector3.new(WALL_THICKNESS, WALL_HEIGHT, sz * 2 + WALL_THICKNESS * 2), CFrame.new(center.X - sx - WALL_THICKNESS / 2, y, center.Z))
	collider(folder, "Collider_WallFront", Vector3.new(sx * 2 + WALL_THICKNESS * 2, WALL_HEIGHT, WALL_THICKNESS), CFrame.new(center.X, y, center.Z - sz - WALL_THICKNESS / 2))
	collider(folder, "Collider_WallBack", Vector3.new(sx * 2 + WALL_THICKNESS * 2, WALL_HEIGHT, WALL_THICKNESS), CFrame.new(center.X, y, center.Z + sz + WALL_THICKNESS / 2))
	-- 床: 部屋全体を 1 枚で（床の見た目 2 枚の隙間・奥壁の下に落ちないように）。上面 y = ORIGIN.Y
	collider(folder, "Collider_Floor", Vector3.new(sx * 2 + WALL_THICKNESS * 2, 2, sz * 2 + WALL_THICKNESS * 2), CFrame.new(center.X, center.Y - 1, center.Z))
end

-- リング: 台座・エプロン・対戦床・足場（モデルのパーツと同じ箱）。対戦床にはリングアウト判定用の印を付ける
local function buildRing(folder, gym)
	local pairsList = {
		{ "Ring_Raised_Black_Platform", "Collider_RingPlatform" },
		{ "Ring_Dark_Apron", "Collider_RingApron" },
		{ "Ring_Top_Real_Sponsor_Mat_Texture", "Collider_FightFloor" },
	}
	for _, pair in ipairs(pairsList) do
		local visual = findPart(gym, pair[1])
		if visual then
			local c = colliderFromVisual(folder, visual, pair[2])
			if pair[2] == "Collider_FightFloor" then
				c:SetAttribute("FightFloor", true) -- P1-SMASH-002: ここから外れたらリングアウト
				-- A1: 対戦床の一辺が Config の 5.25m（studs 換算）から 5% 以上ずれていたら警告
				local expected = K.RING_FIGHT_SIZE_M / CCK.METERS_PER_STUD
				if math.abs(c.Size.X - expected) / expected > 0.05 then
					warn(("[StageColliderBuilder] 対戦床 %.2f studs が期待 %.2f からずれている"):format(c.Size.X, expected))
				end
			end
		end
	end
	local pillarsFolder = gym:FindFirstChild("Pillars")
	if pillarsFolder then
		for _, v in ipairs(pillarsFolder:GetChildren()) do
			if v:IsA("BasePart") then
				colliderFromVisual(folder, v, "Collider_" .. v.Name):SetAttribute("Pillar", true)
			end
		end
	end
end

local function buildSpawn(root)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "ClusterSpawn"
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Transparency = 1
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.Neutral = true
	spawn.Duration = 0
	-- 旧ロビーを作らないとき（WorldBuilder が Workspace の属性 LegacyLobbyActive=false にする）は、常にジムの入口に出る。
	-- 旧ロビーも作るとき（LEGACY_LOBBY=true）は SPAWN_IN_CLUSTER=true のときだけジムの入口に出て、旧ロビーのスポーン（LobbySpawn）を止める
	local legacyActive = Workspace:GetAttribute("LegacyLobbyActive") ~= false
	local here = (not legacyActive) or K.SPAWN_IN_CLUSTER == true
	spawn.Enabled = here
	if here then
		local oldSpawn = root:FindFirstChild("LobbySpawn")
		if oldSpawn and oldSpawn:IsA("SpawnLocation") then
			oldSpawn.Enabled = false
		end
	end
	local pos = toStuds(K.SPAWN_M)
	-- Unity の Yaw 0° は +Z を向く。Roblox の SpawnLocation は -Z が前なので 180° 回す
	spawn.CFrame = CFrame.new(pos.X, pos.Y + 0.5, pos.Z) * CFrame.Angles(0, math.pi, 0)
	spawn.Parent = root
	return spawn
end

-- KillPlane: 落下 KO の高さ（Cluster y=-6m）。見えない・当たらない Part に印だけ付ける。判定ロジックは P1-SMASH-002
local function buildKillPlane(root)
	local p = Instance.new("Part")
	p.Name = "KillPlane"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = true
	p.Transparency = 1
	p.Size = Vector3.new(600, 1, 600)
	local center = toStuds(Vector3.new(0, K.KILL_PLANE_Y_M, 0))
	p.CFrame = CFrame.new(center.X, center.Y, center.Z)
	p:SetAttribute("KillPlane", true)
	p.Parent = root
	return p
end

-- モンコン台: リングサイドに置く灰色の台と Prompt の位置だけ。動作は P1-SMASH-001 なので Enabled=false の仮置き
local function buildMongkhonStand(root)
	local stand = Instance.new("Part")
	stand.Name = "MongkhonStand"
	stand.Anchored = true
	stand.Size = Vector3.new(3, 4, 3)
	stand.Color = Color3.fromRGB(150, 155, 160)
	stand.Material = Enum.Material.SmoothPlastic
	local pos = toStuds(K.MONGKHON_STAND_M)
	stand.CFrame = CFrame.new(pos.X, pos.Y + stand.Size.Y / 2, pos.Z)
	stand:SetAttribute("PlaceholderFor", "P1-SMASH-001")
	stand.Parent = root

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "MongkhonPrompt"
	prompt.ActionText = "モンコンをつける"
	prompt.ObjectText = "モンコンだい"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Enabled = false -- 仮置き（押しても何も起きないものを子どもに見せない）
	prompt.Parent = stand
	return stand
end

-- root: SmashWorld。gym: GymLobbyLoader.load の戻り値
function StageColliderBuilder.build(root, gym)
	local folder = Instance.new("Folder")
	folder.Name = "StageColliders"
	folder.Parent = root

	buildWalls(folder)
	buildRing(folder, gym)
	buildSpawn(root)
	buildKillPlane(root)
	buildMongkhonStand(root)
	return folder
end

return StageColliderBuilder
