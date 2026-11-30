-- P2-JUMP-001: 3 段ジャンプ（地面からのジャンプ＋空中でもう 2 回）。オーナー 2026-11-30「ジャンプは3段ジャンプまでできるようにして」。
-- ジムのリングでも街でも同じ。パソコンのスペース・スマホのジャンプボタン・コントローラーのどれでも動く
-- （Roblox がジャンプの入力ごとに出す UserInputService.JumpRequest を使う。新しいボタンは作らない）。
-- 自分の体は自分のクライアントが動かしている（ネットワークの持ち主）ので、空中のジャンプもクライアントだけで決める（通信なし）。
-- ダメージ・ゲージ・ふっとびの数値（§8-SMASH の凍結値）は変えない。リングアウトの判定（サーバー）もそのまま。
-- とべないとき: ふっとばされている最中（PlatformStand・サーバーが体を持っている）・すわっている・たおれている・水の中・はしご。
-- 地面・水・はしごにつくと、空中の回数は 0 にもどる。ふっとばされた動きが終わったときも 0 にもどす（空中で立て直せるように）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local AJ = Config.AIR_JUMP

local AirJump = {}

local player = Players.LocalPlayer
local used = 0 -- 今の空中で使った回数
local lastJumpAt = -math.huge -- さいごにとんだ時刻（地面のジャンプもふくむ）

-- 地面・水・はしごについたら、空中の回数をもどす
local RESET_STATES = {
	[Enum.HumanoidStateType.Landed] = true,
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
	[Enum.HumanoidStateType.Climbing] = true,
	[Enum.HumanoidStateType.Swimming] = true,
	[Enum.HumanoidStateType.Seated] = true,
}

-- 地面からのジャンプと同じ上向きの速さ（JumpPower か JumpHeight のどちらを使う体かで変える）
local function jumpSpeed(humanoid)
	if humanoid.UseJumpPower then
		return humanoid.JumpPower
	end
	return math.sqrt(2 * Workspace.Gravity * math.max(humanoid.JumpHeight, 0))
end

local function onJumpRequest()
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	if humanoid.PlatformStand or humanoid.Sit or root.Anchored then
		return -- ふっとばされている最中・すわっている・止められている
	end
	if humanoid:GetState() ~= Enum.HumanoidStateType.Freefall then
		return -- 地面のジャンプは Roblox のふつうのジャンプにまかせる
	end
	local now = os.clock()
	-- ボタンを押しっぱなしにすると JumpRequest は続けて来る。1 回とぶごとに少し間をあける
	if used >= AJ.EXTRA or now - lastJumpAt < AJ.GAP then
		return
	end
	local speed = jumpSpeed(humanoid) * AJ.POWER_RATIO
	if speed <= 0 then
		return -- ジャンプが止められている体（JumpPower 0 など）はとばない
	end
	used += 1
	lastJumpAt = now
	humanoid:ChangeState(Enum.HumanoidStateType.Jumping) -- ジャンプの動き（アニメーション）を出す
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(v.X, speed, v.Z) -- 落ちている速さを消して、地面と同じ高さまで上がる
end

local function watchCharacter(char)
	used = 0
	local humanoid = char:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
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
	humanoid:GetPropertyChangedSignal("PlatformStand"):Connect(function()
		if not humanoid.PlatformStand then
			used = 0 -- ふっとばされた動きが終わった
		end
	end)
end

function AirJump.init()
	if not AJ or AJ.ENABLED ~= true then
		return
	end
	UserInputService.JumpRequest:Connect(onJumpRequest)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
end

return AirJump
