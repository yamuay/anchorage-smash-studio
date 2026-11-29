-- P1-MOTION-002: キックボクシングの技ごとの動き（キーフレーム）。見た目だけ。CombatMotion が KeyframeSequence にして再生する。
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
-- P2-WAIKRU-001: ワイ（むねの前で両手を合わせる形）。うでを前へ出して内がわへよせ、ひじを曲げて手をむねの前で合わせる
local WAI = { LeftUpperArm = { 35, 0, 28 }, RightUpperArm = { 35, 0, -28 }, LeftLowerArm = { 115, 0, 0 }, RightLowerArm = { 115, 0, 0 } }

local function merge(...)
	local out = {}
	for _, t in ipairs({ ... }) do
		for k, v in pairs(t) do
			out[k] = v
		end
	end
	return out
end

-- P2-WAIKRU-001: ワイのまま、上体を前へたおす礼（クラープ）。merge の定義のあとに置く（前に置くと merge が nil で読みこみが止まる・Codex PR #100 P1）
local WAI_BOW = merge(WAI, { UpperTorso = { -32, 0, 0 }, Head = { -15, 0, 0 } })

local S = {}

-- パンチ（jab 区分・当たる瞬間 0.08 秒・長さ 0.34 秒まで）
S.jab = {
	length = 0.3,
	frames = {
		{ 0, {} },
		{ 0.03, merge(GUARD_R, GUARD_L) },
		{ 0.08, merge(GUARD_R, { LeftUpperArm = { 100, 0, 0 }, LeftLowerArm = { 5, 0, 0 }, UpperTorso = { 0, -18, 0 } }) },
		{ 0.16, merge(GUARD_R, { LeftUpperArm = { 97, 0, 0 }, LeftLowerArm = { 10, 0, 0 }, UpperTorso = { 0, -15, 0 } }) },
		{ 0.3, {} },
	},
}

S.straight = {
	length = 0.32,
	frames = {
		{ 0, {} },
		{ 0.03, merge(GUARD_R, GUARD_L) },
		{ 0.08, merge(GUARD_L, { RightUpperArm = { 100, 0, 0 }, RightLowerArm = { 0, 0, 0 }, UpperTorso = { 0, 30, 0 }, LowerTorso = { 0, 12, 0 } }) },
		{ 0.17, merge(GUARD_L, { RightUpperArm = { 97, 0, 0 }, RightLowerArm = { 8, 0, 0 }, UpperTorso = { 0, 26, 0 }, LowerTorso = { 0, 10, 0 } }) },
		{ 0.32, {} },
	},
}

-- フック: ひじを横に張って、横からまわす（左。オーナーの指示 2026-11-23「フックは左の横パンチ」）
S.hook = {
	length = 0.33,
	frames = {
		{ 0, {} },
		{ 0.03, merge(GUARD_R, { LeftUpperArm = { 0, 0, -75 }, LeftLowerArm = { 80, 0, 0 }, UpperTorso = { 0, 15, 0 } }) },
		{ 0.08, merge(GUARD_R, { LeftUpperArm = { 25, 0, -85 }, LeftLowerArm = { 95, 0, 0 }, UpperTorso = { 0, -40, 0 }, LowerTorso = { 0, -12, 0 } }) },
		{ 0.17, merge(GUARD_R, { LeftUpperArm = { 25, 0, -85 }, LeftLowerArm = { 95, 0, 0 }, UpperTorso = { 0, -42, 0 }, LowerTorso = { 0, -12, 0 } }) },
		{ 0.33, {} },
	},
}

-- アッパー: ひざを少し落として、下から上へ（右。オーナーの指示 2026-11-23「アッパーは右の縦パンチ」）
S.uppercut = {
	length = 0.34,
	frames = {
		{ 0, {} },
		{ 0.03, merge(GUARD_L, { RightUpperArm = { 15, 0, -5 }, RightLowerArm = { 100, 0, 0 }, UpperTorso = { -5, -15, 0 }, RightUpperLeg = { 20, 0, 0 }, RightLowerLeg = { -25, 0, 0 } }) },
		{ 0.08, merge(GUARD_L, { RightUpperArm = { 120, 0, -5 }, RightLowerArm = { 95, 0, 0 }, UpperTorso = { 8, 20, 0 } }) },
		{ 0.17, merge(GUARD_L, { RightUpperArm = { 125, 0, -5 }, RightLowerArm = { 90, 0, 0 }, UpperTorso = { 8, 18, 0 } }) },
		{ 0.34, {} },
	},
}

-- キック（frontKick 区分・当たる瞬間 0.15 秒・長さ 0.6 秒まで）
-- ローキック: 右のすねで相手の太ももの外を横から（腰をひねる）
S.lowKick = {
	length = 0.5,
	frames = {
		{ 0, {} },
		{ 0.07, merge(GUARD_L, GUARD_R, { LowerTorso = { 0, 20, 0 }, RightUpperLeg = { 25, 0, 25 }, RightLowerLeg = { -35, 0, 0 } }) },
		{ 0.15, merge(GUARD_L, GUARD_R, { LowerTorso = { 0, 50, 0 }, UpperTorso = { 0, -20, 0 }, RightUpperLeg = { 40, 0, 45 }, RightLowerLeg = { -5, 0, 0 }, LeftLowerLeg = { -15, 0, 0 } }) },
		{ 0.27, merge(GUARD_L, GUARD_R, { LowerTorso = { 0, 45, 0 }, UpperTorso = { 0, -18, 0 }, RightUpperLeg = { 32, 0, 35 }, RightLowerLeg = { -20, 0, 0 } }) },
		{ 0.5, {} },
	},
}

-- ミドルキック: 胴の高さへ回し蹴り
S.middleKick = {
	length = 0.55,
	frames = {
		{ 0, {} },
		{ 0.07, merge(GUARD_L, GUARD_R, { LowerTorso = { 0, 30, 0 }, RightUpperLeg = { 50, 0, 40 }, RightLowerLeg = { -70, 0, 0 } }) },
		{ 0.15, merge(GUARD_L, { RightUpperArm = { -20, 0, 10 }, LowerTorso = { 0, 70, 15 }, UpperTorso = { 0, -25, -10 }, RightUpperLeg = { 60, 0, 75 }, RightLowerLeg = { -5, 0, 0 }, LeftLowerLeg = { -10, 0, 0 } }) },
		{ 0.3, merge(GUARD_L, GUARD_R, { LowerTorso = { 0, 60, 10 }, UpperTorso = { 0, -20, -5 }, RightUpperLeg = { 55, 0, 60 }, RightLowerLeg = { -30, 0, 0 } }) },
		{ 0.55, {} },
	},
}

-- 前蹴り: ひざを抱えて、足の裏でまっすぐ押し出す
S.teep = {
	length = 0.5,
	frames = {
		{ 0, {} },
		{ 0.07, merge(GUARD_L, GUARD_R, { RightUpperLeg = { 95, 0, 0 }, RightLowerLeg = { -100, 0, 0 } }) },
		{ 0.15, merge(GUARD_L, GUARD_R, { RightUpperLeg = { 90, 0, 0 }, RightLowerLeg = { -5, 0, 0 }, RightFoot = { -30, 0, 0 }, UpperTorso = { 12, 0, 0 } }) },
		{ 0.27, merge(GUARD_L, GUARD_R, { RightUpperLeg = { 85, 0, 0 }, RightLowerLeg = { -15, 0, 0 }, UpperTorso = { 10, 0, 0 } }) },
		{ 0.5, {} },
	},
}

-- ひざ蹴り: 近い相手に、ひざを突き上げる（両手は前で相手をつかむ形）
S.knee = {
	length = 0.45,
	frames = {
		{ 0, {} },
		{ 0.07, { LeftUpperArm = { 100, 0, 0 }, LeftLowerArm = { 30, 0, 0 }, RightUpperArm = { 100, 0, 0 }, RightLowerArm = { 30, 0, 0 }, RightUpperLeg = { 50, 0, 0 }, RightLowerLeg = { -90, 0, 0 } } },
		{ 0.15, { LeftUpperArm = { 80, 0, 0 }, LeftLowerArm = { 60, 0, 0 }, RightUpperArm = { 80, 0, 0 }, RightLowerArm = { 60, 0, 0 }, RightUpperLeg = { 115, 0, 0 }, RightLowerLeg = { -120, 0, 0 }, UpperTorso = { -10, 0, 0 } } },
		{ 0.25, { LeftUpperArm = { 80, 0, 0 }, LeftLowerArm = { 60, 0, 0 }, RightUpperArm = { 80, 0, 0 }, RightLowerArm = { 60, 0, 0 }, RightUpperLeg = { 105, 0, 0 }, RightLowerLeg = { -115, 0, 0 } } },
		{ 0.45, {} },
	},
}

-- スマッシュ（smashKick 区分・当たる瞬間 0.3 秒・長さ 1.0 秒まで）
-- ハイキック: 大きくためて、高く回し蹴り → 体が回りきってから戻る
S.highKick = {
	length = 0.9,
	frames = {
		{ 0, {} },
		{ 0.15, merge(GUARD_L, GUARD_R, { LowerTorso = { 0, -15, 0 }, LeftLowerLeg = { -25, 0, 0 }, LeftUpperLeg = { 20, 0, 0 }, RightUpperLeg = { 10, 0, 0 } }) },
		{ 0.24, merge(GUARD_L, GUARD_R, { LowerTorso = { 0, 45, 15 }, RightUpperLeg = { 60, 0, 60 }, RightLowerLeg = { -80, 0, 0 } }) },
		{ 0.3, merge(GUARD_L, { RightUpperArm = { -30, 0, 20 }, LowerTorso = { 0, 85, 40 }, UpperTorso = { 0, -25, -30 }, RightUpperLeg = { 70, 0, 115 }, RightLowerLeg = { 0, 0, 0 } }) },
		{ 0.45, merge(GUARD_L, { RightUpperArm = { -25, 0, 20 }, LowerTorso = { 0, 100, 20 }, UpperTorso = { 0, -15, -15 }, RightUpperLeg = { 60, 0, 85 }, RightLowerLeg = { -20, 0, 0 } }) },
		{ 0.65, merge(GUARD_L, GUARD_R, { LowerTorso = { 0, 40, 0 }, RightUpperLeg = { 30, 0, 20 }, RightLowerLeg = { -50, 0, 0 } }) },
		{ 0.9, {} },
	},
}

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

-- P2-WAIKRU-001: ワイ（タイのあいさつ）。むねの前で両手を合わせて、頭を少し下げて、もどる
S.wai = {
	length = 1.4,
	frames = {
		{ 0, {} },
		{ 0.3, WAI },
		{ 0.55, merge(WAI, { Head = { -18, 0, 0 }, UpperTorso = { -10, 0, 0 } }) },
		{ 1.0, merge(WAI, { Head = { -18, 0, 0 }, UpperTorso = { -10, 0, 0 } }) },
		{ 1.4, {} },
	},
}

-- P2-WAIKRU-001: ワイクルー（試合の前に、先生と家族に感謝するおどり）をかんたんにした形。約 6 秒。
-- ワイ → ワイのまま 3 回礼（クラープ）→ 前の足をゆっくり上げて、かまえる。本物はひざをついて礼をすることが多いが、
-- 関節の回転だけでは体を下げられないので立ったまま（設計 3 章 M6・ヒントに「かんたんにした形」と書く）。
-- 速い動き・相手に向ける動き・ほこる動きは入れない（からかいに見せない・M5）
S.waikru = {
	length = 6.0,
	frames = {
		{ 0, {} },
		{ 0.5, WAI },
		{ 1.2, WAI_BOW },
		{ 1.6, WAI },
		{ 2.3, WAI_BOW },
		{ 2.7, WAI },
		{ 3.4, WAI_BOW },
		{ 3.8, WAI },
		{ 4.5, merge(GUARD_L, GUARD_R, { LeftUpperLeg = { 60, 0, 0 }, LeftLowerLeg = { -75, 0, 0 } }) },
		{ 5.2, merge(GUARD_L, GUARD_R, { LeftUpperLeg = { 60, 0, 0 }, LeftLowerLeg = { -75, 0, 0 } }) },
		{ 5.6, merge(GUARD_L, GUARD_R) },
		{ 6.0, {} },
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
