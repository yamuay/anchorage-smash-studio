-- GODS-SHADOW-001（オーナー 2026-12-27「徘徊している神々は、徘徊しながらシャドウボクシングするようにしてください。
-- ステップを踏みながらパンチやキック、たまに神々同士でスパーリングしているところも機能として増やして。」）:
-- 歩き回る神さま（大きな神さま＝client/TownGiants・小さい神さま＝client/TownMinis）の体の形（関節の回し）を作る。見た目だけ
-- （当たり・HP・サーバーの場所は変えない）。形の数の読み方は GODS-FIGHT-001 の技の形と同じ（ここへ移した）。
-- ・shadow: ステップを踏みながら、ジャブ・ストレート・フック・アッパー・前げり・回しげり・ハイキックを 1 拍ずつ打つ。
--   歩いている間は上の体だけ（パンチ）・止まっている間はキックもまぜて、左右・前後へ小さくステップ。
-- ・spar: 2 体が向き合って、1 拍ごとに打つ側と受ける側をかわる（受ける側はブロック・スウェー・ダッキング・下がる）。
--   どちらの画面でも同じ動きになるよう、拍の番号はサーバーの時刻と 2 体で同じ t0 から数える。
-- 時刻 t は Workspace:GetServerTimeNow()。乱数の表は使わない（番号と拍の数から決まる）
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

GodShadow.POSE_KEYS = { "body", "head", "waist", "armL", "armR", "elbowL", "elbowR", "legL", "legR", "kneeL", "kneeR" }
local POSE_KEYS = GodShadow.POSE_KEYS
local MOVES = GodShadow.MOVES

-- シャドーで打つ技（歩いている間はパンチだけ・止まっている間はキックもまぜる）。stomp（ふみつけ）は子をおそう時だけ
local PUNCHES = { "jab", "jab", "straight", "hook", "uppercut", "straight" }
local ALL = { "jab", "straight", "hook", "uppercut", "jab", "teep", "middleKick", "highKick", "straight", "middleKick" }

-- かまえ（ムエタイのかまえ: 両うでを上げ、あごを引き、左足を少し前・ひざをゆるめる）
local GUARD = {
	armL = GUARD_L, elbowL = EL, armR = GUARD_R, elbowR = ER, head = V(0.1, 0, 0), body = V(-0.04, 0, 0),
	legL = V(0.18, 0, 0), kneeL = V(-0.3, 0, 0), legR = V(-0.12, 0, 0), kneeR = V(-0.25, 0, 0),
}
GodShadow.GUARD = GUARD

-- 受ける側の形（スパー）
local DEFEND = {
	-- ブロック: 両うでを顔の前で高く・あごを引く
	block = { armL = V(1.7, 0, 0.15), elbowL = V(2.3, 0, 0), armR = V(1.7, 0, -0.15), elbowR = V(2.3, 0, 0), head = V(0.25, 0, 0), body = V(-0.1, 0, 0),
		legL = V(0.25, 0, 0), kneeL = V(-0.4, 0, 0), legR = V(-0.1, 0, 0), kneeR = V(-0.35, 0, 0) },
	-- スウェー: うしろへのけぞってよける
	sway = { armL = GUARD_L, elbowL = EL, armR = GUARD_R, elbowR = ER, body = V(0.32, 0, 0), head = V(-0.15, 0, 0),
		legL = V(0.35, 0, 0), kneeL = V(-0.2, 0, 0), legR = V(-0.2, 0, 0), kneeR = V(-0.5, 0, 0), back = 0.05 },
	-- ダッキング: ひざを曲げて体を下げ、横へかわす
	duck = { armL = GUARD_L, elbowL = EL, armR = GUARD_R, elbowR = ER, body = V(-0.3, 0, 0.2), waist = V(0, 0.3, 0),
		legL = V(0.6, 0, 0), kneeL = V(-1.0, 0, 0), legR = V(0.4, 0, 0), kneeR = V(-0.9, 0, 0), drop = 0.1 },
	-- すねで受ける（キックのとき）: 左のひざを上げる
	check = { armL = V(1.4, 0, -0.1), elbowL = V(2.1, 0, 0), armR = V(1.4, 0, 0.1), elbowR = V(2.1, 0, 0), legL = V(1.3, 0, -0.3), kneeL = V(-1.9, 0, 0),
		legR = V(-0.05, 0, 0), kneeR = V(-0.3, 0, 0), body = V(0.05, 0, -0.08) },
}

function GodShadow.ease(u: number): number
	return 1 - (1 - u) * (1 - u)
end
local ease = GodShadow.ease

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

-- 1 拍（0〜1）の中の技の形: かまえ → ためる（c）→ 打ちぬく（h）→ そのまま → かまえへもどる
local function strikeAt(move, u: number)
	if u < 0.22 then
		return blend(GUARD, move.c, ease(u / 0.22))
	elseif u < 0.34 then
		return blend(move.c, move.h, (u - 0.22) / 0.12)
	elseif u < 0.5 then
		return blend(move.h, move.h, 1)
	elseif u < 0.8 then
		return blend(move.h, GUARD, ease((u - 0.5) / 0.3))
	end
	return blend(GUARD, GUARD, 1)
end
GodShadow.HIT_U = 0.34 -- 1 拍の中で打ちぬく時（スパーで受ける側が合わせる）

-- ステップ（左右・前後へ小さくはずむ。足を交互に少し上げる）。k = 0〜1 の強さ
local function addStep(pose, t: number, beat: number, seed: number, k: number)
	local w = 2 * math.pi / beat
	local a = t * w + seed
	local liftL, liftR = math.max(0, math.sin(a)), math.max(0, -math.sin(a))
	pose.legL += V(0.25 * liftL * k, 0, 0)
	pose.kneeL += V(-0.45 * liftL * k, 0, 0)
	pose.legR += V(0.25 * liftR * k, 0, 0)
	pose.kneeR += V(-0.45 * liftR * k, 0, 0)
	pose.body += V(0, 0, math.sin(a) * 0.04 * k)
	pose.hop = math.abs(math.sin(a)) * 0.025 * k -- はずむ高さ（体の高さの割合）
	pose.side = math.sin(t * 0.9 + seed) * 0.06 * k -- 左右のステップ（体の高さの割合）
	pose.fwd = math.sin(t * 1.3 + seed * 1.7) * 0.04 * k -- 前後のステップ
end

-- シャドー: seed は 1 体ずつの番号・beat は 1 拍の秒・walking = 歩いている（パンチだけ・足は呼ぶがわの歩き）
-- かえり値: 形（POSE_KEYS と lunge・drop・hop・side・fwd）
function GodShadow.shadow(seed: number, t: number, beat: number, walking: boolean, rest: number)
	local x = t / beat + (seed * 0.618034) % 1 * 7
	local k = math.floor(x)
	local u = x - k
	local h = hash(seed, k)
	local pose
	if (h % 100) / 100 < rest then
		pose = blend(GUARD, GUARD, 1) -- 1 拍休んで、かまえたままステップ
	else
		local list = if walking then PUNCHES else ALL
		local name = list[h % #list + 1]
		-- 同じ技が 2 拍続いたら、次の技へ（ジャブ・ジャブだけは そのまま＝ワンツーの形）
		if name ~= "jab" and name == list[hash(seed, k - 1) % #list + 1] then
			name = list[(h + 1) % #list + 1]
		end
		pose = strikeAt(MOVES[name], u)
	end
	pose.hop, pose.side, pose.fwd = 0, 0, 0
	if not walking then
		addStep(pose, t, beat, seed, 1)
	end
	return pose
end

-- 走る形（GODS-SHADOW-002）: sw = 足の振り（−1〜1）。うではひじを曲げて足と反対に大きくふる・少し前へかたむく
function GodShadow.run(sw: number)
	local pose = blend(GUARD, GUARD, 0)
	pose.legL, pose.legR = V(sw * 0.8, 0, 0), V(-sw * 0.8, 0, 0)
	pose.kneeL, pose.kneeR = V(-math.max(0, -sw) * 1.1, 0, 0), V(-math.max(0, sw) * 1.1, 0, 0)
	pose.armL, pose.armR = V(-sw * 0.7 + 0.2, 0, -0.1), V(sw * 0.7 + 0.2, 0, 0.1)
	pose.elbowL, pose.elbowR = V(1.3, 0, 0), V(1.3, 0, 0)
	pose.body = V(-0.12, 0, 0)
	pose.hop, pose.side, pose.fwd = 0, 0, 0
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
	local move = MOVES[name]
	local pose
	if (h % 7) == 0 then
		pose = blend(GUARD, GUARD, 1) -- たまに 2 体とも かまえて間合いをはかる
	elseif attacking then
		pose = strikeAt(move, u)
	else
		-- 受ける: 打ちぬく時に合わせて、技に合った受け方へ（キックはすね・パンチはブロック・スウェー・ダッキング）
		local kick = name == "teep" or name == "middleKick" or name == "highKick"
		local d = if kick then (if name == "teep" then DEFEND.sway else DEFEND.check)
			else ({ DEFEND.block, DEFEND.sway, DEFEND.duck })[h % 3 + 1]
		local w
		if u < 0.14 then
			w = 0
		elseif u < GodShadow.HIT_U then
			w = ease((u - 0.14) / (GodShadow.HIT_U - 0.14))
		elseif u < 0.55 then
			w = 1
		else
			w = 1 - ease(math.clamp((u - 0.55) / 0.3, 0, 1))
		end
		pose = blend(GUARD, d, w)
		-- 当たった一しゅん、少しおされる
		if u >= GodShadow.HIT_U and u < GodShadow.HIT_U + 0.12 then
			pose.back += 0.04 * (1 - (u - GodShadow.HIT_U) / 0.12)
		end
	end
	pose.hop, pose.side, pose.fwd = 0, 0, 0
	addStep(pose, t, beat, seed, 0.6)
	pose.side = 0 -- 向き合っている間は横へずれない（前後だけ）
	pose.fwd -= pose.back or 0
	return pose, attacking
end

-- ---- 関節（R15 の Motor6D）へ形をのせる（小さい神さま用。大きな神さまは client/TownGiants が自分でのせる）
local JOINTS = {
	head = "Neck", armL = "LeftShoulder", armR = "RightShoulder", legL = "LeftHip", legR = "RightHip",
	waist = "Waist", elbowL = "LeftElbow", elbowR = "RightElbow", kneeL = "LeftKnee", kneeR = "RightKnee",
}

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
	return out
end

function GodShadow.apply(joints, pose)
	for key, j in pairs(joints) do
		local v = pose and pose[key]
		local rot = if v then CFrame.Angles(v.X, v.Y, v.Z) else CFrame.identity
		if rot ~= j.last then
			j.last = rot
			j.motor.C0 = j.c0 * rot
		end
	end
end

return GodShadow
