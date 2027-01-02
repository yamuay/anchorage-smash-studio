-- TOWN-015: 街のモンコン（StreetReady）を着けているときだけ、パンチ・キックで街の乗り物と建物を吹っ飛ばせる（サーバー権威）。
-- オーナー 2026-11-30「戦闘モードだったら、パンチ、キックで町の乗り物や建物を吹っ飛ばせるように。乗り物は 1 発、建物は 10 発。
-- ダメージ受けてるときは点滅。吹っ飛んだものは消えて 5 分後に復活」。
--
-- 技の受け付け・冷却・当たりの時（WINDUP）は SmashCombatService のまま（onSwing で知らせてもらう）。人へのダメージ（凍結値）には触らない。
-- 建物（src/shared/TownSmashLayout.json。Blender の build_fukuoka_town.py が書き、scripts/gen-town-smash.py が確かめる）:
--   オーナー 14:14 JST「神社仏閣以外はパンチ・キックで吹っ飛ばせるように」→ 神社・お寺・山・橋・高架・アーケード・舁き山のほかは、ぜんぶ 1 けんずつ。
--   サーバーが当たりを決める（技を出した子の位置と向き・建物の足もとの四角）。1 回の技で 1 けんだけ。HITS 回で吹っ飛ぶ
--   （見た目のメッシュ Brk_<id>・夜の窓 Night_Brk_<id>・四角の中の Luau の当たりの箱と看板を消す）。RESET 秒たたかれなければ、もとにもどる。
-- 乗り物（クライアントだけで動いている・TOWN-011）: 車は人の前で止まるので、画面ごとに位置がちがう。そこで
--   ① サーバーが技を受け付けて当たりの時になったら、その子に "townSwing"（番号つき）を送る
--   ② その子の画面が、目の前の乗り物を 1 台さがして TownSmash（番号・種類・道の番号・何台目・位置）を返す
--   ③ サーバーが確かめる: 番号が最後の技のもので、まだ使っていない・CLAIM_WINDOW 秒以内・道すじの上（電車と飛行機はサーバーの時計で位置を出す）・
--      技を出した子から REACH の中・まだ消えていない。通ったら、その乗り物を消す（全員の画面で）
--   クライアントは「どれに当たったと思うか」を言うだけ。消すかどうか・いつもどるかはサーバーが決める。連打は技の冷却（COOLDOWN）と、1 回の技に 1 回だけで止まる。
-- 状態: ReplicatedStorage.TownSmashState の属性（"b_<id>" / "v_<乗り物の key>" = もどる時刻（GetServerTimeNow））。あとから入った子にも同じに見える。
-- 演出: CombatEvent "townHit"（建物の点滅と、あと何回）・"townDown"（吹っ飛ぶ動き）。どの子がたたいたかは送らない。
-- こわれない物: 神社・お寺・山・橋・高架・舁き山・ジム・人（TOWN-SMASH-ALL-003 から、アーケードの商店街・名所の建物・モールはこわれる。②''）。
-- TOWN-023（新しい街・Town13Layout.ENABLED = true のときだけ）: 一覧は Town13SmashLayout.json（scripts/gen-town13-smash.py）、
--   Luau だけの建物（Town13Play.SMASH.EXTRA_BUILDINGS）は gen-town13-smash.py が一覧に入れてあるので、ここでは足さない。乗り物の表は Town13TrafficLayout.json（TOWN-022・key の作り方は今と同じ）。
--   見た目の Brk_<id> は Visual の中のどこにあってもよい。当たりは、属性 TownId = id の部品（TOWN-019 の Colliders）をまずその建物に、
--   ほかは今と同じく四角にすっぽり入る部品を割り当てる。決め方（サーバーが当たりを決める・10 発・5 分・中に人がいれば待つ）は同じ
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Town13Map = require(Shared:WaitForChild("Town13Map")) -- TOWN-RELAYOUT
local TownScale = require(Shared:WaitForChild("TownScale")) -- TOWN-REAL1X-001
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)
local TownSmashGeom = require(Shared:WaitForChild("TownSmashGeom")) -- TOWN-SMASH-TIMING-001: クライアントの先読みと同じ選び方
local HttpService = game:GetService("HttpService")

local SmashCombatService = require(script.Parent.SmashCombatService)
local StreetFightService = require(script.Parent.StreetFightService)
-- TOWN-023: 1/13 の新しい街（Town13Layout.ENABLED = true）のときだけ、一覧・当たりの探し方・乗り物の表を新しい物にする。false なら今と同じ
local Town13Play = require(script.Parent.Town13Play)
local RealTraffic = require(Shared.RealTraffic) -- TOWN-REALMAP-001: 地図どおりの街の道すじ
local RealAreas = require(script.Parent.RealAreas) -- TOWN-REALMAP-001: 街の外の名所のこわせる建物
local RealCity = require(script.Parent.RealCity) -- TOWN-REALMAP-001: 地図どおりの街（はじめは OFF）
local TownSolidify = require(script.Parent.TownSolidify) -- TOWN-COLLIDE-001: メッシュに足した見えない箱

local C = Config.SMASH.COMBAT
local S = Config.FUKUOKA_TOWN.SMASH

local TownSmashService = {}

local state: Folder? = nil
local buildings = {} -- [id] = { def, center: Vector3（足もとのまん中）, hx, hz, top, visuals, nights, colliders, guis, hp, lastHit, down, saved }
local nightRef: BasePart? = nil -- 夜の窓の今の見え方の手本（WorldClockService がかける。こわれない Night の部品）
local buildingList = {}
local onBuildingChanged: (any) -> () = function() end -- TOWN-REALMAP-001: こわれた・もどった時（遠くの形を合わせる）
-- TOWN-REALMAP-001: ますの表。地図どおりの街は約 35,500 けんあるので、近くの建物だけを取り出して見る（選ぶ決まりは全部を見る時と同じ）
local nearGrid = TownSmashGeom.newGrid(200) :: any
local function boxesOf(b)
	return b.boxes or { b }
end
local GUIDE_BASE_GAP = 6 -- NEXT-RING-001: 輪を出す箱は、建物のいちばん低い箱の下の面から この studs 以内に下の面がある箱だけ
local roads = {} -- Layout.roads のうち今の道すじ（TrafficMode）で走るもの。{ index, line, vehicles, speed, delay }
local tracks = {} -- 電車（線路ごと・クライアントと同じ並び）
local planes = {} -- 飛行機
local origin: Vector3? = nil
local swings = {} -- [player] = { [番号] = { t, technique } }（P2-RAPID-002: 技ごとの番号で持つ）
local swingCount = {} -- [player] = 数
local lastClaim = {} -- [player] = os.clock()
local claimCount = {} -- P2-RAPID-002: [player] = { t = 秒の始まり, n = その 1 秒に受けた数 }（街の RAPID が ON のとき）

local function rootOf(player)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if hrp and hrp:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return hrp
	end
	return nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

-- ---- 道すじの計算（クライアントの TownTraffic と同じ式） ------------------------------------------------------------
-- TOWN-REAL1X-001: 乗り物は 1/13 の数字のまま動かす（クライアントの TownTraffic と同じ）。体の位置・申し出の位置は toMini で 1/13 にしてくらべ、
-- みんなに送る位置は toWorld で S 倍にもどす。建物の四角は S 倍の世界の数字で持つ
local TS = TownScale.S
local function toMini(v: Vector3): Vector3
	if TS == 1 or origin == nil then
		return v
	end
	local o = origin :: Vector3
	return o + (v - o) / TS
end
local function toWorld(v: Vector3): Vector3
	if TS == 1 or origin == nil then
		return v
	end
	local o = origin :: Vector3
	return o + (v - o) * TS
end

local function W(x: number, y: number, z: number): Vector3
	local o = origin :: Vector3
	return Vector3.new(o.X + x, o.Y + y, o.Z - z)
end

-- ys（無くてよい）= 点ごとの高さ（TOWN-040: 都市高速が大牟田線ふうの高架をまたぐ所で高くなる）
local function makeLine(pts, closed: boolean, ys: { number }?)
	local xs, zs, cum = {}, {}, { 0 }
	for i, p in ipairs(pts) do
		local v = W(p[1], 0, p[2])
		xs[i], zs[i] = v.X, v.Z
	end
	local hs = nil
	if ys and #ys == #pts then
		hs = table.clone(ys)
	end
	if closed then
		table.insert(xs, xs[1])
		table.insert(zs, zs[1])
		if hs then
			table.insert(hs, hs[1])
		end
	end
	for i = 2, #xs do
		local dx, dz = xs[i] - xs[i - 1], zs[i] - zs[i - 1]
		cum[i] = cum[i - 1] + math.sqrt(dx * dx + dz * dz)
	end
	return { xs = xs, zs = zs, ys = hs, cum = cum, length = cum[#cum], closed = closed }
end

local function pointAt(line, s: number): (number, number)
	local cum = line.cum
	if line.closed then
		s %= line.length
	else
		s = math.clamp(s, 0, line.length)
	end
	local lo, hi = 1, #cum
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if cum[mid] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local seg = cum[hi] - cum[lo]
	local t = seg > 0 and (s - cum[lo]) / seg or 0
	return line.xs[lo] + (line.xs[hi] - line.xs[lo]) * t, line.zs[lo] + (line.zs[hi] - line.zs[lo]) * t
end

-- 線の上の距離 s の高さ（line.ys がある線だけ。無ければ nil）
local function heightAt(line, s: number): number?
	local ys = line.ys
	if not ys then
		return nil
	end
	local cum = line.cum
	if line.closed then
		s %= line.length
	else
		s = math.clamp(s, 0, line.length)
	end
	local lo, hi = 1, #cum
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if cum[mid] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local seg = cum[hi] - cum[lo]
	local t = seg > 0 and (s - cum[lo]) / seg or 0
	return ys[lo] + (ys[hi] - ys[lo]) * t
end

-- 点（X, Z）から折れ線までの水平の距離
local function distToLine(line, x: number, z: number): number
	local best = math.huge
	for i = 2, #line.xs do
		local ax, az, bx, bz = line.xs[i - 1], line.zs[i - 1], line.xs[i], line.zs[i]
		local dx, dz = bx - ax, bz - az
		local len2 = dx * dx + dz * dz
		local t = len2 > 0 and math.clamp(((x - ax) * dx + (z - az) * dz) / len2, 0, 1) or 0
		local px, pz = ax + dx * t - x, az + dz * t - z
		best = math.min(best, math.sqrt(px * px + pz * pz))
	end
	return best
end

local function lerpSample(samples, dt: number, period: number, t: number)
	local n = #samples
	t %= period
	local k = math.floor(t / dt)
	local u = t / dt - k
	return samples[k % n + 1], samples[(k + 1) % n + 1], u
end

-- 電車の各車両のまん中（Roblox の位置）
local function trainCars(item, now: number): { Vector3 }
	local tr, rail = item.track, item.rail
	local p = RealTraffic.front(tr, now + tr.phase - (item.delay or 0))
	local y = (origin :: Vector3).Y + rail.deckTop + 0.12 + rail.carH / 2
	local out = {}
	for k = 1, rail.cars do
		local front = p - (k - 1) * (rail.carLen + rail.gap)
		if not RealTraffic.carShown(tr, item.line.length, front, rail.carLen) then
			continue -- REAL-RAIL-HWY-001: 線の外に出た車両（見えていない）
		end
		local fx, fz = pointAt(item.line, front)
		local bx, bz = pointAt(item.line, front - rail.carLen)
		table.insert(out, Vector3.new((fx + bx) / 2, y, (fz + bz) / 2))
	end
	return out
end

local function planeAt(pl, now: number): Vector3
	local m = pl.mode
	local a, b, u = lerpSample(m.samples, m.dt, m.period, now + pl.phase)
	-- TOWN-SIZE-002: 胴体のまん中の高さ 1.7 も実物の大きさの倍率（クライアントの TownTraffic と同じ）
	return W(a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u + 1.7 * TownScale.vehicleFit("plane").Y, a[3] + (b[3] - a[3]) * u)
end

-- ---- 車とバスの待ち時間（サーバーが持つ・Codex P1） ----------------------------------------------------------------
-- 車とバスは、前に人がいると、その道の車がみんな止まって待つ（TOWN-011）。前は画面ごとに待ち時間を数えていたので、車の位置が画面ごとにちがい、
-- サーバーは「申し出た番号の車が、本当にそこにいるか」を確かめられなかった。そこでサーバーも全員の位置から同じ決まりで待ち時間を数え、
-- Workspace の属性 TrafficDelay_<道の番号> で配る（クライアントの TownTraffic はこれに合わせる）。サーバーは、この待ち時間で出した
-- 番号ごとの車の位置と、申し出た位置が近いときだけ消す
-- TOWN-SIZE-002: 長さとはばは実物の大きさの倍率（TownScale.vehicleFit・クライアントの makeCar・makeBus と同じ）
local function vehicleLen(kind: string): (number, number)
	if kind == "bus" then
		local f = TownScale.vehicleFit("bus")
		return 4.4 * f.Z, 1.7 * f.X
	end
	local f = TownScale.vehicleFit("car")
	return 2.6 * f.Z, 1.4 * f.X
end

-- 道の k 台目の今の位置と向き（クライアントの update と同じ式）
local function roadVehicleCF(road, k: number, now: number): CFrame
	local n = #road.vehicles
	local s = (now - road.delay) * road.speed + road.line.length * (k - 1) / n
	local len = vehicleLen(road.vehicles[k])
	local half = len * 0.4
	local fx, fz = pointAt(road.line, s + half)
	local bx, bz = pointAt(road.line, s - half)
	local mid = Vector3.new((fx + bx) / 2, (origin :: Vector3).Y + (road.y or 0.1), (fz + bz) / 2)
	local dir = Vector3.new(fx - bx, 0, fz - bz)
	-- TOWN-040: 点ごとの高さがある道（都市高速）は、クライアントの placeBetween と同じに上下とかたむきを決める
	local fy, by = heightAt(road.line, s + half), heightAt(road.line, s - half)
	if fy and by then
		mid = Vector3.new(mid.X, (origin :: Vector3).Y + (fy + by) / 2, mid.Z)
		dir = Vector3.new(dir.X, fy - by, dir.Z)
	end
	if dir.Magnitude < 1e-4 then
		return CFrame.new(mid)
	end
	return CFrame.lookAt(mid, mid + dir)
end

-- roots = 車を止める体の位置（1/13 の数字）。TOWN-VEHICLE-SIZE-001: 乗り物でふっとぶ 1 倍の子は入っていない（その子では止まらない）
local function updateRoadDelays(dt: number, roots: { Vector3 })
	local TT = Config.FUKUOKA_TOWN.TRAFFIC
	local ahead = TT.STOP_AHEAD or 4
	local now = serverNow()
	for _, road in ipairs(roads) do
		local blocked = false
		-- TOWN-REALMAP-001: 道すじの近くにだれもいない道は、1 台ずつ調べない（地図どおりの街は約 500 台）
		local someone = false
		for _, pos in ipairs(roots) do
			someone = someone or RealTraffic.near(road.bounds, pos, ahead + 10)
		end
		if someone then
			for k = 1, #road.vehicles do
				-- 吹っ飛んで消えている車は止める理由にしない（クライアントは地面の下へ移していて止まらない・Codex P2）
				if state and state:GetAttribute(string.format("v_road_%d_%d", road.index, k)) ~= nil then
					continue
				end
				local cf = roadVehicleCF(road, k, now)
				local len, wid = vehicleLen(road.vehicles[k])
				for _, pos in ipairs(roots) do
					local rel = cf:PointToObjectSpace(pos)
					local fwd = -rel.Z
					-- 都市高速（high）は橋げたの上の人だけで止まる（下の大通りの人では止まらない・クライアントと同じ・TOWN-040）
					if fwd > -len / 2 - 0.5 and fwd < len / 2 + ahead and math.abs(rel.X) < wid / 2 + 1.4 and RealTraffic.sameLevel(road, rel.Y) then
						blocked = true
						break
					end
				end
				if blocked then
					break
				end
			end
		end
		road.stopped = blocked -- TOWN-VEHICLE-SIZE-001: 止まっている道の車ではふっとばない
		if blocked then
			road.delay += dt
		end
		-- 配るのは変わったときだけ（止まっているあいだは 0.25 秒ごと）
		if math.abs(road.delay - road.sent) >= 0.2 then
			road.sent = road.delay
			Workspace:SetAttribute("TrafficDelay_" .. road.index, road.delay)
		end
	end
end

-- ---- 電車の待ち時間（2026-11-30 オーナー「線路の上に乗れないので修正してください」）------------------------------
-- 高架の上に乗れるようにしたので、電車の前（と電車のいる所）の線路に人がいると、その電車は止まって待つ（ひかない）。
-- 車とバスと同じく、サーバーが数えて Workspace の属性 TrainDelay_<線路の番号> で配る（クライアントの TownTraffic はこれに合わせる）
local TRAIN_AHEAD = 5 -- 電車の前のはしから、この studs 以内の線路に人がいたら止まる

local function trainFrontPos(item, now: number): number
	local tr = item.track
	return RealTraffic.front(tr, now + tr.phase - (item.delay or 0))
end

local function updateTrainDelays(dt: number, roots: { Vector3 })
	local now = serverNow()
	-- REAL-RAIL-HWY-001: 同じ線を同じ向きに走る電車は、1 本が止まったらみんな止まる（後ろの電車が追いついて重ならない）
	local halted: { [any]: boolean } = {}
	for _, item in ipairs(tracks) do
		local rail = item.rail
		local blocked = false
		if #roots > 0 and not (state and state:GetAttribute("v_rail_" .. item.index) ~= nil) then
			local p = trainFrontPos(item, now)
			local dir = trainFrontPos(item, now + 0.3) - p -- + = 前へ進む・- = うしろへ（折り返し）・0 = 駅で止まっている
			local trainLen = rail.cars * rail.carLen + (rail.cars - 1) * rail.gap
			local s0, s1 = p - trainLen, p
			if item.track.once then
				dir = math.max(dir, 0) -- はじめにもどる一瞬
			end
			if dir > 0.001 then
				s1 += TRAIN_AHEAD
			elseif dir < -0.001 then
				s0 -= TRAIN_AHEAD
			end
			local y = (origin :: Vector3).Y + rail.deckTop
			for _, pos in ipairs(roots) do
				if pos.Y > y - 1 and pos.Y < y + 7 then
					-- 線路の上の、いちばん近い所までの横のきょりと、線路にそった位置
					local line = item.line
					local s, side = 0, math.huge
					local acc = 0
					for i = 2, #line.xs do
						local ax, az, bx, bz = line.xs[i - 1], line.zs[i - 1], line.xs[i], line.zs[i]
						local dx, dz = bx - ax, bz - az
						local L2 = dx * dx + dz * dz
						local t = L2 > 0 and math.clamp(((pos.X - ax) * dx + (pos.Z - az) * dz) / L2, 0, 1) or 0
						local qx, qz = ax + dx * t, az + dz * t
						local d = math.sqrt((pos.X - qx) ^ 2 + (pos.Z - qz) ^ 2)
						if d < side then
							side, s = d, acc + math.sqrt(L2) * t
						end
						acc += math.sqrt(L2)
					end
					if side < rail.carW / 2 + 1.2 and not (item.track.once and s0 >= line.length) and s > s0 - 0.5 and s < s1 + 0.5 then
						blocked = true
						break
					end
				end
			end
		end
		item.stopped = blocked -- TOWN-VEHICLE-SIZE-001: 人の前で待っている電車ではふっとばない
		if blocked and item.group then
			halted[item.group] = true
		end
	end
	for _, item in ipairs(tracks) do
		if item.group and halted[item.group] then
			item.stopped = true
		end
		if item.stopped then
			item.delay += dt
		end
		if math.abs(item.delay - item.sent) >= 0.2 then
			item.sent = item.delay
			Workspace:SetAttribute("TrainDelay_" .. item.index, item.delay)
		end
	end
end

local function loadTraffic()
	local TT = Config.FUKUOKA_TOWN.TRAFFIC
	local o = Workspace:GetAttribute("TrafficOrigin")
	if not (TT and TT.ENABLED == true) or typeof(o) ~= "Vector3" then
		return false
	end
	local ok, Layout = pcall(function()
		-- 乗り物の表: サーバーの TownTraffic が Workspace の属性 TrafficLayout に書いた名前（知っている 2 つだけ）。無ければ ENABLED で選ぶ（TOWN-022 PR #177）
		local named = Workspace:GetAttribute("TrafficLayout")
		local name = if named == "TownTrafficLayout" or named == "Town13TrafficLayout" then named
			elseif Town13Play.enabled() then "Town13TrafficLayout"
			else "TownTrafficLayout"
		return (if RealTraffic.active() then RealTraffic.read() else require(Shared:WaitForChild(name, 10))) :: any
	end)
	if not ok or type(Layout) ~= "table" then
		return false
	end
	origin = o
	local mode = Workspace:GetAttribute("TrafficMode")
	for i, road in ipairs(Layout.roads) do
		if road.when == "always" or road.when == mode then
			-- TOWN-040: y = 車の下の高さ（都市高速の橋げたの上。無ければ地面の道の板の上 0.1）
			local y = if typeof(road.y) == "number" then road.y else 0.1
			table.insert(roads, { index = i, line = makeLine(road.loop, true, road.ys), vehicles = road.vehicles, speed = road.speed, delay = 0, sent = 0, y = y, high = y > 1, lift = road.lift == true })
			roads[#roads].bounds = RealTraffic.bounds(roads[#roads].line)
		end
	end
	for _, rail in ipairs(Layout.rails) do
		-- flag = Config の TRAFFIC.<flag> が true のときだけ走る線（クライアントの TownTraffic と同じ並び＝同じ番号）
		if rail.flag == nil or TT[rail.flag] == true then
			for _, tr in ipairs(rail.tracks) do
				-- TOWN-SIZE-002: 1 両の大きさ・つなぎは実物の大きさの写し（クライアントの TownTraffic と同じ）
				table.insert(tracks, { line = makeLine(tr.pts, false), track = tr, rail = TownScale.fitRail(rail), delay = 0, sent = 0, index = #tracks + 1, group = if rail.once then rail else nil })
			end
		end
	end
	local ap = Layout.airport
	if not ap then
		return true -- TOWN-REALMAP-001: 地図どおりの街には空港が無い（別の場所にする）
	end
	local pm = ap.modes[mode] or ap.modes.clear
	for _, phase in ipairs(pm.phases) do
		local pf = TownScale.vehicleFit("plane") -- TOWN-SIZE-002
		table.insert(planes, { phase = phase, mode = pm, len = ap.plane.len * pf.Z, span = ap.plane.span * pf.X })
	end
	return true
end

-- ---- 消す・もどす ------------------------------------------------------------------------------------------
local function setState(key: string, value: number?)
	if state then
		state:SetAttribute(key, value)
	end
end

local function isDown(key: string): boolean
	return state ~= nil and state:GetAttribute(key) ~= nil
end

local function downEvent(data)
	Remotes.CombatEvent:FireAllClients("townDown", data)
end

-- RETAIN-RANK-001: 乗り物を吹っ飛ばしたときに知らせる先。fn(吹っ飛ばした子, key)
local vehicleHooks = {}
function TownSmashService.onVehicleDown(fn)
	table.insert(vehicleHooks, fn)
end

-- RETAIN-RANK-001: 建物を吹っ飛ばしたときの色（ランクのドカーンの色）を決める関数。fn(子) → Color3?（nil なら今までの見た目）
local burstOf = function(_attacker: Player?): Color3?
	return nil
end
function TownSmashService.setBurstOf(fn)
	burstOf = fn
end

-- 乗り物を消す（RESPAWN 秒後にもどす）。key はクライアントの TownTraffic と同じ（road_<道の番号>_<何台目>・rail_<線路の番号>・plane_<番号>）
local function knockVehicle(key: string, position: Vector3, dir: Vector3, attacker: Player?)
	local attr = "v_" .. key
	if isDown(attr) then
		return false
	end
	local back = serverNow() + S.RESPAWN
	setState(attr, back)
	downEvent({ key = attr, kind = "vehicle", position = toWorld(position), dir = dir, burst = attacker and burstOf(attacker) or nil })
	if attacker then
		for _, fn in ipairs(vehicleHooks) do
			task.spawn(fn, attacker, key)
		end
	end
	task.delay(S.RESPAWN, function()
		if state and state:GetAttribute(attr) == back then
			setState(attr, nil)
		end
	end)
	return true
end

-- ---- TOWN-VEHICLE-SIZE-001: 走っている乗り物に当たった 1 倍の子をふっとばす（実寸の街だけ） ----------------------------
-- 乗り物はクライアントだけで動いているが、位置はサーバーの時計と待ち時間で同じに出せる（roadVehicleCF・trainFrontPos）。
-- サーバーがその位置で当たりを決める（クライアントの申し出は使わない）。0.1 秒ごと。
local VB = TownScale.ENABLED and Config.FUKUOKA_TOWN.REAL1X and Config.FUKUOKA_TOWN.REAL1X.VEHICLE_BUMP or nil
if VB and VB.ENABLED ~= true then
	VB = nil
end
local bumpedAt = {} -- [player] = os.clock()（ふっとんだ時刻）

-- 今、乗り物でふっとぶ子か（1 倍・街の中・勝負やひと休みでない・ふっとんでいない）
local function canBump(plr: Player): boolean
	if not VB then
		return false
	end
	local char = plr.Character
	local hrp = rootOf(plr)
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not humanoid or not char then
		return false
	end
	if char:GetScale() > 1.5 or plr:GetAttribute("BodySizing") == true then
		return false -- 13 倍（と大きさが変わっている最中）は前と同じ（止まる・ふっとばない）
	end
	if hrp.Anchored or humanoid.Sit or not Arena.inTown(hrp.Position) then
		return false -- ジムの中・止められている体・すわっている
	end
	if SmashCombatService.inTownPair(plr) or SmashCombatService.inTownGroup(plr) or StreetFightService.isProtected(plr) then
		return false -- スパー・神さま・ロボとの勝負の間・ひと休み中・もどった直後
	end
	return true
end

-- 電車の各車両の CFrame（まん中・進む向きを前）
local function trainCarCFs(item, now: number): { CFrame }
	local tr, rail = item.track, item.rail
	local p = RealTraffic.front(tr, now + tr.phase - (item.delay or 0))
	local y = (origin :: Vector3).Y + rail.deckTop + 0.12 + rail.carH / 2
	local out = {}
	for k = 1, rail.cars do
		local front = p - (k - 1) * (rail.carLen + rail.gap)
		if not RealTraffic.carShown(tr, item.line.length, front, rail.carLen) then
			continue -- REAL-RAIL-HWY-001: 線の外に出た車両（見えていない）
		end
		local fx, fz = pointAt(item.line, front)
		local bx, bz = pointAt(item.line, front - rail.carLen)
		local mid = Vector3.new((fx + bx) / 2, y, (fz + bz) / 2)
		local d = Vector3.new(fx - bx, 0, fz - bz)
		table.insert(out, if d.Magnitude > 1e-4 then CFrame.lookAt(mid, mid + d) else CFrame.new(mid))
	end
	return out
end

-- pos（1/13 の数字）が、cf の箱（長さ len・はば wid・下から高さ h）にふれていれば、ふっとぶ向き（進む向き ＋ 道の外の横）。
-- 横にもとばすのは、乗り物（1 倍の子より速い）が、飛んでいる子を後ろから追いこして、また当たらないように
local function touches(cf: CFrame, len: number, wid: number, bottom: number, h: number, pos: Vector3): Vector3?
	local rel = cf:PointToObjectSpace(pos)
	local pad = VB.PAD
	if math.abs(rel.X) < wid / 2 + pad and math.abs(rel.Z) < len / 2 + pad and rel.Y > bottom - 0.3 and rel.Y < bottom + h + 0.3 then
		local side = if rel.X < 0 then -cf.RightVector else cf.RightVector
		return (cf.LookVector + side).Unit
	end
	return nil
end

local function bumpPlayers(bumpable: { Player })
	if #bumpable == 0 then
		return
	end
	local now = serverNow()
	local clock = os.clock()
	local halfRoad = (S.VEHICLE_HALF_HEIGHT and S.VEHICLE_HALF_HEIGHT.road) or 1.1
	for _, plr in ipairs(bumpable) do
		if bumpedAt[plr] and clock - bumpedAt[plr] < VB.COOLDOWN then
			continue
		end
		local hrp = rootOf(plr)
		if not hrp then
			continue
		end
		local pos = toMini(hrp.Position)
		local hitDir: Vector3? = nil
		local hitKind, hitSpeed = "car", 0 -- TOWN-VEHICLE-SIZE-002: 当たった乗り物の種類と速さ（1/13 の街の studs/秒）
		local hitAlong: Vector3? = nil -- TOWN-VEHICLE-SIZE-002: 乗り物の進む向き（横がかべのとき、こちらへ飛ばす）
		-- 車とバス（止まっている道の車・消えている車はのぞく）
		for _, road in ipairs(roads) do
			if road.stopped or road.speed < VB.MIN_SPEED or not RealTraffic.near(road.bounds, pos, 10) then
				continue
			end
			for k = 1, #road.vehicles do
				if isDown(string.format("v_road_%d_%d", road.index, k)) then
					continue
				end
				local cf = roadVehicleCF(road, k, now)
				local len, wid = vehicleLen(road.vehicles[k])
				-- 車の CFrame は下の高さ（道の板の上）。高さは VEHICLE_HALF_HEIGHT（1/13 の街の studs）の 2 倍 × 実物の大きさの高さの倍率
				-- （TOWN-SIZE-002・Codex P2 PR #360: 見た目だけ低くなり、当たりが高いまま残ると、車の上を跳んでもふっとんだ）
				local kind = if road.vehicles[k] == "bus" then "bus" else "car"
				-- 車はバスより低い（VEHICLE_HALF_HEIGHT.car・なければ road）。見た目の屋根の高さと同じ当たりにする
				local half = if kind == "car" then (S.VEHICLE_HALF_HEIGHT and S.VEHICLE_HALF_HEIGHT.car) or halfRoad else halfRoad
				hitDir = touches(cf, len, wid, 0, 2 * half * TownScale.vehicleFit(kind).Y, pos)
				if hitDir then
					hitKind, hitSpeed, hitAlong = if road.vehicles[k] == "bus" then "bus" else "car", road.speed, cf.LookVector
					break
				end
			end
			if hitDir then
				break
			end
		end
		-- 電車（駅で止まっている・人の前で待っている・消えている電車はのぞく）
		if not hitDir then
			for _, item in ipairs(tracks) do
				if isDown("v_rail_" .. item.index) then
					continue
				end
				local p0 = trainFrontPos(item, now)
				local step = trainFrontPos(item, now + 0.2) - p0
				if item.stopped or math.abs(step) / 0.2 < VB.MIN_SPEED or (item.track.once and step < 0) then
					continue
				end
				local rail = item.rail
				for _, cf in ipairs(trainCarCFs(item, now)) do
					-- 後ろへ走っている（折り返し）電車は、向きを逆にした箱で見る
					local box = if step > 0 then cf else cf * CFrame.Angles(0, math.pi, 0)
					hitDir = touches(box, rail.carLen, rail.carW, -rail.carH / 2, rail.carH, pos)
					if hitDir then
						hitKind, hitSpeed, hitAlong = "train", math.abs(step) / 0.2, box.LookVector
						break
					end
				end
				if hitDir then
					break
				end
			end
		end
		if hitDir then
			bumpedAt[plr] = clock
			local tb = VB.TUMBLE
			if tb and tb.ENABLED then
				-- TOWN-VEHICLE-SIZE-002: 大きく山なりに飛んで、空中で回り、ころがって起き上がる。速い乗り物ほど少し遠く高く
				local k = math.clamp(hitSpeed / tb.SPEED_REF, tb.SPEED_MIN, tb.SPEED_MAX)
				SmashCombatService.bump(plr, hitDir, tb.DIST[hitKind] * k, 0, {
					height = tb.HEIGHT[hitKind] * math.sqrt(k),
					turns = tb.TURNS[math.random(1, #tb.TURNS)],
					side = math.random() < tb.SIDE_CHANCE,
					roll = tb.ROLL,
					rollSpin = tb.ROLL_SPIN,
					ceilGap = tb.CEIL_GAP,
					getUp = tb.GET_UP,
					alt = hitAlong,
					wallCheck = tb.WALL_CHECK,
				})
			else
				SmashCombatService.bump(plr, hitDir, VB.DIST, VB.UP)
			end
		end
	end
end

local function someoneInside(b): boolean
	local margin = 1.2
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			-- まとめた建物（⑤）は、もとの四角それぞれで見る
			for _, q in ipairs(b.boxes or { b }) do
				local rel = hrp.Position - q.center
				if TownSmashGeom.inside(q, hrp.Position, margin) and rel.Y > -4 and hrp.Position.Y < q.top + 4 then
					return true
				end
			end
		end
	end
	return false
end

local function showBuilding(b, on: boolean)
	for _, p in ipairs(b.visuals) do
		if p.Parent then
			local saved = b.saved[p]
			if on then
				p.Transparency = saved and saved.t or 0
				p.CastShadow = if saved then saved.s else b.real == true -- TOWN-REALMAP-001: 地図の街の部品は、どれも影を落とす
			else
				p.Transparency = 1
				p.CastShadow = false
			end
		end
	end
	for _, p in ipairs(b.colliders) do
		if p.Parent then
			p.CanCollide = on
			p.CanQuery = on
		end
	end
	-- TOWN-COLLIDE-001: 見た目のメッシュに足した見えない箱（TownSolidify・街ができたあとに作られる）も、こわれている間は当たりなし
	for _, p in ipairs(b.visuals) do
		for _, f in ipairs(TownSolidify.fillsOf(p)) do
			if f.Parent then
				f.CanCollide = on
				f.CanQuery = on
			end
		end
	end
	for _, g in ipairs(b.guis) do
		if g.Parent then
			(g :: any).Enabled = on and b.saved[g] ~= false
		end
	end
	-- 夜の窓: 消えているあいだは WorldClockService が光らせない（属性 Smashed）。もどすときは、今の時間の見え方（手本）に合わせる
	for _, p in ipairs(b.nights) do
		if p.Parent then
			if on then
				p:SetAttribute("Smashed", nil)
				local ref = nightRef
				if ref and ref.Parent then
					p.Material = ref.Material
					local own = p:GetAttribute("NightColor")
					p.Color = if typeof(own) == "Color3" then own else ref.Color
					p.Transparency = ref.Transparency
				end
				if p:GetAttribute("NightOff") == true then
					p.Transparency = 1 -- FIX-NATURAL-001: 今の時間帯に灯りをつけないビル（WorldClockService の NIGHT_SHARE）
				end
			else
				p:SetAttribute("Smashed", true)
				p.Transparency = 1
			end
		end
	end
end

local function respawnBuilding(b, back: number, seconds: number)
	task.delay(seconds, function()
		-- 中に人がいるあいだは待つ（もどった建物に閉じこめない）
		while someoneInside(b) do
			task.wait(2)
		end
		if b.down and state and state:GetAttribute("b_" .. b.def.id) == back then
			b.down, b.hp = false, S.BUILDING_HITS
			showBuilding(b, true)
			setState("b_" .. b.def.id, nil)
			onBuildingChanged(b)
		end
	end)
end

-- Codex PR #340 P2（TOWN-REAL1X-001）: 「あと○回」を出す所。13 倍の街では屋上（博多駅で約 216 studs）に出すと、
-- 地上でたたいている子から遠すぎて見えない（表示の MaxDistance 90）。たたいた子にいちばん近い壁の点の、頭の少し上に出す。
-- 1/13 の街（TS = 1）は前と同じ（建物の上のまん中）
local function labelPoint(b, at: Vector3?): Vector3
	if TS == 1 or at == nil then
		return Vector3.new(b.center.X, b.top + 1.5, b.center.Z)
	end
	-- まとめた建物は、もとの四角それぞれの壁の点のうち、いちばん近い所
	local best, bestDist = nil, math.huge
	for _, q in ipairs(b.boxes or { b }) do
		local wall = at + TownSmashGeom.toEdge(q, at)
		local p = Vector3.new(wall.X, math.min(at.Y + 6, q.top + 1.5), wall.Z)
		local d = Vector3.new(p.X - at.X, 0, p.Z - at.Z).Magnitude
		if d < bestDist then
			best, bestDist = p, d
		end
	end
	return best or Vector3.new(b.center.X, b.top + 1.5, b.center.Z)
end

-- TOWN-REAL1X-002（Codex PR #341 P2）: 乗り物の高さのきょり（1/13 の数字）。実寸の街では、乗り物の上下のはば（まん中 ± 高さの半分）と y のきょり。
-- 1/13 の街（TS = 1）は前と同じ（まん中とのきょり）
-- fitKind = TownScale.vehicleFit の種類（car / bus / train / plane）。高さの半分に、実物の大きさの高さの倍率をかける
-- （TOWN-SIZE-002・Codex P2 PR #360: 見た目だけ低くなり、上の何もない所をなぐってもこわせた。クライアントの TownTraffic.findHit と同じ）
-- fromBottom = centerY が乗り物の下（道の車はクライアントの rig.cf＝下の高さ）。このときは下から高さ（半分の 2 倍）までのはば
-- （Codex P2 PR #361: 下を中心に小さくすると、屋根の近くがとどかなくなった）
local function vehicleGap(kind: string, centerY: number, y: number, fitKind: string, fromBottom: boolean?): number
	if TS == 1 then
		return math.abs(centerY - y)
	end
	local half = ((S.VEHICLE_HALF_HEIGHT and S.VEHICLE_HALF_HEIGHT[kind]) or 0) * TownScale.vehicleFit(fitKind).Y
	if fromBottom then
		return math.max(0, centerY - y, y - (centerY + 2 * half))
	end
	return math.max(0, (centerY - half) - y, y - (centerY + half))
end

-- TOWN-REAL1X-002: 子の体の大きさ（1 倍か 13 倍。実寸の街の大きさの切りかえ）
local function bodyScale(player): number
	local char = player.Character
	return if char then char:GetScale() else 1
end

-- oneHit = true で、残りの回数に関係なく 1 回で吹っ飛ぶ（TOWN-GIANT-SMASH-001: 13 倍の体）
-- ONBOARD-GIANT-001: 建物が吹っ飛んだときに知らせる先（はじめての人の「ドカーン！」の終わりを見る）。fn(id, 吹っ飛ばした子, つながったか)
-- SMASH-CHAIN-001: 3 つ目の値 = つながるドカーンで吹っ飛んだビル（このとき 2 つ目はきっかけの子か nil）
local downHooks = {}
function TownSmashService.onBuildingDown(fn)
	table.insert(downHooks, fn)
end

-- ---- SMASH-CHAIN-001: つながるドカーン ------------------------------------------------------------------------
-- 1 回のきっかけ（なぐったビル・ふっとんだ神さま・ふっとんだ子）ごとに ctx を 1 つ持つ:
--   { owner = 点をもらう子（いなければ nil）, left = あと何けんつなげるか, n = こわれたビルの数, done = { [b] = true },
--     direct = 最初のビルは手で直接なぐったビルか（A）}
-- つながったビルは hitBuilding(…, ctx) を通る（こわす決まり・もどり方・知らせ方は今のまま）。onBuildingDown の 3 つ目の値が true
local CH = S and S.CHAIN
local CH_SCALE = math.max(TS, 1) / 13 -- RANGE・TRY_CLEAR は実寸の街（13 倍）の studs。1/13 の街では 1/13 にする
local chainGate = function(_owner: Player?): boolean
	return true
end
-- RUSH-BLAST-001 との分かれ目: RushService が「この子の大ドカーンが動いている間は false」を入れる
function TownSmashService.setChainGate(fn)
	chainGate = fn
end

-- RUN-10MIN-001: 「つながる」のパワーの分だけ、手でなぐったビルから つながる数をふやす（RushService が入れる。返す値 = つながる数）
local chainMaxOf: ((Player, number) -> number)? = nil
function TownSmashService.setChainMax(fn: (Player, number) -> number)
	chainMaxOf = fn
end

-- kind = "BUILDING" / "GOD" / "PLAYER"
local function chainOn(kind: string): boolean
	return type(CH) == "table" and CH.ENABLED == true and CH[kind] == true and type(CH.MAX) == "number" and CH.MAX > 0
end

-- はじめての体験の子（属性 GiantTry）から TRY_CLEAR studs 以内の四角か（はしまでの距離）
-- tries = 体験の子の位置の一覧（たくさんのビルを見る時は先に 1 回だけ作って渡す。nil ならここで作る）
local function tryPositions(): { Vector3 }
	local list = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr:GetAttribute("GiantTry") ~= nil then
			local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then
				table.insert(list, hrp.Position)
			end
		end
	end
	return list
end
local function nearTryBoxes(boxes, tries: { Vector3 }?): boolean
	local clear = (CH.TRY_CLEAR or 600) * CH_SCALE
	for _, p in ipairs(tries or tryPositions()) do
		for _, q in ipairs(boxes) do
			if TownSmashGeom.toEdge(q, p).Magnitude < clear then
				return true
			end
		end
	end
	return false
end

-- このきっかけで、まだつなげてよいか（きっかけの子が体験中でない・大ドカーンの最中でない）
local function chainAllowed(ctx): boolean
	local owner = ctx.owner
	if owner then
		if owner.Parent ~= Players or owner:GetAttribute("GiantTry") ~= nil then
			return false
		end
		if not chainGate(owner) then
			return false
		end
	end
	return true
end

-- RUN-10MIN-001（Codex A2 P2）: このきっかけの index けん目を、今つなげてよいか。CH.MAX までは前と同じ。
-- パワーで足した分は、こわす時にも、まだパワーが効いているかを見る（回が終わったあとに、足した分のビルを残してこわさない）
local function extraOk(ctx, index: number): boolean
	if index <= CH.MAX then
		return true
	end
	if not chainMaxOf or not ctx.owner then
		return false
	end
	local ok, v = pcall(chainMaxOf, ctx.owner, CH.MAX)
	return ok and type(v) == "number" and index <= math.floor(v)
end

-- 同時に飛んでいる「つながった」ビルの写しの数（MAX_COPIES をこえたら写しを出さない）
local chainCopies = 0
local chainRecent = {} -- 確かめ用: 新しいきっかけ 20 件の { kind, owner（名前）, n, left }（QA-015 が _chainDebug で読む）

local beingHit -- 下で決める（RUSH-BLAST-001 と同じ「だれかがたたいている途中」）
local scheduleNext -- 下で決める（hitBuilding から呼ぶ）

-- respawn = もどるまでの秒（RUSH-BLAST-001。nil なら S.RESPAWN）
-- ctx（SMASH-CHAIN-001）= つながるドカーンのきっかけ。nil なら前と同じ（つながらない）
local function hitBuilding(b, dir: Vector3, at: Vector3?, oneHit: boolean?, attacker: Player?, respawn: number?, ctx: any?)
	local now = os.clock()
	if b.lastHit and now - b.lastHit > S.RESET then
		b.hp = S.BUILDING_HITS -- しばらくたたかれなかった建物は、もとにもどっている
	end
	b.lastHit = now
	b.hp = if oneHit then 0 else b.hp - 1
	if b.hp > 0 then
		Remotes.CombatEvent:FireAllClients("townHit", { id = b.def.id, left = b.hp, total = S.BUILDING_HITS, parts = b.visuals, position = labelPoint(b, at) })
		return
	end
	b.down = true
	local seconds = respawn or S.RESPAWN
	local back = serverNow() + seconds
	showBuilding(b, false)
	setState("b_" .. b.def.id, back)
	onBuildingChanged(b)
	-- SMASH-CHAIN-001: つながったビル（手で直接なぐったビルでない）か。知らせる先には 3 つ目の値で伝える（ランク・体験は数えない・ラッシュは回の中だけ）
	local chained = ctx ~= nil and not (ctx.direct and ctx.n == 0)
	-- 知らせる先を先に呼ぶ（RushService が「大ドカーンを始めた」をここで決めるので、そのあとで つなげるかを見る）
	for _, fn in ipairs(downHooks) do
		task.spawn(fn, b.def.id, attacker, chained)
	end
	local data = { key = "b_" .. b.def.id, kind = "building", parts = b.visuals, position = b.center, dir = dir, burst = if attacker and not chained then burstOf(attacker) else nil } -- RETAIN-RANK-001: burst = ランクのドカーンの色
	if ctx then
		ctx.n += 1
		ctx.done[b] = true
		if ctx.n == 1 then
			-- 確かめ用（_chainDebug）。新しい 20 件だけ。Player は持たない（退出した子を残さない。Codex A1 P2）
			ctx.dbg = { kind = ctx.kind, owner = if ctx.owner then ctx.owner.Name else nil, n = 0, left = 0 }
			table.insert(chainRecent, ctx.dbg)
			if #chainRecent > 20 then
				table.remove(chainRecent, 1)
			end
		end
		-- 次のビルがあれば、写しは低くまっすぐ飛んで、当たった所ではね上がる（run = 当たるまでの距離）
		local run = scheduleNext(b, dir, ctx)
		if ctx.dbg then
			ctx.dbg.n, ctx.dbg.left = ctx.n, ctx.left
		end
		if run then
			data.run = run
		end
		if chained then
			-- 重さ: 同時に飛んでいる写しが多い時は、写しを出さずに消す
			if chainCopies >= (CH.MAX_COPIES or 8) then
				data.quiet = true
			else
				chainCopies += 1
				task.delay(S.FLY_SECONDS + (CH.DELAY_MAX or 0.45), function()
					chainCopies = math.max(0, chainCopies - 1)
				end)
			end
			-- 2 けん以上こわれたら、きっかけの子の画面だけに「○連さ！」
			local owner = ctx.owner
			if ctx.n >= 2 and owner and owner.Parent == Players then
				Remotes.Ui:FireClient(owner, "notice", string.format(CH.TEXT.count, ctx.n))
			end
		end
	end
	downEvent(data)
	respawnBuilding(b, back, seconds)
end

-- SMASH-CHAIN-001: from（いま吹っ飛んだビル）の飛ぶ向きの前のビルを選び、写しが当たる時刻に吹っ飛ばす。
-- 選べたら、当たるまでの距離（studs）を返す（写しの飛び方に使う）。選べない・もう数がない・つなげてはいけない時は nil
local function pickNext(fromBoxes, fromCenter: Vector3, dir: Vector3, ctx)
	local tries = tryPositions()
	local range = CH.RANGE * CH_SCALE
	local far = 0 -- 飛ぶ物のまん中から、いちばん遠い角まで
	for _, q in ipairs(fromBoxes) do
		far = math.max(far, flat(q.center - fromCenter).Magnitude + math.sqrt(q.hx * q.hx + q.hz * q.hz))
	end
	return TownSmashGeom.chainNext(TownSmashGeom.near(nearGrid, fromCenter, range + far), function(c)
		return c.boxes or { c }
	end, function(c)
		return c.down == true or ctx.done[c] == true or c.chainBusy ~= nil or beingHit(c) or (#tries > 0 and nearTryBoxes(c.boxes or { c }, tries))
	end, fromBoxes, fromCenter, dir, range, CH.ANGLE)
end

-- next を at 秒後に吹っ飛ばす（その直前に、こわれていないか・体験の子のそばでないか・まだつなげてよいかを見直す）
local function fireLater(nextB, dir: Vector3, ctx, delay: number, index: number)
	nextB.chainBusy = ctx -- ほかのきっかけが同じビルを選ばない（同じビルは 1 回だけ）。同じきっかけの体（C）は先に当たってよい（Codex P2）
	task.delay(delay, function()
		if nextB.chainBusy == ctx then
			nextB.chainBusy = nil
		end
		if nextB.down or beingHit(nextB) or not chainAllowed(ctx) or not extraOk(ctx, index) or nearTryBoxes(nextB.boxes or { nextB }) then
			return -- ここで止まる（このきっかけは終わり）
		end
		hitBuilding(nextB, dir, nil, true, ctx.owner, nil, ctx)
	end)
end

scheduleNext = function(b, dir: Vector3, ctx): number?
	local index = ctx.max - ctx.left + 1
	if ctx.left <= 0 or not chainAllowed(ctx) or not extraOk(ctx, index) then
		return nil
	end
	local flatDir = flat(dir)
	if flatDir.Magnitude < 0.01 then
		return nil
	end
	flatDir = flatDir.Unit
	local nextB, gap = pickNext(b.boxes or { b }, b.center, flatDir, ctx)
	if not nextB then
		return nil
	end
	ctx.left -= 1
	local speed = (CH.RUN_SPEED or 26) * TS
	local delay = math.clamp(gap / math.max(speed, 1), CH.DELAY_MIN or 0.12, CH.DELAY_MAX or 0.45)
	fireLater(nextB, flatDir, ctx, delay, index)
	return gap
end

-- A の入口: 手でなぐったビルのきっかけ（なぐった子が体験中でなければ）
local function directCtx(attacker: Player?): any?
	if not attacker or not chainOn("BUILDING") or attacker:GetAttribute("GiantTry") ~= nil then
		return nil
	end
	local left = CH.MAX
	if chainMaxOf then
		local ok, v = pcall(chainMaxOf, attacker, CH.MAX)
		if ok and type(v) == "number" then
			left = math.max(CH.MAX, math.floor(v))
		end
	end
	return { owner = attacker, left = left, max = left, n = 0, done = {}, direct = true, kind = "BUILDING" }
end

-- B・C の入口: 体（神さま・子）がビルに当たった時のきっかけ。owner = 点をもらう子（神さま・大はにわ・乗り物に飛ばされた時は nil）
function TownSmashService.newBodyChain(kind: string, owner: Player?): any?
	if not chainOn(kind) then
		return nil
	end
	if owner and (owner.Parent ~= Players or owner:GetAttribute("GiantTry") ~= nil) then
		return nil
	end
	return { owner = owner, left = CH.MAX, max = CH.MAX, n = 0, done = {}, direct = false, kind = kind }
end

-- B・C: 体が id のビルに当たった。まだ数があり、こわれていなくて、つなげてよいなら 1 回で吹っ飛ばし（体が当たったビルも 1 けんと数える）、
-- 前のビルへつなげる。吹っ飛ばしたら true（体はそのまま飛び続ける）
function TownSmashService.bodyHit(ctx, id: string, dir: Vector3): boolean
	local b = buildings[id]
	if not ctx or not b or b.down or beingHit(b) then
		return false
	end
	-- 同じきっかけが先に選んでおいたビル（写しが向かっている途中）に体が先に着いた: ここで吹っ飛ばす（数はもう数えてある・あとの時刻の分は down を見て止まる。Codex P2）
	local reserved = b.chainBusy == ctx
	if (b.chainBusy ~= nil and not reserved) or (not reserved and ctx.left <= 0) then
		return false
	end
	if not chainAllowed(ctx) or nearTryBoxes(b.boxes or { b }) then
		return false
	end
	if reserved then
		b.chainBusy = nil
	else
		ctx.left -= 1
	end
	hitBuilding(b, dir, nil, true, ctx.owner, nil, ctx)
	return true
end

-- B・C: 体（足もとのまん中 pos・半径 r・高さの帯 y0〜y1）が、dir へ dist 進む間に はしがかかる、こわれていないビル（近い順の 1 けん）。
-- 戻り値: id と、そのビルのはしまでの進む距離。無ければ nil。近くのビルだけを見る（ますの表）
local grid: { [number]: { any } } = {}
local GRID = 200
local function gridKey(ix: number, iz: number): number
	return ix * 65536 + iz
end
local function addToGrid(b)
	for _, q in ipairs(b.boxes or { b }) do
		local ex, ez = TownSmashGeom.halfAlong(q, 1, 0), TownSmashGeom.halfAlong(q, 0, 1)
		local x0, x1 = math.floor((q.center.X - ex) / GRID), math.floor((q.center.X + ex) / GRID)
		local z0, z1 = math.floor((q.center.Z - ez) / GRID), math.floor((q.center.Z + ez) / GRID)
		for ix = x0, x1 do
			for iz = z0, z1 do
				local k = gridKey(ix, iz)
				local cell = grid[k]
				if not cell then
					cell = {}
					grid[k] = cell
				end
				table.insert(cell, { b = b, q = q })
			end
		end
	end
end

-- bottomAt（B・なくてよい）= 進んだ距離 s の所の体の下の高さ。ビルの屋根がそれより低ければ、上を飛びこえる（当たらない）
function TownSmashService.firstInPath(pos: Vector3, dir: Vector3, dist: number, r: number, y0: number, y1: number, ctx, bottomAt: ((number) -> number)?): (string?, number, boolean)
	local flatDir = flat(dir)
	if flatDir.Magnitude < 0.01 or dist <= 0 then
		return nil, 0
	end
	flatDir = flatDir.Unit
	local to = pos + flatDir * dist
	local x0, x1 = math.floor((math.min(pos.X, to.X) - r) / GRID), math.floor((math.max(pos.X, to.X) + r) / GRID)
	local z0, z1 = math.floor((math.min(pos.Z, to.Z) - r) / GRID), math.floor((math.max(pos.Z, to.Z) + r) / GRID)
	if (x1 - x0 + 1) * (z1 - z0 + 1) > 64 then
		return nil, 0 -- 長すぎる道すじは見ない（重さ）
	end
	local best, bestS = nil, math.huge
	for ix = x0, x1 do
		for iz = z0, z1 do
			local cell = grid[gridKey(ix, iz)]
			if cell then
				for _, e in ipairs(cell) do
					local b, q = e.b, e.q
					-- ほかのきっかけが予約したビルも当たりに入れる（通りぬけて奥のビルをこわさない。Codex A1 P1）。こわせるかは 3 つ目の戻り値
					if not b.down and not (ctx and ctx.done[b]) and q.top > y0 and q.center.Y < y1 then
						-- 体の円（半径 r）を広げた四角と、まっすぐの道すじ（線）が交わる所（slab の式）
						local hx, hz = q.hx + r, q.hz + r
						local px, pz = TownSmashGeom.toBox(q, pos.X - q.center.X, pos.Z - q.center.Z)
						local ux, uz = TownSmashGeom.toBox(q, flatDir.X, flatDir.Z)
						local tMin, tMax = 0, dist
						local ok = true
						for axis = 1, 2 do
							local p0 = if axis == 1 then px else pz
							local d = if axis == 1 then ux else uz
							local h = if axis == 1 then hx else hz
							if math.abs(d) < 1e-6 then
								if math.abs(p0) > h then
									ok = false
								end
							else
								local t1, t2 = (-h - p0) / d, (h - p0) / d
								if t1 > t2 then
									t1, t2 = t2, t1
								end
								tMin, tMax = math.max(tMin, t1), math.min(tMax, t2)
								if tMin > tMax then
									ok = false
								end
							end
							if not ok then
								break
							end
						end
						if ok and tMin < bestS then
							local hitS: number? = tMin
							if bottomAt then
								-- 体の下の高さは道すじの上で変わる（山なり・下りる）。四角に入っている間 [tMin, tMax] で、はじめて屋根より低くなる所（Codex P2）
								hitS = nil
								local steps = math.clamp(math.ceil((tMax - tMin) / 8), 1, 16)
								for i = 0, steps do
									local sAt = tMin + (tMax - tMin) * i / steps
									if q.top > bottomAt(sAt) then
										hitS = sAt
										break
									end
								end
							end
							if hitS and hitS < bestS then
								best, bestS = b, hitS
							end
						end
					end
				end
			end
		end
	end
	if best then
		-- free = このきっかけで吹っ飛ばせる（ほかのきっかけの予約・たたかれている途中・はじめての体験の近く なら false = そこで止まる）
		local free = (best.chainBusy == nil or best.chainBusy == ctx) and not beingHit(best) and not nearTryBoxes(best.boxes or { best })
		return best.def.id, bestS, free
	end
	return nil, 0, false
end

-- B: pos が id のビルの足もとの四角（pad だけ広げる）の中か（神さまを、吹っ飛ばしたビルの場所に下ろさない。もどった時にうまる）
function TownSmashService.insideBuilding(id: string, pos: Vector3, pad: number): boolean
	local b = buildings[id]
	if not b then
		return false
	end
	for _, q in ipairs(b.boxes or { b }) do
		if TownSmashGeom.inside(q, pos, pad) then
			return true
		end
	end
	return false
end

-- B: そのビルの当たりの部品（神さまの着地をさがす時、このビルがないものとして見る）
function TownSmashService.solidPartsOf(id: string): { Instance }
	local b = buildings[id]
	local list = {}
	if not b then
		return list
	end
	for _, p in ipairs(b.colliders) do
		table.insert(list, p)
	end
	for _, p in ipairs(b.visuals) do
		table.insert(list, p)
		for _, f in ipairs(TownSolidify.fillsOf(p)) do
			table.insert(list, f)
		end
	end
	return list
end

-- ---- 当たり ---------------------------------------------------------------------------------------------
-- 技を出した子の目の前の建物（いちばん近い 1 けん）
-- assist（ONBOARD-AIM-001）: はじめての体験の間だけ。向きを見ず、とどく距離を Config.ONBOARD.GIANT.ASSIST.REACH 倍にする
local function findBuilding(hrp: BasePart, technique: string, assist: boolean?)
	local pos = hrp.Position
	local look = flat(hrp.CFrame.LookVector)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	-- TOWN-REAL1X-002: 13 倍の体は、技のとどく距離も体の大きさの分のびる（体のはしから壁まで）。高さの帯も体の高さに合わせる
	local body = (hrp.Parent and hrp.Parent:IsA("Model")) and (hrp.Parent :: Model):GetScale() or 1
	local reach = C.REACH[technique] * S.BUILDING_REACH_RATIO * body
	local facing = S.FACING_DOT
	if assist then
		local A = Config.ONBOARD and Config.ONBOARD.GIANT and Config.ONBOARD.GIANT.ASSIST
		reach *= math.clamp(tonumber(A and A.REACH) or 1, 1, 3)
		facing = -1
	end
	-- まとめた建物（⑤）は、もとの四角それぞれで、とどくかを見る（はみ出した小さな建物の壁の前でも当たる）。
	-- TOWN-SMASH-TIMING-001: 式はクライアントの先読みと同じ TownSmashGeom.pick
	local best = TownSmashGeom.pick(TownSmashGeom.near(nearGrid, pos, reach), function(b)
		return b.boxes or { b }
	end, function(b)
		return b.down == true
	end, pos, look, reach, body, facing)
	if best and assist then
		-- 吹っ飛ぶ向きは、体の向きではなく、体から建物へ
		local to = flat(best.center - pos)
		if to.Magnitude > 0.01 then
			look = to.Unit
		end
	end
	return best, look
end

local function onSwing(attacker, technique)
	if not StreetFightService.isActive(attacker) or C.REACH[technique] == nil then
		return
	end
	local hrp = rootOf(attacker)
	if not hrp or not Arena.inTown(hrp.Position) then
		return
	end
	-- ONBOARD-AIM-001: はじめての体験の間（属性 GiantTry・サーバーの OnboardService だけが立てる）は、ねらいを助ける
	local A = Config.ONBOARD and Config.ONBOARD.GIANT and Config.ONBOARD.GIANT.ASSIST
	local assist = type(A) == "table" and A.ENABLED == true and attacker:GetAttribute("GiantTry") == true
	local b, look = findBuilding(hrp, technique, assist)
	if b then
		-- TOWN-GIANT-SMASH-001: 13 倍の体は、乗り物と同じく建物も 1 発。大きさはサーバーの SizeService が決める属性で見る（大きくなる途中は 1 倍あつかい）
		local scale = attacker:GetAttribute("BodyScale")
		local giant = S.GIANT_ONE_HIT == true and typeof(scale) == "number" and scale > 1 and attacker:GetAttribute("BodySizing") ~= true
		hitBuilding(b, look, hrp.Position, giant, attacker, nil, directCtx(attacker)) -- SMASH-CHAIN-001: A（吹っ飛んだ時だけ つながる）
		-- この技は建物に当たった（乗り物には使えない。番号を出さないので、照らし合わせる物もない）
		return
	end
	if origin == nil then
		return
	end
	local n = (swingCount[attacker] or 0) + 1
	swingCount[attacker] = n
	-- P2-RAPID-002（Codex P1）: 技ごとの番号で持つ（前は 1 人 1 件で、通信がおそいと前の技の「当たった」が次の技に上書きされて捨てられた）。
	-- CLAIM_WINDOW 秒をすぎた物と、CLAIM_PENDING をこえた古い物は捨てる
	local list = swings[attacker]
	if list == nil then
		list = {}
		swings[attacker] = list
	end
	local clock = os.clock()
	for k, sw in pairs(list) do
		if clock - sw.t > S.CLAIM_WINDOW or k <= n - (S.CLAIM_PENDING or 6) then
			list[k] = nil
		end
	end
	list[n] = { t = clock, technique = technique }
	-- TOWN-REAL1X-002: 13 倍の体は、とどく距離も大きさ倍
	Remotes.CombatEvent:FireClient(attacker, "townSwing", { n = n, reach = (C.REACH[technique] + S.VEHICLE_REACH_EXTRA) * bodyScale(attacker) })
end

local function finite(x: number): boolean
	return x == x and x > -1e6 and x < 1e6
end

-- クライアントの「この乗り物に当たった」を確かめる。どれかがおかしければ、何もしない
local function onClaim(player, n, kind, a, b, position)
	if typeof(n) ~= "number" or typeof(kind) ~= "string" or typeof(a) ~= "number" or typeof(position) ~= "Vector3" then
		return
	end
	if b ~= nil and typeof(b) ~= "number" then
		return
	end
	local now = os.clock()
	-- P2-RAPID-002（Codex P2）: 街の RAPID が OFF なら前と同じ 0.2 秒
	-- 街の RAPID が ON なら、間かくでなく 1 秒に CLAIM_PER_SECOND_RAPID 件まで（番号ごとに 1 回だけ使うので、短い間に続けて届いても捨てない）
	local rapid = TownScale.FIGHT and TownScale.FIGHT.RAPID
	if rapid and rapid.ENABLED == true then
		local cc = claimCount[player]
		if not cc or now - cc.t >= 1 then
			cc = { t = now, n = 0 }
			claimCount[player] = cc
		end
		cc.n += 1
		if cc.n > (S.CLAIM_PER_SECOND_RAPID or 12) then
			return
		end
	else
		if lastClaim[player] and now - lastClaim[player] < S.CLAIM_INTERVAL then
			return
		end
		lastClaim[player] = now
	end
	local list = swings[player]
	local sw = list and list[n]
	if not sw or now - sw.t > S.CLAIM_WINDOW then
		return
	end
	list[n] = nil -- 1 回の技に 1 回だけ（照らし合わせた番号だけを使う）
	if not StreetFightService.isActive(player) or not finite(position.X) or not finite(position.Y) or not finite(position.Z) then
		return
	end
	local hrp = rootOf(player)
	if not hrp or not Arena.inTown(hrp.Position) then
		return
	end
	-- TOWN-REAL1X-001: 乗り物の数字（1/13）でくらべる
	local reach = (C.REACH[sw.technique] + S.VEHICLE_REACH_EXTRA) * bodyScale(player) / TS -- TOWN-REAL1X-002: 13 倍の体は大きさ倍
	local VERTICAL = C.VERTICAL * bodyScale(player) / TS
	local me = toMini(hrp.Position)
	position = toMini(position)
	local dir = flat(position - me)
	dir = dir.Magnitude > 0.01 and dir.Unit or flat(hrp.CFrame.LookVector)
	a = math.floor(a)
	if kind == "road" then
		local road = nil
		for _, r in ipairs(roads) do
			if r.index == a then
				road = r
			end
		end
		local k = b and math.floor(b) or 0
		if not road or k < 1 or k > #road.vehicles then
			return
		end
		local half = vehicleLen(road.vehicles[k]) / 2
		if distToLine(road.line, position.X, position.Z) > S.ROAD_TOLERANCE then
			return -- 道すじの上にない
		end
		-- その番号の車が、サーバーの時計と待ち時間で出した位置で、申し出た位置の近くにいるか（ほかの番号の車を消せないように・Codex P1）
		local actual = roadVehicleCF(road, k, serverNow()).Position
		if flat(actual - position).Magnitude > half + S.ROAD_VEHICLE_SLACK or flat(actual - me).Magnitude > reach + half + S.ROAD_VEHICLE_SLACK then
			return
		end
		if flat(position - me).Magnitude > reach + half or vehicleGap("road", position.Y, me.Y, if road.vehicles[k] == "bus" then "bus" else "car", true) > VERTICAL then
			return -- とどかない
		end
		knockVehicle(string.format("road_%d_%d", a, k), position, dir, player)
	elseif kind == "rail" then
		local item = tracks[a]
		if not item then
			return
		end
		local near = math.huge
		for _, c in ipairs(trainCars(item, serverNow())) do
			near = math.min(near, flat(c - me).Magnitude + (vehicleGap("rail", c.Y, me.Y, if item.rail.look == "shinkansen" then "shinkansen" else "train") > VERTICAL + 3 / TS and 1e6 or 0))
		end
		if near > reach + item.rail.carLen / 2 + S.MOVING_TOLERANCE then
			return
		end
		knockVehicle(string.format("rail_%d", a), position, dir, player)
	elseif kind == "plane" then
		local pl = planes[a]
		if not pl then
			return
		end
		local p = planeAt(pl, serverNow())
		if flat(p - me).Magnitude > reach + math.max(pl.len, pl.span) / 2 + S.MOVING_TOLERANCE or vehicleGap("plane", p.Y, me.Y, "plane") > VERTICAL + 3 / TS then
			return
		end
		knockVehicle(string.format("plane_%d", a), position, dir, player)
	end
end

-- ---- 建物を見つける -----------------------------------------------------------------------------------------
local function loadBuildings(town: Model)
	local new = Town13Play.enabled()
	local layoutName = if new then "Town13SmashLayout" else "TownSmashLayout"
	local ok, Layout = pcall(function()
		return require(Shared:WaitForChild(layoutName, 10)) :: any
	end)
	if not ok or type(Layout) ~= "table" then
		warn("[TownSmashService] " .. layoutName .. " を読めない。建物はこわれない")
		return
	end
	local ox, oz = town:GetAttribute("OriginX"), town:GetAttribute("OriginZ")
	if typeof(ox) ~= "number" or typeof(oz) ~= "number" then
		return
	end
	local meshMode = town:GetAttribute("MeshMode") == true
	local visual = town:FindFirstChild("Visual")
	local brk = visual and visual:FindFirstChild("Breakables")
	if meshMode and not brk and not new then
		-- 古い見た目（建物がエリアの大きなメッシュの中にある）。1 けんだけ消せないので、メッシュの建物はこわれない（④ で外す。海の家・お店・屋台・乗り物はこわれる）
		warn("[TownSmashService] Assets.FukuokaTown.Breakables が無い（assets/studio/build_fukuoka_town.luau を流し直す）。メッシュの建物はこわれない")
	end
	-- ① 見た目のメッシュ（Brk_<id>・Brk_<id>_Glass・Brk_<id>_Lm/_Lk・Night_Brk_<id>）を id ごとに分ける
	local meshesOf = {}
	-- 新しい街では、Visual の中のどこにあってもよい（TOWN-019 の組み立てがフォルダを決める）
	local meshFolders = if new then { "" } else { "Breakables", "BreakablesBaked" }
	for _, folderName in ipairs(meshFolders) do
		local f = if folderName == "" then visual else visual and visual:FindFirstChild(folderName)
		if f then
			for _, p in ipairs(f:GetDescendants()) do
				if p:IsA("BasePart") then
					local n = string.gsub(p.Name, "_%d+$", "")
					local night = string.find(n, "^Night_Brk_") ~= nil
					n = string.gsub(n, "^Night_", "")
					n = string.gsub(n, "_Glass$", "")
					n = string.gsub(n, "_L[mk]$", "")
					local id = string.match(n, "^Brk_(.+)$")
					if not id and new then
						-- 新しい街: こわせる建物が Model（Visual/Breakables/Brk_<id> など・TOWN-020 PR #178）で、中の部品の名前がちがうとき。
						-- 上へたどって、いちばん近い Brk_<id> / Night_Brk_<id> の名前の入れ物の id にする
						local up = p.Parent
						while up and up ~= f do
							local un = string.gsub(up.Name, "_%d+$", "")
							local unight = string.find(un, "^Night_Brk_") ~= nil
							local uid = string.match((string.gsub(un, "^Night_", "")), "^Brk_(.+)$")
							if uid then
								id = uid
								night = night or unight or string.find(p.Name, "^Night_") ~= nil
								break
							end
							up = up.Parent
						end
					end
					if id then
						meshesOf[id] = meshesOf[id] or { main = {}, glass = {}, night = {} }
						local list = if night then meshesOf[id].night elseif string.find(p.Name, "_Glass_") then meshesOf[id].glass else meshesOf[id].main
						table.insert(list, p)
					end
				end
			end
		end
	end
	local nightFolder = visual and visual:FindFirstChild("Night")
	nightRef = nightFolder and nightFolder:FindFirstChildWhichIsA("BasePart", true) or nil

	-- ② 建物の四角（Roblox の位置）。街の座標 z は Roblox の -Z
	local defs = table.clone(Layout.buildings)
	-- 新しい街では、Luau だけの建物（海の家）は Town13SmashLayout.json に入っている（gen-town13-smash.py が Town13Play から入れる）ので足さない。
	-- 前は 2 回足して、後の見た目なしの方が ④ で外れ、id ごと消えていた（TOWN-019 の Studio の Play で見つけた 2026-12-01）
	for _, d in ipairs((if new then {} else S.EXTRA_BUILDINGS) or {}) do
		table.insert(defs, d)
	end
	local seenIds = {}
	for _, d in ipairs(defs) do
		-- 同じ id が 2 つあれば、あとの方は使わない（見た目と当たりが 2 つに分かれて、片方が外れるときに id ごと消えるため）
		if seenIds[d.id] then
			warn("[TownSmashService] 同じ id の建物が 2 つある（あとの方を使わない）: " .. tostring(d.id))
			continue
		end
		seenIds[d.id] = true
		local hx, hz = (d.x1 - d.x0) / 2, (d.z1 - d.z0) / 2
		local cx, cz = Town13Map.shift((d.x0 + d.x1) / 2, (d.z0 + d.z1) / 2) -- TOWN-RELAYOUT: 地区ごとに動かした場所
		-- TOWN-REAL1X-001: 建物の四角は世界の数字（S 倍）
		hx, hz = hx * TS, hz * TS
		local center = Vector3.new(ox + cx * TS, d.y0 * TS, oz - cz * TS)
		local top = d.y1 * TS
		-- TOWN-SIZE-001: 実物の大きさにそろえた建物（FukuokaTown.fitRealSize が属性 Fit_<id> に f）は、四角も足もとを中心に f 倍
		local fit = town:GetAttribute("Fit_" .. tostring(d.id))
		if typeof(fit) == "number" and fit > 0 then
			hx, hz = hx * fit, hz * fit
			top = d.y0 * TS + (d.y1 - d.y0) * TS * fit
		end
		local b = {
			def = d, center = center, hx = hx, hz = hz, top = top, area = hx * hz * 4,
			visuals = {}, nights = {}, colliders = {}, guis = {}, hp = S.BUILDING_HITS, down = false, saved = {},
		}
		local m = meshesOf[d.id]
		if m then
			for _, p in ipairs(m.main) do
				table.insert(b.visuals, p) -- 点滅は前から 4 つまでなので、本体を先に
			end
			for _, p in ipairs(m.glass) do
				table.insert(b.visuals, p)
			end
			for _, p in ipairs(m.night) do
				table.insert(b.nights, p)
			end
		end
		buildings[d.id] = b
		table.insert(buildingList, b)
	end

	-- ②' くり返し部品のお店と屋台（Visual.Props の中の Model。1 つ ＝ 1 けん。部品はそのまま見た目・かたい部品は当たり）
	local props = visual and visual:FindFirstChild("Props")
	local propCount = {}
	if props then
		for _, mdl in ipairs(props:GetChildren()) do
			local label = (S.PROP_BUILDINGS or {})[mdl.Name]
			if label and mdl:IsA("Model") then
				propCount[mdl.Name] = (propCount[mdl.Name] or 0) + 1
				local id = string.format("prop_%s_%d", mdl.Name, propCount[mdl.Name])
				local cf, size = mdl:GetBoundingBox()
				local hx = (math.abs(cf.RightVector.X) * size.X + math.abs(cf.LookVector.X) * size.Z) / 2
				local hz = (math.abs(cf.RightVector.Z) * size.X + math.abs(cf.LookVector.Z) * size.Z) / 2
				local b = {
					def = { id = id, label = label }, center = Vector3.new(cf.Position.X, cf.Position.Y - size.Y / 2, cf.Position.Z),
					hx = hx, hz = hz, top = cf.Position.Y + size.Y / 2, area = hx * hz * 4,
					visuals = {}, nights = {}, colliders = {}, guis = {}, hp = S.BUILDING_HITS, down = false, saved = {}, prop = true,
				}
				for _, p in ipairs(mdl:GetDescendants()) do
					if p:IsA("BasePart") then
						if string.find(p.Name, "^Night_") then
							table.insert(b.nights, p)
						else
							if p.Transparency < 1 then
								table.insert(b.visuals, p)
							end
							if p.CanCollide then
								table.insert(b.colliders, p)
							end
						end
					end
				end
				buildings[id] = b
				table.insert(buildingList, b)
			end
		end
	end

	-- ②'' TOWN-SMASH-ALL-003（Ryota 2026-12-15「神社仏閣以外のすべての建物は吹っ飛ばせるようにしてください」）:
	--   一覧（Town13SmashLayout.json）の外で、あとから足した区画の建物（名所 100・モール・柳橋の市場・博多の商店街・天神の美術館など）。
	--   それぞれの区画のモジュールが、こわせる建物の部品に属性 TownId = id と Smashable = true を付ける（どれをこわせるかは区画のモジュールが決める。
	--   神社・お寺・山・公園・橋には付けない）。ここでは Smashable のある id ごとに、街の中の同じ TownId の部品を全部集める:
	--   当たりのある部品 → 当たり・見えている部品 → 見た目・Night_ の部品 → 夜の灯り。四角は当たりの部品ごと（無ければ見た目の部品ごと）の足もとの四角
	--   （実寸の街の大きさにしたあとの本当の位置から出すので、TS や地区のずらしは足さない）。決め方（10 発・5 分・中に人がいれば待つ）は前と同じ
	local dynamic = {}
	if new then
		local labels = {}
		local partsOf = {}
		for _, p in ipairs(town:GetDescendants()) do
			if p:IsA("BasePart") then
				local id = p:GetAttribute("TownId")
				if typeof(id) == "string" then
					if p:GetAttribute("Smashable") == true then
						labels[id] = id
					end
					partsOf[id] = partsOf[id] or {}
					table.insert(partsOf[id], p)
				end
			end
		end
		local function boxOf(p: BasePart)
			local cf, size = p.CFrame, p.Size
			local rx, up, rz = cf.RightVector, cf.UpVector, cf.LookVector
			local ex = math.abs(rx.X) * size.X / 2 + math.abs(up.X) * size.Y / 2 + math.abs(rz.X) * size.Z / 2
			local ey = math.abs(rx.Y) * size.X / 2 + math.abs(up.Y) * size.Y / 2 + math.abs(rz.Y) * size.Z / 2
			local ez = math.abs(rx.Z) * size.X / 2 + math.abs(up.Z) * size.Y / 2 + math.abs(rz.Z) * size.Z / 2
			local pos = p.Position
			return pos.X - ex, pos.X + ex, pos.Y - ey, pos.Y + ey, pos.Z - ez, pos.Z + ez
		end
		for id, label in pairs(labels) do
			if buildings[id] then
				warn("[TownSmashService] Smashable の id が一覧の建物と同じ（一覧のほうを使う）: " .. id)
				continue
			end
			local b = {
				def = { id = id, label = label }, visuals = {}, nights = {}, colliders = {}, guis = {},
				hp = S.BUILDING_HITS, down = false, saved = {}, dynamic = true,
			}
			for _, p in ipairs(partsOf[id]) do
				if string.find(p.Name, "^Night_") then
					table.insert(b.nights, p)
					continue
				end
				if p.CanCollide then
					table.insert(b.colliders, p)
				end
				if p.Transparency < 1 then
					table.insert(b.visuals, p)
					for _, g in ipairs(p:GetDescendants()) do
						if g:IsA("SurfaceGui") or g:IsA("BillboardGui") or g:IsA("Light") or g:IsA("ParticleEmitter") then
							table.insert(b.guis, g)
							b.saved[g] = (g :: any).Enabled
						end
					end
				end
			end
			-- 本体を先に（点滅は前から 4 つまで）: 大きい見た目の部品から
			table.sort(b.visuals, function(p, q)
				return p.Size.Magnitude > q.Size.Magnitude
			end)
			local shapes = if #b.colliders > 0 then b.colliders else b.visuals
			local x0, x1, y0, y1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
			local boxes = {}
			for _, p in ipairs(shapes) do
				local a0, a1, c0, c1, d0, d1 = boxOf(p)
				x0, x1, y0, y1, z0, z1 = math.min(x0, a0), math.max(x1, a1), math.min(y0, c0), math.max(y1, c1), math.min(z0, d0), math.max(z1, d1)
			end
			for _, p in ipairs(shapes) do
				local a0, a1, c0, c1, d0, d1 = boxOf(p)
				-- 地面の高さのうすい板（高さ 0.6 studs×TS 未満で、建物のいちばん下から 0.6×TS 以内の床・台）は、たたく四角にしない
				-- （何もない床の上で当たらないように）。高い所のうすい屋根（柳橋の市場の屋根など）は四角にする
				-- （TOWN-SMASH-ALL-004・Codex PR #382 P2: 屋根の上からなぐっても当たらなかった）
				local thinFloor = c1 - c0 < 0.6 * TS and c0 <= y0 + 0.6 * TS
				if not thinFloor then
					table.insert(boxes, { center = Vector3.new((a0 + a1) / 2, c0, (d0 + d1) / 2), hx = (a1 - a0) / 2, hz = (d1 - d0) / 2, top = c1 })
				end
			end
			if #boxes == 0 then
				-- 低い物だけでできた建物（長浜の屋台は当たりが高さ 3.6 studs だけ）は、うすい板の線で全部外れるので、高さを見ずに四角にする
				for _, p in ipairs(shapes) do
					local a0, a1, c0, c1, d0, d1 = boxOf(p)
					table.insert(boxes, { center = Vector3.new((a0 + a1) / 2, c0, (d0 + d1) / 2), hx = (a1 - a0) / 2, hz = (d1 - d0) / 2, top = c1 })
				end
			end
			if #shapes == 0 or #boxes == 0 then
				warn("[TownSmashService] Smashable の建物に形が無い（こわれない）: " .. id)
				continue -- 形が無い（メッシュも当たりもまだ無い）
			end
			b.center = Vector3.new((x0 + x1) / 2, y0, (z0 + z1) / 2)
			b.hx, b.hz, b.top = (x1 - x0) / 2, (z1 - z0) / 2, y1
			b.area = b.hx * b.hz * 4
			if #boxes > 1 then
				b.boxes = boxes
			end
			buildings[id] = b
			dynamic[id] = true
			table.insert(buildingList, b)
		end
	end
	TownSmashService._dynamic = dynamic

	-- ③ Luau の部品（エリアのフォルダの中）を、それがすっぽり入るいちばん小さな四角の建物に割り当てる。
	--    当たりあり → 消えているあいだ当たりなし。見えている部品（メッシュの街の看板・メッシュの無い街の箱）→ 消す。
	--    地面に近いうすい板（床・歩道）は割り当てない（消すと足もとが抜ける）
	local MARGIN_CENTER, MARGIN_FIT = 0.8 * TS, 1.6 * TS -- TOWN-REAL1X-001: 部品の割り当てのゆとりも S 倍
	local areas = {}
	if new then
		-- 新しい街: Town13Play.SMASH.AREAS（nil なら、見た目・行事・絵地図・景色・浜の遊びのほかの、全部の子フォルダ）
		local names = Town13Play.SMASH.AREAS
		for _, child in ipairs(town:GetChildren()) do
			local pick = if names then table.find(names, child.Name) ~= nil else not Town13Play.SMASH.SKIP[child.Name]
			if pick and (child:IsA("Folder") or child:IsA("Model")) then
				table.insert(areas, child)
			end
		end
	else
		for _, areaName in ipairs({ "Plaza", "Tenjin", "Hakata", "OhoriMomochi", "DazaifuHoman" }) do
			local area = town:FindFirstChild(areaName)
			if area then
				table.insert(areas, area)
			end
		end
	end
	for _, area in ipairs(areas) do
		for _, p in ipairs(area:GetDescendants()) do
			if not p:IsA("BasePart") then
				continue
			end
			-- 新しい街: 当たりの部品に属性 TownId があれば、その id の建物に入れる（四角の計算より先・TOWN-019 の Colliders）
			local townId = if new then p:GetAttribute("TownId") else nil
			if typeof(townId) == "string" then
				local owner = buildings[townId]
				if owner and not owner.dynamic then -- ②'' の建物は、もう全部集めてある
					if p.CanCollide then
						table.insert(owner.colliders, p)
					end
					if p.Transparency < 1 then
						table.insert(owner.visuals, p)
					end
				end
				continue -- id の建物がこわれない物（五重の塔など）なら、どこにも入れない
			end
			local cf, size = p.CFrame, p.Size
			-- 回った部品の、水平の半分の大きさ（AABB）
			local rx, rz = cf.RightVector, cf.LookVector
			local up = cf.UpVector
			local ex = math.abs(rx.X) * size.X / 2 + math.abs(up.X) * size.Y / 2 + math.abs(rz.X) * size.Z / 2
			local ez = math.abs(rx.Z) * size.X / 2 + math.abs(up.Z) * size.Y / 2 + math.abs(rz.Z) * size.Z / 2
			local ey = math.abs(rx.Y) * size.X / 2 + math.abs(up.Y) * size.Y / 2 + math.abs(rz.Y) * size.Z / 2
			local pos = p.Position
			local visible = p.Transparency < 1
			if not p.CanCollide and not visible then
				continue
			end
			local best = nil
			for _, b in ipairs(buildingList) do
				if b.dynamic then
					continue -- ②'' の建物は、TownId の付いた部品だけ（ほかの区画の看板・木を四角で拾わない）
				end
				local rel = pos - b.center
				if pos.Y + ey <= b.center.Y + 0.35 * TS or pos.Y < b.center.Y - 1 * TS or pos.Y - ey > b.top + 2 * TS then
					continue
				end
				if math.abs(rel.X) <= b.hx + MARGIN_CENTER and math.abs(rel.Z) <= b.hz + MARGIN_CENTER
					and math.abs(rel.X) + ex <= b.hx + MARGIN_FIT and math.abs(rel.Z) + ez <= b.hz + MARGIN_FIT then
					if best == nil or b.area < best.area then
						best = b
					end
				end
			end
			if best then
				if p.CanCollide then
					table.insert(best.colliders, p)
				end
				if visible then
					table.insert(best.visuals, p)
					for _, g in ipairs(p:GetDescendants()) do
						if g:IsA("SurfaceGui") or g:IsA("BillboardGui") or g:IsA("Light") or g:IsA("ParticleEmitter") then
							table.insert(best.guis, g)
							best.saved[g] = (g :: any).Enabled
						end
					end
				end
			end
		end
	end

	-- ④ 見た目が無い建物は、こわれない。メッシュの街で Brk_<id> が無い物（前の版のメッシュ＝建物がエリアの大きなメッシュの中）も、
	--    看板だけ消えて建物が残るので、こわれない（luau = true とくり返し部品は、Luau・部品がそのまま見た目）
	local kept, missing = {}, {}
	for _, b in ipairs(buildingList) do
		local hasLook = #b.visuals > 0
		-- 新しい街では、メッシュがまだ無い建物も、TOWN-019 が色つきで見せる当たり（TownId）が見た目なので、こわせる（見た目が何も無いときだけ外す）
		if meshMode and not new and not b.prop and b.def.luau ~= true and meshesOf[b.def.id] == nil then
			hasLook = false
		end
		if hasLook then
			for _, p in ipairs(b.visuals) do
				b.saved[p] = { t = p.Transparency, s = p.CastShadow }
			end
			table.insert(kept, b)
		else
			buildings[b.def.id] = nil
			table.insert(missing, b.def.id)
		end
	end
	buildingList = kept
	for _, id in ipairs(missing) do
		dynamic[id] = nil -- ④ で外れた ②'' の建物は、_dynamic にも残さない
	end
	if #missing > 0 then
		warn(string.format("[TownSmashService] 見た目が見つからない建物 %d けん（こわれない）: %s", #missing, table.concat(missing, " ", 1, math.min(#missing, 12))))
	end

	-- ⑤ 大きな建物の中に半分以上かくれている小さな建物（例: 博多駅の中の低いビル hk002）は、大きな建物といっしょに 1 けんにする。
	--    別々だと、大きな建物だけ吹っ飛んだあと、中にかくれていた形と当たりの箱がずれて、何もない所でぶつかる（Studio で確認 2026-11-30）
	table.sort(buildingList, function(p, q)
		return p.area > q.area
	end)
	local merged, mergedNames = {}, {}
	for i, small in ipairs(buildingList) do
		local host = nil
		for j = 1, i - 1 do
			local big = buildingList[j]
			-- ②'' の建物（名所など・四角が広い）は、まとめる側にもまとめられる側にもしない（区画がほかの建物と重ならないように置いてある）
			if not merged[big] and not big.dynamic and not small.dynamic then
				local ix = math.min(small.center.X + small.hx, big.center.X + big.hx) - math.max(small.center.X - small.hx, big.center.X - big.hx)
				local iz = math.min(small.center.Z + small.hz, big.center.Z + big.hz) - math.max(small.center.Z - small.hz, big.center.Z - big.hz)
				if ix > 0 and iz > 0 and ix * iz >= small.area * 0.5 and small.top <= big.top + 1 then
					host = big
					break
				end
			end
		end
		if host then
			merged[small] = true
			host.boxes = host.boxes or { { center = host.center, hx = host.hx, hz = host.hz, top = host.top } }
			table.insert(host.boxes, { center = small.center, hx = small.hx, hz = small.hz, top = small.top })
			for _, key in ipairs({ "visuals", "nights", "colliders", "guis" }) do
				for _, x in ipairs(small[key]) do
					table.insert(host[key], x)
				end
			end
			for k, v in pairs(small.saved) do
				host.saved[k] = v
			end
			buildings[small.def.id] = nil
			table.insert(mergedNames, small.def.id .. "→" .. host.def.id)
		end
	end
	local rest = {}
	for _, b in ipairs(buildingList) do
		if not merged[b] then
			table.insert(rest, b)
		end
	end
	buildingList = rest
	TownSmashService._merged = mergedNames
end

-- TOWN-REALMAP-001: 地図どおりの街の建物。見た目の部品がそのまま当たりにもなっている（夜の窓・看板の部品は無い）
local function loadRealCity()
	local all = table.clone(RealCity.buildings())
	table.move(RealAreas.buildings(), 1, #RealAreas.buildings(), #all + 1, all)
	for _, r in ipairs(all) do
		RealCity.breathe()
		local q = r.boxes[1]
		local top = q.top
		for _, x in ipairs(r.boxes) do
			top = math.max(top, x.top)
		end
		local b = {
			def = { id = r.id }, real = true, center = q.center, hx = q.hx, hz = q.hz, ax = q.ax, top = top, area = q.hx * q.hz * 4,
			boxes = r.boxes, visuals = r.parts, nights = {}, colliders = r.colliders, guis = {},
			hp = S.BUILDING_HITS, down = false, saved = {},
		}
		if r.cell == "area" then -- 別エリアの建物は今までの街の部品（すき通った窓がある）なので、もどす時のもとの見え方を覚える
			for _, p in ipairs(b.visuals) do
				b.saved[p] = { t = p.Transparency, s = p.CastShadow }
			end
		end
		buildings[r.id] = b
		table.insert(buildingList, b)
	end
end

onBuildingChanged = function(b)
	if b.real then
		RealCity.changed(b.def.id, function(id: string): boolean
			local x = buildings[id]
			return x ~= nil and x.down
		end)
	end
end

function TownSmashService.init()
	if not (S and S.ENABLED == true and Config.FUKUOKA_TOWN.ENABLED and Config.FUKUOKA_TOWN.STREET.ENABLED) then
		return
	end
	local world = Workspace:FindFirstChild("SmashWorld")
	local town = world and world:FindFirstChild("FukuokaTown")
	if not (town and town:IsA("Model")) then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "TownSmashState"
	f.Parent = ReplicatedStorage
	state = f
	local real = RealCity.enabled() and town:GetAttribute("RealMap") == true -- TOWN-REALMAP-001
	if loadTraffic() then
		-- 車とバスの待ち時間を数える（クライアントの TownTraffic と同じ 0.1 秒ごと）
		task.spawn(function()
			local last = os.clock()
			while true do
				task.wait(0.1)
				local t = os.clock()
				-- TOWN-VEHICLE-SIZE-001: 乗り物でふっとぶ 1 倍の子では、車も電車も止まらない（ほかの体では前と同じく止まる）。
				-- 属性 TrafficBump はクライアントの TownTraffic が見る（自分の画面でも、その子の前で車を止めない）
				local roots, bumpable = {}, {}
				for _, plr in ipairs(Players:GetPlayers()) do
					local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
					local bump = canBump(plr)
					if plr:GetAttribute("TrafficBump") ~= (if bump then true else nil) then
						plr:SetAttribute("TrafficBump", if bump then true else nil)
					end
					if bump then
						table.insert(bumpable, plr)
					elseif hrp and hrp:IsA("BasePart") then
						table.insert(roots, toMini(hrp.Position))
					end
				end
				updateRoadDelays(t - last, roots)
				updateTrainDelays(t - last, roots)
				bumpPlayers(bumpable)
				last = t
			end
		end)
	end
	if real then
		loadRealCity()
	else
		loadBuildings(town)
	end
	f:SetAttribute("Buildings", #buildingList)
	for _, b in ipairs(buildingList) do
		if real then
			RealCity.breathe() -- 約 35,500 けん
		end
		TownSmashGeom.addToGrid(nearGrid, b, boxesOf(b))
		addToGrid(b) -- SMASH-CHAIN-001: 飛んでいる体の近くのビルだけを見るための ますの表
	end
	-- TOWN-SMASH-TIMING-001: クライアントが「当たった瞬間」に先に吹っ飛ばして見せられるよう、こわせる建物の四角と見た目の部品の印を配る。
	-- 決めるのはサーバーのまま（クライアントはサーバーの「吹っ飛んだ」が来なければ見た目をもどす）。四角は世界の数字（S 倍ずみ）
	local list = {}
	for _, b in ipairs(if real then {} else buildingList) do -- 地図の街の四角は、RealCity がますごとに配る
		local boxes = {}
		for _, q in ipairs(b.boxes or { b }) do
			table.insert(boxes, { q.center.X, q.center.Y, q.center.Z, q.hx, q.hz, q.top })
		end
		table.insert(list, { id = b.def.id, b = boxes })
		for _, p in ipairs(b.visuals) do
			if p.Parent then
				p:SetAttribute("SmashId", b.def.id)
			end
		end
	end
	local boxesValue = Instance.new("StringValue")
	boxesValue.Name = "Boxes"
	boxesValue.Value = HttpService:JSONEncode(list)
	boxesValue.Parent = f
	SmashCombatService.onSwing(onSwing)
	-- SMASH-CHAIN-001（C）: ふっとんで飛んでいる子の体の前に、こわせるビルがあれば吹っ飛ばす（街の中だけ・1 倍も 13 倍も）。
	-- 1 回のふっとびを 1 回のきっかけにする（体が当たったビルも入れて MAX けん）。体の前を見るのは ますの表の近くのビルだけ
	if chainOn("PLAYER") then
		local probeParams = RaycastParams.new()
		probeParams.FilterType = Enum.RaycastFilterType.Exclude
		probeParams.RespectCanCollide = true
		SmashCombatService.setFlightProbe(function(fighter, hrp: BasePart, f, speed: number): boolean
			if f.chainCtx == false or not Arena.inTown(hrp.Position) then
				return false
			end
			if f.chainCtx == nil then
				local by = f.by
				if typeof(by) ~= "Instance" or not by:IsA("Player") or by.Parent ~= Players then
					by = nil
				end
				f.chainCtx = TownSmashService.newBodyChain("PLAYER", by) or false
				if f.chainCtx == false then
					return false
				end
			end
			local ctx = f.chainCtx -- のこりの数は bodyHit が見る（数が 0 でも、同じきっかけが選んでおいたビルには当たってよい）
			local char = hrp.Parent
			local scale = if char and char:IsA("Model") then char:GetScale() else 1
			local r = (CH.BODY_RADIUS or 1.6) * scale
			local ahead = math.max(speed, 0) * (CH.PROBE_SECONDS or 0.08) + r
			local pos = hrp.Position
			local id, at, free = TownSmashService.firstInPath(pos, f.dir, ahead, r, pos.Y - 3 * scale, pos.Y + 3 * scale, ctx)
			if not id or not free then
				return false -- 手前のビルがこわせない（ほかの予約など）: ふつうのかべとして止まる（wallAhead）
			end
			-- ビルより手前に、こわれないかべ（神社・橋など）があれば、かべの向こうのビルはこわさない（Codex P2）
			local flatDir = Vector3.new(f.dir.X, 0, f.dir.Z)
			if flatDir.Magnitude > 0.01 then
				probeParams.FilterDescendantsInstances = { char or hrp }
				local hit = Workspace:Raycast(pos, flatDir.Unit * (at + r), probeParams)
				if hit and math.abs(hit.Normal.Y) < 0.5 then
					local mine = false
					for _, p in ipairs(TownSmashService.solidPartsOf(id)) do
						if hit.Instance == p or hit.Instance:IsDescendantOf(p) then
							mine = true
							break
						end
					end
					if not mine then
						return false -- いちばん手前はほかのかべ: 前と同じく wallAhead で止まる
					end
				end
			end
			return TownSmashService.bodyHit(ctx, id, f.dir)
		end)
	end
	Remotes.TownSmash.OnServerEvent:Connect(onClaim)
	Players.PlayerRemoving:Connect(function(player)
		swings[player], swingCount[player], lastClaim[player], bumpedAt[player] = nil, nil, nil, nil
		claimCount[player] = nil -- P2-RAPID-002
	end)
end

-- ONBOARD-GIANT-001: near から maxDist の中の、こわれていない建物（近い順）。
-- { id, center（足もとのまん中）, boxes = { { center, hx, hz, top } } }。中身は写し（こちらの表は変えさせない）
function TownSmashService.standingNear(near: Vector3, maxDist: number)
	local list = {}
	for _, b in ipairs(TownSmashGeom.near(nearGrid, near, maxDist)) do
		local d = flat(b.center - near).Magnitude
		if not b.down and d <= maxDist then
			local boxes = {}
			for _, q in ipairs(b.boxes or { b }) do
				table.insert(boxes, { center = q.center, hx = q.hx, hz = q.hz, top = q.top, ax = q.ax })
			end
			table.insert(list, { id = b.def.id, center = b.center, boxes = boxes, dist = d })
		end
	end
	table.sort(list, function(a, c)
		return a.dist < c.dist
	end)
	return list
end

-- NEXT-RING-001（Codex P1）: id の建物がまだ立っているなら、near からそのまん中までの距離（こわれた・無いなら nil）。
-- 建物の表（buildings[id]）を 1 回引くだけ（GuideRingService が 0.5 秒ごとに「今の輪のビルはそのままでよいか」を見る）
function TownSmashService.standingDist(id: string, near: Vector3): number?
	local b = buildings[id]
	if not b or b.down then
		return nil
	end
	return flat(b.center - near).Magnitude
end

-- NEXT-RING-001（Codex P1/P2）: near にいちばん近い、こわれていない建物を 1 回の見回りでえらぶ（表を作らない・並べかえない）。
-- 輪を付けかえるときだけ呼ぶ。戻り値: id と、輪を出す当たりの箱（center/hx/hz/top）。無ければ nil。距離は建物のまん中まで（standingNear と同じ）
function TownSmashService.nearestStanding(near: Vector3, maxDist: number)
	local best, bestD = nil, math.huge
	-- TOWN-REALMAP-001: 近くから順に広げて見る（r の中で見つかれば、それより近い建物は外に無い）
	local r = math.min(400, maxDist)
	while true do
		for _, b in ipairs(TownSmashGeom.near(nearGrid, near, r)) do
			if not b.down then
				local d = flat(b.center - near).Magnitude
				if d <= r and d < bestD then
					best, bestD = b, d
				end
			end
		end
		if best or r >= maxDist then
			break
		end
		r = math.min(r * 3, maxDist)
	end
	if not best then
		return nil
	end
	-- 当たりの箱がいくつもある建物は、いちばん低い箱と同じ高さ（GUIDE_BASE_GAP 以内）から始まる箱の中で、
	-- near にいちばん近い箱（足もとの四角までの距離）に輪を出す。高い所の屋根の箱には出さない（輪は箱の下の面に出るので、空中に出てしまう）
	local list = best.boxes or { best }
	local low = math.huge
	for _, q in ipairs(list) do
		low = math.min(low, q.center.Y)
	end
	local box, boxD = nil, math.huge
	for _, q in ipairs(list) do
		if q.center.Y <= low + GUIDE_BASE_GAP then
			local d = TownSmashGeom.toEdge(q, near).Magnitude
			if d < boxD then
				box, boxD = q, d
			end
		end
	end
	return { id = best.def.id, dist = bestD, center = box.center, hx = box.hx, hz = box.hz, top = box.top, ax = box.ax }
end

-- STORE-GYMS-001: お店のジムのビルは、神さま・大はにわにはふみつぶされない（ワープで着いた時にジムが無くならないように）。子の技ではこわれる
local KEEP: { [string]: boolean } = {}
for _, id in ipairs(Config.STORE_GYMS.KEEP) do
	KEEP[id] = true
end

-- TOWN-GIANT-001: center（世界の位置）から半径 radius の円にかかる、こわれていない建物を全部 1 回で吹っ飛ばす（街の大はにわがふみつぶす）。
-- だれの手がらにもならない（attacker = nil）。もどり方・知らせ方は子が吹っ飛ばしたときと同じ。戻り値: 吹っ飛ばした数
function TownSmashService.smashAround(center: Vector3, radius: number, dir: Vector3): number
	local n = 0
	for _, b in ipairs(TownSmashGeom.near(nearGrid, center, radius)) do
		if not b.down and not KEEP[b.def.id] then
			for _, q in ipairs(b.boxes or { b }) do
				if TownSmashGeom.toEdge(q, center).Magnitude <= radius then
					hitBuilding(b, dir, nil, true, nil)
					n += 1
					break
				end
			end
		end
	end
	return n
end

-- RUSH-BLAST-001: だれかが今たたいている途中の建物か（1 倍の子は何回もたたいてこわす）
beingHit = function(b): boolean
	return b.lastHit ~= nil and b.hp < S.BUILDING_HITS and os.clock() - b.lastHit <= S.RESET
end

-- RUSH-BLAST-001: id の建物（こわれていてもよい）のまん中から radius の中に、はしがかかる、立っている建物の id を近い順に max こまで返す。
-- skip(まん中) が true の建物と、だれかがたたいている途中の建物（Codex A1 P2）は入れない
function TownSmashService.around(id: string, radius: number, max: number, skip: ((Vector3) -> boolean)?): { string }
	local from = buildings[id]
	if not from then
		return {}
	end
	local found = {}
	for _, b in ipairs(TownSmashGeom.near(nearGrid, from.center, radius)) do
		if b ~= from and not b.down and not beingHit(b) then
			local near = math.huge
			for _, q in ipairs(b.boxes or { b }) do
				near = math.min(near, TownSmashGeom.toEdge(q, from.center).Magnitude)
			end
			if near <= radius and not (skip and skip(b.center)) then
				table.insert(found, { id = b.def.id, d = near })
			end
		end
	end
	table.sort(found, function(a, c)
		return a.d < c.d
	end)
	local list = {}
	for i = 1, math.min(max, #found) do
		list[i] = found[i].id
	end
	return list
end

-- RUSH-BLAST-001: id の建物を、fromId の建物から外へ 1 回で吹っ飛ばす。だれの手がらにもならない（smashAround と同じ）。
-- もう こわれている・skip に当たる・だれかがたたいている途中なら、何もしないで false（えらんだ時から変わっていないかを、こわす直前にも見る・Codex A1 P1）
function TownSmashService.blastOne(id: string, fromId: string, respawn: number, skip: ((Vector3) -> boolean)?): boolean
	local b, from = buildings[id], buildings[fromId]
	if not b or not from or b.down or beingHit(b) or (skip and skip(b.center)) then
		return false
	end
	local out = flat(b.center - from.center)
	hitBuilding(b, if out.Magnitude > 0.01 then out.Unit else Vector3.xAxis, nil, true, nil, respawn)
	return true
end

-- ONBOARD-GIANT-001: その建物が今こわれているか（無い id は true）
function TownSmashService.isBuildingDown(id: string): boolean
	local b = buildings[id]
	return b == nil or b.down == true
end

-- SMASH-CHAIN-001 テスト用（Studio・QA-015）: 新しいきっかけ 20 件の { kind（BUILDING / GOD / PLAYER）, n（こわれたビルの数）, left, owner } と、今飛んでいる写しの数
function TownSmashService._chainDebug()
	local list = {}
	for _, c in ipairs(chainRecent) do
		table.insert(list, { kind = c.kind, n = c.n, left = c.left, owner = c.owner })
	end
	return { recent = list, copies = chainCopies }
end

-- テスト用（Studio のコマンドバー・MCP）: 状態を見る
function TownSmashService._debug()
	local list = {}
	for id, b in pairs(buildings) do
		table.insert(list, string.format("%s hp=%d down=%s visuals=%d nights=%d colliders=%d guis=%d", id, b.hp, tostring(b.down), #b.visuals, #b.nights, #b.colliders, #b.guis))
	end
	table.sort(list)
	return { buildings = list, merged = TownSmashService._merged, roads = #roads, tracks = #tracks, planes = #planes }
end

return TownSmashService
