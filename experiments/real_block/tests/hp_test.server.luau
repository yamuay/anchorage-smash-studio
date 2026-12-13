--!strict
-- METAVERSE-HP-001 の 2 人の確かめ（Studio の StudioTestService:ExecuteMultiplayerTestAsync(2, "hp-test") でだけ動く）。
-- real_block.project.json には入れない。使うときだけ、試作の place の ServerScriptService に Script「HPTest」として入れ、
-- tests/hp_test.client.luau を StarterPlayerScripts に LocalScript「HPTestClient」として入れる。保存の前に 2 つとも消す。
-- クライアントの意図（たたかう・技・大きく・もう一回）は、クライアントの LocalScript から本物の Remote で送らせる（サーバーの確かめを通す）。
-- サーバーがするのは、2 人を置き直すこと・結果を読むことだけ。
local StudioTestService = game:GetService("StudioTestService")
if StudioTestService:GetTestArgs() ~= "hp-test" then
	return
end
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local cmd = Instance.new("RemoteEvent")
cmd.Name = "HPTestCmd"
cmd.Parent = ReplicatedStorage
local got: { [Player]: { string } } = {}
cmd.OnServerEvent:Connect(function(p: Player, kind: unknown, value: unknown)
	got[p] = got[p] or {}
	table.insert(got[p], tostring(kind) .. ":" .. tostring(value))
end)

local log: { string } = {}
local function say(s: string)
	table.insert(log, s)
	print("[HPTest] " .. s)
end
local function result(name: string, ok: boolean, detail: string)
	say((if ok then "PASS " else "FAIL ") .. name .. " — " .. detail)
end

while #Players:GetPlayers() < 2 do
	task.wait(0.5)
end
local A, B = Players:GetPlayers()[1], Players:GetPlayers()[2]
for _, p in { A, B } do
	while not (p.Character and p.Character:FindFirstChild("HumanoidRootPart")) do
		task.wait(0.2)
	end
end
task.wait(8) -- クライアントの読みこみ・FightClient の用意

local spawnPart = Workspace:FindFirstChild("RealBlockSpawn", true) :: BasePart
local function root(p: Player): BasePart
	return (p.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
end
local function scale(p: Player): number
	return (p.Character :: Model):GetScale()
end
local function hp(p: Player): number
	return p:GetAttribute("RealBlockHP") :: number
end
local function fire(p: Player, kind: string, arg: any?)
	cmd:FireClient(p, kind, arg)
end
local function fightOn(p: Player, on: boolean)
	if (p:GetAttribute("RealBlockFighting") == true) ~= on then
		task.wait(0.6) -- 入り切りは 0.5 秒に 1 回まで（サーバー）
		fire(p, "fight")
		local t = os.clock()
		while (p:GetAttribute("RealBlockFighting") == true) ~= on and os.clock() - t < 3 do
			task.wait(0.05)
		end
	end
end
-- 地面の上に立たせる（y は足もとの高さ）。face の方を向く
local function put(p: Player, x: number, z: number, face: Vector3?)
	local r = root(p)
	local hum = (p.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
	local y = 0.1 + hum.HipHeight + r.Size.Y / 2
	local pos = Vector3.new(x, y, z)
	local look = if face then Vector3.new(face.X, y, face.Z) else pos + Vector3.xAxis
	r.AssemblyLinearVelocity = Vector3.zero
	p.Character:PivotTo(CFrame.lookAt(pos, look))
end
local function waitFor(fn: () -> boolean, seconds: number): boolean
	local t = os.clock()
	while os.clock() - t < seconds do
		if fn() then
			return true
		end
		task.wait(0.03)
	end
	return fn()
end
-- METAVERSE-HP-FIX-001: 1 倍のふつうの歩く速さで、ほんとうに歩けるか（サーバーから MoveTo で 1.2 秒歩かせ、進んだ長さを見る）
local NORMAL_WALK = game:GetService("StarterPlayer").CharacterWalkSpeed
local function walkCheck(p: Player, dir: Vector3): (number, number)
	local hum = (p.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
	local speed = hum.WalkSpeed
	local p0 = root(p).Position
	hum:MoveTo(p0 + dir * 14)
	task.wait(1.2)
	local moved = ((root(p).Position - p0) * Vector3.new(1, 0, 1)).Magnitude
	hum:Move(Vector3.zero)
	return speed, moved
end
local function has(p: Player, text: string): boolean
	for _, s in got[p] or {} do
		if s == text then
			return true
		end
	end
	return false
end

local ok, err = pcall(function()
	-- 1. 1 倍どうし: ジャブ 6・ハイキック 18。ふっとびはハイキックの方が遠い
	fightOn(A, true)
	fightOn(B, true)
	put(A, 40, 10, Vector3.new(44, 0, 10))
	put(B, 44, 10, Vector3.new(40, 0, 10))
	task.wait(0.4)
	local h0 = hp(B)
	fire(A, "attack", "jab")
	waitFor(function() return hp(B) < h0 end, 1.5)
	local d1 = h0 - hp(B)
	task.wait(0.8)
	local moved1 = (root(B).Position - Vector3.new(44, 0, 10)) * Vector3.new(1, 0, 1)
	result("1倍どうし ジャブ", math.abs(d1 - 6) < 0.01, ("HP %.1f → %.1f（へり %.2f）・ふっとび %.1f studs"):format(h0, hp(B), d1, moved1.Magnitude))
	task.wait(0.4)
	put(A, 40, 10, Vector3.new(44, 0, 10))
	put(B, 44, 10, Vector3.new(40, 0, 10))
	task.wait(0.4)
	h0 = hp(B)
	fire(A, "attack", "smashKick")
	waitFor(function() return hp(B) < h0 end, 2)
	local d2 = h0 - hp(B)
	task.wait(1.6)
	local moved2 = (root(B).Position - Vector3.new(44, 0, 10)) * Vector3.new(1, 0, 1)
	result("1倍どうし ハイキック", math.abs(d2 - 18) < 0.01 and moved2.Magnitude > moved1.Magnitude, ("へり %.2f・ふっとび %.1f studs（ジャブ %.1f）"):format(d2, moved2.Magnitude, moved1.Magnitude))
	result("相手の HP の表示の合図", has(A, "got:foe") and has(B, "got:foe"), "打った子と打たれた子の両方に foe が届いた")

	-- 2. あんしん区画では当たらない
	put(A, spawnPart.Position.X, spawnPart.Position.Z, spawnPart.Position + Vector3.xAxis * 3)
	put(B, spawnPart.Position.X + 3, spawnPart.Position.Z, spawnPart.Position)
	task.wait(0.4)
	h0 = hp(B)
	fire(A, "attack", "jab")
	task.wait(0.8)
	result("あんしん区画", hp(B) == h0, ("HP %.1f のまま"):format(hp(B)))

	-- 3. たたかう中、相手がとどく所にいると大きくなれない
	put(A, 40, 10, Vector3.new(46, 0, 10))
	put(B, 46, 10, Vector3.new(40, 0, 10))
	task.wait(9) -- B が当てられてから 8 秒より後
	fire(B, "size")
	task.wait(1.5)
	result("相手が近いと大きくなれない", scale(B) == 1 and has(B, "size:wait"), ("大きさ %.1f・断りの合図 %s"):format(scale(B), tostring(has(B, "size:wait"))))

	-- 4. 13 倍 対 1 倍
	fightOn(B, false)
	put(B, -40, 10, Vector3.new(-30, 0, 10))
	task.wait(0.5)
	fire(B, "size")
	waitFor(function() return scale(B) > 12.9 and B:GetAttribute("RealBlockSizing") == false end, 4)
	fightOn(B, true)
	result("たたかう前に 13 倍", scale(B) > 12.9, ("大きさ %.1f"):format(scale(B)))
	local bPos = root(B).Position
	put(A, bPos.X + 12, bPos.Z, bPos)
	local bRoot = root(B)
	B.Character:PivotTo(CFrame.lookAt(bRoot.Position, Vector3.new(bPos.X + 12, bRoot.Position.Y, bPos.Z)))
	task.wait(0.4)
	local a0 = hp(A)
	local t0 = os.clock()
	fire(B, "attack", "jab")
	waitFor(function() return hp(A) < a0 end, 2)
	local delay = os.clock() - t0
	local dA = a0 - hp(A)
	result("13倍が1倍にジャブ", math.abs(dA - 6 * 1.9) < 0.01 and delay >= 0.5, ("へり %.2f（6 × 1.9 = 11.4）・出始めまで %.2f 秒（1 倍は 0.08）"):format(dA, delay))
	task.wait(1.5)
	-- 1 倍が 13 倍の足もとに 3 回（6 秒のうち）
	local hits, wobbles = {}, {}
	for i = 1, 3 do
		bPos = root(B).Position
		put(A, bPos.X + 10, bPos.Z, bPos)
		task.wait(0.25)
		local b0 = hp(B)
		fire(A, "attack", "jab")
		waitFor(function() return hp(B) < b0 end, 1.2)
		hits[i] = ("%.2f"):format(b0 - hp(B))
		wobbles[i] = tostring(B:GetAttribute("RealBlockWobble"))
		task.wait(0.5)
	end
	result("1倍が13倍にジャブ", hits[1] == "4.62", ("へり %s（6 ÷ 1.3 = 4.62）"):format(table.concat(hits, "・")))
	result("足もとの輪の数", wobbles[1] == "1" and wobbles[2] == "2", ("当たるたびの回数 %s"):format(table.concat(wobbles, "・")))
	local back = waitFor(function() return scale(B) < 1.01 and B:GetAttribute("RealBlockSizing") == false end, 4)
	local cool = B:GetAttribute("RealBlockCoolEnd")
	result("足もとねらい 3 回で 1 倍へ", back and type(cool) == "number", ("大きさ %.2f・1 倍でいる時間 %s 秒"):format(scale(B), if type(cool) == "number" then ("%.0f"):format(cool - Workspace:GetServerTimeNow()) else "なし"))
	task.wait(1.3) -- よろけ（1 秒）が終わるまで
	local ws4, mv4 = walkCheck(B, Vector3.xAxis)
	result("ふつうの足もと 3 発のあと 1 倍の速さで歩ける", ws4 == NORMAL_WALK and mv4 > 4, ("WalkSpeed %.1f（ふつう %.1f）・1.2 秒で %.1f studs"):format(ws4, NORMAL_WALK, mv4))

	-- 5. ひと休み（HP 0）ともどり
	local rested = false
	for _ = 1, 12 do
		if B:GetAttribute("RealBlockFighting") ~= true then
			break
		end
		put(A, 40, 10, Vector3.new(44, 0, 10))
		put(B, 44, 10, Vector3.new(40, 0, 10))
		task.wait(0.3)
		fire(A, "attack", "smashKick")
		task.wait(1.1)
	end
	rested = hp(B) == 0 or B:GetAttribute("RealBlockFighting") ~= true
	task.wait(2.8)
	local dSpawn = ((root(B).Position - spawnPart.Position) * Vector3.new(1, 0, 1)).Magnitude
	result("ひと休み", rested and has(B, "got:rest") and not has(A, "got:rest"), "「ひと休み！」の合図は休んだ子だけ")
	result("もどり", hp(B) == 100 and scale(B) < 1.01 and B:GetAttribute("RealBlockFighting") ~= true and dSpawn < 12,
		("HP %d・大きさ %.2f・たたかう %s・出現場所から %.1f studs"):format(hp(B), scale(B), tostring(B:GetAttribute("RealBlockFighting")), dSpawn))
	result("守りの印", B:GetAttribute("RealBlockProtected") == true, "守られた子に「もう一回」")

	-- 6. 180 秒の守り と「もう一回」
	task.wait(3.2) -- もどったあとの 3 秒
	fightOn(B, true)
	put(A, 40, 10, Vector3.new(44, 0, 10))
	put(B, 44, 10, Vector3.new(40, 0, 10))
	task.wait(0.4)
	h0 = hp(B)
	fire(A, "attack", "jab")
	task.wait(0.8)
	result("守り（同じ相手は当たらない）", hp(B) == h0, ("HP %.1f のまま"):format(hp(B)))
	fire(B, "again")
	waitFor(function() return B:GetAttribute("RealBlockProtected") ~= true end, 2)
	put(A, 40, 10, Vector3.new(44, 0, 10))
	put(B, 44, 10, Vector3.new(40, 0, 10))
	task.wait(0.4)
	h0 = hp(B)
	fire(A, "attack", "jab")
	waitFor(function() return hp(B) < h0 end, 1.5)
	result("「もう一回」で解ける", hp(B) < h0, ("HP %.1f → %.1f"):format(h0, hp(B)))

	-- 7. 回復: 街なかで外しても回復しない・あんしん区画で外すと 3 秒で 100
	local h1 = hp(B)
	fightOn(B, false)
	task.wait(3.5)
	local h2 = hp(B)
	put(B, spawnPart.Position.X + 4, spawnPart.Position.Z, spawnPart.Position)
	task.wait(0.3)
	fightOn(B, true)
	fightOn(B, false)
	task.wait(3.5)
	result("回復", h2 == h1 and hp(B) == 100, ("街なか %.1f → %.1f・あんしん区画 → %d"):format(h1, h2, hp(B)))

	-- 8. ジムの出口: 13 倍で入ると 1 倍・大きくなる途中も取り消す・中では大きくなれない
	fightOn(A, false)
	put(A, -40, 10, Vector3.new(-30, 0, 10))
	task.wait(9) -- A が当てられてから 8 秒より後
	fire(A, "size")
	waitFor(function() return scale(A) > 12.9 and A:GetAttribute("RealBlockSizing") == false end, 4)
	local big = scale(A)
	local ex = spawnPart.Position + Vector3.new(-23, 0, 0)
	local ra = root(A)
	A.Character:PivotTo(CFrame.new(ex.X, ra.Position.Y, ex.Z))
	task.wait(0.4)
	result("ジムの出口で 1 倍（13 倍から）", big > 12.9 and scale(A) < 1.01 and A:GetAttribute("RealBlockSizing") == false and not root(A).Anchored,
		("%.1f → %.2f"):format(big, scale(A)))
	fire(A, "size")
	task.wait(1)
	result("出口の中では大きくなれない", scale(A) < 1.01 and has(A, "size:locked"), ("大きさ %.2f"):format(scale(A)))
	put(A, -40, 10, Vector3.new(-30, 0, 10))
	task.wait(0.8)
	fire(A, "size")
	task.wait(0.6)
	local mid = scale(A)
	ra = root(A)
	A.Character:PivotTo(CFrame.new(ex.X, ra.Position.Y, ex.Z))
	task.wait(0.4)
	result("大きくなる途中も取り消す", mid > 1.05 and scale(A) < 1.01 and not root(A).Anchored, ("とちゅう %.2f → %.2f"):format(mid, scale(A)))
	put(A, ex.X, 10, nil)
	task.wait(0.5)
	result("出口から出たら 1 倍で始まる", scale(A) < 1.01 and A:GetAttribute("RealBlockSizeLocked") == nil, ("大きさ %.2f・ロック %s"):format(scale(A), tostring(A:GetAttribute("RealBlockSizeLocked"))))
	-- 9. Codex P2（PR #338）: 「やめる→大きく」でも、当てられて 8 秒は大きくなれない
	got[B] = {}
	fightOn(A, true)
	fightOn(B, true)
	put(A, 40, 10, Vector3.new(44, 0, 10))
	put(B, 44, 10, Vector3.new(40, 0, 10))
	task.wait(0.4)
	local h9 = hp(B)
	fire(A, "attack", "jab")
	waitFor(function() return hp(B) < h9 end, 1.5)
	local hitOk = hp(B) < h9
	task.wait(1.2)
	fightOn(B, false)
	put(B, -40, 10, Vector3.new(-30, 0, 10)) -- A（たたかう中）から 80 studs はなれる
	task.wait(0.4)
	fire(B, "size")
	task.wait(1.2)
	result("やめる→大きく（8 秒以内）は断る", hitOk and scale(B) < 1.01 and has(B, "size:wait") and B:GetAttribute("RealBlockFighting") ~= true,
		("当たった %s・大きさ %.2f・断りの合図 %s"):format(tostring(hitOk), scale(B), tostring(has(B, "size:wait"))))

	-- 10. Codex P2: たたかうを外していても、たたかう中の相手が近くにいると断る（8 秒より後）
	task.wait(8.5)
	got[B] = {}
	put(A, 40, 10, Vector3.new(50, 0, 10))
	put(B, 50, 10, Vector3.new(40, 0, 10)) -- 10 studs（13 倍の自分にハイキックがとどく 19.5 より近い）
	task.wait(0.4)
	fire(B, "size")
	task.wait(1.2)
	result("たたかうを外していても、近くの相手で断る", scale(B) < 1.01 and has(B, "size:wait") and A:GetAttribute("RealBlockFighting") == true and B:GetAttribute("RealBlockFighting") ~= true,
		("大きさ %.2f・断りの合図 %s"):format(scale(B), tostring(has(B, "size:wait"))))
	-- 8 秒がすぎ、はなれていれば大きくなれる（制限が残りすぎない）
	put(B, -40, 10, Vector3.new(-30, 0, 10))
	task.wait(0.8)
	fire(B, "size")
	local grew = waitFor(function() return scale(B) > 12.9 and B:GetAttribute("RealBlockSizing") == false end, 4)
	result("8 秒すぎて、はなれていれば大きくなれる", grew, ("大きさ %.1f"):format(scale(B)))
	task.wait(0.8)
	fire(B, "size")
	waitFor(function() return scale(B) < 1.01 and B:GetAttribute("RealBlockSizing") == false end, 4)

	-- 10-2. Codex P2（PR #338 の 2 回目）: ちぢむ とちゅうに足もとねらいの 3 発目を受けても、よろけのあと 1 倍のふつうの速さで歩ける
	task.wait(0.8)
	put(A, 40, 10, Vector3.new(44, 0, 10))
	put(B, -40, 10, Vector3.new(-30, 0, 10)) -- たたかう中の A から 80 studs
	task.wait(0.4)
	got[B] = {}
	fire(B, "size")
	local grew2 = waitFor(function() return scale(B) > 12.9 and B:GetAttribute("RealBlockSizing") == false end, 4)
	fightOn(B, true)
	local foots, sizingAt3, scaleAt3 = {}, false, 0
	for i = 1, 3 do
		bPos = root(B).Position
		put(A, bPos.X + 10, bPos.Z, bPos)
		task.wait(0.25)
		local b0 = hp(B)
		if i == 3 then
			fire(B, "size") -- 縮み始める（1 秒）。その間は WalkSpeed が一時 0
			task.wait(0.1)
		end
		fire(A, "attack", "jab")
		waitFor(function()
			if hp(B) < b0 then
				sizingAt3 = B:GetAttribute("RealBlockSizing") == true
				scaleAt3 = scale(B)
				return true
			end
			return false
		end, 1.2)
		foots[i] = ("%.2f"):format(b0 - hp(B))
		if i < 3 then
			task.wait(0.5)
		end
	end
	waitFor(function() return scale(B) < 1.01 and B:GetAttribute("RealBlockSizing") == false end, 4)
	task.wait(1.3) -- よろけ（1 秒）が終わるまで（よろけの合図がクライアントから返ってくるのも待つ）
	result("ちぢむ とちゅうに足もとねらいの 3 発目", grew2 and sizingAt3 and scaleAt3 > 1.5 and has(B, "got:wobble"),
		("へり %s・当たった時 ちぢむ とちゅう %s・大きさ %.2f・よろけの合図 %s"):format(table.concat(foots, "・"), tostring(sizingAt3), scaleAt3, tostring(has(B, "got:wobble"))))
	local ws10, mv10 = walkCheck(B, Vector3.xAxis)
	result("ちぢむ とちゅうの 3 発目のあと 1 倍の速さで歩ける", ws10 == NORMAL_WALK and mv10 > 4 and scale(B) < 1.01,
		("WalkSpeed %.1f（ふつう %.1f）・1.2 秒で %.1f studs・大きさ %.2f"):format(ws10, NORMAL_WALK, mv10, scale(B)))
	fightOn(B, false)

	-- 11. Codex P2: 180 秒の守りは UserId ごと（出て入り直しても消えない）。B を A でひと休みさせ、守りをつくる
	task.wait(0.8)
	fightOn(B, true)
	for _ = 1, 14 do
		if B:GetAttribute("RealBlockFighting") ~= true then
			break
		end
		put(A, 40, 10, Vector3.new(44, 0, 10))
		put(B, 44, 10, Vector3.new(40, 0, 10))
		task.wait(0.3)
		fire(A, "attack", "smashKick")
		task.wait(1.1)
	end
	task.wait(2.8)
	local FightService = require(game:GetService("ServerScriptService"):WaitForChild("RealBlockServer"):WaitForChild("FightService")) :: any
	local bId = B.UserId
	local until1 = FightService.guardOf(bId)
	result("守りができた", B:GetAttribute("RealBlockProtected") == true and type(until1) == "number",
		("のこり %s 秒"):format(if type(until1) == "number" then ("%.0f"):format(until1 - Workspace:GetServerTimeNow()) else "なし"))
	-- 入り直した子の印: 印を消しても、見回りが UserId からもう一度つける
	B:SetAttribute("RealBlockProtected", nil)
	local marked = waitFor(function() return B:GetAttribute("RealBlockProtected") == true end, 1)
	result("入り直した子に守りの印がもどる", marked, "印を消して 1 秒以内に、もう一度ついた")
	-- B が出ていく（Kick）。守りの時刻は残る
	local hB = (B.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
	local hBHealthOk = hB.Health == hB.MaxHealth
	B:Kick("hp-test")
	waitFor(function() return B.Parent ~= Players end, 5)
	task.wait(0.5)
	local until2 = FightService.guardOf(bId)
	result("出ていっても守りが残る", B.Parent ~= Players and until2 ~= nil and until2 == until1,
		("出たあとの のこり %s 秒"):format(if type(until2) == "number" then ("%.0f"):format(until2 - Workspace:GetServerTimeNow()) else "なし"))

	-- Humanoid.Health はさわらない
	local hA = (A.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
	result("Humanoid.Health はそのまま", hA.Health == hA.MaxHealth and hBHealthOk, ("A %.0f・B は出る前 %s"):format(hA.Health, tostring(hBHealthOk)))
end)
if not ok then
	say("ERROR " .. tostring(err))
end
task.wait(0.5)
StudioTestService:EndTest(table.concat(log, "\n"))
