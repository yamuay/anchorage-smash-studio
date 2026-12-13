-- TOWN-REAL1X-003 の 2 人の確かめのクライアント（real1x_jab_test.server.luau を見る）。Real1xJabTestCmd があるときだけ動く。
-- 着け外しと大きさは本物の Remote で送る。ジャブは本物の SmashHud を通す: 押すのは Studio MCP のキー入力（J・0.4 秒ごと）。
-- この LocalScript は、自分の画面の動き（CombatMotion.play）の回数と間を数えて、サーバーの記録へ返すだけ。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local cmd = ReplicatedStorage:WaitForChild("Real1xJabTestCmd", 60)
if not cmd then
	return
end
local R = ReplicatedStorage:WaitForChild("SmashRemotes")
local ready = R:WaitForChild("ToggleFightReady")
local size = R:WaitForChild("TownSize")
local Client = Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("Client")
local CombatMotion = require(Client:WaitForChild("CombatMotion"))
local counting, motions, times = false, 0, {}
local orig = CombatMotion.play
CombatMotion.play = function(technique, ...)
	if counting then
		motions += 1
		table.insert(times, os.clock())
	end
	return orig(technique, ...)
end
local flag = Instance.new("StringValue") -- MCP が「今押してよいか」を見る印（Value = "go" の間に J を押す）
flag.Name = "Real1xJabTestFlag"
flag.Parent = Players.LocalPlayer
cmd.OnClientEvent:Connect(function(kind, arg)
	if kind == "size" then
		size:FireServer("toggle")
	elseif kind == "ready" then
		ready:FireServer("toggle")
	elseif kind == "jabs" then
		motions, times = 0, {}
		counting = true
		flag.Value = "go:" .. tostring(arg)
		-- MCP が押しおわったら Value を "done" にする
		local t = os.clock()
		while flag.Value ~= "done" and os.clock() - t < 60 do
			task.wait(0.1)
		end
		task.wait(1)
		counting = false
		flag.Value = ""
		local gaps = {}
		for i = 2, #times do
			table.insert(gaps, string.format("%.2f", times[i] - times[i - 1]))
		end
		cmd:FireServer("jabs", { motions = motions, pressed = tonumber(arg) or -1, gaps = table.concat(gaps, " ") })
	end
end)
