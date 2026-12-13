--!strict
-- METAVERSE-HP-001 の 2 人の確かめのクライアント（tests/hp_test.server.luau を見る）。HPTestCmd があるときだけ動く。
-- サーバーの合図を、本物の Remote（RealBlockFight・RealBlockSize）でそのまま送る。届いた合図をサーバーの記録へ返す。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local cmd = ReplicatedStorage:WaitForChild("HPTestCmd", 30) :: RemoteEvent?
if not cmd then
	return
end
local rb = ReplicatedStorage:WaitForChild("RealBlock")
local fight = rb:WaitForChild("RealBlockFight") :: RemoteEvent
local size = rb:WaitForChild("RealBlockSize") :: RemoteEvent
cmd.OnClientEvent:Connect(function(kind: string, arg: any)
	if kind == "size" then
		size:FireServer("toggle")
	else
		fight:FireServer(kind, arg)
	end
end)
fight.OnClientEvent:Connect(function(kind: unknown)
	cmd:FireServer("got", kind)
end)
size.OnClientEvent:Connect(function(why: unknown)
	cmd:FireServer("size", why)
end)
