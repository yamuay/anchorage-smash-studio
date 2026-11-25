--!nocheck
-- TOWN-001: ReplicatedStorage.Assets.FukuokaTown（福岡の街の見た目・エリアごとの Model）を組み立てる Studio 用スクリプト。
-- 実行場所: Roblox Studio の Edit モード（コマンドバー、または MCP の execute_luau・datamodel_type=Edit）。
-- ゲーム実行時には使わない（Rojo 管理外。結果は rbxl に保存される）。何度実行しても FukuokaTown を作り直す。
--
-- 前提: assets/meshes/town/town_*.fbx（assets/blender/build_fukuoka_town.py が書き出す）を Roblox にアップロード済みで、
--   assetId が assets/manifest.json と一致。色は頂点カラーに焼いてあるので、ここでは Color を白・材質を SmoothPlastic にするだけ。
-- 向き: この Model の中では、x = 街の x・z = -（街の z）。Roblox の位置 = 街の基準点 + (x, y, z)。
-- 置き方: 各 FBX に入れた原点の目印（Origin_Marker_*）が街の原点。目印が (0, 0, 0) に来るように部品を動かしてから目印を消し、
--   Model の基準点（WorldPivot）を原点にする。実行時は FukuokaTown.luau が、街の基準点へ PivotTo で置く（当たりは Luau の部品）。

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ASSET_IDS = {
	Ground = 120999485431227, -- v3（天神・博多駅・百道は PLATEAU の道路・2026-11-23）。v2: 137957947827169・v1: 97909099794365
	Plaza = 136740924153226,
	Tenjin = 130412991723447, -- TOWN-006 v5（季節で色が変わる木の葉を Season へ移した・2026-11-25）。v4: 104802861878875。TOWN-003 v4（壁の向きを面の頂点の順から・2026-11-23）。v3: 110239188253807・v2: 72737050184786・v1: 124903339649369
	Hakata = 96783217548841, -- v3（博多駅のまわりを PLATEAU に・2026-11-23）。v2: 83121416890505・v1: 98494678038758
	OhoriMomochi = 128469003397074, -- TOWN-006 v4（季節の葉を Season へ・2026-11-25）。v3: 126855782795092。v3（百道のオフィス街を PLATEAU に・2026-11-23）。v2: 108106744924152・v1: 126547563328668
	DazaifuHoman = 100448809614322, -- TOWN-006 v5（季節の葉を Season へ・2026-11-25）。v4: 77630638884711。v4（宝満山を国土地理院の標高データの形に・2026-11-23）。v3: 140500204769840・v2: 122279538760492・v1: 89289935671880
	-- TOWN-006 段階 2: 季節で色が変わる木の葉（Season_Sakura・Season_Maple・Season_Plum の 3 メッシュ・街ぜんたい）。頂点カラーは白に近い色で、
	-- 実行時に WorldClockService が MeshPart.Color（季節の色）をかける。質感の画像は貼らない
	Season = 100459117519482, -- v1（2026-11-25）
	-- TOWN-006 段階 3: 夜の窓の灯りの重ね板（Night_Windows・街ぜんたいで 1 メッシュ・白に近い色）。昼は見せず（Transparency 1）、
	-- 夕方と夜だけ WorldClockService が光って見える色にする。影なし・質感の画像は貼らない
	Night = 82272688510269, -- v1（2026-11-25）
}

-- TOWN-003: 質感の画像（assets/textures/town/town_atlas.png・assetType Image）。UV を持つ書き出し（v2 以降）のエリアだけに貼る。
-- UV の無い古いエリアに貼ると、色がおかしくなる（絵の左上の 1 点を拾う）ので貼らない
local ATLAS_ID = "rbxassetid://88562027510943" -- v2（黒い格子・鏡のガラス・2026-11-23）。v1: rbxassetid://125968903864743
local TEXTURED = { Ground = true, Tenjin = true, Hakata = true, OhoriMomochi = true, DazaifuHoman = true }

local function build()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		assets = Instance.new("Folder")
		assets.Name = "Assets"
		assets.Parent = ReplicatedStorage
	end
	local old = assets:FindFirstChild("FukuokaTown")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "FukuokaTown"

	local report = {}
	for area, id in pairs(ASSET_IDS) do
		local container = InsertService:LoadAsset(id)
		local source = container:FindFirstChildWhichIsA("Model") or container
		local model = Instance.new("Model")
		model.Name = area
		local marker
		for _, d in ipairs(source:GetDescendants()) do
			if d:IsA("BasePart") and string.find(d.Name, "^Origin_Marker") then
				marker = d
			end
		end
		assert(marker, area .. ": 原点の目印（Origin_Marker）が無い")
		local offset = marker.Position
		local parts, tris = 0, 0
		for _, d in ipairs(source:GetDescendants()) do
			if d:IsA("BasePart") and d ~= marker then
				local p = d:Clone()
				p.Name = string.gsub(p.Name, "%.%d+$", "")
				-- 取り込んだ FBX は、街の座標から見て上下の軸のまわりに 180 度回っている（Studio で確認 2026-11-23）。ここで戻す
				p.CFrame = CFrame.Angles(0, math.pi, 0) * (d.CFrame - offset)
				p.Anchored = true
				p.CanCollide = false -- 見た目専用。当たりは Luau の部品
				p.CanQuery = false
				p.CanTouch = false
				p.Color = Color3.new(1, 1, 1) -- 色は頂点カラー
				p.Material = Enum.Material.SmoothPlastic
				if TEXTURED[area] then
					p.TextureID = ATLAS_ID -- 頂点カラー × 質感の画像（Studio で確認 2026-11-23）
				end
				local glass = string.find(p.Name, "_Glass_") ~= nil
				p.Reflectance = glass and 0.18 or 0
				p.CastShadow = (not glass) and area ~= "Ground" and area ~= "Night"
				if area == "Night" then
					p.Transparency = 1 -- 昼は見せない（夕方と夜に WorldClockService が見せる）
				end
				pcall(function()
					p.CollisionFidelity = Enum.CollisionFidelity.Box
				end)
				pcall(function()
					p.RenderFidelity = Enum.RenderFidelity.Precise -- まとめた大きなメッシュが、遠くでつぶれないように
				end)
				p.Parent = model
				parts += 1
			end
		end
		model.WorldPivot = CFrame.new(0, 0, 0)
		model.Parent = folder
		container:Destroy()
		table.insert(report, string.format("%s parts=%d offset=(%.2f,%.2f,%.2f)", area, parts, offset.X, offset.Y, offset.Z))
	end
	folder.Parent = assets
	table.sort(report)
	return table.concat(report, "\n")
end

return build()
