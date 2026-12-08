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

local FightReadyService = require(script.Parent.FightReadyService)
local BadgeAwards = require(script.Parent.BadgeAwards) -- BADGE-001
local SmashCombatService = require(script.Parent.SmashCombatService)

local C = Config.SMASH.COMBAT
local ST = Config.FUKUOKA_TOWN.STREET
local TX = Config.FUKUOKA_TOWN.TEXT

local StreetFightService = {}

local street = {} -- [player] = true（街のモンコンを着けている）
local outs = {} -- [player] = 強くふっとばされた回数
local lastToggle = {} -- [player] = os.clock()
local welcomed = {} -- [player] = true（街に入ったときの案内は 1 回だけ）
local baseSpeed = {} -- [player] = { humanoid, speed }（TOWN-015: 着ける前の歩く速さ。外したら戻す）

-- TOWN-015: 街のモンコンのあいだは歩く速さを ST.SPEED_MULT 倍に。ガード（歩く速さを落として、とくと戻す）と重ならないよう、先にガードをとく
local function applySpeed(player, on)
	SmashCombatService.setGuard(player, false)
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

function StreetFightService.isActive(player)
	return street[player] == true
end

-- TOWN-SPAR-001: 街のスパーが終わったとき、「3 回で外れる」の回数を 0 にもどす（HUD ののこりを OUTS にもどすのと合わせる・Codex #235 P2）
function StreetFightService.resetOuts(player)
	if street[player] then
		outs[player] = 0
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

-- 着ける・外す。text は外したときに知らせる言葉（nil なら知らせない）
function StreetFightService.set(player, value, text)
	local newValue = value and true or nil
	if street[player] == newValue then
		return
	end
	street[player] = newValue
	outs[player] = 0
	player:SetAttribute("StreetReady", newValue) -- クライアントの HUD（技のボタン・のこりの数）が見る
	setMark(player, value)
	applySpeed(player, value)
	-- ゲージは 0 から・のこりは OUTS（HUD の ●○ にそのまま出る）。街の成績はジムの成績と別（外すと消して、HUD はジムの成績に戻る）
	SmashCombatService.resetCharge(player) -- P2-JOB-001: 着けても外しても、必殺ゲージは 0 から（ジムでためた分を街へ持ちこまない）
	if value then
		SmashCombatService.setStreetStats(player, 0, ST.OUTS, ST.OUTS)
	else
		SmashCombatService.clearStreetStats(player)
		for _, fn in ipairs(offHooks) do
			task.spawn(fn, player)
		end
	end
	if text then
		notice(player, text)
	end
end

-- ジムのモンコンのボタン・台から呼ばれる（FightReadyService.setStreetHandler）。街の中なら、ここで受けて true を返す
local function toggle(player)
	if not inTown(player) and not street[player] then
		return false -- 街の外: ジムのモンコン（今までどおり）
	end
	local now = os.clock()
	if lastToggle[player] and now - lastToggle[player] < Config.SMASH.READY_TOGGLE_INTERVAL then
		return true
	end
	lastToggle[player] = now
	if street[player] then
		StreetFightService.set(player, false, Config.SMASH.TEXT.notice_off)
	else
		FightReadyService.setReady(player, false) -- ジムのモンコンとは同時に着けない
		StreetFightService.set(player, true, string.format(TX.street_on, ST.OUTS))
	end
	return true
end

-- SmashCombatService が、街のモンコンの人に技が当たったあとに呼ぶ。power = ふっとびの強さ（studs/秒）
local function onLaunched(victim, power)
	if not street[victim] then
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

local function watchPlayer(player)
	player.CharacterRemoving:Connect(function()
		StreetFightService.set(player, false, nil)
	end)
	player.CharacterAdded:Connect(function(char)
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
	})
	-- 見張り: 街を出たら外す。はじめて街に入った人に、戦えることを 1 回だけ知らせる
	task.spawn(function()
		while true do
			task.wait(ST.CHECK_INTERVAL)
			for _, player in ipairs(Players:GetPlayers()) do
				local here = inTown(player)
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
	end)
end

return StreetFightService
