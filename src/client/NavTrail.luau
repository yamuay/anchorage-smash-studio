-- NAV-ARC-001（オーナー 2026-12-24「目立つ矢印を放物線を描くようにナビゲーションするようにしてください。」・Config.NAV_GUIDE.ARC）:
-- 自分の足もとから行き先まで、大きな赤い矢印を放物線（なげたボールの道）の上に何本もならべ、行き先の方へゆっくり流す。
-- 画面の上に描く（PC 1 回目の確認: 街の中に立体で置くと、うしろからのカメラでは矢印がかさなって 1 つの赤いかたまりに見えた）。
-- どの向きから見ても、同じ放物線・同じ大きさに見える。行き先が画面の外の時は、その方向の画面のはしまで。
-- 本人の画面だけの見た目（押せない・サーバーへ何も送らない）。形はオリジナル（じくのある太い矢印を、板 3 まいで作る）。
-- どこを指すか・いつ出すかは NavGuide が決める。点めつはしない
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local UI = require(script.Parent.UI)

local A = Config.NAV_GUIDE and Config.NAV_GUIDE.ARC
local RED = Color3.fromRGB(235, 40, 40)
local WHITE = Color3.new(1, 1, 1)
local EDGE = 0.1 -- 白いふちの太さ（矢印の長さを 1 として）
local STEPS = 24 -- 道のりを測る細かさ

-- NAV-ICON-001（オーナー 2026-12-24「矢印がダサいのでもっとかっこいい矢印アイコンにして」・ARC.STYLE = "chevron"）:
-- オレンジから赤の 2 重の山形（オリジナル）。画像を使わず、色の変わる板で描くので、大きくしてもぼやけず、読みこみ待ちもない
local CHEVRON = type(A) == "table" and A.STYLE == "chevron"

local NavTrail = {}

-- 矢印 1 本（長さ 1・先は上）の板: { はば, 長さ, まん中からの横, まん中からの縦, 回す角度 }
local PIECES = {
	{ 0.24, 0.52, 0, 0.24, 0 }, -- じく
	{ 0.24, 0.74, 0.21, -0.17, -45 }, -- 先の右
	{ 0.24, 0.74, -0.21, -0.17, 45 }, -- 先の左
}

local screen: ScreenGui? = nil
local arrows: { Frame } = {}
local along: { number } = table.create(STEPS + 1, 0) -- 道のはじめからの長さ
local side = 0 -- ふくらむ向き（-1〜1。向きが変わる時も、なめらかに動かす）
local sideGoal = 1
local lastAt = 0
local backSide = 0 -- うしろの行き先へ、右（1）と左（-1）のどちらから回るか
local fromSide = 0 -- 下にすき間がない時、左（-1）と右（1）のどちらから始めるか
local lastEnd: Vector2? = nil -- 前のコマの終わりの点
local shift = Vector2.zero -- 近すぎる時に、始まりの点をずらす量（なめらかに動かす）
local slip = Vector2.zero -- 終わりの点が大きくとんだ時の、のこりのずれ（少しずつ 0 にする）

function NavTrail.enabled(): boolean
	return type(A) == "table" and A.ENABLED == true
end

-- 板 1 まい（場所・大きさは、親の大きさを 1 として）
local function plate(parent: GuiObject, x: number, y: number, width: number, height: number, turn: number, layer: number, color: Color3): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromScale(width, height)
	f.Position = UDim2.fromScale(x, y)
	f.Rotation = turn
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.Active = false
	f.ZIndex = layer
	f.Parent = parent
	return f
end

-- 山形 1 つ: 先の高さ tip・うでの長さ long・太さ wide（どれも親の大きさを 1 として）。colors = 上から下への色（なければ color だけ）
local function chevron(parent: GuiObject, tip: number, long: number, wide: number, grow: number, layer: number, color: Color3, colors: ColorSequence?): { Frame }
	local q = math.sqrt(0.5)
	local list = {}
	for _, dir in ipairs({ 1, -1 }) do
		local f = plate(parent, 0.5 + dir * (long - wide) / 2 * q, tip + (long + wide) / 2 * q, long + grow, wide + grow, 45 * dir, layer, color)
		if colors then
			local g = Instance.new("UIGradient")
			g.Color = colors
			g.Rotation = if dir > 0 then 45 else 135 -- 板のかたむきと合わせて、まっすぐ上から下へ変わる
			g.Parent = f
		end
		table.insert(list, f)
	end
	return list
end

local function fade(a: Color3, b: Color3, c: Color3): ColorSequence
	return ColorSequence.new({ ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(0.45, b), ColorSequenceKeypoint.new(1, c) })
end
local FRONT = fade(Color3.fromRGB(255, 194, 58), Color3.fromRGB(255, 74, 28), Color3.fromRGB(196, 0, 47))
local BACK = fade(Color3.fromRGB(232, 38, 31), Color3.fromRGB(192, 16, 42), Color3.fromRGB(140, 0, 36))

-- 2 重の山形を、正方形の parent いっぱいに上向きで描く
local function drawChevrons(parent: GuiObject)
	for _, spec in ipairs({ { 0.46, 0.42, 0.15 }, { 0.08, 0.574, 0.195 } }) do
		for _, f in ipairs(chevron(parent, spec[1], spec[2], spec[3], 0.075, 1, WHITE)) do
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.14, 0)
			corner.Parent = f
		end
	end
	chevron(parent, 0.46, 0.42, 0.15, 0, 2, WHITE, BACK)
	chevron(parent, 0.08, 0.574, 0.195, 0, 3, WHITE, FRONT)
	for _, f in ipairs(chevron(parent, 0.13, 0.49, 0.035, 0, 4, WHITE)) do
		f.BackgroundTransparency = 0.55 -- つや
	end
end

-- 案内のほかの印（▼・▲ の字）を、同じ山形に替える。turn = 上向きから回す角度。前の形の時は何もしない
function NavTrail.addIcon(label: TextLabel, turn: number)
	if not (NavTrail.enabled() and CHEVRON) then
		return
	end
	label.Text = ""
	local holder = Instance.new("Frame")
	holder.Name = "Icon"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(1, 1)
	holder.Rotation = turn
	holder.BackgroundTransparency = 1
	holder.Active = false
	holder.Parent = label
	drawChevrons(holder)
end

local function build(): ScreenGui
	local s = Instance.new("ScreenGui")
	s.Name = "NavTrail"
	s.ResetOnSpawn = false
	s.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- カメラの ViewportSize・WorldToViewportPoint と同じ範囲（ノッチの内がわ・Codex A2 P1）
	s.DisplayOrder = -1 -- どのボタンやパネルより下（「大きく」のボタン・スマホのジャンプもかくさない）
	s.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	for i = 1, A.COUNT do
		local holder = Instance.new("Frame")
		holder.Name = "Arrow" .. i
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.BackgroundTransparency = 1
		holder.Active = false
		holder.Visible = false
		if CHEVRON then
			drawChevrons(holder)
		else
			-- 白い板を下に、赤い板を上に（どんな背景でも形が分かる。色だけに頼らない）
			for layer = 1, 2 do
				local grow = if layer == 1 then EDGE else 0
				for _, piece in ipairs(PIECES) do
					plate(holder, 0.5 + piece[3], 0.5 + piece[4], piece[1] + grow, piece[2] + grow, piece[5], layer, if layer == 1 then WHITE else RED)
				end
			end
		end
		holder.Parent = s
		arrows[i] = holder
	end
	s.Parent = UI.gui.Parent
	return s
end

function NavTrail.hide()
	if screen and screen.Enabled then
		screen.Enabled = false
	end
end

function NavTrail.destroy()
	if screen then
		screen:Destroy()
		screen = nil
	end
	table.clear(arrows)
end

-- 行き先を、画面の内がわ（lo〜hi）の点に直す。画面の外の時は、画面のまん中からその方向の画面のはし
local function goalOnScreen(cam: Camera, to: Vector3, s: Vector2, lo: Vector2, hi: Vector2): Vector2
	local v = cam:WorldToViewportPoint(to)
	local o = cam.CFrame:PointToObjectSpace(to)
	local flat = math.max(math.sqrt(o.X * o.X + o.Z * o.Z), 0.01)
	-- 前へのきょりが、横もふくめた平らなきょりの 0.15 倍より小さい（まっすぐ前から 81 度ほどより外 = 画面には入らない）時は「うしろ」。
	-- もどる所は 0.25 倍にして、さかい目で行ったり来たりしないようにする（Codex A4 P1）。高さは入れない（正面の上は「前」・Codex A6 P1）
	if v.Z <= math.max(if backSide ~= 0 then 1 else 0.5, flat * (if backSide ~= 0 then 0.25 else 0.15)) then
		-- うしろ: 近い方の横のはしへ、ななめ下に回りこむ（「ふり向こう」と分かる形。真うしろでも折り返さない・Codex A2 P1）
		if math.abs(o.X) > flat * 0.35 or backSide == 0 then
			backSide = if o.X >= 0 then 1 else -1 -- 真うしろのあたりでは、前の向きを残す
		end
		local down = math.max(o.Z, 0) / flat
		return Vector2.new(if backSide > 0 then hi.X else lo.X, s.Y + (hi.Y - s.Y) * down)
	end
	backSide = 0
	if v.X >= lo.X and v.X <= hi.X and v.Y >= lo.Y and v.Y <= hi.Y then
		return Vector2.new(v.X, v.Y)
	end
	-- まん中から見た向き（足もとは画面のはしに寄ることがあるので使わない・Codex A3 P1）
	local mid = (lo + hi) / 2
	local way = Vector2.new(v.X, v.Y) - mid
	local half = (hi - lo) / 2
	local over = math.max(math.abs(way.X) / math.max(half.X, 1), math.abs(way.Y) / math.max(half.Y, 1), 1)
	return mid + way / over
end

local function clampTo(p: Vector2, lo: Vector2, hi: Vector2): Vector2
	return Vector2.new(math.clamp(p.X, lo.X, hi.X), math.clamp(p.Y, lo.Y, hi.Y))
end

-- 毎コマ: from（足もと）から to（行き先）への放物線に、矢印をならべる
function NavTrail.show(from: Vector3, to: Vector3, cam: Camera)
	local size = cam.ViewportSize
	if size.X < 100 or size.Y < 100 then
		NavTrail.hide()
		return
	end
	local gui = screen or build()
	screen = gui

	local long = math.clamp(math.min(size.X, size.Y) * A.SIZE, A.MIN_PX, A.MAX_PX)
	local lo, hi = Vector2.new(long, long), Vector2.new(size.X - long, size.Y - long)
	local f = cam:WorldToViewportPoint(from)
	-- 自分が見えない時（自分の目のカメラなど）は、画面の下のまん中から
	local s = if f.Z > 0.5 then clampTo(Vector2.new(f.X, f.Y), lo, hi) else Vector2.new(size.X / 2, size.Y * 0.72)
	local e = goalOnScreen(cam, to, s, lo, hi)
	local now = os.clock()
	local fresh = not gui.Enabled or now - lastAt > 0.5
	-- 行き先が画面の外へ出る・目当てが変わる時に終わりの点がとんだら、とばずに動かす
	if fresh or lastEnd == nil then
		slip = Vector2.zero
	else
		slip *= math.exp(-8 * (now - lastAt))
		if (e - lastEnd).Magnitude > long * 0.6 then
			slip += lastEnd - e
		end
	end
	lastEnd = e
	e = clampTo(e + slip, lo, hi)
	-- 近すぎる時（行き先が自分の体のうしろなど）は、始まりを遠い方へずらして、矢印どうしを重ねない
	local wantLen = long * 2.6
	local foot, begin = s, s
	if (e - s).Magnitude < wantLen then
		-- 下の方へはなす。行き先がまん中を横ぎっても、向きが急にひっくり返らない（Codex A4 P1）
		local back = (Vector2.new(s.X - e.X, math.max(s.Y - e.Y, 0)) + Vector2.new(0, long)).Unit
		begin = clampTo(e + back * wantLen, lo, hi)
		if (e - begin).Magnitude < wantLen * 0.8 then
			-- 下にすき間がない: 横から。左右は、その側に場所がなくなった時だけ変える
			local spot = clampTo(Vector2.new(e.X + fromSide * wantLen, s.Y), lo, hi)
			if fresh or fromSide == 0 or (e - spot).Magnitude < wantLen * 0.8 then
				fromSide = if e.X > size.X / 2 then -1 else 1
				spot = clampTo(Vector2.new(e.X + fromSide * wantLen, s.Y), lo, hi)
				shift = spot - s -- 行き先の上を通ってつぶれないように、ここだけは一度に変える
			end
			begin = spot
		else
			fromSide = 0
		end
	end
	if fresh then
		shift = begin - s
	else
		shift += (begin - s - shift) * math.min((now - lastAt) * 8, 1)
	end
	s = clampTo(s + shift, lo, hi)
	-- 動いている途中で始まりと終わりが近づきすぎても、つぶさない（Codex A5 P1）
	if (s - e).Magnitude < wantLen * 0.7 then
		s = begin -- 反対がわへ押しもどさず、決めた始まりへ一度に変える（Codex A6 P1）
		shift = s - foot
	end
	local d = e - s
	local len = d.Magnitude
	if len < 1 then
		d, len = Vector2.new(0, -1), 1
	end

	-- ふくらむ向き: 横へ向かう時は上へ、まっすぐ前の時は右へ。まん中のあたりで行ったり来たりしないように、前の向きを残す
	if math.abs(d.X) > len * 0.2 then
		sideGoal = if d.X > 0 then -1 else 1
	end
	if fresh then
		side = sideGoal
	else
		side += (sideGoal - side) * math.min((now - lastAt) * 6, 1)
	end
	lastAt = now

	local bow = math.max(len * A.BOW, size.Y * A.MIN_BOW) * side
	local mid = (s + e) / 2
	-- いちばんふくらんだ所は、上のミッションのパネルの下・画面の内がわに
	local mission = UI.gui:GetAttribute("MissionBottom")
	local top = (if type(mission) == "number" then mission else 0) + long * 0.6
	local peak = clampTo(mid + Vector2.new(-d.Y, d.X) / len * bow, Vector2.new(lo.X, math.min(math.max(lo.Y, top), hi.Y)), hi)
	local c = peak * 2 - mid
	local function at(t: number): Vector2
		return s * ((1 - t) * (1 - t)) + c * (2 * t * (1 - t)) + e * (t * t)
	end

	-- 道のりを測って、矢印を同じ間でならべる
	local before, total = s, 0
	along[1] = 0
	for i = 1, STEPS do
		local p = at(i / STEPS)
		total += (p - before).Magnitude
		along[i + 1] = total
		before = p
	end
	local start = total * A.LEAD -- 自分の体をかくさないように、少し先から
	local room = total - start
	-- 小数のまま使う（近づいた時に数がとびとびに変わって、列が動いて見えないように）
	local count = math.clamp(room / (long * A.GAP), 3, A.COUNT)
	local draw = math.min(long, room / count) -- 道が短い時は小さくして、かさねない
	local phase = (now * A.SPEED) % 1
	local j = 1
	for i, arrow in ipairs(arrows) do
		local u = (i - 1 + phase) / count
		if u >= 1 then
			if arrow.Visible then
				arrow.Visible = false
			end
			continue
		end
		local want = start + room * u
		while j < STEPS and along[j + 1] < want do
			j += 1
		end
		local t = (j - 1 + (want - along[j]) / math.max(along[j + 1] - along[j], 0.001)) / STEPS
		local p = at(t)
		local way = (c - s) * (1 - t) + (e - c) * t
		-- 先へ行くほど少し小さく。両はしは小さくして、出る・消えるをなめらかに
		local px = draw * (1 - 0.3 * u) * math.min(1, u / 0.1, (1 - u) / 0.1)
		arrow.Size = UDim2.fromOffset(px, px)
		arrow.Position = UDim2.fromOffset(p.X, p.Y)
		arrow.Rotation = math.deg(math.atan2(way.X, -way.Y))
		if not arrow.Visible then
			arrow.Visible = true
		end
	end
	if not gui.Enabled then
		gui.Enabled = true
	end
end

return NavTrail
