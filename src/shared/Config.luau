-- 数値と座標の置き場（両側が読む）。ロジックの真実はここに置かない。
local Config = {}

Config.TITLE = "ANCHORAGE SMASH STUDIO"
Config.NORMAL_WALK_SPEED = 16

-- ミニゲーム（POWER BAG 型）---------------------------------------------
Config.ROUND_SECONDS = 120 -- FR-2.1: 90〜240 秒
Config.COUNTDOWN_SECONDS = 3
Config.GAUGE_PERIOD = 1.5 -- ゲージが 0→1→0 と 1 往復する秒数
Config.HIT_MIN_INTERVAL = 0.22 -- これより早い連打は無視（サーバーで判定）
Config.MAX_LATENCY_COMP = 0.25 -- 通信の遅れの補正の上限（秒）
Config.ZONES = { perfect = 0.09, great = 0.2, good = 0.34 } -- 中心（0.5）からの距離
Config.POINTS = { perfect = 100, great = 60, good = 30, miss = 0 }
Config.COMBO_STEP = 10
Config.COMBO_CAP = 5
Config.CLEAR_SCORE = 1500 -- この点以上でクリア（装備の解禁）
Config.RESULT_IDLE_SECONDS = 30 -- 結果画面を出したまま放っておくと、サンドバッグを空ける

-- 入場シーン ---------------------------------------------------------------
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

-- ワールド（studs）------------------------------------------------------------
Config.WORLD = {
	LOBBY = Vector3.new(0, 0, 72),
	GATES = {
		bag = Vector3.new(-32, 0, 44),
		show = Vector3.new(0, 0, 44),
		locker = Vector3.new(32, 0, 44),
	},
	BAG_STAND_X = -70,
	BAG_X = -74,
	BAG_Z = { 8, 24, 40, 56 },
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

-- ゲージの位置（0〜1）。サーバーの判定と画面の表示が同じ式を使う
function Config.gaugePos(elapsed, period)
	local p = (elapsed / period) % 1
	if p < 0.5 then
		return p * 2
	end
	return (1 - p) * 2
end

-- 子ども向けの文面（FR-1.3 の保護者向け看板。公開前に法務・店舗の確認が要る）
Config.PARENT_SIGN_TEXT =
	"【おうちの方へ】このゲームは無料です。チャット・課金・広告はありません。1回は数分で終わり、体を動かす楽しさを知っていただくための体験です。"

return Config
