-- TOWN-SIGNAL-001: 「タオルとどけ」（小）。広場の台を押した子が、タオルを肩にかけて、行き先の屋根の旗まで走る（1〜4 人・みんな走る係）。
-- 行き先の旗は赤くなり「ここ！」の札が出る。合図の台の矢印が、その旗の方をさす。旗にさわると「とどいた！」で次の旗へ。
-- 砂時計 DURATION 秒で「おしまい！」。出すのは、その回にみんなで届けた数だけ（1 人ずつの数・名前・順位なし・保存なし・ごほうびなし）。
-- サーバーが決める: だれが入っているか・行き先・とどいたか（場所で見る）・数・砂時計。
-- クライアントから来るのは TownSignal の "leave"・"again"・"sync" だけ（入るのは台の ProximityPrompt をサーバーが受ける）。
-- モンコン（戦う印）・街のスパー・しっぽ取りとは同時にしない（入るときと、遊んでいるあいだの両方で見る）。技は関係しない。
-- 役を分ける形（合図の係と走る係）は次の回（企画の案 docs/proposals/SIGNAL_ROOF_2026-12-06.md の 6 章）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)

local TownSignal = require(script.Parent.TownSignal)
local TownSparService = require(script.Parent.TownSparService)

local S = Config.TOWN_SIGNAL
local TICK = 0.1

local TownSignalService = {}

local members = {} -- [player] = { outFor, warned }
local memberCount = 0
local round = nil -- { endsAt, total, target }
local lastResult = {} -- [player] = os.clock()（「もう一度」を押せるのは、結果が出てから AGAIN_WINDOW 秒）
local lastRequest = {}
local center = nil :: Vector3?
local rng = Random.new()

local function notice(player, text)
	if typeof(player) == "Instance" and player.Parent then
		Remotes.Ui:FireClient(player, "notice", text)
	end
end

local function aliveRoot(player)
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return char:FindFirstChild("HumanoidRootPart")
end

local function hasMongkol(player)
	return player:GetAttribute("StreetReady") == true or player:GetAttribute("FightReady") == true
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function footY(root)
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	local hip = humanoid and humanoid.HipHeight or 0
	return root.Position.Y - root.Size.Y / 2 - hip
end

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- ---- タオル（肩にかける布・見た目だけ） ------------------------------------------------------------------

local function removeTowel(character)
	local old = character and character:FindFirstChild("TownSignalTowel")
	if old then
		old:Destroy()
	end
end

local function attachTowel(character)
	if not character then
		return
	end
	removeTowel(character)
	local chest = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso") or character:FindFirstChild("HumanoidRootPart")
	if not chest then
		return
	end
	local model = Instance.new("Model")
	model.Name = "TownSignalTowel"
	local function piece(name, size, offset, color)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.Fabric
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.Massless = true
		p.CastShadow = false
		p.CFrame = chest.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = chest
		weld.Part1 = p
		weld.Parent = p
		p.Parent = model
	end
	-- 首のうしろから両肩の前へたれる白いタオル（はしに赤い線）
	local up = chest.Size.Y / 2 + 0.08
	local front = chest.Size.Z / 2 + 0.08
	local white = Color3.fromRGB(250, 250, 250)
	piece("Neck", Vector3.new(chest.Size.X * 0.7, 0.14, chest.Size.Z + 0.2), CFrame.new(0, up, 0), white)
	for _, side in ipairs({ -1, 1 }) do
		local x = side * chest.Size.X * 0.28
		piece("Hang", Vector3.new(0.5, 1.0, 0.1), CFrame.new(x, up - 0.5, -front), white)
		piece("Line", Vector3.new(0.5, 0.14, 0.12), CFrame.new(x, up - 0.9, -front), rgb(S.TOWEL_COLOR))
	end
	model.Parent = character
end

-- ---- 旗と矢印（みんなに見える・形と色だけ・点めつなし） --------------------------------------------------

-- 旗を立てた家がこわされている（TownSmashService が当たりを消している）か。当たりの部品は 1 回さがして覚える
local houseParts = {}
local function houseDown(f)
	if not f.house then
		return false
	end
	local part = houseParts[f.house]
	if not part or not part.Parent then
		local town = f.cloth.Parent and f.cloth:FindFirstAncestor("FukuokaTown")
		local colliders = town and town:FindFirstChild("Colliders")
		part = colliders and colliders:FindFirstChild("Town13_" .. f.house)
		houseParts[f.house] = part
	end
	return part ~= nil and part:IsA("BasePart") and not part.CanCollide
end

local function showTarget()
	local target = round and round.target
	for i, f in ipairs(TownSignal.flags) do
		local on = i == target
		local down = houseDown(f)
		f.cloth.Color = on and rgb(S.TOWEL_COLOR) or rgb(S.FLAG_COLOR)
		f.mark.Enabled = on and not down
		-- 家がこわされている間は、柱と旗をかくす（空中にうかばせない・Studio 確認 2026-12-06）
		local t = down and 1 or 0
		f.cloth.Transparency = t
		if f.pole then
			f.pole.Transparency = t
		end
	end
	local arrow, at = TownSignal.arrow, TownSignal.arrowAt
	local f = target and TownSignal.flags[target]
	if arrow and at and f then
		local dir = flat(f.base - at)
		if dir.Magnitude > 0.1 then
			arrow:PivotTo(CFrame.lookAt(at, at + dir))
		end
	end
end

local function showCount()
	local label = TownSignal.countLabel
	local gui = label and label.Parent
	if label and gui and gui:IsA("BillboardGui") then
		gui.Enabled = round ~= nil
		label.Text = round and string.format(S.TEXT.count, round.total) or ""
	end
end

-- 次の行き先（今の旗とはちがう旗。順番は毎回変わるが、ごほうびではない）
-- 家がこわされている旗は行き先にしない（全部こわされていたら、どれでもよい）
local function nextTarget()
	local n = #TownSignal.flags
	local choices, near = {}, {}
	local from = round.target and TownSignal.flags[round.target]
	for i, f in ipairs(TownSignal.flags) do
		if i ~= round.target and not houseDown(f) then
			-- 今の旗から MIN_HOP 以上はなれた旗を先にえらぶ（となりへ行くだけだと、すぐ終わってしまう・Studio 確認 2026-12-06）
			if not from or flat(f.base - from.base).Magnitude >= S.MIN_HOP then
				table.insert(choices, i)
			else
				table.insert(near, i)
			end
		end
	end
	if #choices == 0 then
		choices = near -- 遠い旗の家が全部こわされているときは、近い旗でもよい
	end
	local pick
	if #choices > 0 then
		pick = choices[rng:NextInteger(1, #choices)]
	else
		pick = rng:NextInteger(1, n)
		if round.target and n > 1 and pick == round.target then
			pick = pick % n + 1
		end
	end
	round.target = pick
	showTarget()
end

-- 旗の見え方を、家がこわされた・もどったのに合わせる（0.1 秒ごと・変わったときだけ書く）
local lastDown = {}
local function watchHouses()
	local changed = false
	for i, f in ipairs(TownSignal.flags) do
		local down = houseDown(f)
		if lastDown[i] ~= down then
			lastDown[i] = down
			changed = true
		end
	end
	if not changed then
		return
	end
	local f = round and round.target and TownSignal.flags[round.target]
	if f and houseDown(f) then
		nextTarget() -- 行き先の家がこわされたら、次の旗へ（数はふやさない）
	else
		showTarget()
	end
end

-- ---- 知らせ ----------------------------------------------------------------------------------------------

local function sendState(player, done)
	if typeof(player) ~= "Instance" or not player.Parent then
		return
	end
	local m = members[player]
	local canAgain = lastResult[player] ~= nil and os.clock() - lastResult[player] <= S.AGAIN_WINDOW
	Remotes.TownSignal:FireClient(player, "state", {
		playing = m ~= nil,
		left = (m and round) and math.max(0, math.ceil(round.endsAt - os.clock())) or nil,
		count = (m and round) and round.total or nil, -- みんなで届けた数（その回）
		done = done, -- { count }（結果の板）
		canAgain = canAgain,
	})
end

local function sendAll()
	for player in pairs(members) do
		sendState(player)
	end
end

-- ---- 入る・ぬける・終わる --------------------------------------------------------------------------------

local function remove(player, text, done)
	if not members[player] then
		return
	end
	members[player] = nil
	memberCount -= 1
	removeTowel(player.Character)
	if player.Parent then
		player:SetAttribute("SignalPlaying", nil)
		if text then
			notice(player, text)
		end
		sendState(player, done)
	end
end

local function endRound(showResult)
	local r = round
	if not r then
		return
	end
	round = nil
	showTarget()
	showCount()
	local now = os.clock()
	local list = {}
	for player in pairs(members) do
		table.insert(list, player)
	end
	for _, player in ipairs(list) do
		local done = nil
		if showResult then
			done = { count = r.total }
			lastResult[player] = now
		end
		remove(player, nil, done)
	end
end

local function leave(player, text)
	if not members[player] then
		return
	end
	remove(player, text)
	if memberCount == 0 then
		endRound(false)
	end
end

local function join(player, viaPrompt)
	if not (S and S.ENABLED) or members[player] then
		return
	end
	local hrp = aliveRoot(player)
	-- 「もう一度」は遊ぶ範囲（RADIUS）の中ならどこでも入れる。回は屋根の上（台から 26〜52 studs）で終わることが多く、
	-- 台の近く（JOIN_DISTANCE）に限ると、ほとんど毎回はじかれた（Studio 確認 2026-12-06）
	local limit = viaPrompt and S.JOIN_DISTANCE or S.RADIUS
	local near = hrp and center and flat(hrp.Position - center).Magnitude <= limit
	if not hrp or not Arena.inTown(hrp.Position) or not near then
		-- 「もう一度」を台から遠い所でおした子には、わけを知らせる（だまって何も起きないと、こわれたように見える）
		if hrp and not viaPrompt and lastResult[player] and os.clock() - lastResult[player] <= S.AGAIN_WINDOW then
			notice(player, S.TEXT.back)
		end
		return
	end
	if hasMongkol(player) then
		notice(player, S.TEXT.mongkol)
		return
	end
	if TownSparService.isSparring(player) then
		notice(player, S.TEXT.busy)
		return
	end
	if player:GetAttribute("TailPlaying") == true then
		notice(player, S.TEXT.tail)
		return
	end
	if memberCount >= S.MAX_PLAYERS then
		notice(player, S.TEXT.full)
		return
	end
	if not viaPrompt then
		if not lastResult[player] or os.clock() - lastResult[player] > S.AGAIN_WINDOW then
			return
		end
	end
	lastResult[player] = nil
	local first = round == nil
	if first then
		round = { endsAt = os.clock() + S.DURATION, total = 0, target = nil }
		nextTarget()
		showCount()
	end
	members[player] = { outFor = 0, warned = false }
	memberCount += 1
	player:SetAttribute("SignalPlaying", true) -- ほかの遊び（しっぽ取り・名所の話・コーチのひとこと）が見る
	attachTowel(player.Character)
	notice(player, first and S.TEXT.start or S.TEXT.join)
	sendState(player)
end

-- ---- とどいたかの判定（サーバー・0.1 秒ごと） ------------------------------------------------------------

local function tick()
	watchHouses()
	local r = round
	if not r then
		return
	end
	local now = os.clock()
	if now >= r.endsAt then
		endRound(true)
		return
	end
	local f = TownSignal.flags[r.target]
	local reached = false
	local list = {}
	for player in pairs(members) do
		table.insert(list, player)
	end
	for _, player in ipairs(list) do
		local m = members[player]
		local hrp = aliveRoot(player)
		if not hrp or hasMongkol(player) or player:GetAttribute("TailPlaying") == true or TownSparService.isSparring(player) then
			-- 戦い・ほかの遊びに移った子は、すぐぬける（同時には成り立たない）
			leave(player, hrp and S.TEXT.left_game or nil)
		else
			local out = flat(hrp.Position - center).Magnitude > S.RADIUS or not Arena.inTown(hrp.Position)
			if out then
				m.outFor += TICK
				if not m.warned and m.outFor >= S.OUT_WARN then
					m.warned = true
					notice(player, S.TEXT.back)
				end
				if m.outFor >= S.OUT_LEAVE then
					leave(player, S.TEXT.left_game)
				end
			else
				m.outFor, m.warned = 0, false
				if f and not reached and flat(hrp.Position - f.base).Magnitude <= S.REACH and math.abs(footY(hrp) - f.base.Y) <= S.REACH_Y then
					reached = true -- 同じ時に 2 人着いても、1 か所は 1 回
				end
			end
		end
	end
	if reached and round == r then
		r.total += 1
		nextTarget()
		showCount()
		for player in pairs(members) do
			notice(player, S.TEXT.got)
		end
		sendAll()
	end
end

local function onRequest(player, intent)
	local now = os.clock()
	if lastRequest[player] and now - lastRequest[player] < S.REQUEST_INTERVAL then
		return
	end
	lastRequest[player] = now
	if intent == "leave" then
		lastResult[player] = nil
		leave(player, S.TEXT.left_game)
		sendState(player)
	elseif intent == "again" then
		join(player, false)
		if not members[player] then
			sendState(player)
		end
	elseif intent == "sync" then
		sendState(player)
	end
end

function TownSignalService.isPlaying(player)
	return members[player] ~= nil
end

function TownSignalService.init()
	if not (S and S.ENABLED and Config.FUKUOKA_TOWN.ENABLED) then
		return
	end
	local c = Workspace:GetAttribute("SignalCenter")
	local prompt = TownSignal.prompt
	if typeof(c) ~= "Vector3" or not prompt or #TownSignal.flags == 0 then
		return -- 街か台が無い place
	end
	center = c
	showTarget()
	prompt.Triggered:Connect(function(player)
		local now = os.clock()
		if lastRequest[player] and now - lastRequest[player] < S.REQUEST_INTERVAL then
			return
		end
		lastRequest[player] = now
		join(player, true)
	end)
	Remotes.TownSignal.OnServerEvent:Connect(function(player, intent)
		if typeof(intent) ~= "string" then
			return
		end
		onRequest(player, intent)
	end)
	local function watchPlayer(player)
		player.CharacterAdded:Connect(function()
			leave(player, nil) -- 出直したら、ぬける
		end)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		watchPlayer(player)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(player)
		leave(player, nil)
		lastResult[player], lastRequest[player] = nil, nil
	end)
	task.spawn(function()
		while true do
			task.wait(TICK)
			local ok, err = pcall(tick)
			if not ok then
				warn("[TownSignalService] " .. tostring(err))
			end
		end
	end)
end

return TownSignalService
