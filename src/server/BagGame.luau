-- POWER BAG（FR-2B）。Cluster の SandbagGame.cs と数値・挙動をそろえる。
-- パンチ +1・キック +2・クールダウン 0.8 秒・近づくと UI。点・時間・クールダウンはすべてサーバーが決める。
-- クライアントは「パンチ／キックを押した」という意図だけを送る。失敗・損失・罵倒はなし。
-- 1 セッション 60 秒（最初のこうげきから）。点は保存しない（設計 B-5。ベストはこのサーバーの中だけ）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local LoadoutTypes = require(Shared.LoadoutTypes)

local Server = script.Parent
local PlayerState = require(Server.PlayerState)
local PlayerData = require(Server.PlayerData)
local BodyMotion = require(Server.BodyMotion)
local GearService = require(Server.GearService)

local BagGame = {}

local BAG = Config.BAG
local bag = nil -- WorldBuilder が作ったバッグ { part, band, pivotPos, rest, emitter }
local sessions = {} -- [player] = { score, lastAction, token, endT }
local sessionBest = {} -- [player] = このサーバーでのベスト（保存しない）

local function getParts(player)
	local char = player.Character
	if not char then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if hum and root and hum.Health > 0 then
		return char, hum, root
	end
	return nil
end

-- サンドバッグのゆれ。打った人の反対側へ、角度ぶん振れてから戻る（見た目だけ）
local function swing(fromPos, degrees)
	if not bag then
		return
	end
	local dir = Vector3.new(bag.pivotPos.X - fromPos.X, 0, bag.pivotPos.Z - fromPos.Z)
	if dir.Magnitude < 0.01 then
		dir = Vector3.new(1, 0, 0)
	end
	dir = dir.Unit
	local axis = dir:Cross(Vector3.yAxis)
	local rot = CFrame.fromAxisAngle(axis, math.rad(degrees))
	local out = CFrame.new(bag.pivotPos) * rot * CFrame.new(-bag.pivotPos) * bag.rest
	local quick = TweenInfo.new(0.08)
	local settle = TweenInfo.new(0.5, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out)
	for _, part in ipairs({ bag.part, bag.band }) do
		TweenService:Create(part, quick, { CFrame = out }):Play()
	end
	task.delay(0.08, function()
		for _, part in ipairs({ bag.part, bag.band }) do
			TweenService:Create(part, settle, { CFrame = bag.rest }):Play()
		end
	end)
	bag.emitter.Color = ColorSequence.new(degrees > BAG.PUNCH_SWING_DEG and Color3.fromRGB(110, 170, 255) or Color3.fromRGB(255, 120, 100))
	bag.emitter:Emit(degrees > BAG.PUNCH_SWING_DEG and 14 or 6)
end

local function endSession(player, s)
	if sessions[player] ~= s then
		return
	end
	sessions[player] = nil
	if PlayerState.get(player) == "bag" then
		PlayerState.set(player, "lobby")
	end
	local score = s.score
	local best = math.max(sessionBest[player] or 0, score)
	local newBest = score > (sessionBest[player] or 0)
	sessionBest[player] = best

	local cleared = score >= BAG.CLEAR_SCORE
	local unlocked = {}
	local data = PlayerData.get(player)
	if data and cleared then
		data.clears += 1
		unlocked = LoadoutTypes.newlyUnlocked(data.clears)
		PlayerData.markDirty(player)
		PlayerData.sync(player)
	end
	Remotes.BagEvent:FireClient(player, "end", {
		score = score,
		best = best,
		newBest = newBest,
		cleared = cleared,
		need = math.max(0, BAG.CLEAR_SCORE - score),
		unlocked = unlocked,
	})
end

local function startSession(player)
	local s = { score = 0, lastAction = -math.huge, endT = Workspace:GetServerTimeNow() + BAG.SESSION_SECONDS }
	sessions[player] = s
	PlayerState.set(player, "bag")
	GearService.setFull(player, false) -- ロッカーを開いたまま来ても、入場装備は外す
	Remotes.BagEvent:FireClient(player, "session", { endT = s.endT, seconds = BAG.SESSION_SECONDS })
	task.delay(BAG.SESSION_SECONDS, function()
		endSession(player, s)
	end)
	return s
end

function BagGame.init(builtBag)
	bag = builtBag
end

-- パンチ／キックの入力
function BagGame.hit(player, technique)
	if technique ~= "punch" and technique ~= "kick" then
		return
	end
	local char, _, root = getParts(player)
	if not char then
		return
	end
	-- バッグの近くにいること（サーバーで距離を確かめる）
	local limit = BAG.PROXIMITY_STUDS + BAG.SERVER_TOLERANCE_STUDS
	local d = root.Position - Config.WORLD.BAG_POS
	if Vector3.new(d.X, 0, d.Z).Magnitude > limit then
		return -- 高さは見ない（水平距離）
	end

	local s = sessions[player]
	if not s then
		-- 最初のこうげきでセッション開始。入場・シャドーの最中は始めない
		if PlayerState.get(player) ~= "lobby" or not PlayerData.get(player) then
			return
		end
		s = startSession(player)
	end

	local now = Workspace:GetServerTimeNow()
	if now > s.endT then
		return
	end
	if now - s.lastAction < BAG.COOLDOWN_SEC then
		return -- クールダウン中。サーバーは 0.8 秒を厳守する（FR-2B.1・B-2）
	end
	s.lastAction = now

	local isKick = technique == "kick"
	local points = isKick and BAG.KICK_POINTS or BAG.PUNCH_POINTS
	s.score += points

	BodyMotion.faceToward(char, bag and bag.pivotPos or Config.WORLD.BAG_POS)
	BodyMotion.play(char, technique)
	swing(root.Position, isKick and BAG.KICK_SWING_DEG or BAG.PUNCH_SWING_DEG)

	Remotes.BagEvent:FireClient(player, "hit", {
		technique = technique,
		points = points,
		score = s.score,
	})
end

-- 「ロビーへ」「やめる」。セッションを閉じてロビーの入口へ戻す
function BagGame.leave(player)
	local s = sessions[player]
	sessions[player] = nil
	if PlayerState.get(player) == "bag" then
		PlayerState.set(player, "lobby")
	end
	if s then
		Remotes.BagEvent:FireClient(player, "closed", {})
	end
end

-- リスポーン・退出のとき。テレポートはしない
function BagGame.abort(player, notify)
	if sessions[player] then
		BagGame.leave(player)
	end
	if not notify then
		sessionBest[player] = nil
	end
end

function BagGame.inSession(player)
	return sessions[player] ~= nil
end

Players.PlayerRemoving:Connect(function(player)
	sessions[player] = nil
	sessionBest[player] = nil
end)

return BagGame
