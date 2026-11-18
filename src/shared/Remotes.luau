-- RemoteEvent の置き場。サーバーが作り、クライアントは待って受け取る。
-- クライアントから届く値は「意図」だけ。スコア・勝敗の生値は受け取らない（DESIGN §3）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	-- クライアント → サーバー
	"RequestAction", -- (action: string)
	"SetLoadout", -- (categoryId: string, colorId: string)
	"SkipShow", -- ()
	"BagHit", -- (technique: "punch" | "kick")
	-- サーバー → クライアント
	"ProfileSync", -- (snapshot: table)
	"ShowEvent", -- (event: string, data: table)
	"BagEvent", -- (event: string, data: table)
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
