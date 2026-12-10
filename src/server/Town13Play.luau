--!strict
-- TOWN-023: 1/13 の新しい街での「こわせる街・地区・絵地図・浜の遊び・夜と季節」の数字と、浜の区画（Town13Layout.LOTS.beach）の部品。
-- docs/proposals/TOWN_REPLACE_2026-12-01.md の 4 章（TOWN-023）と 5 章。オーナー 2026-12-01 22:08 JST
-- 「Bで進めてください。なくなる機能は、同じクオリティで複数のスレッドで再実装して再現してください。」
--
-- 決まり:
--   ・ここの数字は Town13Layout.ENABLED = true のときだけ使う。false のときは、どのモジュールも今の Config の数字のまま（今の街と同じ）。
--   ・Config.luau・Town13Layout.luau・Town13Town.json は直さない（TOWN-019 の物）。速さ・回数・文・色は今の Config をそのまま読む。
--   ・座標は「街の座標」（TownKit・Town13Layout と同じ）: x = 扉を出て右が＋（西）・z = 扉から前へが＋（南）・y = 高さ。
--   ・地区の四角はサーバーだけが使う（このファイルは src/server。どの地区がどの技かは今までどおり TownDistricts だけ）。
--   ・浜の部品は今の街（FukuokaAreas.ohoriMomochi の浜と momochiSeaside）と同じ形。コードの部品だけ（アップロードなし）。
--   ・TOWN-039: 浜の場所は、今の街の場所から Town13Layout.REALMAP.momochi（x +95）だけ先（扉の右で、大濠の池より遠く）。下の浜の部品・BEACH_MESHES の数字は
--     今の街の場所のまま書き、置くときに BEACH_MOVE を足す。PHOTO・SMASH（海の家）は、足したあとの数字で書いてある。
--   ・TOWN-027: 浜の見た目のメッシュ（BEACH_MESHES）がそろったら、それを置いて、部品は見えない当たりだけにする（下の build）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Town13Layout = require(Shared.Town13Layout)

local Town13Play = {}

type Rect = { x0: number, x1: number, z0: number, z1: number }

local LAND = Town13Layout.LAND
local LOTS = Town13Layout.LOTS
local RIVER = Town13Layout.WATER.river
local SEA = -Town13Layout.SEA_FRONT
-- TOWN-039: 浜を置くときのずれ（TownWaves・TownScenery も、新しい街ではこれを足す）
local BEACH = Town13Layout.REALMAP.momochi
Town13Play.BEACH_MOVE = BEACH

-- 新しい街で遊ぶか（Town13Layout のスイッチをそのまま見る。ほかのモジュールはこれを通して見る）
function Town13Play.enabled(): boolean
	return Town13Layout.ENABLED == true
end

-- ---- 地区（TOWN-004）。id・技・かけ声・光は TownDistricts の表のまま。ここは四角だけ ---------------------------------
-- 向きは今の街と同じ（扉を出て 左 = 博多・まっすぐ = 天神・右 = 大濠と百道・おく = 太宰府）。
--   天神: 那珂川の西の岸（x −71.5。TOWN-038 で那珂川を 40 だけ左へ動かした）から x 54 まで（天神の大きなビル・2 つならんだ塔・間のビル）。扉の前の広場と港（z 0〜30）と、
--         太宰府への道（z 160〜164）は地区の間
--   博多: 陸の東のはしから那珂川の東の岸（x −83.5）まで。博多の町（z 4〜48）・中洲の屋台・駅・運河のまち・空港をふくむ
--   大濠・百道: x 54 から陸の西のはしまで。お城のやぐら・浮見堂・大濠の池（TOWN-039 で扉の側へ）・ドーム・博物館・海のタワー・浜と浅い海（z −11 まで）
--   太宰府・宝満山: x −83.5 から西のはしまでの、z 164 より奥（宝満山の区画のはじまり。太宰府の区画は 168 から）
-- 4 つは重ならない（接するだけ・PR の計算で確かめた）。扉の右の海ぞい（x 54〜84・z 30 まで）は大濠・百道に入る（海ぞいなので）。
-- 扉の左の魚市場と港のタワー（区画 harbor・x −71〜−28・z 30 まで）は、広場と同じく地区の間（TOWN-038）
local TENJIN_X1 = 54
local DAZAIFU_Z0 = LOTS.homan.rect.z0 -- 164
Town13Play.DISTRICT_RECTS = {
	d_tenjin = { x0 = RIVER.x1, x1 = TENJIN_X1, z0 = LOTS.plaza.rect.z1, z1 = 160 },
	d_hakata = { x0 = LAND.x0, x1 = RIVER.x0, z0 = 2, z1 = LAND.z1 },
	d_west = { x0 = TENJIN_X1, x1 = LAND.x1, z0 = SEA, z1 = 160 },
	d_dazaifu = { x0 = RIVER.x0, x1 = LAND.x1, z0 = DAZAIFU_Z0, z1 = LAND.z1 },
} :: { [string]: Rect }

-- ---- 広場の絵地図（TOWN-008）。街が広くなった（470 × 292）ので、絵地図が今と同じくらいの大きさ（約 11 × 7）になるように縮める ------
Town13Play.MAP = {
	SCALE = 0.0225, -- 街 625 × 292 → 絵地図 約 14.1 × 6.6（TOWN-038: 陸が東へ 40 広がったので、絵地図の横の長さが前〔585 × 0.024 = 14.0〕と同じになるように縮めた）
	WORLD = { land = LAND, river = { x0 = RIVER.x0, x1 = RIVER.x1, z0 = RIVER.z0, z1 = RIVER.z1 }, seaFront = Town13Layout.SEA_FRONT },
	-- TOWN-RELAYOUT: 地区ごとに動かした街（Town13Map.ENABLED）の絵地図（TownMap.buildRelayout）。街 約 830 × 790 → 約 13.3 × 12.6。
	-- 扉の点は広場の z 8.7（地図の海のふち〔扉のうしろ 395〕が z 2.4・前のふち〔426〕が z 15.5）
	RELAYOUT = { SCALE = 0.016, DOOR_Z = 8.7, GYM = { 120, 120, 130 } },
}

-- ---- 写真の場所（INTL-001）。新しい海のタワー（x 262〜276・z 95〜107・高さ 64.3）が台のうしろに入る向きにする ---
-- TOWN-039: 浜といっしょに台・看板を x +95（台 x 121 → 216）。タワーは台の右うしろになった（前は左うしろ）ので、前の形を左右に返した:
-- カメラは「タワー → 台」の線を、台から 12 studs だけ海の側へのばした所（浅い海の上・見えない壁 z −11 の内側）。
-- タワーの上は、ドーム（高さ 23）の上に出る（ドームの上を通る所の線の高さ 約 26.7・計算）。
-- 浜の鳥居は、カメラと台の間に入らないように、台の右（前は左）へ。Studio で見た確認は NOT RUN
Town13Play.PHOTO = {
	CAMERA = { x = 210.1, y = 5, z = -3.4 },
	FRAME = {
		{ x = 216, y = 0, z = 7 }, -- 台の上の足もと
		{ x = 216, y = 5.5, z = 7 }, -- 台の上の頭
		{ x = 223, y = 6.6, z = 4 }, -- 浜の鳥居の上
		{ x = 269, y = 64.3, z = 100.9 }, -- 新しい海のタワーの上（Town13Town.json の seatower の基準点と高さ）
	},
	TORII = { x = 223, z = 4 }, -- 幅・高さ・色は今の Config のまま
	SPOT = { x = 216, z = 7 }, -- TOWN-039: 台（今の Config の SPOT x 121 + 95）。半径は Config のまま
	SIGN = { x = 216, z = 9.6 }, -- TOWN-039: 台の後ろの看板（今の Config の SIGN x 121 + 95）。大きさは Config のまま
}

-- ---- 景色（TOWN-005）。水の色の穴は Town13Layout.WATER（水そのものは TOWN-019）。浜の波の帯・広場の道しるべ・島の影は今の場所のまま ---
-- 大濠の池のジョギングのコースは、新しい街では TOWN-020（大濠）が作るので、ここでは作らない（2 つ重ねない）
Town13Play.SCENERY = {
	JOG = false,
	-- 水の色を重ねる穴（今の water.holes と同じ順: 那珂川・大濠の池・太宰府の池）
	WATER_HOLES = { Town13Layout.WATER.river, Town13Layout.WATER.ohori, Town13Layout.WATER.dazaifu },
}

-- ---- こわせる街（TOWN-015） ---------------------------------------------------------------------------------
-- 見た目のメッシュの一覧は src/shared/Town13SmashLayout.json（scripts/gen-town13-smash.py が Town13Town.json などから作る）。
-- ここは「Luau の部品だけでできている、こわせる建物」（四角の中の部品を消す）。海の家は今の街と同じ場所・同じ id
Town13Play.SMASH = {
	EXTRA_BUILDINGS = {
		{ id = "seahouse", label = "海の家", luau = true, x0 = 257.3, x1 = 264.7, z0 = -9.6, z1 = -5.2, y0 = 0.45, y1 = 6.8 }, -- TOWN-039: 浜といっしょに x +95
	},
	-- 新しい街の Luau の当たり・看板を、こわせる建物に割り当てるときに見るフォルダ（街の Model の子）。
	-- nil = 下の SKIP 以外の、全部の子フォルダ（Colliders・Plaza・Town13Dazaifu などの区画・浜の Town13Play。TOWN-019 の組み立てがフォルダ名を決めるため）
	AREAS = nil :: { string }?,
	-- 地面・外の壁・道・橋・乗り物の線路（建物ではない大きな部品）も見ない（今の街でも、エリアのフォルダだけを見ていた）
	SKIP = {
		Visual = true, Events = true, NightLights = true, TownMap = true, Scenery = true, PhotoSpot = true, Waves = true,
		Ground = true, Barriers = true, Roads = true, Bridges = true, Traffic = true,
	},
}

-- ---- 浜の見た目のメッシュ（TOWN-027・assets/blender/town13_beach_kit.py・docs/proposals/town13_ohori_v2） --------------------
-- ReplicatedStorage.Assets.Town13 に、下の kit が全部そろっているときだけ使う（TOWN-019 が上げて build_town13.luau の MODULES に足す。set = station）。
-- そろっていないときは、今と同じ色つきの部品のまま。そろっているときは、当たりのある部品は見えない当たりだけにし、飾りの部品は作らず、メッシュを置く。
-- 当たり・こわせる四角（seahouse）・写真の場所・数は変えない。x, y, z = 部品の基準点の街の座標・turn = 度（0 = 台本の向きのまま）
-- TOWN-039: x, z は今の街の場所（浜 x 84〜190）のまま。build が BEACH_MOVE（x +95）を足して置く
type BeachMesh = { kit: string, x: number, y: number, z: number, turn: number, id: string? }
Town13Play.BEACH_MESHES = {
	{ kit = "t13b_boardwalk", x = 136, y = 0, z = 12.7, turn = 0 },
	{ kit = "t13b_deck", x = 166, y = 0, z = -4.6, turn = 0 },
	{ kit = "t13b_seahouse", x = 166, y = 0, z = -7.4, turn = 0, id = "seahouse" }, -- こわせる（属性 TownId）
	{ kit = "t13b_lounger", x = 101.9, y = 0, z = 4.4, turn = 0 },
	{ kit = "t13b_lounger", x = 117.9, y = 0, z = 5.4, turn = 0 },
	{ kit = "t13b_lounger", x = 143.9, y = 0, z = 4.4, turn = 0 },
	{ kit = "t13b_lounger", x = 161.9, y = 0, z = 5.4, turn = 0 },
	{ kit = "t13b_lounger", x = 177.9, y = 0, z = 4.4, turn = 0 },
	{ kit = "t13b_palm_61", x = 92, y = 0, z = 8, turn = 0 }, -- ヤシの高さは下の palm と同じ（5.5 + (i % 3) × 0.6）
	{ kit = "t13b_palm_67", x = 108, y = 0, z = 8, turn = 72 },
	{ kit = "t13b_palm_55", x = 150, y = 0, z = 8, turn = 144 },
	{ kit = "t13b_palm_61", x = 168, y = 0, z = 8, turn = 216 },
	{ kit = "t13b_palm_67", x = 184, y = 0, z = 8, turn = 288 },
} :: { BeachMesh }
-- 写真の台と浜の鳥居のメッシュ（TownPhotoSpot.luau の物。この ID のファイルではないので、ここでは置かない）。
-- 置くときは、台 = SPOT の (x, 0, z)・turn 0、鳥居 = PHOTO.TORII の (x, 0, z)・turn 0（柱は z にならぶ＝今の along "x" の形）。TOWN-019 に頼む
Town13Play.PHOTO_MESHES = { stand = "t13b_stand", torii = "t13b_torii" }
-- メッシュの街でも色つきのまま見せる部品（砂・海へ下る砂の坂・百道の看板）
local BEACH_KEEP = { Beach_Sand = true, Beach_Slope = true }

local function beachKits(): { [string]: PVInstance }?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local lib = assets and assets:FindFirstChild("Town13")
	if not lib then
		return nil
	end
	local out: { [string]: PVInstance } = {}
	for _, row in ipairs(Town13Play.BEACH_MESHES) do
		local m = lib:FindFirstChild(row.kit)
		if not (m and (m:IsA("Model") or m:IsA("BasePart"))) then
			return nil -- 1 つでも無ければ、今の色つきの部品のまま
		end
		out[row.kit] = m :: PVInstance
	end
	return out
end

-- ---- 浜の部品（今の街の場所 x 84〜190・z −11〜30 で書く。build が BEACH_MOVE だけずらして置く → 区画 beach x 179〜285） ------------
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- 今の街の momochiSeaside と同じ（板の道・ねいす・海の上の台と柵・海の家）
local function seaside(K: any, parent: Instance)
	local wood, rail = rgb(190, 150, 110), rgb(236, 236, 232)
	local walk = { keep = true, mat = Enum.Material.WoodPlanks }
	local deco = { collide = false, keep = true }
	K.box(parent, "Boardwalk", 84, 188, 0.07, 0.12, 11.4, 14, wood, { collide = false, keep = true, mat = Enum.Material.WoodPlanks })
	for i, p in ipairs({ { 100, 4 }, { 116, 5 }, { 142, 4 }, { 160, 5 }, { 176, 4 } }) do
		local x, z = p[1] + 1.9, p[2] + 0.4
		K.box(parent, "Lounger_Frame" .. i, x - 0.5, x + 0.5, 0.07, 0.42, z - 1.1, z + 0.5, rail, deco)
		K.box(parent, "Lounger_Mat" .. i, x - 0.45, x + 0.45, 0.42, 0.5, z - 1.05, z + 0.45, rgb(70, 150, 210), deco)
		K.plank(parent, "Lounger_Back" .. i, { x, 0.5, z + 0.45 }, { x, 1.25, z + 1.15 }, 0.9, 0.1, rgb(70, 150, 210), deco)
	end
	K.box(parent, "SeaWalk", 164, 168, -0.3, 0.45, -4, 1.2, wood, walk)
	K.box(parent, "SeaDeck", 158, 174, -0.3, 0.45, -10.4, -4, wood, walk)
	for _, p in ipairs({ { 158.4, -10 }, { 173.6, -10 }, { 158.4, -4.4 }, { 173.6, -4.4 }, { 164.3, -1.5 }, { 167.7, -1.5 } }) do
		K.cyl(parent, "SeaDeck_Post", p[1], p[2], -2.2, -0.3, 0.4, rgb(120, 90, 64), deco)
	end
	-- 低い柵（当たりは見えない箱・高さ 1.0。ジャンプでこえられる）。浜へもどる木の道の口は開ける
	local function fence(name: string, x0: number, x1: number, z0: number, z1: number)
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
	-- 海の家（こわせる: SMASH.EXTRA_BUILDINGS の seahouse の四角に入る部品）
	K.box(parent, "SeaHouse", 162.5, 169.5, 0.45, 3.6, -9.4, -5.4, rgb(248, 248, 244), { keep = true, shadow = true })
	K.gable(parent, "SeaHouse_Roof", 166, -7.4, 3.6, 7.6, 4.8, 1.2, rgb(70, 120, 190), "x", { keep = true })
	K.box(parent, "SeaHouse_Tower", 167.2, 169, 3.6, 5.6, -8.3, -6.5, rgb(248, 248, 244), { keep = true })
	K.gable(parent, "SeaHouse_TowerRoof", 168.1, -7.4, 5.6, 2.2, 2.2, 1.1, rgb(70, 120, 190), "z", { keep = true })
	K.box(parent, "SeaHouse_Door", 165, 167, 0.45, 2.5, -5.42, -5.36, rgb(150, 110, 76), deco)
	for _, x in ipairs({ 163.4, 168.6 }) do
		K.box(parent, "SeaHouse_Window", x - 0.5, x + 0.5, 1.4, 2.6, -5.42, -5.36, rgb(110, 160, 200), deco)
	end
end

-- ヤシ（今の K.palm と同じ形。メッシュの街でも消えないように keep を付ける）
local function palm(K: any, parent: Instance, x: number, z: number, height: number)
	local leaf = { collide = false, keep = true }
	K.cyl(parent, "PalmTrunk", x, z, 0, height, 0.6, rgb(170, 140, 100), { keep = true })
	K.box(parent, "PalmLeaf", x - 2.6, x + 2.6, height, height + 0.3, z - 0.6, z + 0.6, rgb(70, 160, 90), leaf)
	K.box(parent, "PalmLeaf", x - 0.6, x + 0.6, height + 0.1, height + 0.4, z - 2.6, z + 2.6, rgb(70, 160, 90), leaf)
end

-- 浜の区画の部品を作る（砂・海へ下る砂の坂・ヤシ・百道の看板・板の道・ねいす・海の上の台・海の家）。
-- 波・写真の台は、今と同じ TownWaves / TownPhotoSpot の build を組み立てが呼ぶ（ここでは作らない）。
-- K = TownKit。戻り値は作った部品の数。ほかの区画の物は探さない・消さない
local buildBeach: (K: any, parent: Folder) -> ()

function Town13Play.build(K: any, parent: Folder): number
	local before = #parent:GetDescendants()
	-- TOWN-039: 作るあいだだけ K.w を BEACH_MOVE だけずらす（下の数字は今の街の場所のまま）
	local w0 = K.w
	K.w = function(x: number, y: number, z: number): Vector3
		return w0(x + BEACH.x, y, z + BEACH.z)
	end
	local ok, err = pcall(buildBeach, K, parent)
	K.w = w0
	if not ok then
		error(err, 0)
	end
	parent:SetAttribute("PartCount", #parent:GetDescendants() - before)
	return #parent:GetDescendants() - before
end

-- 浜の部品とメッシュ（数字は今の街の場所。Town13Play.build が K.w をずらしてから呼ぶ）
buildBeach = function(K: any, parent: Folder)
	K.box(parent, "Beach_Sand", 84, 188, 0, 0.07, 0, 14, rgb(238, 222, 172), { collide = false, keep = true })
	K.plank(parent, "Beach_Slope", { 136, 0, 0.3 }, { 136, -2.4, -10 }, 104, 0.8, rgb(238, 222, 172), { keep = true })
	-- ヤシの高さは今の街では乱数（5.5〜7）。新しい街では毎回同じに見えるように、決まった高さにする
	for i, x in ipairs({ 92, 108, 150, 168, 184 }) do
		palm(K, parent, x, 8, 5.5 + (i % 3) * 0.6)
	end
	local ok, Config = pcall(function()
		return require(Shared.Config) :: any
	end)
	local text = ok and Config.FUKUOKA_TOWN and Config.FUKUOKA_TOWN.TEXT
	if text and text.momochi then
		K.signPost(parent, "Sign_Momochi", 118, 15, 9, 1.8, 5.5, text.momochi)
	end
	seaside(K, parent)
	local kits = beachKits()
	if kits then
		-- TOWN-027: 当たりのある部品は見えない当たりだけにし、飾りは消す（メッシュが見た目）。砂・坂・看板はそのまま
		for _, d in ipairs(parent:GetDescendants()) do
			if d:IsA("BasePart") and not BEACH_KEEP[d.Name] and string.sub(d.Name, 1, 5) ~= "Sign_" then
				if d.CanCollide then
					d.Transparency = 1
					d.CastShadow = false
				else
					d:Destroy()
				end
			end
		end
		for _, row in ipairs(Town13Play.BEACH_MESHES) do
			local m = kits[row.kit]:Clone()
			m:PivotTo(CFrame.new(K.w(row.x, row.y, row.z)) * CFrame.Angles(0, math.rad(row.turn), 0))
			local all = m:GetDescendants()
			table.insert(all, m)
			for _, p in ipairs(all) do
				if p:IsA("BasePart") then
					p.Anchored = true
					p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
					if row.id then
						p:SetAttribute("TownId", row.id) -- こわせる建物の見た目（TownSmashService が TownId で集める）
					end
				end
			end
			m.Name = row.kit
			m.Parent = parent
		end
		parent:SetAttribute("MeshMode", true)
	end
end

return Town13Play
