-- プレイヤーが今なにをしているか（"lobby" | "show" | "bag" | "shadow"）。同時に 2 つの体験へ入らせない。
local PlayerState = {}

local states = {}

function PlayerState.get(player)
	return states[player] or "lobby"
end

function PlayerState.set(player, value)
	states[player] = value
end

function PlayerState.clear(player)
	states[player] = nil
end

return PlayerState
