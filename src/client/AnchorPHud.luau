-- ANCHOR-P-001: 右上の「アンカレP 120」（自分の数だけ・本人だけ。ほかの子の数は出さない・サーバーからも来ない）。
-- 置き場は右上のボタンの列（SideMenu）の、いちばん上の段（通報）の左どなり。ふつうの画面でモンコンを着けていないときだけ出す。
-- スマホでメニューを開いた間と、お知らせの帯が出ている間は、重ならないようにかくす。数は ProfileSync の ap.balance をそのまま出す。
-- ap が無い（Config.ANCHOR_P.ENABLED = false・保存できない回）ときは出さない。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local SideMenu = require(script.Parent.SideMenu)

local AP = Config.ANCHOR_P
local W, H = 132, 30

local AnchorPHud = {}

local pill
local toast -- Hud のお知らせの帯（Name "Notice"）。スマホでは帯の右はしが P にかかるので、帯が出ているあいだは P をかくす

local function refresh()
	if not pill then
		return
	end
	local profile = ClientState.profile
	local ap = profile and typeof(profile.ap) == "table" and profile.ap or nil
	local lp = Players.LocalPlayer
	local fighting = lp:GetAttribute("FightReady") == true or lp:GetAttribute("StreetReady") == true
	local phone = UI.phone()
	if ap and typeof(ap.balance) == "number" then
		pill.Text = string.format(AP.TEXT.hud, ap.balance)
	end
	local toastOn = toast ~= nil and toast.Visible
	pill.Visible = ap ~= nil and ClientState.mode == "lobby" and not fighting and not (phone and (SideMenu.isOpen() or toastOn))
	pill.Position = UDim2.new(1, -(SideMenu.RIGHT + SideMenu.WIDTH + SideMenu.GAP), 0, SideMenu.TOP + math.floor((SideMenu.HEIGHT - H) / 2))
end

function AnchorPHud.init()
	if not (AP and AP.ENABLED == true) then
		return
	end
	pill = UI.label(UI.gui, "", UDim2.fromOffset(W, H), UDim2.new(), { anchor = Vector2.new(1, 0), color = UI.colors.ink, maxSize = 18 })
	pill.Name = "AnchorP"
	pill.BackgroundTransparency = 0.15
	pill.BackgroundColor3 = Color3.fromRGB(255, 236, 160)
	pill.Active = false
	UI.round(pill, 12)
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
