-- P1-SMASH-001: モンコン（FightReady）の着け外し。FightReady の真実はここ（サーバー）。クライアントは意図を送るだけ。
-- 取得は 2 通り: リングサイドの ProximityPrompt（MongkhonStand）と、リング近傍 HUD のボタン（ToggleFightReady）。同じ操作でトグル。
-- 外れる条件: 自分で外す・キャラクターがいなくなる（リスポーン・退出）・リングから十分離れる（init の見張り）。
-- ヒット・リングアウトは P1-SMASH-002/003 が setReady(false) を呼ぶ。
-- 遊ぶ場所のジム（Arena: 図面ベースの Config.GYM_PLAN が既定・Cluster 版は Config.WORLD_CLUSTER）が無ければ何もしない（init が即 return）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)

local K, S = Config.WORLD_CLUSTER, Config.SMASH

local FightReadyService = {}

local ready = {} -- [player] = true（FightReady 中）
local lastToggle = {} -- [player] = os.clock()
local lastSync = {} -- [player] = os.clock()（"sync" の頻度制限。HUD は 2 秒おきなので 1 秒に 1 回で足りる）
local welcomed = {} -- [player] = true（最初の案内は 1 回だけ）
local active = false
-- 試合（SmashMatchService）との接続口。無いとき（nil）は何も変わらない
local stateProvider = nil -- () -> table。SmashState に足す項目（phase・endsAt など）
local joinGate = nil -- (player) -> boolean, string?。モンコンを「着ける」前の確認（試合の人数・観戦中）
local readyListeners = {} -- 着け外しが変わったとき呼ぶ関数
local streetHandler = nil -- TOWN-002: (player) -> boolean。街の中なら StreetFightService が受けて true を返す（ジムのモンコンは着けない）

-- リング中心（Roblox の studs）。図面ベースのジムが遊ぶ場所なら図面のリング、そうでなければ Cluster 版（Arena が決める）
local function ringCenter()
	return Arena.ringCenter()
end

local function horizontalDistanceToRing(player)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return math.huge
	end
	local d = hrp.Position - ringCenter()
	return Vector3.new(d.X, 0, d.Z).Magnitude -- 高さは見ない
end

local function snapshot()
	local map, count = {}, 0
	for player in pairs(ready) do
		map[tostring(player.UserId)] = true
		if not (type(player) == "table" and player.IsCoach) then
			count += 1 -- コーチダミーは人数に数えない
		end
	end
	local snap = {
		phase = "idle", -- 試合があるときは provider が "running"／"result" にする
		idleText = S.IDLE_TEXT,
		ready = map, -- [userId の文字列] = true
		readyCount = count,
		ringCenter = ringCenter(),
		radius = S.READY_RADIUS_STUDS,
	}
	if stateProvider then
		for k, v in pairs(stateProvider()) do
			snap[k] = v
		end
	end
	return snap
end

local function broadcast()
	Remotes.SmashState:FireAllClients(snapshot())
end

-- 周りの人にも見える印（ゴールドの輪郭）。見た目だけ
local function setMark(player, on)
	local char = player.Character
	if not char then
		return
	end
	local mark = char:FindFirstChild("FightReadyMark")
	if on and not S.SHOW_READY_HIGHLIGHT then
		return -- Config.SMASH.SHOW_READY_HIGHLIGHT=false のときは輪郭を付けない（外す側は下でそのまま動く）
	end
	if on and not mark then
		mark = Instance.new("Highlight")
		mark.Name = "FightReadyMark"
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

function FightReadyService.isReady(player)
	return ready[player] == true
end

-- P1-SMASH-002/003 からも使う（リングアウト・ストック 0 などで外す）
-- TOWN-002: 街のモンコン（StreetReady）を着けている人・街の中にいる人は、ジムのモンコン（試合）を着けられない
-- （街の入口はリングから受け付けの距離の内側にあるので、距離だけでは分けられない・Codex PR #35 P1）
local function streetBlocked(player)
	if typeof(player) ~= "Instance" then
		return false -- コーチダミー（代役の表）
	end
	if player:GetAttribute("StreetReady") == true then
		return true
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return hrp ~= nil and Arena.inTown(hrp.Position)
end

function FightReadyService.setReady(player, value)
	if value and typeof(player) == "Instance" and player:GetAttribute("StreetReady") == true then
		return -- 最後の守り: どの経路からでも、街のモンコンのままジムのモンコンにはしない
	end
	local newValue = value and true or nil
	if ready[player] == newValue then
		return
	end
	ready[player] = newValue
	player:SetAttribute("FightReady", newValue) -- 他のサービス・確認用に読める（true または nil）
	setMark(player, value)
	if active then
		broadcast()
	end
	for _, listener in ipairs(readyListeners) do
		task.spawn(listener, player, newValue == true)
	end
end

function FightReadyService.setStateProvider(fn)
	stateProvider = fn
end

function FightReadyService.setJoinGate(fn)
	joinGate = fn
end

-- ONBOARD-30S-001: 試合の確認（joinGate）のあとに見る、もう 1 つの確認（OnboardService が使う）。nil で何もしない
local extraGate = nil
function FightReadyService.setExtraJoinGate(fn)
	extraGate = fn
end

-- 着ける前の確認をまとめて見る。戻り値: ok, reason
local function checkJoin(player)
	if joinGate then
		local ok, reason = joinGate(player)
		if not ok then
			return false, reason
		end
	end
	if extraGate then
		local ok, reason = extraGate(player)
		if not ok then
			return false, reason
		end
	end
	return true
end

function FightReadyService.setStreetHandler(fn)
	streetHandler = fn
end

function FightReadyService.onReadyChanged(fn)
	table.insert(readyListeners, fn)
end

-- SmashState をみんなに送り直す（試合の状態が変わったとき）
function FightReadyService.refresh()
	if active then
		broadcast()
	end
end

function FightReadyService.readyCount()
	local n = 0
	for _ in pairs(ready) do
		n += 1
	end
	return n
end

function FightReadyService.readyPlayers()
	local list = {}
	for player in pairs(ready) do
		table.insert(list, player)
	end
	return list
end

local function notice(player, text)
	if typeof(player) == "Instance" then -- コーチダミー（代役の表）には送らない
		Remotes.Ui:FireClient(player, "notice", text)
	end
end

-- Prompt・HUD の両方から呼ばれる。want: nil（入れかえ）| true（着ける）| false（外す）。今がもうそのとおりなら何もしない
local function toggle(player, want)
	if streetHandler and streetHandler(player, want) then
		return -- TOWN-002: 街の中（リングなしで戦う）。StreetFightService が受けた
	end
	local now = os.clock()
	if lastToggle[player] and now - lastToggle[player] < S.READY_TOGGLE_INTERVAL then
		return
	end
	lastToggle[player] = now

	if horizontalDistanceToRing(player) > S.READY_RADIUS_STUDS + S.READY_TOLERANCE_STUDS then
		notice(player, S.TEXT.notice_far)
		return
	end
	local value = not ready[player]
	if want ~= nil and value ~= want then
		return -- ONBOARD-30S-001: もう着けている人の「着ける」・外している人の「外す」（押した時とサーバーの今がずれた）
	end
	if value then
		local ok, reason = checkJoin(player)
		if not ok then
			if reason then
				notice(player, reason)
			end
			return -- 試合の人数がいっぱい・観戦中・結果の表示中
		end
	end
	FightReadyService.setReady(player, value)
	notice(player, value and S.TEXT.notice_on or S.TEXT.notice_off)
end

-- P1-REMATCH-001: 「着ける」「外す」をはっきり指定する（結果の画面の「もういちど」「さんぽ」）。
-- トグルと違い、同じ指定を何度送っても結果は同じ（押す順や連打で入れ替わらない）。距離と人数の確認は toggle と同じ。
-- 戻り値: 指定どおりの状態になったら true
function FightReadyService.request(player, value)
	if not value then
		if ready[player] then
			FightReadyService.setReady(player, false)
			notice(player, S.TEXT.notice_off)
		end
		return true
	end
	if streetBlocked(player) then
		-- 結果の画面の「もういちど」でも、街からは試合に入らない。すでに着けていても外す（Codex PR #36 P2）
		if ready[player] then
			FightReadyService.setReady(player, false)
		end
		notice(player, Config.FUKUOKA_TOWN.TEXT.street_no_match)
		return false
	end
	if ready[player] then
		return true
	end
	if horizontalDistanceToRing(player) > S.READY_RADIUS_STUDS + S.READY_TOLERANCE_STUDS then
		notice(player, S.TEXT.notice_far)
		return false
	end
	do
		local ok, reason = checkJoin(player)
		if not ok then
			if reason then
				notice(player, reason)
			end
			return false
		end
	end
	FightReadyService.setReady(player, true)
	notice(player, S.TEXT.notice_on)
	return true
end

local function watchPlayer(player)
	-- キャラクターがいなくなったら（リスポーン含む）モンコン OFF（S3）
	player.CharacterRemoving:Connect(function()
		FightReadyService.setReady(player, false)
	end)
	local function onCharacter(char)
		local humanoid = char:WaitForChild("Humanoid", 5)
		if humanoid then
			humanoid.Died:Connect(function()
				FightReadyService.setReady(player, false)
			end)
		end
		-- 入ってきた人に今の状態を送る（クライアントの準備が間に合わないことがあるので少し待つ）
		task.delay(2, function()
			if player.Parent then
				Remotes.SmashState:FireClient(player, snapshot())
			end
		end)
		-- ジムに出現した人への最初の案内（1 回だけ・短いひらがなの言葉。保存データの到着を待たずサーバーから送る）
		if not welcomed[player] and Workspace:GetAttribute("SpawnInGym") == true then
			welcomed[player] = true
			local noProps = Workspace:GetAttribute("GymPropsMissing") == true -- リング・サンドバッグが無い place では、それを案内しない
			-- ONBOARD-30S-001: モンコンを着けている（練習・試合へ向かっている）あいだは、緑のボタン・サンドバッグの案内は出さない
			-- （はじめての人は出現して 2 秒で練習に入るので、目をそらさないように）。看板の案内は、モンコンを外してから出す
			-- ONBOARD-FIRST10-001: はじめての人は 2 秒ほどで街の体験へ運ばれる。街のモンコン・体験の間（属性 StreetReady・GiantTry）は、
			-- ジムの案内で「光る輪のビルを…」を上書きしない（Studio の確かめで、街の中に「緑のボタンを…」が出た）
			local function away()
				if ready[player] or player:GetAttribute("StreetReady") == true or player:GetAttribute("GiantTry") == true then
					return true
				end
				-- 街の中にいる間も出さない（体験をやめたあと・街のモンコンが外れたあとに、街で「サンドバッグが…」が出た）
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				return hrp ~= nil and hrp:IsA("BasePart") and Arena.inTown(hrp.Position)
			end
			task.delay(3, function()
				if player.Parent and not away() then
					notice(player, noProps and S.TEXT.welcome1_noprops or S.TEXT.welcome1)
				end
			end)
			if not noProps then
				task.delay(8, function()
					if player.Parent and not away() then
						notice(player, S.TEXT.welcome2)
					end
				end)
			end
			task.delay(13, function()
				local waited = 0
				while player.Parent and away() and waited < 900 do
					task.wait(2)
					waited += 2
				end
				if player.Parent and not away() then
					notice(player, S.TEXT.welcome3) -- 保護者向けの看板（FR-1.3）の場所。出現時の視野の外にあるので口頭で教える
				end
			end)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character) -- init 時点ですでにいるキャラクター（CharacterAdded を取り逃がさない）
	end
end

function FightReadyService.init()
	if not (K.ENABLED or Arena.planPrimary()) then
		return -- 遊ぶ場所のジムが無い（旧実装そのまま）。何も作らない・何も聞かない
	end
	active = true

	-- ProximityPrompt（StageColliderBuilder が仮置きした Enabled=false の台）を使えるようにする
	local world = Workspace:FindFirstChild("SmashWorld")
	local stand = world and world:FindFirstChild("MongkhonStand")
	local prompt = stand and stand:FindFirstChildOfClass("ProximityPrompt")
	if prompt and S.STAND_PROMPT == false then
		-- HUD-PROMPT-CUT-001（Ryota 2026-12-14「最初のモンコンを着ける・外すは、下にたたかうボタンがあるので削除して」）:
		-- モンコン台に近づくと出る「モンコン台／モンコンを着ける／外す」（E キー）は出さない。着ける・外すは画面の「たたかう！」「やめる」で
		prompt:Destroy()
	elseif prompt then
		prompt.ActionText = S.TEXT.prompt_action
		prompt.ObjectText = S.TEXT.prompt_object
		prompt.Enabled = true
		prompt.Triggered:Connect(toggle)
	elseif S.STAND ~= false then -- HUD-STAND-CUT-001: 台を作らないときは、無くて正しいので知らせない
		warn("[FightReadyService] MongkhonStand の Prompt がない（StageColliderBuilder が先に動く必要がある）")
	end

	Remotes.ToggleFightReady.OnServerEvent:Connect(function(player, intent)
		if intent == "sync" then
			local now = os.clock()
			if lastSync[player] and now - lastSync[player] < 1 then
				return
			end
			lastSync[player] = now
			Remotes.SmashState:FireClient(player, snapshot())
		elseif intent == "toggle" then
			toggle(player)
		elseif intent == "on" then
			toggle(player, true) -- ONBOARD-30S-001: HUD のボタン（見えている字のとおり）
		elseif intent == "off" then
			toggle(player, false)
		end -- それ以外は捨てる
	end)

	-- 離れたら OFF（人間が推奨案を承認 2026-11-18）。サーバーが見張る。HUD の範囲（20）の外でも、許容（10）の内側なら ON のまま
	task.spawn(function()
		local limit = S.READY_RADIUS_STUDS + S.READY_TOLERANCE_STUDS
		while true do
			task.wait(S.READY_AWAY_CHECK_INTERVAL)
			for _, player in ipairs(FightReadyService.readyPlayers()) do -- 一覧は複製なので、ループ中に外しても安全
				if horizontalDistanceToRing(player) > limit then
					FightReadyService.setReady(player, false)
					notice(player, S.TEXT.notice_left)
				end
			end
		end
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(player)
		lastToggle[player] = nil
		lastSync[player] = nil
		welcomed[player] = nil
		if ready[player] then
			ready[player] = nil
			broadcast()
		end
	end)
end

return FightReadyService
