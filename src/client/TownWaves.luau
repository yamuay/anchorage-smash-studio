-- P2-WAVE-001: 百道の浜の波（クライアントだけ）。場所はサーバーが Workspace の属性 WaveZone・WaveSize に書く。
-- 時刻は Workspace:GetServerTimeNow()（全員同じ）で決まるので、だれの画面でも同じときに同じ波が来る（通信なし）。
-- 寄せてくるあいだ、波の中にいる自分の体だけを陸のほうへやさしく押す（ジャンプ中は押さない）。
-- 押されても何も失わない（街の戦いの「ふっとばされた回数」・ゲージ・ダメージには関係しない＝数えるのはサーバーの技の当たりだけ）。
-- 点めつしない・音なし。ロッカーの画面のときは見た目を出さない
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local ClientState = require(script.Parent.ClientState)

local W = Config.FUKUOKA_TOWN.WAVES

local TownWaves = {}

local player = Players.LocalPlayer
local water, foam = nil, nil

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function makePart(name, color, transparency)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Transparency = transparency
	p.Size = Vector3.new(1, 0.2, 1)
	return p
end

-- 今の波の奥行き（0 = 海のはし・1 = いちばん奥）と、寄せてくるところか
local function reachAt(now)
	local t = now % W.PERIOD
	if t < W.IN then
		local a = t / W.IN
		return 1 - (1 - a) * (1 - a), true -- はじめ速く、奥でゆっくり
	elseif t < W.IN + W.HOLD then
		return 1, false
	elseif t < W.IN + W.HOLD + W.OUT then
		return 1 - (t - W.IN - W.HOLD) / W.OUT, false
	end
	return 0, false
end

local function hide()
	if water then
		water.Parent = nil
		foam.Parent = nil
	end
end

local function step()
	local zone = Workspace:GetAttribute("WaveZone")
	local size = Workspace:GetAttribute("WaveSize")
	if typeof(zone) ~= "CFrame" or typeof(size) ~= "Vector3" or size.X <= 0 or size.Z <= 0 then
		hide()
		return
	end
	local reach, coming = reachAt(Workspace:GetServerTimeNow())
	local depth = size.Z
	local front = -depth / 2 + reach * depth -- 陸のほうへの距離（まん中が 0）
	-- 見た目
	if reach > 0.01 and ClientState.mode == "lobby" then
		if not water then
			water = makePart("Wave_Water", rgb(W.COLOR), 0.35)
			foam = makePart("Wave_Foam", rgb(W.FOAM), 0.15)
		end
		local len = math.max(0.1, reach * depth)
		water.Size = Vector3.new(size.X, 0.25, len)
		water.CFrame = zone * CFrame.new(0, 0.15, -(-depth / 2 + len / 2))
		foam.Size = Vector3.new(size.X, 0.35, 0.8)
		foam.CFrame = zone * CFrame.new(0, 0.25, -front)
		water.Parent = Workspace
		foam.Parent = Workspace
	else
		hide()
	end
	-- 自分の体を押す（寄せてくるあいだ・波の中・地面の近く）
	if not coming then
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not hrp or not humanoid or humanoid.Health <= 0 then
		return
	end
	local rel = zone:PointToObjectSpace(hrp.Position)
	local forward = -rel.Z
	if math.abs(rel.X) > size.X / 2 or forward < -depth / 2 or forward > front or rel.Y > W.HEIGHT then
		return
	end
	if humanoid.FloorMaterial == Enum.Material.Air then
		return -- ジャンプ中は押さない（とびこえられる）
	end
	local dir = zone.LookVector
	dir = Vector3.new(dir.X, 0, dir.Z)
	if dir.Magnitude < 0.01 then
		return
	end
	dir = dir.Unit
	local v = hrp.AssemblyLinearVelocity
	local along = v:Dot(dir)
	if along < W.PUSH then
		hrp.AssemblyLinearVelocity = v + dir * (W.PUSH - along)
	end
end

function TownWaves.init()
	if not W or W.ENABLED ~= true then
		return
	end
	RunService.Heartbeat:Connect(step)
end

return TownWaves
