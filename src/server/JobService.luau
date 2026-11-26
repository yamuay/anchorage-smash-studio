-- P2-JOB-001: ジョブチェンジ（docs/phase2/JOB_CHANGE_DESIGN.md）。クライアントから来るのは「このジョブにしたい」という意図（id）だけ。
-- 受け付けるのは JobBook にある id だけ・モンコンを外しているときだけ（ジムのモンコン・街のモンコンのどちらも）・SET_INTERVAL 秒に 1 回。
-- 4 ジョブとも最初から無料でえらべる（解禁・課金なし。FR-2C.6）。えらんだジョブは PlayerData が保存する（版 5 の job）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local JobBook = require(Shared.JobBook)

local PlayerData = require(script.Parent.PlayerData)
local SmashMatchService = require(script.Parent.SmashMatchService) -- 試合に出ている人か（JobService を読まない＝循環しない）

local J = Config.SMASH.JOB

local JobService = {}

local lastSet = {} -- [player] = os.clock()

local function notice(player, text)
	Remotes.Ui:FireClient(player, "notice", text)
end

-- いまジョブを変えてよいか（モンコンを着けている間・試合や結果の画面に出ているあいだは変えない）
local function canChange(player)
	if player:GetAttribute("FightReady") == true or player:GetAttribute("StreetReady") == true then
		return false
	end
	return not SmashMatchService.blocksJobChange(player)
end

function JobService.init()
	if not J.ENABLED then
		return
	end
	Remotes.SetJob.OnServerEvent:Connect(function(player, jobId)
		local job = JobBook.get(jobId) -- 文字の id で、表にあるものだけ
		if not job then
			return
		end
		local now = os.clock()
		if lastSet[player] and now - lastSet[player] < J.SET_INTERVAL then
			return
		end
		lastSet[player] = now
		if not canChange(player) then
			notice(player, J.TEXT.need_off)
			PlayerData.sync(player) -- 画面を正しい状態（今のジョブ）に戻す
			return
		end
		if PlayerData.setJob(player, job.id) then
			notice(player, string.format(J.TEXT.changed, job.name))
		end
		PlayerData.sync(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastSet[player] = nil
	end)
end

return JobService
