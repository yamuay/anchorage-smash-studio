-- P1-MOTION-001 / P1-MOTION-002: 打撃の設定（技の強さの区分・見た目の技・コンビネーション）。キーの割り当ては SmashHud。docs/COMBAT_MOTION_PLAY.md。
-- 強さの区分（technique）は今までどおり 3 つ（jab・frontKick・smashKick）で、ダメージ・ふっとび・届く距離・発生・連打の間隔は
-- Config.SMASH.COMBAT（G1b 凍結 S8）のまま。P1-MOTION-002（オーナーの指示 2026-11-23）で、区分ごとに「見た目の技」（gesture）を増やした:
--   パンチ（jab 区分）    : ジャブ → ストレート → フック → アッパー（続けて押すと順に出る＝コンビネーション）
--   キック（frontKick 区分）: ローキック → ミドルキック → 前蹴り（続けて押すと順に出る）。相手がすぐ近くなら、ひざ蹴り
--   スマッシュ（smashKick 区分）: ハイキック
-- クライアントは入力のあと自分のキャラを先に動かし、サーバーへは (technique, gesture) だけを送る。
-- サーバーは「その gesture がその technique の区分に入っているか」を許可リストで確かめ、当たり・ゲージは technique だけで決める。
local CombatMotionConfig = {}

-- 見た目の技 → 強さの区分（technique）。サーバーの許可リストを兼ねる
CombatMotionConfig.CLASS_OF = {
	jab = "jab",
	straight = "jab",
	hook = "jab",
	uppercut = "jab",
	lowKick = "frontKick",
	middleKick = "frontKick",
	teep = "frontKick", -- 前蹴り（ティープ）
	knee = "frontKick", -- ひざ蹴り
	highKick = "smashKick",
}

-- 区分ごとの「続けて押したときの順番」。COMBO_WINDOW 秒より間があくと最初に戻る
CombatMotionConfig.CHAIN = {
	jab = { "jab", "straight", "hook", "uppercut" },
	frontKick = { "lowKick", "middleKick", "teep" },
	smashKick = { "highKick" },
}

CombatMotionConfig.COMBO_WINDOW = 0.9 -- 秒。前の技からこの時間のうちに押すと、次の技・コンビネーションになる
-- P1-MOTION-005: 技のあと、この秒数だけ構え（ガード）を続けてから、ふだんの立ち方・歩き方へ戻る（見た目だけ）。
-- COMBO_WINDOW より長くして、次の技まで手を下ろさない
CombatMotionConfig.STANCE_HOLD = 1.2
CombatMotionConfig.KNEE_RANGE = 4 -- studs。キックを押したとき、相手（キャラの中心）がこの距離より近ければ、ひざ蹴り

-- 画面に出す技の名前（小 5 までに習う漢字・ひらがな・カタカナ）
CombatMotionConfig.NAMES = {
	jab = "ジャブ",
	straight = "ストレート",
	hook = "フック",
	uppercut = "アッパー",
	lowKick = "ローキック",
	middleKick = "ミドルキック",
	teep = "前げり",
	knee = "ひざげり",
	highKick = "ハイキック",
	-- P1-MOTION-004: 見せるだけの動き
	bow = "礼",
	guts = "ガッツポーズ",
	clap = "はくしゅ",
	-- P2-WAIKRU-001: タイのあいさつと、試合の前の感謝のおどり（かんたんにした形）
	wai = "ワイ",
	waikru = "ワイクルー",
}

-- コンビネーションの名前。直前の技の並び（COMBO_WINDOW 内でつながったもの）の「おしり」が一致したら出す。長いものから調べる
CombatMotionConfig.COMBOS = {
	{ seq = { "jab", "straight", "hook", "uppercut" }, name = "フルコンビネーション！" },
	{ seq = { "jab", "straight", "hook" }, name = "ワンツー・フック！" },
	{ seq = { "jab", "straight", "lowKick" }, name = "ワンツー・ロー！" },
	{ seq = { "jab", "straight", "highKick" }, name = "ワンツー・ハイ！" },
	{ seq = { "jab", "straight", "knee" }, name = "ワンツー・ひざ！" },
	{ seq = { "lowKick", "middleKick", "teep" }, name = "キックコンビネーション！" },
	{ seq = { "jab", "straight" }, name = "ワンツー！" },
	{ seq = { "jab", "highKick" }, name = "ジャブ・ハイ！" },
	{ seq = { "hook", "lowKick" }, name = "フック・ロー！" },
	{ seq = { "lowKick", "highKick" }, name = "ロー・ハイ！" },
}

-- 公開環境で再生するアニメーション素材（オーナー承認 2026-11-23「アニメーションはアップロードしてよいです」）。
-- KeyframeSequenceProvider:RegisterKeyframeSequence の一時 ID は Studio の中でしか使えない（Codex A1 #5）ので、
-- CombatMotionSpecs から作った KeyframeSequence を Animation 素材としてアップロードし、その ID をここに書く。
-- ID が無い動きは、Studio の中だけ一時 ID で再生する（公開環境では動かない＝当たり・画面の表示はそのまま）
CombatMotionConfig.ANIMATION_IDS = {
	-- 技 9 種・足の動き・構え: 2026-11-29 アップロード（P1-MOTION-005・オーナー承認「オッケーです。進めて」・審査 Approved）。
	-- 当たったときの動き: 2026-11-23 アップロード（作成者: オーナーのアカウント・審査 Approved）。元データ: assets/animations/（scripts/gen-animation-models.py で再生成）
	jab = 134791830994301, -- 前の素材 93480393110901
	straight = 84501283098206, -- 前の素材 116749005386403
	hook = 133341496959185, -- 前の素材 125810483316357
	uppercut = 131817572425067, -- 前の素材 113950011718948
	lowKick = 95317041926204, -- 前の素材 118696820174327
	middleKick = 94622495061277, -- 前の素材 106092580782472
	teep = 108105613386882, -- 前の素材 74749880020802
	knee = 71516319046479, -- 前の素材 71641468668744
	highKick = 102389785254044, -- 前の素材 115320133014162
	-- P1-MOTION-005: パンチの足の動きと構え
	jabLegs = 72732411661794,
	straightLegs = 118104879901084,
	hookLegs = 128559528644102,
	uppercutLegs = 110839456799978,
	stance = 107236996656583,
	stanceMove = 102108051063961,
	hitLight = 138997453078138,
	hitHeavy = 114318976520907,
	-- P1-MOTION-004: 見せるだけの動き。2026-11-23 アップロード（オーナー承認「アップロードしてよい」・作成者: オーナーのアカウント・審査 Approved）
	bow = 120148927094975,
	guts = 127183445448835,
	clap = 111148362230064,
	-- P2-WAIKRU-001: 2026-11-29 アップロード（オーナー承認 2026-11-29 17:43 JST「よいです」・作成者: オーナーのアカウント・審査 Approved）
	-- 手の形を直して、同じ日にもう一度アップロード（オーナー承認 17:51 JST「アップロードしてよいです」・審査 Approved）
	wai = 98931571169454, -- 前の素材 80419230852235（手が合わさっていない）
	waikru = 76509394018581, -- 前の素材 87081305190522（手が合わさっていない）
}

-- 区分だけが来たとき（gesture なし）の見た目
CombatMotionConfig.DEFAULT_GESTURE = { jab = "jab", frontKick = "lowKick", smashKick = "highKick" }

-- サーバーが送る見た目だけの動き（攻撃ではない）。当たったとき（軽い・重い）
CombatMotionConfig.REACTIONS = { hitLight = true, hitHeavy = true }

-- P1-MOTION-004: 見せるだけの動き（試合の外の「わざ」パネルから。攻撃の区分を持たない＝試合の技としては受け付けない）
CombatMotionConfig.SHOWS = { bow = true, guts = true, clap = true, wai = true, waikru = true }
-- P2-BOW-001: 試合の始まりと終わりの作法の動き（サーバーだけが出す。見せる技のパネルには出さない）。
-- gloveTouch はアップロード前（ANIMATION_IDS に無い）なので、公開環境では動かず、Studio だけで動く（アップロードはオーナーの承認つきで別に）
CombatMotionConfig.CEREMONY = { gloveTouch = true }

-- 旧い名前（P1-MOTION-001 の Motion）も受け付ける
local LEGACY = { punch = "jab", kick = "middleKick", frontKick = "teep", smashKick = "highKick", guard = "guard" }

-- 動きの名前として正しいか（Motion で届いた名前・自分で再生する名前）。正しい動きの名前を返す（だめなら nil）
function CombatMotionConfig.motionName(value)
	if typeof(value) ~= "string" then
		return nil
	end
	if CombatMotionConfig.CLASS_OF[value] or CombatMotionConfig.REACTIONS[value] or CombatMotionConfig.SHOWS[value] or CombatMotionConfig.CEREMONY[value] then
		return value
	end
	return LEGACY[value]
end

-- サーバーの検証: gesture がその technique の区分に入っているか（nil は既定の見た目）。正しければ使う gesture を返す
function CombatMotionConfig.gestureFor(technique, gesture)
	if gesture == nil then
		return CombatMotionConfig.DEFAULT_GESTURE[technique]
	end
	if typeof(gesture) == "string" and CombatMotionConfig.CLASS_OF[gesture] == technique then
		return gesture
	end
	return nil
end

-- 互換: P1-MOTION-001 の呼び出し（gesture の形だけの検査）
function CombatMotionConfig.isGesture(value)
	return value == nil or (typeof(value) == "string" and CombatMotionConfig.CLASS_OF[value] ~= nil)
end

-- 直前の並び（配列・古い順）から、いちばん長く一致するコンビネーションの名前を返す（なければ nil）
function CombatMotionConfig.comboName(recent)
	local n = #recent
	for _, combo in ipairs(CombatMotionConfig.COMBOS) do
		local m = #combo.seq
		if m <= n then
			local ok = true
			for i = 1, m do
				if recent[n - m + i] ~= combo.seq[i] then
					ok = false
					break
				end
			end
			if ok then
				return combo.name
			end
		end
	end
	return nil
end

return CombatMotionConfig
