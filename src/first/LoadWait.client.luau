-- LOAD-WAIT-001: まわりの地面やたてものがまだ届いていない間の知らせ（Ryota 2027-01-01「接続時にこんな画面が出ます」）。
-- まわりが届くまで、Roblox は体を止めて待つ（StreamingIntegrityMode = PauseOutsideLoadedArea。足もとが無いまま落ちないための安全のしくみ）。
-- その間に出る英語の大きな板「Gameplay Paused」だけを消し、かわりに遊ぶ人の言語の小さな知らせを出す。体を止めるしくみは変えない。
-- 入ってすぐの待ちに間に合うように、ReplicatedFirst に置く（StarterPlayerScripts では、待ちが終わったあとに動きはじめた）。
-- 字は、となりの LoadWaitText.json（i18n/ui.json から scripts/i18n.py が作る）から出す。共通の表（LangData）はまだ届いていないため。
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local TEXT = "まわりを 読みこみ中… 少し待ってね"
local WORDS = require(script.Parent:WaitForChild("LoadWaitText")) :: { [string]: string } -- 言語 → 訳（日本語は TEXT）
local SHOW_AFTER = 0.35 -- 秒。すぐ終わる時は出さない（ちらつかせない）

-- 言語えらびの決まりは LangCore.normalize と同じ
local function firstWords(): string
	local l = string.gsub(string.lower(player.LocaleId), "_", "-")
	local head = string.sub(l, 1, 2)
	if l == "" or head == "ja" then
		return TEXT
	elseif head == "zh" then
		local tw = string.find(l, "tw", 1, true) or string.find(l, "hk", 1, true) or string.find(l, "mo", 1, true) or string.find(l, "hant", 1, true)
		return WORDS[if tw then "zh-tw" else "zh-cn"] or WORDS.en
	elseif head == "in" then
		head = "id"
	end
	return WORDS[head] or WORDS.en
end

local gui = Instance.new("ScreenGui")
gui.Name = "LoadWaitGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 30
gui.Enabled = false

local label = Instance.new("TextLabel")
label.Name = "LoadWait"
label:SetAttribute("NoTranslate", true) -- 出すたびに自分で訳す（Localizer の見はりと 2 重にしない）
label.Active = false -- 下のボタンを押すじゃまをしない
label.AnchorPoint = Vector2.new(0.5, 0.5)
label.Position = UDim2.fromScale(0.5, 0.34) -- 上の帯の下・自分の体の上（体をかくさない）
label.Size = UDim2.new(0.8, 0, 0, 44)
label.BackgroundColor3 = Color3.fromRGB(20, 25, 45)
label.BackgroundTransparency = 0.15
label.TextColor3 = Color3.new(1, 1, 1)
label.Font = Enum.Font.SourceSansBold
label.TextScaled = true
label.Text = firstWords()
label.Parent = gui
local limit = Instance.new("UISizeConstraint")
limit.MaxSize = Vector2.new(360, 44)
limit.Parent = label
local textLimit = Instance.new("UITextSizeConstraint")
textLimit.MaxTextSize = 22
textLimit.Parent = label
local pad = Instance.new("UIPadding")
pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 14), UDim.new(0, 14)
pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
pad.Parent = label
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = label
gui.Parent = player:WaitForChild("PlayerGui")

-- 自分の知らせが用意できてから、もとの板を消す（ここまでで失敗したら、もとの板がそのまま出る）
GuiService:SetGameplayPausedNotificationEnabled(false)

local Localizer = nil
-- 訳に失敗しても知らせは出す（はじめの字のまま）
local function retext()
	if Localizer then
		local ok, text = pcall(Localizer.t, TEXT)
		if ok and type(text) == "string" and text ~= "" then
			label.Text = text
		end
	end
end
local round = 0
local function refresh()
	round += 1
	local mine = round
	if not player.GameplayPaused then
		gui.Enabled = false
		return
	end
	task.delay(SHOW_AFTER, function()
		if round ~= mine or not player.GameplayPaused then
			return
		end
		gui.Enabled = true
		retext()
	end)
end
player:GetPropertyChangedSignal("GameplayPaused"):Connect(refresh)
refresh()

-- ゲームの言語えらび（「遊び方」）で変えた言語にも合わせる。Localizer が使えるようになったら、その訳を使う
local ok, module = pcall(function()
	return require(player:WaitForChild("PlayerScripts"):WaitForChild("Client"):WaitForChild("Localizer") :: ModuleScript) :: any
end)
if ok then
	Localizer = module
	retext()
else
	warn("[LoadWait] 言語の表を読めない: " .. tostring(module))
end
