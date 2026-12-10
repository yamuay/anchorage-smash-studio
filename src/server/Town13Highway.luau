--!strict
-- TOWN-040: 1/13 の新しい街の「都市高速（環状線ふう）」の高架（2026-12-04）。
-- オーナー「都市高速を再現します。環状線にしてランドマークの配置を確認しながら、都市高速道を配置してください。」
--
-- 形（1 周のまん中の線・柱・坂・手すり・灯り）は src/shared/Town13HighwayLayout.json（scripts/gen-town13-highway.py が作り、
-- 建物・家・電車の高架・車の道すじ・水とぶつからないことを確かめてある）。ここは、その表のとおりに箱と円柱を置くだけ。
-- 1 周: 広場の前の道の上（天神北〜西公園ふう）→ 那珂川の河口 → 博多港の海の上（築港ふう）→ 箱崎の西を南へ（千鳥橋〜呉服町〜博多駅東ふう）
--   → 大通りの上を西へ（中洲・天神）→ 大濠の池の南 → 大濠とドームの間を北へ（百道〜地行ふう）。大濠の池は環状線の内がわ（実物と同じ）。
-- 出入りの坂: 百道ランプ・空港ランプ。天神の大通りで大牟田線ふうの高架と交わる所は、その上をまたぐ（道の面 18.5）。そのまま先へのびる高架: 香椎線ふう（海の上・先のはしに止めのかべ）。
--
-- 当たり: 道の板・手すり・まん中の分かれ目・柱は当たりあり（電車の高架と同じ。坂から上がって歩ける）。箱げた・柱の頭・白い線・灯りは見た目だけ。
-- 車（内回り・外回り）はクライアントの TownTraffic が Town13TrafficLayout.json の roads（y つき）で走らせる（人がいると止まる）。
-- 自分で作った形と色だけ（実在の会社のロゴ・標識・色の組み合わせ・看板の字は使わない）。影なし・Anchored・CanTouch なし。
--
-- 座標: 表の x, z は「地区を動かしたあと」の街の座標（TOWN-RELAYOUT・K.wr）。環状線は動かした地区のあいだの海の上もまわるので、地区ごとのずれは足さない。
--
-- 呼び方: TOWN-019 の組み立て（Town13.luau）が Town13.AREAS の "Town13Highway" を見て build(K, parent) を呼ぶ。戻り値 = 作った部品の数。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("Town13HighwayLayout")) :: any

local Town13Highway = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local ASPHALT = rgb(70, 72, 78) -- 道の面（大通りの色に近い）
local SLAB_SIDE = rgb(204, 202, 196)
local GIRDER = rgb(178, 186, 192) -- 箱げた（すこし青みの灰色・オリジナルの色）
local PARAPET = rgb(228, 226, 220)
local PARAPET_CAP = rgb(150, 176, 186) -- 手すりの上のふち（うすい青緑の帯・オリジナル）
local PILLAR = rgb(190, 188, 182)
local LINE = rgb(236, 236, 230)
local POLE = rgb(120, 126, 134)
local BARRIER = rgb(236, 196, 40) -- のびる高架の先の止めのかべ（黄色と黒のしま）
local BARRIER_DARK = rgb(40, 40, 44)

type Opt = { collide: boolean?, mat: Enum.Material?, name: string? }

local count = 0

local function newPart(parent: Instance, name: string, color: Color3, o: Opt?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	local solid = o ~= nil and o.collide == true
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = false
	p.CastShadow = false
	p.Material = (o and o.mat) or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	p.Parent = parent
	count += 1
	return p
end

-- a → b（街の座標 { x, z }）の向きに長い箱。y0〜y1 の高さ。ha, hb を足すと坂（a の高さ + ha、b の高さ + hb）
local function seg(K, parent: Instance, name: string, a, b, width: number, y0: number, y1: number, color: Color3, o: Opt?, ha: number?, hb: number?, extend: number?)
	local da, db = ha or 0, hb or 0
	local A = K.wr(a[1], (y0 + y1) / 2 + da, a[2])
	local B = K.wr(b[1], (y0 + y1) / 2 + db, b[2])
	local len = (B - A).Magnitude
	if len < 0.05 then
		return nil
	end
	local p = newPart(parent, name, color, o)
	p.Size = Vector3.new(width, y1 - y0, len + (extend or 0))
	p.CFrame = CFrame.lookAt((A + B) / 2, B)
	return p
end

-- 立てた円柱（街の座標 x, z・高さ y0〜y1）
local function column(K, parent: Instance, name: string, x: number, z: number, y0: number, y1: number, dia: number, color: Color3, o: Opt?)
	local p = newPart(parent, name, color, o)
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(y1 - y0, dia, dia)
	p.CFrame = CFrame.new(K.wr(x, (y0 + y1) / 2, z)) * CFrame.Angles(0, 0, math.rad(90))
	return p
end

-- 1 本の道の板（板・箱げた）。坂は ha → hb の高さ（道の面）
local function deck(K, parent: Instance, a, b, width: number, topA: number, topB: number, girder: boolean, lower: number?)
	local L = Layout
	local dz = lower or 0
	seg(K, parent, "HwyDeck", a, b, width, -L.slab, 0, ASPHALT, { collide = true, mat = Enum.Material.Asphalt }, topA - dz, topB - dz, 0.3)
	-- 板の横の白いふち（コンクリートの板の厚みに見せる・見た目だけ）
	if girder then
		seg(K, parent, "HwyGirder", a, b, width - 1.8, -L.slab - L.girder, -L.slab + 0.05, GIRDER, { mat = Enum.Material.Concrete }, topA - dz, topB - dz, 0.2)
	end
end

-- 折れ線（閉じている）の i 番目の点
local function at(pts, i: number)
	local n = #pts
	return pts[((i - 1) % n) + 1]
end

local function ringParts(K, parent: Instance)
	local L = Layout
	local ring = L.ring -- { x, z, 道の面の高さ }（大牟田線ふうの高架をまたぐ所は高い）
	for i = 1, #ring do
		local a, b = at(ring, i), at(ring, i + 1)
		deck(K, parent, a, b, L.deckW, a[3], b[3], true)
		-- まん中の分かれ目（低いかべ・当たりあり）
		seg(K, parent, "HwyMedian", a, b, 0.32, 0, 0.45, SLAB_SIDE, { collide = true, mat = Enum.Material.Concrete }, a[3], b[3], 0.1)
	end
	-- 道の白い線（左右のはし）
	for _, line in ipairs(L.lines) do
		for i = 1, #line do
			local a, b = at(line, i), at(line, i + 1)
			seg(K, parent, "HwyLine", a, b, 0.14, 0, 0.02, LINE, nil, a[3], b[3], 0.05)
		end
	end
end

local function parapets(K, parent: Instance)
	local L = Layout
	for _, pc in ipairs(L.parapets) do
		local a, b = pc[1], pc[2]
		seg(K, parent, "HwyParapet", { a[1], a[2] }, { b[1], b[2] }, 0.3, 0, L.parapetH, PARAPET, { collide = true, mat = Enum.Material.Concrete }, a[3], b[3], 0.12)
		seg(K, parent, "HwyParapetCap", { a[1], a[2] }, { b[1], b[2] }, 0.34, L.parapetH, L.parapetH + 0.08, PARAPET_CAP, nil, a[3], b[3], 0.12)
	end
end

-- 柱: 丸い 1 本柱と、橋げたの下の横げた（逆 T の頭）。dx, dz = 道の向き・cx, cz = 道のまん中（柱が道のわきに立つときも、横げたは道のはばいっぱい）
local function pillar(K, parent: Instance, p, width: number)
	local L = Layout
	local under = p.top - L.slab - L.girder
	column(K, parent, "HwyPillar", p.x, p.z, p.base, under - 0.55, 1.3, PILLAR, { collide = true, mat = Enum.Material.Concrete })
	local lx, lz = -p.dz, p.dx -- 道の左
	local h = width / 2 - 0.35
	seg(K, parent, "HwyPillarCap", { p.cx - lx * h, p.cz - lz * h }, { p.cx + lx * h, p.cz + lz * h }, 1.5, under - 0.75, under + 0.05, PILLAR, { mat = Enum.Material.Concrete })
end

local function ramps(K, parent: Instance)
	local L = Layout
	local top = L.deckTop
	for _, r in ipairs(L.ramps) do
		-- 分かれ目（高さそのまま）。環状線の板と同じ高さの面が重なってちらつかないように、0.02 だけ低くする
		deck(K, parent, r.a, r.b, r.w, top, top, true, 0.02)
		-- おりる坂（箱げたなし）
		deck(K, parent, r.b, r.c, r.w, top, 0, false, 0.02)
		for _, p in ipairs(r.pillars) do
			column(K, parent, "HwyRampPillar", p.x, p.z, 0, p.top - L.slab - 0.3, 1.0, PILLAR, { collide = true, mat = Enum.Material.Concrete })
		end
	end
	for _, sp in ipairs(L.spurs) do
		local pts = sp.pts
		for i = 1, #pts - 1 do
			deck(K, parent, pts[i], pts[i + 1], L.deckW, top, top, true, 0.02)
		end
		for _, p in ipairs(sp.pillars) do
			pillar(K, parent, p, L.deckW)
		end
		-- 先のはしの止めのかべ（黄色と黒のしま・当たりあり）
		local e, f = pts[#pts], pts[#pts - 1]
		local dx, dz = e[1] - f[1], e[2] - f[2]
		local m = math.sqrt(dx * dx + dz * dz)
		dx, dz = dx / m, dz / m
		local lx, lz = -dz, dx
		local h = L.deckW / 2 - 0.2
		local n = 6
		for k = 0, n - 1 do
			local u0, u1 = -h + 2 * h * k / n, -h + 2 * h * (k + 1) / n
			seg(K, parent, "HwyEndBarrier", { e[1] - dx * 0.3 + lx * u0, e[2] - dz * 0.3 + lz * u0 }, { e[1] - dx * 0.3 + lx * u1, e[2] - dz * 0.3 + lz * u1 },
				0.5, 0, 1.1, if k % 2 == 0 then BARRIER else BARRIER_DARK, { collide = true }, top, top)
		end
	end
end

-- 道の灯り（まん中の分かれ目の上・両がわへ腕）。光る所は Night_（WorldClockService が夕方と夜だけ光らせる・光源は足さない）
local function lamps(K, parent: Instance)
	local L = Layout
	for _, lp in ipairs(L.lamps) do
		local x, z, dx, dz, top = lp[1], lp[2], lp[3], lp[4], lp[5]
		local lx, lz = -dz, dx
		column(K, parent, "HwyLampPole", x, z, top + 0.45, top + 3.6, 0.22, POLE)
		seg(K, parent, "HwyLampArm", { x - lx * 1.6, z - lz * 1.6 }, { x + lx * 1.6, z + lz * 1.6 }, 0.32, 3.45, 3.62, POLE, nil, top, top)
		for _, sgn in ipairs({ -1, 1 }) do
			local cx, cz = x + lx * 1.35 * sgn, z + lz * 1.35 * sgn
			seg(K, parent, "Night_HwyLamp", { cx - lx * 0.3, cz - lz * 0.3 }, { cx + lx * 0.3, cz + lz * 0.3 }, 0.26, 3.36, 3.45, rgb(250, 236, 200), nil, top, top)
		end
	end
end

function Town13Highway.build(K, parent: Instance): number
	count = 0
	local L = Layout
	ringParts(K, parent)
	parapets(K, parent)
	for _, p in ipairs(L.pillars) do
		pillar(K, parent, p, L.deckW)
	end
	ramps(K, parent)
	lamps(K, parent)
	parent:SetAttribute("RingLength", L.length)
	return count
end

return Town13Highway
