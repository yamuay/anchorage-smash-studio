-- GODS-SHADOW-001（オーナー 2026-12-27「徘徊している神々は、徘徊しながらシャドウボクシングするようにしてください。
-- ステップを踏みながらパンチやキック、たまに神々同士でスパーリングしているところも機能として増やして。」）:
-- 歩き回る神さま（大きな神さま＝client/TownGiants・小さい神さま＝client/TownMinis）の体の形（関節の回し）を作る。見た目だけ
-- （当たり・HP・サーバーの場所は変えない）。形の数の読み方は GODS-FIGHT-001 の技の形と同じ（ここへ移した）。
-- ・shadow: ステップを踏みながら、ジャブ・ストレート・フック・アッパー・前げり・回しげり・ハイキックを 1 拍ずつ打つ。
--   歩いている間は上の体だけ（パンチ）・止まっている間はキックもまぜて、左右・前後へ小さくステップ。
-- ・spar: 2 体が向き合って、1 拍ごとに打つ側と受ける側をかわる（受ける側はブロック・スウェー・ダッキング・下がる）。
--   どちらの画面でも同じ動きになるよう、拍の番号はサーバーの時刻と 2 体で同じ t0 から数える。
-- 時刻 t は Workspace:GetServerTimeNow()。乱数の表は使わない（番号と拍の数から決まる）
-- MOTION-BIO-001（オーナー 2026-12-31「パンチやキックのエモートや吹っ飛びも敵味方関係なく…ブラッシュアップ」）: 技・受け方・のけぞり・
--   ふっとび・着地の形は、プレイヤーと同じ動きのデータ（client/MotionClips）から取る。足 → 腰 → 胸 → 手足の順に動き、床に付けた足はすべらず、
--   終わりは必ずかまえ（ガード）にもどる。ステップは、片足ずつ上げて運ぶ（立っている足は地面の同じ所に残る）
local MotionClips = require(script.Parent.MotionClips)

local GodShadow = {}

local V = Vector3.new

-- ---- 技の形（ラジアン。x = 前へ上げる〔ひざは −で曲げる〕・y = こしをひねる〔+で左へ〕・z = 横へ開く〔右の手足は +〕）
-- c = かまえ・h = 打ちぬいた形。lunge = 打つときに前へ出る（体の高さの割合）・drop = 体を下げる（体の高さの割合）
-- 体（body）の x は +でのけぞる・−で前へ。z は +で左へかたむく
local GUARD_L, GUARD_R = V(1.1, 0, -0.15), V(1.1, 0, 0.15) -- かまえた両うで（ひじは EL/ER）
local EL, ER = V(1.7, 0, 0), V(1.7, 0, 0)
GodShadow.GUARD_L, GodShadow.GUARD_R, GodShadow.EL, GodShadow.ER = GUARD_L, GUARD_R, EL, ER

GodShadow.MOVES = {
	jab = {
		c = { armL = V(1.25, 0, -0.1), elbowL = V(1.4, 0, 0), armR = GUARD_R, elbowR = ER, waist = V(0, -0.15, 0), body = V(0.06, 0, 0) },
		h = { armL = V(1.55, 0, 0.05), elbowL = V(0.05, 0, 0), armR = GUARD_R, elbowR = ER, waist = V(0, -0.45, 0), body = V(-0.12, 0, 0), lunge = 0.1 },
	},
	straight = {
		c = { armL = GUARD_L, elbowL = EL, armR = V(0.9, 0, 0.2), elbowR = V(1.9, 0, 0), waist = V(0, -0.35, 0), body = V(0.08, 0, 0) },
		h = { armL = GUARD_L, elbowL = EL, armR = V(1.55, 0, -0.05), elbowR = V(0.05, 0, 0), waist = V(0, 0.55, 0), body = V(-0.18, 0, 0), lunge = 0.16 },
	},
	hook = {
		c = { armL = GUARD_L, elbowL = EL, armR = V(0.3, 0, 1.3), elbowR = V(1.5, 0, 0), waist = V(0, -0.6, 0), body = V(0.04, 0, -0.08) },
		h = { armL = GUARD_L, elbowL = EL, armR = V(0.5, 0, 1.4), elbowR = V(1.5, 0, 0), waist = V(0, 0.8, 0), body = V(-0.1, 0, 0.1), lunge = 0.08 },
	},
	uppercut = {
		c = { armL = GUARD_L, elbowL = EL, armR = V(0.2, 0, 0.15), elbowR = V(1.9, 0, 0), waist = V(0, -0.3, 0), body = V(-0.25, 0, 0),
			legL = V(0.35, 0, 0), legR = V(0.35, 0, 0), kneeL = V(-0.7, 0, 0), kneeR = V(-0.7, 0, 0), drop = 0.08 },
		h = { armL = GUARD_L, elbowL = EL, armR = V(2.7, 0, 0.1), elbowR = V(0.8, 0, 0), waist = V(0, 0.45, 0), body = V(0.18, 0, 0), lunge = 0.06 },
	},
	teep = {
		c = { armL = GUARD_L, elbowL = EL, armR = GUARD_R, elbowR = ER, legR = V(1.5, 0, 0), kneeR = V(-1.8, 0, 0), body = V(0.15, 0, 0) },
		h = { armL = V(0.5, 0, -0.5), elbowL = V(0.6, 0, 0), armR = V(0.3, 0, 0.6), elbowR = V(0.6, 0, 0), legR = V(1.6, 0, 0), kneeR = V(-0.05, 0, 0),
			body = V(0.35, 0, 0), lunge = 0.14 },
	},
	middleKick = {
		c = { armL = GUARD_L, elbowL = EL, armR = GUARD_R, elbowR = ER, legR = V(0.9, 0, 0.5), kneeR = V(-1.7, 0, 0), waist = V(0, 0.2, 0), body = V(0, 0, 0.15) },
		-- Studio で、真横へ上げるだけでは技が分からなかった → こしを回して前横へけり出す回しげりの形に
		h = { armL = V(1.2, 0, -0.3), elbowL = EL, armR = V(0.2, 0, 0.5), elbowR = V(0.3, 0, 0), legR = V(0.9, 0, 1.25), kneeR = V(-0.1, 0, 0),
			waist = V(0, -0.3, 0), body = V(0, 0.6, 0.3), lunge = 0.08 },
	},
	highKick = {
		c = { armL = GUARD_L, elbowL = EL, armR = GUARD_R, elbowR = ER, legR = V(1.0, 0, 0.7), kneeR = V(-1.9, 0, 0), waist = V(0, 0.25, 0), body = V(0, 0, 0.25) },
		-- Studio で、足が頭の横で体にかくれて見えなかった → 前横へ高くけり出す
		h = { armL = V(1.2, 0, -0.3), elbowL = EL, armR = V(0.1, 0, 0.7), elbowR = V(0.3, 0, 0), legR = V(1.1, 0, 1.5), kneeR = V(-0.05, 0, 0),
			waist = V(0, -0.35, 0), body = V(0, 0.7, 0.5), lunge = 0.06 },
	},
	stomp = {
		c = { armL = V(0.4, 0, -1.1), armR = V(0.4, 0, 1.1), legR = V(1.4, 0, 0), kneeR = V(-1.5, 0, 0), body = V(0.16, 0, 0) },
		h = { armL = V(0.2, 0, -0.6), armR = V(0.2, 0, 0.6), legR = V(0.1, 0, 0), kneeR = V(-0.1, 0, 0), kneeL = V(-0.5, 0, 0), legL = V(0.25, 0, 0),
			body = V(-0.12, 0, 0), drop = 0.06 },
	},
}

GodShadow.POSE_KEYS = { "body", "head", "waist", "armL", "armR", "elbowL", "elbowR", "legL", "legR", "kneeL", "kneeR", "hip", "footL", "footR", "hipPos" }
local POSE_KEYS = GodShadow.POSE_KEYS
local MOVES = GodShadow.MOVES

-- シャドーで打つ技（歩いている間はパンチだけ・止まっている間はキックもまぜる）。stomp（ふみつけ）は子をおそう時だけ
local PUNCHES = { "jab", "jab", "straight", "hook", "uppercut", "straight" }
local ALL = { "jab", "straight", "hook", "uppercut", "jab", "teep", "middleKick", "highKick", "straight", "middleKick" }

-- かまえ（ムエタイのかまえ）。プレイヤーの構えと同じ形。使う側が書きかえるので、毎回新しい表をもらう
function GodShadow.guard()
	return MotionClips.sample("stance", 0)
end
local guard = GodShadow.guard

function GodShadow.ease(u: number): number
	return 1 - (1 - u) * (1 - u)
end
local ease = GodShadow.ease
local function smooth(u: number): number
	return u * u * (3 - 2 * u)
end

-- 2 つの形の間（k = 0〜1）。ない所は 0（ふつうの形）
function GodShadow.blend(a, b, k: number)
	local out = {}
	for _, key in ipairs(POSE_KEYS) do
		local va, vb = a[key] or Vector3.zero, b[key] or Vector3.zero
		out[key] = va:Lerp(vb, k)
	end
	out.lunge = (a.lunge or 0) + ((b.lunge or 0) - (a.lunge or 0)) * k
	out.drop = (a.drop or 0) + ((b.drop or 0) - (a.drop or 0)) * k
	out.back = (a.back or 0) + ((b.back or 0) - (a.back or 0)) * k
	return out
end
local blend = GodShadow.blend

local function hash(a: number, b: number): number
	return (a * 7919 + b * 104729 + 13) % 9973
end

-- つなぎ（MOTION-BIO-001）: 2 つの形の間を、体のまん中に近い関節から先に動かす（腰・足 → 胸 → 頭・肩 → ひじ）。k = 0〜1
local LAG = { waist = 0.12, head = 0.25, armL = 0.25, armR = 0.25, elbowL = 0.35, elbowR = 0.35 }
function GodShadow.chain(a, b, k: number)
	local out = {}
	for _, key in ipairs(POSE_KEYS) do
		local lag = LAG[key] or 0
		local w = smooth(math.clamp((k - lag) / 0.65, 0, 1))
		out[key] = (a[key] or Vector3.zero):Lerp(b[key] or Vector3.zero, w)
	end
	local w = smooth(math.clamp(k, 0, 1))
	out.lunge = (a.lunge or 0) + ((b.lunge or 0) - (a.lunge or 0)) * w
	out.drop = (a.drop or 0) + ((b.drop or 0) - (a.drop or 0)) * w
	out.back = 0
	return out
end

-- 技ごとの動きの時刻（秒。scripts/combat_motion_poses.py の CHAIN と同じ）: load = ためた所・hit = 当たる所・follow = ふりぬいた所
local TIMES = {
	jab = { load = 0.02, hit = 0.08, follow = 0.12 }, straight = { load = 0.02, hit = 0.08, follow = 0.13 },
	hook = { load = 0.02, hit = 0.08, follow = 0.14 }, uppercut = { load = 0.02, hit = 0.08, follow = 0.15 },
	teep = { load = 0.08, hit = 0.15, follow = 0.22 }, middleKick = { load = 0.07, hit = 0.15, follow = 0.21 },
	highKick = { load = 0.18, hit = 0.3, follow = 0.37 }, stomp = { load = 0.2, hit = 0.3, follow = 0.4 },
}

local function between(a: number, b: number, u: number): number
	return a + (b - a) * math.clamp(u, 0, 1)
end

-- 1 拍（0〜1）の中の技の形: かまえ → ためる → 打ちぬく（HIT_U）→ ふりぬく → ガードへもどる
local function strikeAt(name: string, u: number)
	local c = TIMES[name]
	local t
	if u < 0.22 then
		t = between(0, c.load, u / 0.22)
	elseif u < 0.34 then
		t = between(c.load, c.hit, (u - 0.22) / 0.12)
	elseif u < 0.46 then
		t = between(c.hit, c.follow, (u - 0.34) / 0.12)
	else
		t = between(c.follow, MotionClips.length(name), (u - 0.46) / 0.36)
	end
	return MotionClips.sample(name, t)
end
GodShadow.HIT_U = 0.34 -- 1 拍の中で打ちぬく時（スパーで受ける側が合わせる）

-- 足を 1 歩ずつ運ぶ（MOTION-BIO-001）: 体が（side, fwd）だけ動く間の、v = 0〜1 の形。はじめに左足・つぎに右足を上げて運び、
-- 立っている足は地面の同じ所に残す（すべらない）。side・fwd は体の高さの割合。かえり値 = 体が進んだ割合
local LEG_K = 0.36 -- 体の高さのうち、脚の長さの割合
function GodShadow.stepLegs(pose, v: number, side: number, fwd: number): number
	local moved = smooth(v)
	local yaw = if pose.hip then pose.hip.Y else 0
	local cos, sin = math.cos(yaw), math.sin(yaw)
	for _, foot in ipairs({ "L", "R" }) do
		local w = math.clamp(if foot == "L" then v * 2 else v * 2 - 1, 0, 1)
		local left = smooth(w) - moved -- 体から見た足のずれ（+ = 進む向きに前）
		local s, f = side * left / LEG_K, fwd * left / LEG_K
		local lift = math.sin(w * math.pi)
		-- 腰の回りの分をもどして、ももを前後（x）と左右（z）へふる
		pose["leg" .. foot] += V(f * cos - s * sin + 0.22 * lift, 0, s * cos + f * sin)
		pose["knee" .. foot] -= V(0.4 * lift, 0, 0)
		pose["foot" .. foot] += V(0.18 * lift, 0, 0)
	end
	return moved
end

-- ステップ: 拍ごとに立つ所を少し変える（seed と拍の番号から決まる）。from〜to（拍の中の割合）の間だけ足を運び、技の間は両足を付けたまま
local function footwork(pose, k: number, u: number, seed: number, from: number, to: number, width: number, depth: number)
	local function spot(i: number): (number, number)
		return ((hash(seed + 17, i) % 100) / 99 - 0.5) * width, ((hash(seed + 53, i) % 100) / 99 - 0.5) * depth
	end
	local s0, f0 = spot(k)
	local s1, f1 = spot(k + 1)
	local v = math.clamp((u - from) / (to - from), 0, 1)
	local moved = if v > 0 and v < 1 then GodShadow.stepLegs(pose, v, s1 - s0, f1 - f0) else v
	pose.side, pose.fwd = s0 + (s1 - s0) * moved, f0 + (f1 - f0) * moved
	pose.hop = 0
end

-- 上の体だけ（歩きながら打つ時）: 腰は正面を向け、腰の回りは胸へうつす。足は呼ぶ側の歩き（gait）
local function upperOnly(pose)
	local h, w = pose.hip, pose.waist
	local x, y, z = (CFrame.Angles(h.X, h.Y, h.Z) * CFrame.Angles(w.X, w.Y, w.Z)):ToEulerAnglesXYZ()
	pose.waist = V(x, math.clamp(y, -0.9, 0.9), z)
	pose.hip, pose.hipPos = Vector3.zero, Vector3.zero
	for _, key in ipairs({ "legL", "legR", "kneeL", "kneeR", "footL", "footR" }) do
		pose[key] = Vector3.zero
	end
	return pose
end

-- 歩き・走りの足（MOTION-BIO-001）: ph = 足の番（ラジアン）・amp = ももの振り（ラジアン）。前へ運ぶ足だけひざを曲げ、付けている足はのばす。
-- 足首は、足のうらが地面に平らになるようにもどす。腰は足と反対の肩が前へ出るように少し回す
function GodShadow.gait(pose, ph: number, amp: number, bend: number)
	for _, foot in ipairs({ "L", "R" }) do
		local a = if foot == "L" then ph else ph + math.pi
		local leg = math.sin(a) * amp
		local swing = math.max(0, math.cos(a)) -- ももが前へ動いている間 = 運んでいる足
		local knee = -0.12 - swing * bend
		pose["leg" .. foot] = V(leg + swing * bend * 0.35, 0, 0)
		pose["knee" .. foot] = V(knee, 0, 0)
		pose["foot" .. foot] = V(math.clamp(-(leg + swing * bend * 0.35 + knee) * (1 - swing * 0.5), -0.7, 0.7), 0, 0)
	end
	pose.hip = V(0, -math.sin(ph) * 0.12, 0)
end

-- シャドー: seed は 1 体ずつの番号・beat は 1 拍の秒・walking = 歩いている（パンチだけ・足は呼ぶがわの歩き）
-- inPlace = 立つ所を呼ぶ側が決める（side・fwd を使わない。足は その場ふみ）
-- かえり値: 形（POSE_KEYS と lunge・drop・hop・side・fwd）
function GodShadow.shadow(seed: number, t: number, beat: number, walking: boolean, rest: number, inPlace: boolean?)
	local x = t / beat + (seed * 0.618034) % 1 * 7
	local k = math.floor(x)
	local u = x - k
	local h = hash(seed, k)
	local resting = (h % 100) / 100 < rest
	local pose
	if resting then
		pose = MotionClips.sample("stance", u * MotionClips.length("stance")) -- 1 拍休んで、かまえたままステップ
	else
		local list = if walking then PUNCHES else ALL
		local name = list[h % #list + 1]
		-- 同じ技が 2 拍続いたら、次の技へ（ジャブ・ジャブだけは そのまま＝ワンツーの形）
		if name ~= "jab" and name == list[hash(seed, k - 1) % #list + 1] then
			name = list[(h + 1) % #list + 1]
		end
		pose = strikeAt(name, u)
	end
	pose.hop, pose.side, pose.fwd = 0, 0, 0
	if walking then
		upperOnly(pose)
	else
		local wide = if inPlace then 0 else 1
		footwork(pose, k, u, seed, if resting then 0.15 else 0.82, if resting then 0.85 else 1, 0.12 * wide, 0.08 * wide)
	end
	return pose
end

-- 走る形（GODS-SHADOW-002）: ph = 足の番（ラジアン）。うではひじを曲げて足と反対に大きくふる・少し前へかたむく
function GodShadow.run(ph: number)
	local sw = math.sin(ph)
	local pose = { body = V(-0.12, 0, 0), head = V(0.08, 0, 0), hipPos = Vector3.zero, lunge = 0, drop = 0, back = 0, hop = 0, side = 0, fwd = 0 }
	GodShadow.gait(pose, ph, 0.8, 1.1)
	pose.waist = V(0, sw * 0.3, 0) -- 胸は腰と反対に回る（左足が前の時、右の肩が前）
	pose.armL, pose.armR = V(-sw * 0.7 + 0.2, 0, -0.1), V(sw * 0.7 + 0.2, 0, 0.1)
	pose.elbowL, pose.elbowR = V(1.3, 0, 0), V(1.3, 0, 0)
	return pose
end

-- スパー: t0 = 2 体で同じ始まりの時刻・first = 先に打つがわ・pair = 2 体で同じ番号（技のえらび方をそろえる）
-- かえり値: 形（shadow と同じ）と、打つがわなら true
function GodShadow.spar(t: number, t0: number, first: boolean, pair: number, beat: number, seed: number)
	local x = math.max(0, t - t0) / beat
	local k = math.floor(x)
	local u = x - k
	local attacking = (k % 2 == 0) == first
	local h = hash(pair, k)
	local name = ALL[h % #ALL + 1]
	local pose
	if (h % 7) == 0 then
		pose = MotionClips.sample("stance", u * MotionClips.length("stance")) -- たまに 2 体とも かまえて間合いをはかる
	elseif attacking then
		pose = strikeAt(name, u)
	else
		-- 受ける: 打ちぬく時に合わせて、技に合った受け方へ（キックはすね・パンチはブロック・スウェー・ダッキング）→ ガードへもどる
		local kick = name == "teep" or name == "middleKick" or name == "highKick"
		local d = if kick then (if name == "teep" then "sway" else "check") else ({ "block", "sway", "duck" })[h % 3 + 1]
		local dt
		if u < 0.14 then
			dt = 0
		elseif u < GodShadow.HIT_U then
			dt = between(0, 0.15, (u - 0.14) / (GodShadow.HIT_U - 0.14))
		elseif u < 0.55 then
			dt = between(0.15, 0.3, (u - GodShadow.HIT_U) / (0.55 - GodShadow.HIT_U))
		else
			dt = between(0.3, 0.5, (u - 0.55) / 0.27)
		end
		pose = MotionClips.sample(d, dt)
		-- 当たった一しゅん、胸がおされて、すぐもどる（足は付けたまま）
		if u >= GodShadow.HIT_U and u < GodShadow.HIT_U + 0.14 then
			local w = math.sin((u - GodShadow.HIT_U) / 0.14 * math.pi)
			pose.waist += V(0.12 * w, 0, 0)
			pose.head -= V(0.08 * w, 0, 0)
		end
	end
	-- 向き合っている間は横へずれない（前後だけ）
	footwork(pose, k, u, seed, 0.82, 1, 0, 0.05)
	return pose, attacking
end

-- ---- 大きな神さまの技（MOTION-BIO-001）。合図の間（load）→ 打ちぬく → ふりぬく → ガードへもどる
-- 合図は「来るぞ」が遠くから分かるように、うでと胸だけ MOVES の大きなため（c）へよせる（足は付けたまま）
local LOAD_K = 0.6
function GodShadow.load(name: string, u: number)
	local c = TIMES[name]
	local pose = MotionClips.sample(name, c.load * u)
	local move = MOVES[name]
	if move then
		for _, key in ipairs({ "armL", "armR", "elbowL", "elbowR", "waist" }) do
			if move.c[key] then
				pose[key] = pose[key]:Lerp(move.c[key], LOAD_K * u)
			end
		end
	end
	return pose
end

-- 打ったあと: since = 打ちはじめからの秒。snap 秒で打ちぬき、hold 秒までふりぬき、back 秒かけてガードへ
function GodShadow.release(name: string, since: number, snap: number, hold: number, back: number)
	local c = TIMES[name]
	if since < snap then
		local u = since / snap
		return GodShadow.chain(GodShadow.load(name, 1), MotionClips.sample(name, between(c.load, c.hit, u)), math.min(1, u * 1.3))
	elseif since < hold then
		return MotionClips.sample(name, between(c.hit, c.follow, (since - snap) / math.max(hold - snap, 0.01)))
	end
	return MotionClips.sample(name, between(c.follow, MotionClips.length(name), (since - hold) / math.max(back, 0.01)))
end
function GodShadow.canStrike(name: any): boolean
	return typeof(name) == "string" and TIMES[name] ~= nil
end

-- ---- 関節（R15 の Motor6D）へ形をのせる（小さい神さま用。大きな神さまは client/TownGiants が自分でのせる）
local JOINTS = {
	head = "Neck", armL = "LeftShoulder", armR = "RightShoulder", legL = "LeftHip", legR = "RightHip",
	waist = "Waist", elbowL = "LeftElbow", elbowR = "RightElbow", kneeL = "LeftKnee", kneeR = "RightKnee",
	hip = "Root", footL = "LeftAnkle", footR = "RightAnkle", -- MOTION-BIO-001: 腰を回す・足首で足のうらを平らにする
}

-- MOTION-BIO-001: この体の脚の長さが、動きのデータの R15 の何倍か（腰のずれ hipPos をのばす数）。関節が足りない体は nil（hipPos を使わない）
function GodShadow.legScale(find: (string) -> Motor6D?): number?
	local hip, knee, ankle = find("LeftHip"), find("LeftKnee"), find("LeftAnkle")
	if not (hip and knee and ankle) then
		return nil
	end
	local leg = (knee.C0.Position - hip.C1.Position).Magnitude + (ankle.C0.Position - knee.C1.Position).Magnitude
	return leg / MotionClips.LEG
end

-- 体（Model）の関節を集める: { [組] = { motor, c0, last } }。見本にない関節は入らない（何もしない）
function GodShadow.jointsOf(model: Model)
	local byName = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") then
			byName[d.Name] = d
		end
	end
	local out = {}
	for key, name in pairs(JOINTS) do
		local m = byName[name]
		if m then
			out[key] = { motor = m, c0 = m.C0, last = CFrame.identity }
		end
	end
	if out.hip then
		out.hip.scale = GodShadow.legScale(function(name)
			return byName[name]
		end)
	end
	return out
end

function GodShadow.apply(joints, pose)
	for key, j in pairs(joints) do
		local v = pose and pose[key]
		local rot = if v then CFrame.Angles(v.X, v.Y, v.Z) else CFrame.identity
		if j.scale and pose and pose.hipPos then
			rot += pose.hipPos * j.scale
		end
		if rot ~= j.last then
			j.last = rot
			j.motor.C0 = j.c0 * rot
		end
	end
end

return GodShadow
