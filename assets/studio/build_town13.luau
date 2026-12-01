--!nocheck
-- TOWN-019: ReplicatedStorage.Assets.Town13（1/13 の街のランドマークと間のビルの見た目）を組み立てる Studio 用スクリプト。
-- 実行場所: Roblox Studio の Edit モード。ゲーム実行時には使わない（Rojo 管理外。結果は rbxl に保存される）。何度流しても Town13 を作り直す。
-- 番号・画像の組・min・max は、house_ のほかは assets/studio/build_real_block.luau と同じ（assets/manifest.json が正しい一覧）。ほかの FBX を足すときは、ここにも足す。
-- 向き: 取りこんだ FBX は上下の軸で 180 度回っているので戻す。Blender の (x, y, z) は、この部品の中で Roblox の (x, z, -y)。
-- 基準点 = Blender の原点（PivotOffset）。実行時は src/server/Town13.luau が PivotTo で置く。
-- **ENABLED = true にする前に、この Studio スクリプトを流して place を保存する**（流さないと、色つきの箱の街になる）。
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SETS = {
	dome = { color = "rbxassetid://123328939258697", normal = "rbxassetid://111570219298333", roughness = "rbxassetid://82838319159248", metalness = "rbxassetid://98037602371370" },
	hakata = { color = "rbxassetid://111577978522513", normal = "rbxassetid://86635767728492", roughness = "rbxassetid://113414879640455", metalness = "rbxassetid://104169210404711" },
	lite = { color = "rbxassetid://127969527026403", normal = "rbxassetid://94271109045678", roughness = "rbxassetid://101444965874892", metalness = "rbxassetid://105795080490186" },
	station = { color = "rbxassetid://86965142406715", normal = "rbxassetid://78320982999187", roughness = "rbxassetid://114756669435083", metalness = "rbxassetid://84000153293314" },
	tower = { color = "rbxassetid://72919124668209", normal = "rbxassetid://103474747076347", roughness = "rbxassetid://85497035250968", metalness = "rbxassetid://133460882109120" },
}

-- min・max = 部品の基準点から見た外わく（studs・Blender の向き）
local MODULES = {
	canal_b = { model = 92596860698862, set = "hakata", min = Vector3.new(-14.286, -0.385, 0), max = Vector3.new(14.286, 59.341, 14.011) },
	ctower_b = { model = 91071110763735, set = "tower", min = Vector3.new(-4.121, -3.022, 0), max = Vector3.new(4.121, 3.022, 26.802) },
	dome_b = { model = 73244259571096, set = "dome", min = Vector3.new(-34.286, -39.478, 0), max = Vector3.new(34.286, 34.286, 23.066) },
	mall_b = { model = 125121436114031, set = "station", min = Vector3.new(-26.648, -6.593, -0.110), max = Vector3.new(22.857, 24.725, 7.198) },
	market_b = { model = 93062379114744, set = "station", min = Vector3.new(-15.522, -4.313, 0), max = Vector3.new(20.495, 13.736, 16.374) },
	museum_b = { model = 93934343025389, set = "station", min = Vector3.new(-16.813, -9.341, 0), max = Vector3.new(16.813, 24.176, 7.967) },
	one_b = { model = 132304844476243, set = "station", min = Vector3.new(-14.176, -0.604, 0), max = Vector3.new(14.176, 19.670, 26.648) },
	pagoda_b = { model = 71983774117832, set = "hakata", min = Vector3.new(-1.456, -1.745, 0), max = Vector3.new(1.456, 1.456, 7.115) },
	porttower_b = { model = 112208752150484, set = "tower", min = Vector3.new(-3.846, -3.626, 0), max = Vector3.new(3.846, 3.571, 27.473) },
	redbrick_b = { model = 117227481728474, set = "station", min = Vector3.new(-3.159, -1.937, 0), max = Vector3.new(3.132, 1.896, 5.082) },
	seatower_b = { model = 126667322035730, set = "tower", min = Vector3.new(-6.868, -6.044, 0), max = Vector3.new(6.868, 6.044, 64.286) },
	station_b = { model = 96597161862233, set = "station", min = Vector3.new(-33.132, -3.571, 0), max = Vector3.new(33.132, 30.412, 16.484) },
	terminal_b = { model = 87182768491457, set = "tower", min = Vector3.new(-21.703, -2.747, 0), max = Vector3.new(21.703, 20.330, 6.291) },
	twin_b = { model = 82030773428431, set = "station", min = Vector3.new(-10.879, -0.165, -0.082), max = Vector3.new(10.879, 26.648, 30.440) },
	ukimido_b = { model = 134824566488652, set = "station", min = Vector3.new(-3.741, -12.088, -0.165), max = Vector3.new(3.991, 4.115, 2.308) },
	yagura_b = { model = 112560696908004, set = "station", min = Vector3.new(-6.758, -9.643, 0), max = Vector3.new(6.758, 7.170, 4.720) },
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
	-- こわせる小さな店と家（assets/blender/real_house_kit.py）
	house_a = { model = 81498672851487, set = "lite", min = Vector3.new(-1.099, -1.621, 0), max = Vector3.new(1.099, 1.429, 3.352) },
	house_b = { model = 123907398713110, set = "lite", min = Vector3.new(-1.456, -1.621, 0), max = Vector3.new(1.456, 1.429, 4.286) },
	house_c = { model = 86568740355617, set = "lite", min = Vector3.new(-1.456, -1.621, 0), max = Vector3.new(1.456, 1.429, 6.154) },
	house_d = { model = 77060139845623, set = "lite", min = Vector3.new(-1.566, -1.319, 0), max = Vector3.new(1.566, 1.209, 3.681) },
	house_e = { model = 138244214501355, set = "lite", min = Vector3.new(-1.209, -1.676, 0), max = Vector3.new(1.209, 1.566, 3.681) },
}

local folder = Instance.new("Folder")
folder.Name = "Town13"
local report, bad = {}, 0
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
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false -- 見た目だけ（当たりは Town13.luau が作る）
	part.CastShadow = true
	part.RenderFidelity = Enum.RenderFidelity.Automatic
	part.CollisionFidelity = Enum.CollisionFidelity.Box
	local appearance = Instance.new("SurfaceAppearance")
	local maps = SETS[info.set]
	appearance.ColorMap, appearance.NormalMap, appearance.RoughnessMap, appearance.MetalnessMap = maps.color, maps.normal, maps.roughness, maps.metalness
	appearance.Parent = part
	local size = part.Size
	local extent, middle = info.max - info.min, (info.min + info.max) / 2
	local want = Vector3.new(extent.X, extent.Z, extent.Y)
	local ok = math.abs(size.X - want.X) <= want.X * 0.02 and math.abs(size.Y - want.Y) <= want.Y * 0.02 and math.abs(size.Z - want.Z) <= want.Z * 0.02
	if not ok then
		bad += 1
	end
	table.insert(report, ("%s %.3f, %.3f, %.3f → %s"):format(name, size.X, size.Y, size.Z, if ok then "PASS" else "FAIL"))
	part.CFrame = CFrame.Angles(0, math.pi, 0) * source.CFrame.Rotation
	part.PivotOffset = part.CFrame:ToObjectSpace(CFrame.new(-middle.X, -middle.Z, middle.Y))
	part.Parent = folder
	container:Destroy()
end
if bad > 0 then -- 1 つでも大きさがちがえば、今の Town13 を残す
	folder:Destroy()
	error("大きさが合わない部品がある: " .. table.concat(report, " / "), 0)
end
local assets = ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
assets.Name = "Assets"
assets.Parent = ReplicatedStorage
local old = assets:FindFirstChild("Town13")
if old then
	old:Destroy()
end
folder.Parent = assets
table.sort(report)
return table.concat(report, "\n")
