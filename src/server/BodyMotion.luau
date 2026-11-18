-- キャラクターの動き（パンチ・キック・ガード）。見た目だけ（得点・当たり・ゲージには関係しない）。
-- 動きそのものは各クライアントが再生する（src/client/CombatMotion.luau）。ここはサーバーが「だれがどの技」かを全員に伝えるだけ。
-- 新しいキャラクター（AnimationConstraint）では、従来の関節（Motor6D）を回す方法が効かないため、この形にした。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)

local BodyMotion = {}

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
	end
end

return BodyMotion
