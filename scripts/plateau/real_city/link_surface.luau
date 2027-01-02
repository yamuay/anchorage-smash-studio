-- EXPAND-AREAS-003: link_ground.py の OBJ を写しに入れる前に軽くする。
-- 座標は m、原点は各地区の中心、北が -Z。高さは共通の頂点だけに持つ。
local fs = require("@lune/fs")

local function readGrid(path)
	local grid = {}
	local vertices, faces = 0, 0
	for line in fs.readFile(path):gmatch("[^\r\n]+") do
		if line:sub(1, 2) == "v " then
			local _, x, y, z = table.unpack(line:split(" "))
			x, y, z = tonumber(x), tonumber(y), tonumber(z)
			assert(x and z and y and math.abs(x) <= 250 and math.abs(z) <= 250 and math.abs(y) < 300, path)
			assert(x % 10 == 0 and z % 10 == 0, path)
			grid[z] = grid[z] or {}
			assert(not grid[z][x], path)
			grid[z][x] = y
			vertices += 1
		elseif line:sub(1, 2) == "f " then
			faces += 1
		end
	end
	assert(vertices == 51 * 51 and faces == 5000, path .. ": 欠測を補ってから組み立てる")
	return grid
end

-- 店の周囲は車道・歩道・白線が各々4枚の既存メッシュ。軸上に段差ができないよう
-- 東西南北の傾きを全頂点から最小二乗で求める。4面で同じ中心と辺を共有する。
local function storeSurface(grid)
	local slopes = { 0, 0, 0, 0 }
	for _ = 1, 12 do
		for i = 1, 4 do
			local sum, squares = 0, 0
			for z, row in pairs(grid) do
				for x, y in pairs(row) do
					local ix = if x < 0 then 1 else 2
					local iz = if z < 0 then 3 else 4
					if i == ix then
						sum += x * (y - z * slopes[iz])
						squares += x * x
					elseif i == iz then
						sum += z * (y - x * slopes[ix])
						squares += z * z
					end
				end
			end
			slopes[i] = math.clamp(sum / squares, -0.08, 0.08)
		end
	end
	local axis = { -250, 0, 250 }
	local rows = {}
	for i, z in ipairs(axis) do
		rows[i] = {}
		for j, x in ipairs(axis) do
			rows[i][j] = x * slopes[if x < 0 then 1 else 2] + z * slopes[if z < 0 then 3 else 4]
		end
	end
	return { x = axis, z = axis, rows = rows, packed = true }
end

-- 中央の住宅地は道路に沿って造成。広場と交差点を水平にし、外側は標高を残す。
-- 接続路の口の左右20 mをそろえ、歩道まで同じ高さでつなぐ。
local function townSurface(grid)
	local xs = { -250, -170, -110, -20, 20, 110, 170, 250 }
	local zs = { -250, -170, -110, -35, -20, 0, 20, 50, 80, 110, 170, 250 }
	local rows = {}
	local function sample(x, z)
		local values = {}
		for dx = -10, 10, 10 do
			for dz = -10, 10, 10 do
				local row = grid[z + dz]
				if row and row[x + dx] then
					table.insert(values, row[x + dx])
				end
			end
		end
		table.sort(values)
		return values[math.ceil(#values / 2)]
	end
	for i, z in ipairs(zs) do
		local row = {}
		for j, x in ipairs(xs) do
			local sx = if math.abs(x) <= 20 then 0 else x
			local sz = if math.abs(z) <= 20 then 0 else math.round(z / 10) * 10
			if math.abs(x) <= 110 and math.abs(z) <= 110 then
				sx = 0
				sz = if z <= -35 then -60 else sz
			end
			row[j] = if sx == 0 and sz == 0 then 0 else sample(sx, sz)
			if math.abs(x) <= 110 and z >= -110 and z <= -35 then
				-- 広場から交差点までの15mで登れる高さにそろえる。
				row[j] = math.clamp(row[j], -2.7, 2.7)
			end
		end
		rows[i] = row
	end
	-- 中心から外へ、隣り合う頂点の差を制限する。急な斜面も徒歩で通れるようにする。
	local function grade(values, axis, middle)
		for _, step in ipairs({ -1, 1 }) do
			local edge = if step < 0 then 1 else #axis
			for i = middle + step, edge, step do
				local prev = i - step
				local limit = if math.abs(axis[i]) <= 20 then 0 else 0.18 * math.abs(axis[i] - axis[prev])
				values[i] = math.clamp(values[i], values[prev] - limit, values[prev] + limit)
			end
		end
	end
	for j in ipairs(xs) do
		local col = {}
		for i, row in ipairs(rows) do
			col[i] = row[j]
		end
		grade(col, zs, table.find(zs, 0))
		for i, row in ipairs(rows) do
			row[j] = col[i]
		end
	end
	for _, row in ipairs(rows) do
		grade(row, xs, table.find(xs, -20))
	end
	return { x = xs, z = zs, rows = rows, packed = false }
end

return function(path, packed)
	local grid = readGrid(path)
	return if packed then storeSurface(grid) else townSurface(grid)
end
