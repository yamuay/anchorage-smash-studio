-- PLAY-STEPS-003: PlayTrackService の「様子のならび・ラッシュの終わり・破壊の数・回数」を、Roblox の外の luau CLI で確かめる。
-- 動かし方: リポのいちばん上で  python scripts/test-playsteps.py [luau の場所]（印の所に src/server/PlayTrackService.luau を入れて動かす）
local function check(c, msg) if not c then error("FAIL: " .. msg) end print("ok  " .. msg) end

local clock = 0
local sent = {} -- PlayLogService.addSteps に渡った物
local closeHook
local loopFn
local attackCb
local addedCb, removingCb
local playerList = {}

local Config = {
	PLAY_TRACK = {
		ENABLED = true, IN_STUDIO = false, CHECK = 2, EARLY = 60, RATE_BASE = 48, RATE_PER = 8, RATE_RESERVE = 0.3, SECONDS_MAX = 7200,
		MARKS = { { 30, "s30" } }, LEN = { { 30, "a" } }, LEN_OVER = "z",
		ACTS = { attack = true, building = true, rushStart = true, grow = true },
	},
	PLAY_LOG = {
		STEPS = true, STEPS_DETAIL = true, STEPS_FLOW_MAX = 6,
		STEPS_RUSH_END = { "full", "shrink", "leaveTown", "unequip", "pair", "noBody", "quit", "other" },
		STEPS_RUSH_AT = { 5, 10, 15, 20, 30 },
		STEPS_COUNT = { "attack", "building" },
	},
}
local PlayLogService = {
	addSteps = function(...)
		local seconds, isNew, last, list, did, detail = ...
		local n = select("#", ...)
		table.insert(sent, { seconds = seconds, last = last, list = list, detail = detail, n = n })
	end,
	onClose = function(f) closeHook = f end,
}
local mods = {
	PlayLogService = PlayLogService,
	FightReadyService = { isReady = function() return false end },
	SmashMatchService = { isInMatch = function() return false end },
	TownSparService = { isSparring = function() return false end },
	SmashCombatService = { onAttack = function(f) attackCb = f end },
	SizeService = { onAskedGrow = function() end },
}
local script = { Parent = setmetatable({}, { __index = function(_, k) return k end }) }
local require = function(x)
	if x == "CFG" then return Config end
	if x == "ARENA" then return { inTown = function(p) return p.town end } end
	if mods[x] then return mods[x] end
	error("require " .. tostring(x))
end
local Players = {
	PlayerAdded = { Connect = function(_, f) addedCb = f end },
	PlayerRemoving = { Connect = function(_, f) removingCb = f end },
	GetPlayers = function() return playerList end,
}
local services = {
	AnalyticsService = { LogCustomEvent = function() end },
	Players = Players,
	RunService = { IsStudio = function() return false end },
	ReplicatedStorage = { WaitForChild = function() return { Config = "CFG", Arena = "ARENA" } end },
}
local game = { GetService = function(_, n) return services[n] end }
local Enum = { AnalyticsCustomFieldKeys = { CustomField01 = { Name = "F1" }, CustomField02 = { Name = "F2" }, CustomField03 = { Name = "F3" } } }
local os = setmetatable({ clock = function() return clock end }, { __index = os })
local warn = function() end
local task = {
	spawn = function(f) loopFn = f end,
	wait = function() coroutine.yield() end,
}

-- 子のまね: 属性と体（root.Position.town で街の中か）
local function kid(name)
	local attrs = {}
	local root = { Position = { town = false }, IsA = function() return true end }
	local char = { FindFirstChild = function(_, n) return if n == "HumanoidRootPart" then root else nil end, GetScale = function() return 1 end }
	local p = { Name = name, Parent = Players, Character = char }
	function p:GetAttribute(k) return attrs[k] end
	function p:SetAttribute(k, v) attrs[k] = v end
	p._attrs, p._root, p._char = attrs, root, char
	return p
end

local T = (function()
--@@MODULE@@
end)()

T.init()
local loop = coroutine.create(loopFn)
local function tick(sec)
	clock += sec
	coroutine.resume(loop)
end
coroutine.resume(loop) -- 最初の wait まで

local a = kid("kid_a")
playerList = { a }
addedCb(a)
tick(2) -- gym
a._attrs.GiantTry = true
tick(2) -- try
tick(2) -- try のまま（足さない）
a._attrs.GiantTry = nil
a._attrs.StreetReady = true
a._char.GetScale = function() return 13 end
tick(2) -- town13
-- 回数: 技 3 回・ビル 2 回（初回の印は 1 回だけのまま）
attackCb(a) attackCb(a) attackCb(a)
T.mark(a, "building") T.mark(a, "building")
-- はじめてのラッシュ: 始めて 3 秒で 1 こ、12 秒で 1 こ、40 秒で 1 こ（30 秒をこえた分は区切りに入らない）
T.rushBegin(a)
clock += 3 T.rushHit(a)
clock += 9 T.rushHit(a)
clock += 28 T.rushHit(a)
T.rushEnd(a, "shrink")
clock += 1 T.rushHit(a) -- 終わったあとは数えない
T.rushEnd(a, "full") -- 2 回目の理由は使わない
a._char.GetScale = function() return 1 end
tick(2) -- town1
removingCb(a)
check(#sent == 1, "出た時に 1 行")
local d = sent[1].detail
check(d ~= nil and sent[1].n == 6, "STEPS_DETAIL = true で 6 つ目の引数を渡す")
local flow = {}
for _, e in ipairs(d.flow) do table.insert(flow, e[1] .. ":" .. e[2]) end
check(table.concat(flow, ",") == "gym:2,try:4,town13:8,town1:51", "様子は変わった時だけ（" .. table.concat(flow, ",") .. "）")
check(d.rushEnd == "shrink", "はじめてのラッシュの終わりは、先に入った理由 1 つ")
check(table.concat(d.rushHits, ",") == "1,1,2,2,2" and math.floor(d.rushFirst) == 3, "5・10・15・20・30 秒までの累計と、最初の破壊までの秒（" .. table.concat(d.rushHits, ",") .. "）")
check(d.counts.attack == 3 and d.counts.building == 2, "技とビルの回数（毎回）")
check(sent[1].list[1] == "attack" and sent[1].list[2] == "building" and #sent[1].list == 2, "初回の印は今までどおり 1 回ずつ")

-- ラッシュの最中に出て行った: RushService の見立て（leaving = true）を使う。見立てがなければ quit
local probeLeaving
T.setRushProbe(function(_, leaving) probeLeaving = leaving return nil end)
local b = kid("kid_b")
playerList = { b }
addedCb(b)
T.rushBegin(b)
removingCb(b)
check(sent[2].detail.rushEnd == "quit" and probeLeaving == true, "ラッシュの最中に出て行った → quit")
T.setRushProbe(function(_, leaving) return if leaving then "pair" else "other" end)
local c = kid("kid_c")
addedCb(c)
T.rushBegin(c)
removingCb(c)
check(sent[3].detail.rushEnd == "pair", "出て行く時でも、先の順の理由（街の 1 対 1）が当たればそれ")
-- ラッシュをしていない回は理由も破壊も空
local e = kid("kid_e")
addedCb(e)
removingCb(e)
check(sent[4].detail.rushEnd == nil and sent[4].detail.rushHits == nil and sent[4].detail.rushFirst == nil, "ラッシュをしていなければ空")
-- サーバーが閉じる: 出て行ったのではない
local f = kid("kid_f")
playerList = { f }
addedCb(f)
T.rushBegin(f)
closeHook()
check(sent[5].detail.rushEnd == "other", "サーバーが閉じた時は quit にしない")
-- 上限: 6 こまで。ちょうど 6 こなら全部のこす（Codex A1 P2）。7 こ目からは 5 こ目を「切った印 other（5 こ目の秒）」・6 こ目を最後の様子に
local g6 = kid("kid_g6")
playerList = { g6 }
addedCb(g6)
g6._attrs.StreetReady = true
g6._root.Position.town = true
for i = 1, 6 do
	g6._char.GetScale = function() return if i % 2 == 0 then 13 else 1 end
	tick(2)
end
removingCb(g6)
local g6f = {}
for _, x in ipairs(sent[6].detail.flow) do table.insert(g6f, x[1]) end
check(table.concat(g6f, ",") == "town1,town13,town1,town13,town1,town13", "ちょうど上限の数なら切らずに全部（" .. table.concat(g6f, ",") .. "）")
local g = kid("kid_g")
playerList = { g }
addedCb(g)
g._attrs.StreetReady = true
g._root.Position.town = true
for i = 1, 10 do
	g._char.GetScale = function() return if i % 2 == 0 then 13 else 1 end
	tick(2)
end
removingCb(g)
local gf = {}
for _, x in ipairs(sent[7].detail.flow) do table.insert(gf, x[1] .. ":" .. x[2]) end
check(#gf == 6 and gf[1] == "town1:2" and gf[4] == "town13:8" and gf[5] == "other:10" and gf[6] == "town13:20",
	"上限をこえたら 5 こ目を切った印 other（5 こ目の秒）に・最後の様子を 6 こ目に（" .. table.concat(gf, ",") .. "）")

-- STEPS_DETAIL = false: 何も集めない・前と同じ 5 つの引数
Config.PLAY_LOG.STEPS_DETAIL = false
local h = kid("kid_h")
playerList = { h }
addedCb(h)
T.rushBegin(h) T.rushHit(h) attackCb(h)
tick(2)
removingCb(h)
check(sent[8].detail == nil and sent[8].n == 5, "STEPS_DETAIL = false なら前と同じ 5 つの引数（足す物なし）")
print("all ok")
