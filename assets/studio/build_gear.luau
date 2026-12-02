--!nocheck
-- GEAR-REAL-001: ReplicatedStorage.Assets.Gear（プレイヤーの装備のメッシュと質感）を組み立てる Studio 用スクリプト。
-- 実行場所: Roblox Studio の Edit モード（コマンドバーか Studio MCP の execute_luau）。ゲーム実行時には使わない（Rojo 管理外。結果は place に保存する）。
-- 何度流しても Gear を作り直す。番号がそろっていないと、何も変えずに止まる。
--
-- 手順（PC のスレッド）:
--   1. assets/meshes/gear/gear_kit.fbx を Model としてアップロードし、MODEL に番号を書く（メッシュ 8 つ。名前は下の SIZES）
--   2. assets/textures/gear/ の画像（preview_*.jpg を除く 26 枚）を画像としてアップロードし、IMAGES に番号を書く
--   3. このスクリプトを流す → 出力の PASS / FAIL を見る（大きさが合わなければ Gear を作らない）
--   4. Play で、グローブの親指が前（手のひら側）・モンコンのしっぽが後ろに見えるか確かめる。
--      逆なら src/shared/Config.luau の GEAR_REAL.TURN を true、左右が逆（親指が外がわ）なら SWAP_LR を true にする
--   5. place を保存する（Rojo は ReplicatedStorage.Assets を消さない）
-- 向き: 取りこんだメッシュの中では Blender の (x, y, z) = Roblox の (x, z, -y)。見本は回転なし（CFrame.identity）で置く。
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MODEL = 0 -- gear_kit.fbx の Model の番号
local IMAGES = {
	-- 物ごとに normal・rough と、柄の画像。画像の名前 = <物>_<名前>.png
	glove = { normal = 0, rough = 0, plain = 0, star = 0, twotone = 0, wave = 0, bolt = 0 },
	trunks = { normal = 0, rough = 0, plain = 0, side = 0, star = 0, wave = 0, flame = 0 },
	mongkol = { normal = 0, rough = 0, white = 0, gold = 0, black = 0 },
	prajiad = { normal = 0, rough = 0, plain = 0, stripes = 0, checker = 0, gold = 0 },
}
-- メッシュの大きさ（studs・Roblox の向き。assets/meshes/gear/gear_kit.json の roblox_size）。2% まで合えば PASS
local SIZES = {
	Gear_Glove_R = Vector3.new(1.5368, 1.6, 1.7739),
	Gear_Glove_L = Vector3.new(1.5368, 1.6, 1.7739),
	Gear_TrunksWaist = Vector3.new(2.3968, 0.94, 1.3268),
	Gear_TrunksLeg_R = Vector3.new(1.656, 0.96, 1.656),
	Gear_TrunksLeg_L = Vector3.new(1.656, 0.96, 1.656),
	Gear_Mongkol = Vector3.new(1.49, 0.22, 2.03),
	Gear_PraJiad_R = Vector3.new(1.3889, 0.5967, 1.29),
	Gear_PraJiad_L = Vector3.new(1.3889, 0.5967, 1.29),
}
-- 中が見えることがある物（すそが広いトランクス・手首の口）は両面で描く
local DOUBLE = { Gear_TrunksWaist = true, Gear_TrunksLeg_R = true, Gear_TrunksLeg_L = true }

assert(MODEL ~= 0, "MODEL の番号が無い（gear_kit.fbx をアップロードして書く）")
for kind, maps in IMAGES do
	for name, id in maps do
		assert(id ~= 0, ("画像の番号が無い: %s_%s"):format(kind, name))
	end
end

local container = InsertService:LoadAsset(MODEL)
local found = {}
for _, d in container:GetDescendants() do
	if d:IsA("MeshPart") then
		local name = string.gsub(d.Name, "%.%d+$", "")
		found[name] = d
	end
end

local folder = Instance.new("Folder")
folder.Name = "Gear"
local report, bad = {}, 0
for name, want in SIZES do
	local source = found[name]
	if not source then
		bad += 1
		table.insert(report, name .. " が無い → FAIL")
		continue
	end
	local part = source:Clone()
	for _, child in part:GetChildren() do
		child:Destroy()
	end
	part.Name = name
	part.TextureID = ""
	part.Color = Color3.new(1, 1, 1)
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.Massless = true
	part.RenderFidelity = Enum.RenderFidelity.Automatic
	part.CollisionFidelity = Enum.CollisionFidelity.Box
	if DOUBLE[name] then
		local ok = pcall(function()
			part.DoubleSided = true
		end)
		if not ok then
			table.insert(report, name .. ": DoubleSided をスクリプトで変えられない（プロパティで手でチェックする）")
		end
	end
	part.CFrame = CFrame.identity
	local size = part.Size
	local ok = math.abs(size.X - want.X) <= want.X * 0.02 and math.abs(size.Y - want.Y) <= want.Y * 0.02 and math.abs(size.Z - want.Z) <= want.Z * 0.02
	if not ok then
		bad += 1
	end
	table.insert(report, ("%s %.3f, %.3f, %.3f → %s"):format(name, size.X, size.Y, size.Z, if ok then "PASS" else "FAIL"))
	part.Parent = folder
end
container:Destroy()
if bad > 0 then
	folder:Destroy()
	error("Gear を作らなかった: " .. table.concat(report, " / "), 0)
end

local looks = Instance.new("Folder")
looks.Name = "Looks"
looks.Parent = folder
for kind, maps in IMAGES do
	local set = Instance.new("Folder")
	set.Name = kind
	set.Parent = looks
	for name, id in maps do
		if name ~= "normal" and name ~= "rough" then
			local sa = Instance.new("SurfaceAppearance")
			sa.Name = name
			sa.AlphaMode = Enum.AlphaMode.Overlay -- 画像の透明な所 = MeshPart.Color（プレイヤーがえらんだ色）
			sa.ColorMap = "rbxassetid://" .. id
			sa.NormalMap = "rbxassetid://" .. maps.normal
			sa.RoughnessMap = "rbxassetid://" .. maps.rough
			sa.Parent = set
		end
	end
end

local assets = ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
assets.Name = "Assets"
assets.Parent = ReplicatedStorage
local old = assets:FindFirstChild("Gear")
if old then
	old:Destroy()
end
folder.Parent = assets
print("[build_gear] " .. table.concat(report, " / "))
print("[build_gear] Assets.Gear を作った。place を保存する")
