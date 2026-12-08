-- E2E-FIX-001: 街の神さま（TownGodsService）の頭の上の札（名前札 CoachTag・言葉の吹き出し GodSay）が、
-- 神さまが並んだり、総攻撃で子のまわりに集まったりすると、画面の上で重なって読めなかった。
-- 遊びの台の札（PlayBeacon・BRUSH-MARKER-001 #294・#295）と同じやり方で、毎フレーム画面の上の位置を比べ、
-- 重なる札を札 1 枚分 上か横へずらす（近い神さまの札は動かさない・画面のはしから出さない）。
-- 本人の画面だけの見た目（サーバーへは何も送らない・新しい Remote なし・保存なし）。札の中身・出す／かくすはサーバーのまま。
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GodTags = {}

local PREFIX = "TownGod_" -- TownGodsService が付ける神さまの Model の名前
local TAG_NAMES = { CoachTag = true, GodSay = true }
local GAP = 4 -- ずらした札のあいだ（ピクセル）
local TOP_SAFE = 40 -- 上の帯にかからないように（ピクセル）
-- もとの位置 → 1 枚分上 → 右 → 左 → 右上 → 左上 → 2 枚分右・左 → 2 枚分上 … → 1 枚分下（PlayBeacon と同じ並び）
local SLOTS = { { 0, 0 }, { 0, 1 }, { 1, 0 }, { -1, 0 }, { 1, 1 }, { -1, 1 }, { 2, 0 }, { -2, 0 }, { 0, 2 }, { 1, 2 }, { -1, 2 }, { 2, 1 }, { -2, 1 }, { 0, -1 }, { 1, -1 }, { -1, -1 } }

local gods = {} -- [Model] = true（Workspace の直下の神さま）

local function collect(cam)
	local list = {}
	local camPos = cam.CFrame.Position
	for model in pairs(gods) do
		local head = model.Parent and model:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			for _, gui in ipairs(head:GetChildren()) do
				if gui:IsA("BillboardGui") and TAG_NAMES[gui.Name] then
					-- StudsOffset はカメラの向きを基準にしたずれ（世界の軸ではない）。カメラを上下に傾けても実際の札の位置で比べるよう、
					-- カメラの向きで回してから足す（Codex #297 P2）
					local world = head.Position + cam.CFrame:VectorToWorldSpace(gui.StudsOffset)
					local show = gui.Enabled and (gui.MaxDistance <= 0 or (world - camPos).Magnitude <= gui.MaxDistance)
					local sp, onScreen = nil, false
					if show then
						sp, onScreen = cam:WorldToViewportPoint(world)
					end
					if onScreen then
						local w = math.max(gui.Size.X.Offset, 1)
						local h = math.max(gui.Size.Y.Offset, 1)
						table.insert(list, { gui = gui, x = sp.X, y = sp.Y, z = sp.Z, w = w, h = h })
					elseif gui.SizeOffset ~= Vector2.zero then
						gui.SizeOffset = Vector2.zero
					end
				end
			end
		end
	end
	return list
end

local function layout()
	local cam = Workspace.CurrentCamera
	if not cam or next(gods) == nil then
		return
	end
	local shown = collect(cam)
	table.sort(shown, function(a, b)
		return a.z < b.z
	end)
	local view = cam.ViewportSize
	local placed = {} -- { x, y, w, h }（ずらしたあとの札の まん中と大きさ）
	for _, s in ipairs(shown) do
		local dx, dy = s.w + GAP, s.h + GAP
		local pick = SLOTS[1]
		for _, slot in ipairs(SLOTS) do
			local x, y = s.x + slot[1] * dx, s.y - slot[2] * dy
			local free = slot == SLOTS[1]
				or (y - s.h / 2 >= TOP_SAFE and y + s.h / 2 <= view.Y and x - s.w / 2 >= 0 and x + s.w / 2 <= view.X)
			if free then
				for _, p in ipairs(placed) do
					if math.abs(p.x - x) < (p.w + s.w) / 2 + GAP and math.abs(p.y - y) < (p.h + s.h) / 2 + GAP then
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
		table.insert(placed, { x = s.x + pick[1] * dx, y = s.y - pick[2] * dy, w = s.w, h = s.h })
		local offset = Vector2.new(pick[1] * dx / s.w, pick[2] * dy / s.h)
		if s.gui.SizeOffset ~= offset then
			s.gui.SizeOffset = offset
		end
	end
end

local function watch(child)
	if child:IsA("Model") and string.sub(child.Name, 1, #PREFIX) == PREFIX then
		gods[child] = true
	end
end

function GodTags.init()
	for _, child in ipairs(Workspace:GetChildren()) do
		watch(child)
	end
	Workspace.ChildAdded:Connect(watch)
	Workspace.ChildRemoved:Connect(function(child)
		gods[child] = nil
	end)
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(layout)
		if not ok then
			warn("[GodTags] " .. tostring(err))
		end
	end)
end

return GodTags
