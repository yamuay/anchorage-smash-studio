-- P1-MOTION-001 / 002: 打撃の動き（パンチ 4 種・キック 5 種・当たったときの動き）。見た目だけ（得点・当たり・ゲージはサーバーが決める）。
-- 動きのキーフレームは CombatMotionSpecs.luau。
-- 実行時に KeyframeSequence から短いアニメーションを作って Animator で再生する（外部のアニメーション素材は使わない）。
-- 新しいキャラクター（AnimationConstraint）にも従来のキャラクター（Motor6D）にも効く。R15 のみ（Pose は R15 の体の部品名）。
--   - 自分: 入力のその場で先に再生（サーバーの返事を待たない）
--   - 他の人: サーバーが Motion（userId・技）を全員に送り、各クライアントがその人のキャラクターで再生する
local ContentProvider = game:GetService("ContentProvider")
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local CombatMotionConfig = require(Shared.CombatMotionConfig)

local player = Players.LocalPlayer

local CombatMotion = {}

local SoundFx = require(script.Parent.SoundFx) -- SOUND-001
local SPECS = require(script.Parent.CombatMotionSpecs) -- P1-MOTION-002: 技ごとの動き（キーフレーム）

-- R15 の体の部品の親（Pose は親から順につなぐ）
local PARENT = {
	LowerTorso = "HumanoidRootPart",
	UpperTorso = "LowerTorso",
	Head = "UpperTorso",
	RightUpperArm = "UpperTorso",
	RightLowerArm = "RightUpperArm",
	RightHand = "RightLowerArm",
	LeftUpperArm = "UpperTorso",
	LeftLowerArm = "LeftUpperArm",
	LeftHand = "LeftLowerArm",
	RightUpperLeg = "LowerTorso",
	RightLowerLeg = "RightUpperLeg",
	RightFoot = "RightLowerLeg",
	LeftUpperLeg = "LowerTorso",
	LeftLowerLeg = "LeftUpperLeg",
	LeftFoot = "LeftLowerLeg",
}

local STANCES = { stance = true, stanceMove = true } -- P1-MOTION-005: くり返す構え
local LEGS_OF = {} -- [足の動きの名前] = true（jabLegs など）
for name in pairs(SPECS) do
	if SPECS[name .. "Legs"] then
		LEGS_OF[name .. "Legs"] = true
	end
end

local animations = {} -- [anim 名] = Animation

local function rotation(deg)
	if not deg then
		return CFrame.identity -- そのフレームで使わない部品は休め（0 度）
	end
	-- 4〜6 番目は位置（studs。P1-MOTION-005 の腰だけ）
	return CFrame.new(deg[4] or 0, deg[5] or 0, deg[6] or 0)
		* CFrame.Angles(math.rad(deg[1] or 0), math.rad(deg[2] or 0), math.rad(deg[3] or 0))
end

local function buildAnimation(spec)
	-- この動きで使う部品。どれかのフレームで使う部品は、全フレームに Pose を作る（Pose は同じ部品どうしでしか補間されない）
	local used = {}
	for _, frame in ipairs(spec.frames) do
		for part in pairs(frame[2]) do
			if PARENT[part] then
				used[part] = true
			end
		end
	end
	local sequence = Instance.new("KeyframeSequence")
	sequence.Loop = spec.loop == true
	sequence.Priority = spec.loop and Enum.AnimationPriority.Action or Enum.AnimationPriority.Action4
	for _, frame in ipairs(spec.frames) do
		local keyframe = Instance.new("Keyframe")
		keyframe.Time = frame[1]
		local poses = {} -- [部品名] = Pose
		local function pose(name)
			if poses[name] then
				return poses[name]
			end
			local parentPose = PARENT[name] and pose(PARENT[name]) or keyframe
			local p = Instance.new("Pose")
			p.Name = name
			p.Weight = 0 -- つなぎのためだけの Pose（動かさない）。使う部品は下で 1 にする
			p.CFrame = CFrame.identity
			p.Parent = parentPose
			poses[name] = p
			return p
		end
		for part in pairs(used) do
			local p = pose(part)
			p.Weight = 1
			p.CFrame = rotation(frame[2][part])
			if frame[3] == "S" then -- 次のキーまで、ゆっくり始めてゆっくり止まる（P1-MOTION-005）
				p.EasingStyle = Enum.PoseEasingStyle.CubicV2
				p.EasingDirection = Enum.PoseEasingDirection.InOut
			end
		end
		keyframe.Parent = sequence
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = KeyframeSequenceProvider:RegisterKeyframeSequence(sequence)
	return animation
end

local function animationFor(anim)
	local a = animations[anim]
	local id = CombatMotionConfig.ANIMATION_IDS[anim]
	if a == nil and id then
		-- アップロード済みの素材（公開環境でも動く）
		a = Instance.new("Animation")
		a.AnimationId = "rbxassetid://" .. tostring(id)
		animations[anim] = a
	elseif a == nil and not RunService:IsStudio() then
		animations[anim] = false -- 素材が無く、一時 ID も使えない（公開環境）。動かないだけ
		return nil
	end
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

-- この Animator の動き（なければ読み込む）。2 つ目は、同じ Animator で読み込んだ動きの表
local function trackFor(animator, anim)
	local animation = SPECS[anim] and animationFor(anim)
	if not animation then
		return nil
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
			return nil
		end
		track = loaded
		-- 構えは技より弱くして、技が終わると自然に構えが見えるようにする（P1-MOTION-005）
		track.Priority = STANCES[anim] and Enum.AnimationPriority.Action or Enum.AnimationPriority.Action4
		track.Looped = STANCES[anim] == true
		set[anim] = track
	end
	return track, set
end

-- P1-MOTION-005: 歩いている・とんでいる・ふっとんでいるとき。足は歩きなどの動きのままにする
local function isMoving(char)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then
		return true
	end
	local v = root.AssemblyLinearVelocity
	return Vector3.new(v.X, 0, v.Z).Magnitude > 2 or math.abs(v.Y) > 3
end

-- P1-MOTION-005: 技のあとの構え。止まっていれば全身、動いていれば胸から上だけ。time がすぎたら止めて、ふだんの動きへ戻す
local stanceUntil = {} -- [Animator] = { char = キャラ, time = 終わる時刻 }
local stanceLoop = nil

local function showStance(animator, wanted)
	local set = tracks[animator]
	for name in pairs(STANCES) do
		local track = set and set[name]
		if name == wanted then
			track = track or trackFor(animator, name)
			if track and not track.IsPlaying then
				track:Play(0.12)
			end
		elseif track and track.IsPlaying then
			track:Stop(0.2)
		end
	end
end

local function stepStances()
	local now = os.clock()
	for animator, state in pairs(stanceUntil) do
		if not animator:IsDescendantOf(workspace) then
			stanceUntil[animator] = nil -- キャラクターが消えた（復活など）
		elseif now >= state.time then
			showStance(animator, nil)
			stanceUntil[animator] = nil
		else
			local moving = isMoving(state.char)
			showStance(animator, moving and "stanceMove" or "stance")
			if moving then -- 打っているとちゅうで歩き出したら、足の動きだけ止める
				for name, track in pairs(tracks[animator]) do
					if LEGS_OF[name] and track.IsPlaying then
						track:Stop(0.1)
					end
				end
			end
		end
	end
	if next(stanceUntil) == nil and stanceLoop then
		stanceLoop:Disconnect() -- だれも構えていないときは何もしない
		stanceLoop = nil
	end
end

local function playOn(char, technique)
	local anim = CombatMotionConfig.motionName(technique)
	if not char or not anim or not SPECS[anim] then
		return
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local track, set = trackFor(animator, anim)
	if not track then
		return
	end
	-- パンチの足の動き（腰の回転に合わせた足の返し）。歩きながら打つときは出さない
	local legs = anim .. "Legs"
	local legsTrack = nil
	if LEGS_OF[legs] and not isMoving(char) then
		legsTrack = trackFor(animator, legs)
	end
	-- 前の技の動きが残っていたら止める（コンビネーションで次の技へすぐつなぐ）。構えは下で続けるので止めない
	for name, other in pairs(set) do
		if other ~= track and other ~= legsTrack and not STANCES[name] and other.IsPlaying then
			other:Stop(0.05)
		end
	end
	track:Play(0.04)
	if legsTrack then
		legsTrack:Play(0.04)
	end
	if CombatMotionConfig.CLASS_OF[anim] then
		stanceUntil[animator] = { char = char, time = os.clock() + SPECS[anim].length + CombatMotionConfig.STANCE_HOLD }
		stanceLoop = stanceLoop or RunService.Heartbeat:Connect(stepStances)
	elseif not CombatMotionConfig.REACTIONS[anim] then
		showStance(animator, nil) -- 礼・ガッツポーズなどのときは構えない
		stanceUntil[animator] = nil
	end
end

-- 自分のキャラクターを、入力のその場で動かす
function CombatMotion.play(technique)
	lastLocal = os.clock()
	lastLocalTechnique = technique
	playOn(player.Character, technique)
	SoundFx.play("swing") -- SOUND-001
end

-- SOUND-001: サーバーが知らせた動きに合わせて鳴らす。のけぞり＝当たりの音、技＝ふる音、見せるだけの動き（礼など）は無音
local function soundFor(character, technique, isSelf)
	if technique == "hitLight" or technique == "hitHeavy" then
		SoundFx.hitMotion(technique == "hitHeavy", character, isSelf)
	elseif CombatMotionConfig.CLASS_OF[technique] ~= nil and not isSelf then
		SoundFx.playAt("swing", character)
	end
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
	-- アップロード済みの動きを先に読み込んでおく（最初の 1 回目の技で動かない、を防ぐ）。失敗しても遊びには関係ない
	task.spawn(function()
		local list = {}
		for anim in pairs(CombatMotionConfig.ANIMATION_IDS) do
			local a = animationFor(anim)
			if a then
				table.insert(list, a)
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
	end)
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
			soundFor(player.Character, technique, true)
			return
		end
		local other = Players:GetPlayerByUserId(userId)
		if other and other.Character then
			playOn(other.Character, technique) -- 取れなければ何もしない
			soundFor(other.Character, technique, false)
		end
	end)
end

return CombatMotion
