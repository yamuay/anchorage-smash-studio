-- P2-LAST30-001: ラスト30秒の盛り上げ（設計 docs/proposals/BATTLE_FUN_1to3_2026-12-03.md 1 章・オーナー 2026-12-03「全部OK、1→2→3の順に作る」）。
-- クライアントだけの見た目と音。時間・ダメージ・ふっとび（§8-SMASH）・カメラ（S5）は変えない。新しい通信なし（SmashState の round・lastStand を読むだけ）。
-- 出すのは、ジムの 2 人以上の試合に出ている子（観戦席の子をふくむ）だけ。ふつうの 1 人の練習・街・試合に出ていない子には出さない。
--   残り AT 秒: まん中に「ラスト30秒！」（観戦席の子は小さく「最後までみててね」）・画面のふちに細い赤い帯（試合が終わるまで）・
--              上の時計を大きく赤く（SmashHud が LastThirty.active() を見る）・試合の BGM を少し速く・ジムのライトをゆっくり赤 ↔ 白。
--   残り BEAT_AT 秒から: 太鼓の合図（FAST_AT 秒からは 2 倍の速さ）。大きな数字のカウントダウンは出さない。
--   全員がストック 1（サーバーの lastStand）: 「さいごの勝負！」を 1 試合に 1 回（観戦席の子には出さない）。
-- 「光の演出：OFF」: ライトの色と帯の明るさの動きを止める（字と音と、動かない帯は出す）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)
local SoundFx = require(script.Parent.SoundFx)
local Intl = require(script.Parent.Intl)

local player = Players.LocalPlayer
local L = Config.SMASH.LAST30

local LastThirty = {}

local state = nil
local active = false -- 残り AT 秒を過ぎた、出る子の試合のあいだ
local shownRound = nil -- 「ラスト30秒！」を出した試合の番号
local standRound = nil -- 「さいごの勝負！」を出した試合の番号
local lastBeat = -math.huge
local edge, edgeStroke, banner, bannerLabel, bannerSub, bannerScale
local bannerToken = 0
local lights = {} -- [SpotLight] = もとの色（もどすため）
local lightClock = 0

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function myKey()
	return tostring(player.UserId)
end

-- この子に出すか（ジムの 2 人以上の試合に出ている・観戦席をふくむ）
local function involved()
	-- P2-SPAR-001: 1 人の練習には出さないが、スパーには出す
	if state == nil or state.phase ~= "running" or (state.practice == true and state.spar ~= true) then
		return false
	end
	local inMatch = typeof(state.participants) == "table" and state.participants[myKey()] == true
	if not (inMatch and ClientState.mode == "lobby") then
		return false
	end
	-- 試合の途中で街へ出た子には出さない（参加者の一覧には試合の終わりまで残るため、いる場所で見る）
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	return not (hrp and Arena.inTown(hrp.Position))
end

local function spectating()
	return typeof(state.eliminated) == "table" and state.eliminated[myKey()] == true
end

local function secondsLeft()
	if state == nil or typeof(state.endsAt) ~= "number" then
		return nil
	end
	return state.endsAt - Workspace:GetServerTimeNow()
end

local function showBanner(text, small)
	bannerToken += 1
	local token = bannerToken
	bannerLabel.Text = text
	bannerLabel.TextSize = small and 28 or 52
	bannerLabel.Size = UDim2.new(1, 0, 0, small and 34 or 60)
	local en = nil
	if text == L.TEXT.banner then
		en = Intl.text("last30")
	elseif text == L.TEXT.last_stand then
		en = Intl.text("last_stand")
	elseif text == L.TEXT.watch then
		en = Intl.text("last_watch")
	end
	bannerSub.Text = en or ""
	bannerSub.Visible = en ~= nil
	banner.Visible = true
	local k = UI.placeBanner(banner) -- HUD-CLEAR-001: 上の帯のすぐ下（前は画面の高さの 0.3 で、スマホでは戦う 2 人にかかった）
	bannerScale.Scale = 0.6 * k
	TweenService:Create(bannerScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = k }):Play()
	task.delay(L.BANNER_SECONDS, function()
		if token == bannerToken then
			banner.Visible = false
		end
	end)
end

-- ジムのライト（GymLights の SpotLight）。クライアントの見た目だけ色を変える。終わったらもとの色へ
local function collectLights()
	if next(lights) ~= nil then
		return
	end
	local folder = Workspace:FindFirstChild("GymLights", true)
	if not folder then
		return
	end
	for _, d in ipairs(folder:GetDescendants()) do
		if d:IsA("SpotLight") then
			lights[d] = d.Color
		end
	end
end

local function restoreLights()
	for light, color in pairs(lights) do
		if light.Parent then
			light.Color = color
		end
	end
	table.clear(lights)
end

local function stop()
	if not active then
		return
	end
	active = false
	edge.Visible = false
	banner.Visible = false
	bannerToken += 1
	SoundFx.setMusicSpeed(1)
	restoreLights()
end

local function start()
	active = true
	edge.Visible = true
	edgeStroke.Transparency = 0.15
	SoundFx.setMusicSpeed(L.MUSIC_SPEED)
	collectLights()
end

local function beat()
	local name = SoundFx.has(L.BEAT_SOUND) and L.BEAT_SOUND or L.BEAT_FALLBACK
	SoundFx.play(name)
end

local function tick(dt)
	if not involved() then
		stop()
		return
	end
	local left = secondsLeft()
	if left == nil then
		return
	end
	local round = state.round
	if left <= L.AT and left > 0 then
		if not active then
			start()
		end
		if shownRound ~= round then
			shownRound = round
			if spectating() then
				showBanner(L.TEXT.watch, true)
			else
				showBanner(L.TEXT.banner, false)
			end
		end
		-- 太鼓の合図: 残り BEAT_AT 秒から 1 秒に 1 回、FAST_AT 秒からは 0.5 秒に 1 回
		if left <= L.BEAT_AT then
			local gap = left <= L.FAST_AT and 0.5 or 1
			local now = os.clock()
			if now - lastBeat >= gap - 0.02 then
				lastBeat = now
				beat()
			end
		end
		-- 光: ライトの色と帯の明るさをゆっくり行き来させる（点めつしない）。光 OFF のときは止める
		if ClientState.lightFx then
			lightClock += dt
			local a = (1 - math.cos(lightClock * 2 * math.pi / L.LIGHT_PERIOD)) / 2 -- 0 → 1 → 0
			local target = rgb(L.LIGHT_COLOR)
			for light, color in pairs(lights) do
				if light.Parent then
					light.Color = color:Lerp(target, a)
				end
			end
			edgeStroke.Transparency = 0.1 + 0.35 * (1 - a)
		else
			for light, color in pairs(lights) do
				if light.Parent then
					light.Color = color
				end
			end
			edgeStroke.Transparency = 0.15
		end
	elseif active and left <= 0 then
		stop()
	end
	-- さいごの勝負（サーバーが決める・観戦席の子には出さない）
	if state.lastStand == true and standRound ~= round and not spectating() then
		standRound = round
		showBanner(L.TEXT.last_stand, false)
	end
end

-- SmashHud が上の時計を大きく赤くするために見る
function LastThirty.active()
	return active
end

function LastThirty.init()
	if not (L and L.ENABLED) then
		return
	end
	-- 画面のふちの帯（押せない・全画面）
	edge = Instance.new("Frame")
	edge.Name = "Last30Edge"
	edge.BackgroundTransparency = 1
	edge.Size = UDim2.fromScale(1, 1)
	edge.Active = false
	edge.Visible = false
	edge.ZIndex = 0
	edge.Parent = UI.gui
	edgeStroke = Instance.new("UIStroke")
	edgeStroke.Color = rgb(L.EDGE_COLOR)
	edgeStroke.Thickness = L.EDGE_WIDTH
	edgeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edgeStroke.Parent = edge

	-- 大きな字（押せない）。上の帯のすぐ下（場所は出すときに UI.placeBanner が決める）
	banner = UI.frame(UI.gui, UDim2.new(0.86, 0, 0, 92), UDim2.new(0.5, 0, 0.3, 0), nil, { anchor = Vector2.new(0.5, 0) })
	banner.Name = "Last30Banner"
	banner.Active = false
	banner.Visible = false
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 92)
	limit.Parent = banner
	bannerScale = Instance.new("UIScale")
	bannerScale.Parent = banner
	bannerLabel = UI.label(banner, "", UDim2.new(1, 0, 0, 60), UDim2.fromOffset(0, 0), { color = UI.colors.red, maxSize = 52 })
	bannerLabel.TextScaled = false
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Thickness = 3
	stroke.Parent = bannerLabel
	bannerSub = UI.label(banner, "", UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 62), { color = UI.colors.white, maxSize = 20 })
	bannerSub.Visible = false

	Remotes.SmashState.OnClientEvent:Connect(function(newState)
		if typeof(newState) == "table" then
			state = newState
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.05 then
			tick(acc)
			acc = 0
		end
	end)
end

return LastThirty
