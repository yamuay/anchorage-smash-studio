--!nocheck
-- TOWN-018 段階 A〜C・J: 試作の街の部品を読みこみ、ReplicatedStorage.RealBlockAssets を作る（Edit モード・Studio 用）。
-- 今のゲームの place では動かない: RealBlockTest = true の属性があり、place が保存されていないローカルのファイル（PlaceId = 0）のときだけ。
-- 前提: assets/meshes/real_block/*.fbx と assets/textures/real_block/ の画像がアップロード済み（番号は assets/manifest.json と同じ）。
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

-- 試作の place か（始めと、フォルダーを置く直前の 2 回確かめる。LoadAsset は待つので、その間に Rojo がつながることがある・Codex PR #123 P2）
local function assertSafePlace()
	assert(game.PlaceId == 0, "ローカルの place（PlaceId = 0）だけで使う。今のゲームの place では使わない")
	assert(Workspace:GetAttribute("RealBlockTest") == true, "Workspace の属性 RealBlockTest が true でない")
	assert(
		not game:GetService("ServerScriptService"):FindFirstChild("Server")
			and not ReplicatedStorage:FindFirstChild("Shared")
			and not game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("Client"),
		"今のゲームのコードが入っている（Rojo が自動でつながった）。この place は使わず、保存せずに閉じて、新しいファイルで開き直す"
	)
end
assertSafePlace()

-- 画像の組（1 組を、いくつかの部品で使う）。ground は金属の画像なし（全部 0 なので上げていない）
local SETS = {
	window_a = { color = "rbxassetid://117168108241469", normal = "rbxassetid://131771918458900", roughness = "rbxassetid://87797837034468", metalness = "rbxassetid://108507172369982" },
	window = { color = "rbxassetid://113430608864058", normal = "rbxassetid://117893366395953", roughness = "rbxassetid://125820934681753", metalness = "rbxassetid://137173784984538" },
	shop = { color = "rbxassetid://120269121385612", normal = "rbxassetid://76765455372445", roughness = "rbxassetid://110027723016185", metalness = "rbxassetid://80035502673240" },
	ground = { color = "rbxassetid://73408408767765", normal = "rbxassetid://128467891528244", roughness = "rbxassetid://117045979590242" },
	car = { color = "rbxassetid://74252125927966", normal = "rbxassetid://108870219462953", roughness = "rbxassetid://98836253502672", metalness = "rbxassetid://128937667837532" },
	bus = { color = "rbxassetid://126472586950915", normal = "rbxassetid://83453595207240", roughness = "rbxassetid://106060756055878", metalness = "rbxassetid://123009036643831" },
	block = { color = "rbxassetid://74984218598786", normal = "rbxassetid://87253369323161", roughness = "rbxassetid://139786723255998", metalness = "rbxassetid://119243586665989" },
	lite = { color = "rbxassetid://127969527026403", normal = "rbxassetid://94271109045678", roughness = "rbxassetid://101444965874892", metalness = "rbxassetid://105795080490186" },
	hakata = { color = "rbxassetid://111577978522513", normal = "rbxassetid://86635767728492", roughness = "rbxassetid://113414879640455", metalness = "rbxassetid://104169210404711" },
	tower = { color = "rbxassetid://72919124668209", normal = "rbxassetid://103474747076347", roughness = "rbxassetid://85497035250968", metalness = "rbxassetid://133460882109120" },
	dome = { color = "rbxassetid://123328939258697", normal = "rbxassetid://111570219298333", roughness = "rbxassetid://82838319159248", metalness = "rbxassetid://98037602371370" },
	station = { color = "rbxassetid://86965142406715", normal = "rbxassetid://78320982999187", roughness = "rbxassetid://114756669435083", metalness = "rbxassetid://84000153293314" },
}

-- min・max = 部品の基準点から見た外わく（studs・Blender の向き: x = 横、y = おく、z = 上。FBX から測った値）
local MODULES = {
	window_a = { model = 105057018829958, set = "window_a", min = Vector3.new(-4.643, -0.250, 0), max = Vector3.new(4.643, 1.429, 12.143) },
	window_b = { model = 118424606045249, set = "window", min = Vector3.new(-4.643, -0.250, 0), max = Vector3.new(4.643, 1.429, 12.143) },
	shop_a = { model = 115403088854959, set = "shop", min = Vector3.new(-4.643, -1.964, 0), max = Vector3.new(4.643, 1.429, 15) },
	door_a = { model = 93083612030156, set = "shop", min = Vector3.new(-4.643, -1.964, 0), max = Vector3.new(4.643, 1.429, 15) },
	parapet_a = { model = 95350361498113, set = "shop", min = Vector3.new(-4.643, -0.179, 0), max = Vector3.new(4.643, 1.250, 3.750) },
	sidewalk_a = { model = 84888154107333, set = "ground", min = Vector3.new(-5.357, -6.786, 0), max = Vector3.new(5.357, 6.786, 0.571) },
	road_a = { model = 106067247244811, set = "ground", min = Vector3.new(-5.357, -10, -0.357), max = Vector3.new(5.357, 10, 0) },
	car_a = { model = 115119340620486, set = "car", min = Vector3.new(-7.097, -3.464, 0), max = Vector3.new(7.093, 3.464, 5.314) },
	-- 段階 C（2026-12-01）。bus = バス、block = ビルの壁・街路樹・街灯
	bus_a = { model = 140388325179227, set = "bus", min = Vector3.new(-18.750, -5.107, 0), max = Vector3.new(18.821, 5.107, 10.714) },
	office_a = { model = 119973945198397, set = "block", min = Vector3.new(-4.643, -0.214, 0), max = Vector3.new(4.643, 1.071, 12.143) },
	stone_a = { model = 71065088632670, set = "block", min = Vector3.new(-4.643, -0.179, 0), max = Vector3.new(4.643, 1.429, 12.143) },
	balcony_a = { model = 117513823085972, set = "block", min = Vector3.new(-4.643, -4.179, -0.357), max = Vector3.new(4.643, 1.429, 12.143) },
	tree_a = { model = 106417048431075, set = "block", min = Vector3.new(-7.683, -7.603, -0.022), max = Vector3.new(7.209, 7.506, 22.121) },
	lamp_a = { model = 100756474640812, set = "block", min = Vector3.new(-0.786, -8.393, 0), max = Vector3.new(0.786, 0.786, 28.286) },
	-- 段階 J（2026-12-01）。1 棟 = 1 つの部品。はじめから 1/13 の大きさ
	lite_a = { model = 124661991280015, set = "lite", min = Vector3.new(-2.890, -3.777, 0), max = Vector3.new(2.890, 3.604, 4.245) },
	lite_b = { model = 137302198880062, set = "lite", min = Vector3.new(-3.247, -3.777, 0), max = Vector3.new(3.247, 3.604, 6.113) },
	lite_c = { model = 86554177363750, set = "lite", min = Vector3.new(-2.890, -3.887, 0), max = Vector3.new(2.890, 3.604, 7.981) },
	lite_d = { model = 90092665209901, set = "lite", min = Vector3.new(-3.247, -3.777, 0), max = Vector3.new(3.247, 3.604, 9.849) },
	lite_e = { model = 137973589415651, set = "lite", min = Vector3.new(-5.033, -3.777, 0), max = Vector3.new(5.033, 3.604, 5.179) },
	lite_f = { model = 70541966250218, set = "lite", min = Vector3.new(-3.247, -3.777, 0), max = Vector3.new(3.247, 3.604, 7.047) },
	lite_g = { model = 120068175819623, set = "lite", min = Vector3.new(-3.604, -3.777, 0), max = Vector3.new(3.604, 3.604, 13.585) },
	lite_h = { model = 125173525607315, set = "lite", min = Vector3.new(-4.319, -3.887, 0), max = Vector3.new(4.319, 3.604, 6.113) },
	lite_i = { model = 112447564495338, set = "lite", min = Vector3.new(-5.747, -3.777, 0), max = Vector3.new(5.747, 3.604, 7.981) },
	lite_j = { model = 115384712015105, set = "lite", min = Vector3.new(-3.604, -3.777, 0), max = Vector3.new(3.604, 3.604, 4.245) },
	seatower_b = { model = 126667322035730, set = "tower", min = Vector3.new(-6.868, -6.044, 0), max = Vector3.new(6.868, 6.044, 64.286) },
	dome_b = { model = 73244259571096, set = "dome", min = Vector3.new(-34.286, -39.478, 0), max = Vector3.new(34.286, 34.286, 23.066) },
	-- 博多駅と軽い車（計画の 26・27 章）。同じ画像の組を使う
	station_b = { model = 96597161862233, set = "station", min = Vector3.new(-33.132, -3.571, 0), max = Vector3.new(33.132, 30.412, 16.484) },
	car_b = { model = 115295222751670, set = "station", min = Vector3.new(-0.549, -0.261, 0.004), max = Vector3.new(0.549, 0.261, 0.407) },
	-- 港のタワー（計画の 30・31 章）。画像は海のタワーと同じ組
	porttower_b = { model = 112208752150484, set = "tower", min = Vector3.new(-3.846, -3.626, 0), max = Vector3.new(3.846, 3.571, 27.473) },
	-- 天神の大きなビル（計画の 33・34 章）。画像は駅と同じ組
	one_b = { model = 132304844476243, set = "station", min = Vector3.new(-14.176, -0.604, 0), max = Vector3.new(14.176, 19.670, 26.648) },
	-- 軽いバス（計画の 37・38 章）。画像は駅と同じ組
	bus_b = { model = 102875047335127, set = "station", min = Vector3.new(-1.459, -0.352, 0.006), max = Vector3.new(1.459, 0.357, 0.838) },
	-- 2 つならんだ塔（計画の 39 章）。画像は駅と同じ組
	twin_b = { model = 82030773428431, set = "station", min = Vector3.new(-10.879, -0.165, -0.082), max = Vector3.new(10.879, 26.648, 30.440) },
	-- ドームのとなりの商業施設（PR #158・計画の 39 章）。画像は駅と同じ組
	mall_b = { model = 125121436114031, set = "station", min = Vector3.new(-26.648, -6.593, -0.110), max = Vector3.new(22.857, 24.725, 7.198) },
	-- クラウドのスレッドが作ったランドマーク（計画の 40 章）
	museum_b = { model = 93934343025389, set = "station", min = Vector3.new(-16.813, -9.341, 0), max = Vector3.new(16.813, 24.176, 7.967) },
	market_b = { model = 93062379114744, set = "station", min = Vector3.new(-15.522, -4.313, 0), max = Vector3.new(20.495, 13.736, 16.374) },
	yagura_b = { model = 112560696908004, set = "station", min = Vector3.new(-6.758, -9.643, 0), max = Vector3.new(6.758, 7.170, 4.720) },
	canal_b = { model = 92596860698862, set = "hakata", min = Vector3.new(-14.286, -0.385, 0), max = Vector3.new(14.286, 59.341, 14.011) },
	pagoda_b = { model = 71983774117832, set = "hakata", min = Vector3.new(-1.456, -1.745, 0), max = Vector3.new(1.456, 1.456, 7.115) },
	terminal_b = { model = 87182768491457, set = "tower", min = Vector3.new(-21.703, -2.747, 0), max = Vector3.new(21.703, 20.330, 6.291) },
	ctower_b = { model = 91071110763735, set = "tower", min = Vector3.new(-4.121, -3.022, 0), max = Vector3.new(4.121, 3.022, 26.802) },
	ukimido_b = { model = 134824566488652, set = "station", min = Vector3.new(-3.741, -12.088, -0.165), max = Vector3.new(3.991, 4.115, 2.308) },
	redbrick_b = { model = 117227481728474, set = "station", min = Vector3.new(-3.159, -1.937, 0), max = Vector3.new(3.132, 1.896, 5.082) },
}

local folder = Instance.new("Folder")
folder.Name = "RealBlockAssets"
local report = {}
for name, info in MODULES do
	local container = InsertService:LoadAsset(info.model)
	local source = container:FindFirstChildWhichIsA("MeshPart", true)
	assert(source, name .. ": MeshPart が無い")
	local part = source:Clone()
	for _, child in part:GetChildren() do
		child:Destroy()
	end
	part.Name = name
	part.TextureID = ""
	part.Color = Color3.new(1, 1, 1)
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false -- 見た目だけ（当たりは箱）
	part.CastShadow = true
	part.RenderFidelity = Enum.RenderFidelity.Automatic
	part.CollisionFidelity = Enum.CollisionFidelity.Box
	local appearance = Instance.new("SurfaceAppearance")
	local maps = SETS[info.set]
	appearance.ColorMap, appearance.NormalMap, appearance.RoughnessMap = maps.color, maps.normal, maps.roughness
	if maps.metalness then
		appearance.MetalnessMap = maps.metalness
	end
	appearance.Parent = part
	-- 取りこんだ大きさと向きを、Blender の値と比べる（±2%・計画の段階 A の条件）
	local size = part.Size
	local extent, middle = info.max - info.min, (info.min + info.max) / 2
	local want = Vector3.new(extent.X, extent.Z, extent.Y)
	local ok = math.abs(size.X - want.X) <= want.X * 0.02
		and math.abs(size.Y - want.Y) <= want.Y * 0.02
		and math.abs(size.Z - want.Z) <= want.Z * 0.02
	table.insert(report, ("%s size=%.3f, %.3f, %.3f（予定 %.3f, %.3f, %.3f）→ %s rotation=%s"):format(name, size.X, size.Y, size.Z, want.X, want.Y, want.Z, if ok then "PASS" else "FAIL", tostring(source.CFrame.Rotation)))
	-- 向き: 正面（Blender の -Y）が Roblox の +Z を向くようにする。取りこんだ FBX は上下の軸で 180 度回っている
	-- （街のメッシュと同じ・build_fukuoka_town.luau）。基準点 = Blender の原点（建物の部品は正面の下のまん中・歩道と車道はまん中・車は床のまん中）。
	-- Blender の (x, y, z) は、この向きで Roblox の (x, z, -y)。実行時は PivotTo で置く
	part.CFrame = CFrame.Angles(0, math.pi, 0) * source.CFrame.Rotation
	part.PivotOffset = part.CFrame:ToObjectSpace(CFrame.new(-middle.X, -middle.Z, middle.Y))
	part.Parent = folder
	container:Destroy()
end
-- ここから下は待たない（途中で別の処理が入らない）
local safe, reason = pcall(assertSafePlace)
if not safe then
	folder:Destroy()
	error(reason, 0)
end
local old = ReplicatedStorage:FindFirstChild("RealBlockAssets")
if old then
	old:Destroy()
end
folder.Parent = ReplicatedStorage
return table.concat(report, "\n")
