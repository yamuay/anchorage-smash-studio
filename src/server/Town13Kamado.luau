-- TOWN-031: 1/13 の新しい街の宝満山に、竈門神社の「下宮（ふもと）」と「上宮（山頂）」を置く。docs/proposals/town13_kamado/README.md
-- 見た目: ReplicatedStorage.Assets.Town13 の Town13KamadoGegu・Town13KamadoJogu・Town13KamadoSeason の 3 つの Model
--   （assets/blender/town13_kamado_kit.py の FBX。基準点 = その神社の地面の真ん中・正面 = 神社の -y）。画像の組は dazaifu（TOWN-026 で上げ済み）。
-- 3 つがそろっていないときは、何も作らない（0 を返す）＝今の宝満山の小さなお社のまま。上げる前に Town13.AREAS に足しても安全。
-- 当たり: このモジュールが、見えない簡単な部品（下宮 13 個・上宮 7 個）を作る。神社はこわれない（TownId を付けない）。
-- 置く場所（SPOTS）は、宝満山の地形のスレッドの答え（2026-12-02）。地形が変わったら、SPOTS の数だけを直す
--   （assets/blender/town13_kamado_kit.py の SPOTS も同じ数に。ちがうとキットが止まる）。
-- 新しい Remote・保存・遊びはない。神社の紋・名前の看板・お札などの印や文字は作らない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Town13Layout = require(Shared:WaitForChild("Town13Layout"))

local Town13Kamado = {}

Town13Kamado.MESHES = { "Town13KamadoGegu", "Town13KamadoJogu", "Town13KamadoSeason" }

-- 新しい街の座標（studs）・y = 台の上の面の高さ・yaw = 街の上から見て、神社の正面（-y）を回す角度（度）
-- 下宮: ふもとの石がきの台（半径およそ 8）・正面 = -x（太宰府の側）。上宮: 山頂の平らな岩の台（半径 6.5）・正面 = 石段が着く所（x 98.1・z 218.8）の向き（-z から 20 度西）
-- stylua: ignore start
Town13Kamado.SPOTS = {
	gegu = { x = 50.6, z = 206.0, y = 5.0, yaw = -90.0 },
	jogu = { x = 100.0, z = 224.0, y = 45.0, yaw = -20.0 },
}

-- 当たりの箱（神社の座標: { x0, x1, y0, y1, z0, z1 }・x = 横・y = 奥（正面が -y）・z = 台の上からの高さ）
Town13Kamado.COLLIDERS = {
	gegu = {
		Terrace = { -5.6, 5.6, -2.4, 5.6, 0.0, 0.9 },
		HaidenBase = { -3.15, 3.15, -1.65, 2.05, 0.9, 1.27 },
		Haiden = { -2.65, 2.65, -1.05, 1.55, 1.27, 5.3 },
		Honden = { -2.2, 2.2, 2.2, 5.2, 0.9, 4.0 },
		Temizuya = { -4.65, -3.35, -4.75, -4.05, 0.0, 0.6 },
		Shamusho = { 2.8, 5.4, -5.6, -3.4, 0.0, 2.9 },
	},
	jogu = {
		Rock = { -2.4, 2.4, -0.6, 3.6, 0.0, 1.0 },
		Hokora = { -0.95, 0.95, 1.05, 2.55, 1.0, 3.1 },
	},
}

-- 坂の板（石段。上の面が a → b・神社の座標 { x, y, z }）・はば
Town13Kamado.RAMPS = {
	gegu = {
		Steps = { a = { 0, -3.6, 0.0 }, b = { 0, -2.4, 0.9 }, w = 2.5 },
		PorchStep = { a = { 0, -2.7, 0.9 }, b = { 0, -1.65, 1.27 }, w = 1.8 },
	},
	jogu = {
		Steps = { a = { 0, -1.5, 0.0 }, b = { 0, -0.4, 1.0 }, w = 1.4 },
	},
}

-- 柱（鳥居・灯ろう）: { x, y, 高さ, 直径 }
Town13Kamado.POSTS = {
	gegu = {
		ToriiL = { -1.6, -5.5, 3.4, 0.32 },
		ToriiR = { 1.6, -5.5, 3.4, 0.32 },
		LanternL = { -1.8, -4.4, 1.2, 0.5 },
		LanternR = { 1.8, -4.4, 1.2, 0.5 },
		Cedar = { -4.6, 4.8, 3.3, 0.6 },
	},
	jogu = {
		ToriiL = { -1.15, -2.9, 2.6, 0.24 },
		ToriiR = { 1.15, -2.9, 2.6, 0.24 },
		LanternL = { -1.35, -2.0, 0.9, 0.4 },
		LanternR = { 1.35, -2.0, 0.9, 0.4 },
	},
}
-- stylua: ignore end

-- 神社の基準点の CFrame（街の座標 → Roblox）。神社の (x, y, z) は Roblox の (x, z, -y) に当たる（FBX の取りこみと同じ）
function Town13Kamado.base(K: any, key: string): CFrame
	local s = Town13Kamado.SPOTS[key]
	return CFrame.new(K.w(s.x, s.y, s.z)) * CFrame.Angles(0, math.rad(s.yaw), 0)
end

local function v(x: number, y: number, z: number): Vector3
	return Vector3.new(x, z, -y)
end

local function solid(part: BasePart, name: string, parent: Instance)
	part.Name = name
	part.Anchored = true
	part.CanCollide = true
	part.CanTouch = false
	part.CanQuery = true
	part.CastShadow = false
	part.Transparency = 1 -- 見た目はメッシュ
	part.Parent = parent
end

local function meshTemplates(): { [string]: Instance }?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local lib = assets and assets:FindFirstChild("Town13")
	if not lib then
		return nil
	end
	local out = {}
	for _, name in ipairs(Town13Kamado.MESHES) do
		local m = lib:FindFirstChild(name)
		if not (m and (m:IsA("Model") or m:IsA("BasePart"))) then
			return nil
		end
		out[name] = m
	end
	return out
end

local function colliders(K: any, parent: Instance, key: string): number
	local base = Town13Kamado.base(K, key)
	local n = 0
	for name, b in pairs(Town13Kamado.COLLIDERS[key]) do
		local p = Instance.new("Part")
		p.Size = Vector3.new(b[2] - b[1], b[6] - b[5], b[4] - b[3])
		p.CFrame = base * CFrame.new(v((b[1] + b[2]) / 2, (b[3] + b[4]) / 2, (b[5] + b[6]) / 2))
		solid(p, "Kamado_" .. name, parent)
		n += 1
	end
	for name, r in pairs(Town13Kamado.RAMPS[key]) do
		local A = base * v(r.a[1], r.a[2], r.a[3])
		local B = base * v(r.b[1], r.b[2], r.b[3])
		local p = Instance.new("Part")
		p.Size = Vector3.new(r.w, 0.4, (B - A).Magnitude)
		p.CFrame = CFrame.lookAt((A + B) / 2, B) * CFrame.new(0, -0.2, 0)
		solid(p, "Kamado_" .. name, parent)
		n += 1
	end
	for name, c in pairs(Town13Kamado.POSTS[key]) do
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(c[3], c[4], c[4])
		p.CFrame = base * CFrame.new(v(c[1], c[2], c[3] / 2)) * CFrame.Angles(0, 0, math.pi / 2)
		solid(p, "Kamado_" .. name, parent)
		n += 1
	end
	return n
end

-- K = TownKit（TOWN-019 の組み立てが作る）・parent = この区画の Folder。戻り値 = 作った当たりの部品の数（見た目のメッシュは街の Visual に置くので入れない）
function Town13Kamado.build(K: any, parent: Folder): number
	if Town13Layout.ENABLED ~= true then
		return 0
	end
	local templates = meshTemplates()
	if not templates then
		return 0
	end
	local n = 0
	for _, key in ipairs({ "gegu", "jogu" }) do
		n += colliders(K, K.folder(parent, key == "gegu" and "Gegu" or "Jogu"), key)
	end
	-- 見た目は街（FukuokaTown）の直下の Visual へ（WorldClockService が Season_* をそこで探す）
	local town = parent.Parent or parent
	local visual = town:FindFirstChild("Visual") or K.folder(town, "Visual")
	for name, t in pairs(templates) do
		local m = t:Clone()
		m:PivotTo(Town13Kamado.base(K, name == "Town13KamadoJogu" and "jogu" or "gegu"))
		m.Parent = visual
	end
	return n
end

return Town13Kamado
