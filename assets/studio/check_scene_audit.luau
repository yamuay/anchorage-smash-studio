--!nocheck
-- FIX-NATURAL-001: 街（1/13）とジムの「浮き・めりこみ・照明」を数える Studio 用スクリプト。
-- 実行場所: Roblox Studio の 1 人 Play 中（MCP の execute_luau・datamodel_type=Server。クライアントだけで作る物は Client でも流す）。
--   Play を止めると、このスクリプトが一時的に変えた CanQuery は元にもどる（最後にも元へもどす）。Rojo 管理外・ゲームでは使わない。
--
-- 調べ方（studs）:
--   単位: 「区分けのフォルダ」の直下の Model は 1 つの物、Part は 1 つずつ。区分けのフォルダは SmashWorld の子と、その中の Folder。
--   浮き: 物のまわりを TOUCH だけ広げた箱に、自分以外の部品が 1 つも入らず、かつ物の上から下へのレイ（真ん中と四すみ・自分は除く）が
--         当たった面が、どれも物の底より FLOAT 以上下にある物。看板・電線など、空中に置くつもりの物は AIR_NAMES で分けて、別に数える。
--         （壁にかけた物・柱の上の物は、さわっているので数えない）
--   めりこみ: 物の真ん中で上から下へレイ（自分は除く）を打ち、地面・床の高さを出す。物の上が地面より下＝「全部うまる」、
--         物の高さが SINK_MIN_H 以上なのに地面から上に SINK_LEFT しか出ていない＝「ほとんどうまる」。
--   照明: PointLight / SpotLight / SurfaceLight の数（ジム／街の地区ごと）、Shadows の数、強すぎる物、近くに重なる物。
--         光る部品（Material = Neon）の数も、場所ごとに数える（見た目の「照明の多さ」）。
-- 戻り値: 文字列（数と、名前・パス・位置・量の一覧）。

local FLOAT = 0.3 -- これより下に離れていたら浮き
local TOUCH = 0.15 -- まわりの箱をこれだけ広げて、さわっている物をさがす
local SINK_LEFT = 0.3 -- 地面から上にこれしか出ていない物は「ほとんどうまる」
local SINK_MIN_H = 1.0 -- 小さすぎる物（模様・線）は、めりこみで数えない
local LIGHT_BRIGHT = 2 -- Brightness がこれより大きい光は「強い」
local LIGHT_RANGE = 24 -- Range がこれより大きい光は「広い」
local LIGHT_NEAR = 3 -- これより近い 2 つの光は「重なる」
local LIST_MAX = 60 -- 一覧の最大の行数（種類ごと）

-- 地面・道・当たりだけの部品など、浮き・めりこみで調べない区分け（名前）
local SKIP_FOLDERS = {
	Ground = true, Roads = true, Colliders = true, Barriers = true, Scenery = true, Waves = true,
	Floors = true, Walls = true, Ceilings = true, Partitions = true, Facade = true, NightLights = true,
}
-- 空中に置くつもりの物（名前の一部）。浮きの一覧とは別に数える
local AIR_NAMES = {
	"Sign", "Board", "Label", "Wire", "Cable", "Cloud", "Bird", "Balloon", "Kite", "Flag", "Banner",
	"Lantern", "Globe", "Rail", "Spot", "LightSource", "Clock", "Timer", "Fan", "Monitor", "Exit",
	"Band", "Soffit", "Ceiling", "Map_", "Photo_", "Gate", "Sun", "Moon", "Star", "Firework", "Plane", "Heli",
}

local Workspace = game:GetService("Workspace")
local world = Workspace:FindFirstChild("SmashWorld")
assert(world, "Workspace.SmashWorld が無い（1 人 Play の中で流す）")

local function isAir(name)
	for _, k in ipairs(AIR_NAMES) do
		if string.find(name, k, 1, true) then
			return true
		end
	end
	return false
end

-- 調べる間だけ、全部の部品をレイと箱で見えるようにする（最後にもどす）
local restoreQuery = {}
for _, d in ipairs(world:GetDescendants()) do
	if d:IsA("BasePart") and not d.CanQuery then
		restoreQuery[d] = true
		d.CanQuery = true
	end
end

local chars = {}
for _, p in ipairs(game:GetService("Players"):GetPlayers()) do
	if p.Character then
		table.insert(chars, p.Character)
	end
end

-- 単位を集める
local units = {} -- { inst, path, folder }
local function collect(container, folderName, depth)
	for _, c in ipairs(container:GetChildren()) do
		if c:IsA("Folder") and depth < 4 then
			if not SKIP_FOLDERS[c.Name] then
				collect(c, c.Name, depth + 1)
			end
		elseif c:IsA("Model") then
			-- 中が Folder の Model（区分けの Model: GymShell・FukuokaTown）はさらに下へ
			local hasFolder = c:FindFirstChildWhichIsA("Folder") ~= nil
			if hasFolder and depth < 4 then
				collect(c, c.Name, depth + 1)
			else
				table.insert(units, { inst = c, folder = folderName })
			end
		elseif c:IsA("BasePart") then
			table.insert(units, { inst = c, folder = folderName })
		end
	end
end
collect(world, "SmashWorld", 0)

local function visibleParts(inst)
	local list = {}
	if inst:IsA("BasePart") then
		if inst.Transparency < 1 then
			table.insert(list, inst)
		end
	else
		for _, d in ipairs(inst:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 1 then
				table.insert(list, d)
			end
		end
	end
	return list
end

local function bbox(inst)
	if inst:IsA("BasePart") then
		return inst.CFrame, inst.Size
	end
	return inst:GetBoundingBox()
end

-- 世界の向きの箱（AABB）にする
local function aabb(cf, size)
	local s = size / 2
	local rx, ry, rz = cf.RightVector, cf.UpVector, cf.LookVector
	local ex = math.abs(rx.X) * s.X + math.abs(ry.X) * s.Y + math.abs(rz.X) * s.Z
	local ey = math.abs(rx.Y) * s.X + math.abs(ry.Y) * s.Y + math.abs(rz.Y) * s.Z
	local ez = math.abs(rx.Z) * s.X + math.abs(ry.Z) * s.Y + math.abs(rz.Z) * s.Z
	local p = cf.Position
	return p - Vector3.new(ex, ey, ez), p + Vector3.new(ex, ey, ez)
end

local floating, airFloating, buried, mostlyBuried = {}, {}, {}, {}
local checked = 0

for i, u in ipairs(units) do
	local inst = u.inst
	local vis = visibleParts(inst)
	if #vis > 0 then
		checked += 1
		local cf, size = bbox(inst)
		local lo, hi = aabb(cf, size)
		local ex = { inst }
		for _, c in ipairs(chars) do
			table.insert(ex, c)
		end
		-- さわっている物（実際の形で調べる: まわりを少し広げた箱の Part を一時的に作る）
		local probe = Instance.new("Part")
		probe.Anchored = true
		probe.CanCollide = false
		probe.Transparency = 1
		probe.Size = (hi - lo) + Vector3.new(TOUCH * 2, TOUCH * 2, TOUCH * 2)
		probe.CFrame = CFrame.new((lo + hi) / 2)
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Exclude
		op.FilterDescendantsInstances = ex
		op.MaxParts = 1
		probe.Parent = Workspace
		local touching = #Workspace:GetPartsInPart(probe, op) > 0
		probe:Destroy()

		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = ex
		local inset = 0.25
		local pts = {
			Vector3.new((lo.X + hi.X) / 2, 0, (lo.Z + hi.Z) / 2),
			Vector3.new(lo.X + (hi.X - lo.X) * inset, 0, lo.Z + (hi.Z - lo.Z) * inset),
			Vector3.new(hi.X - (hi.X - lo.X) * inset, 0, lo.Z + (hi.Z - lo.Z) * inset),
			Vector3.new(lo.X + (hi.X - lo.X) * inset, 0, hi.Z - (hi.Z - lo.Z) * inset),
			Vector3.new(hi.X - (hi.X - lo.X) * inset, 0, hi.Z - (hi.Z - lo.Z) * inset),
		}
		local minGap = math.huge
		local hitName = "(なし)"
		for _, p in ipairs(pts) do
			-- 物の上の高さから下へ打つ（自分は除く）。底から打つと、少し地面にうめた物でレイが地面の中から出て、下の別の面に当たり「浮き」とまちがえる
			local r = Workspace:Raycast(Vector3.new(p.X, hi.Y + 0.01, p.Z), Vector3.new(0, -(hi.Y - lo.Y) - 60, 0), rp)
			if r then
				local g = lo.Y - r.Position.Y
				if g < minGap then
					minGap = g
					hitName = r.Instance.Name
				end
			end
		end
		local path = inst:GetFullName():gsub("^Workspace%.SmashWorld%.", "")
		local where = (lo + hi) / 2
		if not touching and minGap > FLOAT then
			local row = { path = path, pos = where, gap = minGap, below = hitName, h = hi.Y - lo.Y }
			if isAir(inst.Name) then
				table.insert(airFloating, row)
			else
				table.insert(floating, row)
			end
		end
		-- めりこみ: 真ん中で上から下へ
		local h = hi.Y - lo.Y
		if h >= SINK_MIN_H then
			local top = Workspace:Raycast(Vector3.new(where.X, hi.Y + 40, where.Z), Vector3.new(0, -120, 0), rp)
			if top then
				local surf = top.Position.Y
				-- 上に別の物（屋根・天井）がかぶっているときは数えない: 当たった面が物の下半分より下のときだけ地面とみなす
				if surf < hi.Y + 40 - 0.01 then
					local left = hi.Y - surf
					if surf > lo.Y + 0.05 and top.Instance and (string.find(top.Instance:GetFullName(), "Ground", 1, true) or string.find(top.Instance.Name, "Land", 1, true) or string.find(top.Instance.Name, "Floor", 1, true) or top.Instance:IsA("Terrain")) then
						if left < 0 then
							table.insert(buried, { path = path, pos = where, left = left, h = h, ground = top.Instance.Name })
						elseif left < SINK_LEFT then
							table.insert(mostlyBuried, { path = path, pos = where, left = left, h = h, ground = top.Instance.Name })
						end
					end
				end
			end
		end
	end
	if i % 200 == 0 then
		task.wait()
	end
end

-- 照明
local gym = world:FindFirstChild("GymShell")
local gymLo, gymHi
if gym then
	local cf, size = gym:GetBoundingBox()
	gymLo, gymHi = aabb(cf, size)
end
local function areaOf(pos, inst)
	if gymLo and pos.X >= gymLo.X and pos.X <= gymHi.X and pos.Z >= gymLo.Z and pos.Z <= gymHi.Z and pos.Y <= gymHi.Y + 2 then
		return "ジム"
	end
	-- 街は SmashWorld.FukuokaTown の直下の区分けの名前
	local a = inst
	while a and a.Parent and a.Parent.Name ~= "FukuokaTown" and a.Parent ~= world do
		a = a.Parent
	end
	return a and a.Name or "?"
end

local lights, neonByArea, lightByArea = {}, {}, {}
local shadows, strong, wide = 0, {}, {}
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("Light") then
		local holder = d.Parent
		local pos = holder and holder:IsA("BasePart") and holder.Position
			or (holder and holder:IsA("Attachment") and holder.WorldPosition)
			or Vector3.zero
		local area = areaOf(pos, d)
		lightByArea[area] = (lightByArea[area] or 0) + 1
		local row = { path = d:GetFullName():gsub("^Workspace%.SmashWorld%.", ""), cls = d.ClassName, pos = pos,
			b = d.Brightness, r = d.Range, sh = d.Shadows, en = d.Enabled }
		table.insert(lights, row)
		if d.Shadows then
			shadows += 1
		end
		if d.Brightness > LIGHT_BRIGHT then
			table.insert(strong, row)
		end
		if d.Range > LIGHT_RANGE then
			table.insert(wide, row)
		end
	elseif d:IsA("BasePart") and d.Material == Enum.Material.Neon and d.Transparency < 1 then
		local area = areaOf(d.Position, d)
		neonByArea[area] = (neonByArea[area] or 0) + 1
	end
end
local near = {}
for a = 1, #lights do
	for b = a + 1, #lights do
		if (lights[a].pos - lights[b].pos).Magnitude < LIGHT_NEAR then
			table.insert(near, lights[a].path .. " ↔ " .. lights[b].path)
		end
	end
end

for d in pairs(restoreQuery) do
	if d.Parent then
		d.CanQuery = false
	end
end

-- 出力
local out = {}
local function v3(p)
	return ("(%.1f, %.1f, %.1f)"):format(p.X, p.Y, p.Z)
end
local function section(title, rows, fmt)
	table.sort(rows, function(a, b)
		return a.path < b.path
	end)
	table.insert(out, ("== %s: %d"):format(title, #rows))
	for k, r in ipairs(rows) do
		if k > LIST_MAX then
			table.insert(out, ("  …ほか %d"):format(#rows - LIST_MAX))
			break
		end
		table.insert(out, "  " .. fmt(r))
	end
end
table.insert(out, ("調べた物: %d（区分けの単位: %d）"):format(checked, #units))
section("浮き（空中に置くつもりの物を除く）", floating, function(r)
	return ("%s  位置 %s  下まで %.2f（%s）  高さ %.2f"):format(r.path, v3(r.pos), r.gap, r.below, r.h)
end)
section("浮き（看板・照明・電線など空中のつもりの物）", airFloating, function(r)
	return ("%s  位置 %s  下まで %.2f"):format(r.path, v3(r.pos), r.gap)
end)
section("全部うまる", buried, function(r)
	return ("%s  位置 %s  地面の上に %.2f（高さ %.2f・%s）"):format(r.path, v3(r.pos), r.left, r.h, r.ground)
end)
section("ほとんどうまる", mostlyBuried, function(r)
	return ("%s  位置 %s  地面の上に %.2f（高さ %.2f・%s）"):format(r.path, v3(r.pos), r.left, r.h, r.ground)
end)
table.insert(out, ("== 光源: %d（影つき %d）"):format(#lights, shadows))
for area, n in pairs(lightByArea) do
	table.insert(out, ("  %s: %d"):format(area, n))
end
for _, r in ipairs(lights) do
	table.insert(out, ("  - %s %s 位置 %s 明るさ %.2f 範囲 %.1f 影 %s 点灯 %s"):format(r.cls, r.path, v3(r.pos), r.b, r.r, tostring(r.sh), tostring(r.en)))
end
table.insert(out, ("== 強い光（明るさ > %g）: %d / 広い光（範囲 > %g）: %d / 近くに重なる光: %d"):format(LIGHT_BRIGHT, #strong, LIGHT_RANGE, #wide, #near))
for _, s in ipairs(near) do
	table.insert(out, "  " .. s)
end
local neonTotal = 0
for _, n in pairs(neonByArea) do
	neonTotal += n
end
table.insert(out, ("== 光る部品（Neon）: %d"):format(neonTotal))
for area, n in pairs(neonByArea) do
	table.insert(out, ("  %s: %d"):format(area, n))
end
return table.concat(out, "\n")
