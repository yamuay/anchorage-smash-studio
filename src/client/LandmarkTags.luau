-- TOWN-LM100: 名所の名前の札（タップするとガネーシャの一言が出る）。クライアント・見た目だけ。
-- オーナー 2026-12-10「ランドマークには名前が分かるように小さくテキストを表示して」
--   「コーチの一言が出るタイミングは、ランドマークにしばらく滞在するのではなく、ランドマークのテキストをタップする出すようにして」。
-- サーバー（Town13LM100）が置く見えない小さな部品（タグ "LandmarkTag"・属性 LandmarkId と LabelText）に、
-- PlayerGui の BillboardGui をつける（Workspace の中の BillboardGui はタップできないため）。
-- 札はキャラが近い名所（Config.LANDMARK_GUIDE.TAG_NEAR）だけ、下からふわっと浮かべて出す（オーナー 2026-12-10「テキストが多くて見にくい」）。
-- 押すと LandmarkTalk.show(id)。文は Shared/LandmarkBook と LandmarkBook100 の表だけ（サーバーから自由な文は来ない・Remote なし）。
-- 名前の文字は表の日本語のまま置き、Localizer が PlayerGui の字として訳す。
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local LandmarkBook = require(Shared.LandmarkBook)

local LandmarkTalk = require(script.Parent.LandmarkTalk)

local G = Config.LANDMARK_GUIDE
local TownScale = require(Shared.TownScale) -- TOWN-REAL1X-001
local TAG = "LandmarkTag"

local LandmarkTags = {}

local folder: Folder? = nil
local guis: { [Instance]: BillboardGui } = {}
local shown: { [Instance]: boolean } = {}

-- TOWN-REAL1X-001: 街が S 倍なら、近さ・見える遠さ・浮かぶ高さも S 倍（名所の大きさに合わせる）
local TS = TownScale.S
local NEAR = ((G and G.TAG_NEAR) or 45) * TS
local HYST = ((G and G.TAG_HYST) or 8) * TS
local RISE = 1.6 * TS -- 出るとき、この studs だけ下から上がる
local FADE = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- 札を出す・しまう（近づいたら下からふわっと上がって出る。遠ざかったら下がって消える）
local function setShown(part: Instance, on: boolean)
	local gui = guis[part]
	if not gui or (shown[part] == true) == on then
		return
	end
	shown[part] = on
	local b = gui:FindFirstChild("Name") :: TextButton?
	if on then
		gui.Enabled = true
		gui.StudsOffsetWorldSpace = Vector3.new(0, -RISE, 0)
		if b then
			b.BackgroundTransparency, b.TextTransparency = 1, 1
			TweenService:Create(b, FADE, { BackgroundTransparency = 0.3, TextTransparency = 0 }):Play()
		end
		TweenService:Create(gui, FADE, { StudsOffsetWorldSpace = Vector3.zero }):Play()
	else
		local t = TweenService:Create(gui, FADE, { StudsOffsetWorldSpace = Vector3.new(0, -RISE, 0) })
		if b then
			TweenService:Create(b, FADE, { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
		end
		t.Completed:Connect(function()
			if not shown[part] and gui.Parent then
				gui.Enabled = false
			end
		end)
		t:Play()
	end
end

local function add(part: Instance)
	if guis[part] or not part:IsA("BasePart") or not folder then
		return
	end
	local id = part:GetAttribute("LandmarkId")
	local text = part:GetAttribute("LabelText")
	if type(id) ~= "string" or type(text) ~= "string" then
		return
	end
	local tappable = LandmarkBook.get(id) ~= nil -- 話の表にある名所だけ押せる
	local gui = Instance.new("BillboardGui")
	gui.Name = "Tag_" .. id
	gui.Adornee = part
	gui.Size = UDim2.fromOffset(260, 30)
	gui.MaxDistance = ((G and G.TAG_MAX) or 110) * TS
	gui.Enabled = false -- 近づいたら出す（下の見回り）
	gui.LightInfluence = 0
	-- 建物の向こうの札も見えて押せるように、いつも手前に描く（PC 確認 2026-12-10: AlwaysOnTop false だと建物にかくれた札が押せなかった）。
	-- 見える遠さは MaxDistance（TAG_MAX）までなので、遠くの札まで重なって出ることはない
	gui.AlwaysOnTop = true
	gui.ResetOnSpawn = false
	gui.Active = true
	local b = Instance.new("TextButton")
	b.Name = "Name"
	b.AnchorPoint = Vector2.new(0.5, 1)
	b.Position = UDim2.fromScale(0.5, 1)
	b.Size = UDim2.fromOffset(0, 24) -- 指で押せる高さ
	b.AutomaticSize = Enum.AutomaticSize.X
	b.AutoButtonColor = tappable
	b.Active = tappable
	b.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
	b.BackgroundTransparency = 0.3
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.Text = text
	b.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = b
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = b
	if tappable then
		local stroke = Instance.new("UIStroke") -- 押せる札は金色のふち（ガネーシャの話の板と同じ色）
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = Color3.fromRGB(250, 200, 40)
		stroke.Thickness = 1.5
		stroke.Parent = b
		b.Activated:Connect(function()
			LandmarkTalk.show(id, true) -- 本人のタップ（街のモンコン中でも出す）
		end)
	end
	gui.Parent = folder
	guis[part] = gui
end

local function remove(part: Instance)
	local gui = guis[part]
	if gui then
		guis[part] = nil
		shown[part] = nil
		gui:Destroy()
	end
end

function LandmarkTags.init()
	if not G or G.ENABLED ~= true then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "LandmarkTags"
	f.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	folder = f
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	-- 見回り（0.2 秒ごと）: キャラから水平に NEAR より近い札だけ出す。NEAR + HYST より遠くなったらしまう
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		for part in pairs(guis) do
			local on = false
			if root and part:IsA("BasePart") then
				local d = Vector2.new(part.Position.X - root.Position.X, part.Position.Z - root.Position.Z).Magnitude
				on = if shown[part] then d <= NEAR + HYST else d <= NEAR
			end
			setShown(part, on)
		end
	end)
	task.spawn(function() -- 街は物が多いので、入った直後にかくっとしないよう少しずつ
		for i, part in ipairs(CollectionService:GetTagged(TAG)) do
			add(part)
			if i % 20 == 0 then
				task.wait()
			end
		end
	end)
end

return LandmarkTags
