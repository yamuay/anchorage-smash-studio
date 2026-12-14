--!nocheck
-- TOWN-SIZE-001: 街の物の大きさを一覧にする Studio 用スクリプト（測るだけ・何も変えない）。
-- 実行場所: Roblox Studio の 1 人 Play 中（MCP の execute_luau）。datamodel_type=Server で街の建物・名所・屋台など、
--   datamodel_type=Client で走る乗り物（クライアントが作る物）も入る。ゲームでは使わない（Rojo 管理外）。
-- 測り方: Workspace の見えている部品（Transparency < 0.95・プレイヤーの体はのぞく）を、名前（うしろの番号を取った名前）で組にし、
--   組ごとに 数・大きさ（X × Y × Z studs・中央値）・高さの最大・m（1 stud = 0.28 m）・入れ物の場所（最初の 1 つ）を出す。
--   1 つの物が多くの部品でできているとき（コードの箱の家など）は、部品ではなく入れ物（Model）でも組にする（MODEL 行）。
-- 戻り値: タブ区切りの文字列（1 行目が見出し）
local M_PER_STUD = 0.28
local MIN_SIZE = _G.SIZE_AUDIT_MIN or 1 -- これより小さい部品（一番長い辺・studs）は数えない

local Players = game:GetService("Players")

local bodies = {}
for _, p in ipairs(Players:GetPlayers()) do
	if p.Character then
		bodies[p.Character] = true
	end
end

local function inBody(d)
	local a = d
	while a and a ~= workspace do
		if bodies[a] then
			return true
		end
		a = a.Parent
	end
	return false
end

local function key(name)
	local k = string.gsub(name, "_%d+$", "")
	k = string.gsub(k, "%d+$", "")
	return k
end

local function where(d)
	local names = {}
	local a = d.Parent
	while a and a ~= workspace and #names < 4 do
		table.insert(names, 1, a.Name)
		a = a.Parent
	end
	return table.concat(names, "/")
end

local parts = {}
local models = {}
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("BasePart") and d.Transparency < 0.95 and not inBody(d) then
		local s = d.Size -- 2048 をこえる入れ物（TownScaleMesh）も、Size は 2048 までで止めてある（目安として読む）
		if math.max(s.X, s.Y, s.Z) >= MIN_SIZE then
			local kind = if d:IsA("MeshPart") then "MESH" else "PART"
			local k = kind .. "\t" .. key(d.Name)
			local g = parts[k]
			if not g then
				g = { xs = {}, ys = {}, zs = {}, at = where(d), top = 0 }
				parts[k] = g
			end
			table.insert(g.xs, s.X)
			table.insert(g.ys, s.Y)
			table.insert(g.zs, s.Z)
			g.top = math.max(g.top, s.Y)
		end
		local m = d.Parent
		if m and m:IsA("Model") and m ~= workspace then
			models[m] = true
		end
	end
end

for m in pairs(models) do
	local ok, cf, size = pcall(function()
		local c, s = m:GetBoundingBox()
		return c, s
	end)
	if ok and size and #m:GetChildren() >= 2 then
		local k = "MODEL\t" .. key(m.Name)
		local g = parts[k]
		if not g then
			g = { xs = {}, ys = {}, zs = {}, at = where(m), top = 0 }
			parts[k] = g
		end
		table.insert(g.xs, size.X)
		table.insert(g.ys, size.Y)
		table.insert(g.zs, size.Z)
		g.top = math.max(g.top, size.Y)
	end
end

local function median(t)
	table.sort(t)
	return t[math.max(1, math.ceil(#t / 2))]
end

local keys = {}
for k in pairs(parts) do
	table.insert(keys, k)
end
table.sort(keys)
local out = { "kind\tname\tcount\tx\ty\tz\ty_max\th_m\tlong_m\twhere" }
for _, k in ipairs(keys) do
	local g = parts[k]
	local x, y, z = median(g.xs), median(g.ys), median(g.zs)
	table.insert(
		out,
		string.format(
			"%s\t%d\t%.1f\t%.1f\t%.1f\t%.1f\t%.1f\t%.1f\t%s",
			k,
			#g.xs,
			x,
			y,
			z,
			g.top,
			y * M_PER_STUD,
			math.max(x, z) * M_PER_STUD,
			g.at
		)
	)
end
return table.concat(out, "\n")
