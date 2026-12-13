-- TOWN-REAL1X-003 の 2 人の確かめ（ゲームの place で StudioTestService:ExecuteMultiplayerTestAsync(2, "real1x-jab") のときだけ動く）。
-- 使うときだけ ServerScriptService に Script「Real1xJabTest」として入れ、real1x_jab_test.client.luau を
-- StarterPlayerScripts に LocalScript「Real1xJabTestClient」として入れる。保存の前に 2 つとも消す（Rojo の外の場所なので同期されない）。
-- 確かめること:
--   1. 街を歩く体どうしはすりぬける（13 倍と 1 倍・街スパーが有効のまま）。あとから足した部品も TownWalkers になる
--   2. 13 倍の子が、本物の SmashHud（attack()）でジャブを 0.4 秒ごとに押すと、クライアントの動きの回数 = サーバーが受けた回数 = 当たった回数
--   3. 1 倍の子が同じく押すと、全部受ける（1 倍の待ちは前と同じ）
-- 押すのは Studio MCP の user_keyboard_input（Player1 の窓に J を 0.4 秒ごと・本物の SmashHud の attack() を通る）。
-- クライアントの Real1xJabTestFlag が "go:回数" の間に押し、押しおわったら MCP の execute_luau で "done" にする。
-- 2026-12-13 の結果（PR の本文）: 直した版は 6 項目すべて PASS。main a719074 では「13 倍のジャブ」（動き 12・受けた 6）と「あとから足した部品」（PlayerBodies）が FAIL。
local StudioTestService = game:GetService("StudioTestService")
if StudioTestService:GetTestArgs() ~= "real1x-jab" then
	return
end
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local SmashCombatService = require(Server:WaitForChild("SmashCombatService"))
local StreetFightService = require(Server:WaitForChild("StreetFightService"))

local cmd = Instance.new("RemoteEvent")
cmd.Name = "Real1xJabTestCmd"
cmd.Parent = ReplicatedStorage
local got = {}
cmd.OnServerEvent:Connect(function(p, kind, value)
	got[p] = got[p] or {}
	got[p][kind] = value
end)

local log = {}
local function say(s)
	table.insert(log, s)
	print("[Real1xJabTest] " .. s)
	local v = game:GetService("ServerStorage"):FindFirstChild("Real1xJabLog") or Instance.new("StringValue")
	v.Name = "Real1xJabLog"
	v.Value = table.concat(log, "\n")
	v.Parent = game:GetService("ServerStorage")
end
local function result(name, ok, detail)
	say((if ok then "PASS " else "FAIL ") .. name .. " — " .. detail)
end

-- サーバーが受けた技を数える（SmashCombatService.attack の戻り値 true）
local accepted = {}
local origAttack = SmashCombatService.attack
SmashCombatService.attack = function(attacker, technique, ...)
	local ok = origAttack(attacker, technique, ...)
	if ok then
		accepted[attacker] = (accepted[attacker] or 0) + 1
	end
	return ok
end

local ok, err = pcall(function()
	while #Players:GetPlayers() < 2 do
		task.wait(0.5)
	end
	local A, B = Players:GetPlayers()[1], Players:GetPlayers()[2]
	for _, p in { A, B } do
		while not (p.Character and p.Character:FindFirstChild("HumanoidRootPart")) do
			task.wait(0.2)
		end
	end
	task.wait(10)
	say("start")
	local X0, Z0 = -600, -800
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
	local function groupsOf(p)
		local groups = {}
		for _, d in p.Character:GetDescendants() do
			if d:IsA("BasePart") then
				groups[d.CollisionGroup] = (groups[d.CollisionGroup] or 0) + 1
			end
		end
		local list = {}
		for g, n in groups do
			table.insert(list, g .. "=" .. n)
		end
		table.sort(list)
		return groups, table.concat(list, ",")
	end

	put(A, X0, Z0)
	put(B, X0 + 200, Z0)
	task.wait(1.5)
	street(A, true)
	street(B, true)
	-- A を 13 倍に
	fire(A, "size")
	waitFor(function()
		return scale(A) > 12.9 and A:GetAttribute("BodySizing") ~= true
	end, 6)
	task.wait(1)
	say(string.format("A scale %.2f・B scale %.2f・街スパーの組 PlayerBodies あり %s", scale(A), scale(B), tostring(PhysicsService:IsCollisionGroupRegistered("PlayerBodies"))))

	-- 1. すりぬけ（13 倍と 1 倍）・あとから足した部品
	do
		local ga, la = groupsOf(A)
		local gb, lb = groupsOf(B)
		local extra = Instance.new("Part")
		extra.Name = "Real1xJabTestExtra"
		extra.Size = Vector3.new(0.5, 0.5, 0.5)
		extra.Massless = true
		extra.CanCollide = true
		local w = Instance.new("WeldConstraint")
		extra.CFrame = root(B).CFrame
		w.Part0, w.Part1 = extra, root(B)
		w.Parent = extra
		extra.Parent = B.Character
		task.wait(0.1) -- 見回り（0.5 秒ごと）より前に見る
		local extraGroup = extra.CollisionGroup
		extra:Destroy()
		put(B, X0 + 1, Z0, root(A).Position)
		task.wait(1)
		local d = (root(B).Position - root(A).Position) * Vector3.new(1, 0, 1)
		local good = ga.TownWalkers ~= nil and ga.PlayerBodies == nil and gb.TownWalkers ~= nil and gb.PlayerBodies == nil
			and not PhysicsService:CollisionGroupsAreCollidable("TownWalkers", "TownWalkers")
		result("13 倍と 1 倍はすりぬける", good and d.Magnitude < 3, string.format("A %s・B %s・重ねたあとの間 %.2f", la, lb, d.Magnitude))
		result("あとから足した部品も TownWalkers", extraGroup == "TownWalkers", "0.1 秒後の組 " .. extraGroup)
	end

	-- 2. / 3. 0.4 秒ごとのジャブ
	local function jabRun(att, def, label, presses)
		local hits = 0
		local last = hp(def)
		local running = true
		local gap = 12 * scale(att) / 13 + 3 -- 届く所（ジャブ 5.5 × 大きさ より近い）
		task.spawn(function()
			while running do
				local ap = root(att).Position
				put(def, ap.X + gap, ap.Z, ap)
				put(att, ap.X, ap.Z, ap + Vector3.new(gap, 0, 0))
				local now = hp(def)
				if last and ((now and now < last - 0.01) or (now == nil and last > 0)) then
					hits += 1 -- HP が減った・HP 0 でひと休みになった（HP が nil になる）
				end
				last = now
				task.wait(0.05)
			end
		end)
		got[att] = {}
		accepted[att] = 0
		local hp0 = hp(def)
		fire(att, "jabs", presses)
		waitFor(function()
			return got[att].jabs ~= nil
		end, presses * 0.4 + 6)
		task.wait(1.2)
		running = false
		local r = got[att].jabs or {}
		local motions, pressed = r.motions or -1, r.pressed or -1
		local okCount = motions == accepted[att] and accepted[att] == hits
		result(label, okCount and accepted[att] > 0, string.format("押した %d・動き %d・サーバーが受けた %d・当たった %d・HP %s→%s・間 %s", pressed, motions, accepted[att], hits, tostring(hp0), tostring(hp(def)), tostring(r.gaps)))
		return accepted[att]
	end
	put(A, X0, Z0)
	put(B, X0 + 15, Z0, root(A).Position)
	task.wait(1)
	local big = jabRun(A, B, "13 倍のジャブ 0.4 秒ごと: 動き = 受けた = 当たった", 12)
	result("13 倍は 0.8 秒に 1 回（12 回押して 5〜7 回）", big >= 5 and big <= 7, tostring(big))
	-- 3. A を 1 倍にもどして同じく（B の HP がのこっていれば）
	fire(A, "size")
	waitFor(function()
		return scale(A) < 1.01 and A:GetAttribute("BodySizing") ~= true
	end, 6)
	task.wait(1)
	if (hp(B) or 0) > 30 then
		local small = jabRun(A, B, "1 倍のジャブ 0.4 秒ごと: 動き = 受けた = 当たった", 6)
		result("1 倍は全部受ける（6 回押して 6 回）", small == 6, tostring(small))
	else
		say("NOT RUN 1 倍のジャブ（B の HP がのこっていない: " .. tostring(hp(B)) .. "）")
	end
end)
if not ok then
	say("ERROR " .. tostring(err))
end
StudioTestService:EndTest(table.concat(log, "\n"))
