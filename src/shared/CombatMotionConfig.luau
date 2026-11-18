-- P1-MOTION-001: 打撃の「ならうプレイ」の設定（技 ID・動き・キー）。docs/COMBAT_MOTION_PLAY.md。
-- クライアントは入力のあと、自分のキャラを先に動かし（CombatMotion）、サーバーへは技の名前（technique・gestureId）だけを送る。
-- サーバーは今までどおり検証して得点・当たりを決める（gestureId は許可リストの検査だけ。技の名前と食い違っても technique が正）。
local CombatMotionConfig = {}

-- 技の名前 → 動き（BodyMotion / CombatMotion の種類）
CombatMotionConfig.ANIM = {
	jab = "jab",
	punch = "jab",
	kick = "kick",
	frontKick = "kick",
	smashKick = "kick",
	guard = "guard",
}

-- 送ってよい gestureId（許可リスト）
CombatMotionConfig.GESTURES = {
	jab = true,
	punch = true,
	kick = true,
	frontKick = true,
	smashKick = true,
	guard = true,
}

-- キー（docs/COMBAT_MOTION_PLAY.md の入力表）。シャドー: Z=ジャブ・X=キック・C=ガード。バッグは従来の Q・E も使える
CombatMotionConfig.KEYS = {
	jab = Enum.KeyCode.Z,
	kick = Enum.KeyCode.X,
	guard = Enum.KeyCode.C,
}

function CombatMotionConfig.isGesture(value)
	return value == nil or (typeof(value) == "string" and CombatMotionConfig.GESTURES[value] == true)
end

return CombatMotionConfig
