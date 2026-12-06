-- ANCHOR-P-001: アンカレP の帳面（サーバーだけ・純粋な計算だけ。DataStore・Instance にはさわらない）。
-- 提案 docs/proposals/ANCHORAGE_P_2026-12-07.md（版2・オーナー 2026-12-07「版2のおすすめで段1から作る」）。
--
-- 保存する形（PlayerData の ap）:
--   earned = ためた合計（増えるだけ）
--   owned  = { [品の key] = 交換したときの値段 }（合わせた集合。値段もいっしょに残すので、表の値段を変えても のこりがずれない）
--   awards = { [1 回だけの id] = true }（「waza:jab」「day:20261207」「seven:1」など。同じ id は 2 回足さない）
--   days   = { ["20261207"] = true }（来た日。スタンプの数 = この数。休んでも減らない）
--   today  = { day = "20261207", got = その日に遊びでたまった P, ids = { [1 回ごとの番号] = true } }（上限と二重防止。日が変わると作り直す）
-- のこりの P = earned − owned の値段の合計（マイナスにはならない: 交換は apply の中で、足りるときだけ書く）。
--
-- apply は UpdateAsync の中で「いま保存されている表」に「まだ保存していない P」と「交換したい品」を重ねる。
-- 何度やり直しても、同じ id は 2 回足さないので、P が二重にふえない（Codex 設計レビュー ANCHORP-DESIGN P1）。
-- 2 つのサーバーが同時に交換しても、最新の表で「足りる・まだ持っていない」を確かめるので、マイナスにならない（同 P0）。
local AnchorPLedger = {}

local MAX_ID = 60 -- id の長さの上限（こわれた値を残さない）
local MAX_DAYS = 4000 -- 来た日の上限（10 年ぶんより多い）
local MAX_TODAY_IDS = 400 -- 1 日の「1 回ごとの番号」の上限（上限 200P なら 20 回で満タンなので十分）
local MAX_EARNED = 1e9

local function okId(id)
	return type(id) == "string" and #id > 0 and #id <= MAX_ID
end

local function okDay(day)
	return type(day) == "string" and #day == 8 and string.match(day, "^%d+$") ~= nil
end

local function cleanNumber(v, hi)
	if type(v) ~= "number" or v ~= v or v < 0 then
		return 0
	end
	return math.min(math.floor(v), hi)
end

-- 保存されていた値（古い版・こわれた値・無い）を、知っている形だけに直す（知らない中身は捨てる。ap の外の項目は PlayerData の merge が残す）
function AnchorPLedger.clean(raw)
	local out = { earned = 0, owned = {}, awards = {}, days = {}, today = { day = "", got = 0, ids = {} } }
	if type(raw) ~= "table" then
		return out
	end
	out.earned = cleanNumber(raw.earned, MAX_EARNED)
	if type(raw.owned) == "table" then
		for key, price in pairs(raw.owned) do
			if okId(key) and type(price) == "number" and price == price and price >= 0 then
				out.owned[key] = math.min(math.floor(price), MAX_EARNED)
			end
		end
	end
	if type(raw.awards) == "table" then
		for id, v in pairs(raw.awards) do
			if okId(id) and v == true then
				out.awards[id] = true
			end
		end
	end
	if type(raw.days) == "table" then
		local n = 0
		for day, v in pairs(raw.days) do
			if okDay(day) and v == true and n < MAX_DAYS then
				out.days[day] = true
				n += 1
			end
		end
	end
	if type(raw.today) == "table" and okDay(raw.today.day) then
		out.today.day = raw.today.day
		out.today.got = cleanNumber(raw.today.got, MAX_EARNED)
		if type(raw.today.ids) == "table" then
			local n = 0
			for id, v in pairs(raw.today.ids) do
				if okId(id) and v == true and n < MAX_TODAY_IDS then
					out.today.ids[id] = true
					n += 1
				end
			end
		end
	end
	return out
end

-- 深い写し（apply で元の表をこわさない）
function AnchorPLedger.copy(ap)
	local out = { earned = ap.earned, owned = {}, awards = {}, days = {}, today = { day = ap.today.day, got = ap.today.got, ids = {} } }
	for k, v in pairs(ap.owned) do
		out.owned[k] = v
	end
	for k in pairs(ap.awards) do
		out.awards[k] = true
	end
	for k in pairs(ap.days) do
		out.days[k] = true
	end
	for k in pairs(ap.today.ids) do
		out.today.ids[k] = true
	end
	return out
end

function AnchorPLedger.spent(ap)
	local n = 0
	for _, price in pairs(ap.owned) do
		n += price
	end
	return n
end

function AnchorPLedger.balance(ap)
	return math.max(0, ap.earned - AnchorPLedger.spent(ap))
end

function AnchorPLedger.stamps(ap)
	local n = 0
	for _ in pairs(ap.days) do
		n += 1
	end
	return n
end

-- 日本の時間の日付（"20261207"）。t は os.time() の秒（UTC）
function AnchorPLedger.dayKey(t)
	return os.date("!%Y%m%d", math.floor(t) + 9 * 3600)
end

-- 「その日」の欄を、day の日のものにそろえる。古い日の 1 回ごとの番号は消える
local function rollToday(ap, day)
	if ap.today.day ~= day then
		ap.today = { day = day, got = 0, ids = {} }
	end
end

-- ap（clean 済み・この関数が書きかえる）に、まだ保存していない P（pending の並び）と、交換したい品を重ねる。
-- pending の 1 つ: { id = string, kind = "once" | "visit" | "play", p = number, day = string? }
--   once  = 1 回だけ（はじめての技など）。awards に id が無いときだけ足す。上限に数えない。
--   visit = 来た日（id は "day:" .. day）。awards と days に印。7 こごとに "seven:<n>" で rules.SEVEN_P を足す。上限に数えない。
--   play  = 遊ぶたび（試合を終えたなど）。その日の ids に無いときだけ、その日の上限 rules.DAILY_CAP まで足す。
--           前の日の物（日付をまたいだ）は捨てる（その日の上限が分からないため・ふつうは 10P 以下）。
-- buyKey: 交換したい品の key（無ければ nil）。priceOf(key) は値段（交換できない品は nil）。
-- 戻り値: ap と、交換の結果 "bought" | "owned"（もう持っていた） | "short"（足りない） | "bad"（品が無い） | nil（交換なし）
function AnchorPLedger.apply(ap, pending, rules, buyKey, priceOf)
	local cap = rules.DAILY_CAP
	local sevenP = rules.SEVEN_P or 0
	local seven = rules.SEVEN or 7
	for _, item in ipairs(pending or {}) do
		local p = cleanNumber(item.p, 100000)
		if not okId(item.id) then
			continue
		end
		if item.kind == "once" then
			if not ap.awards[item.id] then
				ap.awards[item.id] = true
				ap.earned = math.min(ap.earned + p, MAX_EARNED)
			end
		elseif item.kind == "visit" and okDay(item.day) then
			if not ap.awards[item.id] then
				ap.awards[item.id] = true
				ap.days[item.day] = true
				ap.earned = math.min(ap.earned + p, MAX_EARNED)
			end
		elseif item.kind == "play" and okDay(item.day) then
			if item.day > ap.today.day then
				rollToday(ap, item.day)
			end
			if item.day == ap.today.day and not ap.today.ids[item.id] then
				local n = 0
				for _ in pairs(ap.today.ids) do
					n += 1
				end
				if n < MAX_TODAY_IDS then
					ap.today.ids[item.id] = true
					local give = math.max(0, math.min(p, cap - ap.today.got))
					ap.today.got += give
					ap.earned = math.min(ap.earned + give, MAX_EARNED)
				end
			end
		end
	end
	-- 7 こごとのおまけ（来た日の数で決まるので、何度重ねても 1 回だけ）
	if sevenP > 0 then
		local stamps = AnchorPLedger.stamps(ap)
		for k = 1, math.floor(stamps / seven) do
			local id = "seven:" .. k
			if not ap.awards[id] then
				ap.awards[id] = true
				ap.earned = math.min(ap.earned + sevenP, MAX_EARNED)
			end
		end
	end
	local result = nil
	if buyKey ~= nil then
		local price = okId(buyKey) and priceOf(buyKey) or nil
		if type(price) ~= "number" or price <= 0 then
			result = "bad"
		elseif ap.owned[buyKey] ~= nil then
			result = "owned"
		elseif AnchorPLedger.balance(ap) < price then
			result = "short"
		else
			ap.owned[buyKey] = price
			result = "bought"
		end
	end
	return ap, result
end

return AnchorPLedger
