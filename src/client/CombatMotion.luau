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
local CombatIK = require(script.Parent.CombatIK) -- MOTION-BIO-001: 床に付けた足と、打つ手足の先の直し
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

-- [Animator] = { [anim 名] = AnimationTrack }。MOTION-BIO-001: 弱い表（__mode = "k"）にしない。Animator がゲームにあっても中身が消え、
-- 前の動きを止められなくなる（Studio で確認）。体が消えた時に自分で消す
local tracks = {}
local motionToken = {} -- [Animator] = 動きの通し番号（着地を待つ間に次の動きが来たら、待つのをやめる）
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
		animator.Destroying:Once(function()
			tracks[animator] = nil
			motionToken[animator] = nil
		end)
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

-- FEEL-001: ヒットストップ（見た目だけ）。この Animator の打撃の動きを until まで止める（速さ 0）。
-- 止めている間に始まった動き（当てられた子ののけぞりなど）も、始まってすぐ止めて、止めおわりに動きだす。
local HS = Config.SMASH.HITFEEL.HITSTOP
local stopUntil = {} -- [Animator] = 止めおわる時刻
-- [AnimationTrack] = { speed = 止める前の速さ, animator = どの体の動きか }。
-- このクライアントが読み込んだ動き（tracks）だけでなく、サーバーが再生した動き（コーチ・神さまののけぞり）も入る（PC 確認 2026-12-27）
local stopped = {}
local stopLoop = nil
local stopWatch = {} -- [Animator] = 止めている間に始まった動きを止めるつなぎ（AnimationPlayed）
-- 当てられた体で止めるのは、打撃とのけぞり（優先度 Action 以上）だけ。歩き・走り・ジャンプ（Animate の Core・Idle・Movement）は止めない（Codex A1 P2）
local STRIKE_PRIORITY = {
	[Enum.AnimationPriority.Action] = true,
	[Enum.AnimationPriority.Action2] = true,
	[Enum.AnimationPriority.Action3] = true,
	[Enum.AnimationPriority.Action4] = true,
}

local function hold(track, animator)
	if stopped[track] == nil then
		stopped[track] = { speed = track.Speed, animator = animator }
	end
	track:AdjustSpeed(0) -- 止めている間にもう一度 Play された動きも止める（Play で速さが 1 にもどるため）
end

local function stepStops()
	local now = os.clock()
	local done = nil
	for animator, t in pairs(stopUntil) do
		if now >= t or not animator:IsDescendantOf(workspace) then
			stopUntil[animator] = nil
			done = done or {}
			done[animator] = true
		end
	end
	if done then
		for animator in pairs(done) do
			if stopWatch[animator] then
				stopWatch[animator]:Disconnect()
				stopWatch[animator] = nil
			end
		end
		for track, info in pairs(stopped) do
			if done[info.animator] then
				stopped[track] = nil
				-- 止めている間にほかの所（Animate など）が速さを変えていたら、そのままにする
				if track.Speed == 0 then
					track:AdjustSpeed(info.speed > 0 and info.speed or 1)
				end
			end
		end
	end
	if next(stopUntil) == nil and stopLoop then
		stopLoop:Disconnect()
		stopLoop = nil
		table.clear(stopped) -- 消えたキャラの動きを残さない
		for animator, conn in pairs(stopWatch) do
			conn:Disconnect()
			stopWatch[animator] = nil
		end
	end
end

local function animatorOf(char)
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid:FindFirstChildOfClass("Animator")
end

local function freeze(animator, seconds, onlyMove)
	if not animator or not HS or not HS.ENABLED or not (seconds > 0) then
		return false
	end
	local set = tracks[animator]
	local any = false
	if onlyMove then
		-- 自分の技だけ。まだ動きのとちゅう（のこり 30% より前）のときだけ止める。足の動き（jabLegs など）も、その技を止めたらいっしょに止める
		if not set then
			return false
		end
		local held = {}
		for name, track in pairs(set) do
			if track.IsPlaying and CombatMotionConfig.CLASS_OF[name] and track.Length > 0 and track.TimePosition < track.Length * 0.7 then
				hold(track, animator)
				held[name] = true
				any = true
			end
		end
		for name, track in pairs(set) do
			if LEGS_OF[name] and track.IsPlaying and held[string.sub(name, 1, -5)] then
				hold(track, animator)
			end
		end
		if not any then
			return false
		end
	else
		-- 当てられた体: その体で今動いている打撃とのけぞりを止める。コーチや神さまののけぞりはサーバーが再生していて
		-- tracks に入らないので、Animator から直接とる（このクライアントの見た目だけ・サーバーの動きは変わらない）
		local function strike(track)
			if track.Speed <= 0 or not STRIKE_PRIORITY[track.Priority] then
				return false
			end
			for n, t in pairs(set or {}) do
				if t == track then
					return not STANCES[n] -- 自分の構えは止めない
				end
			end
			return true
		end
		local ok, playing = pcall(function()
			return animator:GetPlayingAnimationTracks()
		end)
		for _, track in ipairs(ok and playing or {}) do
			if strike(track) then
				hold(track, animator)
				any = true
			end
		end
		-- 知らせより少しおくれてサーバーから届くのけぞりも、止めている間に始まったら止める（Codex A1 P2）。止めおわりに切る
		if not stopWatch[animator] then
			stopWatch[animator] = animator.AnimationPlayed:Connect(function(track)
				local t = stopUntil[animator]
				if t and os.clock() < t and strike(track) then
					hold(track, animator)
				end
			end)
		end
	end
	stopUntil[animator] = math.max(stopUntil[animator] or 0, os.clock() + seconds)
	stopLoop = stopLoop or RunService.Heartbeat:Connect(stepStops)
	return true
end

-- MOTION-BIO-001: 着地の動き（land）は、足が床に着いてから流す。まだ空中なら、着くまで（長くて LAND_WAIT 秒）待つ
local LAND_WAIT = 0.6
local FLY = { flyBack = true, flyFront = true, flyTuck = true }

-- 足が床に着いているか。ほかの人の体は、この画面では FloorMaterial がいつも Air のことがあるので、下へのレイでも見る
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
floorParams.RespectCanCollide = true
local function onFloor(char, humanoid, root)
	if humanoid.FloorMaterial ~= Enum.Material.Air then
		return true
	end
	floorParams.FilterDescendantsInstances = { char }
	local reach = root.Size.Y / 2 + humanoid.HipHeight + 0.5 * char:GetScale()
	return workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), floorParams) ~= nil
end

local playOn
function playOn(char, technique, landed)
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
	motionToken[animator] = (motionToken[animator] or 0) + 1
	if anim == "land" and not landed then
		local token = motionToken[animator]
		local root = char:FindFirstChild("HumanoidRootPart")
		task.spawn(function()
			local t0 = os.clock()
			local down = false -- 上がりきった所（たての速さが 0 に近い）でも、床に着くまでは待つ
			while root and root.Parent and motionToken[animator] == token do
				down = onFloor(char, humanoid, root)
				if down or os.clock() - t0 >= LAND_WAIT then
					break
				end
				task.wait()
			end
			if motionToken[animator] ~= token or not char.Parent then
				return
			end
			if not down then
				for name in pairs(FLY) do -- まだ落ちている: ふつうの落ちる動きへもどす
					if set[name] and set[name].IsPlaying then
						set[name]:Stop(0.2)
					end
				end
				return
			end
			playOn(char, technique, true)
		end)
		return
	end
	local fade = CombatMotionConfig.fadeOf(anim)
	-- パンチの足の動き（腰の回転に合わせた足の返し）。歩きながら打つときは出さない
	local legs = anim .. "Legs"
	local legsTrack = nil
	if LEGS_OF[legs] and not isMoving(char) then
		legsTrack = trackFor(animator, legs)
	end
	-- 前の技の動きが残っていたら止める（コンビネーションで次の技へすぐつなぐ）。構えは下で続けるので止めない
	for name, other in pairs(set) do
		if other ~= track and other ~= legsTrack and not STANCES[name] and other.IsPlaying then
			other:Stop(math.max(fade, 0.05))
		end
	end
	track:Play(fade)
	if legsTrack then
		legsTrack:Play(fade)
	end
	CombatIK.strike(char, anim)
	if stopUntil[animator] and os.clock() < stopUntil[animator] then
		hold(track, animator) -- FEEL-001: ヒットストップの間に始まった動きは、止めおわりから動く
		if legsTrack then
			hold(legsTrack, animator)
		end
	end
	if CombatMotionConfig.CLASS_OF[anim] then
		stanceUntil[animator] = { char = char, time = os.clock() + SPECS[anim].length + CombatMotionConfig.STANCE_HOLD }
		stanceLoop = stanceLoop or RunService.Heartbeat:Connect(stepStances)
	elseif anim == "land" then
		-- MOTION-BIO-001: 着地したら、すぐガードにもどる（少しだけ構えを続ける）
		stanceUntil[animator] = { char = char, time = os.clock() + SPECS.land.length + 0.5 }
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

-- FEEL-001: 自分の技が当たった（サーバーの知らせ "hit"）。まだ技の動きのとちゅうなら、一瞬止める
function CombatMotion.hitStopSelf(heavy)
	if not HS then
		return
	end
	freeze(animatorOf(player.Character), heavy and HS.SECONDS.heavy or HS.SECONDS.light, true)
end

-- FEEL-001: 当てられた体（サーバーの知らせ "hitFlash" の target）。その体の打撃の動きと、すぐあとののけぞりを一瞬止める
function CombatMotion.hitStopBody(body, heavy)
	if not HS or typeof(body) ~= "Instance" or not body:IsA("Model") then
		return
	end
	local animator = animatorOf(body)
	if not animator then
		return
	end
	-- 今は何も動いていなくても時刻は置く（のけぞりがこのあとこのクライアントで始まったら、playOn が止める）
	freeze(animator, heavy and HS.SECONDS.heavy or HS.SECONDS.light, false)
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
		if typeof(userId) == "Instance" and userId:IsA("Model") and typeof(technique) == "string" then
			CombatIK.strike(userId, technique) -- MOTION-BIO-001: コーチ・ナカマル・神さま（動きはサーバーが再生している）
			return
		end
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
