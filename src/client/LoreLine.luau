-- P2-LORE-001: コーチのひとことの板（クライアント・見た目だけ）。
-- サーバーの知らせ Remotes.Ui "lore"（表の id だけ）を受けて、Shared/LoreBook の文を画面の上のまん中に 2 行ほどで出す。
-- 表に無い id は出さない（サーバーから自由な文は来ない）。日本語でない人には、短い英語を下に小さく足す（Config.INTL の決まり）。
-- ロッカーの画面のときは出さない。音は鳴らさない。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local LoreBook = require(Shared.LoreBook)

local ClientState = require(script.Parent.ClientState)
local UI = require(script.Parent.UI)
local Intl = require(script.Parent.Intl)

local L = Config.LORE

local LoreLine = {}

local frame, title, body, en
local token = 0

local function build()
	frame = Instance.new("Frame")
	frame.Name = "LoreLine"
	frame.BackgroundColor3 = Color3.fromRGB(255, 250, 240)
	frame.BackgroundTransparency = 0.08
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = UI.gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 74)
	limit.Parent = frame
	-- P2-MOBILE-001: 横向きのスマホで練習・試合中は、戦う 2 人をかくさないよう下のまん中（移動と技のボタンの間）に出す
	local lp = Players.LocalPlayer
	local function place()
		local _, wide = UI.phone()
		local low = wide and lp:GetAttribute("FightReady") == true
		frame.AnchorPoint = Vector2.new(0.5, low and 1 or 0)
		frame.Position = low and UDim2.new(0.5, -62, 1, -10) or UDim2.new(0.5, 0, 0, 140) -- お知らせ（y=100〜134）の下
		frame.Size = low and UDim2.new(1, -370, 0, 74) or UDim2.new(0.82, 0, 0, 74)
	end
	UI.onLayout(place)
	lp:GetAttributeChangedSignal("FightReady"):Connect(place)
	UI.round(frame, 12)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(250, 200, 40)
	stroke.Thickness = 2
	stroke.Parent = frame
	title = UI.label(frame, L.TEXT.title, UDim2.new(1, -16, 0, 18), UDim2.new(0, 8, 0, 3), { color = Color3.fromRGB(200, 120, 20), maxSize = 15 })
	title.TextXAlignment = Enum.TextXAlignment.Left
	body = UI.label(frame, "", UDim2.new(1, -16, 0, 36), UDim2.new(0, 8, 0, 21), { color = Color3.fromRGB(30, 40, 70), maxSize = 18 })
	body.TextXAlignment = Enum.TextXAlignment.Left
	en = UI.label(frame, "", UDim2.new(1, -16, 0, 14), UDim2.new(0, 8, 1, -16), { color = Color3.fromRGB(90, 100, 120), maxSize = 12 })
	en.TextXAlignment = Enum.TextXAlignment.Left
end

function LoreLine.show(id)
	local card = LoreBook.get(id)
	if not card or not frame then
		return
	end
	if ClientState.mode ~= "lobby" then -- ロッカーの画面のときは出さない
		return
	end
	if Players.LocalPlayer:GetAttribute("StreetReady") == true then -- 街のモンコン中は出さない（届くあいだに着けたとき）
		return
	end
	if ClientState.landmarkOpen == true then -- TOWN-010: ランドマークのコーチの話が出ているあいだは出さない（同じ所に重ならないように）
		return
	end
	token += 1
	local my = token
	body.Text = card.text
	local showEn = Intl.on() and type(card.en) == "string"
	en.Text = showEn and card.en or ""
	en.Visible = showEn
	frame.BackgroundTransparency = 0.08
	frame.Visible = true
	task.delay(L.SECONDS, function()
		if token ~= my then
			return
		end
		local tw = TweenService:Create(frame, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		if token == my then
			frame.Visible = false
		end
	end)
end

-- 戦い始めたら、出ている板を閉じる（街のモンコンを着けた・試合が始まった。Codex PR #99 P2）
function LoreLine.hide()
	token += 1
	if frame then
		frame.Visible = false
	end
end

function LoreLine.init()
	if not L or L.ENABLED ~= true then
		return
	end
	build()
	Remotes.Ui.OnClientEvent:Connect(function(event, data)
		if event == "lore" and typeof(data) == "string" then
			LoreLine.show(data)
		elseif event == "lore_hide" then
			LoreLine.hide() -- サーバー: 試合（2 人以上）が始まった
		end
	end)
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal("StreetReady"):Connect(function()
		if player:GetAttribute("StreetReady") == true then
			LoreLine.hide()
		end
	end)
end

return LoreLine
