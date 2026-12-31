-- P1-SMASH-002: たたかい（サーバー権威）。ヒット判定・ゲージ（ふっとび n%）・ふっとび・リングアウト・ストック。
-- クライアントは「どの技か」（CombatAttack）を送るだけ。当たったか・ゲージ・ふっとびの強さ・リングアウトはここが決める。
-- 凍結値: Vault 47 / SPEC §8-SMASH（ジャブ +6% KB8・フロントキック +10% KB14・スマッシュキック +18% KB28・KB×(1+ゲージ/100)・ストック 3）。
-- 当たる条件: 攻撃した人も当たった人も FightReady（モンコン ON）。OFF は被弾・攻撃なし（FR-2C.1）。
-- 試合の開始・180 秒・観戦席・結果は P1-SMASH-003/004。ストックが 0 になったら今は「はじめから」に戻す（003 が観戦席へ置き換える）。
-- 血・体力・KO 演出は出さない。ゲージは「どれだけ遠くへ飛ぶか」で、体力ではない。効果音は使わない。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)
local CombatMotionConfig = require(Shared.CombatMotionConfig)
local JobBook = require(Shared.JobBook) -- P2-JOB-001: ジョブと必殺技の表
local GymArena = require(script.Parent.GymArena) -- サンドバッグを技で揺らす（GymArena は対戦のモジュールを読まない＝循環しない）

local FightReadyService = require(script.Parent.FightReadyService)
local BodyMotion = require(script.Parent.BodyMotion)
local ComboBook = require(script.Parent.ComboBook) -- P2-COMBO-001: コンビの表（サーバーだけ）
local PlayerData = require(script.Parent.PlayerData) -- P2-COMBO-001: 当てたコンビをノートにのせる（PlayerData は対戦のモジュールを読まない＝循環しない）
local DistrictCallService = require(script.Parent.DistrictCallService) -- TOWN-004: 地区のかけ声（対戦のモジュールを読まない＝循環しない）

local C = Config.SMASH.COMBAT
local F = C.FLY -- P2-FLY-001
-- P2-FLY-002: すばやく飛んで、すぐ起き上がる（道すじは同じ・時間だけ QT 倍）。切ってあれば nil = 前と同じ
local Q = if F.ENABLED and F.QUICK and F.QUICK.ENABLED then F.QUICK else nil
local QT = if Q then math.clamp(Q.TIME, 0.2, 1) else 1
local FLY_DECEL = F.DECEL / (QT * QT) -- 横の速さがへる速さ（時間を QT 倍にちぢめると、1/QT² 倍）
-- 飛んでいる間の重力の軽さ。重さ (1 - FLOAT) を 1/QT² 倍にする（1 をこえた分は、下向きの力になる）
local FLY_FLOAT = 1 - (1 - F.FLOAT) / (QT * QT)
-- TOWN-REAL1X-002: 実寸の街の HP100 の戦い（無ければ nil = 今までどおり）。街のモンコンの子どうしだけ（スパー・神さま・リングは今まで）
local HPF = (require(Shared.TownScale) :: any).FIGHT
local SizeRules = require(Shared.SizeRules) -- TOWN-REAL1X-003: 13 倍の出始めのおそさ（クライアントと同じ式）
local T = Config.SMASH.TEXT
local K = Config.SMASH.COMBO -- P2-COMBO-001
local J = Config.SMASH.JOB -- P2-JOB-001
local G = Config.SMASH.GUARD -- P2-GUARD-001

local SmashCombatService = {}

local stats = {} -- [player] = { gauge, stocks, bumps, ringouts }  ※003 が結果集計に使う
local lastAttack = {} -- [player] = os.clock()
local lastTech = {} -- P2-RAPID-002: [player] = 最後に受け付けた技の区分（前の技の当たりを追いこさないため）
local lastExtra = {} -- P2-RAPID-002: [player] = 最後に受け付けた技の 13 倍の出始めのおそさ（秒）
local pendingAttack = setmetatable({}, { __mode = "k" }) -- FEEL-002: [player] = 少しだけ早く届いた技の予約の番号（1 人 1 つだけ）
local recvCount = {} -- P2-RAPID-002（Codex P2）: [player] = { t = 秒の始まり, n = その 1 秒に受けた CombatAttack の数 }
local immuneUntil = {} -- [player] = os.clock()
local lastHitBy = {} -- [player] = { attacker = player, t = os.clock() }
local onMat = {} -- [player] = true（FightReady のままマットの上に乗った）
local pendingOut = {} -- [player] = true（ふっとばされた直後にモンコンを外した人。CREDIT_WINDOW のあいだだけリングアウトを見張る）
local flyShown = {} -- MOTION-BIO-001: [player] = 飛ぶ動きを出している体の HumanoidRootPart（endFlyMotion が着地につなぐ）
local knockToken = {} -- [player] = 数（ふっとびの戻し処理が古いものに邪魔されないように）
-- P2-FLY-001: 飛んでいる最中の人。[fighter] = { token, hrp, dir, speed, t0, lastSet, att, force }（サーバーが横の速さを持つ）
local flights = {}

-- P2-FLY-001: 飛ぶのをやめる（軽くした重力をもどす）。操作がもどるのは launch の stun 秒のあと（別）
-- release（P2-FLY-002・Codex P1）: 飛んでいるとちゅうで持つのをやめるとき（かべ・時間切れ）、残った速さを QT 倍にもどす。
-- QUICK の間は速さが 1/QT 倍・重さが 1/QT² 倍なので、そのまま ふつうの重力へ返すと、前より高く・遠くまで行ってしまう。
-- QT 倍にすれば、そこから先は前（QUICK なし）と同じ道すじになる。あとの攻撃・出直しで消すときは変えない
-- release = "all": 時間切れ・かべで止まった（横も上下も。かべからのはね返りも、速く当たった分だけ大きいので、もどす。
-- Studio 4 回目: もどさないと、かべのあるリングのふちで前より 1 stud 多くマットの中へはね返り、リングアウトしにくかった）。
-- "up": 横の速さが 0 になった（上下だけ）。nil: 変えない
local function endFlight(fighter, release: string?)
	local f = flights[fighter]
	if not f then
		return
	end
	flights[fighter] = nil
	if release and QT < 1 and f.hrp.Parent and not f.hrp.Anchored then
		local v = f.hrp.AssemblyLinearVelocity
		f.hrp.AssemblyLinearVelocity = if release == "all" then v * QT else Vector3.new(v.X, v.Y * QT, v.Z)
	end
	if f.force then
		f.force:Destroy()
	end
	if f.att then
		f.att:Destroy()
	end
end

local matPart = nil
local matSearchedAt = -math.huge -- 見つからなかったとき、次に探すまでの待ち
local lastNotice = {} -- [player] = os.clock()（許可リスト外・モンコン OFF での連打に案内を返しすぎない）
-- P2-COMBO-001: サーバーが受け付けた技の並び（本物のプレイヤー・ジムの戦いだけ）。[player] = { ids = { 技の id … 古い順・4 つまで }, t = 最後に受け付けた時刻 }
local comboBuf = {}
-- P2-JOB-001: 必殺ゲージ（サーバーだけ・保存しない）と、出している最中の必殺技。
-- charge[player] = 当てた回数（0〜そのジョブの charge）。specialToken[player] = 数（増えたら、動いている必殺技の続きを止める）。
-- specialRunning[player] = true（必殺技の発を出している最中。手の攻撃は受け付けない）
local charge = {}
local specialToken = {}
local specialRunning = {}
-- P2-GUARD-001: ガード（サーバーだけが持つ）。guarding[player] = ふだんの歩く速さ（ガード中だけ）。
-- guardBrokenUntil[player] = os.clock()（ハイキックではじかれたあと、この時刻までガードできない）。lastGuardToggle・lastTip は連打と 1 行の間かく
local guarding = {}
local guardBrokenUntil = {}
local lastGuardToggle = {}
local lastTip = {}
-- TOWN-002: 街のモンコン（リングなしで戦う）。StreetFightService が setStreet でつなぐ。無いとき（nil）は今までどおり
local street = nil -- { isActive(player) -> boolean, players() -> { player }, onLaunched(victim, power) }

-- 見た目の技（gesture）の検証と既定の見た目は CombatMotionConfig（P1-MOTION-002）。当たり・ゲージは technique だけで決める

-- 本物の Player 以外（テスト用の代役）には通信しない
local function isRealPlayer(player)
	return typeof(player) == "Instance"
end

local function fireEvent(player, event, data)
	if isRealPlayer(player) then
		Remotes.CombatEvent:FireClient(player, event, data)
	end
end

local function notice(player, text)
	if isRealPlayer(player) then
		Remotes.Ui:FireClient(player, "notice", text)
	end
end

-- 攻撃の連打に案内を返しすぎない（1 秒に 1 回）
local function noticeLimited(player, text)
	local now = os.clock()
	if lastNotice[player] and now - lastNotice[player] < 1 then
		return
	end
	lastNotice[player] = now
	notice(player, text)
end

-- P2-JOB-001: その子の今のジョブ（JobBook の行。保存データが無くても はじめのジョブ）
local function jobOf(player)
	return JobBook.get(PlayerData.getJob(player)) or JobBook.get(JobBook.DEFAULT)
end

-- P2-JOB-001: 必殺ゲージを本人に送る（本人にだけ。ほかの子には送らない）
local function sendCharge(player)
	if J.ENABLED and isRealPlayer(player) then
		fireEvent(player, "special", { charge = charge[player] or 0, max = jobOf(player).charge })
	end
end

-- P2-JOB-001: 動いている必殺技の続きを止める（ふっとばされた・リングアウト・モンコンを外した・試合の切れ目・退出）
local function stopSpecial(player)
	specialToken[player] = (specialToken[player] or 0) + 1
	specialRunning[player] = nil
end

-- P2-JOB-001: 必殺ゲージを 0 にする（続きも止める）
local function resetCharge(player)
	stopSpecial(player)
	if (charge[player] or 0) ~= 0 then
		charge[player] = 0
		sendCharge(player)
	end
end

-- P2-GUARD-001: ガードをとく（歩く速さを戻す・印を消す）。ガードしていなければ何もしない
local function endGuard(player)
	local speed = guarding[player]
	if speed == nil then
		return
	end
	guarding[player] = nil
	if isRealPlayer(player) then
		player:SetAttribute("Guarding", nil)
		local char = player.Character
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.WalkSpeed = speed
		end
	end
end

-- P2-COMBO-001: 受け付けた技を並びに足し、その技で終わるコンビ（ComboBook の行）を返す（無ければ nil）。
-- 並びのもとは「サーバーが受け付けた技の id を来た順にならべた物」だけ（クライアントからコンビの id は受け取らない。
-- ボタンの順番のやり直しもしない。ひざげりは送られてきた「ひざげり」のまま数える）。
-- 前の技から LINK_SECONDS より長くあいたら、空にして数え直す。受け付けなかった攻撃はここに来ない
local function pushCombo(attacker, gesture, now)
	if not K.ENABLED or typeof(attacker) ~= "Instance" then
		return nil
	end
	local buf = comboBuf[attacker]
	if not buf then
		buf = { ids = {}, t = now }
		comboBuf[attacker] = buf
	end
	if now - buf.t > K.LINK_SECONDS then
		table.clear(buf.ids)
	end
	table.insert(buf.ids, gesture)
	while #buf.ids > ComboBook.MAX_STEPS do
		table.remove(buf.ids, 1)
	end
	buf.t = now
	return ComboBook.match(buf.ids)
end

-- P2-COMBO-001: 並びを空にする（試合の切れ目・ふっとばされたとき・モンコンを外したとき）
local function clearCombo(player)
	comboBuf[player] = nil
end

local function statsOf(player)
	local s = stats[player]
	if not s then
		s = { gauge = 0, stocks = C.STOCKS, bumps = 0, ringouts = 0, landed = {} }
		stats[player] = s
	end
	return s
end

-- TOWN-002: 街のモンコンの成績（ゲージ・のこり）は、ジムの試合の成績（stats）と分けて持つ。
-- 街で着け外ししても、ジムのストック・受けたバンプ・リングアウト数（順位）は変わらない（Codex PR #35 P1）
local streetStats = {} -- [player] = { gauge, stocks }

-- TOWN-SPAR-001: 街のスパーの組（[子] = コーチ・[コーチ] = 子）。組の 2 人はおたがいにだけ当たる。コーチは街のモンコンと同じあつかい
local townPair = {}
-- TOWN-GODS-001（総攻撃）: 1 人の子に、神さまが何体も組になる。[子] = { [神さま] = true }。townPair[神さま] = 子・townPair[子] = 最初の神さま（印）
local townGroup = {}
local untouchable = {} -- [代役] = true（ROBOT-CHASE-001: 大ジャンプで体を固定している間のロボ。組の子の技を当てない）
local townWaiting = {} -- [神さま] = true（総攻撃で順番を待っている。技を出していても当たりの確かめで当てない）
local townGp = {} -- [子] = { [印] = true }（街のスパーの「よかった1つ」の印。P2-GOODPOINT-001 と同じ印の名前）
-- TOWN-GODS-001: 組の数え方を知らせる先（街のスパーと街の神さまの 2 つ）。どちらも自分の組だけを見て数える
local townLaunchers = {} -- { function(victim, power) }（組の人が強くふっとばされたか数える。街のモンコンの数え方の代わり）
local townHitters = {} -- { function(attacker, victim, gesture) }（組の中で技が当たったとき）

-- TOWN-GODS-001: 街を歩いている神さま（本物の Player でない代役）。組になっていない神さまには、街のモンコンの子の技が当たる。
-- 当たったら wandererStruck で知らせる（勝負を受けるかは TownGodsService が決める）
local wanderers = {} -- [代役] = true
-- TOWN-ROBOT-001: 知らせ先は 1 つずつの組の表（街の神さまと、モールのロボ）。どちらも自分の代役だけを見る
local wandererHooks = {} -- { { struck = function(attacker, god, gesture), canHit = function(attacker, god) -> boolean } }（canHit: 勝負を受けられる代役だけを当たる相手にする。休み・待ちの代役には当たらない）

local function wandererStruck(attacker, god, gesture)
	for _, h in ipairs(wandererHooks) do
		h.struck(attacker, god, gesture)
	end
end

local function wandererCanHit(attacker, god): boolean
	for _, h in ipairs(wandererHooks) do
		if h.canHit(attacker, god) then
			return true
		end
	end
	return false
end

local function streetActive(player)
	return townPair[player] ~= nil or wanderers[player] == true or (street ~= nil and street.isActive(player))
end

-- いま使う成績: 街のモンコンなら街の成績、そうでなければジムの成績
local function liveStats(player)
	if streetActive(player) then
		local s = streetStats[player]
		if not s then
			s = { gauge = 0, stocks = C.STOCKS }
			streetStats[player] = s
		end
		return s
	end
	return statsOf(player)
end

-- TOWN-REAL1X-002: 実寸の街の HP の戦いで受ける子か（街のモンコンの本物の子・スパーと神さまの組でない）
local function hpVictim(victim)
	return HPF ~= nil and street ~= nil and street.hpHit ~= nil and isRealPlayer(victim) and townPair[victim] == nil
		and wanderers[victim] == nil and street.isActive(victim)
end

-- TOWN-REAL1X-002: 大きな体（13 倍）の技は出始めがおそい（街のモンコンの本物の子だけ）
local function giantWindup(attacker)
	if HPF == nil or not isRealPlayer(attacker) or not streetActive(attacker) then
		return 0
	end
	return SizeRules.giantWindup(attacker.Character, HPF) -- TOWN-REAL1X-003: クライアント（SmashHud）と同じ式
end

-- P2-GOODPOINT-001: 試合のあいだの「よかった1つ」の印（その試合の stats に持つ。試合の始まりに stats ごと作り直される・保存しない）。
-- 数えるのは、ジムの試合・練習に出ている本物のプレイヤーだけ（街・結果の画面のあいだの打ち合いは数えない）
local function markGood(player, key)
	if not isRealPlayer(player) then
		return
	end
	-- TOWN-SPAR-001: 街のスパーの子は、スパーの印にだけ数える（ジムの試合の印には入れない）
	if townPair[player] ~= nil then
		townGp[player] = townGp[player] or {}
		townGp[player][key] = true
		return
	end
	if streetActive(player) then
		return
	end
	local canCount = SmashCombatService.canCountComboHook
	if not (canCount and canCount(player)) then
		return
	end
	local s = statsOf(player)
	s.gp = s.gp or {}
	s.gp[key] = true
end

local function sendStats(player)
	local s = liveStats(player)
	-- E2E-FIX-001: 街の成績は、のこりの最大も持つ（神さまの総攻撃は 5・街のスパーと街のモンコンはそれぞれの数）。
	-- 前は C.STOCKS（3）のままで、総攻撃の点が ●●●●● → ●●●● → ●●○ と途中で 3 つの枠に変わった
	fireEvent(player, "stats", { gauge = s.gauge, stocks = s.stocks, maxStocks = s.maxStocks or C.STOCKS, hp = s.hp }) -- hp: TOWN-REAL1X-002（実寸の街のモンコンだけ）
	if isRealPlayer(player) then
		player:SetAttribute("SmashGauge", s.gauge) -- 確認用に読める（見た目だけ。保存しない）
		player:SetAttribute("SmashStocks", s.stocks)
	end
end

-- 使い捨ての代役（コーチ）を覚えておく辞書から消す。本物の Player は PlayerRemoving で消える
-- P2-BOW-001: この秒数のうちに技を出したか・必殺技の最中か（作法の向き・動きで、当たりの判定の向きを変えないため。Codex PR #84 P2）
function SmashCombatService.isBusy(fighter, seconds)
	if specialRunning[fighter] then
		return true
	end
	local at = lastAttack[fighter]
	return at ~= nil and os.clock() - at < seconds
end

function SmashCombatService.forget(fighter)
	stats[fighter], lastAttack[fighter], immuneUntil[fighter] = nil, nil, nil
	streetStats[fighter] = nil -- TOWN-SPAR-001: 街のコーチの成績
	endFlight(fighter) -- P2-FLY-001
	lastHitBy[fighter], onMat[fighter], knockToken[fighter], lastNotice[fighter] = nil, nil, nil, nil
	flyShown[fighter] = nil
	comboBuf[fighter] = nil
	untouchable[fighter] = nil -- ROBOT-CHASE-001
	charge[fighter], specialToken[fighter], specialRunning[fighter] = nil, nil, nil
	guarding[fighter], guardBrokenUntil[fighter], lastGuardToggle[fighter], lastTip[fighter] = nil, nil, nil, nil
	for victim, hit in pairs(lastHitBy) do
		if hit.attacker == fighter then
			lastHitBy[victim] = nil -- 古いコーチを手柄にしない
		end
	end
end

function SmashCombatService.stats(player)
	return statsOf(player)
end

-- SPAR-LEVEL-002: いまのゲージ（%）。ジムはジムの成績・街のモンコン（スパーの組をふくむ）は街の成績。スパーのコーチが「しめの前げり」をえらぶのに使うだけ
function SmashCombatService.gaugeOf(fighter)
	return liveStats(fighter).gauge or 0
end

local function rootOf(player)
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart"), char and char:FindFirstChildOfClass("Humanoid")
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

-- 対戦床（リングのマット）。GymArena が FightFloor 属性を付けている
local function findMat()
	if matPart and matPart.Parent then
		return matPart
	end
	local now = os.clock()
	if now - matSearchedAt < 3 then
		return nil -- 見つからなかったばかり。毎回、全体を探さない
	end
	matSearchedAt = now
	local world = Workspace:FindFirstChild("SmashWorld")
	if not world then
		return nil
	end
	for _, d in ipairs(world:GetDescendants()) do
		if d:IsA("BasePart") and d:GetAttribute("FightFloor") == true then
			matPart = d
			return d
		end
	end
	return nil
end

-- マットの上かどうか。margin が正なら、ふちの外側にその分広げる。戻り値: 水平に範囲内か, マットの上面の高さ
local function matBounds(pos, margin)
	local mat = findMat()
	if not mat then
		return nil
	end
	local lp = mat.CFrame:PointToObjectSpace(pos)
	local top = mat.Position.Y + mat.Size.Y / 2
	local inside = math.abs(lp.X) <= mat.Size.X / 2 + margin and math.abs(lp.Z) <= mat.Size.Z / 2 + margin
	return inside, top
end

-- P2-FLY-001: 飛ぶ向きのすぐ前に、立っているかべ（横向きの面）があるか。床に落ちた・ころがった時の速さの落ちこみを、かべとまちがえない
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true
local function wallAhead(fighter, hrp, dir)
	wallParams.FilterDescendantsInstances = { fighter.Character or hrp }
	local hit = Workspace:Raycast(hrp.Position, dir * F.WALL_PROBE, wallParams)
	return hit ~= nil and math.abs(hit.Normal.Y) < 0.5
end

-- SMASH-CHAIN-001（C）: 飛んでいる子の体の前に、こわせるビルがあるかを見る関数（TownSmashService が入れる）。
-- fn(子, 体の HumanoidRootPart, flights の行, 今の横の速さ) → ビルを吹っ飛ばしたら true（そのフレームは「かべで止まる」を見ない＝飛び続ける）
local flightProbe: ((any, BasePart, any, number) -> boolean)? = nil
function SmashCombatService.setFlightProbe(fn)
	flightProbe = fn
end

-- P2-FLY-001: 毎フレーム、飛んでいる人の横の速さをサーバーが決める（DECEL でへらす）。上下は物理のまま（重力は FLOAT の分だけ軽い）。
-- かべに当たって横の速さが落ちたら、そこで持つのをやめる（かべにおしつけ続けない）
local function steerFlights(now)
	for fighter, f in pairs(flights) do
		local hrp = rootOf(fighter)
		if hrp ~= f.hrp or not hrp.Parent or knockToken[fighter] ~= f.token then -- 出直した（体がかわった）・あとの攻撃で上書き
			endFlight(fighter)
			continue
		end
		if Q and hrp.Anchored then -- P2-FLY-002（Codex）: 飛んでいるとちゅうで体が固定された（ひと休みなど）。力を残さない
			endFlight(fighter)
			continue
		end
		local t = now - f.t0
		local speed = f.speed - FLY_DECEL * t
		local v = hrp.AssemblyLinearVelocity
		local along = v.X * f.dir.X + v.Z * f.dir.Z
		-- かべを見はじめるまでの秒も QT 倍（同じ道のりの所から見る）
		if speed <= 0 then
			endFlight(fighter, "up")
			continue
		end
		-- SMASH-CHAIN-001（C）: 物理のかべに止められる前に、前のこわせるビルを吹っ飛ばす（こわれない物は今と同じく止まる）
		local smashed = false
		if flightProbe and isRealPlayer(fighter) then
			local ok, res = pcall(flightProbe, fighter, hrp, f, speed)
			smashed = ok and res == true
		end
		if not smashed and t > F.WALL_GRACE * QT and along < f.lastSet * F.WALL_RATIO and wallAhead(fighter, hrp, f.dir) then
			endFlight(fighter, "all")
			continue
		end
		if Q then
			-- かべの先読みは入れない（c2250a6 で入れたが外した）: 体の中心の高さの横向きのレイは、こえられる段・すりぬける体
			-- （街の人）も「かべ」と見て、ぶつかる前に飛ぶのをやめてしまう（Codex 3 回目 P1。Studio でもリングのふちで
			-- 手前に止まる回が出た）。うすいガラスは、Studio で 13 回（最高 73 studs/秒・うち 7 回は先読みなしの版）ふっとばして 1 回もぬけていない
			-- 飛んでいるとちゅうで体の重さが変わっても（大きさの切りかえなど）、重さに合った力にする
			local mass = hrp.AssemblyMass
			if mass < math.huge then
				f.force.Force = Vector3.new(0, mass * Workspace.Gravity * FLY_FLOAT, 0)
			end
		end
		hrp.AssemblyLinearVelocity = Vector3.new(f.dir.X * speed, v.Y, f.dir.Z * speed)
		f.lastSet = speed
		-- TOWN-VEHICLE-SIZE-002: 空中で回る（はねられたときだけ）。着地のころからは物理のまま（ころがる）
		if f.spin then
			if t < f.spinFor then
				hrp.AssemblyAngularVelocity = f.spin
			else
				hrp.AssemblyAngularVelocity = f.spin * f.rollSpin -- 着地: 回るのをゆるめて、少しだけころがる
				f.spin = nil
			end
		end
	end
end

-- P2-FLY-001 / P2-FLY-002: dist studs で止まる飛び方。返すのは 速度・操作できない秒・launch の fly。
-- up は前の速さ（QUICK なし）での上向きの速さ。QUICK のときは 1/QT 倍（重さが 1/QT² 倍なので、同じ高さまで上がる）
local function flyFor(victim, dir: Vector3, dist: number, up: number)
	local speed = math.sqrt(2 * F.DECEL * dist) -- DECEL でへらして、ちょうど dist で止まる速さ
	local seconds = speed / F.DECEL
	if not Q then
		return dir * speed + Vector3.new(0, up, 0), math.clamp(seconds + F.STUN_PAD, F.STUN_MIN, F.STUN_MAX), { dir = dir, speed = speed }
	end
	local stun = math.clamp(seconds * QT + Q.STUN_PAD, Q.STUN_MIN, Q.STUN_MAX)
	-- grace: 操作がもどってすぐ本人の Humanoid が「たおれた」にしたら、すぐ起き上がる秒（launch が、飛ばせたときだけ TumbleUntil に書く）
	return dir * (speed / QT) + Vector3.new(0, up / QT, 0), stun, { dir = dir, speed = speed / QT, grace = if Q.STAND then stun + Q.STAND_GRACE else nil }
end

-- P2-FLY-002（Codex P2）: まっすぐ立たせる先（pos に立った体）の頭の上まで、屋根・高架がないか。あれば立たせない。
-- 部品の外わくの箱（GetPartBoundsInBox）では見ない: 大きな当たりの箱の、あいている所を「ふさがっている」と見てしまう（Studio で確認）
local standParams = RaycastParams.new()
standParams.FilterType = Enum.RaycastFilterType.Exclude
standParams.RespectCanCollide = true
local function canStandAt(hrp: BasePart, humanoid: Humanoid, pos: Vector3): boolean
	standParams.FilterDescendantsInstances = { hrp.Parent :: Instance }
	-- 体の中心から頭の上まで（1 倍で約 3 studs。13 倍の体は HumanoidRootPart も 13 倍）
	return Workspace:Raycast(pos, Vector3.new(0, hrp.Size.Y * 1.5, 0), standParams) == nil
end

-- P2-FLY-002: かたむいた体を、その場でまっすぐ立たせる（向きはそのまま）。立たせる先がふさがっていれば、Humanoid の起き上がりにまかせる
local function standUp(hrp: BasePart, humanoid: Humanoid, fallbackLook: Vector3)
	hrp.AssemblyAngularVelocity = Vector3.zero
	local up = hrp.CFrame.UpVector.Y
	if up >= 0.97 then
		return
	end
	local look = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	if look.Magnitude < 0.05 then
		look = fallbackLook
	end
	local pos = hrp.Position + Vector3.new(0, if up < 0.9 then 1 else 0, 0)
	if canStandAt(hrp, humanoid, pos) then
		hrp.CFrame = CFrame.lookAt(pos, pos + look.Unit)
	else
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

-- MOTION-BIO-001: 飛ぶ動き（flyBack など）を出している人。飛びおわり・リングアウトの出直し・ふっとびの取り消しで、必ず着地の動きにつないで終わらせる
-- （リングアウトのあと、のけぞったまま立っていた・Studio で確認）
local function endFlyMotion(victim)
	local shown = flyShown[victim]
	if not shown then
		return
	end
	flyShown[victim] = nil
	local hrp, humanoid = rootOf(victim)
	if hrp == shown and humanoid and humanoid.Health > 0 then -- 体が新しくなっていたら（リスポーン）、新しい体には出さない
		BodyMotion.play(hrp.Parent, "land") -- ひざで受けて、ガードへもどる
	end
end

-- MOTION-BIO-001: ふっとんでいる間の体の動き（見た目だけ）。回りながら飛ぶ = 丸まる・前から当てられた = うしろへ・後ろから = 前へ。
-- 動けない時間が短いふっとびは nil（のけぞりだけ）
local function flyMotionOf(hrp, velocity, stun, fly)
	if fly and fly.spin then
		return "flyTuck"
	end
	local dir = Vector3.new(velocity.X, 0, velocity.Z)
	if stun < CombatMotionConfig.FLY_MIN_STUN or dir.Magnitude < 1 then
		return nil
	end
	return if dir.Unit:Dot(hrp.CFrame.LookVector) > 0.2 then "flyFront" else "flyBack"
end

-- ふっとばす。サーバーが一時的に動きを持つ（本人の操作は stun 秒〔省略時 KB_STUN〕のあいだ効かない）
-- fly: P2-FLY-001 のとき { dir = 横の向き（単位）, speed = 横の速さ }。あれば飛んでいるあいだ横の速さを持ち、重力を軽くする
local function launch(victim, velocity, stun, fly)
	local hrp, humanoid = rootOf(victim)
	if not hrp or not humanoid then
		return
	end
	if hrp.Anchored then
		return -- TOWN-ROBOT-001: 固定された体（目ざめる前のロボの像など）は飛ばさない。固定中は AssemblyMass が無限で、FlyFloat の力が無限になるため
	end
	knockToken[victim] = (knockToken[victim] or 0) + 1
	local token = knockToken[victim]
	pendingAttack[victim] = nil -- FEEL-002（Codex A1 P1）: ふっとばされたら、予約していた技は出さない
	endFlight(victim) -- 前のふっとびの続きは、ここで消す（あとの攻撃で上書き）
	stopSpecial(victim) -- P2-JOB-001: ふっとばされたら、出している必殺技はそこで止める（ゲージは使ったまま）
	endGuard(victim) -- P2-GUARD-001: ふっとばされたらガードはとける
	if isRealPlayer(victim) then
		pcall(function()
			hrp:SetNetworkOwner(nil)
		end)
	end
	local flyMotion = flyMotionOf(hrp, velocity, stun or C.KB_STUN, fly) -- MOTION-BIO-001（体の向きが変わる前に決める）
	humanoid.PlatformStand = true
	hrp.AssemblyLinearVelocity = velocity
	if flyMotion then
		-- 同じ時に出す のけぞり（音つき）のあとに流す
		task.defer(function()
			if knockToken[victim] == token and hrp.Parent then
				flyShown[victim] = hrp
				BodyMotion.play(hrp.Parent, flyMotion)
			end
		end)
	end
	if fly then
		local att = Instance.new("Attachment")
		att.Name = "FlyFloat"
		att.Parent = hrp
		local force = Instance.new("VectorForce")
		force.Name = "FlyFloat"
		force.Attachment0 = att
		force.RelativeTo = Enum.ActuatorRelativeTo.World
		force.ApplyAtCenterOfMass = true
		force.Force = Vector3.new(0, hrp.AssemblyMass * Workspace.Gravity * FLY_FLOAT, 0)
		force.Parent = hrp
		-- P2-FLY-002（Codex P2）: 飛ばせたときだけ、本人の「すぐ起き上がる」時間を書く（短い時刻で長いほうを消さない）
		if fly.grace and isRealPlayer(victim) then
			local untilAt = Workspace:GetServerTimeNow() + fly.grace
			local cur = victim:GetAttribute("TumbleUntil")
			if type(cur) ~= "number" or cur < untilAt then
				victim:SetAttribute("TumbleUntil", untilAt)
			end
		end
		-- by（SMASH-CHAIN-001）= この子を技で飛ばした本物の子（つながるドカーンの点をもらう子。神さま・大はにわ・乗り物・ロボ・コーチは nil）
		flights[victim] = { token = token, hrp = hrp, dir = fly.dir, speed = fly.speed, t0 = os.clock(), lastSet = fly.speed, att = att, force = force, spin = fly.spin, spinFor = fly.spinFor or 0, rollSpin = fly.rollSpin or 0, by = fly.by }
		if fly.spin then
			hrp.AssemblyAngularVelocity = fly.spin
		end
	end
	task.delay(stun or C.KB_STUN, function()
		if knockToken[victim] ~= token then
			return -- あとの攻撃で上書きされた。そちらが戻す
		end
		endFlight(victim, "all") -- P2-FLY-002: まだ飛んでいたら、残った速さを前と同じ大きさにもどして返す
		if humanoid.Parent then
			humanoid.PlatformStand = false
			-- TOWN-VEHICLE-SIZE-002: ころがったあと、サーバーが持ったまま起き上がらせる（本人へ返すと、ねたまま 3 秒ほど動けなかった）。
			-- getUp 秒たっても横になっていたら、その場でまっすぐ立たせて（向きはそのまま）から返す
			if fly and fly.getUp and humanoid.Health > 0 then
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
				local t0 = os.clock()
				while os.clock() - t0 < fly.getUp and hrp.Parent and knockToken[victim] == token and hrp.CFrame.UpVector.Y < 0.97 do
					task.wait()
				end
				if knockToken[victim] ~= token then
					return -- 起き上がる間に、またふっとばされた。そちらが戻す
				end
				-- 本人へ返す前に、まっすぐ（かたむき 0）にして回るのを止める。少しでもかたむいて回っていると、
				-- 本人の Humanoid が「たおれた」（FallingDown）にして、さらに 3 秒ねたままだった（Studio で確認）
				if Q then
					-- P2-FLY-002（Codex P2）: 待ったあとの体をもう一度確かめ、屋根の下では立たせない（技のふっとびと同じ standUp）
					if hrp.Parent and humanoid.Parent and humanoid.Health > 0 and not hrp.Anchored then
						standUp(hrp, humanoid, fly.dir)
					end
				elseif hrp.Parent then
					local up = hrp.CFrame.UpVector.Y
					local look = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
					if look.Magnitude < 0.05 then
						look = fly.dir
					end
					local pos = hrp.Position + Vector3.new(0, if up < 0.9 then 1 else 0, 0)
					hrp.CFrame = CFrame.lookAt(pos, pos + look.Unit)
					hrp.AssemblyAngularVelocity = Vector3.zero
				end
			elseif fly and Q and Q.STAND and humanoid.Health > 0 and hrp.Parent and not hrp.Anchored and not (onMat[victim] and matBounds(hrp.Position, 0) == false) then
				-- （リングの戦いで、マットのふちの外へ出ている体は立たせない: リングとかべのすき間へ落ちる・リングアウトになる動きを
				-- 前と同じにする。Studio 4 回目: かべのあるふちで、前よりリングアウトしにくかった）
				-- P2-FLY-002: 技でふっとんだあと。体がかたむいていたら、その場でまっすぐ立たせてから返す（向きと速さはそのまま）。
				-- かたむいたまま返すと、本人の Humanoid が起き上がるまで動けない（たおれると 3 秒ほど・Studio で確認）
				standUp(hrp, humanoid, fly.dir)
			end
			endFlyMotion(victim)
		end
		if isRealPlayer(victim) and hrp.Parent and victim.Parent then
			pcall(function()
				hrp:SetNetworkOwner(victim)
			end)
		end
	end)
end

-- 当たったときの小さなきらきら（見た目だけ・テクスチャは Roblox 標準）
local function burst(position)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.Position = position
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.3, 0.5)
	emitter.Speed = NumberRange.new(10, 18)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 0) })
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 235, 120), Color3.fromRGB(255, 150, 70))
	emitter.LightEmission = 0.8
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Parent = part
	part.Parent = Workspace
	emitter:Emit(12)
	task.delay(0.8, function()
		part:Destroy()
	end)
end

-- P2-COMBO-001: コンビの最後の技が当たった。見た目と記録だけ（強さは変えない）。combo はサーバーが決めた ComboBook の行。
-- 号令と名前は当てた本人にだけ送る。光は場所と色だけを全員に送る（だれのコンビか・名前・id は送らない）
local function comboLanded(attacker, combo, gesture)
	-- はじめて当てたコンビは、すぐにノート（メモリ）へのせる。DataStore への書き込みは今ある保存の流れ（自動保存・退出時）に乗る。
	-- 保存データを読めなかった回は、のせない（isNew = false ＝「のったよ」「発見！」を出さない）
	local isNew = PlayerData.addCombo(attacker, combo.id)
	markGood(attacker, "combo") -- P2-GOODPOINT-001: この試合でコンビがつながった（はじめてかどうかは問わない）
	if isNew then
		local s = statsOf(attacker)
		s.newCombo = s.newCombo or combo.id -- この試合ではじめて当てたコンビ（結果の画面の 1 行に使う。1 つ目だけ）
	end
	local firstSecret = isNew and combo.secret
	fireEvent(attacker, "combo", {
		name = combo.name,
		call = combo.call,
		first = isNew, -- はじめて当てた
		secret = firstSecret, -- ひみつのコンビをはじめて当てた（2 回目からは、ふつうの号令）
	})
	-- はじめてノートにのったときだけ、ノートの場所を知らせる（1 回だけ。号令を読むあいだを空けてから）
	if isNew and PlayerData.comboCount(attacker) == 1 then
		task.delay(1.5, function()
			if attacker.Parent then
				notice(attacker, K.TEXT.note_added)
			end
		end)
	end
	local char = attacker.Character
	local limb = char and (char:FindFirstChild(Config.SMASH.FINISH.LIMB[gesture] or "") or char:FindFirstChild("HumanoidRootPart"))
	if limb and limb:IsA("BasePart") then
		Remotes.CombatEvent:FireAllClients("comboLight", { position = limb.Position, gold = firstSecret })
	end
end

-- special: 必殺技の発なら { job = JobBook の行, token = 番号 }。必殺技の発は、記録・コンビ・かけ声・ゲージ・コーチのお題に入れない（手で当てた記録を安くしない）
local function applyHit(attacker, victim, technique, attackerPos, victimPos, gesture, combo, special)
	local now = os.clock()
	local s = liveStats(victim) -- TOWN-002: 街のモンコンの人は街の成績（ジムの順位に入れない）
	-- P2-RECORD-001: 当てた見た目の技を覚える（本物のプレイヤーだけ。gesture は受け付けのときに許可リストで確かめた id）
	-- TOWN-002: 街で当てた技は、ジムの試合の記録に入れない（Codex PR #36 P2）
	if gesture and not special and isRealPlayer(attacker) and not streetActive(attacker) then
		statsOf(attacker).landed[gesture] = true
	end
	-- P2-GOODPOINT-001: 当てた事実の印（手で当てた技だけ。区分・空中・今月の技・リングアウトのあと）
	if gesture and not special and isRealPlayer(attacker) then
		local class = CombatMotionConfig.CLASS_OF[gesture]
		markGood(attacker, "hit")
		markGood(attacker, class == "jab" and "punch" or "kick")
		local monthly = SmashCombatService.monthlyMoveHook and SmashCombatService.monthlyMoveHook()
		if monthly and monthly == gesture then
			markGood(attacker, "monthly")
		end
		local ahrp, ahum = rootOf(attacker)
		local st = ahum and ahum:GetState()
		if ahum and ahum.FloorMaterial == Enum.Material.Air and not ahum.PlatformStand
			and st ~= Enum.HumanoidStateType.Swimming and st ~= Enum.HumanoidStateType.Climbing and ahrp then
			markGood(attacker, "air")
		end
		local as = stats[attacker]
		if as and as.gp and as.gp.wasOut then
			markGood(attacker, "comeback")
		end
	end
	-- TOWN-REAL1X-002: 実寸の街の街のモンコンの子どうしは HP（StreetFightService が数える）。ゲージのかわりに 100 − HP をふっとびに使う
	local hpRes = nil
	if hpVictim(victim) and isRealPlayer(attacker) then
		hpRes = street.hpHit(attacker, victim, technique)
	end
	if hpRes then
		s.hp = hpRes.hp
		s.gauge = hpRes.gauge
	else
		s.gauge = math.min(C.MAX_GAUGE, s.gauge + C.DAMAGE[technique])
	end
	s.bumps = (s.bumps or 0) + 1

	local dir = flat(victimPos - attackerPos)
	dir = dir.Magnitude > 0.01 and dir.Unit or Vector3.zAxis
	-- 凍結: KB * (1 + gauge/100)。ゲージは今回のダメージを足したあとの値（凍結仕様はヒット前後を書いていない。人間が決めたらここだけ直す）
	-- GYM-105: 街のモンコンの人には街の倍率を使う（ジムのリングを図面の広さに戻しても、街は変わらない）
	-- P2-FLY-001: power はこの式のまま、街の「強くふっとばされた」の数え方にだけ使う。実際に飛ぶ強さは下の FLY の式（ゲージで大きくのびる）
	local town = streetActive(victim)
	local scale = if town then C.KB_SCALE_TOWN else C.KB_SCALE
	local power = C.KB[technique] * scale * (1 + s.gauge / 100)
	if F.ENABLED then
		local g = s.gauge / 100
		local dist = C.KB[technique] * F.DIST_PER_KB * (1 + g) * (1 + F.GROW * g) * (if town then F.TOWN_RATIO else 1)
		dist = math.min(F.DIST_MAX, dist * (if hpRes then hpRes.ratio else 1)) -- TOWN-REAL1X-002: 攻め ÷ 守り（1.3 まで）
		local speed = math.sqrt(2 * F.DECEL * dist) -- 前の速さ（上向きの速さを決めるのに使う。実際の速さは flyFor）
		local up = math.min(if town then F.UP_MAX_TOWN else F.UP_MAX, F.UP_BASE + F.UP_RATIO * speed)
		if not (hpRes and (hpRes.down or hpRes.wobble)) then -- TOWN-REAL1X-002: ひと休み・よろけの子は飛ばさない
			local velocity, stun, fly = flyFor(victim, dir, dist, up)
			if isRealPlayer(attacker) and attacker ~= victim then
				fly.by = attacker -- SMASH-CHAIN-001: 飛ばした子（点をもらう子）
			end
			launch(victim, velocity, stun, fly)
		end
	else
		launch(victim, dir * power + Vector3.new(0, C.KB_UP * power, 0))
	end
	-- TOWN-002: 街のモンコンの人は、強くふっとばされた回数を数える（リングアウトの代わり）
	-- TOWN-SPAR-001: スパーの組の 2 人は、スパーの数だけを数える（街のモンコンの「3 回で外れる」には数えない）
	if townPair[victim] ~= nil then
		for _, fn in ipairs(townLaunchers) do
			fn(victim, power)
		end
	elseif street and street.isActive(victim) and not hpRes then -- TOWN-REAL1X-002: HP の戦いでは「3 回で外れる」を数えない
		street.onLaunched(victim, power)
	end

	-- gesture: 当てた見た目の技（P2-HILITE-001）。special: 必殺技の発なら、そのジョブの id（きめ技フラッシュの名前に使う・P2-JOB-001）
	lastHitBy[victim] = { attacker = attacker, t = now, gesture = gesture, special = special and special.job.id or nil }
	clearCombo(victim) -- P2-COMBO-001: ふっとばされた子の並びは空にする
	-- P2-COMBO-001: この攻撃で終わる並びがコンビなら「当たった」。数えるのはジムの戦いだけ（街は数えない＝「当てた技の印」と同じ分け方）
	-- 試合・練習が動いていて、その子が出ている人のときだけ（結果の画面のあいだの打ち合いは数えない。Codex PR #55 P2）
	local canCount = SmashCombatService.canCountComboHook
	if combo and isRealPlayer(attacker) and not streetActive(attacker) and canCount and canCount(attacker) then
		comboLanded(attacker, combo, gesture)
	end
	-- TOWN-004: 街の戦いで当てた技が「その地区の技」なら、かけ声と光（見た目と記録だけ。強さは変えない）。
	-- gesture は受け付けのときに許可リストで確かめた id。地区はサーバーが当てた子の位置から決める
	-- TOWN-GODS-001（総攻撃）: 神さまとの総攻撃のあいだは数えない（かけ声の記録は保存されるので。総攻撃は何も保存しない・Codex #281 P2）
	if gesture and not special and isRealPlayer(attacker) and streetActive(attacker) and townGroup[attacker] == nil then
		DistrictCallService.onMove(attacker, gesture)
	end
	immuneUntil[victim] = now + C.HIT_IMMUNE
	burst(victimPos + Vector3.new(0, 1, 0))
	-- 当たった人ののけぞり（見た目だけ・P1-MOTION-002）。スマッシュは大きく。プレイヤーは各クライアントが、コーチはサーバーが再生する（BodyMotion.play）
	if victim.Character then
		BodyMotion.play(victim.Character, technique == "smashKick" and "hitHeavy" or "hitLight")
	end
	sendStats(victim)
	-- TOWN-REAL1X-002: 相手の HP（自分の画面で相手の頭の上に 5 秒出す。名前は送らない）
	fireEvent(attacker, "hit", { technique = technique, foe = if hpRes then victim.Character else nil, foeHp = if hpRes then hpRes.hp else nil })
	-- P2-HITFEEL-001: 当たった場所と体を全員に知らせる（見た目だけ。だれが当てたか・名前・技の id は送らない）
	if Config.SMASH.HITFEEL.ENABLED then
		Remotes.CombatEvent:FireAllClients("hitFlash", { position = victimPos, target = victim.Character, heavy = technique == "smashKick" })
	end
	-- P2-WAZA-001: 有効な命中を試合へ知らせる（コーチのお題の判定に使う）。hooks はこの下で作るので、表の項目で受ける
	local onHit = SmashCombatService.onHitHook
	if onHit and not special then -- P2-JOB-001: 必殺技の発はコーチのお題に数えない（Codex 設計レビュー P2「クリアしたのに印なし」）
		onHit(attacker, victim, gesture)
	end
	-- P2-TRIAL-001: チャレンジ戦の「だけ」の判定用。必殺技の発もふくめて、すべての有効な命中を知らせる（Codex PR #91 P2）
	local onAnyHit = SmashCombatService.onAnyHitHook
	if onAnyHit then
		onAnyHit(attacker, victim, gesture, special ~= nil)
	end
	if townPair[attacker] == victim or (townGroup[attacker] ~= nil and townGroup[attacker][victim] == true) then
		for _, fn in ipairs(townHitters) do
			fn(attacker, victim, gesture) -- TOWN-SPAR-001: コーチのガード（同じ技 2 回）
		end
	elseif wanderers[victim] and townPair[victim] == nil and #wandererHooks > 0 and isRealPlayer(attacker) then
		wandererStruck(attacker, victim, gesture) -- TOWN-GODS-001: 歩いている神さまをたたいた
	end
end

-- P2-GUARD-001: その技を victim のガードが前で受け止めるか（ガード中・技が正面から来た）
local function guardStops(victim, attackerPos, victimPos)
	if not G.ENABLED or guarding[victim] == nil then
		return false
	end
	local vhrp = rootOf(victim)
	if not vhrp then
		return false
	end
	local look = flat(vhrp.CFrame.LookVector)
	local toAttacker = flat(attackerPos - victimPos)
	if look.Magnitude < 0.01 or toAttacker.Magnitude < 0.01 then
		return true -- 重なるほど近い・向きが分からない: ガードしている子を守る側にたおす
	end
	return look.Unit:Dot(toAttacker.Unit) >= G.FRONT_DOT
end

-- P2-GUARD-001: ガードで止めた。ゲージ・ふっとび・コンビ・必殺ゲージ・お題・当てた技の印は動かさない（当たっていないと数える）。
-- ハイキック（smashKick 区分）なら、その 1 発は止めたうえで、ガードがはじかれる（BREAK_SECONDS のあいだガードできない）。
-- 場所と「はじかれたか」だけを全員に送る（だれか・名前は送らない）
local function blockHit(attacker, victim, technique, victimPos)
	local now = os.clock()
	-- 止めたときは、当たったときの「少しの間 当たらない」（immuneUntil）を付けない。
	-- 付けると、3〜4 人の試合で、別の子の後ろ・横からの技まで止まってしまう（Codex PR #85 P2。後ろ・横からはふせげない＝FR-2C.14）
	local broken = technique == "smashKick"
	if broken then
		endGuard(victim)
		guardBrokenUntil[victim] = now + G.BREAK_SECONDS
		notice(victim, G.TEXT.broken)
	end
	if victim.Character then
		BodyMotion.play(victim.Character, "hitLight") -- 小さくのけぞる（見た目だけ）
	end
	if not isRealPlayer(victim) then
		endGuard(victim) -- P2-SPAR-001: スパーのコーチのガードは「次の 1 発を止める」だけ
	end
	markGood(victim, "guard") -- P2-GOODPOINT-001: 止めた側の印（はじかれても、止めた 1 発は数える）
	Remotes.CombatEvent:FireAllClients("guardBlock", { position = victimPos, target = victim.Character, broken = broken })
	fireEvent(attacker, "blocked", { broken = broken })
end

-- P2-GUARD-001: ガードの意図（Remotes.Guard）。する: モンコンを着けていて、動けて、ふっとんでいない・必殺技の最中でない・はじかれた直後でないとき
function SmashCombatService.setGuard(player, on)
	if not G.ENABLED or not isRealPlayer(player) then
		return
	end
	if not on then
		endGuard(player)
		return
	end
	pendingAttack[player] = nil -- FEEL-002: ガードを押したら、予約していた技は出さない（クライアントの先行入力と同じ）
	if guarding[player] ~= nil or specialRunning[player] then
		return
	end
	if (guardBrokenUntil[player] or 0) > os.clock() then
		return
	end
	if not (FightReadyService.isReady(player) or streetActive(player)) then
		return
	end
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or humanoid.PlatformStand then
		return -- ふっとんでいる最中はガードできない
	end
	-- ONBOARD-EARLY-001（Codex A1 P1）: 体の大きさが変わっている間・止められている間は、歩く速さが 0。ここで覚えると、ガードをといたあとも歩けない
	local root = char:FindFirstChild("HumanoidRootPart")
	if player:GetAttribute("BodySizing") == true or (root and root:IsA("BasePart") and root.Anchored) then
		return
	end
	guarding[player] = humanoid.WalkSpeed
	humanoid.WalkSpeed = humanoid.WalkSpeed * G.WALK_RATIO
	player:SetAttribute("Guarding", true) -- クライアントの見た目（体のふちの色）用。真実はサーバーの guarding
end

-- P2-SPAR-001: スパーのコーチ（本物の Player でない代役）のガード。前から来た技を止める（guardStops と同じ決まり）。歩く速さは変えない
function SmashCombatService.setCoachGuard(fighter, on)
	if isRealPlayer(fighter) or not G.ENABLED then
		return
	end
	if on then
		guarding[fighter] = 0
	else
		guarding[fighter] = nil
	end
end

function SmashCombatService.isGuarding(player)
	return guarding[player] ~= nil
end

-- 技を出せるか: ジムのモンコン（FightReady）か、街のモンコン（TOWN-002）
local function ready(player)
	return FightReadyService.isReady(player) or streetActive(player)
end

-- 当たる相手の一覧。街のモンコンの人は街のモンコンの人どうしだけ（ジムの試合の人とは混ざらない）
local function opponentsOf(attacker)
	-- TOWN-GODS-001（総攻撃）: 神さまの組の子は、組の神さまだけ（近い順）。ほかの子・組でない神さまには当たらない
	local group = townGroup[attacker]
	if group then
		local list = {}
		for god in pairs(group) do
			if townPair[god] == attacker and not untouchable[god] then
				table.insert(list, god)
			end
		end
		local ahrp = rootOf(attacker)
		local function distOf(god)
			local g = rootOf(god)
			return (ahrp and g) and (g.Position - ahrp.Position).Magnitude or math.huge
		end
		table.sort(list, function(x, y)
			local dx, dy = distOf(x), distOf(y)
			if dx ~= dy then
				return dx < dy
			end
			return x.Name < y.Name
		end)
		return list
	end
	-- TOWN-GODS-001（総攻撃）: 順番待ちの神さまは、だれにも当てない（合図・技を出したあとに順番待ちへ回ったときも・Codex #281 P2）
	if townWaiting[attacker] then
		return {}
	end
	-- TOWN-SPAR-001: スパーの組の人は、相手 1 人だけ。ほかの街のモンコンの子は、組の 2 人に当てられない
	local partner = townPair[attacker]
	if partner then
		return { partner }
	end
	-- TOWN-GODS-001: 組になっていない神さまは、だれにも当てない（勝負が終わったあとに残った技が、ほかの子に当たらないように。Codex #279 P1）
	if wanderers[attacker] then
		return {}
	end
	if streetActive(attacker) then
		local list = {}
		if street then
			for _, p in ipairs(street.players()) do
				if townPair[p] == nil then
					table.insert(list, p)
				end
			end
		end
		-- TOWN-GODS-001: 組になっていない神さまにも当たる（たたくのは本物の子だけ。神さまどうしは当てない）
		if isRealPlayer(attacker) and #wandererHooks > 0 then
			-- 1 発で勝負が始まるのは 1 体だけなので、近い神さまから順に（同じ地区に 2〜3 体いるとき、向いている神さまと勝負する・Codex #280 P2）
			local gods = {}
			for god in pairs(wanderers) do
				if townPair[god] == nil and wandererCanHit(attacker, god) then
					table.insert(gods, god)
				end
			end
			local ahrp = rootOf(attacker)
			local function distOf(god)
				local g = rootOf(god)
				return (ahrp and g) and (g.Position - ahrp.Position).Magnitude or math.huge
			end
			table.sort(gods, function(x, y)
				local dx, dy = distOf(x), distOf(y)
				if dx ~= dy then
					return dx < dy
				end
				return x.Name < y.Name
			end)
			for _, god in ipairs(gods) do
				table.insert(list, god)
			end
		end
		return list
	end
	return FightReadyService.readyPlayers()
end

-- TOWN-GODS-004: 大きくした体（Model:ScaleTo で 1 より大きい・街の神さま）の根は、ふつうの体より高い。
-- その高さの分だけ、当たる高さの差（C.VERTICAL）を広げる。ふつうの大きさの体は 0（今までどおり）
local function tallExtra(model)
	if not model then
		return 0
	end
	local s = model:GetScale()
	if s <= 1.001 then
		return 0
	end
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not (root and humanoid) then
		return 0
	end
	return (humanoid.HipHeight + root.Size.Y / 2) * (1 - 1 / s)
end

-- TOWN-GODS-005: 大きくした体の、横にふえた分（studs）。toward（水平の向き）から見た体のはしまでの長さのうち、
-- 大きくしたことでふえた分。届く距離（C.REACH・中心どうし）にこの分を足す。前は足さなかったので、子が 4 発目で 5 倍になった
-- 神さまの、見えている体のはしに技を出しても中心まで遠くて当たらず、5 発目が決まらなかった（全員倒したのに終わらない）。ふつうの大きさの体は 0
function SmashCombatService.wideExtra(model, toward)
	if not model then
		return 0
	end
	local s = model:GetScale()
	if s <= 1.001 then
		return 0
	end
	local cf, size = model:GetBoundingBox()
	local a, b = size.X / 2, size.Z / 2
	local u = toward and cf:VectorToObjectSpace(Vector3.new(toward.X, 0, toward.Z)) or Vector3.zero
	local ux, uz = math.abs(u.X), math.abs(u.Z)
	local edge
	if ux + uz < 1e-3 then
		edge = math.min(a, b)
	else
		local m = u.Magnitude
		ux, uz = ux / m, uz / m
		edge = math.min(if ux > 1e-3 then a / ux else math.huge, if uz > 1e-3 then b / uz else math.huge)
	end
	return edge * (1 - 1 / s)
end

-- 当たりを確かめる（動きに合わせた少しあと）。当たる相手は全員（1 回ずつ）
local function resolveHit(attacker, technique, gesture, combo, special)
	if not ready(attacker) then
		return -- 動きの間にモンコンを外していたら当てない
	end
	local inStreet = streetActive(attacker)
	if not inStreet and not onMat[attacker] then
		return -- マットの外（リングの脇）からは当てられない。リングアウトのない安全地帯にしない（街ではリングが無いので見ない）
	end
	local hrp = rootOf(attacker)
	if not hrp then
		return
	end
	local look = flat(hrp.CFrame.LookVector)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	local now = os.clock()
	local landedAny = false
	for _, victim in ipairs(opponentsOf(attacker)) do
		local hpOk = not hpVictim(victim) or street.canHit(attacker, victim) -- TOWN-REAL1X-002: ひと休み・もどった直後・守りの子には当てない
		if victim ~= attacker and hpOk and (inStreet or onMat[victim]) and (immuneUntil[victim] or 0) <= now then
			local vhrp = rootOf(victim)
			if vhrp then
				local d = vhrp.Position - hrp.Position
				local dist = flat(d).Magnitude
				local wide = SmashCombatService.wideExtra(victim.Character, -d) + SmashCombatService.wideExtra(attacker.Character, d) -- TOWN-GODS-005
				local reach = C.REACH[technique]
				if hpVictim(victim) and attacker.Character then
					-- TOWN-REAL1X-002: 技のとどく距離 = REACH × 打つ子の大きさ ＋ 相手の体のふえた分（試作 FightService と同じ考え）
					reach = C.REACH[technique] * attacker.Character:GetScale()
					wide = SmashCombatService.wideExtra(victim.Character, -d)
				end
				if dist <= reach + wide and math.abs(d.Y) <= C.VERTICAL + tallExtra(victim.Character) + tallExtra(attacker.Character) then
					if dist < 0.5 or flat(d).Unit:Dot(look) >= C.CONE_DOT then
						if guardStops(victim, hrp.Position, vhrp.Position) then
							blockHit(attacker, victim, technique, vhrp.Position) -- P2-GUARD-001: 当たっていない（ゲージ・コンビ・必殺ゲージに数えない）
							if hpVictim(victim) and isRealPlayer(attacker) and street.blocked then
								street.blocked(attacker, victim) -- PEACE-GIANT-001: 13 倍の時間を数えるかどうかだけに使う
							end
						else
							local pairBefore = townPair[attacker]
							applyHit(attacker, victim, technique, hrp.Position, vhrp.Position, gesture, combo, special)
							combo = nil -- P2-COMBO-001: 1 回の攻撃で 2 人に当たっても、コンビは 1 回だけ
							landedAny = true
							if townPair[attacker] ~= pairBefore then
								break -- TOWN-GODS-001: この 1 発で神さまとの勝負が始まった。同じ技で、ほかの相手には当てない（Codex #279 P1）
							end
						end
					end
				end
			end
		end
	end
	-- P2-JOB-001: 手の技が当たったら必殺ゲージ +1（1 回の攻撃で 2 人に当たっても +1。本物のプレイヤーだけ・必殺技の発は数えない・
	-- ジョブに合った技だけ＝JobBook.fills）
	if landedAny and J.ENABLED and not special and isRealPlayer(attacker) then
		local job = jobOf(attacker)
		local before = charge[attacker] or 0
		if before < job.charge and JobBook.fills(job, gesture) then
			charge[attacker] = before + 1
			sendCharge(attacker)
		end
	end
end

-- いちばん近い相手がすぐそばにいるなら、そちらを向く（スマホでも当てやすいように）
local function aimAssist(attacker, technique)
	local hrp = rootOf(attacker)
	if not hrp then
		return
	end
	local best, bestDist = nil, C.REACH[technique] * C.AIM_ASSIST
	for _, other in ipairs(opponentsOf(attacker)) do
		if other ~= attacker then
			local ohrp = rootOf(other)
			if ohrp then
				local d = ohrp.Position - hrp.Position
				local dist = flat(d).Magnitude - SmashCombatService.wideExtra(other.Character, -d) -- TOWN-GODS-005: 大きい神さまは体のはしから
				if dist < bestDist then
					best, bestDist = ohrp, dist
				end
			end
		end
	end
	if best and attacker.Character then
		BodyMotion.faceToward(attacker.Character, best.Position)
	end
end

-- 技を 1 つ出す（冷却・状態の確かめは呼ぶ側）。special は必殺技の発ならそのジョブ（P2-JOB-001）
-- 技をふったとき（当たりの確かめと同じ時）に呼ぶ関数（TOWN-015 の街を吹っ飛ばす）。人への当たりとは関係しない
local swingListeners = {}
function SmashCombatService.onSwing(fn)
	table.insert(swingListeners, fn)
end

-- 技を受け付けたその時に呼ぶ関数。当たり・強さとは関係しない（P2-MONGKOL-001 で作った。P2-MONGKOL-002 でモンコンは着けたままになり、今は使う所なし）
local attackListeners = {}
function SmashCombatService.onAttack(fn)
	table.insert(attackListeners, fn)
end

local function perform(attacker, technique, shown, now, special, easy)
	lastAttack[attacker] = now
	lastTech[attacker] = technique
	lastExtra[attacker] = giantWindup(attacker) -- P2-RAPID-002: 下の当たりの遅れと同じ値
	if isRealPlayer(attacker) then
		for _, fn in ipairs(attackListeners) do
			local ok, err = pcall(fn, attacker)
			if not ok then
				warn("[SmashCombatService] onAttack: " .. tostring(err))
			end
		end
	end
	aimAssist(attacker, technique)
	-- P2-COMBO-001: 受け付けた技だけを並びに足す（街の戦い・必殺技の発は数えない）。この技で終わるコンビを、当たりの確かめまで持っておく
	-- P2-EASY-001: かんたん操作の技も数えない（並びを空にする。ふだんのボタンとまぜてコンビにならないように）
	local combo = nil
	if easy then
		clearCombo(attacker)
	elseif not special and not streetActive(attacker) then
		combo = pushCombo(attacker, shown, now)
	end
	if attacker.Character then
		BodyMotion.play(attacker.Character, shown)
	end
	-- TOWN-SMASH-TIMING-001（Ryota 2026-12-14「建物がふっとぶタイミングが遅いので…当たった瞬間に吹っ飛んでいくように」）:
	-- 街の建物・乗り物（swingListeners）は、こぶしや足が届く見た目の瞬間（WINDUP）に知らせる。
	-- 13 倍の出始めのおそさ（GIANT_WINDUP）は人との戦いで相手がよけるための待ちなので、人への当たり（resolveHit）だけにかける
	-- （前は建物にも 0.45 秒かかり、こぶしが当たってから約 0.5 秒あとに飛んでいた）
	local extra = giantWindup(attacker)
	-- GODS-CROWD-001: 技を受け付けた時の体と、その時の体の場所（聞く側が、当たりの時に体が入れかわっていないか・
	-- 受け付けた時に街の中だったかを見られるように 3 つ目・4 つ目に渡す。ほかの聞き手は 2 つしか読まないので変わらない）
	local body = attacker.Character
	local bodyRoot = body and body:FindFirstChild("HumanoidRootPart")
	local acceptedAt: Vector3? = if bodyRoot and bodyRoot:IsA("BasePart") then bodyRoot.Position else nil
	local function swingNow()
		if special and specialToken[attacker] ~= special.token then
			return
		end
		if attacker.Parent and isRealPlayer(attacker) then
			for _, fn in ipairs(swingListeners) do
				task.spawn(fn, attacker, technique, body, acceptedAt)
			end
		end
	end
	if extra > 0 then
		task.delay(C.WINDUP[technique], swingNow)
	end
	task.delay(C.WINDUP[technique] + extra, function() -- TOWN-REAL1X-002: 13 倍は出始めがおそい
		if special and specialToken[attacker] ~= special.token then
			return -- P2-JOB-001: 当たりの確かめまでに、その必殺技が止められた（ふっとばされた・モンコン OFF など）。古い発は当てない
		end
		if attacker.Parent or not isRealPlayer(attacker) then
			-- サンドバッグ（リングの外の設備）は、モンコンを着けていれば技で揺れる（見た目だけ・ゲージや試合には関係しない）
			if isRealPlayer(attacker) and ready(attacker) then
				GymArena.strikeBags(attacker, C.REACH[technique], C.CONE_DOT)
			end
			resolveHit(attacker, technique, shown, combo, special)
			if extra <= 0 then
				swingNow()
			end
		end
	end)
end

local function canAct(attacker)
	if not ready(attacker) then
		return false
	end
	local hrp, humanoid = rootOf(attacker)
	return hrp ~= nil and humanoid ~= nil and humanoid.Health > 0
end

-- 技を出す（検証は呼ぶ側。ここは冷却だけ見る）。gesture は見た目の技（検証済み・nil なら既定）。戻り値: 受け付けたか
-- FEEL-002: 本物のプレイヤーの技が、間（gap）の終わりより GRACE 秒以内だけ早く届いたときは捨てずに予約し、間がちょうど終わった時に
-- もう一度ここを通して出す（通信のおくれのゆれで、クライアントでは間に合っていた技が 1 発消えないように）。間そのものは短くならない。
-- 予約は 1 人 1 つだけ（あとから来た早すぎる技は今までどおり捨てる）。ガードを始めた・モンコンを外した・退出したら、予約した技は出ない
local GRACE = (C.RAPID and C.RAPID.GRACE) or 0
function SmashCombatService.attack(attacker, technique, gesture, easy, fromPending)
	if C.DAMAGE[technique] == nil then
		return false
	end
	if specialRunning[attacker] then
		return false -- P2-JOB-001: 必殺技を出している最中は、手の攻撃を受け付けない
	end
	if not canAct(attacker) then
		return false
	end
	local now = os.clock()
	-- P2-RAPID-001: 本物のプレイヤーの手の技は、連発できる短い間（SizeRules.attackGap・クライアントの SmashHud と同じ式）。
	-- コーチの人形（本物のプレイヤーでない）は前と同じ COOLDOWN
	local street = HPF ~= nil and isRealPlayer(attacker) and streetActive(attacker)
	local gymRapid = if isRealPlayer(attacker) then C.RAPID else nil
	local gap = SizeRules.attackGap(technique, C.COOLDOWN[technique], attacker.Character, HPF, street, gymRapid)
	-- P2-RAPID-002（Codex P1）: 前の技の当たりより先に当たる間では受けない（強い技が、あとの弱い技に消されないように・クライアントも同じ式）
	gap = math.max(gap, SizeRules.orderGap(lastTech[attacker], technique, C.WINDUP, (C.RAPID and C.RAPID.ORDER_PAD) or 0.03, lastExtra[attacker], giantWindup(attacker)))
	if lastAttack[attacker] and now - lastAttack[attacker] < gap then
		local wait = gap - (now - lastAttack[attacker])
		if not fromPending and GRACE > 0 and wait <= GRACE and isRealPlayer(attacker) and pendingAttack[attacker] == nil then
			-- FEEL-002（Codex A1）: 予約した時の体・ふっとびの番号・モンコンの種類をおぼえ、出す時に 1 つでも変わっていたら出さない
			-- （予約の間にふっとばされた・出直した・ジムと街のモンコンが入れかわった）
			local token = {}
			local char, knock = attacker.Character, knockToken[attacker]
			local gymReady, streetReady = FightReadyService.isReady(attacker), streetActive(attacker)
			pendingAttack[attacker] = token
			task.delay(wait + 0.001, function()
				if pendingAttack[attacker] ~= token then
					return -- ガード・ふっとび・モンコンを外したなどで取り消された
				end
				pendingAttack[attacker] = nil
				if attacker.Character ~= char or knockToken[attacker] ~= knock then
					return
				end
				if FightReadyService.isReady(attacker) ~= gymReady or streetActive(attacker) ~= streetReady then
					return
				end
				if attacker.Parent then
					SmashCombatService.attack(attacker, technique, gesture, easy, true) -- 決まりはもう一度ぜんぶ見る（もう予約はしない）
				end
			end)
			return true
		end
		return false
	end
	pendingAttack[attacker] = nil
	endGuard(attacker) -- P2-GUARD-001: 技を出すとガードはとける
	perform(attacker, technique, gesture or CombatMotionConfig.DEFAULT_GESTURE[technique], now, nil, easy == true)
	return true
end

-- FEEL-002（Codex A2 P2）: 少し早く届いた技の予約を取り消す（街のモンコンの着け外しなど、ほかのサービスから呼ぶ）
function SmashCombatService.cancelPending(player)
	pendingAttack[player] = nil
end

-- P2-JOB-001: 必殺技。ゲージが満タンなら 0 にして、ジョブの並びを 1 発ずつ出す（各発は今ある技とまったく同じ道・同じ凍結値）。
-- 次の発までの待ちは、次に出す技の区分の COOLDOWN（手でいちばん速く押したときと同じ間隔・同じ数え方）。
-- 途中でモンコンを外した・ふっとばされた・リングアウト・試合の切れ目・退出なら、そこで止める（specialToken が変わる）。戻り値: 受け付けたか
function SmashCombatService.special(attacker)
	if not J.ENABLED or not isRealPlayer(attacker) or specialRunning[attacker] then
		return false
	end
	local job = jobOf(attacker)
	if (charge[attacker] or 0) < job.charge then
		noticeLimited(attacker, J.TEXT.need_full)
		return false
	end
	if not canAct(attacker) then
		return false
	end
	local first = CombatMotionConfig.CLASS_OF[job.steps[1]]
	local now = os.clock()
	if lastAttack[attacker] and now - lastAttack[attacker] < C.COOLDOWN[first] then
		return false -- 前の技の間隔があいていない（手の技と同じ数え方）
	end
	charge[attacker] = 0
	sendCharge(attacker)
	endGuard(attacker) -- P2-GUARD-001: 必殺技を出すとガードはとける
	markGood(attacker, "special") -- P2-GOODPOINT-001: 必殺技を出せた（当たったかどうかは問わない＝文も「出せたね」）
	stopSpecial(attacker) -- 古い続きが残っていたら止める（番号を進める）
	local token = specialToken[attacker]
	local tag = { job = job, token = token } -- 各発に付ける印（どの必殺技の発か）
	specialRunning[attacker] = true
	-- 名前は出した子にだけ。光は位置と色だけを全員に（だれか・ジョブの id は送らない）
	fireEvent(attacker, "specialStart", { job = job.id })
	local hrp = rootOf(attacker)
	if hrp then
		Remotes.CombatEvent:FireAllClients("specialLight", { position = hrp.Position, color = job.color })
	end
	task.spawn(function()
		for i, gesture in ipairs(job.steps) do
			local technique = CombatMotionConfig.CLASS_OF[gesture]
			if i > 1 then
				-- 手の技と同じ数え方: 「次に出す技」の区分の COOLDOWN だけ、前の発からあける（Codex 設計レビュー P1。
				-- 前の発の間かくで待つと、ジャブのあとのハイキックが 0.35 秒で出て、手では出せない速さになる）
				task.wait(C.COOLDOWN[technique])
			end
			if specialToken[attacker] ~= token or attacker.Parent == nil or not canAct(attacker) then
				break
			end
			perform(attacker, technique, gesture, os.clock(), tag)
		end
		if specialToken[attacker] == token then
			specialRunning[attacker] = nil
		end
	end)
	return true
end

-- P2-JOB-001: 必殺ゲージを 0 にする（街のモンコンの着け外しなど、外から）
function SmashCombatService.resetCharge(player)
	resetCharge(player)
end

-- 確認用: 必殺ゲージの今の値
function SmashCombatService.chargeOf(player)
	return charge[player] or 0
end

-- 確認用（Studio の確認）: 必殺ゲージを満タンにする。サーバーの外からは呼べない
function SmashCombatService._fillCharge(player)
	charge[player] = jobOf(player).charge
	sendCharge(player)
end

-- 試合（SmashMatchService）との接続口。試合が無いとき（nil）は、これまでどおり単独で動く
local hooks = {} -- onEliminated(victim): ストック 0 の人。観戦席の位置（Vector3）を返す。返す人はストックを 0 のまま保つ

-- TOWN-002: 街のモンコン（StreetFightService）とつなぐ
function SmashCombatService.setStreet(s)
	street = s
end

-- TOWN-002: 街のモンコンのゲージとのこり（HUD の ●○）を書いて送る。gauge が nil ならそのまま。
-- 街の成績だけを書く（ジムの stats には触らない）。街のモンコンを着けている間に呼ぶ
-- maxStocks: のこりの点の枠の数（nil ならそのまま。はじめは C.STOCKS）
function SmashCombatService.setStreetStats(player, gauge, stocks, maxStocks)
	local s = streetStats[player]
	if not s then
		s = { gauge = 0, stocks = C.STOCKS }
		streetStats[player] = s
	end
	if gauge ~= nil then
		s.gauge = gauge
	end
	if maxStocks ~= nil then
		s.maxStocks = maxStocks
	end
	s.stocks = stocks
	s.hp = nil -- TOWN-REAL1X-002: のこりの数で数える間（スパー・神さま）は HP を出さない
	sendStats(player)
end

-- TOWN-002: 街のモンコンを外したとき。街の成績を消し、HUD をジムの成績に戻す（ジムの stats はそのまま）
function SmashCombatService.clearStreetStats(player)
	streetStats[player] = nil
	resetCharge(player) -- P2-JOB-001: 街のモンコンを外したら必殺ゲージも 0
	endGuard(player) -- P2-GUARD-001
	sendStats(player)
end

-- TOWN-REAL1X-002: 実寸の街のモンコンの HP を書いて送る（HUD は「HP 100」と帯）。ふっとびのゲージは 100 − HP
function SmashCombatService.setStreetHp(player, hp)
	local s = streetStats[player]
	if not s then
		s = { gauge = 0, stocks = C.STOCKS }
		streetStats[player] = s
	end
	s.hp = hp
	s.gauge = if HPF then HPF.HP - hp else 0
	s.stocks, s.maxStocks = 0, 0
	sendStats(player)
end

-- TOWN-REAL1X-002: 実寸の街のモンコンの今の HP（HP の戦いでないときは nil）。確かめ（3 人の Local Server）でも読む
function SmashCombatService.streetHpOf(player)
	local s = streetStats[player]
	return s and s.hp
end

-- TOWN-REAL1X-002: 街のスパー・神さまとの勝負の組に入っているか（その間は大きさを変えない）
function SmashCombatService.inTownPair(player)
	return townPair[player] ~= nil
end

-- RUSH-LINK-001（Codex A2 P1）: 街の 1 対 1・総攻撃の組ができた、その時に知らせる先（子だけ）
local pairHooks = {}
function SmashCombatService.onTownPair(fn)
	table.insert(pairHooks, fn)
end
local function firePair(kid)
	for _, fn in ipairs(pairHooks) do
		task.spawn(fn, kid)
	end
end

-- TOWN-SPAR-001: 街のスパーの組を作る・解く。コーチは本物の Player でない代役だけ
function SmashCombatService.setTownPair(kid, coach)
	if not isRealPlayer(kid) or isRealPlayer(coach) then
		return
	end
	townPair[kid], townPair[coach] = coach, kid
	townGp[kid] = {}
	streetStats[coach] = { gauge = 0, stocks = C.STOCKS }
	lastHitBy[kid], lastHitBy[coach] = nil, nil
	clearCombo(kid)
	firePair(kid)
end

function SmashCombatService.clearTownPair(kid)
	local coach = townPair[kid]
	townPair[kid] = nil
	townGp[kid] = nil
	if coach ~= nil and townPair[coach] == kid then
		townPair[coach] = nil
	end
	local group = townGroup[kid]
	townGroup[kid] = nil
	if group then
		for god in pairs(group) do
			townWaiting[god] = nil
			if townPair[god] == kid then
				townPair[god] = nil
			end
		end
	end
	if isRealPlayer(kid) then
		lastHitBy[kid] = nil
		endGuard(kid)
	end
end

-- TOWN-GODS-001（総攻撃）: 神さまの組に 1 体足す。はじめの 1 体で組を作る（子がほかの組に入っていたら何もしない）
function SmashCombatService.addTownGroup(kid, god)
	if not isRealPlayer(kid) or isRealPlayer(god) then
		return false
	end
	local group = townGroup[kid]
	if not group then
		if townPair[kid] ~= nil then
			return false -- 街のスパーなど、ほかの組の最中
		end
		group = {}
		townGroup[kid] = group
		townPair[kid] = god
		townGp[kid] = {}
		lastHitBy[kid] = nil
		clearCombo(kid)
		firePair(kid)
	end
	if townPair[god] ~= nil and townPair[god] ~= kid then
		return false -- ほかの子の組の神さま
	end
	group[god] = true
	townPair[god] = kid
	streetStats[god] = { gauge = 0, stocks = C.STOCKS }
	lastHitBy[god] = nil
	return true
end

-- 組から 1 体だけ外す（その神さまは「まいった」で休む）。子の印は、組が残っていれば残りの 1 体へ移す
function SmashCombatService.removeTownGroup(kid, god)
	local group = townGroup[kid]
	if not group or not group[god] then
		return
	end
	group[god] = nil
	townWaiting[god] = nil
	if townPair[god] == kid then
		townPair[god] = nil
	end
	if townPair[kid] == god then
		local other = next(group)
		townPair[kid] = other or god -- 最後の 1 体なら印は残す（組の終わりは clearTownPair）
	end
end

-- 総攻撃の順番待ち（true のあいだ、その神さまの技は当たらない）。組の神さまだけ
-- ROBOT-CHASE-001: 組の代役（ロボ）を、この間だけ技が当たらないようにする（体を固定して大ジャンプしている間。固定中はふっとばせないので）
function SmashCombatService.setUntouchable(fighter, on)
	if isRealPlayer(fighter) then
		return
	end
	untouchable[fighter] = if on then true else nil
end

function SmashCombatService.setTownWaiting(god, on)
	if isRealPlayer(god) or townPair[god] == nil then
		townWaiting[god] = nil
		return
	end
	townWaiting[god] = if on then true else nil
end

function SmashCombatService.inTownGroup(kid)
	return townGroup[kid] ~= nil
end

-- TOWN-SPAR-001: このスパーで数えた「よかった1つ」の印の写し
function SmashCombatService.townGood(kid)
	return table.clone(townGp[kid] or {})
end

function SmashCombatService.townPartner(fighter)
	return townPair[fighter]
end

-- 組の数え方の知らせ先を足す（TOWN-SPAR-001 と TOWN-GODS-001 がそれぞれ 1 回ずつ呼ぶ）
function SmashCombatService.setTownHooks(onLaunch, onHit)
	table.insert(townLaunchers, onLaunch)
	table.insert(townHitters, onHit)
end

-- TOWN-GODS-001: 歩いている神さまを登録する・消す（本物の Player でない代役だけ）
function SmashCombatService.setWanderer(fighter, on)
	if isRealPlayer(fighter) then
		return
	end
	wanderers[fighter] = if on then true else nil
end

-- TOWN-GODS-001 と TOWN-ROBOT-001 がそれぞれ 1 回ずつ呼ぶ（足していく）
function SmashCombatService.setWandererHook(fn, canHit)
	table.insert(wandererHooks, { struck = fn, canHit = canHit })
end

function SmashCombatService.setHooks(h)
	hooks = h or {}
end

-- 試合の始まり・参加（ゲージ・ストック・成績を はじめから）
function SmashCombatService.resetFighter(player)
	stats[player] = { gauge = 0, stocks = C.STOCKS, bumps = 0, ringouts = 0, landed = {} }
	lastHitBy[player], onMat[player] = nil, nil
	clearCombo(player) -- P2-COMBO-001: 試合の切れ目
	resetCharge(player) -- P2-JOB-001: 試合の切れ目は必殺ゲージも 0
	sendStats(player)
end

-- TOWN-ROBOT-001: ふっとびの続き（FlyFloat の力・PlatformStand・あとで戻す処理）をここで止める。
-- 体を固定する前・固定をとく前に呼ぶ（古い力が残ったまま物理にもどらないように）
function SmashCombatService.stopFlight(fighter)
	knockToken[fighter] = (knockToken[fighter] or 0) + 1 -- 動いている戻し処理を古くする
	endFlight(fighter)
	local hrp, humanoid = rootOf(fighter)
	if hrp then
		for _, child in ipairs(hrp:GetChildren()) do
			if child.Name == "FlyFloat" then
				child:Destroy()
			end
		end
		hrp.AssemblyLinearVelocity = Vector3.zero
	end
	if humanoid then
		humanoid.PlatformStand = false
	end
	endFlyMotion(fighter)
end

-- TOWN-VEHICLE-SIZE-001: 街の乗り物に当たった 1 倍の子を、dir（横の向き・単位）へ dist studs ほどふっとばす（上へ up studs/秒）。
-- 決めるのは TownSmashService（サーバーが乗り物の位置で当たりを決める）。ゲージ・HP・回数には数えない（ふっとぶだけ）。
-- 飛ぶ動きは技のふっとびと同じ launch（FLY の DECEL で止まる）。本物のプレイヤーだけ
-- TOWN-VEHICLE-SIZE-002: tumble（{ height, turns, side, roll, rollSpin, getUp, ceilGap, alt, wallCheck }）があれば、up のかわりに height studs まで
-- 山なりに上がり、空中で turns 回まわり（side = true なら横・ちがえば前）、着地して roll 秒ころがってから起き上がる（getUp 秒まで待つ）。
-- 上に天井（高架・屋根）があれば、その ceilGap studs 下までしか上がらない。飛ぶ向きの wallCheck studs 先までにかべがあれば、
-- alt の向き（あいているほう）へ飛ばす
local ceilParams = RaycastParams.new()
ceilParams.FilterType = Enum.RaycastFilterType.Exclude
ceilParams.RespectCanCollide = true
function SmashCombatService.bump(victim, dir: Vector3, dist: number, up: number, tumble: any?)
	if not isRealPlayer(victim) or dist <= 0 then
		return
	end
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	if flatDir.Magnitude < 0.01 then
		return
	end
	flatDir = flatDir.Unit
	if F.ENABLED and tumble then
		local hrp, humanoid = rootOf(victim)
		if not hrp or not humanoid then
			return
		end
		local g = Workspace.Gravity * (1 - FLY_FLOAT) -- 飛んでいる間の重さ（FlyFloat の分。P2-FLY-002 では重くなり、同じ高さを短い時間で上がって下りる）
		local height = tumble.height
		ceilParams.FilterDescendantsInstances = { victim.Character or hrp }
		-- 飛ぶ向きのすぐ先にかべ（ビル）があれば、alt（乗り物の進む向き＝道ぞい）のほうが遠くまであいていれば、そちらへ飛ばす
		local alt = tumble.alt and Vector3.new(tumble.alt.X, 0, tumble.alt.Z)
		if alt and alt.Magnitude > 0.01 and tumble.wallCheck then
			alt = alt.Unit
			local function clear(d: Vector3): number
				local wall = Workspace:Raycast(hrp.Position, d * tumble.wallCheck, ceilParams)
				return if wall and math.abs(wall.Normal.Y) < 0.5 then wall.Distance else tumble.wallCheck
			end
			local here = clear(flatDir)
			if here < tumble.wallCheck and clear(alt) > here then
				flatDir = alt
			end
		end
		local hit = Workspace:Raycast(hrp.Position, Vector3.new(0, height + tumble.ceilGap, 0), ceilParams)
		if hit then
			height = math.max(hit.Distance - tumble.ceilGap, 1)
		end
		local upSpeed = math.sqrt(2 * g * height)
		local air = 2 * upSpeed / g -- 上がって同じ高さへもどるまでの秒
		local speed = math.sqrt(2 * F.DECEL * dist) / QT -- P2-FLY-002: 道すじは同じ・時間だけ QT 倍
		-- ころがる秒も QT 倍（Codex P1: 別の倍率にすると、横の速さを持つのをやめる所が前の道すじより手前になる）
		local roll = tumble.roll * QT
		local getUp = if Q then math.min(tumble.getUp, Q.GET_UP) else tumble.getUp
		local axis = if tumble.side then flatDir else Vector3.yAxis:Cross(flatDir) -- 横（側転）か前まわり
		local spin = axis * (tumble.turns * 2 * math.pi / air)
		local stun = air + roll
		-- 起き上がるまで（と少し）の間に本人の Humanoid がたおれたら、すぐ起き上がる（クライアントの TumbleGetUp）。
		-- P2-FLY-002（Codex P2）: QUICK のときは、飛ばせたときだけ launch が書く（grace）。切ってあれば前と同じく ここで書く
		if not Q then
			victim:SetAttribute("TumbleUntil", Workspace:GetServerTimeNow() + stun + getUp + 1.5)
		end
		launch(victim, flatDir * speed + Vector3.new(0, upSpeed, 0), stun, { dir = flatDir, speed = speed, spin = spin, spinFor = air * 0.9, rollSpin = tumble.rollSpin, getUp = getUp, grace = if Q then stun + getUp + 1.5 else nil })
		return
	end
	if F.ENABLED then
		local velocity, stun, fly = flyFor(victim, flatDir, dist, up)
		launch(victim, velocity, stun, fly)
	else
		launch(victim, flatDir * math.sqrt(2 * 44 * dist) + Vector3.new(0, up, 0))
	end
end

-- P2-TRAIN-001: 練習のコーチのゲージを置く（れんしゅうの設定）。コーチ（本物の Player でない代役）だけ。
-- 値はサーバーの表（Config.SMASH.TRAIN.GAUGES）から来たものだけ。ダメージ・ふっとびの数値（S8）は変えない
function SmashCombatService.setCoachGauge(fighter, gauge)
	if isRealPlayer(fighter) or typeof(gauge) ~= "number" then
		return
	end
	statsOf(fighter).gauge = math.clamp(math.floor(gauge), 0, C.MAX_GAUGE)
end

-- S3（凍結）: リスポーンは中央付近・ゲージ 0・2 秒無敵・モンコン OFF。マットが無ければ出現場所の東寄り
local function respawnPosition()
	local mat = findMat()
	if mat then
		local top = mat.Position.Y + mat.Size.Y / 2
		return Vector3.new(mat.Position.X + math.random(-20, 20) / 10, top + 3, mat.Position.Z + math.random(-20, 20) / 10)
	end
	local sp = Arena.spawnPosition() or Arena.ringCenter()
	return sp + Vector3.new(math.random(0, C.RESPAWN_OFFSET_X), 4, math.random(-1, 2))
end

local function ringOut(victim)
	local s = statsOf(victim)
	s.stocks -= 1
	markGood(victim, "wasOut") -- P2-GOODPOINT-001: このあと当てたら「もどって、また打てた」
	s.gauge = 0
	local credit = lastHitBy[victim]
	lastHitBy[victim] = nil
	onMat[victim] = nil
	local nameGesture, nameSpecial = nil, nil -- P2-RINGNAME-001: リングアウトした場所に全員へ出す技の id（名前・だれかは送らない）
	if credit and (not isRealPlayer(credit.attacker) or credit.attacker.Parent ~= nil) then
		if typeof(credit.gesture) == "string" and CombatMotionConfig.NAMES[credit.gesture] then
			nameGesture, nameSpecial = credit.gesture, credit.special
		end
		local a = statsOf(credit.attacker)
		a.ringouts += 1
		notice(credit.attacker, T.notice_ringout_credit)
		-- P2-FINISH-001: きめ技フラッシュ用に、サーバーが覚えている「当てた技の id」を足すだけ（結果の「見える一げき」と同じ物。
		-- 受け付けのときに許可リストで確かめた id。見た目だけに使う）。名前・相手がだれかは送らない。ふっとばされた子・見ている子には送らない
		-- P2-JOB-001: 必殺技の発でふっとばしたなら、そのジョブの id も（字を必殺技の名前にする）
		fireEvent(credit.attacker, "ringoutCredit", { ringouts = a.ringouts, gesture = credit.gesture, special = credit.special })
		-- P2-HILITE-001: サーバーが成立させたリングアウトと、そのときの技を試合へ知らせる（結果の画面の定型 1 行に使う）
		if hooks.onRingout then
			hooks.onRingout(credit.attacker, victim, credit.gesture, credit.special) -- P2-TRIAL-001: 必殺技の発なら、そのジョブの id も
		end
	end
	resetCharge(victim) -- P2-JOB-001: 自分がリングアウトしたら必殺ゲージは 0
	endGuard(victim) -- P2-GUARD-001
	-- P2-GUARD-001: 出直したあと、本人にだけコーチの 1 行（今の技の名前とガード）。同じ子には TIP_INTERVAL 秒に 1 回まで。
	-- 名前はサーバーが覚えている「当てた技の id」から（受け付けのときに許可リストで確かめた id）。相手がだれかは出さない
	local tipGesture = credit and credit.gesture
	if G.ENABLED and isRealPlayer(victim) and typeof(tipGesture) == "string" and CombatMotionConfig.NAMES[tipGesture] then
		local now = os.clock()
		if not lastTip[victim] or now - lastTip[victim] >= G.TIP_INTERVAL then
			lastTip[victim] = now
			task.delay(G.TIP_DELAY, function()
				if victim.Parent then
					notice(victim, string.format(G.TEXT.coach_tip, CombatMotionConfig.NAMES[tipGesture]))
				end
			end)
		end
	end
	-- SPAR-KEEP-001: ジムのスパーの子は、ストックがのこっていればモンコンを着けたまま（外すとだれも着けていない扱いで 5 秒後にスパーが終わっていた）。
	-- keepText はそのときの本人へのお知らせ（スパーでないときは nil ＝今までどおり外す）
	local keepText = s.stocks > 0 and hooks.keepReady and hooks.keepReady(victim) or nil
	if not keepText then
		FightReadyService.setReady(victim, false) -- リングアウトでモンコン OFF（FR-2C.2）
	end
	local hrp, humanoid = rootOf(victim)
	if hrp and humanoid then
		-- P2-FALL-001: リングアウトした場所に、けむり（見た目だけ・水色のクッションは 2026-11-30 に消した）。場所だけを全員に送る（だれか・名前は送らない）
		-- P2-RINGNAME-001: 同じ知らせに、ふっとばした技の id（と必殺技ならジョブの id）を足す。全員の画面に技の名前を出す
		-- （オーナー 2026-11-28「リングアウトのときは技の名前を出してよい。11月24日の決まりは変更してよい」）。だれがだれを、は送らない
		if Config.SMASH.FALLFX.ENABLED or Config.SMASH.RINGNAME.ENABLED then
			local payload = { position = hrp.Position }
			if Config.SMASH.RINGNAME.ENABLED then
				payload.gesture = nameGesture
				payload.special = nameSpecial
			end
			Remotes.CombatEvent:FireAllClients("ringoutPop", payload)
		end
		knockToken[victim] = (knockToken[victim] or 0) + 1
		endFlight(victim) -- P2-FLY-001: 出直す前に、飛ぶのと軽い重力をやめる
		if Q and isRealPlayer(victim) then
			victim:SetAttribute("TumbleUntil", nil) -- P2-FLY-002（Codex P2）: 出直したあとに「すぐ起き上がる」時間を残さない
		end
		humanoid.PlatformStand = false
		hrp.AssemblyLinearVelocity = Vector3.zero
		if isRealPlayer(victim) then
			pcall(function()
				hrp:SetNetworkOwner(victim)
			end)
		end
		immuneUntil[victim] = os.clock() + C.RESPAWN_INVULN -- S3: 2 秒は当たらない
		local p = respawnPosition()
		if s.stocks <= 0 and hooks.onEliminated then
			p = hooks.onEliminated(victim) or p -- 観戦席へ（試合中）。操作はできない（モンコン OFF）・当たらない
		end
		victim.Character:PivotTo(CFrame.lookAt(p, p + Vector3.new(0, 0, -1))) -- 北（リングの方）を向く
		endFlyMotion(victim) -- MOTION-BIO-001: 出直したら、飛ぶ動きを残さない
	end
	if s.stocks <= 0 then
		if not hooks.onEliminated then
			s.stocks = C.STOCKS -- 試合が無いとき（単独）は、はじめから
		end
		-- P2-SPAR-001: スパーで負けたときは観戦席の案内を出さない（eliminatedText が "" を返す）
		local text = hooks.eliminatedText and hooks.eliminatedText(victim) or nil
		if text == nil then
			text = hooks.onEliminated and T.eliminated_wait or T.notice_eliminated -- 試合中は、終わるまで観戦席で待つ
		end
		if text ~= "" then
			notice(victim, text)
		end
	else
		notice(victim, if keepText then string.format(keepText, s.stocks) else T.notice_ringout)
		fireEvent(victim, "ringout", { stocks = s.stocks })
	end
	sendStats(victim)
end

-- FightReady の人（と、ふっとばされた直後にモンコンを外した人）がマットから出たかを見張る
-- RING-GAP-001: 足の高さがマットの上面より FEET_BELOW 以上低いか（リングのわきの床に立っている・落ちている）
local function feetBelowMat(hrp, humanoid, top)
	local feet = hrp.Position.Y - hrp.Size.Y / 2 - (humanoid and humanoid.HipHeight or 2)
	return feet < top - C.FEET_BELOW
end

-- RING-GAP-001: マットの上（ふちから OUT_MARGIN まで）にいて、足がマットの高さにあるか。マットが無い place では true。
-- スパーのコーチは、リングからおりた子を打たない（リングのわきでくり返し打たれない）
function SmashCombatService.onRing(fighter)
	local hrp, humanoid = rootOf(fighter)
	if not hrp then
		return false
	end
	local inside, top = matBounds(hrp.Position, C.OUT_MARGIN)
	if inside == nil then
		return true
	end
	return inside and not feetBelowMat(hrp, humanoid, top)
end

local function checkRingOut()
	local now = os.clock()
	local watched = FightReadyService.readyPlayers()
	for player in pairs(pendingOut) do
		local hit = lastHitBy[player]
		if (isRealPlayer(player) and player.Parent == nil) or not hit or now - hit.t > C.CREDIT_WINDOW then
			pendingOut[player] = nil -- 見張る時間が過ぎた（逃げられなかった）。印を消す
			if player:GetAttribute("FightReady") ~= true then
				onMat[player], lastHitBy[player] = nil, nil
			end
		elseif not table.find(watched, player) then
			table.insert(watched, player) -- ふっとんでいる最中にモンコンを外した人も、窓のあいだは見張る（外してリングアウトをよける対策）
		end
	end
	for _, player in ipairs(watched) do
		local hrp, humanoid = rootOf(player)
		if hrp then
			local inside, top = matBounds(hrp.Position, 0)
			if inside ~= nil then
				if inside and hrp.Position.Y >= top then
					onMat[player] = true -- マットの上に立った
				elseif onMat[player] then
					local outside = matBounds(hrp.Position, C.OUT_MARGIN)
					-- RING-GAP-001: マットの外で、足がマットの上面より下（リングのわきのジムの床）に立っていたら、ふちから 1.5 studs の中でもリングの外。
					-- リングとジムのかべの間のせまいすき間に入ると、前は「ふちの近く」のままでリングアウトにならず、くり返し打たれた
					local belowMat = feetBelowMat(hrp, humanoid, top)
					if not outside or hrp.Position.Y < top - 2 or belowMat then
						local hit = lastHitBy[player]
						if hit and now - hit.t <= C.CREDIT_WINDOW then
							ringOut(player)
						else
							onMat[player] = nil -- 自分でおりただけ（ふっとばされていない）。ストックは減らさない
						end
					end
				end
			end
		end
	end
end

local function watchPlayer(player)
	if Q then
		-- P2-FLY-002（Codex P2）: 体が新しくなったら、前の体の「すぐ起き上がる」時間を残さない
		player.CharacterAdded:Connect(function()
			player:SetAttribute("TumbleUntil", nil)
		end)
	end
	-- モンコンを着けたらゲージは 0 から（S3）。外したら乗っていた印を消す
	player:GetAttributeChangedSignal("FightReady"):Connect(function()
		local hit = lastHitBy[player]
		local flying = onMat[player] and hit ~= nil and os.clock() - hit.t <= C.CREDIT_WINDOW -- ふっとばされた直後（窓のあいだ）
		if flying then
			pendingOut[player] = true -- モンコンの付け外しでリングアウト・ゲージをよけられないようにする（ゲージ・印はそのまま）
			sendStats(player)
		elseif player:GetAttribute("FightReady") == true then
			statsOf(player).gauge = 0
			onMat[player] = nil
			lastHitBy[player] = nil
			sendStats(player)
		else
			onMat[player] = nil
		end
		if player:GetAttribute("FightReady") ~= true and not streetActive(player) then
			endGuard(player) -- P2-GUARD-001: モンコンを外したらガードもとける
		end
		if player:GetAttribute("FightReady") ~= true then
			clearCombo(player) -- P2-COMBO-001: モンコンを外したら、並びを空にする
			resetCharge(player) -- P2-JOB-001: モンコンを外したら必殺ゲージも 0（街のモンコンの着け外しは StreetFightService が 0 にする）
		end
	end)
	sendStats(player)
end

function SmashCombatService.init()
	if not Arena.planPrimary() and not Config.WORLD_CLUSTER.ENABLED then
		return -- 遊ぶ場所のジムが無い（旧実装そのまま）
	end

	Remotes.CombatAttack.OnServerEvent:Connect(function(player, technique, gestureId, easy)
		-- P2-RAPID-002（Codex P2）: 受ける数の上限（1 秒に 30 まで。いちばん速いジャブでも 1 秒に 5 発なので、ふつうの連打は捨てない）
		local clock = os.clock()
		local rc = recvCount[player]
		if not rc or clock - rc.t >= 1 then
			rc = { t = clock, n = 0 }
			recvCount[player] = rc
		end
		rc.n += 1
		if rc.n > 30 then
			return
		end
		-- P2-JOB-001: 必殺技（gesture は受け取らない。並びはサーバーの JobBook が決める）
		if technique == "special" then
			if not J.ENABLED then
				return
			end
			if not ready(player) then
				noticeLimited(player, T.notice_need_ready)
				return
			end
			SmashCombatService.special(player)
			return
		end
		if typeof(technique) ~= "string" or C.DAMAGE[technique] == nil then
			return -- 許可リスト以外は捨てる
		end
		local gesture = CombatMotionConfig.gestureFor(technique, gestureId) -- その区分の見た目の技か（P1-MOTION-002）
		if not gesture then
			return -- 区分に合わない見た目の技（ボタンと技の食い違い）は捨てる
		end
		if not ready(player) then
			noticeLimited(player, T.notice_need_ready)
			return
		end
		SmashCombatService.attack(player, technique, gesture, easy == true) -- P2-EASY-001: true だけ受ける（それ以外の値は false と同じ）
	end)

	-- P2-GUARD-001: ガードの意図（true / false だけ）。連打は TOGGLE_INTERVAL 秒に 1 回（やめる意図はいつでも受ける）
	Remotes.Guard.OnServerEvent:Connect(function(player, on)
		if typeof(on) ~= "boolean" then
			return
		end
		if on then
			local now = os.clock()
			if lastGuardToggle[player] and now - lastGuardToggle[player] < G.TOGGLE_INTERVAL then
				return
			end
			lastGuardToggle[player] = now
		end
		SmashCombatService.setGuard(player, on)
	end)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		if next(flights) ~= nil then
			steerFlights(os.clock()) -- P2-FLY-001
		end
		accumulator += dt
		if accumulator >= C.CHECK_INTERVAL then
			accumulator = 0
			checkRingOut()
		end
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	-- FEEL-002（Codex A1 P2）: ジムのモンコンを外した（試合の終わり・リングアウトも）・着けなおしたら、予約していた技は出さない
	FightReadyService.onReadyChanged(function(player)
		pendingAttack[player] = nil
	end)
	Players.PlayerRemoving:Connect(function(player)
		pendingAttack[player] = nil -- FEEL-002
		endFlight(player) -- P2-FLY-001
		stats[player], lastAttack[player], immuneUntil[player] = nil, nil, nil
		lastTech[player], recvCount[player], lastExtra[player] = nil, nil, nil -- P2-RAPID-002
		lastHitBy[player], onMat[player], knockToken[player], lastNotice[player] = nil, nil, nil, nil
		flyShown[player] = nil
		pendingOut[player] = nil
		streetStats[player] = nil
		comboBuf[player] = nil
		-- P2-JOB-001: 番号を消すと、動いている続きは「番号がちがう」で止まる（attacker.Parent も nil）
		charge[player], specialRunning[player], specialToken[player] = nil, nil, nil
		guarding[player], guardBrokenUntil[player], lastGuardToggle[player], lastTip[player] = nil, nil, nil, nil -- P2-GUARD-001
	end)
end

-- 確認用（Studio の確認・テスト）。サーバーの外からは呼べない
SmashCombatService._resolveHit = resolveHit
SmashCombatService._pushCombo = pushCombo
SmashCombatService._checkRingOut = checkRingOut

return SmashCombatService
