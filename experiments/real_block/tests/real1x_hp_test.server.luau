-- TOWN-REAL1X-002 の 3 人の確かめ（ゲームの place で StudioTestService:ExecuteMultiplayerTestAsync(3, "real1x-hp") のときだけ動く）。
-- 使うときだけ ServerScriptService に Script「Real1xHpTest」として入れ、real1x_hp_test.client.luau を
-- StarterPlayerScripts に LocalScript「Real1xHpTestClient」として入れる。保存の前に 2 つとも消す（Rojo の外の場所なので同期されない）。
-- 技・着け外し・大きさは、クライアントの LocalScript から本物の Remote で送らせる（サーバーの確かめを通す）。
-- サーバーがするのは、置き直すことと、結果を読むことだけ。結果は EndTest で Edit 側へ返る（とちゅうは ServerStorage.Real1xHpLog）。
-- 2026-12-13 に 17 項目すべて PASS（PR #343）。
local StudioTestService = game:GetService("StudioTestService")
if StudioTestService:GetTestArgs() ~= "real1x-hp" then
	return
end
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local SmashCombatService = require(Server:WaitForChild("SmashCombatService"))
local StreetFightService = require(Server:WaitForChild("StreetFightService"))
local Arena = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arena"))

local cmd = Instance.new("RemoteEvent")
cmd.Name = "Real1xHpTestCmd"
cmd.Parent = ReplicatedStorage
local got = {}
cmd.OnServerEvent:Connect(function(p, kind, value)
	got[p] = got[p] or {}
	table.insert(got[p], tostring(kind) .. ":" .. tostring(value))
end)

local log = {}
local function say(s)
	table.insert(log, s)
	print("[Real1xHpTest] " .. s)
	local v = game:GetService("ServerStorage"):FindFirstChild("Real1xHpLog") or Instance.new("StringValue")
	v.Name = "Real1xHpLog"
	v.Value = table.concat(log, "\n")
	v.Parent = game:GetService("ServerStorage")
end
local function result(name, ok, detail)
	say((if ok then "PASS " else "FAIL ") .. name .. " — " .. detail)
end
local ok, err = pcall(function()
	while #Players:GetPlayers() < 3 do
		task.wait(0.5)
	end
	local A, B, C = Players:GetPlayers()[1], Players:GetPlayers()[2], Players:GetPlayers()[3]
	for _, p in { A, B, C } do
		while not (p.Character and p.Character:FindFirstChild("HumanoidRootPart")) do
			task.wait(0.2)
		end
	end
	task.wait(10)
	say("start")
	local X0, Z0 = -600, -800 -- 13 倍になれる広い所
	local function root(p)
		return p.Character:FindFirstChild("HumanoidRootPart")
	end
	local function scale(p)
		return p.Character:GetScale()
	end
	local function hp(p)
		return SmashCombatService.streetHpOf(p)
	end
	local function fire(p, kind, arg)
		cmd:FireClient(p, kind, arg)
	end
	local function waitFor(fn, seconds)
		local t = os.clock()
		while os.clock() - t < seconds do
			if fn() then
				return true
			end
			task.wait(0.05)
		end
		return fn()
	end
	-- 地面の上に立たせる。face の方を向く
	local function put(p, x, z, face)
		local r = root(p)
		local hum = p.Character:FindFirstChildOfClass("Humanoid")
		local y = 0.1 + hum.HipHeight + r.Size.Y / 2
		local pos = Vector3.new(x, y, z)
		local look = if face then Vector3.new(face.X, y, face.Z) else pos + Vector3.xAxis
		r.AssemblyLinearVelocity = Vector3.zero
		r.AssemblyAngularVelocity = Vector3.zero
		p.Character:PivotTo(CFrame.lookAt(pos, look))
	end
	local function street(p, on)
		if StreetFightService.isActive(p) ~= on then
			task.wait(0.6)
			fire(p, "ready")
			waitFor(function()
				return StreetFightService.isActive(p) == on
			end, 3)
		end
	end
	-- a が b をたたく（技 tech・a は b の gap studs 手前）。戻り値: たたく前と後の b の HP
	local function hit(a, b, tech, gap)
		local bp = root(b).Position
		put(b, bp.X, bp.Z, root(a).Position)
		local ap = Vector3.new(bp.X - gap, 0, bp.Z)
		put(a, ap.X, ap.Z, bp)
		task.wait(0.3)
		local before = hp(b)
		fire(a, "attack", tech)
		task.wait(1.4)
		return before, hp(b)
	end
	local function near(x, want)
		return x ~= nil and math.abs(x - want) < 0.05
	end

	put(A, X0, Z0)
	put(B, X0 + 4, Z0, root(A).Position)
	put(C, X0 + 120, Z0)
	task.wait(1.5)
	say(string.format("start inTown A=%s B=%s C=%s", tostring(Arena.inTown(root(A).Position)), tostring(Arena.inTown(root(B).Position)), tostring(Arena.inTown(root(C).Position))))

	-- 1. 歩く体どうしはすりぬける
	do
		local groups = {}
		for _, d in A.Character:GetDescendants() do
			if d:IsA("BasePart") then
				groups[d.CollisionGroup] = (groups[d.CollisionGroup] or 0) + 1
			end
		end
		local list = {}
		for g, n in groups do
			table.insert(list, g .. "=" .. n)
		end
		local good = groups.TownWalkers ~= nil and groups.PlayerBodies == nil and not PhysicsService:CollisionGroupsAreCollidable("TownWalkers", "TownWalkers")
		put(B, X0 + 0.5, Z0, root(A).Position)
		task.wait(1)
		local d = (root(B).Position - root(A).Position) * Vector3.new(1, 0, 1)
		result("歩く体どうしはすりぬける", good and d.Magnitude < 1.5, table.concat(list, ",") .. string.format(" ・重ねたあとの間 %.2f", d.Magnitude))
	end

	-- 2. モンコンなしの子には当たらない
	street(A, true)
	street(B, false)
	do
		put(B, X0 + 4, Z0, root(A).Position)
		local g0 = (SmashCombatService.stats(B) or {}).gauge
		local before, after = hit(A, B, "jab", 3)
		local g1 = (SmashCombatService.stats(B) or {}).gauge
		result("モンコンなしの子には当たらない", before == nil and after == nil and g0 == g1, string.format("B の HP %s→%s・ゲージ %s→%s", tostring(before), tostring(after), tostring(g0), tostring(g1)))
	end

	-- 3. 1 倍どうし: ジャブ 6
	street(B, true)
	do
		local before, after = hit(A, B, "jab", 3)
		result("1 倍どうしで HP がへる（ジャブ 6）", near(before, 100) and near(after, 94), string.format("%s→%s", tostring(before), tostring(after)))
	end

	-- 4. A が 13 倍になる（B は遠くへ）→ 13 倍が 1 倍をたたく: 6 × 1.9 ÷ 1.0 = 11.4
	put(B, X0 + 200, Z0)
	put(A, X0, Z0)
	task.wait(0.6)
	fire(A, "size")
	waitFor(function()
		return scale(A) > 12.9 and A:GetAttribute("BodySizing") ~= true
	end, 5)
	result("街で 13 倍になれる", scale(A) > 12.9, string.format("scale %.2f", scale(A)))
	task.wait(1.0)
	do
		put(B, X0 + 14, Z0, root(A).Position)
		local before, after = hit(A, B, "jab", 14)
		result("13 倍が 1 倍をたたく（6×1.9=11.4）", near(before, 94) and near(after, 82.6), string.format("%s→%s", tostring(before), tostring(after)))
	end

	-- 5. 1 倍が 13 倍をたたく: 6 ÷ 1.3 ≈ 4.62。足もとねらい 3 回で 1 倍にもどり、40 秒は大きくなれない
	do
		local hps = {}
		for i = 1, 3 do
			put(A, X0, Z0, Vector3.new(X0 - 10, 0, Z0))
			task.wait(0.2)
			local before, after = hit(B, A, "jab", 6)
			table.insert(hps, string.format("%s→%s(%s)", tostring(before), tostring(after), tostring(A:GetAttribute("TownWobble"))))
			if i == 1 then
				result("1 倍が 13 倍をたたく（6÷1.3≈4.62）", near(before, 100) and after ~= nil and math.abs(after - (100 - 6 / 1.3)) < 0.05, string.format("%s→%s", tostring(before), tostring(after)))
			end
		end
		local wob = waitFor(function()
			return scale(A) < 1.01 and A:GetAttribute("BodySizing") ~= true
		end, 4)
		local cool = A:GetAttribute("BodyCoolEnd")
		result("足もとねらい 3 回で 1 倍にもどる", wob and typeof(cool) == "number", table.concat(hps, " ") .. string.format(" ・scale %.2f・BodyCoolEnd 残り %s 秒", scale(A), if typeof(cool) == "number" then string.format("%.0f", cool - workspace:GetServerTimeNow()) else "nil"))
		got[A] = {}
		put(B, X0 + 200, Z0)
		put(A, X0, Z0)
		task.wait(0.7)
		fire(A, "size")
		task.wait(1.2)
		result("そのあと 40 秒は大きくなれない", scale(A) < 1.01 and table.find(got[A], "size:wait") ~= nil, "返事 " .. table.concat(got[A], ","))
	end

	-- 6. 13 倍は 25 秒まで → 1 倍・40 秒は大きくなれない（C で確かめる）
	do
		put(C, X0 + 120, Z0)
		street(C, true)
		task.wait(0.6)
		fire(C, "size")
		waitFor(function()
			return scale(C) > 12.9
		end, 5)
		local t0 = os.clock()
		local grew = scale(C) > 12.9
		waitFor(function()
			return scale(C) < 1.01
		end, 32)
		local held = os.clock() - t0
		local cool = C:GetAttribute("BodyCoolEnd")
		result("13 倍は 25 秒で 1 倍にもどる", grew and held > 23 and held < 28.5 and typeof(cool) == "number", string.format("13 倍でいた %.1f 秒・BodyCoolEnd 残り %s 秒", held, if typeof(cool) == "number" then string.format("%.0f", cool - workspace:GetServerTimeNow()) else "nil"))
	end

	-- 7. HP 0 でひと休み → ジムの前へ（1 倍）・3 秒と 180 秒の守り
	do
		local oldChar = B.Character
		local n = 0
		while hp(B) ~= nil and hp(B) > 0 and n < 10 and B.Character == oldChar do
			n += 1
			put(B, X0 + 4, Z0, root(A).Position)
			local before, after = hit(A, B, "smashKick", 3)
			say(string.format("  けり %d: %s→%s", n, tostring(before), tostring(after)))
			task.wait(0.3)
		end
		local respawned = waitFor(function()
			return B.Character ~= oldChar and B.Character ~= nil and B.Character:FindFirstChild("HumanoidRootPart") ~= nil
		end, 6)
		task.wait(0.3)
		local inGym = respawned and not Arena.inTown(root(B).Position)
		result("HP 0 でひと休み → ジムの前へもどる", respawned and inGym and scale(B) < 1.01 and not StreetFightService.isActive(B), string.format("けり %d 回・新しい体 %s・ジム %s・scale %.2f", n, tostring(respawned), tostring(inGym), if respawned then scale(B) else -1))
		task.wait(0.2)
		put(B, X0 + 60, Z0)
		task.wait(0.4)
		street(B, true)
		local hp0 = hp(B)
		put(C, X0 + 57, Z0, root(B).Position)
		local b1, a1 = hit(C, B, "jab", 3)
		result("もどってから 3 秒は当たらない", near(hp0, 100) and near(b1, 100) and near(a1, 100), string.format("HP %s・C のジャブ %s→%s", tostring(hp0), tostring(b1), tostring(a1)))
		task.wait(3)
		local b2, a2 = hit(C, B, "jab", 3)
		result("3 秒のあとは、ほかの子は当てられる", near(b2, 100) and near(a2, 94), string.format("%s→%s", tostring(b2), tostring(a2)))
		street(A, true)
		local b3, a3 = hit(A, B, "jab", 3)
		result("ひと休みさせた子は 180 秒当てられない", b3 ~= nil and a3 ~= nil and near(a3, b3), string.format("A のジャブ %s→%s", tostring(b3), tostring(a3)))
	end

	-- 8. ジム（あんしん区画）: 入ると 1 倍・変えられない・街のモンコンは外れる・HP は 100 にもどる
	do
		local gym = Vector3.new(28, 0, 821)
		put(B, gym.X, gym.Z)
		task.wait(1.5)
		local locked = B:GetAttribute("BodySizeLocked") == true
		local off = not StreetFightService.isActive(B)
		got[B] = {}
		fire(B, "size")
		task.wait(1)
		result("ジムでは 1 倍・変えられない・街のモンコンは外れる", locked and off and scale(B) < 1.01 and table.find(got[B], "size:locked") ~= nil, string.format("locked %s・街のモンコン %s・返事 %s", tostring(locked), tostring(not off), table.concat(got[B], ",")))
		put(A, gym.X + 3, gym.Z, gym)
		task.wait(1.2)
		result("ジムの中では街のモンコンの戦いにならない", not StreetFightService.isActive(A) and hp(B) == nil, string.format("A の街のモンコン %s・B の HP %s", tostring(StreetFightService.isActive(A)), tostring(hp(B))))
		put(B, X0 + 60, Z0)
		task.wait(1)
		street(B, true)
		result("ジムにもどると HP 100", near(hp(B), 100) and B:GetAttribute("BodySizeLocked") ~= true and scale(B) < 1.01, string.format("HP %s・scale %.2f", tostring(hp(B)), scale(B)))
	end
end)
if not ok then
	say("ERROR " .. tostring(err))
end
StudioTestService:EndTest(table.concat(log, "\n"))
