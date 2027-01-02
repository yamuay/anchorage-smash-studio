-- EXPAND-AREAS-003: 写しに入れた表（link_town.py）から、4 地区の実際の道すじと建物を地形の上に作る。
-- 表は place の属性だけに置く（Git には無い）。無い・こわれている時は、コードの仮の町のまま。
local HttpService = game:GetService("HttpService")
local Ground = require(script.Parent.RealLinkGround)

local Town = {}
local V = Vector3.new
local rgb = Color3.fromRGB

local ASPHALT = rgb(76, 78, 83)
local PATH = rgb(158, 152, 140)
local BLOCKS = { rgb(206, 204, 196), rgb(188, 194, 200), rgb(214, 202, 184), rgb(176, 178, 180) }
local MAX_ROADS, MAX_BUILDINGS = 2500, 1000 -- 表がこわれていても、サーバーを止めない上限
local HALF = 2500 -- 0.1 m

local function row(value, count)
	if type(value) ~= "table" or #value ~= count then
		return false
	end
	for _, n in ipairs(value) do
		if type(n) ~= "number" or n ~= n or math.abs(n) > 3600 then
			return false
		end
	end
	return math.abs(value[1]) <= HALF and math.abs(value[2]) <= HALF
end

local function decode(raw, unit)
	local data = HttpService:JSONDecode(raw)
	assert(type(data.roads) == "table" and type(data.buildings) == "table")
	assert(#data.roads <= MAX_ROADS and #data.buildings > 0 and #data.buildings <= MAX_BUILDINGS)
	local k = unit / 10
	local roads, buildings = {}, {}
	for _, r in ipairs(data.roads) do
		assert(row(r, 7) and math.abs(r[3]) <= HALF and math.abs(r[4]) <= HALF and r[5] >= 10 and r[5] <= 300 and r[6] >= 0 and r[7] >= 0)
		-- path = 2.5 m までの細い道・walk = 歩道のある 8 m からの道（link_town.py の margin と同じ区切り）。
		-- startGap・endGap = 交差点で、歩道と路側線を止める所までの長さ
		table.insert(roads, { a = V(r[1], 0, r[2]) * k, b = V(r[3], 0, r[4]) * k, width = r[5] * k, startGap = r[6] * k, endGap = r[7] * k, path = r[5] <= 25, walk = r[5] >= 80 })
	end
	for _, b in ipairs(data.buildings) do
		assert(row(b, 7) and b[3] >= 10 and b[4] >= 10 and b[5] >= 10 and b[5] <= 1500 and (b[7] == 1 or b[7] == 2))
		table.insert(buildings, { x = b[1] * k, z = b[2] * k, w = b[3] * k, d = b[4] * k, h = b[5] * k, yaw = math.rad(b[6] / 10), block = b[7] == 2 })
	end
	local features = data.features or {}
	assert(type(features) == "table" and #features <= 512)
	for _, f in ipairs(features) do
		assert(row(f, 6) and math.abs(f[3]) <= HALF and math.abs(f[4]) <= HALF)
		assert(f[5] >= 10 and f[5] <= 80 and (f[6] == 1 or f[6] == 2 or f[6] == 3))
		table.insert(roads, {
			a = V(f[1], 0, f[2]) * k, b = V(f[3], 0, f[4]) * k,
			width = f[5] * k, feature = f[6],
		})
	end
	return { roads = roads, buildings = buildings }
end

function Town.read(kit, id, unit)
	local raw = kit and kit:GetAttribute("LinkTown_" .. id)
	if type(raw) ~= "string" then
		return nil
	end
	local ok, town = pcall(decode, raw, unit)
	if not ok then
		warn("[RealLinks] " .. id .. ": 道と建物の表が読めないので、仮の町を使う")
		return nil
	end
	return town
end

local function piece(parent, class, name, cf, size, color, material, solid)
	local p = Instance.new(class)
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CanCollide = solid
	p.CanQuery = solid
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color, p.Material = color, material
	p.Parent = parent
	return p
end

-- 道を地形の三角形の折れ目で切り、各区間を面の傾きに合わせる。はばの中で面がちがう区間は、細い帯に分ける。
local function road(parent, grid, r, plazas)
	local delta = r.b - r.a
	local length = delta.Magnitude
	if length < 1 then
		return 0
	end
	local along = delta / length
	local across = V(-along.Z, 0, along.X)
	local half = r.width / 2
	local lanes = if r.feature then 1 else 2 * math.ceil(r.width / 40)
	local lane = r.width / lanes
	local cuts = { 0, length }
	for i = 0, lanes do
		Ground.cuts(grid, r.a + across * (i * lane - half), along, length, cuts)
	end
	-- 広場の中だけを抜く。入る所と出る所でも切る
	local holes = {}
	for _, k in ipairs(plazas) do
		local t0, t1 = 0, length
		for _, e in ipairs({ { r.a.X, along.X, k.x0, k.x1 }, { r.a.Z, along.Z, k.z0, k.z1 } }) do
			local p, step, lo, hi = table.unpack(e)
			if math.abs(step) < 1e-6 then
				if p <= lo or p >= hi then
					t1 = -1
				end
			else
				local u, v = (lo - p) / step, (hi - p) / step
				t0, t1 = math.max(t0, math.min(u, v)), math.min(t1, math.max(u, v))
			end
		end
		if t1 - t0 > 0.5 then
			table.insert(holes, { t0, t1 })
			table.insert(cuts, t0)
			table.insert(cuts, t1)
		end
	end
	table.sort(cuts)
	local function inHole(t)
		for _, h in ipairs(holes) do
			if t > h[1] and t < h[2] then
				return true
			end
		end
		return false
	end
	-- 広場のわきを通る道の歩道が、広場の床から出ないように
	local function nearPlaza(from, to, side)
		for i = 1, 9, 2 do
			local q = r.a + along * (from + (to - from) * i / 10) + across * side
			for _, k in ipairs(plazas) do
				if q.X > k.x0 and q.X < k.x1 and q.Z > k.z0 and q.Z < k.z1 then
					return true
				end
			end
		end
		return false
	end

	local made = 0
	local function strip(from, to, offset, width, gx, gz, edge)
		local at = r.a + along * ((from + to) / 2) + across * offset
		local slope = gx * along.X + gz * along.Z
		local back = V(along.X, slope, along.Z).Unit
		local up = V(-gx, 1, -gz).Unit
		-- つぎ目のすき間が見えないよう、少しだけ重ねる
		local size = V(width, 0.9, (to - from) * math.sqrt(1 + slope * slope) + math.min(width, 12) * 0.25)
		local cf = CFrame.fromMatrix(V(at.X, Ground.height(grid, at.X, at.Z), at.Z), up:Cross(back).Unit, up, back)
		-- Share ground collision and keep road crossings above both surfaces.
		if r.feature then
			local rail = r.feature == 3
			size = V(width, if rail then 0.62 else 0.36, size.Z)
			piece(parent, "Part", if rail then "TownTrack" else "TownWater", cf, size,
				if rail then rgb(94, 83, 72) else rgb(65, 132, 152),
				if rail then Enum.Material.Pebble else Enum.Material.SmoothPlastic, false)
			made += 1
			return
		end
		local p = piece(parent, "Part", "TownRoad", cf, size, if r.path then PATH else ASPHALT,
			if r.path then Enum.Material.Concrete else Enum.Material.Asphalt, false)
		if r.walk and edge and not nearPlaza(from, to, half + 7) and not nearPlaza(from, to, -half - 7) then
			-- 近くで出す歩道と路側線（RealLinkDetails）。Edge = 出す側（0 は両側）・Walk0〜Walk1 = 部品の Z のどこからどこまで
			local middle = (from + to) / 2
			p:SetAttribute("Edge", edge)
			p:SetAttribute("Walk0", math.max(from, r.startGap) - middle)
			p:SetAttribute("Walk1", math.min(to, length - r.endGap) - middle)
		end
		made += 1
	end

	local from, last = 0, nil
	local function flush(to)
		if last and not last.hole and to > from + 0.01 then
			if last.flat then
				strip(from, to, 0, r.width, last[1].x, last[1].z, 0)
			else
				for i, g in ipairs(last) do
					-- 部品の X は across と逆向き。歩道は外側の帯だけに付ける
					local edge = if i == 1 then 1 elseif i == lanes then -1 else nil
					strip(from, to, (i - 0.5) * lane - half, lane, g.x, g.z, edge)
				end
			end
		end
		from = to
	end
	local function same(p, q)
		return math.abs(p.x - q.x) < 1e-4 and math.abs(p.z - q.z) < 1e-4
	end
	for i = 2, #cuts do
		local s0, s1 = cuts[i - 1], cuts[i]
		if s1 - s0 < 0.5 then
			continue
		end
		local middle = r.a + along * ((s0 + s1) / 2)
		local now: any = { flat = true, hole = inHole((s0 + s1) / 2) }
		for j = 1, lanes do
			local at = middle + across * ((j - 0.5) * lane - half)
			local gx, gz = Ground.slope(grid, at.X, at.Z)
			now[j] = { x = gx, z = gz }
			now.flat = now.flat and same(now[1], now[j])
		end
		for j = 1, lanes do
			if last and (now.hole ~= last.hole or not same(now[j], last[j])) then
				flush(s0)
				break
			end
		end
		last = now
	end
	flush(length)
	return made
end

local function building(parent, grid, b, theme, index)
	local frame = CFrame.new(b.x, 0, b.z) * CFrame.Angles(0, b.yaw, 0)
	local low, high = math.huge, -math.huge
	for _, sx in ipairs({ -0.5, 0, 0.5 }) do
		for _, sz in ipairs({ -0.5, 0, 0.5 }) do
			local q = frame * V(b.w * sx, 0, b.d * sz)
			local y = Ground.height(grid, q.X, q.Z)
			low, high = math.min(low, y), math.max(high, y)
		end
	end
	-- 坂では、低い角まで基礎を下ろし、高い角からの高さをそろえる
	low -= 1
	local size = V(b.w, high + b.h - low, b.d)
	local body = frame + V(0, low + size.Y / 2, 0)
	if b.block then
		local wall = piece(parent, "Part", "TownBlock", body, size, BLOCKS[index % #BLOCKS + 1], Enum.Material.Concrete, true)
		wall:SetAttribute("StreetSide", 1)
		wall:SetAttribute("Base", high - low)
		piece(parent, "Part", "Roof", frame + V(0, high + b.h + 0.6, 0), V(b.w + 1, 1.2, b.d + 1), theme.roof, Enum.Material.Concrete, false)
		return 2
	end
	local wall = piece(parent, "Part", "TownHouse", body, size, theme.house:Lerp(rgb(232, 230, 224), index % 5 * 0.16), Enum.Material.Concrete, true)
	wall:SetAttribute("StreetSide", 1)
	wall:SetAttribute("Base", high - low)
	-- 切り妻の屋根。棟は長い辺にそろえる
	local long, short = math.max(b.w, b.d) + 3, math.min(b.w, b.d) + 3
	local turn = if b.w >= b.d then 0 else math.pi / 2
	local rise = math.min(short * 0.24, 8)
	local top = (frame + V(0, high + b.h + rise / 2, 0)) * CFrame.Angles(0, turn, 0)
	local color = theme.roof:Lerp(rgb(60, 62, 68), index % 3 * 0.22)
	piece(parent, "WedgePart", "Roof", top * CFrame.new(0, 0, -short / 4), V(long, rise, short / 2), color, Enum.Material.Slate, false)
	piece(parent, "WedgePart", "Roof", top * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, 0, -short / 4), V(long, rise, short / 2), color, Enum.Material.Slate, false)
	return 3
end

-- keep = あけておく四角（広場・着く所・出口への道）。地区の中心が原点の studs。
-- 戻り値: 部品の数・置いた建物の数
function Town.build(town, grid, parent, keep, theme, breathe)
	local plazas = {}
	for _, k in ipairs(keep) do
		if k.plaza then
			table.insert(plazas, k)
		end
	end
	local function blocked(x, z, hx, hz)
		for _, k in ipairs(keep) do
			if x + hx > k.x0 and x - hx < k.x1 and z + hz > k.z0 and z - hz < k.z1 then
				return true
			end
		end
		return false
	end
	local parts, placed = 0, 0
	for i, r in ipairs(town.roads) do
		parts += road(parent, grid, r, plazas)
		if i % 100 == 0 then
			breathe()
		end
	end
	for i, b in ipairs(town.buildings) do
		local c, s = math.abs(math.cos(b.yaw)), math.abs(math.sin(b.yaw))
		if not blocked(b.x, b.z, (b.w * c + b.d * s) / 2, (b.w * s + b.d * c) / 2) then
			parts += building(parent, grid, b, theme, i)
			placed += 1
		end
		if i % 100 == 0 then
			breathe()
		end
	end
	return parts, placed
end

return Town
