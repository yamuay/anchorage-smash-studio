-- TOWN-010（コーチのランドマーク案内）: 1/13 の新しい街のランドマークに近づいたら、コーチがそのランドマークの話をする。
-- オーナー 2026-12-02 17:25 JST「各ランドマークに近づいたら、コーチからランドマークを詳しく説明をするようにして。
--   福岡のランドマークをもっと深く知れるように。歴史も含めて、なるほど、と思えるエピソードを添えてください。」
-- 設計 docs/phase2/FUKUOKA_MUAYTHAI_DESIGN.md 4-5（街のものしり看板）を、看板ではなく「近づくとコーチが話す」形で作った。
--
-- 決め方（サーバーだけ）: CHECK_SECONDS ごとに、街にいる人の位置（サーバーが見たキャラクターの位置）を街の座標にして、
--   Shared/LandmarkBook の場所の円の中にいるかを見る。円の中に 2 回続けていたら（通りすぎただけでは出さない）、その id を送る。
--   いくつも入っているときは、円の小さい物（細かい場所）を先に。
-- 1 回の遊び（入ってから出るまで）に、同じランドマークは 1 回だけ（保存しない・数えない・集めない）。
-- 1 人に GAP 秒に 1 つまで（話が重ならないように）。試合で戦っているあいだ・街のモンコンを着けているあいだは出さない。
-- 送るのは表の id だけ（Remotes.Ui "landmark"）。文はクライアントが LandmarkBook から出す（サーバーから自由な文は送らない）。新しい Remote なし。
-- Town13Layout.ENABLED = false（古い街）のときと、Config.LANDMARK_GUIDE.ENABLED = false のときは何もしない。
-- TOWN-LM100（オーナー 2026-12-10）: 名前の札をタップしたときだけ出す形に変えたので、Config.LANDMARK_GUIDE.AUTO = false で止めている。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local LandmarkBook = require(Shared.LandmarkBook)
local Town13Layout = require(Shared.Town13Layout)
local TownDistricts = require(script.Parent.TownDistricts)

local G = Config.LANDMARK_GUIDE

local LandmarkGuideService = {}

local seen = {} -- [player] = { [id] = true }（この回の遊びのあいだだけ）
local lastAt = {} -- [player] = os.clock()
local pending = {} -- [player] = 前の見回りで円の中にいた id（2 回続けて入っていたら出す）
local isFighting = function(_)
	return false
end

local function enabled()
	return G ~= nil and G.ENABLED == true and G.AUTO == true and Town13Layout.ENABLED == true
end

-- 街の座標 (x, z) で、まだ話していないランドマークのうち、円の小さい物を 1 つ（無ければ nil）
function LandmarkGuideService.find(x: number, z: number, done: { [string]: boolean }?)
	local best, bestR = nil, math.huge
	for _, card in ipairs(LandmarkBook.LIST) do
		if not (done and done[card.id]) and card.r < bestR then
			for _, p in ipairs(card.at) do
				local dx, dz = x - p[1], z - p[2]
				if dx * dx + dz * dz <= card.r * card.r then
					best, bestR = card, card.r
					break
				end
			end
		end
	end
	return best
end

local function check()
	local now = os.clock()
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local card = nil
		if hrp and hrp:IsA("BasePart") and not isFighting(player) then
			local x, z = TownDistricts.townXZ(hrp.Position)
			if x and z then
				seen[player] = seen[player] or {}
				card = LandmarkGuideService.find(x, z, seen[player])
			end
		end
		local id = card and card.id or nil
		local t = lastAt[player]
		if id and pending[player] == id and (t == nil or now - t >= G.GAP) then
			seen[player][id] = true
			lastAt[player] = now
			pending[player] = nil
			Remotes.Ui:FireClient(player, "landmark", id)
		else
			pending[player] = id
		end
	end
end

-- deps.isFighting(player) → bool（試合で戦っている・街のモンコンを着けているあいだは出さない）
function LandmarkGuideService.init(deps)
	if not enabled() then
		return
	end
	if deps and deps.isFighting then
		isFighting = deps.isFighting
	end
	Players.PlayerRemoving:Connect(function(player)
		seen[player], lastAt[player], pending[player] = nil, nil, nil
	end)
	task.spawn(function()
		while true do
			task.wait(G.CHECK_SECONDS)
			local ok, err = pcall(check)
			if not ok then
				warn("[LandmarkGuideService] 見回りに失敗: " .. tostring(err))
			end
		end
	end)
end

return LandmarkGuideService
