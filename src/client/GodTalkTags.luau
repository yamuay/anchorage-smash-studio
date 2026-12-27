-- GOD-TALK-001（オーナー 2026-12-27「神々の名前にもタップしたら、説明となるほど、キックボクシングに例えるとを追加してください。すべての神々が対象です」）:
-- 街の神さまの名前の札をタップすると、名所の札と同じ板（LandmarkTalk）に、その神さまの 3 ページ（GodBook）を出す。クライアント・見た目だけ。
-- 名前の札は 2 種類あり、どちらも Workspace の中の BillboardGui なのでタップを受けない（LandmarkTags と同じ理由）:
--   1. 小さいときの街の神さま（TownGodsService の Model「TownGod_<名簿の id>」の頭の CoachTag）
--   2. 大きい神さま（TownGiants の「GiantLook_<node>」の TagAnchor の GiantTag。node の属性 Look が名簿の id）
-- そこで、同じ場所・同じ大きさの すき通ったボタンだけの BillboardGui を PlayerGui に置き、元の札の 出る／消える・ずれ（GodTags の SizeOffset）を
-- 毎フレーム写す。元の札の字はそのまま見える（ボタンは字なし・金色のふちだけ＝名所の押せる札と同じ色）。
-- サーバーへは何も送らない（新しい Remote なし・保存なし）。文は Shared/GodBook の表だけ。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GodBook = require(Shared.GodBook)

local LandmarkTalk = require(script.Parent.LandmarkTalk)

local GodTalkTags = {}

local TOWN_PREFIX = "TownGod_" -- TownGodsService の神さまの Model の名前
local GIANT_PREFIX = "GiantLook_" -- TownGiants の大きい体の Model の名前
local GIANT_ROW_H = 22 -- GiantTag の上の名前の行の高さ（その下は HP の帯）
local GOLD = Color3.fromRGB(250, 200, 40)
local SCAN_SECONDS = 0.5

local folder: Folder? = nil
-- [元の札] = { id, overlay, button, kind = "town" | "giant" }
local tags: { [BillboardGui]: any } = {}

-- 名簿の id（TownGod_krishna → krishna。名簿を使わないときの「krishna_2」のような 2 体目は、うしろの _数 をとる）
local function townId(model: Instance): string?
	local key = string.sub(model.Name, #TOWN_PREFIX + 1)
	if GodBook.get(key) then
		return key
	end
	local base = string.match(key, "^(.-)_%d+$")
	if base and GodBook.get(base) then
		return base
	end
	return nil
end

local function add(src: BillboardGui, id: string, kind: string)
	if tags[src] or not folder then
		return
	end
	local overlay = Instance.new("BillboardGui")
	overlay.Name = "GodTalk_" .. id
	overlay.Enabled = false
	overlay.LightInfluence = 0
	overlay.ResetOnSpawn = false
	overlay.Active = true
	local b = Instance.new("TextButton")
	b.Name = "Tap"
	b.Text = ""
	b.BackgroundTransparency = 1
	b.AutoButtonColor = false
	b.Active = true
	b.Parent = overlay
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, if kind == "town" then 10 else 6)
	corner.Parent = b
	local stroke = Instance.new("UIStroke") -- 押せる名前の札は金色のふち（名所の押せる札・話の板と同じ色）
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = GOLD
	stroke.Thickness = 1.5
	stroke.Parent = b
	b.Activated:Connect(function()
		LandmarkTalk.show(id, true) -- 本人のタップ（街のモンコン中でも出す）
	end)
	overlay.Parent = folder
	tags[src] = { id = id, overlay = overlay, button = b, kind = kind }
end

local function drop(src: BillboardGui)
	local t = tags[src]
	if t then
		tags[src] = nil
		t.overlay:Destroy()
	end
end

-- 新しい神さまの札をさがす（毎フレームでなく SCAN_SECONDS ごと）
local function scan()
	for _, child in ipairs(Workspace:GetChildren()) do
		if child:IsA("Model") and string.sub(child.Name, 1, #TOWN_PREFIX) == TOWN_PREFIX then
			local head = child:FindFirstChild("Head")
			local tag = head and head:FindFirstChild("CoachTag")
			if tag and tag:IsA("BillboardGui") and not tags[tag] then
				local id = townId(child)
				if id then
					add(tag, id, "town")
				end
			end
		end
	end
	local looks = Workspace:FindFirstChild("TownGiantLooks")
	local nodes = Workspace:FindFirstChild("TownGiants")
	if looks and nodes then
		for _, model in ipairs(looks:GetChildren()) do
			if string.sub(model.Name, 1, #GIANT_PREFIX) == GIANT_PREFIX then
				local anchor = model:FindFirstChild("TagAnchor")
				local tag = anchor and anchor:FindFirstChild("GiantTag")
				if tag and tag:IsA("BillboardGui") and not tags[tag] then
					local node = nodes:FindFirstChild(string.sub(model.Name, #GIANT_PREFIX + 1))
					local id = node and node:GetAttribute("Look")
					if typeof(id) == "string" and GodBook.get(id) then
						add(tag, id, "giant")
					end
				end
			end
		end
	end
	-- 消えた札（神さまが消えた・体を作り直した）のボタンは片づける
	for src in pairs(tags) do
		if not src:IsDescendantOf(Workspace) then
			drop(src)
		end
	end
end

-- 元の札の 出る／消える・大きさ・ずれを写す（毎フレーム）
local function sync()
	for src, t in pairs(tags) do
		local adornee = src.Adornee or src.Parent
		local on = src.Enabled and adornee ~= nil and adornee:IsA("BasePart")
		local o = t.overlay
		if on then
			if o.Adornee ~= adornee then
				o.Adornee = adornee
			end
			if o.Size ~= src.Size then
				o.Size = src.Size
			end
			if o.StudsOffset ~= src.StudsOffset then
				o.StudsOffset = src.StudsOffset
			end
			if o.SizeOffset ~= src.SizeOffset then
				o.SizeOffset = src.SizeOffset -- GodTags が重なりをずらした分
			end
			if o.MaxDistance ~= src.MaxDistance then
				o.MaxDistance = src.MaxDistance
			end
			if o.AlwaysOnTop ~= src.AlwaysOnTop then
				o.AlwaysOnTop = src.AlwaysOnTop
			end
			-- 押せる所は名前の字のところだけ（小さいときの札は「たたくと勝負！」の行、大きい神さまは HP の帯をのぞく）
			local b = t.button
			if t.kind == "town" then
				local label: GuiObject? = nil
				for _, c in ipairs(src:GetChildren()) do
					if c:IsA("TextLabel") and c.Name ~= "Hint" then
						label = c
						break
					end
				end
				local size = if label then label.Size else UDim2.fromScale(1, 1)
				local pos = if label then label.Position else UDim2.new()
				if b.Size ~= size then
					b.Size = size
				end
				if b.Position ~= pos then
					b.Position = pos
				end
			else
				local size = UDim2.new(1, 0, 0, GIANT_ROW_H)
				if b.Size ~= size then
					b.Size = size
				end
			end
		end
		if o.Enabled ~= on then
			o.Enabled = on
		end
	end
end

function GodTalkTags.init()
	local f = Instance.new("Folder")
	f.Name = "GodTalkTags"
	f.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	folder = f
	local acc = SCAN_SECONDS
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < SCAN_SECONDS then
			return
		end
		acc = 0
		local ok, err = pcall(scan)
		if not ok then
			warn("[GodTalkTags] " .. tostring(err))
		end
	end)
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(sync)
		if not ok then
			warn("[GodTalkTags] " .. tostring(err))
		end
	end)
end

return GodTalkTags
