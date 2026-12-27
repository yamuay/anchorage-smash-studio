-- P2-HITFEEL-001: 「当たった！」を画面で分かりやすく。クライアントだけ・見た目だけ。
-- 強さ・時間・当たり・カメラは変えない（§8-SMASH の凍結値に関係しない）。サーバーの知らせ "hitFlash" を SmashHud が受けて flash を呼ぶ。
-- 受け取るのは「当たった場所・当てられた体・強い技か」だけ（だれが当てたか・名前・技の id は来ない・出さない）。
-- 出すもの: (1) 当てられた体の前で光の玉がぱっとふくらんで消える (2) 足もとの床に丸い光が広がって消える。
-- どちらも 1 回ふわっと出て消えるだけ（点めつしない）。消えたあと、マットは無地にもどる（オーナー 2026-11-23「戦う場所は無地のまま」）。
-- マット中央の色の円（Config.SMASH.HITFEEL.CIRCLE）は既定 OFF。このファイルでは作らない（オーナーが ON と決めたら別の PR で作る）。
-- 「遊び方」の「光の演出：OFF」（ClientState.lightFx）・ロッカーの画面のときは出さない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local ClientState = require(script.Parent.ClientState)

local H = Config.SMASH.HITFEEL

local HitFeel = {}

local liveFloors = {} -- いま出ている床の光（古い順。MAX_LIVE をこえたら古いものから消す）

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function isGoodVector(v)
	return typeof(v) == "Vector3" and v == v and v.Magnitude < 1e6 -- NaN・とても遠い値は使わない
end

local function fxPart(name)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- 当てられた体の中心（届いたときの今の位置。体が無いときはサーバーが送った場所）
local function bodyCenter(target, fallback)
	if typeof(target) == "Instance" and target:IsA("Model") and target.Parent then
		local root = target:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			return root.Position, target
		end
	end
	return fallback, nil
end

-- 足もとの床の高さ（下へ光線を飛ばす。体・光そのものには当てない）
local function floorBelow(center, body)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	for _, p in Workspace:GetChildren() do
		if p:IsA("Model") and p:FindFirstChildOfClass("Humanoid") then
			table.insert(ignore, p) -- 人とコーチ人形は床ではない
		end
	end
	if body then
		table.insert(ignore, body)
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	local result = Workspace:Raycast(center, Vector3.new(0, -(H.FLOOR.DROP + 8), 0), params)
	if result then
		return result.Position
	end
	return center - Vector3.new(0, H.FLOOR.DROP, 0)
end

-- (1) 光の玉。はじめの大きさから GROW 倍までふくらみながら、すけて消える
local function showFlash(center, heavy)
	local F = H.FLASH
	local size = heavy and F.SIZE.heavy or F.SIZE.light
	local part = fxPart("HitFlash")
	part.Shape = Enum.PartType.Ball
	part.Color = rgb(F.COLOR)
	part.Transparency = F.TRANSPARENCY
	part.Size = Vector3.one * size
	part.CFrame = CFrame.new(center)
	part.Parent = Workspace
	local tween = TweenService:Create(
		part,
		TweenInfo.new(F.SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.one * size * F.GROW, Transparency = 1 }
	)
	tween:Play()
	task.delay(F.SECONDS + 0.05, function()
		part:Destroy()
	end)
end

-- (2) 床の光。うすい円ばんが広がりながら、すけて消える
local function showFloor(center, body, heavy)
	local L = H.FLOOR
	local at = floorBelow(center, body)
	local seconds = heavy and L.SECONDS.heavy or L.SECONDS.light
	local d = heavy and L.SIZE.heavy or L.SIZE.light
	local grow = heavy and L.GROW.heavy or L.GROW.light
	local part = fxPart("HitFloorGlow")
	part.Shape = Enum.PartType.Cylinder -- 円柱の軸は X。Z 軸まわりに 90 度まわして、たて向きにする
	part.Color = rgb(heavy and L.COLOR.heavy or L.COLOR.light)
	part.Transparency = L.TRANSPARENCY
	part.Size = Vector3.new(0.12, d, d)
	part.CFrame = CFrame.new(at + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90)) -- 床と重ならない高さ（ちらつき防止）
	part.Parent = Workspace

	table.insert(liveFloors, part)
	while #liveFloors > L.MAX_LIVE do
		local old = table.remove(liveFloors, 1)
		old:Destroy() -- 4 人が打ち合っても、床が光でうまらない
	end

	TweenService
		:Create(part, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.12, d * grow, d * grow),
			Transparency = 1,
		})
		:Play()
	task.delay(seconds + 0.05, function()
		local i = table.find(liveFloors, part)
		if i then
			table.remove(liveFloors, i)
		end
		part:Destroy()
	end)
end

-- サーバーの知らせ "hitFlash"。data = { position = Vector3, target = Model?, heavy = boolean }
function HitFeel.flash(data)
	if not H.ENABLED or not ClientState.lightFx or ClientState.mode ~= "lobby" then
		return -- 「光の演出：OFF」・ロッカーの画面のときは出さない
	end
	if typeof(data) ~= "table" or not isGoodVector(data.position) then
		return
	end
	local center, body = bodyCenter(data.target, data.position)
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - center).Magnitude > H.RANGE then
		return -- 遠い当たりは出さない
	end
	local heavy = data.heavy == true
	showFlash(center, heavy)
	showFloor(center, body, heavy)
end

-- FEEL-002: 当たった時の小さな画面のゆれ（自分が強い技を当てた・自分が当てられた時だけ）。見た目だけ。
-- Humanoid.CameraOffset は大きい体の足音のゆれ（SizeClient）が使うので使わない。カメラが動いたあと（Camera + 2）に少しずらし、
-- 次のフレームのはじめ（First）にもどす（SmashCamera はカメラの今の向きから少しずつ寄せるので、ずらしたままにしない）。
-- 「光の演出：OFF」のときはゆらさない。体が大きいときは体の大きさの分だけ大きくゆらす（遠いカメラでも分かるように）
local SH = H.SHAKE
local shakeLeft = 0 -- のこりのゆれ（studs）
local applied = nil -- いまカメラにかけているずれ（CFrame）
local appliedCam = nil -- ずれをかけたカメラ（Codex A1 P2: 次のフレームまでにカメラが入れかわったら、新しいカメラにはもどしをかけない）
local appliedTo = nil -- ずれをかけたあとのカメラの CFrame（ほかの物がカメラを動かしていたら、もどさない＝上書きしない）
local bound = false

local function allowed()
	return SH ~= nil and SH.ENABLED and ClientState.lightFx and ClientState.mode == "lobby"
end

local function stepShake(dt)
	local camera = Workspace.CurrentCamera
	-- Codex A1 P2: ゆれの途中で「光の演出：OFF」・ロッカーの画面になったら、そこで止める
	if camera and shakeLeft > 0.005 and allowed() then
		local a = shakeLeft
		applied = CFrame.new((math.random() - 0.5) * a, (math.random() - 0.5) * a, 0)
		camera.CFrame = camera.CFrame * applied
		appliedCam, appliedTo = camera, camera.CFrame
		shakeLeft *= math.exp(-dt * (SH.DECAY or 18))
	else
		shakeLeft = 0
		applied, appliedCam, appliedTo = nil, nil, nil
		if bound then
			bound = false
			RunService:UnbindFromRenderStep("FeelShakeUndo")
			RunService:UnbindFromRenderStep("FeelShake")
		end
	end
end

local function undoShake()
	local camera = Workspace.CurrentCamera
	if camera and applied and camera == appliedCam and camera.CFrame == appliedTo then
		camera.CFrame = camera.CFrame * applied:Inverse()
	end
	applied, appliedCam, appliedTo = nil, nil, nil
end

function HitFeel.shake(amount)
	if not allowed() then
		return
	end
	if typeof(amount) ~= "number" or not (amount > 0) then
		return
	end
	local char = Players.LocalPlayer.Character
	local scale = 1
	if char then
		local ok, s = pcall(function()
			return char:GetScale()
		end)
		if ok and typeof(s) == "number" and s > 0 then
			scale = math.min(s, SH.MAX_SCALE or 13)
		end
	end
	shakeLeft = math.max(shakeLeft, amount * scale)
	if not bound then
		bound = true
		RunService:BindToRenderStep("FeelShakeUndo", Enum.RenderPriority.First.Value, undoShake)
		RunService:BindToRenderStep("FeelShake", Enum.RenderPriority.Camera.Value + 2, stepShake)
	end
end

return HitFeel
