--!nocheck
-- GYM-REAL-001: ジムの用具と設備を、実物らしいメッシュと質感にする Studio 用スクリプト（assets/blender/gym_kit.py で作った gym_kit.fbx と画像）。
-- 実行場所: Roblox Studio の Edit モード（コマンドバーか Studio MCP の execute_luau）。ゲーム実行時には使わない（Rojo 管理外。結果は place に保存する）。
-- 何度流してもよい（作り直す）。番号がそろっていないか、メッシュの大きさ・ならびが合わないときは、何も変えずに FAIL で止まる。
--
-- 手順（PC のスレッド）:
--   1. assets/meshes/gym/gym_kit.fbx を Model としてアップロードし、MODEL に番号を書く（部品 64。名前は下の PARTS）
--   2. assets/textures/gym/kit/ の画像 21 枚（preview_*.png を除く）を画像としてアップロードし、IMAGES に番号を書く
--   3. 先に assets/studio/build_gym_props.luau を流したときは、そのあとでこのスクリプトを流す（GymProps を作り直すと、ここで変えた物が消える）
--   4. 出力の PASS / FAIL を見る → Play で、ジム（リング・サンドバッグ・ロッカー・棚・受付）を PC とスマホの画面で見る
--   5. place を保存する（Rojo は ReplicatedStorage.Assets を消さない）
--
-- やること:
--   ReplicatedStorage.Assets.GymProps:
--     sandbag・sandbag_frame・locker_block・bench・monitor = 新しい Model に置きかえる。当たりのある名前（Locker_*・Bench_Top・Frame_Post_*）の
--       見た目の部品は Look_ を頭につけて当たりなしにし、今までの見本の当たりの部品を同じ大きさ・置き場所の見えない部品として残す（当たりは 1 つも変わらない）。
--       sandbag_frame は図面の大きさで作ってあるので、属性 FinalSize = true（GymProps.luau が伸ばさない）
--     ring = Ring_Posts・Ring_Ropes・Ring_Pad_* を外して、新しいポスト 4・パッド 4・ロープ 4・ベルト 4 を足す。
--       Ring_Mat・Ring_Platform・Ring_Trim（試合の床と当たり）はそのまま。Pivot の回転は外す（コーナーの赤 = 北西・青 = 南東になる）
--   ReplicatedStorage.Assets.GymKit = 小物の Model（GymDecor.luau が使う。無ければ今までの部品で出す）
--   新しい部品には属性 KeepLook = true（GymProps.luau が材質・色を上書きしない）
-- 向き: 取りこんだメッシュの中は、Blender の (x, y, z) = Roblox の (x, z, -y)（装備で確かめた）。念のため、取りこんだ部品のならびから
--   向き（そのまま／上下の軸で 180 度）を調べて、どちらにも合わなければ FAIL にする。
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MODEL = 128965167265009 -- gym_kit.fbx の Model の番号
local IMAGES = {
	-- 質感ごとに color（AlphaMode Overlay の絵。透明な所 = MeshPart.Color）・normal・rough。画像の名前 = <質感>_<種類>.png
	leather = { color = 72801438995622, normal = 108487793148779, rough = 93882796761941 },
	bag = { color = 71777273921836, normal = 91291037218498, rough = 135100137946529 },
	steel = { color = 104551502430615, normal = 98323657060884, rough = 135619897174119 },
	webbing = { color = 94293664654808, normal = 138439470605618, rough = 77157745234627 },
	rope = { color = 88498227166387, normal = 133012203658435, rough = 100510175839390 },
	wood = { color = 107301704741346, normal = 96167871127796, rough = 91200028965636 },
	locker = { color = 100811652162478, normal = 138657094514249, rough = 93317564451227 },
}

-- 部品（gym_kit.py が書く。手で直さない）: FBX の名前 = { 組, 部品の名前, 質感, 中心（studs・Roblox の向き・組の原点から）, 大きさ }
--@@PARTS_BEGIN@@
local PARTS = {
	["Cactus__Body"] = { "Cactus", "Body", nil, Vector3.new(-0.0244, 3.5357, -0.0), Vector3.new(1.2843, 5.0714, 0.5357) },
	["Cactus__Pot"] = { "Cactus", "Pot", "steel", Vector3.new(0.0, 0.5536, -0.0), Vector3.new(1.2143, 1.1071, 1.2143) },
	["Clock__Face"] = { "Clock", "Face", nil, Vector3.new(0.0, 0.0, 0.025), Vector3.new(1.3857, 1.3857, 0.0071) },
	["Clock__Marks"] = { "Clock", "Marks", nil, Vector3.new(0.0, 0.0, 0.0438), Vector3.new(1.2857, 1.2857, 0.0268) },
	["Clock__Rim"] = { "Clock", "Rim", nil, Vector3.new(0.0, 0.0, 0.0893), Vector3.new(1.5286, 1.5286, 0.1786) },
	["Dumbbell__Grip"] = { "Dumbbell", "Grip", nil, Vector3.new(0.0, 0.15, -0.0), Vector3.new(0.3571, 0.1, 0.0951) },
	["Dumbbell__Heads"] = { "Dumbbell", "Heads", nil, Vector3.new(0.0, 0.15, -0.0), Vector3.new(0.7143, 0.3, 0.2598) },
	["FocusMitt__Pad"] = { "FocusMitt", "Pad", "leather", Vector3.new(0.0, 0.1696, -0.0), Vector3.new(0.8214, 0.3393, 0.9643) },
	["FocusMitt__Target"] = { "FocusMitt", "Target", "leather", Vector3.new(0.0, 0.3375, -0.0), Vector3.new(0.3214, 0.0107, 0.3214) },
	["Plant__Leaves"] = { "Plant", "Leaves", nil, Vector3.new(-0.0338, 3.38, -0.1631), Vector3.new(2.2287, 2.9695, 1.9094) },
	["Plant__Pot"] = { "Plant", "Pot", nil, Vector3.new(0.0, 0.6786, -0.0), Vector3.new(1.5357, 1.3571, 1.5357) },
	["Plant__Soil"] = { "Plant", "Soil", nil, Vector3.new(0.0, 1.2054, -0.0), Vector3.new(1.2857, 0.0536, 1.2857) },
	["Plant__Stem"] = { "Plant", "Stem", nil, Vector3.new(0.0353, 2.9284, -0.0357), Vector3.new(1.541, 3.4302, 0.6915) },
	["ShinGuard__Shell"] = { "ShinGuard", "Shell", "leather", Vector3.new(0.0, 0.1317, -0.0), Vector3.new(0.8413, 0.1776, 1.4286) },
	["ShinGuard__Straps"] = { "ShinGuard", "Straps", "webbing", Vector3.new(0.0, 0.0214, 0.0357), Vector3.new(0.8929, 0.0429, 0.7857) },
	["Stool__Frame"] = { "Stool", "Frame", "steel", Vector3.new(0.0, 1.1786, -0.0), Vector3.new(1.4286, 2.3571, 1.4286) },
	["Stool__Seat"] = { "Stool", "Seat", "leather", Vector3.new(0.0, 2.475, -0.0), Vector3.new(1.3571, 0.2357, 1.3571) },
	["ThaiPad__Pad"] = { "ThaiPad", "Pad", "leather", Vector3.new(0.0, 0.1676, -0.0), Vector3.new(0.746, 0.3353, 1.4209) },
	["ThaiPad__Piping"] = { "ThaiPad", "Piping", "leather", Vector3.new(0.0, 0.1607, -0.0), Vector3.new(0.7818, 0.034, 1.4535) },
	["ThaiPad__Straps"] = { "ThaiPad", "Straps", "webbing", Vector3.new(0.0, -0.0393, -0.1116), Vector3.new(0.72, 0.0786, 0.9554) },
	["Timer__Box"] = { "Timer", "Box", nil, Vector3.new(0.0, 0.0, 0.1357), Vector3.new(1.5, 0.6071, 0.2714) },
	["Timer__Screen"] = { "Timer", "Screen", nil, Vector3.new(-0.0893, 0.0, 0.2518), Vector3.new(1.0357, 0.4286, 0.0071) },
	["WallFan__Blades"] = { "WallFan", "Blades", nil, Vector3.new(0.1403, -0.1071, 0.9643), Vector3.new(1.0051, 1.1585, 0.1429) },
	["WallFan__Body"] = { "WallFan", "Body", nil, Vector3.new(0.0, -0.0446, 0.3839), Vector3.new(0.4643, 0.5893, 0.7679) },
	["WallFan__Cage"] = { "WallFan", "Cage", nil, Vector3.new(0.0, -0.1071, 0.9872), Vector3.new(1.5571, 1.5571, 0.4899) },
	["WaterServer__Body"] = { "WaterServer", "Body", nil, Vector3.new(0.0, 1.7857, 0.0268), Vector3.new(1.1429, 3.5714, 1.2321) },
	["WaterServer__Bottle"] = { "WaterServer", "Bottle", nil, Vector3.new(0.0, 4.125, -0.0), Vector3.new(0.9643, 1.1071, 0.9643) },
	["WaterServer__Recess"] = { "WaterServer", "Recess", nil, Vector3.new(0.0, 2.0714, 0.5625), Vector3.new(0.7857, 0.7857, 0.2679) },
	["WaterServer__Taps"] = { "WaterServer", "Taps", nil, Vector3.new(0.0, 2.6027, 0.6071), Vector3.new(0.4821, 0.2054, 0.1429) },
	["bench__Bench_Leg_0"] = { "bench", "Bench_Leg_0", "steel", Vector3.new(0.0, 0.7161, 1.7857), Vector3.new(1.0893, 1.4321, 0.1786) },
	["bench__Bench_Leg_1"] = { "bench", "Bench_Leg_1", "steel", Vector3.new(0.0, 0.7161, -1.7857), Vector3.new(1.0893, 1.4321, 0.1786) },
	["bench__Bench_Top"] = { "bench", "Bench_Top", "wood", Vector3.new(0.0, 1.5143, -0.0), Vector3.new(1.1786, 0.1571, 4.2) },
	["locker_block__LockerTrim"] = { "locker_block", "LockerTrim", nil, Vector3.new(0.0232, 3.2268, -0.0), Vector3.new(1.6821, 6.4607, 3.2429) },
	["locker_block__Locker_0_0"] = { "locker_block", "Locker_0_0", "locker", Vector3.new(0.0, 1.6, 1.1), Vector3.new(1.6, 3.1857, 1.0) },
	["locker_block__Locker_0_1"] = { "locker_block", "Locker_0_1", "locker", Vector3.new(0.0, 4.8, 1.1), Vector3.new(1.6, 3.1857, 1.0) },
	["locker_block__Locker_1_0"] = { "locker_block", "Locker_1_0", "locker", Vector3.new(0.0, 1.6, -0.0), Vector3.new(1.6, 3.1857, 1.0) },
	["locker_block__Locker_1_1"] = { "locker_block", "Locker_1_1", "locker", Vector3.new(0.0, 4.8, -0.0), Vector3.new(1.6, 3.1857, 1.0) },
	["locker_block__Locker_2_0"] = { "locker_block", "Locker_2_0", "locker", Vector3.new(0.0, 1.6, -1.1), Vector3.new(1.6, 3.1857, 1.0) },
	["locker_block__Locker_2_1"] = { "locker_block", "Locker_2_1", "locker", Vector3.new(0.0, 4.8, -1.1), Vector3.new(1.6, 3.1857, 1.0) },
	["monitor__Monitor_Bezel"] = { "monitor", "Monitor_Bezel", nil, Vector3.new(0.0, 1.0536, -0.0929), Vector3.new(3.5714, 2.1071, 0.3143) },
	["monitor__Monitor_Screen"] = { "monitor", "Monitor_Screen", nil, Vector3.new(0.0, 1.0607, 0.0661), Vector3.new(3.4821, 1.9821, 0.0071) },
	["ring__Ring_Pad_Blue"] = { "ring", "Ring_Pad_Blue", "leather", Vector3.new(10.5948, 4.0357, 10.5948), Vector3.new(0.8474, 3.0714, 0.8474) },
	["ring__Ring_Pad_Red"] = { "ring", "Ring_Pad_Red", "leather", Vector3.new(-10.5948, 4.0357, -10.5948), Vector3.new(0.8474, 3.0714, 0.8474) },
	["ring__Ring_Pad_White_1"] = { "ring", "Ring_Pad_White_1", "leather", Vector3.new(10.5948, 4.0357, -10.5948), Vector3.new(0.8474, 3.0714, 0.8474) },
	["ring__Ring_Pad_White_2"] = { "ring", "Ring_Pad_White_2", "leather", Vector3.new(-10.5948, 4.0357, 10.5948), Vector3.new(0.8474, 3.0714, 0.8474) },
	["ring__Ring_Post_NE"] = { "ring", "Ring_Post_NE", "steel", Vector3.new(10.9261, 3.7196, -10.9261), Vector3.new(0.6979, 4.0821, 0.6979) },
	["ring__Ring_Post_NW"] = { "ring", "Ring_Post_NW", "steel", Vector3.new(-10.9261, 3.7196, -10.9261), Vector3.new(0.6979, 4.0821, 0.6979) },
	["ring__Ring_Post_SE"] = { "ring", "Ring_Post_SE", "steel", Vector3.new(10.9261, 3.7196, 10.9261), Vector3.new(0.6979, 4.0821, 0.6979) },
	["ring__Ring_Post_SW"] = { "ring", "Ring_Post_SW", "steel", Vector3.new(-10.9261, 3.7196, 10.9261), Vector3.new(0.6979, 4.0821, 0.6979) },
	["ring__Ring_Rope_E"] = { "ring", "Ring_Rope_E", "rope", Vector3.new(10.9357, 4.0268, -0.0), Vector3.new(0.1571, 2.4607, 20.4298) },
	["ring__Ring_Rope_N"] = { "ring", "Ring_Rope_N", "rope", Vector3.new(0.0, 4.0268, -10.9357), Vector3.new(20.4298, 2.4607, 0.1571) },
	["ring__Ring_Rope_S"] = { "ring", "Ring_Rope_S", "rope", Vector3.new(0.0, 4.0268, 10.9357), Vector3.new(20.4298, 2.4607, 0.1571) },
	["ring__Ring_Rope_W"] = { "ring", "Ring_Rope_W", "rope", Vector3.new(-10.9357, 4.0268, -0.0), Vector3.new(0.1571, 2.4607, 20.4298) },
	["ring__Ring_Spacer_E"] = { "ring", "Ring_Spacer_E", "webbing", Vector3.new(10.9357, 4.0107, -0.0), Vector3.new(0.2, 2.5, 7.4643) },
	["ring__Ring_Spacer_N"] = { "ring", "Ring_Spacer_N", "webbing", Vector3.new(0.0, 4.0107, -10.9357), Vector3.new(7.4643, 2.5, 0.2) },
	["ring__Ring_Spacer_S"] = { "ring", "Ring_Spacer_S", "webbing", Vector3.new(0.0, 4.0107, 10.9357), Vector3.new(7.4643, 2.5, 0.2) },
	["ring__Ring_Spacer_W"] = { "ring", "Ring_Spacer_W", "webbing", Vector3.new(-10.9357, 4.0107, -0.0), Vector3.new(0.2, 2.5, 7.4643) },
	["sandbag__Bag"] = { "sandbag", "Bag", "bag", Vector3.new(0.0, 4.1071, -0.0), Vector3.new(1.2845, 5.3571, 1.2845) },
	["sandbag__Bag_Straps"] = { "sandbag", "Bag_Straps", "webbing", Vector3.new(0.0, 6.7857, -0.0), Vector3.new(1.2714, 0.7197, 1.2714) },
	["sandbag__Chain"] = { "sandbag", "Chain", nil, Vector3.new(0.0, 8.1085, 0.0015), Vector3.new(0.6973, 1.9262, 0.6958) },
	["sandbag_frame__Frame_Plates"] = { "sandbag_frame", "Frame_Plates", "steel", Vector3.new(0.0, 4.8357, -0.0), Vector3.new(13.5357, 9.6714, 3.9857) },
	["sandbag_frame__Frame_Post_0"] = { "sandbag_frame", "Frame_Post_0", "steel", Vector3.new(6.4821, 4.6429, -0.0), Vector3.new(0.2857, 9.2857, 0.2857) },
	["sandbag_frame__Frame_Post_1"] = { "sandbag_frame", "Frame_Post_1", "steel", Vector3.new(-6.4821, 4.6429, -0.0), Vector3.new(0.2857, 9.2857, 0.2857) },
	["sandbag_frame__Frame_Rest"] = { "sandbag_frame", "Frame_Rest", "steel", Vector3.new(0.0, 4.8214, -0.0), Vector3.new(13.4643, 9.6429, 3.9286) },
}
--@@PARTS_END@@

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

-- 見た目（上から先に当たったもの）: { 組, 部品の名前のパターン, 色, 材質, つや（Reflectance）, すけ（Transparency）, 影 }
-- 質感（SurfaceAppearance）がある部品は、色 = MeshPart.Color（画像の透明な所に出る）。材質は足音・当たりの音のため
local LOOKS = {
	{ "sandbag", "^Bag$", c(34, 44, 98), Enum.Material.Leather }, -- 写真の紺
	{ "sandbag", "^Bag_Straps$", c(28, 28, 32), Enum.Material.Fabric },
	{ "sandbag", "^Chain$", c(170, 172, 176), Enum.Material.Metal },
	{ "sandbag_frame", "", c(222, 224, 226), Enum.Material.Metal }, -- 白い焼きつけ塗装
	{ "ring", "^Ring_Post_", c(214, 216, 220), Enum.Material.Metal },
	{ "ring", "^Ring_Pad_Red$", c(200, 36, 40), Enum.Material.Leather },
	{ "ring", "^Ring_Pad_Blue$", c(30, 60, 200), Enum.Material.Leather },
	{ "ring", "^Ring_Pad_White", c(236, 236, 232), Enum.Material.Leather },
	{ "ring", "^Ring_Rope_", c(98, 100, 78), Enum.Material.Rubber }, -- 写真のオリーブ色
	{ "ring", "^Ring_Spacer_", c(30, 30, 34), Enum.Material.Fabric },
	{ "locker_block", "^Locker_", c(32, 72, 178), Enum.Material.Metal },
	{ "locker_block", "^LockerTrim$", c(190, 194, 200), Enum.Material.Metal, 0.1 },
	{ "bench", "^Bench_Top$", c(255, 255, 255), Enum.Material.Wood }, -- 木の色は画像のまま（不透明の絵）
	{ "bench", "^Bench_Leg_", c(60, 62, 66), Enum.Material.Metal },
	{ "monitor", "^Monitor_Bezel$", c(24, 24, 26), Enum.Material.SmoothPlastic },
	{ "monitor", "^Monitor_Screen$", c(10, 14, 24), Enum.Material.Glass, 0.12 },
	{ "ThaiPad", "^Pad$", c(200, 40, 44), Enum.Material.Leather },
	{ "ThaiPad", "^Piping$", c(240, 240, 236), Enum.Material.Leather },
	{ "ThaiPad", "^Straps$", c(26, 26, 30), Enum.Material.Fabric },
	{ "FocusMitt", "^Pad$", c(30, 30, 34), Enum.Material.Leather },
	{ "FocusMitt", "^Target$", c(220, 40, 40), Enum.Material.Leather },
	{ "ShinGuard", "^Shell$", c(40, 84, 190), Enum.Material.Leather },
	{ "ShinGuard", "^Straps$", c(26, 26, 30), Enum.Material.Fabric },
	{ "Dumbbell", "^Heads$", c(110, 200, 70), Enum.Material.Rubber },
	{ "Dumbbell", "^Grip$", c(60, 62, 66), Enum.Material.Metal },
	{ "Stool", "^Frame$", c(196, 200, 204), Enum.Material.Metal },
	{ "Stool", "^Seat$", c(240, 238, 232), Enum.Material.Leather },
	{ "Plant", "^Pot$", c(236, 232, 224), Enum.Material.SmoothPlastic },
	{ "Plant", "^Soil$", c(70, 52, 40), Enum.Material.Ground },
	{ "Plant", "^Stem$", c(110, 86, 60), Enum.Material.Wood },
	{ "Plant", "^Leaves$", c(60, 120, 66), Enum.Material.SmoothPlastic, 0.04 },
	{ "Cactus", "^Pot$", c(176, 180, 186), Enum.Material.Metal },
	{ "Cactus", "^Body$", c(74, 112, 84), Enum.Material.SmoothPlastic },
	{ "WallFan", "^Body$", c(236, 236, 232), Enum.Material.SmoothPlastic },
	{ "WallFan", "^Cage$", c(220, 222, 224), Enum.Material.Metal },
	{ "WallFan", "^Blades$", c(200, 216, 230), Enum.Material.SmoothPlastic, 0, 0.15 },
	{ "Clock", "^Rim$", c(36, 38, 42), Enum.Material.SmoothPlastic },
	{ "Clock", "^Face$", c(246, 244, 236), Enum.Material.SmoothPlastic },
	{ "Clock", "^Marks$", c(30, 30, 34), Enum.Material.SmoothPlastic },
	{ "Timer", "^Box$", c(26, 26, 30), Enum.Material.SmoothPlastic },
	{ "Timer", "^Screen$", c(8, 10, 12), Enum.Material.Glass, 0.1 },
	{ "WaterServer", "^Body$", c(240, 240, 238), Enum.Material.SmoothPlastic },
	{ "WaterServer", "^Recess$", c(70, 74, 80), Enum.Material.SmoothPlastic },
	{ "WaterServer", "^Taps$", c(40, 120, 220), Enum.Material.SmoothPlastic },
	{ "WaterServer", "^Bottle$", c(140, 200, 240), Enum.Material.Glass, 0.05, 0.35 },
}

-- 影を落とす物（組の名前か「組/部品」）
local SHADOW = { ["sandbag/Bag"] = true, sandbag_frame = true, ring = true, locker_block = true, bench = true }
local REPLACE = { "sandbag", "sandbag_frame", "locker_block", "bench", "monitor" }
local GYMPROPS = { sandbag = true, sandbag_frame = true, locker_block = true, bench = true, monitor = true, ring = true }
-- 当たりのある部品の名前（GymPlan.SOLID_PARTS と ALWAYS_SOLID_PARTS と同じ。変えたら両方そろえる）
local SOLID_NAMES = { "^Locker_", "^Bench_Top$", "^Counter_Body$", "^Base$", "^Seat$", "^Back$", "^Frame_Post_", "^Ring_Platform$", "^Ring_Mat$" }
local function isSolidName(name)
	for _, pattern in SOLID_NAMES do
		if string.find(name, pattern) then
			return true
		end
	end
	return false
end

local function lookFor(template, name)
	for _, l in LOOKS do
		if l[1] == template and string.find(name, l[2]) then
			return l
		end
	end
	return nil
end

local function run()
	assert(MODEL ~= 0, "MODEL の番号が無い（gym_kit.fbx をアップロードして書く）")
	for kind, maps in IMAGES do
		for name, id in maps do
			assert(id ~= 0, ("画像の番号が無い: %s_%s"):format(kind, name))
		end
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local props = assets and assets:FindFirstChild("GymProps")
	assert(props and props:FindFirstChild("ring"), "ReplicatedStorage.Assets.GymProps.ring が無い（先に build_gym_props.luau を流す）")

	local container = InsertService:LoadAsset(MODEL)
	local found = {}
	for _, d in container:GetDescendants() do
		if d:IsA("MeshPart") then
			found[(string.gsub(d.Name, "%.%d+$", ""))] = d
		end
	end
	-- 大きさ
	local report, bad = {}, 0
	local names = {}
	for name, p in PARTS do
		table.insert(names, name)
		local src = found[name]
		if not src then
			bad += 1
			table.insert(report, name .. " が無い")
		else
			local s, want = src.Size, p[5]
			local tol = function(a, b)
				return math.abs(a - b) <= math.max(0.02, b * 0.02)
			end
			if not (tol(s.X, want.X) and tol(s.Y, want.Y) and tol(s.Z, want.Z)) then
				bad += 1
				table.insert(report, ("%s の大きさ %s（ほしい %s）"):format(name, tostring(s), tostring(want)))
			end
		end
	end
	table.sort(names)
	if bad > 0 then
		container:Destroy()
		return "FAIL（何も変えていない）: " .. table.concat(report, " / ")
	end
	-- 向き: 部品のならびが (x, z, -y) のまま（mode 1）か、上下の軸で 180 度回っているか（mode 2）
	local turn
	for _, rot in { CFrame.identity, CFrame.Angles(0, math.pi, 0) } do
		local ref = found[names[1]]
		local origin = ref.Position - rot:VectorToWorldSpace(PARTS[names[1]][4])
		local ok = true
		for _, name in names do
			local want = origin + rot:VectorToWorldSpace(PARTS[name][4])
			if (found[name].Position - want).Magnitude > 0.05 then
				ok = false
				break
			end
		end
		if ok then
			turn = rot
			break
		end
	end
	if not turn then
		container:Destroy()
		return "FAIL（何も変えていない）: 取りこんだ部品のならびが、設計の向きにも 180 度回した向きにも合わない"
	end

	local function make(name)
		local p = PARTS[name]
		local part = found[name]:Clone()
		for _, child in part:GetChildren() do
			child:Destroy()
		end
		part.Name = p[2]
		part.TextureID = ""
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		part.Massless = true
		part.CastShadow = false
		part.RenderFidelity = Enum.RenderFidelity.Automatic
		part.CollisionFidelity = Enum.CollisionFidelity.Box -- 当たりは外わくの箱（当たりを使うのは Locker_・Bench_Top・Frame_Post_ だけ。ほかは GymProps が当たりなしにする）
		part.CastShadow = SHADOW[p[1]] == true or SHADOW[p[1] .. "/" .. p[2]] == true -- 大きい物だけ影を落とす（小物は影なし・スマホの重さ）
		local look = lookFor(p[1], p[2])
		if look then
			part.Color = look[3]
			part.Material = look[4]
			part.Reflectance = look[5] or 0
			part.Transparency = look[6] or 0
		else
			table.insert(report, "見た目の決まりが無い: " .. name)
		end
		if p[3] and IMAGES[p[3]] then
			local sa = Instance.new("SurfaceAppearance")
			sa.AlphaMode = Enum.AlphaMode.Overlay
			sa.ColorMap = "rbxassetid://" .. IMAGES[p[3]].color
			sa.NormalMap = "rbxassetid://" .. IMAGES[p[3]].normal
			sa.RoughnessMap = "rbxassetid://" .. IMAGES[p[3]].rough
			sa.Parent = part
		end
		part:SetAttribute("KeepLook", true)
		-- 見た目と当たりを分ける（Codex PR #260 P2）: 当たりのある名前の見た目の部品は名前の頭に Look_ をつけ、GymProps が当たりなしにする。
		-- 当たりは、今までの部品の大きさ・置き場所のまま、見えない部品として残す（下の keepHits）
		if GYMPROPS[p[1]] and isSolidName(part.Name) then -- GymProps の見本だけ（小物は GymDecor が当たりなしで置く）
			part.Name = "Look_" .. part.Name
		end
		-- 組の原点を (0, 0, 0) として置く。回っていた取りこみなら、部品も回して設計の向きにもどす
		part.CFrame = CFrame.new(p[4]) * turn
		return part
	end

	-- 組ごとにまとめる
	local groups = {}
	for _, name in names do
		local t = PARTS[name][1]
		groups[t] = groups[t] or {}
		table.insert(groups[t], name)
	end
	local counts = {}
	-- 今までの見本の当たりの部品（Locker_*・Bench_Top・Frame_Post_* など）を、同じ大きさ・同じ置き場所の見えない部品にして新しい Model へ写す。
	-- 試合や移動の当たり（柱の太さ・高さ、ベンチやロッカーの外わく）が今までと 1 つも変わらないようにする
	local function keepHits(old, model, t, visual)
		if not old then
			return 0
		end
		local pivot = old:GetPivot()
		local n = 0
		for _, d in old:GetDescendants() do
			if d:IsA("BasePart") and isSolidName(d.Name) then
				local hit = d:Clone()
				for _, child in hit:GetChildren() do
					child:Destroy()
				end
				local rel = pivot:ToObjectSpace(d.CFrame)
				-- フレームは新しい見本だけ伸ばさない（FinalSize）。今までの見本は GymProps が横に伸ばしていたので、
				-- 柱の横の置き場所は、同じ側の新しい柱（図面の大きさで作った = 伸ばしたあとの場所）にそろえる。太さ・高さ・上下は今までのまま
				if t == "sandbag_frame" and old:GetAttribute("FinalSize") ~= true then
					for _, v in visual do
						if string.find(v.Name, "^Look_Frame_Post_") and math.sign(v.Position.X) == math.sign(rel.Position.X) and math.abs(rel.Position.X) > 0.01 then
							rel = CFrame.new(v.Position.X, rel.Position.Y, v.Position.Z) * rel.Rotation
							break
						end
					end
				end
				hit.CFrame = rel
				hit.Anchored = true
				hit.Transparency = 1
				hit.CastShadow = false
				hit.Massless = true
				hit:SetAttribute("KeepLook", true) -- GymProps が色・すけ具合を上書きしない（見えないまま）
				hit:SetAttribute("GymKitHit", true)
				hit.Parent = model
				n += 1
			end
		end
		return n
	end
	local hits = {}
	-- 1) GymProps の置きかえ
	for _, t in REPLACE do
		local old = props:FindFirstChild(t)
		local model = Instance.new("Model")
		model.Name = t
		local visual = {}
		for _, name in groups[t] or {} do
			local part = make(name)
			part.Parent = model
			table.insert(visual, part)
		end
		hits[t] = keepHits(old, model, t, visual)
		model.WorldPivot = CFrame.identity
		model:SetAttribute("GymKit", "GYM-REAL-001")
		if t == "sandbag_frame" then
			model:SetAttribute("FinalSize", true)
		end
		if old then
			old:Destroy()
		end
		model.Parent = props
		counts[t] = #(groups[t] or {})
	end
	-- 2) リング: 試合の床と当たり（Mat・Platform・Trim）は残し、ほかを入れかえる
	local ring = props.ring
	local trim = ring:FindFirstChild("Ring_Trim", true)
	local base
	if trim then
		base = CFrame.new(trim.Position - Vector3.new(0, trim.Size.Y / 2, 0)) -- ふちの下 = 床（伸ばす前の原点）
	else
		base = CFrame.new(ring:GetPivot().Position)
	end
	for _, d in ring:GetDescendants() do
		if d:IsA("BasePart") and (d:GetAttribute("KeepLook") or string.find(d.Name, "^Ring_Posts$") or string.find(d.Name, "^Ring_Ropes$") or string.find(d.Name, "^Ring_Pad_")) then
			d:Destroy()
		end
	end
	ring.WorldPivot = base
	for _, name in groups.ring or {} do
		local part = make(name)
		part.CFrame = base * part.CFrame
		part.Parent = ring
	end
	ring:SetAttribute("GymKit", "GYM-REAL-001")
	counts.ring = #(groups.ring or {})
	-- 3) 小物（GymKit）
	local old = assets:FindFirstChild("GymKit")
	if old then
		old:Destroy()
	end
	local kit = Instance.new("Folder")
	kit.Name = "GymKit"
	for t, list in groups do
		if not GYMPROPS[t] then
			local model = Instance.new("Model")
			model.Name = t
			for _, name in list do
				make(name).Parent = model
			end
			model.WorldPivot = CFrame.identity
			model.Parent = kit
			counts[t] = #list
		end
	end
	kit.Parent = assets
	container:Destroy()
	local lines = {}
	for t, n in counts do
		table.insert(lines, hits[t] and ("%s=%d（当たり %d）"):format(t, n, hits[t]) or ("%s=%d"):format(t, n))
	end
	table.sort(lines)
	local mode = turn == CFrame.identity and "そのまま" or "180 度回っていた（直して置いた）"
	return ("PASS: 部品 %d・向き %s | %s%s"):format(#names, mode, table.concat(lines, " "), #report > 0 and (" | 注意: " .. table.concat(report, " / ")) or "")
end

return run()
