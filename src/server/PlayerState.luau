-- プレイヤーが今なにをしているか（今は "lobby" だけ。旧ロビーのシャドー・バッグ・入場の状態は撤去した）。たたかいは lobby の人だけが出せる。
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
