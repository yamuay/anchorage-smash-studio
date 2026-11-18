-- RemoteEvent の置き場。サーバーが作り、クライアントは待って受け取る。
-- クライアントから届く値は「意図」だけ。スコア・勝敗の生値は受け取らない（DESIGN §3）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	-- クライアント → サーバー
	"RequestAction", -- (action: string)
	"SetLoadout", -- (categoryId: string, colorId: string)
	"SkipShow", -- ()
	"BagHit", -- (technique: "punch" | "kick", gestureId?: string)
	"ShadowStep", -- (technique: "jab" | "kick" | "guard", gestureId?: string)
	"ToggleFightReady", -- (intent: "toggle" | "sync")  P1-SMASH-001
	"CombatAttack", -- (technique: "jab" | "frontKick" | "smashKick", gestureId?: string)  P1-SMASH-002
	-- サーバー → クライアント
	"CombatEvent", -- (event: string, data: table) stats など。P1-SMASH-002
	"Motion", -- (userId: number, technique: string) 打撃の動き。見た目だけ。P1-MOTION-001
	"SmashState", -- (state: table) phase・ready・ringCenter など。P1-SMASH-001
	"ProfileSync", -- (snapshot: table)
	"ShowEvent", -- (event: string, data: table)
	"BagEvent", -- (event: string, data: table)
	"ShadowEvent", -- (event: string, data: table)
	"Ui", -- (event: string, data: any)
}

local remotes = {}

if RunService:IsServer() then
	local folder = ReplicatedStorage:FindFirstChild("SmashRemotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "SmashRemotes"
		folder.Parent = ReplicatedStorage
	end
	for _, name in ipairs(NAMES) do
		local remote = folder:FindFirstChild(name)
		if not remote then
			remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
		remotes[name] = remote
	end
else
	local folder = ReplicatedStorage:WaitForChild("SmashRemotes")
	for _, name in ipairs(NAMES) do
		remotes[name] = folder:WaitForChild(name)
	end
end

return remotes
