-- TOWN-017: 街の「素材の棚」（docs/harness/MINIATURE_PROMPT.md）。街の見た目の部品に、模型らしい材質を当てる。
-- 見た目だけ: 材質・つや・水の色だけを変える。形・位置・当たり・透明度の切りかえ（夜の窓・吹っ飛んだ建物）にはさわらない。
-- Roblox の内蔵の材質だけを使う（アップロードなし・ダウンロードなし・MaterialService の差しかえなし＝ジムの材質は変わらない）。
-- 数値は Config.FUKUOKA_TOWN.LOOK.MATERIALS。LOOK.ENABLED = false で前と同じ。FukuokaTown.build が、見た目と水を置いたあとに呼ぶ。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local TownMaterials = {}

-- 材質だけを変える。すべり・はね方は変える前のまま（当たりのある自販機・バス停・木の幹もあるため・Codex PR #119 P2。
-- GymProps の applyMaterial と同じ）
local function setMaterial(part: BasePart, material: Enum.Material)
	local physics = part.CustomPhysicalProperties or PhysicalProperties.new(part.Material)
	part.Material = material
	part.CustomPhysicalProperties = physics
end

-- model: FukuokaTown の Model。戻り値: 変えた部品の数
function TownMaterials.apply(model: Instance): number
	local LOOK = Config.FUKUOKA_TOWN.LOOK
	if not (LOOK and LOOK.ENABLED == true) then
		return 0
	end
	local M = LOOK.MATERIALS
	local n = 0
	local visual = model:FindFirstChild("Visual")
	if visual then
		for _, d in ipairs(visual:GetDescendants()) do
			if d:IsA("MeshPart") and not string.find(d.Name, "_Glass_") and not string.find(d.Name, "^Night_") then
				if string.find(d.Name, "^Season_") then
					setMaterial(d, M.LEAVES) -- けばのある木（季節の色は WorldClockService がかける）
					n += 1
				elseif d.TextureID ~= "" then
					setMaterial(d, M.PAINT) -- つや消しの塗装（色は頂点カラー × 質感の画像）
					n += 1
				end
			end
		end
	end
	-- レジンの水: いちばん下の水（Ground.Water）だけを、つやのある Glass にする。上に重ねる色の板（Scenery.WaterTint_*）は
	-- そのまま（両方を Glass にすると、太宰府の池に太陽の光が強く映って白く見えた・Studio の Edit で確認 2026-11-30）
	local ground = model:FindFirstChild("Ground")
	local water = ground and ground:FindFirstChild("Water")
	if water and water:IsA("BasePart") then
		setMaterial(water, M.WATER)
		water.Reflectance = M.WATER_REFLECTANCE
		n += 1
	end
	-- TOWN-LIGHT-001: 平らな地面と砂浜に、内蔵の材質のでこぼこ（ノーマルマップ）を出す。すべり方は変えない（setMaterial）
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 then
			if d.Material == Enum.Material.Concrete and (string.find(d.Name, "^Land_") or string.find(d.Name, "^LandBay_") or string.find(d.Name, "^BayPath_")) then
				setMaterial(d, M.GROUND)
				n += 1
			elseif d.Material == Enum.Material.SmoothPlastic and (string.find(d.Name, "^Beach_S") or string.find(d.Name, "^Coast_Sand")) then
				setMaterial(d, M.SAND)
				n += 1
			end
		end
	end
	return n
end

return TownMaterials
