--!strict
-- TOWN-018 段階 J: 今のゲームの 3 段ジャンプ（src/client/AirJump.luau・P2-JUMP-001）と同じ決まりを、試作でも使う。
-- 今のゲームのコードが入っていると試作は止まるので、とび方の所だけをここに書く。数は Spec.AIR_JUMP。通信なし
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AirJump = {}

local RESET_STATES: { [Enum.HumanoidStateType]: boolean } = {
	[Enum.HumanoidStateType.Landed] = true,
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
	[Enum.HumanoidStateType.Climbing] = true,
	[Enum.HumanoidStateType.Swimming] = true,
	[Enum.HumanoidStateType.Seated] = true,
}

function AirJump.init(settings: { EXTRA: number, POWER_RATIO: number, GAP: number })
	local player = Players.LocalPlayer
	local used = 0 -- 今の空中で使った回数
	local lastJumpAt = -math.huge

	local function watch(character: Model)
		used = 0
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if not humanoid then
			return
		end
		humanoid.StateChanged:Connect(function(_, new)
			if new == Enum.HumanoidStateType.Jumping and used == 0 then
				lastJumpAt = os.clock() -- 地面からとんだ。すぐ空中のジャンプが出ないように
			end
			if RESET_STATES[new] then
				used = 0
			end
		end)
	end

	UserInputService.JumpRequest:Connect(function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not humanoid or not root or humanoid.Health <= 0 or root.Anchored then
			return
		end
		if humanoid.PlatformStand or humanoid.Sit or humanoid:GetState() ~= Enum.HumanoidStateType.Freefall then
			return -- 地面のジャンプは、Roblox のふつうのジャンプにまかせる
		end
		local now = os.clock()
		if used >= settings.EXTRA or now - lastJumpAt < settings.GAP then
			return
		end
		local ground = if humanoid.UseJumpPower
			then humanoid.JumpPower
			else math.sqrt(2 * Workspace.Gravity * math.max(humanoid.JumpHeight, 0))
		local speed = ground * settings.POWER_RATIO
		if speed <= 0 then
			return
		end
		used += 1
		lastJumpAt = now
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(v.X, speed, v.Z) -- 落ちている速さを消して、地面と同じ高さまで上がる
	end)
	player.CharacterAdded:Connect(watch)
	if player.Character then
		task.spawn(watch, player.Character)
	end
end

return AirJump
