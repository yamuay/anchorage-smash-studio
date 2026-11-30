--!nocheck
-- TOWN-001: ReplicatedStorage.Assets.FukuokaTown（福岡の街の見た目・エリアごとの Model）を組み立てる Studio 用スクリプト。
-- 実行場所: Roblox Studio の Edit モード（コマンドバー、または MCP の execute_luau・datamodel_type=Edit）。
-- ゲーム実行時には使わない（Rojo 管理外。結果は rbxl に保存される）。何度実行しても FukuokaTown を作り直す。
--
-- 前提: assets/meshes/town/town_*.fbx（assets/blender/build_fukuoka_town.py が書き出す）を Roblox にアップロード済みで、
--   assetId が assets/manifest.json と一致。色は頂点カラーに焼いてあるので、ここでは Color を白・材質を SmoothPlastic にするだけ。
-- 向き: この Model の中では、x = 街の x・z = -（街の z）。Roblox の位置 = 街の基準点 + (x, y, z)。
-- 置き方: 各 FBX に入れた原点の目印（Origin_Marker_*）が街の原点。目印が (0, 0, 0) に来るように部品を動かしてから目印を消し、
--   Model の基準点（WorldPivot）を原点にする。実行時は FukuokaTown.luau が、街の基準点へ PivotTo で置く（当たりは Luau の部品）。

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ASSET_IDS = {
	Ground = 125280537696106, -- TOWN-017 の直し 2（植えこみの外側の細い石の帯を残し、すき間をなくした・Codex PR #122 P2・2026-12-01。Ground だけ入れかえてよい）。前の版: 74053702641973（TOWN-017 の直し（広場の植えこみと石・砂の帯の重なりを切った・Codex PR #120 P2・2026-12-01・外側にすき間がある））。その前の版: 100503597725076（TOWN-017 段階 1（広場の床を縮尺に合うしき石に・植えこみ・ふちの石と砂・足もとの陰・2026-11-30。Ground だけ入れかえてよい））。その前の版: 96859240864613（TOWN-011（止まっている車とバス 9 台を外した・2026-11-30））。その前の版: 87589817464291（TOWN-009 博多 1（博多の駅前の道も車道と歩道に分けた・2026-11-26））。その前の版: 123861077094017（天神 1）
	Plaza = 98942996862421, -- TOWN-015 v2（こわせる建物を Breakables へ移した・2026-11-30）。前の版: 88486763645471（TOWN-007 段階 4（港のタワーと屋台を Landmarks へ移した・2026-11-25）。前の版: 136705536902536）
	Tenjin = 82420139121549, -- TOWN-015 v2（ビルを Breakables へ移した・2026-11-30）。前の版: 76700541655244（TOWN-009 天神 3（v10・大通りの並木をくり返し部品の木に置きかえ、メッシュからは外した）。v9: 137542156756362（天神 2: 商店街の屋根の下の面を直した・1 階の看板の帯・屋根のある商店街・信号と街灯を頭より上に・2026-11-26）。前の版: 103187583723073（屋根の下の面が見えない版・使わない）・121383375653972（天神 1）・86747947414740）
	Hakata = 112270699494224, -- TOWN-015 v2（建物を Breakables へ移し、高架に止まっていた新幹線を外した・2026-11-30）。前の版: 76870652906367（TOWN-015（こわせる家を Breakables へ移した・2026-11-30）。前の版: 102685984094672（TOWN-011（空港の止まっている飛行機を外した・2026-11-30））。前の版: 89673021788751（TOWN-009 中洲: 川ぞいの屋台 2 台をメッシュから外し、くり返し部品へ・2026-11-26）。v9（博多 3・駅ビルの屋上の庭）: 77685691525386。v8（博多 1・駅前の街灯 15・信号 7）: 80452260097030・前の版: 128946747743024（五重の塔を Landmarks へ移した版））
	OhoriMomochi = 103133807429304, -- TOWN-015 v2（こわせる建物を Breakables へ移した・2026-11-30）。前の版: 138284303287437（TOWN-015（こわせる家を Breakables へ移した・2026-11-30）。前の版: 100219674274552（TOWN-014（前のドームの入口のガラスを外した・2026-11-30））。前の版: 106781113040719（TOWN-007 段階 4・百道のドームを Landmarks へ移した）・121136280386331）
	DazaifuHoman = 104505227185026, -- TOWN-015 v2（こわせる建物を Breakables へ移した・2026-11-30）。前の版: 139622489421848（TOWN-015（こわせる家を Breakables へ移した・2026-11-30）。前の版: 120021699451669（TOWN-009 宝満山（石がきの壁をでこぼこの岩はだに・鳥居から石段への山道・2026-11-29））。前の版: 92405150933286（太宰府: 参道の木 4 本を外し、牛の頭をすりへった色に・2026-11-29）。前の版: 74472389891481（楼門・本殿・回廊を Landmarks へ移した）・91333892376094）
	-- TOWN-006 段階 2: 季節で色が変わる木の葉（Season_Sakura・Season_Maple・Season_Plum の 3 メッシュ・街ぜんたい）。頂点カラーは白に近い色で、
	-- 実行時に WorldClockService が MeshPart.Color（季節の色）をかける。質感の画像は貼らない
	Season = 78443039484876, -- TOWN-009 太宰府（参道の木 4 本の葉を外した・2026-11-29）。前の版: 127082233864118（丸い形を細かく・なめらかに）・100459117519482
	-- TOWN-006 段階 3: 夜の窓の灯りの重ね板（Night_Windows・街ぜんたいで 1 メッシュ・白に近い色）。昼は見せず（Transparency 1）、
	-- 夕方と夜だけ WorldClockService が光って見える色にする。影なし・質感の画像は貼らない
	Night = 113224800442227, -- v5（2026-11-30・TOWN-015 v2: こわせる建物の夜の窓を Breakables の Night_Brk_<id> へ移した）。前の版: 89038829077185＝v4（2026-11-30・TOWN-014: ドームの正面・商業施設のガラスと弓の上のふちが夜に光る板を足した・ガラスの灯りは 1 枚ずつ分けた）。v3: 94895453964574（分ける前・使わない）。v2: 126188634468879（2026-11-26・TOWN-009 天神の 1 階の看板の帯が夜に光る板を足した）。v1: 82272688510269
	-- TOWN-007 段階 4: 目立つ物。Landmark_Plaza（広場の港のタワーと屋台 3 つ・博多の五重の塔）・
	-- Landmark_District（博多駅の正面の 1 階とひさし・百道のドーム・太宰府の楼門と本殿と回廊）・
	-- Landmark_Yamakasa（博多駅の前の飾り山と舁き山。行事を出していないとき FukuokaTown がかくす）の 3 メッシュ。色を画像に焼いてあり、SurfaceAppearance を付ける。
	-- 戻すとき: この表を「前の版」の番号にして、このスクリプトを流し直す（v3 までは Landmark_Plaza の 1 メッシュだけ）
	-- TOWN-015: 街のモンコンで吹っ飛ばせる建物（src/shared/TownSmashLayout.json の 196 けん・Brk_<id>）。
	-- この 196 けんはエリアと Night・Landmarks のメッシュから外してある（Ground と Season のほかの 9 つは、必ず同じ書き出しの版にそろえる・いっしょに戻す）。0 のあいだは読まない
	Breakables = 117038782770684, -- v2・TOWN-015 v2（神社とお寺のほかの建物をぜんぶ 1 けんずつ・頂点カラー・2026-11-30）。前の版: 83915568319114（v1・ふつうの家 34 けん）
	BreakablesBaked = 135296958811897, -- v1・TOWN-015 v2（こわせる建物のうち、色を画像に焼いた目立つ物の部分。Landmarks と同じ画像・2026-11-30）
	Landmarks = 105304073728529, -- v9（2026-11-30・TOWN-015 v2: こわせる目立つ物を BreakablesBaked へ移した。画像は LandmarksV4 のまま）。前の版: 126504833848888＝v8（2026-11-30・TOWN-014: ドームを作り直し、となりの商業施設を足した。画像は LandmarksV4 といっしょに使う）。v7: 77936704639347（商業施設の西のはしと階段の高さを直す前・使わない）。v6: 115227071110390（画像は LandmarksV3・2026-11-25・飾り山と舁き山を Landmark_Yamakasa に分けた＝Codex P2）。v5: 139931224078297（Landmark_District を足した。駅のひさしを高さ 5.6 に）。v4（ひさし 3.2・使わない）: 94816765806650・v3: 126502557772718・v2: 105619166090847・v1: 75233137926149
}

-- TOWN-007 段階 4: 目立つ物の質感の画像（assets/textures/town/LandmarksV4・gen_landmark_textures.py。色・でこぼこ・つや・1024×512）。
-- SurfaceAppearance は頂点カラーを使わないので、頂点カラーで色を付けているほかのエリアには付けない（付けると白くなる）
local BAKED = {
	-- v3（2026-11-25・瓦と寺の壁を足し、色見本を 16px に）。v2: 113336896037748・128142985803459・105409545744645
	-- v1: 121944605808549・82069908910903・75441530199091
	-- v4（2026-11-30・TOWN-014・1024×512。UV の横の割合が変わったので、Landmarks v7 より前のメッシュには使わない）。
	-- v3（Landmarks v4〜v6 用）: 119786764508209・79608973351249・83701862207547
	Landmarks = { "rbxassetid://80126162381558", "rbxassetid://139656413772622", "rbxassetid://92740794798803" },
	BreakablesBaked = { "rbxassetid://80126162381558", "rbxassetid://139656413772622", "rbxassetid://92740794798803" }, -- TOWN-015: Landmarks と同じ画像
}
-- エリアの Model に付ける属性（実行時のコードが見る）。HasYamakasa = 飾り山と舁き山がメッシュに入っている
-- （src/server/TownEvents.luau は、このとき同じ場所にコードの部品を重ねず、当たりと看板だけを作る）
local MODEL_ATTRIBUTES = {
	Landmarks = { HasYamakasa = true },
}

-- TOWN-003: 質感の画像（assets/textures/town/town_atlas.png・assetType Image）。UV を持つ書き出し（v2 以降）のエリアだけに貼る。
-- UV の無い古いエリアに貼ると、色がおかしくなる（絵の左上の 1 点を拾う）ので貼らない
local ATLAS_ID = "rbxassetid://95426242852773" -- v3（TOWN-017・模型の塗装: 墨入れ・角の明るい線・植毛の草・スポンジの木・あたたかい灰色の道・2026-11-30。並びと UV は v2 と同じ）。v2: rbxassetid://88562027510943（黒い格子・鏡のガラス・2026-11-23）。v1: rbxassetid://125968903864743
local TEXTURED = { Ground = true, Plaza = true, Tenjin = true, Hakata = true, OhoriMomochi = true, DazaifuHoman = true, Breakables = true } -- TOWN-007: 広場も UV つきの書き出しになった（貼らないと緑の木が白く見える）

local function build()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		assets = Instance.new("Folder")
		assets.Name = "Assets"
		assets.Parent = ReplicatedStorage
	end
	local old = assets:FindFirstChild("FukuokaTown")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "FukuokaTown"

	local report = {}
	for area, id in pairs(ASSET_IDS) do
		if id == 0 then
			continue -- まだアップロードしていない
		end
		local container = InsertService:LoadAsset(id)
		local source = container:FindFirstChildWhichIsA("Model") or container
		local model = Instance.new("Model")
		model.Name = area
		local marker
		for _, d in ipairs(source:GetDescendants()) do
			if d:IsA("BasePart") and string.find(d.Name, "^Origin_Marker") then
				marker = d
			end
		end
		assert(marker, area .. ": 原点の目印（Origin_Marker）が無い")
		local offset = marker.Position
		local parts, tris = 0, 0
		for _, d in ipairs(source:GetDescendants()) do
			if d:IsA("BasePart") and d ~= marker then
				local p = d:Clone()
				p.Name = string.gsub(p.Name, "%.%d+$", "")
				-- 取り込んだ FBX は、街の座標から見て上下の軸のまわりに 180 度回っている（Studio で確認 2026-11-23）。ここで戻す
				p.CFrame = CFrame.Angles(0, math.pi, 0) * (d.CFrame - offset)
				p.Anchored = true
				p.CanCollide = false -- 見た目専用。当たりは Luau の部品
				p.CanQuery = false
				p.CanTouch = false
				p.Color = Color3.new(1, 1, 1) -- 色は頂点カラー
				p.Material = Enum.Material.SmoothPlastic
				-- TOWN-015: こわせる建物の夜の窓（Night_Brk_<id>）は Night と同じあつかい（画像なし・昼は見せない）
				local night = area == "Night" or string.find(p.Name, "^Night_") ~= nil
				if TEXTURED[area] and not night then
					p.TextureID = ATLAS_ID -- 頂点カラー × 質感の画像（Studio で確認 2026-11-23）
				end
				if BAKED[area] and p:IsA("MeshPart") then
					local sa = Instance.new("SurfaceAppearance")
					sa.ColorMap, sa.NormalMap, sa.RoughnessMap = BAKED[area][1], BAKED[area][2], BAKED[area][3]
					sa.Parent = p
				end
				local glass = string.find(p.Name, "_Glass_") ~= nil
				-- TOWN-007 段階 3: ガラスと夜の窓のほかは、つやの無い材質（Concrete）にする。SmoothPlastic だと、山や屋根にプラスチックのような
				-- 白い照り返しが出る（Studio で確認 2026-11-25）。色（頂点カラー × 質感の画像）は変わらない
				if not glass and not night then
					p.Material = Enum.Material.Concrete
				end
				p.Reflectance = glass and 0.18 or 0
				p.CastShadow = (not glass) and area ~= "Ground" and not night
				if night then
					p.Transparency = 1 -- 昼は見せない（夕方と夜に WorldClockService が見せる）
				end
				pcall(function()
					p.CollisionFidelity = Enum.CollisionFidelity.Box
				end)
				pcall(function()
					-- まとめた大きなメッシュが、遠くでつぶれないように。こわせる建物（1 けんずつの小さなメッシュ・数が多い）はスマホの重さを考えて自動
					local small = area == "Breakables" or area == "BreakablesBaked"
					p.RenderFidelity = small and Enum.RenderFidelity.Automatic or Enum.RenderFidelity.Precise
				end)
				p.Parent = model
				parts += 1
			end
		end
		model.WorldPivot = CFrame.new(0, 0, 0)
		for k, v in pairs(MODEL_ATTRIBUTES[area] or {}) do
			model:SetAttribute(k, v)
		end
		model.Parent = folder
		container:Destroy()
		table.insert(report, string.format("%s parts=%d offset=(%.2f,%.2f,%.2f)", area, parts, offset.X, offset.Y, offset.Z))
	end
	folder.Parent = assets
	table.sort(report)
	return table.concat(report, "\n")
end

return build()
