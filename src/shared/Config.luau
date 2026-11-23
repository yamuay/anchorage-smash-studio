-- 数値と座標の置き場（両側が読む）。ロジックの真実はここに置かない。
-- 設計の正本: Vault 52（ジム設計図面起点）・53（ジム版スマブラ設計）。旧ロビー・シャドー・パワーバッグ・入場は 2026-11-19 に撤去した。
local Config = {}

-- 色（Cluster / ZEPETO 設計のカラーを踏襲）
Config.COLORS = {
	turquoise = Color3.fromRGB(0x40, 0xCC, 0xC0), -- #40CCC0 メイン壁・リングのふち
	yellow = Color3.fromRGB(0xFF, 0xD7, 0x00), -- #FFD700 受付
	navy = Color3.fromRGB(0x1A, 0x1A, 0x4E), -- #1A1A4E サンドバッグ
	floor = Color3.fromRGB(150, 155, 160), -- グレーマット（暗くしない）
}

-- 環境アート P0（P0-ENV-001・docs/P0_ENVIRONMENT_ART.md）。見た目だけ -----------
-- 数値は Play で ±20% 調整してよい。明るい室内ジム（地下・洞窟・ホラー調にしない）。
Config.LIGHTING = {
	STYLE = "Realistic", -- Enum.LightingStyle.Realistic
	CLOCK_TIME = 14,
	BRIGHTNESS = 2.5,
	AMBIENT = Color3.fromRGB(140, 145, 155),
	OUTDOOR_AMBIENT = Color3.fromRGB(160, 165, 175),
	ENV_DIFFUSE_SCALE = 1,
	ENV_SPECULAR_SCALE = 1,
	-- Atmosphere（薄い・明るい）
	ATMOSPHERE_DENSITY = 0.25,
	ATMOSPHERE_COLOR = Color3.fromRGB(199, 210, 220),
	ATMOSPHERE_DECAY = Color3.fromRGB(120, 130, 145),
	ATMOSPHERE_GLARE = 0,
	ATMOSPHERE_HAZE = 0.5,
	-- GYM-102: 室内の写真のような仕上げ（明るさは保つ。子どもが見やすいことを優先し、強い効果はかけない）
	SHADOW_SOFTNESS = 0.35, -- 影のふちを少しやわらかく
	EXPOSURE = 0.1, -- 全体を少しだけ明るく
	COLOR_CORRECTION = { BRIGHTNESS = 0.02, CONTRAST = 0.1, SATURATION = 0.08, TINT = Color3.fromRGB(255, 252, 246) }, -- わずかに暖かい室内灯
	BLOOM = { INTENSITY = 0.35, SIZE = 24, THRESHOLD = 1.6 }, -- 照明の器具だけが少し光る（白い床が白飛びしない）
}


-- 子ども向けの文面（FR-1.3 の保護者向け看板。公開前に法務・店舗の確認が要る）
Config.PARENT_SIGN_TEXT =
	"【おうちの方へ】このゲームは無料です。チャット・課金・広告はありません。1回は数分で終わり、体を動かす楽しさを知っていただくための体験です。"

-- FR-4.3: Roblox 公式の通報（Report）の案内。メール・URL・外部リンクは出さない
Config.REPORT_SIGN_TEXT =
	"【こまったとき】へんな ことばや こわい あそびを みたら、Roblox の「Report（つうほう）」を つかってね。がめんの ひだりうえの メニューの ボタン → プレイヤーを えらぶ → Report。このスタジオから メールや リンクは だしません。"

-- 「あそびかた」の画面（ひらがな中心・短く）。閉じるボタンつき
Config.HELP_UI = {
	title = "あそびかた",
	lines = {
		"1. リングの そばの みどりの ボタンで モンコンを つける",
		"2. リングに のぼって、パンチ・キック・ハイキックで たたかう。つづけて おすと コンビネーション！",
		"3. ふっとばして リングの そとへ！ ストックは 3 つ",
		"4. ひとりなら コーチと れんしゅう。ふたり いじょうで 3 ぷんの しあい",
		"5. しあいが おわると あたらしい そうびが もらえるよ",
		"6. みんなが「もういちど」を おすと すぐ つぎの しあい！",
		"7. わざは ゲームの なかだけ。ひとに むけて つかわない",
	},
	note = "サンドバッグは「たたく」で たたけるよ！",
}

-- P1-MOTION-003: 見せる技（試合の外で、技の動きだけを見せる。当たらない）。全員が最初から全部使える（解禁なし）
Config.SHOW_MOVES = {
	button = "わざ", -- 右上の小さなボタン
	title = "みせる わざ（あたらないよ）",
	close = "とじる",
	-- 並び順。id は CombatMotionConfig.CLASS_OF にあるものだけ（サーバーの許可リストを兼ねる）
	ORDER = { "jab", "straight", "hook", "uppercut", "lowKick", "middleKick", "teep", "knee", "highKick" },
	-- P1-MOTION-004: つづけて出す技（今ある動きの組み合わせ）。id はこの表の中だけの名前。steps は ORDER にある技
	SEQUENCES = {
		{ id = "oneTwo", name = "ワンツー", steps = { "jab", "straight" } },
		{ id = "oneTwoHook", name = "ワンツー・フック", steps = { "jab", "straight", "hook" } },
		{ id = "shadow", name = "シャドー", steps = { "jab", "straight", "hook", "lowKick", "middleKick" } },
	},
	-- つづけて出すときの、次の技までの間（秒）。技の強さの区分ごと（動きの長さより少し長く）
	STEP_GAP = { jab = 0.36, frontKick = 0.62, smashKick = 0.95 },
	-- P1-MOTION-004: 見せるだけの動き（あいさつ・よろこび）。id は CombatMotionConfig.SHOWS にあるものだけ
	EXTRA = { "bow", "guts", "clap" },
	EXTRA_LOCK = 1.2, -- 秒。見せるだけの動きのあいだは、次を受け付けない（動きの長さ）
	-- P2-WAZA-001: 当てたことのある技の目印（ボタンの名前の前に付ける。色だけに頼らない）。使える・使えないは分けない
	mark = "★",
	hint_default = "★は しあいで あてた わざ",
	-- 技のひとこと（ゲームの中での見た目の説明だけ。本物の打ち方のコツ・スタジオの案内は書かない）
	HINTS = {
		jab = "ジャブ：まえの てを まっすぐ のばす",
		straight = "ストレート：うしろの てを まっすぐ のばす",
		hook = "フック：よこから まわす パンチ",
		uppercut = "アッパー：したから うえへ つきあげる",
		lowKick = "ローキック：ひくく ける",
		middleKick = "ミドルキック：よこから まわして ける",
		teep = "まえげり：あしの うらで まえへ おす",
		knee = "ひざげり：ひざを まえに あげる",
		highKick = "ハイキック：たかく まわして ける",
		oneTwo = "ワンツー：ジャブと ストレートを つづける",
		oneTwoHook = "ワンツー・フック：3 つ つづける",
		shadow = "シャドー：ひとりで わざを つづける",
		bow = "れい：はじめと おわりの あいさつ",
		guts = "ガッツポーズ：やったね！の ポーズ",
		clap = "はくしゅ：ナイス！を おくろう",
	},
	INTERVAL = 0.8, -- 秒。これより短い間隔の連打は捨てる（サーバー・クライアントとも）
}

Config.REPORT_UI = {
	title = "Roblox で つうほう",
	sub = "へんな 人や ことばを 見つけたとき",
	steps = {
		"1. まず おうちの ひとに いってね",
		"2. がめんの ひだりうえの メニューの ボタンを おす",
		"3. Report（つうほう）を えらぶ",
		"4. プレイヤー名と わるかった ことを えらんで おくる",
	},
	note = "このゲームには メールや リンクは ありません。",
}

-- P0-SAFETY-003: 「スタッフに しらせる」（つうほうの案内から、決まった選択肢を 1 つ選ぶと、運営の Slack に知らせる）。
-- **既定は OFF。** ON にする前に、オーナーが HTTP の許可・Secret の登録・保護者向けの説明の確認を済ませる（src/server/ReportNotifyService.luau の冒頭）。
-- 自由に書く欄は作らない。プレイヤーの名前・ID は送らない。
Config.REPORT_NOTIFY = {
	ENABLED = false,
	SECRET_NAME = "SLACK_REPORT_WEBHOOK", -- Creator Hub の Secrets の名前（中身は Slack の Webhook の URL の「/services/」より後ろ）
	URL_PREFIX = "https://hooks.slack.com/services/",
	MENTION = "<!here>", -- Slack のメンション（例: <!here>・<!channel>・<@メンバーの ID>）
	PLAYER_INTERVAL = 60, -- 秒。1 人がつづけて送れる間隔
	PLAYER_MAX = 3, -- 1 人が 1 回の入室で送れる数
	SERVER_MAX_PER_HOUR = 20, -- サーバー全体で 1 時間に送る上限
	-- 選択肢（label: 子どもの画面・staff: Slack に出す運営向けの文）
	REASONS = {
		{ id = "words", label = "へんな なまえや ことばを みた", staff = "へんな名前・ことばを見た" },
		{ id = "target", label = "しつこく ねらわれた", staff = "しつこくねらわれた" },
		{ id = "scary", label = "こわい・いやな ことが あった", staff = "こわい・いやなことがあった" },
		{ id = "other", label = "そのほか こまった", staff = "そのほか困った" },
	},
	open_button = "スタッフに しらせる",
	title = "スタッフに しらせる",
	sub = "あてはまる ものを 1 つ えらんでね",
	note = "なまえは おくらないよ。おうちの ひとにも いってね",
	close = "とじる",
	text_sent = "スタッフに しらせたよ。おうちの ひとにも いってね",
	text_failed = "いまは しらせられなかったよ。Roblox の Report を つかってね",
	text_wait = "すこし まってから もういちど おしてね",
}

-- Cluster 写経（AST-INT-201・Vault 48）。Config.WORLD とは別に足したもの。WORLD は変更していない -----------
-- 座標規則（人間の決定 2026-11-18・本物のジムと左右を合わせる）:
--   Unity/CCK (x, y, z) m -> Roblox ORIGIN + (-x, y, z) / METERS_PER_STUD studs。x の符号だけ反転・z は同じ（-Z がジム正面）。
Config.CCK = {
	METERS_PER_STUD = 0.28, -- 1m ≒ 3.571 studs（48）
	-- GymLobby を置く Roblox 側の原点（図面ベースのジム ORIGIN z=800 と重ならない場所）。SPAWN_HERE=false のときだけ使う
	ORIGIN = Vector3.new(0, 0, 400),
}

Config.WORLD_CLUSTER = {
	-- true（既定・人間の決定 2026-11-18「以前の実装は破棄」）: Cluster のジム（GymLobby）とコライダーを置く。
	-- false: Cluster 版のジムを置かない。GymLobby が ReplicatedStorage.Assets に無いときも置けない（WorldBuilder が warn する）
	ENABLED = true,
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

-- 設計図面から起こしたジム（GYM-002〜・Vault 52/53）。座標: Roblox = ORIGIN + GymPlan.planVector(X, 高さ, Y)（GYM-101: 水平は √2 倍。X=東・Y=南・鏡像なし。正面が -Z）。
-- Config.WORLD_CLUSTER（Cluster 版・x を反転）とは別の規則。置き換えは GYM-005。
Config.GYM_PLAN = {
	-- true（既定）: 図面ベースのジム躯体（GymShell）を ORIGIN に置く。Cluster 版（ORIGIN z=400）と重ならない場所
	ENABLED = true,
	ORIGIN = Vector3.new(0, 0, 800),
	-- true（既定・GYM-005・人間が推奨案で進める指示 2026-11-18）: 図面ベースのジムを遊ぶ場所の中心にする。出現場所がジム（リングの南の床）になり、
	-- FightReady・モンコン台・ふっとび判定の基準がこのジムのリングになる。Cluster 版（WORLD_CLUSTER の ORIGIN z=400）は作らない（コードは残す）。
	-- false にすると Cluster 版のジムが遊ぶ場所になる（旧ロビーは 2026-11-19 に撤去した）
	SPAWN_HERE = true,
	LIGHT_SHADOWS_MAX = 3, -- ジムの影つき SpotLight の上限（モバイル配慮）
}

-- TOWN-001: ジムの外の「ふくおか ミニチュアの まち」（歩いて回れる小さな福岡の街。オーナーの指示 2026-11-23）。
-- 見た目と当たりだけ（遊びのルール・保存・通信には関係しない）。ジムの窓側の扉を開けて、その先に置く（FukuokaTown）。
-- 看板は地名だけ（ひらがな）。実在の店・会社の名前やロゴは出さない
Config.FUKUOKA_TOWN = {
	ENABLED = true, -- false にすると街を作らず、扉も閉じたまま（今までどおりジムだけ）
	SEED = 2026, -- ふつうの建物と山の木の並び（毎回同じ並びになる。変えたら Blender 用の配置データも書き出し直す）
	-- true: Blender で作った見た目（ReplicatedStorage.Assets.FukuokaTown）があれば使い、コードの箱は当たりだけにする。
	-- false か、見た目が place に無いとき: コードの箱と円柱の街をそのまま見せる
	USE_MESHES = true,
	-- TOWN-002: 街のリング（大濠の池に浮かぶ・ジムと同じ試合のしくみ）。座標は街の座標（x = 扉を出て右・z = 扉から前・studs）。
	-- 試合は同時に 1 つだけ（ジムで試合中なら、街のリングは待つ）。false で街のリングを作らない
	RING = {
		ENABLED = true,
		CENTER = { 153, 113 }, -- 池の東側（島と浮見堂・スワンと重ならない。まわりは水）
		HALF = 11.6, -- 池に浮かぶ台の半分の幅（リングの台 22.7 studs 角より少しだけ広い）
		SHORE_X = 168, -- 池の東の散歩道（ここまで橋をかける）
		STAND = { 169.5, 107 }, -- モンコン台（散歩道の上）
		SPECTATOR = { 169.5, 122 }, -- 観戦席（散歩道の上）
		EXIT = { 169.6, 113 }, -- 試合のあとに戻す場所（橋のたもと）
		SIGN = { 171, 113 }, -- 看板
	},
	TEXT = {
		exit = "まちへ おでかけ", -- ジムの中・扉の上
		welcome = "ふくおか ミニチュアの まち",
		guide = "ひだり ＝ はかた\nまっすぐ ＝ てんじん\nみぎ ＝ おおほり・ももち\nずっと おく ＝ だざいふ・ほうまんざん",
		toGym = "スタジオへ もどる",
		hakata = "はかた",
		tenjin = "てんじん",
		west = "おおほり・ももち",
		ohori = "おおほり こうえん",
		momochi = "ももちの はま",
		dazaifu = "だざいふ",
		homan = "ほうまんざん のぼりぐち",
		summit = "ほうまんざんの てっぺん！",
		station = "はかた えき",
		airport = "くうこう",
		market = "おさかな いちば",
		ramen = "ラーメン",
		ring = "池の リング", -- TOWN-002（新しい文言は 5 年生までの漢字を使う）
	},
}

-- P1-MOTION-001: 打撃の入力（docs/COMBAT_MOTION_PLAY.md）。スマホは画面のボタン、パソコンはキー（J・K・L／Z・X・C）と左クリック
Config.INPUT = {
	CLICK_JAB = true, -- 左クリックでジャブ／パンチ（画面のボタンの上でないとき）
}

-- SMASH KICK RING（G1b 凍結・SPEC §8-SMASH）。今回 P1-SMASH-001（モンコン・FightReady）の分だけ。
-- ジャブ・キックの数値・180 秒・ストック 3 などは P1-SMASH-002/003 で足す。
Config.SMASH = {
	-- Idle の文言（S6 凍結「マッチ未開始_タイマー停止」。下線は読みづらいので空白にしている。人間が推奨案を承認 2026-11-18）
	IDLE_TEXT = "マッチ未開始　タイマー停止",
	-- リング近傍 HUD を出す・FightReady を切り替えられる範囲（リング中心からの水平距離 studs）
	READY_RADIUS_STUDS = 28, -- GYM-101: 部屋を √2 倍にしたので 20→28（出現場所からリング中心まで約 20 studs。出てすぐ HUD が出る）
	READY_TOLERANCE_STUDS = 14, -- サーバーは通信のゆれを見込んで、この分だけ遠くても受け付ける（GYM-101: 10→14）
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
		KB_SCALE = 2.26, -- KB の 1 あたりの studs/秒（遊び心地の調整用。凍結値ではない）。GYM-101: リングを √2 倍（中心からふちまで 7.7→約 10.9 studs）にしたので、
		-- 端に届く割合が変わらないよう 1.6→2.26（1.6×√2）に比例させた（オーナー承認 2026-11-23）。KB・ダメージ（S8）は変えない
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
		REMATCH_MIN_SECONDS = 2, -- P1-REMATCH-001: 結果を出してから、この秒数は次を始めない（結果を見る時間）
		REMATCH_INTERVAL = 0.3, -- 「もういちど」「さんぽ」の連打は、この秒数に 1 回だけ受ける（サーバー）
		CHALLENGE_DELAY = 4, -- P2-WAZA-001: 練習が始まってから、コーチがお題を出すまでの秒
		CHALLENGE_REMIND = 45, -- お題がまだなら、この秒数のあとにもう 1 回だけ知らせる
		ABANDON_SECONDS = 5, -- モンコンを着けている人が この秒数 1 人もいなければ、試合・練習をやめて のこり時間を戻す（付け直す人のための待ち）
		PRACTICE_DELAY = 3, -- 1 人でモンコンを着けて、この秒数だれも来なければ、コーチと練習（S4）
		COACH_SPOT_OFFSET = 3.5, -- コーチの立つ位置（マットの中心から東へ・studs）
		COACH_CHECK_INTERVAL = 0.7, -- コーチが立ち位置へ戻る・こちらを向く見張りの間隔（秒）
		CAMERA_HEIGHT = 13, -- 俯瞰カメラの高さ（リング中心から・studs。GYM-101: 9→13。天井 4.5m＝約 16 studs より低く）
		CAMERA_BACK = 27, -- リング中心から南へ離れる距離（studs。GYM-101: 19→27。リングが √2 倍でも画面に収まる・見下ろす角度は今と同じ）
		TICK = 0.25,
	},
	-- 画面の文言（ひらがな中心）。48 の「ようび完了／ひっこうようび」は意味を読み取れないため、下のように解釈した。
	-- 人間が推奨案（この解釈のまま）を承認 2026-11-18。凍結の正しい文言が分かったらここだけを直す
	TEXT = {
		ready_on = "ようい かんりょう！\n（モンコンを つける）",
		ready_off = "ようい やめる\n（モンコンを はずす）",
		ready_on_short = "モンコンを つける", -- 小さい画面用の短い文言（スマホで試合が見えるように・オーナーの指示 2026-11-23）
		ready_off_short = "やめる",
		count = "ようい できた 人：%d 人",
		notice_on = "モンコンを つけたよ！ ようい かんりょう",
		notice_off = "モンコンを はずしたよ",
		notice_far = "リングの ちかくで おしてね",
		notice_other_ring = "今は べつの リングで 試合を しているよ。終わるまで 待ってね", -- TOWN-002: ジムと街のリングで、試合は同時に 1 つだけ（新しい文言は 5 年生までの漢字を使う）
		welcome1 = "ジムへ ようこそ！ リングの そばの みどりの ボタンを おしてみよう",
		welcome1_noprops = "ジムへ ようこそ！ モンコンだいの そばで みどりの ボタンを おしてみよう", -- リング・サンドバッグが無い place 用
		welcome2 = "サンドバッグは「たたく」で たたけるよ！",
		welcome3 = "おうちの かたへの おしらせは うしろの かべに あるよ",
		notice_left = "リングから はなれたので モンコンを はずしたよ",
		notice_busy = "いまは つかえないよ",
		-- P1-SMASH-002（ひらがな・カタカナ中心。相手の名前は出さない）
		gauge = "ふっとび %d%%",
		stocks = "のこり",
		attack_jab = "パンチ", -- P1-MOTION-002: 続けて押すと ジャブ → ストレート → フック → アッパー
		attack_kick = "キック", -- 続けて押すと ローキック → ミドルキック → まえげり。相手がすぐ近くなら ひざげり
		attack_smash = "ハイキック", -- スマッシュ（いちばん強い）
		attack_smash_short = "ハイ", -- 丸いボタン用
		notice_ringout = "リングの そとへ ふっとんだ！ モンコンを つけて もういちど",
		notice_ringout_credit = "ナイス！ リングの そとへ ふっとばしたよ",
		notice_eliminated = "ぜんぶ ふっとんだ！ また ちょうせん しよう",
		notice_need_ready = "モンコンを つけると たたかえるよ",
		-- P1-SMASH-003
		timer = "のこり %d:%02d",
		unlocked = "あたらしい そうび： ", -- 試合を終えて解禁された色（ロッカーで えらべる）
		match_start = "しあい はじまり！ リングに のぼろう",
		practice_start = "コーチと れんしゅう！ リングに のぼろう",
		challenge = "コーチの おだい：%s を あててみよう", -- P2-WAZA-001（%s は技の名前）。できなくても何も起きない
		challenge_clear = "おだい クリア！ ナイス %s！",
		result_title = "ナイスファイト！",
		result_rank = "%d にん ちゅう %d い",
		result_ringouts = "ふっとばした かず：%d",
		record_best = "じこベスト こうしん！", -- P2-RECORD-001: 結果の画面に、じぶんだけに出す 1 行
		record_first = "はじめて %s が あたった！", -- %s は技の名前（CombatMotionConfig.NAMES）
		hilite_mine = "きみの %s で リングの そとへ！", -- P2-HILITE-001: さいごのリングアウトの技（%s は技の名前）。名前は出さない
		hilite_other = "さいごは %s で リングの そとへ！",
		result_again = "もういちど",
		result_walk = "モンコンを はずして さんぽ",
		rematch_wait = "みんなが そろったら すぐ はじまるよ", -- P1-REMATCH-001: 「もういちど」を押して、ほかの人を待っているとき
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
