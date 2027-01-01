-- PLAY-LOG-001: だれが・いつ遊んだかの記録（運営用・オーナーだけが見る Google スプレッドシートへ）。
-- オーナーの指示（2026-12-09「いつ、だれが、まで分解してログを残すことはできないの？」→ 提案に「それでお願いします」）。
-- ON/OFF は Config.PLAY_LOG.ENABLED。
-- 子どもの安全と規約のための決まり:
--   ・送るのは 1 回の遊びごとに「入った時刻・出た時刻（日本時間）・遊んだ時間・Roblox の UserId・ユーザー名（Name）・
--     国・地域（2 文字の符号。LocalizationService:GetCountryRegionForPlayerAsync。PLAY-LOG-002・オーナー 2026-12-12）・
--     アカウント作成からの日数・言語・Premium か・年齢確認を済ませたか（PLAY-LOG-006・オーナー 2026-12-25）・
--     本人確認（電話番号や身分証）を済ませたか・入ってきた道すじ（招待／リンクのデータつき／テレポート／ふつう の 4 つの区分だけ。
--     招待した人の ID・リンクの中身・移ってきたゲームの ID は送らない。PLAY-LOG-007・オーナー 2026-12-25）」だけ。
--     表示名・チャット・プロフィール・フレンド・端末・市や町などの細かい場所・IP・ゲームの中の行動は送らない（ほかのところでも集めない）。
--   ・送り先はオーナーの Google スプレッドシートだけ（Apps Script の Web アプリ）。ほかのサービス・SNS・広告へは送らない。
--     記録をほかの人に見せる道具は作らない（Roblox の「ユーザーのプライバシーと外部の連携」2026-06-02 の決まり）。
--   ・URL はコードに書かない。Roblox の Secrets（Creator Hub）に置き、HttpService:GetSecret で使う（中身は表示されない）。
--     ログには失敗の種類と HTTP の番号だけを出す（エラーの文面・名前・ID は出さない）。
--   ・クライアントからは何も受け取らない（Remote なし）。サーバーが Players の出入りだけを見る。
--   ・まとめて送る（FLUSH 秒ごと・1 回 MAX_BATCH 件まで）。送れなかった分は、間をあけて同じ束をもう一度送る
--     （束の id が同じなので、シート側で 2 回書かない）。たまりすぎたら古いものから捨てる（MAX_QUEUE）。
--   ・Studio では送らない（IN_STUDIO = true のときだけ。テストの行がまざらないように）。
-- 使うには（オーナーの操作）: Allow HTTP Requests は ON（P0-SAFETY-003 で ON 済み）。
--   scripts/playlog/Code.gs をシートの Apps Script に入れて Web アプリにし、
--   Creator Hub の Secrets に SECRET_NAME の名前で「/macros/s/ より後ろ（…/exec?k=合いことば）」を登録（ドメイン script.google.com）。
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local LocalizationService = game:GetService("LocalizationService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local C = Config.PLAY_LOG

local PlayLogService = {}

local joined = {} -- [player] = { t = 入った os.time(), userId, name }
local rows = {} -- まだ束にしていない行
local closeHooks = {} -- PLAY-STEPS-001: サーバーが閉じるとき、最後の送りの前に呼ぶ関数
local stepRows = {} -- PLAY-STEPS-001: まだ束にしていない「行動の記録」の行（名前・ID なし。別のシートに書かれる）
local stepBatches = {} -- PLAY-STEPS-001: 行動の記録の束 { id, rows, kind = "steps", tries }。ほかの束とは別の列・別の待ち時間
local stepStreak = 0
local stepActive = false -- いま行動の記録を送っているか（だれが・いつ の active とは別）
local stepNextTry = 0 -- os.clock()。この時刻までは行動の記録を送らない（失敗のあと）
local stepDeadline = math.huge -- os.clock()。閉じるとき、この時刻をすぎたら行動の記録は送らない
local batches = {} -- 送る束（送れなかった束は先頭に戻す）: { id, rows }
local active = 0 -- いま送っている flush の数（閉じるときは、送っている途中でも残りを送る）
local failStreak = 0
local nextTry = 0 -- os.clock()。この時刻までは送らない（失敗のあと）
local lastWarn = -math.huge

-- 日本時間の「2026-12-09 14:30:05」
local function jst(t)
	local d = os.date("!*t", t + 9 * 3600)
	return string.format("%04d-%02d-%02d %02d:%02d:%02d", d.year, d.month, d.day, d.hour, d.min, d.sec)
end

local function logFailure(kind, status)
	local now = os.clock()
	if now - lastWarn < 300 then
		return
	end
	lastWarn = now
	warn(string.format("[PlayLogService] 記録を送れません: %s（HTTP %s）。HTTP の許可・Secret の登録・Apps Script の公開を確認", kind, tostring(status or "-")))
end

local function queuedCount()
	local n = #rows + #stepRows
	for _, b in ipairs(batches) do
		n += #b.rows
	end
	for _, b in ipairs(stepBatches) do
		n += #b.rows
	end
	return n
end

-- たまりすぎたら古い束・古い行から捨てる（サーバーのメモリを守る）
local function trim()
	while queuedCount() > C.MAX_QUEUE do
		-- 行動の記録から先に捨てる（だれが・いつ の記録を先に守る）: 行動の行 → 行動の束 → ほかの束 → 行
		if #stepRows > 0 then
			table.remove(stepRows, 1)
		elseif #stepBatches > 0 then
			table.remove(stepBatches, 1)
		elseif #batches > 0 then
			table.remove(batches, 1)
		else
			table.remove(rows, 1)
		end
	end
end

local function pack()
	while #rows > 0 do
		local b = { id = HttpService:GenerateGUID(false), rows = {} }
		while #rows > 0 and #b.rows < C.MAX_BATCH do
			table.insert(b.rows, table.remove(rows, 1))
		end
		table.insert(batches, b)
	end
end

-- PLAY-STEPS-001: 行動の記録は別の束（kind = "steps"）・別の列。シート側は kind を見て別のシートに書く。
-- だれが・いつ の pack とは分ける（行動の送りが、だれが・いつ の束のまとめ方を変えないように）
local function packSteps()
	-- PLAY-STEPS-003: 1 行が長くなったので、行動の束は STEPS_BATCH 行まで（受け口の 1 つのプロパティ 約 9KB に入れる）
	local most = if type(C.STEPS_BATCH) == "number" and C.STEPS_BATCH >= 1 then math.min(C.STEPS_BATCH, C.MAX_BATCH) else C.MAX_BATCH
	while #stepRows > 0 do
		local b = { id = HttpService:GenerateGUID(false), rows = {}, kind = "steps", tries = 0 }
		while #stepRows > 0 and #b.rows < most do
			table.insert(b.rows, table.remove(stepRows, 1))
		end
		table.insert(stepBatches, b)
	end
end

-- 直前の失敗の短い符号（例 "not_json:302"・"timeout:-"）。つぎに送る束に diag として足し、
-- Apps Script の実行ログで見られるようにする（PLAY-LOG-005。本番サーバーのログはあとから見られないため）。
-- 符号は決まった英字と HTTP の番号だけ（エラーの文面・URL・名前・ID は入れない）。
local lastFail = nil

local function setFail(kind, status)
	lastFail = kind .. ":" .. (status and tostring(status) or "-")
end

-- pcall のエラーの文面を、決まった符号だけにする（文面そのものは URL が入るおそれがあるので使わない）
local function callKind(err)
	local e = string.lower(tostring(err))
	if string.find(e, "timedout", 1, true) or string.find(e, "timed out", 1, true) or string.find(e, "timeout", 1, true) then
		return "timeout"
	elseif string.find(e, "connectfail", 1, true) or string.find(e, "connect", 1, true) then
		return "connect"
	elseif string.find(e, "number of requests", 1, true) or string.find(e, "toomanyrequests", 1, true) then
		return "limit"
	elseif string.find(e, "secret", 1, true) then
		return "secret"
	elseif string.find(e, "redirect", 1, true) then
		return "redirect"
	elseif string.find(e, "not enabled", 1, true) then
		return "http_off"
	end
	return "call"
end

-- 応答の見出しから転送先（Location）を取り出す。Apps Script の答えの置き場所（script.googleusercontent.com）だけ
local ECHO_PREFIX = "https://script.googleusercontent.com/"
local function echoLocation(result)
	local headers = typeof(result.Headers) == "table" and result.Headers or {}
	for k, v in pairs(headers) do
		if typeof(k) == "string" and string.lower(k) == "location" and typeof(v) == "string" then
			if string.sub(v, 1, #ECHO_PREFIX) == ECHO_PREFIX then
				return v
			end
		end
	end
	return nil
end

-- 1 つの束を送る。戻り値: true（届いた）| false
local function post(b)
	local payload = { v = 1, batch = b.id, rows = b.rows, kind = b.kind } -- kind は行動の記録の束だけ（"steps"）
	local isSteps = b.kind == "steps"
	-- 行動の記録の束の失敗・成功は、だれが・いつ の束の diag（lastFail）にさわらない
	local function failCode(code, st)
		if not isSteps then
			setFail(code, st)
		end
	end
	if lastFail and not isSteps then
		payload.diag = lastFail
	end
	local ok, result = pcall(function()
		local url = HttpService:GetSecret(C.SECRET_NAME):AddPrefix(C.URL_PREFIX)
		return HttpService:RequestAsync({
			Url = url,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode(payload),
		})
	end)
	b.redir = nil
	if not ok then
		local kind = callKind(result)
		-- PLAY-STEPS-002: 転送のエラー（Roblox の InvalidRedirect）は、Apps Script が doPost を動かして答えを返したあとに出る。
		-- つまり束はもう届いていて、答えだけ読めない。だれが・いつ の束は前のまま送り直す（シート側は同じ束を 2 回書かない）が、
		-- この印がついた束は、行動の記録の送りを止めない（flushSteps）
		-- 限界（Codex A1 P1）: エラーからは転送先も受け口の答えも読めないので、受け口がことわった回（合いことば・いそがしい）や、
		-- doPost の前の転送でも同じ印がつく。そのときは だれが・いつ がまだ書かれていないのに行動の束が先に出ることがある。
		-- だれが・いつ の束は残って送り直されるので失われない。順番が入れかわるだけ
		-- PLAY-STEPS-SEND-001: 行動の束にも印をつける（flushSteps が、送りを止める失敗と分けるため）
		if kind == "redirect" then
			b.redir = true
		end
		failCode(kind, nil)
		logFailure("よび出しの失敗 " .. kind, nil) -- エラーの文面（result）は出さない（URL が入るおそれ）
		return false
	end
	if typeof(result) ~= "table" then
		failCode("noresp", nil)
		logFailure("応答なし", nil)
		return false
	end
	local status = tonumber(result.StatusCode) or 0
	-- Apps Script は doPost のあと 302 で答えの置き場所へ転送する。Roblox が転送をたどらなかったときは、
	-- 自分でその置き場所を GET して答えを読む（2026-12-13・14、書けているのに失敗あつかいになった束の対策）
	if status >= 300 and status < 400 then
		local loc = echoLocation(result)
		if loc and isSteps and os.clock() >= stepDeadline then
			return false -- 閉じるときの区切りをこえたら、答えを読みに行かない
		end
		if loc then
			local ok2, r2 = pcall(function()
				return HttpService:RequestAsync({ Url = loc, Method = "GET" })
			end)
			if ok2 and typeof(r2) == "table" then
				result = r2
				status = tonumber(r2.StatusCode) or 0
			else
				local kind = ok2 and "noresp" or callKind(r2)
				failCode("echo_" .. kind, status)
				logFailure("答えの置き場所を読めない " .. kind, status)
				return false
			end
		end
	end
	if status < 200 or status >= 400 then
		failCode("status", status)
		logFailure("応答の番号", status)
		return false
	end
	-- Apps Script は書いたあと {"ok":true} を返す（合いことばがちがうと {"ok":false}）
	local body = typeof(result.Body) == "string" and result.Body or ""
	local okDecode, data = pcall(HttpService.JSONDecode, HttpService, body)
	-- 行動の記録の束は、受け口が新しい版（kind = "steps" を返す）のときだけ届いたとみなす。
	-- 古い版の受け口は ok:true を返して何も書かないので、そのままだと記録がだまって消える（Codex P1）
	local okKind = b.kind == nil or (okDecode and typeof(data) == "table" and data.kind == b.kind)
	if okDecode and typeof(data) == "table" and data.ok == true and not okKind then
		logFailure("シートの受け口が古い版", status) -- だれが・いつ の束の diag には入れない
		return false
	end
	if okDecode and typeof(data) == "table" and data.ok == true then
		if isSteps then
			return true
		end
		lastFail = nil -- diag は届いたので消す
		return true -- シートに書いた（または同じ束がもう書いてあった）ときだけ届いたとみなす
	end
	-- 合いことばちがい・例外のページ・ログインのページなど。束は残して、あとで送り直す（シート側は同じ束を 2 回書かない）
	local code = "?"
	if okDecode and typeof(data) == "table" and typeof(data.error) == "string" and #data.error <= 20 and string.match(data.error, "^[%a_]+$") then
		code = data.error
	elseif not okDecode then
		code = "not_json"
	end
	failCode(code == "?" and "bad_answer" or code, status)
	logFailure("シートの応答 " .. code, status)
	return false
end

-- たまった分を送る（1 つずつ順に）。force = true なら、失敗のあとの待ちと送っている途中の flush を無視する（閉じるとき）。
-- 束は送る前にリストから外すので、2 つの flush が同時に動いても同じ束を 2 回送らない
local function flush(force)
	if active > 0 and not force then
		return
	end
	if not force and os.clock() < nextTry then
		return
	end
	pack()
	if #batches == 0 then
		return
	end
	-- 1 つの束が失敗しても止めずに、ほかの束も送る（PLAY-LOG-004）。
	-- 2026-12-13、シートには届いているのに応答が読めない束が 1 時間送り直され続け、
	-- そのうしろに並んだ行（オーナーの 1 時間の遊び）が一度も送られないまま、サーバーが閉じて消えた。
	-- 束ごとに id がちがい、シート側は同じ束を 2 回書かないので、全部送ってよい。
	-- まだ送っていない束は共有の batches に残したまま 1 つずつ取り出す（送っている途中にサーバーが閉じても、
	-- 閉じるときの force の flush が残りを引きつげるように）。失敗した束はすぐ batches のうしろへもどす。
	active += 1
	local n = #batches
	local nFailed = 0
	for _ = 1, n do
		local b = table.remove(batches, 1)
		if not b then
			break -- 閉じるときの flush がもう持っていった
		end
		if not post(b) then
			nFailed += 1
			table.insert(batches, b) -- 同じ id のまま、あとでもう一度
		end
	end
	if nFailed > 0 and nFailed == n then
		-- 全部失敗: 間をあける（送り先が止まっているかもしれない）
		failStreak += 1
		nextTry = os.clock() + math.min(C.FLUSH * 2 ^ failStreak, C.MAX_BACKOFF)
	else
		-- 1 つでも届いた: 送り先は動いている。失敗した束はつぎの FLUSH でまた送る
		failStreak = 0
	end
	active -= 1
	trim()
end

-- PLAY-STEPS-001: 行動の記録の束を送る。だれが・いつ の送り（flush）とは別の仕事・別の印（stepActive）・別の待ち時間。
-- ・だれが・いつ の束や行が 1 つでも残っている間は送らない（いつも だれが・いつ が先）。
-- ・1 つ失敗したらそこで止めて間をあける。同じ束は STEPS_TRIES 回まで（こえたら捨てる＝古い受け口でたまり続けない）。
-- ・失敗しても だれが・いつ の待ち時間・diag にはひびかせない（post が kind を見て分ける）。
-- ・閉じるときは stepDeadline まで（POST の前と、答えの置き場所の GET の前に見る）。
-- 受け口で捨てられた行・ここで捨てた束の数は数えていない（シートの行数は「届いた分」。来た人の数は だれが・いつ の記録で見る）
-- だれが・いつ の記録で、まだ 1 回も届いていない物があるか（行動の記録より先に送る物）。
-- PLAY-STEPS-002: 転送のエラーで答えだけ読めなかった束（redir）は、もう届いているので数えない。
-- 本番（2026-12-22・版 736）では POST のたびに転送のエラーになり、だれが・いつ の束が「失敗」のまま残りつづけて、
-- 行動の記録が 1 行も送られなかった
local function namedWaiting(): boolean
	if #rows > 0 then
		return true
	end
	for _, b in ipairs(batches) do
		if not b.redir then
			return true
		end
	end
	return false
end

-- PLAY-STEPS-SEND-001（2027-01-01）: 本番では、届いていても転送のエラーで答えを読めないことがある（PLAY-STEPS-002）。
-- 前は行動の束が 1 つ失敗するたびに送りを止めて長く待ったので、同じサーバーであとから出た子（長く遊んだ子に多い）の束が並んだまま残り、
-- サーバーが閉じるときも先頭の古い束を送り直して止まり、新しい束は 1 回も送られずに消えた。STEPS_KEEP_GOING = true なら:
--   ・転送のエラーの束は止まらず次の束へ進む（送り直しは次の FLUSH から・STEPS_TRIES 回まで・シート側は同じ束を 2 回書かない）。
--   ・まだ送った回数の少ない束から送る。
--   ・閉じるときは、ほかの失敗でも次の束へ進む（もう次の機会がない。期限 stepDeadline までなのは同じ）。
--   ・ふつうの送り 1 回で送るのは STEPS_PER_FLUSH 束まで（だれが・いつ の送りと HTTP の回数を分け合うため。Codex A1 P2）。
-- だれが・いつ が先の決まりと、ほかの失敗（受け口が古い・番号がちがう など）で間をあける決まりは変えない
local function keepGoing(): boolean
	return C.STEPS_KEEP_GOING == true
end

-- 次に送る束の番号（送った回数がいちばん少ない物の先頭）。この回でもう送った束は選ばない
local function nextStep(sent: { [any]: boolean }): number?
	local best = nil
	for i, b in ipairs(stepBatches) do
		if not sent[b] and (best == nil or b.tries < stepBatches[best].tries) then
			best = i
		end
	end
	return best
end

local closing = false -- サーバーが閉じはじめたか（ふつうの送りは、次の束を取る前にやめて、閉じるときの送りにゆずる。Codex A1 P1）

local function flushSteps(force)
	if stepActive or (closing and not force and keepGoing()) then
		return
	end
	if not force and os.clock() < stepNextTry then
		return
	end
	if namedWaiting() or active > 0 then
		return
	end
	packSteps()
	if #stepBatches == 0 then
		return
	end
	stepActive = true
	local sent = {} -- この回で送った束
	local most = #stepBatches
	if keepGoing() and not force and type(C.STEPS_PER_FLUSH) == "number" then
		most = math.min(most, math.max(1, C.STEPS_PER_FLUSH))
	end
	for _ = 1, most do
		if closing and not force and keepGoing() then
			break -- 閉じるときの送り（force）が、新しく足した行もふくめて選び直す
		end
		-- active も毎回見る（おそい行動の POST の間に、つぎの だれが・いつ の送りが始まっていたら、そちらを先に）
		if os.clock() >= stepDeadline or namedWaiting() or active > 0 then
			break
		end
		local at: number? = if keepGoing() then nextStep(sent) else 1
		local b = at and table.remove(stepBatches, at)
		if not b then
			break
		end
		sent[b] = true
		if post(b) then
			stepStreak = 0
		else
			b.tries += 1
			local goOn = keepGoing() and (b.redir == true or stepDeadline < math.huge)
			if b.tries < C.STEPS_TRIES then
				table.insert(stepBatches, if goOn then #stepBatches + 1 else 1, b)
			end
			if goOn then
				continue
			end
			stepStreak += 1
			stepNextTry = os.clock() + math.min(C.FLUSH * 2 ^ stepStreak, C.MAX_BACKOFF)
			break
		end
	end
	stepActive = false
	trim()
end

-- 国・地域の 2 文字の符号（例 JP・US）。取れないとき・形がちがうときは ""（空のまま送る）
local function countryOf(player)
	local ok, code = pcall(LocalizationService.GetCountryRegionForPlayerAsync, LocalizationService, player)
	if ok and typeof(code) == "string" and string.match(code, "^%u%u$") then
		return code
	end
	return ""
end

-- PLAY-LOG-006（オーナー 2026-12-25「アクセスログにプレイヤーの年代、男女など属性情報をすべて記録するようにして」）:
-- Roblox がサーバーに 1 人ずつ渡している属性だけ。年齢・性別は渡されないので入れない（ほかの値から推測もしない）。
-- 端末はサーバーから見えない（クライアントからは受け取らない決まり）ので入れない。取れないものは空・nil のまま
local function attrsOf(player)
	local a = { locale = "" }
	pcall(function()
		a.accountAge = player.AccountAge
	end)
	pcall(function()
		local l = string.lower(player.LocaleId)
		if #l <= 12 and string.match(l, "^%l%l%l?[%w%-_]*$") then
			a.locale = l
		end
	end)
	pcall(function()
		-- 公式の Player の説明で、サブスクリプション（Premium）の確認は MembershipType より HasRobloxSubscription を使う（Codex A1 P3）
		local sub = player.HasRobloxSubscription
		if type(sub) == "boolean" then
			a.premium = sub
		else
			a.premium = player.MembershipType == Enum.MembershipType.Premium
		end
	end)
	pcall(function()
		a.ageChecked = player.AgeChecked == Enum.AgeCheckStatus.Checked
	end)
	-- PLAY-LOG-007: 本人確認（電話番号や身分証などの確かな手がかり。Player:IsVerified の既定は VerifiedLevel.Low）。
	-- 遊べるかどうかには使わない（記録だけ）
	pcall(function()
		local v = player:IsVerified()
		if type(v) == "boolean" then
			a.verified = v
		end
	end)
	return a
end

-- PLAY-LOG-007（オーナー 2026-12-25「おすすめの A と B を『年齢確認』の右（M・N 列）に足して」）:
-- 入ってきた道すじを 4 つの区分だけにする。Player:GetJoinData の
--   ReferredByPlayerId（招待した人。友だちの招待・招待のリンク）→ "invite"（LaunchData がついていても招待を先に見る）、
--   招待でなく LaunchData がある（データつきのリンク。このゲームの「友だちをよぶ」は LaunchData をつけない）→ "link"、
--   SourcePlaceId / SourceGameId がある（テレポートで来た。このゲームは TeleportService を使わない）→ "teleport"、
--   どれもない → "normal"（ふつうに入った。データのない共有リンクもここに入り、見分けられない）。
-- 招待した人の UserId・LaunchData の文字・移ってきた場所の ID は、区分を決めるのに見るだけで送らない・とっておかない。
-- 読めないときは nil（シートでは空）
local function joinViaOf(player)
	local via = nil
	pcall(function()
		local d = player:GetJoinData()
		if type(d) ~= "table" then
			return
		end
		local ref = d.ReferredByPlayerId
		if type(ref) == "number" and ref > 0 then
			via = "invite"
		elseif type(d.LaunchData) == "string" and d.LaunchData ~= "" then
			via = "link"
		elseif d.SourcePlaceId ~= nil or d.SourceGameId ~= nil then
			via = "teleport"
		else
			via = "normal"
		end
	end)
	return via
end

local function onJoin(player)
	local entry = { t = os.time(), userId = player.UserId, name = player.Name, country = "" }
	entry.joinVia = joinViaOf(player) -- 入ったときの道すじ（GetJoinData は入ったときの情報）
	joined[player] = entry
	task.spawn(function() -- 待つことがあるので別に（入った時刻はずらさない）
		entry.country = countryOf(player)
	end)
end

local function onLeave(player, now)
	local j = joined[player]
	joined[player] = nil
	if not j then
		return
	end
	local leftAt = now or os.time()
	local seconds = math.max(0, leftAt - j.t)
	local a = attrsOf(player)
	table.insert(rows, {
		joined = jst(j.t),
		left = jst(leftAt),
		seconds = seconds,
		userId = tostring(j.userId), -- 文字で送る（シートで大きな数の丸めが起きないように）
		name = j.name,
		country = j.country or "",
		accountAge = a.accountAge, -- 日
		locale = a.locale,
		premium = a.premium,
		ageChecked = a.ageChecked, -- 年齢確認を済ませたか（年齢そのものではない）
		verified = a.verified, -- 本人確認を済ませたか（PLAY-LOG-007）
		joinVia = j.joinVia, -- 入ってきた道すじの区分だけ（PLAY-LOG-007）
	})
	trim()
end

local function enabled()
	if not C.ENABLED then
		return false
	end
	if RunService:IsStudio() and not C.IN_STUDIO then
		return false
	end
	return true
end

function PlayLogService.init()
	if not enabled() then
		return
	end
	Players.PlayerAdded:Connect(onJoin)
	for _, player in ipairs(Players:GetPlayers()) do
		onJoin(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		onLeave(player)
	end)
	task.spawn(function()
		while true do
			task.wait(C.FLUSH)
			flush(false)
			task.spawn(flushSteps, false) -- 別の仕事で（おそい返事でも、次の だれが・いつ の送りを止めない）
		end
	end)
	game:BindToClose(function()
		closing = true
		local hardStop = os.clock() + (C.CLOSE_HARD or 27) -- PLAY-STEPS-SEND-001（Codex A1 P2）: Roblox が待つのは 30 秒まで
		stepDeadline = os.clock() + C.STEPS_CLOSE -- 行動の記録は、閉じはじめてからこの秒まで
		-- 閉じるときに残っている人は、いまの時刻で出たことにする
		local now = os.time()
		for player in pairs(joined) do
			onLeave(player, now)
		end
		-- PLAY-STEPS-001: まだ残っている人の行動の記録も、最後の送りの前に入れてもらう（PlayTrackService）
		for _, f in ipairs(closeHooks) do
			pcall(f)
		end
		local deadline = os.clock() + C.CLOSE_WAIT
		while active > 0 and os.clock() < deadline do
			task.wait(0.2)
		end
		flush(true) -- 待ちきれなくても、残りの束（閉じるときに足した行をふくむ）は送る。だれが・いつ は前と同じで、ここで終わりまで待つ
		local function last()
			-- PLAY-STEPS-SEND-001: 送っている途中の行動の束（1 つだけ）が終わるのを待ってから残りを送る（前は、待たずにあきらめていた）
			while keepGoing() and stepActive and os.clock() < stepDeadline do
				task.wait(0.2)
			end
			flushSteps(true) -- だれが・いつ を送り終えてから。残り時間（stepDeadline）の中だけ
		end
		if not keepGoing() then
			last()
			return
		end
		-- 行動の束だけは、答えの来ない POST があっても hardStop で待つのをやめる（だれが・いつ は打ち切らない。Codex A2 P2）
		local done = false
		task.spawn(function()
			last()
			done = true
		end)
		while not done and os.clock() < hardStop do
			task.wait(0.2)
		end
	end)
end

-- PLAY-STEPS-001（オーナー 2026-12-21「プレイ時間を伸ばすための機能を追加するためにプレイヤーの行動をトラッキングして、PDCAを回すことはできますか？」
-- → カード「行動の記録を、名前と ID なしで自分のシートにも残してよいですか」に「シートにも残す」）:
-- 1 回の遊びの行動のまとめを 1 行、同じ送り先の別のシート（roblox_play_steps）へ。PlayTrackService が、子が出た時に呼ぶ。
-- 決まり: 名前・UserId・国・サーバーの印は入れない。時刻は「日と 6 時間ごとの時間帯」まで（時・分・秒は入れない＝だれが・いつ の記録と つなげない）。
-- 入れるのは 日と時間帯・遊んだ秒（5 秒きざみ）・はじめての人か・出た時にしていた事・した事と入ってからの秒（決まった英字と数だけ）・place の版。
-- row の形はここで作り直す（呼ぶ側の値をそのまま送らない）。STEPS = false・ENABLED = false・Studio では何もしない。
-- PLAY-STEPS-003（オーナー 2026-12-25）: STEPS_DETAIL = true の時だけ、様子が変わった秒のならび（flow）・はじめてのラッシュの終わった理由（rushEnd）・
-- ラッシュが始まってから 5/10/15/20/30 秒までの破壊の累計と最初の破壊までの秒（rush）・技とビルの回数（counts）を足す。
-- どれも Config にある決まった英字と数だけ（座標・向き・カメラ・名前・UserId・国・端末は入れない）
local function enabledSteps(): boolean
	if not (C.ENABLED and C.STEPS == true) then
		return false
	end
	return not RunService:IsStudio() or C.IN_STUDIO == true
end

-- PLAY-STEPS-003: 足す 4 項目を、決まった英字と数だけで作り直す（呼ぶ側の値をそのまま送らない）。
-- 形がちがう物は入れない（様子は STEPS_FLOW_STATES・理由は STEPS_RUSH_END・回数は STEPS_COUNT にある英字だけ）
local function secOf(v): number?
	if type(v) ~= "number" or v ~= v then
		return nil
	end
	return math.clamp(math.floor(v), 0, 99999)
end

local function detailRow(detail)
	if type(detail) ~= "table" then
		return nil
	end
	local flow = {}
	if type(detail.flow) == "table" then
		for _, e in ipairs(detail.flow) do
			if #flow >= C.STEPS_FLOW_MAX then
				break
			end
			local sec = type(e) == "table" and secOf(e[2]) or nil
			if sec ~= nil and type(e[1]) == "string" and table.find(C.STEPS_FLOW_STATES, e[1]) then
				table.insert(flow, e[1] .. ":" .. tostring(sec))
			end
		end
	end
	local rushEnd, rush = "", ""
	if type(detail.rushEnd) == "string" and table.find(C.STEPS_RUSH_END, detail.rushEnd) and type(detail.rushHits) == "table" then
		local parts = {}
		local prev = 0
		for i, at in ipairs(C.STEPS_RUSH_AT) do
			local n = detail.rushHits[i]
			n = if type(n) == "number" and n == n then math.clamp(math.floor(n), prev, 999) else prev -- 累計なので へらない
			prev = n
			table.insert(parts, "s" .. tostring(at) .. ":" .. tostring(n))
		end
		local first = secOf(detail.rushFirst)
		if first ~= nil then
			table.insert(parts, "first:" .. tostring(math.min(first, 999)))
		end
		rushEnd = detail.rushEnd
		rush = table.concat(parts, ",")
	end
	local counts = {}
	for _, act in ipairs(C.STEPS_COUNT) do
		local n = type(detail.counts) == "table" and detail.counts[act] or 0
		n = if type(n) == "number" and n == n then math.clamp(math.floor(n), 0, 99999) else 0
		table.insert(counts, act .. ":" .. tostring(n))
	end
	return { flow = table.concat(flow, ","), rushEnd = rushEnd, rush = rush, counts = table.concat(counts, ",") }
end

function PlayLogService.addSteps(seconds: number, isNew: string, last: string, list: { string }, did: { [string]: number }, detail: any?)
	if not enabledSteps() then
		return
	end
	local parts = {}
	for i, act in ipairs(list) do
		if i > C.STEPS_MAX then
			break
		end
		local at = did[act]
		if type(act) == "string" and string.match(act, "^%a[%w]*$") and #act <= 16 and type(at) == "number" then
			table.insert(parts, act .. ":" .. tostring(math.clamp(math.floor(at), 0, 99999)))
		end
	end
	local d = os.date("!*t", os.time() + 9 * 3600)
	local row = {
		hour = string.format("%04d-%02d-%02d %02d", d.year, d.month, d.day, math.floor(d.hour / 6) * 6), -- 00・06・12・18
		seconds = math.clamp(math.floor(seconds / 5 + 0.5) * 5, 0, 86400),
		new = if isNew == "new" or isNew == "back" then isNew else "unknown",
		last = if type(last) == "string" and string.match(last, "^%a[%w]*$") and #last <= 16 then last else "none",
		steps = table.concat(parts, ","),
		ver = game.PlaceVersion,
	}
	-- PLAY-STEPS-003: STEPS_DETAIL = true の時だけ 4 項目を足す（false なら前と同じ 6 項目）
	local extra = if C.STEPS_DETAIL == true then detailRow(detail) else nil
	if extra then
		row.flow = extra.flow
		row.rushEnd = extra.rushEnd
		row.rush = extra.rush
		row.counts = extra.counts
	end
	table.insert(stepRows, row)
	trim()
end

-- サーバーが閉じるとき、最後の送りの前に呼んでほしい関数を足す（PlayTrackService が残っている人の分を入れる）
function PlayLogService.onClose(f: () -> ())
	table.insert(closeHooks, f)
end

-- 確認用（Studio の確認・テスト）
PlayLogService._jst = jst
PlayLogService._steps = function()
	return stepRows, stepBatches
end
PlayLogService._rows = function()
	return rows, batches
end
PlayLogService._flush = function(force)
	flush(force)
	flushSteps(force)
end

return PlayLogService
