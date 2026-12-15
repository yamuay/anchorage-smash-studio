-- I18N-001: 言語の置きかえ（src/shared/LangCore.luau）の確かめ。Roblox の外の luau CLI で動く。
-- 動かし方: リポのいちばん上で  luau scripts/test-lang.luau
local LangCore = require("../src/shared/LangCore")
local function check(c, msg) if not c then error("FAIL: " .. msg) end print("ok  " .. msg) end

check(LangCore.normalize("ja-jp") == "ja", "ja-jp -> ja")
check(LangCore.normalize("en-us") == "en", "en-us -> en")
check(LangCore.normalize("ko-kr") == "ko", "ko-kr -> ko")
check(LangCore.normalize("zh-cn") == "zh-cn", "zh-cn -> zh-cn")
check(LangCore.normalize("zh-tw") == "zh-tw", "zh-tw -> zh-tw")
check(LangCore.normalize("zh-hk") == "zh-tw", "zh-hk -> zh-tw")
check(LangCore.normalize("zh-hans") == "zh-cn", "zh-hans -> zh-cn")
check(LangCore.normalize("th-th") == "th", "th-th -> th")
check(LangCore.normalize("id-id") == "id", "id-id -> id")
check(LangCore.normalize("vi-vn") == "vi", "vi-vn -> vi")
check(LangCore.normalize("es-es") == "es", "es-es -> es")
check(LangCore.normalize("es-mx") == "es", "es-mx -> es")
check(LangCore.normalize("pt-br") == "pt", "pt-br -> pt")
check(LangCore.normalize("fr-fr") == "en", "unknown -> en")

local core = LangCore.new({
	en = {
		["ファイト！"] = "Fight!",
		["残り %d:%02d"] = "%d:%02d left",
		["%d 人中 %d 位"] = "Place {2} of {1}",
		["今月の技は %s！"] = "This month's move: %s!",
		["ジャブ"] = "Jab",
		["コーチ"] = "Coach",
		["今月"] = "This month",
		["ワンツー"] = "One-two",
		["グローブ"] = "Gloves",
		["ピンク"] = "Pink",
		["新しいそうび： %s"] = "New gear: %s",
		["%s・%s など %dこ"] = "%s, %s and more (%d)",
		["今は使えないよ"] = "You can't use this now",
		["アンカレP %d"] = "ANCHORAGE P %d",
		["ふっ飛び %d%%"] = "Knockback %d%%",
	},
	th = {
		["ファイト！"] = "ชก!",
		["ジャブ"] = "หมัดแย็บ",
	},
})
local T = core.translate
check(T("ja", "ファイト！") == "ファイト！", "ja is unchanged")
check(T("en", "ファイト！") == "Fight!", "exact")
check(T("th", "ファイト！") == "ชก!", "exact th")
check(T("th", "コーチ") == "Coach", "th falls back to en")
check(T("en", "残り 2:05") == "2:05 left", "template with %02d")
check(T("en", "4 人中 1 位") == "Place 1 of 4", "positional {n}")
check(T("en", "今月の技は ジャブ！") == "This month's move: Jab!", "template translates %s")
check(T("th", "今月の技は ジャブ！") == "This month's move: หมัดแย็บ!", "template en + capture th")
check(T("en", "コーチ：今は使えないよ") == "Coach: You can't use this now", "segments")
check(T("en", "今月・ワンツー") == "This month · One-two", "segments with ・")
check(T("en", "ファイト！\nジャブ") == "Fight!\nJab", "lines")
check(T("en", "✓ ピンク") == "✓ Pink", "words")
check(T("en", "新しいそうび： グローブ ピンク・グローブ ピンク など 5こ") == "New gear: Gloves Pink, Gloves Pink and more (5)", "nested template + words")
check(T("en", "アンカレP 120") == "ANCHORAGE P 120", "number")
check(T("en", "ふっ飛び 30%") == "Knockback 30%", "percent")
check(T("en", "★ジャブ") == "★Jab", "mark before a move name")
check(T("en", "今月・★ジャブ") == "This month · ★Jab", "monthly tag + mark")
check(T("th", "★ジャブ") == "★หมัดแย็บ", "mark th")
check(T("en", "ジャブ ✓") == "Jab ✓", "mark after")
check(T("en", "★知らない") == "★知らない", "mark + unknown stays")
check(T("en", "知らない文") == "知らない文", "unknown stays")
check(core.misses()["知らない文"] == true, "unknown is recorded")
check(T("en", "Hello 123") == "Hello 123", "non-Japanese stays")
print("all ok")
