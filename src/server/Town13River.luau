-- TOWN-032: 1/13 の新しい街の「柳橋の市場」と「中洲の川ぞいの道」（2026-12-02）。資料 docs/proposals/town13_river/README.md。
-- 柳橋の市場: 那珂川の西の岸（天神がわ）・外わく x -71〜-49・z 55〜63.5（TOWN-038: 那珂川といっしょに 40 だけ左へ）（コーディネーターと決めた空き地。道・車の道すじ・こわせる家・くり返し部品と重ならない）。
--   両側に店 8 けんずつ・まん中にはば 4 の通り（歩ける）・低いアーケードの屋根（下 5.6）。当たりは店の列 2 つと屋根の板 1 つ（町家と同じく箱だけ）。
-- 中洲の川ぞいの道: 区画 nakasu（x -90〜-83.5・z 4〜108）の石だたみ・古い形の街灯 6 本・ベンチ 4 つ。見た目だけ（当たりなし・屋台と柳と手すりは Town13Hakata のまま）。
--
-- 呼び方: TOWN-019 の組み立て（Town13.luau）が、Town13Layout.ENABLED = true のときだけ Town13River.build(K, parent) を呼ぶ
--   （Town13.AREAS に "Town13River" を足す）。K = TownKit.new(...)（街の座標）・parent = この区画の Folder。戻り値 = 作った部品の数。
--   ほかの区画の物は探さない・消さない。
-- 見た目のメッシュ（assets/blender/town13_river_kit.py の FBX。TOWN-019 が上げて ReplicatedStorage.Assets.Town13 に、1 つの部品 = 1 つの MeshPart）:
--   t13y_market・Night_t13y_market・t13n_walk・Night_t13n_walk。基準点 = 足もとのまん中・turn 0 = 正面（FBX の -Y）が街の -z。
--   メッシュが無いときは、市場は箱で見た目も作り（今の街と同じやり方）、道は作らない。夜の灯り（Night_*）は WorldClockService が光らせる（光源は足さない）。
-- 名前・ロゴ・写真・看板の字は使わない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Town13River = {}

-- 置く場所（街の座標・studs）。town13_river_kit.py の COLLIDERS・PLACEMENT と同じ数
Town13River.MARKET = { x = -60.0, z = 59.25, turn = 0, x0 = -71.0, x1 = -49.0, z0 = 55.0, z1 = 63.5, alley = 4.0, shopH = 3.6, roofY = 5.6, roofT = 0.3 }
Town13River.WALK = { x = -86.75, z = 56.0, turn = 0 }

local SHOP_WALL = Color3.fromRGB(236, 228, 214)
local ROOF = Color3.fromRGB(150, 156, 162)
local LAMP = Color3.fromRGB(255, 214, 150)

local function countParts(root: Instance): number
	local n = 0
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

-- 見た目のメッシュ（Model か MeshPart。無ければ nil）
local function meshKit(name: string): PVInstance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local kits = assets and assets:FindFirstChild("Town13")
	local m = kits and kits:FindFirstChild(name)
	if m and (m:IsA("Model") or m:IsA("BasePart")) then
		return m :: PVInstance
	end
	return nil
end

-- メッシュを街の座標 (x, z) に置く（Town13Hakata.luau の placeMesh と同じ向き）。見た目だけ（当たり・レイ・タッチなし）
local function placeMesh(K, parent: Instance, kit: PVInstance, name: string, x: number, z: number, turn: number, night: boolean): PVInstance
	local m = kit:Clone()
	m.Name = name
	m:PivotTo(CFrame.new(K.w(x, 0, z)) * CFrame.Angles(0, math.rad(turn), 0))
	local all = m:GetDescendants()
	table.insert(all, m)
	for _, d in ipairs(all) do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			if night then
				d.Name = name -- Night_ で始まる名前（WorldClockService が夕方と夜だけ光らせる）
				d.CastShadow = false
				d.Transparency = 1
				d:SetAttribute("NightColor", LAMP)
			end
		end
	end
	m.Parent = parent
	return m
end

-- 市場の当たり（店の列 2 つ・屋根の板）。メッシュがあれば透明（K.meshMode）、無ければ箱で見た目も作る
local function buildMarket(K, parent: Instance, visual: Instance)
	local M = Town13River.MARKET
	local kit = meshKit("t13y_market")
	local saved = K.meshMode
	if kit then
		placeMesh(K, visual, kit, "Market_Mesh", M.x, M.z, M.turn, false)
		local night = meshKit("Night_t13y_market")
		if night then
			placeMesh(K, visual, night, "Night_MarketLamp", M.x, M.z, M.turn, true)
		end
	end
	K.meshMode = kit ~= nil
	local half = M.alley / 2
	K.box(parent, "Market_RowN", M.x0, M.x1, 0, M.shopH, M.z0 + 0.15, M.z - half, SHOP_WALL)
	K.box(parent, "Market_RowS", M.x0, M.x1, 0, M.shopH, M.z + half, M.z1 - 0.15, SHOP_WALL)
	K.box(parent, "Market_Roof", M.x0 - 0.2, M.x1 + 0.2, M.roofY, M.roofY + M.roofT, M.z0, M.z1, ROOF)
	if not kit then
		-- 箱の見た目（メッシュが上がるまで）: 屋根の柱と通りの床
		for k = 0, 4 do
			local x = M.x0 + (M.x1 - M.x0) * k / 4
			for _, zz in ipairs({ M.z - half - 0.08, M.z + half + 0.08 }) do
				K.box(parent, "Market_Post", x - 0.1, x + 0.1, M.shopH, M.roofY, zz - 0.08, zz + 0.08, ROOF, { collide = false })
			end
		end
		K.box(parent, "Market_Floor", M.x0, M.x1, 0, 0.04, M.z - half, M.z + half, Color3.fromRGB(196, 190, 176), { collide = false })
	end
	K.meshMode = saved
end

-- 中洲の川ぞいの道（見た目だけ）。メッシュが無いときは何も作らない（今のまま）
local function buildWalk(K, visual: Instance)
	local W = Town13River.WALK
	local kit = meshKit("t13n_walk")
	if not kit then
		return
	end
	placeMesh(K, visual, kit, "NakasuWalk_Mesh", W.x, W.z, W.turn, false)
	local night = meshKit("Night_t13n_walk")
	if night then
		placeMesh(K, visual, night, "Night_NakasuLamp", W.x, W.z, W.turn, true)
	end
end

-- TOWN-SMASH-ALL-003（Ryota 2026-12-15「神社仏閣以外のすべての建物は吹っ飛ばせるようにしてください」）:
-- 柳橋の市場（店の列・屋根・メッシュ・夜の灯り）を 1 けんとして吹っ飛ばせるようにする（属性 TownId と Smashable。TownSmashService の ②'' が集める）。
-- 中洲の川ぞいの道は建物ではないので付けない
Town13River.SMASH_ID = "t13market"
local function tagMarket(root: Instance)
	local all = root:GetDescendants()
	table.insert(all, root)
	for _, d in ipairs(all) do
		if d:IsA("BasePart") and (string.find(d.Name, "^Market_") or string.find(d.Name, "^Night_MarketLamp") or d:FindFirstAncestor("Market_Mesh") or d:FindFirstAncestor("Night_MarketLamp")) then
			d:SetAttribute("TownId", Town13River.SMASH_ID)
			d:SetAttribute("Smashable", true)
		end
	end
end

function Town13River.build(K, parent: Folder): number
	-- 見た目は街（FukuokaTown）の直下の Visual に置く（WorldClockService の Night_* はそこだけを探す。Town13Hakata と同じ形）
	local town = parent.Parent or parent
	local townVisual = town:FindFirstChild("Visual") or K.folder(town, "Visual")
	local visual = K.folder(townVisual, "Town13River")
	local hits = K.folder(parent, "Parts")
	buildMarket(K, hits, visual)
	tagMarket(hits)
	tagMarket(visual)
	buildWalk(K, visual)
	parent:SetAttribute("VisualCount", countParts(visual))
	local parts = countParts(parent)
	parent:SetAttribute("PartCount", parts)
	return parts
end

return Town13River
