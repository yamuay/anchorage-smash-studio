--!nocheck
-- GYM-004: ReplicatedStorage.Assets.GymProps（ジムの設備プロップ 10 種）を組み立てる Studio 用スクリプト。
-- 実行場所: Roblox Studio の Edit モード（コマンドバー、または MCP の execute_luau・datamodel_type=Edit）。
-- ゲーム実行時には使わない（Rojo 管理外。結果は rbxl に保存される）。何度実行しても GymProps を作り直す。
--
-- 前提: assets/meshes/gym/*.fbx を Roblox にアップロード済みで、assetId が assets/manifest.json の meshes[].roblox_asset_id と一致。
-- 向き（assets/meshes/gym/generate_gym_props.py）: 各 Model の Pivot = プロップの底の中心。Roblox の局所は x=東・z=南・y=上（鏡像なし）。
--   なので GymPlan の図面座標 (X, Y) に置くときは CFrame.new(ORIGIN + Vector3.new(X, 0, Y)/0.28) でよい（回転は必要なときだけ）。

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ASSET_IDS = {
	-- v2（2026-11-23・assets/blender/export_v2_props.py。ゲーム内の最終の大きさで作ってあるので、配置側では伸ばさない）。
	-- v1: ring 115520004604370・sandbag 129772481330280・sandbag_frame 138456521644235
	-- v3（2026-11-25・TOWN-007 段階 2。書き出すときに角を丸め、面をなめらかにした。大きさと位置は v2 と同じ）。
	-- v2: ring 122983030498670・sandbag 78818674545347・sandbag_frame 111372389249372
	ring = 74434425900679, -- v4（2026-11-25・TOWN-007 段階 4。コーナーパッドに箱の形の UV を付けた。形は v3 と同じ）。v3: 94279634743637
	sandbag = 103640874232610, -- v4（2026-11-25・TOWN-007 段階 4。Bag に、つつの形の UV を付けた。形は v3 と同じ）。v3: 70791897551547
	sandbag_frame = 100917843386351,
	-- v2（2026-11-25・TOWN-007 段階 4 の 3 つ目。assets/blender/export_v3_machines.py。角を丸め、面をなめらかにした。外わくの大きさは v1 と同じ）。
	-- v1: wall_rack 100182578764792・leg_press 115575152815706・locker_block 76452462616932・bench 72124612150918
	wall_rack = 124729514842940,
	mirror_panel = 115134447071957,
	leg_press = 98852611757416, -- レールの柱 4 本・シートの柱・背もたれの支えを足した（Rail_Post_*・Rail_SeatPost・Rail_BackStay）
	monitor = 101077762794451,
	reception_counter = 120838297416982,
	locker_block = 114893531224574,
	bench = 109194986134402,
}

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local WHITE, ROPE, RED, BLUE = c(236, 236, 233), c(244, 244, 244), c(216, 40, 40), c(30, 62, 210)
local BLACK, STEEL, FRAME, WOOD = c(28, 28, 31), c(104, 109, 115), c(188, 193, 198), c(176, 124, 84)

-- 部品名のパターン -> 見た目 {パターン, Material, MaterialVariant, Color, Transparency, Reflectance}（上から先に当たったものを使う）
local RULES = {
	{ "^Ring_Pad_Red$", Enum.Material.Leather, "GymLeather", RED },
	{ "^Ring_Pad_Blue$", Enum.Material.Leather, "GymLeather", BLUE },
	{ "^Ring_Pad_White$", Enum.Material.Leather, "GymLeather", WHITE },
	{ "^Ring_Trim$", Enum.Material.SmoothPlastic, "", BLACK },
	{ "^Ring_Mat$", Enum.Material.Fabric, "GymRingCanvas", WHITE },
	{ "^Ring_Platform$", Enum.Material.Leather, "GymLeather", WHITE },
	{ "^Ring_Posts$", Enum.Material.Metal, "GymMetalTrim", c(217, 219, 224) },
	{ "^Bag_Straps$", Enum.Material.Fabric, "", c(14, 14, 16) },
	{ "^Frame_Plates$", Enum.Material.Metal, "GymMetalTrim", STEEL },
	{ "^Ring_Pad_NW$", Enum.Material.SmoothPlastic, "", RED },
	{ "^Ring_Pad_SE$", Enum.Material.SmoothPlastic, "", BLUE },
	{ "^Ring_Rope_", Enum.Material.SmoothPlastic, "", ROPE },
	{ "^Ring_", Enum.Material.SmoothPlastic, "", WHITE },
	{ "^Bag$", Enum.Material.Leather, "", BLACK },
	{ "^Chain$", Enum.Material.Metal, "GymMetalTrim", STEEL },
	{ "^Frame_Foot", Enum.Material.Metal, "GymMetalTrim", STEEL },
	{ "^Frame_", Enum.Material.Metal, "GymMetalTrim", FRAME },
	{ "^Rack_Base$", Enum.Material.SmoothPlastic, "", WHITE },
	{ "^Rack_Upright", Enum.Material.Metal, "GymMetalTrim", STEEL },
	{ "^Rack_Shelf", Enum.Material.WoodPlanks, "GymWoodLobby", WOOD },
	{ "^Mirror_Glass$", Enum.Material.Glass, "", c(222, 236, 230), 0.15, 0.55 },
	{ "^Mirror_Frame", Enum.Material.Metal, "GymMetalTrim", STEEL },
	{ "^FootPlate$", Enum.Material.Metal, "GymMetalTrim", STEEL },
	{ "^Rail_", Enum.Material.Metal, "GymMetalTrim", FRAME },
	{ "^Base$", Enum.Material.SmoothPlastic, "", BLACK },
	{ "^Seat$", Enum.Material.Leather, "", c(46, 46, 50) }, -- 質感の画像にかける色。まっ黒だと、ぬい目もしぼも見えない（サンドバッグで確認 2026-11-25）
	{ "^Back$", Enum.Material.Leather, "", c(46, 46, 50) },
	{ "^Plate_", Enum.Material.Metal, "GymMetalTrim", BLACK },
	{ "^Monitor_Bezel$", Enum.Material.SmoothPlastic, "", BLACK },
	{ "^Monitor_Screen$", Enum.Material.SmoothPlastic, "", c(10, 22, 56) },
	{ "^Counter_Body$", Enum.Material.SmoothPlastic, "", WHITE },
	{ "^Counter_Top$", Enum.Material.SmoothPlastic, "", c(202, 202, 199) },
	{ "^Locker_", Enum.Material.Metal, "", c(32, 72, 178) },
	{ "^Bench_Top$", Enum.Material.WoodPlanks, "GymWoodLobby", WOOD },
	{ "^Bench_Leg", Enum.Material.Metal, "GymMetalTrim", STEEL },
}

-- TOWN-007 段階 4: 質感の画像つきの物（SurfaceAppearance）。部品名 -> { 色, でこぼこ, つや } の画像（自分のスクリプトで描いたもの・
-- assets/blender/gen_gym_textures.py → assets/textures/gym/）。当てる部品は、頂点カラーを使っていないこと・UV があること
local SURFACES = {
	Bag = { "rbxassetid://84664456821065", "rbxassetid://70585456720236", "rbxassetid://131841474840476" }, -- サンドバッグの革（色 v2）
	-- コーナーパッドのビニールレザー（白に近い画像。4 つ目 = true のとき、部品の色を SurfaceAppearance.Color にかける＝赤・青・白）
	Ring_Pad_Red = { "rbxassetid://130629730644510", "rbxassetid://119351596380672", "rbxassetid://91437102874965", true },
	Ring_Pad_Blue = { "rbxassetid://130629730644510", "rbxassetid://119351596380672", "rbxassetid://91437102874965", true },
	Ring_Pad_White = { "rbxassetid://130629730644510", "rbxassetid://119351596380672", "rbxassetid://91437102874965", true },
}
-- マシンのシートとロッカー（1 組の画像を区画に分けて使う。assets/textures/gym/MachinesV3。白に近い画像に、部品の色をかける）
local MACHINES = { "rbxassetid://111763622562251", "rbxassetid://100035397071375", "rbxassetid://123046427953479", true }
SURFACES.Seat = MACHINES
SURFACES.Back = MACHINES
for i = 0, 2 do
	for j = 0, 1 do
		SURFACES[("Locker_%d_%d"):format(i, j)] = MACHINES
	end
end

local BOX_COLLISION = { "^Locker_", "^Bench_Top$", "^Base$", "^Seat$", "^Back$" }

local function style(model)
	local unmatched = {}
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Name = string.gsub(p.Name, "%.%d+$", "") -- Blender が付けた ".001" などを外す
			p.Anchored = true
			p.CanCollide = false -- 見た目専用。当たりは配置側の Luau の Part（A6）
			p.CanQuery = false
			p.CanTouch = false
			local matched = false
			for _, r in ipairs(RULES) do
				if string.find(p.Name, r[1]) then
					p.Material, p.MaterialVariant, p.Color = r[2], r[3], r[4]
					p.Transparency, p.Reflectance = r[5] or 0, r[6] or 0
					matched = true
					break
				end
			end
			if not matched then
				table.insert(unmatched, p.Name)
			end
			-- 当たりありで使う箱の部品（GymPlan.SOLID_PARTS）は、角を丸めても当たりは外わくの箱のまま（v1 と同じ）にしたい。
			-- ただし、テンプレートでは Box と読めるが、Clone した部品では Default と読めた（Studio の Edit で確認 2026-11-25）。
			-- 効いていない場合でも、外わくは v1 と同じで、当たりのちがいは角の丸み（最大 3cm ＝ 0.1 studs）だけ
			if p:IsA("MeshPart") then
				for _, pattern in ipairs(BOX_COLLISION) do
					if string.find(p.Name, pattern) then
						p.CollisionFidelity = Enum.CollisionFidelity.Box
						break
					end
				end
			end
			local surface = SURFACES[p.Name]
			if surface and p:IsA("MeshPart") then
				local sa = Instance.new("SurfaceAppearance")
				sa.ColorMap, sa.NormalMap, sa.RoughnessMap = surface[1], surface[2], surface[3]
				if surface[4] then
					sa.Color = p.Color
				end
				sa.Parent = p
			end
		end
	end
	return unmatched
end

local function build()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		assets = Instance.new("Folder")
		assets.Name = "Assets"
		assets.Parent = ReplicatedStorage
	end
	local old = assets:FindFirstChild("GymProps")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "GymProps"

	local report, unmatchedAll = {}, {}
	for name, id in pairs(ASSET_IDS) do
		local container = InsertService:LoadAsset(id)
		local source = container:FindFirstChildWhichIsA("Model") or container
		local copy = source:Clone()
		copy.Name = name
		for _, d in ipairs(copy:GetDescendants()) do
			if d:IsA("PackageLink") then
				d:Destroy() -- アセットとの紐づけを外す
			end
		end
		copy.WorldPivot = source:GetPivot() -- FBX の原点（底の中心）
		for _, n in ipairs(style(copy)) do
			table.insert(unmatchedAll, name .. "/" .. n)
		end
		copy.Parent = folder
		local parts = 0
		for _, d in ipairs(copy:GetDescendants()) do
			if d:IsA("BasePart") then
				parts += 1
			end
		end
		table.insert(report, ("%s=%d"):format(name, parts))
		container:Destroy()
	end
	folder.Parent = assets
	table.sort(report)
	return ("GymProps: %s | unmatched=[%s]"):format(table.concat(report, " "), table.concat(unmatchedAll, ","))
end

return build()
