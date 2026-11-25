-- TOWN-004: 地区のかけ声（docs/phase2/PHASE2_DESIGN.md 4-3）。街の地区の中で「その地区の技」を出すと、
-- 博多の言葉の短いかけ声（出した本人の画面だけ）と、地区ごとの光（近くの子にも見える）が出る。見た目と記録だけ（強さは変えない）。
-- 入口は 2 つ。どちらも、サーバーが受け付けた技の id だけを見る（新しい Remote は無い）:
--   1. 見せる技（ShowMoveService が id・連打・試合の外かを確かめたあと）。1 人でもできる。
--   2. 街の戦いの命中（SmashCombatService が当たりを決めたあと・街のモンコンの人だけ）。
-- どの地区にいるかは、サーバーがキャラクターの位置から決める（TownDistricts）。クライアントから「地区」「かけ声が出た」は受け取らない。
-- 同じ子のかけ声は、COOLDOWN 秒に 1 回まで（連打で画面と音がうるさくならないように）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local TownDistricts = require(script.Parent.TownDistricts)
local PlayerData = require(script.Parent.PlayerData)
local BadgeAwards = require(script.Parent.BadgeAwards)

local T = Config.FUKUOKA_TOWN
local K = T.CALLS

local DistrictCallService = {}

local lastCall = {} -- [player] = os.clock()（最後にかけ声を出した時刻）

local function enabled()
	return T.ENABLED == true and K ~= nil and K.ENABLED == true
end

-- サーバーが受け付けた技（gesture）を、その子が今いる地区の技とくらべる。合えば、かけ声と光を出す。
-- 戻り値: かけ声を出したら true（確認用）
function DistrictCallService.onMove(player, gesture)
	if not enabled() or typeof(player) ~= "Instance" or not player:IsA("Player") or player.Parent ~= Players then
		return false
	end
	if typeof(gesture) ~= "string" then
		return false
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not (hrp and hrp:IsA("BasePart")) then
		return false
	end
	local district = TownDistricts.at(hrp.Position)
	if not district or district.move ~= gesture then
		return false
	end
	local now = os.clock()
	if lastCall[player] and now - lastCall[player] < K.COOLDOWN then
		return false
	end
	lastCall[player] = now
	-- はじめて聞いたかけ声は、すぐにノート（メモリ）へのせる。DataStore への書き込みは今ある保存の流れ（自動保存・退出時）に乗る。
	-- 保存データを読めなかった回は、のせない（isNew = false ＝「発見！」「のったよ」を出さない。かけ声と光は出す）
	local isNew = PlayerData.addCall(player, district.id)
	-- かけ声の文は、出した本人にだけ送る（サーバーの表にある決まった文だけ）
	-- INTL-001: id は英語の表示を引くためだけ（本人がもう聞いたかけ声の地区。どの技かは送らない）
	Remotes.CombatEvent:FireClient(player, "districtCall", { call = district.call, first = isNew, id = district.id })
	-- 光は、場所と種類だけを全員に送る（だれが出したか・地区の id・技の id・文は送らない）
	local limb = char:FindFirstChild(Config.SMASH.FINISH.LIMB[gesture] or "")
	local at = (limb and limb:IsA("BasePart")) and limb or hrp
	Remotes.CombatEvent:FireAllClients("districtLight", { position = at.Position, light = district.light })
	if isNew then
		local count = PlayerData.callCount(player)
		if count == 1 then
			-- はじめてノートにのったときだけ、ノートの場所を知らせる（1 回だけ。かけ声を読むあいだを空けてから）
			task.delay(1.8, function()
				if player.Parent == Players then
					Remotes.Ui:FireClient(player, "notice", K.TEXT.note_added)
				end
			end)
		end
	end
	-- バッジ（任意）: 全部の地区で聞いた。番号が 0 のあいだは何もしない（作るのはオーナー・docs/BADGES.md）
	if PlayerData.callCount(player) >= TownDistricts.count() then
		BadgeAwards.award(player, "town_calls")
	end
	return true
end

function DistrictCallService.init()
	Players.PlayerRemoving:Connect(function(player)
		lastCall[player] = nil
	end)
end

return DistrictCallService
