-- P2-FALL-001: コミカルなふっとび。クライアントだけ・見た目だけ。
-- サーバーの知らせ "ringoutPop"（リングアウトした場所だけ）を SmashHud が受けて pop を呼ぶ。
-- だれがリングアウトしたか・名前は来ない・出さない。全員同じ見た目（地区の色は使わない）。
-- 出すもの: リングのすぐ外の床に、白いけむりがふわっと出て消えるだけ。
-- （前は水色のクッションも出していたが、床で水たまりのように見えて「いらない」とオーナー 2026-11-30 14:11 JST。消した）
-- 強さ・時間・当たり・ふっとびの向き（S7）・カメラ（S5）は変えない。音は足さない。
-- 「遊び方」の「光の演出：OFF」（ClientState.lightFx）・ロッカーの画面のときは出さない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local ClientState = require(script.Parent.ClientState)

local F = Config.SMASH.FALLFX

local FallFx = {}

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function isGoodVector(v)
	return typeof(v) == "Vector3" and v == v and v.Magnitude < 1e6 -- NaN・とても遠い値は使わない
end

-- リングアウトした場所の下の床（人とコーチ人形には当てない）。見つからなければ、その場所から少し下
local function floorBelow(at)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	for _, p in Workspace:GetChildren() do
		if p:IsA("Model") and p:FindFirstChildOfClass("Humanoid") then
			table.insert(ignore, p)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	-- ジャンプ中・上へふっとんでいる最中のリングアウトでも床まで届くよう、下へ長く探す（Codex PR #82 P2「空中に浮く」）
	local result = Workspace:Raycast(at + Vector3.new(0, 2, 0), Vector3.new(0, -F.FLOOR_SEARCH, 0), params)
	if result then
		return result.Position
	end
	return at - Vector3.new(0, 3, 0)
end

local function dust(at)
	local D = F.DUST
	local holder = Instance.new("Part")
	holder.Name = "FallDust"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one * 0.2
	holder.Position = at
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(D.SECONDS * 0.7, D.SECONDS)
	emitter.Speed = NumberRange.new(4, 8)
	emitter.SpreadAngle = Vector2.new(70, 70)
	emitter.Acceleration = Vector3.new(0, -2, 0)
	emitter.Drag = 3
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, D.SIZE * 0.6), NumberSequenceKeypoint.new(1, D.SIZE) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	emitter.Color = ColorSequence.new(rgb(D.COLOR))
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Parent = holder
	holder.Parent = Workspace
	emitter:Emit(D.COUNT)
	task.delay(D.SECONDS + 0.3, function()
		holder:Destroy()
	end)
end

-- サーバーの知らせ "ringoutPop"。data = { position = Vector3 }（リングアウトした場所）
function FallFx.pop(data)
	if not F.ENABLED or not ClientState.lightFx or ClientState.mode ~= "lobby" then
		return
	end
	if typeof(data) ~= "table" or not isGoodVector(data.position) then
		return
	end
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - data.position).Magnitude > F.RANGE then
		return
	end
	local floor = floorBelow(data.position)
	dust(floor + Vector3.new(0, F.DUST_HEIGHT, 0))
end

return FallFx
