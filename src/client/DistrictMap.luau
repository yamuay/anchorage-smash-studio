-- TOWN-008: 街を「集める場所」に（磨きこみ案の 5 番）。クライアントだけ・見た目だけ。強さ・当たり・カメラは変えない。
--   1. 広場の床の絵地図（サーバーの TownMap が作る・タグ "TownMapTile"・属性 District）の地区のますに、
--      その子が「その地区のかけ声」を聞いたことがあれば、その子の画面だけ明かりをつける（ほかの子の画面は変わらない）。
--      BRUSH-CUT-001: かけ声（CALLS）を止めているあいだは、全部の地区を点ける。
--      聞いたことがあるかは、サーバーが送る保存データの写し（ClientState.profile.calls・TOWN-004）だけで決める。順位や数は出さない。
--      はじめて明かりがついたときだけ、ふわっと明るくなる（1 回だけ・点めつしない）。
--   2. 地区に入ると、画面のふちがその地区の色になる（入ったときに少しこく、中にいるあいだはうすく残る・出たら消える）。
--      地区はサーバーが位置から決めて、本人にだけ知らせる（"district"・id だけ）。このファイルは地区の区切りを知らない。
-- 色は Config.FUKUOKA_TOWN.DISTRICT_COLORS（広場の道しるべの帯と同じ色）。字は出さない。
-- 「遊び方」の「光の演出：OFF」（ClientState.lightFx）・ロッカーの画面のときは、画面のふちを出さない（絵地図の明かりは「状態」なので出す）。
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)

local T = Config.FUKUOKA_TOWN
local M = T.MAP
local E = T.EDGE
local TAG = "TownMapTile" -- サーバーの TownMap.TAG と同じ

local DistrictMap = {}

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- ───────── 1. 絵地図の明かり ─────────

local lit = {} -- [地区の id] = true（この子の画面で明かりをついている地区）
local seenProfile = false -- はじめの保存データの写しが届いたか（届く前の分は、ふわっとさせずに、すぐつける）

local function dimColor(id)
	local c = T.DISTRICT_COLORS[id]
	local base = rgb(M.BASE)
	if not c then
		return base
	end
	return rgb(c):Lerp(base, M.DIM_MIX)
end

local function paint(tile, animate)
	local id = tile:GetAttribute("District")
	if typeof(id) ~= "string" or T.DISTRICT_COLORS[id] == nil then
		return
	end
	if lit[id] then
		tile.Material = Enum.Material.Neon
		local target = rgb(T.DISTRICT_COLORS[id])
		if animate then
			tile.Color = dimColor(id)
			TweenService:Create(tile, TweenInfo.new(M.LIGHT_SECONDS, Enum.EasingStyle.Sine), { Color = target }):Play()
		else
			tile.Color = target
		end
	else
		tile.Material = Enum.Material.SmoothPlastic
		tile.Color = dimColor(id)
	end
end

local function foundIds(profile)
	local out = {}
	-- BRUSH-CUT-001: 地区のかけ声を止めているあいだは、地区を全部点ける（新しい子の地図が全部暗いままにならないように。
	-- Codex BRUSH-DESIGN A1 P1）。保存の印は読むだけで変えない
	local calls = T.CALLS
	if not (calls and calls.ENABLED) then
		for id in pairs(T.DISTRICT_COLORS) do
			out[id] = true
		end
		return out
	end
	if typeof(profile) == "table" and typeof(profile.calls) == "table" then
		for _, entry in ipairs(profile.calls) do
			if typeof(entry) == "table" and typeof(entry.id) == "string" then
				out[entry.id] = true
			end
		end
	end
	return out
end

local function refreshTiles(profile)
	local found = foundIds(profile)
	local newly = {}
	for id in pairs(found) do
		if not lit[id] then
			newly[id] = true
		end
	end
	for id in pairs(lit) do
		if not found[id] then
			lit[id] = nil -- 保存データを読みなおして消えたとき（ふつうは起きない）
		end
	end
	for id in pairs(newly) do
		lit[id] = true
	end
	local animate = seenProfile -- はじめの写しの分は、すぐつける（入ったとたんに 4 つ光らない）
	seenProfile = true
	for _, tile in CollectionService:GetTagged(TAG) do
		if tile:IsA("BasePart") then
			local id = tile:GetAttribute("District")
			paint(tile, animate and newly[id] == true)
		end
	end
end

-- ───────── 2. 画面のふちの色 ─────────

local edgeGui, edges = nil, {}
local edgeToken = 0
local inDistrict = nil -- 今いる地区の id（サーバーの知らせ）

local function buildEdges()
	edgeGui = Instance.new("ScreenGui")
	edgeGui.Name = "DistrictEdge"
	edgeGui.ResetOnSpawn = false
	edgeGui.IgnoreGuiInset = true
	edgeGui.DisplayOrder = UI.gui.DisplayOrder - 1 -- ボタンや字の下（押すのをじゃましない）
	edgeGui.Enabled = false
	edgeGui.Parent = UI.gui.Parent
	-- 4 つのふち。外がわがこく、内がわへすけていく（UIGradient）
	local sides = {
		{ name = "Top", size = UDim2.new(1, 0, E.WIDTH, 0), pos = UDim2.fromScale(0, 0), rot = 90 },
		{ name = "Bottom", size = UDim2.new(1, 0, E.WIDTH, 0), pos = UDim2.fromScale(0, 1 - E.WIDTH), rot = -90 },
		{ name = "Left", size = UDim2.new(E.WIDTH * 0.6, 0, 1, 0), pos = UDim2.fromScale(0, 0), rot = 0 },
		{ name = "Right", size = UDim2.new(E.WIDTH * 0.6, 0, 1, 0), pos = UDim2.fromScale(1 - E.WIDTH * 0.6, 0), rot = 180 },
	}
	for _, s in sides do
		local f = Instance.new("Frame")
		f.Name = s.name
		f.Size = s.size
		f.Position = s.pos
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		f.BackgroundTransparency = 1
		f.Active = false
		f.Parent = edgeGui
		local grad = Instance.new("UIGradient")
		grad.Rotation = s.rot
		grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		grad.Parent = f
		table.insert(edges, f)
	end
end

local function tweenEdges(alpha, seconds)
	local tweens = {}
	for _, f in edges do
		local tween = TweenService:Create(f, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { BackgroundTransparency = alpha })
		tween:Play()
		table.insert(tweens, tween)
	end
	return tweens
end

local function showEdge(id)
	if not edgeGui then
		return
	end
	edgeToken += 1
	local mine = edgeToken
	local c = id and T.DISTRICT_COLORS[id]
	local allowed = ClientState.lightFx and ClientState.mode == "lobby"
	if not c or not allowed then
		-- 地区を出た・出せないとき: すっと消す
		tweenEdges(1, E.LEAVE_SECONDS)
		task.delay(E.LEAVE_SECONDS, function()
			if mine == edgeToken then
				edgeGui.Enabled = false
			end
		end)
		return
	end
	for _, f in edges do
		f.BackgroundColor3 = rgb(c)
		f.BackgroundTransparency = 1
	end
	edgeGui.Enabled = true
	-- 入ったときに少しこく → 地区の中にいるあいだはうすく（1 回だけ・点めつしない）
	tweenEdges(E.ENTER_ALPHA, E.ENTER_SECONDS)
	task.delay(E.ENTER_SECONDS, function()
		if mine == edgeToken then
			tweenEdges(E.STAY_ALPHA, E.SETTLE_SECONDS)
		end
	end)
end

-- サーバーの知らせ "district"。data = { id = 地区の id か nil }
function DistrictMap.onDistrict(data)
	if not E or E.ENABLED ~= true then
		return
	end
	local id = typeof(data) == "table" and data.id or nil
	if typeof(id) ~= "string" or T.DISTRICT_COLORS[id] == nil then
		id = nil
	end
	if id == inDistrict then
		return
	end
	inDistrict = id
	showEdge(id)
end

function DistrictMap.init()
	if T.ENABLED ~= true then
		return
	end
	if M and M.ENABLED == true then
		CollectionService:GetInstanceAddedSignal(TAG):Connect(function(tile)
			if tile:IsA("BasePart") then
				paint(tile, false) -- あとから届いたます（読みこみの順）も、今の明かりにそろえる
			end
		end)
		ClientState.ProfileChanged:Connect(refreshTiles)
		if ClientState.profile then
			refreshTiles(ClientState.profile)
		end
	end
	if E and E.ENABLED == true then
		buildEdges()
		-- ロッカーへ行った・もどったときに、ふちを消す・出しなおす
		ClientState.ModeChanged:Connect(function()
			showEdge(inDistrict)
		end)
	end
end

return DistrictMap
