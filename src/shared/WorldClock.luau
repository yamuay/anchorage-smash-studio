-- TOWN-006: 福岡の「今」を決める（純粋な関数だけ）。季節・時間帯・季節の行事を、日本の時間（福岡）から出す。
-- オーナーの指示（2026-11-25 15:41 JST）: 街の季節はアクセス時の季節・時間帯で朝昼晩・夜はジムを明るく街は夜景・福岡の季節の行事（例: 山笠は 6 月〜7 月前半）。
-- 決めるのはサーバー（WorldClockService）。サーバーの os.time()（UTC）を日本の時間に直して使う。クライアントの時計・外部通信は使わない
-- （同じサーバーの子は同じ景色を見る・端末の時計をいじっても変わらない。Claude の案＝福岡の今を見せる。docs/proposals/QUALITY_PASS_2026-11-25.md 11 章）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local WorldClock = {}

local function cfg()
	return Config.WORLD_CLOCK
end

-- UNIX 時刻（秒・UTC）→ 日本の時間の { month, day, hour, min }
function WorldClock.dateAt(unixSeconds)
	local c = cfg()
	local offset = (c and c.UTC_OFFSET_HOURS or 9) * 3600
	local t = os.date("!*t", math.floor(unixSeconds) + offset)
	return { month = t.month, day = t.day, hour = t.hour, min = t.min }
end

-- 月 → 季節（"spring" 3〜5 月・"summer" 6〜8 月・"autumn" 9〜11 月・"winter" 12〜2 月）
function WorldClock.seasonOf(month)
	if month >= 3 and month <= 5 then
		return "spring"
	elseif month >= 6 and month <= 8 then
		return "summer"
	elseif month >= 9 and month <= 11 then
		return "autumn"
	end
	return "winter"
end

-- 時（0〜23）→ 時間帯（Config.WORLD_CLOCK.PHASE_HOURS の区切り。"morning"・"day"・"evening"・"night"）
function WorldClock.phaseOf(hour)
	local h = cfg().PHASE_HOURS
	if hour >= h.morning and hour < h.day then
		return "morning"
	elseif hour >= h.day and hour < h.evening then
		return "day"
	elseif hour >= h.evening and hour < h.night then
		return "evening"
	end
	return "night"
end

-- 月・日 → その日に出す行事の id の一覧（Config.WORLD_CLOCK.EVENTS の from〜to。年をまたぐ期間も数える）。
-- list を渡すと、その一覧で調べる（P2-THAIDAY-001: ジムの中の行事 GYM_EVENTS）
function WorldClock.eventsOn(month, day, list)
	local out = {}
	local key = month * 100 + day
	for _, e in ipairs(list or cfg().EVENTS) do
		local from = e.from[1] * 100 + e.from[2]
		local to = e.to[1] * 100 + e.to[2]
		local on
		if from <= to then
			on = key >= from and key <= to
		else
			on = key >= from or key <= to
		end
		if on and e.enabled ~= false then
			table.insert(out, e.id)
		end
	end
	return out
end

-- 今の状態 { season, phase, events = { id, ... }, date }。Config.WORLD_CLOCK.FORCE（確かめ用）があれば、その値を優先する
function WorldClock.stateAt(unixSeconds)
	local c = cfg()
	local d = WorldClock.dateAt(unixSeconds)
	local force = c.FORCE or {}
	if force.month then
		d.month, d.day = force.month, force.day or 1
	end
	if force.hour then
		d.hour = force.hour
	end
	return {
		date = d,
		season = force.season or WorldClock.seasonOf(d.month),
		phase = force.phase or WorldClock.phaseOf(d.hour),
		events = WorldClock.eventsOn(d.month, d.day),
	}
end

return WorldClock
