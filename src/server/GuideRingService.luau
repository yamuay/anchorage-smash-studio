-- NEXT-RING-001（Ryota 2026-12-18「なぜ遊ぶ時間が増えないのか、原因を探って改善方法を調べて、機能改善ループを回して、最短でリーチ100人を達成させてください」）:
-- 街で 13 倍の間は、いつも「次にねらうビル」に光る輪と ▼ を出す（Config.NEXT_RING）。
-- 調べ（12/17 10 時〜12/18 10 時・はじめての人）: 読みこめた 約 47 人 → 体験が始まった 約 41 人 → 5 こ全部 約 22 人 → 2 分以上は約 4 人に 1 人。
-- 光る輪が出ている間（体験の 5 こ）は半分以上が続けるが、輪が消えたあと（左上のミッションの文だけ）は 1〜2 分で帰っている。
-- そこで、体験が終わったあとも輪を出し続ける（今ねらっているビルがこわれたら、今いる所にいちばん近いビルへ）。
-- 輪の見た目は、はじめての体験と同じもの（クライアントの GiantTryUI・本人の画面だけ）。サーバーが送るのは場所と大きさだけ（Remotes.Ui の giantTarget / giantTargetOff）。
-- 出す相手: 街のモンコンを着けていて（StreetFightService.isActive）、13 倍（属性 BodyScale）で、はじめての体験の間（属性 GiantTry・OnboardService が自分で輪を出す）ではない子。
-- クライアントからは何も受け取らない・保存しない・解析に送らない・強さや当たりは変えない。ENABLED = false で前と同じ（輪は体験の間だけ）
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)

local StreetFightService = require(script.Parent.StreetFightService)
local TownSmashService = require(script.Parent.TownSmashService)
local FukuokaTown = require(script.Parent.FukuokaTown) -- NAV-10MIN-001
local RealCity = require(script.Parent.RealCity) -- STORE-GYMS-001
local TownSmashGeom = require(Shared.TownSmashGeom)

local REAL_RING_MAX = 80 -- studs。これより大きい輪は出さない（地図どおりの街だけ）
local REAL_RING = 40

local N = Config.NEXT_RING

local GuideRingService = {}
-- 次のビルをさがす広さ（RushService の「大ドカーン」も同じ値を使う）
GuideRingService.SEARCH_DIST = if type(N) == "table" and type(N.SEARCH_DIST) == "number" then N.SEARCH_DIST else 900

local shown: { [Player]: string } = {} -- 今、輪を出しているビルの id

-- RUSH-BLAST-001: 今、輪を出しているビルの id（出していなければ nil）
function GuideRingService.current(player: Player): string?
	return shown[player]
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function wants(player: Player, root: BasePart): boolean
	if not StreetFightService.isActive(player) then
		return false
	end
	-- Codex P2: 街の外へ出たら、街のモンコンの見回り（StreetFightService）を待たずに消す
	if not Arena.inTown(root.Position) then
		return false
	end
	local scale = player:GetAttribute("BodyScale")
	return type(scale) == "number" and scale > 1 and player:GetAttribute("BodySizing") ~= true
end

local function off(player: Player)
	if shown[player] ~= nil then
		shown[player] = nil
		Remotes.Ui:FireClient(player, "giantTargetOff")
	end
end

local function step(player: Player)
	-- はじめての体験の間は OnboardService が輪を出している。こちらは何も送らない（終わるとき、向こうが giantTargetOff を送る）
	if player:GetAttribute("GiantTry") == true then
		shown[player] = nil
		return
	end
	local root = rootOf(player)
	if not root or not wants(player, root) then
		off(player)
		return
	end
	-- Codex P1: 今の輪のビルは、建物の表を 1 回引くだけで確かめる。全部の建物を見回るのは、輪を付けかえるときだけ
	local current = shown[player]
	if current ~= nil then
		local keepDist = TownSmashService.standingDist(current, root.Position)
		if keepDist ~= nil and keepDist <= N.KEEP_DIST then
			return -- まだ立っていて近い: そのまま（歩くたびに輪が動かないように）
		end
	end
	local nextOne = TownSmashService.nearestStanding(root.Position, GuideRingService.SEARCH_DIST)
	if not nextOne then
		off(player)
		return
	end
	if nextOne.id == current then
		return -- 近くのビルがみな KEEP_DIST より遠いとき: いちばん近いのが今の輪のビルなら、送り直さない（輪を作り直すとちらつく）
	end
	shown[player] = nextOne.id
	local center, radius = nextOne.center, math.sqrt(nextOne.hx * nextOne.hx + nextOne.hz * nextOne.hz) + 6
	-- TOWN-REALMAP-001: 本物の大きさの建物は、丸で囲むと道まで全部光ってしまう。大きい建物は、いちばん近いかべの前に小さい輪を出す
	if FukuokaTown.isRealMap() and radius > REAL_RING_MAX then
		local edge = root.Position + TownSmashGeom.toEdge(nextOne :: any, root.Position)
		center, radius = Vector3.new(edge.X, center.Y, edge.Z), REAL_RING
	end
	Remotes.Ui:FireClient(player, "giantTarget", {
		center = center,
		radius = radius,
		top = nextOne.top,
		id = nextOne.id,
	})
end

function GuideRingService.init()
	-- NAV-10MIN-001: 街がわの扉の前の場所を、Workspace の属性に書く（クライアントの NavGuide が「とびらから街へ」の矢印に使う）。
	-- 街がまだ作られていない間は、1 秒おきに 60 回までやり直す
	local NV = Config.NAV_GUIDE
	if type(NV) == "table" and NV.ENABLED == true then
		task.spawn(function()
			for _ = 1, 60 do
				local ok, at = pcall(FukuokaTown.toWorld, 0, NV.DOOR_IN or 0) -- Codex A3 P2: 目当ては街の中がわ（街に入った時に次の案内へ変わる）
				if ok and typeof(at) == "Vector3" then
					if RealCity.streetDoor() then
						at = Vector3.new(at.X, FukuokaTown.LAND_TOP, at.Z) -- STORE-GYMS-001: 扉の先は屋上の床（下の道の高さではない）
					end
					workspace:SetAttribute("NavTownDoor", at)
					return
				end
				task.wait(1)
			end
		end)
	end
	if not (type(N) == "table" and N.ENABLED == true) then
		return
	end
	Players.PlayerRemoving:Connect(function(player)
		shown[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(N.CHECK)
			for _, player in ipairs(Players:GetPlayers()) do
				local ok, err = pcall(step, player)
				if not ok then
					warn("[GuideRingService] " .. tostring(err))
				end
			end
		end
	end)
end

return GuideRingService
