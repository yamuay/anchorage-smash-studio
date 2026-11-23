-- P0-SAFETY-003: 「スタッフに知らせる」（通報の案内から、決まった選択肢を 1 つ選ぶと、運営の Slack に知らせる）。
-- オーナーの指示（2026-11-23「Slack に通知するようにして」「Slack通知もONにして」）。ON/OFF は Config.REPORT_NOTIFY.ENABLED。
-- 子どもの安全のための決まり:
--   ・自由に書いた文は受け取らない・送らない（名前・学校などの個人情報が入るおそれ）。選べるのは Config の決まった選択肢だけ。
--   ・Slack に送るのは「選んだ種類」と固定の文だけ。プレイヤーの名前・UserId・表示名・サーバーの番号・人数・時刻は送らない
--     （少人数のサーバーで、ほかの記録と照らし合わせて子どもを推測できないように。Slack 側に届いた時刻は残る）。
--   ・Slack の URL はコードに書かない。Roblox の Secrets（Creator Hub）に置き、HttpService:GetSecret で使う（中身は表示されない）。
--     ログには失敗の種類と HTTP の番号だけを出す（エラーの文面は出さない）。
--   ・連打と大量送信を止める: 1 人 60 秒に 1 回・このサーバーで 1 人 3 回まで（UserId で数えるので、入り直しても戻らない）・
--     サーバー全体で 1 時間 20 回まで（送れなかった分は数えない）・同時に送るのは 2 つまで・Slack が 429 を返したら指定の秒数は送らない。
--   ・これは Roblox の Report の代わりではない。相手への対応は Roblox の Report が行う（画面でも案内する）。
-- 使うには（オーナーの操作）: Studio の Experience Settings → Security で「Allow HTTP Requests」を ON、
--   Creator Hub の Secrets に SECRET_NAME の名前で Slack の Incoming Webhook の URL の「/services/」より後ろを登録（ドメイン hooks.slack.com）。
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local C = Config.REPORT_NOTIFY

local ReportNotifyService = {}

-- 許可リスト: [選択肢の id] = 運営向けの文（Slack に出す）
local reasons = {}
for _, reason in ipairs(C.REASONS) do
	reasons[reason.id] = reason.staff
end

-- UserId で数える（入り直しても戻らない）。このサーバーが続くあいだだけ持つ（保存しない・外へ出さない）
local lastSent = {} -- [userId] = os.clock()
local sentCount = {} -- [userId] = このサーバーで送れた数
local serverTimes = {} -- サーバー全体で送れた時刻（os.clock）
local inFlight = 0 -- いま送っている数
local pausedUntil = 0 -- Slack に「待って」と言われたら、この時刻まで送らない
local lastWarn = -math.huge

local function notice(player, text)
	if player.Parent == Players then -- 送っているあいだに出ていった人には何もしない
		Remotes.Ui:FireClient(player, "notice", text)
	end
end

-- ログ（秘密やエラーの文面は出さない。5 分に 1 回まで）
local function logFailure(kind, status)
	local now = os.clock()
	if now - lastWarn < 300 then
		return
	end
	lastWarn = now
	warn(string.format("[ReportNotifyService] Slack に送れません: %s（HTTP %s）。HTTP の許可・Secret の登録・Slack の Webhook を確認", kind, tostring(status or "-")))
end

-- Slack に出す文（運営向け）。選んだ種類と固定の文だけ
local function buildText(reasonId)
	return string.format(
		"%s 【SMASH STUDIO】ゲームの中で「スタッフに知らせる」が押されました\n種類: %s\n※ だれが押したか・どのサーバーかは送っていません。相手への対応は Roblox の Report とモデレーションで行います。",
		C.MENTION,
		reasons[reasonId]
	)
end

local function retryAfterSeconds(result)
	local headers = typeof(result.Headers) == "table" and result.Headers or {}
	local value = tonumber(headers["retry-after"] or headers["Retry-After"])
	return math.clamp(value or C.PAUSE_ON_429, 1, 600)
end

-- 送る（待つ）。戻り値: "sent" | "failed"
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
	if not ok then
		logFailure("呼び出しの失敗", nil) -- エラーの文面（result）は出さない
		return "failed"
	end
	if typeof(result) ~= "table" then
		logFailure("応答なし", nil)
		return "failed"
	end
	if result.StatusCode == 429 then
		-- 同時に送った別の応答の待ち時間より短くしない（長いほうを守る）
		pausedUntil = math.max(pausedUntil, os.clock() + retryAfterSeconds(result))
		logFailure("送りすぎ", 429)
		return "failed"
	end
	if result.Success then
		return "sent"
	end
	-- Slack のエラーは短い英字の符号（例: no_service・invalid_token）。その形のときだけログに添える（秘密は含まれない）
	local body = typeof(result.Body) == "string" and result.Body or ""
	local code = (#body <= 40 and string.match(body, "^[%a_]+$")) and body or "?"
	logFailure("Slack の応答 " .. code, result.StatusCode)
	return "failed"
end

local function onReport(player, reasonId)
	if not C.ENABLED then
		return
	end
	if typeof(reasonId) ~= "string" or reasons[reasonId] == nil then
		return -- 決まった選択肢だけ。それ以外（自由な文など）は捨てる
	end
	local userId = player.UserId
	local now = os.clock()
	if (sentCount[userId] or 0) >= C.PLAYER_MAX then
		notice(player, C.text_limit) -- このサーバーでは、もう送れない（待っても戻らない）
		return
	end
	if lastSent[userId] and now - lastSent[userId] < C.PLAYER_INTERVAL then
		notice(player, C.text_wait)
		return
	end
	for i = #serverTimes, 1, -1 do
		if now - serverTimes[i] > 3600 then
			table.remove(serverTimes, i)
		end
	end
	-- 送っている途中の分も 1 時間の枠に入れる（同時に通って上限を超えないように）
	if #serverTimes + inFlight >= C.SERVER_MAX_PER_HOUR or now < pausedUntil or inFlight >= C.MAX_IN_FLIGHT then
		notice(player, C.text_failed) -- 今は送れない（Roblox の Report へ案内する）
		return
	end
	lastSent[userId] = now -- 送れても送れなくても、次に押せるのは C.PLAYER_INTERVAL 秒後（失敗のくり返しで連打できないように）
	inFlight += 1
	notice(player, C.text_sending)
	local outcome = send(reasonId)
	inFlight -= 1
	if outcome == "sent" then
		sentCount[userId] = (sentCount[userId] or 0) + 1
		table.insert(serverTimes, os.clock())
		notice(player, C.text_sent)
	else
		-- 送れなかった分は回数に数えない（C.PLAYER_INTERVAL 秒たてば、また押せる）
		notice(player, C.text_failed)
	end
end

function ReportNotifyService.init()
	Remotes.ReportNotify.OnServerEvent:Connect(onReport)
	-- 退出しても UserId の記録は消さない（入り直しで制限が戻らないように）。サーバーが閉じると消える
end

-- 確認用（Studio の確認・テスト）
ReportNotifyService._buildText = buildText
ReportNotifyService._onReport = onReport

return ReportNotifyService
