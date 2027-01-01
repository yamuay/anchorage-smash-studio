-- サーバーの起動。ここでは配線だけをする。ゲームの真実は各サービスにある。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local Server = script.Parent
local SafetyService = require(Server.SafetyService)
local PlayerData = require(Server.PlayerData)
local GearService = require(Server.GearService)
local WorldBuilder = require(Server.WorldBuilder)
local FightReadyService = require(Server.FightReadyService)
local SmashCombatService = require(Server.SmashCombatService)
local SmashMatchService = require(Server.SmashMatchService)
local ShowMoveService = require(Server.ShowMoveService)
local StreetFightService = require(Server.StreetFightService)
local TownSparService = require(Server.TownSparService) -- TOWN-SPAR-001
local ReportNotifyService = require(Server.ReportNotifyService)
local BadgeAwards = require(Server.BadgeAwards) -- BADGE-001
local MonthlyMoveService = require(Server.MonthlyMoveService) -- P2-MONTHLY-001
local DistrictCallService = require(Server.DistrictCallService) -- TOWN-004
local WorldClockService = require(Server.WorldClockService) -- TOWN-006
local JobService = require(Server.JobService) -- P2-JOB-001
local AnchorPService = require(Server.AnchorPService) -- ANCHOR-P-001

SafetyService.apply()
MonthlyMoveService.refresh() -- P2-MONTHLY-001。今月の技（サーバーの時計・日本の時間）。ボードは WorldBuilder が作ったときに書く
PlayerData.init()
require(Server.PlayLogService).init() -- PLAY-LOG-001。早めに始める（入った時刻がずれないように）。だれが・いつ遊んだか（時刻・UserId・名前だけ）をオーナーのシートへ（Config.PLAY_LOG.ENABLED・Studio では送らない）
require(Server.PlayTrackService).init() -- PLAY-TRACK-001。早めに始める。どんな行動の人が長く遊ぶか（中身に名前・ID なし・Roblox の解析だけ・Config.PLAY_TRACK.ENABLED・Studio では送らない）
GearService.init()
AnchorPService.init() -- ANCHOR-P-001。アンカレP（来た日スタンプ・交換の受け付け。Config.ANCHOR_P.ENABLED = false なら何もしない）

-- クライアントから届くものは名前と文字列だけ。許可リストにないものは捨てる
local ACTIONS = {
	sync = true,
}

local lastCall = {} -- [player][key] = os.clock()
local function allow(player, key, minInterval)
	local t = lastCall[player]
	if not t then
		t = {}
		lastCall[player] = t
	end
	local now = os.clock()
	if t[key] and now - t[key] < minInterval then
		return false
	end
	t[key] = now
	return true
end

local function handleAction(player, action)
	if action == "sync" then
		PlayerData.sync(player)
	end
end

WorldBuilder.build()
WorldClockService.init() -- TOWN-006。福岡の今（日本の時間）に合わせて、空と光・ジムの照明・街の窓の灯りを切りかえる（見た目だけ）
BadgeAwards.init() -- BADGE-001。記念のバッジ（Config.BADGES.IDS が 0 のあいだは何もしない）
FightReadyService.init() -- P1-SMASH-001。遊ぶ場所のジムが無ければ何もしない
SmashCombatService.init() -- P1-SMASH-002。FightReady 同士のヒット・ふっとび・リングアウト・ストック
ReportNotifyService.init() -- P0-SAFETY-003。「スタッフに知らせる」（Config.REPORT_NOTIFY.ENABLED）
ShowMoveService.init() -- P1-MOTION-003。見せる技（試合の外・見た目だけ）
SmashMatchService.init() -- P1-SMASH-003/004。FightReady 2 人（1 人ならコーチ）で 180 秒・FFA・観戦席・順位
require(Server.StoryService).init() -- NAV-STORY-001。入ってからの 15 分あまりを、決まった順のミッションで案内する（数えるだけ・画面は NavGuide）。PlayTrackService のあと・OnboardService より前（Codex A2 P2: 「はじめての人」の知らせを先に受けられるように）
require(Server.OnboardService).init() -- ONBOARD-30S-001。はじめて来た人（introSeen が false）は、出現して 2 秒でコーチとの練習へ（Config.ONBOARD）
StreetFightService.init() -- TOWN-002。街ではリングなしで戦える（3 回ふっとばされたらモンコンが外れる）
TownSparService.init() -- TOWN-SPAR-001。街でコーチをよんでスパー（その子とコーチの 2 人だけ）
require(Server.TownGodsService).init() -- TOWN-GODS-001。街を歩く神さま（たたくと、その子と勝負・保存なし）
require(Server.TownRobotService).init() -- TOWN-ROBOT-001。モールの広場のロボ「ナカマル」（1 発当てると動きだして勝負・保存なし）
require(Server.RankService).init() -- RETAIN-RANK-001。ドカーン・ランクとミッション（Config.RANK.ENABLED。サーバーの出来事だけでパワーがたまる）
require(Server.StoreLift).init() -- STORE-GYMS-001。屋上の長浜のジムと下の道を行き来するエレベーター（地図どおりの街だけ）
require(Server.TownSmashService).init() -- TOWN-015。街のモンコンで、乗り物（1 発）と建物（10 発）を吹っ飛ばせる。5 分でもどる
require(Server.TownGiantService).init() -- TOWN-GIANT-001。実寸の街を歩き回る「大はにわ」（街のモンコンの 13 倍の子と戦う・ウェーブ・保存なし）。TownSmashService のあと
require(Server.TownMinisService).init() -- GODS-CROWD-001。街の小さい神さま 500 体（技を当てると仲間になって、いっしょに戦う・Config.GODS_CROWD・保存なし）。TownGiantService のあと
require(Server.GuideRingService).init() -- NEXT-RING-001。街で 13 倍の間は、いつも次にねらうビルに光る輪（Config.NEXT_RING・見た目だけ）。TownSmashService のあと
require(Server.RushService).init() -- SMASH-RUSH-001。街で 13 倍の子のドカーン・ラッシュ（Config.SMASH_RUSH・点はサーバーの出来事だけ・保存なし）。TownSmashService・TownGiantService のあと
DistrictCallService.init() -- TOWN-004。街の地区の中で「その地区の技」を出すと、かけ声と光
JobService.init() -- P2-JOB-001。ジョブチェンジ（モンコンを外しているときだけ・JobBook の id だけ）
local MongkolService = require(script.Parent.MongkolService)
MongkolService.init({ -- P2-MONGKOL-001/002。準備 OK・試合中・街のモンコンのあいだ、頭にモンコン（着けるたびに色が変わる）・うでにパープラチアット（見た目だけ）
	isInMatch = SmashMatchService.isInMatch,
	coachCharacter = SmashMatchService.coachCharacter,
})
require(script.Parent.LoreService).init({ -- P2-LORE-001。コーチのひとこと（戦いの外の場面だけ・id だけ送る）
	isFighting = function(player)
		return SmashMatchService.isInMatch(player) or player:GetAttribute("StreetReady") == true
	end,
})

require(script.Parent.LandmarkGuideService).init({ -- TOWN-010。ランドマークに近づくと、コーチがその歴史と「なるほど」の話（id だけ送る・1 回の遊びで 1 回）
	isFighting = function(player)
		return SmashMatchService.isInMatch(player) or player:GetAttribute("StreetReady") == true
	end,
})

Remotes.RequestAction.OnServerEvent:Connect(function(player, action)
	if typeof(action) ~= "string" or not ACTIONS[action] then
		return
	end
	if not allow(player, "action_" .. action, 0.3) then
		return
	end
	handleAction(player, action)
end)

Remotes.SetLoadout.OnServerEvent:Connect(function(player, categoryId, colorId)
	if typeof(categoryId) ~= "string" or typeof(colorId) ~= "string" then
		return
	end
	if not allow(player, "loadout", 0.15) then
		return
	end
	if PlayerData.setPick(player, categoryId, colorId) then
		GearService.apply(player)
		if string.sub(categoryId, 1, 7) == "praJiad" then
			MongkolService.previewArms(player) -- GEAR-REAL-001: えらんだうでの輪を少し見せる
		end
		PlayerData.sync(player)
	else
		PlayerData.sync(player) -- 受け付けなかったときは、画面を正しい状態に戻す
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastCall[player] = nil
end)

print("[SmashStudio] サーバー起動")
