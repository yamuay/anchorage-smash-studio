-- P1-MOTION-003: 見せる技（試合の外で、技の動きだけを見せる）。当たり判定・ゲージ・ふっとび・サンドバッグには関係しない。
-- クライアントが送るのは技の id だけ。ここで「決まった一覧の技か」「連打していないか」「試合の外か」を確かめてから、
-- 全員に動きを知らせる（BodyMotion.play → Remotes.Motion。戦闘の Remote〔CombatAttack〕とは別の入口）。
-- 全員が最初から全部使える（解禁なし）。自由入力なし。試合中・観戦中・モンコンを着けている間は出せない。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local CombatMotionConfig = require(Shared.CombatMotionConfig)

local FightReadyService = require(script.Parent.FightReadyService)
local SmashMatchService = require(script.Parent.SmashMatchService)
local BodyMotion = require(script.Parent.BodyMotion)

local C = Config.SHOW_MOVES

local ShowMoveService = {}

-- 許可リスト: Config の一覧にあって、動きの名前としても正しいものだけ
local allowed = {}
for _, id in ipairs(C.ORDER) do
	if CombatMotionConfig.CLASS_OF[id] ~= nil then
		allowed[id] = true
	end
end

local lastShown = {} -- [player] = os.clock()

-- 見せてよいか（試合の外・モンコンなし・キャラクターが元気）。だめなら理由の文言（無言で捨てるときは nil）
local function canShow(player)
	if FightReadyService.isReady(player) or SmashMatchService.isInMatch(player) then
		return false, Config.SMASH.TEXT.notice_busy
	end
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false, nil
	end
	return true, nil
end

local function onShowMove(player, gesture)
	if typeof(gesture) ~= "string" or not allowed[gesture] then
		return -- 一覧に無い技は捨てる
	end
	local now = os.clock()
	if lastShown[player] and now - lastShown[player] < C.INTERVAL then
		return -- 連打は捨てる
	end
	lastShown[player] = now
	local ok, reason = canShow(player)
	if not ok then
		if reason then
			Remotes.Ui:FireClient(player, "notice", reason)
		end
		return
	end
	BodyMotion.play(player.Character, gesture) -- 見た目だけ。全員の画面で、この人のキャラクターが動く
end

function ShowMoveService.init()
	Remotes.ShowMove.OnServerEvent:Connect(onShowMove)
	Players.PlayerRemoving:Connect(function(player)
		lastShown[player] = nil
	end)
end

-- 確認用（Studio の確認・テスト）
ShowMoveService._onShowMove = onShowMove
ShowMoveService._allowed = allowed

return ShowMoveService
