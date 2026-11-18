-- P0 環境アート: ロビーを明るい室内にする（不透明な壁・天井・天井灯）。見た目だけで、衝突の外寸は従来の見えない壁と同じ。
-- WorldBuilder.build から、床を作った直後に LobbyShell.build(root) として呼ぶ。座標は Config.WORLD を読むだけで変えない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local MaterialCatalog = require(Shared.MaterialCatalog)

local LobbyShell = {}

local W = Config.WORLD
local C = Config.COLORS
local L = Config.LIGHTING

-- 従来の invisibleWall と同じ位置・大きさ（衝突境界を変えない）。inward は壁の内側（遊ぶ側）の向き
local WALLS = {
	{ name = "WallW", size = Vector3.new(2, 80, 252), pos = Vector3.new(-131, 40, -30), inward = Vector3.new(1, 0, 0) },
	{ name = "WallE", size = Vector3.new(2, 80, 252), pos = Vector3.new(131, 40, -30), inward = Vector3.new(-1, 0, 0) },
	{ name = "WallN", size = Vector3.new(264, 80, 2), pos = Vector3.new(0, 40, -157), inward = Vector3.new(0, 0, 1) },
	{ name = "WallS", size = Vector3.new(264, 80, 2), pos = Vector3.new(0, 40, 97), inward = Vector3.new(0, 0, -1) },
}
local WAINSCOT_DEPTH = 0.4 -- 腰壁の厚み（壁の内側にうすく貼る。当たり判定なし）

-- WorldBuilder の mk() と同じ形（WorldBuilder がこのモジュールを require するので、循環を避けて小さく持つ）
local function mk(parent, name, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- 天井灯を置く場所（優先順。先頭ほど大事）。x・z は Config.WORLD から
local function lightSpots()
	return {
		W.LOBBY, -- スポーン
		W.RECEPTION, -- 受付
		W.SHADOW_RING, -- シャドーのリング
		W.BAG_POS, -- サンドバッグ
		W.PHOTO_SPOT,
		W.GATES.show,
		W.GATES.locker,
	}
end

local function buildWalls(folder)
	for _, w in ipairs(WALLS) do
		-- 上側は明るいグレー（Concrete）。当たり判定は従来どおり（CanCollide 既定）
		-- AST-LIT-201: MaterialVariant（MaterialService に無くても BaseMaterial の Concrete で表示される）
		local wall = mk(folder, w.name, w.size, CFrame.new(w.pos), L.WALL_COLOR, Enum.Material.Concrete)
		wall.MaterialVariant = MaterialCatalog.GymConcreteWall

		-- 下側はターコイズの腰壁。壁の内側の面に貼る（CanCollide なし・CanQuery なし）
		local alongX = w.inward.X == 0 -- 北・南の壁は X 方向に長い
		local length = alongX and w.size.X or w.size.Z
		local thickness = alongX and w.size.Z or w.size.X
		local size = alongX and Vector3.new(length, L.WAINSCOT_HEIGHT, WAINSCOT_DEPTH)
			or Vector3.new(WAINSCOT_DEPTH, L.WAINSCOT_HEIGHT, length)
		local center = Vector3.new(w.pos.X, L.WAINSCOT_HEIGHT / 2, w.pos.Z)
			+ w.inward * (thickness / 2 + WAINSCOT_DEPTH / 2)
		local band = mk(folder, w.name .. "Band", size, CFrame.new(center), C.turquoise)
		band.CanCollide = false
		band.CanQuery = false
		band.CanTouch = false
		band.CastShadow = false
	end
end

local function buildCeiling(folder)
	-- 外寸: 壁の外面まで。x は ±132、z は奥のかべ（WALL_Z）の外面から南の壁の外面（98）まで
	local zNorth = W.WALL_Z - 1
	local zSouth = 98
	local t = L.CEILING_THICKNESS
	local size = Vector3.new(264, t, zSouth - zNorth)
	local cf = CFrame.new(0, L.CEILING_Y + t / 2, (zNorth + zSouth) / 2)
	local ceiling = mk(folder, "LobbyCeiling", size, cf, L.CEILING_COLOR, Enum.Material.Concrete)
	ceiling.MaterialVariant = MaterialCatalog.GymConcreteWall
end

local function buildCeilingLights(folder)
	local spots = lightSpots()
	local count = math.min(#spots, L.CEILING_LIGHT_MAX) -- モバイル配慮の上限
	for i = 1, count do
		local spot = spots[i]
		-- 天井の下面に貼る小さな器具。光は下向き（SpotLight の既定は Front なので Bottom にする）
		local fixture = mk(
			folder,
			"CeilingLamp",
			Vector3.new(5, 0.4, 5),
			CFrame.new(spot.X, L.CEILING_Y - 0.2, spot.Z),
			L.CEILING_LIGHT_COLOR
		)
		fixture.CanCollide = false
		fixture.CanQuery = false
		fixture.CanTouch = false
		fixture.CastShadow = false -- 器具が自分の光をさえぎらないように

		local light = Instance.new("SpotLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = L.CEILING_LIGHT_ANGLE
		light.Range = L.CEILING_LIGHT_RANGE
		light.Brightness = L.CEILING_LIGHT_BRIGHTNESS
		light.Color = L.CEILING_LIGHT_COLOR
		light.Shadows = i <= L.CEILING_LIGHT_SHADOWS
		light.Parent = fixture
	end
end

-- root: SmashWorld。LobbyShell フォルダに壁・天井・天井灯をまとめる
function LobbyShell.build(root)
	local folder = Instance.new("Folder")
	folder.Name = "LobbyShell"
	folder.Parent = root

	buildWalls(folder)
	buildCeiling(folder)
	buildCeilingLights(folder)
	return folder
end

return LobbyShell
