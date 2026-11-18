-- クライアントの今の状態（"lobby" | "locker" | "show" | "bag"）と、サーバーから届いた保存データの写し。
local ClientState = {}

ClientState.mode = "lobby"
ClientState.profile = nil -- { loadout, clears, bestScore, introSeen }

local modeChanged = Instance.new("BindableEvent")
local profileChanged = Instance.new("BindableEvent")
ClientState.ModeChanged = modeChanged.Event
ClientState.ProfileChanged = profileChanged.Event

function ClientState.setMode(mode)
	if ClientState.mode ~= mode then
		ClientState.mode = mode
		modeChanged:Fire(mode)
	end
end

function ClientState.setProfile(profile)
	ClientState.profile = profile
	profileChanged:Fire(profile)
end

return ClientState
