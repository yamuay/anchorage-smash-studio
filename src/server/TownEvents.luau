-- TOWN-006: 福岡の季節の行事の飾り（コードの部品だけ・新しい素材のアップロードなし）。街を作るとき（サーバーの起動時）に、
-- その日が行事の期間（Config.WORLD_CLOCK.EVENTS・日本の時間）なら置く。期間の外では何も作らない。一覧は docs/proposals/FUKUOKA_EVENTS_2026-11-25.md。
-- 形はすべて自分で作った簡単な形（箱・円柱・玉）。実在の団体・流（ながれ）・会社の名前、紋、ロゴ、人形や面の顔は作らない。字は一般の言葉だけ。
-- 決まり: 飾りは見た目だけ（光源は足さない）。すりぬけないように、まん中に見えない当たりの箱を 1 つだけ置く（期間中だけ当たりの部品が増える）。
--   1 つの行事は部品 60 個まで（Config.WORLD_CLOCK.EVENT_PART_MAX。こえたら warn）。同じ日に出すのは EVENT_MAX 個まで。
-- 座標は街の座標（TownKit）。E.spot = { x, z }（行事の場所のまん中）。看板は場所の前（z + 4.7）に立てる。
-- TOWN-021: Town13Layout.ENABLED = true（1/13 の新しい街）のときだけ、場所を src/shared/Town13Events.luau の表で上書きする
--   （期間・文・形・数の上限は Config のまま）。false のときは今と同じ（Config の場所・今の街のメッシュの山笠）。
-- TOWN-028: 新しい街で、ReplicatedStorage.Assets.Town13 に飾り山（t13h_kazariyama）と舁き山（t13h_kakiyama・t13h_kakiyama_Paint）の
--   メッシュ（assets/blender/town13_yamakasa_kit.py）があれば、見た目はメッシュ（正面 = 西・神社と同じ向き）。当たりの箱・場所・看板は変えない。
--   無いときは今までどおりコードの部品。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local TownKit = require(script.Parent.TownKit)
local Town13Layout = require(Shared:WaitForChild("Town13Layout")) :: any -- TOWN-021: 1/13 の新しい街のスイッチ
local Town13Events = require(Shared:WaitForChild("Town13Events")) -- TOWN-021: 新しい街での行事の場所

local rgb = TownKit.rgb

local TownEvents = {}

local WOOD = rgb(150, 110, 76)
local RED = rgb(206, 62, 50)
local WHITE = rgb(250, 246, 236)
local GOLD = rgb(226, 184, 80)
local PINE = rgb(60, 128, 78)
local PINK = rgb(250, 196, 212)

local V = { collide = false, keep = true } -- 見た目だけ（メッシュの街でも残す）
local GLOW = { collide = false, keep = true, mat = Enum.Material.Neon } -- 光って見える色（光源ではない）

-- まん中の見えない当たりの箱（half = 水平の半分の大きさ・h = 高さ）
local function collider(K, parent, name, cx, cz, half, h)
	K.box(parent, name .. "_Collider", cx - half, cx + half, 0, h, cz - half, cz + half, WHITE, { trans = 1, keep = true })
end

-- 紅白の幕（赤と白の板を交互に・x 方向にのびる）
local function curtain(K, parent, name, x0, x1, y0, y1, z)
	local n = 6
	local w = (x1 - x0) / n
	for i = 0, n - 1 do
		K.box(parent, name .. "_Curtain", x0 + i * w, x0 + (i + 1) * w, y0, y1, z - 0.06, z + 0.06, (i % 2 == 0) and RED or WHITE, V)
	end
end

-- 舁き棒（かきぼう）: 台の下を前後に通る丸太
local function poles(K, parent, name, cx, cz, half, length, y, count)
	for i = 1, count do
		local x = cx - half + (i - 1) * (2 * half / (count - 1))
		K.rod(parent, name .. "_Pole" .. i, { x, y, cz - length / 2 }, { x, y, cz + length / 2 }, 0.42, WOOD, V)
	end
end

-- 台と丸太（みこし・山の土台）
local function carryBase(K, parent, name, cx, cz, half, poleLen, count)
	for _, sx in ipairs({ -half + 0.3, half - 0.3 }) do
		for _, sz in ipairs({ -half + 0.3, half - 0.3 }) do
			K.box(parent, name .. "_Leg", cx + sx - 0.2, cx + sx + 0.2, 0, 1.0, cz + sz - 0.2, cz + sz + 0.2, WOOD, V)
		end
	end
	poles(K, parent, name, cx, cz, half - 0.2, poleLen, 0.85, count)
	K.box(parent, name .. "_Base", cx - half, cx + half, 1.0, 1.6, cz - half, cz + half, WOOD, V)
end

-- TOWN-028: 新しい街の山笠のメッシュ（Assets.Town13 の MeshPart・基準点 = 足もとのまん中）。スイッチが false か、無ければ nil
local function town13Mesh(name: string): BasePart?
	if Town13Layout.ENABLED ~= true then
		return nil
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local kits = assets and assets:FindFirstChild("Town13")
	local m = kits and kits:FindFirstChild(name)
	if m and m:IsA("BasePart") then
		return m
	end
	return nil
end

-- メッシュを街の座標 (cx, cz) に置く（turn = 度。90 = 正面が西）。scale で大きさをかえる。color があれば画像なしの色の所（_Paint）
local function placeTown13(K, parent, src: BasePart, name: string, cx: number, cz: number, turn: number, scale: number, color: Color3?)
	local p = src:Clone()
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	if scale ~= 1 then
		local offset = p.PivotOffset
		p.Size *= scale
		p.PivotOffset = offset.Rotation + offset.Position * scale
	end
	if color then
		for _, c in ipairs(p:GetChildren()) do
			if c:IsA("SurfaceAppearance") then
				c:Destroy()
			end
		end
		p.Material = Enum.Material.SmoothPlastic
		p.Color = color
		p.Transparency = 0
	end
	p:PivotTo(CFrame.new(K.w(cx, 0, cz)) * CFrame.Angles(0, math.rad(turn), 0))
	p.Parent = parent
	return p
end

-- 舁き棒 6 本（YAMAKASA-SWAP・オーナー 2026-12-04「飾り山に6本の棒がないので、表と見送りが分かるように棒を見えるようにして」）。
-- 山笠ナビ「舁き棒」: 6 本を水平・等間かくに付け、並びは外から一番棒・二番棒・三番棒（一番・二番・三番・三番・二番・一番）。
-- 一番棒は二番棒より、二番棒は三番棒より 1 cm 高い。棒の両はし（棒鼻）に真ちゅうの鼻環。舁き山の棒は 約 5.5 m・上川端の走る飾り山は 約 7.2 m。
-- メッシュは turn 90 なので、棒は街の x 方向（西と東）にのびる。飾り山は表 = 西、置物の舁き山は人形が東を向くので表 = 東。見た目だけ（当たりは今の箱のまま）。
-- xs = 外から一番棒・二番棒・三番棒の横の位置（z のずれ）・y = 三番棒の高さ・len = 棒の長さ・dia = 太さ
local BAR_WOOD = rgb(176, 122, 70) -- 杉の棒（人のはだの色とまざらない、こい木の色）
local BRASS = rgb(214, 170, 70)
local ROPE = rgb(232, 220, 186) -- 棒締めの麻なわ

local function yamaBars(K, parent, name, cx, cz, xs, y, len, dia, step)
	for _, side in ipairs({ -1, 1 }) do
		for i, off in ipairs(xs) do
			local by = y + (3 - i) * step -- 一番棒がいちばん高い
			local z = cz + side * off
			K.rod(parent, name .. "_Bar" .. i, { cx - len / 2, by, z }, { cx + len / 2, by, z }, dia, BAR_WOOD, { collide = false, keep = true, mat = Enum.Material.Wood })
			for _, e in ipairs({ -1, 1 }) do -- 棒鼻の鼻環（表と見送り）
				local x = cx + e * (len / 2 + dia * 0.25)
				K.rod(parent, name .. "_Hanakan", { x - dia * 0.3, by, z }, { x + dia * 0.3, by, z }, dia * 1.2, BRASS, { collide = false, keep = true, mat = Enum.Material.Metal })
			end
		end
	end
end

-- 飾り山（かざりやま）: 高い山。段ごとに色を変え、雲と波（白と水色の玉）・松（緑の玉）・金の玉で飾る
local function kazariyama(K, parent, cx, cz, meshed)
	collider(K, parent, "Kazariyama", cx, cz, 2.7, 15)
	if meshed then
		return -- 見た目は Blender のメッシュ（Landmark）にある。当たりだけ
	end
	local kit = town13Mesh("t13h_kazariyama")
	if kit then
		placeTown13(K, parent, kit, "Kazariyama_Mesh", cx, cz, 90, 1) -- 5.2 × 5.4・高さ 14.2（当たりの箱 5.4 × 5.4 × 15 の中）
		-- 台（4.8 角）の下を通る 6 本の舁き棒。上川端の走る飾り山の棒（約 7.2 m）にならって長さ 7.8。前後に 1.5 ずつ出て、表と見送りが分かる
		yamaBars(K, parent, "Kazariyama", cx, cz, { 2.0, 1.35, 0.7 }, 0.74, 7.8, 0.3, 0.02)
		return
	end
	for _, sx in ipairs({ -2.1, 2.1 }) do
		for _, sz in ipairs({ -2.1, 2.1 }) do
			K.box(parent, "Kazariyama_Leg", cx + sx - 0.25, cx + sx + 0.25, 0, 1.2, cz + sz - 0.25, cz + sz + 0.25, WOOD, V)
		end
	end
	poles(K, parent, "Kazariyama", cx, cz, 2.0, 9.5, 1.0, 4)
	K.box(parent, "Kazariyama_Base", cx - 2.6, cx + 2.6, 1.2, 2.0, cz - 2.6, cz + 2.6, WOOD, V)
	local tiers = {
		{ 2.0, 4.8, 2.3, RED },
		{ 5.1, 7.7, 1.9, rgb(122, 76, 164) },
		{ 8.0, 10.3, 1.5, rgb(60, 112, 190) },
		{ 10.6, 12.4, 1.1, rgb(84, 160, 112) },
	}
	for i, t in ipairs(tiers) do
		K.box(parent, "Kazariyama_Tier" .. i, cx - t[3], cx + t[3], t[1], t[2], cz - t[3], cz + t[3], t[4], V)
		K.box(parent, "Kazariyama_Band" .. i, cx - t[3] - 0.2, cx + t[3] + 0.2, t[2], t[2] + 0.3, cz - t[3] - 0.2, cz + t[3] + 0.2, (i % 2 == 1) and WHITE or GOLD, V)
		local deco = { WHITE, rgb(120, 190, 226), PINE, GOLD }
		for j, s in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
			local d = 1.5 - i * 0.18
			K.blob(parent, "Kazariyama_Deco", cx + s[1] * t[3], t[1] + (t[2] - t[1]) * (0.35 + 0.1 * j), cz + s[2] * t[3], d, d * 0.8, d, deco[(i + j) % #deco + 1], { keep = true })
		end
	end
	K.cyl(parent, "Kazariyama_Mast", cx, cz, 12.7, 14.4, 0.3, GOLD, V)
	K.ball(parent, "Kazariyama_Top", cx, 14.8, cz, 1.0, GOLD, V)
end

-- 舁き山（かきやま）: 低い山。台と丸太と、松の飾り
local function kakiyama(K, parent, cx, cz, meshed)
	collider(K, parent, "Kakiyama", cx, cz, 1.7, 5.4)
	if meshed then
		return
	end
	local kit = town13Mesh("t13h_kakiyama")
	if kit then
		-- 走る舁き山と同じメッシュを 1.15 倍（高さ 約 5.3）。舁き棒の先は、今の部品の丸太（7.5）と同じく当たりの外へ少し出る（見た目だけ）
		placeTown13(K, parent, kit, "Kakiyama_Mesh", cx, cz, 90, 1.15)
		local paint = town13Mesh("t13h_kakiyama_Paint")
		if paint then
			placeTown13(K, parent, paint, "Kakiyama_Paint", cx, cz, 90, 1.15, RED)
		end
		-- 舁き棒 6 本を、走る舁き山（TownYamakasa）と同じ長さ 4.8（本物 約 5.5 m）× 1.15 に。メッシュの短い棒の上にかぶせて、表と見送りへ出す
		-- 置物の舁き山は、メッシュの人形が東を向くので表 = 東・見送り = 西（PR #259 の Studio 確認）。棒は前後同じ形
		yamaBars(K, parent, "Kakiyama", cx, cz, { 1.15, 0.75, 0.345 }, 1.38, 4.8 * 1.15, 0.17, 0.014)
		-- 据えてあるので、山笠台の足 4 本を地面まで（棒が宙にういて見えないように）
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local x, z = cx + sx * 0.62 * 1.15, cz + sz * 0.62 * 1.15
				K.box(parent, "Kakiyama_Leg", x - 0.08, x + 0.08, 0, 1.45, z - 0.08, z + 0.08, BAR_WOOD, { collide = false, keep = true, mat = Enum.Material.Wood })
			end
		end
		return
	end
	carryBase(K, parent, "Kakiyama", cx, cz, 1.6, 7.5, 6)
	K.box(parent, "Kakiyama_Body", cx - 1.3, cx + 1.3, 1.6, 3.4, cz - 1.3, cz + 1.3, RED, V)
	K.box(parent, "Kakiyama_Band", cx - 1.45, cx + 1.45, 3.4, 3.65, cz - 1.45, cz + 1.45, WHITE, V)
	K.blob(parent, "Kakiyama_Pine", cx - 0.5, 4.3, cz, 1.6, 1.4, 1.6, PINE, { keep = true })
	K.blob(parent, "Kakiyama_Pine", cx + 0.6, 4.1, cz + 0.3, 1.3, 1.1, 1.3, PINE, { keep = true })
	K.ball(parent, "Kakiyama_Top", cx, 5.1, cz, 0.6, GOLD, V)
end

-- ぼんぼり・ちょうちんの柱（柱の上に色の箱）
local function lampPost(K, parent, name, x, z, h, color)
	K.cyl(parent, name .. "_Post", x, z, 0, h, 0.22, rgb(70, 60, 54), V)
	K.box(parent, name .. "_Shade", x - 0.45, x + 0.45, h, h + 1.0, z - 0.45, z + 0.45, color, GLOW)
	K.box(parent, name .. "_Cap", x - 0.55, x + 0.55, h + 1.0, h + 1.15, z - 0.55, z + 0.55, rgb(60, 50, 46), V)
end

-- 屋台（台と、しまの屋根）
local function stall(K, parent, name, x, z, roof)
	K.box(parent, name .. "_Table", x - 1.6, x + 1.6, 0.3, 1.5, z - 0.9, z + 0.9, WOOD, V)
	for _, sx in ipairs({ -1.5, 1.5 }) do
		K.box(parent, name .. "_Post", x + sx - 0.1, x + sx + 0.1, 1.5, 3.3, z - 0.1, z + 0.1, WOOD, V)
	end
	for i = 0, 3 do
		K.box(parent, name .. "_Roof", x - 1.8 + i * 0.9, x - 0.9 + i * 0.9, 3.3, 3.55, z - 1.2, z + 1.2, (i % 2 == 0) and roof or WHITE, V)
	end
end

local BUILDERS = {}

-- 山笠: 飾り山と舁き山（E.kazari・E.kaki）
-- TOWN-007 段階 4: 見た目のメッシュ（ReplicatedStorage.Assets.FukuokaTown.Landmarks）に山笠が入っているとき（属性 HasYamakasa = true・
-- assets/studio/build_fukuoka_town.luau が付ける）は、同じ場所にコードの部品を重ねない。メッシュを使わない設定や、古い place では今までどおり
local function yamakasaMeshed(K)
	if not K.meshMode then
		return false
	end
	if Town13Layout.ENABLED == true then
		return false -- 新しい街には、今の街の山笠のメッシュが無い（飾り山と舁き山はコードの部品で出す）
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local town = assets and assets:FindFirstChild("FukuokaTown")
	local landmarks = town and town:FindFirstChild("Landmarks")
	return landmarks ~= nil and landmarks:GetAttribute("HasYamakasa") == true
end

function BUILDERS.yamakasa(K, parent, E)
	local meshed = yamakasaMeshed(K)
	kazariyama(K, parent, E.kazari[1], E.kazari[2], meshed)
	kakiyama(K, parent, E.kaki[1], E.kaki[2], meshed)
end

-- 玉せせり: 台の上の大きな木の玉
function BUILDERS.tamaseseri(K, parent, E)
	local cx, cz = E.spot[1], E.spot[2]
	collider(K, parent, "Tama", cx, cz, 1.6, 4.6)
	K.box(parent, "Tama_Stand", cx - 1.5, cx + 1.5, 0, 1.2, cz - 1.5, cz + 1.5, WHITE, V)
	K.box(parent, "Tama_Cloth", cx - 1.6, cx + 1.6, 1.2, 1.4, cz - 1.6, cz + 1.6, RED, V)
	K.ball(parent, "Tama_Ball", cx, 2.9, cz, 3.0, rgb(196, 150, 100), { collide = false, keep = true, mat = Enum.Material.Wood })
	curtain(K, parent, "Tama", cx - 2.4, cx + 2.4, 0.2, 1.6, cz - 2.2)
end

-- 十日えびす: 福ざさ（竹に金と赤の飾り）と、紅白のちょうちんの門
function BUILDERS.ebisu(K, parent, E)
	local cx, cz = E.spot[1], E.spot[2]
	collider(K, parent, "Ebisu", cx, cz, 1.2, 8)
	K.cyl(parent, "Ebisu_Bamboo", cx, cz, 0, 8, 0.4, rgb(96, 150, 84), V)
	for i = 1, 6 do
		local side = (i % 2 == 0) and 1 or -1
		K.blob(parent, "Ebisu_Leaf", cx + side * 1.2, 2.6 + i * 0.85, cz + (i % 3 - 1) * 0.6, 2.2, 0.6, 1.0, rgb(84, 160, 92), { keep = true })
		K.ball(parent, "Ebisu_Charm", cx + side * 1.5, 2.2 + i * 0.85, cz + (i % 3 - 1) * 0.6, 0.55, (i % 2 == 0) and GOLD or RED, V)
	end
	for _, sx in ipairs({ -3, 3 }) do
		lampPost(K, parent, "Ebisu_Lamp", cx + sx, cz + 2.2, 3.2, (sx < 0) and RED or WHITE)
	end
end

-- 節分: 大きな升（ます）と豆・紅白の幕
function BUILDERS.setsubun(K, parent, E)
	local cx, cz = E.spot[1], E.spot[2]
	collider(K, parent, "Setsubun", cx, cz, 1.8, 3)
	K.box(parent, "Masu_Bottom", cx - 1.7, cx + 1.7, 0, 0.3, cz - 1.7, cz + 1.7, WOOD, V)
	for _, s in ipairs({ { -1.7, -1.5, -1.7, 1.7 }, { 1.5, 1.7, -1.7, 1.7 }, { -1.7, 1.7, -1.7, -1.5 }, { -1.7, 1.7, 1.5, 1.7 } }) do
		K.box(parent, "Masu_Side", cx + s[1], cx + s[2], 0.3, 2.2, cz + s[3], cz + s[4], rgb(206, 170, 120), V)
	end
	for i = 1, 9 do
		local a = i * 2.3
		K.ball(parent, "Masu_Bean", cx + math.cos(a) * (0.3 + (i % 3) * 0.4), 2.0 + (i % 2) * 0.3, cz + math.sin(a) * (0.3 + (i % 3) * 0.4), 0.7, rgb(226, 200, 150), V)
	end
	curtain(K, parent, "Setsubun", cx - 3, cx + 3, 0.2, 2.0, cz - 2.6)
end

-- さくらまつり: ぼんぼり 4 つと紅白の幕
function BUILDERS.sakura(K, parent, E)
	local cx, cz = E.spot[1], E.spot[2]
	collider(K, parent, "Sakura", cx, cz, 1.0, 3)
	for i, s in ipairs({ { -2.6, -1.6 }, { 2.6, -1.6 }, { -2.6, 1.6 }, { 2.6, 1.6 } }) do
		lampPost(K, parent, "Sakura_Bonbori" .. i, cx + s[1], cz + s[2], 2.6, PINK)
	end
	curtain(K, parent, "Sakura", cx - 3.2, cx + 3.2, 0.2, 1.8, cz - 2.4)
	K.box(parent, "Sakura_Mat", cx - 2.0, cx + 2.0, 0.13, 0.2, cz - 1.2, cz + 1.2, RED, V) -- 花見のしきもの
	K.box(parent, "Sakura_Box", cx - 0.5, cx + 0.5, 0.2, 0.7, cz - 0.4, cz + 0.4, rgb(60, 50, 46), V) -- お弁当の重箱
	for i = 1, 5 do
		K.blob(parent, "Sakura_Petal", cx + (i - 3) * 1.1, 3.8 + (i % 2) * 0.5, cz - 2.4, 1.6, 1.2, 1.2, PINK, { keep = true })
	end
end

-- どんたく: 花自動車（花の玉でかざった車）
function BUILDERS.dontaku(K, parent, E)
	local cx, cz = E.spot[1], E.spot[2]
	collider(K, parent, "Dontaku", cx, cz, 2.6, 4.5)
	K.box(parent, "Hana_Body", cx - 2.6, cx + 2.6, 0.7, 2.6, cz - 1.4, cz + 1.4, rgb(250, 240, 220), V)
	K.box(parent, "Hana_Top", cx - 1.6, cx + 1.6, 2.6, 4.0, cz - 1.2, cz + 1.2, rgb(250, 210, 90), V)
	for _, sx in ipairs({ -1.7, 1.7 }) do
		for _, sz in ipairs({ -1.45, 1.45 }) do
			K.ball(parent, "Hana_Wheel", cx + sx, 0.55, cz + sz, 1.1, rgb(50, 50, 54), V)
		end
	end
	local flowers = { RED, PINK, rgb(250, 220, 90), rgb(160, 110, 200), WHITE, rgb(250, 150, 80) }
	local k = 0
	for ix = -2, 2 do
		for _, sz in ipairs({ -1.45, 1.45 }) do
			k += 1
			K.ball(parent, "Hana_Flower", cx + ix * 1.1, 1.3 + (k % 3) * 0.55, cz + sz, 0.8, flowers[k % #flowers + 1], V)
		end
	end
	for i = 1, 5 do
		K.ball(parent, "Hana_Flower", cx + (i - 3) * 0.7, 4.2, cz + ((i % 2) - 0.5) * 1.2, 0.8, flowers[i % #flowers + 1], V)
	end
	curtain(K, parent, "Dontaku", cx - 2.6, cx + 2.6, 0.7, 1.2, cz + 1.46)
end

-- 放生会: 屋台の列 3 つと紅白のちょうちん
function BUILDERS.hojoya(K, parent, E)
	local cx, cz = E.spot[1], E.spot[2]
	collider(K, parent, "Hojoya", cx, cz, 2.2, 3.6)
	local roofs = { RED, rgb(70, 130, 200), rgb(240, 190, 70) }
	for i = -1, 1 do
		stall(K, parent, "Hojoya_Stall", cx + i * 3.9, cz, roofs[i + 2])
	end
	K.rod(parent, "Hojoya_Line", { cx - 5.8, 4.3, cz + 1.3 }, { cx + 5.8, 4.3, cz + 1.3 }, 0.08, rgb(60, 50, 46), V)
	for i = -4, 4 do
		K.ball(parent, "Hojoya_Lantern", cx + i * 1.3, 3.95, cz + 1.3, 0.6, (i % 2 == 0) and RED or WHITE, GLOW)
	end
end

-- 灯明: 地面に並ぶ小さなあかりの輪（紙のあかりの形）
function BUILDERS.tomyo(K, parent, E)
	local cx, cz = E.spot[1], E.spot[2]
	local warm = { rgb(255, 214, 140), rgb(255, 190, 120), rgb(255, 236, 170) }
	local n = 0
	for ring, count in ipairs({ 6, 12, 18 }) do
		local r = ring * 1.25
		for i = 1, count do
			local a = (i / count) * math.pi * 2 + ring * 0.3
			n += 1
			local x, z = cx + math.cos(a) * r, cz + math.sin(a) * r
			K.box(parent, "Tomyo_Light", x - 0.22, x + 0.22, 0.13, 0.75, z - 0.22, z + 0.22, warm[n % #warm + 1], GLOW)
		end
	end
	K.box(parent, "Tomyo_Center", cx - 0.4, cx + 0.4, 0.13, 1.3, cz - 0.4, cz + 0.4, rgb(255, 236, 170), GLOW)
end

-- おくんち: 金の屋根のみこしと、のぼり 2 本
function BUILDERS.okunchi(K, parent, E)
	local cx, cz = E.spot[1], E.spot[2]
	collider(K, parent, "Okunchi", cx, cz, 1.7, 5.6)
	carryBase(K, parent, "Mikoshi", cx, cz, 1.5, 7.0, 4)
	K.box(parent, "Mikoshi_Body", cx - 1.1, cx + 1.1, 1.6, 3.2, cz - 1.1, cz + 1.1, rgb(60, 50, 46), V)
	K.box(parent, "Mikoshi_Trim", cx - 1.2, cx + 1.2, 2.2, 2.5, cz - 1.2, cz + 1.2, GOLD, V)
	K.box(parent, "Mikoshi_Roof1", cx - 1.9, cx + 1.9, 3.2, 3.5, cz - 1.9, cz + 1.9, GOLD, V)
	K.box(parent, "Mikoshi_Roof2", cx - 1.3, cx + 1.3, 3.5, 4.0, cz - 1.3, cz + 1.3, GOLD, V)
	K.box(parent, "Mikoshi_Roof3", cx - 0.7, cx + 0.7, 4.0, 4.5, cz - 0.7, cz + 0.7, GOLD, V)
	K.ball(parent, "Mikoshi_Top", cx, 4.95, cz, 0.7, GOLD, V)
	for _, sx in ipairs({ -3.2, 3.2 }) do
		K.cyl(parent, "Okunchi_FlagPole", cx + sx, cz - 1.8, 0, 6.4, 0.16, rgb(70, 60, 54), V)
		K.box(parent, "Okunchi_Flag", cx + sx - 0.45, cx + sx + 0.45, 2.4, 6.2, cz - 1.86, cz - 1.74, (sx < 0) and rgb(122, 76, 164) or RED, V)
	end
end

-- すもうの九州場所: 色とりどりののぼり 5 本と、小さな土俵
function BUILDERS.sumo(K, parent, E)
	local cx, cz = E.spot[1], E.spot[2]
	collider(K, parent, "Sumo", cx, cz, 2.3, 1.2)
	K.cyl(parent, "Dohyo_Base", cx, cz, 0, 0.9, 5.0, rgb(206, 178, 132), V)
	K.cyl(parent, "Dohyo_Ring", cx, cz, 0.9, 0.98, 3.6, rgb(232, 214, 176), V)
	K.cyl(parent, "Dohyo_Inner", cx, cz, 0.98, 1.02, 3.2, rgb(206, 178, 132), V)
	local colors = { rgb(60, 112, 190), RED, rgb(84, 160, 112), rgb(240, 190, 70), rgb(122, 76, 164) }
	for i, c in ipairs(colors) do
		local x = cx - 4.4 + (i - 1) * 2.2
		K.cyl(parent, "Nobori_Pole", x, cz - 3.2, 0, 8.2, 0.16, rgb(70, 60, 54), V)
		K.box(parent, "Nobori_Flag", x - 0.5, x + 0.5, 2.6, 8.0, cz - 3.26, cz - 3.14, c, V)
		K.box(parent, "Nobori_FlagTop", x - 0.5, x + 0.5, 7.2, 8.0, cz - 3.27, cz - 3.13, WHITE, V)
	end
end

-- クリスマス: 大きなツリー（緑の段・色の玉・金の玉）とプレゼントの箱
function BUILDERS.christmas(K, parent, E)
	local cx, cz = E.spot[1], E.spot[2]
	collider(K, parent, "Tree", cx, cz, 2.2, 13)
	K.cyl(parent, "Tree_Trunk", cx, cz, 0, 2.0, 1.0, rgb(122, 92, 66), V)
	local green = { rgb(46, 118, 70), rgb(54, 130, 78), rgb(62, 142, 86), rgb(70, 152, 92), rgb(80, 162, 100) }
	local bulbs = { RED, GOLD, rgb(90, 170, 230), WHITE, rgb(250, 150, 190) }
	for i = 1, 5 do
		local y0 = 2.0 + (i - 1) * 2.0
		local dia = 7.6 - (i - 1) * 1.45
		K.cyl(parent, "Tree_Tier" .. i, cx, cz, y0, y0 + 2.1, dia, green[i], V)
		local count = 7 - i
		for j = 1, count do
			local a = (j / count) * math.pi * 2 + i * 0.7
			local bx, by, bz = cx + math.cos(a) * dia / 2, y0 + 0.5 + (j % 2) * 0.6, cz + math.sin(a) * dia / 2
			local ball = town13Mesh("t13_ball")
			if ball and ball:IsA("MeshPart") then
				-- TOWN-028（重さ）: 新しい街では軽い玉の写し（80 三角形）。光る材質・当たりなしは同じ（K.finish が GLOW を当てる）
				local m = ball:Clone()
				for _, c in ipairs(m:GetChildren()) do
					c:Destroy()
				end
				m.Transparency = 0
				m.Size = Vector3.new(0.6, 0.6, 0.6)
				m.CFrame = CFrame.new(K.w(bx, by, bz))
				K.finish(m, parent, "Tree_Bulb", bulbs[(i + j) % #bulbs + 1], GLOW)
			else
				K.ball(parent, "Tree_Bulb", bx, by, bz, 0.6, bulbs[(i + j) % #bulbs + 1], GLOW)
			end
		end
	end
	K.ball(parent, "Tree_Top", cx, 12.6, cz, 1.1, GOLD, GLOW)
	local gifts = { { -3.4, 1.6, RED }, { 3.2, 2.0, rgb(70, 130, 200) }, { -2.2, 3.4, rgb(240, 190, 70) }, { 2.6, -2.6, rgb(84, 160, 112) } }
	for i, g in ipairs(gifts) do
		K.box(parent, "Gift_" .. i, cx + g[1] - 0.6, cx + g[1] + 0.6, 0, 1.0, cz + g[2] - 0.6, cz + g[2] + 0.6, g[3], V)
		K.box(parent, "Gift_Ribbon", cx + g[1] - 0.12, cx + g[1] + 0.12, 0, 1.03, cz + g[2] - 0.62, cz + g[2] + 0.62, WHITE, V)
	end
end

-- 夏の花火: 夜だけ見える光の玉の輪（E.bursts = { { x, 高さ, z }, ... }）。当たりなし。昼は WorldClockService が見せない（属性 NightOnly）
function BUILDERS.hanabi(K, parent, E)
	local colors = { rgb(255, 120, 120), rgb(255, 220, 120), rgb(140, 200, 255), rgb(190, 255, 170), rgb(255, 170, 230) }
	for b, at in ipairs(E.bursts) do
		local r = 9 + b * 2
		for i = 1, 9 do
			local a = (i / 9) * math.pi * 2
			for ring = 1, 2 do
				local rr = r * ring / 2
				local p = K.ball(parent, "Hanabi_Spark", at[1] + math.cos(a) * rr, at[2] + math.sin(a) * rr, at[3], (ring == 2) and 1.6 or 1.1, colors[(b + ring + i % 2) % #colors + 1], GLOW)
				if p then
					p:SetAttribute("NightOnly", true)
					p.Transparency = 1
				end
			end
		end
	end
end

-- お月見: すすきと、月見だんごの台
function BUILDERS.tsukimi(K, parent, E)
	local cx, cz = E.spot[1], E.spot[2]
	collider(K, parent, "Tsukimi", cx, cz, 1.3, 3)
	K.box(parent, "Tsukimi_Stand", cx - 1.2, cx + 1.2, 0, 1.3, cz - 0.9, cz + 0.9, WOOD, V)
	K.box(parent, "Tsukimi_Tray", cx - 0.9, cx + 0.9, 1.3, 1.45, cz - 0.7, cz + 0.7, WHITE, V)
	local k = 0
	for row, count in ipairs({ 3, 2, 1 }) do
		for i = 1, count do
			k += 1
			K.ball(parent, "Tsukimi_Dango", cx + (i - (count + 1) / 2) * 0.55, 1.45 + 0.28 + (row - 1) * 0.45, cz, 0.55, rgb(250, 248, 240), V)
		end
	end
	for i = 1, 6 do
		local x = cx - 2.6 + (i % 2) * 5.2 + ((i % 3) - 1) * 0.35
		local z = cz - 0.6 + (i % 3) * 0.5
		K.rod(parent, "Tsukimi_Susuki", { x, 0, z }, { x + ((i % 2) * 2 - 1) * 0.5, 3.4 + (i % 3) * 0.3, z }, 0.1, rgb(176, 160, 110), V)
		K.blob(parent, "Tsukimi_Ear", x + ((i % 2) * 2 - 1) * 0.65, 3.7 + (i % 3) * 0.3, z, 0.5, 1.3, 0.5, rgb(236, 224, 190), { keep = true })
	end
end

-- 中洲のまつり: みこしと、ちょうちんの列
-- TOWN-021: E.along = "z" のとき（新しい街の中洲の川ぞい・はばのせまい所）は、ちょうちんの列を z 方向（みこしの東・x - 2.4）にならべる
function BUILDERS.nakasu(K, parent, E)
	local cx, cz = E.spot[1], E.spot[2]
	collider(K, parent, "Nakasu", cx, cz, 1.7, 5)
	carryBase(K, parent, "NakasuMikoshi", cx, cz, 1.5, 7.0, 4)
	if E.along == "z" then
		K.box(parent, "NakasuMikoshi_Body", cx - 1.1, cx + 1.1, 1.6, 3.0, cz - 1.1, cz + 1.1, RED, V)
		K.box(parent, "NakasuMikoshi_Roof", cx - 1.7, cx + 1.7, 3.0, 3.35, cz - 1.7, cz + 1.7, rgb(60, 50, 46), V)
		K.box(parent, "NakasuMikoshi_Roof2", cx - 1.0, cx + 1.0, 3.35, 3.9, cz - 1.0, cz + 1.0, GOLD, V)
		K.ball(parent, "NakasuMikoshi_Top", cx, 4.3, cz, 0.6, GOLD, V)
		for _, sz in ipairs({ -5.4, 5.4 }) do
			K.cyl(parent, "Nakasu_Post", cx - 2.4, cz + sz, 0, 4.6, 0.2, rgb(70, 60, 54), V)
		end
		K.rod(parent, "Nakasu_Line", { cx - 2.4, 4.5, cz - 5.4 }, { cx - 2.4, 4.5, cz + 5.4 }, 0.08, rgb(60, 50, 46), V)
		for i = -4, 4 do
			K.box(parent, "Nakasu_Lantern", cx - 2.65, cx - 2.15, 3.6, 4.4, cz + i * 1.2 - 0.3, cz + i * 1.2 + 0.3, (i % 2 == 0) and RED or WHITE, GLOW)
		end
		return
	end
	K.box(parent, "NakasuMikoshi_Body", cx - 1.1, cx + 1.1, 1.6, 3.0, cz - 1.1, cz + 1.1, RED, V)
	K.box(parent, "NakasuMikoshi_Roof", cx - 1.7, cx + 1.7, 3.0, 3.35, cz - 1.7, cz + 1.7, rgb(60, 50, 46), V)
	K.box(parent, "NakasuMikoshi_Roof2", cx - 1.0, cx + 1.0, 3.35, 3.9, cz - 1.0, cz + 1.0, GOLD, V)
	K.ball(parent, "NakasuMikoshi_Top", cx, 4.3, cz, 0.6, GOLD, V)
	for _, sx in ipairs({ -5.4, 5.4 }) do
		K.cyl(parent, "Nakasu_Post", cx + sx, cz - 2.4, 0, 4.6, 0.2, rgb(70, 60, 54), V)
	end
	K.rod(parent, "Nakasu_Line", { cx - 5.4, 4.5, cz - 2.4 }, { cx + 5.4, 4.5, cz - 2.4 }, 0.08, rgb(60, 50, 46), V)
	for i = -4, 4 do
		K.box(parent, "Nakasu_Lantern", cx + i * 1.2 - 0.3, cx + i * 1.2 + 0.3, 3.6, 4.4, cz - 2.65, cz - 2.15, (i % 2 == 0) and RED or WHITE, GLOW)
	end
end

-- 年の終わりと正月: 門松 2 つ（竹 3 本と松）と、しめかざり。E.spot = 門のまん中（両わき x ± 6 に置く）
function BUILDERS.shogatsu(K, parent, E)
	local cx, cz = E.spot[1], E.spot[2]
	for _, sx in ipairs({ -6, 6 }) do
		local x = cx + sx
		collider(K, parent, "Kadomatsu", x, cz, 0.9, 4)
		K.cyl(parent, "Kadomatsu_Pot", x, cz, 0, 1.3, 1.7, rgb(176, 150, 100), V)
		K.cyl(parent, "Kadomatsu_Rope", x, cz, 0.5, 0.75, 1.8, WHITE, V)
		for i, b in ipairs({ { -0.3, 3.9 }, { 0.3, 3.3 }, { 0, 4.5 } }) do
			K.cyl(parent, "Kadomatsu_Bamboo" .. i, x + b[1], cz + (i - 2) * 0.25, 1.3, b[2], 0.42, rgb(110, 164, 92), V)
		end
		for i = 1, 4 do
			local a = i * 1.6
			K.blob(parent, "Kadomatsu_Pine", x + math.cos(a) * 0.75, 1.9, cz + math.sin(a) * 0.75, 1.1, 1.0, 1.1, PINE, { keep = true })
		end
		K.ball(parent, "Kadomatsu_Berry", x + 0.6, 1.7, cz + 0.6, 0.35, RED, V)
	end
	K.rod(parent, "Shime_Rope", { cx - 3, 8.3, cz - 2.5 }, { cx + 3, 8.3, cz - 2.5 }, 0.5, rgb(206, 186, 130), V)
	K.ball(parent, "Shime_Orange", cx, 8.8, cz - 2.5, 0.8, rgb(244, 160, 60), V)
	for i = -2, 2 do
		K.box(parent, "Shime_Paper", cx + i * 1.2 - 0.2, cx + i * 1.2 + 0.2, 7.2, 8.1, cz - 2.56, cz - 2.44, WHITE, V)
	end
end

-- parent: 街の Model の中の Folder・ids: WorldClock.eventsOn の戻り値。戻り値: 作った行事の数
function TownEvents.build(K, parent, ids)
	local C = Config.WORLD_CLOCK
	local n = 0
	for _, id in ipairs(ids) do
		if n >= (C.EVENT_MAX or 3) then
			break
		end
		local builder = BUILDERS[id]
		local E
		for _, e in ipairs(C.EVENTS) do
			if e.id == id then
				E = e
			end
		end
		if E and Town13Layout.ENABLED == true then
			E = Town13Events.apply(E) -- TOWN-021: 新しい街の場所（コピー。Config の表は変えない）
		end
		if builder and E then
			local folder = K.folder(parent, id)
			builder(K, folder, E)
			if E.sign and E.text then
				K.signPost(folder, "EventSign", E.sign[1], E.sign[2], 6.5, 1.3, 3.4, E.text, { fg = rgb(190, 50, 44), yaw = E.signYaw })
			end
			local parts = 0
			for _, d in ipairs(folder:GetDescendants()) do
				if d:IsA("BasePart") then
					parts += 1
				end
			end
			folder:SetAttribute("PartCount", parts)
			if parts > (C.EVENT_PART_MAX or 60) then
				warn(("[TownEvents] %s の部品が %d 個（上限 %d）"):format(id, parts, C.EVENT_PART_MAX or 60))
			end
			n += 1
		end
	end
	parent:SetAttribute("EventCount", n)
	return n
end

-- 確かめ用: 作れる行事の id の一覧
function TownEvents.ids()
	local out = {}
	for id in pairs(BUILDERS) do
		table.insert(out, id)
	end
	table.sort(out)
	return out
end

return TownEvents
