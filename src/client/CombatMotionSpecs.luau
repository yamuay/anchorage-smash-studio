-- P1-MOTION-002: キックボクシングの技ごとの動き（キーフレーム）。見た目だけ。CombatMotion が KeyframeSequence にして再生する。
-- 打撃と構えは CombatMotionStrikes.luau に分けた（P1-MOTION-005）。ここには、当たったときの動きと見せるだけの動きがある。
-- 書き方: frames = { { 秒, { 部品名 = { X, Y, Z（度） }, ... } }, ... }。最初と最後は休め（{}）。
-- 角度は R15 の関節の回転（CFrame.Angles）。Studio で手足の位置を測って確かめた向き（2026-11-23）:
-- 腕・脚の X+ は前へ振る・右の手足の Z+ は外（右）へ開く・左の手足は Z- で外へ・UpperTorso/LowerTorso の Y+ は右の腰・肩が前へ出るひねり・
-- 胴の X+ は後ろへ反る（X- は前かがみ）・頭の X+ はあごを上げる・LowerArm の X+ はひじを曲げる・LowerLeg の X- はひざを曲げる。オーソドックス（左足・左手が前）で作る。
-- 強い技が当たる瞬間（いちばん伸びたところ）は Config.SMASH.COMBAT.WINDUP（ジャブ 0.08・キック 0.15・スマッシュ 0.3 秒）に合わせ、
-- 長さは連打の間隔（COOLDOWN: 0.35・0.6・1.0 秒）より短くする（動きのほうを凍結値に合わせる）。
-- 子ども向け: 頭を強く打つ見た目にしない（当たる瞬間の止めは短く、すぐ戻す）。ひじ打ちは入れない。

-- 両手を顔の前に上げた「構え」（ガードの形）。技の間、使わない側の手はこの形
local GUARD_L = { LeftUpperArm = { 55, 0, 10 }, LeftLowerArm = { 105, 0, 0 } }
local GUARD_R = { RightUpperArm = { 55, 0, -10 }, RightLowerArm = { 105, 0, 0 } }

local function merge(...)
	local out = {}
	for _, t in ipairs({ ... }) do
		for k, v in pairs(t) do
			out[k] = v
		end
	end
	return out
end

local S = {}

-- P1-MOTION-005: パンチ 4 種・キック 5 種・構えは CombatMotionStrikes.luau（scripts/combat_motion_poses.py が書き出す）
for name, spec in pairs(require(script.Parent.CombatMotionStrikes)) do S[name] = spec end

-- 当たったとき（見た目だけ）。コミカルに、こわくない形
S.hitLight = {
	length = 0.35,
	frames = {
		{ 0, {} },
		{ 0.06, { UpperTorso = { 18, 0, 0 }, Head = { 12, 0, 0 }, LeftUpperArm = { 30, 0, -25 }, RightUpperArm = { 30, 0, 25 } } },
		{ 0.35, {} },
	},
}

S.hitHeavy = {
	length = 0.6,
	frames = {
		{ 0, {} },
		{ 0.08, { UpperTorso = { 30, 0, 0 }, LowerTorso = { 10, 0, 0 }, Head = { 15, 0, 0 }, LeftUpperArm = { 150, 0, -35 }, RightUpperArm = { 150, 0, 35 }, LeftUpperLeg = { 25, 0, 0 }, RightUpperLeg = { 35, 0, 0 } } },
		{ 0.35, { UpperTorso = { 18, 0, 0 }, Head = { 8, 0, 0 }, LeftUpperArm = { 120, 0, -30 }, RightUpperArm = { 120, 0, 30 } } },
		{ 0.6, {} },
	},
}

-- P1-MOTION-004: 見せるだけの動き（試合の外・当たらない）。あいさつ・よろこび。CombatMotionConfig.SHOWS
-- れい（おじぎ）: 上体を前へたおして、少し止めて、もどる
S.bow = {
	length = 1.2,
	frames = {
		{ 0, {} },
		{ 0.3, { UpperTorso = { -40, 0, 0 }, Head = { -10, 0, 0 }, LeftUpperArm = { 10, 0, 0 }, RightUpperArm = { 10, 0, 0 } } },
		{ 0.8, { UpperTorso = { -40, 0, 0 }, Head = { -10, 0, 0 }, LeftUpperArm = { 10, 0, 0 }, RightUpperArm = { 10, 0, 0 } } },
		{ 1.2, {} },
	},
}

-- P2-BOW-001: グローブタッチ（試合の始まり・相手にあいさつ）。右のグローブを胸の高さでゆっくり前へ出して少し止め、構えにもどる。
-- 速くつき出さない（パンチに見せない）。ひじは少し曲げたまま
S.gloveTouch = {
	length = 1.0,
	frames = {
		{ 0, {} },
		{ 0.25, merge(GUARD_L, { RightUpperArm = { 80, 0, -5 }, RightLowerArm = { 30, 0, 0 } }) },
		{ 0.65, merge(GUARD_L, { RightUpperArm = { 80, 0, -5 }, RightLowerArm = { 30, 0, 0 } }) },
		{ 0.85, merge(GUARD_L, GUARD_R) },
		{ 1.0, {} },
	},
}

-- ガッツポーズ: 両手を上げて、小さく 2 回つきあげる
S.guts = {
	length = 1.1,
	frames = {
		{ 0, {} },
		{ 0.15, { UpperTorso = { 8, 0, 0 }, Head = { 8, 0, 0 }, LeftUpperArm = { 150, 0, -20 }, RightUpperArm = { 150, 0, 20 }, LeftLowerArm = { 60, 0, 0 }, RightLowerArm = { 60, 0, 0 } } },
		{ 0.35, { UpperTorso = { 4, 0, 0 }, Head = { 4, 0, 0 }, LeftUpperArm = { 125, 0, -20 }, RightUpperArm = { 125, 0, 20 }, LeftLowerArm = { 85, 0, 0 }, RightLowerArm = { 85, 0, 0 } } },
		{ 0.55, { UpperTorso = { 8, 0, 0 }, Head = { 8, 0, 0 }, LeftUpperArm = { 150, 0, -20 }, RightUpperArm = { 150, 0, 20 }, LeftLowerArm = { 60, 0, 0 }, RightLowerArm = { 60, 0, 0 } } },
		{ 0.85, { UpperTorso = { 8, 0, 0 }, Head = { 8, 0, 0 }, LeftUpperArm = { 150, 0, -20 }, RightUpperArm = { 150, 0, 20 }, LeftLowerArm = { 60, 0, 0 }, RightLowerArm = { 60, 0, 0 } } },
		{ 1.1, {} },
	},
}

-- はくしゅ: 胸の前で手を 3 回たたく
S.clap = {
	length = 1.2,
	frames = {
		{ 0, {} },
		{ 0.15, { LeftUpperArm = { 55, 0, -15 }, RightUpperArm = { 55, 0, 15 }, LeftLowerArm = { 75, 0, 0 }, RightLowerArm = { 75, 0, 0 } } },
		{ 0.3, { LeftUpperArm = { 55, 0, 33 }, RightUpperArm = { 55, 0, -33 }, LeftLowerArm = { 75, 0, 0 }, RightLowerArm = { 75, 0, 0 } } },
		{ 0.45, { LeftUpperArm = { 55, 0, -15 }, RightUpperArm = { 55, 0, 15 }, LeftLowerArm = { 75, 0, 0 }, RightLowerArm = { 75, 0, 0 } } },
		{ 0.6, { LeftUpperArm = { 55, 0, 33 }, RightUpperArm = { 55, 0, -33 }, LeftLowerArm = { 75, 0, 0 }, RightLowerArm = { 75, 0, 0 } } },
		{ 0.75, { LeftUpperArm = { 55, 0, -15 }, RightUpperArm = { 55, 0, 15 }, LeftLowerArm = { 75, 0, 0 }, RightLowerArm = { 75, 0, 0 } } },
		{ 0.9, { LeftUpperArm = { 55, 0, 33 }, RightUpperArm = { 55, 0, -33 }, LeftLowerArm = { 75, 0, 0 }, RightLowerArm = { 75, 0, 0 } } },
		{ 1.2, {} },
	},
}

-- 旧い名前（P1-MOTION-001）の互換
S.guard = {
	length = 0.9,
	frames = { { 0, {} }, { 0.1, merge(GUARD_L, GUARD_R) }, { 0.75, merge(GUARD_L, GUARD_R) }, { 0.9, {} } },
}

return S
