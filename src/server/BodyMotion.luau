-- キャラクターの動き（パンチ・キック・ガード）。見た目だけ（得点・当たり・ゲージには関係しない）。
-- 動きそのものは各クライアントが再生する（src/client/CombatMotion.luau）。ここはサーバーが「だれがどの技」かを全員に伝えるだけ。
-- 新しいキャラクター（AnimationConstraint）では、従来の関節（Motor6D）を回す方法が効かないため、この形にした。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)

local CombatMotionConfig = require(ReplicatedStorage:WaitForChild("Shared").CombatMotionConfig)

local BodyMotion = {}

local npcTracks = setmetatable({}, { __mode = "k" }) -- [Animator] = { [動きの名前] = AnimationTrack }（コーチ用。人形が消えたら自動で消える）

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
function BodyMotion.play(char, technique)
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
	local set = npcTracks[animator]
	if not set then
		set = {}
		npcTracks[animator] = set
	end
	local track = set[technique]
	if not track then
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. tostring(id)
		local ok, loaded = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if not ok then
			return
		end
		track = loaded
		track.Priority = Enum.AnimationPriority.Action4
		set[technique] = track
	end
	track:Play(0.04)
end

return BodyMotion
