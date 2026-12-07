-- BRUSH-MARKER-001: 街の遊びの台（しっぽ取り・タオルとどけ・ラリー・写真の台）の上に、遠くから見える小さな目印を出す。
-- 本人の画面だけの見た目（サーバーへは何も送らない・新しい Remote なし・保存なし）。台の場所はサーバーが書いた
-- Workspace の属性（Config.PLAY_BEACON.LIST の attr）を読むだけ。属性がない（台を作っていない・止めている）ときは出さない。
-- 出すのは「街にいて、モンコンを着けていない（FightReady・街のモンコンの StreetReady のどちらでもない）」とき、台から NEAR〜FAR studs のあいだだけ。
-- 色だけに頼らないよう、字（遊びの名前）と下向きの矢印を出す。日本語でない人には短い英語も（Intl）。
-- BRUSH-MARKER-001 直し: 見る向きによっては札どうしが画面の上で重なる（扉を出たところのしっぽ取りとタオルとどけ・
-- 浜のラリーと写真の台）。毎フレーム、画面の上の位置を比べて、重なる札を札 1 枚分 上か横へずらして並べる（近い台の札は動かさない）。
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Arena = require(Shared.Arena)

local Intl = require(script.Parent.Intl)

local B = Config.PLAY_BEACON
local player = Players.LocalPlayer

local PlayBeacon = {}

local items = {} -- { { row, anchor = Attachment, gui = BillboardGui, label = TextLabel } }
local W, H = 120, 46 -- 札の大きさ（ピクセル・字の板 30 ＋ 矢印 16）
local GAP = 4 -- ずらした札のあいだ（ピクセル）

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function make(row)
	local anchor = Instance.new("Attachment")
	anchor.Name = "PlayBeacon_" .. row.attr
	local gui = Instance.new("BillboardGui")
	gui.Name = "PlayBeacon"
	gui.Size = UDim2.fromOffset(W, H)
	gui.AlwaysOnTop = true -- ビルの向こうでも見つけられるように（字は小さく・近くでは消す）
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Adornee = anchor
	gui.Enabled = false
	local plate = Instance.new("TextLabel")
	plate.Name = "Name"
	plate.Size = UDim2.new(1, 0, 0, 30)
	plate.BackgroundColor3 = rgb(row.color)
	plate.BackgroundTransparency = 0.05
	plate.TextColor3 = Color3.fromRGB(255, 255, 255)
	plate.Font = Enum.Font.SourceSansBold
	plate.TextScaled = true
	plate.Text = row.text
	plate.Parent = gui
	local size = Instance.new("UITextSizeConstraint")
	size.MaxTextSize = 20
	size.MinTextSize = 10
	size.Parent = plate
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, 10)
	round.Parent = plate
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = plate
	local arrow = Instance.new("TextLabel")
	arrow.Name = "Arrow"
	arrow.Size = UDim2.new(1, 0, 0, 16)
	arrow.Position = UDim2.fromOffset(0, 30)
	arrow.BackgroundTransparency = 1
	arrow.TextColor3 = rgb(row.color)
	arrow.TextStrokeTransparency = 0.3
	arrow.Font = Enum.Font.SourceSansBold
	arrow.TextScaled = true
	arrow.Text = "▼"
	arrow.Parent = gui
	anchor.Parent = Workspace.Terrain
	gui.Parent = player:WaitForChild("PlayerGui")
	return { row = row, anchor = anchor, gui = gui, label = plate }
end

local function refresh()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local pos = hrp and hrp:IsA("BasePart") and hrp.Position or nil
	local ok = pos ~= nil and Arena.inTown(pos) and player:GetAttribute("FightReady") ~= true and player:GetAttribute("StreetReady") ~= true
	local intl = Intl.on()
	for _, item in ipairs(items) do
		local center = Workspace:GetAttribute(item.row.attr)
		local show = false
		if ok and typeof(center) == "Vector3" then
			item.anchor.WorldPosition = center + Vector3.new(0, item.row.height, 0)
			local d = (Vector3.new(center.X, 0, center.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude
			show = d >= B.NEAR and d <= B.FAR
		end
		item.gui.Enabled = show
		if show then
			item.label.Text = (intl and item.row.en) and (item.row.text .. " " .. item.row.en) or item.row.text
		end
	end
end

-- 画面の上で重なる札をずらす。近い台の札から順に、もとの位置 → 1 枚分上 → 1 枚分右 → 左 → 右上 → 左上 → 2 枚分右・左 → 2 枚分上 … → 1 枚分下 の順に（SLOTS）、
-- 置いた札と重ならず、画面の上のはし（TOP_SAFE）より下で、画面の中（左右と下のはしから出ない）に入る所へ置く（全部だめなら もとの位置）。
-- 画面のはしの近くで、ずらした札が画面の外に出て見えなくなるのをふせぐ（Codex #294 P2）
-- ずらしは SizeOffset（札の大きさを 1 とした画面の上のずれ・右と上が +）で出す
local TOP_SAFE = 40 -- 上の帯にかからないように（ピクセル）
local SLOTS = { { 0, 0 }, { 0, 1 }, { 1, 0 }, { -1, 0 }, { 1, 1 }, { -1, 1 }, { 2, 0 }, { -2, 0 }, { 0, 2 }, { 1, 2 }, { -1, 2 }, { 2, 1 }, { -2, 1 }, { 0, -1 }, { 1, -1 }, { -1, -1 } }
local function layout()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local shown = {}
	for _, item in ipairs(items) do
		local sp, onScreen = nil, false
		if item.gui.Enabled then
			sp, onScreen = cam:WorldToViewportPoint(item.anchor.WorldPosition)
		end
		if onScreen then
			table.insert(shown, { item = item, x = sp.X, y = sp.Y, z = sp.Z })
		else
			item.gui.SizeOffset = Vector2.zero
		end
	end
	table.sort(shown, function(a, b)
		return a.z < b.z
	end)
	local placed = {} -- { x, y }（ずらしたあとの札の まん中）
	local dx, dy = W + GAP, H + GAP
	local view = cam.ViewportSize
	for _, s in ipairs(shown) do
		local pick = SLOTS[1]
		for _, slot in ipairs(SLOTS) do
			local x, y = s.x + slot[1] * dx, s.y - slot[2] * dy
			local free = slot == SLOTS[1]
				or (y - H / 2 >= TOP_SAFE and y + H / 2 <= view.Y and x - W / 2 >= 0 and x + W / 2 <= view.X)
			if free then
				for _, p in ipairs(placed) do
					if math.abs(p.x - x) < dx and math.abs(p.y - y) < dy then
						free = false
						break
					end
				end
			end
			if free then
				pick = slot
				break
			end
		end
		table.insert(placed, { x = s.x + pick[1] * dx, y = s.y - pick[2] * dy })
		s.item.gui.SizeOffset = Vector2.new(pick[1] * dx / W, pick[2] * dy / H)
	end
end

function PlayBeacon.init()
	if not B or B.ENABLED ~= true then
		return
	end
	for _, row in ipairs(B.LIST) do
		table.insert(items, make(row))
	end
	RunService.RenderStepped:Connect(function()
		local okL, err = pcall(layout)
		if not okL then
			warn("[PlayBeacon] " .. tostring(err))
		end
	end)
	task.spawn(function()
		while true do
			local okR, err = pcall(refresh)
			if not okR then
				warn("[PlayBeacon] " .. tostring(err))
			end
			task.wait(B.CHECK)
		end
	end)
end

return PlayBeacon
