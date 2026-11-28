-- P2-RALLY-001: リングラリー（退場なしの協力）。ボールはサーバーだけが動かす（固定した部品を、決まった山なりの道で動かす）。
-- 打ち方: (1) ジャンプして体でぶつかる（立っているだけでは打たない）(2) 街のモンコンの技で打つ（技の届く距離・正面の向きは戦いと同じ）。
-- 打つと、コートの近くのほかの子へ山なりに飛ぶ（ほかにいなければ、打った子の上へもどる）。行き先に着いたあと地面へ落ちていき、
-- 落ちきるまでにだれかが打てば「つづいた回数」+1。落ちたら回数を 0 にして、ボールはまん中にもどる。だれも退場しない。
-- クライアントへ送るのは、回数と「落ちた」だけ（だれが打った・落としたかは送らない）。子どうしのダメージ・ふっとびは使わない。保存しない
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local SmashCombatService = require(script.Parent.SmashCombatService)

local R = Config.SMASH.RALLY
local C = Config.SMASH.COMBAT

local RallyService = {}

local center = nil -- コートのまん中（地面）
local ball = nil
local state = "hover" -- "hover" | "fly" | "fall" | "reset"
local fly = nil -- { p0, p1, t0, dur }
local fallFrom, fallT0 = nil, 0
local resetAt = 0
local count, best = 0, 0
local lastHitter, lastHitAt = {}, {}
local speed = 1 -- 飛ぶ秒にかける数（回数がふえると少しずつ小さく）

local function hoverPos(now)
	return center + Vector3.new(0, R.HOVER + math.sin(now * 2) * 0.3, 0)
end

local function nearPlayers()
	local list = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hrp and hum and hum.Health > 0 then
			local flat = Vector3.new(hrp.Position.X - center.X, 0, hrp.Position.Z - center.Z)
			if flat.Magnitude <= R.NEAR then
				table.insert(list, { player = player, hrp = hrp })
			end
		end
	end
	return list
end

local function tell(event, value)
	for _, entry in ipairs(nearPlayers()) do
		Remotes.Ui:FireClient(entry.player, event, value)
	end
end

local function sendCount()
	tell("rally", { count = count, best = best })
end

-- 打った: 次の行き先へ飛ばす
local function hit(player)
	local now = os.clock()
	if lastHitAt[player] and now - lastHitAt[player] < R.HIT_COOLDOWN then
		return false
	end
	if state ~= "hover" and state ~= "fly" and state ~= "fall" then
		return false
	end
	lastHitAt[player] = now
	if state == "hover" then
		count = 0 -- 最初の 1 回は数えない（ここから数える）
		speed = 1
	else
		count += 1
		if count > best then
			best = count
		end
		if count % 5 == 0 then
			speed = math.max(R.FLIGHT.FASTEST, speed * R.FLIGHT.SPEED_UP)
		end
	end
	lastHitter = player
	-- 行き先: 打った子のほかの、コートの近くの子（いなければ打った子の上）
	local others = {}
	local selfHrp = nil
	for _, entry in ipairs(nearPlayers()) do
		if entry.player ~= player then
			table.insert(others, entry.hrp)
		else
			selfHrp = entry.hrp
		end
	end
	local targetHrp = (#others > 0 and others[math.random(1, #others)]) or selfHrp
	local p0 = ball.Position
	local p1
	if targetHrp then
		p1 = targetHrp.Position + Vector3.new(0, R.ARRIVE_HEIGHT, 0)
	else
		p1 = hoverPos(now)
	end
	-- コートから遠くへ行きすぎないように（行き先は NEAR の中）
	local flat = Vector3.new(p1.X - center.X, 0, p1.Z - center.Z)
	if flat.Magnitude > R.NEAR then
		flat = flat.Unit * R.NEAR
		p1 = Vector3.new(center.X + flat.X, p1.Y, center.Z + flat.Z)
	end
	local dist = (p1 - p0).Magnitude
	local dur = math.clamp(R.FLIGHT.MIN + dist * R.FLIGHT.PER_STUD, R.FLIGHT.MIN, R.FLIGHT.MAX) * speed
	fly = { p0 = p0, p1 = p1, t0 = now, dur = dur }
	state = "fly"
	sendCount()
	return true
end

local function miss()
	state = "reset"
	resetAt = os.clock() + R.RESET_SECONDS
	if count > 0 then
		tell("rallyMiss", { count = count, best = best })
	end
	count = 0
	speed = 1
end

local function makeBall()
	local b = Instance.new("Part")
	b.Name = "RallyBall"
	b.Shape = Enum.PartType.Ball
	b.Size = Vector3.one * R.BALL_SIZE
	b.Anchored = true
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	b.CastShadow = true
	b.Material = Enum.Material.Fabric
	b.Color = Color3.fromRGB(R.COLOR[1], R.COLOR[2], R.COLOR[3])
	b.Position = hoverPos(os.clock())
	-- 白い帯（回って見える）
	local band = Instance.new("Part")
	band.Name = "Band"
	band.Shape = Enum.PartType.Cylinder
	band.Size = Vector3.new(0.5, R.BALL_SIZE + 0.04, R.BALL_SIZE + 0.04)
	band.Anchored = true
	band.CanCollide = false
	band.CanQuery = false
	band.CanTouch = false
	band.Material = Enum.Material.Fabric
	band.Color = Color3.fromRGB(R.BAND[1], R.BAND[2], R.BAND[3])
	band.CFrame = b.CFrame
	band.Parent = b
	b.Parent = Workspace
	return b, band
end

function RallyService.init()
	if not R or R.ENABLED ~= true then
		return
	end
	local c = Workspace:GetAttribute("RallyCenter")
	if typeof(c) ~= "Vector3" then
		return -- 街（百道の浜）が無い place では何もしない
	end
	center = c
	local band
	ball, band = makeBall()

	-- 技で打つ（街のモンコン・ジムのモンコンのどちらでも。届く距離と正面の向きは戦いと同じ）
	SmashCombatService.onSwing(function(attacker, technique)
		if not ball or (state ~= "hover" and state ~= "fly" and state ~= "fall") then
			return
		end
		local char = attacker.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then
			return
		end
		local to = ball.Position - hrp.Position
		local flat = Vector3.new(to.X, 0, to.Z)
		local reach = (C.REACH[technique] or 5) + R.BALL_SIZE / 2
		if flat.Magnitude > reach or math.abs(to.Y) > 7 then
			return
		end
		local look = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
		if flat.Magnitude > 0.5 and look.Magnitude > 0.01 and look.Unit:Dot(flat.Unit) < C.CONE_DOT then
			return
		end
		hit(attacker)
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastHitAt[player] = nil
		if lastHitter == player then
			lastHitter = nil
		end
	end)

	local spin = 0
	local touchAcc = 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		spin += dt * 4
		if state == "hover" then
			ball.Position = hoverPos(now)
		elseif state == "fly" then
			local a = math.clamp((now - fly.t0) / fly.dur, 0, 1)
			local p = fly.p0:Lerp(fly.p1, a) + Vector3.new(0, 4 * R.FLIGHT.APEX * a * (1 - a), 0)
			ball.Position = p
			if a >= 1 then
				state = "fall"
				fallFrom, fallT0 = p, now
			end
		elseif state == "fall" then
			local y = fallFrom.Y - (now - fallT0) * R.FALL_SPEED
			local ground = center.Y + R.BALL_SIZE / 2
			ball.Position = Vector3.new(fallFrom.X, math.max(y, ground), fallFrom.Z)
			if y <= ground then
				miss()
			end
		elseif state == "reset" then
			if now >= resetAt then
				state = "hover"
			end
		end
		band.CFrame = CFrame.new(ball.Position) * CFrame.Angles(0, spin, math.rad(90))
		-- 体でぶつかったか（10 回/秒くらい見る）
		touchAcc += dt
		if touchAcc >= 0.1 and state ~= "reset" then
			touchAcc = 0
			for _, entry in ipairs(nearPlayers()) do
				-- ジャンプしている子だけ（立っているだけで当たり続けて、勝手にラリーが続かないように）
				local hum = entry.hrp.Parent and entry.hrp.Parent:FindFirstChildOfClass("Humanoid")
				local airborne = hum ~= nil and hum.FloorMaterial == Enum.Material.Air
				if airborne and (entry.hrp.Position - ball.Position).Magnitude <= R.TOUCH + R.BALL_SIZE / 2 then
					if hit(entry.player) then
						break -- 受け付けた子だけで終わる（クールダウン中の子なら、次の子を見る）
					end
				end
			end
		end
	end)
end

return RallyService
