--!nocheck
-- TOWN-009: ReplicatedStorage.Assets.TownProps（街のくり返し部品の形・種類ごとの Model）を組み立てる Studio 用スクリプト。
-- 実行場所: Roblox Studio の Edit モード（MCP の execute_luau・datamodel_type=Edit）。ゲーム実行時には使わない（Rojo 管理外。結果は rbxl に保存される）。
-- 何度実行しても TownProps を作り直す（全部読みこんでから差しかえる）。
--
-- 前提: assets/meshes/town/town_props.fbx（assets/blender/build_town_props.py が書き出す）を Roblox にアップロード済み。
-- 部品の名前: Prop_<種類>（本体）・Season_Maple_Prop_<種類>（木の葉・白に近い色で、WorldClockService が季節の色をかける）。
-- 向き: 街のメッシュと同じく、取り込んだ FBX は上下の軸のまわりに 180 度回っているので戻す（assets/studio/build_fukuoka_town.luau と同じ）。
-- Model の基準点（WorldPivot）= 部品の足もとのまん中（原点の目印）。実行時は TownProps.luau が、表の場所へ PivotTo で置く。
-- RenderFidelity = Automatic（遠くで自動に粗くなる・スクリプトからは変えられないので、ここで決める）。当たりの形は Box。ぶつかるかどうかは、実行時に TownProps.luau が Config.FUKUOKA_TOWN.PROPS.SOLID で決める。

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ASSET_ID = 123111785066761 -- v8（2026-11-29・TOWN-009 宝満山: 山はだのしげみを足した）。v7: 102710129966954（TOWN-009 太宰府: 参道の店 2 種・梅の木）。v6: 138005848520271（TOWN-009 百道: 曲がったヤシ・夜の海の月の光の帯）。v5: 109489671397442（TOWN-009 大濠: 柳（葉は Season_Willow）・手こぎのボート（長さ 4.5））。v4: 111164533611432（柳の葉がもみじの色で秋に赤くなった・ボートが小さい。使わない）。v3: 135931484102943（TOWN-009 中洲: 屋台 2 種・川ぞいの手すり・夜の川面の灯りのすじ）。v2: 116694381262400（木の葉を頭より上に上げた）。v1: 88634142467144（木 3 種・自販機・自転車・バス停・ガードレール・マンホール）
local ATLAS_ID = "rbxassetid://95426242852773" -- 街の質感の画像 v3（TOWN-017・build_fukuoka_town.luau と同じ番号にそろえる。v2: 88562027510943。頂点カラー × 画像。部品は白い所を指すので、色は頂点カラーのまま）
local KINDS = { "tree_a", "tree_b", "tree_c", "vending", "bicycle", "busstop", "guardrail", "manhole", "yatai_a", "yatai_b", "rail_river", "river_glow", "willow", "boat_row", "palm_b", "moon_band", "shop_a", "shop_b", "plum", "bush" }
-- TOWN-009 中洲: 夜の灯りの部品（Night_*。WorldClockService が夕方と夜だけ光らせる・昼は見えない）のうち、色を変える物（属性 NightColor）。
-- 無い物は、街の窓の灯りと同じ色（Config.WORLD_CLOCK.PHASES の NIGHT_WINDOWS）
local NIGHT_COLORS = {
	-- 色は Studio の夜（20:30）の画面で決めた（2026-11-26）。窓と同じ明るい色だと、屋台のおくの板が白く飛び、川面のすじが黄色くなりすぎた
	["^Night_Lantern_"] = Color3.fromRGB(235, 72, 44), -- 屋台のちょうちん（赤）
	["^Night_Prop_yatai_"] = Color3.fromRGB(120, 62, 28), -- 屋台のおくの灯り（あたたかい色・Neon なので暗めの色でちょうどよい）
	["^Night_Prop_river_glow$"] = Color3.fromRGB(170, 78, 30), -- 川面に映る灯り（だいだい）
	["^Night_Prop_moon_band$"] = Color3.fromRGB(150, 176, 220), -- 百道の夜の海に映る月の光（青白い。中洲のだいだいと見分ける）
}
local NO_SHADOW = { manhole = true, river_glow = true, boat_row = true, moon_band = true }

local function build()
	local container = InsertService:LoadAsset(ASSET_ID)
	local source = container:FindFirstChildWhichIsA("Model") or container
	local marker
	for _, d in ipairs(source:GetDescendants()) do
		if d:IsA("BasePart") and string.find(d.Name, "^Origin_Marker") then
			marker = d
		end
	end
	assert(marker, "原点の目印（Origin_Marker_Props）が無い")
	local offset = marker.Position
	local folder = Instance.new("Folder")
	folder.Name = "TownProps"
	local report = {}
	for _, kind in ipairs(KINDS) do
		local model = Instance.new("Model")
		model.Name = kind
		local n = 0
		for _, d in ipairs(source:GetDescendants()) do
			if d:IsA("BasePart") and d ~= marker then
				local name = string.gsub(d.Name, "%.%d+$", "")
				if name == "Prop_" .. kind or string.match(name, "^Season_%a+_Prop_" .. kind .. "$") or string.match(name, "^Night_%a*_?Prop_" .. kind .. "$") then
					local p = d:Clone()
					p.Name = name
					p.CFrame = CFrame.Angles(0, math.pi, 0) * (d.CFrame - offset)
					p.Anchored = true
					p.CanCollide = false
					p.CanQuery = false
					p.CanTouch = false
					p.Color = Color3.new(1, 1, 1)
					p.Material = Enum.Material.SmoothPlastic
					-- 木の葉（Season_*）には画像を貼らない: 画像があると MeshPart.Color（季節の色）がかからず、白く見えた（Studio で確認 2026-11-26）
					p.TextureID = if string.find(name, "^Season_") then "" else ATLAS_ID
					p.CastShadow = not NO_SHADOW[kind]
					if string.find(name, "^Night_") then
						p.TextureID = ""
						p.CastShadow = false
						p.Transparency = 1 -- 昼は見えない（夕方と夜に WorldClockService が光らせる）
						for pattern, color in pairs(NIGHT_COLORS) do
							if string.find(name, pattern) then
								p:SetAttribute("NightColor", color)
							end
						end
					end
					pcall(function()
						p.CollisionFidelity = Enum.CollisionFidelity.Box
					end)
					pcall(function()
						p.RenderFidelity = Enum.RenderFidelity.Automatic
					end)
					p.Parent = model
					n += 1
				end
			end
		end
		assert(n > 0, kind .. ": 部品が無い")
		model.WorldPivot = CFrame.new(0, 0, 0)
		model.Parent = folder
		table.insert(report, ("%s=%d"):format(kind, n))
	end
	container:Destroy()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local old = assets:FindFirstChild("TownProps")
	if old then
		old:Destroy()
	end
	folder.Parent = assets
	return "TownProps: " .. table.concat(report, " ")
end

return build()
