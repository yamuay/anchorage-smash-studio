--!strict
-- MOTION-BIO-001（オーナー 2026-12-31）: 打つ体の手足を、その場に合わせて少し直す（IK）。見た目だけ（当たり・場所・得点は変えない）。
--   ・足: 止まって打つ間、床に付けた足のつま先の付け根を、付いた所に止めておく（坂・段・マットのふちでも、うかない・すべらない）
--   ・手足の先: 当たる秒の前後だけ、相手の胸・腰・ももへ少しよせる（頭はねらわない）
-- Roblox の IKControl を使う。プレイヤーもコーチ・ナカマル・神さま（サーバーの人形）も同じ。大きな体（SCALE_MAX より大きい）は使わない
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatMotionConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CombatMotionConfig")) :: any
local IK = CombatMotionConfig.IK

local CombatIK = {}

-- 技ごと: hit = 当たる秒・feet = 床に付けておく足・hand = 打つ手足・at = よせる相手の部品
local MOVES: { [string]: any } = {
	jab = { hit = 0.08, feet = { "Right" }, limb = "LeftHand", root = "LeftUpperArm", at = "UpperTorso" }, -- 左足はふみこむ
	straight = { hit = 0.08, feet = { "Left", "Right" }, limb = "RightHand", root = "RightUpperArm", at = "UpperTorso" },
	hook = { hit = 0.08, feet = { "Left", "Right" }, limb = "LeftHand", root = "LeftUpperArm", at = "UpperTorso" },
	uppercut = { hit = 0.08, feet = { "Left", "Right" }, limb = "RightHand", root = "RightUpperArm", at = "UpperTorso" },
	lowKick = { hit = 0.15, feet = { "Left" }, plant = { 0.07, 0.21 }, limb = "RightFoot", root = "RightUpperLeg", at = "LeftUpperLeg" },
	middleKick = { hit = 0.15, feet = { "Left" }, plant = { 0.08, 0.21 }, limb = "RightFoot", root = "RightUpperLeg", at = "LowerTorso" },
	teep = { hit = 0.15, feet = { "Left" }, plant = { 0.08, 0.22 }, limb = "RightFoot", root = "RightUpperLeg", at = "LowerTorso" },
	knee = { hit = 0.15, feet = { "Left" }, plant = { 0.08, 0.21 } },
	highKick = { hit = 0.3, feet = { "Left" }, plant = { 0.22, 0.37 }, limb = "RightFoot", root = "RightUpperLeg", at = "UpperTorso" },
}

type Rig = { [string]: { control: IKControl, target: Attachment, effector: Attachment? } }
local rigs: { [Humanoid]: Rig } = {} -- 体が消えたら自分で消す（弱い表にすると、体があっても中身が消える）
local active: { [Humanoid]: any } = {}
local loop: RBXScriptConnection? = nil

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function release(rig: Rig)
	for _, c in pairs(rig) do
		c.control.Weight = 0
		c.control.Enabled = false
	end
end

-- この人の IK（なければ作る）。name = 手足の部品の名前。足は、つま先の付け根を動かす
local function controlFor(char: Model, humanoid: Humanoid, name: string, rootName: string, isFoot: boolean)
	local rig = rigs[humanoid]
	if not rig then
		rig = {}
		rigs[humanoid] = rig
		-- 体が消えた時と、遠くへ行って Workspace から外れた時（ストリーミング）に、床の印もいっしょに片づける。もどって来たら作り直す
		local links: { RBXScriptConnection } = {}
		local function forget()
			for _, link in ipairs(links) do
				link:Disconnect()
			end
			if rigs[humanoid] ~= rig then
				return
			end
			active[humanoid] = nil
			rigs[humanoid] = nil
			for _, c in pairs(rig) do
				c.control:Destroy()
				c.target:Destroy()
				if c.effector then
					c.effector:Destroy()
				end
			end
		end
		links[1] = humanoid.Destroying:Connect(forget)
		links[2] = humanoid.AncestryChanged:Connect(function()
			if not humanoid:IsDescendantOf(Workspace) then
				forget()
			end
		end)
	end
	local key = if isFoot then name .. "Plant" else name
	local c = rig[key]
	if c and c.control.EndEffector and c.control.EndEffector:IsDescendantOf(char) then
		return c
	end
	local limb, chain = char:FindFirstChild(name), char:FindFirstChild(rootName)
	if not (limb and limb:IsA("BasePart") and chain and chain:IsA("BasePart")) then
		return nil
	end
	if c then
		c.control:Destroy()
		c.target:Destroy()
	end
	local target = Instance.new("Attachment")
	target.Name = "CombatIKTarget"
	target.Parent = Workspace.Terrain
	local effector: Attachment? = nil
	if isFoot then
		local ball = Instance.new("Attachment")
		ball.Name = "CombatIKBall"
		ball.Position = Vector3.new(0, -limb.Size.Y / 2, -limb.Size.Z * 0.25)
		ball.Parent = limb
		effector = ball
	end
	local control = Instance.new("IKControl")
	control.Name = "CombatIK" .. key
	control.Type = Enum.IKControlType.Position
	control.ChainRoot = chain
	control.EndEffector = effector or limb
	control.Target = target
	control.SmoothTime = 0
	control.Weight = 0
	control.Enabled = false
	control.Parent = humanoid
	local made = { control = control, target = target, effector = effector }
	rig[key] = made
	return made
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

-- つま先の付け根が付く床の場所。床が近くになければ nil（足は動きのまま）
local function groundUnder(char: Model, point: Vector3): Vector3?
	rayParams.FilterDescendantsInstances = { char }
	local hit = Workspace:Raycast(point + Vector3.new(0, 1.2, 0), Vector3.new(0, -2.2, 0), rayParams)
	return if hit and hit.Normal.Y > 0.6 then Vector3.new(point.X, hit.Position.Y + 0.02, point.Z) else nil
end

local near = OverlapParams.new()
near.FilterType = Enum.RaycastFilterType.Exclude
near.MaxParts = 60

-- 目の前の相手の部品（胸・腰・もも）。いなければ nil
local function foePart(char: Model, root: BasePart, at: string): BasePart?
	near.FilterDescendantsInstances = { char }
	local best, bestD = nil, IK.AIM_RANGE
	local seen = {}
	for _, part in ipairs(Workspace:GetPartBoundsInRadius(root.Position + root.CFrame.LookVector * 2.5, IK.AIM_RANGE * 0.7, near)) do
		local model = part.Parent
		if model and model:IsA("Model") and not seen[model] then
			seen[model] = true
			local target = model:FindFirstChildOfClass("Humanoid") and model:FindFirstChild(at)
			if target and target:IsA("BasePart") then
				local to = flat(target.Position - root.Position)
				if to.Magnitude > 0.1 and to.Magnitude < bestD and to.Unit:Dot(root.CFrame.LookVector) > 0.7 then
					best, bestD = target, to.Magnitude
				end
			end
		end
	end
	return best
end

local function step()
	local now = os.clock()
	for humanoid, a in pairs(active) do
		local t = now - a.t0
		local root = a.root
		if t >= a.length or not root:IsDescendantOf(Workspace) or humanoid.PlatformStand or humanoid.Health <= 0 then
			active[humanoid] = nil
			release(rigs[humanoid] or {})
			continue
		end
		if a.feet and flat(root.AssemblyLinearVelocity).Magnitude > 2 then
			for _, c in ipairs(a.feet) do -- 歩き出したら、足をはなす
				c.control.Enabled = false
			end
			a.feet = nil
		end
		if a.feet and t >= a.on then
			if not a.planted then
				-- 動きが足を構えの所へ置いてから、その場所をおぼえる
				a.planted = true
				local keep = {}
				for _, c in ipairs(a.feet) do
					local spot = groundUnder(a.char, (c.effector :: Attachment).WorldPosition)
					if spot then
						c.target.WorldPosition = spot
						table.insert(keep, c)
					end
				end
				a.feet = keep
			end
			local w = math.clamp((t - a.on) / a.rise, 0, 1) * math.clamp((a.off - t) / a.fall, 0, 1)
			for _, c in ipairs(a.feet) do
				c.control.Enabled = true
				c.control.Weight = IK.FOOT * w
			end
		end
		if a.aim then
			local w = 1 - math.abs(t - a.hit) / IK.AIM_WINDOW
			if a.aimAt.Parent == nil or t > a.hit + IK.AIM_WINDOW then
				a.aim.control.Enabled = false
				a.aim = nil
			elseif w > 0 then
				a.aim.target.WorldPosition = a.aimAt.Position
				a.aim.control.Enabled = true
				a.aim.control.Weight = IK.AIM * w
			end
		end
	end
	if next(active) == nil and loop then
		loop:Disconnect()
		loop = nil
	end
end

-- 前の技の直し（床に付けた足・よせる手足）を、すぐやめる。ほかの動き（のけぞり・礼など）が始まった時に呼ぶ
function CombatIK.stop(char: Model?)
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if humanoid and active[humanoid] then
		active[humanoid] = nil
		release(rigs[humanoid] or {})
	end
end

-- 技が始まった。char の足を止め、手足の先を相手へよせる（technique は技の名前。技でない動きなら、前の技の直しをやめるだけ）
function CombatIK.strike(char: Model?, technique: string)
	CombatIK.stop(char)
	local move = MOVES[technique]
	if not (IK and IK.ENABLED and move and char and char:IsDescendantOf(Workspace)) then -- もう Workspace から外れた体には作らない
		return
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if not (humanoid and root and root:IsA("BasePart") and camera) or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	if (root.Position - camera.CFrame.Position).Magnitude > IK.DIST or char:GetScale() > IK.SCALE_MAX then
		return
	end
	-- 一度に直す体の数（重さのため）。自分はいつも直し、数に入れない
	local mine = Players.LocalPlayer.Character
	if char ~= mine then
		local count = 0
		for _, other in pairs(active) do
			count += if other.char ~= mine then 1 else 0
		end
		if count >= IK.MAX then
			return
		end
	end
	local a: any = { char = char, root = root, t0 = os.clock(), hit = move.hit, length = CombatMotionConfig.LENGTH[technique] }
	-- 軸足を床に止める間。ふみこむ技は、足が着いてから、もどり始めるまで
	local plant = move.plant
	a.on, a.off = if plant then plant[1] else 0.05, if plant then plant[2] else a.length
	a.rise, a.fall = if plant then 0.04 else 0.06, if plant then 0.05 else 0.16
	if flat(root.AssemblyLinearVelocity).Magnitude <= 2 and math.abs(root.AssemblyLinearVelocity.Y) <= 3 then
		a.feet = {}
		for _, side in ipairs(move.feet) do
			local c = controlFor(char, humanoid, side .. "Foot", side .. "UpperLeg", true)
			if c then
				table.insert(a.feet, c)
			end
		end
	end
	if move.limb then
		local at = foePart(char, root, move.at)
		local limbRoot = char:FindFirstChild(move.root)
		-- とどかない遠さの相手へは、のばさない
		if at and limbRoot and limbRoot:IsA("BasePart") and (at.Position - limbRoot.Position).Magnitude <= IK.REACH then
			a.aim = controlFor(char, humanoid, move.limb, move.root, false)
			a.aimAt = at
		end
	end
	active[humanoid] = a
	loop = loop or RunService.PreAnimation:Connect(step)
end

return CombatIK
