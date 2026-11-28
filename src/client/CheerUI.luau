-- P2-CHEER-001: 観戦席とおうえん。クライアントの見た目とボタンだけ（おうえんの大きさはサーバーが決める）。
-- (1) 試合のあいだ、リングの近くにいて戦っていない子（観戦席の子・モンコンを着けていない子）に、右下の「おうえん」ボタン（技のボタンと同じ場所）。
--     押すとサーバーへ意図だけ送る（値なし）。
-- (2) サーバーの知らせ "cheer"（大きさだけ）で、リング全体の上にきらきらが出る（大きいほど多い。時間でへる）。だれへの応援かは出さない。
-- 「遊び方」の「光の演出：OFF」・ロッカーの画面のときは、きらきらを出さない。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)

local CH = Config.SMASH.CHEER

local CheerUI = {}

local player = Players.LocalPlayer
local matchState = nil
local button = nil
local lastPress = -math.huge
local cheer = { level = 0, at = 0 }
local holder, emitter = nil, nil

local function canCheer()
	local st = matchState
	if not st or st.phase ~= "running" or st.practice == true or ClientState.mode ~= "lobby" then
		return false
	end
	local id = tostring(player.UserId)
	local fighting = typeof(st.participants) == "table" and st.participants[id] == true
	local out = typeof(st.eliminated) == "table" and st.eliminated[id] == true
	if fighting and not out then
		return false
	end
	if player:GetAttribute("FightReady") == true then
		return false -- 技のボタンが出ている
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local center = Arena.ringCenter()
	return hrp ~= nil and center ~= nil and (hrp.Position - center).Magnitude <= CH.RANGE
end

local function ensureEmitter()
	if holder and holder.Parent then
		return
	end
	local center = Arena.ringCenter()
	if not center then
		return
	end
	holder = Instance.new("Part")
	holder.Name = "CheerSparkles"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(CH.AREA[1], CH.AREA[2], CH.AREA[3])
	holder.Position = center + Vector3.new(0, CH.HEIGHT, 0)
	holder.Parent = Workspace
	emitter = Instance.new("ParticleEmitter")
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(1.2, 1.8)
	emitter.Speed = NumberRange.new(1.5, 3)
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Color = ColorSequence.new(Color3.fromRGB(CH.COLOR[1], CH.COLOR[2], CH.COLOR[3]))
	emitter.LightEmission = 0.8
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	emitter.Parent = holder
end

local function refreshButton()
	if button then
		button.Visible = canCheer()
	end
end

local function press()
	local now = os.clock()
	if now - lastPress < CH.INTERVAL or not canCheer() then
		return
	end
	lastPress = now
	Remotes.Cheer:FireServer()
	-- 押したことが分かるよう、少しだけ色をうすくする（間かくのあいだ）
	button.BackgroundTransparency = 0.6
	task.delay(CH.INTERVAL, function()
		if button then
			button.BackgroundTransparency = 0.2
		end
	end)
end

function CheerUI.onCheer(data)
	if not CH.ENABLED or typeof(data) ~= "table" or typeof(data.level) ~= "number" then
		return
	end
	cheer.level = math.clamp(data.level, 0, CH.MAX)
	cheer.at = os.clock()
end

function CheerUI.init()
	if not CH.ENABLED then
		return
	end
	-- 右下（技のボタンの列の上の高さ）。下のまん中の「モンコンを着ける」ボタンと、小さいスマホでも重ならない高さ。
	-- 技のボタンが出ているとき（モンコンを着けている）は、このボタンは出ない
	local touch = UserInputService.TouchEnabled
	local camera = Workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(800, 400)
	local jumpSpace = touch and ((math.min(view.X, view.Y) <= 500) and 104 or 190) or 14
	button = UI.button(UI.gui, CH.TEXT.button, UDim2.fromOffset(150, 60), UDim2.new(1, -jumpSpace, 1, -(18 + 60 + 12)), UI.colors.gold, press, { anchor = Vector2.new(1, 1), maxSize = 22, radius = 30, color = UI.colors.ink })
	button.BackgroundTransparency = 0.2
	button.Name = "CheerButton"
	button.Visible = false

	Remotes.SmashState.OnClientEvent:Connect(function(st)
		if typeof(st) == "table" then
			matchState = st
			if st.phase ~= "running" then
				cheer.level = 0
			end
			refreshButton()
		end
	end)
	ClientState.ModeChanged:Connect(refreshButton)
	player:GetAttributeChangedSignal("FightReady"):Connect(refreshButton)

	-- きらきらの数（時間でへる）と、ボタンを出すか（歩いてリングに近づいた・はなれた）を、ときどき見る
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		refreshButton()
		local level = math.max(0, cheer.level - (os.clock() - cheer.at) / CH.DECAY_SECONDS)
		local show = level > 0 and ClientState.lightFx and ClientState.mode == "lobby"
		if show then
			ensureEmitter()
		end
		if emitter then
			emitter.Rate = show and level * CH.RATE_PER_LEVEL or 0
		end
	end)
end

return CheerUI
