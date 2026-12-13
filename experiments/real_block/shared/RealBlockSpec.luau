--!strict
-- TOWN-018 段階 A: 実物大の街の寸法（docs/proposals/REAL_TENJIN_BLOCK_2026-12-01.md の 2 章）。データだけ。
-- 1 stud = 0.28 m。座標は、通りの向き = X・歩道から建物の向き = -Z・高さ = Y（車道の上の面 = 0）
local STUD = 0.28

local function m(metres: number): number
	return metres / STUD
end

local Spec = {
	STUD_METRES = STUD,
	LENGTH = m(28), -- 測る台の長さの下限（通りの向き）。建物が長いときは、床もいっしょに長くする
	END_MARGIN = m(5), -- 建物の両はしの先に残す床の長さ（はしと角を歩いて確かめるため）
	ROAD_WIDTH = m(11.2), -- 車道（2 車線）
	SIDEWALK_WIDTH = m(3.8), -- 歩道
	CURB_HEIGHT = m(0.16), -- 歩道は車道より、この高さだけ高い
	GROUND_FLOOR = m(4.2), -- 1 階（店）の高さ。段階 A では箱だけ
	FLOOR = m(3.4), -- 2 階から上の高さ = 窓の部品の高さ
	BAY = m(2.6), -- 窓の部品の間口
	MODULE_FRONT = 0.05, -- 窓の部品の正面を、当たりの箱の面より少し手前に（重なってちらつかないように）
	BUILDING_DEPTH = m(9), -- 当たりの箱のおくゆき
	-- 段階 B（建物 1 棟・歩道と車道・車）
	GROUND_MODULE = m(3), -- 歩道と車道の部品の長さ（床の長さは、この倍数にする）
	MODULE_DEPTH = m(0.40), -- 窓・店の部品の厚み
	CORE_BACK = m(0.39), -- うしろの箱の正面（部品の正面から。窓の面より奥・Codex PR #128 P2 と同じ考え方）
	PARAPET = m(1.05), -- 屋上のふちの高さ（境界の高さに入れて数える）
	CAR_FROM_CURB = m(1.75), -- 車のまん中と縁石の間
	CAR_X = 18,
	-- 段階 C（約 50 m の通り・計画の 18 章の案 A）。置き場所は Blender の絵と同じ
	STAGE_C = {
		GROUND_COUNT = 20, -- 歩道と車道の部品（20 枚 = 60 m。建物の両はしの先に、約 5 m ずつ床を残す）
		FLOORS = 6, -- 1 階（店）の上の階。どのビルも 7 階
		GAP = m(0.2), -- となりのビルとのすき間（見た目だけ。当たりは 1 つの箱）
		-- wall = 2 階から上の部品・coreBack = うしろの箱の正面（部品の厚みより 0.01 m 手前）
		BUILDINGS = {
			{ wall = "window_b", bays = 6, coreBack = m(0.39), color = Color3.fromRGB(158, 142, 120) },
			{ wall = "stone_a", bays = 5, coreBack = m(0.39), color = Color3.fromRGB(196, 186, 168) },
			{ wall = "balcony_a", bays = 3, coreBack = m(0.39), color = Color3.fromRGB(206, 204, 196) },
			{ wall = "office_a", bays = 5, coreBack = m(0.29), color = Color3.fromRGB(70, 78, 86) },
		},
		OPPOSITE_LENGTH = m(50), -- 向かい側の箱の長さの合計
		OPPOSITE_GAP = m(0.3),
		OPPOSITE = {
			{ width = m(14), height = m(24), color = Color3.fromRGB(170, 160, 146) },
			{ width = m(11), height = m(22), color = Color3.fromRGB(148, 156, 162) },
			{ width = m(13), height = m(25), color = Color3.fromRGB(184, 176, 164) },
			{ width = m(12), height = m(23), color = Color3.fromRGB(160, 150, 142) },
		},
		FROM_CURB = m(0.75), -- 木と街灯の、縁石のはしからの長さ（点字ブロックは 2.05〜2.35 m の所）
		TREES = 8,
		TREE_START = m(-22.5),
		TREE_STEP = m(6.4),
		LAMPS = { m(-19.3), m(-0.1), m(19.1) },
		BUS_X = m(8),
		BUS_FROM_CURB = m(1.85),
		-- side = -1 は建物の側の車線（+X へ進む）、1 は向かい側の車線（-X へ進む）
		CARS = { { x = m(-12), side = -1, fromCurb = m(1.75) }, { x = m(-3), side = 1, fromCurb = m(1.85) } },
		BOUNDS = { min = Vector3.new(-110, -20, -90), max = Vector3.new(110, 140, 90) }, -- 段階 C だけ、通りの向きを広げる
	},
	-- 段階 J（1/13 の、ランドマークとビルを飛び回る街・計画の 20・21 章）。オーナー 2026-12-01 14:33 JST「1/13：ビルを飛び回る感じが出るようにして」・
	-- 14:59 JST「福岡市内のランドマークの建物に見えません。これまで設計してきたランドマークを再現してください。」
	-- 歩く速さ 16・ジャンプ 7.2 studs なら、1 回で水平に約 8.7 studs（計算）。これに合わせて、道のはばを決める（道は実物の写しではない）
	STAGE_J = {
		SCALE = 1 / 13,
		AVENUE = 12, -- 大通りの、ビルの面から面まで（空中のジャンプがいる）
		CROSS = 5.2, -- 横の道（1 回のジャンプでこえられる）
		LANE = 3.2, -- うらの道（歩ける）
		GAP = 1, -- となりのビルとのすき間（体より細い）
		WALK = 1.04, -- 歩道のはば
		DASH = 1.65, -- 大通りの線の長さ（実物の約 6 m。置く数をへらすために、1.4 からのばした）
		CROSSING_LENGTH = 1.1, -- 横断歩道のはば（大通りの向き）
		STRIPE = 0.3, -- 横断歩道の白い線の太さ（すき間も同じ）
		DEPTH_BAYS = 10, -- おくゆき（窓の数）
		-- w = 間口の窓の数・floors = 階の数・color = 部品がまだないときの箱の色
		TYPES = {
			a = { w = 8, floors = 4, color = Color3.fromRGB(176, 150, 122) },
			b = { w = 9, floors = 6, color = Color3.fromRGB(206, 200, 186) },
			c = { w = 8, floors = 8, color = Color3.fromRGB(222, 222, 216) },
			d = { w = 9, floors = 10, color = Color3.fromRGB(84, 108, 138) },
			e = { w = 14, floors = 5, color = Color3.fromRGB(196, 188, 170) },
			f = { w = 9, floors = 7, color = Color3.fromRGB(164, 136, 112) },
			g = { w = 10, floors = 14, color = Color3.fromRGB(70, 92, 120) },
			h = { w = 12, floors = 6, color = Color3.fromRGB(214, 214, 206) },
			i = { w = 16, floors = 8, color = Color3.fromRGB(96, 120, 146) },
			j = { w = 10, floors = 4, color = Color3.fromRGB(184, 160, 134) },
		},
		GROUND = { x0 = -186, x1 = 186, z0 = -82, z1 = 41 }, -- 床の大きさ。北 = -Z・西 = -X
		SPAWN_X = -25, -- 大通りの、出る場所
		TALLEST = 64.3, -- いちばん高い物（海のタワー）
		-- 間をうめるビルの区画（どの区画も 1 行が窓 26 個分 = はば約 20 studs）。高い g を、海のタワー・大きなビル・2 つの塔の側に置く
		BLOCKS = {
			{ x = -38, z = 6, side = -1, front = { "g", "c", "a" }, back = { "c", "b", "d" } },
			{ x = 18.9, z = 6, side = -1, front = { "g", "a", "c" }, back = { "e", "h" } },
			{ x = -38, z = 33, side = -1, front = { "e", "h" }, back = { "a", "b", "f" } },
			{ x = -9.6, z = 33, side = -1, front = { "a", "f", "d" }, back = { "i", "j" } },
			{ x = 18.9, z = 33, side = -1, front = { "c", "b", "f" }, back = { "a", "b", "d" } },
			{ x = -76, z = 6, side = 1, front = { "e", "h" }, back = { "a", "f", "d" } },
			{ x = -32, z = 6, side = 1, front = { "c", "a", "g" }, back = { "j", "i" } },
			{ x = 17, z = 6, side = 1, front = { "g", "a", "c" }, back = { "c", "b", "f" } },
			{ x = 58, z = 6, side = 1, front = { "a", "b", "d" }, back = { "e", "h" } },
		},
		-- 屋上の機械室（立てる台）。海のタワーの展望室の屋根（34.8）は、13.3 のビルからだと 3 段ジャンプでぎりぎりなので、2 studs 高くする
		ROOFTOPS = { { x = -46.2, z = -9.6, floors = 14, size = Vector3.new(3.4, 2, 4.6) } },
		-- 今の街の、福岡市内のランドマーク（太宰府は市の外なので入れない）。turn = 上から見て左回りの度・scale = 部品を何倍にするか
		-- kit = true は、作り直した部品（RealBlockAssets・はじめから 1/13・計画の 22 章）。ほかは、今の街の部品
		-- kit でない物の scale = 1 は、今の街の大きさのまま
		LANDMARKS = {
			{ id = "dome_b", x = -115.8, z = -46, turn = 0, scale = 1, kit = true },
			{ id = "ukimido_b", x = -72.4, z = -18.8, turn = 0, scale = 1, kit = true, water = { x = -72.4, z = -15.4, size = Vector3.new(9.4, 0.06, 17.4) } }, -- 浮見堂と橋。水は見た目だけの板
			{ id = "seatower_b", x = -59.5, z = -14.1, turn = 0, scale = 1, kit = true },
			{ id = "one_b", x = -9.55, z = -7, turn = 0, scale = 1, kit = true }, -- 作り直した天神の大きなビル。基準点 = 正面の壁のまん中（計画の 33 章）
			{ id = "canal_b", x = 46.7, z = -6.5, turn = 0, scale = 1, kit = true }, -- ここから下の b は、作り直した部品（計画の 40 章）
			{ id = "station_b", x = 97.4, z = -11.7, turn = 0, scale = 1, kit = true }, -- 作り直した駅。基準点 = 正面の壁のまん中（計画の 26 章）
			{ id = "museum_b", x = -162.4, z = 15.6, turn = 180, scale = 1, kit = true },
			{ id = "mall_b", x = -117.7, z = 12.8, turn = 180, scale = 1, kit = true }, -- 作り直した商業施設。大きな階段を大通りへ向ける（計画の 39 章）
			{ id = "yagura_b", x = -54, z = 16, turn = 180, scale = 1, kit = true }, -- 石段を大通りへ向ける。石垣は部品の中にある
			{ id = "twin_b", x = -7.5, z = 6.9, turn = 180, scale = 1, kit = true }, -- 作り直した 2 つならんだ塔。大通り（北）が正面で、広場は南（計画の 39 章）
			{ id = "redbrick_b", x = 35.2, z = 9, turn = 180, scale = 1, kit = true }, -- 赤れんがの館
			{ id = "pagoda_b", x = 41.8, z = 14, turn = 180, scale = 1, kit = true },
			{ id = "terminal_b", x = 95, z = 9.2, turn = 180, scale = 1, kit = true },
			{ id = "ctower_b", x = 123.5, z = 10, turn = 180, scale = 1, kit = true },
			{ id = "porttower_b", x = 135.5, z = 13, turn = 180, scale = 1, kit = true }, -- 作り直した港のタワー（計画の 30 章）。正面を大通りへ向ける
			{ id = "market_b", x = 164.6, z = 10.6, turn = 180, scale = 1, kit = true }, -- 市場会館は西の側
		},
		-- 横の道（side = -1 は北）と、横断歩道
		STREETS = {
			{ x = -78.9, side = -1 }, { x = -50.9, side = -1 }, { x = -25.5, side = -1 }, { x = 6.4, side = -1 }, { x = 30.8, side = -1 }, { x = 62.6, side = -1 },
			{ x = -143, side = 1 }, { x = -88.6, side = 1 }, { x = -63.2, side = 1 }, { x = -44.8, side = 1 }, { x = -20.2, side = 1 }, { x = 5.2, side = 1 }, { x = 29.4, side = 1 }, { x = 45.9, side = 1 }, { x = 70.8, side = 1 }, { x = 141.7, side = 1 },
		},
		CROSSINGS = { -94, -54, -22, 5, 31, 66 },
		VEHICLE_Z = 2.4, -- 大通りのまん中から、乗り物のまん中まで
		VEHICLE_HIT = { bus_b = Vector3.new(2.9, 0.82, 0.7), car_b = Vector3.new(1.1, 0.4, 0.46) }, -- 当たりの大きさ（どちらも 1/13）
		-- kit = true は、はじめから 1/13 の部品。車は 1 台 220 三角形、バスは 1 台 384 三角形（前は、実物大の car_a・bus_a を縮めて使っていた）
		VEHICLES = {
			{ name = "bus_b", x = -70, side = -1, kit = true },
			{ name = "car_b", x = -35, side = -1, kit = true },
			{ name = "car_b", x = 15, side = -1, kit = true },
			{ name = "car_b", x = 30, side = -1, kit = true },
			{ name = "car_b", x = 90, side = -1, kit = true },
			{ name = "bus_b", x = 44, side = 1, kit = true },
			{ name = "car_b", x = -110, side = 1, kit = true },
			{ name = "car_b", x = -8, side = 1, kit = true },
			{ name = "car_b", x = 14, side = 1, kit = true },
			{ name = "car_b", x = 84, side = 1, kit = true },
		},
	},
	AIR_JUMP = { EXTRA = 2, POWER_RATIO = 1, GAP = 0.25 }, -- 段階 J の 3 段ジャンプ（今のゲームの Config.AIR_JUMP と同じ数）
	-- METAVERSE-SIZE-001: 実寸の街（段階 A・B・C）だけの、1 倍と 13 倍の切りかえ（設計書 3 章・Ryota 2026-12-13「1倍と13倍の2段階でよいです」）。
	-- 段階 J（1/13 の街）では使わない。戦いはまだ入れない（COMBAT は次の段のための置き場だけで、どこからも読まない）
	SIZE = {
		GIANT = 13, -- 大きい方の倍率（1 倍の 1.4 m → 18 m）
		GROW_TIME = 1.5, -- 大きくなるのにかける秒
		SHRINK_TIME = 1, -- 小さくなるのにかける秒
		REQUEST_GAP = 0.6, -- 同じ人の願いを受ける間かく（連打の制限・サーバー）
		WALK_RATIO = 3.6, -- 13 倍の歩く速さ（世界で 1 倍の何倍か。√13 ≒ 3.6）
		JUMP_RATIO = 13, -- 13 倍のジャンプの高さ（体に合わせて 13 倍 = 1 回で約 94 studs。3 段ジャンプも同じ高さずつ）
		FLOOR_SKIP = 1, -- あきを調べる箱の下のはしを、足もとからこれだけ上げる（縁石 0.57 studs に当たらないように）
		FOOT_MARGIN = 1.3, -- あきを調べる四角 = かべに当たる部品のはば × これ（SizeRules.baseBody）
		CAMERA_MIN = 0.5, -- カメラの近さの下限（1 倍のとき。大きさをかける）
		CAMERA_MAX = 128, -- カメラの遠さの上限（1 倍のとき。大きさをかける。ただし CAMERA_CAP まで）
		CAMERA_CAP = 800,
		STEP_TIME = 0.62, -- 13 倍の足音の間かく（秒・歩いているときだけ）
		SHAKE = 2, -- 本人の画面のゆれの大きさ（studs・1 歩ごと。着地は 2 倍。0.9 では 13 倍のカメラ〔約 160 studs はなれる〕からほぼ見えなかった）
		STEP_SOUND = "rbxasset://sounds/action_jump_land.mp3", -- Roblox に入っている音（アップロードなし）
		STEP_HEAR = { near = 120, far = 900 }, -- 足音: near studs までは同じ大きさ、far studs で聞こえなくなる
		COLLISION_GROUP = "RealBlockWalkers", -- 歩く体どうしは、みんなすりぬける
		COMBAT = { -- 次の段（HP と戦い）のための数の置き場。この段ではどこからも読まない（設計書 3 章）
			ATTACK = 1.9,
			DEFENSE = 1.3,
			MONGKOL_GIANT_SECONDS = 25, -- モンコン中の 13 倍の上限
			MONGKOL_COOLDOWN_SECONDS = 40, -- そのあと 1 倍でいる秒
			HIT_LOCK_SECONDS = 8, -- 当てられてから大きくなれない秒
		},
	},
	-- 試作だけの境界（XYZ）。今の街の属性や Arena.inTown は使わない
	BOUNDS = { min = Vector3.new(-90, -20, -90), max = Vector3.new(90, 140, 90) },
	DEFAULT_COLUMNS = 10,
	DEFAULT_ROWS = 5,
	MAX_MODULES = 600, -- 計画 4 章の置く数の上限（仮定）
	MAX_ROWS = 10, -- 境界の高さ（140）に収まる行の上限（1 階 15 ＋ 12.1 × 10 = 136）
}

return Spec
