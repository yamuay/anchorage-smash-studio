-- クライアントの今の状態（"lobby" | "locker"）と、サーバーから届いた保存データの写し。
local ClientState = {}

ClientState.mode = "lobby"
ClientState.profile = nil -- { loadout, clears, introSeen }
ClientState.landmarkOpen = false -- TOWN-010: ランドマークのコーチの話の板が出ているか（LoreLine が重ならないように見る）
ClientState.resultOpen = false -- HUD-CLEAR-001: 試合の結果の板が（左がわに）出ているか（LoreLine が下の帯へよける）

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

-- P2-FINISH-001: 「光の演出：ON／OFF」（この回の遊びのあいだだけ覚える。保存しない）。光や大きな字の見せ場は、ここを見てから出す
ClientState.lightFx = true

function ClientState.setLightFx(on)
	ClientState.lightFx = on == true
end

-- P2-EASY-001: 「かんたん操作：ON／OFF」（この回の遊びのあいだだけ覚える。保存しない・ほかの子には分からない）
ClientState.easy = false
local easyChanged = Instance.new("BindableEvent")
ClientState.EasyChanged = easyChanged.Event

function ClientState.setEasy(on)
	on = on == true
	if ClientState.easy ~= on then
		ClientState.easy = on
		easyChanged:Fire(on)
	end
end

function ClientState.setProfile(profile)
	ClientState.profile = profile
	profileChanged:Fire(profile)
end

return ClientState
