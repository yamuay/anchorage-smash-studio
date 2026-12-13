--!strict
-- TOWN-REAL1X-002 の 3 人の確かめのクライアント（real1x_hp_test.server.luau を見る）。Real1xHpTestCmd があるときだけ動く。
-- サーバーの合図を、本物の Remote（ToggleFightReady・CombatAttack・TownSize）でそのまま送る。大きさの返事をサーバーの記録へ返す。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local cmd = ReplicatedStorage:WaitForChild("Real1xHpTestCmd", 30) :: RemoteEvent?
if not cmd then
	return
end
local R = ReplicatedStorage:WaitForChild("SmashRemotes")
local ready = R:WaitForChild("ToggleFightReady") :: RemoteEvent
local attack = R:WaitForChild("CombatAttack") :: RemoteEvent
local size = R:WaitForChild("TownSize") :: RemoteEvent
cmd.OnClientEvent:Connect(function(kind: string, arg: any)
	if kind == "size" then
		size:FireServer("toggle")
	elseif kind == "ready" then
		ready:FireServer("toggle")
	elseif kind == "attack" then
		attack:FireServer(arg)
	end
end)
size.OnClientEvent:Connect(function(why: unknown)
	cmd:FireServer("size", why)
end)
