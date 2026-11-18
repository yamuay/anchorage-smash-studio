-- 数値と座標の置き場（両側が読む）。ロジックの真実はここに置かない。
-- 設計の正本: Obsidian 43_Roblox_Cluster体験パリティ設計（MVP は Cluster の「シャドー → バッグ」の再現）。
local Config = {}

Config.TITLE = "SMASH STUDIO"
Config.NORMAL_WALK_SPEED = 16

-- 色（Cluster / ZEPETO 設計のカラーを踏襲）
Config.COLORS = {
	turquoise = Color3.fromRGB(0x40, 0xCC, 0xC0), -- #40CCC0 メイン壁・リングのふち
	yellow = Color3.fromRGB(0xFF, 0xD7, 0x00), -- #FFD700 受付
	navy = Color3.fromRGB(0x1A, 0x1A, 0x4E), -- #1A1A4E サンドバッグ
	floor = Color3.fromRGB(150, 155, 160), -- グレーマット（暗くしない）
}

-- 環境アート P0（P0-ENV-001・docs/P0_ENVIRONMENT_ART.md）。見た目だけ。座標は Config.WORLD のまま -----------
-- 数値は Play で ±20% 調整してよい。明るい室内ジム（地下・洞窟・ホラー調にしない）。
Config.LIGHTING = {
	STYLE = "Realistic", -- Enum.LightingStyle.Realistic
	CLOCK_TIME = 14,
	BRIGHTNESS = 2.5,
	AMBIENT = Color3.fromRGB(140, 145, 155),
	OUTDOOR_AMBIENT = Color3.fromRGB(160, 165, 175),
	ENV_DIFFUSE_SCALE = 1,
	ENV_SPECULAR_SCALE = 1,
	-- 室内シェル（ロビー）。外寸は従来の見えない壁と同じ（衝突境界は変えない）
	CEILING_Y = 24, -- 天井の下面の高さ（studs）。いちばん高い看板（約 16）より上
	CEILING_THICKNESS = 1.5,
	WAINSCOT_HEIGHT = 8, -- 壁の下側のターコイズ帯（腰壁）
	WALL_COLOR = Color3.fromRGB(222, 228, 232), -- 壁の上側（明るいグレー）
	CEILING_COLOR = Color3.fromRGB(236, 239, 242),
	-- Atmosphere（薄い・明るい）
	ATMOSPHERE_DENSITY = 0.25,
	ATMOSPHERE_COLOR = Color3.fromRGB(199, 210, 220),
	ATMOSPHERE_DECAY = Color3.fromRGB(120, 130, 145),
	ATMOSPHERE_GLARE = 0,
	ATMOSPHERE_HAZE = 0.5,
	-- 天井灯（SpotLight）。モバイル配慮で上限 8。先頭から SHADOW_LIGHTS 灯だけ Shadows ON
	CEILING_LIGHT_MAX = 8,
	CEILING_LIGHT_SHADOWS = 4,
	CEILING_LIGHT_RANGE = 48,
	CEILING_LIGHT_ANGLE = 110,
	CEILING_LIGHT_BRIGHTNESS = 1.2,
	CEILING_LIGHT_COLOR = Color3.fromRGB(255, 248, 235),
	-- 入場ステージの街灯（Neon をやめて弱い SurfaceLight に）
	STAGE_LAMP_BRIGHTNESS = 0.6,
	STAGE_LAMP_RANGE = 40,
}

-- POWER BAG（SandbagGame.cs パリティ）-----------------------------------------
Config.BAG = {
	PUNCH_POINTS = 1, -- punchPoints
	KICK_POINTS = 2, -- kickPoints
	PROXIMITY_STUDS = 8, -- interactionDistance 2.5m ≒ 8 studs（水平距離。Studio で実測調整）
	SERVER_TOLERANCE_STUDS = 4, -- サーバーは通信の遅れを見込んで、この分だけ遠くても受け付ける
	COOLDOWN_SEC = 0.8, -- actionCooldown（サーバー・クライアントとも 0.8 秒。サーバーは厳守する）
	PUNCH_SWING_DEG = 15, -- punchSwingAngle（見た目だけ）
	KICK_SWING_DEG = 30, -- kickSwingAngle
	SESSION_SECONDS = 60, -- FR-2B.3: 30〜90 秒（推奨 60 秒）
	CLEAR_SCORE = 30, -- この点以上で「クリア」（装備の解禁を 1 つ進める）
}

-- SHADOW STUDIO（シャドーボクシング）--------------------------------------------
Config.SHADOW = {
	STEPS = { "jab", "kick", "guard" }, -- FR-2A.1: ジャブ・キック・ガード
	ROUNDS = 3, -- 3 周 ＝ 9 ステップ。FR-2A.1 の 60〜120 秒に合わせる（SPEC §8-8）
	DEMO_SECONDS = 3, -- おてほんを見せてから押せるようになるまで
	STEP_GAP_SECONDS = 1.5, -- 押してから次のステップまでの間（最低）
	MIN_STEP_SECONDS = 7, -- 1 ステップの最短の長さ。早く押しても、この秒数までは次へ進まない
	START_RANGE_STUDS = 12, -- 開始パッドに近づくと「はじめる」が出る距離
}

-- 入場シーン（Roblox 追加・FR-6）------------------------------------------------
Config.SHOW = {
	MAX_PLAYERS = 4, -- FR-6.4
	JOIN_SECONDS = 6, -- 最初の人が押してから、友だちが合流できる秒数
	WALK_SPEED = 7,
	EMOTE_SECONDS = 8,
	HERO_SECONDS = 3, -- FR-6.5: 決めポーズ 3 秒
	LANE_SPACING = 5,
}

-- 定型エモート（Humanoid:PlayEmote の標準名）。自由チャットは使わない
Config.EMOTES = {
	{ id = "cheer", label = "バンザイ" },
	{ id = "wave", label = "てをふる" },
	{ id = "dance2", label = "ノリノリ" },
}

-- 受付コーチ（神々スタンプ風の案内役）のことば。短く、やさしく、行動を 1 つに絞る
Config.COACH_LINES = {
	"まずは リングを みてみよう！",
	"リングで シャドーボクシング。うごきを まねしてね",
	"サンドバッグで パワーバッグ！ 60びょうで なんてん とれるかな？",
	"ロッカーで そうびを かえられるよ",
}

-- ワールド（studs）。Cluster の実寸ではなく、Roblox のキャラ 1 人が回れる広さに正規化している -----------
Config.WORLD = {
	LOBBY = Vector3.new(0, 0, 78), -- スポーン（北向き。受付とリングが見える）
	WALL_Z = -14, -- ロビーの奥のかべ（ターコイズ）
	RECEPTION = Vector3.new(0, 0, 44),
	SHADOW_RING = Vector3.new(-42, 0, 8), -- ShadowZone の中心
	SHADOW_SIZE = 30, -- リングの一辺
	BAG_POS = Vector3.new(42, 6, 8), -- BagAnchor（バッグの中心）
	BAG_PIVOT_Y = 10, -- バッグをつるす高さ
	BAG_LENGTH = 8,
	PHOTO_SPOT = Vector3.new(0, 0, 14),
	GATES = {
		show = Vector3.new(-52, 0, 62),
		locker = Vector3.new(52, 0, 62),
	},
	-- テレポート先（HUD の「シャドー」「パワーバッグ」ボタン）
	GO_SHADOW = Vector3.new(-42, 3.5, 12),
	GO_BAG = Vector3.new(36, 3.5, 8), -- バッグから水平に 6 studs（近接 8 の内側）
	-- 入場ステージ（スタジオの奥）
	RING = Vector3.new(0, 0.5, -118),
	RING_SIZE = 50,
}

-- 入場の道すじ（y は地面）。最後の SHOW_SPOT はリングの上
Config.SHOW_WAYPOINTS = {
	Vector3.new(-50, 0, -30),
	Vector3.new(-50, 0, -72),
	Vector3.new(0, 0, -88), -- ここでエモートを選ぶ
}
Config.SHOW_SPOT = Vector3.new(0, 1, -118)
Config.HERO_CAM = { pos = Vector3.new(0, 5.5, -92), look = Vector3.new(0, 3.5, -118) }

-- 子ども向けの文面（FR-1.3 の保護者向け看板。公開前に法務・店舗の確認が要る）
Config.PARENT_SIGN_TEXT =
	"【おうちの方へ】このゲームは無料です。チャット・課金・広告はありません。1回は数分で終わり、体を動かす楽しさを知っていただくための体験です。"

-- FR-4.3: Roblox 公式の通報（Report）の案内。メール・URL・外部リンクは出さない
Config.REPORT_SIGN_TEXT =
	"【こまったとき】へんな ことばや こわい あそびを みたら、Roblox の「Report（とうほう）」を つかってね。がめんの ひだりうえの メニューの ボタン → プレイヤーを えらぶ → Report。このスタジオから メールや リンクは だしません。"

Config.REPORT_UI = {
	title = "Roblox で とうほう",
	sub = "へんな 人や ことばを 見つけたとき",
	steps = {
		"1. まず おうちの ひとに いってね",
		"2. がめんの ひだりうえの メニューの ボタンを おす",
		"3. Report（とうほう）を えらぶ",
		"4. プレイヤー名と わるかった ことを えらんで おくる",
	},
	note = "このゲームには メールや リンクは ありません。",
}

-- Cluster 写経（AST-INT-201・Vault 48）。Config.WORLD とは別に足したもの。WORLD は変更していない -----------
-- 座標規則（人間の決定 2026-11-18・本物のジムと左右を合わせる）:
--   Unity/CCK (x, y, z) m -> Roblox ORIGIN + (-x, y, z) / METERS_PER_STUD studs。x の符号だけ反転・z は同じ（-Z がジム正面）。
Config.CCK = {
	METERS_PER_STUD = 0.28, -- 1m ≒ 3.571 studs（48）
	-- GymLobby を置く Roblox 側の原点。旧ロビー（Config.WORLD・x ±131・z -157〜97）と重ならない場所（旧ロビーを作る LEGACY_LOBBY=true のため）
	ORIGIN = Vector3.new(0, 0, 400),
}

Config.WORLD_CLUSTER = {
	-- true（既定・人間の決定 2026-11-18「以前の実装は破棄」）: Cluster のジム（GymLobby）とコライダーを置く。
	-- false: ジムを置かず、従来の旧ロビーだけで起動する（ENABLED=false は旧実装そのまま）。
	-- GymLobby が ReplicatedStorage.Assets に無いときは、ジムを置けないので旧ロビーで起動する（WorldBuilder が warn する）
	ENABLED = true,
	-- 旧ロビー（P0〜P1: 受付・シャドー・バッグ・ゲート・入場ステージ）を作るか。
	-- 人間の決定 2026-11-18 夜: **true（既定）**＝ジムを主（出現は下の SPAWN_IN_CLUSTER）にしつつ **旧ロビーも同ワールドに含める**。
	-- false にするとジムだけ（シャドー・バッグ・入場の行き先・HUD ボタンは無効のまま）。
	LEGACY_LOBBY = true,
	-- 旧ロビーとジムを両方作るとき（LEGACY_LOBBY=true）だけ効く。true: 出現場所をジムの入口（ClusterSpawn）にして旧ロビーのスポーンを止める。
	-- LEGACY_LOBBY=false のときは常にジムの入口に出る
	SPAWN_IN_CLUSTER = true,
	SPAWN_M = Vector3.new(0.35, 0.05, -7.15), -- 48: Yaw 0°（+Z 向き）
	RING_CENTER_M = Vector3.new(4.2, 0, 2.6),
	RING_FIGHT_SIZE_M = 5.25, -- コライダー真実（Ring_Top_Real_Sponsor_Mat_Texture）
	ROOM_INNER_HALF_M = Vector3.new(10.81, 0, 8.56), -- 当たりの壁の位置。GymLobby の壁（厚 0.56m）の内側の面
	STA_Z_MIN_M = -6.0, -- ST-A 南限（M1 対戦・モンコンはここより +Z 側）
	STB_ENTER_Z_M = -8.7, -- ST-B 開始（AST-INT-301 で使う。ここでは未使用）
	SIDEWALK_CENTER_M = Vector3.new(0, -0.055, -12.25), -- AST-INT-301 で使う（未使用）
	SIDEWALK_SIZE_M = Vector3.new(29, 0.1, 7.5), -- AST-INT-301 で使う（未使用）
	KILL_PLANE_Y_M = -6.0, -- 落下 KO（床上面からのオフセットの実測は未了）
	-- 仮置き: 48 は Z-Podium（灰色台座）の座標が未確定。リング手前（スポーン側）に置く。MCP/clusterControl で実測して差し替える
	MONGKHON_STAND_M = Vector3.new(4.2, 0, -1.7),
}

-- 設計図面から起こしたジム（GYM-002〜・Vault 52/53）。座標: Roblox = ORIGIN + (X, 高さ, Y) / 0.28（X=東・Y=南・鏡像なし。正面が -Z）。
-- Config.WORLD_CLUSTER（Cluster 版・x を反転）とは別の規則。置き換えは GYM-005。
Config.GYM_PLAN = {
	-- true（既定）: 図面ベースのジム躯体（GymShell）を ORIGIN に置く。旧ロビー（z -157〜97）・Cluster 版（ORIGIN z=400）と重ならない場所
	ENABLED = true,
	ORIGIN = Vector3.new(0, 0, 800),
	-- true（既定・GYM-005・人間が推奨案で進める指示 2026-11-18）: 図面ベースのジムを遊ぶ場所の中心にする。出現場所がジム（リングの南の床）になり、
	-- FightReady・モンコン台・ふっとび判定の基準がこのジムのリングになる。Cluster 版（WORLD_CLUSTER の ORIGIN z=400）は作らない（コードは残す）。
	-- 旧ロビー（LEGACY_LOBBY=true）は別の場所に残し、シャドー・パワーバッグ・入場のボタンで行ける。false にすると従来どおり（旧ロビー＋Cluster 版）
	SPAWN_HERE = true,
	LIGHT_SHADOWS_MAX = 3, -- ジムの影つき SpotLight の上限（モバイル配慮。旧ロビーの Config.LIGHTING とは別）
}

-- P1-MOTION-001: 打撃の入力（docs/COMBAT_MOTION_PLAY.md）。人間が「推奨案ですべて進めて」と指示（2026-11-19）
Config.INPUT = {
	-- true（既定）: 従来の打撃ボタン（シャドー・パワーバッグ）をパソコンでも出す。スマホは画面のボタンがストライクパッドの代わりなので常に出る。
	-- false: パソコンではキー（Z・X・C）と左クリックだけにする
	ALLOW_FALLBACK_STRIKE_BUTTONS = true,
	CLICK_JAB = true, -- 左クリックでジャブ／パンチ（画面のボタンの上でないとき）
}

-- SMASH KICK RING（G1b 凍結・SPEC §8-SMASH）。今回 P1-SMASH-001（モンコン・FightReady）の分だけ。
-- ジャブ・キックの数値・180 秒・ストック 3 などは P1-SMASH-002/003 で足す。
Config.SMASH = {
	-- Idle の文言（S6 凍結「マッチ未開始_タイマー停止」。下線は読みづらいので空白にしている。人間が推奨案を承認 2026-11-18）
	IDLE_TEXT = "マッチ未開始　タイマー停止",
	-- リング近傍 HUD を出す・FightReady を切り替えられる範囲（リング中心からの水平距離 studs）
	READY_RADIUS_STUDS = 20, -- 図面のジムは小さい（リング 4.5m）ので 30→20（推奨案）。出現場所（リングまで約 14 studs）で HUD がすぐ出る
	READY_TOLERANCE_STUDS = 10, -- サーバーは通信のゆれを見込んで、この分だけ遠くても受け付ける
	READY_TOGGLE_INTERVAL = 0.5, -- 連打しても 0.5 秒に 1 回だけ（サーバー・クライアントとも）
	-- 離れたら FightReady を OFF にする（人間が推奨案を承認 2026-11-18）。リング中心から READY_RADIUS_STUDS + READY_TOLERANCE_STUDS
	-- （既定 30 studs）より遠くなったらサーバーが外す。この間隔（秒）で見張る。HUD が消える 20 studs〜30 studs の間は ON のまま（ゆれで外れない）
	READY_AWAY_CHECK_INTERVAL = 0.5,
	-- FightReady 中のゴールド輪郭（FightReadyMark）。人間の決定 2026-11-18 夜: **残す**（既定 true）。false で非表示のみ。
	SHOW_READY_HIGHLIGHT = true,
	-- P1-SMASH-002: 戦闘（サーバー Hitbox・バンプ・ふっとび・リングアウト・ストック）。凍結値は Vault 47 / SPEC §8-SMASH S8。
	-- 人間が「推奨案ですべて進めて」と指示（2026-11-19）。「ふっとび n%」はゲージ（大きいほど遠くへ飛ぶ。体力ではない）。
	COMBAT = {
		STOCKS = 3, -- S2 凍結
		DAMAGE = { jab = 6, frontKick = 10, smashKick = 18 }, -- ゲージが増える量（%）。S8 凍結
		KB = { jab = 8, frontKick = 14, smashKick = 28 }, -- 基本のふっとび。実際は KB * (1 + ゲージ/100)。S8 凍結
		KB_SCALE = 1.6, -- KB の 1 あたりの studs/秒（遊び心地の調整用。凍結値ではない）。中央から ジャブ≒3.5・キック≒6.5・スマッシュ≒14 studs 飛ぶ（リング中心からふちまで 7.7）
		KB_UP = 0.35, -- 水平の強さに対する上向きの割合（S7「攻撃者→被弾者の水平＋少し上」）
		KB_STUN = 0.55, -- ふっとんでいる間、操作できない秒数（その間だけサーバーが動きを持つ）
		MAX_GAUGE = 999,
		COOLDOWN = { jab = 0.35, frontKick = 0.6, smashKick = 1.0 }, -- 連打しても、この間隔に 1 回
		WINDUP = { jab = 0.08, frontKick = 0.15, smashKick = 0.3 }, -- 動き（見た目）に合わせて、当たるまでの遅れ（秒）
		REACH = { jab = 5.5, frontKick = 6.5, smashKick = 7.5 }, -- 当たる距離（水平・studs。キャラ中心どうし）
		VERTICAL = 5, -- 当たる高さの差（studs）
		CONE_DOT = -0.2, -- 正面からの角度（1=真正面・0=真横）。広めにして、子どもでも当てやすく
		AIM_ASSIST = 1.25, -- いちばん近い相手がこの倍率の距離にいれば、そちらを向いてから当てる
		HIT_IMMUNE = 0.2, -- 同じ人が続けて当たらない秒数
		CREDIT_WINDOW = 2, -- 当てられてから、この秒数のうちにマットの外へ出たらリングアウト（手柄は当てた人）。自分でおりただけの人は減らさない
		OUT_MARGIN = 1.5, -- マットのふちから、この studs より外へ出たらリングの外
		CHECK_INTERVAL = 0.1, -- リングアウトを見張る間隔（秒）
		RESPAWN_OFFSET_X = 3, -- マットが無い place でのリスポーン先（出現場所）の東寄せ
		RESPAWN_INVULN = 2, -- S3 凍結: リスポーン後の無敵（秒）
	},
	-- P1-SMASH-003: 試合（S1 180 秒・FightReady≥2 で開始・早期終了なし・FFA 2〜4・ストック 0 は観戦席）
	MATCH = {
		DURATION = 180, -- S1 凍結
		MIN_READY = 2, -- この人数が FightReady になった瞬間に始まる
		MAX_PLAYERS = 4, -- FFA 2〜4
		RESULT_SECONDS = 10, -- 結果の画面を出しておく秒数（そのあいだに「もういちど」を押した人は、次の試合へ）
		PRACTICE_DELAY = 3, -- 1 人でモンコンを着けて、この秒数だれも来なければ、コーチと練習（S4）
		COACH_SPOT_OFFSET = 3.5, -- コーチの立つ位置（マットの中心から東へ・studs）
		COACH_CHECK_INTERVAL = 0.7, -- コーチが立ち位置へ戻る・こちらを向く見張りの間隔（秒）
		CAMERA_HEIGHT = 9, -- 俯瞰カメラの高さ（リング中心から・studs。天井の高さ 12.5 より低く）
		CAMERA_BACK = 19, -- リング中心から南へ離れる距離（studs）
		TICK = 0.25,
	},
	-- 画面の文言（ひらがな中心）。48 の「ようび完了／ひっこうようび」は意味を読み取れないため、下のように解釈した。
	-- 人間が推奨案（この解釈のまま）を承認 2026-11-18。凍結の正しい文言が分かったらここだけを直す
	TEXT = {
		ready_on = "ようい かんりょう！\n（モンコンを つける）",
		ready_off = "ようい やめる\n（モンコンを はずす）",
		count = "ようい できた 人：%d 人",
		notice_on = "モンコンを つけたよ！ ようい かんりょう",
		notice_off = "モンコンを はずしたよ",
		notice_far = "リングの ちかくで おしてね",
		welcome1 = "ジムへ ようこそ！ リングの そばの みどりの ボタンを おしてみよう",
		welcome1_noprops = "ジムへ ようこそ！ モンコンだいの そばで みどりの ボタンを おしてみよう", -- リング・サンドバッグが無い place 用
		welcome2 = "サンドバッグは「たたく」で たたけるよ！",
		welcome3 = "おうちの かたへの おしらせは うしろの かべに あるよ",
		notice_left = "リングから はなれたので モンコンを はずしたよ",
		notice_busy = "ロビーで おしてね",
		-- P1-SMASH-002（ひらがな・カタカナ中心。相手の名前は出さない）
		gauge = "ふっとび %d%%",
		stocks = "のこり",
		attack_jab = "ジャブ",
		attack_kick = "キック",
		attack_smash = "スマッシュ",
		notice_ringout = "リングの そとへ ふっとんだ！ モンコンを つけて もういちど",
		notice_ringout_credit = "ナイス！ リングの そとへ ふっとばしたよ",
		notice_eliminated = "ぜんぶ ふっとんだ！ また ちょうせん しよう",
		notice_need_ready = "モンコンを つけると たたかえるよ",
		-- P1-SMASH-003
		timer = "のこり %d:%02d",
		match_start = "しあい はじまり！ リングに のぼろう",
		practice_start = "コーチと れんしゅう！ リングに のぼろう",
		result_title = "ナイスファイト！",
		result_rank = "%d にん ちゅう %d い",
		result_ringouts = "ふっとばした かず：%d",
		result_again = "もういちど",
		result_walk = "モンコンを はずして さんぽ",
		match_full = "もう 4 人 たたかってるよ。つぎの しあいを まってね",
		match_wait_result = "しあいの けっかを みてね。すこし まってね",
		eliminated_wait = "しあいが おわるまで かんせんせきで まっててね",
		spectate_label = "かんせんせき",
		notice_rank = "ナイスファイト！ %d いだったよ",
		result_solo = "ナイスファイト！",
		prompt_action = "モンコンを つける／はずす",
		prompt_object = "モンコンだい",
	},
}

return Config
