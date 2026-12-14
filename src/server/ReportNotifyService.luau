-- P0-SAFETY-003: 「スタッフに知らせる」（通報の案内から、決まった選択肢を 1 つ選ぶと、運営の Slack に知らせる）。
-- オーナーの指示（2026-11-23「Slack に通知するようにして」「Slack通知もONにして」）。ON/OFF は Config.REPORT_NOTIFY.ENABLED。
-- REPORT-WHO-001（オーナー 2026-12-14「誰が送ったか分からないので対応することができません。改善して」）:
--   知らせ 1 つごとに「受付番号」を付ける。だれが押したか（UserId・ユーザー名・表示名）と、そのときサーバーにいた人は
--   Roblox の中の DataStore（Config.REPORT_NOTIFY.RECORD_STORE）にだけ残し、Slack には番号・時刻・おおまかな場所だけを出す。
--   スタッフは Creator Hub →（体験）→ データストア → RECORD_STORE で、番号をキーにして中身を見る。
--   理由: Roblox「ユーザーのプライバシーと外部の連携」（2026-06-02）で、ユーザー ID・ユーザー名・表示名を
--   チャットアプリ（Slack など）へ送ることは禁止。Roblox の中の記録（開発の道具・基盤）は許されている。
--   記録は RECORD_DAYS 日で消す（サーバーが起きたときに、古い日の番号を少しずつ消す）。だれの記録かを SetAsync の
--   userIds に付けるので、Roblox からの消去の依頼にも対応できる。記録はほかのサービスへ出さない・ジムの会員の記録と照らし合わせない。
-- 子どもの安全のための決まり:
--   ・自由に書いた文は受け取らない・送らない（名前・学校などの個人情報が入るおそれ）。選べるのは Config の決まった選択肢だけ。
--   ・Slack に送るのは「受付番号」「選んだ種類」「時刻（日本時間）」「おおまかな場所（試合中・街の地区・それ以外）」と固定の文だけ。
--     プレイヤーの名前・UserId・表示名・サーバーの番号は Slack に送らない。
--   ・Slack の URL はコードに書かない。Roblox の Secrets（Creator Hub）に置き、HttpService:GetSecret で使う（中身は表示されない）。
--     ログには失敗の種類と HTTP の番号だけを出す（エラーの文面は出さない）。
--   ・連打と大量送信を止める: 1 人 60 秒に 1 回・このサーバーで 1 人 3 回まで（UserId で数えるので、入り直しても戻らない）・
--     サーバー全体で 1 時間 20 回まで（送れなかった分は数えない）・同時に送るのは 2 つまで・Slack が 429 を返したら指定の秒数は送らない。
--   ・これは Roblox の Report の代わりではない。相手への対応は Roblox の Report が行う（画面でも案内する）。
-- 使うには（オーナーの操作）: Studio の Experience Settings → Security で「Allow HTTP Requests」を ON、
--   Creator Hub の Secrets に SECRET_NAME の名前で Slack の Incoming Webhook の URL の「/services/」より後ろを登録（ドメイン hooks.slack.com）。
--   記録には「Enable Studio Access to API Services」は要らない（本番のサーバーが書く）。
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local TownDistricts = require(script.Parent.TownDistricts)
local SmashMatchService = require(script.Parent.SmashMatchService)

local C = Config.REPORT_NOTIFY

local ReportNotifyService = {}

-- 運営の Slack 向けの文（遊ぶ人には見えない）
local STAFF = {
	place_match = "試合中（ジムのリング）",
	place_town = "街（%s）",
	place_other = "ジム・広場など",
	how_to = "※ だれが押したか（ユーザー名・UserId・表示名）と、同じサーバーにいた人は、Creator Hub → データストア → %s で、キー %s を見てください（%d 日で消えます）。名前・ID は Slack には送りません。ジムの会員の記録と照らし合わせたり、ほかへ出したりしないでください。相手への対応は Roblox の Report・ゲームへの入室禁止で行います。",
	not_saved = "※ だれが押したかの記録を保存できませんでした（Roblox の DataStore の失敗）。相手への対応は Roblox の Report とモデレーションで行います。",
}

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

-- 受付番号に使う字（読みまちがえやすい 0/O・1/I/L・2/Z・5/S・8/B などは使わない）
local CODE_CHARS = "ACDEFHJKMNPRTWXY34679"
local rng = Random.new()

-- 日本時間の os.date の表（サーバーの時計は UTC）
local function jst(t)
	return os.date("!*t", t + 9 * 3600)
end

-- 受付番号。key = DataStore のキー（「20261214-K7MX」）・code = 子どもの画面に出す短い番号（「K7MX」）
local function newNumber(t)
	local d = jst(t)
	local chars = {}
	for i = 1, 4 do
		local k = rng:NextInteger(1, #CODE_CHARS)
		chars[i] = string.sub(CODE_CHARS, k, k)
	end
	local code = table.concat(chars)
	return string.format("%04d%02d%02d-%s", d.year, d.month, d.day, code), code
end

local function jstText(t)
	local d = jst(t)
	return string.format("%04d/%02d/%02d %02d:%02d:%02d", d.year, d.month, d.day, d.hour, d.min, d.sec)
end

-- おおまかな場所（サーバーがキャラの位置から決める。クライアントからは受け取らない）。細かい場所・座標は出さない
local function placeOf(player)
	local okMatch, inMatch = pcall(SmashMatchService.isInMatch, player)
	if okMatch and inMatch then
		return STAFF.place_match
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		local ok, district = pcall(TownDistricts.at, hrp.Position)
		if ok and district then
			return string.format(STAFF.place_town, district.name)
		end
	end
	return STAFF.place_other
end

local function who(p)
	return { userId = p.UserId, name = p.Name, displayName = p.DisplayName }
end

-- Roblox の中の記録（DataStore）。名前・ID はここにだけ残す（Slack へは出さない）。
-- 番号は UpdateAsync で「まだ無いときだけ」書く（同じ日に同じ 4 字が出ても、前の記録を上書きしない。Codex PR #358）。
-- 戻り値: key, code, 書けたら true（書けなかったときも番号は返す）
local store
local function record(t, player, reasonId, place)
	local others, userIds = {}, { player.UserId }
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and #others < C.RECORD_MAX_OTHERS then
			table.insert(others, who(p))
			table.insert(userIds, p.UserId)
		end
	end
	local key, code
	for _ = 1, C.RECORD_TRIES do
		key, code = newNumber(t)
		local value = {
			v = 1,
			number = key,
			at = jstText(t) .. " JST",
			unix = t,
			reason = reasons[reasonId],
			place = place,
			reporter = who(player),
			others = others, -- 押したときに同じサーバーにいた人（相手をさがす手がかり。対応は Roblox の Report・入室禁止で）
			placeVersion = game.PlaceVersion,
			server = game.JobId,
		}
		local taken = false
		local ok = pcall(function()
			store = store or DataStoreService:GetDataStore(C.RECORD_STORE)
			store:UpdateAsync(key, function(old)
				if old ~= nil then
					taken = true
					return nil -- もう使われている番号。書かずに、別の番号でやり直す
				end
				taken = false
				return value, userIds -- userIds: Roblox からの消去の依頼に合わせて消せるように
			end)
		end)
		if not ok then
			logFailure("記録の保存の失敗", nil) -- エラーの文面は出さない
			return key, code, false
		end
		if not taken then
			return key, code, true
		end
	end
	return key, code, false
end

-- Slack に出す文（運営向け）。受付番号・種類・時刻・おおまかな場所と固定の文だけ（名前・ID は出さない）
local function buildText(reasonId, key, t, place, saved)
	return string.format(
		"%s 【SMASH STUDIO】ゲームの中で「スタッフに知らせる」が押されました\n受付番号: %s\n種類: %s\n時刻: %s（日本時間）\n場所: %s\n%s",
		C.MENTION,
		key,
		reasons[reasonId],
		jstText(t),
		place,
		saved and string.format(STAFF.how_to, C.RECORD_STORE, key, C.RECORD_DAYS) or STAFF.not_saved
	)
end

local function retryAfterSeconds(result)
	local headers = typeof(result.Headers) == "table" and result.Headers or {}
	local value = tonumber(headers["retry-after"] or headers["Retry-After"])
	return math.clamp(value or C.PAUSE_ON_429, 1, 600)
end

-- 送る（待つ）。戻り値: "sent" | "failed"
local function send(text)
	local ok, result = pcall(function()
		local url = HttpService:GetSecret(C.SECRET_NAME):AddPrefix(C.URL_PREFIX)
		return HttpService:RequestAsync({
			Url = url,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode({ text = text }),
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
	local t = os.time()
	local place = placeOf(player)
	local key, code, saved = record(t, player, reasonId, place)
	local outcome = send(buildText(reasonId, key, t, place, saved))
	inFlight -= 1
	if outcome == "sent" then
		sentCount[userId] = (sentCount[userId] or 0) + 1
		table.insert(serverTimes, os.clock())
		notice(player, string.format(C.text_sent, code))
	else
		-- 送れなかった分は回数に数えない（C.PLAYER_INTERVAL 秒たてば、また押せる）
		notice(player, C.text_failed)
	end
end

-- RECORD_DAYS 日より古い記録を消す。キーの頭が日付（YYYYMMDD-）なので、キーの一覧は古い日から順にならぶ。
-- 頭から見ていき、消す日より新しいキーが出たら止める（しばらくサーバーが無かった日の分も、何ページあっても消す。Codex PR #358）。
-- DataStore の上限を使いすぎないように、起きてから少し待ち、1 回ずつ間をあける。Studio では消さない（本番の記録を守る）
local function cleanupOld()
	task.wait(C.CLEANUP_START_DELAY)
	local d = jst(os.time() - C.RECORD_DAYS * 86400)
	local cutoff = string.format("%04d%02d%02d-", d.year, d.month, d.day) -- これより前（小さい）キーを消す
	pcall(function()
		store = store or DataStoreService:GetDataStore(C.RECORD_STORE)
		local pages = store:ListKeysAsync("", C.CLEANUP_PAGE, "", true) -- true: 消したキーは一覧に出さない（毎回同じキーから見直さない。Codex PR #358）
		while true do
			for _, item in ipairs(pages:GetCurrentPage()) do
				if item.KeyName >= cutoff then
					return -- ここから先は新しい記録
				end
				store:RemoveAsync(item.KeyName)
				task.wait(C.CLEANUP_GAP)
			end
			if pages.IsFinished then
				return
			end
			task.wait(C.CLEANUP_GAP)
			pages:AdvanceToNextPageAsync()
		end
	end)
end

function ReportNotifyService.init()
	Remotes.ReportNotify.OnServerEvent:Connect(onReport)
	if C.ENABLED and not game:GetService("RunService"):IsStudio() then
		task.spawn(cleanupOld)
	end
	-- 退出しても UserId の記録は消さない（入り直しで制限が戻らないように）。サーバーが閉じると消える
end

-- 確認用（Studio の確認・テスト）
ReportNotifyService._buildText = buildText
ReportNotifyService._onReport = onReport
ReportNotifyService._newNumber = newNumber
ReportNotifyService._placeOf = placeOf

return ReportNotifyService
