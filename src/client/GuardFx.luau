-- P2-GUARD-001: ガードの見た目。クライアントだけ・見た目だけ（ガードしているか・止めたかの真実はサーバー）。
-- (1) ガードしている子の体のふち（Highlight の線）。サーバーが Player の属性 "Guarding" を付けている間だけ。全員に見える（だれが守っているか分かる＝ゲームの情報）
-- (2) 技を止めた場所に、青い小さな光（はじかれたときは少し大きく）。サーバーの知らせ "guardBlock"（場所・体・はじかれたかだけ。名前は来ない）
-- (3) 自分の技が止められたとき、本人の画面に「ガード！」を短く出す。サーバーの知らせ "blocked"（当てた子にしか来ない）
-- (4) P2-TOMETA-001: 自分のガードが技を止めたとき（"guardBlock" の体が自分・はじかれていない）、本人の画面にだけ「とめた！」を 0.5 秒。
--     新しい通信なし（今の "guardBlock" の体を自分の体とくらべるだけ）。ほかの子の画面には出さない。「光の演出：OFF」で出さない
-- (2) は「遊び方」の「光の演出：OFF」（ClientState.lightFx）・ロッカーの画面のときは出さない。(1) は線だけなので、光 OFF でも出す（守っているかが分からなくなるため）
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local ClientState = require(script.Parent.ClientState)
local UI = require(script.Parent.UI)
local Intl = require(script.Parent.Intl)

local G = Config.SMASH.GUARD
local RANGE = 160 -- これより遠い止めた光は出さない（HitFeel と同じくらい）

local GuardFx = {}

local outlineColor = Color3.fromRGB(G.OUTLINE[1], G.OUTLINE[2], G.OUTLINE[3])
local highlights = {} -- [Player] = Highlight
local feedback = nil -- 「ガード！」の字（自分の技が止められたとき）
local feedbackToken = 0
local stopped = nil -- P2-TOMETA-001: 「とめた！」の字（自分のガードが止めたとき）
local stoppedScale = nil
local stoppedToken = 0

local function isGoodVector(v)
	return typeof(v) == "Vector3" and v == v and v.Magnitude < 1e6
end

-- ガードしている子の体のふちを、付ける・外す（属性と体が変わるたびに呼ぶ）
local function refreshOutline(plr)
	local on = G.ENABLED and plr:GetAttribute("Guarding") == true
	local char = plr.Character
	local hl = highlights[plr]
	if not on or not char then
		if hl then
			hl:Destroy()
			highlights[plr] = nil
		end
		return
	end
	if hl and hl.Parent and hl.Adornee == char then
		return
	end
	if hl then
		hl:Destroy()
	end
	hl = Instance.new("Highlight")
	hl.Name = "GuardOutline"
	hl.Adornee = char
	hl.OutlineColor = outlineColor
	hl.OutlineTransparency = 0
	hl.FillColor = outlineColor
	hl.FillTransparency = 0.85
	hl.DepthMode = Enum.HighlightDepthMode.Occluded -- かべの向こうからは見えない
	hl.Parent = char
	highlights[plr] = hl
end

local function watch(plr)
	plr:GetAttributeChangedSignal("Guarding"):Connect(function()
		refreshOutline(plr)
	end)
	plr.CharacterAdded:Connect(function()
		refreshOutline(plr)
	end)
	refreshOutline(plr)
end

function GuardFx.init()
	if not G.ENABLED then
		return
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		watch(plr)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(plr)
		local hl = highlights[plr]
		if hl then
			hl:Destroy()
		end
		highlights[plr] = nil
	end)
end

-- P2-TOMETA-001: 自分のガードが技を止めた。本人の画面にだけ「とめた！」（ぽんと大きくなって 0.5 秒で消える）
local function showStopped()
	local T = G.TOMETA
	if not T or not T.ENABLED then
		return
	end
	if not stopped then
		stopped = UI.label(UI.gui, "", UDim2.fromOffset(280, 64), UDim2.new(0.5, 0, 0, UI.bandY()), {
			anchor = Vector2.new(0.5, 0),
			color = outlineColor,
			maxSize = 44,
		})
		stopped.Name = "GuardStopped"
		local stroke = Instance.new("UIStroke")
		stroke.Color = UI.colors.ink
		stroke.Thickness = 3
		stroke.Parent = stopped
		stoppedScale = Instance.new("UIScale")
		stoppedScale.Parent = stopped
	end
	local en = Intl.text("tometa")
	stopped.Text = G.TEXT.stopped .. (en and ("\n" .. en) or "")
	stopped.TextTransparency = 0
	stopped.Visible = true
	local k = UI.placeBanner(stopped) -- HUD-CLEAR-001: 上の帯のすぐ下（前は画面の高さの 0.42 = 自分のキャラの上だった）
	stoppedScale.Scale = 0.6 * k
	TweenService:Create(stoppedScale, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = k }):Play()
	stoppedToken += 1
	local token = stoppedToken
	task.delay(T.SECONDS or 0.5, function()
		if token == stoppedToken and stopped then
			stopped.Visible = false
		end
	end)
end

-- 技を止めた場所の小さな光（1 回ふくらんで消えるだけ。点めつしない）
function GuardFx.block(data)
	if not G.ENABLED or not ClientState.lightFx or ClientState.mode ~= "lobby" then
		return
	end
	if typeof(data) ~= "table" or not isGoodVector(data.position) then
		return
	end
	-- P2-TOMETA-001: 止めた体が自分で、はじかれていなければ「とめた！」（光 OFF のときは上で返っているので出ない）
	if data.broken ~= true and LocalPlayer and LocalPlayer.Character and data.target == LocalPlayer.Character then
		showStopped()
	end
	local center = data.position
	local target = data.target
	if typeof(target) == "Instance" and target:IsA("Model") and target.Parent then
		local root = target:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			center = root.Position + root.CFrame.LookVector * 1.6 -- 体の前（両手のあたり）
		end
	end
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - center).Magnitude > RANGE then
		return
	end
	local broken = data.broken == true
	local part = Instance.new("Part")
	part.Name = "GuardBlockFx"
	part.Shape = Enum.PartType.Ball
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = broken and Color3.fromRGB(255, 220, 120) or outlineColor
	part.Transparency = 0.35
	part.Size = Vector3.new(1, 1, 1)
	part.CFrame = CFrame.new(center)
	part.Parent = Workspace
	local grow = broken and 4.5 or 3
	local tween = TweenService:Create(part, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(grow, grow, grow),
		Transparency = 1,
	})
	tween.Completed:Connect(function()
		part:Destroy()
	end)
	tween:Play()
end

-- 自分の技がガードで止められた: 本人の画面に「ガード！」を短く（上の帯のすぐ下。1 秒ほどで消える）
function GuardFx.blockedByOther(broken)
	if not G.ENABLED or ClientState.mode ~= "lobby" then
		return
	end
	if not feedback then
		feedback = UI.label(UI.gui, "", UDim2.fromOffset(220, 40), UDim2.new(0.5, 0, 0, UI.bandY()), {
			anchor = Vector2.new(0.5, 0),
			color = outlineColor,
			maxSize = 30,
		})
		feedback.Name = "GuardFeedback"
		local stroke = Instance.new("UIStroke")
		stroke.Color = UI.colors.ink
		stroke.Thickness = 2
		stroke.Parent = feedback
	end
	-- はじいたとき（自分のハイキックが当たった）は、相手のガードがはじかれた。字は同じ「ガード！」で、色だけ金に
	feedback.Text = G.TEXT.blocked
	feedback.TextColor3 = broken and UI.colors.gold or outlineColor
	feedback.TextTransparency = 0
	UI.placeBanner(feedback) -- HUD-CLEAR-001: 上の帯のすぐ下（前は画面の高さの 0.32）
	feedback.Visible = true
	feedbackToken += 1
	local token = feedbackToken
	task.delay(0.9, function()
		if token == feedbackToken and feedback then
			feedback.Visible = false
		end
	end)
end

return GuardFx
