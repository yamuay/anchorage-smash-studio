-- P2-LORE-001: コーチのひとこと（設計 docs/phase2/FUKUOKA_MUAYTHAI_DESIGN.md 4-2・1 段目）。
-- 戦いの外の、もう起きている場面にだけ、ムエタイと福岡の本当の話を 1 行そえる:
--   1 人の練習の始まり（SmashMatchService が今月の技の 1 行のあとに呼ぶ）・結果の画面・街の地区に入ったとき・行事のあいだに街へ出たとき。
-- どれを出すかはサーバーが決める（場所・日本の時間の月と行事・この回の遊びでまだ出していない物を先に）。送るのは表の id だけ
-- （Remotes.Ui "lore"。文はクライアントが LoreBook から出す＝サーバーから自由な文は送らない）。新しい Remote なし。
-- 1 人に COOLDOWN 秒に 1 つまで。試合で戦っているあいだは出さない。クイズ・正解・ごほうび・保存は無い（ノートとバッジは 2 段目）。
-- だれが何を見たかは数えない・集めない。Config.LORE.ENABLED = false で何もしない。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local LoreBook = require(Shared.LoreBook)
local WorldClock = require(Shared.WorldClock)
local Arena = require(Shared.Arena)
local TownDistricts = require(script.Parent.TownDistricts)

local LoreService = {}

local L = Config.LORE

local lastAt = {} -- [player] = os.clock()
local shown = {} -- [player] = { [id] = true }（この回の遊びのあいだだけ・保存しない）
local districtSeen = {} -- [player] = { [地区の id] = true }
local eventSeen = {} -- [player] = true（この回の遊びで、行事のひとことを出した）
local lastDistrict = {} -- [player] = 地区の id
local entry = {} -- [player] = 地区の入場の番号（地区が変わるたびに +1）
local isFighting = function(_)
	return false
end

local function enabled()
	return L ~= nil and L.ENABLED == true
end

local function today()
	return WorldClock.stateAt(os.time())
end

-- place の候補から 1 つえらぶ。この回でまだ出していない物を先に、その中でも今月の物を先に。全部出していたら、どれか 1 つ
local function choose(player, place, month)
	local seen = shown[player] or {}
	local fresh, freshMonth, all = {}, {}, {}
	for _, card in ipairs(LoreBook.LIST) do
		if LoreBook.has(card, place) then
			table.insert(all, card)
			if not seen[card.id] then
				table.insert(fresh, card)
				if card.months and table.find(card.months, month) then
					table.insert(freshMonth, card)
				end
			end
		end
	end
	local pool = (#freshMonth > 0 and freshMonth) or (#fresh > 0 and fresh) or all
	if #pool == 0 then
		return nil
	end
	return pool[math.random(1, #pool)]
end

-- いま出してよいか（間かく・戦っていない）。inPractice = 1 人の練習の始まり（コーチがしゃべる場面）なので、戦っている扱いにしない
function LoreService.canSay(player, inPractice)
	if not enabled() or typeof(player) ~= "Instance" or not player.Parent then
		return false
	end
	if not inPractice and isFighting(player) then
		return false
	end
	local t = lastAt[player]
	return t == nil or os.clock() - t >= L.COOLDOWN
end

-- place のひとことを 1 つえらんで、印をつけて返す（送らない）。出せないときは nil
function LoreService.pick(player, place, inPractice)
	if not LoreService.canSay(player, inPractice) then
		return nil
	end
	local card = choose(player, place, today().date.month)
	if not card then
		return nil
	end
	lastAt[player] = os.clock()
	shown[player] = shown[player] or {}
	shown[player][card.id] = true
	return card
end

function LoreService.send(player, card)
	if card and typeof(player) == "Instance" and player.Parent then
		Remotes.Ui:FireClient(player, "lore", card.id)
	end
end

-- えらんで送る。送った表の行を返す（出さなかったら nil）
function LoreService.say(player, place)
	local card = LoreService.pick(player, place)
	LoreService.send(player, card)
	return card
end

-- 街: 地区に入ったとき（その回で 1 回目の地区だけ）。行事のあいだは、はじめの 1 回を行事のひとことにする
local function checkTown()
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local pos = hrp and hrp:IsA("BasePart") and hrp.Position or nil
		local district = pos and Arena.inTown(pos) and TownDistricts.at(pos) or nil
		local id = district and district.id or nil
		if id ~= lastDistrict[player] then
			lastDistrict[player] = id
			entry[player] = (entry[player] or 0) + 1 -- 入場ごとの番号（出て入り直したのも区別する）
			if id then
				local seen = districtSeen[player] or {}
				districtSeen[player] = seen
				if not seen[id] and LoreService.canSay(player) then
					local place, isEvent = id, false
					if not eventSeen[player] then
						for _, ev in ipairs(today().events) do
							local card = choose(player, ev, 0)
							if card and not (shown[player] and shown[player][card.id]) then
								place, isEvent = ev, true
								break
							end
						end
					end
					-- 送れたときだけ既読にする。送る時に、予約した入場（同じ地区・同じ入り方）のままか確かめる
					-- （4.5 秒のうちに出た・別の地区へ動いた・街のモンコンを着けたときは送らず、次に入ったときに出せる。Codex PR #99 P2）
					local myEntry = entry[player]
					task.delay(L.DISTRICT_DELAY, function()
						if not player.Parent or entry[player] ~= myEntry or lastDistrict[player] ~= id then
							return
						end
						if LoreService.say(player, place) then
							if isEvent then
								eventSeen[player] = true
							else
								seen[id] = true
							end
						end
					end)
				end
			end
		end
	end
end

-- deps.isFighting(player) → bool（試合で戦っているあいだは出さない）
function LoreService.init(deps)
	if not enabled() then
		return
	end
	if deps and deps.isFighting then
		isFighting = deps.isFighting
	end
	Players.PlayerRemoving:Connect(function(player)
		lastAt[player], shown[player], districtSeen[player], eventSeen[player], lastDistrict[player], entry[player] = nil, nil, nil, nil, nil, nil
	end)
	task.spawn(function()
		while true do
			task.wait(L.CHECK_SECONDS)
			local ok, err = pcall(checkTown)
			if not ok then
				warn("[LoreService] 街の見回りに失敗: " .. tostring(err))
			end
		end
	end)
end

return LoreService
