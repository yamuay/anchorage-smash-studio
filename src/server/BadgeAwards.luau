-- BADGE-001: Roblox 公式のバッジ（FR-3.1）。勝ち負けに関係しない「できた」の記念だけ。
-- わたすかどうかはサーバーが決める（クライアントからの通信は無い）。課金・期限・連続日数・ランキングは無い。
-- バッジの番号は Config.BADGES.IDS。0 のものは何もしない（Creator Hub でバッジを作る前でも、こわれずに動く）。
-- 持っているかどうかは Roblox が覚える（このゲームの保存データには足さない）。
local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local B = Config.BADGES

local BadgeAwards = {}

local tried = {} -- [player][key] = true（この回の遊びで、もう確かめた）か、やり直してよい時刻。同じバッジを何度も Roblox に聞かない
local RETRY_AFTER = 30 -- 秒。BadgeService が失敗したときに、次に試すまで待つ時間

-- key: Config.BADGES.IDS の名前。本物のプレイヤーにだけ。失敗しても遊びには関係ない（次の回にまた確かめる）
function BadgeAwards.award(player, key)
	if not B.ENABLED or typeof(player) ~= "Instance" or not player:IsA("Player") then
		return
	end
	local id = B.IDS[key]
	if typeof(id) ~= "number" or id <= 0 then
		return
	end
	local mine = tried[player]
	if not mine then
		mine = {}
		tried[player] = mine
	end
	-- mine[key]: true = 確かめ中か確かめ終わり / 数 = 失敗したので、この時刻（os.clock）まではやり直さない
	local state = mine[key]
	if state == true or (typeof(state) == "number" and os.clock() < state) then
		return
	end
	mine[key] = true
	task.spawn(function()
		local okHas, has = pcall(function()
			return BadgeService:UserHasBadgeAsync(player.UserId, id)
		end)
		if not okHas then
			mine[key] = os.clock() + RETRY_AFTER -- 聞けなかったときは、少し待ってから次の機会にもう一度
			return
		end
		if has or player.Parent ~= Players then
			return
		end
		local okAward, awarded = pcall(function()
			return BadgeService:AwardBadge(player.UserId, id) -- もらえたお知らせは Roblox の画面が出す
		end)
		if not okAward or awarded ~= true then
			mine[key] = os.clock() + RETRY_AFTER -- 例外でも false でも、わたせなかったら、あとでもう一度
		end
	end)
end

function BadgeAwards.init()
	Players.PlayerRemoving:Connect(function(player)
		tried[player] = nil
	end)
end

return BadgeAwards
