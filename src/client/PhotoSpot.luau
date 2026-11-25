-- INTL-001: きめポーズ写真の場所（磨きこみ案の 6 番）。クライアントだけ・見た目とカメラだけ。
-- 百道の浜の丸い台（サーバーの TownPhotoSpot が作り、位置を Workspace の属性で教える）に立つと:
--   ・カメラが「海・海のタワー・浜の鳥居」が入る向きへ CAMERA_SECONDS で動き、そのまま止まる（Scriptable）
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

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local Intl = require(script.Parent.Intl)

local player = Players.LocalPlayer
local P = Config.FUKUOKA_TOWN.PHOTO

local PhotoSpot = {}

local active = false
local panel, titleLabel, hintLabel, enLabel
local cameraTween = nil
local CHECK = 0.2 -- 台の上にいるかを見る間かく（秒）
local accumulator = 0

local function build()
	-- 上の帯の下・まん中（キャラと景色をかくさない小さな札）
	panel = UI.frame(UI.gui, UDim2.new(0.5, 0, 0, 76), UDim2.new(0.5, 0, 0, 140), UI.colors.panel, { anchor = Vector2.new(0.5, 0), radius = 12, transparency = 0.1 })
	panel.Name = "PhotoSpot"
	panel.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(420, 76)
	limit.Parent = panel
	titleLabel = UI.label(panel, P.TEXT.title, UDim2.new(1, -16, 0, 30), UDim2.fromOffset(8, 4), { maxSize = 26 })
	hintLabel = UI.label(panel, P.TEXT.hint, UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 34), { maxSize = 20, color = UI.colors.blue })
	enLabel = UI.label(panel, "", UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 56), { maxSize = 15 })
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
	return Vector3.new(d.X, 0, d.Z).Magnitude <= radius and math.abs(d.Y) < 6
end

local function enter()
	local camPos = Workspace:GetAttribute("PhotoCamera")
	local look = Workspace:GetAttribute("PhotoLook")
	local camera = Workspace.CurrentCamera
	if typeof(camPos) ~= "Vector3" or typeof(look) ~= "Vector3" or not camera then
		return
	end
	active = true
	camera.CameraType = Enum.CameraType.Scriptable
	cameraTween = TweenService:Create(camera, TweenInfo.new(P.CAMERA_SECONDS, Enum.EasingStyle.Sine), { CFrame = CFrame.lookAt(camPos, look) })
	cameraTween:Play()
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

local function leave()
	active = false
	if cameraTween then
		cameraTween:Cancel()
		cameraTween = nil
	end
	if panel then
		panel.Visible = false
	end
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
