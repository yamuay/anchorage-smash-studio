--!strict
-- TOWN-018: 実機の重さを、その場で読むための表示（試作だけ）。どこにも保存せず、送らない。
-- 試作の街（Workspace.RealTenjinBlock）ができたときだけ出る。サーバーが止まる place では、何も出ない。
-- 数え方: 1 コマの時間を 0.5 ms ごとの箱に分けて数える（ならべかえをしないので、計測そのものが軽い）。
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")

local block = Workspace:WaitForChild("RealTenjinBlock", 60)
if not block then
	return
end

local WARMUP = 30 -- 始めの 30 秒（読みこみ）は、全体の数に入れない
local BIN_MS = 0.5
local BINS = 400 -- 200 ms まで。それより長いコマは、最後の箱に入れる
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

-- 95% のコマが、この時間より短い（箱の上のはしなので、本当の値より最大 0.5 ms 大きい）
local function p95(h: Histogram): number
	if h.count == 0 then
		return 0
	end
	local need, seen = math.ceil(h.count * 0.95), 0
	for index, n in h.bins do
		seen += n
		if seen >= need then
			return if index == BINS then h.worst else index * BIN_MS
		end
	end
	return h.worst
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
local elapsed, untilMinute, untilText = 0, 60, 1
local peakMemory = 0

RunService.RenderStepped:Connect(function(dt: number)
	elapsed += dt
	if elapsed < WARMUP then
		if elapsed + dt >= WARMUP then
			label.Text = "はかり始めます"
		end
		return
	end
	local ms = dt * 1000
	add(all, ms)
	add(minute, ms)
	untilMinute -= dt
	untilText -= dt
	if untilMinute <= 0 then
		untilMinute += 60
		table.insert(history, ("%d"):format(math.round(fps(minute))))
		if #history > KEEP_MINUTES then
			table.remove(history, 1)
		end
		lastMinute, minute = minute, newHistogram()
	end
	if untilText <= 0 then
		untilText = 1
		local memory = Stats:GetTotalMemoryUsageMb()
		peakMemory = math.max(peakMemory, memory)
		local recent = lastMinute or minute
		label.Text = ("p95 %.1f ms（目ひょう 33.3 より小さい）\n前の1分の p95 %.1f ms\n平均 %.0f fps・いちばん長い %.0f ms\nメモリ %.0f MB（最大 %.0f）\n時間 %d:%02d\n1分ごとの fps: %s"):format(
			p95(all),
			p95(recent),
			fps(all),
			all.worst,
			memory,
			peakMemory,
			(elapsed - WARMUP) // 60,
			(elapsed - WARMUP) % 60,
			if #history > 0 then table.concat(history, " ") else "まだ"
		)
	end
end)
