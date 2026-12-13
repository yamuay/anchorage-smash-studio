-- TOWN-JUMP-001（Ryota 2026-12-13「小さいときにジャンプ力が低く、大きいときは重力が低くなっているので統一してください。」）:
-- 実寸の街の 13 倍の体だけ、空中で、自分の体に下向きの力（重さ × (倍率 − 1) × 重力）を足して、重力を倍率の分だけ強く見せる。
-- 倍率はサーバー（SizeService）が Player の属性 BodyGravity に書く（13 倍で街を歩いている間だけ 13・ほかは nil）。
-- Workspace.Gravity（全員の重力）は変えない。自分の体は自分のクライアントが動かしている（ネットワークの持ち主）ので、
-- 力の部品はこのクライアントの中だけに作る（ほかの人には同じ動きが体の位置として伝わる）。
-- 力を入れない所: 地面に立っている（足がしずまないように）・ふっとばされている最中（PlatformStand・FlyFloat が優先）・
-- すわっている・止められている・水の中・はしご・大きさが変わっている最中
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local BodyGravity = {}

local player = Players.LocalPlayer
local NAME = "TownBodyGravity"

local OFF_STATES = {
	[Enum.HumanoidStateType.Swimming] = true,
	[Enum.HumanoidStateType.Climbing] = true,
	[Enum.HumanoidStateType.Seated] = true,
	[Enum.HumanoidStateType.Dead] = true,
	[Enum.HumanoidStateType.Physics] = true,
	[Enum.HumanoidStateType.PlatformStanding] = true,
}

local force: VectorForce? = nil
local attach: Attachment? = nil

local function clear()
	if force then
		force:Destroy()
	end
	if attach then
		attach:Destroy()
	end
	force, attach = nil, nil
end

-- 今この体に足す下向きの力（studs・質量の単位）。足さないときは 0
local function wanted(char: Model?): (number, BasePart?)
	local mult = player:GetAttribute("BodyGravity")
	if type(mult) ~= "number" or mult <= 1 or not char then
		return 0, nil
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 or humanoid.PlatformStand or humanoid.Sit or root.Anchored then
		return 0, root
	end
	if root:FindFirstChild("FlyFloat") or player:GetAttribute("BodySizing") == true then
		return 0, root -- ふっとびの浮き（サーバー）が優先・大きさが変わっている最中
	end
	local st = humanoid:GetState()
	if OFF_STATES[st] then
		return 0, root -- 水・はしご・すわっている など
	end
	-- 空中だけ。とび上がった直後は足もとの材質がまだ地面のことがあるので、ジャンプ・落ちている状態なら空中とみる
	local airborne = st == Enum.HumanoidStateType.Jumping or st == Enum.HumanoidStateType.Freefall or humanoid.FloorMaterial == Enum.Material.Air
	if not airborne then
		return 0, root -- 地面の上（足がしずまない）
	end
	return root.AssemblyMass * (mult - 1) * Workspace.Gravity, root
end

local function step()
	local amount, root = wanted(player.Character)
	if amount <= 0 or not root then
		if force then
			force.Enabled = false
		end
		return
	end
	if not force or force.Parent ~= root then
		clear()
		local a = Instance.new("Attachment")
		a.Name = NAME .. "At"
		a.Parent = root
		local f = Instance.new("VectorForce")
		f.Name = NAME
		f.Attachment0 = a
		f.RelativeTo = Enum.ActuatorRelativeTo.World
		f.ApplyAtCenterOfMass = true
		f.Parent = root
		attach, force = a, f
	end
	local f = force :: VectorForce
	f.Force = Vector3.new(0, -amount, 0)
	f.Enabled = true
end

-- TOWN-JUMP-002: 13 倍の体は着地がとても速い（約 850 studs/秒）ので、着地した 2 コマほどの「着地」状態の間に
-- ジャンプを押すと、Roblox がその押した分を使わずに捨てることがある（Play で、着地中に 70 ミリ秒押した 4 回のうち 2 回、上がらなかった）。
-- 着地中に押されたジャンプは覚えておき、立った（Running）コマで、ふつうの地面のジャンプと同じ速さでとばす
local LANDED_BUFFER = 0.25 -- 秒。押してからこれより長くたったら、もう使わない
local GROUND_STATES = {
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
}

local pendingAt: number? = nil -- 着地中に押された時刻（今の体だけ）

local function isGiant(): boolean
	local mult = player:GetAttribute("BodyGravity")
	return type(mult) == "number" and mult > 1
end

local function onJumpRequest()
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if humanoid and isGiant() and humanoid:GetState() == Enum.HumanoidStateType.Landed then
		pendingAt = os.clock()
	end
end

-- 大きい体は、足もとを調べる線も長いので、Roblox の「ジャンプ中」（上向きの速さをそのまま保つ状態・重力も足した力もきかない）が
-- 1 倍より何コマも長く続き、そのぶん高く上がりすぎる（Play で 13 倍の 1 段が体の 2.83 倍・1 倍は 2.27 倍）。
-- 1 倍と同じく 1 コマで「落ちている」状態にうつす（1 倍は自然に 1 コマでうつる）
local function watchCharacter(char: Model)
	local humanoid = char:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	local root = char:WaitForChild("HumanoidRootPart", 10)
	pendingAt = nil

	humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Landed then
			return -- 着地中: 押されたら覚えておく（上の JumpRequest）
		end
		local at = pendingAt
		pendingAt = nil
		if at and GROUND_STATES[new] and isGiant() and os.clock() - at <= LANDED_BUFFER then
			local r = root :: BasePart?
			if r and r:IsA("BasePart") and humanoid.Health > 0 and not humanoid.PlatformStand and not humanoid.Sit and not r.Anchored then
				local speed = if humanoid.UseJumpPower then humanoid.JumpPower else math.sqrt(2 * Workspace.Gravity * math.max(humanoid.JumpHeight, 0))
				if speed > 0 then
					-- 立ったコマですぐとばす（ジャンプ状態に入ると、下の見はりが 1 コマで「落ちている」にうつす）
					task.defer(function()
						if humanoid.Parent and GROUND_STATES[humanoid:GetState()] then
							humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
							local v = r.AssemblyLinearVelocity
							r.AssemblyLinearVelocity = Vector3.new(v.X, speed, v.Z)
						end
					end)
				end
			end
			return
		end
		local mult = player:GetAttribute("BodyGravity")
		if new ~= Enum.HumanoidStateType.Jumping or type(mult) ~= "number" or mult <= 1 then
			return
		end
		RunService.PostSimulation:Once(function()
			if humanoid.Parent and humanoid:GetState() == Enum.HumanoidStateType.Jumping then
				humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
			end
		end)
	end)
end

function BodyGravity.init()
	-- 物理の計算の直前に毎回決める（着地した次のコマで力を消す）
	RunService.PreSimulation:Connect(step)
	UserInputService.JumpRequest:Connect(onJumpRequest) -- TOWN-JUMP-002
	player.CharacterRemoving:Connect(clear)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

return BodyGravity
