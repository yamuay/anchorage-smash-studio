-- INTL-001: きめポーズ写真の場所（磨きこみ案の 6 番）。クライアントだけ・見た目とカメラだけ。
-- 百道の浜の丸い台（サーバーの TownPhotoSpot が作り、位置を Workspace の属性で教える）に立つと:
--   ・カメラが「海・海のタワー・浜の鳥居」と自分が入る向きと画角へ CAMERA_SECONDS で動き、そのまま止まる（Scriptable）。
--     向きと画角は、画面の縦横の比に合わせてクライアントが計算する（たて長の画面でも自分が切れない）
--   ・キャラがカメラの方を向く（1 回だけ）
--   ・画面の上に「きめポーズの場所／『技』から ポーズを えらぼう」（英語の人には英語も）
-- 台を出ると、いつものカメラにもどる。写真（スクリーンショット）をとるのはプレイヤー自身（このゲームは画面をとらない・保存しない・送らない）。
-- 試合のカメラ（SmashCamera・S5）とは別。ロッカーの画面・街で戦っているとき（StreetReady）は動かさない。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local TownScale = require(Shared.TownScale) -- TOWN-REAL1X-001

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local Intl = require(script.Parent.Intl)
local TownLook = require(script.Parent.TownLook) -- TOWN-017

local player = Players.LocalPlayer
local P = Config.FUKUOKA_TOWN.PHOTO

local PhotoSpot = {}

local active = false
local panel, titleLabel, hintLabel, enLabel
local cameraTween = nil
local CHECK = 0.2 -- 台の上にいるかを見る間かく（秒）
local accumulator = 0

local function build()
	-- 上の帯の下・まん中（キャラと景色をかくさない小さな札。場所と倍率は下の UI.onLayout で決める）
	panel = UI.frame(UI.gui, UDim2.new(0.5, 0, 0, 76), UDim2.new(0.5, 0, 0, 140), UI.colors.panel, { anchor = Vector2.new(0.5, 0), radius = 12, transparency = 0.1 })
	panel.Name = "PhotoSpot"
	panel.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(420, 76)
	limit.Parent = panel
	titleLabel = UI.label(panel, P.TEXT.title, UDim2.new(1, -16, 0, 30), UDim2.fromOffset(8, 4), { maxSize = 26 })
	hintLabel = UI.label(panel, P.TEXT.hint, UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 34), { maxSize = 20, color = UI.colors.blue })
	enLabel = UI.label(panel, "", UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 56), { maxSize = 15 })
	-- HUD-CLEAR-001: 上の帯のすぐ下。横向きのスマホは小さく（前は y=140 で、横向きのスマホでは自分のキャラの頭にかかった）
	local panelScale = Instance.new("UIScale")
	panelScale.Parent = panel
	UI.onLayout(function()
		panelScale.Scale = UI.placeBanner(panel)
	end)
end

local function onSpot(): boolean
	if ClientState.mode ~= "lobby" or player:GetAttribute("StreetReady") == true then
		return false
	end
	local spot = Workspace:GetAttribute("PhotoSpot")
	local radius = Workspace:GetAttribute("PhotoRadius")
	if typeof(spot) ~= "Vector3" or type(radius) ~= "number" then
		return false
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not (hrp and hrp:IsA("BasePart")) or not humanoid or humanoid.Health <= 0 then
		return false
	end
	local d = hrp.Position - spot
	return Vector3.new(d.X, 0, d.Z).Magnitude <= radius and math.abs(d.Y) < 6 * TownScale.S -- TOWN-REAL1X-001: 台も S 倍
end

-- 1 枚に入れたい点（サーバーが Workspace の属性 PhotoFrame1〜N で教える）
local function framePoints()
	local pts = {}
	local i = 1
	while true do
		local p = Workspace:GetAttribute("PhotoFrame" .. i)
		if typeof(p) ~= "Vector3" then
			break
		end
		table.insert(pts, p)
		i += 1
	end
	return pts
end

-- カメラの位置から、点がぜんぶ入る向きと縦の画角（度）を決める（Codex PR #72 P2: たて長の画面でも入るように、縦横の比を見る）。
-- 向きは、点の左右・上下の角度のはばのまん中へ。画角は、いちばん外の点が入る大きさ（MARGIN のゆとり・FOV_MIN〜FOV_MAX）
local function solveFraming(camPos, pts, aspect)
	local center = Vector3.zero
	for _, p in pts do
		center += p
	end
	local cf = CFrame.lookAt(camPos, center / #pts)
	for _ = 1, 3 do
		local minYaw, maxYaw, minPitch, maxPitch = math.huge, -math.huge, math.huge, -math.huge
		for _, p in pts do
			local v = cf:PointToObjectSpace(p)
			local z = math.max(-v.Z, 0.1)
			local yaw, pitch = math.atan2(v.X, z), math.atan2(v.Y, z)
			minYaw, maxYaw = math.min(minYaw, yaw), math.max(maxYaw, yaw)
			minPitch, maxPitch = math.min(minPitch, pitch), math.max(maxPitch, pitch)
		end
		-- まん中へ向けなおす（右が＋の yaw は -Y まわり・上が＋の pitch は +X まわり）
		cf = cf * CFrame.Angles(0, -(minYaw + maxYaw) / 2, 0)
		cf = CFrame.lookAt(camPos, camPos + cf.LookVector) -- かたむき（roll）を消す
		cf = cf * CFrame.Angles((minPitch + maxPitch) / 2, 0, 0)
	end
	local need = 0
	for _, p in pts do
		local v = cf:PointToObjectSpace(p)
		local z = math.max(-v.Z, 0.1)
		need = math.max(need, math.abs(v.Y) / z, math.abs(v.X) / z / aspect)
	end
	local fov = math.deg(2 * math.atan(need * P.MARGIN))
	return cf, math.clamp(fov, P.FOV_MIN, P.FOV_MAX)
end

local savedFov = nil -- 台に立つ前の画角（もどすため）

local function enter()
	local camPos = Workspace:GetAttribute("PhotoCamera")
	local camera = Workspace.CurrentCamera
	local pts = framePoints()
	if typeof(camPos) ~= "Vector3" or #pts == 0 or not camera then
		return
	end
	local size = camera.ViewportSize
	local aspect = (size.Y > 0) and (size.X / size.Y) or (16 / 9)
	local target, fov = solveFraming(camPos, pts, aspect)
	active = true
	savedFov = camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	cameraTween = TweenService:Create(camera, TweenInfo.new(P.CAMERA_SECONDS, Enum.EasingStyle.Sine), { CFrame = target, FieldOfView = fov })
	cameraTween:Play()
	local spot = Workspace:GetAttribute("PhotoSpot")
	if typeof(spot) == "Vector3" then
		TownLook.setPhoto((spot - camPos).Magnitude) -- TOWN-017: 遠くを少しぼかす（写真の台だけ・小さい画面ではぼかさない）
	end
	-- キャラがカメラの方を向く（1 回だけ。自分のキャラなので、ほかの子にもそう見える）
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		local at = hrp.Position
		hrp.CFrame = CFrame.lookAt(at, Vector3.new(camPos.X, at.Y, camPos.Z))
	end
	if panel then
		enLabel.Text = Intl.text("photo") or ""
		enLabel.Visible = enLabel.Text ~= ""
		panel.Visible = true
	end
end

-- 画角をもとにもどす
local function restoreFov()
	TownLook.setPhoto(nil)
	local camera = Workspace.CurrentCamera
	if camera and savedFov then
		camera.FieldOfView = savedFov
	end
	savedFov = nil
end

local function leave()
	active = false
	if cameraTween then
		cameraTween:Cancel()
		cameraTween = nil
	end
	if panel then
		panel.Visible = false
	end
	restoreFov()
	local camera = Workspace.CurrentCamera
	if camera and camera.CameraType == Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Custom
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
end

function PhotoSpot.init()
	if not P or P.ENABLED ~= true or Config.FUKUOKA_TOWN.ENABLED ~= true then
		return
	end
	build()
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < CHECK then
			return
		end
		accumulator = 0
		local want = onSpot()
		if want and not active then
			enter()
		elseif not want and active then
			-- ロッカーへ行ったときは、ロッカーの画面がカメラを持つので、パネルだけ消す（カメラは取り合わない）
			if ClientState.mode ~= "lobby" then
				active = false
				if cameraTween then
					cameraTween:Cancel()
					cameraTween = nil
				end
				panel.Visible = false
				restoreFov()
			else
				leave()
			end
		end
	end)
	player.CharacterAdded:Connect(function()
		if active then
			leave() -- 台の上でやられた・出なおした
		end
	end)
end

return PhotoSpot
