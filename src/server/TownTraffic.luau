-- TOWN-011: 街の乗り物の「動かない部分」（高架の橋げた・柱・駅・空港のさく）。乗り物そのものはクライアントの TownTraffic が動かす。
-- 道すじは src/shared/TownTrafficLayout.json（scripts/gen-town-traffic.py が作り、建物・木・道とぶつからないことを確かめてある）。
-- サーバーは Workspace の属性に、街の基準点（TrafficOrigin）と、どの道すじを使うか（TrafficMode = "parked" / "clear"）を書くだけ。通信はしない。
-- 当たり: 橋げた・駅・電車の通る所は当たりなし（だれも上に乗れない＝電車とぶつからない）。陸に立つ柱だけ当たりあり（街灯と同じ）。
-- 空港: 滑走路のまわりに低いさく（見える）と、見えない壁（高さ 12）。飛行機が走る所に人が入らない（入ってしまった子はクライアントがさくの外へ出す）。
-- 見た目の部品は自分で作った箱だけ（実在の会社の名前・ロゴは入れない）。影なし・Anchored・CanTouch なし。
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Town13Layout = require(Shared.Town13Layout)
-- TOWN-022: 1/13 の新しい街（Town13Layout.ENABLED = true）のときだけ、新しい街の道すじ（scripts/gen-town13-traffic.py）を読む。
-- false のときは今の街の道すじのまま（今と同じ動き）。JSON の形と乗り物の番号の作り方は同じ
local NEW_TOWN = Town13Layout.ENABLED == true
local LAYOUT_NAME = if NEW_TOWN then "Town13TrafficLayout" else "TownTrafficLayout"
local Layout = require(Shared:WaitForChild(LAYOUT_NAME))

local T = Config.FUKUOKA_TOWN
local TT = T.TRAFFIC

local TownTraffic = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local CONCRETE = rgb(196, 194, 188)
local PARAPET = rgb(226, 224, 218)
local BALLAST = rgb(122, 112, 104)
local PILLAR = rgb(180, 178, 172)
local FENCE = rgb(150, 156, 162)
local ROOF_GAP = 7.2 -- 駅のホームの上の面から屋根の下まで（キャラは帽子や髪もふくめて約 6.4。gen-town-traffic.py の ROOF_GAP と同じ）

-- TOWN-024: 新しい街（NEW_TOWN）だけの、高架と駅の見た目（どれも当たりなし・影なし・レイに当たらない）。
-- 線路・当たり・坂・ホーム・屋根の高さ・時刻は変えない。今の街（ENABLED = false）では作らない
local GIRDER = rgb(170, 168, 162) -- 橋げたの下の腹（箱げたに見せる）
local PARAPET_CAP = rgb(238, 236, 230) -- 手すりの上のふち
local FOOTING = rgb(160, 158, 152) -- 柱の根もと
local MAST = rgb(118, 124, 132) -- 架線の柱と腕
local WIRE = rgb(58, 60, 64) -- 架線
local TACTILE = rgb(236, 196, 40) -- ホームの黄色い点字ブロックの帯
local EDGE_LINE = rgb(246, 246, 240) -- ホームのふちの白い線
local FASCIA = rgb(84, 94, 110) -- 屋根のふちの帯
local MAST_STEP = 18 -- 架線の柱の間（studs）
local WIRE_Y = 2.85 -- 架線の高さ（橋げたの上の面から。電車の屋根 2.5 より上・ホームの屋根より下）
local ARM_Y = 3.4 -- 架線の腕の高さ
local MAST_TOP = 3.6

-- 使う道すじ（駐車中の車と飛行機が見た目にあるか）。meshMode = Blender の見た目を使っているか
function TownTraffic.modeFor(meshMode: boolean?): string
	if NEW_TOWN then
		return "clear" -- 新しい街の見た目には、駐車中の車も滑走路の飛行機もない
	end
	if meshMode and TT.PARKED_IN_MESH == true then
		return "parked"
	end
	return "clear"
end

-- 見た目の箱（a → b の向きに長い・街の座標の a, b = { x, z }）
local function segment(K, parent, name, a, b, width, y0, y1, color, o)
	local A = K.w(a[1], (y0 + y1) / 2, a[2])
	local B = K.w(b[1], (y0 + y1) / 2, b[2])
	local len = (B - A).Magnitude
	if len < 0.01 then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = o ~= nil and o.collide == true
	p.CanQuery = p.CanCollide
	p.CanTouch = false
	p.CastShadow = o ~= nil and o.shadow == true
	p.Material = (o and o.mat) or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	if o and o.trans then
		p.Transparency = o.trans
	end
	p.Size = Vector3.new(width, y1 - y0, len + ((o and o.extend) or 0))
	p.CFrame = CFrame.lookAt((A + B) / 2, B)
	p.Parent = parent
	return p
end

-- 折れ線を左へ off ずらす（gen-town-traffic.py の offset_line と同じ）
local function offsetLine(pts, off)
	local out = {}
	local n = #pts
	local function dir(i, j)
		local dx, dz = pts[j][1] - pts[i][1], pts[j][2] - pts[i][2]
		local d = math.sqrt(dx * dx + dz * dz)
		return dx / d, dz / d
	end
	for i = 1, n do
		local lx, lz
		if i == 1 then
			local dx, dz = dir(1, 2)
			lx, lz = -dz, dx
		elseif i == n then
			local dx, dz = dir(n - 1, n)
			lx, lz = -dz, dx
		else
			local ax, az = dir(i - 1, i)
			local bx, bz = dir(i, i + 1)
			local mx, mz = -az - bz, ax + bx
			local m = math.sqrt(mx * mx + mz * mz)
			mx, mz = mx / m, mz / m
			local c = math.max(0.3, mx * -az + mz * ax)
			lx, lz = mx / c, mz / c
		end
		out[i] = { pts[i][1] + lx * off, pts[i][2] + lz * off }
	end
	return out
end

-- 折れ線の上の距離 s の点と向き
local function atDist(pts, s)
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local L = math.sqrt(dx * dx + dz * dz)
		if s <= L or i == #pts - 1 then
			local t = L > 0 and math.clamp(s / L, 0, 1) or 0
			return { a[1] + dx * t, a[2] + dz * t }, { dx / L, dz / L }
		end
		s -= L
	end
	return pts[#pts], { 1, 0 }
end

-- TOWN-024: 見た目だけの柱（当たりなし）
local function post(K, parent, name, x, z, y0, y1, w, color)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Color = color
	part.Size = Vector3.new(w, y1 - y0, w)
	part.CFrame = CFrame.new(K.w(x, (y0 + y1) / 2, z))
	part.Parent = parent
	return part
end

local function polyLength(pts)
	local total = 0
	for i = 1, #pts - 1 do
		total += math.sqrt((pts[i + 1][1] - pts[i][1]) ^ 2 + (pts[i + 1][2] - pts[i][2]) ^ 2)
	end
	return total
end

-- TOWN-024: 架線（線路ごとに 1 本）と、架線の柱（橋げたの片がわ・MAST_STEP ごと・駅のホームの所はよける）
local function buildCatenary(K, folder, rail, center, half, top, tracks, withMasts)
	local n = 0
	for _, tr in ipairs(tracks) do
		local pts = tr.pts
		for i = 1, #pts - 1 do
			segment(K, folder, "ContactWire", pts[i], pts[i + 1], 0.05, top + WIRE_Y, top + WIRE_Y + 0.05, WIRE, { extend = 0.2 })
			n += 1
		end
	end
	if not withMasts then
		return n
	end
	local total = polyLength(center)
	local s = MAST_STEP / 2
	while s < total do
		local skip = false
		for _, st in ipairs(rail.stations or {}) do
			if s >= st.s0 - 1.5 and s <= st.s1 + 1.5 then
				skip = true
			end
		end
		if not skip then
			local p, d = atDist(center, s)
			local lx, lz = -d[2], d[1]
			local off = -(half + 0.25) -- 左がわ（進む向きの左）に柱
			local far = half - 0.9 -- 腕は、反対がわの線路の上まで
			post(K, folder, "CatenaryMast", p[1] + lx * off, p[2] + lz * off, top - 1.0, top + MAST_TOP, 0.25, MAST)
			segment(K, folder, "CatenaryArm", { p[1] + lx * off, p[2] + lz * off }, { p[1] + lx * far, p[2] + lz * far }, 0.12, top + ARM_Y, top + ARM_Y + 0.1, MAST)
			n += 2
		end
		s += MAST_STEP
	end
	return n
end

-- TOWN-024: 橋げたの下の腹・手すりの上のふち・柱の根もと・架線・駅のホームの線と屋根のふち・屋根の中の柱
local function buildDetails(K, folder, rail)
	local top = rail.deckTop
	local center = rail.center
	local half = rail.deckW / 2
	local n = 0
	for i = 1, #center - 1 do
		segment(K, folder, "DeckGirder", center[i], center[i + 1], rail.deckW - 1.6, top - 1.6, top - 0.8, GIRDER, { extend = 0.6, mat = Enum.Material.Concrete })
		n += 1
	end
	for _, side in ipairs({ -1, 1 }) do
		-- 外がわへ少し出す（内がわは、手すりの内の面より電車に近づけない）
		local edge = offsetLine(center, side * (half - 0.04))
		for i = 1, #edge - 1 do
			segment(K, folder, "ParapetCap", edge[i], edge[i + 1], 0.28, top + 0.6, top + 0.68, PARAPET_CAP, { extend = 0.3 })
			n += 1
		end
	end
	if rail.pillarFrom >= 0 then -- 海の柱は水の中なので、根もとは作らない
		for _, p in ipairs(rail.pillars) do
			post(K, folder, "PillarFooting", p[1], p[2], rail.pillarFrom, rail.pillarFrom + 0.3, 1.9, FOOTING)
			n += 1
		end
	end
	n += buildCatenary(K, folder, rail, center, half, top, rail.tracks, true)
	for _, st in ipairs(rail.stations or {}) do
		local a = atDist(center, st.s0)
		local b = atDist(center, st.s1)
		local _, d = atDist(center, (st.s0 + st.s1) / 2)
		local lx, lz = -d[2], d[1]
		for _, side in ipairs({ -1, 1 }) do
			-- ホームの線路がわのふちに白い線、その内がわに黄色い帯（ホームの上の面に、うすく重ねる）
			for _, line in ipairs({ { half + 0.08, 0.1, EDGE_LINE, "PlatformEdgeLine" }, { half + 0.36, 0.26, TACTILE, "PlatformTactile" } }) do
				local off = side * line[1]
				segment(K, folder, line[4], { a[1] + lx * off, a[2] + lz * off }, { b[1] + lx * off, b[2] + lz * off }, line[2], top + 0.35, top + 0.37, line[3])
				n += 1
			end
			-- 屋根の中の柱（両はしの柱の間に 2 本。ホームの外がわのふち）
			local off = side * (half + 0.7)
			for _, t in ipairs({ 1 / 3, 2 / 3 }) do
				local q = atDist(center, st.s0 + (st.s1 - st.s0) * t)
				post(K, folder, "PlatformPost", q[1] + lx * off, q[2] + lz * off, top + 0.35, top + 0.35 + ROOF_GAP, 0.3, rgb(120, 126, 136))
				n += 1
			end
			-- 屋根のふちの帯
			local roofOff = side * (half + 1.6)
			segment(K, folder, "RoofFascia", { a[1] + lx * roofOff, a[2] + lz * roofOff }, { b[1] + lx * roofOff, b[2] + lz * roofOff }, 0.2, top + 0.15 + ROOF_GAP, top + 0.75 + ROOF_GAP, FASCIA, { extend = 1 })
			n += 1
		end
	end
	return n
end

local function buildRail(K, parent, rail)
	local folder = K.folder(parent, "Rail_" .. rail.id)
	local top = rail.deckTop
	local center = rail.center
	local half = rail.deckW / 2
	local n = 0
	-- 2026-11-30 オーナー「線路の上に乗れないので修正してください」: 陸の上の高架（橋げた・手すり・線路・ホーム・車止め）は当たりあり＝上に乗れる（屋根は当たりなし）。
	-- 電車は当たりなしのまま（人を押さない）。線路に人がいると電車は手前で止まる（TownSmashService が TrainDelay_<線路の番号> を配る）。
	-- 海の上の高架（JR の海ぞいの線）は見えない壁の外なので当たりなし
	local solid = rail.pillarFrom >= 0
	for i = 1, #center - 1 do
		local a, b = center[i], center[i + 1]
		segment(K, folder, "Deck", a, b, rail.deckW, top - 0.8, top, CONCRETE, { extend = 0.6, mat = Enum.Material.Concrete, collide = solid })
		n += 1
	end
	-- 低い手すり（橋げたの両はし）と、線路の砂利の帯
	for _, side in ipairs({ -1, 1 }) do
		local edge = offsetLine(center, side * (half - 0.15))
		for i = 1, #edge - 1 do
			segment(K, folder, "Parapet", edge[i], edge[i + 1], 0.3, top, top + 0.6, PARAPET, { extend = 0.3, collide = solid })
			n += 1
		end
	end
	for _, tr in ipairs(rail.tracks) do
		local pts = tr.pts
		for i = 1, #pts - 1 do
			segment(K, folder, "Ballast", pts[i], pts[i + 1], 1.9, top, top + 0.12, BALLAST, { extend = 0.4, collide = solid })
			n += 1
			if NEW_TOWN then -- TOWN-022: 新しい街は、同じ高架の上の新幹線ふう（shared）と同じく、2 本のレールも見せる
				local e = offsetLine({ pts[i], pts[i + 1] }, 0.6)
				local w = offsetLine({ pts[i], pts[i + 1] }, -0.6)
				segment(K, folder, "RailL", e[1], e[2], 0.14, top + 0.12, top + 0.22, rgb(96, 92, 90))
				segment(K, folder, "RailR", w[1], w[2], 0.14, top + 0.12, top + 0.22, rgb(96, 92, 90))
				n += 2
			end
		end
	end
	-- 柱（陸の柱だけ当たりあり。海の柱は見えない壁の外なので当たりなし）
	local onLand = rail.pillarFrom >= 0
	for _, p in ipairs(rail.pillars) do
		local part = Instance.new("Part")
		part.Name = "Pillar"
		part.Anchored = true
		part.CanCollide = onLand
		part.CanQuery = onLand
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Concrete
		part.Color = PILLAR
		local h = (top - 0.8) - rail.pillarFrom
		part.Size = Vector3.new(1.2, h, 1.2)
		part.CFrame = CFrame.new(K.w(p[1], rail.pillarFrom + h / 2, p[2]))
		part.Parent = folder
		-- 柱の上の横げた（橋げたのはばいっぱい・見た目だけ）
		local best, bestD = math.huge, { 0, 1 }
		for i = 1, #center - 1 do
			local a, b = center[i], center[i + 1]
			local mx, mz = (a[1] + b[1]) / 2 - p[1], (a[2] + b[2]) / 2 - p[2]
			local dist = mx * mx + mz * mz
			if dist < best then
				local dx, dz = b[1] - a[1], b[2] - a[2]
				local L = math.sqrt(dx * dx + dz * dz)
				best, bestD = dist, { dx / L, dz / L }
			end
		end
		local lx, lz = -bestD[2], bestD[1]
		-- TOWN-022: 新しい街では、道の上に立てられない柱を、橋げたの横（道のわき）に立てる。
		-- 横げたは、橋げたのまん中の線の上の点 q から、橋げたのはば ＋ 柱の所まで
		local qx, qz = p[1], p[2]
		local lo, hi = -half, half
		if NEW_TOWN then
			local bestQ, bestQD = nil, math.huge
			for i = 1, #center - 1 do
				local a, b = center[i], center[i + 1]
				local dx, dz = b[1] - a[1], b[2] - a[2]
				local L2 = dx * dx + dz * dz
				local t = L2 > 0 and math.clamp(((p[1] - a[1]) * dx + (p[2] - a[2]) * dz) / L2, 0, 1) or 0
				local cx, cz = a[1] + dx * t, a[2] + dz * t
				local dd = (p[1] - cx) ^ 2 + (p[2] - cz) ^ 2
				if dd < bestQD then
					local L = math.sqrt(L2)
					bestQ, bestQD = { cx, cz }, dd
					lx, lz = -dz / L, dx / L
				end
			end
			if bestQ then
				qx, qz = bestQ[1], bestQ[2]
				local side = (p[1] - qx) * lx + (p[2] - qz) * lz
				lo, hi = math.min(-half, side - 0.6), math.max(half, side + 0.6)
			end
		end
		segment(K, folder, "PillarCap", { qx + lx * lo, qz + lz * lo }, { qx + lx * hi, qz + lz * hi }, 1.4, top - 1.4, top - 0.8, PILLAR)
		n += 2
	end
	-- 駅（ホームと屋根と名前の板）。ホームは線路の外がわ（乗れない・見た目だけ）
	for _, st in ipairs(rail.stations or {}) do
		local a = atDist(center, st.s0)
		local b = atDist(center, st.s1)
		local _, d = atDist(center, (st.s0 + st.s1) / 2)
		local lx, lz = -d[2], d[1]
		for _, side in ipairs({ -1, 1 }) do
			local off = side * (half + 0.7)
			local pa = { a[1] + lx * off, a[2] + lz * off }
			local pb = { b[1] + lx * off, b[2] + lz * off }
			segment(K, folder, "Platform", pa, pb, 1.4, top - 0.8, top + 0.35, rgb(214, 210, 200), { mat = Enum.Material.Concrete, collide = solid })
			-- 屋根の柱（ホームの両はし）
			for _, q in ipairs({ pa, pb }) do
				local post = Instance.new("Part")
				post.Name = "PlatformPost"
				post.Anchored = true
				post.CanCollide = false
				post.CanQuery = false
				post.CanTouch = false
				post.CastShadow = false
				post.Color = rgb(120, 126, 136)
				post.Size = Vector3.new(0.3, ROOF_GAP, 0.3)
				post.CFrame = CFrame.new(K.w(q[1], top + 0.35 + ROOF_GAP / 2, q[2]))
				post.Parent = folder
			end
			n += 3
		end
		-- 屋根はホームの上 ROOF_GAP（頭が屋根から出ない高さ。前は 3.2 で、立つと頭が屋根をつきぬけて見えた）。当たりなし
		segment(K, folder, "PlatformRoof", a, b, rail.deckW + 3.2, top + 0.35 + ROOF_GAP, top + 0.6 + ROOF_GAP, rgb(232, 236, 240), { extend = 1 })
		n += 1
		local mid = atDist(center, (st.s0 + st.s1) / 2)
		local yaw = math.abs(d[1]) > math.abs(d[2]) and 0 or 90
		-- sign = false: となりの線の同じ駅（天神駅）が板を出すので、2 枚にしない（板は大牟田線ふうの線の始まり＝2 つのホームの間）
		if st.sign ~= false then
			local text = T.TEXT[st.text .. "Station"] or ""
			local at = st.signS and atDist(center, st.signS) or mid -- signS = 板の場所（天神駅は 2 つのホームの間）
			K.sign(folder, "StationSign", at[1], top + 1.4 + ROOF_GAP, at[2], 7, 1.4, text, { yaw = yaw, bg = rgb(40, 60, 110), fg = rgb(255, 255, 255) })
			n += 1
		end
	end
	-- 駅ののぼり坂（ホームの外がわ・線路と同じ向き。low のはしが地面、high のはしがホームの高さ。当たりあり）
	for _, st in ipairs(rail.stations or {}) do
		local rp = st.ramp
		if rp then
			local lo, d = atDist(center, rp.low)
			local hi = atDist(center, rp.high)
			local lx, lz = -d[2], d[1]
			local off = rp.side * (half + 1.45 + rp.w / 2)
			local A = K.w(lo[1] + lx * off, 0, lo[2] + lz * off)
			local B = K.w(hi[1] + lx * off, 0, hi[2] + lz * off)
			local h = top + 0.35
			local flat = Vector3.new(B.X - A.X, 0, B.Z - A.Z)
			local w = Instance.new("WedgePart")
			w.Name = "StationRamp"
			w.Anchored = true
			w.CanCollide = true
			w.CanQuery = true
			w.CanTouch = false
			w.CastShadow = false
			w.Material = Enum.Material.Concrete
			w.Color = rgb(206, 202, 194)
			w.Size = Vector3.new(rp.w, h, flat.Magnitude)
			local mid = (A + B) / 2 + Vector3.new(0, h / 2, 0)
			w.CFrame = CFrame.lookAt(mid, mid - flat) -- 前（-Z）が低いはし・うしろ（+Z）が高いはし
			w.Parent = folder
			n += 1
		end
	end
	-- TOWN-022: のりかえの通路（二日市駅: となりの線のホームと、ホームの高さでつなぐ。当たりあり・低い手すり）
	for _, st in ipairs(rail.stations or {}) do
		local lk = st.link
		if lk then
			local zc = (lk.z0 + lk.z1) / 2
			segment(K, folder, "LinkWalk", { lk.x0, zc }, { lk.x1, zc }, lk.z1 - lk.z0, lk.top - 0.8, lk.top, rgb(214, 210, 200), { mat = Enum.Material.Concrete, collide = true })
			for _, z in ipairs({ lk.z0 + 0.1, lk.z1 - 0.1 }) do
				segment(K, folder, "LinkRail", { lk.x0, z }, { lk.x1, z }, 0.2, lk.top, lk.top + 0.8, PARAPET, { collide = true })
			end
			n += 3
		end
	end
	-- 車止め（駅のある線の両はし・黄色と黒の台。電車はその手前で止まる）
	if rail.stations then
		for _, e in ipairs({ { 1, 2 }, { #center, #center - 1 } }) do
			local p, q = center[e[1]], center[e[2]]
			local dx, dz = p[1] - q[1], p[2] - q[2]
			local L = math.sqrt(dx * dx + dz * dz)
			dx, dz = dx / L, dz / L
			local a = { p[1] - dx * 0.6, p[2] - dz * 0.6 }
			local lx, lz = -dz, dx
			segment(K, folder, "BufferStop", { a[1] - lx * (half - 0.4), a[2] - lz * (half - 0.4) }, { a[1] + lx * (half - 0.4), a[2] + lz * (half - 0.4) }, 0.6, top, top + 0.9, rgb(236, 196, 40), { collide = solid })
			segment(K, folder, "BufferStopBand", { a[1] - lx * (half - 0.35), a[2] - lz * (half - 0.35) }, { a[1] + lx * (half - 0.35), a[2] + lz * (half - 0.35) }, 0.64, top + 0.35, top + 0.55, rgb(30, 30, 34))
			n += 2
		end
	end
	if NEW_TOWN then
		n += buildDetails(K, folder, rail)
	end
	return n
end

-- 空港のさく（北・南・陸のはし。海のはしは街の見えない壁 Barrier_Left がふさぐ）と見えない壁
local function buildFence(K, parent, f)
	local folder = K.folder(parent, "AirportFence")
	local n = 0
	local sides = {
		{ { f.x0, f.z0 }, { f.x1, f.z0 } },
		{ { f.x0, f.z1 }, { f.x1, f.z1 } },
		{ { f.x1, f.z0 }, { f.x1, f.z1 } },
	}
	-- TOWN-022: 新しい街では、さくの海側（x0）を街の見えない壁がふさがないので、見えない壁だけ足す（飛行機はこの上を低く通る）
	if f.west == true then
		segment(K, folder, "FenceBarrier_West", { f.x0, f.z0 }, { f.x0, f.z1 }, 1.0, 0, 12, FENCE, { collide = true, trans = 1, extend = 1 })
		n += 1
	end
	for i, s in ipairs(sides) do
		local a, b = s[1], s[2]
		-- 金あみ（すけて見える）と、上のてすり
		segment(K, folder, "FenceMesh_" .. i, a, b, 0.12, 0.1, 2.0, FENCE, { trans = 0.55, mat = Enum.Material.DiamondPlate })
		segment(K, folder, "FenceRail_" .. i, a, b, 0.2, 2.0, 2.2, rgb(120, 126, 134), { extend = 0.2 })
		-- 見えない壁（高さ 12・当たりあり）
		segment(K, folder, "FenceBarrier_" .. i, a, b, 1.0, 0, 12, FENCE, { collide = true, trans = 1, extend = 1 })
		n += 3
		-- 柱（8 studs ごと・見た目だけ）
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local L = math.sqrt(dx * dx + dz * dz)
		local count = math.max(1, math.floor(L / 8))
		for k = 0, count do
			local t = k / count
			local post = Instance.new("Part")
			post.Name = "FencePost"
			post.Anchored = true
			post.CanCollide = false
			post.CanQuery = false
			post.CanTouch = false
			post.CastShadow = false
			post.Color = rgb(120, 126, 134)
			post.Size = Vector3.new(0.25, 2.2, 0.25)
			post.CFrame = CFrame.new(K.w(a[1] + dx * t, 1.1, a[2] + dz * t))
			post.Parent = folder
			n += 1
		end
	end
	return n
end

-- parent: 街の Model の中のフォルダ。meshMode: Blender の見た目を使っているか
-- 新しい街では、Town13 の組み立て（FukuokaTown）が同じ関数を呼ぶ（meshMode は使わない）
function TownTraffic.build(K, parent, meshMode: boolean?)
	if not TT or TT.ENABLED ~= true then
		Workspace:SetAttribute("TrafficOrigin", nil)
		Workspace:SetAttribute("TrafficMode", nil)
		Workspace:SetAttribute("TrafficLayout", nil)
		return 0
	end
	local n = 0
	for _, rail in ipairs(Layout.rails) do
		-- mesh = 高架は Blender の見た目と当たりの箱（博多駅のうしろ）がもうある。電車だけクライアントが走らせる。
		-- 線路は 2 本にするので、砂利の帯とレールだけここで足す（メッシュの 1 本の線路の上にかぶせる）
		if rail.flag ~= nil and TT[rail.flag] ~= true then
			continue
		end
		if not rail.mesh and not rail.shared then
			n += buildRail(K, parent, rail)
		else
			-- shared（TOWN-022・新しい街）= 同じ高架（hakata_jr）の上を走る線。橋げたと柱は、その線が作ったので、線路だけ足す
			local folder = K.folder(parent, "Rail_" .. rail.id)
			local top = rail.deckTop
			for _, tr in ipairs(rail.tracks) do
				local pts = tr.pts
				for i = 1, #pts - 1 do
					segment(K, folder, "Ballast", pts[i], pts[i + 1], 1.9, top, top + 0.14, BALLAST, { extend = 0.4, collide = true })
					local e = offsetLine({ pts[i], pts[i + 1] }, 0.6)
					local w = offsetLine({ pts[i], pts[i + 1] }, -0.6)
					segment(K, folder, "RailL", e[1], e[2], 0.14, top + 0.14, top + 0.24, rgb(96, 92, 90))
					segment(K, folder, "RailR", w[1], w[2], 0.14, top + 0.14, top + 0.24, rgb(96, 92, 90))
					n += 3
				end
			end
			if NEW_TOWN then -- TOWN-024: 同じ高架の上の線にも架線（柱と腕は、橋げたを作った線が立てる）
				n += buildCatenary(K, folder, rail, rail.center, rail.deckW / 2, top, rail.tracks, false)
			end
		end
	end
	n += buildFence(K, parent, Layout.airport.fence)
	parent:SetAttribute("PartCount", n)
	local origin = K.w(0, 0, 0)
	-- TOWN-022: どちらの道すじを使っているか（こわせる街など、ほかのコードも同じ JSON を読むため）
	Workspace:SetAttribute("TrafficLayout", LAYOUT_NAME)
	Workspace:SetAttribute("TrafficMode", TownTraffic.modeFor(meshMode))
	Workspace:SetAttribute("TrafficOrigin", origin) -- クライアントはこれを見て乗り物を作る（最後に書く）
	return n
end

return TownTraffic
