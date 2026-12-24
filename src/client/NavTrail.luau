-- NAV-ARC-001（オーナー 2026-12-24「目立つ矢印を放物線を描くようにナビゲーションするようにしてください。」・Config.NAV_GUIDE.ARC）:
-- 足もとから行き先まで、大きな赤い矢印を放物線（なげたボールの道）の上に何本もならべ、行き先の方へゆっくり流す。
-- 本人の画面だけの見た目（当たりなし・サーバーへ何も送らない）。形はオリジナル（じくのある太い矢印を、板 3 まいで作る）。
-- どこを指すか・いつ出すかは NavGuide が決める。点めつはしない
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local A = Config.NAV_GUIDE and Config.NAV_GUIDE.ARC
local RED = Color3.fromRGB(235, 40, 40)

local NavTrail = {}

-- 矢印 1 本（長さ 1・先は -Z）の板: { 大きさ, 矢印のまん中からの置き方 }
local PIECES = {
	{ Vector3.new(0.26, 0.1, 0.62), CFrame.new(0, 0, 0.19) }, -- じく
	{ Vector3.new(0.26, 0.1, 0.78), CFrame.new(0.23, 0, -0.22) * CFrame.Angles(0, math.rad(45), 0) }, -- 先の右
	{ Vector3.new(0.26, 0.1, 0.78), CFrame.new(-0.23, 0, -0.22) * CFrame.Angles(0, math.rad(-45), 0) }, -- 先の左
}

local model: Model? = nil
local parts: { BasePart } = {} -- 矢印 i の板 j は (i - 1) * #PIECES + j
local sizes: { number } = {} -- 矢印ごとの、今の大きさ（変わった時だけ Size を書く）
local frames: { CFrame } = {}

function NavTrail.enabled(): boolean
	return type(A) == "table" and A.ENABLED == true
end

local function build(): Model
	local m = Instance.new("Model")
	m.Name = "NavTrail"
	for i = 1, A.COUNT do
		sizes[i] = -1
		for _, piece in ipairs(PIECES) do
			local p = Instance.new("Part")
			p.Name = "NavTrailPiece"
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Material = Enum.Material.Neon
			p.Color = RED
			p.Size = piece[1]
			p.Parent = m
			table.insert(parts, p)
			table.insert(frames, CFrame.identity)
		end
	end
	-- 建物や地面のうらでも見えるようにする。白いふちで、どんな背景でも形が分かる（色だけに頼らない）
	local h = Instance.new("Highlight")
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.FillColor = RED
	h.FillTransparency = 0.1
	h.OutlineColor = Color3.new(1, 1, 1)
	h.OutlineTransparency = 0
	h.Adornee = m
	h.Parent = m
	return m
end

function NavTrail.hide()
	if model and model.Parent ~= nil then
		model.Parent = nil
	end
end

function NavTrail.destroy()
	if model then
		model:Destroy()
		model = nil
	end
	table.clear(parts)
	table.clear(sizes)
	table.clear(frames)
end

-- 毎コマ: from（足もと）から to（行き先）への放物線に、矢印をならべる。k = 体の大きさ（1 か 13）
function NavTrail.show(from: Vector3, to: Vector3, k: number, camPos: Vector3)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local dist = flat.Magnitude
	if dist < 1 then
		NavTrail.hide()
		return
	end
	local m = model or build()
	model = m
	local first = from + flat.Unit * math.min(A.LEAD * k, dist * 0.25) -- 自分の体をかくさないように、少し前から
	local along = to - first
	local rise = math.clamp(dist * A.RISE, 1.5 * k, A.MAX_RISE * k)
	local count = math.clamp(math.floor(dist / (A.GAP * k)), 3, A.COUNT)
	local gap = along.Magnitude / count
	local phase = (os.clock() * A.SPEED) % 1
	local n = #PIECES
	for i = 1, A.COUNT do
		local size, at = 0, CFrame.new(first)
		if i <= count then
			local t = (i - 1 + phase) / count
			local p = first + along * t + Vector3.new(0, 4 * rise * t * (1 - t), 0)
			local way = along + Vector3.new(0, 4 * rise * (1 - 2 * t), 0)
			-- 遠い矢印ほど大きくして、画面では同じくらいに見せる。両はしは小さくして、出る・消えるをなめらかに
			local grow = 1 + t * dist / (A.GROW * k)
			local edge = math.min(1, t / 0.12, (1 - t) / 0.12)
			size = math.min(A.SIZE * k * grow, gap * 0.85) * edge
			-- 矢印の面をカメラに向ける（進む向きは変えない）
			local dir = way.Unit
			local up = camPos - p
			up -= dir * up:Dot(dir)
			if up.Magnitude < 0.05 then
				up = Vector3.yAxis
			end
			at = CFrame.lookAt(p, p + dir, up)
		end
		size = math.max(size, 0.05)
		local resize = math.abs(size - sizes[i]) > sizes[i] * 0.04 or sizes[i] < 0
		if resize then
			sizes[i] = size
		end
		local s = sizes[i]
		for j, piece in ipairs(PIECES) do
			local index = (i - 1) * n + j
			if resize then
				parts[index].Size = piece[1] * s
			end
			local offset = piece[2]
			frames[index] = at * (offset.Rotation + offset.Position * s)
		end
	end
	if m.Parent == nil then
		m.Parent = Workspace
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return NavTrail
