-- P2-MONTHLY-001: 今月の技を決める（純粋な関数だけ。サーバーとクライアントの両方から使う）。
-- 今月がどの技かを決めるのはサーバー（MonthlyMoveService）。クライアントは ReplicatedStorage の属性を読むだけで、
-- 自分の時計では決めない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local CombatMotionConfig = require(Shared.CombatMotionConfig)

local MonthlyMove = {}

local function cfg()
	return Config.MONTHLY_MOVE
end

-- 使ってよい技の id か（見せる技の並びにあり、技の強さの区分があるもの）
function MonthlyMove.isValidMove(id)
	if type(id) ~= "string" or CombatMotionConfig.CLASS_OF[id] == nil then
		return false
	end
	for _, known in ipairs(Config.SHOW_MOVES.ORDER) do
		if known == id then
			return true
		end
	end
	return false
end

-- UNIX 時刻（秒・UTC）→ 日本の時間の月（1〜12）
function MonthlyMove.monthAt(unixSeconds)
	local c = cfg()
	local offset = (c and c.UTC_OFFSET_HOURS or 9) * 3600
	local t = os.date("!*t", math.floor(unixSeconds) + offset)
	return t.month
end

-- 月 → 技の id（表に無い・使えない id なら nil）
function MonthlyMove.moveForMonth(month)
	local c = cfg()
	if not c or c.ENABLED ~= true or type(c.TABLE) ~= "table" then
		return nil
	end
	local id = c.TABLE[month]
	if MonthlyMove.isValidMove(id) then
		return id
	end
	return nil
end

-- UNIX 時刻 → 今月の技の id（無ければ nil）
function MonthlyMove.moveAt(unixSeconds)
	return MonthlyMove.moveForMonth(MonthlyMove.monthAt(unixSeconds))
end

-- サーバーが決めた今月の技（属性）を読む。クライアント・サーバーどちらでも。無ければ nil
function MonthlyMove.published()
	local c = cfg()
	local value = c and ReplicatedStorage:GetAttribute(c.ATTRIBUTE or "MonthlyMove")
	if MonthlyMove.isValidMove(value) then
		return value
	end
	return nil
end

return MonthlyMove
