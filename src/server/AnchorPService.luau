-- ANCHOR-P-001: アンカレP（段1）の出来事と交換の受け付け（サーバーだけ）。
-- 提案 docs/proposals/ANCHORAGE_P_2026-12-07.md（版2）・オーナー 2026-12-07「版2のおすすめで段1から作る」。
-- 段1 でたまる物: ジムの試合を終えた（SmashMatchService の結果 1 か所から・勝ち負けで変えない）・はじめて当てた技・来た日スタンプ。
-- P を足すのはサーバーの出来事だけ。クライアントから来るのは AnchorP の ("buy", 品の key) だけで、値段・持っているか・のこりは
-- PlayerData.buy が保存の書きこみの中で確かめる。保存・帳面の形は PlayerData と AnchorPLedger。
-- ほかの子の P は送らない・順位なし・くじなし・Robux なし。来た日スタンプは通算（休んでも減らない・連続日数は数えない）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local LoadoutTypes = require(Shared.LoadoutTypes)
local CombatMotionConfig = require(Shared.CombatMotionConfig)

local PlayerData = require(script.Parent.PlayerData)
local GearService = require(script.Parent.GearService)
local AnchorPLedger = require(script.Parent.AnchorPLedger)

local AP = Config.ANCHOR_P
local TXT = AP and AP.TEXT or {}

local AnchorPService = {}

local joinedAt = {} -- [player] = os.clock()（来た日スタンプの「来て 60 秒」を数える）
local fullNoticed = {} -- [player] = 日付（「満タン」はその日 1 回だけ）
local lastBuy = {} -- [player] = os.clock()（交換の連打の制限）
local buying = {} -- [player] = true（交換の書きこみ中。重ねて受け付けない）

local function enabled()
	return AP ~= nil and AP.ENABLED == true
end

local function notice(player, text)
	if typeof(player) == "Instance" and player.Parent == Players then
		Remotes.Ui:FireClient(player, "notice", text)
	end
end

local function today()
	return AnchorPLedger.dayKey(os.time())
end

-- この回の遊びで上限になったら、その日 1 回だけ知らせる（遊びは続けられる）
local function maybeFull(player, after, delaySeconds)
	if not after then
		return
	end
	local day = today()
	if after.today.day == day and after.today.got >= AP.DAILY_CAP and fullNoticed[player] ~= day then
		fullNoticed[player] = day
		task.delay(delaySeconds or 0, notice, player, TXT.full)
	end
end

-- はじめて当てた技（1 回だけの id「waza:<技>」）。何度呼んでも同じ技は 1 回しか足さない。戻り値: 増えた P
local function addWaza(player, landed)
	local total = 0
	if type(landed) ~= "table" then
		return 0
	end
	for id in pairs(CombatMotionConfig.CLASS_OF) do
		if landed[id] == true then
			total += PlayerData.addAp(player, "once", "waza:" .. id, AP.WAZA_P)
		end
	end
	return total
end

-- 試合の結果 1 か所（SmashMatchService.announceResult）から呼ぶ。通常の対戦・コーチ練習・ミニ大会の各試合・ジムのスパーはみんなここに集まる。
-- roundTag: その試合の番号（サーバーの中で 1 回だけ）。seconds: その子がその試合にいた秒数。hit: サーバーで確かめた当たりが 1 回以上あるか。
-- landed: その試合で当てた技（SmashCombatService.stats(player).landed）。戻り値: 結果の画面に出す増えた P（0 なら出さない）
function AnchorPService.matchFinished(player, roundTag, seconds, hit, landed)
	if not enabled() or typeof(player) ~= "Instance" then
		return 0
	end
	local gain = addWaza(player, landed)
	local after = nil
	if hit == true and type(seconds) == "number" and seconds >= AP.MATCH_MIN_SECONDS then
		local g, a = PlayerData.addAp(player, "play", "m:" .. tostring(roundTag), AP.MATCH_P, today())
		gain += g
		after = a
	end
	maybeFull(player, after, 6.5) -- 結果の画面のほかのお知らせ（2.5・4.5 秒）と重ならないように
	return gain
end

-- ANCHOR-P-GODS-001: 街の神さまの総攻撃（TownGodsService）のアンカレP。呼ぶのは TownGodsService（サーバー）だけで、数はサーバーが数えた物だけ。
-- オーナー 2026-12-07「神様を倒すたびにアンカレPが付与され、全員倒したらボーナスのアンカレPが付与されるようにしてください。」
-- ・godBeaten: 神さまを 1 体倒すたびに GODS_P_EACH（負け・時間切れでも、倒した分は入る）。id は「その総攻撃の番号:神さまの id」で、同じ総攻撃で同じ神さまは 1 回だけ。
-- ・godsAllClear: 総攻撃で全員に勝ったら（来られなかった神さまがいない・GODS_BONUS_MIN 体以上に勝った）GODS_BONUS。id は総攻撃ごとに 1 回。
-- どちらも遊びの P（"play"）なので 1 日の上限 DAILY_CAP に数える。保存できない回は足さない（PlayerData.addAp）。戻り値: 増えた P
local godsServerTag = game.JobId ~= "" and string.sub(game.JobId, 1, 12) or ("s" .. os.time() .. "_" .. Random.new():NextInteger(0, 999999))

local function godsOk(player, raidSeq)
	return enabled() and typeof(player) == "Instance" and player.Parent == Players and type(raidSeq) == "number"
end

-- last: 総攻撃の最後の 1 体か。最後の 1 体の P は、TownGodsService が「全員に勝った！」の 3 秒後にお知らせするので、
-- 満タンのお知らせはそのあと（6.5 秒）に出す（同じときに出して上書きされないように・Codex #284 P2）
function AnchorPService.godBeaten(player, raidSeq, godId, last)
	if not godsOk(player, raidSeq) or type(godId) ~= "string" or #godId > 20 or (AP.GODS_P_EACH or 0) <= 0 then
		return 0
	end
	local gained, after = PlayerData.addAp(player, "play", "g:" .. godsServerTag .. ":" .. raidSeq .. ":" .. godId, AP.GODS_P_EACH, today())
	maybeFull(player, after, if last == true then 6.5 else 3)
	return gained
end

function AnchorPService.godsAllClear(player, raidSeq, beaten, missed)
	if not godsOk(player, raidSeq) or (AP.GODS_BONUS or 0) <= 0 then
		return 0
	end
	if type(beaten) ~= "number" or beaten < (AP.GODS_BONUS_MIN or 1) or missed ~= 0 then
		return 0
	end
	local gained, after = PlayerData.addAp(player, "play", "gb:" .. godsServerTag .. ":" .. raidSeq, AP.GODS_BONUS, today())
	maybeFull(player, after, 6)
	return gained
end

-- 来た日スタンプ（日本の時間の 1 日に 1 回）。来て VISIT_AFTER 秒たったら。日をまたいで遊び続けたら、次の日の分も
local function checkVisit(player)
	if not joinedAt[player] or os.clock() - joinedAt[player] < AP.VISIT_AFTER then
		return
	end
	local day = today()
	local id = "day:" .. day
	local before = PlayerData.apProjected(player)
	if not before or before.awards[id] then
		return
	end
	local gained, after = PlayerData.addAp(player, "visit", id, AP.VISIT_P, day)
	if gained <= 0 or not after then
		return
	end
	notice(player, string.format(TXT.visit, AP.VISIT_P))
	local stamps = AnchorPLedger.stamps(after)
	if gained > AP.VISIT_P and stamps % AP.SEVEN == 0 then
		task.delay(3, notice, player, string.format(TXT.seven, stamps, AP.SEVEN_P))
	end
end

local function onLoaded(player)
	if not enabled() then
		return
	end
	joinedAt[player] = os.clock()
	-- 今まで当てたことのある技は、段1 を入れたとき 1 回だけ P にする（id が同じなので、入り直しても二重にならない）
	local p = PlayerData.get(player)
	if p then
		addWaza(player, p.landed)
	end
end

local function onBuy(player, intent, key)
	if not enabled() or intent ~= "buy" or typeof(key) ~= "string" or #key > 60 then
		return
	end
	local now = os.clock()
	if buying[player] or (lastBuy[player] and now - lastBuy[player] < AP.BUY_INTERVAL) then
		return
	end
	local catId, colorId = string.match(key, "^([%w]+):([%w]+)$")
	local entry = catId and LoadoutTypes.getColor(catId, colorId) or nil
	if not entry or entry.price == nil then
		return -- 表に無い品・交換できない品は、だまって捨てる
	end
	lastBuy[player] = now
	buying[player] = true
	local ok, result = pcall(PlayerData.buy, player, key)
	buying[player] = nil
	if not ok then
		warn("[AnchorPService] 交換に失敗: " .. tostring(result))
		result = "fail"
	end
	if player.Parent ~= Players then
		return
	end
	if result == "bought" or result == "owned" then
		-- 交換した色を、そのまま着せる（ロッカーで押した物をすぐ見られる）
		if PlayerData.setPick(player, catId, colorId) then
			GearService.apply(player)
		end
		PlayerData.sync(player)
		if result == "bought" then
			local cat = LoadoutTypes.getCategory(catId)
			notice(player, string.format(TXT.bought, (cat and cat.label or "") .. " " .. entry.name))
		end
	elseif result == "short" then
		local view = PlayerData.apView(player)
		local rest = math.max(1, entry.price - (view and view.balance or 0))
		notice(player, string.format(TXT.short, rest))
		PlayerData.sync(player)
	else
		notice(player, TXT.fail)
		PlayerData.sync(player)
	end
end

function AnchorPService.init()
	if not enabled() then
		return
	end
	PlayerData.Loaded:Connect(onLoaded)
	for _, player in ipairs(Players:GetPlayers()) do
		if PlayerData.get(player) and not joinedAt[player] then
			onLoaded(player)
		end
	end
	Remotes.AnchorP.OnServerEvent:Connect(onBuy)
	Players.PlayerRemoving:Connect(function(player)
		joinedAt[player] = nil
		fullNoticed[player] = nil
		lastBuy[player] = nil
		buying[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(10)
			for player in pairs(joinedAt) do
				if player.Parent == Players then
					local ok, err = pcall(checkVisit, player)
					if not ok then
						warn("[AnchorPService] 来た日スタンプに失敗: " .. tostring(err))
					end
				end
			end
		end
	end)
end

return AnchorPService
