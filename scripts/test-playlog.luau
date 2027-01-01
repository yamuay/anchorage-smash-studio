-- PLAY-LOG-001: PlayLogService の確かめ（Roblox の外の luau CLI で、Roblox のサービスをまねて動かす。CI にはまだ入れていない）。
-- 動かし方: リポのいちばん上で  python scripts/test-playlog.py（印の所に src/server/PlayLogService.luau を入れて luau で動かす）
local function check(c, msg) if not c then error("FAIL: " .. msg) end print("ok  " .. msg) end

local posts = {}
local nextStatus = 200
local nextBody = '{"ok":true}'
local forcePosts = 0
local redirectMode = nil -- "echo" なら POST に 302 と Location を返す（PLAY-LOG-005）
local gets = {}
local duringPost = nil -- 送っている途中に 1 回だけ呼ぶ（閉じるときの flush のまね）
local failBatch = nil -- この束の id だけ応答を読めないことにする（PLAY-LOG-004）
local addedCb, removingCb, closeCb
local playerList = {}
local guid = 0
local function encode(v)
	-- 小さな JSON（テスト用）
	local t = type(v)
	if t == "table" then
		if #v > 0 or next(v) == nil then
			local parts = {}
			for _, x in ipairs(v) do table.insert(parts, encode(x)) end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		local keys = {}
		for k in pairs(v) do table.insert(keys, k) end
		table.sort(keys)
		local parts = {}
		for _, k in ipairs(keys) do table.insert(parts, string.format("%q:%s", k, encode(v[k]))) end
		return "{" .. table.concat(parts, ",") .. "}"
	elseif t == "string" then
		return string.format("%q", v)
	else
		return tostring(v)
	end
end
local Http = {
	GetSecret = function(_, name)
		return { AddPrefix = function(_, p) return p .. "<" .. name .. ">" end }
	end,
	RequestAsync = function(_, req)
		if req.Method == "GET" then
			table.insert(gets, req)
			return { StatusCode = 200, Success = true, Body = '{"ok":true}' }
		end
		table.insert(posts, req)
		if redirectMode == "throw" then
			error("HttpError: InvalidRedirect") -- 本番で出る形（POST は届いているが、答えが読めない）
		elseif redirectMode == "echo" then
			return { StatusCode = 302, Success = false, Body = "", Headers = { Location = "https://script.googleusercontent.com/macros/echo?user_content_key=x" } }
		elseif redirectMode == "evil" then
			return { StatusCode = 302, Success = false, Body = "", Headers = { location = "https://example.com/x" } }
		end
		if duringPost then
			local f = duringPost
			duringPost = nil
			local before = #posts
			f()
			forcePosts = #posts - before
		end
		if failBatch and string.find(req.Body, '"batch":"' .. failBatch .. '"', 1, true) then
			return { StatusCode = 200, Success = true, Body = "<html>error</html>" }
		end
		return { StatusCode = nextStatus, Success = nextStatus < 300, Body = nextBody }
	end,
	JSONEncode = function(_, v) return encode(v) end,
	JSONDecode = function(_, s)
		if s == '{"ok":true}' then return { ok = true } end
		if s == '{"ok":true,"kind":"steps","n":1}' then return { ok = true, kind = "steps", n = 1 } end
		if s == '{"ok":false,"error":"bad_key"}' then return { ok = false, error = "bad_key" } end
		error("not json")
	end,
	GenerateGUID = function() guid += 1 return "g" .. guid end,
}
local Players = {
	PlayerAdded = { Connect = function(_, f) addedCb = f end },
	PlayerRemoving = { Connect = function(_, f) removingCb = f end },
	GetPlayers = function() return playerList end,
}
local Config = { PLAY_LOG = { ENABLED = true, IN_STUDIO = false, SECRET_NAME = "PLAY_LOG_URL", URL_PREFIX = "https://script.google.com/macros/s/", FLUSH = 60, MAX_BATCH = 2, MAX_QUEUE = 5, MAX_BACKOFF = 600, CLOSE_WAIT = 0 } }
local services = {
	HttpService = Http,
	Players = Players,
	RunService = { IsStudio = function() return false end },
	LocalizationService = {
		GetCountryRegionForPlayerAsync = function(_, p)
			if p.Name == "kid_err" then error("no region") end
			return p.Country or "JP"
		end,
	},
	ReplicatedStorage = { WaitForChild = function() return { Config = "CFG" } end },
}
local clock = 0
local now = 1765258205 -- 2025-12-09 05:30:05 UTC
local fakeOs = setmetatable({
	clock = function() return clock end,
	time = function() return now end,
}, { __index = os })
local game = {
	GetService = function(_, n) return services[n] end,
	BindToClose = function(_, f) closeCb = f end,
}
local typeof = type
local warn = function() end
local spawnRun = false -- init の送りのくり返し（while true）は動かさない。init のあとの task.spawn はすぐ動かす
local spawnFn = function(f) f() end -- PLAY-STEPS-SEND-001 のテストでは別のコルーチンで動かす
local waitFn = function() end
local task = { spawn = function(f) if spawnRun then spawnFn(f) end end, wait = function(t) waitFn(t) end }
local os = fakeOs
local Enum = nil -- luau CLI には Enum がない。属性のテスト（PLAY-LOG-006）の間だけまねを入れる
local require = function(x) if x == "CFG" then return Config end error("require " .. tostring(x)) end
local function makeModule()
--@@MODULE@@
end
local S = makeModule()

check(S._jst(1765258205) == "2025-12-09 14:30:05", "日本時間の文字（UTC+9）")

-- 入る・出る
local a = { UserId = 111, Name = "kid_a" }
local b = { UserId = 222, Name = "kid_b" }
playerList = { a }
S.init()
spawnRun = true
check(addedCb ~= nil and removingCb ~= nil and closeCb ~= nil, "PlayerAdded・PlayerRemoving・BindToClose をつなぐ")
addedCb(b)
now += 600
removingCb(a)
local rows = S._rows()
check(#rows == 1 and rows[1].seconds == 600 and rows[1].userId == "111" and rows[1].name == "kid_a", "出たときに 1 行（秒・ID は文字・名前）")
check(rows[1].joined == "2025-12-09 14:30:05" and rows[1].left == "2025-12-09 14:40:05", "入った・出た時刻")
local keys = 0
for _ in pairs(rows[1]) do keys += 1 end
check(keys == 7, "行の項目は 6 つと言語だけ（属性が取れないとき。PLAY-LOG-006）")
check(rows[1].country == "", "init の前からいた人で国がまだ取れていないときは空")
-- 国・地域（PLAY-LOG-002）
local us = { UserId = 444, Name = "kid_us", Country = "US" }
local bad = { UserId = 555, Name = "kid_bad", Country = "jp<b>" }
local er = { UserId = 666, Name = "kid_err" }
addedCb(us) addedCb(bad) addedCb(er)
removingCb(us) removingCb(bad) removingCb(er)
local rr = S._rows()
check(rr[2].country == "US", "国の符号を送る")
check(rr[3].country == "", "形がちがう符号は空")
check(rr[4].country == "", "取れないときは空")
table.remove(rr, 4) table.remove(rr, 3) table.remove(rr, 2)
-- 属性（PLAY-LOG-006）: アカウントの日数・言語・Premium・年齢確認
Enum = { MembershipType = { Premium = "Premium" }, AgeCheckStatus = { Checked = "Checked" } }
local full = { UserId = 777, Name = "kid_full", AccountAge = 30, LocaleId = "ja-JP", HasRobloxSubscription = true, MembershipType = "None", AgeChecked = "Checked" }
local odd = { UserId = 888, Name = "kid_odd", AccountAge = 5, LocaleId = "<b>x", MembershipType = "None", AgeChecked = "Unchecked" }
addedCb(full) addedCb(odd) removingCb(full) removingCb(odd)
local ra = S._rows()
local fr, od = ra[#ra - 1], ra[#ra]
check(fr.accountAge == 30 and fr.locale == "ja-jp" and fr.premium == true and fr.ageChecked == true, "属性 4 つを送る（言語は小文字）")
check(od.accountAge == 5 and od.locale == "" and od.premium == false and od.ageChecked == false, "形がちがう言語は空・Premium なし・年齢確認まだ")
local fk = 0
for _ in pairs(fr) do fk += 1 end
check(fk == 10, "属性が取れたときの項目は 6 つと属性 4 つだけ")
table.remove(ra) table.remove(ra)
-- 古い Roblox（HasRobloxSubscription がない）では MembershipType で見る
local oldp = { UserId = 889, Name = "kid_oldp", MembershipType = "Premium" }
addedCb(oldp) removingCb(oldp)
check(S._rows()[#S._rows()].premium == true, "HasRobloxSubscription がなければ MembershipType で Premium を見る")
table.remove((S._rows()))
-- 1 つの属性を読むと例外になっても、ほかの属性と行は残る
local boom = setmetatable({ UserId = 890, Name = "kid_boom", AccountAge = 12, HasRobloxSubscription = false, AgeChecked = "Checked" }, { __index = function(_, k) if k == "LocaleId" then error("no locale") end return nil end })
addedCb(boom) removingCb(boom)
local bo = S._rows()[#S._rows()]
check(bo.name == "kid_boom" and bo.accountAge == 12 and bo.locale == "" and bo.premium == false and bo.ageChecked == true, "属性の 1 つが例外でも、ほかの属性と行は残る")
table.remove((S._rows()))
-- 本人確認と入ってきた道すじ（PLAY-LOG-007）: 区分だけを送り、招待した人の ID・リンクの中身・移ってきた場所は送らない
local function jp(name, uid, verified, joinData)
	return {
		UserId = uid,
		Name = name,
		IsVerified = function(self)
			if verified == "err" then error("no verify") end
			return verified
		end,
		GetJoinData = function(self)
			if joinData == "err" then error("no join data") end
			return joinData
		end,
	}
end
local jInv = jp("kid_inv", 901, true, { ReferredByPlayerId = 12345, LaunchData = "secret-launch" })
local jLink = jp("kid_link", 902, false, { LaunchData = "abc" })
local jTel = jp("kid_tel", 903, "yes", { SourcePlaceId = 777, SourceGameId = 888 })
local jNorm = jp("kid_norm", 904, "err", {})
local jErr = jp("kid_jerr", 905, nil, "err")
local jZero = jp("kid_zero", 906, nil, { ReferredByPlayerId = 0, LaunchData = "" })
local qMax = Config.PLAY_LOG.MAX_QUEUE
Config.PLAY_LOG.MAX_QUEUE = 20 -- 6 行を一度にためる（5 では 1 行目が捨てられて、テストがこわれていた。PLAY-STEPS-003 で直した）
for _, pl in ipairs({ jInv, jLink, jTel, jNorm, jErr, jZero }) do addedCb(pl) end
for _, pl in ipairs({ jInv, jLink, jTel, jNorm, jErr, jZero }) do removingCb(pl) end
local rj = S._rows()
local ji, jl, jt, jn, je, jz = rj[#rj - 5], rj[#rj - 4], rj[#rj - 3], rj[#rj - 2], rj[#rj - 1], rj[#rj]
check(ji.name == "kid_inv" and ji.verified == true and ji.joinVia == "invite", "招待で入った・本人確認済み")
check(jl.verified == false and jl.joinVia == "link", "LaunchData だけ（招待でない）ならリンク・本人確認まだ")
check(jt.verified == nil and jt.joinVia == "teleport", "ほかの場所から移ってきた・本人確認の形がちがうときは空")
check(jn.verified == nil and jn.joinVia == "normal", "ふつうに入った・本人確認が例外でも行は残る")
check(je.joinVia == nil and je.name == "kid_jerr", "GetJoinData が例外なら道すじは空・行は残る")
check(jz.joinVia == "normal", "招待の ID が 0・リンクが空ならふつう")
local enc = encode(ji)
check(string.find(enc, "12345", 1, true) == nil and string.find(enc, "secret%-launch") == nil, "招待した人の ID とリンクの中身は行に入らない")
local jk = 0
for _ in pairs(ji) do jk += 1 end
check(jk == 11, "項目は 6 つと言語・Premium・年齢確認・本人確認・道すじだけ")
for _ = 1, 6 do table.remove((S._rows())) end
Config.PLAY_LOG.MAX_QUEUE = qMax
Enum = nil

-- 送る
S._flush(false)
check(#posts == 1, "1 回送った")
check(posts[1].Url == "https://script.google.com/macros/s/<PLAY_LOG_URL>", "URL は Secret から")
check(string.find(posts[1].Body, '"batch":"g1"', 1, true) ~= nil and string.find(posts[1].Body, "kid_a", 1, true) ~= nil, "束の id と行が本文に")
local r2, bt = S._rows()
check(#r2 == 0 and #bt == 0, "届いたら消える")

-- 失敗したら同じ束をあとで
removingCb(b)
check(S._rows()[1].country == "JP", "あとから入った人は国 JP")
nextStatus = 500
S._flush(false)
check(#posts == 2, "失敗した 1 回")
local _, bt2 = S._rows()
check(#bt2 == 1 and bt2[1].id == "g2", "失敗した束は同じ id で残る")
S._flush(false)
check(#posts == 2, "待ちのあいだは送らない")
clock += 10000
nextStatus = 200
S._flush(false)
check(#posts == 3 and string.find(posts[3].Body, '"batch":"g2"', 1, true) ~= nil, "待ちのあと同じ id で送り直す")

-- 合いことばちがい（ok:false）は失敗あつかい
nextBody = '{"ok":false,"error":"bad_key"}'
addedCb(a) removingCb(a)
S._flush(false)
local _, bt3 = S._rows()
check(#bt3 == 1, "ok:false は失敗として残す")
nextBody = "<html>error</html>"
clock += 10000
S._flush(false)
local _, bt3b = S._rows()
check(#bt3b == 1, "200 でも JSON でない応答（例外・ログインのページ）は失敗として残す")
nextBody = '{"ok":true}'
clock += 10000
S._flush(false)
local _, bt3c = S._rows()
check(#bt3c == 0, "ok:true で消える")

-- 1 つの束が失敗し続けても、うしろの束は送る（PLAY-LOG-004。2026-12-13 の取りこぼし）
clock += 10000
local s1 = { UserId = 701, Name = "stuck" }
addedCb(s1) removingCb(s1)
S._flush(false) -- この束は届く前提でまず作る
local _, btS = S._rows()
check(#btS == 0, "前の束は届いた")
local s2 = { UserId = 702, Name = "kid_stuck" }
addedCb(s2) removingCb(s2)
local nBefore = #posts
-- いま作られる束の id を失敗にする（つぎの GUID）
failBatch = "g" .. tostring(guid + 1)
S._flush(false)
local _, btS2 = S._rows()
check(#btS2 == 1, "読めなかった束は残る")
local s3 = { UserId = 703, Name = "kid_after" }
addedCb(s3) removingCb(s3)
clock += 10000
S._flush(false)
local sentAfter = false
for i = nBefore + 1, #posts do
	if string.find(posts[i].Body, "kid_after", 1, true) then sentAfter = true end
end
check(sentAfter, "失敗し続ける束があっても、うしろの行は送る")
local _, btS3 = S._rows()
check(#btS3 == 1 and string.find(encode(btS3[1].rows), "kid_stuck", 1, true) ~= nil, "失敗した束だけ残る")
failBatch = nil
clock += 10000
S._flush(false)
local _, btS4 = S._rows()
check(#btS4 == 0, "読めるようになったら消える")

-- 送っている途中に閉じても、まだ送っていない束は閉じるときの flush が送る（Codex P1）
clock += 10000
for i = 1, 5 do
	local p = { UserId = 800 + i, Name = "q" .. i }
	addedCb(p) removingCb(p)
end
-- MAX_BATCH = 2 なので束は 3 つ。1 つ目を送っている途中に force の flush
local firstPost = #posts + 1
duringPost = function() S._flush(true) end
S._flush(false)
local seen = {}
for i = firstPost, #posts do
	for _, nm in ipairs({ "q1", "q2", "q3", "q4", "q5" }) do
		if string.find(posts[i].Body, '"' .. nm .. '"', 1, true) then seen[nm] = true end
	end
end
check(forcePosts == 2, "送っている途中に閉じたら、閉じるときの flush がまだ送っていない 2 束を送る")
check(seen.q1 and seen.q2 and seen.q3 and seen.q4 and seen.q5, "全部の行が送られる")
local _, btQ = S._rows()
check(#btQ == 0, "全部届いたら残らない")

-- Roblox が 302 をたどらなかったとき、答えの置き場所を自分で読む（PLAY-LOG-005）
clock += 10000
local r1 = { UserId = 901, Name = "kid_redir" }
addedCb(r1) removingCb(r1)
redirectMode = "echo"
S._flush(false)
local _, btR = S._rows()
check(#gets == 1 and string.sub(gets[1].Url, 1, 37) == "https://script.googleusercontent.com/", "302 のあと答えの置き場所を GET")
check(#btR == 0, "置き場所の答えが ok:true なら届いた")
-- ほかのドメインへの転送はたどらない
local r2 = { UserId = 902, Name = "kid_evil" }
addedCb(r2) removingCb(r2)
redirectMode = "evil"
clock += 10000
S._flush(false)
local _, btE = S._rows()
check(#gets == 1 and #btE == 1, "script.googleusercontent.com 以外の転送はたどらず失敗あつかい")
-- 失敗のあとに送る束には diag（符号だけ）がつく
redirectMode = nil
clock += 10000
S._flush(false)
check(string.find(posts[#posts].Body, '"diag":"not_json:302"', 1, true) ~= nil, "前の失敗の符号を diag で送る")
local r3 = { UserId = 903, Name = "kid_after2" }
addedCb(r3) removingCb(r3)
clock += 10000
S._flush(false)
check(string.find(posts[#posts].Body, "diag", 1, true) == nil, "届いたあとは diag を送らない")

-- PLAY-STEPS-001: 行動の記録（名前・ID なし）は別の束（kind = "steps"）で送る
local nPosts = #posts
S.addSteps(63, "new", "town", { "tryStart" }, { tryStart = 5 })
clock += 10000
S._flush(false)
check(#posts == nPosts, "STEPS が入っていなければ行動の記録は送らない")
Config.PLAY_LOG.STEPS = true
Config.PLAY_LOG.STEPS_MAX = 3
Config.PLAY_LOG.STEPS_TRIES = 3
Config.PLAY_LOG.STEPS_CLOSE = 20
S.addSteps(63, "new", "town", { "tryStart", "trySmash", "bad act", "grow", "rushStart" }, { tryStart = 5.9, trySmash = 8, ["bad act"] = 9, grow = 20, rushStart = 30 })
S.addSteps(-4, "x", "a b", {}, {})
clock += 10000
S._flush(false)
local _, btOld = S._steps()
local _, btOldMain = S._rows()
check(#btOld == 1 and btOld[1].kind == "steps" and #btOldMain == 0, "古い版の受け口（kind を返さない）なら、届いたとみなさず行動の束を残す（だれが・いつ の列には入れない）")
-- 古い受け口のまま: 行動の束が待ちの間でも、だれが・いつ の束はすぐ送られ、diag もつかない
local rOld = { UserId = 906, Name = "kid_oldscript" }
addedCb(rOld) removingCb(rOld)
local nPo = #posts
S._flush(false)
check(#posts == nPo + 1 and string.find(posts[#posts].Body, "kid_oldscript", 1, true) ~= nil, "行動の束が待ちの間も、だれが・いつ の束は待たずに送る")
check(string.find(posts[#posts].Body, "diag", 1, true) == nil, "行動の束の失敗は、だれが・いつ の束の diag に入れない")
clock += 10000
S._flush(false)
check(#(select(2, S._steps())) == 1, "2 回目の失敗ではまだ残す")
clock += 10000
S._flush(false)
check(#(select(2, S._steps())) == 0, "同じ行動の束は 3 回まで。こえたら捨てる（たまり続けない）")
local nPd = #posts
clock += 10000
S._flush(false)
check(#posts == nPd, "捨てたあとは送らない")
nextBody = '{"ok":true,"kind":"steps","n":1}'
S.addSteps(63, "new", "town", { "tryStart", "trySmash", "bad act", "grow", "rushStart" }, { tryStart = 5.9, trySmash = 8, ["bad act"] = 9, grow = 20, rushStart = 30 })
S.addSteps(-4, "x", "a b", {}, {})
clock += 10000
S._flush(false)
local sb = posts[#posts].Body
check(string.find(sb, '"kind":"steps"', 1, true) ~= nil, "行動の記録の束には kind = steps がつく")
check(string.find(sb, '"steps":"tryStart:5,trySmash:8"', 1, true) ~= nil, "した事は 英字:秒 だけ・上限まで・形がちがう物は入れない")
check(string.find(sb, '"seconds":65', 1, true) ~= nil and string.find(sb, '"seconds":0', 1, true) ~= nil, "遊んだ秒は 5 秒きざみ・0 より小さくしない")
check((string.find(sb, '"hour":"20%d%d%-%d%d%-%d%d 00"') or string.find(sb, '"hour":"20%d%d%-%d%d%-%d%d 06"') or string.find(sb, '"hour":"20%d%d%-%d%d%-%d%d 12"') or string.find(sb, '"hour":"20%d%d%-%d%d%-%d%d 18"')) ~= nil and string.find(sb, ":%d%d:%d%d") == nil, "時刻は日と 6 時間ごとの時間帯まで（分・秒なし）")
check(string.find(sb, '"new":"unknown"', 1, true) ~= nil and string.find(sb, '"last":"none"', 1, true) ~= nil, "決まった字でない値は unknown・none にする")
check(string.find(sb, "userId", 1, true) == nil and string.find(sb, "name", 1, true) == nil and string.find(sb, "country", 1, true) == nil, "名前・UserId・国は入らない")
local _, btT = S._steps()
check(#btT == 0, "行動の記録も届いたら残らない")

-- PLAY-STEPS-003: 様子のならび・ラッシュの終わり・破壊の数・回数（STEPS_DETAIL の時だけ・決まった英字と数だけ）
do
	local P = Config.PLAY_LOG
	P.MAX_QUEUE = 100
	P.STEPS_FLOW_MAX = 40
	P.STEPS_FLOW_STATES = { "none", "try", "townSpar", "town13", "town1", "match", "ready", "townWalk", "gym", "other" }
	P.STEPS_RUSH_END = { "full", "shrink", "leaveTown", "unequip", "pair", "noBody", "quit", "other" }
	P.STEPS_RUSH_AT = { 5, 10, 15, 20, 30 }
	P.STEPS_COUNT = { "attack", "building" }
	local detail = {
		flow = { { "gym", 2 }, { "try", 6.7 }, { "Ryota", 8 }, { "town13", 22 }, { "=1+1", 30 }, { "town1", 48 }, "bad" },
		rushEnd = "shrink",
		rushHits = { 1, 3, 2, 4, 4 }, -- 3 番目がへっている（まちがい）→ 前の数にそろえる
		rushFirst = 3.9,
		counts = { attack = 12.6, building = 3, name = 5 },
		userId = 111,
	}
	local function lastRow()
		local rws = S._steps()
		return rws[#rws]
	end
	local function keyCount(t)
		local n = 0
		for _ in pairs(t) do n += 1 end
		return n
	end
	P.STEPS_DETAIL = false
	S.addSteps(40, "new", "town13", { "attack" }, { attack = 4 }, detail)
	local r0 = lastRow()
	-- まねの game には PlaceVersion がないので、ver をのぞいた 5 つで見る
	check(keyCount(r0) == 5 and r0.flow == nil and r0.rushEnd == nil and r0.rush == nil and r0.counts == nil, "STEPS_DETAIL = false なら送る中身は前と同じ 6 項目")
	P.STEPS_DETAIL = true
	S.addSteps(40, "new", "town13", { "attack" }, { attack = 4 })
	check(keyCount(lastRow()) == 5, "足す物がない呼び方（前のまま）でも 6 項目")
	S.addSteps(40, "new", "town13", { "attack" }, { attack = 4 }, detail)
	local r1 = lastRow()
	check(keyCount(r1) == 9, "STEPS_DETAIL = true で 4 項目を足す（10 項目）")
	check(r1.flow == "gym:2,try:6,town13:22,town1:48", "様子は決まった英字と秒だけ（名前らしい物・式・形のちがう物は入れない）")
	check(r1.rushEnd == "shrink" and r1.rush == "s5:1,s10:3,s15:3,s20:4,s30:4,first:3", "ラッシュの終わりと、秒ごとの累計（へらない）・最初の破壊までの秒")
	check(r1.counts == "attack:12,building:3", "回数は技とビルだけ")
	check(r1.userId == nil and r1.name == nil and r1.country == nil, "名前・UserId・国は入らない")
	S.addSteps(40, "new", "gym", {}, {}, { flow = {}, counts = {} })
	local r2 = lastRow()
	check(r2.rushEnd == "" and r2.rush == "" and r2.flow == "" and r2.counts == "attack:0,building:0", "ラッシュをしていない回は空・回数は 0")
	S.addSteps(40, "new", "gym", {}, {}, { rushEnd = "kicked", rushHits = { 1, 1, 1, 1, 1 }, counts = {} })
	check(lastRow().rushEnd == "" and lastRow().rush == "", "決まっていない理由は入れない")
	S.addSteps(40, "new", "gym", {}, {}, { rushEnd = "quit", rushHits = { 0, 0, 0, 0, 0 }, counts = {} })
	check(lastRow().rush == "s5:0,s10:0,s15:0,s20:0,s30:0", "最初の破壊がなければ first は入れない")
	local long = {}
	for i = 1, 60 do
		table.insert(long, { if i % 2 == 0 then "town13" else "town1", i * 2 })
	end
	S.addSteps(40, "new", "gym", {}, {}, { flow = long, counts = {} })
	local _, nFlow = string.gsub(lastRow().flow, ",", "")
	check(nFlow + 1 == 40, "様子のならびは 1 行 40 こまで")
	-- 1 つの束は STEPS_BATCH 行まで（MAX_BATCH のほうが小さければそちら）
	P.STEPS_BATCH = 1
	clock += 10000
	local nB = #posts
	S._flush(false)
	local stepPosts = 0
	for i = nB + 1, #posts do
		if string.find(posts[i].Body, '"kind":"steps"', 1, true) then
			stepPosts += 1
			local _, cnt = string.gsub(posts[i].Body, '"hour"', "")
			check(cnt == 1, "行動の束は STEPS_BATCH 行まで（" .. i .. "）")
		end
	end
	check(stepPosts >= 2, "長い行は小さな束に分けて送る")
	P.STEPS_BATCH = 5
	P.MAX_QUEUE = 5
	clock += 10000
	S._flush(false)
	check(#(select(1, S._steps())) == 0 and #(select(2, S._steps())) == 0, "のこりも送り終える")
end
local r4 = { UserId = 904, Name = "kid_mix" }
addedCb(r4) removingCb(r4)
S.addSteps(10, "back", "gym", {}, {})
clock += 10000
local nP2 = #posts
S._flush(false)
check(#posts == nP2 + 2, "プレイの記録と行動の記録は別の束で送る")
check(string.find(posts[nP2 + 1].Body, '"kind"', 1, true) == nil and string.find(posts[nP2 + 1].Body, "kid_mix", 1, true) ~= nil, "プレイの記録の束には kind がつかない")
check(string.find(posts[nP2 + 2].Body, "kid_mix", 1, true) == nil and string.find(posts[nP2 + 2].Body, "904", 1, true) == nil, "行動の記録の束に名前・UserId は入らない")
-- だれが・いつ の束が届かない間は、行動の束を送らない（いつも だれが・いつ が先）
local r6 = { UserId = 907, Name = "kid_first" }
addedCb(r6) removingCb(r6)
S.addSteps(30, "new", "town", {}, {})
nextBody = "<html>error</html>"
clock += 10000
local nP4 = #posts
S._flush(false)
check(#posts == nP4 + 1 and string.find(posts[#posts].Body, "kid_first", 1, true) ~= nil, "だれが・いつ の束が残っている間は、行動の束を送らない")
nextBody = '{"ok":true,"kind":"steps","n":1}'
clock += 10000
S._flush(false)
check(#posts == nP4 + 3 and string.find(posts[#posts].Body, '"kind":"steps"', 1, true) ~= nil and string.find(posts[#posts].Body, "diag", 1, true) == nil, "だれが・いつ が届いたあとに行動の束を送る・diag は行動の束に入れない")
-- PLAY-STEPS-002: 転送のエラー（答えだけ読めない）で残った だれが・いつ の束は、行動の束を止めない
local r7 = { UserId = 908, Name = "kid_redir" }
addedCb(r7) removingCb(r7)
S.addSteps(45, "new", "town", { "tryStart" }, { tryStart = 3 })
redirectMode = "throw"
clock += 10000
local nP5 = #posts
S._flush(false)
local _, btRd = S._rows()
local _, stRd = S._steps()
check(#btRd == 1 and btRd[1].redir == true, "転送のエラーの束は同じ id で残す（送り直す）・印がつく")
local redirId = btRd[1].id
check(string.find(posts[nP5 + 1].Body, '"batch":"' .. redirId .. '"', 1, true) ~= nil, "残った束の id は、送った本文の id と同じ")
check(#posts == nP5 + 2 and string.find(posts[nP5 + 1].Body, "kid_redir", 1, true) ~= nil and string.find(posts[nP5 + 2].Body, '"kind":"steps"', 1, true) ~= nil, "転送のエラーで残った束があっても、行動の束は送る（だれが・いつ のあと）")
check(#stRd == 1 and stRd[1].tries == 1, "行動の束も答えが読めなければ残して数える（3 回まで・シート側は 2 回書かない）")
redirectMode = nil
nextBody = "<html>error</html>"
clock += 10000
S._flush(false)
check(string.find(posts[#posts].Body, '"batch":"' .. redirId .. '"', 1, true) ~= nil and string.find(posts[#posts].Body, "kid_redir", 1, true) ~= nil, "転送のエラーのあとの送り直しは、同じ id・同じ行（シート側が 2 回書かない形）")
local _, btRd2 = S._rows()
check(#btRd2 == 1 and btRd2[1].redir == nil, "ほかの失敗に変わったら印を外す（行動の束はまた待つ）")
local nP6 = #posts
clock += 10000
S._flush(false)
check(#posts == nP6 + 1 and string.find(posts[#posts].Body, "kid_redir", 1, true) ~= nil, "印が外れた束が残る間は、行動の束を送らない")
nextBody = '{"ok":true,"kind":"steps","n":1}'
clock += 10000
S._flush(false)
check(#(select(2, S._rows())) == 0 and #(select(2, S._steps())) == 0, "読めるようになったら両方とも消える")
-- 閉じるとき: 足した関数を最後の送りの前に呼ぶ
local r5 = { UserId = 905, Name = "kid_close" }
addedCb(r5)
S.onClose(function() S.addSteps(20, "new", "town", {}, {}) end)
local nP3 = #posts
closeCb()
check(#posts == nP3 + 2 and string.find(posts[#posts].Body, '"kind":"steps"', 1, true) ~= nil, "閉じるとき、残っている人の行動の記録も送る")
nextBody = '{"ok":true}'

-- たまりすぎたら古いものから捨てる（MAX_QUEUE = 5）
for i = 1, 10 do
	local p = { UserId = 1000 + i, Name = "p" .. i }
	addedCb(p) removingCb(p)
end
local r4, bt4 = S._rows()
local n = #r4
for _, x in ipairs(bt4) do n += #x.rows end
check(n == 5 and r4[#r4].name == "p10", "上限 5 行・新しいものを残す")

-- 閉じるとき: 残っている人を出たことにして送る
clock += 10000
local c = { UserId = 333, Name = "kid_c" }
addedCb(c)
now += 30
local before = #posts
closeCb()
local r5, bt5 = S._rows()
check(#r5 == 0 and #bt5 == 0 and #posts > before, "閉じるときに全部送る")
check(string.find(posts[#posts].Body, "kid_c", 1, true) ~= nil, "残っていた人の行も送る")
-- 1 束は MAX_BATCH 行まで
for i = before + 1, #posts do
	local _, cnt = string.gsub(posts[i].Body, '"userId"', "")
	check(cnt <= 2, "1 束 2 行まで（" .. i .. "）")
end
-- PLAY-STEPS-002: 閉じるとき、だれが・いつ の送りで期限（STEPS_CLOSE）をこえたら、行動の束は送らない
clock += 10000
local d = { UserId = 444, Name = "kid_late" }
addedCb(d)
now += 30
S.addSteps(25, "new", "town", {}, {})
nextBody = '{"ok":true}'
duringPost = function() clock += 1000 end -- だれが・いつ の POST がおそい
local nP7 = #posts
closeCb()
local stepsSent = false
for i = nP7 + 1, #posts do
	if string.find(posts[i].Body, '"kind":"steps"', 1, true) then stepsSent = true end
end
check(#posts > nP7 and not stepsSent, "閉じるときの期限をこえたら、行動の束は送らない（だれが・いつ は送る）")
-- PLAY-STEPS-SEND-001: 転送のエラーが続いても、あとから出た子の行動の束が止まらない
do
	local P = Config.PLAY_LOG
	local function idsFrom(k)
		local out = {}
		for i = k + 1, #posts do
			if string.find(posts[i].Body, '"kind":"steps"', 1, true) then
				table.insert(out, (string.match(posts[i].Body, '"batch":"(g%d+)"')))
			end
		end
		return out
	end
	local function clear()
		local a1, a2 = S._steps()
		table.clear(a1) table.clear(a2)
		local b1, b2 = S._rows()
		table.clear(b1) table.clear(b2)
	end
	local function fresh() -- 前のテストの閉じる期限をもどすため、閉じていないモジュールをもう 1 つ作る
		return makeModule()
	end
	clear()
	S = fresh()
	P.STEPS_BATCH = 1
	P.MAX_QUEUE = 50
	nextBody = '{"ok":true,"kind":"steps","n":1}'
	redirectMode = "throw"
	-- 前の決まり（false）: 1 つ目で止まる
	P.STEPS_KEEP_GOING = false
	S.addSteps(10, "new", "town", {}, {}) S.addSteps(20, "new", "town", {}, {}) S.addSteps(600, "new", "town", {}, {})
	local k = #posts
	S._flush(false)
	check(#idsFrom(k) == 1, "STEPS_KEEP_GOING = false なら前と同じ（1 つ失敗したら止まる）")
	clock += 60
	S._flush(false)
	check(#idsFrom(k) == 1, "false なら 60 秒後もまだ待っている")
	-- 新しい決まり
	S = fresh()
	P.STEPS_KEEP_GOING = true
	S.addSteps(10, "new", "town", {}, {}) S.addSteps(20, "new", "town", {}, {}) S.addSteps(600, "new", "town", {}, {})
	k = #posts
	local kAll = k
	S._flush(false)
	local one = idsFrom(k)
	check(#one == 3 and one[1] ~= one[2] and one[2] ~= one[3], "転送のエラーでも、並んでいる束を全部 1 回ずつ送る")
	clock += 60
	S.addSteps(900, "back", "town", {}, {})
	k = #posts
	S._flush(false)
	local two = idsFrom(k)
	check(#two == 4 and not table.find(one, two[1]), "60 秒後にまた送る・まだ送っていない束が先")
	for _ = 1, 4 do
		clock += 60
		S._flush(false)
	end
	local times = {}
	for _, id in ipairs(idsFrom(kAll)) do times[id] = (times[id] or 0) + 1 end
	local kinds, exact = 0, true
	for _, n in pairs(times) do kinds += 1 exact = exact and n == 3 end
	check(#(select(2, S._steps())) == 0 and kinds == 4 and exact, "転送のエラーの束は、どれもちょうど 3 回送ってから捨てる")
	-- ほかの失敗では、前と同じように止まって間をあける
	redirectMode = nil
	nextBody = "<html>error</html>"
	S.addSteps(10, "new", "town", {}, {}) S.addSteps(20, "new", "town", {}, {})
	k = #posts
	clock += 10000
	S._flush(false)
	S._flush(false)
	check(#idsFrom(k) == 1, "ほかの失敗なら 1 つで止まって間をあける")
	local failedId = idsFrom(k)[1]
	-- 閉じるとき: ほかの失敗でも残りの束へ進む・送っていない束が先
	S.addSteps(1200, "new", "town", {}, {})
	playerList = {}
	local keepSpawn = spawnRun
	spawnRun = false -- init の送りのくり返しは動かさない
	S.init()
	spawnRun = keepSpawn
	k = #posts
	closeCb()
	local three = idsFrom(k)
	check(#three == 3 and three[1] ~= three[2] and three[2] ~= three[3] and three[1] ~= three[3], "閉じるときは、失敗しても残りの束を 1 回ずつ送る")
	check(three[3] == failedId and three[1] ~= failedId and three[2] ~= failedId, "閉じるときは、まだ送っていない束が先・送り直しは最後")
	-- ふつうの送り 1 回の上限
	S = fresh()
	P.STEPS_PER_FLUSH = 2
	redirectMode = "throw"
	for i = 1, 5 do S.addSteps(i * 10, "new", "town", {}, {}) end
	k = #posts
	S._flush(false)
	check(#idsFrom(k) == 2, "ふつうの送り 1 回は STEPS_PER_FLUSH 束まで")
	redirectMode = nil
	-- 送っている途中にサーバーが閉じた: 途中の 1 つのあと、閉じるときに足した行が古い束の残りより先
	S = fresh()
	P.STEPS_PER_FLUSH = 10
	nextBody = '{"ok":true,"kind":"steps","n":1}'
	local keep2 = spawnRun
	spawnRun = false
	S.init()
	spawnRun = keep2
	local _, sb = S._steps()
	for i = 1, 3 do table.insert(sb, { id = "g90" .. i, rows = {}, kind = "steps", tries = 1 }) end
	S.onClose(function() S.addSteps(1500, "new", "town", {}, {}) end)
	spawnFn = function(f) coroutine.wrap(f)() end
	waitFn = function() coroutine.yield() end
	duringPost = function() coroutine.yield() end
	k = #posts
	local normal = coroutine.create(function() S._flush(false) end)
	assert(coroutine.resume(normal)) -- 1 つ目の POST の答えを待っている
	local spawned = {}
	spawnFn = function(f) local c = coroutine.create(f) table.insert(spawned, c) assert(coroutine.resume(c)) end
	local close = coroutine.create(closeCb)
	assert(coroutine.resume(close))
	check(#idsFrom(k) == 1 and coroutine.status(close) == "suspended", "途中の POST が終わるのを待つ")
	assert(coroutine.resume(normal)) -- 答えが来た
	check(#idsFrom(k) == 1, "閉じはじめたら、ふつうの送りは次の束を取らない")
	assert(coroutine.resume(spawned[1]))
	local four = idsFrom(k)
	check(#four == 4 and string.sub(four[2], 1, 3) ~= "g90", "閉じるときに足した行の束が、古い束の送り直しより先")
	assert(coroutine.resume(close))
	check(coroutine.status(close) == "dead", "送り終えたら、閉じる待ちも終わる")
	-- 答えの来ない POST: CLOSE_HARD で待つのをやめる
	S = fresh()
	spawnRun = false
	S.init()
	spawnRun = keep2
	S.addSteps(60, "new", "town", {}, {})
	duringPost = function() coroutine.yield() end
	local close2 = coroutine.create(closeCb)
	assert(coroutine.resume(close2))
	clock += 26
	assert(coroutine.resume(close2))
	check(coroutine.status(close2) == "suspended", "27 秒までは待つ")
	clock += 2
	assert(coroutine.resume(close2))
	check(coroutine.status(close2) == "dead", "答えの来ない POST があっても、27 秒で待つのをやめる")
	-- だれが・いつ の送りは CLOSE_HARD で打ち切らない（前と同じで、終わりまで待つ）
	S = fresh()
	spawnRun = false
	S.init()
	spawnRun = keep2
	for i = 1, 3 do
		local q = { UserId = 2000 + i, Name = "kid_end" .. i }
		addedCb(q) removingCb(q)
	end
	P.MAX_BATCH = 2
	duringPost = function() coroutine.yield() end
	k = #posts
	local close3 = coroutine.create(closeCb)
	assert(coroutine.resume(close3)) -- 1 つ目の だれが・いつ の束の答えを待っている
	clock += 28
	assert(coroutine.resume(close3)) -- 28 秒で答えが来た
	local named = 0
	for i = k + 1, #posts do
		if string.find(posts[i].Body, "kid_end", 1, true) then named += 1 end
	end
	check(named == 2, "だれが・いつ の束は、27 秒をこえても残りを送る")
	spawnFn = function(f) f() end
	waitFn = function() end
	duringPost = nil
	P.STEPS_KEEP_GOING = nil
	nextBody = '{"ok":true}'
end
print("all ok")
