-- P0-SAFETY-003: 「スタッフに しらせる」（つうほうの案内から、決まった選択肢を 1 つ選ぶと、運営の Slack に知らせる）。
-- オーナーの指示（2026-11-23「Slack に通知するようにして」）。**既定は OFF**（Config.REPORT_NOTIFY.ENABLED = false）。
-- 子どもの安全のための決まり:
--   ・自由に書いた文は受け取らない・送らない（名前・学校などの個人情報が入るおそれ）。選べるのは Config の決まった選択肢だけ。
--   ・プレイヤーの名前・UserId・表示名は送らない。送るのは「選んだ種類・サーバーの人数・試合の状態・サーバーの番号の先頭・時刻」だけ。
--   ・Slack の URL はコードに書かない。Roblox の Secrets（Creator Hub）に置き、HttpService:GetSecret で使う（中身は表示されない）。
--   ・連打と大量送信を止める（1 人 60 秒に 1 回・1 人 3 回まで・サーバー全体で 1 時間 20 回まで）。
--   ・これは Roblox の Report の代わりではない。相手への対応は Roblox の Report が行う（案内パネルの手順は今までどおり）。
-- 使うには（オーナーの操作）: Studio の Experience Settings → Security で「Allow HTTP Requests」を ON、
--   Creator Hub の Secrets に SECRET_NAME の名前で Slack の Incoming Webhook の URL の「/services/」より後ろを登録（ドメイン hooks.slack.com）、
--   Config.REPORT_NOTIFY.ENABLED を true にする。
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local SmashMatchService = require(script.Parent.SmashMatchService)

local C = Config.REPORT_NOTIFY

local ReportNotifyService = {}

-- 許可リスト: [選択肢の id] = 運営向けの文（Slack に出す）
local reasons = {}
for _, reason in ipairs(C.REASONS) do
	reasons[reason.id] = reason.staff
end

local lastSent = {} -- [player] = os.clock()
local sentCount = {} -- [player] = この回に送った数
local serverTimes = {} -- サーバー全体で送った時刻（os.clock）
local warned = false

local function notice(player, text)
	Remotes.Ui:FireClient(player, "notice", text)
end

-- Slack に出す文（運営向け）。プレイヤーを見分ける情報は入れない
local function buildText(reasonId)
	local phase = SmashMatchService.phase()
	local phaseText = phase == "running" and "試合中" or (phase == "result" and "結果の画面" or "試合なし")
	local server = game.JobId ~= "" and string.sub(game.JobId, 1, 8) or "studio"
	return string.format(
		"%s 【SMASH STUDIO】ゲームの中で「スタッフに しらせる」が押されました\n種類: %s\nサーバーの人数: %d 人 / %s / サーバー %s\n時刻: %s UTC\n※ プレイヤーの名前・ID・自由な文は送っていません。相手への対応は Roblox の Report で行われます。",
		C.MENTION,
		reasons[reasonId],
		#Players:GetPlayers(),
		phaseText,
		server,
		os.date("!%Y-%m-%d %H:%M")
	)
end

-- 送る（待つ）。戻り値: 送れたか
local function send(reasonId)
	local ok, result = pcall(function()
		local url = HttpService:GetSecret(C.SECRET_NAME):AddPrefix(C.URL_PREFIX)
		return HttpService:RequestAsync({
			Url = url,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode({ text = buildText(reasonId) }),
		})
	end)
	if ok and typeof(result) == "table" and result.Success then
		return true
	end
	if not warned then
		warned = true -- 警告は 1 回だけ（Secret の中身は出ない）
		warn("[ReportNotifyService] Slack に送れません（HTTP の許可・Secret の登録を確認）: " .. tostring(ok and result.StatusCode or result))
	end
	return false
end

local function onReport(player, reasonId)
	if not C.ENABLED then
		return
	end
	if typeof(reasonId) ~= "string" or reasons[reasonId] == nil then
		return -- 決まった選択肢だけ。それ以外（自由な文など）は捨てる
	end
	local now = os.clock()
	if (lastSent[player] and now - lastSent[player] < C.PLAYER_INTERVAL) or (sentCount[player] or 0) >= C.PLAYER_MAX then
		notice(player, C.text_wait)
		return
	end
	-- サーバー全体の上限（1 時間）
	for i = #serverTimes, 1, -1 do
		if now - serverTimes[i] > 3600 then
			table.remove(serverTimes, i)
		end
	end
	if #serverTimes >= C.SERVER_MAX_PER_HOUR then
		notice(player, C.text_wait)
		return
	end
	lastSent[player] = now
	sentCount[player] = (sentCount[player] or 0) + 1
	table.insert(serverTimes, now)
	if send(reasonId) then
		notice(player, C.text_sent)
	else
		notice(player, C.text_failed)
	end
end

function ReportNotifyService.init()
	Remotes.ReportNotify.OnServerEvent:Connect(onReport)
	Players.PlayerRemoving:Connect(function(player)
		lastSent[player] = nil
		sentCount[player] = nil
	end)
end

-- 確認用（Studio の確認・テスト）
ReportNotifyService._buildText = buildText
ReportNotifyService._onReport = onReport

return ReportNotifyService
