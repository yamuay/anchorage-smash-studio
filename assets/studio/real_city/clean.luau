-- place に、地図どおりの街の物が残っていないかを見る（編集画面）。ふだんの改善の公開の前に流して、found が空なのを確かめる。
-- REMOVE = true にすると取り出す（街をやめて、今までの街で公開する時）
local REMOVE = false
assert(not game:GetService("RunService"):IsRunning(), "編集画面だけ")
local found = {}
local function look(parent: Instance, name: string)
	local x = parent:FindFirstChild(name)
	if x then
		found[#found + 1] = x:GetFullName()
		if REMOVE then
			x:Destroy()
			task.wait()
		end
	end
end
look(workspace, "Fukuoka")
look(workspace, "Far")
look(game:GetService("ServerStorage"), "RealCity")
for _, n in { "office", "curtain", "apart", "punched", "house", "shop", "roof" } do
	look(game:GetService("MaterialService"), "F_" .. n)
end
return { found = table.concat(found, " / "), removed = REMOVE }
