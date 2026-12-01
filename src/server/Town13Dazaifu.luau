-- TOWN-020: 1/13 の新しい街の「太宰府・宝満山」（区画 Town13Layout.LOTS.dazaifu・homan）。docs/proposals/TOWN_REPLACE_2026-12-01.md
-- 今の街（FukuokaAreas.dazaifuHoman）と同じ場所・同じ形・同じ遊び（のぼれる宝満山 9 段・石段・お社・札・てっぺん）を、
-- Town13Layout.MOVE.dazaifu（x +0・z +24）だけ動かして作る。数字は今の街のまま書き、作るあいだだけ K.w をずらす（今の街と見比べやすいように）。
-- 遠くの山なみ（壁の外の見た目）だけは、奥の壁のずれ（250 → 292）と同じ +42 動かす。
-- 呼ぶのは TOWN-019 の組み立て（Town13.luau）で、Town13Layout.ENABLED が true のときだけ。false のとき、このモジュールは何も作らない＝今の街のまま。
-- 見た目: ReplicatedStorage.Assets.Town13 に、Town13Dazaifu・Town13DazaifuLandmark・Town13DazaifuSeason・Town13DazaifuBreakables の 4 つの Model
--   （assets/blender/town13_dazaifu_kit.py の FBX。基準点 = 街の基準点）がそろっていれば、それを置いて、ここで作る部品は当たりだけにする。
--   TOWN-026（docs/proposals/town13_dazaifu_v2）で、見た目を実物らしく作り直した（画像の組 dazaifu・参道の店もメッシュに入れた）。当たりと数字は変えていない。
--   そろっていなければ、今のメッシュのない街と同じ箱と円柱の見た目を出す。
-- こわせる建物: dh01〜dh12（古い町なみの家）・dzmuseum（青い屋根の博物館）＝ Town13Dazaifu.BREAKABLES。見た目は Brk_<id>、当たりの箱は Town13_<id>、
--   どちらも属性 TownId = id（TOWN-019 の Town13.luau と同じ決まり）。
-- 新しい街では K.meshMode が false。このモジュールは、自分の見た目のメッシュがあるときだけ、作るあいだ K.meshMode を true にして
--   当たりの箱を見えなくし（trans = 1 と同じ）、飾りの部品を作らない。終わったら K.w と K.meshMode を必ずもとにもどす。
-- 神社・お寺・山・橋はこわれない。新しい Remote・保存・遊びはない。会社や店の名前・ロゴ・写真なし。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Town13Layout = require(Shared:WaitForChild("Town13Layout"))
local Homan = require(Shared:WaitForChild("HomanShape")) :: any -- 読むだけ（宝満山の段の形・国土地理院の標高タイルから作った表）
local PropsLayout = require(Shared:WaitForChild("TownPropsLayout")) :: any -- 読むだけ（参道の店・うめ・山のやぶの場所）
local TownKit = require(script.Parent.TownKit)

local rgb = TownKit.rgb

local Town13Dazaifu = {}

local MOVE = Town13Layout.MOVE.dazaifu
Town13Dazaifu.MOVE = MOVE
Town13Dazaifu.FAR_EXTRA = 42 - MOVE.z -- 遠くの山なみだけ、さらに動かす数（奥の壁 250 → 292）
Town13Dazaifu.MESHES = { "Town13Dazaifu", "Town13DazaifuLandmark", "Town13DazaifuSeason", "Town13DazaifuBreakables" }

local RED = rgb(214, 62, 52)
local DARK_ROOF = rgb(70, 68, 74)
local STONE = rgb(186, 182, 172)
local WOOD = rgb(150, 110, 76)
local WHITE_WALL = rgb(246, 240, 228)
local OLD_ROOF = { rgb(74, 72, 78), rgb(92, 84, 80) }

-- 古い町なみの家（今の街の座標）。今の街の乱数の並び（fukuoka_town_layout.csv＝Blender と同じ表）をそのまま書いた。
-- { id, x, z, はば, 高さ, おく, 壁の r, g, b }
Town13Dazaifu.HOUSES = {
	{ "dh01", -37.67, 163.5, 5.99, 4.15, 4.76, 246, 240, 228 },
	{ "dh02", -37.67, 174.5, 4.81, 3.97, 4.71, 246, 240, 228 },
	{ "dh03", -37.67, 185.5, 4.74, 4.16, 5.87, 246, 240, 228 },
	{ "dh04", -37.67, 196.5, 5.70, 3.65, 5.83, 226, 214, 196 },
	{ "dh05", -25.00, 163.5, 6.34, 3.15, 5.87, 226, 214, 196 },
	{ "dh06", -25.00, 174.5, 4.72, 3.02, 4.73, 226, 214, 196 },
	{ "dh07", -25.00, 185.5, 5.63, 4.48, 5.48, 246, 240, 228 },
	{ "dh08", -25.00, 196.5, 6.33, 3.56, 4.79, 234, 224, 204 },
	{ "dh09", -12.33, 163.5, 6.45, 3.79, 6.34, 234, 224, 204 },
	{ "dh10", -12.33, 174.5, 4.75, 3.21, 6.49, 226, 214, 196 },
	{ "dh11", -12.33, 185.5, 5.31, 3.94, 6.46, 246, 240, 228 },
	{ "dh12", -12.33, 196.5, 5.56, 3.50, 5.65, 234, 224, 204 },
}
-- こわせる建物の id と名前（TOWN-023 がまとめる一覧に使う）。四角と高さは assets/blender/town13_dazaifu_kit.json の breakables
Town13Dazaifu.BREAKABLES = {}
for _, h in ipairs(Town13Dazaifu.HOUSES) do
	table.insert(Town13Dazaifu.BREAKABLES, { id = h[1], label = "家" })
end
table.insert(Town13Dazaifu.BREAKABLES, { id = "dzmuseum", label = "だざいふの博物館" })

-- くり返し部品（TOWN-019 の TownProps が置く）の、新しい街での場所。TownPropsLayout.json の dazaifu・homan を MOVE だけ動かした写し
-- 参道の店（shop_*）は、TOWN-026 から太宰府のメッシュ（Town13Dazaifu）に入れたので返さない（二重に置かない）。
-- 店の当たりは、今までどおり下の shops() が同じ場所に作る。メッシュがないときは shops() の箱が見える
-- 戻り値: { dazaifu = { [種類, x, z, 向き, 大きさ, 高さ?] ... }, homan = { ... } }
function Town13Dazaifu.props(): { [string]: { any } }
	local out = {}
	for _, area in ipairs({ "dazaifu", "homan" }) do
		local rows = {}
		for _, row in ipairs(PropsLayout[area] or {}) do
			if type(row[1]) == "string" and string.find(row[1], "^shop_") then
				continue
			end
			local r = table.clone(row)
			r[2] = row[2] + MOVE.x
			r[3] = row[3] + MOVE.z
			table.insert(rows, r)
		end
		out[area] = rows
	end
	return out
end

-- 見た目のメッシュ（4 つそろっているときだけ使う）
-- こわせる建物の当たりに、id を属性 TownId で付ける（TOWN-019 の Town13.luau と同じ決まり: 当たり = Town13_<id>・見た目 = Brk_<id>）
local function tag(part: Instance?, id: string)
	if part then
		part:SetAttribute("TownId", id)
	end
end

-- 見た目のメッシュを街の Visual に置く（Model でも MeshPart でもよい・基準点 = 街の基準点）。こわせる建物の Model は Visual.Breakables へ。Brk_<id>・Night_Brk_<id> の部品に属性 TownId を付ける
local function placeVisual(K, parent: Instance, templates)
	-- 置き場所は街（FukuokaTown）の直下の Visual。WorldClockService（季節の葉 Season_*・夜の窓 Night_*）と
	-- TownSmashService（Visual.Breakables の Brk_*）は、そこだけを探す（Codex PR #176 P2）。区画のフォルダの中には置かない
	local town = parent.Parent or parent
	local visual = town:FindFirstChild("Visual") or K.folder(town, "Visual")
	local origin = CFrame.new(K.w(0, 0, 0))
	for _, t in ipairs(templates) do
		local dest = visual
		if string.find(t.Name, "Breakables$") then
			dest = visual:FindFirstChild("Breakables") or K.folder(visual, "Breakables")
		end
		local m = t:Clone()
		m:PivotTo(origin)
		local list = m:GetDescendants()
		table.insert(list, m)
		for _, d in ipairs(list) do
			local id = string.match(d.Name, "^Brk_(%w+)") or string.match(d.Name, "^Night_Brk_(%w+)")
			if id and d:IsA("BasePart") then
				d:SetAttribute("TownId", id)
			end
		end
		m.Parent = dest
	end
end

local function meshTemplates(): { Instance }?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local lib = assets and assets:FindFirstChild("Town13")
	if not lib then
		return nil
	end
	local out = {}
	for _, name in ipairs(Town13Dazaifu.MESHES) do
		local m = lib:FindFirstChild(name)
		if not (m and (m:IsA("Model") or m:IsA("BasePart"))) then
			return nil
		end
		table.insert(out, m)
	end
	return out
end

-- 参道の店の当たり（今の街の dazaifuShops と同じ）
local function shops(K, parent)
	local P = Config.FUKUOKA_TOWN.PROPS
	local on = P and P.ENABLED == true and table.find(P.AREAS or {}, "dazaifu") ~= nil
	local rows = on and PropsLayout.dazaifu or nil
	if type(rows) ~= "table" then
		if not K.meshMode then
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
			local fx, fz = math.sin(r), -math.cos(r)
			local bx, bz = x + fx * 0.025, z + fz * 0.025
			K.box(parent, "Shop_Body", bx - 2.5, bx + 2.5, 0, 3.2, bz - 2.275, bz + 2.275, WOOD, { yaw = yaw })
		end
	end
end

-- 太宰府（数字は今の街の座標）
local function dazaifu(K, parent, text)
	K.signPost(parent, "Sign_Dazaifu", 20, 149, 13, 1.7, 11.5, text.dazaifu)
	K.box(parent, "Dazaifu_Sando", 15, 25, 0, 0.07, 150, 172, rgb(196, 192, 182), { collide = false })
	K.box(parent, "Dazaifu_Court", 0, 40, 0, 0.07, 188, 244, rgb(230, 224, 208), { collide = false })
	K.torii(parent, "Dazaifu_Torii", 20, 155, 7, 7, rgb(178, 176, 170), "z")
	for _, z in ipairs({ 159, 164, 169 }) do
		K.lantern(parent, 14, z)
		K.lantern(parent, 26, z)
	end
	shops(K, parent)
	-- うしの像
	K.box(parent, "Ox_Base", 38.4, 42.6, 0, 0.6, 164.8, 167.2, STONE)
	K.blob(parent, "Ox_Body", 40.3, 1.4, 166, 3.2, 1.7, 1.9, rgb(124, 96, 64))
	K.ball(parent, "Ox_Head", 41.9, 1.6, 166, 1.3, rgb(124, 96, 64), { collide = false })
	-- 心字池の 3 つの橋（水は TOWN-019 の Town13Layout.WATER.dazaifu）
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
	-- 楼門（くぐれる）
	K.box(parent, "Romon_SideL", 12.5, 16.5, 0, 5, 192.5, 195.5, RED, { shadow = true })
	K.box(parent, "Romon_SideR", 23.5, 27.5, 0, 5, 192.5, 195.5, RED, { shadow = true })
	K.box(parent, "Romon_Beam", 12.5, 27.5, 5, 6, 192.5, 195.5, RED, { collide = false })
	K.box(parent, "Romon_LowerRoof", 10.5, 29.5, 6, 6.6, 190.6, 197.4, DARK_ROOF, { collide = false })
	K.box(parent, "Romon_Upper", 14, 26, 6.6, 9, 192.8, 195.2, WHITE_WALL, { collide = false })
	K.gable(parent, "Romon_UpperRoof", 20, 194, 9, 17, 7, 2.4, DARK_ROOF, "x")
	K.box(parent, "Romon_Ridge", 11.8, 28.2, 11.2, 11.7, 193.7, 194.3, rgb(222, 184, 80), { collide = false })
	-- 本殿
	K.shrine(parent, "Honden", 20, 229, 20, 10, 5, 0, RED, rgb(96, 68, 54), "x")
	K.box(parent, "Honden_WhiteBand", 9.9, 30.1, 2, 3.6, 223.9, 234.1, WHITE_WALL, { collide = false })
	K.box(parent, "Honden_Steps", 15, 25, 0, 0.3, 220, 223.4, STONE)
	K.cyl(parent, "Honden_PorchPostL", 16.5, 220.6, 0, 4.2, 0.6, RED, { collide = false })
	K.cyl(parent, "Honden_PorchPostR", 23.5, 220.6, 0, 4.2, 0.6, RED, { collide = false })
	K.gable(parent, "Honden_Porch", 20, 221.6, 4.2, 9, 5, 1.8, rgb(96, 68, 54), "z")
	-- 回廊
	K.box(parent, "Corridor_W", 1, 2.6, 0, 3.4, 196, 232, WHITE_WALL)
	K.box(parent, "Corridor_E", 37.4, 39, 0, 3.4, 196, 232, WHITE_WALL)
	K.box(parent, "Corridor_FrontW", 1, 12.5, 0, 3.4, 193.2, 194.8, WHITE_WALL)
	K.box(parent, "Corridor_FrontE", 27.5, 39, 0, 3.4, 193.2, 194.8, WHITE_WALL)
	K.tree(parent, 31, 217, "white", 1.3)
	K.tree(parent, 9, 217, "plum", 1.2)
	K.lantern(parent, 13, 204)
	K.lantern(parent, 27, 204)
	-- 青いなみの屋根の博物館（こわせる）
	tag(K.box(parent, "Town13_dzmuseum", -42, -10, 0, 6, 214, 234, rgb(172, 206, 226), { shadow = true, refl = 0.15 }), "dzmuseum")
	K.blob(parent, "WaveMuseum_Roof", -26, 6.6, 224, 38, 6, 24, rgb(60, 112, 192))
	-- 古い町なみ（こわせる・1 けんに箱 1 つ）
	for i, h in ipairs(Town13Dazaifu.HOUSES) do
		tag(K.building(parent, "Town13_" .. h[1], h[2], h[3], h[4], h[6], h[5], rgb(h[7], h[8], h[9]), OLD_ROOF[(i - 1) % 2 + 1]), h[1])
	end
end

-- 宝満山（今の街と同じ。段・坂・石段・札・木・てっぺん）
local function homan(K, parent, text)
	local cx, cz = Homan.cx, Homan.cz
	local STEP = Homan.step
	local DIRS = Homan.dirs
	local TIERS = Homan.tiers
	local function polar(r, deg)
		local a = math.rad(deg)
		return cx + r * math.cos(a), cz + r * math.sin(a)
	end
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
	-- 水平な三角形 a-b-c を、高さ y0〜y1 の板にする（くさび 2 つ）
	local function triSlab(name, a, b, c, y0, y1, color, o)
		local ym = (y0 + y1) / 2
		local A, Bv, C = K.w(a[1], ym, a[2]), K.w(b[1], ym, b[2]), K.w(c[1], ym, c[2])
		local ab, ac, bc = Bv - A, C - A, C - Bv
		local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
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
			color = rgb(150, 160, 140)
		end
		for i = 0, DIRS - 1 do
			local a0, a1 = 360 * i / DIRS, 360 * (i + 1) / DIRS
			local p0x, p0z = polar(TIERS[k][i + 1], a0)
			local p1x, p1z = polar(TIERS[k][(i + 1) % DIRS + 1], a1)
			local mid = math.rad((a0 + a1) / 2)
			local qx, qz = cx - 0.15 * math.cos(mid), cz - 0.15 * math.sin(mid)
			local ex, ez = p1x - p0x, p1z - p0z
			local el = math.max(1e-6, math.sqrt(ex * ex + ez * ez))
			ex, ez = ex / el * 0.05, ez / el * 0.05
			triSlab("Homan_Tier" .. k, { qx, qz }, { p0x - ex, p0z - ez }, { p1x + ex, p1z + ez }, (k - 1) * STEP, k * STEP, color, { mat = Enum.Material.Grass })
		end
	end
	-- 登り口の坂・鳥居・札
	local stone = rgb(190, 186, 176)
	local ENTRY = Homan.entry
	local r1e = rAt(1, ENTRY)
	K.box(parent, "Homan_Trail", 25, 58, 0, 0.06, 153.5, 159.5, rgb(222, 206, 170), { collide = false })
	local ax, az = polar(r1e + 13, ENTRY)
	local bx, bz = polar(r1e - 0.4, ENTRY)
	K.plank(parent, "Homan_EntryRamp", { ax, 0, az }, { bx, STEP, bz }, 6, 0.6, stone)
	K.signPost(parent, "Sign_Homan", 50, 152, 12, 1.8, 5.5, text.homan)
	local tx, tz = polar(r1e - 5, ENTRY)
	K.torii(parent, "Homan_Torii", tx, tz, 4.5, 4.5, RED, "z", STEP)
	-- ふもとのお社
	local sx, sz = polar(Homan.shrine_r, Homan.shrine)
	K.shrine(parent, "MountainShrine", sx, sz, 6, 5, 2.6, STEP, WHITE_WALL, DARK_ROOF, "z")
	for i, deg in ipairs({ 184, 190, 207, 213, 178 }) do
		local ri, ro = rAt(2, deg), rAt(1, deg)
		local mx, mz = polar(ri + (ro - ri) * (0.3 + (i % 3) * 0.2), deg)
		K.tree(parent, mx, mz, (i % 2 == 0) and "maple2" or "maple", 1, STEP)
	end
	-- 石段（てっぺんまで）
	local STAIR = Homan.stair
	local startR = rAt(2, STAIR) + 4.2
	for k = 1, #TIERS - 1 do
		local endR = rAt(k + 1, STAIR) - 0.1
		local x0, z0 = polar(startR, STAIR)
		local x1, z1 = polar(endR, STAIR)
		K.plank(parent, "Homan_Stair" .. k, { x0, k * STEP, z0 }, { x1, (k + 1) * STEP, z1 }, 5, 0.6, stone)
		startR = endR
	end
	local function trailSign(name, r, tier, label, w, gap)
		local a = math.rad(STAIR)
		local px, pz = polar(r, STAIR)
		local off = gap + w / 2
		K.signPost(parent, name, px - off * math.sin(a), pz + off * math.cos(a), w, 1.2, tier * STEP + 6.4, label)
	end
	trailSign("Sign_HomanStart", rAt(2, STAIR) + 0.8, 1, text.homanStart, 7, 3.8)
	trailSign("Sign_HomanMiddle", (rAt(5, STAIR) + rAt(6, STAIR)) / 2, 5, text.homanMiddle, 4.4, 2.8)
	for _, tr in ipairs(Homan.trees) do
		local c = tr.maple and rgb(226, 120, 60) or rgb(60 + tr.g, 124 + tr.g, 70)
		local s = tr.s
		K.blob(parent, "Homan_Tree", tr.x, tr.k * STEP + s * 0.36, tr.z, s, s * 0.9, s, c)
		if K.meshMode then
			K.cyl(parent, "Homan_TreeTrunk", tr.x, tr.z, tr.k * STEP, tr.k * STEP + 2, 0.7, c)
		end
	end
	-- てっぺん
	local top = #TIERS * STEP
	K.ball(parent, "Summit_Rock1", cx + 3, top + 0.5, cz + 2.5, 3.2, rgb(150, 150, 146))
	K.ball(parent, "Summit_Rock2", cx - 3.4, top + 0.3, cz + 3, 2.2, rgb(164, 162, 156))
	K.box(parent, "Summit_Shrine", cx - 0.9, cx + 0.9, top, top + 1.6, cz + 3.4, cz + 5, RED, { collide = false })
	K.gable(parent, "Summit_ShrineRoof", cx, cz + 4.2, top + 1.6, 2.8, 2.6, 0.9, DARK_ROOF, "x")
	K.signPost(parent, "Sign_Summit", cx, cz + 1.2, 9, 1.6, top + 5.2, text.summit, { fg = rgb(190, 60, 50) })
	-- 遠くの山なみ（奥の壁の外・見た目だけ。奥の壁が 42 動いたので、FAR_EXTRA だけ足す）
	local far = { { -140, 285, 130, 62, 76 }, { -40, 292, 150, 72, 84 }, { 45, 290, 110, 54, 70 }, { 176, 282, 130, 66, 76 } }
	for i, f in ipairs(far) do
		K.blob(parent, "FarHill_" .. i, f[1], -4, f[2] + Town13Dazaifu.FAR_EXTRA, f[3], f[4], f[5], rgb(86 + i * 4, 138 + i * 3, 92))
	end
end

-- K = TownKit（TOWN-019 の組み立てが作る）・parent = この区画の Folder。戻り値 = この区画のフォルダに作った部品の数（当たり・看板・メッシュのないときの見た目。見た目のメッシュは街の Visual に置くので入れない）
function Town13Dazaifu.build(K: any, parent: Folder): number
	if Town13Layout.ENABLED ~= true then
		return 0
	end
	local text = Config.FUKUOKA_TOWN.TEXT
	local templates = meshTemplates()
	local w0, mesh0 = K.w, K.meshMode
	-- このモジュールの中だけ、今の街の座標 → 新しい街の座標にずらし、メッシュがあれば当たりだけにする（終わったら必ずもどす）
	K.w = function(x: number, y: number, z: number): Vector3
		return w0(x + MOVE.x, y, z + MOVE.z)
	end
	K.meshMode = templates ~= nil
	local ok, err = pcall(function()
		dazaifu(K, K.folder(parent, "Dazaifu"), text)
		homan(K, K.folder(parent, "Homan"), text)
	end)
	K.w, K.meshMode = w0, mesh0
	if not ok then
		error(err, 0)
	end
	if templates then
		placeVisual(K, parent, templates)
	end
	local n = 0
	for _, d in ipairs(parent:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

return Town13Dazaifu
