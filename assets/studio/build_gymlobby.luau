--!nocheck
-- AST-STU-201: ReplicatedStorage.Assets.GymLobby を組み立てる Studio 用スクリプト。
-- 実行場所: Roblox Studio の Edit モード（コマンドバー、または MCP の execute_luau・datamodel_type=Edit）。
-- ゲーム実行時には使わない（Rojo 管理外。結果は rbxl に保存される）。何度実行しても GymLobby を作り直す。
--
-- 前提: assets/meshes/st_a/*.fbx を Roblox にアップロード済みで、assetId が assets/manifest.json の
--       meshes[].roblox_asset_id と一致していること（FBX を作り直したら generate_st_a.py → PATCH で同じ assetId を更新）。
--       MaterialService に MaterialCatalog の 4 つの MaterialVariant があること（AST-MAT-001）。
--
-- 座標（人間の決定 2026-11-18・本物のジムと左右を合わせる）:
--   Unity/CCK (x, y, z) m -> Roblox (-x, y, z) / 0.28 studs。z は同じ（-Z がジム正面）。
--   GymLobby の Pivot = CCK 部屋原点 (0,0,0)。リング中心 CCK (4.2, 0, 2.6) m -> Roblox (-15, 0, 9.29) studs。
--   FBX は 1m = 3.571 studs で取り込まれ、モデルの Pivot は FBX の原点（Ring/Pillars=リング中心の床・GlassShell=部屋原点）。

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local METERS_PER_STUD = 0.28 -- docs（Vault 48）

local ASSET_IDS = {
	Ring = 110726099569720, -- st_a_ring.fbx
	Pillars = 129391600529164, -- st_a_pillars.fbx
	GlassShell = 111061780084940, -- st_a_glass_shell.fbx
}
-- LoadAsset が使えないとき用: ReplicatedStorage.Assets._ImportStage に insert_asset 等で入れたモデル名
local STAGE_NAMES = { Ring = "ST_A_Ring", Pillars = "ST_A_Pillars", GlassShell = "ST_A_GlassShell" }

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local TURQUOISE, YELLOW = c(0x40, 0xCC, 0xC0), c(0xFF, 0xD7, 0x00) -- Config.COLORS
local RED, BLUE, BLACK, WHITE = c(230, 70, 70), c(60, 130, 230), c(24, 24, 28), c(255, 255, 255)
local WARM_WHITE, ROPE_WHITE, GLASS = c(244, 236, 224), c(240, 240, 245), c(150, 215, 230)

-- 名前のパターン -> 見た目。{パターン, Material, MaterialVariant, Color, Transparency, Reflectance}。上から先に当たったものを使う。
-- FBX は色・材質を持ち込まないので、ここで割り当てる。MaterialVariant 名は src/shared/MaterialCatalog.luau と同じ。
local RULES = {
	{ "^Ring_Raised_Black_Platform$", Enum.Material.Rubber, "GymRubberFloor", WHITE },
	{ "^Ring_Dark_Apron$", Enum.Material.Rubber, "GymRubberFloor", WHITE },
	{ "^Ring_Top_Real_Sponsor_Mat_Texture$", Enum.Material.SmoothPlastic, "", TURQUOISE }, -- 対戦床。スポンサー画像なし
	{ "^Ring_Post_0$", Enum.Material.SmoothPlastic, "", RED },
	{ "^Ring_Post_3$", Enum.Material.SmoothPlastic, "", BLUE },
	{ "^Ring_Post_[12]$", Enum.Material.Metal, "GymMetalTrim", BLACK },
	{ "^Ring_%a+_Rope_1$", Enum.Material.SmoothPlastic, "", ROPE_WHITE },
	{ "^Ring_%a+_Rope_[02]$", Enum.Material.SmoothPlastic, "", RED },
	{ "^Z_Pillar_", Enum.Material.WoodPlanks, "GymWoodLobby", WHITE },
	{ "^Front_Glass_Panel_", Enum.Material.Glass, "", GLASS, 0.7, 0.05 },
	{ "^Glass_Double_Door_", Enum.Material.Glass, "", GLASS, 0.7, 0.05 },
	{ "^Front_Glass_Header$", Enum.Material.Metal, "GymMetalTrim", BLACK },
	{ "^Front_Yellow_Reception_Wall_Left$", Enum.Material.SmoothPlastic, "", YELLOW },
	{ "Turquoise", Enum.Material.SmoothPlastic, "", TURQUOISE }, -- Back_Turquoise_Neon_Wall / Front_Right_Turquoise_Return
	{ "^Left_Matte_Wall$", Enum.Material.Concrete, "GymConcreteWall", WARM_WHITE },
	{ "^Back_White_Ring_Wall$", Enum.Material.Concrete, "GymConcreteWall", WARM_WHITE },
}

local function loadSource(key, assets)
	local ok, container = pcall(InsertService.LoadAsset, InsertService, ASSET_IDS[key])
	if ok and container then
		local model = container:FindFirstChildWhichIsA("Model") or container
		return model, "LoadAsset"
	end
	local stage = assets:FindFirstChild("_ImportStage")
	local staged = stage and stage:FindFirstChild(STAGE_NAMES[key])
	assert(staged, ("%s を読み込めない（LoadAsset 失敗・_ImportStage にも %s なし）"):format(key, STAGE_NAMES[key]))
	return staged, "_ImportStage"
end

local function plainCopy(src, name)
	local copy = src:Clone()
	copy.Name = name
	for _, d in ipairs(copy:GetDescendants()) do
		if d:IsA("PackageLink") then
			d:Destroy() -- アセットとの紐づけを外す（組み立て後に編集できるように）
		end
	end
	copy.WorldPivot = src:GetPivot() -- FBX の原点
	return copy
end

local function build()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		assets = Instance.new("Folder")
		assets.Name = "Assets"
		assets.Parent = ReplicatedStorage
	end
	local old = assets:FindFirstChild("GymLobby")
	if old then
		old:Destroy()
	end

	local lobby = Instance.new("Model")
	lobby.Name = "GymLobby"
	local sources = {}
	for _, key in ipairs({ "Ring", "Pillars", "GlassShell" }) do
		local model, via = loadSource(key, assets)
		sources[key] = via
		plainCopy(model, key).Parent = lobby
	end

	-- 配置（本物と左右を合わせる: Roblox x = -Unity x）
	local ringPos = Vector3.new(-4.2 / METERS_PER_STUD, 0, 2.6 / METERS_PER_STUD)
	lobby.GlassShell:PivotTo(CFrame.new(0, 0, 0))
	lobby.Ring:PivotTo(CFrame.new(ringPos))
	lobby.Pillars:PivotTo(CFrame.new(ringPos))

	local parts, unmatched = 0, {}
	for _, p in ipairs(lobby:GetDescendants()) do
		if p:IsA("BasePart") then
			parts += 1
			p.Anchored = true
			p.CanCollide = false -- 見た目専用。当たりは AST-INT-201 の Luau Collider（A6）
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
		end
	end

	lobby.WorldPivot = CFrame.new(0, 0, 0)
	lobby.Parent = assets
	local stage = assets:FindFirstChild("_ImportStage")
	if stage then
		stage:Destroy() -- 取り込み用の一時置き場
	end

	local _, size = lobby:GetBoundingBox()
	return ("GymLobby parts=%d unmatched=[%s] bbox=(%.1f,%.1f,%.1f) via Ring=%s Pillars=%s GlassShell=%s"):format(
		parts,
		table.concat(unmatched, ","),
		size.X,
		size.Y,
		size.Z,
		sources.Ring,
		sources.Pillars,
		sources.GlassShell
	)
end

return build()
