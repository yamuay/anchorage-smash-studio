--!strict
-- Roblox MaterialVariant 名の定数（AST-MAT-001）。ロジックなし。
-- 正本: docs/ASSET_FIRST_PIPELINE.md の表 / assets/manifest.json（material_variants[].roblox_name）
-- Studio の MaterialService に同名の MaterialVariant を作り、手順は progress.md 参照。

local MaterialCatalog = {
	GymRubberFloor = "GymRubberFloor", -- ジムマット（BaseMaterial: Rubber）
	GymConcreteWall = "GymConcreteWall", -- 腰壁・柱（BaseMaterial: Concrete）
	GymWoodLobby = "GymWoodLobby", -- ロビー木床（BaseMaterial: WoodPlanks）
	GymMetalTrim = "GymMetalTrim", -- リング金具（BaseMaterial: Metal）
}

return table.freeze(MaterialCatalog)
