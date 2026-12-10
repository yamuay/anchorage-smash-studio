-- TOWN-036: 1/13 の新しい街の「春日神社」（春日市）の当たりと見た目、太宰府天満宮に足した物（志賀社・手水舎・絵馬堂・楠）の当たり。
-- 計画 docs/proposals/town13_tenmangu/README.md。呼ぶのは TOWN-019 の Town13.luau（Town13.AREAS に "Town13Kasuga" を足すと build が呼ばれる）。
-- Town13Layout.ENABLED が false のときは何も作らない（今の街のまま）。
-- 見た目: ReplicatedStorage.Assets.Town13 の Model「Town13Kasuga」（assets/meshes/town13/t13k_kasuga.fbx・基準点 = 街の基準点）があれば、
--   街の直下の Visual に置き、ここで作る箱は当たりだけ（見えない）にする。無ければ、箱をそのまま色つきで見せる（メッシュのない街と同じやり方）。
-- 天満宮: Assets.Town13 の「Town13DazaifuLandmark」が TOWN-036 の版（中に Town13_Tenmangu_1 がある）のときだけ、足した物の当たりを作る（見えない）。
-- 座標は新しい街の座標（K.w をずらさない）。数は assets/meshes/town13/t13d_kit.json の colliders と同じ（town13_tenmangu_kit.py が確かめる）。
-- お社と鳥居はこわれない（TownSmashService の Brk_ ではない）。新しい Remote・保存・遊びはない。紋・お札・名前の看板なし。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Town13Layout = require(Shared:WaitForChild("Town13Layout"))
local Town13Map = require(Shared:WaitForChild("Town13Map")) -- TOWN-RELAYOUT
local TownKit = require(script.Parent.TownKit)

local rgb = TownKit.rgb

local Town13Kasuga = {}

local RED = rgb(214, 62, 52)
local STONE = rgb(186, 182, 172)
local WOOD = rgb(150, 110, 76)
local WATER = rgb(74, 128, 150)

-- 置き場所（区画の外の空き地。Town13Layout.LOTS に足すのは TOWN-019）
Town13Kasuga.LOT = { x0 = -72.0, x1 = -46.5, z0 = 163.0, z1 = 268.0 }

-- { 名前, x0, x1, y0, y1, z0, z1, 色 }（y = 高さ）
Town13Kasuga.KASUGA = {
	{ "Torii_Pillar", -62.36, -61.64, 0.0, 6.6, 166.64, 167.36, STONE },
	{ "Torii_Pillar", -56.36, -55.64, 0.0, 6.6, 166.64, 167.36, STONE },
	{ "Lantern", -62.7, -62.1, 0.0, 2.1, 173.7, 174.3, STONE },
	{ "Lantern", -55.9, -55.3, 0.0, 2.1, 173.7, 174.3, STONE },
	{ "Lantern", -62.7, -62.1, 0.0, 2.1, 185.7, 186.3, STONE },
	{ "Lantern", -55.9, -55.3, 0.0, 2.1, 185.7, 186.3, STONE },
	{ "Pond_Rim", -70.0, -63.2, 0.0, 0.4, 189.0, 189.6, STONE },
	{ "Pond_Rim", -70.0, -63.2, 0.0, 0.4, 203.4, 204.0, STONE },
	{ "Pond_Rim", -70.0, -69.4, 0.0, 0.4, 189.6, 203.4, STONE },
	{ "Pond_Rim", -63.8, -63.2, 0.0, 0.4, 189.6, 203.4, STONE },
	{ "Pond_Water", -69.4, -63.8, -0.6, 0.1, 189.6, 203.4, WATER },
	{ "Kagura_Stage", -55.2, -48.6, 0.0, 1.4, 191.5, 199.5, WOOD },
	{ "Kagura_Step1", -56.6, -55.2, 0.0, 0.5, 194.5, 196.5, WOOD },
	{ "Kagura_Step2", -55.9, -55.2, 0.0, 0.95, 194.5, 196.5, WOOD },
	{ "Terrace", -71.0, -47.5, 0.0, 1.5, 218.0, 266.0, STONE },
	{ "Steps_1", -61.6, -56.4, 0.0, 0.3, 213.0, 218.0, STONE },
	{ "Steps_2", -61.6, -56.4, 0.0, 0.6, 214.0, 218.0, STONE },
	{ "Steps_3", -61.6, -56.4, 0.0, 0.9, 215.0, 218.0, STONE },
	{ "Steps_4", -61.6, -56.4, 0.0, 1.2, 216.0, 218.0, STONE },
	{ "Steps_5", -61.6, -56.4, 0.0, 1.5, 217.0, 218.0, STONE },
	{ "Lantern", -63.53, -62.87, 1.5, 3.81, 220.67, 221.33, STONE },
	{ "Lantern", -55.13, -54.47, 1.5, 3.81, 220.67, 221.33, STONE },
	{ "Haiden", -64.4, -53.6, 1.5, 7.1, 224.8, 230.4, RED },
	{ "Haiden_Base", -65.0, -53.0, 1.5, 1.95, 224.0, 231.0, STONE },
	{ "Mizugaki", -64.0, -54.0, 1.5, 2.65, 246.25, 246.5, RED },
	{ "Mizugaki", -64.0, -63.75, 1.5, 2.65, 234.5, 246.5, RED },
	{ "Mizugaki", -54.25, -54.0, 1.5, 2.65, 234.5, 246.5, RED },
	{ "Mizugaki", -64.0, -60.4, 1.5, 2.65, 234.5, 234.75, RED },
	{ "Mizugaki", -57.6, -54.0, 1.5, 2.65, 234.5, 234.75, RED },
	{ "Honden_Base", -62.0, -56.0, 1.5, 2.1, 237.0, 245.0, STONE },
	{ "Honden", -61.0, -57.0, 2.1, 4.9, 237.3, 242.4, RED },
	{ "Wakamiya", -70.2, -66.4, 1.5, 3.9, 236.0, 241.6, RED },
	{ "Kusu_Trunk", -66.26, -64.94, 1.5, 5.46, 254.34, 255.66, WOOD },
	{ "Kusu_Trunk", -53.0, -51.8, 1.5, 5.1, 251.4, 252.6, WOOD },
	{ "Kusu_Trunk", -59.57, -58.43, 1.5, 4.92, 260.43, 261.57, WOOD },
}
Town13Kasuga.TENMANGU = {
	{ "Honden_Front", 9.4, 30.6, 0.3, 5.6, 244.0, 248.0, RED },
	{ "Shigasha", -5.0, -0.5, 0.0, 2.6, 196.5, 201.0, WOOD },
	{ "Temizu_Basin", -4.0, -1.5, 0.0, 1.0, 208.25, 209.75, STONE },
	{ "Temizu_Post", -5.05, -4.65, 0.0, 5.83, 206.5, 206.9, STONE },
	{ "Temizu_Post", -5.05, -4.65, 0.0, 5.83, 211.1, 211.5, STONE },
	{ "Temizu_Post", -0.85, -0.45, 0.0, 5.83, 206.5, 206.9, STONE },
	{ "Temizu_Post", -0.85, -0.45, 0.0, 5.83, 211.1, 211.5, STONE },
	{ "Emado_Floor", 37.0, 41.3, 0.0, 0.35, 196.0, 204.0, WOOD },
	{ "Emado_Post", 37.13, 37.57, 0.35, 7.05, 196.13, 196.57, WOOD },
	{ "Emado_Post", 37.13, 37.57, 0.35, 7.05, 199.78, 200.22, WOOD },
	{ "Emado_Post", 37.13, 37.57, 0.35, 7.05, 203.43, 203.87, WOOD },
	{ "Emado_Post", 40.73, 41.17, 0.35, 7.05, 196.13, 196.57, WOOD },
	{ "Emado_Post", 40.73, 41.17, 0.35, 7.05, 199.78, 200.22, WOOD },
	{ "Emado_Post", 40.73, 41.17, 0.35, 7.05, 203.43, 203.87, WOOD },
	{ "Kusu_Trunk", 6.72, 8.28, 0.0, 4.68, 263.72, 265.28, WOOD },
	{ "Kusu_Trunk", 19.66, 21.34, 0.0, 5.04, 266.16, 267.84, WOOD },
	{ "Kusu_Trunk", 32.25, 33.75, 0.0, 4.5, 263.75, 265.25, WOOD },
}

local function lib(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	return assets and assets:FindFirstChild("Town13")
end

local function boxes(K, parent: Instance, list)
	for _, b in ipairs(list) do
		K.box(parent, b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8])
	end
end

-- K = TownKit（TOWN-019 の組み立てが作る）・parent = この区画の Folder。戻り値 = このフォルダに作った部品の数
function Town13Kasuga.build(K: any, parent: Folder): number
	if Town13Layout.ENABLED ~= true then
		return 0
	end
	local l = lib()
	local mesh = l and l:FindFirstChild("Town13Kasuga")
	if mesh and not (mesh:IsA("Model") or mesh:IsA("BasePart")) then
		mesh = nil
	end
	local landmark = l and l:FindFirstChild("Town13DazaifuLandmark")
	local tenmangu = landmark ~= nil and landmark:FindFirstChild("Town13_Tenmangu_1", true) ~= nil
	local mesh0 = K.meshMode
	local ok, err = pcall(function()
		K.meshMode = mesh ~= nil
		boxes(K, K.folder(parent, "Kasuga"), Town13Kasuga.KASUGA)
		if tenmangu then
			K.meshMode = true -- 見た目は Town13DazaifuLandmark の中にある
			boxes(K, K.folder(parent, "Tenmangu"), Town13Kasuga.TENMANGU)
		end
	end)
	K.meshMode = mesh0
	if not ok then
		error(err, 0)
	end
	if mesh then
		-- 置き場所は街（FukuokaTown）の直下の Visual（Town13Dazaifu と同じ）
		local town = parent.Parent or parent
		local visual = town:FindFirstChild("Visual") or K.folder(town, "Visual")
		local m = mesh:Clone()
		-- TOWN-RELAYOUT: 街の基準点に作ってあるメッシュに、春日の地区のずれをまるごと足す（Codex PR #322 P1）
		local dx, dz = Town13Map.offsetOf("kasuga")
		m:PivotTo(CFrame.new(K.wr(dx, 0, dz)))
		m.Parent = visual
	end
	local n = 0
	for _, d in ipairs(parent:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

return Town13Kasuga
