-- I18N-001: 7 つの言語（英語・韓国語・簡体字・繁體字・タイ語・インドネシア語・ベトナム語）への置きかえの中身。
-- Roblox の API を使わない（luau CLI の scripts/test-lang.luau でも動く）。画面への当てはめは client/Localizer.luau。
-- しくみ: 日本語の文そのものを鍵にして、言語ごとの表（src/shared/LangData/*.json・scripts/i18n.py が作る）を引く。
--   1. 表にそのままある → その訳
--   2. %s・%d の入った文（例「残り %d:%02d」）→ 数や名前を取り出して、訳の文に入れ直す（名前も訳す）
--   3. 何行かの文 → 1 行ずつ訳す
--   4. 「コーチ：」「今月・ワンツー」のようにつないだ文 → 区切りの字で分けて、1 つずつ訳す
--   5. どれでもない → 日本語のまま（Studio では 1 回だけ知らせる）
--   その言語の訳がない文は英語の訳を使う（英語もなければ日本語）。日本語の人には何もしない。
local LangCore = {}

-- 遊べる言語（並びは言語えらびのボタンの順）。name はその言語で書いた名前（どの言語の人にも同じに見せる）
LangCore.LANGS = {
	{ code = "ja", name = "日本語" },
	{ code = "en", name = "English" },
	{ code = "ko", name = "한국어" },
	{ code = "zh-cn", name = "简体中文" },
	{ code = "zh-tw", name = "繁體中文" },
	{ code = "th", name = "ไทย" },
	{ code = "id", name = "Bahasa Indonesia" },
	{ code = "vi", name = "Tiếng Việt" },
	{ code = "es", name = "Español" }, -- I18N-ESPT-001（2026-12-15）: 短い画面の文だけ。名所の話などの長い文は英語を出す
	{ code = "pt", name = "Português" },
}

local KNOWN = {}
for _, l in ipairs(LangCore.LANGS) do
	KNOWN[l.code] = true
end

function LangCore.isKnown(code: any): boolean
	return typeof(code) == "string" and KNOWN[code] == true
end

-- Roblox の LocaleId（"ja-jp"・"en-us"・"zh-tw" など）→ 遊べる言語の code。知らない言語は英語。
function LangCore.normalize(localeId: any): string
	local l = string.lower(tostring(localeId or ""))
	l = string.gsub(l, "_", "-")
	if l == "" then
		return "ja"
	end
	local head = string.sub(l, 1, 2)
	if head == "ja" then
		return "ja"
	elseif head == "ko" then
		return "ko"
	elseif head == "zh" then
		if string.find(l, "tw", 1, true) or string.find(l, "hk", 1, true) or string.find(l, "mo", 1, true) or string.find(l, "hant", 1, true) then
			return "zh-tw"
		end
		return "zh-cn"
	elseif head == "th" then
		return "th"
	elseif head == "id" or head == "in" then
		return "id"
	elseif head == "vi" then
		return "vi"
	elseif head == "es" then
		return "es"
	elseif head == "pt" then
		return "pt"
	end
	return "en"
end

-- 日本語（かな・漢字・全角の記号）が入っているか
local function hasJapanese(s: string): boolean
	local ok, found = pcall(function()
		for _, c in utf8.codes(s) do
			if (c >= 0x3000 and c <= 0x30FF) or (c >= 0x4E00 and c <= 0x9FFF) or (c >= 0xFF00 and c <= 0xFFEF) then
				return true
			end
		end
		return false
	end)
	return ok and found == true
end
LangCore.hasJapanese = hasJapanese

-- つないだ文を分ける区切りの字と、言語ごとの置きかえ（中国語は全角のまま）
local DELIMS = { "：", "・", "　", "［", "］", "「", "」", "（", "）", "、" }
local IS_DELIM = {}
for _, d in ipairs(DELIMS) do
	IS_DELIM[d] = true
end
local LATIN_DELIM = { ["："] = ": ", ["・"] = " · ", ["　"] = "  ", ["［"] = "[", ["］"] = "] ", ["「"] = "\"", ["」"] = "\"", ["（"] = " (", ["）"] = ")", ["、"] = ", " }
local KO_DELIM = { ["："] = ": ", ["・"] = "·", ["　"] = " ", ["［"] = "[", ["］"] = "] ", ["「"] = "'", ["」"] = "'", ["（"] = "(", ["）"] = ")", ["、"] = ", " }
local DELIM_MAP = { en = LATIN_DELIM, th = LATIN_DELIM, id = LATIN_DELIM, vi = LATIN_DELIM, es = LATIN_DELIM, pt = LATIN_DELIM, ko = KO_DELIM }

local SPEC = "%%[%-0-9%.]*[sdif]" -- string.format の %s・%d・%02d・%.1f など

-- 鍵の文の %s・%d を、取り出すための型に変える。%s も %d もなければ nil
local function compileTemplate(key: string)
	if not string.find(key, "%", 1, true) then
		return nil
	end
	local parts, kinds, literal = {}, {}, 0
	local i, n = 1, #key
	while i <= n do
		local s, e = string.find(key, SPEC, i)
		local pct = string.find(key, "%%", i, true)
		if pct and (not s or pct < s) then
			local lit = string.sub(key, i, pct - 1) .. "%"
			table.insert(parts, (string.gsub(lit, "[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")))
			literal += #lit
			i = pct + 2
		elseif s then
			local lit = string.sub(key, i, s - 1)
			table.insert(parts, (string.gsub(lit, "[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")))
			literal += #lit
			local kind = string.sub(key, e, e)
			table.insert(kinds, kind)
			table.insert(parts, kind == "s" and "(.-)" or (kind == "f" and "(%-?[%d%.]+)" or "(%-?%d+)"))
			i = e + 1
		else
			local lit = string.sub(key, i)
			table.insert(parts, (string.gsub(lit, "[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")))
			literal += #lit
			i = n + 1
		end
	end
	if #kinds == 0 or literal == 0 then
		return nil -- 「%s」だけの文は何にでも当たるので使わない
	end
	return { key = key, pattern = "^" .. table.concat(parts) .. "$", kinds = kinds, literal = literal }
end

-- 訳の文に、取り出した値を入れる。{1}・{2} があればその番号、なければ %s・%d の順に入れる
local function fill(template: string, args: { string }): string
	if string.find(template, "{%d}") then
		return (string.gsub(template, "{(%d)}", function(d)
			return args[tonumber(d)] or ""
		end))
	end
	local k = 0
	local out = {}
	local i, n = 1, #template
	while i <= n do
		local s, e = string.find(template, SPEC, i)
		local pct = string.find(template, "%%", i, true)
		if pct and (not s or pct < s) then
			table.insert(out, string.sub(template, i, pct - 1) .. "%")
			i = pct + 2
		elseif s then
			table.insert(out, string.sub(template, i, s - 1))
			k += 1
			table.insert(out, args[k] or "")
			i = e + 1
		else
			table.insert(out, string.sub(template, i))
			i = n + 1
		end
	end
	return table.concat(out)
end
LangCore.fill = fill

-- dicts: { en = { [日本語] = 訳 }, ko = {...}, ... }
function LangCore.new(dicts: { [string]: { [string]: string } })
	local self = {}
	local templates = {}
	local seen = {}
	for _, dict in pairs(dicts) do
		for key in pairs(dict) do
			if not seen[key] then
				seen[key] = true
				local t = compileTemplate(key)
				if t then
					table.insert(templates, t)
				end
			end
		end
	end
	table.sort(templates, function(a, b)
		if a.literal ~= b.literal then
			return a.literal > b.literal
		end
		return a.key < b.key
	end)
	local caches = {}
	local misses = {}

	local function lookup(code: string, key: string): string?
		local d = dicts[code]
		local v = d and d[key]
		if v == nil and code ~= "en" then
			local en = dicts.en
			v = en and en[key]
		end
		return v
	end

	local translate

	-- 1 と 2（表そのもの・%s %d の文）
	local function direct(code: string, text: string, depth: number): string?
		local v = lookup(code, text)
		if v then
			return v
		end
		for _, t in ipairs(templates) do
			local caps = { string.match(text, t.pattern) }
			if #caps > 0 then
				local out = lookup(code, t.key)
				if out then
					local args = {}
					for i, c in ipairs(caps) do
						local s = tostring(c)
						if t.kinds[i] == "s" and depth < 3 then
							s = translate(code, s, depth + 1)
						end
						args[i] = s
					end
					return fill(out, args)
				end
			end
		end
		return nil
	end

	-- 4 の続き（「グローブ ピンク」のように半角の空白でつないだ名前。日本語の言葉が全部訳せたときだけ）
	local function byWords(code: string, text: string, depth: number): string?
		if not string.find(text, " ", 1, true) then
			return nil
		end
		local words = string.split(text, " ")
		local any = false
		for i, w in ipairs(words) do
			if hasJapanese(w) then
				local v = direct(code, w, depth)
				if not v then
					return nil
				end
				words[i] = v
				any = true
			end
		end
		return any and table.concat(words, " ") or nil
	end

	-- 3.5（前後の印をはずして訳す）「★ジャブ」「ジャブ ✓」のように、日本語の前後に日本語でない印が付いた文は、
	-- 印をそのまま残して、まん中の日本語だけを訳す
	local function byAffix(code: string, text: string, depth: number): string?
		local first, last
		local ok = pcall(function()
			for pos, c in utf8.codes(text) do
				if (c >= 0x3000 and c <= 0x30FF) or (c >= 0x4E00 and c <= 0x9FFF) or (c >= 0xFF00 and c <= 0xFFEF) then
					first = first or pos
					last = pos + #utf8.char(c) - 1
				end
			end
		end)
		if not ok or not first or (first == 1 and last == #text) then
			return nil
		end
		local body = string.sub(text, first, last)
		local v = direct(code, body, depth) or byWords(code, body, depth)
		if not v then
			return nil
		end
		return string.sub(text, 1, first - 1) .. v .. string.sub(text, last + 1)
	end

	-- 4（区切りの字で分けて訳す）
	local function bySegments(code: string, text: string, depth: number): string?
		local map = DELIM_MAP[code]
		local pieces = {} -- { text, isDelim }
		local buf = {}
		for _, c in utf8.codes(text) do
			local ch = utf8.char(c)
			if IS_DELIM[ch] then
				if #buf > 0 then
					table.insert(pieces, { table.concat(buf), false })
					buf = {}
				end
				table.insert(pieces, { ch, true })
			else
				table.insert(buf, ch)
			end
		end
		if #buf > 0 then
			table.insert(pieces, { table.concat(buf), false })
		end
		if #pieces < 2 then
			return nil
		end
		local any = false
		local out = {}
		for _, p in ipairs(pieces) do
			if p[2] then
				table.insert(out, map and map[p[1]] or p[1])
			else
				local lead, body, trail = string.match(p[1], "^(%s*)(.-)(%s*)$")
				local v = hasJapanese(body) and (direct(code, body, depth) or byAffix(code, body, depth) or byWords(code, body, depth)) or nil
				if v then
					any = true
					table.insert(out, lead .. v .. trail)
				else
					table.insert(out, p[1])
				end
			end
		end
		if not any then
			return nil
		end
		local s = table.concat(out)
		if map then
			s = string.gsub(s, "  +$", "")
			s = string.gsub(s, "^ +", "")
		end
		return s
	end

	translate = function(code: string, text: string, depth: number?): string
		local d = depth or 0
		if code == "ja" or text == "" or not hasJapanese(text) then
			return text
		end
		local cache = caches[code]
		if not cache then
			cache = { n = 0, map = {} }
			caches[code] = cache
		end
		local hit = cache.map[text]
		if hit then
			return hit
		end
		local result = direct(code, text, d)
		if not result and string.find(text, "\n", 1, true) then
			local lines = string.split(text, "\n")
			local changed = false
			for i, line in ipairs(lines) do
				local t = translate(code, line, d + 1)
				changed = changed or t ~= line
				lines[i] = t
			end
			result = changed and table.concat(lines, "\n") or nil
		end
		if not result then
			result = byAffix(code, text, d)
		end
		if not result then
			result = bySegments(code, text, d)
		end
		if not result then
			result = byWords(code, text, d)
		end
		if not result then
			result = text
			misses[text] = true
		end
		if cache.n >= 3000 then -- 時計のように毎秒変わる文で増えすぎないように
			cache.n = 0
			cache.map = {}
		end
		cache.n += 1
		cache.map[text] = result
		return result
	end

	function self.translate(code: string, text: string): string
		if typeof(text) ~= "string" then
			return text
		end
		return translate(code, text, 0)
	end

	-- 訳せなかった日本語の文（Studio の確かめ用）
	function self.misses()
		return misses
	end

	return self
end

return LangCore
