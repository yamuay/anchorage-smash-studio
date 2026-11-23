-- P1-SMASH-004: 試合中の俯瞰カメラ（S5: ステージ中心・固定距離）。自分がこの試合に出ているあいだだけ、
-- リングの南の上から、リング全体が見える位置に固定する（Scriptable）。終わったら普通のカメラへ戻す。表示だけ。
-- サーバーが教える SmashState（phase・participants・ringCenter）だけを見る。操作は普通どおり（歩く向きはカメラ基準）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local ClientState = require(script.Parent.ClientState)

local player = Players.LocalPlayer
local M = Config.SMASH.MATCH

local SmashCamera = {}

local state = nil
local active = false

-- 試合に出ていて、モンコンを着けている（または観戦席にいる）あいだ。外した人は普通のカメラ（自分が見えないまま歩かないように）
local function shouldUse()
	if state == nil or state.phase ~= "running" or typeof(state.ringCenter) ~= "Vector3" then
		return false
	end
	if player:GetAttribute("StreetReady") == true then
		return false -- TOWN-002: 街で戦っている間は、ジムのリングを映さない（観戦中でも・Codex PR #36 P2）
	end
	local id = tostring(player.UserId)
	if typeof(state.participants) ~= "table" or state.participants[id] ~= true then
		return false
	end
	local ready = typeof(state.ready) == "table" and state.ready[id] == true
	local spectating = typeof(state.eliminated) == "table" and state.eliminated[id] == true
	return ready or spectating
end

-- リングの南（出現場所の側）の上から、リングの中心を見下ろす。ジムの天井（高さ 12.5 studs）より低い
local function targetCFrame()
	local c = state.ringCenter
	local eye = c + Vector3.new(0, M.CAMERA_HEIGHT, M.CAMERA_BACK)
	return CFrame.lookAt(eye, c + Vector3.new(0, 3.5, 0))
end

local function release()
	if not active then
		return
	end
	active = false
	local camera = Workspace.CurrentCamera
	if camera and camera.CameraType == Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Custom
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
end

function SmashCamera.init()
	Remotes.SmashState.OnClientEvent:Connect(function(newState)
		if typeof(newState) == "table" then
			state = newState
		end
	end)
	RunService:BindToRenderStep("SmashCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		if ClientState.mode ~= "lobby" then
			-- ロッカーのときは、ロッカーの画面がカメラを持つ。ここは触らない（取り合わない）
			active = false
		elseif shouldUse() then
			local target = targetCFrame()
			if not active then
				active = true
				camera.CameraType = Enum.CameraType.Scriptable
			end
			-- 横長の画面（16:10 以上）は今までどおり 70 度。縦持ちなど細い画面は、リングの左右が切れないよう視野を広げる（上限 100 度）
			local view = camera.ViewportSize
			local aspect = view.Y > 0 and view.X / view.Y or 1.6
			local fov = 70
			if aspect < 1.6 then
				fov = math.min(100, math.deg(2 * math.atan(math.tan(math.rad(35)) * 1.6 / aspect)))
			end
			camera.FieldOfView = fov
			-- ゆっくり寄っていく（急に画面が飛ばない）
			camera.CFrame = camera.CFrame:Lerp(target, 1 - math.exp(-dt * 4))
		else
			release()
		end
	end)
end

return SmashCamera
