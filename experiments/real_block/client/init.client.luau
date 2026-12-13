--!strict
-- TOWN-018: 実機の重さを、その場で読むための表示（試作だけ）。どこにも保存せず、送らない。
-- 試作の街（Workspace.RealTenjinBlock）ができたときだけ出る。サーバーが止まる place では、何も出ない。
-- 数え方: 1 コマの時間を 0.1 ms ごとの箱に分けて数える（ならべかえをしないので、計測そのものが軽い）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")

local block = Workspace:WaitForChild("RealTenjinBlock", 60)
if not block then
	return
end

if Workspace:GetAttribute("RealBlockStage") == "J" then -- 1/13 の街だけ、今のゲームと同じ 3 段ジャンプを使う
	local Spec = require(ReplicatedStorage:WaitForChild("RealBlock"):WaitForChild("RealBlockSpec")) :: any
	local AirJump = require(script:WaitForChild("AirJump")) :: any
	AirJump.init(Spec.AIR_JUMP)
else -- METAVERSE-SIZE-001: 実寸の街（段階 A・B・C）は、1 倍と 13 倍の切りかえ。3 段ジャンプも使う（13 倍は、ジャンプの高さが体に合わせて上がる）
	local Spec = require(ReplicatedStorage:WaitForChild("RealBlock"):WaitForChild("RealBlockSpec")) :: any
	local AirJump = require(script:WaitForChild("AirJump")) :: any
	AirJump.init(Spec.AIR_JUMP)
	local SizeClient = require(script:WaitForChild("SizeClient")) :: any
	task.spawn(SizeClient.init, Spec)
	-- METAVERSE-HP-001: たたかう・技・HP（実寸の街だけ）
	local FightClient = require(script:WaitForChild("FightClient")) :: any
	task.spawn(FightClient.init, Spec)
end

local WARMUP = 30 -- 始めの 30 秒（読みこみ）は数えない。30 秒の境目をまたぐコマも数えず、その次のコマから時計を始める（Codex PR #131 P2）
local BIN_MS = 0.1 -- 目標（33.3 ms）の近くを見分けられる細かさ
local BINS = 2000 -- 最後の箱は「199.9 ms 以上」。この中の順位は分からないので、値ではなく「以上」と出す（Codex PR #131 P2）
local OVER_MS = (BINS - 1) * BIN_MS
local KEEP_MINUTES = 15

type Histogram = { count: number, total: number, worst: number, bins: { number } }

local function newHistogram(): Histogram
	return { count = 0, total = 0, worst = 0, bins = table.create(BINS, 0) }
end

local function add(h: Histogram, ms: number)
	h.count += 1
	h.total += ms
	h.worst = math.max(h.worst, ms)
	local index = math.clamp(math.floor(ms / BIN_MS) + 1, 1, BINS)
	h.bins[index] += 1
end

-- 95% のコマが、この時間以下（箱の上のはしなので、本当の値より最大 0.1 ms 大きい）。最後の箱に入ったら「199.9 以上」
local function p95(h: Histogram): string
	if h.count == 0 then
		return "まだ"
	end
	local need, seen = math.ceil(h.count * 0.95), 0
	for index = 1, BINS - 1 do
		seen += h.bins[index]
		if seen >= need then
			return ("%.1f ms"):format(index * BIN_MS)
		end
	end
	return ("%.1f ms 以上"):format(OVER_MS)
end

local function fps(h: Histogram): number
	return if h.total > 0 then h.count * 1000 / h.total else 0
end

local gui = Instance.new("ScreenGui")
gui.Name = "RealBlockMeter"
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
local label = Instance.new("TextLabel")
label.AnchorPoint = Vector2.new(1, 0)
label.Position = UDim2.new(1, -8, 0, 48)
label.Size = UDim2.fromOffset(250, 0)
label.AutomaticSize = Enum.AutomaticSize.Y
label.BackgroundColor3 = Color3.new(0, 0, 0)
label.BackgroundTransparency = 0.35
label.TextColor3 = Color3.new(1, 1, 1)
label.Font = Enum.Font.Code
label.TextSize = 13
label.TextXAlignment = Enum.TextXAlignment.Left
label.TextWrapped = true
label.Text = "はかっています…"
label.Parent = gui
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local all, minute = newHistogram(), newHistogram()
local lastMinute: Histogram? = nil
local history: { string } = {}
local warmup = 0 -- 始めの時間（これが WARMUP をこえるまで数えない）
local measured, untilMinute, untilText = 0, 60, 1 -- measured = 数えたコマの時間の合計
local peakMemory = 0
local memoryHistory: { string } = {} -- 1 分ごとのメモリ（MB）。ふえ続けていないかを見る

RunService.RenderStepped:Connect(function(dt: number)
	if warmup < WARMUP then
		warmup += dt
		if warmup >= WARMUP then
			label.Text = "はかり始めます" -- 境目をまたいだこのコマは数えない
		end
		return
	end
	measured += dt
	local ms = dt * 1000
	add(all, ms)
	add(minute, ms)
	untilMinute -= dt
	untilText -= dt
	if untilMinute <= 0 then
		untilMinute = 60 -- 1 分より長く止まっても、次の 1 分を新しく始める（足すと、次の 1 コマだけで 1 分になる）
		table.insert(history, ("%d"):format(math.round(fps(minute))))
		table.insert(memoryHistory, ("%d"):format(math.round(Stats:GetTotalMemoryUsageMb())))
		if #history > KEEP_MINUTES then
			table.remove(history, 1)
			table.remove(memoryHistory, 1)
		end
		lastMinute, minute = minute, newHistogram()
	end
	if untilText <= 0 then
		untilText = 1
		local memory = Stats:GetTotalMemoryUsageMb()
		peakMemory = math.max(peakMemory, memory)
		local recent = lastMinute or minute
		label.Text = ("p95 %s（目ひょう 33.3 ms 以下）\n前の1分の p95 %s\n平均 %.0f fps・いちばん長い %.0f ms\nメモリ %.0f MB（最大 %.0f）\n時間 %d:%02d\n1分ごとの fps: %s\n1分ごとの MB: %s"):format(
			p95(all),
			p95(recent),
			fps(all),
			all.worst,
			memory,
			peakMemory,
			measured // 60,
			measured % 60,
			if #history > 0 then table.concat(history, " ") else "まだ",
			if #memoryHistory > 0 then table.concat(memoryHistory, " ") else "まだ"
		)
	end
end)
