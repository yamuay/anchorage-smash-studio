-- REPORT-CARE-001: ReportNotifyService の確かめ（Roblox の外の luau CLI で、Roblox のサービスをまねて動かす。CI には入れていない）。
-- 動かし方: リポのいちばん上で  python scripts/test-report.py
-- 見ないもの: 本物の DataStore・Slack・画面・体の動き（Studio と人間の Play で見る）
local function check(c, msg) if not c then error("FAIL: " .. msg) end print("ok  " .. msg) end

-- ---- 時計と task のまね（時間は advance で進める）----
local clock = 1000
local queue = {}
local function resume(co, ...)
	local ok, e = coroutine.resume(co, ...)
	if not ok then error(e) end
end
local task = {
	wait = function(s) table.insert(queue, { at = clock + (s or 0), co = coroutine.running() }) return coroutine.yield() end,
	spawn = function(f, ...) local co = coroutine.create(f) resume(co, ...) return co end,
	delay = function(s, f, ...) table.insert(queue, { at = clock + s, co = coroutine.create(f), args = table.pack(...) }) end,
}
local function advance(seconds)
	local stop = clock + seconds
	while true do
		local best
		for i, q in ipairs(queue) do
			if q.at <= stop and (best == nil or q.at < queue[best].at) then best = i end
		end
		if best == nil then break end
		local q = table.remove(queue, best)
		clock = math.max(clock, q.at)
		if q.args then resume(q.co, table.unpack(q.args, 1, q.args.n)) else resume(q.co) end
	end
	clock = stop
end
local realOs = os
local os = { clock = function() return clock end, time = function() return 1798770000 + math.floor(clock) end, date = realOs.date }

-- ---- サービスのまね ----
local posts, saved, notices, asks, calmed, unready = {}, {}, {}, {}, {}, {}
local status, slow = 200, 0
local players, removingCb, closeCb, reportCb = {}, nil, nil, nil
local place = "town"
local services = {}
services.DataStoreService = { GetDataStore = function() return {
	RemoveAsync = function(_, key) saved[key] = nil end,
	UpdateAsync = function(_, key, fn) local v, ids = fn(saved[key] and saved[key].v) if v ~= nil then saved[key] = { v = v, ids = ids } end end,
	ListKeysAsync = function() error("none") end,
} end }
services.HttpService = {
	GetSecret = function() return { AddPrefix = function() return "url" end } end,
	JSONEncode = function(_, v) return v.text end,
	RequestAsync = function(_, req)
		if slow > 0 then task.wait(slow) end
		table.insert(posts, req.Body)
		return { StatusCode = status, Success = status < 300, Body = "ok", Headers = {} }
	end,
}
services.Players = { PlayerRemoving = { Connect = function(_, f) removingCb = f end }, GetPlayers = function() return players end }
services.RunService = { IsStudio = function() return true end }
local function typeof(v) return if type(v) == "table" and v.Headers == nil and v.__player then "Instance" else type(v) end
local Config = {}
--@@CONFIG@@
local Remotes = {
	ReportNotify = { OnServerEvent = { Connect = function(_, f) reportCb = f end } },
	Ui = { FireClient = function(_, p, event, data)
		if event == "notice" then table.insert(notices, { p = p, text = data }) else table.insert(asks, { p = p, event = event, data = data }) end
	end },
}
local modules = {
	Config = Config, Remotes = Remotes,
	TownDistricts = { at = function() return { name = "天神" } end },
	SmashMatchService = { isInMatch = function() return place == "match" end },
	FightReadyService = { isReady = function() return false end, setReady = function(p, v) assert(v == false) place = "town" table.insert(unready, p) end },
	StreetFightService = { isProtected = function() return true end, calm = function(p, s) table.insert(calmed, { p = p, s = s }) end },
}
local shared_ = setmetatable({}, { __index = function(_, k) return k end })
services.ReplicatedStorage = { WaitForChild = function() return shared_ end }
local game = { PlaceVersion = 1, JobId = "job", GetService = function(_, n) return services[n] end, BindToClose = function(_, f) closeCb = f end }
local script = { Parent = shared_ }
local require = function(n) return modules[n] end
local Random = { new = function() return { NextInteger = function(_, a, b) return math.random(a, b) end } end }
local warn = function() end

local Service = (function()
--@@MODULE@@
end)()
Service.init()

local nextId = 555000100
local function join(name)
	nextId += 1
	local root = { Position = 0, IsA = function() return true end }
	local p = { __player = true, UserId = nextId, Name = name, DisplayName = name .. "_disp", Parent = services.Players,
		Character = { FindFirstChild = function() return root end } }
	table.insert(players, p)
	return p
end
local function leave(p)
	table.remove(players, table.find(players, p))
	task.spawn(removingCb, p)
	p.Parent = nil
end
local function press(p, ...) task.spawn(reportCb, p, ...) end
local function lastNotice(p) for i = #notices, 1, -1 do if notices[i].p == p then return notices[i].text end end return nil end
local function lastPost() return posts[#posts] end
local function has(s, x) return string.find(s, x, 1, true) ~= nil end
local function count(t) local n = 0 for _ in pairs(t) do n += 1 end return n end
local R = Config.REPORT_NOTIFY

-- 1) 1 人で「こわい」→ その場で守る → 答えるまで送らない → 答えると相手つきで送る
local a = join("kid_a")
place = "match"
press(a, "scary")
check(#calmed == 1 and calmed[1].p == a and calmed[1].s == 180 and #unready == 1, "「こわい」はその場で守る（答えを待たない）")
check(#asks == 1 and asks[1].event == "reportAsk" and asks[1].data.reason == "scary", "何のことかをたずねる")
check(has(asks[1].data.note, "3分間は"), "守ったことを、たずねる板で 3 分と知らせる")
check(#posts == 0, "答えるまで送らない")
check(count(saved) == 1, "記録は、答えを待たずに残る（サーバーが落ちても消えない）")
for _, s in pairs(saved) do
	check(s.v.target == "答えなし" and s.v.reporter.userId == a.UserId, "はじめの記録は「答えなし」")
end
press(a, "scary", "player")
check(#posts == 1 and has(lastPost(), "種類: こわい・いやなことがあった") and has(lastPost(), "相手: ほかのプレイヤー"), "答えが Slack の文に入る")
check(has(lastPost(), "ほかの人: いない"), "1 人の時は「いない」")
check(has(lastPost(), "場所: 試合中"), "場所は、守る前（押した時）のもの")
check(not has(lastPost(), "kid_a") and not has(lastPost(), tostring(a.UserId)), "名前・ID は Slack に出ない")
check(count(saved) == 1, "記録が 1 つ")
for _, s in pairs(saved) do
	check(s.v.target == "ほかのプレイヤー" and s.v.alone == true and s.v.reporter.userId == a.UserId and s.ids[1] == a.UserId, "記録に相手・1 人だったか・だれか・消去用の ID")
end
press(a, "scary", "foe")
advance(30)
check(#posts == 1, "2 回答えても・時間がたっても、2 つ送らない")

-- 2) 60 秒の間は受けつけない。守りだけは働く
press(a, "target")
check(#posts == 1 and #asks == 1 and lastNotice(a) == R.text_wait, "60 秒の間は送らない")
check(#calmed == 2, "送れない時も守る")
advance(3)
check(has(lastNotice(a), "3分間は"), "送れないわけのあとに、守ったことを知らせる")
press(a, "target") press(a, "target")
check(#calmed == 3, "1 秒の間の連打は 1 回だけ")

-- 3) 「その他」「ことば」は守らない（モンコンを外さない）・答えなしでも 20 秒で送る
local b = join("kid_b")
press(b, "other")
check(#calmed == 3, "「その他」では外さない")
advance(19)
check(#posts == 1, "19 秒ではまだ")
advance(4)
check(#posts == 2 and has(lastPost(), "相手: 答えなし") and has(lastPost(), "ほかの人: いた"), "答えなしでも送る・ほかの人がいたか")
check(not has(lastPost(), "kid_a") and not has(lastPost(), "kid_b"), "ほかの子の名前も出ない")

-- 4) とじる = すぐ答えなしで送る
advance(60)
press(b, "words") press(b, "words", "skip")
check(#posts == 3 and has(lastPost(), "相手: 答えなし"), "とじると、すぐ送る")

-- 5) まちがえた = 送らない・記録しない・すぐ押し直せる
advance(60)
local before = count(saved)
press(b, "words") press(b, "words", "cancel")
advance(30)
check(#posts == 3 and count(saved) == before and lastNotice(b) == R.ASK.text_cancelled, "まちがえた時は送らない・押した時の記録も消す")
press(b, "other") press(b, "other", "screen")
check(#posts == 4 and has(lastPost(), "相手: 画面の文字・そうさ"), "まちがえたあとは、60 秒待たずに押し直せる")

-- 6) こわれた値・たずねていない答えは捨てる
local n = #posts
press(b, "x") press(b, 5) press(b, "scary", "player") press(a, "other", {}) press(a, {}, "player")
advance(25)
check(#posts == n, "決まった id でない値・たずねていない答えは捨てる")
local c = join("kid_c")
press(c, "words") press(c, "words", "hacked") press(c, "scary", "player") press(c, "words", 1)
check(#posts == n, "知らない相手・ちがう種類の答えでは送らない")
press(c, "other") -- 2 つ目は始めない
advance(23)
check(#posts == n + 1 and has(lastPost(), "種類: へんな名前"), "1 人 1 つだけ・はじめの種類で送る")

-- 7) 答える前にぬけても送る（だれかの記録も残る）
local d = join("kid_d")
press(d, "scary")
leave(d)
check(#posts == n + 2 and has(lastPost(), "相手: 答えなし"), "ぬけても、答えなしで送る")
local found = false
for _, s in pairs(saved) do if s.v.reporter.userId == d.UserId then found = true end end
check(found, "ぬけた子の記録も残る")
advance(30)
check(#posts == n + 2, "ぬけたあとの時間切れで 2 つ送らない")

-- 8) 同時に 3 人: 2 つまで・3 つ目も落とさない
slow = 3
local k = { join("k1"), join("k2"), join("k3") }
for _, p in ipairs(k) do press(p, "other") end
for _, p in ipairs(k) do press(p, "other", "foe") end
advance(2)
check(#posts == n + 2, "送っている途中")
advance(1.1)
check(#posts == n + 4, "同時に送るのは 2 つまで")
advance(4)
check(#posts == n + 5, "3 つ目は順番を待って送る")
slow = 0

-- 9) 1 サーバー 3 回まで・1 時間 20 回まで（待っている分も数える）
local f = join("kid_f")
for i = 1, 3 do press(f, "other") press(f, "other", "foe") advance(61) end
local m = #posts
press(f, "scary")
check(#posts == m and lastNotice(f) == R.text_limit, "1 人 3 回まで")
check(calmed[#calmed].p == f, "上限をこえても守る")
local sentNow = #posts
local many = {}
for i = 1, 30 do many[i] = join("m" .. i) press(many[i], "other") end
advance(25)
check(#posts <= R.SERVER_MAX_PER_HOUR and #posts > sentNow, "1 時間 20 回をこえない（" .. #posts .. "）")

-- 10) Slack が失敗した時: 記録は残り、子には Report を案内
advance(4000)
status = 500
local g = join("kid_g")
local r0 = count(saved)
press(g, "other") press(g, "other", "foe")
check(count(saved) == r0 + 1 and lastNotice(g) == R.text_failed, "Slack がだめでも記録は残る・Report を案内")

-- 11) 答えを待つ間に Slack が「待って」（429・30 秒）になっても、あとで送る。サーバーの外の失敗はくり返さない
status = 429
local w1, w2 = join("kid_w1"), join("kid_w2")
press(w1, "other") press(w2, "other")
press(w1, "other", "foe")
local p0 = #posts
status = 200
leave(w2)
advance(20)
check(#posts == p0, "「待って」の間は送らない")
advance(12)
check(#posts == p0 + 2, "「待って」が終わったら、2 つとも送る（ぬけた子の分も）")

-- 11b) 「待って」の最中におしても受けつける（記録を残し、終わったら送る）
advance(4000)
status = 429
local w3, w4 = join("kid_w3"), join("kid_w4")
press(w3, "other") press(w3, "other", "foe")
status = 200
local r2, p2 = count(saved), #posts
press(w4, "other") press(w4, "other", "screen")
check(count(saved) == r2 + 1 and #posts == p2, "「待って」の最中におしても、記録は残る")
advance(32)
check(#posts == p2 + 2, "「待って」の最中の分も、あとで送る")

-- 12) 切った時は前と同じ
status = 200
R.ASK.ENABLED = false
R.PROTECT.ENABLED = false
local h = join("kid_h")
local q, calm0, ask0 = #posts, #calmed, #asks
press(h, "scary")
check(#posts == q + 1 and #calmed == calm0 and #asks == ask0, "ENABLED = false なら、たずねない・守らない・すぐ送る")
R.ASK.ENABLED = true
R.PROTECT.ENABLED = true
-- 13) サーバーが閉じる時: 待っている分を送り終わるまで待つ（閉じはじめたら、もうたずねない）
local e = join("kid_e")
slow = 3
local z, ask1 = #posts, #asks
press(e, "target")
local closed = false
task.spawn(function() closeCb() closed = true end)
press(join("kid_late"), "scary")
check(#asks == ask1 + 1, "閉じはじめたら、たずねない")
check(not closed, "送り終わるまで閉じない")
advance(4)
check(closed and #posts == z + 2, "閉じる時も、閉じはじめてからの分も送る")
-- 14) 「待って」の最中に閉じる時: 20 秒以内に閉じる（記録は残る）
slow = 0
closed = false
status = 429
local r3 = count(saved)
press(join("kid_z1"), "other")
task.spawn(function() closeCb() closed = true end)
check(not closed, "「待って」の最中は、少し待つ")
advance(R.CLOSE_SECONDS - 1)
check(closed and count(saved) == r3 + 1, "あきらめて閉じる・記録は残る")
print("すべて ok")
