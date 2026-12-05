-- TOWN-TAIL-001: 街のしっぽ取りの台（広場のかご・色とりどりのしっぽ・小さな看板・ProximityPrompt）。
-- コードの部品だけ（アップロードなし・ロゴや文字の印なし）。座標は街の座標（TownKit）。FukuokaTown.build が、ラリーのコートのあとに呼ぶ。
-- 台のまん中（Roblox の位置）を Workspace の属性 TailCenter に書く（TownTailService とクライアントが読む）。
-- 遊びの決まり（だれが入っているか・取れたか・数・砂時計）は TownTailService が持つ。ここは形だけ。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local T = Config.TOWN_TAIL

local TownTail = {}

TownTail.prompt = nil :: ProximityPrompt? -- TownTailService が Triggered をつなぐ
TownTail.basketLabel = nil :: TextLabel? -- かごの上の「かご ○本」（TownTailService が書く・遊んでいないときはかくす）

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

function TownTail.build(K, parent)
	TownTail.prompt = nil
	TownTail.basketLabel = nil
	if not T or T.ENABLED ~= true then
		Workspace:SetAttribute("TailCenter", nil)
		return nil
	end
	local keep = { keep = true } -- メッシュの街でも見える（この台はメッシュに入っていない）
	local deco = { keep = true, collide = false }
	local s = T.SPOT
	local wood = Color3.fromRGB(176, 128, 82)
	-- 地面の丸いしるし（低い・ぶつからない）
	K.cyl(parent, "Tail_Mark", s.x, s.z, 0.02, 0.08, 6, rgb(T.COLORS[1]), deco)
	K.cyl(parent, "Tail_MarkInner", s.x, s.z, 0.02, 0.1, 5.4, Color3.fromRGB(250, 248, 240), deco)
	-- 台（木の柱）とかご
	local post = K.cyl(parent, "Tail_Post", s.x, s.z, 0, 2.2, 0.7, wood, keep)
	K.cyl(parent, "Tail_Basket", s.x, s.z, 2.2, 3.1, 2.4, Color3.fromRGB(214, 176, 120), keep)
	K.cyl(parent, "Tail_BasketRim", s.x, s.z, 3.1, 3.25, 2.6, wood, deco)
	-- かごからたれるしっぽ（布の帯・4 色）
	for i, c in ipairs(T.COLORS) do
		local a = (i - 1) / #T.COLORS * math.pi * 2 + 0.4
		local dx, dz = math.cos(a) * 1.25, math.sin(a) * 1.25
		local ribbon = K.box(parent, "Tail_Ribbon" .. i, s.x + dx - 0.2, s.x + dx + 0.2, 1.3, 3.2, s.z + dz - 0.05, s.z + dz + 0.05, rgb(c), { keep = true, collide = false, yaw = -math.deg(a) + 90 })
		if ribbon then
			ribbon.Material = Enum.Material.Fabric
		end
	end
	-- 小さな看板（遊び方を 1 行）。台の右（道しるべ・案内板から遠いがわ）に置き、扉から見て案内板にかからないようにする
	K.signPost(parent, "Tail_Sign", s.x + 4.2, s.z + 1.5, 6, 1.6, 4.4, T.TEXT.sign, { fg = rgb(T.COLORS[1]) })
	-- 押す所（柱に付ける）
	if post then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "TailPrompt"
		prompt.ActionText = T.TEXT.prompt_action
		prompt.ObjectText = T.TEXT.prompt_object
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = post
		TownTail.prompt = prompt
		-- かごの上の数（その回にみんなが取った分。保存しない）
		local gui = Instance.new("BillboardGui")
		gui.Name = "TailBasketCount"
		gui.Size = UDim2.fromOffset(130, 36)
		gui.StudsOffset = Vector3.new(0, 6, 0) -- 子の頭より上（3.6 では台のそばに立つ子の頭にかさなった・Studio 確認 2026-12-05）
		gui.MaxDistance = 90
		gui.Enabled = false
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundColor3 = Color3.fromRGB(255, 250, 240)
		label.BackgroundTransparency = 0.05
		label.TextColor3 = Color3.fromRGB(30, 40, 70)
		label.Font = Enum.Font.SourceSansBold
		label.TextScaled = true
		label.Text = ""
		label.Parent = gui
		Instance.new("UICorner", label).CornerRadius = UDim.new(0, 10)
		gui.Parent = post
		TownTail.basketLabel = label
	end
	local center = K.w(s.x, 0.1, s.z)
	Workspace:SetAttribute("TailCenter", center)
	return center
end

return TownTail
