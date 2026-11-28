-- P2-RINGNAME-001: リングアウトの技の名前。クライアントだけ・見た目だけ。
-- サーバーの知らせ "ringoutPop"（場所・技の id・必殺技ならジョブの id）を SmashHud が受けて show を呼ぶ。
-- だれがだれをふっとばしたか・名前は来ない・出さない。数字・ほめる文・順位も出さない。
-- 部屋の全員（ふっとばされた子もふくむ）に、リングアウトした場所の上へ短く出す（オーナー 2026-11-28 で 2026-11-24 の決まりを変えた）。
-- 字だけなので「光の演出：OFF」でも出す。ロッカーの画面のときは出さない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local CombatMotionConfig = require(Shared.CombatMotionConfig)
local JobBook = require(Shared.JobBook)

local ClientState = require(script.Parent.ClientState)
local UI = require(script.Parent.UI)

local R = Config.SMASH.RINGNAME
local J = Config.SMASH.JOB

local RingName = {}

local function isGoodVector(v)
	return typeof(v) == "Vector3" and v == v and v.Magnitude < 1e6
end

-- 出す名前（許可リストにある技の id だけ。必殺技ならジョブの必殺技の名前）
local function nameOf(data)
	local gesture = data.gesture
	if typeof(gesture) ~= "string" or CombatMotionConfig.CLASS_OF[gesture] == nil then
		return nil
	end
	local job = J.ENABLED and data.special ~= nil and JobBook.get(data.special) or nil
	if job then
		return job.special
	end
	return CombatMotionConfig.NAMES[gesture]
end

function RingName.show(data)
	if not R.ENABLED or ClientState.mode ~= "lobby" then
		return
	end
	if typeof(data) ~= "table" or not isGoodVector(data.position) then
		return
	end
	local name = nameOf(data)
	if not name then
		return -- 技が分からない（自分で落ちた・コーチにふっとばされた記録が無い など）ときは出さない
	end
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - data.position).Magnitude > R.RANGE then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Name = "RingNameAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Position = data.position + Vector3.new(0, R.HEIGHT, 0)
	anchor.Parent = Workspace

	local board = Instance.new("BillboardGui")
	board.Name = "RingName"
	board.Size = UDim2.fromOffset(240, 44)
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.MaxDistance = R.RANGE
	board.Parent = anchor
	local label = UI.label(board, string.format(R.TEXT, name), UDim2.fromScale(1, 1), UDim2.new(), {
		color = Color3.fromRGB(R.COLOR[1], R.COLOR[2], R.COLOR[3]),
		maxSize = 30,
	})
	local stroke = Instance.new("UIStroke")
	stroke.Color = UI.colors.ink
	stroke.Thickness = 3
	stroke.Parent = label

	-- 少し上へ動きながら、最後にすけて消える（点めつしない）
	TweenService:Create(anchor, TweenInfo.new(R.SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = anchor.Position + Vector3.new(0, 2, 0),
	}):Play()
	task.delay(R.SECONDS * 0.6, function()
		if label.Parent then
			TweenService:Create(label, TweenInfo.new(R.SECONDS * 0.4), { TextTransparency = 1 }):Play()
			TweenService:Create(stroke, TweenInfo.new(R.SECONDS * 0.4), { Transparency = 1 }):Play()
		end
	end)
	task.delay(R.SECONDS, function()
		anchor:Destroy()
	end)
end

return RingName
