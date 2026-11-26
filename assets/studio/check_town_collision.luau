--!nocheck
-- TOWN-005: 福岡の街の「見た目」と「当たり」のずれを、レイで測って数字にする Studio 用スクリプト（docs/proposals/QUALITY_PASS_2026-11-25.md 5 章）。
-- 実行場所: Roblox Studio の Edit モード（MCP の execute_luau・datamodel_type=Edit）。ゲーム実行時には使わない（Rojo 管理外）。
--
-- 前提: 街を一時的に組み立ててあること（Workspace.TmpSmashWorld.FukuokaTown。サーバーのモジュールを複製して FukuokaTown.build を呼ぶ）。
--   見た目のメッシュ（FukuokaTown.Visual の *_Main_*）は、CollisionFidelity が Default（大まかな形）なのでレイが細かい形に当たらない。
--   先に PreciseConvexDecomposition に変えておく（大きいメッシュは 1 つずつ・数十秒かかることがある）。変えていないメッシュは数えずに名前を返す。
--   → **一時的に組み立てた街でだけ使う**（ReplicatedStorage.Assets の元のメッシュは変えない）。
--   TOWN-009: くり返し部品（Visual.Props の中の MeshPart）も同じく PreciseConvexDecomposition に変えてから測る（変えていない物は数えずに数を返す）。
--
-- 測り方（街の座標・studs）:
--   上から: STEP きざみの格子で、上から下へレイを 2 回（見た目だけ／当たりだけ）。高さの差が TOL をこえたら「高さのずれ」。
--           見た目だけに当たる＝「すりぬける屋根・木」、当たりだけに当たる＝「見えない床・箱」。
--   横から: 当たりの床が地面の高さ（-0.5〜1.5）の点から、目の高さ（床 + 3）で 4 方向に REACH だけレイ。
--           見た目のほうが TOL より手前＝「見た目の壁に入りこめる」、当たりのほうが TOL より手前＝「見えない壁」。
-- 戻り値: 地区ごとの表（文字列）。PASS／FAIL の線は決めていない（最初の計測を見て、オーナーに案を出す）。

local STEP = 2 -- 上からの格子（studs）
local SIDE_STEP = 4 -- 横からの格子
local TOL = 1.5 -- ずれと数える差
local REACH = 6 -- 横のレイの長さ
local EYE = 3 -- 床からの目の高さ
local EYE_LOW = 1 -- TOWN-009（Codex の指摘・PR #75）: 低い物（ベンチ・ガードレール・自転車）を見るための、床から 1 stud の横のレイ

local Workspace = game:GetService("Workspace")

local world = Workspace:FindFirstChild("TmpSmashWorld")
assert(world, "Workspace.TmpSmashWorld が無い（街を一時的に組み立ててから実行する）")
local town = world:FindFirstChild("FukuokaTown")
assert(town, "FukuokaTown が無い")
local visual = town:FindFirstChild("Visual")
assert(visual, "FukuokaTown.Visual が無い（Config.FUKUOKA_TOWN.USE_MESHES と Assets.FukuokaTown を確かめる）")

-- 当たり: 街の中の CanCollide の部品（街の外周の見えない壁・水は除く）。TOWN-009: Visual の中のぶつかる部品（くり返し部品の
-- Config.FUKUOKA_TOWN.PROPS.SOLID: 自販機・バス停・木の幹）も入れる。見た目の CanQuery を変える「前」に決める（PR #76 の Codex の指摘）
local colliders = {}
for _, child in ipairs(town:GetChildren()) do
	if child.Name ~= "Barriers" then
		for _, d in ipairs(child:GetDescendants()) do
			if d:IsA("BasePart") and d.CanCollide and d.CanQuery and d.Name ~= "Seabed" then
				table.insert(colliders, d)
			end
		end
	end
end

-- 見た目: Visual の本体のメッシュ（ガラスの重ね板 *_Glass_* は除く）。形に当たるものだけ（ぶつかる部品は、見た目と当たりの両方に入る＝ずれにならない）
local visuals, skipped, restore = {}, {}, {}
for _, d in ipairs(visual:GetDescendants()) do
	if d:IsA("MeshPart") and not string.find(d.Name, "_Glass_") then
		if d.CollisionFidelity == Enum.CollisionFidelity.PreciseConvexDecomposition then
			table.insert(visuals, d)
			restore[d] = d.CanQuery
			d.CanQuery = true
		else
			table.insert(skipped, d.Name)
		end
	end
end

local function params(list)
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Include
	p.FilterDescendantsInstances = list
	p.IgnoreWater = true
	return p
end
local pv, pc = params(visuals), params(colliders)

-- 街の座標 ⇔ Roblox（FukuokaTown.build が Workspace に入れた範囲から基準点を出す。LAND は x -170〜190・海側の壁は z = -12）
local minX, maxX = Workspace:GetAttribute("TownMinX"), Workspace:GetAttribute("TownMaxX")
local maxZ = Workspace:GetAttribute("TownMaxZ")
assert(minX and maxX and maxZ, "Workspace の属性 TownMinX／TownMaxX／TownMaxZ が無い")
local ox = (minX + maxX) / 2 - 10
local oz = maxZ - 12
local function w(x, y, z)
	return Vector3.new(ox + x, y, oz - z)
end

-- 地区（TownDistricts と同じ大きな四角。ふちの帯は広場に入れる）
local function district(x, z)
	if x < -62 and z >= 30 then
		return "博多"
	elseif x >= -50 and x <= 62 and z >= 44 and z <= 140 then
		return "天神"
	elseif x > 62 and z <= 140 then
		return "大濠・百道"
	elseif x >= -50 and z > 140 then
		return "太宰府・宝満山"
	end
	return "広場・川・道"
end

local stats = {}
local function S(name)
	local s = stats[name]
	if not s then
		s = { top = 0, height = 0, visualOnly = 0, colliderOnly = 0, side = 0, enter = 0, unseen = 0, enterLow = 0, unseenLow = 0, worst = {} }
		stats[name] = s
	end
	return s
end

local DOWN = Vector3.new(0, -260, 0)
local n = 0
for x = -168, 188, STEP do
	for z = 2, 248, STEP do
		local from = w(x, 200, z)
		local hv = Workspace:Raycast(from, DOWN, pv)
		local hc = Workspace:Raycast(from, DOWN, pc)
		local s = S(district(x, z))
		s.top += 1
		if hv and hc then
			local diff = math.abs(hv.Position.Y - hc.Position.Y)
			if diff > TOL then
				s.height += 1
				if #s.worst < 3 or diff > s.worst[#s.worst].diff then
					table.insert(s.worst, { diff = diff, x = x, z = z, v = hv.Position.Y, c = hc.Position.Y, part = hc.Instance.Name })
					table.sort(s.worst, function(a, b)
						return a.diff > b.diff
					end)
					s.worst[4] = nil
				end
			end
		elseif hv and not hc then
			if hv.Position.Y > TOL then -- 水の上の地面（低い所）は数えない
				s.visualOnly += 1
			end
		elseif hc and not hv then
			if hc.Position.Y > TOL then
				s.colliderOnly += 1
			end
		end
		n += 1
		if n % 3000 == 0 then
			task.wait()
		end
	end
end

local DIRS = { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }
for x = -168, 188, SIDE_STEP do
	for z = 2, 248, SIDE_STEP do
		local from = w(x, 200, z)
		local hc = Workspace:Raycast(from, DOWN, pc)
		if hc and hc.Position.Y > -0.5 and hc.Position.Y < 1.5 then
			local eye = Vector3.new(from.X, hc.Position.Y + EYE, from.Z)
			local s = S(district(x, z))
			local low = Vector3.new(from.X, hc.Position.Y + EYE_LOW, from.Z)
			for _, dir in ipairs(DIRS) do
				-- 低い所（床から EYE_LOW）
				local lv = Workspace:Raycast(low, dir * REACH, pv)
				local lc = Workspace:Raycast(low, dir * REACH, pc)
				local ldv = lv and (lv.Position - low).Magnitude or REACH
				local ldc = lc and (lc.Position - low).Magnitude or REACH
				if ldc - ldv > TOL then
					s.enterLow += 1
				elseif ldv - ldc > TOL then
					s.unseenLow += 1
				end
				local rv = Workspace:Raycast(eye, dir * REACH, pv)
				local rc = Workspace:Raycast(eye, dir * REACH, pc)
				local dv = rv and (rv.Position - eye).Magnitude or REACH
				local dc = rc and (rc.Position - eye).Magnitude or REACH
				s.side += 1
				if dc - dv > TOL then
					s.enter += 1 -- 見た目の壁のほうが手前＝見た目の中へ入りこめる
				elseif dv - dc > TOL then
					s.unseen += 1 -- 当たりのほうが手前＝見えない壁
				end
			end
		end
		n += 1
		if n % 3000 == 0 then
			task.wait()
		end
	end
end

for part, q in pairs(restore) do
	part.CanQuery = q
end

local function pct(a, b)
	return b > 0 and string.format("%.1f%%", a / b * 100) or "-"
end
local out = {
	("見た目のメッシュ %d 個・当たりの部品 %d 個・格子 %d studs（横 %d）・差 %.1f studs 超をずれと数える"):format(#visuals, #colliders, STEP, SIDE_STEP, TOL),
	"地区 | 上からの点 | 高さのずれ | 見た目だけ（すりぬける） | 当たりだけ（見えない） | 横のレイ | 見た目に入りこめる | 見えない壁 | 低い所で入りこめる | 低い所の見えない壁",
}
local order = { "広場・川・道", "天神", "博多", "大濠・百道", "太宰府・宝満山" }
local total = { top = 0, height = 0, visualOnly = 0, colliderOnly = 0, side = 0, enter = 0, unseen = 0, enterLow = 0, unseenLow = 0 }
for _, name in ipairs(order) do
	local s = stats[name]
	if s then
		table.insert(out, ("%s | %d | %d (%s) | %d (%s) | %d (%s) | %d | %d (%s) | %d (%s) | %d (%s) | %d (%s)"):format(name, s.top, s.height, pct(s.height, s.top), s.visualOnly, pct(s.visualOnly, s.top), s.colliderOnly, pct(s.colliderOnly, s.top), s.side, s.enter, pct(s.enter, s.side), s.unseen, pct(s.unseen, s.side), s.enterLow, pct(s.enterLow, s.side), s.unseenLow, pct(s.unseenLow, s.side)))
		for k in pairs(total) do
			total[k] += s[k]
		end
	end
end
table.insert(out, ("合計 | %d | %d (%s) | %d (%s) | %d (%s) | %d | %d (%s) | %d (%s) | %d (%s) | %d (%s)"):format(total.top, total.height, pct(total.height, total.top), total.visualOnly, pct(total.visualOnly, total.top), total.colliderOnly, pct(total.colliderOnly, total.top), total.side, total.enter, pct(total.enter, total.side), total.unseen, pct(total.unseen, total.side), total.enterLow, pct(total.enterLow, total.side), total.unseenLow, pct(total.unseenLow, total.side)))
for _, name in ipairs(order) do
	local s = stats[name]
	if s then
		for _, wst in ipairs(s.worst) do
			table.insert(out, ("  %s の大きいずれ: 街の座標 (%d, %d) 見た目 %.1f・当たり %.1f（%s）"):format(name, wst.x, wst.z, wst.v, wst.c, wst.part))
		end
	end
end
table.insert(out, ("数えていないメッシュ（PreciseConvexDecomposition でない）: %d 個"):format(#skipped))
if #skipped > 0 then
	table.insert(out, "  名前: " .. table.concat(skipped, ", "))
end
return table.concat(out, "\n")
