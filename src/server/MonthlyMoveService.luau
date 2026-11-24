-- P2-MONTHLY-001: 今月の技をサーバーが決めて、みんなに知らせる（ReplicatedStorage の属性・ジムのかべのボード）。
-- 時計はサーバーの os.time()（UTC）を日本の時間に直して使う。クライアントの時計・外部通信は使わない。
-- refresh() は、サーバーの起動時と、試合・練習の受け付け（SmashMatchService._start）のときに呼ぶ。
-- 試合の途中では変えない（月が変わったら、次の受け付けで切りかわる）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local CombatMotionConfig = require(Shared.CombatMotionConfig)
local MonthlyMove = require(Shared.MonthlyMove)

local MonthlyMoveService = {}

local boardLabel = nil -- ジムのかべのボードの文字（WorldBuilder が作ったら attachBoard で渡す）
local current = nil -- 今月の技の id（無ければ nil）

local function boardText(id)
	local c = Config.MONTHLY_MOVE
	if not id then
		return ""
	end
	return string.format("%s　%s", c.board_title, CombatMotionConfig.NAMES[id] or id)
end

local function applyBoard()
	if boardLabel and boardLabel.Parent then
		boardLabel.Text = boardText(current)
		local part = boardLabel.Parent and boardLabel.Parent.Parent
		if part and part:IsA("BasePart") then
			part.Transparency = current and 0 or 1 -- 今月の技が無い月は、ボードごと見せない
		end
	end
end

-- 今月の技を決め直す。変わったら属性とボードを書きかえる。今の id（または nil）を返す
function MonthlyMoveService.refresh(nowUnix)
	local c = Config.MONTHLY_MOVE
	local id = nil
	if c and c.ENABLED == true then
		id = MonthlyMove.moveAt(nowUnix or os.time())
	end
	current = id
	ReplicatedStorage:SetAttribute((c and c.ATTRIBUTE) or "MonthlyMove", id or "")
	applyBoard()
	return id
end

-- 今の値（refresh で決めたもの）。試合の途中は、この値のまま
function MonthlyMoveService.current()
	return current
end

-- ジムのかべのボードの TextLabel を受け取る（WorldBuilder から）
function MonthlyMoveService.attachBoard(label)
	boardLabel = label
	applyBoard()
end

-- 確認用（テスト・Studio）
MonthlyMoveService._boardText = boardText

return MonthlyMoveService
