-- P2-LORE-001: コーチのひとことの板（クライアント・見た目だけ）。
-- サーバーの知らせ Remotes.Ui "lore"（表の id だけ）を受けて、Shared/LoreBook の文を画面の左がわの縦長の板に出す（HUD-CLEAR-001）。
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

-- 置き方（HUD-CLEAR-001・オーナー 2026-12-04「パネルやメッセージでプレイヤーが隠れないようにしてください」）:
--   ふだん（街・ジムを歩いているとき）: ランドマークの話の板（PR #252）と同じ、画面の左がわの縦長の板。左上 x 10・y 64 から下へ。
--     前は上のまん中（y=140・横幅 82%）で、横向きのスマホでは自分のキャラの頭と体にかかっていた。
--     ランドマークの話の板とは同時に出ない（ClientState.landmarkOpen）ので、同じ場所を使う。
--   モンコンを着けているとき（練習・試合）と、試合の結果の板が左に出ているとき: 下のまん中の細い帯（移動と技のボタンの間）。
--     左上には「やめる」、左には結果の板があるので、そこには重ねない。
--   大きさ: 縦長の板は中身を BASE_W × (BASE_H か BASE_H_EN) で作り、UIScale で画面に合わせる（ランドマークの板と同じ倍率の決め方）。
local BASE_W, BASE_H, BASE_H_EN = 184, 112, 184
local TOP_Y = 64
local MAX_WIDTH_FRACTION = 0.3
local TEXT_SCALE = (Config.LANDMARK_GUIDE and Config.LANDMARK_GUIDE.TEXT_SCALE) or 1
local loreScale, limit
local showingEn = false

local function low()
	return Players.LocalPlayer:GetAttribute("FightReady") == true or ClientState.resultOpen == true
end

local function place()
	if not frame then
		return
	end
	if low() then
		-- 下のまん中の細い帯（前の形のまま。字の大きさは今までどおり）
		loreScale.Scale = 1
		UI.scaleText(frame, 1)
		limit.MaxSize = Vector2.new(560, 74)
		frame.AnchorPoint = Vector2.new(0.5, 1)
		local camera = workspace.CurrentCamera
		local view = camera and camera.ViewportSize or Vector2.new(800, 600)
		if view.X >= view.Y then
			-- 横向き（パソコン・タブレット・スマホ）: 移動と技のボタンの間。高さの低い横向きのスマホ（640×360・568×320 など）でも
			-- 上の帯（時計・技の名前・お知らせ）にはかけない（Codex PR #256 P2）。はばはボタンの間に入るだけ（最小 200）
			frame.Position = UDim2.new(0.5, -62, 1, -10)
			frame.Size = UDim2.new(0, math.max(200, math.floor(view.X - 370)), 0, 74)
		else
			-- たて持ち（高さ > はば）: 移動と技のボタンの間に入らないので、技のボタン（下から 240 ほど）の上に横いっぱい
			--   （Codex PR #255 P2: はば 390 では帯が 20px しか残らなかった）
			frame.Position = UDim2.new(0.5, 0, 1, -250)
			frame.Size = UDim2.new(1, -20, 0, 74)
		end
		title.Size = UDim2.new(1, -16, 0, 18)
		body.Position = UDim2.new(0, 8, 0, 21)
		body.Size = UDim2.new(1, -16, 0, 36)
		en.Position = UDim2.new(0, 8, 1, -16)
		en.Size = UDim2.new(1, -16, 0, 14)
		return
	end
	local baseH = showingEn and BASE_H_EN or BASE_H
	local camera = workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(800, 600)
	local k = math.clamp(math.min(view.X, view.Y) / 400, 1, 2.2) * TEXT_SCALE
	k = math.min(k, (view.Y - TOP_Y - 10) / BASE_H_EN, view.X * MAX_WIDTH_FRACTION / BASE_W)
	k = math.max(0.8, k)
	loreScale.Scale = k
	UI.scaleText(frame, k)
	limit.MaxSize = Vector2.new(10000, 10000)
	frame.AnchorPoint = Vector2.new(0, 0)
	frame.Position = UDim2.new(0, math.floor(10 * k), 0, TOP_Y)
	frame.Size = UDim2.fromOffset(BASE_W, baseH)
	title.Size = UDim2.new(1, -16, 0, 18)
	body.Position = UDim2.new(0, 8, 0, 24)
	body.Size = UDim2.new(1, -16, 0, 82)
	en.Position = UDim2.new(0, 8, 0, 110)
	en.Size = UDim2.new(1, -16, 0, 68)
end

local function build()
	frame = Instance.new("Frame")
	frame.Name = "LoreLine"
	frame.BackgroundColor3 = Color3.fromRGB(255, 250, 240)
	frame.BackgroundTransparency = 0.08
	frame.BorderSizePixel = 0
	frame.Active = false -- 板の上のタッチ・ドラッグはカメラと移動へ通す（ボタンは無い）
	frame.Visible = false
	frame.Parent = UI.gui
	limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 74)
	limit.Parent = frame
	loreScale = Instance.new("UIScale")
	loreScale.Parent = frame
	UI.round(frame, 12)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(250, 200, 40)
	stroke.Thickness = 2
	stroke.Parent = frame
	title = UI.label(frame, L.TEXT.title, UDim2.new(1, -16, 0, 18), UDim2.new(0, 8, 0, 3), { color = Color3.fromRGB(200, 120, 20), maxSize = 15 })
	title.TextXAlignment = Enum.TextXAlignment.Left
	body = UI.label(frame, "", UDim2.new(1, -16, 0, 36), UDim2.new(0, 8, 0, 21), { color = Color3.fromRGB(30, 40, 70), maxSize = 18 })
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	en = UI.label(frame, "", UDim2.new(1, -16, 0, 14), UDim2.new(0, 8, 1, -16), { color = Color3.fromRGB(90, 100, 120), maxSize = 12 })
	en.TextXAlignment = Enum.TextXAlignment.Left
	en.TextYAlignment = Enum.TextYAlignment.Top
	UI.onLayout(place)
	Players.LocalPlayer:GetAttributeChangedSignal("FightReady"):Connect(place)
end

-- 結果の板が開いた・閉じたとき（SmashResult が呼ぶ）
function LoreLine.relayout()
	place()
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
	showingEn = showEn
	place() -- HUD-CLEAR-001: そのときの場面（歩いている・モンコン・結果）に合わせて置く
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
