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
-- REPORT-CARE-001（オーナー 2027-01-02「1と2を作る」）:
--   (1) 種類を選んだあとに「何のことか」（ほかのプレイヤー・神さまなど・画面・まちがえた）を 1 つだけたずねる（Config.REPORT_NOTIFY.ASK）。
--       待つのはサーバー。答えが来ない・とじた・ぬけた・サーバーが閉じる時は「答えなし」で送る（通報を落とさない）。「まちがえた」だけは送らない。
--       記録は押した時に「答えなし」で書き、答えが来たら「相手」を書き足す（待つ間にサーバーが落ちても残る）。「まちがえた」の記録は消す。
--       Slack に「相手」と「ほかの人がいたか」を足す（いた・いないだけ。人数・だれかは送らない）。
--   (2) 「こわい」「しつこくねらわれた」を選んだ子を、答えを待たずにその場で守る（PROTECT）: モンコンを外し、しばらく当たらない。
--       場所・同じサーバーにいた人は、守る前（押した時）のようすを記録する。
-- 子どもの安全のための決まり:
--   ・自由に書いた文は受け取らない・送らない（名前・学校などの個人情報が入るおそれ）。選べるのは Config の決まった選択肢だけ。
--   ・Slack に送るのは「受付番号」「選んだ種類」「選んだ相手」「ほかの人がいたか」「時刻（日本時間）」
--     「おおまかな場所（試合中・街の地区・それ以外）」と固定の文だけ。
--     プレイヤーの名前・UserId・表示名・サーバーの番号は Slack に送らない。
--   ・Slack の URL はコードに書かない。Roblox の Secrets（Creator Hub）に置き、HttpService:GetSecret で使う（中身は表示されない）。
--     ログには失敗の種類と HTTP の番号だけを出す（エラーの文面は出さない）。
--   ・連打と大量送信を止める: 1 人 60 秒に 1 回・このサーバーで 1 人 3 回まで（UserId で数えるので、入り直しても戻らない）・
--     サーバー全体で 1 時間 20 回まで（送れなかった分は数えない・答えを待っている分は数える）・同時に送るのは 2 つまで・
--     Slack が 429 を返したら指定の秒数は送らない。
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
local FightReadyService = require(script.Parent.FightReadyService) -- REPORT-CARE-001
local StreetFightService = require(script.Parent.StreetFightService) -- REPORT-CARE-001

local C = Config.REPORT_NOTIFY
local ASK = C.ASK

local ReportNotifyService = {}

-- 運営の Slack 向けの文（遊ぶ人には見えない）
local STAFF = {
	place_match = "試合中（ジムのリング）",
	place_town = "街（%s）",
	place_other = "ジム・広場など",
	target_none = "答えなし",
	others_yes = "いた",
	others_no = "いない",
	how_to = "※ だれが押したか（ユーザー名・UserId・表示名）と、同じサーバーにいた人は、Creator Hub → データストア → %s で、キー %s を見てください（%d 日で消えます）。名前・ID は Slack には送りません。ジムの会員の記録と照らし合わせたり、ほかへ出したりしないでください。相手への対応は Roblox の Report・ゲームへの入室禁止で行います。",
	not_saved = "※ だれが押したかの記録を保存できませんでした（Roblox の DataStore の失敗）。相手への対応は Roblox の Report とモデレーションで行います。",
}

-- 許可リスト: [選択肢の id] = 運営向けの文（Slack に出す）
local reasons = {}
for _, reason in ipairs(C.REASONS) do
	reasons[reason.id] = reason.staff
end

-- REPORT-CARE-001: [相手の id] = 運営向けの文。「まちがえた」は入れない（送らない）
local targets = {}
for _, target in ipairs(ASK.TARGETS) do
	if target.id ~= ASK.CANCEL then
		targets[target.id] = target.staff
	end
end

-- UserId で数える（入り直しても戻らない）。このサーバーが続くあいだだけ持つ（保存しない・外へ出さない）
local lastSent = {} -- [userId] = os.clock()
local lastPress = {} -- REPORT-CARE-001: [userId] = os.clock()（守りだけの連打も止める）
local sentCount = {} -- [userId] = このサーバーで送れた数
local serverTimes = {} -- サーバー全体で送れた時刻（os.clock）
local inFlight = 0 -- いま送っている数
local open = 0 -- REPORT-CARE-001: 受けつけて、まだ終わっていない数（答えを待つ・順番を待つ・送っている）
local closing = false -- REPORT-CARE-001: サーバーが閉じはじめた（もう答えを待たない）
local closeAt = math.huge -- REPORT-CARE-001: 閉じる時に、Slack をあきらめる時刻（os.clock）
local waiting = {} -- REPORT-CARE-001: [player] = 答えを待っている知らせ（1 人 1 つ）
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

-- REPORT-CARE-001: 押した時のようす（時刻・場所・だれが・同じサーバーにいた人）。答えを待つ間に動いても・ぬけても、押した時のまま記録する
local function snapshot(player, reasonId)
	local others, userIds = {}, { player.UserId }
	local alone = true
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			alone = false
			if #others < C.RECORD_MAX_OTHERS then
				table.insert(others, who(p))
				table.insert(userIds, p.UserId)
			end
		end
	end
	return {
		player = player,
		userId = player.UserId,
		reasonId = reasonId,
		targetId = nil, -- 「何のことか」の答え（nil = 答えなし）
		t = os.time(),
		place = placeOf(player),
		reporter = who(player),
		others = others,
		userIds = userIds,
		alone = alone,
		done = false, -- 答えが決まった（2 回送らない）
		kept = false, -- 記録の書きこみが終わった（書けたかは saved）
		saved = false,
		added = false, -- 答えの書き足しが終わった
		key = nil,
		code = nil,
	}
end

local function targetText(report)
	return targets[report.targetId] or STAFF.target_none
end

-- Roblox の中の記録（DataStore）。名前・ID はここにだけ残す（Slack へは出さない）。
-- 番号は UpdateAsync で「まだ無いときだけ」書く（同じ日に同じ 4 字が出ても、前の記録を上書きしない。Codex PR #358）。
-- 戻り値: key, code, 書けたら true（書けなかったときも番号は返す）
local store
local function record(report)
	local t = report.t
	local key, code
	for _ = 1, C.RECORD_TRIES do
		key, code = newNumber(t)
		local value = {
			v = 2, -- REPORT-CARE-001: target・alone を足した
			number = key,
			at = jstText(t) .. " JST",
			unix = t,
			reason = reasons[report.reasonId],
			target = targetText(report), -- REPORT-CARE-001: 何のことか（答えなしもある）
			place = report.place,
			reporter = report.reporter,
			alone = report.alone, -- REPORT-CARE-001: 押した時、このサーバーにほかの人がいなかった
			others = report.others, -- 押したときに同じサーバーにいた人（相手をさがす手がかり。対応は Roblox の Report・入室禁止で）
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
				return value, report.userIds -- userIds: Roblox からの消去の依頼に合わせて消せるように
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

-- REPORT-CARE-001: 押した時に、まず「答えなし」で記録する（答えを待つ間にサーバーが落ちても、だれが・いつ は残る）
local function keep(report)
	local ok, key, code, saved = pcall(record, report)
	if ok then
		report.key, report.code, report.saved = key, code, saved
	else
		logFailure("記録の途中の失敗", nil)
	end
	report.kept = true
end

local function waitKept(report)
	while not report.kept do
		task.wait(0.05)
	end
end

-- REPORT-CARE-001: 答えが来たら、押した時の記録に「相手」を書き足す（同じ番号のまま。ほかの項目は変えない）
local function addTarget(report)
	local ok = pcall(function()
		store:UpdateAsync(report.key, function(old)
			if old == nil then
				return nil
			end
			old.target = targetText(report)
			return old, report.userIds
		end)
	end)
	if not ok then
		logFailure("答えの書き足しの失敗", nil)
	end
	report.added = true
end

-- REPORT-CARE-001: 「まちがえておした」: 押した時の記録を消す
local function forget(report)
	waitKept(report)
	if report.saved then
		local ok = pcall(function()
			store:RemoveAsync(report.key)
		end)
		if not ok then
			logFailure("まちがえた記録を消すのに失敗", nil) -- 残っても、RECORD_DAYS 日で消える
		end
	end
end

-- Slack に出す文（運営向け）。受付番号・種類・時刻・おおまかな場所と固定の文だけ（名前・ID は出さない）
local function buildText(report, key, saved)
	return string.format(
		"%s 【SMASH STUDIO】ゲームの中で「スタッフに知らせる」が押されました\n受付番号: %s\n種類: %s\n相手: %s\nほかの人: %s\n時刻: %s（日本時間）\n場所: %s\n%s",
		C.MENTION,
		key,
		reasons[report.reasonId],
		targetText(report),
		if report.alone then STAFF.others_no else STAFF.others_yes,
		jstText(report.t),
		report.place,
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

-- REPORT-CARE-001: 記録して、Slack に送る（待つ）。押した子がもういなくても送る
-- 空きがない・Slack に「待って」と言われている間は、QUEUE_SECONDS 秒まで待って送る（答えを待つ間にそうなっても、通報を落とさない）
local function post(report): (boolean, string)
	waitKept(report) -- 記録は押した時に始めている（keep）。Slack へ送れない時も、Roblox の中の記録は残る
	local key, code, saved = report.key, report.code, report.saved
	if saved and report.targetId ~= nil then
		task.spawn(addTarget, report) -- Slack を待たせない（送ったあとで、書き終わるのを待つ）
	else
		report.added = true
	end
	local untilAt = os.clock() + C.QUEUE_SECONDS
	local text = buildText(report, key, saved)
	local outcome
	repeat
		if inFlight < C.MAX_IN_FLIGHT and os.clock() >= pausedUntil then
			inFlight += 1
			outcome = send(text)
			inFlight -= 1
			if outcome == "sent" or os.clock() >= pausedUntil then
				break -- 送れた・「待って」ではない失敗（くり返さない）
			end
		end
		task.wait(0.25)
	until os.clock() >= untilAt or os.clock() >= closeAt -- サーバーが閉じる時は、その前にあきらめて番号をログに残す
	if outcome ~= "sent" then
		-- 番号だけを出す（名前・ID は出さない）。Slack に届かなかった記録を、あとで引けるように
		warn("[ReportNotifyService] Slack にとどかなかった知らせ: " .. tostring(key) .. (if saved then "（記録はある）" else "（記録もない）"))
	end
	while not report.added do
		task.wait(0.05) -- サーバーが閉じる時に、書き足しの途中で止まらないように
	end
	return outcome == "sent", code
end

local function deliver(report)
	notice(report.player, C.text_sending)
	local ok, sent, code = pcall(post, report) -- 中で失敗しても、待っている数（open）は必ずもどす
	open -= 1
	if not ok then
		logFailure("送る途中の失敗", nil)
	end
	if ok and sent then
		sentCount[report.userId] = (sentCount[report.userId] or 0) + 1
		table.insert(serverTimes, os.clock())
		notice(report.player, string.format(C.text_sent, code))
	else
		-- 送れなかった分は回数に数えない（C.PLAYER_INTERVAL 秒たてば、また押せる）
		notice(report.player, C.text_failed)
	end
end

-- REPORT-CARE-001: 答えが決まった（targetId = nil は答えなし・ASK.CANCEL は送らない）。1 つの知らせで 1 回だけ働く
local function finish(report, targetId)
	if report.done then
		return
	end
	report.done = true
	if waiting[report.player] == report then
		waiting[report.player] = nil
	end
	if targetId == ASK.CANCEL then
		lastSent[report.userId] = nil -- まちがえただけの子は、すぐ押し直せる（何も送っていない）
		notice(report.player, ASK.text_cancelled)
		forget(report)
		open -= 1
		return
	end
	report.targetId = targetId
	deliver(report)
end

-- REPORT-CARE-001: 「何のことか」の答え。今たずねている知らせの分だけ・決まった id だけ受け取る
local function onAnswer(player, reasonId, targetId)
	local report = waiting[player]
	if report == nil or report.reasonId ~= reasonId or typeof(targetId) ~= "string" then
		return
	end
	if targetId == ASK.SKIP then
		finish(report, nil)
	elseif targetId == ASK.CANCEL or targets[targetId] ~= nil then
		finish(report, targetId)
	end
end

-- REPORT-CARE-001: 「こわい」「しつこくねらわれた」の子を、その場で守る。守ったら true
local function protect(player, reasonId): boolean
	local P = C.PROTECT
	if type(P) ~= "table" or P.ENABLED ~= true or P.REASONS[reasonId] ~= true then
		return false
	end
	local ok = pcall(function() -- 守れなくても、知らせは送る
		FightReadyService.setReady(player, false) -- ジムのモンコン（試合・練習も「やめる」と同じ終わり方）
		StreetFightService.calm(player, P.SECONDS) -- 街のモンコンと、しばらくの守り
	end)
	if not ok then
		logFailure("守りの失敗", nil)
	end
	return ok
end

local function protectedText(): string
	return string.format(C.PROTECT.text, math.ceil(C.PROTECT.SECONDS / 60))
end

local function sayProtected(player)
	-- もう自分で「たたかう！」をおした子には言わない（守りは終わっている）
	if StreetFightService.isProtected(player) and not FightReadyService.isReady(player) then
		notice(player, protectedText())
	end
end

-- 受けつけられないわけ（子どもの画面に出す文）。受けつけてよければ nil
local function refusal(userId, now): string?
	if (sentCount[userId] or 0) >= C.PLAYER_MAX then
		return C.text_limit -- このサーバーでは、もう送れない（待っても戻らない）
	end
	if lastSent[userId] and now - lastSent[userId] < C.PLAYER_INTERVAL then
		return C.text_wait
	end
	for i = #serverTimes, 1, -1 do
		if now - serverTimes[i] > 3600 then
			table.remove(serverTimes, i)
		end
	end
	-- 答えを待っている分・送っている途中の分も 1 時間の枠に入れる（同時に通って上限を超えないように）
	-- Slack が「待って」の間も受けつける（記録は残し、待ってから送る = deliver）
	if #serverTimes + open >= C.SERVER_MAX_PER_HOUR then
		return C.text_failed -- 今は送れない（Roblox の Report へ案内する）
	end
	return nil
end

local function onReport(player, reasonId, targetId)
	if not C.ENABLED then
		return
	end
	if typeof(reasonId) ~= "string" or reasons[reasonId] == nil then
		return -- 決まった選択肢だけ。それ以外（自由な文など）は捨てる
	end
	if targetId ~= nil then
		onAnswer(player, reasonId, targetId)
		return
	end
	if waiting[player] ~= nil then
		return -- もうたずねている（1 人 1 つ）
	end
	local userId = player.UserId
	local now = os.clock()
	if lastPress[userId] and now - lastPress[userId] < 1 then
		return
	end
	lastPress[userId] = now
	local why = refusal(userId, now)
	local report = if why == nil then snapshot(player, reasonId) else nil -- 守る前の場所（守ると試合から出る）
	local safe = protect(player, reasonId) -- 送れない時も守る
	if report == nil then
		notice(player, why)
		if safe then
			task.delay(3, sayProtected, player) -- 送れないわけを読んだあとに
		end
		return
	end
	lastSent[userId] = now -- 送れても送れなくても、次に押せるのは C.PLAYER_INTERVAL 秒後（失敗のくり返しで連打できないように）
	open += 1
	task.spawn(keep, report) -- 答えを待つ前に記録する
	if ASK.ENABLED ~= true or closing then
		if safe then
			task.delay(3, sayProtected, player) -- 「送っているよ」にすぐ上書きされないように
		end
		finish(report, nil)
		return
	end
	waiting[player] = report
	Remotes.Ui:FireClient(player, "reportAsk", {
		reason = reasonId,
		seconds = ASK.SECONDS,
		note = if safe then protectedText() else nil, -- 守ったことは、たずねる板の中に出す（お知らせの帯は板にかくれる）
	})
	-- 画面の板は SECONDS 秒でとじる。ぎりぎりにおした答え（とくに「まちがえた」）が届くまで、少し長く待つ
	task.delay(ASK.SECONDS + 2, finish, report, nil)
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
	-- REPORT-CARE-001: 答える前にぬけた・サーバーが閉じる時も、「答えなし」で送る（通報を落とさない）
	Players.PlayerRemoving:Connect(function(player)
		local report = waiting[player]
		if report then
			finish(report, nil)
		end
	end)
	game:BindToClose(function()
		closing = true
		closeAt = os.clock() + C.CLOSE_SECONDS - 2
		for _, report in pairs(table.clone(waiting)) do
			task.spawn(finish, report, nil)
		end
		local untilAt = os.clock() + C.CLOSE_SECONDS
		while open > 0 and os.clock() < untilAt do
			task.wait(0.1)
		end
	end)
	-- 退出しても UserId の記録は消さない（入り直しで制限が戻らないように）。サーバーが閉じると消える
end

-- 確認用（Studio の確認・テスト）
ReportNotifyService._buildText = buildText
ReportNotifyService._onReport = onReport
ReportNotifyService._newNumber = newNumber
ReportNotifyService._placeOf = placeOf
ReportNotifyService._snapshot = snapshot

return ReportNotifyService
