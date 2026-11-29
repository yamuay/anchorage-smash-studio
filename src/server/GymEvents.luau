-- P2-THAIDAY-001: ジムの中の行事（設計 docs/phase2/FUKUOKA_MUAYTHAI_DESIGN.md 4-4）。見た目だけ。
-- 今は「ムエタイの日」（3 月 17 日・タイのナイカノムトムの日）だけ。その前後（Config.WORLD_CLOCK.GYM_EVENTS の from〜to・日本の時間）に、
--   リングのコーナーポストの上に黄色い花の輪（花のレイ）・今月の技のボードの上に小さな板「3月17日は ムエタイの日」。
-- 国旗・王室の絵・仏像・お寺の形は使わない（設計 3 章 M15）。当たりなし・通信なし・保存なし。
-- WorldClockService.refresh が、今日の行事の一覧を渡して呼ぶ（一覧が前と同じなら何もしない）。enabled = false で出さない。
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GymPlan = require(Shared.GymPlan)
local WorldClock = require(Shared.WorldClock)

local GymEvents = {}

local FOLDER = "GymEvents"
local lastKey = nil

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function world()
	return Workspace:FindFirstChild(Config.WORLD_CLOCK.WORLD_NAME or "SmashWorld")
end

local function deco(parent, name, size, cf, color, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

-- コーナーポストの上の花の輪（小さな玉を輪にならべる・黄色とだいだいを交互に）
-- top = ポストのいちばん上の中心（ワールド）、postR = ポストの半径（stud）
local function garlandAt(parent, top, postR, G)
	local mps = GymPlan.METERS_PER_STUD
	local r = postR + G.PAD / mps
	local center = top - Vector3.new(0, G.DOWN / mps, 0)
	local ball = G.BALL / mps
	for i = 1, G.COUNT do
		local a = (i - 1) / G.COUNT * 2 * math.pi
		local pos = center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		deco(parent, "Garland", Vector3.new(ball, ball, ball), CFrame.new(pos), rgb(G.COLORS[(i % #G.COLORS) + 1]), Enum.PartType.Ball)
	end
end

-- 花の輪をつける場所の一覧 { {top, postR}, ... }。2 つの形に対応する:
--   1) ポストが 1 本ずつの部品（Ring_Post_NW など・たて長）→ その上
--   2) 今のリング v2/v4: 4 本のポストとキャップが 1 つのメッシュ「Ring_Posts」に結合されている
--      （assets/blender/export_v2_props.py GROUPS）→ 外形の 4 つの角から、キャップの半径（G.CAP_R）だけ内側がポストの中心
--      （形は assets/blender/build_gym_scene.py: ポスト半径 0.06m・キャップ半径 0.07m）。Codex PR #102 P2
local function postTops(root, G)
	local mps = GymPlan.METERS_PER_STUD
	local list = {}
	for _, d in ipairs(root:GetDescendants()) do
		if #list >= G.MAX_POSTS then
			break
		end
		if d:IsA("BasePart") then
			if d.Name == "Ring_Posts" and d.Size.X > d.Size.Y and d.Size.Z > d.Size.Y then
				local inset = G.CAP_R / mps
				local hx, hy, hz = d.Size.X / 2 - inset, d.Size.Y / 2, d.Size.Z / 2 - inset
				for _, s in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
					if #list < G.MAX_POSTS then
						table.insert(list, { d.CFrame:PointToWorldSpace(Vector3.new(s[1] * hx, hy, s[2] * hz)), G.POST_R / mps })
					end
				end
			elseif string.match(d.Name, "^Ring_Post_") and d.Size.Y > d.Size.X then
				table.insert(list, { d.Position + Vector3.new(0, d.Size.Y / 2, 0), math.max(d.Size.X, d.Size.Z) / 2 })
			end
		end
	end
	return list
end

local function muaythaiDay(parent, E, root)
	local G = E.GARLAND
	for _, t in ipairs(postTops(root, G)) do
		garlandAt(parent, t[1], t[2], G)
	end
	-- 今月の技のボードの上の小さな板（文字は南向き＝ジムの中から見える。ボードと同じ向き）
	local mm = Config.MONTHLY_MOVE
	local b = mm and mm.BOARD
	if b and E.text then
		local mps = GymPlan.METERS_PER_STUD
		local h = b.h + b.height / 2 + E.SIGN.GAP + E.SIGN.height / 2
		local center = Config.GYM_PLAN.ORIGIN + GymPlan.planVector(b.x, h, b.y)
		local part = deco(parent, "MuayThaiDaySign", Vector3.new(b.width, E.SIGN.height, 0.05) / mps, CFrame.new(center), rgb(E.SIGN.color))
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 45
		gui.Parent = part
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = E.text
		label.TextColor3 = rgb(E.SIGN.fg)
		label.TextScaled = true
		label.TextWrapped = true
		label.Font = Enum.Font.SourceSansBold
		label.Parent = gui
	end
end

local BUILDERS = {
	muaythai_day = muaythaiDay,
}

-- 月・日 → 今日のジムの行事の id の一覧
function GymEvents.idsOn(month, day)
	return WorldClock.eventsOn(month, day, Config.WORLD_CLOCK.GYM_EVENTS or {})
end

-- 今日の日付（日本の時間）で作り直す。戻り値: 作った行事の数（変わっていなければ nil）
function GymEvents.refresh(date)
	local root = world()
	if not root or type(date) ~= "table" then
		return nil
	end
	local ids = GymEvents.idsOn(date.month, date.day)
	local key = table.concat(ids, ",")
	if key == lastKey and root:FindFirstChild(FOLDER) then
		return nil
	end
	lastKey = key
	local old = root:FindFirstChild(FOLDER)
	if old then
		old:Destroy()
	end
	if #ids == 0 then
		return 0
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	local n = 0
	for _, id in ipairs(ids) do
		for _, e in ipairs(Config.WORLD_CLOCK.GYM_EVENTS) do
			if e.id == id and BUILDERS[id] then
				local sub = Instance.new("Folder")
				sub.Name = id
				sub.Parent = folder
				BUILDERS[id](sub, e, root)
				n += 1
			end
		end
	end
	folder.Parent = root
	return n
end

return GymEvents
