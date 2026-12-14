-- TOWN-001: 福岡の街の 4 つのエリアと、扉の前の広場。座標は街の座標（TownKit の説明を参照。x = 右・z = 前・y = 高さ）。
-- どの建物も、実物を見て自分で簡単な形に作り直したもの（箱・円柱・玉）。会社・店の名前やロゴ、実物の看板・紋は入れない。
-- K = TownKit.new(...)・parent = エリアの Folder・text = Config.FUKUOKA_TOWN.TEXT・rng = 並びを決める乱数（種は Config。毎回同じ並び）
local TownKit = require(script.Parent.TownKit)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("TenjinLayout")) -- TOWN-003: 天神の建物の配置（Blender と同じ表）
local Plateau = require(Shared:WaitForChild("PlateauLayout")) -- TOWN-003: 博多駅・百道の PLATEAU の建物（範囲と当たりの箱）
local Homan = require(Shared:WaitForChild("HomanShape")) -- TOWN-003: 宝満山の段々の形（国土地理院の標高タイルの等高線）
local Config = require(Shared:WaitForChild("Config")) -- TOWN-009: くり返し部品の設定（天神の並木を TownProps に一本化するか）
local PropsLayout = require(Shared:WaitForChild("TownPropsLayout")) :: any -- TOWN-009 中洲: 川ぞいの屋台の場所（見た目のくり返し部品と同じ表）

local rgb = TownKit.rgb

local FukuokaAreas = {}

local RED = rgb(214, 62, 52) -- 朱（鳥居・橋）
local DARK_ROOF = rgb(70, 68, 74)
local STONE = rgb(186, 182, 172)
local WOOD = rgb(150, 110, 76)
local WHITE_WALL = rgb(246, 240, 228)
local GLASS = rgb(160, 205, 232)
local GREEN = rgb(110, 176, 96)

-- ふつうの建物の色（明るいおもちゃの街）
local CITY = { rgb(244, 226, 196), rgb(214, 228, 240), rgb(248, 214, 200), rgb(222, 236, 214), rgb(236, 222, 240), rgb(250, 240, 214), rgb(204, 220, 226) }
local CITY_ROOF = { rgb(120, 130, 146), rgb(190, 96, 84), rgb(96, 140, 120), rgb(150, 150, 156), rgb(84, 110, 160) }
local OLD = { rgb(246, 240, 228), rgb(234, 224, 204), rgb(226, 214, 196) } -- 古い町なみ（白い壁）
local OLD_ROOF = { rgb(74, 72, 78), rgb(92, 84, 80) }

-- TOWN-003: (x, z) が PLATEAU の建物と道を使う範囲（天神・博多駅・百道）か。margin だけ広げて見る
local PLATEAU_WINDOWS = { { -50, 62, 44, 140 } }
FukuokaAreas.TENJIN_WINDOW = PLATEAU_WINDOWS[1] -- TOWN-004: 天神の範囲（地区の区切り〔TownDistricts〕が同じ数字を使う）
for _, key in ipairs({ "hakata", "momochi" }) do
	if Plateau[key] then
		table.insert(PLATEAU_WINDOWS, Plateau[key].window)
	end
end
local function inPlateauWindow(x, z, margin)
	margin = margin or 0
	for _, w in ipairs(PLATEAU_WINDOWS) do
		if x > w[1] - margin and x < w[2] + margin and z > w[3] - margin and z < w[4] + margin then
			return true
		end
	end
	return false
end

-- 四角い区画に、ふつうの建物を格子に並べる（通り道を 3.5 studs 以上あける）。
-- TOWN-003: PLATEAU の範囲にかかる建物は作らない（乱数は同じだけ使うので、ほかの建物の並びは変わらない）
local function fill(K, parent, rng, name, x0, x1, z0, z1, hMin, hMax, cell, walls, roofs)
	cell = cell or 9
	walls, roofs = walls or CITY, roofs or CITY_ROOF
	local nx = math.max(1, math.floor((x1 - x0) / cell))
	local nz = math.max(1, math.floor((z1 - z0) / cell))
	local sx, sz = (x1 - x0) / nx, (z1 - z0) / nz
	for i = 1, nx do
		for j = 1, nz do
			local w = math.max(3.5, math.min(sx - 3.5, rng:NextNumber(4.5, 6.5)))
			local d = math.max(3.5, math.min(sz - 3.5, rng:NextNumber(4.5, 6.5)))
			local h = rng:NextNumber(hMin, hMax)
			local wall, roof = walls[rng:NextInteger(1, #walls)], roofs[rng:NextInteger(1, #roofs)]
			local cx, cz = x0 + (i - 0.5) * sx, z0 + (j - 0.5) * sz
			if not inPlateauWindow(cx, cz, math.max(w, d) / 2) then
				K.building(parent, name, cx, cz, w, d, h, wall, roof)
			end
		end
	end
end

-- 屋台（台・屋根・のれん・赤いちょうちん）。当たりは台だけ
-- keepLook = true: 見た目のメッシュがある街でも、屋台の見た目（台・屋根・柱・ちょうちん）を Luau の部品で出す
-- （TOWN-009 中洲: 博多のメッシュから屋台を外したので、くり返し部品を出さない設定のときの代わり。Codex の指摘・PR #78）
local function yatai(K, parent, x, z, label, keepLook)
	local deco = { collide = false, keep = keepLook == true }
	local counter = K.box(parent, "Yatai_Counter", x - 2, x + 2, 0, 1.5, z - 1, z + 1, WOOD)
	if keepLook and counter then
		counter.Transparency = 0 -- meshMode では当たりだけ（透明）になるので、見た目にもどす
	end
	K.box(parent, "Yatai_Roof", x - 2.5, x + 2.5, 3.4, 3.8, z - 1.6, z + 1.6, rgb(206, 70, 60), deco)
	K.box(parent, "Yatai_PostL", x - 2.1, x - 1.9, 1.5, 3.4, z + 0.8, z + 1, WOOD, deco)
	K.box(parent, "Yatai_PostR", x + 1.9, x + 2.1, 1.5, 3.4, z + 0.8, z + 1, WOOD, deco)
	-- YATAI-SCALE-002: のれんの下を 2.4 → 2.7 へ上げた（実寸の街で 1 倍の体の頭〔約 1.8 m〕がのれんに重なっていた）
	K.sign(parent, "Yatai_Noren", x, 3.05, z - 1.5, 4.4, 0.7, label, { bg = rgb(250, 246, 236), fg = rgb(190, 50, 44) })
	-- FIX-NATURAL-001: ちょうちんは屋根のはし（x + 2.5 まで・下の面 3.4）からひもでつるす（前は屋根の外の宙に浮いていた）
	K.box(parent, "Yatai_LanternCord", x + 2.42, x + 2.48, 3.1, 3.42, z - 1.58, z - 1.52, rgb(60, 50, 44), deco)
	K.ball(parent, "Yatai_Lantern", x + 2.45, 2.72, z - 1.55, 0.8, rgb(232, 64, 50), deco)
end

-- TOWN-009 中洲: 川ぞいの屋台の列の、当たりの台（高さ 1.4・ジャンプでこえられる）とのれんの字（客の側）。
-- 見た目は TownProps（assets/blender/build_town_props.py の prop_yatai）。場所と向きは TownPropsLayout.json の nakasu（gen_props.py が書く・同じ表）。
-- くり返し部品を出さない設定（PROPS.ENABLED = false・AREAS に nakasu が無い・街のメッシュを使わない）のときは、今までどおりの 2 台（箱の屋台）にもどす
local function nakasuYatai(K, parent, text)
	local P = Config.FUKUOKA_TOWN.PROPS
	-- くり返し部品は、街のメッシュがあるとき（K.meshMode）だけ FukuokaTown が置く（TownProps.build）。メッシュが無い・使わないときも前の 2 台へ（Codex の指摘・PR #78）
	local on = K.meshMode == true and P and P.ENABLED == true and table.find(P.AREAS or {}, "nakasu") ~= nil
	local rows = on and PropsLayout.nakasu or nil
	if type(rows) ~= "table" then
		-- 博多のメッシュには、もう屋台が無い（v10）。見た目も Luau の部品で出す
		yatai(K, parent, -64, 52, text.ramen, true)
		yatai(K, parent, -64, 62, text.ramen, true)
		return
	end
	local names = text.yatai or { text.ramen }
	local n = 0
	for _, row in ipairs(rows) do
		local kind, x, z, yaw = row[1], row[2], row[3], row[4] or 0
		if string.find(kind, "^yatai_") then
			n += 1
			-- 部品の局所（前 = -z・台は x -2.1〜2.1・z -0.85〜0.95）→ 街の座標。yaw は gen_props.py の yaw_facing（前の向き = (sin, -cos)）
			local r = math.rad(yaw)
			local fx, fz = math.sin(r), -math.cos(r) -- 前（客の側）の向き
			local cx, cz = x - fx * 0.05, z - fz * 0.05 -- 台の中心（局所 z = 0.05）
			K.box(parent, "Yatai_Counter", cx - 2.1, cx + 2.1, 0, 1.4, cz - 0.9, cz + 0.9, WOOD, { yaw = yaw })
			-- のれん（屋根の前のはし・高さ 4.15〜4.95）。字は前とうしろの両方に出る
			local sx, sz = x + fx * 1.32, z + fz * 1.32
			K.sign(parent, "Yatai_Noren", sx, 4.55, sz, 3.7, 0.8, names[(n - 1) % #names + 1], { bg = rgb(46, 58, 102), fg = rgb(250, 246, 236), yaw = yaw })
		end
	end
end

-- TOWN-009 百道: 浜のうしろの木の板の道・浜のねいす・海の上の建物（浜から木の道でわたる台と、白い壁と青い屋根）。
-- 実物の「海の上に建つ建物」をもとに、自分で簡単な形に作った（名前・ロゴ・字なし）。コードの部品だけ（アップロードなし・メッシュの街でも残す keep）。
-- Grok の講評（2026-11-26・仮説）を受けて: 木の道は 2 人ぶんの幅（4）・まわりに低い柵（ジャンプでこえられる 1.0）・出口は浜へもどる木の道 1 つ。
-- 落ちても水は浅く（深さ 1.4）、ジャンプで上がれる（FukuokaTown の WATER_TOP）
local function momochiSeaside(K, parent)
	local wood, rail = rgb(190, 150, 110), rgb(236, 236, 232)
	local walk = { keep = true, mat = Enum.Material.WoodPlanks }
	local deco = { collide = false, keep = true }
	-- 浜のうしろの板の道（見た目だけ・砂のすぐ上）
	K.box(parent, "Boardwalk", 84, 188, 0.07, 0.12, 11.4, 14, wood, { collide = false, keep = true, mat = Enum.Material.WoodPlanks })
	-- 浜のねいす（パラソルのとなり・頭は浜の奥＝+z）
	for i, p in ipairs({ { 100, 4 }, { 116, 5 }, { 142, 4 }, { 160, 5 }, { 176, 4 } }) do
		local x, z = p[1] + 1.9, p[2] + 0.4
		K.box(parent, "Lounger_Frame" .. i, x - 0.5, x + 0.5, 0.07, 0.42, z - 1.1, z + 0.5, rail, deco)
		K.box(parent, "Lounger_Mat" .. i, x - 0.45, x + 0.45, 0.42, 0.5, z - 1.05, z + 0.45, rgb(70, 150, 210), deco)
		K.plank(parent, "Lounger_Back" .. i, { x, 0.5, z + 0.45 }, { x, 1.25, z + 1.15 }, 0.9, 0.1, rgb(70, 150, 210), deco)
	end
	-- 海の上の建物: 浜から木の道（x 164〜168・z 1 → -4）・台（x 158〜174・z -10.4〜-4）。上を歩ける
	K.box(parent, "SeaWalk", 164, 168, -0.3, 0.45, -4, 1.2, wood, walk)
	K.box(parent, "SeaDeck", 158, 174, -0.3, 0.45, -10.4, -4, wood, walk)
	for _, p in ipairs({ { 158.4, -10 }, { 173.6, -10 }, { 158.4, -4.4 }, { 173.6, -4.4 }, { 164.3, -1.5 }, { 167.7, -1.5 } }) do
		K.cyl(parent, "SeaDeck_Post", p[1], p[2], -2.2, -0.3, 0.4, rgb(120, 90, 64), deco)
	end
	-- 低い柵（ジャンプでこえられる・当たりあり）。浜へもどる木の道の口（x 164〜168・z -4）は開ける
	-- 当たりは見えない箱（高さ 1.0）。見た目は手すり 2 本と柱（壁に見えないように）
	local function fence(name, x0, x1, z0, z1)
		local hit = K.box(parent, name, x0, x1, 0.45, 1.45, z0, z1, rail, { keep = true })
		if hit then
			hit.Transparency = 1
		end
		K.box(parent, name .. "_Top", x0, x1, 1.3, 1.42, z0, z1, rail, deco)
		K.box(parent, name .. "_Mid", x0, x1, 0.86, 0.94, z0, z1, rail, deco)
		local alongX = (x1 - x0) > (z1 - z0)
		local len = alongX and (x1 - x0) or (z1 - z0)
		local n = math.max(1, math.floor(len / 2))
		for k = 0, n do
			local t = k / n
			local px = alongX and (x0 + (x1 - x0) * t) or (x0 + x1) / 2
			local pz = alongX and (z0 + z1) / 2 or (z0 + (z1 - z0) * t)
			K.box(parent, name .. "_Post", px - 0.08, px + 0.08, 0.45, 1.42, pz - 0.08, pz + 0.08, rail, deco)
		end
	end
	fence("SeaFence_S", 158, 174, -10.4, -10.2)
	fence("SeaFence_W", 158, 158.2, -10.4, -4)
	fence("SeaFence_E", 173.8, 174, -10.4, -4)
	fence("SeaFence_NW", 158, 164, -4.2, -4)
	fence("SeaFence_NE", 168, 174, -4.2, -4)
	fence("SeaWalk_FenceW", 163.8, 164, -4, 0.5)
	fence("SeaWalk_FenceE", 168, 168.2, -4, 0.5)
	-- 白い壁と青い屋根の建物（当たりあり）・小さな塔・浜の側の戸
	K.box(parent, "SeaHouse", 162.5, 169.5, 0.45, 3.6, -9.4, -5.4, rgb(248, 248, 244), { keep = true, shadow = true })
	K.gable(parent, "SeaHouse_Roof", 166, -7.4, 3.6, 7.6, 4.8, 1.2, rgb(70, 120, 190), "x", { keep = true })
	K.box(parent, "SeaHouse_Tower", 167.2, 169, 3.6, 5.6, -8.3, -6.5, rgb(248, 248, 244), { keep = true })
	K.gable(parent, "SeaHouse_TowerRoof", 168.1, -7.4, 5.6, 2.2, 2.2, 1.1, rgb(70, 120, 190), "z", { keep = true })
	K.box(parent, "SeaHouse_Door", 165, 167, 0.45, 2.5, -5.42, -5.36, rgb(150, 110, 76), deco)
	for _, x in ipairs({ 163.4, 168.6 }) do
		K.box(parent, "SeaHouse_Window", x - 0.5, x + 0.5, 1.4, 2.6, -5.42, -5.36, rgb(110, 160, 200), deco)
	end
end

-- TOWN-009 太宰府: 参道の店の当たり（1 けんに箱 1 つ・高さ 3.2・店先の台とひさし（高さ 3.0）までふくむ。台に乗ると頭がひさしにめりこむので、乗れないようにした）。
-- 場所と向きは TownPropsLayout.json の dazaifu（gen_props.py）。部品の局所: 前 = -z・x -2.5〜2.5・z -2.3〜2.25。
-- くり返し部品を出さない設定・メッシュを使わないときは作らない（見えない壁だけが残らないように）
local function dazaifuShops(K, parent)
	local P = Config.FUKUOKA_TOWN.PROPS
	local on = K.meshMode == true and P and P.ENABLED == true and table.find(P.AREAS or {}, "dazaifu") ~= nil
	local rows = on and PropsLayout.dazaifu or nil
	if type(rows) ~= "table" then
		if not K.meshMode then -- メッシュを使わない街では、今までどおり参道の両わきに木を植える
			K.tree(parent, 9, 160, "plum")
			K.tree(parent, 31, 160, "white")
			K.tree(parent, 8, 168, "white")
			K.tree(parent, 32, 168, "plum")
		end
		return
	end
	for _, row in ipairs(rows) do
		local kind, x, z, yaw = row[1], row[2], row[3], row[4] or 0
		if string.find(kind, "^shop_") then
			local r = math.rad(yaw)
			local fx, fz = math.sin(r), -math.cos(r) -- 前（参道の側）の向き
			-- 箱の中心は局所 z = -0.025（-2.3〜2.25）。前の向きへ少しずらす
			local bx, bz = x + fx * 0.025, z + fz * 0.025
			K.box(parent, "Shop_Body", bx - 2.5, bx + 2.5, 0, 3.2, bz - 2.275, bz + 2.275, WOOD, { yaw = yaw })
		end
	end
end

-- TOWN-014: 百道のドームの当たり。数字は assets/blender/build_fukuoka_town.py の DOME と同じ（変えるときは両方）。
-- デッキ（高さ 2.4・歩ける幅 5）・壁・3 階の正面（前へ 1 出た所もぶつかる＝体が床の板にめりこまない）・屋根（円柱を 5 つ重ねる）・大階段（坂）。
-- 中には入れない。名前・ロゴなし。メッシュを使わない街では、この形がそのまま見える
local function bayDome(K, parent)
	local cx, cz, R, DECK_R, H, EAVE, TOP, FRONT = 169, 34, 14, 19, 2.4, 9, 14.6, 212
	local wall, ledge, roof, conc = rgb(171, 147, 125), rgb(207, 199, 185), rgb(142, 104, 84), rgb(177, 171, 161)
	K.cyl(parent, "BayDome_Deck", cx, cz, 0, H, DECK_R * 2, conc, { shadow = true })
	K.cyl(parent, "BayDome_Wall", cx, cz, H, EAVE + 0.4, R * 2, wall, { shadow = true })
	-- 屋根: 見た目と同じ球の一部を、内側から 5 段の円柱で（まん中の高さの板に合わせる）
	local rr, baseY = R - 0.7, EAVE + 0.3
	local h = TOP - baseY - 0.84
	local rad = (rr * rr + h * h) / (2 * h)
	local y0 = EAVE + 0.4
	for i = 1, 5 do
		local r = rr * (1 - (i - 1) / 5) -- この段の半径
		local rm = rr * (1 - (i - 0.5) / 5) -- 段のまん中の所の高さに合わせる
		local y1 = baseY + 0.42 + h - (rad - math.sqrt(rad * rad - rm * rm))
		K.cyl(parent, "BayDome_Roof" .. i, cx, cz, y0, y1, r * 2, roof)
		y0 = y1
	end
	-- 正面（3 階・前へ 1 出る）: 8 つの箱を弧にならべる
	for i = 0, 7 do
		local deg = FRONT - 32 + 8 * (i + 0.5)
		local a = math.rad(deg)
		local r = R + 0.25
		local x, z = cx + r * math.cos(a), cz + r * math.sin(a)
		K.box(parent, "BayDome_Front", x - 0.8, x + 0.8, H, H + 1.35 * 3, z - 1.07, z + 1.07, ledge, { yaw = deg })
	end
	-- 大階段（幅 8）: 見た目の段をはさむ坂。坂の下は箱でうめる（もぐりこめないように）
	local fa = math.rad(FRONT)
	local ux, uz = math.cos(fa), math.sin(fa)
	K.plank(parent, "BayDome_Stairs", { cx + ux * 25.4, 0, cz + uz * 25.4 }, { cx + ux * (DECK_R - 0.5), H, cz + uz * (DECK_R - 0.5) }, 8, 0.6, ledge)
	for _, f in ipairs({ { 18.8, 21.2, 1.3 }, { 21.2, 23.2, 0.6 } }) do
		local rm, half = (f[1] + f[2]) / 2, (f[2] - f[1]) / 2
		local x, z = cx + ux * rm, cz + uz * rm
		K.box(parent, "BayDome_StairFill", x - half, x + half, 0, f[3], z - 4, z + 4, conc, { yaw = FRONT })
	end
end

-- TOWN-014: となりの商業施設の当たり。数字は build_fukuoka_town.py の MALL と同じ（変えるときは両方）。
-- 本体・丸い角・2 階のテラス（歩ける奥行き 約 4）・ドームのデッキへの平らな橋（東のはしまでうめて、せまいすき間を作らない）・地面へ下りる階段。
-- 中には入れない（くもりガラスだけで、戸は作らない）。名前・ロゴ・店の看板なし
local function bayMall(K, parent)
	local X0, X1, Z0, Z1, CORNER, OUT, TX0, TZ0, H, ROOF = 144, 170.5, 59, 65, 5.5, 0.6, 149.5, 54.4, 2.4, 7.4
	local wall, band, conc = rgb(208, 202, 190), rgb(247, 247, 249), rgb(177, 171, 161)
	K.box(parent, "BayMall_Body", TX0, X1, 0, ROOF, Z0 - OUT, Z1, wall, { shadow = true })
	local ccx, ccz = X0 + CORNER, Z0 + CORNER
	K.box(parent, "BayMall_West", X0 - OUT, TX0, 0, ROOF, ccz, Z1, wall, { shadow = true })
	-- 角の内がわをうめる（下の 4 つの箱だけだと、屋根から落ちると出られない穴があいていた・2026-11-30 のレイの点検で見つけた）
	K.box(parent, "BayMall_CornerFill", ccx - 3.6, ccx, 0, ROOF, ccz - 3.6, ccz, wall)
	for i = 0, 3 do -- 丸い角（外の面 = 半径 CORNER + OUT）
		local deg = 180 + 22.5 * (i + 0.5)
		local a = math.rad(deg)
		local r0, r1 = 3, CORNER + OUT
		local rm, half = (r0 + r1) / 2, (r1 - r0) / 2
		local x, z = ccx + rm * math.cos(a), ccz + rm * math.sin(a)
		K.box(parent, "BayMall_Corner", x - half, x + half, 0, ROOF, z - 1.22, z + 1.22, wall, { yaw = deg })
	end
	K.box(parent, "BayMall_Terrace", TX0, X1, 0, H, TZ0 - 0.08, Z0 - OUT, band)
	K.box(parent, "BayMall_Bridge", 160, X1, 0, H, 50.6, TZ0 - 0.08, conc)
	local zMid = (TZ0 + Z0 - 0.5) / 2
	K.plank(parent, "BayMall_Stairs", { 143.6, 0, zMid }, { TX0, H, zMid }, Z0 - 0.5 - TZ0, 0.6, conc)
	for _, f in ipairs({ { 147, 149.5, 1.2 }, { 145.2, 147, 0.5 } }) do
		K.box(parent, "BayMall_StairFill", f[1], f[2], 0, f[3], TZ0, Z0 - 0.5, conc)
	end
end

-- 三角柱（上から見て二等辺三角形。とがった先が海＝扉の側を向く）。WedgePart 2 つ
local function triPrism(K, parent, name, x, z, y0, y1, half, depth, color, o)
	local h, ym = y1 - y0, (y0 + y1) / 2
	local function wedge(n, px, xVec, yVec)
		local part = Instance.new("WedgePart")
		part.Name = name .. n
		part.Anchored = true
		part.CanTouch = false
		part.CastShadow = (o ~= nil and o.shadow == true)
		part.Size = Vector3.new(h, half, depth)
		part.CFrame = CFrame.fromMatrix(K.w(px, ym, z), xVec, yVec, Vector3.new(0, 0, -1))
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Reflectance = (o and o.refl) or 0
		if K.meshMode then
			part.Transparency = 1 -- 見た目はメッシュ。ここは当たりだけ
			part.CastShadow = false
		end
		part.Parent = parent
	end
	wedge("_a", x + half / 2, Vector3.new(0, 1, 0), Vector3.new(1, 0, 0))
	wedge("_b", x - half / 2, Vector3.new(0, -1, 0), Vector3.new(-1, 0, 0))
end

-- 扉の前の広場（長浜）: ようこその門・道しるべ・屋台・魚の市場・港のタワー・船 ---------------------------------
-- small = true: 1/13 の街（TOWN-019）。港のタワーと魚市場は、作り直した部品（Town13）を使うので作らない
function FukuokaAreas.plaza(K, parent, text, rng, small)
	K.signPost(parent, "WelcomeGate", 0, 3, 18, 1.8, 10.6, text.welcome, { fg = rgb(30, 110, 150) }) -- TOWN-005: 細く・高く（扉を出たときに、門の下から街の目印が見えるように）
	K.signPost(parent, "GuideBoard", 15, 17, 13, 5.2, 7.2, text.guide, { pps = 30, gymSideOnly = true })
	K.signPost(parent, "BackToGym", -14, 6, 9, 1.8, 5, text.toGym, { fg = rgb(190, 60, 50) })
	if not small then
		-- 港の赤いタワー
		K.cyl(parent, "PortTower_Base", -32, 12, 0, 1, 6, STONE)
		K.cyl(parent, "PortTower_Shaft1", -32, 12, 1, 7, 3.4, RED, { shadow = true })
		K.cyl(parent, "PortTower_Shaft2", -32, 12, 7, 12, 2.7, RED, { collide = false })
		K.cyl(parent, "PortTower_Shaft3", -32, 12, 12, 16, 2.1, RED, { collide = false })
		K.cyl(parent, "PortTower_Deck", -32, 12, 16, 18.4, 5, rgb(250, 246, 240), { collide = false })
		K.cyl(parent, "PortTower_Cap", -32, 12, 18.4, 19.2, 3.2, RED, { collide = false })
		K.cyl(parent, "PortTower_Antenna", -32, 12, 19.2, 23.5, 0.4, rgb(230, 230, 230), { collide = false })
		-- 魚の市場（青い屋根）
		K.box(parent, "FishMarket", 21, 35, 0, 4, 6, 14, rgb(240, 240, 236), { shadow = true })
		K.gable(parent, "FishMarket_Roof", 28, 10, 4, 15.5, 9.5, 2.2, rgb(70, 130, 200), "x")
		K.sign(parent, "FishMarket_Sign", 28, 2.9, 14.25, 9, 1.4, text.market, { fg = rgb(40, 100, 170) })
	end
	-- 屋台（YATAI-PLACE-003: Ryota 2026-12-14「ジムを出て屋台が点在しているので、屋台は博多と中洲のみに集めてください」。
	-- Config.FUKUOKA_TOWN.PLAZA_YATAI = false で、扉の前の広場には置かない。屋台は中洲の列〔Town13Hakata〕だけ）
	if Config.FUKUOKA_TOWN.PLAZA_YATAI ~= false then
		for i, x in ipairs({ -24, -17, -10 }) do
			yatai(K, parent, x, 25, text.ramen)
		end
	end
	if not small then -- 1/13 の街では、川と魚市場に当たる
		K.tree(parent, -38, 24, "round")
		K.tree(parent, 38, 22, "round")
	end
	K.tree(parent, 8, 27, "round", 0.9)
	-- 湾の船（見た目だけ・壁の外）
	K.box(parent, "Ferry_Hull", 62, 78, -1.2, 1, -48, -42, rgb(250, 250, 250), { collide = false })
	K.box(parent, "Ferry_Cabin", 65, 75, 1, 2.6, -47, -43, rgb(120, 180, 220), { collide = false })
	K.cyl(parent, "Ferry_Funnel", 71, -45, 2.6, 4.2, 1.4, rgb(226, 80, 66), { collide = false })
end

-- TOWN-003: 以前の天神は fill で乱数を使っていた。後ろの地区（博多・大濠と百道・太宰府）の並びを変えないように、
-- 同じ回数だけ乱数を進める（建物は作らない）
local function skipFill(rng, x0, x1, z0, z1, cell, walls, roofs)
	cell = cell or 9
	walls, roofs = walls or CITY, roofs or CITY_ROOF
	local nx = math.max(1, math.floor((x1 - x0) / cell))
	local nz = math.max(1, math.floor((z1 - z0) / cell))
	for _ = 1, nx * nz do
		rng:NextNumber(4.5, 6.5)
		rng:NextNumber(4.5, 6.5)
		rng:NextNumber(0, 1)
		rng:NextInteger(1, #walls)
		rng:NextInteger(1, #roofs)
	end
end

-- TOWN-003: (x, z) が天神の建物（自分で作る建物・PLATEAU の建物）の上か（margin だけ広げて見る）
function FukuokaAreas.inTenjinBuilding(x, z, margin)
	margin = margin or 0
	local function hit(b)
		return x > b.x0 - margin and x < b.x1 + margin and z > b.z0 - margin and z < b.z1 + margin
	end
	for _, b in ipairs(Layout.buildings) do
		if hit(b) then
			return true
		end
	end
	for _, b in ipairs(Layout.plateau or {}) do
		if hit(b) then
			return true
		end
	end
	return false
end

-- 天神: 段々の森のビル・赤れんがの館・けごの公園と、TenjinLayout.json の建物（TOWN-003: 最新の天神の街並み。
-- ワンビル・天神ビジネスセンター・大名ガーデンシティなどを、形と高さの比率で作る。会社名・店名・ロゴ・看板の文字は入れない）
function FukuokaAreas.tenjin(K, parent, text, rng)
	K.signPost(parent, "Sign_Tenjin", 0, 46, 16, 1.6, 11, text.tenjin) -- TOWN-005: 細く・高く（道の先の景色をかくさない）
	-- TOWN-003: 段々の森のビルと赤れんがの館は、実物は天神の中心より東（この街の範囲の外）なので、天神の実物の建物（PLATEAU）に置きかえた
	-- 建物（当たり。見た目は Blender のメッシュ。メッシュが無いときは、この箱がそのまま見える）
	-- 自分で作る建物（ワンビル・大名ガーデンシティ）
	for _, b in ipairs(Layout.buildings) do
		local c = rgb(b.col[1], b.col[2], b.col[3])
		K.box(parent, b.id, b.x0, b.x1, 0, b.h, b.z0, b.z1, c, { shadow = b.h >= 12, refl = b.kind == "dgc" and 0.1 or 0 })
	end
	-- 国土交通省 PLATEAU（福岡市 2024 年度）の天神の建物。当たりは上から見た外形の箱（見た目は Blender の実物の形）
	for _, q in ipairs(Layout.plateau or {}) do
		K.box(parent, "Plateau_" .. q.id, q.x0, q.x1, 0, q.h, q.z0, q.z1, rgb(214, 218, 224), { shadow = q.h >= 12 })
	end
	-- けごの公園と小さなお社
	local P = Layout.park
	K.box(parent, "KegoPark_Lawn", P.x0, P.x1, 0, 0.05, P.z0, P.z1, rgb(150, 204, 130), { collide = false })
	K.torii(parent, "KegoShrine_Torii", P.torii[1], P.torii[2], 4, 4, RED, "z")
	K.shrine(parent, "KegoShrine", P.shrine[1], P.shrine[2], 5, 4, 2.6, 0, WHITE_WALL, DARK_ROOF, "x")
	K.tree(parent, P.x0 + 2.5, P.z0 + 3, "sakura")
	K.tree(parent, P.x1 - 2.5, P.z0 + 3, "round")
	K.tree(parent, P.x0 + 2.5, P.z1 - 3, "round", 0.9)
	K.tree(parent, P.x1 - 2.5, P.z1 - 3, "round")
	-- 以前の fill と同じ回数だけ乱数を進める（後ろの地区の並びを変えない）
	skipFill(rng, -44, -10, 110, 134)
	skipFill(rng, 40, 50, 110, 134)
	skipFill(rng, 10, 62, 44, 51)
	skipFill(rng, 42, 62, 56, 70)
	skipFill(rng, -46, -34, 76, 98)
	-- 大通り（渡辺通り）の並木
	-- 渡辺通りの並木（建物とぶつからない所だけ）。TOWN-009: Blender の見た目の街で、くり返し部品（TownProps）が天神に木を置くときは、
	-- ここの木（見た目の街では、見えない幹の当たりだけが残る）を作らない。当たりは TownProps の木の幹に一本化する（PR #76 の Codex の指摘）
	local props = Config.FUKUOKA_TOWN.PROPS
	local propTrees = K.meshMode and props ~= nil and props.ENABLED == true and table.find(props.AREAS or {}, "tenjin") ~= nil
	local tx = Layout.trees_x
	for z = 54, 140, 14 do
		if propTrees then
			break
		end
		for _, x in ipairs({ -tx, tx }) do
			if not FukuokaAreas.inTenjinBuilding(x, z, 1.2) and not (z > 96 and z < 112) then
				K.tree(parent, x, z, "round", 0.9)
			end
		end
	end
end

-- 博多: 駅と新幹線・お祭りの山・五重の塔・門・運河のまち・アーケード・空港 ---------------------------------
function FukuokaAreas.hakata(K, parent, text, rng)
	K.signPost(parent, "Sign_Hakata", -68, 38, 12, 1.6, 11, text.hakata, { yaw = 90 }) -- TOWN-005: 細く・高く
	-- 駅と駅前（TOWN-003: 国土交通省 PLATEAU の実物の形と高さ。当たりは上から見た外形の箱・見た目は Blender）。
	-- 駅ビルの西の面（博多口）に、時計と駅の名前の看板（地名だけ）
	local H = Plateau.hakata
	for _, q in ipairs(H.boxes) do
		K.box(parent, "Plateau_" .. q.id, q.x0, q.x1, 0, q.h, q.z0, q.z1, rgb(214, 218, 224), { shadow = q.h >= 12 })
	end
	local st = H.station
	K.sign(parent, "Station_Sign", st.x + 0.15, st.h - 1.4, st.z, 18, 1.6, text.station, { yaw = 90, bg = rgb(64, 66, 78), fg = rgb(255, 255, 255) })
	-- 高架の線路と白い新幹線
	K.box(parent, "Track_Bed", -169, -162, 0, 3, 46, 134, rgb(170, 170, 174))
	-- 止まっている新幹線（メッシュが無いときの見た目）。TRAFFIC.HAKATA_TRAINS のときは、動く JR と新幹線（TownTraffic）が走るので置かない
	local TRC = Config.FUKUOKA_TOWN.TRAFFIC
	if not (TRC and TRC.ENABLED == true and TRC.HAKATA_TRAINS == true) then
		K.box(parent, "Train_Body", -167.4, -163.6, 3.2, 6, 80, 108, rgb(250, 250, 250), { collide = false })
		K.box(parent, "Train_Stripe", -163.6, -163.5, 4.2, 4.8, 80, 108, rgb(50, 110, 200), { collide = false })
		K.ball(parent, "Train_NoseA", -165.5, 4.7, 80, 3.4, rgb(250, 250, 250), { collide = false })
		K.ball(parent, "Train_NoseB", -165.5, 4.7, 108, 3.4, rgb(250, 250, 250), { collide = false })
	end
	-- お祭りの神社（鳥居・社殿・かざり山）
	K.box(parent, "FestivalShrine_Ground", -98, -70, 0, 0.05, 44, 64, rgb(232, 226, 210), { collide = false })
	K.torii(parent, "FestivalShrine_Torii", -86, 47, 5, 5, RED, "z")
	K.shrine(parent, "FestivalShrine", -86, 58, 9, 6, 3.4, 0, WHITE_WALL, DARK_ROOF, "x")
	K.box(parent, "FestivalFloat_Base", -76.6, -73.4, 0, 1.2, 52.4, 55.6, WOOD)
	local tiers = { { 1.3, 1.2, 4, rgb(220, 70, 60) }, { 1.1, 4, 6.5, rgb(236, 190, 70) }, { 0.9, 6.5, 9, rgb(70, 124, 204) }, { 0.6, 9, 11, rgb(240, 150, 180) } }
	for i, t in ipairs(tiers) do
		K.box(parent, "FestivalFloat_Tier" .. i, -75 - t[1], -75 + t[1], t[2], t[3], 54 - t[1], 54 + t[1], t[4], { collide = false })
	end
	K.ball(parent, "FestivalFloat_Top", -75, 11.7, 54, 1.4, rgb(236, 190, 70), { collide = false })
	-- 五重の塔
	for i = 0, 4 do
		local half = (5 - 0.6 * i) / 2
		K.box(parent, "Pagoda_Body" .. (i + 1), -84 - half, -84 + half, i * 3, i * 3 + 2.2, 86 - half, 86 + half, rgb(200, 66, 54), { collide = (i == 0), shadow = (i == 0) })
		K.box(parent, "Pagoda_Roof" .. (i + 1), -84 - half - 1.1, -84 + half + 1.1, i * 3 + 2.2, i * 3 + 2.8, 86 - half - 1.1, 86 + half + 1.1, DARK_ROOF, { collide = false })
	end
	K.cyl(parent, "Pagoda_Spire", -84, 86, 14.8, 18, 0.4, rgb(222, 184, 80), { collide = false })
	-- 運河のまち（色のちがう建物・運河・噴水）
	K.box(parent, "CanalTown_Water", -140, -112, 0, 0.12, 58, 63, rgb(96, 190, 232), { collide = false })
	K.box(parent, "CanalTown_Red", -136, -126, 0, 8, 46, 56, rgb(214, 86, 80), { shadow = true })
	K.box(parent, "CanalTown_Pink", -126, -114, 0, 6, 47, 55, rgb(240, 150, 150))
	K.box(parent, "CanalTown_Cream", -138, -128, 0, 7, 65, 74, rgb(244, 220, 170))
	K.box(parent, "CanalTown_Orange", -126, -114, 0, 5, 65, 73, rgb(232, 150, 96))
	K.box(parent, "CanalTown_Bridge", -127.5, -124.5, 0.12, 0.5, 57, 64, rgb(250, 250, 250), { collide = false })
	for i, x in ipairs({ -134, -119 }) do
		K.cyl(parent, "CanalTown_Fountain" .. i, x, 60.5, 0.12, 1.6, 0.8, rgb(230, 246, 252), { collide = false })
	end
	-- アーケード（すけた屋根と柱）
	K.box(parent, "Arcade_Roof", -73, -66, 5, 5.4, 64, 98, rgb(214, 236, 244), { collide = false, trans = 0.4 })
	for _, z in ipairs({ 65, 81, 97 }) do
		K.cyl(parent, "Arcade_Post", -72.5, z, 0, 5, 0.5, rgb(200, 200, 204), { collide = false })
		K.cyl(parent, "Arcade_Post", -66.5, z, 0, 5, 0.5, rgb(200, 200, 204), { collide = false })
	end
	-- 川ぞいの屋台（中洲の側・那珂川の東の岸。川の西は PLATEAU の天神のビル）
	-- TOWN-009 中洲: 見た目はくり返し部品（TownProps の yatai_a・yatai_b・置く場所は TownPropsLayout.json の nakasu）。ここは当たりの台とのれんの字だけ
	nakasuYatai(K, parent, text)
	-- ふつうの建物
	fill(K, parent, rng, "HakataBldg", -100, -66, 112, 134, 4, 8)
	fill(K, parent, rng, "HakataBldg", -100, -78, 66, 78, 3, 6)
	fill(K, parent, rng, "HakataHouse", -160, -70, 142, 176, 3, 5, 13)
	-- 空港（滑走路・ターミナル・管制塔・飛行機）
	K.signPost(parent, "Sign_Airport", -86, 183, 9, 1.8, 5.5, text.airport)
	K.box(parent, "Airport_Runway", -162, -78, 0, 0.1, 189, 201, rgb(92, 96, 104), { collide = false })
	for x = -152, -88, 16 do
		K.box(parent, "Airport_Dash", x - 3, x + 3, 0.1, 0.14, 194.6, 195.4, rgb(250, 250, 250), { collide = false })
	end
	K.box(parent, "Airport_Terminal", -150, -112, 0, 5, 212, 222, rgb(204, 222, 236), { shadow = true, refl = 0.08 })
	K.blob(parent, "Airport_TerminalRoof", -131, 5.2, 217, 42, 3, 13, rgb(250, 250, 250))
	K.cyl(parent, "Airport_Tower", -104, 216, 0, 12, 3, rgb(236, 236, 232))
	K.cyl(parent, "Airport_TowerCab", -104, 216, 12, 14.2, 4.8, rgb(120, 170, 200), { collide = false })
	-- 止まっている飛行機（メッシュの無い街だけ見える）。TOWN-011 で飛行機が発着するようになったら作らない
	local TR = Config.FUKUOKA_TOWN.TRAFFIC
	if not (TR and TR.ENABLED == true) then
		K.rod(parent, "Plane_Body", { -132, 2.4, 195 }, { -110, 2.4, 195 }, 2.8, rgb(252, 252, 252), { collide = false })
		K.ball(parent, "Plane_Nose", -110, 2.4, 195, 2.8, rgb(252, 252, 252), { collide = false })
		K.box(parent, "Plane_Wings", -123, -119, 2, 2.4, 185, 205, rgb(246, 246, 246), { collide = false })
		K.box(parent, "Plane_TailFin", -132, -129.6, 3, 6.2, 194.7, 195.3, rgb(60, 124, 204), { collide = false })
		K.box(parent, "Plane_TailWings", -132, -130, 2.6, 2.9, 191.5, 198.5, rgb(246, 246, 246), { collide = false })
	end
end

-- 大濠・百道: 浜辺・海のタワー・丸い屋根のドーム・博物館・大濠の池（島と橋・浮見堂・スワン）・お城の石垣 ---------------------------------
function FukuokaAreas.ohoriMomochi(K, parent, text, rng)
	K.signPost(parent, "Sign_West", 66, 38, 12, 1.6, 11, text.west, { yaw = 90 }) -- TOWN-005: 細く・高く
	-- 浜辺（砂・海へ下る砂の坂・ヤシ）
	K.box(parent, "Beach_Sand", 84, 188, 0, 0.07, 0, 14, rgb(238, 222, 172), { collide = false })
	K.plank(parent, "Beach_Slope", { 136, 0, 0.3 }, { 136, -2.4, -10 }, 104, 0.8, rgb(238, 222, 172), { keep = true })
	for _, x in ipairs({ 92, 108, 150, 168, 184 }) do
		K.palm(parent, x, 8, rng:NextNumber(5.5, 7))
	end
	K.signPost(parent, "Sign_Momochi", 118, 15, 9, 1.8, 5.5, text.momochi)
	momochiSeaside(K, parent)
	-- 百道のオフィス街（TOWN-003: 国土交通省 PLATEAU の実物の形と高さ。タワー・博物館・ドームは自分で作る）
	for _, q in ipairs(Plateau.momochi.boxes) do
		K.box(parent, "Plateau_" .. q.id, q.x0, q.x1, 0, q.h, q.z0, q.z1, rgb(214, 218, 224), { shadow = q.h >= 12 })
	end
	-- 海のタワー（三角柱・鏡のようなガラス）
	K.box(parent, "SeaTower_Podium", 125, 139, 0, 1.5, 19.5, 32.5, rgb(226, 226, 222))
	triPrism(K, parent, "SeaTower_Shaft", 132, 26, 1.5, 30, 3.2, 6.4, GLASS, { shadow = true, refl = 0.22 })
	triPrism(K, parent, "SeaTower_Deck", 132, 26, 23, 25.6, 3.5, 7, rgb(96, 150, 196), { refl = 0.1 })
	triPrism(K, parent, "SeaTower_Top", 132, 26, 30, 33, 2, 4, rgb(190, 222, 240), { refl = 0.22 })
	K.cyl(parent, "SeaTower_Antenna", 132, 26, 33, 39, 0.5, rgb(236, 236, 236), { collide = false })
	-- ドームと、となりの商業施設（TOWN-014）
	bayDome(K, parent)
	bayMall(K, parent)
	-- 博物館（白い箱と鏡のガラス）
	K.building(parent, "Museum", 102, 25, 20, 10, 4.5, rgb(246, 246, 242), rgb(200, 204, 210), { shadow = true })
	K.box(parent, "Museum_Glass", 94, 110, 0.4, 4, 19.7, 20, rgb(150, 190, 214), { collide = false, refl = 0.3 })
	-- 大濠の池: ふちの散歩道・3 つの島と 4 つの橋
	local path = rgb(222, 206, 170)
	K.box(parent, "Ohori_PathN", 93, 171, 0, 0.06, 69, 72, path, { collide = false })
	K.box(parent, "Ohori_PathS", 93, 171, 0, 0.06, 128, 131, path, { collide = false })
	K.box(parent, "Ohori_PathW", 93, 96, 0, 0.06, 72, 128, path, { collide = false })
	K.box(parent, "Ohori_PathE", 168, 171, 0, 0.06, 72, 128, path, { collide = false })
	local island = rgb(150, 196, 124)
	K.cyl(parent, "Ohori_Island1", 132, 86, -2.2, 0, 13, island)
	K.cyl(parent, "Ohori_Island2", 132, 100, -2.2, 0, 10, island)
	K.cyl(parent, "Ohori_Island3", 132, 114, -2.2, 0, 13, island)
	local deck = rgb(204, 192, 170)
	K.box(parent, "Ohori_Bridge1", 130.2, 133.8, -0.5, 0, 71, 80.6, deck)
	K.box(parent, "Ohori_Bridge2", 130.2, 133.8, -0.5, 0, 91.4, 96, deck)
	K.box(parent, "Ohori_Bridge3", 130.2, 133.8, -0.5, 0, 104, 108.6, deck)
	K.box(parent, "Ohori_Bridge4", 130.2, 133.8, -0.5, 0, 119.4, 129, deck)
	K.tree(parent, 135.5, 86, "round", 0.8)
	K.tree(parent, 128.5, 114, "sakura", 0.8)
	-- 浮見堂（池に浮かぶ赤いあずまや）
	K.box(parent, "Ukimido_Deck", 118, 126.5, -0.4, 0, 84.4, 87.6, deck)
	K.cyl(parent, "Ukimido_Floor", 117, 86, -0.4, 0.3, 7, RED)
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		K.cyl(parent, "Ukimido_Post", 117 + 2.6 * math.cos(a), 86 + 2.6 * math.sin(a), 0.3, 3.3, 0.45, RED, { collide = false })
	end
	K.cyl(parent, "Ukimido_Roof", 117, 86, 3.3, 3.8, 8, rgb(84, 110, 100), { collide = false })
	K.cyl(parent, "Ukimido_RoofTop", 117, 86, 3.8, 4.5, 4.4, rgb(84, 110, 100), { collide = false })
	K.ball(parent, "Ukimido_Finial", 117, 4.9, 86, 0.9, rgb(222, 184, 80), { collide = false })
	-- スワンのボート（見た目だけ）
	for i, p in ipairs({ { 110, 104 }, { 152, 92 } }) do
		K.blob(parent, "Swan_Body" .. i, p[1], -0.4, p[2], 4, 1.8, 2.6, rgb(252, 252, 252))
		K.cyl(parent, "Swan_Neck" .. i, p[1] + 1.5, p[2], 0, 2.2, 0.6, rgb(252, 252, 252), { collide = false })
		K.ball(parent, "Swan_Head" .. i, p[1] + 1.7, 2.4, p[2], 1, rgb(252, 252, 252), { collide = false })
		K.box(parent, "Swan_Beak" .. i, p[1] + 2.1, p[1] + 2.7, 2.2, 2.5, p[2] - 0.2, p[2] + 0.2, rgb(240, 150, 50), { collide = false })
	end
	-- TOWN-009 大濠: ボートの桟橋（北の岸から池へ。上を歩ける・当たりあり）。手こぎのボートは TownProps の boat_row（見た目だけ・
	-- 置く場所は gen_props.py の OHORI_BOATS）。桟橋の場所も gen_props.py の OHORI_PIER と同じ数字
	local pierWood = rgb(168, 128, 92)
	K.box(parent, "Pier_Deck", 148.5, 151.5, -0.3, 0.05, 121, 128.5, pierWood, { keep = true, mat = Enum.Material.WoodPlanks })
	for _, z in ipairs({ 121.4, 124.4, 127.4 }) do
		for _, x in ipairs({ 148.7, 151.3 }) do
			K.cyl(parent, "Pier_Post", x, z, -2.2, 0.7, 0.3, rgb(120, 90, 64), { collide = false, keep = true })
		end
	end
	K.signPost(parent, "Sign_Ohori", 86, 68, 11, 1.8, 5.5, text.ohori)
	for _, p in ipairs({ { 100, 68 }, { 116, 67 }, { 148, 67 }, { 164, 68 }, { 172, 84 }, { 172, 116 }, { 160, 133 }, { 142, 134 }, { 120, 134 }, { 102, 133 } }) do
		K.tree(parent, p[1], p[2], "round")
	end
	-- お城の石垣とやぐら（さくら）
	K.box(parent, "Castle_Stone1", 54, 70, 0, 3, 114, 132, rgb(150, 150, 146), { mat = Enum.Material.Slate, shadow = true })
	K.box(parent, "Castle_Stone2", 57, 67, 3, 5, 117, 129, rgb(160, 160, 154), { mat = Enum.Material.Slate })
	K.box(parent, "Castle_Turret", 59, 65, 5, 8, 119.5, 126.5, WHITE_WALL)
	K.gable(parent, "Castle_TurretRoof", 62, 123, 8, 8, 9, 2.2, DARK_ROOF, "z")
	K.plank(parent, "Castle_Ramp", { 62, 0, 108.5 }, { 62, 3, 114.4 }, 4, 0.6, rgb(170, 168, 160))
	for _, p in ipairs({ { 52, 112 }, { 72, 112 }, { 73, 124 }, { 51, 128 }, { 62, 135 } }) do
		K.tree(parent, p[1], p[2], "sakura")
	end
	-- ふつうの建物（住宅）
	fill(K, parent, rng, "WestHouse", 84, 120, 48, 64, 3, 5)
	fill(K, parent, rng, "WestHouse", 173, 188, 60, 134, 3, 5)
end

-- TOWN-003: 天神の範囲（PLATEAU の建物と道を使う所）か
function FukuokaAreas.inTenjinWindow(x, z)
	return x > -50 and x < 62 and z > 44 and z < 140
end

-- TOWN-003: PLATEAU の範囲（天神・博多駅・百道）か。ここの車・街灯・ベンチは置かない（実物の道と位置が合わないため）
FukuokaAreas.inPlateauWindow = inPlateauWindow

-- 道の飾り（車・バス・街灯・ベンチ）の当たり。見た目は Blender のメッシュにだけある（assets/blender/build_fukuoka_town.py と同じ位置）。
-- メッシュが無いとき（箱と円柱の街）は、見えない当たりになってしまうので作らない
function FukuokaAreas.streetColliders(K, parent)
	if not K.meshMode then
		return
	end
	local gray = rgb(120, 120, 120)
	-- TOWN-011: 見た目のメッシュから駐車中の車を消したあと（TRAFFIC.PARKED_IN_MESH = false）は、車とバスの当たりも作らない。
	-- 乗り物を止めた（TRAFFIC.ENABLED = false）ときも、メッシュに車が無いので作らない（見えない当たりにしない・Codex の指摘 PR #107）
	local TR = Config.FUKUOKA_TOWN.TRAFFIC
	local parkedCars = not (TR and TR.PARKED_IN_MESH == false)
	-- 車とバス: {x, z, yaw, バスか}
	local cars = {
		{ -30, 36, 0, false }, { 40, 40, 0, false }, { -90, 36, 0, true }, { 112, 40, 0, false },
		{ -2.5, 70, 90, false }, { 2.5, 120, 90, true }, { -60, 102, 0, false }, { 30, 106, 0, false },
		{ -110, 70, 90, false }, { -106, 122, 90, false }, { 74, 60, 90, false }, { 78, 118, 90, false },
		{ 20, 144, 0, false }, { -140, 106, 0, true },
	}
	for _, c in ipairs(cars) do
		local L, W, H = 2.6, 1.4, 1.65
		if c[4] then
			L, W, H = 4.4, 1.7, 2.2
		end
		local hx, hz = L / 2, W / 2
		if c[3] == 90 then
			hx, hz = hz, hx
		end
		if parkedCars and not inPlateauWindow(c[1], c[2]) then
			K.box(parent, c[4] and "BusCollider" or "CarCollider", c[1] - hx, c[1] + hx, 0, H, c[2] - hz, c[2] + hz, gray)
		end
	end
	-- 街灯: {x, z}
	local lamps = {}
	for _, z in ipairs({ 33, 43, 99, 109 }) do
		table.insert(lamps, { -65.5, z })
		table.insert(lamps, { -46.5, z })
	end
	for z = 47, 149, 14 do
		if not (z > 96 and z < 112) and not (z > 140) then
			table.insert(lamps, { -6.3, z })
			table.insert(lamps, { 6.3, z })
		end
	end
	for _, p in ipairs({ { -20, 4 }, { 20, 4 }, { -40, 28 }, { 40, 28 }, { -131, 96 }, { -131, 108 }, { 94, 70 }, { 170, 70 }, { 94, 130 }, { 170, 130 }, { 126, 70 }, { 138, 70 } }) do
		table.insert(lamps, p)
	end
	for _, p in ipairs(lamps) do
		if not inPlateauWindow(p[1], p[2]) then
			K.cyl(parent, "LampCollider", p[1], p[2], 0, 4, 0.4, gray)
		end
	end
	-- ベンチ: {x, z, yaw}（天神の赤れんがの館の前・博多駅前のベンチは、PLATEAU に置きかえたときに取りのぞいた）
	local benches = {
		{ -6, 22, 0 }, { 26, 24, 0 }, { -36, 18, 90 },
		{ 108, 70.5, 0 }, { 156, 70.5, 0 }, { 94.5, 100, 90 }, { 169.5, 100, 90 }, { 132, 129.8, 0 },
	}
	for _, b in ipairs(benches) do
		local hx, hz = 1.0, 0.35
		if b[3] == 90 then
			hx, hz = hz, hx
		end
		K.box(parent, "BenchCollider", b[1] - hx, b[1] + hx, 0, 0.6, b[2] - hz, b[2] + hz, gray)
	end
end

-- 太宰府・宝満山: 鳥居と参道・池の 3 つの橋・楼門・本殿・うめ・青い屋根の博物館・のぼれる山（ふもとのお社・てっぺん） -----------------
function FukuokaAreas.dazaifuHoman(K, parent, text, rng)
	K.signPost(parent, "Sign_Dazaifu", 20, 149, 13, 1.7, 11.5, text.dazaifu) -- TOWN-005: 細く・高く
	K.box(parent, "Dazaifu_Sando", 15, 25, 0, 0.07, 150, 172, rgb(196, 192, 182), { collide = false })
	K.box(parent, "Dazaifu_Court", 0, 40, 0, 0.07, 188, 244, rgb(230, 224, 208), { collide = false })
	K.torii(parent, "Dazaifu_Torii", 20, 155, 7, 7, rgb(178, 176, 170), "z")
	for _, z in ipairs({ 159, 164, 169 }) do
		K.lantern(parent, 14, z)
		K.lantern(parent, 26, z)
	end
	-- TOWN-009 太宰府: 参道の両側の店（当たりの箱だけ・見た目は TownProps の shop_a・shop_b）。前の木 4 本は店に場所をゆずった
	dazaifuShops(K, parent)
	-- うしの像
	K.box(parent, "Ox_Base", 38.4, 42.6, 0, 0.6, 164.8, 167.2, STONE)
	K.blob(parent, "Ox_Body", 40.3, 1.4, 166, 3.2, 1.7, 1.9, rgb(124, 96, 64))
	K.ball(parent, "Ox_Head", 41.9, 1.6, 166, 1.3, rgb(124, 96, 64), { collide = false })
	-- 池の 3 つの橋（まるい橋・平らな橋・まるい橋）。板をつないで作る
	local pts = { { 171.2, 0 }, { 173, 1.6 }, { 175, 2.1 }, { 177, 1.6 }, { 178.8, 0.5 }, { 181.2, 0.5 }, { 183, 1.6 }, { 185, 2.1 }, { 187, 1.6 }, { 188.8, 0 } }
	for i = 1, #pts - 1 do
		K.plank(parent, "PondBridge_" .. i, { 20, pts[i][2], pts[i][1] }, { 20, pts[i + 1][2], pts[i + 1][1] }, 5, 0.5, RED)
	end
	K.box(parent, "PondBridge_Pier", 18, 22, -2.2, 0.1, 178.8, 181.2, STONE, { collide = false })
	for _, z in ipairs({ 171.2, 188.8 }) do
		for _, x in ipairs({ 17.3, 22.7 }) do
			K.cyl(parent, "PondBridge_Post", x, z, 0, 1.8, 0.6, RED, { collide = false })
		end
	end
	-- 楼門（2 階だての赤い門・くぐれる）
	K.box(parent, "Romon_SideL", 12.5, 16.5, 0, 5, 192.5, 195.5, RED, { shadow = true })
	K.box(parent, "Romon_SideR", 23.5, 27.5, 0, 5, 192.5, 195.5, RED, { shadow = true })
	K.box(parent, "Romon_Beam", 12.5, 27.5, 5, 6, 192.5, 195.5, RED, { collide = false })
	K.box(parent, "Romon_LowerRoof", 10.5, 29.5, 6, 6.6, 190.6, 197.4, DARK_ROOF, { collide = false })
	K.box(parent, "Romon_Upper", 14, 26, 6.6, 9, 192.8, 195.2, WHITE_WALL, { collide = false })
	K.gable(parent, "Romon_UpperRoof", 20, 194, 9, 17, 7, 2.4, DARK_ROOF, "x")
	K.box(parent, "Romon_Ridge", 11.8, 28.2, 11.2, 11.7, 193.7, 194.3, rgb(222, 184, 80), { collide = false })
	-- 本殿（大きな屋根・正面のひさし）
	K.shrine(parent, "Honden", 20, 229, 20, 10, 5, 0, RED, rgb(96, 68, 54), "x")
	K.box(parent, "Honden_WhiteBand", 9.9, 30.1, 2, 3.6, 223.9, 234.1, WHITE_WALL, { collide = false })
	K.box(parent, "Honden_Steps", 15, 25, 0, 0.3, 220, 223.4, STONE)
	K.cyl(parent, "Honden_PorchPostL", 16.5, 220.6, 0, 4.2, 0.6, RED, { collide = false })
	K.cyl(parent, "Honden_PorchPostR", 23.5, 220.6, 0, 4.2, 0.6, RED, { collide = false })
	K.gable(parent, "Honden_Porch", 20, 221.6, 4.2, 9, 5, 1.8, rgb(96, 68, 54), "z")
	-- 回廊（楼門の左右から本殿の横まで。境内へは楼門から入る）
	K.box(parent, "Corridor_W", 1, 2.6, 0, 3.4, 196, 232, WHITE_WALL)
	K.box(parent, "Corridor_E", 37.4, 39, 0, 3.4, 196, 232, WHITE_WALL)
	K.box(parent, "Corridor_FrontW", 1, 12.5, 0, 3.4, 193.2, 194.8, WHITE_WALL)
	K.box(parent, "Corridor_FrontE", 27.5, 39, 0, 3.4, 193.2, 194.8, WHITE_WALL)
	K.tree(parent, 31, 217, "white", 1.3) -- 本殿の前の白いうめ
	K.tree(parent, 9, 217, "plum", 1.2)
	K.lantern(parent, 13, 204)
	K.lantern(parent, 27, 204)
	-- 青いなみの屋根の博物館
	K.box(parent, "WaveMuseum", -42, -10, 0, 6, 214, 234, rgb(172, 206, 226), { shadow = true, refl = 0.15 })
	K.blob(parent, "WaveMuseum_Roof", -26, 6.6, 224, 38, 6, 24, rgb(60, 112, 192))
	-- 古い町なみ
	fill(K, parent, rng, "DazaifuHouse", -44, -6, 158, 202, 3, 4.5, 11, OLD, OLD_ROOF)

	-- 宝満山（のぼれる山）。9 段（1 段 5 studs。ジャンプでも上がれる）＋石の階段。
	-- TOWN-003: 段の外形は、国土地理院の標高タイルの等高線から作った多角形（HomanShape.json・Blender の見た目と同じ表）。
	-- 当たりは、中心から多角形の辺へのびる三角の板（くさび 2 つ）を、段ごとに方向の数だけならべる
	local cx, cz = Homan.cx, Homan.cz
	local STEP = Homan.step
	local DIRS = Homan.dirs
	local TIERS = Homan.tiers
	local function polar(r, deg)
		local a = math.rad(deg)
		return cx + r * math.cos(a), cz + r * math.sin(a)
	end
	-- 段 k の、角度 deg の方向の半径（多角形の辺の上。dem_homan.py の r_at と同じ）
	local function rAt(k, deg)
		local row = TIERS[k]
		local t = (deg % 360) / (360 / DIRS)
		local i = math.floor(t) % DIRS
		local a0, a1 = math.rad(360 * i / DIRS), math.rad(360 * (i + 1) / DIRS)
		local r0, r1 = row[i + 1], row[(i + 1) % DIRS + 1]
		local p0x, p0z = r0 * math.cos(a0), r0 * math.sin(a0)
		local ex, ez = r1 * math.cos(a1) - p0x, r1 * math.sin(a1) - p0z
		local dx, dz = math.cos(math.rad(deg)), math.sin(math.rad(deg))
		local den = dx * ez - dz * ex
		if math.abs(den) < 1e-9 then
			return (r0 + r1) / 2
		end
		return (p0x * ez - p0z * ex) / den
	end
	-- 水平な三角形 a-b-c（街の座標 {x, z}）を、高さ y0〜y1 の板にする（くさび 2 つ）
	local function triSlab(name, a, b, c, y0, y1, color, o)
		local ym = (y0 + y1) / 2
		local A, Bv, C = K.w(a[1], ym, a[2]), K.w(b[1], ym, b[2]), K.w(c[1], ym, c[2])
		local ab, ac, bc = Bv - A, C - A, C - Bv
		local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
		-- いちばん長い辺を bc にする（同じ長さの辺があっても必ずどれか 1 つを選ぶ）
		if abd >= acd and abd >= bcd then
			C, A = A, C
		elseif acd >= bcd and acd >= abd then
			A, Bv = Bv, A
		end
		ab, ac, bc = Bv - A, C - A, C - Bv
		local right = ac:Cross(ab).Unit
		local up = bc:Cross(right).Unit
		local back = bc.Unit
		local height = math.abs(ab:Dot(up))
		local w1 = Instance.new("WedgePart")
		w1.Size = Vector3.new(y1 - y0, height, math.abs(ab:Dot(back)))
		w1.CFrame = CFrame.fromMatrix((A + Bv) / 2, right, up, back)
		K.finish(w1, parent, name, color, o)
		local w2 = Instance.new("WedgePart")
		w2.Size = Vector3.new(y1 - y0, height, math.abs(ac:Dot(back)))
		w2.CFrame = CFrame.fromMatrix((A + C) / 2, -right, up, -back)
		K.finish(w2, parent, name, color, o)
	end
	for k = 1, #TIERS do
		local t = (k - 1) / (#TIERS - 1)
		local color = rgb(118 - 30 * t, 176 - 34 * t, 100 - 12 * t)
		if k == #TIERS then
			color = rgb(150, 160, 140) -- てっぺんは岩の色
		end
		for i = 0, DIRS - 1 do
			local a0, a1 = 360 * i / DIRS, 360 * (i + 1) / DIRS
			local p0x, p0z = polar(TIERS[k][i + 1], a0)
			local p1x, p1z = polar(TIERS[k][(i + 1) % DIRS + 1], a1)
			-- となりの板とのつなぎ目にすき間ができないよう、少し重ねる（中心の点を外向きの反対へ 0.15・外の 2 点を辺にそって 0.05 のばす）
			local mid = math.rad((a0 + a1) / 2)
			local qx, qz = cx - 0.15 * math.cos(mid), cz - 0.15 * math.sin(mid)
			local ex, ez = p1x - p0x, p1z - p0z
			local el = math.max(1e-6, math.sqrt(ex * ex + ez * ez))
			ex, ez = ex / el * 0.05, ez / el * 0.05
			triSlab("Homan_Tier" .. k, { qx, qz }, { p0x - ex, p0z - ez }, { p1x + ex, p1z + ez }, (k - 1) * STEP, k * STEP, color, { mat = Enum.Material.Grass })
		end
	end
	-- 登り口（街の側・太宰府から来る道の先）: 地面 → 1 段目のゆるい坂
	local stone = rgb(190, 186, 176)
	local ENTRY = Homan.entry
	local r1e = rAt(1, ENTRY)
	K.box(parent, "Homan_Trail", 25, 58, 0, 0.06, 153.5, 159.5, rgb(222, 206, 170), { collide = false })
	local ax, az = polar(r1e + 13, ENTRY)
	local bx, bz = polar(r1e - 0.4, ENTRY) -- 1 段目のふちのすぐ内側で、ちょうど段の高さになる
	K.plank(parent, "Homan_EntryRamp", { ax, 0, az }, { bx, STEP, bz }, 6, 0.6, stone)
	K.signPost(parent, "Sign_Homan", 50, 152, 12, 1.8, 5.5, text.homan)
	local tx, tz = polar(r1e - 5, ENTRY)
	K.torii(parent, "Homan_Torii", tx, tz, 4.5, 4.5, RED, "z", STEP)
	-- ふもとのお社（1 段目の広い棚・もみじ）
	local SHRINE = Homan.shrine
	local sx, sz = polar(Homan.shrine_r, SHRINE)
	K.shrine(parent, "MountainShrine", sx, sz, 6, 5, 2.6, STEP, WHITE_WALL, DARK_ROOF, "z")
	for i, deg in ipairs({ 184, 190, 207, 213, 178 }) do
		local ri, ro = rAt(2, deg), rAt(1, deg)
		local mx, mz = polar(ri + (ro - ri) * (0.3 + (i % 3) * 0.2), deg)
		K.tree(parent, mx, mz, (i % 2 == 0) and "maple2" or "maple", 1, STEP)
	end
	-- 石の階段（STAIR 度の向きにまっすぐ・てっぺんまで）
	-- 板は前の板の終わりから始める（つなぎ目に段差を作らない）
	local STAIR = Homan.stair
	local startR = rAt(2, STAIR) + 4.2
	for k = 1, #TIERS - 1 do
		local endR = rAt(k + 1, STAIR) - 0.1 -- 上の段のふちで、ちょうどその段の高さになる
		local x0, z0 = polar(startR, STAIR)
		local x1, z1 = polar(endR, STAIR)
		K.plank(parent, "Homan_Stair" .. k, { x0, k * STEP, z0 }, { x1, (k + 1) * STEP, z1 }, 5, 0.6, stone)
		startR = endR
	end
	-- TOWN-009 宝満山: 山道の札（石段の始まりと、とちゅうの 5 段目。てっぺんには前からある）。石段のわきに置き、登る人（扉の側）から読める。
	-- 板の下のはしは頭より上（段の上から 5.2）・柱は細く、当たりなし（段の上で戦う所をせまくしない）
	-- gap = 石段（幅 5）のまん中から、札のはしまでの長さ。どちらの札も、柱 2 本が段のふちから 1.9 以上内がわ（2026-11-29 に計算）
	local function trailSign(name, r, tier, label, w, gap)
		local a = math.rad(STAIR)
		local px, pz = polar(r, STAIR)
		local off = gap + w / 2
		K.signPost(parent, name, px - off * math.sin(a), pz + off * math.cos(a), w, 1.2, tier * STEP + 6.4, label)
	end
	trailSign("Sign_HomanStart", rAt(2, STAIR) + 0.8, 1, text.homanStart, 7, 3.8) -- 山道が来るのと反対のわき
	trailSign("Sign_HomanMiddle", (rAt(5, STAIR) + rAt(6, STAIR)) / 2, 5, text.homanMiddle, 4.4, 2.8)
	-- 山の木（棚の上の緑の玉・見た目だけ。位置は HomanShape.json＝Blender と同じ）。階段とお社のまわりは空けてある
	for _, tr in ipairs(Homan.trees) do
		local c = tr.maple and rgb(226, 120, 60) or rgb(60 + tr.g, 124 + tr.g, 70)
		local s = tr.s
		K.blob(parent, "Homan_Tree", tr.x, tr.k * STEP + s * 0.36, tr.z, s, s * 0.9, s, c)
		if K.meshMode then
			-- Blender の見た目では幹のある木なので、幹の当たりを足す（すり抜けない）
			K.cyl(parent, "Homan_TreeTrunk", tr.x, tr.z, tr.k * STEP, tr.k * STEP + 2, 0.7, c)
		end
	end
	-- てっぺん（岩・小さなお社・看板）
	local top = #TIERS * STEP
	K.ball(parent, "Summit_Rock1", cx + 3, top + 0.5, cz + 2.5, 3.2, rgb(150, 150, 146))
	K.ball(parent, "Summit_Rock2", cx - 3.4, top + 0.3, cz + 3, 2.2, rgb(164, 162, 156))
	K.box(parent, "Summit_Shrine", cx - 0.9, cx + 0.9, top, top + 1.6, cz + 3.4, cz + 5, RED, { collide = false })
	K.gable(parent, "Summit_ShrineRoof", cx, cz + 4.2, top + 1.6, 2.8, 2.6, 0.9, DARK_ROOF, "x")
	K.signPost(parent, "Sign_Summit", cx, cz + 1.2, 9, 1.6, top + 5.2, text.summit, { fg = rgb(190, 60, 50) })
	-- 遠くの山なみ（壁の外・見た目だけ）
	local far = { { -140, 285, 130, 62, 76 }, { -40, 292, 150, 72, 84 }, { 45, 290, 110, 54, 70 }, { 176, 282, 130, 66, 76 } }
	for i, f in ipairs(far) do
		K.blob(parent, "FarHill_" .. i, f[1], -4, f[2], f[3], f[4], f[5], rgb(86 + i * 4, 138 + i * 3, 92))
	end
end

return FukuokaAreas
