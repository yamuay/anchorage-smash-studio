--!nocheck
-- TOWN-019: ReplicatedStorage.Assets.Town13（1/13 の街のランドマークと間のビルの見た目）を組み立てる Studio 用スクリプト。
-- 実行場所: Roblox Studio の Edit モード。ゲーム実行時には使わない（Rojo 管理外。結果は rbxl に保存される）。何度流しても Town13 を作り直す。
-- 番号・画像の組・min・max は、house_ のほかは assets/studio/build_real_block.luau と同じ（assets/manifest.json が正しい一覧）。ほかの FBX を足すときは、ここにも足す。
-- 向き: 取りこんだ FBX は上下の軸で 180 度回っているので戻す。Blender の (x, y, z) は、この部品の中で Roblox の (x, z, -y)。
-- 基準点 = Blender の原点（PivotOffset）。実行時は src/server/Town13.luau が PivotTo で置く。
-- **ENABLED = true にする前に、この Studio スクリプトを流して place を保存する**（流さないと、色つきの箱の街になる）。
local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SETS = {
	dazaifu = { color = "rbxassetid://131191717966397", normal = "rbxassetid://76237267956810", roughness = "rbxassetid://96113239982854", metalness = "rbxassetid://94998318777680" },
	dome = { color = "rbxassetid://123328939258697", normal = "rbxassetid://111570219298333", roughness = "rbxassetid://82838319159248", metalness = "rbxassetid://98037602371370" },
	hakata = { color = "rbxassetid://111577978522513", normal = "rbxassetid://86635767728492", roughness = "rbxassetid://113414879640455", metalness = "rbxassetid://104169210404711" },
	lite = { color = "rbxassetid://127969527026403", normal = "rbxassetid://94271109045678", roughness = "rbxassetid://101444965874892", metalness = "rbxassetid://105795080490186" },
	station = { color = "rbxassetid://86965142406715", normal = "rbxassetid://78320982999187", roughness = "rbxassetid://114756669435083", metalness = "rbxassetid://84000153293314" },
	vehicle = { color = "rbxassetid://75099512898420", normal = "rbxassetid://130747841910103", roughness = "rbxassetid://136940478992801", metalness = "rbxassetid://74752617597987" },
	-- HERO-REDBRICK-001: 赤れんがの館だけの画像（れんがは金属の画像なし = 金属ではない）
	herobrick = { color = "rbxassetid://112191209067701", normal = "rbxassetid://73504964276521", roughness = "rbxassetid://77230102805459", metalness = "" },
	herotrim = { color = "rbxassetid://109145275908712", normal = "rbxassetid://104148955024502", roughness = "rbxassetid://82849810364270", metalness = "rbxassetid://119463963082196" },
	tower = { color = "rbxassetid://72919124668209", normal = "rbxassetid://103474747076347", roughness = "rbxassetid://85497035250968", metalness = "rbxassetid://133460882109120" },
}

-- min・max = 部品の基準点から見た外わく（studs・Blender の向き）
local MODULES = {
	-- 運河のまちは作り直した形（TOWN-032・PR #213・assets/blender/town13_river_kit.py）。前の番号 92596860698862 は試作の place 用に manifest に残す
	canal_b = { model = 103227598515897, set = "hakata", min = Vector3.new(-14.286, -0.385, 0), max = Vector3.new(14.286, 59.341, 14.011) },
	ctower_b = { model = 91071110763735, set = "tower", min = Vector3.new(-4.121, -3.022, 0), max = Vector3.new(4.121, 3.022, 26.802) },
	dome_b = { model = 73244259571096, set = "dome", min = Vector3.new(-34.286, -39.478, 0), max = Vector3.new(34.286, 34.286, 23.066) },
	mall_b = { model = 125121436114031, set = "station", min = Vector3.new(-26.648, -6.593, -0.110), max = Vector3.new(22.857, 24.725, 7.198) },
	market_b = { model = 93062379114744, set = "station", min = Vector3.new(-15.522, -4.313, 0), max = Vector3.new(20.495, 13.736, 16.374) },
	museum_b = { model = 93934343025389, set = "station", min = Vector3.new(-16.813, -9.341, 0), max = Vector3.new(16.813, 24.176, 7.967) },
	one_b = { model = 132304844476243, set = "station", min = Vector3.new(-14.176, -0.604, 0), max = Vector3.new(14.176, 19.670, 26.648) },
	pagoda_b = { model = 71983774117832, set = "hakata", min = Vector3.new(-1.456, -1.745, 0), max = Vector3.new(1.456, 1.456, 7.115) },
	porttower_b = { model = 112208752150484, set = "tower", min = Vector3.new(-3.846, -3.626, 0), max = Vector3.new(3.846, 3.571, 27.473) },
	-- 赤れんがの館は作り直した形（TOWN-034・PR #210・t13t_redbrick.fbx）。前の番号 117227481728474（画像の組 station）は試作の place 用に manifest に残す
	-- HERO-REDBRICK-001: 細かい形で作り直した館（壁とかざりの 2 メッシュ・画像は 2 組）。前の番号 76685571041475（画像の組 hakata）は manifest に残す
	redbrick_b = { model = 103610898064889, set = "herobrick", pair = "Trim_redbrick_b", exact = true, mesh = "hero_redbrick_wall", min = Vector3.new(-3.104, -1.868, 0), max = Vector3.new(3.022, 1.786, 4.533) },
	Trim_redbrick_b = { model = 103610898064889, set = "herotrim", exact = true, mesh = "hero_redbrick_trim", min = Vector3.new(-3.187, -2.308, 0), max = Vector3.new(3.16, 1.917, 5.082) },
	seatower_b = { model = 126667322035730, set = "tower", min = Vector3.new(-6.868, -6.044, 0), max = Vector3.new(6.868, 6.044, 64.286) },
	station_b = { model = 96597161862233, set = "station", min = Vector3.new(-33.132, -3.571, 0), max = Vector3.new(33.132, 30.412, 16.484) },
	-- 名所の夜の灯り（Town13.luau の putNight が Night_<kit> を同じ場所に置く）。博多駅と運河のまちは TOWN-032（PR #213）、海のタワーは TOWN-035（PR #212）
	Night_station_b = { model = 111436886255229, plain = true, min = Vector3.new(-32.997, -0.634, 0), max = Vector3.new(32.997, 30.25, 14.78) },
	Night_canal_b = { model = 138378155151381, plain = true, min = Vector3.new(-14.319, 1.066, 0), max = Vector3.new(14.319, 59.374, 7.94) },
	Night_seatower_b = { model = 115192304655352, plain = true, mesh = "Night_t13m_tower", min = Vector3.new(-4.148, -2.585, 2.912), max = Vector3.new(4.148, 4.6, 40.412) },
	-- 百道（TOWN-035・PR #212・assets/blender/town13_momochi_kit.py）。ドームは屋根を扇形の 3 枚にした形（前の dome_b は、新しい形を確かめるまで残す）・ezo はドームのとなりの遊びのビル
	t13m_dome = { model = 129223687516215, set = "dome", min = Vector3.new(-34.286, -39.478, 0), max = Vector3.new(34.286, 34.286, 22.874) },
	t13m_ezo = { model = 126587745891138, set = "tower", min = Vector3.new(-16.139, -7.967, 0), max = Vector3.new(13.359, 6.868, 16.25) },
	-- 海の中道とマリンワールド（見えない壁の外の遠景・当たりなし）。Town13.luau の FAR が置く
	t13m_uminaka = { model = 131565493329437, set = "station", mesh = "t13m_uminaka", min = Vector3.new(-100, -9.407, -2.6), max = Vector3.new(100, 13.394, 4.15) },
	t13m_marine = { model = 131565493329437, set = "tower", mesh = "t13m_marine", min = Vector3.new(-37.341, -4.923, 0), max = Vector3.new(85.892, 14.033, 10.989) },
	-- 柳橋の市場と中洲の川ぞいの道（TOWN-032・PR #213）。Town13River.luau が置く
	t13y_market = { model = 119416461765960, set = "hakata", mesh = "t13y_market", min = Vector3.new(-11.3, -4.25, 0), max = Vector3.new(11.3, 4.25, 6.22) },
	Night_t13y_market = { model = 119416461765960, plain = true, mesh = "Night_t13y_market", min = Vector3.new(-11.31, -1.875, 4.18), max = Vector3.new(11.31, 1.875, 5.76) },
	t13n_walk = { model = 124055644517336, set = "hakata", mesh = "t13n_walk", min = Vector3.new(-3.25, -52, 0), max = Vector3.new(2.85, 52, 5.95) },
	Night_t13n_walk = { model = 124055644517336, plain = true, mesh = "Night_t13n_walk", min = Vector3.new(-2.98, -37.28, 5), max = Vector3.new(-2.42, 51.28, 5.45) },
	-- 作り直した空港ターミナル（TOWN-029・PR #204、日よけの屋根を上げた版は PR #214・assets/blender/town13_airport_kit.py）。キーは terminal_b のまま（前の番号 87182768491457 は試作の place 用・105915997664531 は #204 の版）
	terminal_b = { model = 105106713052925, set = "tower", mesh = "t13_terminal", min = Vector3.new(-21.593, -2.692, 0), max = Vector3.new(21.593, 24.286, 8.791) },
	Night_terminal_b = { model = 105106713052925, plain = true, mesh = "Night_t13_terminal", min = Vector3.new(-21.154, -0.027, 0.22), max = Vector3.new(21.154, 16.511, 7.473) },
	twin_b = { model = 82030773428431, set = "station", min = Vector3.new(-10.879, -0.165, -0.082), max = Vector3.new(10.879, 26.648, 30.440) },
	ukimido_b = { model = 134824566488652, set = "station", min = Vector3.new(-3.741, -12.088, -0.165), max = Vector3.new(3.991, 4.115, 2.308) },
	yagura_b = { model = 112560696908004, set = "station", min = Vector3.new(-6.758, -9.643, 0), max = Vector3.new(6.758, 7.170, 4.720) },
	lite_a = { model = 124661991280015, set = "lite", min = Vector3.new(-2.890, -3.777, 0), max = Vector3.new(2.890, 3.604, 4.245) },
	lite_b = { model = 137302198880062, set = "lite", min = Vector3.new(-3.247, -3.777, 0), max = Vector3.new(3.247, 3.604, 6.113) },
	lite_c = { model = 86554177363750, set = "lite", min = Vector3.new(-2.890, -3.887, 0), max = Vector3.new(2.890, 3.604, 7.981) },
	lite_d = { model = 90092665209901, set = "lite", min = Vector3.new(-3.247, -3.777, 0), max = Vector3.new(3.247, 3.604, 9.849) },
	lite_e = { model = 137973589415651, set = "lite", min = Vector3.new(-5.033, -3.777, 0), max = Vector3.new(5.033, 3.604, 5.179) },
	lite_f = { model = 70541966250218, set = "lite", min = Vector3.new(-3.247, -3.777, 0), max = Vector3.new(3.247, 3.604, 7.047) },
	lite_g = { model = 120068175819623, set = "lite", min = Vector3.new(-3.604, -3.777, 0), max = Vector3.new(3.604, 3.604, 13.585) },
	lite_h = { model = 125173525607315, set = "lite", min = Vector3.new(-4.319, -3.887, 0), max = Vector3.new(4.319, 3.604, 6.113) },
	lite_i = { model = 112447564495338, set = "lite", min = Vector3.new(-5.747, -3.777, 0), max = Vector3.new(5.747, 3.604, 7.981) },
	lite_j = { model = 115384712015105, set = "lite", min = Vector3.new(-3.604, -3.777, 0), max = Vector3.new(3.604, 3.604, 4.245) },
	-- こわせる小さな店と家（assets/blender/real_house_kit.py）
	house_a = { model = 81498672851487, set = "lite", min = Vector3.new(-1.099, -1.621, 0), max = Vector3.new(1.099, 1.429, 3.352) },
	house_b = { model = 123907398713110, set = "lite", min = Vector3.new(-1.456, -1.621, 0), max = Vector3.new(1.456, 1.429, 4.286) },
	house_c = { model = 86568740355617, set = "lite", min = Vector3.new(-1.456, -1.621, 0), max = Vector3.new(1.456, 1.429, 6.154) },
	house_d = { model = 77060139845623, set = "lite", min = Vector3.new(-1.566, -1.319, 0), max = Vector3.new(1.566, 1.209, 3.681) },
	house_e = { model = 138244214501355, set = "lite", min = Vector3.new(-1.209, -1.676, 0), max = Vector3.new(1.209, 1.566, 3.681) },
	-- 博多の町（TOWN-021・assets/blender/town13_hakata_kit.py）。mesh = FBX の中のメッシュの名前（町家は 2 つ入っている）。
	-- plain = 画像を付けない（夜の窓。色と光は WorldClockService が付ける）
	-- 櫛田神社は作り直した形（TOWN-033・PR #205・assets/blender/town13_shrines_kit.py）。キーは t13h_shrine のまま（前の番号 106886302276543 は manifest に残す）
	t13h_shrine = { model = 117042759659773, set = "hakata", mesh = "t13j_kushida", min = Vector3.new(-5.8, -8.33, 0), max = Vector3.new(5.8, 8.1, 5.7) },
	t13h_torii_big = { model = 105293427385730, set = "hakata", mesh = "t13h_torii_big", min = Vector3.new(-7.143, -0.537, 0), max = Vector3.new(7.143, 0.537, 7.978) },
	t13h_torii_gate = { model = 88144899803199, set = "hakata", mesh = "t13h_torii_gate", min = Vector3.new(-4.599, -0.491, 0), max = Vector3.new(4.599, 0.491, 7.282) },
	t13h_arcade = { model = 86431345212875, set = "hakata", mesh = "t13h_arcade", min = Vector3.new(-14.8, -7.56, 0), max = Vector3.new(14.8, 7.56, 7.45) },
	t13h_machiya_a = { model = 105590234839266, set = "hakata", mesh = "t13h_machiya_a", min = Vector3.new(-4.4, -4.8, 0), max = Vector3.new(4.4, 4.45, 5.8) },
	t13h_machiya_b = { model = 80839101782833, set = "hakata", mesh = "t13h_machiya_b", min = Vector3.new(-4.4, -4.8, 0), max = Vector3.new(4.4, 4.45, 6.6) },
	Night_t13h_machiya_a = { model = 105590234839266, plain = true, mesh = "Night_t13h_machiya_a", min = Vector3.new(-3, -3.99, 2.55), max = Vector3.new(3, -3.975, 3.15) },
	Night_t13h_machiya_b = { model = 80839101782833, plain = true, mesh = "Night_t13h_machiya_b", min = Vector3.new(-3, -3.99, 3.35), max = Vector3.new(3, -3.975, 3.95) },
	-- TOWN-028 の新しい部品（石の灯ろう・屋台・飾り山・走る舁き山）。t13h_kakiyama_Paint の色はコードが付ける
	t13h_toro = { model = 86795391844141, set = "hakata", mesh = "t13h_toro", min = Vector3.new(-0.55, -0.55, 0), max = Vector3.new(0.55, 0.55, 2.68) },
	t13h_yatai_a = { model = 107632907377635, set = "hakata", mesh = "t13h_yatai_a", min = Vector3.new(-2.3, -1.658, 0), max = Vector3.new(2.52, 1.15, 4.97) },
	Night_t13h_yatai_a = { model = 107632907377635, plain = true, mesh = "Night_t13h_yatai_a", min = Vector3.new(-1.85, -1.544, 2.05), max = Vector3.new(2.54, 0.54, 3.66) },
	t13h_yatai_b = { model = 133402012437760, set = "hakata", mesh = "t13h_yatai_b", min = Vector3.new(-2.3, -1.658, 0), max = Vector3.new(2.52, 1.15, 4.97) },
	Night_t13h_yatai_b = { model = 133402012437760, plain = true, mesh = "Night_t13h_yatai_b", min = Vector3.new(-1.85, -1.544, 2.05), max = Vector3.new(2.54, 0.54, 3.66) },
	t13h_kazariyama = { model = 102542483002739, set = "hakata", mesh = "t13h_kazariyama", min = Vector3.new(-2.64, -2.68, 0), max = Vector3.new(2.575, 2.68, 14.15) },
	t13h_kakiyama = { model = 79226254474604, set = "hakata", mesh = "t13h_kakiyama", min = Vector3.new(-1.07, -1.9, 1.14), max = Vector3.new(1.07, 1.9, 4.621) },
	-- 博多の寺社（TOWN-033・PR #205）。Town13Shrines.luau が置く。t13j_crown は画像なしの木の葉（色と大きさはコードが付ける）
	t13j_hako_torii = { model = 81356123793688, set = "hakata", mesh = "t13j_hako_torii", min = Vector3.new(-3.75, -0.6, 0), max = Vector3.new(3.75, 0.6, 6.5) },
	t13j_hako_romon = { model = 105218466362375, set = "hakata", mesh = "t13j_hako_romon", min = Vector3.new(-5.5, -3.7, 0), max = Vector3.new(5.5, 3.7, 7.9) },
	t13j_hako_shaden = { model = 132050189562733, set = "hakata", mesh = "t13j_hako_shaden", min = Vector3.new(-5.9, -5.3, 0), max = Vector3.new(5.9, 4.9, 4.75) },
	t13j_sumi_shaden = { model = 94782635956573, set = "hakata", mesh = "t13j_sumi_shaden", min = Vector3.new(-4, -6.5, 0), max = Vector3.new(4, 7.75, 6.127) },
	t13j_sumi_torii = { model = 117113161595745, set = "hakata", mesh = "t13j_sumi_torii", min = Vector3.new(-3.316, -0.42, 0), max = Vector3.new(3.316, 0.42, 5.219) },
	t13j_rakusui = { model = 71697211762865, set = "hakata", mesh = "t13j_rakusui", min = Vector3.new(-7.15, -10.95, -0.165), max = Vector3.new(7.15, 10.55, 3.9) },
	t13j_tocho_hondo = { model = 138847366624264, set = "hakata", mesh = "t13j_tocho_hondo", min = Vector3.new(-7, -7.05, 0), max = Vector3.new(7, 5.6, 8.5) },
	t13j_tocho_sanmon = { model = 92489735199866, set = "hakata", mesh = "t13j_tocho_sanmon", min = Vector3.new(-4.25, -1.85, 0), max = Vector3.new(4.25, 1.85, 5.2) },
	t13j_crown = { model = 95469313732195, bare = true, mesh = "t13j_crown", min = Vector3.new(-0.901, -0.975, -0.8), max = Vector3.new(1, 0.975, 0.8) },
	-- 糸島と宗像の名所（TOWN-037・PR #208、角ばらない形に作り直した v2 は PR #242・assets/blender/town13_coast_kit.py）。v1 の番号は manifest の notes に残す。t13c_shiraito_Water は画像なし（色と透明は Town13Coast が付ける）
	t13c_futami = { model = 129455504243598, set = "dazaifu", mesh = "t13c_futami", min = Vector3.new(-6.31, -19.542, -2.2), max = Vector3.new(6.08, 0.304, 6.95) },
	t13c_keya = { model = 136108582118148, set = "dazaifu", mesh = "t13c_keya", min = Vector3.new(-13.788, -11.513, -2.2), max = Vector3.new(13.788, 20.092, 16.712) },
	t13c_shiraito = { model = 89376829445134, set = "dazaifu", mesh = "t13c_shiraito", min = Vector3.new(-21.148, -18.0, -0.1), max = Vector3.new(10.0, 18.0, 16.0) },
	t13c_shiraito_Water = { model = 138669204730580, bare = true, mesh = "t13c_shiraito_Water", min = Vector3.new(-8.989, -2.1, 0.06), max = Vector3.new(-5.331, 2.566, 10.17) },
	t13c_miyajidake = { model = 78795028638149, set = "dazaifu", mesh = "t13c_miyajidake", min = Vector3.new(-17.0, 2.0, -0.2), max = Vector3.new(17.0, 93.0, 12.4) },
	t13c_munakata = { model = 132837942514779, set = "dazaifu", mesh = "t13c_munakata", min = Vector3.new(-17.164, 0.5, -0.25), max = Vector3.new(16.885, 66.0, 6.5) },
	t13h_kakiyama_Paint = { model = 79226254474604, bare = true, mesh = "t13h_kakiyama_Paint", min = Vector3.new(-0.6, -0.33, 1.55), max = Vector3.new(0.6, 0.43, 1.85) },
	-- 軽い玉（TOWN-028・PR #199・80 三角形）。走る舁き山の頭などとクリスマスの Tree_Bulb が、あれば Ball の Part の代わりに使う。色と大きさはコードが付ける
	t13_ball = { model = 71870668332004, bare = true, mesh = "t13_ball", min = Vector3.new(-0.5, -0.5, -0.5), max = Vector3.new(0.5, 0.5, 0.5) },
	-- 間のビルの夜の窓（TOWN-023・docs/proposals/town13_night）。1 つの FBX に 10 個。lite_* と同じ基準点
	Night_lite_a = { model = 117395710616374, plain = true, mesh = "Night_lite_a", min = Vector3.new(-2.721, -3.601, 0.173), max = Vector3.new(2.721, 3.601, 3.816) },
	Night_lite_b = { model = 117395710616374, plain = true, mesh = "Night_lite_b", min = Vector3.new(-3.079, -3.601, 0.173), max = Vector3.new(3.079, 3.601, 5.684) },
	Night_lite_c = { model = 117395710616374, plain = true, mesh = "Night_lite_c", min = Vector3.new(-2.721, -3.601, 0.173), max = Vector3.new(2.721, 3.601, 7.552) },
	Night_lite_d = { model = 117395710616374, plain = true, mesh = "Night_lite_d", min = Vector3.new(-3.079, -3.601, 0.173), max = Vector3.new(3.079, 3.601, 9.42) },
	Night_lite_e = { model = 117395710616374, plain = true, mesh = "Night_lite_e", min = Vector3.new(-4.864, -3.601, 0.173), max = Vector3.new(4.864, 3.601, 4.75) },
	Night_lite_f = { model = 117395710616374, plain = true, mesh = "Night_lite_f", min = Vector3.new(-3.079, -3.601, 0.173), max = Vector3.new(3.079, 3.601, 6.618) },
	Night_lite_g = { model = 117395710616374, plain = true, mesh = "Night_lite_g", min = Vector3.new(-3.436, -3.601, 0.173), max = Vector3.new(3.436, 3.601, 13.157) },
	Night_lite_h = { model = 117395710616374, plain = true, mesh = "Night_lite_h", min = Vector3.new(-4.15, -3.601, 0.173), max = Vector3.new(4.15, 3.601, 5.684) },
	Night_lite_i = { model = 117395710616374, plain = true, mesh = "Night_lite_i", min = Vector3.new(-5.579, -3.601, 0.173), max = Vector3.new(5.579, 3.601, 7.552) },
	Night_lite_j = { model = 117395710616374, plain = true, mesh = "Night_lite_j", min = Vector3.new(-3, -3.601, 0.173), max = Vector3.new(3.436, 3.601, 3.816) },
	-- 電車・新幹線（TOWN-024・assets/blender/town13_train_kit.py）。src/client/TownTraffic.luau の addMesh が使う。
	-- bare = 画像を付けず、見えたままにする（_Window は乗り物の窓、_Paint は色を付ける所。どちらもクライアントが色を付ける）
	veh_jr_head = { model = 117738749346122, set = "vehicle", min = Vector3.new(-1.225, -4.04, 0.027), max = Vector3.new(1.225, 4.1, 2.48) },
	veh_jr_head_Window = { model = 83060567049991, bare = true, min = Vector3.new(-1.24, -3.45, 1.36), max = Vector3.new(1.24, 3.75, 1.88) },
	veh_jr_mid = { model = 85599274010420, set = "vehicle", min = Vector3.new(-1.225, -4.1, 0.027), max = Vector3.new(1.225, 4.1, 2.5) },
	veh_jr_mid_Window = { model = 77158133200077, bare = true, min = Vector3.new(-1.24, -3.75, 1.36), max = Vector3.new(1.24, 3.75, 1.88) },
	veh_nishitetsu_head = { model = 124747546054068, set = "vehicle", min = Vector3.new(-1.225, -4.04, 0.027), max = Vector3.new(1.225, 4.1, 2.48) },
	veh_nishitetsu_head_Window = { model = 75498697984481, bare = true, min = Vector3.new(-1.24, -3.45, 1.36), max = Vector3.new(1.24, 3.75, 1.88) },
	veh_nishitetsu_mid = { model = 78912119321366, set = "vehicle", min = Vector3.new(-1.225, -4.1, 0.027), max = Vector3.new(1.225, 4.1, 2.5) },
	veh_nishitetsu_mid_Window = { model = 72946924766382, bare = true, min = Vector3.new(-1.24, -3.75, 1.36), max = Vector3.new(1.24, 3.75, 1.88) },
	veh_omuta_head = { model = 92133250240170, set = "vehicle", min = Vector3.new(-1.225, -4.04, 0.027), max = Vector3.new(1.225, 4.1, 2.48) },
	veh_omuta_head_Window = { model = 80893763718218, bare = true, min = Vector3.new(-1.24, -3.45, 1.36), max = Vector3.new(1.24, 3.75, 1.88) },
	veh_omuta_mid = { model = 90832896869245, set = "vehicle", min = Vector3.new(-1.225, -4.1, 0.027), max = Vector3.new(1.225, 4.1, 2.5) },
	veh_omuta_mid_Window = { model = 134615304888702, bare = true, min = Vector3.new(-1.24, -3.75, 1.36), max = Vector3.new(1.24, 3.75, 1.88) },
	veh_shinkansen_head = { model = 109567019685076, set = "vehicle", min = Vector3.new(-1.225, -5, 0.06), max = Vector3.new(1.225, 5.1, 2.42) },
	veh_shinkansen_head_Window = { model = 128301120697822, bare = true, min = Vector3.new(-1.24, -1.005, 1.3), max = Vector3.new(1.24, 4.405, 1.7) },
	veh_shinkansen_mid = { model = 135052188246842, set = "vehicle", min = Vector3.new(-1.225, -5.1, 0.06), max = Vector3.new(1.225, 5.1, 2.5) },
	veh_shinkansen_mid_Window = { model = 73340628793227, bare = true, min = Vector3.new(-1.24, -4.405, 1.3), max = Vector3.new(1.24, 4.405, 1.7) },
	-- 車・バス・飛行機（TOWN-025・assets/blender/town13_vehicle_kit.py）。1 つの FBX に 2〜3 個。_Paint の色はクライアントが付ける
	veh_car_a = { model = 115073670484938, set = "vehicle", mesh = "veh_car_a", min = Vector3.new(-0.73, -1.305, 0), max = Vector3.new(0.73, 1.3, 0.8) },
	veh_car_a_Paint = { model = 115073670484938, bare = true, mesh = "veh_car_a_Paint", min = Vector3.new(-0.67, -1.26, 0.16), max = Vector3.new(0.67, 1.26, 1.205) },
	veh_car_a_Window = { model = 115073670484938, bare = true, mesh = "veh_car_a_Window", min = Vector3.new(-0.6, -0.601, 0.65), max = Vector3.new(0.6, 1.202, 1.17) },
	veh_car_b = { model = 74556660930886, set = "vehicle", mesh = "veh_car_b", min = Vector3.new(-0.73, -1.305, 0), max = Vector3.new(0.73, 1.3, 0.74) },
	veh_car_b_Paint = { model = 74556660930886, bare = true, mesh = "veh_car_b_Paint", min = Vector3.new(-0.67, -1.26, 0.16), max = Vector3.new(0.67, 1.26, 1.095) },
	veh_car_b_Window = { model = 74556660930886, bare = true, mesh = "veh_car_b_Window", min = Vector3.new(-0.6, -0.465, 0.59), max = Vector3.new(0.6, 0.814, 1.06) },
	veh_car_c = { model = 74065993838588, set = "vehicle", mesh = "veh_car_c", min = Vector3.new(-0.73, -1.305, 0), max = Vector3.new(0.73, 1.3, 0.84) },
	veh_car_c_Paint = { model = 74065993838588, bare = true, mesh = "veh_car_c_Paint", min = Vector3.new(-0.672, -1.26, 0.16), max = Vector3.new(0.672, 1.289, 1.445) },
	veh_car_c_Window = { model = 74065993838588, bare = true, mesh = "veh_car_c_Window", min = Vector3.new(-0.63, -0.969, 0.69), max = Vector3.new(0.63, 1.231, 1.41) },
	veh_bus = { model = 86825176162293, set = "vehicle", mesh = "veh_bus", min = Vector3.new(-0.895, -2.205, -0), max = Vector3.new(0.895, 2.19, 2.18) },
	veh_bus_Window = { model = 86825176162293, bare = true, mesh = "veh_bus_Window", min = Vector3.new(-0.862, -2.155, 0.74), max = Vector3.new(0.862, 2.142, 1.78) },
	veh_plane = { model = 126162952897164, set = "vehicle", mesh = "veh_plane", min = Vector3.new(-9.071, -10, -1.7), max = Vector3.new(9.071, 10, 1.209) },
	veh_plane_Paint = { model = 126162952897164, bare = true, mesh = "veh_plane_Paint", min = Vector3.new(-0.14, 6, 0.9), max = Vector3.new(0.14, 9.95, 4.6) },
	veh_plane_Window = { model = 126162952897164, bare = true, mesh = "veh_plane_Window", min = Vector3.new(-1.025, -9.02, 0.269), max = Vector3.new(1.025, 5.6, 0.98) },
	-- 百道の浜（TOWN-027・assets/blender/town13_beach_kit.py）。Town13Play.BEACH_MESHES が使う（t13b_torii と t13b_stand は、まだ使っていない）
	t13b_seahouse = { model = 78542015299998, set = "station", min = Vector3.new(-3.8, -2.4, 0.45), max = Vector3.new(3.8, 3.36, 6.7) },
	t13b_deck = { model = 102234072625461, set = "station", min = Vector3.new(-8.049, -5.849, -2.2), max = Vector3.new(8.049, 5.8, 1.42) },
	t13b_boardwalk = { model = 136012830330500, set = "station", min = Vector3.new(-52, -1.3, -0.1), max = Vector3.new(52, 1.3, 0.12) },
	t13b_lounger = { model = 114792618046507, set = "station", min = Vector3.new(-0.75, -1.299, 0.07), max = Vector3.new(2.25, 1.299, 2.85) },
	t13b_palm_55 = { model = 107760139220027, set = "station", min = Vector3.new(-2.4, -2.198, -0.05), max = Vector3.new(3, 2.478, 6.3) },
	t13b_palm_61 = { model = 120603889339816, set = "station", min = Vector3.new(-2.4, -2.198, -0.05), max = Vector3.new(3, 2.478, 6.9) },
	t13b_palm_67 = { model = 118822096741618, set = "station", min = Vector3.new(-2.4, -2.198, -0.05), max = Vector3.new(3, 2.478, 7.5) },
	t13b_torii = { model = 97781451283759, set = "station", min = Vector3.new(-0.438, -3.55, 0), max = Vector3.new(0.438, 3.55, 6.86) },
	t13b_stand = { model = 129312650266396, set = "station", min = Vector3.new(-1.8, -1.712, 0), max = Vector3.new(1.8, 1.712, 0.26) },
	-- TOWN-LM100 段階 1: 名所 60 部品（tenjin 組 31・port 組 29・2026-12-09 アップロード・審査 Approved）。Town13LM100.luau が置く。
	-- 基準点 = 底のまん中（例外: lm_cruise_b は水面のまん中・lm_deaibashi は岸の高さ）。外わくは assets/meshes/lm100/lm100_tenjin_kit.json と port/lm100_port_kit.json
	lm_asiaart = { model = 135965028515201, set = "station", mesh = "lm_asiaart", min = Vector3.new(-10.714, -10.989, 0), max = Vector3.new(9.973, 7.775, 17.445) },
	lm_bayside_a = { model = 76752380053687, set = "hakata", mesh = "lm_bayside_a", min = Vector3.new(-12.637, -10.44, -0.33), max = Vector3.new(12.637, 12.626, 4.725) },
	lm_bayside_b = { model = 128235588222794, set = "station", mesh = "lm_bayside_b", min = Vector3.new(-11.538, -7.972, -0.11), max = Vector3.new(11.538, 13.736, 4.396) },
	lm_botanical = { model = 103379328813207, set = "station", mesh = "lm_botanical", min = Vector3.new(-6, -3, 0), max = Vector3.new(6, 2.8, 5.05) },
	lm_botanical_g = { model = 120707547897297, set = "station", mesh = "lm_botanical_g", min = Vector3.new(-9.171, -9, 0), max = Vector3.new(9.3, 5.267, 3.755) },
	lm_cityhall = { model = 78156502209150, set = "station", mesh = "lm_cityhall", min = Vector3.new(-8.7, -9.052, 0), max = Vector3.new(8.7, 10.7, 17.2) },
	lm_cityhall_g = { model = 117162370708024, set = "station", mesh = "lm_cityhall_g", min = Vector3.new(-9.081, -14.17, 0), max = Vector3.new(9.2, -1.9, 3.51) },
	lm_cruise_a = { model = 127431075971334, set = "hakata", mesh = "lm_cruise_a", min = Vector3.new(-16.209, -5.495, -0.165), max = Vector3.new(16.209, 9.89, 4.258) },
	lm_cruise_b = { model = 85857276416220, set = "station", mesh = "lm_cruise_b", min = Vector3.new(-39.835, -5.055, -0.824), max = Vector3.new(39.835, 5.055, 16.484) },
	lm_deaibashi = { model = 109740827696345, set = "hakata", mesh = "lm_deaibashi", min = Vector3.new(-7.418, -0.989, -0.824), max = Vector3.new(7.418, 0.989, 1.387) },
	lm_gokoku = { model = 105331368872487, set = "hakata", mesh = "lm_gokoku", min = Vector3.new(-5.76, -2.495, 0), max = Vector3.new(5.76, 14.92, 6.993) },
	lm_gokoku_g = { model = 81134803856455, set = "station", mesh = "lm_gokoku_g", min = Vector3.new(-9.942, -15, 0), max = Vector3.new(10.1, 15, 4.87) },
	lm_heiwadai = { model = 125159946952832, set = "station", mesh = "lm_heiwadai", min = Vector3.new(-20, -9, 0), max = Vector3.new(20, 14.4, 5.25) },
	lm_heiwadai_g = { model = 72356321985046, set = "station", mesh = "lm_heiwadai_g", min = Vector3.new(-22.761, -12.865, 0), max = Vector3.new(22.9, 7.365, 4) },
	lm_higashikoen_a = { model = 121546848049318, set = "hakata", mesh = "lm_higashikoen_a", min = Vector3.new(-12.363, -9.615, 0.027), max = Vector3.new(12.363, 4.945, 6.727) },
	lm_higashikoen_b = { model = 124073353428179, set = "station", mesh = "lm_higashikoen_b", min = Vector3.new(-12.363, -9.615, 0), max = Vector3.new(12.363, 9.615, 2.522) },
	lm_itazuke_a = { model = 92318039622349, set = "hakata", mesh = "lm_itazuke_a", min = Vector3.new(-14.808, -20.604, -0.165), max = Vector3.new(14.808, 16.209, 1.813) },
	lm_itazuke_b = { model = 121075915601713, set = "station", mesh = "lm_itazuke_b", min = Vector3.new(-16.071, -21.154, 0), max = Vector3.new(16.071, 16.758, 1.099) },
	lm_jotenji_a = { model = 87939361177798, set = "hakata", mesh = "lm_jotenji_a", min = Vector3.new(-7.871, -9.643, -0.144), max = Vector3.new(7.871, 8.97, 4.011) },
	lm_jotenji_b = { model = 79504740667674, set = "station", mesh = "lm_jotenji_b", min = Vector3.new(-7.527, -9.258, -0.006), max = Vector3.new(7.527, 8.626, 2.396) },
	lm_kawabata = { model = 101395035867122, set = "hakata", mesh = "lm_kawabata", min = Vector3.new(-3.846, -11.029, 0), max = Vector3.new(3.846, 8.839, 3.836) },
	lm_kego = { model = 90735264338985, set = "hakata", mesh = "lm_kego", min = Vector3.new(-3.968, -7.738, 0), max = Vector3.new(3.968, 5.456, 4.818) },
	lm_kego_g = { model = 86098219075924, set = "station", mesh = "lm_kego_g", min = Vector3.new(-6.461, -8.6, 0), max = Vector3.new(6.7, 7.165, 4.19) },
	lm_kihinkan = { model = 125454670265303, set = "station", mesh = "lm_kihinkan", min = Vector3.new(-4.65, -3.05, 0), max = Vector3.new(4.65, 2.15, 4.4) },
	lm_kihinkan_g = { model = 99554761971957, set = "station", mesh = "lm_kihinkan_g", min = Vector3.new(-13, -12, 0), max = Vector3.new(13, 8, 4) },
	lm_kokusai = { model = 79786473957883, set = "hakata", mesh = "lm_kokusai", min = Vector3.new(-16.098, -15.934, 0), max = Vector3.new(16.098, 11.538, 7.143) },
	lm_korokan = { model = 85603207292027, set = "hakata", mesh = "lm_korokan", min = Vector3.new(-6.1, -7.9, 0), max = Vector3.new(6.1, 7.05, 3.8) },
	lm_korokan_g = { model = 94859206445833, set = "station", mesh = "lm_korokan_g", min = Vector3.new(-8.571, -9.467, 0), max = Vector3.new(8.5, 9.267, 3.755) },
	lm_machiya_a = { model = 77280942155768, set = "hakata", mesh = "lm_machiya_a", min = Vector3.new(-3.297, -3.022, 0), max = Vector3.new(3.846, 2.212, 2.486) },
	lm_machiya_b = { model = 83881976647165, set = "station", mesh = "lm_machiya_b", min = Vector3.new(-2.94, -1.731, 0), max = Vector3.new(3.489, 0.929, 1.681) },
	lm_marinemesse = { model = 109943256073541, set = "hakata", mesh = "lm_marinemesse", min = Vector3.new(-18.681, -18.132, 0), max = Vector3.new(18.681, 14.664, 8.434) },
	lm_minamikoen = { model = 95916773050391, set = "station", mesh = "lm_minamikoen", min = Vector3.new(-12.261, -12, 0), max = Vector3.new(12.9, 10.365, 8.4) },
	lm_minamikoen_g = { model = 117144694808682, set = "station", mesh = "lm_minamikoen_g", min = Vector3.new(-7.671, -6.267, 1.8), max = Vector3.new(7.7, 6.267, 6.9) },
	lm_nagahamayatai = { model = 96753995994810, set = "hakata", mesh = "lm_nagahamayatai", min = Vector3.new(-7.1, -1.658, 0), max = Vector3.new(7.32, 1.15, 4.97) },
	lm_nishikoen = { model = 73257483165128, set = "station", mesh = "lm_nishikoen", min = Vector3.new(-13, -11, 0), max = Vector3.new(13, 10, 7.04) },
	lm_nishikoen_g = { model = 97431936450577, set = "station", mesh = "lm_nishikoen_g", min = Vector3.new(-12.171, -8.267, 0), max = Vector3.new(12.3, 8.267, 7.7) },
	lm_nishikoen_s = { model = 83642048933407, set = "hakata", mesh = "lm_nishikoen_s", min = Vector3.new(-2.048, 0.734, 6.2), max = Vector3.new(2.048, 6.216, 8.687) },
	lm_science = { model = 133927376249575, set = "station", mesh = "lm_science", min = Vector3.new(-7.05, -6.6, 0), max = Vector3.new(7.05, 5.6, 8.95) },
	lm_sennenmon_a = { model = 87714058181849, set = "hakata", mesh = "lm_sennenmon_a", min = Vector3.new(-3.407, -2.473, 0), max = Vector3.new(3.407, 2.473, 2.321) },
	lm_sennenmon_b = { model = 104995078202619, set = "station", mesh = "lm_sennenmon_b", min = Vector3.new(-0.907, -0.673, 0), max = Vector3.new(0.907, 0.673, 1.442) },
	lm_shipgarden = { model = 133113322704359, set = "station", mesh = "lm_shipgarden", min = Vector3.new(-8.5, -4.75, 0), max = Vector3.new(7, 2.75, 3.04) },
	lm_shipgarden_g = { model = 134293259464589, set = "station", mesh = "lm_shipgarden_g", min = Vector3.new(-10, -6.072, 0), max = Vector3.new(10.3, 6.072, 3.455) },
	lm_shofukuji_a = { model = 87079250284207, set = "hakata", mesh = "lm_shofukuji_a", min = Vector3.new(-8.97, -13.187, 0), max = Vector3.new(8.97, 12.541, 4.286) },
	lm_shofukuji_b = { model = 111106186645440, set = "station", mesh = "lm_shofukuji_b", min = Vector3.new(-8.626, -12.198, -0.007), max = Vector3.new(8.626, 12.198, 3.022) },
	lm_sofukuji_a = { model = 101858486641579, set = "hakata", mesh = "lm_sofukuji_a", min = Vector3.new(-8.42, -11.813, 0), max = Vector3.new(8.42, 11.168, 4.011) },
	lm_sofukuji_b = { model = 108461634446494, set = "station", mesh = "lm_sofukuji_b", min = Vector3.new(-8.077, -10.824, -0.006), max = Vector3.new(8.077, 10.824, 2.275) },
	lm_stadium_a = { model = 110894888934157, set = "hakata", mesh = "lm_stadium_a", min = Vector3.new(-21.978, -18.681, 0), max = Vector3.new(21.978, 18.132, 12.363) },
	lm_stadium_b = { model = 123774469228144, set = "station", mesh = "lm_stadium_b", min = Vector3.new(-21.429, -18.132, 0), max = Vector3.new(21.429, 17.582, 5.495) },
	lm_stepgreen = { model = 123750227837674, set = "station", mesh = "lm_stepgreen", min = Vector3.new(-9.1, -12.05, 0), max = Vector3.new(9.35, 7.05, 16.9) },
	lm_suikyo = { model = 98229789457645, set = "hakata", mesh = "lm_suikyo", min = Vector3.new(-2.688, -4.82, 0), max = Vector3.new(2.688, 3.696, 3.264) },
	lm_suikyo_g = { model = 116592884786059, set = "station", mesh = "lm_suikyo_g", min = Vector3.new(-3.301, -5.4, 0), max = Vector3.new(3.4, 4.175, 3.21) },
	lm_sunpalace = { model = 107001890401611, set = "hakata", mesh = "lm_sunpalace", min = Vector3.new(-12.088, -12.637, 0), max = Vector3.new(12.088, 10.165, 12.912) },
	lm_tojinmachi = { model = 101813801778711, set = "hakata", mesh = "lm_tojinmachi", min = Vector3.new(-14.8, -7.56, 0), max = Vector3.new(14.8, 7.56, 7.45) },
	lm_toka_a = { model = 95663080494268, set = "hakata", mesh = "lm_toka_a", min = Vector3.new(-5.495, -7.692, 0), max = Vector3.new(5.495, 7.692, 2.912) },
	lm_toka_b = { model = 114424635099558, set = "station", mesh = "lm_toka_b", min = Vector3.new(-4.835, -5.989, 0), max = Vector3.new(4.835, 6.063, 2.522) },
	lm_torikai = { model = 137112723165760, set = "hakata", mesh = "lm_torikai", min = Vector3.new(-3.52, -6.426, 0), max = Vector3.new(3.52, 4.84, 4.274) },
	lm_torikai_g = { model = 115612451381096, set = "station", mesh = "lm_torikai_g", min = Vector3.new(-5.481, -7, 0), max = Vector3.new(5.6, 5.77, 3.7) },
	lm_yoshizuka = { model = 118821550485420, set = "hakata", mesh = "lm_yoshizuka", min = Vector3.new(-3.297, -6.291, 0), max = Vector3.new(3.297, 6.044, 2.308) },
	lm_zoo = { model = 121096164642272, set = "hakata", mesh = "lm_zoo", min = Vector3.new(-13.06, -11.2, 0), max = Vector3.new(13.06, 9.8, 4.4) },
	lm_zoo_g = { model = 119465510412609, set = "station", mesh = "lm_zoo_g", min = Vector3.new(-14.351, -12, 0), max = Vector3.new(14.5, 11.962, 4.245) },
	-- TOWN-LM100 段階 1b: 名所 58 部品（east 組 24・west 組 34・2026-12-10 アップロード・審査 Approved）。外わくは east/lm100_east_kit.json と lm100_west_kit.json。
	-- west 組の海べ（島・浜・港・桟橋）は高さ 0 = 海の面。color = 画像なしの色（west の plain の 4 部品・季節の花と葉）
	lm_marineworld_a = { model = 93857895485152, set = "station", mesh = "lm_marineworld_a", min = Vector3.new(-20.6, -11.2, 0), max = Vector3.new(16.25, 9.6, 6.6) },
	lm_marineworld_b = { model = 131310319621654, set = "hakata", mesh = "lm_marineworld_b", min = Vector3.new(-27, -18, -0.1), max = Vector3.new(27, 18, 3.55) },
	lm_marineworld_c = { model = 73046506014281, set = "dazaifu", mesh = "lm_marineworld_c", min = Vector3.new(-25.762, -17.923, -0.05), max = Vector3.new(25.766, 16.741, 4.543) },
	lm_uminakapark_a = { model = 70762628364647, set = "dazaifu", mesh = "lm_uminakapark_a", min = Vector3.new(-32, -26, -0.3), max = Vector3.new(32, 26.37, 4.51) },
	lm_uminakapark_b = { model = 121872764725899, set = "hakata", mesh = "lm_uminakapark_b", min = Vector3.new(7.8, -17.2, -0.1), max = Vector3.new(24.79, 14.2, 16.616) },
	lm_kinin = { model = 84436025378023, set = "dazaifu", mesh = "lm_kinin", min = Vector3.new(-12, -10, -0.1), max = Vector3.new(12, 9.421, 6.4) },
	lm_shikaumi = { model = 106499929195891, set = "dazaifu", mesh = "lm_shikaumi", min = Vector3.new(-17, -21, -0.1), max = Vector3.new(17, 20, 10.6) },
	lm_shiomi = { model = 109706363613460, set = "dazaifu", mesh = "lm_shiomi", min = Vector3.new(-19.16, -18.979, -0.3), max = Vector3.new(19.845, 18.877, 18.3) },
	lm_ganosu_a = { model = 122541312474915, set = "dazaifu", mesh = "lm_ganosu_a", min = Vector3.new(-32, -24, -0.1), max = Vector3.new(32, 24.408, 4.796) },
	lm_ganosu_b = { model = 119514381907979, set = "hakata", mesh = "lm_ganosu_b", min = Vector3.new(-30.5, -25.5, 0), max = Vector3.new(28.525, 22, 10.2) },
	lm_wajiro_a = { model = 121916791513935, set = "dazaifu", mesh = "lm_wajiro_a", min = Vector3.new(-28, -22, -0.2), max = Vector3.new(28, 22, 3.9) },
	lm_wajiro_b = { model = 102411145437978, set = "hakata", mesh = "lm_wajiro_b", min = Vector3.new(-12.986, -22, 0.02), max = Vector3.new(18.508, 12, 0.18) },
	lm_islandpark_a = { model = 75025617125032, set = "dazaifu", mesh = "lm_islandpark_a", min = Vector3.new(-30, -25, -0.14), max = Vector3.new(30, 25, 9.3) },
	lm_islandpark_b = { model = 126865324208565, set = "hakata", mesh = "lm_islandpark_b", min = Vector3.new(-17.622, -19.911, -0.05), max = Vector3.new(27.591, 20.604, 5.118) },
	lm_islandpark_c = { model = 120779706083638, set = "station", mesh = "lm_islandpark_c", min = Vector3.new(-24, 6, 0), max = Vector3.new(-6, 16, 4.74) },
	lm_minato100_a = { model = 130331588896177, set = "dazaifu", mesh = "lm_minato100_a", min = Vector3.new(-32, -20, -0.3), max = Vector3.new(6, 18, 6.9) },
	lm_minato100_b = { model = 96441595763831, set = "hakata", mesh = "lm_minato100_b", min = Vector3.new(-32.03, -20, -0.1), max = Vector3.new(32.03, 30, 19.049) },
	lm_kashiigu = { model = 83236399734984, set = "dazaifu", mesh = "lm_kashiigu", min = Vector3.new(-20, -25, -0.1), max = Vector3.new(20, 25, 11) },
	lm_najima = { model = 83676826123170, set = "dazaifu", mesh = "lm_najima", min = Vector3.new(-15.5, -15.5, -0.3), max = Vector3.new(13.464, 16.53, 8.238) },
	lm_najimabashi_a = { model = 122037989012524, set = "dazaifu", mesh = "lm_najimabashi_a", min = Vector3.new(-31, -8, 0), max = Vector3.new(31, 8, 3.7) },
	lm_najimabashi_b = { model = 82042215195519, set = "hakata", mesh = "lm_najimabashi_b", min = Vector3.new(-28.5, -8, -0.2), max = Vector3.new(28.5, 8, 6.11) },
	lm_kaizuka_a = { model = 114486153890387, set = "dazaifu", mesh = "lm_kaizuka_a", min = Vector3.new(-20.417, -9, -0.1), max = Vector3.new(20.476, 9, 3.86) },
	lm_kaizuka_b = { model = 92784419002847, set = "hakata", mesh = "lm_kaizuka_b", min = Vector3.new(-18, -3, 0), max = Vector3.new(19, 3, 4.45) },
	lm_tachibana = { model = 140682993269507, set = "dazaifu", mesh = "lm_tachibana", min = Vector3.new(-30.248, -30.48, -0.4), max = Vector3.new(32.256, 29.972, 19.687) },
	lm_aburayama = { model = 110197153489666, set = "dazaifu", mesh = "lm_aburayama", min = Vector3.new(-44, -42, -0.5), max = Vector3.new(44, 42, 28.837) },
	lm_atago = { model = 78859774391203, set = "dazaifu", mesh = "lm_atago", min = Vector3.new(-21, -20, -0.5), max = Vector3.new(21, 20, 12.5) },
	lm_bokujo = { model = 84492975575591, set = "dazaifu", mesh = "lm_bokujo", min = Vector3.new(-23, -18, -0.5), max = Vector3.new(23, 18, 8.55) },
	lm_genkaijima = { model = 117544057268222, set = "dazaifu", mesh = "lm_genkaijima", min = Vector3.new(-26.4, -24.885, -2.5), max = Vector3.new(26.4, 24.885, 16.184) },
	lm_genko = { model = 84229621134167, set = "dazaifu", mesh = "lm_genko", min = Vector3.new(-14, -7, -0.4), max = Vector3.new(14, 7, 3.225) },
	lm_hanahata_a = { model = 81535535195054, set = "dazaifu", mesh = "lm_hanahata_a", min = Vector3.new(-20, -16, -0.5), max = Vector3.new(20, 16, 4.726) },
	lm_hanahata_b = { model = 112857916942658, color = Color3.fromRGB(236, 120, 170), mesh = "lm_hanahata_b", min = Vector3.new(-16.9, 3.2, 1.064), max = Vector3.new(7.9, 12.7, 2.641) },
	lm_hibaru_a = { model = 96201113815202, set = "dazaifu", mesh = "lm_hibaru_a", min = Vector3.new(-20, -14, -1), max = Vector3.new(20, 14, 3.096) },
	lm_hibaru_b = { model = 138653001785630, set = "hakata", mesh = "lm_hibaru_b", min = Vector3.new(-11.703, -5.462, -0.9), max = Vector3.new(16.297, 11.077, -0.25) },
	lm_hibaru_c = { model = 84208947417242, color = Color3.fromRGB(250, 190, 205), mesh = "lm_hibaru_c", min = Vector3.new(-17.298, -14.558, 0.935), max = Vector3.new(17.016, 13.419, 3.125) },
	lm_ikinomatsubara = { model = 71235373942758, set = "dazaifu", mesh = "lm_ikinomatsubara", min = Vector3.new(-31, -10, -2), max = Vector3.new(31, 10, 5.009) },
	lm_imazu_a = { model = 132074532074243, set = "dazaifu", mesh = "lm_imazu_a", min = Vector3.new(-24, -18, -1.6), max = Vector3.new(24, 18, 2.7) },
	lm_imazu_b = { model = 105009217458736, set = "hakata", mesh = "lm_imazu_b", min = Vector3.new(-24, -18, -1.3), max = Vector3.new(24, 2.936, 0.12) },
	lm_kyudai = { model = 95043954904409, set = "station", mesh = "lm_kyudai", min = Vector3.new(-31, -26, -0.3), max = Vector3.new(31, 26, 7.593) },
	lm_magaribuchi_a = { model = 113434609516776, set = "dazaifu", mesh = "lm_magaribuchi_a", min = Vector3.new(-32, -28, -1.5), max = Vector3.new(32, 28, 17.867) },
	lm_magaribuchi_b = { model = 137377231432281, set = "hakata", mesh = "lm_magaribuchi_b", min = Vector3.new(-20.978, -27, -1), max = Vector3.new(20.978, 21.5, 11.463) },
	lm_marizon = { model = 124710448763178, set = "hakata", mesh = "lm_marizon", min = Vector3.new(-10.6, -21, -2), max = Vector3.new(10.6, 20.5, 9) },
	lm_meinohama = { model = 125853069753046, set = "station", mesh = "lm_meinohama", min = Vector3.new(-17, -16, -2), max = Vector3.new(17, 11.1, 6.2) },
	lm_momiji_a = { model = 74127308270177, set = "dazaifu", mesh = "lm_momiji_a", min = Vector3.new(-17, -16, -0.5), max = Vector3.new(17, 16, 7.8) },
	lm_momiji_b = { model = 80445509993921, color = Color3.fromRGB(214, 72, 40), mesh = "lm_momiji_b", min = Vector3.new(-10.036, -11.565, 0.978), max = Vector3.new(10.15, 11.065, 5.475) },
	lm_muromi_a = { model = 76813799920090, set = "dazaifu", mesh = "lm_muromi_a", min = Vector3.new(-16, -13, -1.2), max = Vector3.new(16, 13, 4.26) },
	lm_muromi_b = { model = 106737082286816, set = "hakata", mesh = "lm_muromi_b", min = Vector3.new(-16, -6.6, -1.1), max = Vector3.new(16, 6.6, -0.45) },
	lm_nagatare = { model = 96140441350063, set = "dazaifu", mesh = "lm_nagatare", min = Vector3.new(-23.18, -15, -2.2), max = Vector3.new(23, 15, 8.878) },
	lm_nishijin = { model = 110313505595369, set = "station", mesh = "lm_nishijin", min = Vector3.new(-23, -9, -0.3), max = Vector3.new(23, 9, 3.7) },
	lm_nokonoshima_a = { model = 134284959323722, set = "dazaifu", mesh = "lm_nokonoshima_a", min = Vector3.new(-35.684, -54.736, -2.5), max = Vector3.new(35.684, 54.736, 12.496) },
	lm_nokonoshima_b = { model = 101764641829721, color = Color3.fromRGB(240, 150, 190), mesh = "lm_nokonoshima_b", min = Vector3.new(-5.099, 13.686, 6.822), max = Vector3.new(5.667, 22.886, 7.272) },
	lm_odo = { model = 118122561599366, set = "dazaifu", mesh = "lm_odo", min = Vector3.new(-23, -19, -2.5), max = Vector3.new(23, 19, 9.148) },
	lm_outlet = { model = 75637782545000, set = "station", mesh = "lm_outlet", min = Vector3.new(-29, -23, -2), max = Vector3.new(29, 23, 4.5) },
	lm_sawaralib = { model = 117734844155908, set = "station", mesh = "lm_sawaralib", min = Vector3.new(-20, -15, -0.3), max = Vector3.new(20, 15, 6.344) },
	lm_sefuri = { model = 90572818026866, set = "dazaifu", mesh = "lm_sefuri", min = Vector3.new(-48, -40, -0.5), max = Vector3.new(48, 40, 52.926) },
	lm_seinanmori_a = { model = 70556946524914, set = "dazaifu", mesh = "lm_seinanmori_a", min = Vector3.new(-23, -19, -1.2), max = Vector3.new(23, 19, 7.6) },
	lm_seinanmori_b = { model = 122742050694697, set = "hakata", mesh = "lm_seinanmori_b", min = Vector3.new(-19.449, -3.671, -1), max = Vector3.new(4.738, 14.261, -0.3) },
	lm_umizuri = { model = 106908034282299, set = "station", mesh = "lm_umizuri", min = Vector3.new(-16, -29, -2), max = Vector3.new(16, 26.6, 4.3) },
	lm_yoshitake = { model = 118867395735296, set = "dazaifu", mesh = "lm_yoshitake", min = Vector3.new(-20, -15, -0.5), max = Vector3.new(20, 15, 4) },
}

-- エリアの見た目（1 つの FBX = 1 つの Model）。基準点 = 街の基準点（目印 Origin_Marker_*）。look = 上の SETS の名前（画像の組）か、
-- "plain"（画像なし。季節の葉は WorldClockService が色をかける）。どのメッシュも、遠くで自動に粗くする
local AREAS = {
	-- 宝満山を標高から作り直した形（TOWN-030・PR #206）。前の番号は 116368621755183・112321697008749
	Town13Dazaifu = { model = 92628362484447, look = "dazaifu" },
	-- 太宰府天満宮の作り直し（TOWN-036・PR #209・t13d_tenmangu.fbx）。前の番号は 131541008741576
	Town13DazaifuLandmark = { model = 102681911070880, look = "dazaifu" },
	Town13DazaifuSeason = { model = 94692371707728, look = "plain" },
	Town13DazaifuBreakables = { model = 111983717551699, look = "dazaifu" },
	Town13Ohori = { model = 84679921884535, look = "station" },
	Town13OhoriSeason = { model = 124700540772449, look = "plain" },
	Town13OhoriBreakables = { model = 114192730499855, look = "lite" },
	-- 竈門神社の下宮と上宮（TOWN-031・PR #207）。Town13Kamado.luau が置く
	Town13KamadoGegu = { model = 72714601842714, look = "dazaifu" },
	Town13KamadoJogu = { model = 134051385427577, look = "dazaifu" },
	Town13KamadoSeason = { model = 140079696502010, look = "plain" },
	-- 春日神社（TOWN-036・PR #209）。Town13Kasuga.luau が置く
	Town13Kasuga = { model = 78229263398203, look = "dazaifu" },
	-- 城跡・美術館・友泉亭・地下街の入口（TOWN-034・PR #210）。Town13Tenjin.luau が置く
	Town13Tenjin = { model = 126577542549960, look = "hakata" }, -- TOWN-SMASH-ALL-003: 美術館・大広間・地下街の入口を別の MeshPart にして上げ直し（2026-12-15。前 99391492985747）
	Town13TenjinGreen = { model = 109217560960963, look = "station" },
	Town13TenjinSeason = { model = 122563247442607, look = "plain" },
	-- ショッピングモール（TOWN-MALL-001・assets/meshes/town13/t13s_mall.fbx）。Town13Mall.luau が置く。
	-- t13s_mall.fbx を Model として上げた番号（2026-12-09・Approved）
	Town13Mall = { model = 95128443114799, look = "dazaifu" }, -- MALL-ROBOT-REAL-001（2026-12-11・前の 80312065786943・133458487770052 は使わない）
}

local folder = Instance.new("Folder")
folder.Name = "Town13"
local report, bad = {}, 0
for name, info in MODULES do
	local container = InsertService:LoadAsset(info.model)
	local source, meshes = nil, 0
	for _, d in container:GetDescendants() do
		if d:IsA("MeshPart") then
			meshes += 1
			if info.mesh == nil or d.Name == info.mesh then
				source = source or d
			end
		end
	end
	if source == nil and meshes == 1 and not info.exact then -- メッシュが 1 つの FBX は、取りこむと名前が変わることがある（exact = 組のメッシュ。名前がちがえば止める）
		source = container:FindFirstChildWhichIsA("MeshPart", true)
	end
	assert(source, name .. ": MeshPart が無い")
	local part = source:Clone()
	for _, child in part:GetChildren() do
		child:Destroy()
	end
	part.Name = name
	part:SetAttribute("Pair", info.pair) -- pair = いっしょに要る 2 つ目のメッシュ（Town13.luau が、両方そろっているかを見る）
	part.TextureID = ""
	part.Color = info.color or Color3.new(1, 1, 1) -- color = 画像を付けない色の部品（TOWN-LM100 west の花と葉）
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false -- 見た目だけ（当たりは Town13.luau が作る）
	part.CastShadow = not (info.plain or info.bare)
	part.Transparency = if info.plain then 1 else 0 -- 夜の窓は、夕方と夜だけ WorldClockService が見せる
	part.RenderFidelity = Enum.RenderFidelity.Automatic
	part.CollisionFidelity = Enum.CollisionFidelity.Box
	if not (info.plain or info.bare or info.color) then
		local appearance = Instance.new("SurfaceAppearance")
		local maps = SETS[info.set]
		appearance.ColorMap, appearance.NormalMap, appearance.RoughnessMap, appearance.MetalnessMap = maps.color, maps.normal, maps.roughness, maps.metalness
		appearance.Parent = part
	end
	local size = part.Size
	local extent, middle = info.max - info.min, (info.min + info.max) / 2
	local want = Vector3.new(extent.X, extent.Z, extent.Y)
	local ok = math.abs(size.X - want.X) <= want.X * 0.02 and math.abs(size.Y - want.Y) <= want.Y * 0.02 and math.abs(size.Z - want.Z) <= want.Z * 0.02
	if not ok then
		bad += 1
	end
	table.insert(report, ("%s %.3f, %.3f, %.3f → %s"):format(name, size.X, size.Y, size.Z, if ok then "PASS" else "FAIL"))
	part.CFrame = CFrame.Angles(0, math.pi, 0) * source.CFrame.Rotation
	part.PivotOffset = part.CFrame:ToObjectSpace(CFrame.new(-middle.X, -middle.Z, middle.Y))
	part.Parent = folder
	container:Destroy()
end
if bad > 0 then -- 1 つでも大きさがちがえば、今の Town13 を残す
	folder:Destroy()
	error("大きさが合わない部品がある: " .. table.concat(report, " / "), 0)
end
for name, info in AREAS do
	local container = InsertService:LoadAsset(info.model)
	local source = container:FindFirstChildWhichIsA("Model") or container
	local marker
	for _, d in source:GetDescendants() do
		if d:IsA("BasePart") and string.find(d.Name, "^Origin_Marker") then
			marker = d
		end
	end
	assert(marker, name .. ": 原点の目印（Origin_Marker）が無い")
	local model = Instance.new("Model")
	model.Name = name
	local count = 0
	for _, d in source:GetDescendants() do
		if d:IsA("BasePart") and d ~= marker then
			local p = d:Clone()
			p.Name = string.gsub(p.Name, "%.%d+$", "")
			p.CFrame = CFrame.Angles(0, math.pi, 0) * (d.CFrame - marker.Position) -- 取りこんだ FBX は 180 度回っている（今の街と同じ）
			p.Anchored = true
			p.CanCollide, p.CanTouch, p.CanQuery = false, false, false -- 見た目だけ
			p.Color = Color3.new(1, 1, 1)
			local glass = string.find(p.Name, "_Glass") ~= nil
			p.Material = if glass then Enum.Material.SmoothPlastic else Enum.Material.Concrete
			p.Reflectance = if glass then 0.18 else 0
			p.CastShadow = not glass
			if p:IsA("MeshPart") then
				p.TextureID = ""
				p.CollisionFidelity = Enum.CollisionFidelity.Box
				p.RenderFidelity = Enum.RenderFidelity.Automatic -- 大きなメッシュも、遠くで自動に粗くする（減る数は、まだ確かめられていない）
				local maps = SETS[info.look]
				assert(maps or info.look == "plain", name .. ": 画像の組が無い（" .. info.look .. "）")
				if maps then
					p.Material = Enum.Material.SmoothPlastic
					local sa = Instance.new("SurfaceAppearance")
					sa.ColorMap, sa.NormalMap, sa.RoughnessMap, sa.MetalnessMap = maps.color, maps.normal, maps.roughness, maps.metalness
					sa.Parent = p
				end
			end
			p.Parent = model
			count += 1
		end
	end
	model.WorldPivot = CFrame.new(0, 0, 0)
	model.Parent = folder
	container:Destroy()
	table.insert(report, ("%s parts=%d"):format(name, count))
end
local assets = ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
assets.Name = "Assets"
assets.Parent = ReplicatedStorage
local old = assets:FindFirstChild("Town13")
if old then
	old:Destroy()
end
folder.Parent = assets
table.sort(report)
return table.concat(report, "\n")
