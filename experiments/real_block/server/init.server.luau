--!strict
-- TOWN-018 段階 A: 実物大の「測る台」を組み立てる（床・縁石・建物の当たりの箱と、窓の部品のくり返し）。
-- Studio で、Workspace の属性 RealBlockTest = true のときだけ動く。今のゲームの place には入れない（default.project.json に入っていない）。
-- 保存・Remote・戦い・公開なし。光は今のゲームの昼（Config.LIGHTING・雲はなし）と同じ値を、real_block.project.json の Lighting に書いてある（計画 6 章）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

if not RunService:IsStudio() or Workspace:GetAttribute("RealBlockTest") ~= true then
	return
end

-- 今のゲームのコードが入っていたら、何もしない（2026-12-01: Rojo のプラグインが、開いただけで今のゲームのサーバーにつながり、
-- ゲームのコードをこの place に入れた。別のファイルで開くだけでは分けられない）
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
if
	game.PlaceId ~= 0
	or ServerScriptService:FindFirstChild("Server")
	or ReplicatedStorage:FindFirstChild("Shared")
	or StarterPlayer.StarterPlayerScripts:FindFirstChild("Client")
then
	warn("[RealBlock] 今のゲームの place か、ゲームのコードが入った place なので、試作を作らない（Play を止めて、Rojo の接続を切ってから開き直す）")
	return
end

local Spec = require(ReplicatedStorage:WaitForChild("RealBlock"):WaitForChild("RealBlockSpec"))

local root = Instance.new("Folder")
root.Name = "RealTenjinBlock"

local function box(name: string, size: Vector3, center: Vector3, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = CFrame.new(center)
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local colliders = Instance.new("Folder")
colliders.Name = "Colliders"
colliders.Parent = root

local road, walk, curb = Spec.ROAD_WIDTH, Spec.SIDEWALK_WIDTH, Spec.CURB_HEIGHT
-- 窓の列と行を先に決め、床を建物に合わせる（床より建物が長いと、はしで落ちる・Codex PR #123 P2）。境界（BOUNDS）に入る数までにする
local function countAttribute(name: string, default: number): number
	local value = Workspace:GetAttribute(name)
	if type(value) ~= "number" or value ~= value then
		return default
	end
	return math.floor(math.clamp(value, 1, Spec.MAX_MODULES))
end
local maxWidth = (Spec.BOUNDS.max.X - Spec.BOUNDS.min.X) - 2 * Spec.END_MARGIN
local maxColumns = math.max(1, math.floor(maxWidth / Spec.BAY))
local wantedColumns = countAttribute("RealBlockColumns", Spec.DEFAULT_COLUMNS)
local wantedRows = countAttribute("RealBlockRows", Spec.DEFAULT_ROWS)
local columns = math.min(wantedColumns, maxColumns)
local rows = math.min(wantedRows, Spec.MAX_ROWS, math.floor(Spec.MAX_MODULES / columns))
if columns ~= wantedColumns or rows ~= wantedRows then
	warn(("[RealBlock] 境界と置く数の上限に合わせて、%d 列 × %d 行を %d 列 × %d 行にへらした"):format(wantedColumns, wantedRows, columns, rows))
end
local width = columns * Spec.BAY
local height = Spec.GROUND_FLOOR + rows * Spec.FLOOR
local L = math.max(Spec.LENGTH, width + 2 * Spec.END_MARGIN)
local THICK = 4
-- 車道（上の面 = 0）。まん中が Z = 0
box("Road", Vector3.new(L, THICK, road), Vector3.new(0, -THICK / 2, 0), Color3.fromRGB(70, 70, 72), Enum.Material.Asphalt, colliders)
-- 歩道（両がわ・縁石の高さだけ高い）。建物の下まで 1 枚でのばし、継ぎ目を作らない
for _, side in { -1, 1 } do
	local walkWidth = walk + (if side == -1 then Spec.BUILDING_DEPTH else 0)
	local z = side * (road / 2 + walkWidth / 2)
	local name = if side == -1 then "Sidewalk_North" else "Sidewalk_South"
	box(name, Vector3.new(L, THICK + curb, walkWidth), Vector3.new(0, (curb - THICK) / 2, z), Color3.fromRGB(150, 146, 138), Enum.Material.Pavement, colliders)
end

-- 建物（-Z の側）: 1 階は箱だけ、2 階から上は窓の部品。当たりは 1 つの箱（正面 = 歩道のはし）
local frontZ = -(road / 2 + walk)
local shell = box("Building", Vector3.new(width, height, Spec.BUILDING_DEPTH), Vector3.new(0, curb + height / 2, frontZ - Spec.BUILDING_DEPTH / 2), Color3.fromRGB(176, 160, 138), Enum.Material.Concrete, colliders)
shell.CastShadow = false
shell.Transparency = 1 -- 当たりだけ。見えると、窓のくぼみ（箱の面より奥）がかくれる

local visual = Instance.new("Folder")
visual.Name = "Visual"
visual.Parent = root
-- 1 階は、段階 A では見た目だけの箱（当たりは上の shell）
local base = box("GroundFloor", Vector3.new(width, Spec.GROUND_FLOOR, Spec.BUILDING_DEPTH), Vector3.new(0, curb + Spec.GROUND_FLOOR / 2, frontZ - Spec.BUILDING_DEPTH / 2), Color3.fromRGB(120, 112, 102), Enum.Material.Concrete, visual)
base.CanCollide, base.CanTouch, base.CanQuery = false, false, false
local placed = 0
local assets = ReplicatedStorage:FindFirstChild("RealBlockAssets")
local template = assets and assets:FindFirstChild("window_a")
if template and template:IsA("MeshPart") then
	-- 部品の基準点 = 正面の下のまん中（正面は +Z を向く）。当たりの箱より 0.05 手前に出して、箱の面と重ならないようにする
	for row = 0, rows - 1 do
		for column = 0, columns - 1 do
			local part = template:Clone()
			local x = (column + 0.5) * Spec.BAY - width / 2
			local y = curb + Spec.GROUND_FLOOR + row * Spec.FLOOR
			part:PivotTo(CFrame.new(x, y, frontZ + Spec.MODULE_FRONT))
			part.Parent = visual
			placed += 1
		end
	end
else
	warn("[RealBlock] ReplicatedStorage.RealBlockAssets.window_a がない（Edit で assets/studio/build_real_block.luau を流す）")
end

-- 歩道に出る場所
local spawn = Instance.new("SpawnLocation")
spawn.Name = "RealBlockSpawn"
spawn.Anchored = true
spawn.Neutral = true
spawn.Size = Vector3.new(6, 0.2, 6)
spawn.CFrame = CFrame.lookAt(Vector3.new(0, curb + 0.1, road / 2 + walk / 2), Vector3.new(0, curb + 0.1, 0))
spawn.Transparency = 1
spawn.CanCollide = false
spawn.Parent = root

root:SetAttribute("ModuleCount", placed)
root:SetAttribute("BoundsMin", Spec.BOUNDS.min)
root:SetAttribute("BoundsMax", Spec.BOUNDS.max)
root.Parent = Workspace
print(("[RealBlock] 窓の部品 %d 個（%d 列 × %d 行）"):format(placed, columns, rows))
