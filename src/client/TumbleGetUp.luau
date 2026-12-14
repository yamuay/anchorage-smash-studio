-- TOWN-VEHICLE-SIZE-002（Ryota 2026-12-14「乗り物にはねられたときのアクションが弱いです。大きく吹っ飛びひっくり返るようにして。」）:
-- 乗り物にはねられて、空中で回って、ころがったあと、サーバーが起き上がらせて体を本人へ返す。そのとき本人の Humanoid が
-- 体のかたむきを少しおくれて見て「たおれた」（FallingDown）にすると、さらに 3 秒ねたまま動けなかった（Studio で確認）。
-- サーバーが Player の属性 TumbleUntil（サーバーの時刻）に書いた時刻までにたおれたら、すぐ起き上がる（GettingUp）。
-- 起き上がるのを早めるだけ（強さ・当たり・位置は変えない）。自分の体は自分のクライアントが動かしているので、ここで変える
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local TumbleGetUp = {}

local player = Players.LocalPlayer

local function watch(char: Model)
	local humanoid = char:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	humanoid.StateChanged:Connect(function(_, new)
		if new ~= Enum.HumanoidStateType.FallingDown then
			return
		end
		local untilAt = player:GetAttribute("TumbleUntil")
		if typeof(untilAt) == "number" and Workspace:GetServerTimeNow() < untilAt and humanoid.Health > 0 then
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

function TumbleGetUp.init()
	if player.Character then
		task.spawn(watch, player.Character)
	end
	player.CharacterAdded:Connect(watch)
end

return TumbleGetUp
