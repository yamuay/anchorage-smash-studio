-- キャラクターの動き（パンチ・キック・ガード）。見た目だけ（得点・当たり・ゲージには関係しない）。
-- 動きそのものは各クライアントが再生する（src/client/CombatMotion.luau）。ここはサーバーが「だれがどの技」かを全員に伝えるだけ。
-- 新しいキャラクター（AnimationConstraint）では、従来の関節（Motor6D）を回す方法が効かないため、この形にした。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)

local CombatMotionConfig = require(ReplicatedStorage:WaitForChild("Shared").CombatMotionConfig)

local BodyMotion = {}

local npcTracks = {} -- [Animator] = { [動きの名前] = AnimationTrack }（コーチ用）。弱い表にすると人形があっても中身が消えるので、人形が消えた時に自分で消す

local strikeUntil = {} -- [Animator] = 技の動きが終わる os.clock()。その前にほかの動きが始まったら、足と手先の直しをやめる知らせを送る

local npcToken = {} -- [Animator] = 動きの通し番号（着地を待つ間に次の動きが来たら、待つのをやめる）

local function npcTrack(animator, name, id)
	local set = npcTracks[animator]
	if not set then
		set = {}
		npcTracks[animator] = set
		animator.Destroying:Once(function()
			npcTracks[animator] = nil
			strikeUntil[animator] = nil
			npcToken[animator] = nil
		end)
	end
	local track = set[name]
	if not track then
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. tostring(id)
		local ok, loaded = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if not ok then
			return nil
		end
		track = loaded
		track.Priority = Enum.AnimationPriority.Action4
		set[name] = track
	end
	return track
end

-- 立っている位置のまま、targetPos のほうを向く
function BodyMotion.faceToward(char, targetPos)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local p = root.Position
	local flat = Vector3.new(targetPos.X, p.Y, targetPos.Z)
	if (flat - p).Magnitude > 0.1 then
		char:PivotTo(CFrame.lookAt(p, flat))
	end
end

-- technique: "punch" | "jab" | "kick" | "frontKick" | "smashKick" | "guard"。char の持ち主（本物のプレイヤー）の userId で全員に伝える
-- landed: 着地の動きだけで使う（床に着いたのを確かめたあと）
function BodyMotion.play(char, technique, landed)
	local owner = Players:GetPlayerFromCharacter(char)
	if owner then
		Remotes.Motion:FireAllClients(owner.UserId, technique)
		return
	end
	-- プレイヤーではないキャラ（コーチ）: サーバーがアップロード済みのアニメーションを再生する（サーバーの Animator の再生は全員に伝わる）。
	-- ID が無い動き・R15 でない人形（四角い代役）は何もしない
	local id = CombatMotionConfig.ANIMATION_IDS[technique]
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not id or not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local track = npcTrack(animator, technique, id)
	if not track then
		return
	end
	npcToken[animator] = (npcToken[animator] or 0) + 1
	local body = char:FindFirstChild("HumanoidRootPart")
	if technique == "land" and not landed and body then
		-- MOTION-BIO-001: 足が床に着いてから流す（見た目だけを待つ。操作や次の技はおくらせない）
		local token = npcToken[animator]
		task.spawn(function()
			local down = CombatMotionConfig.waitForFloor(char, humanoid, body, function()
				return npcToken[animator] == token
			end)
			if down then
				BodyMotion.play(char, technique, true)
			elseif down == false then
				for _, name in ipairs(CombatMotionConfig.FLYING) do -- まだ落ちている: 飛ぶ動きを止めるだけ
					local flying = npcTracks[animator] and npcTracks[animator][name]
					if flying and flying.IsPlaying then
						flying:Stop(0.2)
					end
				end
			end
		end)
		return
	end
	-- MOTION-BIO-001: 前の動きを止めてからつなぐ（ふっとび → 着地が重ならない）。止まっていれば、足の動き（jabLegs など）もいっしょに
	local legsId = CombatMotionConfig.ANIMATION_IDS[technique .. "Legs"]
	local root = char:FindFirstChild("HumanoidRootPart")
	local v = root and root.AssemblyLinearVelocity
	local legs = nil
	if legsId and v and Vector3.new(v.X, 0, v.Z).Magnitude <= 2 and math.abs(v.Y) <= 3 then
		legs = npcTrack(animator, technique .. "Legs", legsId)
	end
	local fade = CombatMotionConfig.fadeOf(technique)
	for _, other in pairs(npcTracks[animator]) do
		if other ~= track and other ~= legs and other.IsPlaying then
			other:Stop(fade)
		end
	end
	track:Play(fade)
	if legs then
		legs:Play(fade)
	end
	if CombatMotionConfig.CLASS_OF[technique] then
		strikeUntil[animator] = os.clock() + (CombatMotionConfig.LENGTH[technique] or 0)
		Remotes.Motion:FireAllClients(char, technique) -- 足と手先の直し（client/CombatIK）だけに使う
	elseif strikeUntil[animator] then
		if os.clock() < strikeUntil[animator] then
			Remotes.Motion:FireAllClients(char, technique) -- 技の途中で、のけぞり・礼などに変わった: 前の技の直しをやめる
		end
		strikeUntil[animator] = nil
	end
end

return BodyMotion
