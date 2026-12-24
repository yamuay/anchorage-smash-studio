-- SMASH-RUSH-001: 「ドカーン・ラッシュ」の残りの秒と点（本人の画面だけ・左上のランクの札のすぐ下の 1 行）。
-- 出す・消す・点はサーバーの知らせ（Remotes.Ui の "rush": { s = "run" | "end" | "invite" | "off", left, score, best, hold, team }）で決まる。
-- クライアントからは何も送らない。残りの秒は、知らせが届いた時からこの画面で数える（見た目だけ。終わりを決めるのはサーバー）
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local UI = require(script.Parent.UI)

local R = Config.SMASH_RUSH
local T = R and R.TEXT

local RushHud = {}

local W, H = 250, 30
local root, label, scale = nil, nil, nil
local endAt = nil -- 回の間: 終わる時（この画面の時計）
local hideAt = nil -- 結果を出している間: 消す時
local score, best = 0, 0
local team = nil -- RUSH-TEAM-001: 2 人以上が同時にラッシュ中の間だけ、みんなの点の合計（サーバーの知らせ）
local W_TEAM = 340 -- 「みんなで ○点」も出す間の札のはば
local W_INVITE = 380 -- 「いっしょに」のお知らせを出す間の札のはば
local wantW = W -- 今ほしい札のはば（画面からはみ出す時は place がちぢめる）
local inviteOn = false -- 今、札に出ているのが「いっしょに」のお知らせ
local shownText = nil -- 字を書きかえるのは中身が変わったときだけ（訳の置きかえと毎コマ取り合わない）

-- ランクの札（RankHud）が出ていれば そのすぐ下、なければ上の帯の下の左はし
local function place()
	if not root then
		return
	end
	local gui = UI.gui
	local rank = gui:FindFirstChild("RankHud")
	local x, y, k = 10, UI.bandY(), 1
	if rank and rank:IsA("GuiObject") and rank.Visible then
		x = rank.AbsolutePosition.X - gui.AbsolutePosition.X
		y = rank.AbsolutePosition.Y - gui.AbsolutePosition.Y + rank.AbsoluteSize.Y + 4
		local rs = rank:FindFirstChildOfClass("UIScale")
		k = rs and rs.Scale or 1
	else
		k = if UI.phone() then 0.8 else 1
	end
	-- NAV-ARC-001: 大きなミッションのパネルと横に重なる時（たて画面のスマホ・せまい窓）は、その下に置く
	local mission = gui:GetAttribute("MissionBottom")
	local panel = gui:FindFirstChild("SmashTimer")
	if type(mission) == "number" and panel and panel:IsA("GuiObject") and x + W * k > panel.Position.X.Offset - panel.Size.X.Offset / 2 then
		y = math.max(y, mission)
	end
	root.Position = UDim2.fromOffset(x, y)
	scale.Scale = k
	-- 画面の右へはみ出さない（Codex P2: せまい窓でも札の全部が見える。字は札に合わせて小さくなる）
	local room = (gui.AbsoluteSize.X - x - 6) / math.max(k, 0.01)
	-- 1 人の札（はば W）は前のまま。広げる札（みんなで・お知らせ）だけ、画面のはばを上限にする（Codex P2）
	local width = if wantW > W then math.min(wantW, math.max(room, 60)) else W
	if type(mission) == "number" and gui.AbsoluteSize.X <= gui.AbsoluteSize.Y then
		-- NAV-ARC-001: たて向きでパネルの下に置く間は、まん中の「大きく」のボタンの左まで（Codex A6 P1）
		width = math.min(width, math.max((gui.AbsoluteSize.X / 2 - 4 - x) / math.max(k, 0.01), 60))
	end
	root.Size = UDim2.fromOffset(width, H)
end

local function build()
	root = UI.frame(UI.gui, UDim2.fromOffset(W, H), UDim2.fromOffset(10, UI.bandY()), UI.colors.panel, { radius = 10, transparency = 0.1 })
	root.Name = "RushHud"
	root.Visible = false
	root.Active = false
	UI.stroke(root, UI.colors.orange, 2)
	scale = Instance.new("UIScale")
	scale.Parent = root
	label = UI.label(root, "", UDim2.new(1, -12, 1, -4), UDim2.fromOffset(6, 2), { color = UI.colors.ink, maxSize = 20 })
	UI.onLayout(place)
	UI.gui:GetAttributeChangedSignal("MissionBottom"):Connect(place) -- NAV-ARC-001
end

local function setText(text: string)
	if text ~= shownText then
		shownText = text
		label.Text = text
	end
end

local function hide()
	endAt, hideAt = nil, nil
	inviteOn = false
	if root then
		root.Visible = false
	end
end

-- RUSH-TEAM-001: 「いっしょに」のお知らせを出してよい時。ランクの札が出ていて（＝そのすぐ下の決まった場所に置ける）、
-- ランクの板・通報の板・「スタッフに知らせる」の板を開いていない時だけ（Codex P1: ほかの画面と重ねない）
local INVITE_BLOCK = { "RankPanel", "ReportPanel", "ReportNotify" }
local function inviteOk(): boolean
	local rank = UI.gui:FindFirstChild("RankHud")
	if not (rank and rank:IsA("GuiObject") and rank.Visible) then
		return false
	end
	for _, name in ipairs(INVITE_BLOCK) do
		local p = UI.gui:FindFirstChild(name)
		if p and p:IsA("GuiObject") and p.Visible then
			return false
		end
	end
	return true
end

local function onRush(data)
	if type(data) ~= "table" then
		return
	end
	if data.s == "off" then
		hide()
		return
	end
	if not root then
		build()
	end
	score = math.max(0, math.floor(tonumber(data.score) or 0))
	best = math.max(0, math.floor(tonumber(data.best) or 0))
	local now = os.clock()
	if data.s == "run" or data.s == "end" then
		inviteOn = false
	end
	if data.s == "run" then
		local t = tonumber(data.team)
		team = if t and t > 0 and type(T.hud_team) == "string" then math.floor(t) else nil
		wantW = if team then W_TEAM else W
		endAt = now + math.clamp(tonumber(data.left) or 0, 0, 600)
		hideAt = nil
	elseif data.s == "end" then
		team = nil
		wantW = W
		endAt = nil
		hideAt = now + math.clamp(tonumber(data.hold) or 8, 1, 30)
		setText(string.format(T.again, best))
	elseif data.s == "invite" then
		-- RUSH-TEAM-001: ほかの子がラッシュを始めた（自分はラッシュの外）。回の間・結果を出している間は、そちらを先にする
		if endAt ~= nil or hideAt ~= nil or type(T.team_invite) ~= "string" then
			return
		end
		if not inviteOk() then
			return -- 見のがしても何も失わない
		end
		team = nil
		wantW = W_INVITE
		inviteOn = true
		hideAt = now + math.clamp(tonumber(data.hold) or 6, 1, 30)
		setText(T.team_invite)
	else
		return
	end
	place()
	root.Visible = true
end

function RushHud.init()
	if not (type(R) == "table" and R.ENABLED == true) then
		return
	end
	Remotes.Ui.OnClientEvent:Connect(function(event, data)
		if event == "rush" then
			onRush(data)
		end
	end)
	RunService.Heartbeat:Connect(function()
		if not root or (endAt == nil and hideAt == nil) then
			return
		end
		-- お知らせを出している間に、名所の説明・通報の板などが開いたら、すぐ消す（Codex P1: 出ている間も毎コマ見る）
		if inviteOn and not inviteOk() then
			hide()
			return
		end
		-- ランクの板（RankPanel）を開いている間は、同じ左の列に重なるので かくす（Codex P2）
		local panel = UI.gui:FindFirstChild("RankPanel")
		local show = not (panel and panel:IsA("GuiObject") and panel.Visible)
		if root.Visible ~= show then
			root.Visible = show
			if show then
				place() -- 板を開いている間に結果が来た時も、とじたら ランクの札の下へ置き直す（Codex P2）
			end
		end
		local now = os.clock()
		if endAt then
			local left = math.max(0, math.ceil(endAt - now))
			setText(if team then string.format(T.hud_team, left, score, team) else string.format(T.hud, left, score))
			place()
		elseif hideAt and now >= hideAt then
			hide()
		elseif show then
			place() -- NEXT-GOAL-001（Codex A1 P2）: 結果・お知らせの間に ランクの札の高さが変わっても（ミッションの行がもどる）、下へ置き直す
		end
	end)
end

return RushHud
