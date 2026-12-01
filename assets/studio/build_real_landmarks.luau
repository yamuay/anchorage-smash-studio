--!nocheck
-- TOWN-018 段階 J: 今の街のために作って上げてある、福岡市内のランドマークを、試作の place に読みこむ（新しいアップロードなし）。
-- 実行場所: 試作の place の Edit だけ（コマンドバー、または MCP の execute_luau・datamodel_type=Edit）。今のゲームの place では止まる。
-- 番号と画像は assets/studio/build_fukuoka_town.luau と同じ。片方を変えたら、もう片方も変える。
-- 作る物: ReplicatedStorage.RealBlockLandmarks.<名前>（Model）。基準点 = 足もとのまん中（y = 0）。X = 街の x・Z = -（街の z）。
-- 部品は見た目だけ（当たりなし）。当たりは StageJ が LandmarkColliders.json（assets/blender/landmark_colliders.py）から作る。
-- TownX・TownZ（Model の属性）= 基準点の、街の座標。当たりの位置を合わせるために使う。大きさは、StageJ が置くときに変える。
-- 名前・ロゴは入っていない。神社とお寺は、戦いに使わない決まり（TOWN-015）なので、五重の塔は見るだけ（下の箱だけぶつかる）。

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local GAME_PLACE_ID = 99163873058291

local function assertSafePlace()
	assert(Workspace:GetAttribute("RealBlockTest") == true and game.PlaceId ~= GAME_PLACE_ID, "試作の place ではない")
	assert(
		game.PlaceId == 0 or game.PlaceId == Workspace:GetAttribute("RealBlockPhonePlaceId"),
		"認められた試作の place ではない"
	)
	assert(
		not ServerScriptService:FindFirstChild("Server")
			and not ReplicatedStorage:FindFirstChild("Shared")
			and not StarterPlayer.StarterPlayerScripts:FindFirstChild("Client"),
		"ゲームのコードが入った place なので、何もしない"
	)
end
assertSafePlace()

local ATLAS_ID = "rbxassetid://95426242852773"
local BAKED_MAPS = { "rbxassetid://80126162381558", "rbxassetid://139656413772622", "rbxassetid://92740794798803" }
local SOURCES = {
	{ id = 117038782770684, baked = false }, -- Breakables
	{ id = 135296958811897, baked = true }, -- BreakablesBaked
	{ id = 105304073728529, baked = true }, -- Landmarks（五重の塔だけ使う）
}
-- 名前 = 使う部品の id（Brk_<id>）
local GROUPS = {
	seatower = { "seatower" },
	dome = { "dome" },
	mall = { "mall" },
	museum = { "museum" },
	porttower = { "tower" },
	market = { "market" },
	station = { "station" },
	one = { "tl_OneBldg" },
	twin = { "tl_DaimyoGC_A", "tl_DaimyoGC_B" },
	canal = { "canal1", "canal2", "canal3", "canal4" },
	yagura = { "yagura" },
	terminal = { "terminal" },
	ctower = { "ctower" },
}
local groupOf = { ["Landmark_Plaza"] = "pagoda" }
for group, ids in GROUPS do
	for _, id in ids do
		groupOf["Brk_" .. id] = group
	end
end

local models = {}
for _, source in SOURCES do
	local container = InsertService:LoadAsset(source.id)
	local marker
	for _, d in container:GetDescendants() do
		if d:IsA("BasePart") and string.find(d.Name, "^Origin_Marker") then
			marker = d
		end
	end
	assert(marker, source.id .. ": 原点の目印（Origin_Marker）が無い")
	for _, d in container:GetDescendants() do
		if d:IsA("MeshPart") and d ~= marker then
			local name = string.gsub(d.Name, "%.%d+$", "")
			local key = string.gsub(name, "_%d+$", "")
			local glass = string.find(key, "_Glass$") ~= nil
			key = string.gsub(string.gsub(key, "_Glass$", ""), "_L[mk]$", "")
			local group = groupOf[key]
			if group then
				local p = d:Clone()
				for _, child in p:GetChildren() do
					child:Destroy()
				end
				p.Name = name
				-- 取り込んだ FBX は、上下の軸のまわりに 180 度回っている。街の組み立てと同じように戻す
				p.CFrame = CFrame.Angles(0, math.pi, 0) * (d.CFrame - marker.Position)
				p.Anchored = true
				p.CanTouch = false
				p.CanCollide = false
				p.CanQuery = false
				p.Color = Color3.new(1, 1, 1) -- 色は頂点カラーか、焼いた画像
				p.Material = if glass then Enum.Material.SmoothPlastic else Enum.Material.Concrete
				p.Reflectance = if glass then 0.18 else 0
				p.CastShadow = not glass
				p.CollisionFidelity = Enum.CollisionFidelity.Box
				p.RenderFidelity = Enum.RenderFidelity.Automatic
				if source.baked then
					p.TextureID = ""
					local sa = Instance.new("SurfaceAppearance")
					sa.ColorMap, sa.NormalMap, sa.RoughnessMap = BAKED_MAPS[1], BAKED_MAPS[2], BAKED_MAPS[3]
					sa.Parent = p
				else
					p.TextureID = ATLAS_ID
				end
				local model = models[group]
				if not model then
					model = Instance.new("Model")
					model.Name = group
					models[group] = model
				end
				p.Parent = model
			end
		end
	end
	container:Destroy()
end

local folder = Instance.new("Folder")
folder.Name = "RealBlockLandmarks"
local report = {}
local wanted = { "pagoda" }
for group in GROUPS do
	table.insert(wanted, group)
end
table.sort(wanted)
for _, group in wanted do
	local model = models[group]
	if not model then
		folder:Destroy()
		error(group .. ": 部品が見つからない", 0)
	end
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, p in model:GetChildren() do
		local c, s = p.CFrame, p.Size / 2
		local e = Vector3.new(
			math.abs(c.RightVector.X) * s.X + math.abs(c.UpVector.X) * s.Y + math.abs(c.LookVector.X) * s.Z,
			math.abs(c.RightVector.Y) * s.X + math.abs(c.UpVector.Y) * s.Y + math.abs(c.LookVector.Y) * s.Z,
			math.abs(c.RightVector.Z) * s.X + math.abs(c.UpVector.Z) * s.Y + math.abs(c.LookVector.Z) * s.Z
		)
		lo, hi = lo:Min(c.Position - e), hi:Max(c.Position + e)
	end
	model.WorldPivot = CFrame.new((lo.X + hi.X) / 2, 0, (lo.Z + hi.Z) / 2)
	model:SetAttribute("TownX", model.WorldPivot.X)
	model:SetAttribute("TownZ", -model.WorldPivot.Z)
	model.Parent = folder
	local size = hi - lo
	table.insert(report, string.format("%s: 部品 %d・%.1f × %.1f × 高さ %.1f（下 %.1f）", group, #model:GetChildren(), size.X, size.Z, hi.Y, lo.Y))
end

-- 読みこみの間に、ゲームのコードが入っていないか、もう一度確かめてから置く
local safe, reason = pcall(assertSafePlace)
if not safe then
	folder:Destroy()
	error(reason, 0)
end
local old = ReplicatedStorage:FindFirstChild("RealBlockLandmarks")
if old then
	old:Destroy()
end
folder.Parent = ReplicatedStorage
return table.concat(report, "\n")
