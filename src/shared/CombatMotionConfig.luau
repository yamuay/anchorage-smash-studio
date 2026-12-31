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
	-- MOTION-BIO-001: 技・足・構え・のけぞり・吹っ飛び・着地の 22 本を 2026-12-31 にアップロード（オーナー承認 2026-12-01 20:02 JST「studioアップロードは承認するので、本番公開の直前まですべてすすめてください」・審査 Approved）。戻すときは「前の素材」の番号にする
	-- 同じ日、参考動画（ジムのキックメソッド 2 本）に合わせて直した 21 本を上げ直した（landLegs は同じ形なのでそのまま・同じ承認・審査 Approved）
	-- 技 9 種・足の動き・構え: 2026-11-29 アップロード（P1-MOTION-005・オーナー承認「オッケーです。進めて」・審査 Approved）。
	-- 当たったときの動き: 2026-11-23 アップロード（作成者: オーナーのアカウント・審査 Approved）。元データ: assets/animations/（scripts/gen-animation-models.py で再生成）
	jab = 107039795985032, -- 前の素材 109877666109849・その前 134791830994301
	straight = 93448571132690, -- 前の素材 111997273969077・その前 84501283098206
	hook = 123732988472722, -- 前の素材 112724148340004・その前 133341496959185
	uppercut = 122877536928320, -- 前の素材 80067643690449・その前 131817572425067
	lowKick = 117907266634696, -- 前の素材 71976676488497・その前 95317041926204
	middleKick = 136312680872718, -- 前の素材 79890500233751・その前 94622495061277
	teep = 78618326300413, -- 前の素材 77503130047335・その前 108105613386882
	knee = 109362949391092, -- 前の素材 95808975343080・その前 71516319046479
	highKick = 121148815607433, -- 前の素材 129628909907513・その前 102389785254044
	-- P1-MOTION-005: パンチの足の動きと構え
	jabLegs = 110612305191853, -- 前の素材 95623205069369・その前 72732411661794
	straightLegs = 115525263500587, -- 前の素材 133644477507389・その前 118104879901084
	hookLegs = 104726700325878, -- 前の素材 97644463508087・その前 128559528644102
	uppercutLegs = 87184453015349, -- 前の素材 89338563476779・その前 110839456799978
	stance = 122291350959830, -- 前の素材 122117060656849・その前 107236996656583
	stanceMove = 113935098117369, -- 前の素材 118296864342601・その前 102108051063961
	hitLight = 76264733605208, -- 前の素材 105435153264409・その前 138997453078138
	hitHeavy = 71808684445419, -- 前の素材 76875479682082・その前 114318976520907
	-- P1-MOTION-004: 見せるだけの動き。2026-11-23 アップロード（オーナー承認「アップロードしてよい」・作成者: オーナーのアカウント・審査 Approved）
	bow = 120148927094975,
	guts = 127183445448835,
	clap = 111148362230064,
	-- P2-WAIKRU-001: 2026-11-29 アップロード（オーナー承認 2026-11-29 17:43 JST「よいです」・作成者: オーナーのアカウント・審査 Approved）
	-- 手の形を直して、同じ日にもう一度アップロード（オーナー承認 17:51 JST「アップロードしてよいです」・審査 Approved）
	wai = 98931571169454, -- 前の素材 80419230852235（手が合わさっていない）
	waikru = 76509394018581, -- 前の素材 87081305190522（手が合わさっていない）
	-- MOTION-BIO-001: 吹っ飛びと着地（新しい動き）
	flyBack = 87438624913887, -- 前の素材 126703264891531
	flyFront = 130549042045316, -- 前の素材 88690809007322
	flyTuck = 99866074430391, -- 前の素材 99818175226412
	land = 83228017728171, -- 前の素材 102908381610946
	landLegs = 85298452381280,
}

-- 区分だけが来たとき（gesture なし）の見た目
CombatMotionConfig.DEFAULT_GESTURE = { jab = "jab", frontKick = "lowKick", smashKick = "highKick" }

-- サーバーが送る見た目だけの動き（攻撃ではない）。当たったとき（軽い・重い）
-- MOTION-BIO-001: ふっとんでいる間（flyBack = 前から当てられた・flyFront = 後ろから・flyTuck = 回りながら飛ぶ）と、着地してガードへもどる動き（land）
CombatMotionConfig.REACTIONS = { hitLight = true, hitHeavy = true, flyBack = true, flyFront = true, flyTuck = true, land = true }
-- MOTION-BIO-001: 動けない時間がこの秒より短いふっとびは、のけぞり（hitLight・hitHeavy）だけ
CombatMotionConfig.FLY_MIN_STUN = 0.35
-- MOTION-BIO-001: 技の長さ（秒。scripts/combat_motion_poses.py と同じ）
CombatMotionConfig.LENGTH = { jab = 0.3, straight = 0.32, hook = 0.33, uppercut = 0.34, lowKick = 0.5, middleKick = 0.55, teep = 0.5, knee = 0.45, highKick = 0.9 }
-- MOTION-BIO-001: 打つ時の手足の直し（client/CombatIK。見た目だけ）。ENABLED = false で動きのデータのまま
CombatMotionConfig.IK = {
	ENABLED = true,
	DIST = 90, -- カメラからこの studs の中の体だけ
	MAX = 4, -- 自分のほかに、一度に直す体の数
	SCALE_MAX = 2, -- これより大きい体（13 倍など）は使わない（床のでこぼこが体に比べて小さい）
	FOOT = 0.9, -- 床に付けた足を止める強さ（0〜1）
	AIM = 0.4, -- 手足の先を相手へよせる強さ（0〜1）
	AIM_WINDOW = 0.07, -- 当たる秒の前後、この秒だけ
	AIM_RANGE = 6, -- 相手をさがす遠さ（studs）
	REACH = 3.2, -- 肩・ももから相手まで、これより遠ければよせない（studs）
}

-- P1-MOTION-004: 見せるだけの動き（試合の外の「わざ」パネルから。攻撃の区分を持たない＝試合の技としては受け付けない）
CombatMotionConfig.SHOWS = { bow = true, guts = true, clap = true, wai = true, waikru = true }
-- P2-BOW-001: 試合の始まりと終わりの作法の動き（サーバーだけが出す。見せる技のパネルには出さない）。
-- gloveTouch はアップロード前（ANIMATION_IDS に無い）なので、公開環境では動かず、Studio だけで動く（アップロードはオーナーの承認つきで別に）
CombatMotionConfig.CEREMONY = { gloveTouch = true }

-- MOTION-BIO-001: 前の動きからのつなぎの秒。技は速く、ふっとび・着地はなめらかに
local FADES = { hitLight = 0.05, hitHeavy = 0.05, flyBack = 0.06, flyFront = 0.06, flyTuck = 0.06, land = 0.1 }
function CombatMotionConfig.fadeOf(name)
	return FADES[name] or 0.04
end

-- MOTION-BIO-001: 着地の動き（land）は足が床に着いてから流す。長くて LAND_WAIT 秒待ち、まだ空中なら飛ぶ動き（FLYING）を止めるだけにする
CombatMotionConfig.LAND_WAIT = 0.6
CombatMotionConfig.FLYING = { "flyBack", "flyFront", "flyTuck" }

-- 足が床に着いているか。下へのレイだけで見る（FloorMaterial は、体を動かした直後は 1.4 studs 浮いていても床と返した・Studio で確認）
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
floorParams.RespectCanCollide = true
function CombatMotionConfig.onFloor(char, humanoid, root)
	floorParams.FilterDescendantsInstances = { char }
	floorParams.CollisionGroup = root.CollisionGroup
	-- 足元までの長さ＋少しの誤差（大きな体でも 0.6 studs まで）。それより下の床は、まだ着いていない
	local reach = root.Size.Y / 2 + humanoid.HipHeight + math.min(0.15 * char:GetScale(), 0.6)
	return workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), floorParams) ~= nil
end

-- 足が床に着くまで待つ。着いたら true・LAND_WAIT 秒たっても空中なら false・valid() が false になったら（次の動きが来た・体が消えた）nil
function CombatMotionConfig.waitForFloor(char, humanoid, root, valid)
	local t0 = os.clock()
	while valid() and char.Parent and root.Parent do
		if CombatMotionConfig.onFloor(char, humanoid, root) then
			return true
		elseif os.clock() - t0 >= CombatMotionConfig.LAND_WAIT then
			return false
		end
		task.wait()
	end
	return nil
end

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
