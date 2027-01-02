-- EXPAND-AREAS-003: 写しの標高表から、見た目と歩行判定を兼ねる地面を作る。
-- x は東、z は南。読み出す時に一度だけ m から studs に直す。
local HttpService = game:GetService("HttpService")
local Ground = {}
local V = Vector3.new

local function scale(axis, unit)
	for i, value in ipairs(axis) do
		assert(type(value) == "number" and math.abs(value) <= 300)
		axis[i] = value * unit
	end
end

local function decode(raw, packed, unit)
	local grid = HttpService:JSONDecode(raw)
	assert(grid.packed == packed and #grid.rows == #grid.z)
	for _, axis in ipairs({ grid.x, grid.z }) do
		assert(#axis >= 3 and #axis <= 16 and axis[1] == -250 and axis[#axis] == 250)
		scale(axis, unit)
		for i = 2, #axis do
			assert(axis[i] > axis[i - 1])
		end
	end
	for _, row in ipairs(grid.rows) do
		assert(#row == #grid.x)
		scale(row, unit)
	end
	-- 遠景の当たりの箱（m のまま）。こわれた表で、あとの読みこみを止めない
	for _, group in pairs(grid.groups or {}) do
		for _, key in ipairs({ "x0", "x1", "z0", "z1" }) do
			assert(type(group[key]) == "number" and math.abs(group[key]) <= 400)
		end
		for _, box in ipairs(group.boxes) do
			assert(#box == 6)
			for i, value in ipairs(box) do
				assert(type(value) == "number" and math.abs(value) <= 400 and (i < 3 or i > 5 or value > 0))
			end
		end
	end
	return grid
end

function Ground.read(kit, id, packed, unit)
	local raw = kit and kit:GetAttribute("LinkSurface_" .. id)
	if type(raw) ~= "string" then
		return nil
	end
	local ok, grid = pcall(decode, raw, packed, unit)
	if not ok then
		warn("[RealLinks] " .. id .. ": 地形と街の組が合わないので、平地を使う")
		return nil
	end
	return grid
end

local function interval(axis, v)
	for i = 1, #axis - 2 do
		if v < axis[i + 1] then
			return i
		end
	end
	-- 店の遠景だけは外側の面を延ばす
	return #axis - 1
end

-- OBJ と同じく北西から南東へ対角線を引く。足元と同じ三角形上で補間する。
function Ground.height(grid, x, z)
	if not grid then
		return 0
	end
	local i, j = interval(grid.x, x), interval(grid.z, z)
	local u = (x - grid.x[i]) / (grid.x[i + 1] - grid.x[i])
	local v = (z - grid.z[j]) / (grid.z[j + 1] - grid.z[j])
	local north, south = grid.rows[j], grid.rows[j + 1]
	if v >= u then
		return north[i] * (1 - v) + south[i] * (v - u) + south[i + 1] * u
	end
	return north[i] * (1 - u) + north[i + 1] * (u - v) + south[i + 1] * v
end

-- (x, z) の三角形の傾き（東へ・南へ 1 進むごとの上がり）
function Ground.slope(grid, x, z)
	if not grid then
		return 0, 0
	end
	local i, j = interval(grid.x, x), interval(grid.z, z)
	local w, d = grid.x[i + 1] - grid.x[i], grid.z[j + 1] - grid.z[j]
	local north, south = grid.rows[j], grid.rows[j + 1]
	if (z - grid.z[j]) / d >= (x - grid.x[i]) / w then
		return (south[i + 1] - south[i]) / w, (south[i] - north[i]) / d
	end
	return (north[i + 1] - north[i]) / w, (south[i + 1] - north[i + 1]) / d
end

-- 直線 from + along × t（0 <= t <= length）が、格子の線と対角線をまたぐ t を out に足す
function Ground.cuts(grid, from, along, length, out)
	if not grid then
		return
	end
	local stops = { 0, length }
	local function lines(axis, start, step)
		if math.abs(step) > 1e-6 then
			for i = 2, #axis - 1 do
				local t = (axis[i] - start) / step
				if t > 0 and t < length then
					table.insert(stops, t)
					table.insert(out, t)
				end
			end
		end
	end
	lines(grid.x, from.X, along.X)
	lines(grid.z, from.Z, along.Z)
	table.sort(stops)
	for i = 2, #stops do
		local t0, t1 = stops[i - 1], stops[i]
		if t1 - t0 > 1e-3 then
			local middle = from + along * ((t0 + t1) / 2)
			local cx, cz = interval(grid.x, middle.X), interval(grid.z, middle.Z)
			local function side(t)
				local p = from + along * t
				return (p.X - grid.x[cx]) / (grid.x[cx + 1] - grid.x[cx]) - (p.Z - grid.z[cz]) / (grid.z[cz + 1] - grid.z[cz])
			end
			local a, b = side(t0), side(t1)
			if a * b < 0 then
				table.insert(out, t0 + (t1 - t0) * a / (a - b))
			end
		end
	end
end

local function tile(parent, class, frame, size, color, material)
	local p = Instance.new(class)
	p.Name = "AreaLand"
	p.Anchored = true
	p.CanCollide = true
	p.CanQuery = true
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = frame
	p.Color, p.Material = color, material
	p:SetAttribute("TownCollide", "RealGround")
	p.Parent = parent
end

-- Town13 の tri と同じく最長辺に垂線を下ろす。厚みは面の下だけへ出す。
local function triangle(parent, a, b, c, color, material)
	local ab, ac, bc = b - a, c - a, c - b
	if ab.Magnitude >= math.max(ac.Magnitude, bc.Magnitude) then
		a, c = c, a
	elseif ac.Magnitude >= bc.Magnitude then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local back = bc.Unit
	local up = back:Cross(right).Unit
	local height = math.abs(ab:Dot(up))
	local down = right * (if right.Y > 0 then -2 else 2)
	tile(parent, "WedgePart", CFrame.fromMatrix((a + b) / 2 + down, right, up, back),
		V(4, height, math.abs(ab:Dot(back))), color, material)
	tile(parent, "WedgePart", CFrame.fromMatrix((a + c) / 2 + down, -right, up, -back),
		V(4, height, math.abs(ac:Dot(back))), color, material)
end

-- 入口の横断勾配を接続路の水平な断面へ戻す。中央でも分けて両方の象限と合わせる。
function Ground.landing(parent, center, across, outer, leftY, rightY, roadHalf, grass, asphalt)
	for _, sign in ipairs({ -1, 1 }) do
		local offset = sign * across
		local delta = if sign < 0 then leftY else rightY
		local rate = roadHalf / across.Magnitude
		local edge = offset + V(0, delta, 0)
		local a, b = center + edge * rate, outer + offset * rate
		triangle(parent, center, outer, a, asphalt, Enum.Material.Asphalt)
		triangle(parent, a, outer, b, asphalt, Enum.Material.Asphalt)
		triangle(parent, a, b, center + edge, grass, Enum.Material.Grass)
		triangle(parent, center + edge, b, outer + offset, grass, Enum.Material.Grass)
	end
end

-- 幅方向が水平な坂と平地は板1枚にまとめる。
function Ground.build(grid, frame, groupAt, color, material)
	for j = 1, #grid.z - 1 do
		local z0, z1 = grid.z[j], grid.z[j + 1]
		local north, south = grid.rows[j], grid.rows[j + 1]
		for i = 1, #grid.x - 1 do
			local x0, x1 = grid.x[i], grid.x[i + 1]
			local parent = groupAt(x0, z0, x1, z1)
			local a = frame * V(x0, north[i], z0)
			local b = frame * V(x0, south[i], z1)
			local c = frame * V(x1, south[i + 1], z1)
			local d = frame * V(x1, north[i + 1], z0)
			if (a.Y == d.Y and b.Y == c.Y) or (a.Y == b.Y and c.Y == d.Y) then
				local right, back = (d - a).Unit, (b - a).Unit
				local up = back:Cross(right).Unit
				local cf = CFrame.fromMatrix((a + c) / 2 - up * 2, right, up, back)
				tile(parent, "Part", cf, V((d - a).Magnitude, 4, (b - a).Magnitude), color, material)
			else
				triangle(parent, a, b, c, color, material)
				triangle(parent, a, c, d, color, material)
			end
		end
	end
end

-- 道路・白線・歩道・遠景は同じ象限で同じ回転を使い、重なりを保つ。
function Ground.incline(grid, x, z)
	local sx = Ground.height(grid, if x < 0 then -1 else 1, 0) * (if x < 0 then -1 else 1)
	local sz = Ground.height(grid, 0, if z < 0 then -1 else 1) * (if z < 0 then -1 else 1)
	local right, up = V(1, sx, 0).Unit, V(-sx, 1, -sz).Unit
	return CFrame.fromMatrix(Vector3.zero, right, up, right:Cross(up))
end

-- 道路を標高表の折れ目で切る。各板の上端を地形の少し上にそろえる。
function Ground.road(grid, p)
	local alongX = p.Size.X > p.Size.Z
	local axis = if alongX then grid.x else grid.z
	local center = p.CFrame.Position
	local across = if alongX then Vector3.zAxis else Vector3.xAxis
	-- 店から出口へ向かう道は2象限の境界。左右をそれぞれの勾配に合わせる。
	if grid.packed and math.abs(center:Dot(across)) < 0.01 then
		local half = across * (p.Size:Dot(across) / 2)
		p.Size -= half
		local other = p:Clone()
		other.CFrame += half / 2
		other.Parent = p.Parent
		Ground.road(grid, other)
		p.CFrame -= half / 2
		center = p.CFrame.Position
	end
	local mid = if alongX then center.X else center.Z
	local length = if alongX then p.Size.X else p.Size.Z
	local function at(t)
		local x = if alongX then t else center.X
		local z = if alongX then center.Z else t
		return V(x, Ground.height(grid, x, z) + center.Y, z)
	end
	-- 道の端の重なり分が別勾配の接続路の上に飛び出さないように切る。
	local start = math.max(axis[1], mid - length / 2)
	local finish = math.min(axis[#axis], mid + length / 2)
	local function segment(stop, piece)
		local a, b = at(start), at(stop)
		local delta = b - a
		local middle = (a + b) / 2
		local left, right = middle - across, middle + across
		local slope = (Ground.height(grid, right.X, right.Z) - Ground.height(grid, left.X, left.Z)) / 2
		local acrossSlope = across + V(0, slope, 0)
		local up = if alongX then acrossSlope:Cross(delta).Unit else delta:Cross(acrossSlope).Unit
		local east = if alongX then delta.Unit else up:Cross(delta).Unit
		local back = if alongX then east:Cross(up).Unit else delta.Unit
		piece.CFrame = CFrame.fromMatrix(middle, east, up, back)
		piece.Size = if alongX then V(delta.Magnitude, p.Size.Y, p.Size.Z) else V(p.Size.X, p.Size.Y, delta.Magnitude)
		if piece ~= p then
			piece.Parent = p.Parent
		end
		start = stop
	end
	for _, t in ipairs(axis) do
		if t > start + 0.1 and t < finish - 0.1 then
			segment(t, p:Clone())
		end
	end
	segment(finish, p)
end

function Ground.fit(grid, content)
	local bottoms = {}
	local streets = {}
	local parts = content:GetDescendants()
	local lowest, highest = 0, 0
	for _, row in ipairs(grid.rows) do
		lowest = math.min(lowest, table.unpack(row))
		highest = math.max(highest, table.unpack(row))
	end
	-- 建物ごとに当たりの箱の一番低い角に基礎を下ろす。見た目と全ての箱を一緒に動かす。
	for _, p in ipairs(parts) do
		local id = p:GetAttribute("TownId")
		if not grid.packed and p:IsA("Part") and p:GetAttribute("StreetSide") then
			-- 1列の住宅は同じ奥行き。屋根、戸、ひさしも同じ量だけ動かす。
			local q = p.CFrame.Position
			local z0, z1 = q.Z - p.Size.Z / 2, q.Z + p.Size.Z / 2
			local bottom = math.min(Ground.height(grid, q.X, z0), Ground.height(grid, q.X, z1))
			for _, z in ipairs(grid.z) do
				if z > z0 and z < z1 then
					bottom = math.min(bottom, Ground.height(grid, q.X, z))
				end
			end
			streets[q.Z] = bottom
		elseif id and p:IsA("BasePart") and p.CanCollide then
			for _, sx in ipairs({ -0.5, 0.5 }) do
				for _, sz in ipairs({ -0.5, 0.5 }) do
					local q = p.CFrame * V(p.Size.X * sx, 0, p.Size.Z * sz)
					bottoms[id] = math.min(bottoms[id] or math.huge, Ground.height(grid, q.X, q.Z))
				end
			end
		end
	end
	for _, p in ipairs(parts) do
		if not p:IsA("BasePart") then
			continue
		end
		local q = p.CFrame.Position
		local road = p.Name:sub(1, 5) == "Road_"
		if p.Name == "AreaWall" then
			-- 一枚の壁が谷をまたいでも下をくぐり抜けない。
			p.Size += V(0, highest - lowest, 0)
			p.CFrame += V(0, (lowest + highest) / 2, 0)
		elseif grid.packed and (p.Name == "Ring" or (road and p:IsA("MeshPart"))) then
			p.CFrame = Ground.incline(grid, q.X, q.Z) * p.CFrame
		elseif road then
			Ground.road(grid, p)
		else
			local y = bottoms[p:GetAttribute("TownId")] or streets[q.Z] or Ground.height(grid, q.X, q.Z)
			p.CFrame += V(0, y, 0)
		end
	end
end

return Ground
