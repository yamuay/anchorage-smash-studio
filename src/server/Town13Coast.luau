--!strict
-- TOWN-037: 1/13 の新しい街のはしに足す海辺の地区「糸島」（西のはし）と「宗像・福津」（東のはし）の名所 5 つ。
-- オーナー 2026-12-02 13:12 JST「以下のランドマークも、新しい福岡の街として実物のように並列で追加・ブラッシュアップしてください」の
-- 桜井二見ヶ浦（白い鳥居と夫婦岩）・芥屋の大門（柱状節理）・白糸の滝・宗像大社・宮地嶽神社（123 段の石段）。置き方の案: docs/proposals/town13_coast/README.md
--
-- 呼び方: TOWN-019 の組み立て（Town13.luau）が、Town13.AREAS に "Town13Coast" があれば build(K, parent) を呼ぶ（019 に足すのを頼む）。
--   K = TownKit（街の座標: x = 扉を出て右が＋〔西〕・z = 扉から前が＋〔南〕）・parent = この地区の Folder。戻り値 = 作った部品の数。
--   ほかの区画の物は探さない・消さない。新しい Remote・保存・こわせる建物（Brk_）はない（社と岩と滝は、こわれない）。字・看板・紋なし。
-- 陸: Town13Layout.LAND を x −245〜340 に広げるのは 019（外の見えない壁と TownMinX も、それで動く）。広げていないあいだは、
--   この地区の陸の板だけをここで作る（壁の外なので、海の向こうに見える名所になる。広げたら作らない＝二重にならない）。
-- 見た目: ReplicatedStorage.Assets.Town13 の t13c_*（assets/blender/town13_coast_kit.py。1 つの部品 = 1 つの MeshPart・
--   基準点 = 下の MESHES の街の座標・turn 0・set = dazaifu。t13c_shiraito_Water だけは画像なし）。全部そろっていれば置き、
--   当たりは見えない部品だけにする。1 つでも無ければ、当たりの部品を色つきで見せる（街が見えなくならないように）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("Town13Layout"))
local Town13Map = require(Shared:WaitForChild("Town13Map")) -- TOWN-RELAYOUT

local Town13Coast = {}

type Rect = { x0: number, x1: number, z0: number, z1: number }

-- 地区の四角（街の座標）。019 に頼む区画 LOTS.itoshima・LOTS.munakata と同じ数。x −237〜−229 は JR ふうの高架（TOWN-022）なので物を置かない（TOWN-038 で 40 だけ左へ）
Town13Coast.WEST = { x0 = 285, x1 = 340, z0 = 0, z1 = 292 } :: Rect -- 糸島（二見ヶ浦・芥屋の大門・白糸の滝）
Town13Coast.EAST = { x0 = -285, x1 = -225, z0 = 0, z1 = 292 } :: Rect -- 宗像・福津（宮地嶽神社・宗像大社）

-- 見た目のメッシュ（基準点 = 街の座標・高さ 0。town13_coast_kit.py の BASE と同じ）
type CoastMesh = { kit: string, x: number, z: number }
Town13Coast.MESHES = {
	{ kit = "t13c_futami", x = 300, z = -4 },
	{ kit = "t13c_keya", x = 326, z = 0 },
	{ kit = "t13c_shiraito", x = 330, z = 190 },
	{ kit = "t13c_shiraito_Water", x = 330, z = 190 },
	{ kit = "t13c_miyajidake", x = -262, z = 0 },
	{ kit = "t13c_munakata", x = -262, z = 175 }, -- TOWN-038: 博多の側といっしょに 40 だけ左へ・宗像大社は飛行機の着陸の通り道（z 151〜173）の南へ 71
} :: { CoastMesh }

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local LAND = rgb(214, 212, 200) -- FukuokaTown の陸と同じ色
local GRASS = rgb(126, 168, 96)
local SAND = rgb(238, 222, 172)
local POND = rgb(70, 140, 160)
local FALLS = rgb(226, 240, 248)
local ROCK = rgb(150, 146, 136)
local WHITE = rgb(244, 244, 238)
local WOOD = rgb(150, 112, 78)
local STONE = rgb(196, 192, 182)
local ROOF = rgb(110, 76, 58)
local SEABED = -2.2 -- FukuokaTown の海の底

local function kits(): { [string]: BasePart }?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local lib = assets and assets:FindFirstChild("Town13")
	if not lib then
		return nil
	end
	local out: { [string]: BasePart } = {}
	for _, row in ipairs(Town13Coast.MESHES) do
		local m = lib:FindFirstChild(row.kit)
		if not (m and m:IsA("BasePart")) then
			return nil
		end
		out[row.kit] = m
	end
	return out
end

-- 当たり（mesh = true のときは見えない。false なら色つきで見せる）
local function colliders(K: any, parent: Instance, mesh: boolean)
	local function hit(part: BasePart?, color: Color3)
		if part then
			part.Transparency = if mesh then 1 else 0
			part.CastShadow = not mesh
			part.Color = color
		end
	end
	local o = { keep = true }
	local function box(name: string, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: Color3)
		hit(K.box(parent, name, x0, x1, y0, y1, z0, z1, color, o), color)
	end
	local function pillar(name: string, x: number, z: number, y0: number, y1: number, dia: number, color: Color3)
		hit(K.cyl(parent, name, x, z, y0, y1, dia, color, o), color)
	end
	local function ramp(name: string, a: { number }, b: { number }, w: number, color: Color3)
		hit(K.plank(parent, name, a, b, w, 0.5, color, o), color)
	end
	-- 切妻の屋根の当たり（棟は x の向き）。前の軒 zf・棟 zr・後ろの軒 zb、軒の高さ y0・棟の高さ y1
	local function roof(name: string, x: number, w: number, zf: number, zr: number, zb: number, y0: number, y1: number)
		ramp(name .. "F", { x, y0, zf }, { x, y1, zr }, w, ROOF)
		ramp(name .. "B", { x, y0, zb }, { x, y1, zr }, w, ROOF)
	end

	-- 1. 桜井二見ヶ浦: 白い鳥居の柱（海の中）。夫婦岩は見えない壁（z −11）の外なので当たりなし
	pillar("Futami_ToriiL", 297.7, -4, SEABED, 4.8, 0.62, WHITE)
	pillar("Futami_ToriiR", 302.3, -4, SEABED, 4.8, 0.62, WHITE)
	-- 2. 芥屋の大門: 岬の西と東・ほら穴の天井と奥（口は幅 2.8・高さ 7）・南の陸の側の、登れる柱の段 5 つ（2.2 → 11・てっぺん 13）
	box("Keya_West", 312.5, 324.6, SEABED, 13, -9.5, 12, ROCK)
	box("Keya_East", 327.4, 339.5, SEABED, 13, -9.5, 12, ROCK)
	box("Keya_Roof", 324.6, 327.4, 7, 13, -9.5, 6, ROCK)
	box("Keya_Back", 324.6, 327.4, SEABED, 13, 6, 12, ROCK)
	for k, h in ipairs({ 2.2, 4.4, 6.6, 8.8, 11 }) do
		local zc = 12 + 1.6 * (6 - k) - 0.8
		box("Keya_Step" .. k, 329.7, 335.5, 0, h, zc - 0.8, zc + 0.8, ROCK)
	end
	-- 3. 白糸の滝: 崖（上 10）・滝の左右の出っぱり・南の登れる岩の段 3 つ（2 → 4 → 6 → 出っぱり 8 → 崖 10）
	box("Shiraito_Cliff", 324, 340, 0, 10, 172, 208, ROCK)
	box("Shiraito_JutS", 322, 324, 0, 8.6, 172, 186.6, ROCK)
	box("Shiraito_JutN", 322, 324, 0, 8, 193.4, 208, ROCK)
	box("Shiraito_Step1", 312, 316, 0, 2, 199, 206, ROCK)
	box("Shiraito_Step2", 316, 320, 0, 4, 199.6, 206, ROCK)
	box("Shiraito_Step3", 320, 322, 0, 6, 200.2, 206, ROCK)
	-- 4. 宮地嶽神社: 浜の鳥居・123 段の石段（坂）と左右の坂・山の上の境内（高さ 6）・上の鳥居・拝殿・本殿
	pillar("Miyajidake_ToriiL", -264.4, 4, 0, 5, 0.66, STONE)
	pillar("Miyajidake_ToriiR", -259.6, 4, 0, 5, 0.66, STONE)
	ramp("Miyajidake_Steps", { -262, 0, 40 }, { -262, 6, 54 }, 4.4, STONE)
	ramp("Miyajidake_SlopeE", { -252.7, 0, 44 }, { -252.7, 6, 54 }, 13.4, GRASS)
	ramp("Miyajidake_SlopeW", { -271.3, 0, 44 }, { -271.3, 6, 54 }, 13.4, GRASS)
	box("Miyajidake_Hill", -278, -246, SEABED, 6, 54, 92, GRASS)
	pillar("Miyajidake_TopToriiL", -264, 56.5, 6, 10.2, 0.56, STONE)
	pillar("Miyajidake_TopToriiR", -260, 56.5, 6, 10.2, 0.56, STONE)
	-- 拝殿・本殿は、軒の高さまでの箱と、反りのある屋根に合わせた 2 枚の坂の板（屋根の上に立っても、見た目と足の高さがずれない）
	box("Miyajidake_Haiden", -268, -256, 6, 8.9, 64, 70, WOOD)
	roof("Miyajidake_HaidenRoof", -262, 13.6, 63, 67, 71, 8.9, 11.3)
	box("Miyajidake_Honden", -266.2, -257.8, 6, 9, 74, 82, WOOD)
	roof("Miyajidake_HondenRoof", -262, 9.6, 73, 78, 83, 9, 11.6)
	-- 5. 宗像大社 辺津宮: 鳥居・太鼓橋（てっぺん 1.1）・玉垣（高さ 1.1・ジャンプでこえられる）・拝殿・本殿・高宮祭場の大きな木
	pillar("Munakata_ToriiL", -264.6, 177, 0, 5, 0.66, WOOD)
	pillar("Munakata_ToriiR", -259.4, 177, 0, 5, 0.66, WOOD)
	ramp("Munakata_BridgeUp", { -262, 0, 186 }, { -262, 1.1, 190 }, 3.2, WOOD)
	ramp("Munakata_BridgeDown", { -262, 1.1, 190 }, { -262, 0, 194 }, 3.2, WOOD)
	box("Munakata_FenceFrontW", -274, -264.8, 0, 1.1, 201.3, 201.7, WOOD)
	box("Munakata_FenceFrontE", -259.2, -250, 0, 1.1, 201.3, 201.7, WOOD)
	box("Munakata_FenceW", -274, -273.6, 0, 1.1, 201.7, 231, WOOD)
	box("Munakata_FenceE", -250.4, -250, 0, 1.1, 201.7, 231, WOOD)
	box("Munakata_FenceBack", -273.6, -250.4, 0, 1.1, 230.6, 231, WOOD)
	box("Munakata_Haiden", -267, -257, 0, 2.6, 209, 215, ROOF)
	roof("Munakata_HaidenRoof", -262, 12.2, 208.3, 212, 215.7, 2.6, 4.7)
	box("Munakata_Honden", -267.2, -256.8, 0, 3.2, 219, 227, ROOF) -- 流造: 棟は奥へ寄る（前の屋根が長い）
	roof("Munakata_HondenRoof", -262, 11.4, 217.2, 224.13, 227.7, 3.2, 5.6)
	pillar("Munakata_SacredTree", -262, 237, 0, 2.6, 0.7, WOOD)
end

-- 地面の色の板（見た目だけ）。陸を広げていないときは、地区の陸の板も作る（当たりあり・海の底から 0 まで）
local function ground(K: any, parent: Instance)
	local flat = { collide = false, keep = true }
	local land = Layout.LAND
	if land.x1 < Town13Coast.WEST.x1 then
		local w = Town13Coast.WEST
		K.box(parent, "CoastLand_West", math.max(land.x1, w.x0), w.x1, -3, 0, w.z0, w.z1, LAND, { keep = true, mat = Enum.Material.Concrete })
	end
	if land.x0 > Town13Coast.EAST.x0 then
		local e = Town13Coast.EAST
		K.box(parent, "CoastLand_East", e.x0, math.min(land.x0, e.x1), -3, 0, e.z0, e.z1, LAND, { keep = true, mat = Enum.Material.Concrete })
	end
	-- 糸島: 二見ヶ浦の浜・草・白糸の滝つぼ
	K.box(parent, "Coast_SandFutami", 287, 312, 0, 0.07, 0, 12, SAND, flat)
	K.box(parent, "Coast_GrassWest", 285, 340, 0, 0.04, 12, 292, GRASS, { collide = false, keep = true, mat = Enum.Material.Grass })
	K.box(parent, "Coast_GrassWestShore", 285, 287, 0, 0.04, 0, 12, GRASS, { collide = false, keep = true, mat = Enum.Material.Grass })
	K.box(parent, "Coast_Pool", 315, 324, 0.04, 0.09, 184, 196, POND, flat)
	-- 宗像・福津: 宮地嶽の浜・草（JR ふうの高架の柱をよけて x −197 まで）・心字池
	-- TOWN-RELAYOUT: 宗像・福津の地区（x −239 まで）を動かしたときは、さかいの外の 2 studs が海の上に細く残らないように x −239 まで
	local eastX = if Town13Map.ENABLED then -239 else -237
	K.box(parent, "Coast_SandMiyajidake", -285, eastX, 0, 0.07, 0, 6, SAND, flat)
	K.box(parent, "Coast_GrassEast", -285, eastX, 0, 0.04, 6, 292, GRASS, { collide = false, keep = true, mat = Enum.Material.Grass })
	K.box(parent, "Coast_Pond", -272, -252, 0.04, 0.09, 187, 193, POND, flat)
end

-- K = TownKit。戻り値は作った部品の数
function Town13Coast.build(K: any, parent: Folder): number
	local before = #parent:GetDescendants()
	ground(K, parent)
	local found = kits()
	colliders(K, K.folder(parent, "Colliders"), found ~= nil)
	if found then
		local visual = K.folder(parent, "Visual")
		for _, row in ipairs(Town13Coast.MESHES) do
			local m = found[row.kit]:Clone()
			m.Name = row.kit
			m.Anchored = true
			m.CanCollide, m.CanQuery, m.CanTouch = false, false, false
			m:PivotTo(CFrame.new(K.w(row.x, 0, row.z)))
			if string.sub(row.kit, -6) == "_Water" then -- 滝の水（画像なし）: 白っぽい水色・少しすける・影なし
				m.Color = FALLS
				m.Material = Enum.Material.SmoothPlastic
				m.Transparency = 0.25
				m.CastShadow = false
			end
			m.Parent = visual
		end
		parent:SetAttribute("MeshMode", true)
	else
		warn("[Town13Coast] 見た目の部品 t13c_* が Assets.Town13 にそろっていない。当たりの形を色つきで見せる")
	end
	return #parent:GetDescendants() - before
end

return Town13Coast
