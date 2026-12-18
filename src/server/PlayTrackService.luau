-- PLAY-TRACK-001: どんな行動をした人が長く遊ぶかを、名前なしの集計で見る（運営用）。
-- オーナーの指示（2026-12-19「プレイヤーがどのような行動でプレイが続くのかトラッキングできるようにして、
-- 機能を追加したり改善することで1週間で達成するプランにして。」）。ON/OFF は Config.PLAY_TRACK.ENABLED。
-- 子どもの安全と規約のための決まり:
--   ・送り先は Roblox の解析（AnalyticsService のカスタムイベント）だけ。外のサービス・シートへは送らない。
--   ・送るのは、決まった英字の印（していること・した事・時間の区切り・はじめての人か）と秒だけ。
--     名前・UserId・表示名・チャット・場所の細かい数字は送らない。Roblox の画面には人数の集計だけが出る。
--   ・クライアントからは何も受け取らない（Remote なし）。サーバーが知っている出来事と、サーバーが見た様子だけ。
--   ・保存しない（DataStore なし）。画面の文もふえない。遊びの中身（強さ・当たり・ごほうび）は変えない。
--   ・Studio では送らない（IN_STUDIO = true のときだけ送る）。
-- イベント（どれもカスタムフィールド 3 つまで。組み合わせは 8,000 より ずっと少ない）:
--   PlayAt    … 入ってから MARKS の秒まで残った時に 1 回ずつ。 [Mark・そのとき していること State・New]
--   PlayDo    … その回ではじめて ある事をした時に 1 回。        [した事 Act・した時の区切り At・New]
--   PlayKept  … KEPT_MARKS の秒まで残った時、それまでにした事ごとに 1 回。 [Act・Mark・New]
--   PlayLeave … 出て行く時に 1 回（値 = 遊んだ秒）。           [長さの区切り Len・最後に していたこと Last・New]
--   PlayDid   … 出て行く時、その回にした事ごとに 1 回。          [Act・Len・New]
-- 読み方の例: PlayKept(Act=building, Mark=m05) ÷ PlayAt(Mark=m05) = 5 分残った人のうちビルをこわした人の割合。
--            PlayLeave を Last で分けると、何をしている時に帰るかが分かる。
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Arena = require(Shared.Arena)
local Remotes = require(Shared.Remotes)

local T = Config.PLAY_TRACK

local PlayTrackService = {}

local F1 = Enum.AnalyticsCustomFieldKeys.CustomField01.Name
local F2 = Enum.AnalyticsCustomFieldKeys.CustomField02.Name
local F3 = Enum.AnalyticsCustomFieldKeys.CustomField03.Name

-- [player] = { t0, did = { [act] = true }, list = { act… }, last = していること, mark = 次の MARKS の番号, new = bool? }
local sessions = {}
local FightReadyService, SmashMatchService, TownSparService -- init で読む（たがいに読み合わないように）

local function enabled(): boolean
	if not (type(T) == "table" and T.ENABLED == true) then
		return false
	end
	return T.IN_STUDIO == true or not RunService:IsStudio()
end

-- 長さの区切り（秒 → 決まった英字）。LEN = { { 上限の秒, 名前 }… }。どれにも入らなければ LEN_OVER
local function lenOf(seconds: number): string
	for _, row in ipairs(T.LEN) do
		if seconds < row[1] then
			return row[2]
		end
	end
	return T.LEN_OVER
end

local function newOf(s): string
	return if s.new == true then "new" elseif s.new == false then "back" else "unknown"
end

local function send(player, name: string, value: number, a: string, b: string, c: string)
	pcall(function()
		AnalyticsService:LogCustomEvent(player, name, value, { [F1] = a, [F2] = b, [F3] = c })
	end)
end

-- 今 していること（サーバーが見た様子だけ）。決まった英字のどれか
local function stateOf(player): string
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return "none" -- 体がない（出直しの間など）
	end
	if player:GetAttribute("GiantTry") ~= nil then
		return "try" -- はじめての体験（光る輪のビル）
	end
	if TownSparService and TownSparService.isSparring(player) then
		return "townSpar"
	end
	if player:GetAttribute("StreetReady") == true then
		return if char:GetScale() > 1.5 then "town13" else "town1" -- 街のモンコン（13 倍・1 倍）
	end
	if SmashMatchService and SmashMatchService.isInMatch(player) then
		return "match" -- ジムの対戦・コーチとの練習
	end
	if FightReadyService and FightReadyService.isReady(player) then
		return "ready" -- ジムのモンコンを着けて待っている
	end
	return if Arena.inTown(root.Position) then "townWalk" else "gym"
end

-- ほかの係が呼ぶ: その子が ある事をした（act は Config.PLAY_TRACK.ACTS にある英字だけ。その回で 1 回だけ数える）
function PlayTrackService.mark(player, act: string)
	local s = sessions[player]
	if not s or s.did[act] or T.ACTS[act] ~= true or player.Parent ~= Players then
		return
	end
	s.did[act] = true
	table.insert(s.list, act)
	send(player, "PlayDo", 1, act, lenOf(os.clock() - s.t0), newOf(s))
end

-- はじめての人か（OnboardService が、保存データを読んだあとに知らせる）
function PlayTrackService.setNew(player, isNew: boolean)
	local s = sessions[player]
	if s and s.new == nil then
		s.new = isNew
	end
end

local function step(player, s, now: number)
	s.last = stateOf(player)
	local row = T.MARKS[s.mark]
	while row and now - s.t0 >= row[1] do
		send(player, "PlayAt", 1, row[2], s.last, newOf(s))
		if row[3] == true then
			for _, act in ipairs(s.list) do
				send(player, "PlayKept", 1, act, row[2], newOf(s))
			end
		end
		s.mark += 1
		row = T.MARKS[s.mark]
	end
end

local function leave(player)
	local s = sessions[player]
	sessions[player] = nil
	if not s then
		return
	end
	local seconds = math.clamp(math.floor(os.clock() - s.t0), 0, T.SECONDS_MAX)
	local len = lenOf(seconds)
	send(player, "PlayLeave", seconds, len, s.last, newOf(s))
	for _, act in ipairs(s.list) do
		send(player, "PlayDid", 1, act, len, newOf(s))
	end
end

function PlayTrackService.init()
	if not enabled() then
		return
	end
	FightReadyService = require(script.Parent.FightReadyService)
	SmashMatchService = require(script.Parent.SmashMatchService)
	TownSparService = require(script.Parent.TownSparService)
	local function join(player)
		if not sessions[player] then
			sessions[player] = { t0 = os.clock(), did = {}, list = {}, last = "none", mark = 1, new = nil }
		end
	end
	Players.PlayerAdded:Connect(join)
	for _, player in ipairs(Players:GetPlayers()) do
		join(player)
	end
	Players.PlayerRemoving:Connect(leave)
	-- 最初の技（今ある CombatAttack を見るだけ・中身は見ない・モンコンを着けている間だけ数える）
	Remotes.CombatAttack.OnServerEvent:Connect(function(player)
		local s = sessions[player]
		if s and not s.did.attack and (player:GetAttribute("FightReady") == true or player:GetAttribute("StreetReady") == true) then
			PlayTrackService.mark(player, "attack")
		end
	end)
	task.spawn(function()
		while true do
			task.wait(T.CHECK)
			local now = os.clock()
			for player, s in pairs(sessions) do
				if player.Parent == Players then
					step(player, s, now)
				end
			end
		end
	end)
end

return PlayTrackService
