--!nocheck
-- TOWN-018 段階 A: 実物大の街の部品を読みこみ、ReplicatedStorage.RealBlockAssets を作る（Edit モード・Studio 用）。
-- 今のゲームの place では動かない: RealBlockTest = true の属性があり、place が保存されていないローカルのファイル（PlaceId = 0）のときだけ。
-- 前提: assets/meshes/real_block/window_a.fbx と assets/textures/real_block/window_a_*.png がアップロード済み（番号は assets/manifest.json と同じ）。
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

local MODULES = {
	window_a = {
		model = 105057018829958,
		color = "rbxassetid://117168108241469",
		normal = "rbxassetid://131771918458900",
		roughness = "rbxassetid://87797837034468",
		metalness = "rbxassetid://108507172369982",
		size = Vector3.new(9.286, 12.143, 1.679), -- Blender で測った外わく（はば・高さ・おくゆき。window_a.json の x・z・y）
		-- 正面の下のまん中が、メッシュの外わくのまん中から見てどこにあるか（Blender: 正面 = y 0・台の出っぱり -0.07 m・うら +0.40 m）
		frontFromCenter = (0.40 - 0.07) / 2 / 0.28,
	},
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
	appearance.ColorMap, appearance.NormalMap = info.color, info.normal
	appearance.RoughnessMap, appearance.MetalnessMap = info.roughness, info.metalness
	appearance.Parent = part
	-- 取りこんだ大きさと向きを、Blender の値と比べる（±2%・計画の段階 A の条件）
	local size = part.Size
	local ok = math.abs(size.X - info.size.X) <= info.size.X * 0.02
		and math.abs(size.Y - info.size.Y) <= info.size.Y * 0.02
		and math.abs(size.Z - info.size.Z) <= info.size.Z * 0.02
	table.insert(report, ("%s size=%.3f, %.3f, %.3f（予定 %.3f, %.3f, %.3f）→ %s rotation=%s"):format(name, size.X, size.Y, size.Z, info.size.X, info.size.Y, info.size.Z, if ok then "PASS" else "FAIL", tostring(source.CFrame.Rotation)))
	-- 向き: 正面（Blender の -Y）が Roblox の +Z を向くようにする。取りこんだ FBX は上下の軸で 180 度回っている
	-- （街のメッシュと同じ・build_fukuoka_town.luau）。基準点 = 正面の下のまん中（実行時は PivotTo で置く）
	part.CFrame = CFrame.Angles(0, math.pi, 0) * source.CFrame.Rotation
	part.PivotOffset = part.CFrame:ToObjectSpace(CFrame.new(0, -info.size.Y / 2, info.frontFromCenter))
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
