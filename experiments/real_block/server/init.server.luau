--!strict
-- TOWN-018: Workspace の属性 RealBlockStage が "A" なら段階 A の「測る台」（床・縁石・箱・窓のくり返し）、"C" なら段階 C の約 50 m の通り（StageC）、
-- "J" なら段階 J の、1/13 のビルを飛び回る街（StageJ）、
-- ほかは段階 B（建物 1 棟・1 階の店・屋上のふち・歩道と車道・車）を組み立てる。当たりは、どちらも単純な箱だけ。
-- 動くのは、属性 RealBlockTest = true で、次のどちらかのときだけ:
--   (1) Studio で開いた、保存していないローカルのファイル（PlaceId = 0）
--   (2) オーナーが認めた、非公開の実機テスト用の place。その PlaceId を、place の中の属性 RealBlockPhonePlaceId に書く
--       （まだ公開していない place の番号なので、Git には書かない）。今のゲームの place の番号は、書いてあっても断る
-- 今のゲームの place には入れない（default.project.json に入っていない）。
-- 保存・Remote・戦い・公開なし。光は今のゲームの昼（Config.LIGHTING・雲はなし）と同じ値を、real_block.project.json の Lighting に書いてある（計画 6 章）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GAME_PLACE_ID = 99163873058291 -- 今のゲーム（ここでは、決して動かさない）
if Workspace:GetAttribute("RealBlockTest") ~= true or game.PlaceId == GAME_PLACE_ID then
	return
end
local phonePlaceId = Workspace:GetAttribute("RealBlockPhonePlaceId")
local isLocalFile = RunService:IsStudio() and game.PlaceId == 0
local isPhonePlace = type(phonePlaceId) == "number" and phonePlaceId > 0 and game.PlaceId == phonePlaceId
if not isLocalFile and not isPhonePlace then
	warn("[RealBlock] 認められた place ではないので、試作を作らない")
	return
end

-- 今のゲームのコードが入っていたら、何もしない（2026-12-01: Rojo のプラグインが、開いただけで今のゲームのサーバーにつながり、
-- ゲームのコードをこの place に入れた。別のファイルで開くだけでは分けられない）
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
if
	ServerScriptService:FindFirstChild("Server")
	or ReplicatedStorage:FindFirstChild("Shared")
	or StarterPlayer.StarterPlayerScripts:FindFirstChild("Client")
then
	warn("[RealBlock] ゲームのコードが入った place なので、試作を作らない（Play を止めて、Rojo の接続を切ってから開き直す）")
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
local visual = Instance.new("Folder")
visual.Name = "Visual"
visual.Parent = root
local placed = 0
local assets = ReplicatedStorage:FindFirstChild("RealBlockAssets")

local missing: { [string]: boolean } = {} -- 同じ部品の知らせは 1 回だけ

local function put(name: string, cf: CFrame, scale: number?): boolean
	local template = assets and assets:FindFirstChild(name)
	if not template or not template:IsA("MeshPart") then
		if not missing[name] then
			missing[name] = true
			warn(("[RealBlock] ReplicatedStorage.RealBlockAssets.%s がない（Edit で assets/studio/build_real_block.luau を流す）"):format(name))
		end
		return false
	end
	local part = template:Clone()
	if scale then -- 大きさを変えるときは、基準点も同じ割合で動かす
		part.Size *= scale
		part.PivotOffset = part.PivotOffset.Rotation + part.PivotOffset.Position * scale
	end
	part:PivotTo(cf)
	part.Parent = visual
	placed += 1
	return true
end

-- 見た目だけの箱（当たりなし）
local function shape(name: string, size: Vector3, center: Vector3, color: Color3)
	local p = box(name, size, center, color, Enum.Material.Concrete, visual)
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
end

-- 出る場所を作り、数と境界を書いて、Workspace に出す（どの段階でも最後に 1 回）
local function finish(label: string, bounds: { min: Vector3, max: Vector3 }, spawnCFrame: CFrame?)
	-- 歩道に出る場所
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "RealBlockSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Size = Vector3.new(6, 0.2, 6)
	spawn.CFrame = spawnCFrame or CFrame.lookAt(Vector3.new(0, curb + 0.1, road / 2 + walk / 2), Vector3.new(0, curb + 0.1, 0))
	spawn.Transparency = 1
	spawn.CanCollide = false
	-- METAVERSE-HP-001: 出たときの青い泡（ForceField・ふつうは 10 秒）を出さない。当たらない時間はサーバーが決める（ひと休みのあと 3 秒）
	spawn.Duration = 0
	spawn.Parent = root

	-- METAVERSE-SIZE-001: 実寸の街（段階 A・B・C）のふちに、見えない当たりだけのかべを 4 まい立てる。
	-- 13 倍で W を押したままジャンプすると、屋上（奥行き 32）を飛びこえて街の外へ落ちたため（2026-12-13 の 1 人 Play）。
	-- 置く所は、当たりの部品ぜんぶの外わく（x・z）のすぐ外。高さは 13 倍の 3 段ジャンプでもこえない 2000。
	-- CanQuery = false: カメラのよけと、13 倍になれるかの調べ（GetPartBoundsInBox）には入れない
	if Workspace:GetAttribute("RealBlockStage") ~= "J" then
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, part in colliders:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide then
				local half = part.Size / 2
				local c = part.Position
				x0, x1 = math.min(x0, c.X - half.X), math.max(x1, c.X + half.X)
				z0, z1 = math.min(z0, c.Z - half.Z), math.max(z1, c.Z + half.Z)
			end
		end
		if x0 < x1 and z0 < z1 then
			local HEIGHT, THICK, BOTTOM = 2000, 4, -20
			local midY = BOTTOM + HEIGHT / 2
			local width, depth = x1 - x0 + THICK * 2, z1 - z0 + THICK * 2
			local walls = {
				{ Vector3.new(width, HEIGHT, THICK), Vector3.new((x0 + x1) / 2, midY, z0 - THICK / 2) }, -- 北
				{ Vector3.new(width, HEIGHT, THICK), Vector3.new((x0 + x1) / 2, midY, z1 + THICK / 2) }, -- 南
				{ Vector3.new(THICK, HEIGHT, depth), Vector3.new(x0 - THICK / 2, midY, (z0 + z1) / 2) }, -- 西
				{ Vector3.new(THICK, HEIGHT, depth), Vector3.new(x1 + THICK / 2, midY, (z0 + z1) / 2) }, -- 東
			}
			for i, w in walls do
				local wall = box("EdgeWall" .. i, w[1], w[2], Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, colliders)
				wall.Transparency = 1
				wall.CastShadow = false
				wall.CanTouch = false
				wall.CanQuery = false
			end
		end
	end

	root:SetAttribute("ModuleCount", placed)
	root:SetAttribute("BoundsMin", bounds.min)
	root:SetAttribute("BoundsMax", bounds.max)
	root.Parent = Workspace
	print(("[RealBlock] 段階 %s: 部品 %d 個"):format(label, placed))
	-- METAVERSE-SIZE-001: 実寸の街（段階 A・B・C）だけ、1 倍と 13 倍の切りかえを使う。1/13 の段階 J では使わない
	if Workspace:GetAttribute("RealBlockStage") ~= "J" then
		local SizeService = require(script:WaitForChild("SizeService")) :: any
		SizeService.start(Spec)
		-- METAVERSE-HP-001: HP と戦い・あんしん区画・ジムの出口（実寸の街だけ）
		local FightService = require(script:WaitForChild("FightService")) :: any
		FightService.start(Spec, SizeService, spawn.CFrame, root)
	end
end

if Workspace:GetAttribute("RealBlockStage") == "C" then
	local StageC = require(script:WaitForChild("StageC")) :: any
	StageC.build({ spec = Spec, box = box, put = put, shape = shape, colliders = colliders })
	finish("C", Spec.STAGE_C.BOUNDS)
	return
end

if Workspace:GetAttribute("RealBlockStage") == "J" then
	local StageJ = require(script:WaitForChild("StageJ")) :: any
	local bounds, spawnCFrame = StageJ.build({ spec = Spec, box = box, put = put, shape = shape, colliders = colliders, visual = visual })
	finish("J", bounds, spawnCFrame)
	return
end

-- 窓の列と行を先に決め、床を建物に合わせる（床より建物が長いと、はしで落ちる・Codex PR #123 P2）。境界（BOUNDS）に入る数までにする
local function countAttribute(name: string, default: number): number
	local value = Workspace:GetAttribute(name)
	if type(value) ~= "number" or value ~= value then
		return default
	end
	return math.floor(math.clamp(value, 1, Spec.MAX_MODULES))
end
local stageB = Workspace:GetAttribute("RealBlockStage") ~= "A"
local maxLength = Spec.BOUNDS.max.X - Spec.BOUNDS.min.X
if stageB then -- 床は、歩道と車道の部品の長さの倍数
	maxLength = math.floor(maxLength / Spec.GROUND_MODULE) * Spec.GROUND_MODULE
end
local maxWidth = maxLength - 2 * Spec.END_MARGIN
local maxColumns = math.max(1, math.floor(maxWidth / Spec.BAY))
local wantedColumns = countAttribute("RealBlockColumns", Spec.DEFAULT_COLUMNS)
local wantedRows = countAttribute("RealBlockRows", Spec.DEFAULT_ROWS)
local columns = math.min(wantedColumns, maxColumns)
local L = math.max(Spec.LENGTH, columns * Spec.BAY + 2 * Spec.END_MARGIN)
local groundCount = 0
if stageB then
	groundCount = math.ceil(L / Spec.GROUND_MODULE - 1e-6)
	L = groundCount * Spec.GROUND_MODULE
end
-- 段階 B は、窓のほかに、店・屋上のふち（1 列に 1 つずつ）・歩道と車道（1 か所に 4 つ）・車も数える
local others = if stageB then 2 * columns + 4 * groundCount + 1 else 0
local roof = if stageB then Spec.PARAPET else 0
local fitRows = math.floor((Spec.BOUNDS.max.Y - curb - Spec.GROUND_FLOOR - roof) / Spec.FLOOR)
local rows = math.max(1, math.min(wantedRows, Spec.MAX_ROWS, fitRows, math.floor((Spec.MAX_MODULES - others) / columns)))
if columns ~= wantedColumns or rows ~= wantedRows then
	warn(("[RealBlock] 境界と置く数の上限に合わせて、%d 列 × %d 行を %d 列 × %d 行にへらした"):format(wantedColumns, wantedRows, columns, rows))
end
local width = columns * Spec.BAY
local height = Spec.GROUND_FLOOR + rows * Spec.FLOOR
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

-- 部品の基準点 = 正面の下のまん中（正面は +Z を向く）。当たりの箱より少し手前に出して、箱の面と重ならないようにする
local faceZ = frontZ + Spec.MODULE_FRONT
local function grid(name: string)
	for row = 0, rows - 1 do
		for column = 0, columns - 1 do
			local x = (column + 0.5) * Spec.BAY - width / 2
			if not put(name, CFrame.new(x, curb + Spec.GROUND_FLOOR + row * Spec.FLOOR, faceZ)) then
				return
			end
		end
	end
end

if stageB then
	-- 歩道と車道の見た目は部品。床の箱は当たりだけにする
	for _, name in { "Road", "Sidewalk_North", "Sidewalk_South" } do
		local floorPart = colliders:FindFirstChild(name) :: BasePart
		floorPart.Transparency = 1
		floorPart.CastShadow = false
	end
	local turn = CFrame.Angles(0, math.pi, 0)
	for k = 0, groundCount - 1 do
		local x = (k + 0.5) * Spec.GROUND_MODULE - L / 2
		-- 車道の部品は 1 車線。歩道の側（部品の -Z）を外に、歩道の部品は縁石の側（部品の +Z）を車道に向ける
		put("road_a", CFrame.new(x, 0, -road / 4))
		put("road_a", CFrame.new(x, 0, road / 4) * turn)
		put("sidewalk_a", CFrame.new(x, 0, -(road / 2 + walk / 2)))
		put("sidewalk_a", CFrame.new(x, 0, road / 2 + walk / 2) * turn)
	end
	local doorColumn = columns // 2
	for column = 0, columns - 1 do
		local x = (column + 0.5) * Spec.BAY - width / 2
		put(if column == doorColumn then "door_a" else "shop_a", CFrame.new(x, curb, faceZ))
		put("parapet_a", CFrame.new(x, curb + height, faceZ))
	end
	grid("window_b")
	-- 部品のうしろの箱（窓の面より奥から始める）
	local coreFront = faceZ - Spec.CORE_BACK
	local coreBack = frontZ - Spec.BUILDING_DEPTH
	shape("Core", Vector3.new(width - 0.02, height, coreFront - coreBack), Vector3.new(0, curb + height / 2, (coreFront + coreBack) / 2), Color3.fromRGB(158, 142, 120))
	-- 歩道の部品がない、建物の両わきと下の地面
	shape("Lot", Vector3.new(L, curb, Spec.BUILDING_DEPTH), Vector3.new(0, curb / 2 - 0.02, frontZ - Spec.BUILDING_DEPTH / 2), Color3.fromRGB(150, 146, 138))
	-- 車（前 = +X）。左側通行なので、建物の側の車線では +X へ進む（左がわが縁石）
	local carZ = -(road / 2 - Spec.CAR_FROM_CURB)
	if put("car_a", CFrame.new(Spec.CAR_X, 0, carZ)) then
		for _, b in {
			{ "CarBody", Vector3.new(14.1, 2.9, 6.0), Vector3.new(0, 1.95, 0) },
			{ "CarCabin", Vector3.new(8.6, 1.9, 4.8), Vector3.new(-1.6, 4.35, 0) },
		} do
			local hit = box(b[1] :: string, b[2] :: Vector3, Vector3.new(Spec.CAR_X, 0, carZ) + (b[3] :: Vector3), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, colliders)
			hit.Transparency = 1
			hit.CastShadow = false
		end
	end
else
	-- 段階 A: 1 階は見た目だけの箱（当たりは上の shell）
	shape("GroundFloor", Vector3.new(width, Spec.GROUND_FLOOR, Spec.BUILDING_DEPTH), Vector3.new(0, curb + Spec.GROUND_FLOOR / 2, frontZ - Spec.BUILDING_DEPTH / 2), Color3.fromRGB(120, 112, 102))
	grid("window_a")
end

finish(("%s（窓は %d 列 × %d 行）"):format(if stageB then "B" else "A", columns, rows), Spec.BOUNDS)
