-- ANCHOR-P-001: 右上の「アンカレP 120」（自分の数だけ・本人だけ。ほかの子の数は出さない・サーバーからも来ない）。
-- 置き場は右上のボタンの列（SideMenu）の、いちばん上の段（通報）の左どなり。ふつうの画面でモンコンを着けていないときだけ出す。
-- スマホでメニューを開いた間と、お知らせの帯が出ている間は、重ならないようにかくす。数は ProfileSync の ap.balance をそのまま出す。
-- ap が無い（Config.ANCHOR_P.ENABLED = false・保存できない回）ときは出さない。
-- ANCHOR-P-NOTICE-001: P が増えたら（どの入り方でも）、GAIN_SECONDS 秒だけ「アンカレP 155　+5」にして、ぽんと大きくして光らせる（この間は試合中・モンコン中でも出す）。
-- スマホでお知らせの帯・メニューと重なるときは、それが消えてから出す。増えたかはサーバーが送った ap.balance を前と比べるだけ（数をつくらない）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local SideMenu = require(script.Parent.SideMenu)

local AP = Config.ANCHOR_P
local W, H = 132, 30
local W_GAIN = 178 -- 「アンカレP 155　+5」が入る はば
local BG = Color3.fromRGB(255, 236, 160)
local BG_FLASH = Color3.fromRGB(255, 200, 40)

local AnchorPHud = {}

local pill
local scale -- ぽんと大きくする UIScale
local lastBalance = nil -- 前に受けとった ap.balance（はじめの 1 回は比べない）
local gain = 0 -- まだ出しおわっていない、増えた P の合計
local gainUntil = nil -- 「+◯」を出しおえる時刻（出しはじめたときに決める。nil = まだ出していない）
local gainKey = nil
local toast -- Hud のお知らせの帯（Name "Notice"）。スマホでは帯の右はしが P にかかるので、帯が出ているあいだは P をかくす

local function flash()
	if scale then
		scale.Scale = 1.3
		TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	pill.BackgroundColor3 = BG_FLASH
	TweenService:Create(pill, TweenInfo.new(1.2), { BackgroundColor3 = BG }):Play()
end

local refresh

local function refreshAt(key, seconds)
	task.delay(seconds, function()
		if gainKey == key then
			refresh()
		end
	end)
end

refresh = function()
	if not pill then
		return
	end
	local profile = ClientState.profile
	local ap = profile and typeof(profile.ap) == "table" and profile.ap or nil
	local lp = Players.LocalPlayer
	local fighting = lp:GetAttribute("FightReady") == true or lp:GetAttribute("StreetReady") == true
	local phone = UI.phone()
	local balance = ap and typeof(ap.balance) == "number" and ap.balance or nil
	if balance then
		if lastBalance and balance > lastBalance then
			gain += balance - lastBalance
			gainUntil = nil -- 出している最中に また増えたら、合わせた数で はじめから出しなおす
		end
		lastBalance = balance
	end
	local toastOn = toast ~= nil and toast.Visible
	local blocked = phone and (SideMenu.isOpen() or toastOn)
	local now = os.clock()
	local showGain = false
	if gain > 0 and balance then
		if gainUntil and now >= gainUntil then
			gain = 0
			gainUntil = nil
		elseif blocked then
			-- スマホで帯・メニューにかくれた: 出している最中でも期限と予約をやめ、消えてから 3 秒 出しなおす
			-- （かくれている間に 3 秒が過ぎて出ないまま終わる・来た日スタンプの帯ですぐかくれる、をふせぐ・Codex #286 P2）
			gainUntil = nil
			gainKey = nil
		else
			showGain = true
			if not gainUntil then
				gainUntil = now + (AP.GAIN_SECONDS or 3)
				gainKey = {}
				flash()
				refreshAt(gainKey, (AP.GAIN_SECONDS or 3) + 0.05)
			end
		end
	end
	if showGain then
		pill.Text = string.format(AP.TEXT.hud_gain, balance, gain)
		pill.Size = UDim2.fromOffset(W_GAIN, H)
	elseif balance then
		pill.Text = string.format(AP.TEXT.hud, balance)
		pill.Size = UDim2.fromOffset(W, H)
	end
	pill.Visible = ap ~= nil and not blocked and (showGain or (ClientState.mode == "lobby" and not fighting))
	pill.Position = UDim2.new(1, -(SideMenu.RIGHT + SideMenu.WIDTH + SideMenu.GAP), 0, SideMenu.TOP + math.floor((SideMenu.HEIGHT - H) / 2))
end

function AnchorPHud.init()
	if not (AP and AP.ENABLED == true) then
		return
	end
	pill = UI.label(UI.gui, "", UDim2.fromOffset(W, H), UDim2.new(), { anchor = Vector2.new(1, 0), color = UI.colors.ink, maxSize = 18 })
	pill.Name = "AnchorP"
	pill.BackgroundTransparency = 0.15
	pill.BackgroundColor3 = BG
	pill.Active = false
	UI.round(pill, 12)
	scale = Instance.new("UIScale")
	scale.Parent = pill
	UI.stroke(pill, UI.colors.gold, 2)
	pill.Visible = false
	ClientState.ProfileChanged:Connect(refresh)
	ClientState.ModeChanged:Connect(refresh)
	SideMenu.onChanged(refresh)
	local lp = Players.LocalPlayer
	lp:GetAttributeChangedSignal("FightReady"):Connect(refresh)
	lp:GetAttributeChangedSignal("StreetReady"):Connect(refresh)
	-- スマホ（A06・iPhone 16 の Studio 確認）では、お知らせの帯の右はしが P の下にかくれて読めなかった → 帯のあいだは P をかくす
	toast = UI.gui:FindFirstChild("Notice")
	if toast then
		toast:GetPropertyChangedSignal("Visible"):Connect(refresh)
	end
	UI.onLayout(refresh)
end

return AnchorPHud
