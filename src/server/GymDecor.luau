-- GYM-104: ジムの作り込み（見た目だけ）。壁の縦の目地・巾木・棚のグローブとミット・時計・ラウンドタイマー・観葉植物・給水機・
-- ストレッチのマット・リングのエプロンの帯を、コードの部品で足す（新しい素材のアップロードなし・docs/proposals/QUALITY_PASS_2026-11-25.md）。
-- 決まり: ここで足す部品はすべて「当たりなし・レイに当たらない・影なし」。試合・ふっとび・リングアウトの判定に関係しない。
--   リングのマットの上と、リングから届く範囲には何も置かない（戦う場所は無地のまま・2026-11-23 オーナー承認の折衷案）。
-- 座標: Roblox 位置 = ORIGIN + GymPlan.planVector(X, 高さ, Y)（X=東・Y=南・水平は √2 倍）。小物の大きさは人の大きさのまま（倍率なし）。
-- Config.GYM_PLAN.ENABLED かつ Config.GYM_PLAN.DECOR ~= false のとき、WorldBuilder が GymArena のあとに呼ぶ。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GymPlan = require(Shared.GymPlan)

local MPS = GymPlan.METERS_PER_STUD
local H = GymPlan.HEIGHTS
local S = GymPlan.PLAN_SCALE
local D = GymPlan.DECOR

local GymDecor = {}

local buildTimer -- 下で定める（buildClock から呼ぶ）

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function shade(t, k)
	return Color3.fromRGB(math.floor(t[1] * k), math.floor(t[2] * k), math.floor(t[3] * k))
end

-- 見た目だけの部品（当たりなし・レイに当たらない・影なし）
local function deco(parent, name, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- 円柱を鉛直に立てる（Roblox の円柱は軸が X）
local function upright(pos)
	return CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
end

-- GYM-REAL-001: 実物らしい小物のメッシュ（ReplicatedStorage.Assets.GymKit・assets/studio/build_gym_kit.luau が作る）。
-- 見本の原点 = 置く所の底の中心（壁の物は壁の面の中心）・前 = +Z。見本が無ければ nil を返し、呼ぶ側が今までの部品で出す
local function kitTemplate(name)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local kit = assets and assets:FindFirstChild("GymKit")
	local t = kit and kit:FindFirstChild(name)
	return if t and t:IsA("Model") then t else nil
end

-- 見本を複製して cf に置く。scale = 大きさの倍率・colors = { [部品の名前] = Color3 }。見た目だけ（当たりなし・レイに当たらない・影なし）
local function placeKit(folder, name, cf, scale, colors)
	local template = kitTemplate(name)
	if not template then
		return nil
	end
	local m = template:Clone()
	m.Name = name
	if scale and math.abs(scale - 1) > 1e-3 then
		m:ScaleTo(scale)
	end
	m:PivotTo(cf)
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.Massless = true
			if colors and colors[d.Name] then
				d.Color = colors[d.Name] -- 質感の絵（Overlay）の透明な所に出る色
			end
		end
	end
	m.Parent = folder
	return m
end

-- 棚のグローブ: 装備のグローブのメッシュ（Assets.Gear・GEAR-REAL-001）を小さくして、手首を下・こぶしを上に立て、親指を部屋の中（東）へ向ける
local GLOVE_SCALE = 0.62 -- 装備のグローブ（キャラの手の大きさ）→ 実物の大きさ（長さ約 30cm）
local function placeGlove(folder, side, color, at, lean)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local gear = assets and assets:FindFirstChild("Gear")
	local mesh = gear and gear:FindFirstChild("Gear_Glove_" .. side)
	local looks = gear and gear:FindFirstChild("Looks")
	local set = looks and looks:FindFirstChild("glove")
	local look = set and set:FindFirstChild("plain")
	if not (mesh and mesh:IsA("MeshPart") and look and look:IsA("SurfaceAppearance")) then
		return nil
	end
	local p = mesh:Clone()
	for _, child in ipairs(p:GetChildren()) do
		child:Destroy()
	end
	p.Name = "Glove_" .. side
	p.Size = mesh.Size * GLOVE_SCALE
	p.Color = color
	p.Material = Enum.Material.Leather
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	look:Clone().Parent = p
	p.CFrame = CFrame.new(at + Vector3.new(0, p.Size.Y / 2, 0)) * CFrame.Angles(lean, math.pi / 2, 0) * CFrame.Angles(math.pi, 0, 0)
	p.Parent = folder
	return p
end

-- 部品の面のうち、dir（ワールドの向き）にいちばん近い面（SurfaceGui をはる面）
local function faceToward(part, dir)
	local best, bestDot = Enum.NormalId.Front, -2
	for _, n in ipairs(Enum.NormalId:GetEnumItems()) do
		local dot = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(n)):Dot(dir)
		if dot > bestDot then
			best, bestDot = n, dot
		end
	end
	return best
end

-- 壁の縦の目地（図面のパースの壁の縦線）。壁の面から 6mm だけ出る細い板を、実物の寸法で等間隔に並べる
local function buildSeams(ctx, folder)
	local color = shade(GymPlan.COLORS.wall, D.seam.shade)
	local h0, h1 = H.baseboard, H.gym
	local n = 0
	for _, run in ipairs(D.seam.runs) do
		-- run: 壁の面（axis = "x" なら X=at の面で Y が from〜to・"y" なら Y=at の面で X が from〜to）。out = 部屋の中へ向かう向き（+1 / -1）
		local len = (run.to - run.from) * S -- 実際の長さ（m）
		local count = math.floor(len / D.seam.pitch)
		for i = 1, count do
			local along = run.from + (i * D.seam.pitch) / S -- 図面座標
			local skip = false
			for _, gap in ipairs(run.skip or {}) do
				if along > gap[1] and along < gap[2] then
					skip = true
					break
				end
			end
			if not skip then
				n += 1
				local off = run.out * D.seam.depth / 2 / MPS
				if run.axis == "x" then
					local pos = ctx.pos(run.at, (h0 + h1) / 2, along) + Vector3.new(off, 0, 0)
					deco(folder, "WallSeam", Vector3.new(D.seam.depth, h1 - h0, D.seam.width) / MPS, CFrame.new(pos), color)
				else
					local pos = ctx.pos(along, (h0 + h1) / 2, run.at) + Vector3.new(0, 0, off)
					deco(folder, "WallSeam", Vector3.new(D.seam.width, h1 - h0, D.seam.depth) / MPS, CFrame.new(pos), color)
				end
			end
		end
	end
	return n
end

-- 巾木（GymShell は西と東の一部だけ）。正面の壁の内側と、更衣室の仕切りの北の面に足す
local function buildBaseboards(ctx, folder)
	local color = rgb(GymPlan.COLORS.baseboard)
	for i, b in ipairs(D.baseboards) do
		local t = 0.02 / MPS
		if b.axis == "x" then
			local pos = ctx.pos(b.at, H.baseboard / 2, (b.from + b.to) / 2) + Vector3.new(b.out * t / 2, 0, 0)
			deco(folder, "Baseboard_" .. i, Vector3.new(t, H.baseboard / MPS, (b.to - b.from) * S / MPS), CFrame.new(pos), color, Enum.Material.Wood)
		else
			local pos = ctx.pos((b.from + b.to) / 2, H.baseboard / 2, b.at) + Vector3.new(0, 0, b.out * t / 2)
			deco(folder, "Baseboard_" .. i, Vector3.new((b.to - b.from) * S / MPS, H.baseboard / MPS, t), CFrame.new(pos), color, Enum.Material.Wood)
		end
	end
end

-- すね当ての色（白・黒だと平らな板に見えるので、こい色だけ）
local SHIN_COLORS = { { 200, 48, 44 }, { 40, 84, 190 }, { 226, 170, 60 } }

-- 西壁の棚（wall_rack）にグローブ（玉 2 つで 1 組）とキックミット（四角）を並べる。棚の段の高さはモデルの値（studs）
local function buildRackGear(ctx, folder)
	local R = D.rack
	local base = ctx.pos(R.x, 0, R.y)
	local colors = R.colors
	local k = 0
	local shinCount = 0
	for row, top in ipairs(R.shelfTops) do
		for bay = 1, R.bays do
			local z0 = -R.length / 2 + (bay - 1) * (R.length / R.bays)
			local zc = z0 + R.length / R.bays / 2
			k += 1
			local kind = R.pattern[((row - 1) * R.bays + bay - 1) % #R.pattern + 1]
			local at = base + Vector3.new(0, top, zc) -- 棚の板の上の、区切りのまん中
			if kind == "gloves" then
				local c = rgb(colors[k % #colors + 1])
				-- GYM-REAL-001: 装備のグローブのメッシュ（無ければ今までの玉）
				local placed = placeGlove(folder, "L", c, at + Vector3.new(0, 0, -0.5), -0.1)
				if placed then
					placeGlove(folder, "R", c, at + Vector3.new(0, 0, 0.5), 0.1)
				else
					for _, dz in ipairs({ -0.46, 0.46 }) do
						deco(folder, "Glove", Vector3.new(0.78, 0.78, 0.78), CFrame.new(at + Vector3.new(0, 0.39, dz)), c, Enum.Material.Leather, Enum.PartType.Ball)
					end
				end
			elseif kind == "mitt" or kind == "shin" or kind == "focus" then
				local c = rgb(colors[(k + 2) % #colors + 1])
				-- GYM-REAL-001: キックミット 2 枚を重ねる・すね当て 2 つを重ねる・パンチングミット 2 つをならべる（無ければ今までの箱）
				local placed
				if kind == "mitt" then
					-- 裏のベルトが見本の底より 0.08 studs 下に出ているので、その分だけ上げる（棚板にめりこんで黒い線に見えないように）
					local lift = Vector3.new(0, 0.08, 0)
					placed = placeKit(folder, "ThaiPad", CFrame.new(at + lift), 1, { Pad = c })
					if placed then
						placeKit(folder, "ThaiPad", CFrame.new(at + lift + Vector3.new(0, 0.087 / MPS, 0)) * CFrame.Angles(0, 0.07, 0), 1, { Pad = c })
					end
				elseif kind == "shin" then
					-- 重ねると白い板 2 枚に見えた（PC の確認）。こい色（赤・青・金）で、左右にならべ、外がわへ少しかたむけて丸みを見せる
					-- すね当てだけで数える（棚の区切りの番号 k だと、並び 9 個のくり返しで 4・13・22 番 = 3 で割って全部 1 余り、3 組とも青になった）
					shinCount += 1
					local shell = rgb(SHIN_COLORS[(shinCount - 1) % #SHIN_COLORS + 1])
					placed = placeKit(folder, "ShinGuard", CFrame.new(at + Vector3.new(0, 0.12, -0.48)) * CFrame.Angles(0, 0.08, 0.28), 1, { Shell = shell })
					if placed then
						placeKit(folder, "ShinGuard", CFrame.new(at + Vector3.new(0, 0.12, 0.48)) * CFrame.Angles(0, -0.08, -0.28), 1, { Shell = shell })
					end
				else
					placed = placeKit(folder, "FocusMitt", CFrame.new(at + Vector3.new(0, 0, -0.5)) * CFrame.Angles(0, 0.3, 0), 1, { Pad = c })
					if placed then
						placeKit(folder, "FocusMitt", CFrame.new(at + Vector3.new(0, 0, 0.5)) * CFrame.Angles(0, -0.2, 0), 1, { Pad = c })
					end
				end
				if not placed then
					deco(folder, "KickMitt", Vector3.new(0.6, 0.95, 1.7), CFrame.new(at + Vector3.new(0, 0.475, 0)), c, Enum.Material.Leather)
				end
			end
			-- "empty" は空ける（全部うまっていると、のっぺりして見える）
		end
	end
end

-- 壁の時計（正面の壁の内側）とラウンドタイマー。針は止まっている（動かす処理は足さない）
local function buildClock(ctx, folder)
	local C = D.clock
	-- GYM-REAL-001: 実物らしい時計（ふち・目もり・針）。直径は今と同じ（文字盤 C.size studs ＋ふち）
	local clock = placeKit(folder, "Clock", CFrame.new(ctx.pos(C.x, C.h, C.y) + Vector3.new(0, 0, 0.05)), (C.size + 0.22) * MPS / 0.428)
	if clock then
		buildTimer(ctx, folder)
		return
	end
	local center = ctx.pos(C.x, C.h, C.y) + Vector3.new(0, 0, 0.12)
	local face = CFrame.new(center) * CFrame.Angles(0, math.rad(90), 0) -- 円柱の軸（X）を南北に
	deco(folder, "Clock_Rim", Vector3.new(0.14, C.size + 0.22, C.size + 0.22), face, Color3.fromRGB(36, 38, 42), Enum.Material.Metal, Enum.PartType.Cylinder)
	deco(folder, "Clock_Face", Vector3.new(0.16, C.size, C.size), face, Color3.fromRGB(246, 244, 236), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	local front = center + Vector3.new(0, 0, 0.1)
	-- 10 時 10 分（時計の見本の形）
	deco(folder, "Clock_HandShort", Vector3.new(0.09, C.size * 0.28, 0.04), CFrame.new(front) * CFrame.Angles(0, 0, math.rad(-60)) * CFrame.new(0, C.size * 0.14, 0), Color3.fromRGB(30, 30, 34))
	deco(folder, "Clock_HandLong", Vector3.new(0.07, C.size * 0.4, 0.04), CFrame.new(front) * CFrame.Angles(0, 0, math.rad(60)) * CFrame.new(0, C.size * 0.2, 0), Color3.fromRGB(30, 30, 34))

	buildTimer(ctx, folder)
end

-- ラウンドタイマー（時計の下）。数字は止まったまま
buildTimer = function(ctx, folder)
	local T = D.timer
	-- GYM-REAL-001: 角の丸い黒い箱とランプ（実物らしいメッシュ）。数字は画面の部品の SurfaceGui
	local kit = placeKit(folder, "Timer", CFrame.new(ctx.pos(T.x, T.h, T.y) + Vector3.new(0, 0, 0.01)), 1)
	local screen = kit and kit:FindFirstChild("Screen")
	if screen then
		local gui = Instance.new("SurfaceGui")
		gui.Face = faceToward(screen, Vector3.zAxis) -- ジムの中（南）を向く面
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 60
		gui.LightInfluence = 0
		gui.Parent = screen
		local digits = Instance.new("TextLabel")
		digits.Size = UDim2.fromScale(0.9, 0.86)
		digits.Position = UDim2.fromScale(0.05, 0.07)
		digits.BackgroundTransparency = 1
		digits.Text = "3:00"
		digits.TextColor3 = Color3.fromRGB(244, 244, 240) -- 写真のタイマーは白い数字
		digits.Font = Enum.Font.Code
		digits.TextScaled = true
		digits.Parent = gui
		return
	end
	local tpos = ctx.pos(T.x, T.h, T.y) + Vector3.new(0, 0, 0.14)
	-- GYM-105（写真 2 回目）: 写真のタイマーは、黒い箱に白い数字のデジタル表示（数字は止まったまま）
	local timer = deco(folder, "Timer_Box", Vector3.new(1.5, 0.6, 0.26), CFrame.new(tpos), Color3.fromRGB(26, 26, 30), Enum.Material.SmoothPlastic)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back -- +Z＝ジムの中から見える面
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	gui.Parent = timer
	local digits = Instance.new("TextLabel")
	digits.Size = UDim2.fromScale(0.8, 0.8)
	digits.Position = UDim2.fromScale(0.1, 0.1)
	digits.BackgroundTransparency = 1
	digits.Text = "3:00"
	digits.TextColor3 = Color3.fromRGB(244, 244, 240)
	digits.Font = Enum.Font.Code
	digits.TextScaled = true
	digits.Parent = gui
end

-- 観葉植物（鉢・幹・葉 3 つ）
local function buildPlants(ctx, folder)
	for i, pl in ipairs(D.plants) do
		local base = ctx.pos(pl[1], 0, pl[2])
		local s = pl[3] or 1
		-- GYM-REAL-001: 大きな葉の観葉植物（白い鉢・高さ約 1.4m × s）
		if placeKit(folder, "Plant", CFrame.new(base) * CFrame.Angles(0, i * 1.3, 0), s) then
			continue
		end
		deco(folder, "Plant_Pot_" .. i, Vector3.new(1.3 * s, 1.5 * s, 1.5 * s), upright(base + Vector3.new(0, 0.65 * s, 0)), Color3.fromRGB(232, 228, 218), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		deco(folder, "Plant_Trunk_" .. i, Vector3.new(2.2 * s, 0.22 * s, 0.22 * s), upright(base + Vector3.new(0, 2.3 * s, 0)), Color3.fromRGB(120, 92, 64), Enum.Material.Wood, Enum.PartType.Cylinder)
		local leaves = { { 0, 3.9, 0, 2.3 }, { 0.75, 3.2, 0.35, 1.6 }, { -0.6, 3.3, -0.45, 1.7 } }
		for j, lf in ipairs(leaves) do
			local d = lf[4] * s
			deco(folder, ("Plant_Leaf_%d_%d"):format(i, j), Vector3.new(d, d, d), CFrame.new(base + Vector3.new(lf[1] * s, lf[2] * s, lf[3] * s)), Color3.fromRGB(72 + j * 8, 138 + j * 6, 84), Enum.Material.Grass, Enum.PartType.Ball)
		end
	end
end

-- 給水機（白い箱と青いボトル）
local function buildWater(ctx, folder)
	local W = D.water
	local base = ctx.pos(W.x, 0, W.y)
	-- GYM-REAL-001: ウォーターサーバー（前 = 西・部屋の側）。北に向けると、蛇口が窓と受付の箱のあいだにはさまって見えなかった（PC の確認）
	if placeKit(folder, "WaterServer", CFrame.new(base) * CFrame.Angles(0, -math.pi / 2, 0), 1) then
		return
	end
	deco(folder, "Water_Body", Vector3.new(1.15, 3.4, 1.15), CFrame.new(base + Vector3.new(0, 1.7, 0)), Color3.fromRGB(240, 240, 238), Enum.Material.SmoothPlastic)
	local bottle = deco(folder, "Water_Bottle", Vector3.new(1.3, 0.95, 0.95), upright(base + Vector3.new(0, 4.05, 0)), Color3.fromRGB(120, 190, 235), Enum.Material.Glass, Enum.PartType.Cylinder)
	bottle.Transparency = 0.35
	deco(folder, "Water_Tap", Vector3.new(0.5, 0.3, 0.12), CFrame.new(base + Vector3.new(0, 2.6, -0.6)), Color3.fromRGB(60, 62, 68), Enum.Material.Metal)
end

-- ストレッチ・シャドーコーナーの床のマット（うすい色の板。足が少しめりこむだけで、つまずかない）
local function buildMats(ctx, folder)
	for i, m in ipairs(D.mats) do
		local size = Vector3.new((m.x1 - m.x0) * S, 0.02, (m.y1 - m.y0) * S) / MPS
		local mat = deco(folder, "StretchMat_" .. i, size, CFrame.new(ctx.pos((m.x0 + m.x1) / 2, 0.01, (m.y0 + m.y1) / 2)), rgb(m.color), Enum.Material.Fabric)
		mat.CastShadow = false
	end
end

-- 窓ぎわの床の明るい帯。斜めのガラスの壁（GymPlan.WALLS の glassCurtain）のガラス 1 枚ごとに、うすい色の板を 1 枚（縦の桟の影のすき間が残る）
local function buildSunBands(ctx, folder)
	local B = D.sunBands
	for _, w in ipairs(GymPlan.WALLS) do
		if w.kind == "glassCurtain" then
			local from = Vector3.new(w.from[1] * S, 0, w.from[2] * S) -- 倍率をかけた水平の位置（m）
			local to = Vector3.new(w.to[1] * S, 0, w.to[2] * S)
			local len = (to - from).Magnitude
			local d = (to - from).Unit
			local inward = Vector3.new(-d.Z, 0, d.X) -- 部屋の中（西）へ
			if inward.X > 0 then
				inward = -inward
			end
			local count = math.max(1, math.floor(len / w.mullionSpacing + 0.5)) -- GymShell のガラスの枚数と同じ数え方
			local step = len / count
			for i = 0, count - 1 do
				local mid = from + d * ((i + 0.5) * step) + inward * (B.inset + B.length / 2)
				local band = deco(
					folder,
					"SunBand",
					Vector3.new(step - 0.14, 0.012, B.length) / MPS,
					CFrame.fromMatrix(ctx.origin + Vector3.new(mid.X, 0.008, mid.Z) / MPS, d, Vector3.yAxis),
					rgb(B.color),
					Enum.Material.SmoothPlastic
				)
				band.Transparency = B.transparency
			end
		end
	end
end

-- リングのエプロン（台座の南と東の面）の色の帯と「ANCHORAGE」の文字（正面の看板と同じ、ふつうのフォントの文字だけ）。
-- マットの上には何も足さない。帯は台座の面から 3cm だけ外（リングアウトの判定はマットの大きさで決まるので関係しない）
local function buildApron(ctx, folder, props)
	local ring = props and props:FindFirstChild("ring_01")
	local platform = ring and ring:FindFirstChild("Ring_Platform", true)
	if not platform then
		return
	end
	local A = D.apron
	local half = platform.Size.X / 2
	local center = platform.Position
	local sides = {
		{ name = "South", offset = Vector3.new(0, 0, half + 0.06), face = Enum.NormalId.Back, yaw = 0 },
		{ name = "East", offset = Vector3.new(half + 0.06, 0, 0), face = Enum.NormalId.Back, yaw = 90 },
	}
	for _, s in ipairs(sides) do
		local band = deco(
			folder,
			"Apron_" .. s.name,
			Vector3.new(platform.Size.X, platform.Size.Y - 0.1, 0.1),
			CFrame.new(center + s.offset) * CFrame.Angles(0, math.rad(s.yaw), 0),
			rgb(A.color),
			Enum.Material.Fabric
		)
		local gui = Instance.new("SurfaceGui")
		gui.Name = "ApronText"
		gui.Face = s.face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 1
		gui.Parent = band
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(0.5, 0.62)
		label.Position = UDim2.fromScale(0.25, 0.19)
		label.BackgroundTransparency = 1
		label.Text = A.text
		label.TextColor3 = rgb(A.textColor)
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.Parent = gui
	end
end

-- GYM-105: 壁の上のオフホワイトの帯（写真）
local function buildUpperBand(ctx, folder)
	local B = D.upperBand
	local color = rgb(GymPlan.COLORS.wallUpper)
	local h0, h1 = B.from0, H.gym
	for i, run in ipairs(B.runs) do
		local mid, len = (run.from + run.to) / 2, (run.to - run.from) * S
		local off = run.out * B.depth / 2 / MPS
		if run.axis == "x" then
			deco(folder, "UpperBand_" .. i, Vector3.new(B.depth, h1 - h0, len) / MPS, CFrame.new(ctx.pos(run.at, (h0 + h1) / 2, mid) + Vector3.new(off, 0, 0)), color)
		else
			deco(folder, "UpperBand_" .. i, Vector3.new(len, h1 - h0, B.depth) / MPS, CFrame.new(ctx.pos(mid, (h0 + h1) / 2, run.at) + Vector3.new(0, 0, off)), color)
		end
	end
end

-- GYM-105: 開いたままの木の扉と白い枠（見た目だけ。通るじゃまをしない）
local function buildDoors(ctx, folder)
	local wallY, half = 10.1925, GymPlan.THICKNESS.partition / 2
	local frame, leaf = rgb(GymPlan.COLORS.doorFrame), rgb(GymPlan.COLORS.door)
	local top = H.interiorDoor
	for i, d in ipairs(D.doors) do
		local width = d.span[2] - d.span[1]
		local y = wallY + d.swing * (half + width / 2)
		deco(folder, "Door_" .. i, Vector3.new(0.035, top - d.base, width) / MPS, CFrame.new(ctx.pos(d.hinge, (d.base + top) / 2, y)), leaf, Enum.Material.Wood)
		for j, x in ipairs(d.span) do
			deco(folder, ("DoorJamb_%d_%d"):format(i, j), Vector3.new(0.04, top, half * 2 + 0.03) / MPS, CFrame.new(ctx.pos(x, top / 2, wallY)), frame)
		end
		deco(folder, "DoorHead_" .. i, Vector3.new(width + 0.04, 0.04, half * 2 + 0.03) / MPS, CFrame.new(ctx.pos((d.span[1] + d.span[2]) / 2, top, wallY)), frame)
	end
end

-- GYM-105: 図面の手洗い・ハンガーラック・棚・シャワー（外形は図面。見た目だけ）
local function buildFixtures(ctx, folder)
	local white, steel, wood = Color3.fromRGB(242, 242, 238), Color3.fromRGB(150, 154, 160), rgb(GymPlan.COLORS.door)
	for i, f in ipairs(D.fixtures) do
		local base = f.base or 0
		local cx, cy = (f.x0 + f.x1) / 2, (f.y0 + f.y1) / 2
		local w, d = f.x1 - f.x0, f.y1 - f.y0
		local function part(name, sx, sh, sy, x, h, y, color, material)
			return deco(folder, ("%s_%d"):format(name, i), Vector3.new(sx, sh, sy) / MPS, CFrame.new(ctx.pos(x, base + h, y)), color, material)
		end
		if f.kind == "basin" then
			part("Basin_Body", w, f.h, d, cx, f.h / 2, cy, white)
			part("Basin_Bowl", w * 0.6, 0.02, d * 0.6, cx, f.h + 0.01, cy, steel, Enum.Material.Metal)
		elseif f.kind == "shelf" then
			part("Shelf_Top", w, 0.03, d, cx, f.h, cy, wood, Enum.Material.Wood)
			part("Shelf_Mid", w, 0.03, d, cx, f.h / 2, cy, wood, Enum.Material.Wood)
			part("Shelf_SideW", 0.03, f.h, d, f.x0 + 0.015, f.h / 2, cy, wood, Enum.Material.Wood)
			part("Shelf_SideE", 0.03, f.h, d, f.x1 - 0.015, f.h / 2, cy, wood, Enum.Material.Wood)
		elseif f.kind == "hanger" then
			part("Hanger_Bar", 0.03, 0.03, d, cx, f.h, cy, steel, Enum.Material.Metal)
			part("Hanger_PostN", 0.03, f.h, 0.03, cx, f.h / 2, f.y0 + 0.015, steel, Enum.Material.Metal)
			part("Hanger_PostS", 0.03, f.h, 0.03, cx, f.h / 2, f.y1 - 0.015, steel, Enum.Material.Metal)
		elseif f.kind == "shower" then
			part("Shower_Tray", w, 0.06, d, cx, 0.03, cy, white)
			part("Shower_Pole", 0.03, f.h, 0.03, f.x1 - 0.1, f.h / 2, cy, steel, Enum.Material.Metal)
			part("Shower_Head", 0.18, 0.04, 0.14, f.x1 - 0.18, f.h, cy, steel, Enum.Material.Metal)
		end
	end
end

-- GYM-105: リングのマットのふちの水色の帯（見た目だけ。マットの面のすぐ上の、うすい板）
local function buildMatEdge(folder, props)
	local ring = props:FindFirstChild("ring_01")
	local mat = ring and ring:FindFirstChild("Ring_Mat", true)
	if not mat then
		return
	end
	local E = D.matEdge
	local w = E.width / MPS
	local size, center = mat.Size, mat.Position
	local y = center.Y + size.Y / 2 + 0.02
	local ox, oz = size.X / 2 - w / 2, size.Z / 2 - w / 2
	for i, e in ipairs({
		{ Vector3.new(size.X, 0.03, w), 0, oz },
		{ Vector3.new(size.X, 0.03, w), 0, -oz },
		{ Vector3.new(w, 0.03, size.Z - w * 2), ox, 0 },
		{ Vector3.new(w, 0.03, size.Z - w * 2), -ox, 0 },
	}) do
		deco(folder, "MatEdge_" .. i, e[1], CFrame.new(center.X + e[2], y, center.Z + e[3]), rgb(E.color), Enum.Material.Fabric)
	end
	-- 北と南の帯の両はしの黄色（帯の上に、ほんの少し重ねる）
	local a = E.accentLength / MPS
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			deco(folder, "MatAccent", Vector3.new(a, 0.03, w), CFrame.new(center.X + sx * (size.X - a) / 2, y + 0.01, center.Z + sz * oz), rgb(E.accent), Enum.Material.Fabric)
		end
	end
end

-- GYM-105: 受付まわりのいす・丸い照明・緑の壁（写真。見た目だけ・光源は足さない）
local function buildReception(ctx, folder)
	local R = D.reception
	local white, steel = Color3.fromRGB(240, 238, 232), Color3.fromRGB(190, 194, 198)
	local function round(name, height, dia, pos, color, material)
		return deco(folder, name, Vector3.new(height, dia, dia) / MPS, upright(pos), color, material, Enum.PartType.Cylinder)
	end
	for i, x in ipairs(R.stools.xs) do
		local s = R.stools
		-- GYM-REAL-001: 丸いす（台・柱・足のせの輪・クッション）
		if placeKit(folder, "Stool", CFrame.new(ctx.pos(x, 0, s.y)) * CFrame.Angles(0, i * 0.9, 0), s.h / 0.726) then
			continue
		end
		round("Stool_Base_" .. i, 0.03, 0.4, ctx.pos(x, 0.015, s.y), white)
		round("Stool_Pole_" .. i, s.h - 0.05, 0.05, ctx.pos(x, s.h / 2, s.y), steel, Enum.Material.Metal)
		round("Stool_Seat_" .. i, 0.08, 0.38, ctx.pos(x, s.h, s.y), white)
	end
	for i, x in ipairs(R.globes.xs) do
		local g = R.globes
		local bottom = g.h + g.size / 2
		round("Globe_Cord_" .. i, H.gym - bottom, 0.015, ctx.pos(x, (H.gym + bottom) / 2, g.y), Color3.fromRGB(60, 60, 64))
		local d = g.size / MPS
		deco(folder, "Globe_" .. i, Vector3.new(d, d, d), CFrame.new(ctx.pos(x, g.h, g.y)), Color3.fromRGB(255, 244, 220), Enum.Material.Neon, Enum.PartType.Ball)
	end
	local w = R.greenWall
	local width, height = w.y1 - w.y0, w.h1 - w.h0
	deco(folder, "GreenWall", Vector3.new(0.05, height, width) / MPS, CFrame.new(ctx.pos(w.x - 0.025, (w.h0 + w.h1) / 2, (w.y0 + w.y1) / 2)), Color3.fromRGB(58, 104, 62), Enum.Material.Fabric)
	for i = 0, 9 do
		local col, row = i % 5, math.floor(i / 5)
		local d = (0.24 + (i % 3) * 0.03) / MPS
		-- 葉は壁にそってうすく（0.02m）。厚いと、となりの看板の文字にかかる
		local pos = ctx.pos(w.x - 0.06, w.h0 + height * (row + 0.5) / 2, w.y0 + width * (col + 0.5) / 5)
		deco(folder, "GreenWall_Leaf_" .. i, Vector3.new(0.02 / MPS, d, d), CFrame.new(pos), Color3.fromRGB(66 + (i % 3) * 14, 124 + (i % 2) * 16, 70), Enum.Material.Fabric)
	end
end

-- GYM-105: 写真の小物（入口わきのいすとロッカー・サボテン・ダンベルの棚・壁の扇風機・更衣室の文字。見た目だけ）
local function buildPhotoItems(ctx, folder)
	local P = D.photo
	local white, steel, wood = Color3.fromRGB(240, 238, 232), Color3.fromRGB(176, 180, 186), Color3.fromRGB(132, 104, 76)
	local function block(name, b, h0, h1, color, material)
		local size = Vector3.new(b.x1 - b.x0, h1 - h0, b.y1 - b.y0) / MPS
		return deco(folder, name, size, CFrame.new(ctx.pos((b.x0 + b.x1) / 2, (h0 + h1) / 2, (b.y0 + b.y1) / 2)), color, material)
	end
	local function round(name, x, y, h0, h1, dia, color)
		return deco(folder, name, Vector3.new(h1 - h0, dia, dia) / MPS, upright(ctx.pos(x, (h0 + h1) / 2, y)), color, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	end
	-- 受付の黄色い下がり壁と天井
	local RY = P.receptionYellow
	local yellow = rgb(RY.color)
	local so = RY.soffit
	block("ReceptionSoffit", { x0 = so.x0, x1 = so.x1, y0 = so.y - so.thickness / 2, y1 = so.y + so.thickness / 2 }, so.h0, H.gym, yellow)
	block("ReceptionCeiling", RY.ceiling, H.gym - 0.01, H.gym, yellow)
	-- 主扉の西の白い靴箱（格子の線は少し濃い白）
	local sb = P.shoe
	block("ShoeShelf", sb, 0, sb.h, white)
	for i = 1, sb.cols - 1 do
		local x = sb.x0 + (sb.x1 - sb.x0) * i / sb.cols
		block("ShoeShelf_V_" .. i, { x0 = x - 0.01, x1 = x + 0.01, y0 = sb.y1, y1 = sb.y1 + 0.01 }, 0, sb.h, steel)
	end
	for i = 1, sb.rows - 1 do
		local h = sb.h * i / sb.rows
		block("ShoeShelf_H_" .. i, { x0 = sb.x0, x1 = sb.x1, y0 = sb.y1, y1 = sb.y1 + 0.01 }, h - 0.01, h + 0.01, steel)
	end
	-- 非常口の表示（緑の板・文字なし）
	local ex = P.exitSign
	block("ExitSign", { x0 = ex.x - ex.width / 2, x1 = ex.x + ex.width / 2, y0 = ex.y, y1 = ex.y + 0.03 }, ex.h - ex.height / 2, ex.h + ex.height / 2, Color3.fromRGB(40, 170, 90), Enum.Material.Neon)
	-- 入口わき
	local bench = P.stand.bench
	block("EntranceBench_Top", bench, bench.h - 0.05, bench.h, wood, Enum.Material.Wood)
	for i, x in ipairs({ bench.x0, bench.x1 - 0.05 }) do
		block("EntranceBench_Leg_" .. i, { x0 = x, x1 = x + 0.05, y0 = bench.y0, y1 = bench.y1 }, 0, bench.h - 0.05, wood, Enum.Material.Wood)
	end
	local locker = P.stand.locker
	block("EntranceLocker", locker, 0, locker.h, white, Enum.Material.Metal)
	for i = 1, 3 do
		local h = locker.h * i / 4
		block("EntranceLocker_Line_" .. i, { x0 = locker.x0 - 0.015, x1 = locker.x0, y0 = locker.y0, y1 = locker.y1 }, h - 0.01, h + 0.01, steel)
	end
	-- サボテン（鉢・幹・うで 2 つ）
	local c = P.cactus
	local green = Color3.fromRGB(74, 112, 84)
	-- GYM-REAL-001: うねのある柱サボテン（うで 2 本・鉄の鉢）
	if not placeKit(folder, "Cactus", CFrame.new(ctx.pos(c.x, 0, c.y)), c.h / 1.70) then
		round("Cactus_Pot", c.x, c.y, 0, 0.3, 0.32, steel)
		round("Cactus_Trunk", c.x, c.y, 0.3, c.h, 0.13, green)
		round("Cactus_ArmW", c.x - 0.11, c.y, 0.5, c.h * 0.7, 0.09, green)
		round("Cactus_ArmE", c.x + 0.11, c.y, 0.6, c.h * 0.55, 0.09, green)
	end
	-- ダンベルの棚
	local w = P.wire
	for i, h in ipairs({ 0.15, 0.5, w.h }) do
		block("WireRack_Shelf_" .. i, w, h - 0.015, h, white, Enum.Material.Metal)
	end
	for i, corner in ipairs({ { w.x0, w.y0 }, { w.x1, w.y0 }, { w.x0, w.y1 }, { w.x1, w.y1 } }) do
		round("WireRack_Post_" .. i, corner[1], corner[2], 0, w.h, 0.025, white)
	end
	local colors = { { 110, 200, 70 }, { 232, 70, 130 }, { 240, 120, 50 }, { 60, 64, 110 } }
	for i, color in ipairs(colors) do
		local x = w.x0 + (w.x1 - w.x0) * (i - 0.5) / #colors
		-- GYM-REAL-001: 六角のダンベル（上の段と中の段に 1 つずつ・棚の奥行きの向きに寝かせる）
		local placed = placeKit(folder, "Dumbbell", CFrame.new(ctx.pos(x, w.h, (w.y0 + w.y1) / 2)) * CFrame.Angles(0, math.pi / 2, 0), 1, { Heads = rgb(color) })
		if placed then
			placeKit(folder, "Dumbbell", CFrame.new(ctx.pos(x, 0.5, (w.y0 + w.y1) / 2)) * CFrame.Angles(0, math.pi / 2, 0), 1, { Heads = rgb(color) })
			continue
		end
		local d = 0.12 / MPS
		deco(folder, "WireRack_Item_" .. i, Vector3.new(d, d, d), CFrame.new(ctx.pos(x, w.h + 0.06, (w.y0 + w.y1) / 2)), rgb(color), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	end
	-- 壁の扇風機（回らない）
	for i, f in ipairs(P.fans) do
		-- GYM-REAL-001: かごと羽の見える壁の扇風機（前 = 部屋の中）
		if placeKit(folder, "WallFan", CFrame.new(ctx.pos(f.x, f.h, f.y)) * (if f.out == 1 then CFrame.identity else CFrame.Angles(0, math.pi, 0)), 1) then
			continue
		end
		local face = CFrame.new(ctx.pos(f.x, f.h, f.y + f.out * 0.14)) * CFrame.Angles(0, math.rad(90), 0)
		deco(folder, "WallFan_Cage_" .. i, Vector3.new(0.08, 0.4, 0.4) / MPS, face, steel, Enum.Material.Metal, Enum.PartType.Cylinder)
		deco(folder, "WallFan_Hub_" .. i, Vector3.new(0.1, 0.1, 0.1) / MPS, face, Color3.fromRGB(70, 74, 80), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		deco(folder, "WallFan_Arm_" .. i, Vector3.new(0.05, 0.05, 0.1) / MPS, CFrame.new(ctx.pos(f.x, f.h, f.y + f.out * 0.05)), steel, Enum.Material.Metal)
	end
	-- 更衣室の文字（壁に白い文字だけ）
	for i, l in ipairs(P.labels) do
		local size = if l.face == "Left" then Vector3.new(0.02, l.height, l.width) else Vector3.new(l.width, l.height, 0.02)
		local plate = deco(folder, "RoomLabel_" .. i, size / MPS, CFrame.new(ctx.pos(l.x, l.h, l.y)), rgb(GymPlan.COLORS.wall))
		plate.Transparency = 1
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId[l.face]
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 60
		gui.Parent = plate
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = l.text
		label:SetAttribute("NoTranslate", true) -- I18N-001: 札は日本語・韓国語・英語が書いてある本物の札。訳すと同じ言語が 2 行になる
		label.TextColor3 = Color3.fromRGB(250, 250, 246)
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.Parent = gui
	end
end

-- parent: SmashWorld・props: GymProps.build の戻り値（無くてもよい）。戻り値: GymDecor の Folder
function GymDecor.build(parent, props)
	local origin = Config.GYM_PLAN.ORIGIN
	local ctx = {
		origin = origin,
		pos = function(X, h, Y)
			return origin + GymPlan.planVector(X, h, Y)
		end,
	}
	local folder = Instance.new("Folder")
	folder.Name = "GymDecor"
	buildSeams(ctx, folder)
	buildBaseboards(ctx, folder)
	buildClock(ctx, folder)
	buildPlants(ctx, folder)
	buildWater(ctx, folder)
	buildMats(ctx, folder)
	buildSunBands(ctx, folder)
	buildUpperBand(ctx, folder)
	buildDoors(ctx, folder)
	buildFixtures(ctx, folder)
	buildReception(ctx, folder)
	buildPhotoItems(ctx, folder)
	if props then
		buildMatEdge(folder, props)
		buildRackGear(ctx, folder)
		buildApron(ctx, folder, props)
	end
	local n = 0
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	folder:SetAttribute("PartCount", n)
	folder.Parent = parent
	return folder
end

return GymDecor
