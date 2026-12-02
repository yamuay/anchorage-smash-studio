-- TOWN-020: 1/13 の新しい街の「大濠の池」（区画 Town13Layout.LOTS.ohori）。docs/proposals/TOWN_REPLACE_2026-12-01.md
-- 今の街（FukuokaAreas.ohoriMomochi の池の所）と同じ形の、散歩道・島 3 つ・橋 4 つ・浮見堂・スワン・ボートの桟橋・木を、
-- Town13Layout.MOVE.ohori（x +102・z +3）だけ動かして作る（数字は今の街のまま書き、作るあいだだけ K.w をずらす）。
-- 足した物（新しい遊びはない。見た目と、歩ける所と、こわせる建物だけ）:
--   ジョギングのコース（散歩道の外がわの赤茶の帯・白い線・スタートの線・きょりの柱）・ボートの家（ohboat）・池のまわりの家 16 けん（oh01〜oh16）。
--   こわせる建物の見た目は Brk_<id>、当たりの箱は Town13_<id>、どちらも属性 TownId = id。メッシュがあるときだけ、作るあいだ K.meshMode を true にする（太宰府と同じ）。
-- TOWN-039: 池ごと Town13Layout.REALMAP.ohori（x −97）だけ扉の側へ動かす（ジムからの距離が百道より近い）。この中の数字（HOUSES・BOATHOUSE・pond() の数）と
--   FBX は前の場所のまま。作るあいだ K.w を REALMAP だけずらし、メッシュも同じだけずらして置く（FBX は作り直さない）。
-- 池の水と底は TOWN-019（Town13Layout.WATER.ohori = x 101〜173・z 75〜131。TOWN-039 の前は x 198〜270）。浜・お城・博物館・ドーム・浮見堂の大きな部品（ukimido_b）は、ほかの ID。
-- 呼ぶのは TOWN-019 の組み立て（Town13.luau）で、Town13Layout.ENABLED が true のときだけ。false のときは何も作らない＝今の街のまま。
-- 見た目: ReplicatedStorage.Assets.Town13 に Town13Ohori・Town13OhoriSeason・Town13OhoriBreakables の 3 つの Model
--   （assets/blender/town13_ohori_kit.py の FBX。基準点 = 街の基準点）がそろっていれば置いて、ここの部品は当たりだけにする。
-- TOWN-027（v2・docs/proposals/town13_ohori_v2）: FBX を作り直した（名前・基準点・当たりは同じ）。画像は頂点カラー × town_atlas から、
--   上げてある組の SurfaceAppearance に変わる（Town13Ohori = station・Town13OhoriBreakables = lite・Season は今と同じ画像なし）。
--   家は三角屋根から、当たりの箱と同じ高さの平らな屋上の低いマンションになった（見た目を当たりに合わせた）。桟橋もメッシュに入った。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Town13Layout = require(Shared:WaitForChild("Town13Layout"))
local PropsLayout = require(Shared:WaitForChild("TownPropsLayout")) :: any -- 読むだけ（柳と手こぎのボートの場所）
local TownKit = require(script.Parent.TownKit)

local rgb = TownKit.rgb

local Town13Ohori = {}

local MOVE = Town13Layout.MOVE.ohori
Town13Ohori.MOVE = MOVE
-- TOWN-039: 置くときのずれ（下の表と FBX の数字に足す）
local SHIFT = Town13Layout.REALMAP.ohori
Town13Ohori.SHIFT = SHIFT
Town13Ohori.MESHES = { "Town13Ohori", "Town13OhoriSeason", "Town13OhoriBreakables" }
-- v2 のしるし（TOWN-027）: Town13Ohori の Model の中にこの名前の部品があれば v2（桟橋もメッシュ）。build のたびに _v2 に入れる
local V2_MARK = "Town13_Ohori_V2_Main"
Town13Ohori._v2 = false

local RED = rgb(214, 62, 52)
local WALLS = { rgb(244, 226, 196), rgb(214, 228, 240), rgb(248, 214, 200), rgb(222, 236, 214), rgb(236, 222, 240), rgb(250, 240, 214), rgb(204, 220, 226) }
local ROOFS = { rgb(120, 130, 146), rgb(190, 96, 84), rgb(96, 140, 120), rgb(150, 150, 156), rgb(84, 110, 160) }

-- 池のまわりの家（FBX を作ったときの座標。置くときは SHIFT だけずれる）。{ id, x, z, はば, おく, 高さ, 壁の色の番号, 屋根の色の番号 }。
-- town13_ohori_kit.py がこの表を読んで同じ形を作る（ちがうと止まる）。家と家の間は 3.5 以上あけてある（通れる）
Town13Ohori.HOUSES = {
	{ "oh01", 198, 61.5, 5.6, 5.8, 4.2, 1, 2 },
	{ "oh02", 207.5, 61.5, 6.2, 5.4, 3.6, 2, 1 },
	{ "oh03", 217, 61.5, 5.8, 6.0, 4.6, 3, 3 },
	{ "oh04", 226.5, 61.5, 6.0, 5.6, 3.4, 4, 4 },
	{ "oh05", 236, 61.5, 5.4, 6.2, 4.0, 5, 5 },
	{ "oh06", 245.5, 61.5, 6.2, 5.8, 4.8, 6, 2 },
	{ "oh07", 255, 61.5, 5.8, 5.4, 3.8, 7, 1 },
	{ "oh08", 264.5, 61.5, 6.0, 6.0, 4.4, 1, 3 },
	{ "oh09", 274, 61.5, 5.6, 5.6, 3.6, 3, 4 },
	{ "oh10", 198, 143.5, 6.0, 5.8, 4.0, 2, 5 },
	{ "oh11", 207.5, 143.5, 5.6, 6.2, 4.6, 4, 2 },
	{ "oh12", 217, 143.5, 6.2, 5.6, 3.6, 6, 1 },
	{ "oh13", 226.5, 143.5, 5.8, 5.8, 4.2, 7, 3 },
	{ "oh14", 236, 143.5, 5.6, 6.0, 3.8, 5, 4 },
	{ "oh15", 266, 143.5, 6.0, 5.6, 4.4, 1, 5 },
	{ "oh16", 275.5, 143.5, 5.4, 5.8, 3.6, 3, 2 },
}
-- ボートの家（FBX を作ったときの座標・桟橋の前の岸。置くときは SHIFT だけずれる）。h = 屋根の下のはしまでの高さの目安（当たりの箱の高さ）
Town13Ohori.BOATHOUSE = { x0 = 247, x1 = 257, z0 = 138.5, z1 = 143.5, h = 3.6 }
Town13Ohori.BREAKABLES = { { id = "ohboat", label = "ボートの家" } }
for _, h in ipairs(Town13Ohori.HOUSES) do
	table.insert(Town13Ohori.BREAKABLES, { id = h[1], label = "家" })
end
-- 浮見堂の大きな部品（ukimido_b）を池に移すときの案: 島 1（いちばん北の島）のまん中・水の面。今は TOWN-019 の Town13Town.json の場所のまま
Town13Ohori.UKIMIDO_SPOT = { x = 132 + MOVE.x + SHIFT.x, z = 86 + MOVE.z + SHIFT.z }

-- くり返し部品（TOWN-019 の TownProps が置く）の新しい場所。TownPropsLayout.json の ohori（柳 12・手こぎのボート 5）を MOVE と SHIFT だけ動かした写し
function Town13Ohori.props(): { any }
	local rows = {}
	for _, row in ipairs(PropsLayout.ohori or {}) do
		local r = table.clone(row)
		r[2] = row[2] + MOVE.x + SHIFT.x
		r[3] = row[3] + MOVE.z + SHIFT.z
		table.insert(rows, r)
	end
	return rows
end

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
	local origin = CFrame.new(K.w(SHIFT.x, 0, SHIFT.z)) -- TOWN-039: FBX は前の場所で作ってあるので、SHIFT だけずらして置く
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
	for _, name in ipairs(Town13Ohori.MESHES) do
		local m = lib:FindFirstChild(name)
		if not (m and (m:IsA("Model") or m:IsA("BasePart"))) then
			return nil
		end
		table.insert(out, m)
	end
	return out
end

-- 池（数字は今の街の座標。K.w がずらす）
local function pond(K, parent)
	local path = rgb(222, 206, 170)
	K.box(parent, "Ohori_PathN", 93, 171, 0, 0.06, 69, 72, path, { collide = false })
	K.box(parent, "Ohori_PathS", 93, 171, 0, 0.06, 128, 131, path, { collide = false })
	K.box(parent, "Ohori_PathW", 93, 96, 0, 0.06, 72, 128, path, { collide = false })
	K.box(parent, "Ohori_PathE", 168, 171, 0, 0.06, 72, 128, path, { collide = false })
	-- ジョギングのコース（散歩道の外がわ 1.3・見た目だけ）
	local runCol = rgb(188, 110, 88)
	K.box(parent, "Ohori_RunN", 93, 171, 0.06, 0.08, 69, 70.3, runCol, { collide = false })
	K.box(parent, "Ohori_RunS", 93, 171, 0.06, 0.08, 129.7, 131, runCol, { collide = false })
	K.box(parent, "Ohori_RunW", 93, 94.3, 0.06, 0.08, 70.3, 129.7, runCol, { collide = false })
	K.box(parent, "Ohori_RunE", 169.7, 171, 0.06, 0.08, 70.3, 129.7, runCol, { collide = false })
	K.box(parent, "Ohori_RunStart", 131.8, 132.2, 0.06, 0.09, 69, 70.3, rgb(246, 244, 236), { collide = false })
	for _, p in ipairs({ { 112, 68.4 }, { 152, 131.6 }, { 92.4, 100 }, { 171.6, 100 } }) do
		K.cyl(parent, "Ohori_RunPost", p[1], p[2], 0, 1.6, 0.28, rgb(120, 96, 72), { collide = false })
	end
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
	-- ボートの桟橋（北の岸から池へ。上を歩ける）
	local pierWood = rgb(168, 128, 92)
	-- TOWN-027: v2 のメッシュ（town13_ohori.fbx・中に Town13_Ohori_V2_Main がある）には桟橋が入ったので、そのときだけ当たりだけ（見えない板）にする。
	-- v1 のメッシュ（桟橋なし）や、メッシュが無いときは、今と同じ見える板と柱（Codex PR #194 P2）
	local pierKeep = not Town13Ohori._v2
	K.box(parent, "Pier_Deck", 148.5, 151.5, -0.3, 0.05, 121, 128.5, pierWood, { keep = pierKeep, mat = Enum.Material.WoodPlanks })
	for _, z in ipairs({ 121.4, 124.4, 127.4 }) do
		for _, x in ipairs({ 148.7, 151.3 }) do
			K.cyl(parent, "Pier_Post", x, z, -2.2, 0.7, 0.3, rgb(120, 90, 64), { collide = false, keep = pierKeep })
		end
	end
	for _, p in ipairs({ { 100, 68 }, { 116, 67 }, { 148, 67 }, { 164, 68 }, { 172, 84 }, { 172, 116 }, { 160, 133 }, { 142, 134 }, { 120, 134 }, { 102, 133 } }) do
		K.tree(parent, p[1], p[2], "round")
	end
end

-- FBX を作ったときの新しい街の座標で置く物（看板・ボートの家・家）。K.w が SHIFT だけずらす
local function around(K, parent, text)
	-- 看板（今の街では池の外の (86, 68)。新しい区画の中に入るように、散歩道の角の手前へ。柱は当たりなし）
	K.signPost(parent, "Sign_Ohori", 198, 67.6, 11, 1.8, 5.5, text.ohori) -- はば・高さは今と同じ（x 192.5〜203.5）
	local B = Town13Ohori.BOATHOUSE
	tag(K.box(parent, "Town13_ohboat", B.x0, B.x1, 0, B.h, B.z0, B.z1, rgb(246, 246, 240)), "ohboat")
	K.gable(parent, "Ohboat_Roof", (B.x0 + B.x1) / 2, (B.z0 + B.z1) / 2, B.h * 0.66, B.x1 - B.x0 + 1, B.z1 - B.z0 + 1, B.h * 0.34 + 0.5, rgb(110, 150, 200), "x", { collide = false })
	K.box(parent, "Ohboat_Deck", B.x0 + 1, B.x1 - 1, 0, 0.12, B.z0 - 1.6, B.z0, rgb(168, 128, 92))
	for _, h in ipairs(Town13Ohori.HOUSES) do
		tag(K.building(parent, "Town13_" .. h[1], h[2], h[3], h[4], h[5], h[6], WALLS[h[7]], ROOFS[h[8]]), h[1])
	end
end

-- K = TownKit（TOWN-019 の組み立てが作る）・parent = この区画の Folder。戻り値 = この区画のフォルダに作った部品の数（当たり・看板・メッシュのないときの見た目。見た目のメッシュは街の Visual に置くので入れない）
function Town13Ohori.build(K: any, parent: Folder): number
	if Town13Layout.ENABLED ~= true then
		return 0
	end
	local text = Config.FUKUOKA_TOWN.TEXT
	local templates = meshTemplates()
	Town13Ohori._v2 = templates ~= nil and templates[1]:FindFirstChild(V2_MARK, true) ~= nil
	local w0, mesh0 = K.w, K.meshMode
	K.meshMode = templates ~= nil
	local ok, err = pcall(function()
		K.w = function(x: number, y: number, z: number): Vector3
			return w0(x + MOVE.x + SHIFT.x, y, z + MOVE.z + SHIFT.z)
		end
		pond(K, K.folder(parent, "Pond"))
		K.w = function(x: number, y: number, z: number): Vector3
			return w0(x + SHIFT.x, y, z + SHIFT.z)
		end
		around(K, K.folder(parent, "Around"), text)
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

return Town13Ohori
