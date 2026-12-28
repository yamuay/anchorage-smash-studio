-- NAV-STORY-001（オーナー 2026-12-29「リーチ100には10分以上のプレイ継続が必要です。入室から15分以上のプレイシナリオを初期ログインのプレイヤーに
-- ナビゲーションするようにしてください。3時間ごとのPDCAでも評価・改善できるようにして」）:
-- はじめての人（保存の introSeen が false だった入室）に、入ってからの 15 分あまりを、決まった順のミッション（Config.NAV_GUIDE.STORY.CHAPTERS）で 1 つずつ案内する。
-- ここ（サーバー）は「今、何番目のミッションか・いくつできたか」を数えて、本人の属性（StoryAt・StoryHave・StoryNeed）に書くだけ。
-- 画面の文・矢印は、クライアントの NavGuide がその属性を読んで出す（本人の画面だけ）。
-- 数えるのは、ほかの係が PlayTrackService.mark に知らせている出来事（ビル・乗り物・神さま・名所・ラッシュ）と同じ物。
-- クライアントからは何も受け取らない・保存しない（入室の間だけ）・ごほうびや点はない・強さや当たりは変えない。
-- 3 時間ごとの確認のため、ミッションを 1 つ終えるたびに、行動の記録に印（st1・st2 …）を付ける（名前や ID は送らない）。
-- ENABLED = false で前と同じ
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local PlayTrackService = require(script.Parent.PlayTrackService)

local S = Config.NAV_GUIDE and Config.NAV_GUIDE.STORY

local StoryService = {}

type State = { i: number, have: number, seen: { [string]: boolean } }
local state: { [Player]: State } = {}

local function enabled(): boolean
	return type(S) == "table" and S.ENABLED == true and type(S.CHAPTERS) == "table" and #S.CHAPTERS > 0
		and Config.NAV_GUIDE.ENABLED == true
end

-- 今のミッションを、本人の属性に書く（終わったあとは StoryAt = ミッションの数 + 1・ほかの 2 つは消す）
local function publish(player: Player, s: State)
	local row = S.CHAPTERS[s.i]
	player:SetAttribute("StoryAt", s.i)
	player:SetAttribute("StoryHave", if row then s.have else nil)
	player:SetAttribute("StoryNeed", if row then row.need else nil)
end

-- PlayTrackService.mark から呼ばれる: その子が act をした（1 回の出来事で 1 回）
local function onAct(player: Player, act: string, tag: string?)
	local s = state[player]
	if not s then
		return
	end
	local row = S.CHAPTERS[s.i]
	if not row or row.kind ~= act then
		return
	end
	if tag ~= nil then
		-- Codex A1 P2: 相手の名前が分かる出来事（名所）は、そのミッションの間に同じ相手を 2 回数えない（出たり入ったりで進まない）
		if s.seen[tag] then
			return
		end
		s.seen[tag] = true
	end
	s.have += 1
	if s.have < row.need then
		publish(player, s)
		return
	end
	local done = s.i
	s.i += 1
	s.have = 0
	s.seen = {}
	publish(player, s)
	PlayTrackService.mark(player, "st" .. tostring(done)) -- 行動の記録の印（Config.PLAY_TRACK.ACTS にある番号だけ）
	local text = S.TEXT
	if S.CHAPTERS[s.i] == nil then
		Remotes.Ui:FireClient(player, "notice", text.all_clear)
	else
		Remotes.Ui:FireClient(player, "notice", string.format(text.clear, done))
	end
end

function StoryService.init()
	if not enabled() then
		return
	end
	Players.PlayerRemoving:Connect(function(player)
		state[player] = nil
	end)
	PlayTrackService.setActHook(function(player, act, tag)
		local ok, err = pcall(onAct, player, act, tag)
		if not ok then
			warn("[StoryService] " .. tostring(err))
		end
	end, function(player, isNew)
		-- Codex A1 P1: 始めるのは、保存データで「はじめての人」と分かった時だけ（OnboardService が知らせる・入室で 1 回）。
		-- 2 回目からの人には出さない（左上のミッションの行も今までどおり）
		if isNew and state[player] == nil then
			local s = { i = 1, have = 0, seen = {} }
			state[player] = s
			publish(player, s)
		end
	end)
end

return StoryService
