-- TOWN-002: 福岡の街ではリングなしで戦える（オーナーの指示 2026-11-23「街に出るとリングなしで戦闘できるようにして、3 回ふっとばされるとモンコンが外れる挙動でよい」）。
-- 街の中（Arena.inTown）でモンコンを着けると「街のモンコン」（属性 StreetReady）。ジムの試合（FightReady・180 秒・ストック）とは別のもので、試合の人数にも数えない。
-- 技・当たり・ゲージ・ふっとびの強さは SmashCombatService のまま（凍結値 §8-SMASH は変えない）。リングアウトは無い。
-- 代わりに、強く「ふっとばされた」回数を数え、Config.FUKUOKA_TOWN.STREET.OUTS 回でモンコンが外れる（ゲージは 0 に戻る）。
-- 「ふっとばされた」= ふっとびの強さが、まっさらのスマッシュキック（KB.smashKick × KB_SCALE）× LAUNCH_POWER_RATIO 以上のとき。
--   ゲージがたまるほど弱い技でも数えられる（ジムで、ゲージが高いほどリングの外へ飛ばされやすいのと同じ考え）。
-- 外れる条件: 自分で外す・OUTS 回ふっとばされる・街を出る（ジムのホールへ戻る）・キャラクターがいなくなる。
-- クライアントが送るのは今までの意図（ToggleFightReady の "toggle"・CombatAttack の技の id）だけ。新しい通信は無い。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)

local TownScale = require(Shared.TownScale) -- TOWN-REAL1X-002
local FightReadyService = require(script.Parent.FightReadyService)
local SizeService = require(script.Parent.SizeService) -- TOWN-REAL1X-002: 1 倍と 13 倍
local BadgeAwards = require(script.Parent.BadgeAwards) -- BADGE-001
local SmashCombatService = require(script.Parent.SmashCombatService)
local PlayTrackService = require(script.Parent.PlayTrackService) -- PLAY-TRACK-001（行動の記録・Roblox の解析だけ）

local C = Config.SMASH.COMBAT
local ST = Config.FUKUOKA_TOWN.STREET
local TX = Config.FUKUOKA_TOWN.TEXT
-- TOWN-REAL1X-002: 実寸の街だけ。SZ = 1 倍と 13 倍の切りかえ・FT = HP100 の戦い（「3 回で外れる」の代わり）。無ければ nil で今までどおり
local SZ = TownScale.SIZE
local FT = TownScale.FIGHT

local StreetFightService = {}

local street = {} -- [player] = true（街のモンコンを着けている）
local outs = {} -- [player] = 強くふっとばされた回数
local lastToggle = {} -- [player] = os.clock()
local welcomed = {} -- [player] = true（街に入ったときの案内は 1 回だけ）
local baseSpeed = {} -- [player] = { humanoid, speed }（TOWN-015: 着ける前の歩く速さ。外したら戻す）
-- TOWN-REAL1X-002: HP の戦いの状態（保存しない・だれにも送らない。HP は本人の HUD にだけ）
local hp = {} -- [player] = 0〜100
local resting = {} -- [player] = true（ひと休み中）
-- ONBOARD-CROWD-001（Codex A4 P1）: たおれる一発が決まった時から、新しい体に変わるまでの印（[player] = たおされた体）。
-- rest は task.defer で少しあとに動き、resting は LoadCharacter の前に消えるので、その 2 つのすき間もうめる
local downChar = {}
local safeUntil = {} -- [player] = サーバーの時刻（もどったあと当たらない）
local calmUntil = {} -- REPORT-CARE-001: [player] = サーバーの時刻（通報した子を守る。モンコンを着けたら終わる）
local giantUsed = {} -- [player] = 街のモンコンの間に 13 倍でいた秒
local coolUntil = {} -- [player] = この時刻まで 1 倍（大きくなれない）
local footHits = {} -- [player] = { 時刻 }（足もとねらい）
local wobbling = {} -- [player] = true
local blocks = {} -- [打った子の UserId][守られた子の UserId] = 解ける時刻（UserId ごと。入り直しても消えない）
local hitAtByUser = {} -- [UserId] = 最後に当てられた時刻（大きくなれない 8 秒）
local wasInTown = {} -- [player] = 前の見回りで街にいたか（ジムから出た所で 1 倍にもどす）
local walker = {} -- [player] = true（当たりの組 TownWalkers にした）

local function now()
	return workspace:GetServerTimeNow()
end

-- TOWN-015: 街のモンコンのあいだは歩く速さを ST.SPEED_MULT 倍に。ガード（歩く速さを落として、とくと戻す）と重ならないよう、先にガードをとく
local function applySpeed(player, on)
	SmashCombatService.setGuard(player, false)
	if SZ then
		-- TOWN-REAL1X-002: 歩く速さは SizeService が「ふつう × 大きさ × 街のモンコン」で決める（13 倍のまま外しても 16 にもどらない）
		SizeService.restoreMotion(player)
		return
	end
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local saved = baseSpeed[player]
	baseSpeed[player] = nil
	if saved and saved.humanoid == humanoid and humanoid and humanoid.Parent then
		humanoid.WalkSpeed = saved.speed -- 前の速さに戻す（同じ体のときだけ。生まれ直した体は、はじめから ふつうの速さ）
	end
	if on and humanoid and humanoid.Health > 0 then
		baseSpeed[player] = { humanoid = humanoid, speed = humanoid.WalkSpeed }
		humanoid.WalkSpeed = humanoid.WalkSpeed * (ST.SPEED_MULT or 1)
	end
end

local function notice(player, text)
	if typeof(player) == "Instance" then
		Remotes.Ui:FireClient(player, "notice", text)
	end
end

local function rootOf(player)
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function inTown(player)
	local hrp = rootOf(player)
	return hrp ~= nil and Arena.inTown(hrp.Position)
end

-- 周りの人にも見える印（ジムのモンコンと同じゴールドの輪郭）。見た目だけ
local function setMark(player, on)
	local char = player.Character
	if not char then
		return
	end
	local mark = char:FindFirstChild("StreetReadyMark")
	if on and not mark and Config.SMASH.SHOW_READY_HIGHLIGHT then
		mark = Instance.new("Highlight")
		mark.Name = "StreetReadyMark"
		mark.FillTransparency = 1
		mark.OutlineColor = Config.COLORS.yellow
		mark.OutlineTransparency = 0
		mark.DepthMode = Enum.HighlightDepthMode.Occluded
		mark.Adornee = char
		mark.Parent = char
	elseif not on and mark then
		mark:Destroy()
	end
end

-- REST-GROW-001: [player] = その場のひと休みのあと、また大きくする予定の印（planRestGrow が置く）
local restGrow: { [Player]: any } = {}
-- 予定を取り消す（待っているタスクも止める＝ぬけた子や前の体を持ったままにしない・Codex A1・A2 P2）
local function cancelRestGrow(player)
	local plan = restGrow[player]
	restGrow[player] = nil
	if plan and plan.thread and plan.thread ~= coroutine.running() then
		pcall(task.cancel, plan.thread)
	end
end
local restGuard: ((any) -> string?)? = nil -- growGuard と同じ関数（下で作ったあとに入れる）

function StreetFightService.isActive(player)
	return street[player] == true
end

-- TOWN-SPAR-001: 街のスパーが終わったとき、「3 回で外れる」の回数を 0 にもどす（HUD ののこりを OUTS にもどすのと合わせる・Codex #235 P2）
-- TOWN-VEHICLE-SIZE-001: ひと休み中・もどった直後（RESPAWN_SAFE）の子か（街の乗り物でふっとばさない）
-- ONBOARD-GIANT-001: はじめて街に入ったときの案内を出さない（体験の「光る輪のビルを…」の知らせを上書きしないように）
function StreetFightService.skipWelcome(player)
	welcomed[player] = true
end

-- ONBOARD-GIANT-001: 見回りが、この子が街の中にいるのをもう見たか（見る前に大きくすると、ジムから出た所の 1 倍もどしで消える）
function StreetFightService.townSeen(player)
	return wasInTown[player] == true
end

-- ONBOARD-CROWD-001（Codex A3 P1）: 街でたおされて、出直し（LoadCharacter）を待っている間か
function StreetFightService.isDown(player)
	if resting[player] == true then
		return true
	end
	local c = downChar[player]
	if c == nil then
		return false
	end
	if player.Character ~= c then
		downChar[player] = nil -- 新しい体に変わった
		return false
	end
	return true
end

function StreetFightService.isProtected(player)
	return resting[player] == true or now() < (safeUntil[player] or 0) or now() < (calmUntil[player] or 0)
end

function StreetFightService.resetOuts(player)
	if street[player] then
		outs[player] = 0
	end
	-- TOWN-REAL1X-002: 表示もここで送る（前は呼ぶ側が setStreetStats で ●○ をもどしていた）。実寸の街の街のモンコンは HP
	if FT and street[player] then
		SmashCombatService.setStreetHp(player, hp[player] or FT.HP)
	else
		SmashCombatService.setStreetStats(player, 0, ST.OUTS, ST.OUTS)
	end
end

function StreetFightService.players()
	local list = {}
	for player in pairs(street) do
		table.insert(list, player)
	end
	return list
end

-- TOWN-GODS-001: 外したときに知らせる先（総攻撃をすぐ終わらせる。0.5 秒の見張りを待つあいだに神さまの技が当たらないように・Codex #281 P2）
local offHooks = {}
function StreetFightService.onOff(fn)
	table.insert(offHooks, fn)
end

-- ONBOARD-EARLY-001: 本人が自分で「外す」をおした時だけ知らせる先（街を出た・たおされた時の自動の外れでは呼ばない）
local declineHooks = {}
function StreetFightService.onDeclined(fn)
	table.insert(declineHooks, fn)
end
local function declined(player)
	for _, fn in ipairs(declineHooks) do
		task.spawn(fn, player)
	end
end

-- 着ける・外す。text は外したときに知らせる言葉（nil なら知らせない）
function StreetFightService.set(player, value, text)
	local newValue = value and true or nil
	if street[player] == newValue then
		return
	end
	street[player] = newValue
	outs[player] = 0
	if newValue then
		calmUntil[player] = nil -- REPORT-CARE-001: 守られたまま戦えない（着けたら、守りは終わり）
	end
	player:SetAttribute("StreetReady", newValue) -- クライアントの HUD（技のボタン・のこりの数）が見る
	setMark(player, value)
	applySpeed(player, value)
	-- ゲージは 0 から・のこりは OUTS（HUD の ●○ にそのまま出る）。街の成績はジムの成績と別（外すと消して、HUD はジムの成績に戻る）
	SmashCombatService.resetCharge(player) -- P2-JOB-001: 着けても外しても、必殺ゲージは 0 から（ジムでためた分を街へ持ちこまない）
	SmashCombatService.cancelPending(player) -- FEEL-002（Codex A2 P2）: 着けても外しても、少し早く届いた技の予約は出さない（すぐ・同じ流れで消す）
	if value and FT then
		SmashCombatService.setStreetHp(player, hp[player] or FT.HP) -- TOWN-REAL1X-002: HP は着け外しでもどらない（ジムにもどると 100）
	elseif value then
		SmashCombatService.setStreetStats(player, 0, ST.OUTS, ST.OUTS)
	else
		SmashCombatService.clearStreetStats(player)
		for _, fn in ipairs(offHooks) do
			task.spawn(fn, player)
		end
	end
	if not value then
		cancelRestGrow(player) -- REST-GROW-001: 外したら、また大きくする予定を取り消す
	end
	if text then
		notice(player, text)
	end
end

-- REPORT-CARE-001: 「こわい」「しつこくねらわれた」と知らせた子を守る（ReportNotifyService だけが呼ぶ）。
-- 「やめる」と同じに街のモンコンを外し（人・神さま・大はにわの技が当たらなくなる）、seconds 秒は街の乗り物にもふっとばされない。
-- 「本人がやめた」と同じに知らせるので、はじめての体験がモンコンをまた着けることもない
function StreetFightService.calm(player, seconds: number)
	StreetFightService.set(player, false, nil)
	calmUntil[player] = now() + seconds
	declined(player)
end

-- ジムのモンコンのボタン・台から呼ばれる（FightReadyService.setStreetHandler）。街の中なら、ここで受けて true を返す
-- want: nil（入れかえ）| true（着ける）| false（外す）。もうそのとおりなら入れかえない（ONBOARD-EARLY-001・Codex A1 P1:
-- ジムで「外す」をおした子が街へ運ばれた直後にとどくと、前は入れかえになって、街のモンコンが着いた）
local function toggle(player, want)
	if not inTown(player) and not street[player] then
		return false -- 街の外: ジムのモンコン（今までどおり）
	end
	if want == false and not street[player] then
		declined(player) -- もう着けていない。「やめる」の気持ちだけ伝える（体験のじゅんびを取り消す）
		return true
	elseif want == true and street[player] then
		return true
	end
	local now = os.clock()
	if lastToggle[player] and now - lastToggle[player] < Config.SMASH.READY_TOGGLE_INTERVAL then
		return true
	end
	lastToggle[player] = now
	if street[player] then
		StreetFightService.set(player, false, Config.SMASH.TEXT.notice_off)
		declined(player)
	else
		FightReadyService.setReady(player, false) -- ジムのモンコンとは同時に着けない
		StreetFightService.set(player, true, if FT then FT.TEXT.on else string.format(TX.street_on, ST.OUTS))
	end
	return true
end

-- SmashCombatService が、街のモンコンの人に技が当たったあとに呼ぶ。power = ふっとびの強さ（studs/秒）
local function onLaunched(victim, power)
	if not street[victim] or FT then -- TOWN-REAL1X-002: HP の戦いでは数えない（SmashCombatService も呼ばない）
		return
	end
	if power < C.KB.smashKick * C.KB_SCALE_TOWN * ST.LAUNCH_POWER_RATIO then
		return -- 小さなふっとび（数えない）
	end
	outs[victim] = (outs[victim] or 0) + 1
	local left = ST.OUTS - outs[victim]
	if left <= 0 then
		StreetFightService.set(victim, false, string.format(TX.street_out, ST.OUTS))
	else
		SmashCombatService.setStreetStats(victim, nil, left) -- ゲージはそのまま・のこりを 1 つ減らす
		notice(victim, string.format(TX.street_launched, left))
	end
end

-- ================================================================================================
-- TOWN-REAL1X-002: 実寸の街の HP100 の戦い（試作 experiments/real_block/server/FightService.luau の決まりを、今の街のモンコンに入れた）
-- 技の数字・当たり・ふっとびの式は SmashCombatService のまま。ここは HP・ひと休み・守り・13 倍の時間・足もとねらいだけ

local function giantOf(player)
	local char = player.Character
	return char ~= nil and char:GetScale() > 1.5
end

local function attackOf(player)
	return if giantOf(player) then FT.ATTACK[13] else FT.ATTACK[1]
end

local function defenseOf(player)
	return if giantOf(player) then FT.DEFENSE[13] else FT.DEFENSE[1]
end

-- PEACE-GIANT-001: 人どうしで当てた・当てられた時刻（プレイヤーどうしだけ。大はにわ・神さまとの戦いは入れない）
-- from = 打ち合いが始まった時刻（SECONDS 秒あくまでは 1 つづき）・at = 最後の時刻
local lastFight: { [Player]: { from: number, at: number } } = {}

local function markFight(attacker, victim)
	local t = now()
	local seconds = FT.PEACE_GIANT and FT.PEACE_GIANT.SECONDS or 0
	for _, player in ipairs({ attacker, victim }) do
		local f = lastFight[player]
		if f and t - f.at <= seconds then
			f.at = t
		else
			lastFight[player] = { from = t, at = t }
		end
	end
end

-- 13 倍の時間を数えなくてよい「へいわな間」か: 人どうしの打ち合いから SECONDS 秒たっている（一度も打ち合っていない子もふくむ）
local function peaceful(player): boolean
	local P = FT and FT.PEACE_GIANT
	if type(P) ~= "table" or P.ENABLED ~= true then
		return false
	end
	local f = lastFight[player]
	return f == nil or now() - f.at > P.SECONDS
end
-- 見回りの間（t − dt 〜 t）のうち、打ち合いの間（始まり 〜 最後＋SECONDS 秒）と重なった秒（Codex A1・A2 P2: 見回りの間かくの分だけずれないように）
local function fightSeconds(player, t: number, dt: number): number
	local f = lastFight[player]
	if f == nil then
		return 0
	end
	return math.max(0, math.min(t, f.at + FT.PEACE_GIANT.SECONDS) - math.max(t - dt, f.from))
end
local function peaceOn(): boolean
	local P = FT and FT.PEACE_GIANT
	return type(P) == "table" and P.ENABLED == true
end
-- OnboardService（はじめての体験の待つ時間をのばしてよいか）も同じ判定を使う
StreetFightService.isPeaceful = peaceful
StreetFightService.peaceOn = peaceOn
-- REST-GROW-001: 自動で大きくなる体のそばに、ほかの子がいるか（街のモンコンを着けていない子もふくむ。着けている子は growGuard も見る）
local function kidNear(player): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	for _, other in ipairs(Players:GetPlayers()) do
		local oRoot = if other ~= player then rootOf(other) else nil
		if oRoot and not resting[other] then
			local d = oRoot.Position - root.Position
			-- 13 倍の体のはば（うでまで。1 倍で中心から約 2.5 studs）＋その子の体のはばより近い（Codex A3 P1）
			local oScale = if other.Character then other.Character:GetScale() else 1
			local body = (SizeService.GIANT + oScale) * 2.5
			if Vector3.new(d.X, 0, d.Z).Magnitude <= math.max(StreetFightService.growBlockDist(other), body) then
				return true
			end
		end
	end
	return false
end

-- REST-GROW-001: その場のひと休みのあと、また 13 倍にする。予定は 1 人 1 つ（restGrow の中身 = その予定。cancelRestGrow で取り消す）
local function planRestGrow(player)
	local RG = FT and FT.REST_GROW
	if type(RG) ~= "table" or RG.ENABLED ~= true then
		return
	end
	cancelRestGrow(player)
	local plan: any = {}
	restGrow[player] = plan
	local char = player.Character
	-- 予定が生きていて、同じ体で、街で街のモンコンを着けている（モンコンを外した・自分でボタンをおした・ぬけた・次のひと休みで予定は消える）
	local function alive(): boolean
		return restGrow[player] == plan and player.Parent == Players and player.Character == char
			and street[player] == true and not resting[player] and inTown(player)
	end
	-- 大きくなり終わるまで毎コマ見る（Codex A1・A2 P1）: だめになったら、SizeService がすぐ 1 倍へもどす
	local function keep(): boolean
		return alive() and not (restGuard ~= nil and restGuard(player) ~= nil) and not kidNear(player) and SizeService.giantFits(player)
	end
	plan.thread = task.spawn(function()
		task.wait(RG.WAIT)
		for n = 0, RG.TRIES do -- 0 = はじめの 1 回。そのあと TRIES 回までやり直す
			if not alive() then
				break
			end
			local scale, busy = SizeService.scaleOf(player)
			if scale > 1 and not busy then
				break -- もう大きい
			end
			-- せまい所・近くの子・人に当てられた 8 秒・勝負の間は、しない
			if not busy and not kidNear(player) and SizeService.grow(player, keep) == nil then
				while alive() and select(2, SizeService.scaleOf(player)) do
					task.wait(0.1)
				end
				-- とちゅうで子や物が入ってきて 1 倍にもどった時は、のこりの回数でやり直す（Codex A3 P1）
				if not alive() or SizeService.scaleOf(player) > 1 then
					break
				end
			end
			if n < RG.TRIES then
				task.wait(RG.RETRY)
			end
		end
		if restGrow[player] == plan then
			restGrow[player] = nil
		end
	end)
end

-- REST-GROW-001（Codex A2 P1）: HP が 0 になった、その時に決めたこと（体・13 倍だったか）。rest が動くまで残し、
-- その間は追い打ちも回復も入れない（負けた相手が 2 回決まらない）。ENABLED に関係なく、いつも効く直し
local fallen: { [Player]: any } = {}
local rest
local function fall(victim, by)
	if fallen[victim] then
		return
	end
	fallen[victim] = { char = victim.Character, giant = giantOf(victim) }
	downChar[victim] = victim.Character -- rest が動くまでの間も「たおされた」と分かるように（その場のひと休みなら rest が消す）
	task.defer(rest, victim, by)
end

-- ひと休み（HP 0）: 本人の画面だけ「ひと休み！」、みんなには白いけむりだけ。2 秒でジムの前へ（新しい体は 1 倍）
rest = function(victim, by)
	local fell = fallen[victim]
	fallen[victim] = nil
	if resting[victim] or fell == nil or victim.Character ~= fell.char then
		return -- もうひと休み中・ぬけた・体が変わった
	end
	PlayTrackService.mark(victim, "rest")
	-- SOLO-REST-001: 大はにわ・神さま（by = nil）に HP を 0 にされたときは、ジムへもどさない。
	-- その場で 1 倍にもどし、HP を全部もどす（街のモンコンは着けたまま。大はにわ・神さまは 1 倍の子を打たない）
	if by == nil and FT.FOE_REST_IN_PLACE == true and street[victim] and victim.Parent == Players then
		footHits[victim] = nil
		hp[victim] = FT.HP
		SmashCombatService.setStreetHp(victim, FT.HP)
		safeUntil[victim] = now() + FT.RESPAWN_SAFE
		local wasGiant = fell.giant -- REST-GROW-001: 13 倍だった子だけ、また大きくする
		local RG = FT.REST_GROW
		if not (wasGiant and type(RG) == "table" and RG.ENABLED == true) then
			giantUsed[victim] = 0 -- また大きくする時は、使った秒を引きつぐ（負けるたびに 25 秒がもどらないように・Codex A1 P1）
		end
		local root = rootOf(victim)
		if root then
			Remotes.CombatEvent:FireAllClients("ringoutPop", { position = root.Position }) -- けむりだけ
		end
		SizeService.forceNormal(victim)
		notice(victim, FT.TEXT.rest_here)
		downChar[victim] = nil -- その場のひと休み: 体は変わらない
		if wasGiant then
			planRestGrow(victim) -- REST-GROW-001
		end
		return
	end
	resting[victim] = true
	downChar[victim] = victim.Character
	footHits[victim], wobbling[victim] = nil, nil
	victim:SetAttribute("TownWobble", nil)
	if by then -- ひと休みさせた子は、その相手に 180 秒当てられない（守られた子だけを守る）
		blocks[by.UserId] = blocks[by.UserId] or {}
		blocks[by.UserId][victim.UserId] = now() + FT.PROTECT_SECONDS
	end
	StreetFightService.set(victim, false, nil)
	notice(victim, FT.TEXT.rest)
	local char = victim.Character
	local root = rootOf(victim)
	if char and root then
		Remotes.CombatEvent:FireAllClients("ringoutPop", { position = root.Position }) -- けむりだけ（技の名前・だれかは送らない）
		root.Anchored = true
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.Transparency = 1
			end
		end
	end
	task.delay(FT.REST_SECONDS, function()
		if victim.Parent ~= Players then
			return
		end
		hp[victim] = FT.HP
		resting[victim] = nil
		safeUntil[victim] = now() + FT.RESPAWN_SAFE
		hitAtByUser[victim.UserId] = nil
		victim:LoadCharacter() -- 出現場所（ジムの前）へ。新しい体は 1 倍から（SizeService）
	end)
end

-- 足もとねらいで 3 回: 1 秒よろけて、1 倍にもどる（そのあと 40 秒は 1 倍）
local function wobble(victim)
	if wobbling[victim] then
		return
	end
	wobbling[victim] = true
	footHits[victim] = nil
	local char = victim.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = 0
	end
	task.delay(FT.WOBBLE_SECONDS, function()
		wobbling[victim] = nil
		if victim.Parent ~= Players then
			return
		end
		victim:SetAttribute("TownWobble", nil)
		SizeService.restoreMotion(victim) -- いまの大きさのふつうの速さ（縮む途中は SizeService が終わりに入れる）
		if not resting[victim] then
			coolUntil[victim] = now() + FT.COOL_SECONDS
			giantUsed[victim] = 0
			victim:SetAttribute("BodyCoolEnd", coolUntil[victim])
			victim:SetAttribute("BodyGiantEnd", nil)
			SizeService.forceNormal(victim)
		end
	end)
end

-- SmashCombatService が、HP の戦いの子に技が当たったときに呼ぶ。戻り値: { hp, gauge, ratio, down, wobble }
local function hpHit(attacker, victim, technique)
	local atk, def = attackOf(attacker), defenseOf(victim)
	local left = math.max(0, (hp[victim] or FT.HP) - C.DAMAGE[technique] * atk / def)
	hp[victim] = left
	hitAtByUser[victim.UserId] = now()
	markFight(attacker, victim) -- PEACE-GIANT-001
	local res = { hp = left, gauge = FT.HP - left, ratio = math.min(atk / def, FT.RATIO_MAX), down = false, wobble = false }
	if left <= 0 then
		res.down = true
		fall(victim, attacker)
		return res
	end
	-- 足もとねらい: 1 倍の子が 13 倍のひざより下に当てた（打つ子の体のまん中が、ひざより低い）
	local aRoot, vRoot = rootOf(attacker), rootOf(victim)
	local vChar = victim.Character
	local vHum = vChar and vChar:FindFirstChildOfClass("Humanoid")
	if aRoot and vRoot and vHum and not giantOf(attacker) and giantOf(victim) then
		local vScale = vChar:GetScale()
		local vFoot = vRoot.Position.Y - (vHum.HipHeight + vRoot.Size.Y / 2)
		if aRoot.Position.Y < vFoot + FT.KNEE * FT.BODY_HEIGHT * vScale then
			local t = os.clock()
			local keep = {}
			for _, at in ipairs(footHits[victim] or {}) do
				if t - at <= FT.FOOT_WINDOW then
					table.insert(keep, at)
				end
			end
			table.insert(keep, t)
			footHits[victim] = keep
			victim:SetAttribute("TownWobble", #keep)
			if #keep >= FT.FOOT_HITS then
				res.wobble = true
				wobble(victim)
			end
		end
	end
	return res
end

-- ================================================================================================
-- TOWN-GIANT-001: 街の大はにわ（TownGiantService）から使う。HP はここだけが持つ（人どうしの戦いの決まりは変えない）

-- RUSH-LAST-HP-001: 「今、この子の HP を敵の技で 0 にしない下限（なければ nil）」をたずねる先。RushService が登録する
-- （RushService はこのモジュールを読むので、こちらからは読まない）。人どうしの戦い（hit）には使わない
local foeFloor = nil
function StreetFightService.setFoeFloor(fn)
	foeFloor = fn
end

-- 大はにわの技が子に当たった。damage は守りで割る前の数。戻り値: のこりの HP・ひと休みになったか（当たらない子は nil）
function StreetFightService.foeHit(victim, damage)
	if not FT or not street[victim] or resting[victim] or now() < (safeUntil[victim] or 0) or fallen[victim] then
		return nil, false
	end
	if typeof(damage) ~= "number" or damage ~= damage or damage <= 0 then
		return nil, false
	end
	local before = hp[victim] or FT.HP
	local left = math.max(0, before - damage / defenseOf(victim))
	if left < before and foeFloor ~= nil then
		-- RUSH-LAST-HP-001: ラッシュの回の間は、大はにわ・神さまの技で HP が FLOOR より下がらない（0 にならない。回が終わればふつうにたおれる）。
		-- Codex A1 P2: 0 になる時だけでなく、FLOOR をまたぐ技でも止める（0 と FLOOR の間の数で残さない）。当たる前より HP は増やさない
		local okCall, floor = pcall(foeFloor, victim)
		if okCall and type(floor) == "number" and floor == floor and floor > 0 then
			left = math.max(left, math.min(before, floor))
		end
	end
	hp[victim] = left
	SmashCombatService.setStreetHp(victim, left)
	if left <= 0 then
		fall(victim, nil)
		return left, true
	end
	return left, false
end

-- HP をもどす（amount = nil で全部）。街のモンコンを着けていて、ひと休み中でない子だけ。もどせる子なら true を返す（GODS-CROWD-001）
function StreetFightService.heal(player, amount): boolean
	if not FT or not street[player] or resting[player] or fallen[player] then
		return false
	end
	local value = if amount == nil then FT.HP else math.min(FT.HP, (hp[player] or FT.HP) + math.max(0, amount))
	if value ~= hp[player] then
		hp[player] = value
		SmashCombatService.setStreetHp(player, value)
	end
	return true
end

-- その子の今の攻め（1 倍 1.0・13 倍 1.9。HP の戦いでなければ 1）
function StreetFightService.attackOf(player)
	return if FT then attackOf(player) else 1
end

-- SOLO-GIANT-001: 街のモンコンを着けた子が、自分のほかにいないか（13 倍の時間の上限は、人どうしの戦いのための決まり）
local function aloneOnStreet(player)
	for other, on in pairs(street) do
		if on and other ~= player and typeof(other) == "Instance" and other.Parent == Players then
			return false
		end
	end
	return true
end

-- 13 倍の時間（GIANT_SECONDS）を数えない間か、をたずねる先（大はにわと戦っている間）
local giantHold = nil
function StreetFightService.setGiantHold(fn)
	giantHold = fn
end

-- ROBOT-GIANT-FIT-001: 街の勝負の組の間でも、大きさをそのままにしてよいか、をたずねる先（13 倍のナカマルとの勝負）。
-- TownRobotService が登録する（TownRobotService はこのモジュールを読むので、こちらからは読まない）
local keepSizeInPair = nil
function StreetFightService.setKeepSizeInPair(fn)
	keepSizeInPair = fn
end

-- 当ててよいか: ひと休み中・もどった直後・守り（180 秒）の子には当てない
local function canHit(attacker, victim)
	if resting[victim] or now() < (safeUntil[victim] or 0) then
		return false
	end
	if fallen[victim] then
		return false -- REST-GROW-001（Codex A1 P1）: もう HP 0（ひと休みの直前）。負けた相手は、はじめに 0 にした方だけ
	end
	local list = blocks[attacker.UserId]
	local untilTime = list and list[victim.UserId]
	return not (untilTime and now() < untilTime)
end

-- SizeService がたずねる: 大きくなってよいか。だめなら理由の 1 語
-- ONBOARD-CROWD-001（Codex P1）: 街のモンコンの相手 other のまわりで「大きく」が止められる距離（水平・studs）。
-- growGuard と OnboardService（はじめての体験で立たせる所えらび）が同じ数字を使う。scale を渡すと、その大きさになったときの距離
function StreetFightService.growBlockDist(other, scale: number?): number
	local s = scale
	if s == nil then
		local char = other and other.Character
		s = if char then char:GetScale() else 1
	end
	return C.REACH.smashKick * s + (SizeService.GIANT - 1)
end

-- ONBOARD-EARLY-001（Codex A1 P1）: 今、時間の決まり（小さくなったあとの休み・当てられて 8 秒）で大きくなれない間か。
-- 体験のために動かす前に見る（場所の決まりは、動かしたあとに growGuard が見る）
function StreetFightService.growWaiting(player): boolean
	if not FT then
		return false
	end
	local t = now()
	local at = hitAtByUser[player.UserId]
	return t < (coolUntil[player] or 0) or (at ~= nil and t - at < FT.HIT_LOCK_SECONDS)
end

local function growGuard(player)
	if not inTown(player) or SmashCombatService.inTownPair(player) then
		return "locked"
	end
	if not FT then
		return nil
	end
	local t = now()
	if t < (coolUntil[player] or 0) then
		return "wait"
	end
	local at = hitAtByUser[player.UserId]
	if at and t - at < FT.HIT_LOCK_SECONDS then
		return "wait" -- 当てられて 8 秒（街のモンコンを外していても・入り直しても）
	end
	-- 街のモンコンの相手が、大きくなった自分に技がとどく所にいる
	local root = rootOf(player)
	if root then
		for other in pairs(street) do
			local oRoot = rootOf(other)
			if other ~= player and oRoot and other.Character and not resting[other] then
				local reach = StreetFightService.growBlockDist(other)
				local d = oRoot.Position - root.Position
				if Vector3.new(d.X, 0, d.Z).Magnitude <= reach then
					return "wait"
				end
			end
		end
	end
	return nil
end

-- 見回りのたびに（ST.CHECK_INTERVAL 秒ごと）: ジムと街の出入り・組の間・13 倍の時間・HP のもどり
local function patrolSize(player, here, dt)
	local root = rootOf(player)
	if not root then
		return
	end
	local scale, busy = SizeService.scaleOf(player)
	local was = wasInTown[player]
	wasInTown[player] = here
	if not here then
		-- ジム（ホール）の中: 1 倍・変えられない・すりぬけない。HP は 100 にもどる
		if scale ~= 1 or busy then
			SizeService.resetNow(player)
		end
		SizeService.setLocked(player, true)
		SizeService.setTownJump(player, false) -- TOWN-JUMP-001: ジムの中は今までのジャンプ（天井・S1〜S8 はそのまま）
		if walker[player] then
			walker[player] = nil
			SizeService.setWalker(player, false)
		end
		if FT and not resting[player] and (hp[player] or FT.HP) < FT.HP then
			hp[player] = FT.HP
		end
		return
	end
	if was == false then
		SizeService.resetNow(player) -- ジムを出て街に入った: かならず 1 倍から（Ryota 2026-12-13）
	end
	if SmashCombatService.inTownPair(player) and keepSizeInPair and keepSizeInPair(player) then
		-- ROBOT-GIANT-FIT-001: 13 倍のナカマルとの勝負の間は、13 倍のまま（大きさは変えられない・ジャンプは街の 13 倍のジャンプ）。
		-- 13 倍の時間（25 秒）も数えない（勝負は DURATION 秒で終わる）
		SizeService.setLocked(player, true)
		SizeService.setTownJump(player, true)
		if FT and scale > 1 and not busy and player:GetAttribute("BodyGiantEnd") ~= nil then
			-- Codex A2 P2: のこりの表示を止める（大はにわと戦っている間と同じく、のこりの秒から締め切りを付け直す）
			player:SetAttribute("BodyGiantEnd", now() + math.max(0, FT.GIANT_SECONDS - (giantUsed[player] or 0)))
		end
		return
	end
	if SmashCombatService.inTownPair(player) then
		-- 街のスパー・神さま・ロボとの勝負の間は 1 倍（勝負の決まりは 1 倍の体で作ってある）
		if scale ~= 1 and not busy then
			SizeService.forceNormal(player)
		end
		SizeService.setLocked(player, true)
		SizeService.setTownJump(player, false) -- TOWN-JUMP-001: 勝負の決まりは今までのジャンプで作ってあるので、勝負の間は今のまま
		return
	end
	SizeService.setLocked(player, false)
	SizeService.setTownJump(player, true) -- TOWN-JUMP-001: 街を歩く間は、1 倍も 13 倍も体の高さに合わせたジャンプ
	-- 街を歩く体どうしはすりぬける。毎回付け直す（あとから着けた物や、勝負のあとに PlayerBodies にもどった部品）
	walker[player] = true
	SizeService.setWalker(player, true)
	if not FT then
		return
	end
	local t = now()
	-- 街のモンコンの間の 13 倍は 25 秒まで → 40 秒は 1 倍
	-- ONBOARD-FIRST10-001: はじめての体験（属性 GiantTry・サーバーの OnboardService だけが立てる）の間も数えない
	-- SOLO-GIANT-001: 街のモンコンの子が自分 1 人のときも数えない（ほかの子が着けたら、のこりから数え始める）
	local add = dt -- 今回の見回りで数える秒
	if peaceOn() then
		add = fightSeconds(player, t, dt)
	end
	-- Codex A2 P1: 打ち合ったあとの 10 秒は、街のモンコンを外しても 13 倍のままなら数える（外して着け直して、時間を止められないように）
	local counted = street[player] or (peaceOn() and add > 0)
	local free = player:GetAttribute("GiantTry") == true
		or (giantHold ~= nil and giantHold(player) == true)
		-- PEACE-GIANT-001: ほかの子がいても、打ち合っていない間は数えない。入っている時は、人数より先に「打ち合ったばかりか」を見る
		-- （打ち合った相手がすぐいなくなっても、10 秒は数える・Codex A1 P1）
		or (if peaceOn() then add <= 0 else FT.GIANT_FREE_ALONE == true and aloneOnStreet(player))
	if street[player] and scale > 1 and not busy and free then
		-- TOWN-GIANT-001: 大はにわと戦っている間は、13 倍の時間を数えない（のこりの表示はそのまま止まる）
		player:SetAttribute("BodyGiantEnd", t + math.max(0, FT.GIANT_SECONDS - (giantUsed[player] or 0)))
	elseif counted and scale > 1 and not busy then
		giantUsed[player] = (giantUsed[player] or 0) + add
		player:SetAttribute("BodyGiantEnd", t + math.max(0, FT.GIANT_SECONDS - giantUsed[player]))
		if giantUsed[player] >= FT.GIANT_SECONDS then
			giantUsed[player] = 0
			coolUntil[player] = t + FT.COOL_SECONDS
			player:SetAttribute("BodyCoolEnd", coolUntil[player])
			player:SetAttribute("BodyGiantEnd", nil)
			SizeService.forceNormal(player)
		end
	elseif player:GetAttribute("BodyGiantEnd") ~= nil then
		player:SetAttribute("BodyGiantEnd", nil)
	end
	if coolUntil[player] and t >= coolUntil[player] then
		coolUntil[player] = nil
		player:SetAttribute("BodyCoolEnd", nil)
	end
	-- 足もとの回数: 6 秒より前の分を消す
	local list = footHits[player]
	if list and not wobbling[player] then
		local keep = {}
		for _, at in ipairs(list) do
			if os.clock() - at <= FT.FOOT_WINDOW then
				table.insert(keep, at)
			end
		end
		if #keep ~= #list then
			footHits[player] = if #keep > 0 then keep else nil
			player:SetAttribute("TownWobble", if #keep > 0 then #keep else nil)
		end
	end
end

-- 守りと 8 秒の制限の時間ぎれ（UserId ごと。出ていった子の分も期限までは残す）
local function expireGuards()
	local t = now()
	for attackerId, list in pairs(blocks) do
		for victimId, untilTime in pairs(list) do
			if t >= untilTime then
				list[victimId] = nil
			end
		end
		if next(list) == nil then
			blocks[attackerId] = nil
		end
	end
	if FT then
		for userId, at in pairs(hitAtByUser) do
			if t - at >= FT.HIT_LOCK_SECONDS then
				hitAtByUser[userId] = nil
			end
		end
	end
end

local function watchPlayer(player)
	player.CharacterRemoving:Connect(function()
		StreetFightService.set(player, false, nil)
	end)
	player.CharacterAdded:Connect(function(char)
		-- TOWN-REAL1X-002: 新しい体は当たりの組を付け直す（見回りが、街にいれば TownWalkers にする）
		walker[player] = nil
		wobbling[player], footHits[player] = nil, nil
		player:SetAttribute("TownWobble", nil)
		local humanoid = char:WaitForChild("Humanoid", 5)
		if humanoid then
			humanoid.Died:Connect(function()
				StreetFightService.set(player, false, nil)
			end)
		end
	end)
end

function StreetFightService.init()
	if not (Config.FUKUOKA_TOWN.ENABLED and ST.ENABLED) then
		return
	end
	FightReadyService.setStreetHandler(toggle)
	SmashCombatService.setStreet({
		isActive = StreetFightService.isActive,
		players = StreetFightService.players,
		onLaunched = onLaunched,
		hpHit = if FT then hpHit else nil, -- TOWN-REAL1X-002
		canHit = if FT then canHit else nil,
		blocked = if FT then markFight else nil, -- PEACE-GIANT-001: ガードで止めた時も「打ち合い」に数える
	})
	if SZ then
		-- TOWN-REAL1X-002: 1 倍と 13 倍の切りかえ（サーバーが決める）
		SizeService.init()
		SizeService.setGrowGuard(growGuard)
		restGuard = growGuard
		SizeService.onAsked(function(player)
			cancelRestGrow(player) -- REST-GROW-001: 自分でボタンをおしたら（断られた時も）、サーバーの予定は取り消す（Codex A1 P1）
		end)
		SizeService.setSpeedMult(function(player)
			return if street[player] then (ST.SPEED_MULT or 1) else 1
		end)
		SizeService.onBeforeChange(function(player)
			SmashCombatService.setGuard(player, false) -- ガードの「もとの速さ」が古い大きさのまま残らないように
		end)
	end
	-- 見張り: 街を出たら外す。はじめて街に入った人に、戦えることを 1 回だけ知らせる
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(ST.CHECK_INTERVAL)
			local clock = os.clock()
			local dt = clock - last
			last = clock
			if SZ then
				expireGuards()
			end
			for _, player in ipairs(Players:GetPlayers()) do
				local here = inTown(player)
				if SZ and not resting[player] then
					patrolSize(player, here, dt) -- TOWN-REAL1X-002
				end
				-- ジムのモンコン（試合の準備・「もういちど」）のまま街に入ったら外す（街にいるまま試合に数えない・Codex PR #36 P2）
				if here and FightReadyService.isReady(player) then
					FightReadyService.setReady(player, false)
					notice(player, TX.ring_left_town)
				end
				if street[player] and not here and rootOf(player) then
					StreetFightService.set(player, false, TX.street_left)
				elseif here then
					if not welcomed[player] then
						welcomed[player] = true
						notice(player, TX.street_welcome)
						-- TOWN-004: 今ある案内に 1 行足す（どの技かは教えない）。前の案内を読むあいだを空けてから
						local calls = Config.FUKUOKA_TOWN.CALLS
						if calls and calls.ENABLED then
							task.delay(calls.WELCOME_DELAY, function()
								if player.Parent == Players and inTown(player) then
									notice(player, calls.TEXT.welcome)
								end
							end)
						end
					end
					-- BADGE-001: 福岡の街に出た記念。案内は 1 回だけ、バッジは失敗したら街にいるあいだに BadgeAwards がやり直す
					BadgeAwards.award(player, "town_walk")
				end
			end
		end
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(player)
		street[player], outs[player], lastToggle[player], welcomed[player], baseSpeed[player] = nil, nil, nil, nil, nil
		-- TOWN-REAL1X-002（守り blocks と 8 秒の hitAtByUser は UserId ごとなので、ここでは消さない・期限で消える）
		hp[player], resting[player], safeUntil[player], giantUsed[player], coolUntil[player] = nil, nil, nil, nil, nil
		downChar[player] = nil
		calmUntil[player] = nil
		lastFight[player] = nil
		cancelRestGrow(player)
		fallen[player] = nil
		footHits[player], wobbling[player], wasInTown[player], walker[player] = nil, nil, nil, nil
	end)
end

return StreetFightService
