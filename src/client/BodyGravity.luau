-- TOWN-JUMP-001（Ryota 2026-12-13「小さいときにジャンプ力が低く、大きいときは重力が低くなっているので統一してください。」）:
-- 実寸の街の 13 倍の体だけ、空中で、自分の体に下向きの力（重さ × (倍率 − 1) × 重力）を足して、重力を倍率の分だけ強く見せる。
-- 倍率はサーバー（SizeService）が Player の属性 BodyGravity に書く（13 倍で街を歩いている間だけ 13・ほかは nil）。
-- Workspace.Gravity（全員の重力）は変えない。自分の体は自分のクライアントが動かしている（ネットワークの持ち主）ので、
-- 力の部品はこのクライアントの中だけに作る（ほかの人には同じ動きが体の位置として伝わる）。
-- 力を入れない所: 地面に立っている（足がしずまないように）・ふっとばされている最中（PlatformStand・FlyFloat が優先）・
-- すわっている・止められている・水の中・はしご・大きさが変わっている最中
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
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

-- 大きい体は、足もとを調べる線も長いので、Roblox の「ジャンプ中」（上向きの速さをそのまま保つ状態・重力も足した力もきかない）が
-- 1 倍より何コマも長く続き、そのぶん高く上がりすぎる（Play で 13 倍の 1 段が体の 2.83 倍・1 倍は 2.27 倍）。
-- 1 倍と同じく 1 コマで「落ちている」状態にうつす（1 倍は自然に 1 コマでうつる）
local function watchCharacter(char: Model)
	local humanoid = char:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	humanoid.StateChanged:Connect(function(_, new)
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
	player.CharacterRemoving:Connect(clear)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

return BodyGravity
