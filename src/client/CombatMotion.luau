-- P1-MOTION-001: 打撃の動き（ジャブ・キック・ガード）。見た目だけ（得点・当たり・ゲージはサーバーが決める）。
-- 実行時に KeyframeSequence から短いアニメーションを作って Animator で再生する（外部のアニメーション素材は使わない）。
-- 新しいキャラクター（AnimationConstraint）にも従来のキャラクター（Motor6D）にも効く。R15 のみ（Pose は R15 の体の部品名）。
--   - 自分: 入力のその場で先に再生（サーバーの返事を待たない）
--   - 他の人: サーバーが Motion（userId・技）を全員に送り、各クライアントがその人のキャラクターで再生する
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local CombatMotionConfig = require(Shared.CombatMotionConfig)

local player = Players.LocalPlayer

local CombatMotion = {}

-- R15 の体の部品の親子（Pose は親から順につなぐ）
local CHAINS = {
	RightUpperArm = { "HumanoidRootPart", "LowerTorso", "UpperTorso", "RightUpperArm" },
	LeftUpperArm = { "HumanoidRootPart", "LowerTorso", "UpperTorso", "LeftUpperArm" },
	RightUpperLeg = { "HumanoidRootPart", "LowerTorso", "RightUpperLeg" },
}

-- 動き（秒・部品ごとの回転 X 軸・度）。腕を前へ（+90）・脚を前へ（+75）。最後は休めへ戻る
local SPECS = {
	jab = { length = 0.34, frames = { { 0, {} }, { 0.07, { RightUpperArm = 90 } }, { 0.16, { RightUpperArm = 90 } }, { 0.34, {} } } },
	kick = { length = 0.45, frames = { { 0, {} }, { 0.1, { RightUpperLeg = 75 } }, { 0.24, { RightUpperLeg = 75 } }, { 0.45, {} } } },
	guard = {
		length = 0.9,
		frames = { { 0, {} }, { 0.1, { RightUpperArm = 100, LeftUpperArm = 100 } }, { 0.75, { RightUpperArm = 100, LeftUpperArm = 100 } }, { 0.9, {} } },
	},
}

local animations = {} -- [anim 名] = Animation

local function buildAnimation(spec)
	-- この動きで使う部品。どれかのフレームで使う部品は、全フレームに Pose を作る（Pose は同じ部品どうしでしか補間されない）
	local used = {}
	for _, frame in ipairs(spec.frames) do
		for part in pairs(frame[2]) do
			used[part] = true
		end
	end
	local sequence = Instance.new("KeyframeSequence")
	sequence.Loop = false
	sequence.Priority = Enum.AnimationPriority.Action4
	for _, frame in ipairs(spec.frames) do
		local keyframe = Instance.new("Keyframe")
		keyframe.Time = frame[1]
		local poses = {} -- [部品名] = Pose
		local function pose(name, parent)
			if poses[name] then
				return poses[name]
			end
			local p = Instance.new("Pose")
			p.Name = name
			p.Weight = 0
			p.CFrame = CFrame.identity
			p.Parent = parent
			poses[name] = p
			return p
		end
		pose("HumanoidRootPart", keyframe)
		for part in pairs(used) do
			local chain = CHAINS[part]
			local parent = keyframe
			for _, name in ipairs(chain) do
				parent = pose(name, parent)
			end
			parent.Weight = 1
			parent.CFrame = CFrame.Angles(math.rad(frame[2][part] or 0), 0, 0) -- 使わないフレームは休め（0 度）
		end
		keyframe.Parent = sequence
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = KeyframeSequenceProvider:RegisterKeyframeSequence(sequence)
	return animation
end

local function animationFor(anim)
	local a = animations[anim]
	if a == nil then
		local ok, result = pcall(buildAnimation, SPECS[anim])
		a = ok and result or false -- 作れなければ以後は何もしない（動かないだけ）
		if not ok then
			warn("[CombatMotion] 動きを作れない: " .. tostring(result))
		end
		animations[anim] = a
	end
	return a or nil
end

local tracks = setmetatable({}, { __mode = "k" }) -- [Animator] = { [anim 名] = AnimationTrack }
local lastLocal = -math.huge
local lastLocalTechnique = nil

local function playOn(char, technique)
	local anim = CombatMotionConfig.ANIM[technique]
	if not char or not anim or not SPECS[anim] then
		return
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	local animation = animationFor(anim)
	if not animator or not animation then
		return
	end
	local set = tracks[animator]
	if not set then
		set = {}
		tracks[animator] = set
	end
	local track = set[anim]
	if not track then
		local ok, loaded = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if not ok then
			return
		end
		track = loaded
		track.Priority = Enum.AnimationPriority.Action4
		set[anim] = track
	end
	track:Play(0.04)
end

-- 自分のキャラクターを、入力のその場で動かす
function CombatMotion.play(technique)
	lastLocal = os.clock()
	lastLocalTechnique = technique
	playOn(player.Character, technique)
end

-- 左クリック（マウス）で、ジャブ。画面のボタンや下のメニューを押したとき（processed）は動かさない
function CombatMotion.bindClick(onJab)
	if not Config.INPUT.CLICK_JAB then
		return
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			onJab()
		end
	end)
end

function CombatMotion.init()
	-- 他の人（とサーバー側の呼び出し）の動き。自分は先に動かしてあるので、その直後のサーバーからの知らせは重ねない
	Remotes.Motion.OnClientEvent:Connect(function(userId, technique)
		if typeof(userId) ~= "number" or typeof(technique) ~= "string" then
			return
		end
		if userId == player.UserId then
			if lastLocalTechnique == technique and os.clock() - lastLocal < 0.6 then
				return -- 先に動かしたのと同じ技の知らせ。重ねない（サーバーのおてほんなど、別の技は再生する）
			end
			playOn(player.Character, technique)
			return
		end
		local other = Players:GetPlayerByUserId(userId)
		if other and other.Character then
			playOn(other.Character, technique) -- 取れなければ何もしない
		end
	end)
end

return CombatMotion
