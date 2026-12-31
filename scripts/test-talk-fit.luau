-- scripts/test-talk-fit.py から動かす。TalkFit・WIDTHS・CARDS（{lang, {文…}}）・SCREENS は .py が前に足す。
local LINE = 1.1
local cache = {}
local function chars(text)
	local c = cache[text]
	if not c then
		c = {}
		for _, code in utf8.codes(text) do
			local ch = utf8.char(code)
			table.insert(c, { w = WIDTHS[ch] or 0.7, space = ch == " ", cjk = code >= 0x2E80, thai = code >= 0xE00 and code < 0xE80 })
		end
		cache[text] = c
	end
	return c
end
-- 行の数: 空白で折り返す。漢字・かな・ハングルは 1 字ずつ。1 行より長いことばは途中で折る
local function height(text, font, width)
	local lines, x, word = 1, 0, 0
	local thai = false
	local function flush()
		if word > 0 then
			if x > 0 and x + word > width then
				lines += 1
				x = 0
			end
			while word > width do
				lines += 1
				word -= width
			end
			x += word
			word = 0
		end
	end
	for _, c in ipairs(chars(text)) do
		thai = thai or c.thai
		if c.space then
			flush()
			x += c.w * font
		elseif c.cjk then
			flush()
			word = c.w * font
			flush()
		else
			word += c.w * font
		end
	end
	flush()
	return math.ceil(lines * font * LINE * (if thai then 1.2 else 1))
end

local bad = 0
for _, s in ipairs(SCREENS) do
	local out = {}
	for _, group in ipairs(CARDS) do
		local lang, cards = group[1], group[2]
		local minFont, maxH, scroll = 999, 0, 0
		for _, pages in ipairs(cards) do
			local r = TalkFit.solve({
				availW = s.w, availH = s.h, maxScale = s.k, minScale = 0.8, fontMax = s.font, fontMin = 9, enH = s.en,
				shapes = if s.wide then { TalkFit.WIDE, TalkFit.TALL } else { TalkFit.TALL, TalkFit.WIDE },
				measure = function(font, width)
					local h = 0
					for _, t in ipairs(pages) do
						h = math.max(h, height(t, font, width))
					end
					return h
				end,
			})
			if not r.fits then
				scroll += 1
			end
			assert(r.h * r.scale <= s.h + 0.01, "板が使える高さをこえた")
			-- 本文の枠（整数の板の高さ − 題・余白・英語の行）に、測った字の高さが入るか
			local need = 0
			for _, t in ipairs(pages) do
				need = math.max(need, height(t, r.font, (r.w - TalkFit.SIDE) * r.scale))
			end
			assert(r.h == math.floor(r.h) and r.w == math.floor(r.w), "板の大きさが整数でない")
			assert(not r.fits or need <= (r.h - r.shape.top - r.shape.pad - s.en) * r.scale + 0.01, "本文が枠より高い")
			assert(r.w * r.scale <= s.w + 0.01, "板が使える幅をこえた")
			minFont = math.min(minFont, r.font)
			maxH = math.max(maxH, r.h * r.scale)
		end
		bad += scroll
		table.insert(out, string.format("%s %d%s", lang, minFont, if scroll > 0 then "(NG " .. scroll .. ")" else ""))
	end
	print(string.format("%-34s %4dx%-4d %s", s.name, s.w, s.h, table.concat(out, " ")))
end
if bad > 0 then
	error("全文が入らない組が " .. bad .. " ある")
end
print("OK: 全部の文が、スクロールなしで板に入る")
