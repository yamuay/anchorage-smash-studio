-- GYM-002: 設計図面（GymPlan）から、ジムの躯体シェル（床・壁・斜めの東壁・正面の開口・柱・仕切り・天井）を実行時に組み立てる。
-- 見た目と当たりを兼ねる単純な Part だけ（設備のプロップは GYM-004）。座標は図面座標をそのまま変換する（鏡像なし）:
--   Roblox 位置 = Config.GYM_PLAN.ORIGIN + GymPlan.planVector(X, 高さ, Y)（X=東・Y=南。正面が -Z）。
--   GYM-101: 水平は GymPlan.PLAN_SCALE（√2）倍。壁の厚み・扉の幅も水平なので同じ倍率で広がる（高さは等倍）。
-- Config.GYM_PLAN.ENABLED が true のときだけ WorldBuilder から呼ばれる。
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GymPlan = require(Shared.GymPlan)

local MPS = GymPlan.METERS_PER_STUD
local H = GymPlan.HEIGHTS
local T = GymPlan.THICKNESS
local COLORS = GymPlan.COLORS
local S = GymPlan.PLAN_SCALE -- 水平の倍率（GYM-101）
local planVector = GymPlan.planVector
local M = GymPlan.MATERIALS -- GYM-102: 面ごとの材質（Roblox の PBR 材質と既存の MaterialVariant）

local GymShell = {}

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function folder(parent, name)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function finish(part, parent, color, material, collide)
	part.Anchored = true
	part.CanCollide = collide
	part.CanTouch = false
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- 図面座標（メートル）の範囲 → 軸に平行な箱。x は東・h は高さ・y は南。Roblox では z = y
local function box(ctx, parent, name, x0, x1, h0, h1, y0, y1, color, material, collide)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new((x1 - x0) * S, h1 - h0, (y1 - y0) * S) / MPS
	part.CFrame = CFrame.new(ctx.origin + planVector((x0 + x1) / 2, (h0 + h1) / 2, (y0 + y1) / 2))
	return finish(part, parent, color, material, collide)
end

-- LOOK-REAL-001: 壁の縦の 4 面に、パネルの目地の画像を貼る（見た目だけ）
local SEAM = Config.GYM_PLAN.WALL_SEAM
local SEAM_FACES = { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }
local function addSeams(part)
	if not (SEAM and SEAM.ENABLED and part) then
		return part
	end
	for _, face in ipairs(SEAM_FACES) do
		local t = Instance.new("Texture")
		t.Name = "PanelSeam_" .. face.Name
		t.Texture = SEAM.TEXTURE
		t.Face = face
		t.StudsPerTileU = SEAM.PANEL_M * S / MPS -- 水平の倍率に合わせる
		t.StudsPerTileV = 40 -- 縦は線だけなので、どの長さでも同じに見える
		t.Parent = part
	end
	return part
end

-- 直角三角形の板（WedgePart）。tri.p が直角の頂点・a/b が 2 辺の単位ベクトル（図面の X, Y）と長さ。高さは h0〜h1
-- WedgePart は Y=高さ・Z=奥行きの直角三角形を X 方向に押し出した形（垂直な面が +Z 側）。それを横に寝かせる
local function triSlab(ctx, parent, name, tri, h0, h1, color, material, collide)
	local u1 = Vector3.new(tri.a[1], 0, tri.a[2])
	local u2 = Vector3.new(tri.b[1], 0, tri.b[2])
	local p = Vector3.new(tri.p[1], 0, tri.p[2])
	local center = p + u1 * (tri.aLen / 2) + u2 * (tri.bLen / 2)
	local pos = ctx.origin + planVector(center.X, (h0 + h1) / 2, center.Z)
	local yVec, zVec = u1, -u2
	local xVec = yVec:Cross(zVec) -- 右手系。鉛直（上か下）。厚みは中心から両側に等しいので向きは問わない
	local part = Instance.new("WedgePart")
	part.Name = name
	part.Size = Vector3.new(h1 - h0, tri.aLen * S, tri.bLen * S) / MPS -- 2 辺は軸に平行なので、水平の倍率をそのままかけられる
	part.CFrame = CFrame.fromMatrix(pos, xVec, yVec, zVec)
	return finish(part, parent, color, material, collide)
end

-- 斜めの壁（内側の面が from→to）。外向きへ厚みをつける。両端を少し延ばして隣の壁と重ねる
local function slantedWall(ctx, parent, name, from, to, thickness, h0, h1, color, material)
	from, to = { from[1] * S, from[2] * S }, { to[1] * S, to[2] * S } -- 倍率をかけた水平の位置（m）
	thickness *= S
	local dx, dy = to[1] - from[1], to[2] - from[2]
	local len = math.sqrt(dx * dx + dy * dy)
	local d = Vector3.new(dx, 0, dy) / len
	local n = Vector3.new(dy, 0, -dx) / len -- 東向き（外）
	local mid = Vector3.new((from[1] + to[1]) / 2, 0, (from[2] + to[2]) / 2) + n * (thickness / 2)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(len + 0.1, h1 - h0, thickness) / MPS -- 両端を 0.05m ずつだけ延ばして隣の壁と重ねる
	part.CFrame = CFrame.fromMatrix(ctx.origin + Vector3.new(mid.X, (h0 + h1) / 2, mid.Z) / MPS, d, Vector3.yAxis) -- mid は倍率をかけ済み
	return finish(part, parent, color, material, true)
end

-- 斜めのガラスのカーテンウォール（内側の面が from→to）。縦のマリオンと横の桟は黒いサッシ。ガラスは当たりあり（閉じた壁）
local function glassCurtain(ctx, parent, w, h0, h1)
	-- 倍率をかけた水平の位置（m）。マリオンの間隔（mullionSpacing）は実物の寸法のまま（本数が増える）
	w = { from = { w.from[1] * S, w.from[2] * S }, to = { w.to[1] * S, w.to[2] * S }, thickness = w.thickness * S, mullionSpacing = w.mullionSpacing, transom = w.transom }
	local dx, dy = w.to[1] - w.from[1], w.to[2] - w.from[2]
	local len = math.sqrt(dx * dx + dy * dy)
	local d = Vector3.new(dx, 0, dy) / len
	local n = Vector3.new(dy, 0, -dx) / len -- 外向き（東）
	local from = Vector3.new(w.from[1], 0, w.from[2])
	local off = w.thickness / 2
	local frame = rgb(COLORS.frame)
	local count = math.max(1, math.floor(len / w.mullionSpacing + 0.5))
	local step = len / count
	-- 壁の線上の s（m）から s1 まで・高さ hh0〜hh1 の細長い箱
	local function bar(name, s0, s1, hh0, hh1, thick, color, material, collide)
		local mid = from + d * ((s0 + s1) / 2) + n * off
		local part = Instance.new("Part")
		part.Name = name
		part.Size = Vector3.new(s1 - s0, hh1 - hh0, thick) / MPS
		part.CFrame = CFrame.fromMatrix(ctx.origin + Vector3.new(mid.X, (hh0 + hh1) / 2, mid.Z) / MPS, d, Vector3.yAxis)
		return finish(part, parent, color, material, collide)
	end
	for i = 0, count - 1 do
		local pane = bar(("GlassCurtain_%d"):format(i + 1), i * step, (i + 1) * step, h0, h1, 0.03, Color3.fromRGB(150, 215, 230), Enum.Material.Glass, true)
		pane.Transparency = 0.6
		pane.Reflectance = 0.05
	end
	for i = 0, count do
		bar(("Mullion_%d"):format(i), math.max(0, i * step - 0.03), math.min(len, i * step + 0.03), h0, h1, w.thickness, frame, M.frame, true)
	end
	bar("Transom", 0, len, w.transom - 0.03, w.transom + 0.03, w.thickness, frame, M.frame, false)
	bar("CurtainTop", 0, len, h1, h1 + H.slab, w.thickness, frame, M.frame, false) -- 天井スラブの小口を隠す
end

local function buildFloors(ctx, root)
	local f = folder(root, "Floors")
	local c = rgb(COLORS.gymFloor)
	for i, r in ipairs(GymPlan.SLAB.rects) do
		box(ctx, f, "GymFloor_" .. i, r.x0, r.x1, -0.2, 0, r.y0, r.y1, c, M.floor, true)
	end
	triSlab(ctx, f, "GymFloor_Tri", GymPlan.SLAB.tri, -0.2, 0, c, M.floor, true)
	-- 材質を変えても、すべり・はね方は今まで（SmoothPlastic）のまま（ふっとびの距離を変えない・Codex GYM-101 A1）
	for _, part in ipairs(f:GetChildren()) do
		if part:IsA("BasePart") then
			part.CustomPhysicalProperties = PhysicalProperties.new(Enum.Material.SmoothPlastic)
		end
	end
	-- 部屋ごとの仕上げ（更衣室は FL+200 の上げ床・事務所と倉庫は仕上げの色だけ）
	for name, room in pairs(GymPlan.ROOMS) do
		local color = rgb(COLORS[room.floor])
		if room.raise then
			box(ctx, f, "RaisedFloor_" .. name, room.x0, room.x1, 0, H.lockerFloor, room.y0, room.y1, color, if room.wood then Enum.Material.WoodPlanks else M.roomFloor, true)
		else
			box(ctx, f, "FloorFinish_" .. name, room.x0, room.x1, 0, 0.01, room.y0, room.y1, color, M.roomFloor, false)
		end
	end
	-- 正面の外のホールの床（モールの共用部）。ST-B の背景（GYM-005 で作り込む）
	local hs = GymPlan.HALL_STRIP
	box(ctx, f, "HallFloor", hs.x0, hs.x1, -0.2, 0, hs.y0, hs.y1, rgb(COLORS.concrete), Enum.Material.Concrete, true)
end

local function buildCeilings(ctx, root)
	local f = folder(root, "Ceilings")
	local c = rgb(COLORS.ceiling)
	local top = H.gym
	local s = H.slab
	-- ジム本体（北 Y<10.25）は 3.5m。更衣室の帯（Y>=10.25）は 3.3m
	box(ctx, f, "Ceiling_1", 0.50, 9.55, top, top + s, 0.80, 10.25, c, M.ceiling, false)
	box(ctx, f, "Ceiling_2", 9.55, 10.79, top, top + s, 7.60, 10.25, c, M.ceiling, false)
	triSlab(ctx, f, "Ceiling_Tri", GymPlan.SLAB.tri, top, top + s, c, M.ceiling, false)
	-- 更衣室（男女・X 1.31〜）は 3.3m。倉庫（X 0.50〜1.31）は 3.5m（gym_plan.json の採用値）
	box(ctx, f, "Ceiling_Locker", 1.31, 10.79, H.locker, H.locker + s, 10.25, 12.10, c, M.ceiling, false)
	box(ctx, f, "Ceiling_Storage", 0.50, 1.31, top, top + s, 10.25, 12.10, c, M.ceiling, false)
	-- P2-JUMP-001: 3 段ジャンプで天井をつきぬけて、壁の上から外へ出ないように、天井と同じ形の見えない当たりを重ねる。
	-- 見た目の天井は今のまま（CanCollide=false）。当たりは HEAD_ROOM だけ下げる: アバターの頭は当たりなし（Head.CanCollide=false）で、
	-- 胴体が当たりで止まるので、同じ高さだと頭が天井に約 1.1 studs めりこんだ（Studio の Play 2026-11-30・頭の上 17.14／天井の下の面 16.07）。
	-- 見えない（Transparency=1）ので、カメラはさえぎらない。CanCollide=true の部品は raycast にも当たる（下向きの raycast は体より下から打つので関係しない）
	local HEAD_ROOM = 1.6
	for _, ceiling in ipairs(f:GetChildren()) do
		if ceiling:IsA("BasePart") then
			local hit = ceiling:Clone()
			hit.Name = "CeilingCollider_" .. string.sub(ceiling.Name, #"Ceiling_" + 1)
			hit:ClearAllChildren()
			hit.CFrame = ceiling.CFrame - Vector3.new(0, HEAD_ROOM, 0)
			hit.Transparency = 1
			hit.CanCollide = true
			hit.CanTouch = false
			hit.CastShadow = false
			hit.Parent = f
		end
	end
end

local function buildOuterWalls(ctx, root)
	local f = folder(root, "Walls")
	local wallColor = rgb(COLORS.wall)
	local top = H.gym + H.slab
	for _, w in ipairs(GymPlan.WALLS) do
		if w.kind == "box" then
			addSeams(box(ctx, f, "Wall_" .. w.id, w.x[1], w.x[2], -0.2, top, w.y[1], w.y[2], wallColor, Enum.Material.Plaster, true))
		elseif w.kind == "glassCurtain" then
			glassCurtain(ctx, f, w, 0, H.gym)
		else
			addSeams(slantedWall(ctx, f, "Wall_" .. w.id, w.from, w.to, w.thickness, -0.2, top, wallColor, Enum.Material.Plaster))
		end
	end
	-- 巾木（ジム側の壁の足もと・高さ 0.1m・木色）。見た目だけ
	local bb = rgb(COLORS.baseboard)
	box(ctx, f, "Baseboard_west", 0.50, 0.52, 0, H.baseboard, 0.82, 10.25, bb, Enum.Material.Wood, false)
	box(ctx, f, "Baseboard_eastLower", 10.77, 10.79, 0, H.baseboard, 7.60, 10.25, bb, Enum.Material.Wood, false)
	-- 柱（0.5m 角）
	for i, col in ipairs(GymPlan.COLUMNS) do
		local column = box(ctx, f, "Column_" .. i, col[1] - 0.25, col[1] + 0.25, 0, H.gym, col[2] - 0.25, col[2] + 0.25, rgb(COLORS.concrete), Enum.Material.Concrete, true)
		column.MaterialVariant = M.columnVariant -- 打ち放しのコンクリート（AST-MAT-001 の PBR。place に無ければ素の Concrete）
	end
end

local function buildFacade(ctx, root)
	local f = folder(root, "Facade")
	local F = GymPlan.FACADE
	local wallColor = rgb(COLORS.wall)
	local top = H.gym + H.slab
	for i, seg in ipairs(F.walls) do
		addSeams(box(ctx, f, "FacadeWall_" .. i, seg[1], seg[2], -0.2, top, F.y0, F.y1, wallColor, Enum.Material.Plaster, true))
	end
	for i, seg in ipairs(F.panels) do
		box(ctx, f, "EmergencyPanel_" .. i, seg[1], seg[2], -0.2, top, F.y0, F.y1, rgb(COLORS.panel), Enum.Material.Plaster, true)
	end
	-- ガラス・扉の足もとの敷居（正面の壁の厚み Y 0.50〜0.80 の下。ホールの床とジムの床の隙間を埋める。扉を開けたとき虚空の溝にならない）
	box(ctx, f, "Threshold", F.lintel[1], F.lintel[2], -0.2, 0, F.y0, F.y1, rgb(COLORS.concrete), Enum.Material.Concrete, true)
	-- ガラスの上の壁（看板の面）。人間が推奨案で進める指示（2026-11-19）: ロゴ・商標のテクスチャは使わず、ふつうのフォントの文字だけ。
	-- 外（ホール側・Front）と中（Back）の両面。中は出現場所から見上げる位置
	box(ctx, f, "FacadeLintel", F.lintel[1], F.lintel[2], H.opening, top, F.y0, F.y1, wallColor, Enum.Material.Plaster, true)
	-- 「ANCHORAGE」の文字の板（立面図の位置。壁より 1cm だけ手前・奥に出る薄い板。当たりなし）
	local lintel = box(ctx, f, "FacadeSign", F.sign.x[1], F.sign.x[2], F.sign.h[1], F.sign.h[2], F.y0 - 0.01, F.y1 + 0.01, wallColor, Enum.Material.Plaster, false)
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "FacadeSign_" .. face.Name
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 50
		gui.LightInfluence = 0
		gui.Parent = lintel
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "ANCHORAGE"
		label.TextColor3 = Color3.fromRGB(250, 246, 235)
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.Parent = gui
		local pad = Instance.new("UIPadding")
		pad.PaddingTop, pad.PaddingBottom = UDim.new(0.18, 0), UDim.new(0.18, 0)
		pad.Parent = label
	end
	-- ガラス（扉 1 ＋ 固定 2）。閉じた状態（GYM-005 で扉を開けられるようにする）
	local yMid = (F.y0 + F.y1) / 2
	for i, seg in ipairs(F.glass) do
		local pane = box(ctx, f, (i == 1 and "GlassDoor" or ("GlassFixed_" .. (i - 1))), seg[1], seg[2], 0, H.opening, yMid - 0.015, yMid + 0.015, Color3.fromRGB(150, 215, 230), Enum.Material.Glass, true)
		pane.Transparency = 0.6
		pane.Reflectance = 0.05
	end
	local frameColor = rgb(COLORS.facadeFrame)
	for i, x in ipairs(F.frames) do
		box(ctx, f, "FrameV_" .. i, x - 0.03, x + 0.03, 0, H.opening, yMid - 0.05, yMid + 0.05, frameColor, M.frame, false)
	end
	box(ctx, f, "FrameTop", F.lintel[1], F.lintel[2], H.opening - 0.04, H.opening + 0.02, yMid - 0.05, yMid + 0.05, frameColor, M.frame, false)
	box(ctx, f, "FrameBottom", F.lintel[1], F.lintel[2], 0, 0.04, yMid - 0.05, yMid + 0.05, frameColor, M.frame, false)
end

local function buildPartitions(ctx, root)
	local f = folder(root, "Partitions")
	local wallColor = rgb(COLORS.wall)
	local doorTop = H.interiorDoor
	for _, p in ipairs(GymPlan.PARTITIONS) do
		local t = (p.thickness or T.partition) / 2
		local top = H[p.height]
		local function seg(a, b, h0, h1, label)
			if b - a < 0.001 then
				return
			end
			if p.axis == "y" then
				box(ctx, f, p.id .. label, a, b, h0, h1, p.at - t, p.at + t, wallColor, Enum.Material.Plaster, true)
			else
				box(ctx, f, p.id .. label, p.at - t, p.at + t, h0, h1, a, b, wallColor, Enum.Material.Plaster, true)
			end
		end
		local doors = table.clone(p.doors)
		table.sort(doors, function(l, r)
			return l[1] < r[1]
		end)
		local cursor = p.from
		for i, d in ipairs(doors) do
			seg(cursor, d[1], 0, top, "_" .. i)
			seg(d[1], d[2], doorTop, top, "_lintel" .. i) -- 扉の上
			cursor = d[2]
		end
		seg(cursor, p.to, 0, top, "_end")
	end
end

local function buildSpawn(ctx, root)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "GymSpawn"
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Transparency = 1
	spawn.Size = Vector3.new(GymPlan.SPAWN_SIZE_M / MPS, 1, GymPlan.SPAWN_SIZE_M / MPS)
	spawn.Neutral = true
	spawn.Duration = 0
	local pos = ctx.origin + planVector(GymPlan.SPAWN[1], 0, GymPlan.SPAWN[2])
	-- SpawnLocation の前は -Z（北）。出現場所はリングの南なので、そのままで目の前（北）にリングが見える（GymPlan.SPAWN）
	spawn.CFrame = CFrame.new(pos.X, pos.Y + 0.5, pos.Z)
	local here = Config.GYM_PLAN.SPAWN_HERE == true
	spawn.Enabled = here
	spawn.Parent = root
	if here then
		-- ほかのスポーン（Cluster 版）を止めて、ここに出す
		local scope = root.Parent or root
		for _, d in ipairs(scope:GetDescendants()) do
			if d:IsA("SpawnLocation") and d ~= spawn then
				d.Enabled = false
			end
		end
	end
	return spawn
end

-- GYM-102（3b）: 躯体のパーツに写真素材の MaterialVariant を重ねる（GymPlan.SHELL_VARIANTS）。すでに variant があるもの（柱）は触らない
local function applyVariants(model)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.MaterialVariant == "" then
			for _, rule in ipairs(GymPlan.SHELL_VARIANTS) do
				if (rule.pattern and string.find(d.Name, rule.pattern)) or (rule.material and d.Material == rule.material) then
					d.MaterialVariant = rule.variant
					-- 色を白へ寄せるのは、その variant が place にあって、材質が合うときだけ（無いと素の材質に戻るので、寄せると白っぽくなる・Codex GYM-101 A1）
					local v = MaterialService:FindFirstChild(rule.variant)
					if v and v:IsA("MaterialVariant") and v.BaseMaterial == d.Material then
						local k, c = GymPlan.VARIANT_TINT_LIFT, d.Color
						d.Color = Color3.new(1 - (1 - c.R) * (1 - k), 1 - (1 - c.G) * (1 - k), 1 - (1 - c.B) * (1 - k))
					end
					break
				end
			end
		end
	end
end

-- parent: SmashWorld。戻り値: GymShell の Model
function GymShell.build(parent)
	local ctx = { origin = Config.GYM_PLAN.ORIGIN }
	local model = Instance.new("Model")
	model.Name = "GymShell"
	buildFloors(ctx, model)
	buildOuterWalls(ctx, model)
	buildFacade(ctx, model)
	buildPartitions(ctx, model)
	buildCeilings(ctx, model)
	applyVariants(model)
	model.Parent = parent
	buildSpawn(ctx, parent)
	local n = 0
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	model:SetAttribute("PartCount", n)
	return model
end

return GymShell
