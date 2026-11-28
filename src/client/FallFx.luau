-- P2-FALL-001: コミカルなふっとび。クライアントだけ・見た目だけ。
-- サーバーの知らせ "ringoutPop"（リングアウトした場所だけ）を SmashHud が受けて pop を呼ぶ。
-- だれがリングアウトしたか・名前は来ない・出さない。全員同じ見た目（地区の色は使わない）。
-- 出すもの: リングのすぐ外の床に大きなクッションがぽよんと出て（つぶれて、もどる）、白いけむりがふわっと出て、すけて消える。
-- 強さ・時間・当たり・ふっとびの向き（S7）・カメラ（S5）は変えない。音は足さない。
-- 「遊び方」の「光の演出：OFF」（ClientState.lightFx）・ロッカーの画面のときは出さない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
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
	-- ジャンプ中・上へふっとんでいる最中のリングアウトでも床まで届くよう、下へ長く探す（Codex PR #82 P2「空中にクッションが浮く」）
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

local function cushion(floor)
	local Cu = F.CUSHION
	local size = Vector3.new(Cu.SIZE[1], Cu.SIZE[2], Cu.SIZE[3])
	local part = Instance.new("Part")
	part.Name = "FallCushion"
	part.Anchored = true
	part.CanCollide = false -- 見た目だけ（歩くじゃまをしない・当たりを変えない）
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Fabric
	part.Color = rgb(Cu.COLOR)
	part.Size = size
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	local base = floor + Vector3.new(0, 0.02, 0) -- 下の面を床に置く
	local function placed(height)
		return CFrame.new(base + Vector3.new(0, height / 2, 0))
	end
	part.CFrame = placed(size.Y)
	local mesh = Instance.new("SpecialMesh") -- ふくらんだ丸いクッションに見せる
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	part.Parent = Workspace

	-- ぽよん: つぶれて（はやく）→ もどる（はずむ）
	local low = size.Y * Cu.SQUASH
	local wide = Vector3.new(size.X * 1.12, low, size.Z * 1.12)
	local down = TweenService:Create(part, TweenInfo.new(Cu.POP_SECONDS * 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = wide, CFrame = placed(low) })
	local up = TweenService:Create(part, TweenInfo.new(Cu.POP_SECONDS * 0.7, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Size = size, CFrame = placed(size.Y) })
	down.Completed:Once(function()
		if part.Parent then
			up:Play()
		end
	end)
	down:Play()
	task.delay(Cu.POP_SECONDS + Cu.STAY_SECONDS, function()
		if part.Parent then
			TweenService:Create(part, TweenInfo.new(Cu.FADE_SECONDS), { Transparency = 1 }):Play()
		end
	end)
	task.delay(Cu.POP_SECONDS + Cu.STAY_SECONDS + Cu.FADE_SECONDS + 0.05, function()
		part:Destroy()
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
	cushion(floor)
	dust(floor + Vector3.new(0, F.CUSHION.SIZE[2], 0))
end

return FallFx
