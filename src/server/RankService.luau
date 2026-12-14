-- RETAIN-RANK-001: ドカーン・ランクとミッション（サーバーだけが数える）。設計 docs/proposals/retain_1h/RETAIN_1H_2026-12-14.md（案 M）。
-- Ryota 2026-12-14「世界中の子どもたちが1時間以上ハマって楽しめる機能を実装してください」。
--
-- ・パワーが入るのは、サーバーが決めた出来事だけ（RankService.event）:
--   建物（TownSmashService.onBuildingDown・ふつうの 10 発も巨人の 1 発も）・乗り物（onVehicleDown・サーバーが新しく吹っ飛んだと決めたときだけ）・
--   神さま（TownGodsService）・ジムの試合（SmashMatchService・アンカレP の 10P と同じ条件）・スパーに勝つ（ジム・街）・
--   はじめて来た名所（ここで位置を見る・LandmarkBook 35 か所＋Town13LM100 74 か所・保存）・大きくなった（BodyScale 属性・GROW_GAP に 1 回）。
-- ・ミッションは Config.RANK.CHAIN → POOL の順（くじではない）。進みはサーバーが持ち、できたら MISSION のパワーと次のミッション。
-- ・ランクが上がると、本人に知らせる（"rankup"）。オーラ（体のまわりのつぶ・ほかの子にも見える・数字なし）とドカーンの色は、
--   いちばん新しく手に入れた物を自動で使う。称号は本人の画面だけ。
-- ・クライアントから来るのは Remotes.Rank の ("warp", 門の id) だけ。ランク・場所・今の様子・間かくはサーバーが確かめる。
-- ・ほかの子のランク・パワーは送らない。順位・連続日数・期限・課金・くじなし。対戦の強さ（§8-SMASH）は変えない。
-- Config.RANK.ENABLED = false で何もしない（画面も出ない）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local AnalyticsService = game:GetService("AnalyticsService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local RankBook = require(Shared.RankBook)
local Arena = require(Shared.Arena)

local PlayerData = require(script.Parent.PlayerData)

local R = Config.RANK

local RankService = {}

-- init でつなぐ（ここで require すると、SmashMatchService などからこのモジュールを読むときに輪になる）
local TownSmashService, FukuokaTown, TownDistricts, LandmarkGuideService, TownSparService, SmashCombatService, SmashMatchService
local LM100 = nil

local lastGrow = {} -- [player] = os.clock()（大きくなったパワーの間かく）
local lastWarp = {} -- [player] = os.clock()（ワープできた時刻）
local lastAsk = {} -- [player] = os.clock()（ワープを頼まれた時刻。できなくても受けつけの間をあける）
local hereNow = {} -- [player] = いま立っている名所の id（入ったときだけ数える）
local seenNow = {} -- [player] = { [名所の id] = true }（この回に来た名所。ミッションは前に来た所でも、この回はじめてなら数える）
local started = {} -- [player] = true（プロフィールが来て、はじめの state を送った）

local function enabled()
	return R ~= nil and R.ENABLED == true
end

local function alive(player)
	return typeof(player) == "Instance" and player:IsA("Player") and player.Parent == Players
end

-- 本人の画面に送る形（パワーの合計・ミッション 3 つ・来た名所の数）。ほかの子には送らない
local function view(player)
	local xp = PlayerData.rankXp(player)
	local m = PlayerData.missions(player)
	if not xp or not m then
		return nil
	end
	local list = {}
	for i, idx in ipairs(m.slots) do
		local mission = RankBook.mission(idx)
		table.insert(list, { kind = mission.kind, need = mission.need, prog = math.min(m.prog[i] or 0, mission.need) })
	end
	return { xp = xp, missions = list, landmarks = PlayerData.landmarkCount(player) }
end

local function send(player, event, data)
	if alive(player) then
		Remotes.Rank:FireClient(player, event, data)
	end
end

local function sendState(player)
	local v = view(player)
	if v then
		send(player, "state", v)
	end
end

-- オーラ（体のまわりのつぶ）。ランクで手に入れたいちばん新しい色。ほかの子にも見えるが数字は出さない（見る側の「光の演出：OFF」はクライアントが止める）
local function applyAura(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local xp = PlayerData.rankXp(player)
	local row = xp and RankBook.latest((RankBook.rankOf(xp)), "aura") or nil
	local old = root:FindFirstChild("RankAura")
	if not row then
		if old then
			old:Destroy()
		end
		return
	end
	if old and old:GetAttribute("AuraId") == row.id then
		return
	end
	if old then
		old:Destroy()
	end
	local att = Instance.new("Attachment")
	att.Name = "RankAura"
	att:SetAttribute("AuraId", row.id)
	att:SetAttribute("Rainbow", row.rainbow == true)
	local em = Instance.new("ParticleEmitter")
	em.Name = "Aura"
	em.Texture = "rbxasset://textures/particles/sparkles_main.dds" -- Roblox に入っている画像（アップロードなし）
	em.Color = ColorSequence.new(RankBook.color(row, 0))
	em.LightEmission = 0.6
	em.Rate = R.AURA_RATE
	em.Lifetime = NumberRange.new(0.8, 1.3)
	em.Speed = NumberRange.new(0.6, 1.4)
	em.SpreadAngle = Vector2.new(180, 180)
	em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	em.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	em.LockedToPart = false
	em.Parent = att
	att.Parent = root
end

local function logRank(player, rank)
	pcall(function()
		AnalyticsService:LogCustomEvent(player, "RankReached", rank)
	end)
end

-- パワーを足す（ミッションは進めない）。ランクが上がったら知らせる。
-- already: もう見こみに入っている分（はじめての名所の XP.landmark は PlayerData.markLandmark が入れ、表には保存の中で足す）
local function addXp(player, amount, kind, already)
	already = already or 0
	if amount + already <= 0 then
		return
	end
	local now = PlayerData.rankXp(player)
	if not now then
		return
	end
	local before = now - already
	local after = now
	if amount > 0 then
		local _, a = PlayerData.addXp(player, amount)
		after = a or now
	end
	amount += already
	send(player, "gain", { amount = amount, kind = kind, xp = after })
	local r0 = RankBook.rankOf(before)
	local r1 = RankBook.rankOf(after)
	if r1 > r0 then
		for r = r0 + 1, r1 do
			local row = RankBook.reward(r)
			send(player, "rankup", { rank = r, kind = row and row.kind or nil, id = row and row.id or nil })
			if r == 2 or r == 3 or r == 5 or r % 5 == 0 then
				logRank(player, r)
			end
		end
		applyAura(player)
	end
end

-- ミッションを進める。できた物はパワーと次のミッションに。戻り値: できた数
local function progress(player, kind, n)
	local m = PlayerData.missions(player)
	if not m then
		return 0
	end
	local cleared = 0
	for i, idx in ipairs(m.slots) do
		local mission = RankBook.mission(idx)
		if mission.kind == kind then
			m.prog[i] = (m.prog[i] or 0) + n
			if m.prog[i] >= mission.need then
				cleared += 1
				PlayerData.completeMission(player, i) -- できた印（ミッション番号）・次のミッション・見こみのパワー
				send(player, "missionDone", { kind = mission.kind, need = mission.need, xp = R.XP.mission })
				if mission.kind == "landmark" and seenNow[player] then
					-- 名所のミッションができたら、この回に来た名所を数えなおせるようにする（次の名所のミッションが つまらないように。Codex P2）
					seenNow[player] = {}
				end
			end
		end
	end
	PlayerData.markDirty(player)
	return cleared
end

-- 出来事（サーバーのほかの係が呼ぶ）。kind は Config.RANK.XP のキーか、"warp"（パワーなし・ミッションだけ）
function RankService.event(player, kind: string, count: number?)
	if not enabled() or not alive(player) or PlayerData.missions(player) == nil then
		return
	end
	local n = math.max(1, math.floor(count or 1))
	local xp = (R.XP[kind] or 0) * n
	if kind == "landmarkXp" then
		xp = R.XP.landmark * n -- はじめての名所のパワーだけ（ミッションは進めない）
	end
	local missionKind = if kind == "godsAll" or kind == "landmarkXp" then nil elseif kind == "landmarkAgain" then "landmark" else kind
	local cleared = missionKind and progress(player, missionKind, n) or 0
	-- ミッションのパワー（XP.mission）は PlayerData.completeMission で見こみに入り、表には保存の中で足す（同じミッションを 2 回足さない）
	if kind == "landmark" or kind == "landmarkXp" then
		addXp(player, 0, "landmark", xp + cleared * R.XP.mission) -- 名所のパワーは markLandmark で見こみに入っている
	else
		addXp(player, xp, kind, cleared * R.XP.mission)
	end
	sendState(player)
end

-- 建物を吹っ飛ばしたときの色（いちばん新しく手に入れたドカーンの色・無ければ nil）
function RankService.burstOf(player): Color3?
	if not enabled() or not alive(player) then
		return nil
	end
	local xp = PlayerData.rankXp(player)
	local row = xp and RankBook.latest((RankBook.rankOf(xp)), "burst") or nil
	return row and RankBook.color(row, os.clock()) or nil
end

-- ---- 名所（はじめて来た所） ----------------------------------------------------------------------------
local function lmAt(position: Vector3): string?
	-- Town13LM100（74 か所）: 動かしたあとの街の座標の外わく（rect = x0, x1, z0, z1）を少し広げた中
	if LM100 and FukuokaTown then
		local x, z = FukuokaTown.toTownRaw(position)
		if x and z then
			local pad = R.LANDMARK_PAD
			for _, place in ipairs(LM100.landmarks or {}) do
				local r = place.rect
				if r and x >= r[1] - pad and x <= r[2] + pad and z >= r[3] - pad and z <= r[4] + pad then
					return place.id
				end
			end
		end
	end
	-- LandmarkBook（35 か所）: コーチの案内と同じ円
	if LandmarkGuideService and TownDistricts then
		local x, z = TownDistricts.townXZ(position)
		if x and z then
			local card = LandmarkGuideService.find(x, z, nil)
			if card then
				return card.id
			end
		end
	end
	return nil
end

-- いま「名所に行こう」のミッションが出ているか
local function wantsLandmark(player): boolean
	local m = PlayerData.missions(player)
	if not m then
		return false
	end
	for _, idx in ipairs(m.slots) do
		if RankBook.mission(idx).kind == "landmark" then
			return true
		end
	end
	return false
end

local function checkLandmarks()
	for player in pairs(started) do
		local char = alive(player) and player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") and Arena.inTown(hrp.Position) then
			local id = lmAt(hrp.Position)
			local seen = seenNow[player]
			local entered = id ~= nil and id ~= hereNow[player] -- 名所に入った（立ち続けているだけでは数えない）
			hereNow[player] = id
			if id and entered and seen then
				-- 2 つの記録を分ける（Codex P2）: はじめての名所のパワー（保存の lm）と、この回のミッションで数えた名所（seen）。
				-- seen は「名所に行こう」が出ているときに数えた所だけ。出ていないあいだの訪問は、あとで出たミッションに使える
				local first = PlayerData.markLandmark(player, id)
				local counted = not seen[id] and wantsLandmark(player)
				if counted then
					seen[id] = true
				end
				if first then
					send(player, "landmark", { id = id })
					RankService.event(player, if counted then "landmark" else "landmarkXp")
				elseif counted then
					-- 前に来た名所: パワーはなし・ミッションだけ進める（全部まわったあとも「名所に行こう」が終わるように）
					RankService.event(player, "landmarkAgain")
				end
			end
		end
	end
end

-- ---- ワープの門 ----------------------------------------------------------------------------------------
local function allChars(): { Instance }
	local list = {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other.Character then
			table.insert(list, other.Character)
		end
	end
	return list
end

-- ほかの子の体だけを、当たりの有無にかかわらず見る調べ方
local function othersParams(char: Model): OverlapParams
	local list = {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other.Character and other.Character ~= char then
			table.insert(list, other.Character)
		end
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = list
	params.RespectCanCollide = false
	return params
end

-- とぶ直前: 予定の姿勢（pivot）で体が入る所（向きこみの外わく）が空いていて、足もとに立てる面があるか（Codex P1）
local function poseFits(char: Model, pivot: CFrame): boolean
	local bcf, bsize = char:GetBoundingBox()
	local box = pivot * char:GetPivot():ToObjectSpace(bcf)
	-- 足の下のはしは地面にふれるので、下を 0.6 だけ上げた箱で見る
	local inner = Vector3.new(bsize.X, math.max(0.5, bsize.Y - 0.6), bsize.Z)
	local innerCf = box * CFrame.new(0, 0.3, 0)
	local world = OverlapParams.new()
	world.FilterType = Enum.RaycastFilterType.Exclude
	world.FilterDescendantsInstances = { char }
	world.RespectCanCollide = true
	if #Workspace:GetPartBoundsInBox(innerCf, inner, world) > 0 then
		return false
	end
	if #Workspace:GetPartBoundsInBox(box, bsize, othersParams(char)) > 0 then
		return false
	end
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = allChars()
	rayParams.RespectCanCollide = true
	local bottom = (box * CFrame.new(0, -bsize.Y / 2 + 0.3, 0)).Position
	return Workspace:Raycast(bottom, Vector3.new(0, -4, 0), rayParams) ~= nil
end

-- 体の入る箱が空いているか（自分の体だけ除く。ほかの子の体があれば空いていない＝人の上・中には出さない。Codex P1）
local function clearAt(ground: Vector3, size: Vector3, char: Model): boolean
	local boxParams = OverlapParams.new()
	boxParams.FilterType = Enum.RaycastFilterType.Exclude
	boxParams.FilterDescendantsInstances = { char }
	boxParams.RespectCanCollide = true
	local center = ground + Vector3.new(0, size.Y / 2 + 0.6, 0)
	if #Workspace:GetPartBoundsInBox(CFrame.new(center), size, boxParams) > 0 then
		return false
	end
	-- 体の部品には当たりの無い物もあるので、ほかの子の体は当たりの有無にかかわらず箱で見る（Codex P1）
	if #Workspace:GetPartBoundsInBox(CFrame.new(center), size, othersParams(char)) > 0 then
		return false
	end
	return true
end

-- 立てる地面: 上から下へ当たる面を順に見て、名所の高さ＋60 より上の面（屋根・高架）は下へ通りぬけて調べ続け、
-- 上に体の入るすき間がある いちばん上の面を返す（Codex P1）。名所の前の 1 点がだめなら、まわりを少しずつずらして探す
local function groundAt(x: number, z: number, fromY: number, size: Vector3, char: Model): Vector3?
	local skip = allChars() -- 下向きの調べは人の体を通りぬける（人の頭の上を地面にしない）
	local step = math.max(4, size.X)
	local offsets = { Vector2.zero, Vector2.new(step, 0), Vector2.new(-step, 0), Vector2.new(0, -step), Vector2.new(step, -step), Vector2.new(-step, -step), Vector2.new(0, -2 * step) }
	for _, o in ipairs(offsets) do
		local px, pz = x + o.X, z + o.Y
		local topY = fromY + 1500
		for _ = 1, 8 do
			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.FilterDescendantsInstances = skip
			rayParams.RespectCanCollide = true
			local hit = Workspace:Raycast(Vector3.new(px, topY, pz), Vector3.new(0, -(topY - fromY + 1500), 0), rayParams)
			if not hit then
				break
			end
			if hit.Position.Y <= fromY + 60 and clearAt(hit.Position, size, char) then
				return hit.Position
			end
			topY = hit.Position.Y - 0.05 -- その面の すぐ下から続ける（屋根の下の地面を探す）
			if hit.Instance ~= Workspace.Terrain then
				table.insert(skip, hit.Instance)
			else
				break -- 地形の下は調べない
			end
		end
	end
	return nil
end

local function warpTarget(row): Vector3?
	if row.id == "gym" then
		local x0, x1, hz = Workspace:GetAttribute("HallMinX"), Workspace:GetAttribute("HallMaxX"), Workspace:GetAttribute("TownHallZ")
		if type(x0) ~= "number" or type(x1) ~= "number" or type(hz) ~= "number" then
			return nil
		end
		return Vector3.new((x0 + x1) / 2, Arena.ringCenter().Y, hz - 8)
	end
	if not (LM100 and FukuokaTown) then
		return nil
	end
	for _, place in ipairs(LM100.landmarks or {}) do
		if place.id == row.lm then
			local r = place.rect
			-- 名所の外わくの手前（z の小さい側）の、まん中の少し外に立つ
			local x = if r then (r[1] + r[2]) / 2 else place.x
			local z = if r then r[3] - 2 else place.z
			return FukuokaTown.rawToWorld(x, z)
		end
	end
	return nil
end

local function busy(player): boolean
	if player:GetAttribute("FightReady") == true or player:GetAttribute("StreetReady") == true then
		return true -- ジムのモンコン・試合・観戦・街のモンコン
	end
	if player:GetAttribute("GiantTry") == true or player:GetAttribute("BodySizing") == true then
		return true -- はじめての体験・大きさの切りかえ中
	end
	if TownSparService and TownSparService.isSparring(player) then
		return true
	end
	if SmashMatchService and SmashMatchService.isInMatch(player) then
		return true -- ジムの試合の参加者（リングアウトで FightReady が外れた人・観戦席に移った人も、試合が続くあいだは。Codex P1）
	end
	if SmashCombatService and SmashCombatService.inTownGroup(player) then
		return true -- 神さまとの勝負
	end
	return false
end

local function onWarp(player, id)
	if typeof(id) ~= "string" or #id > 20 then
		return
	end
	local row = RankBook.warpById(id)
	local xp = PlayerData.rankXp(player)
	if not row or not xp then
		return
	end
	local now = os.clock()
	if (player:GetAttribute("BodyScale") or 1) > 1.5 then
		send(player, "warpNo", { why = "busy" }) -- 13 倍の体は名所の前に入らないことがあるので、1 倍のときだけ
		return
	end
	if lastWarp[player] and now - lastWarp[player] < R.WARP_GAP then
		send(player, "warpNo", { why = "wait" })
		return
	end
	if (RankBook.rankOf(xp)) < row.rank then
		send(player, "warpNo", { why = "locked" })
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 or busy(player) then
		-- 街のモンコンだけなら「やめる」をおせばワープできる、と知らせる
		local onlyStreet = player:GetAttribute("StreetReady") == true and not (TownSparService and TownSparService.isSparring(player))
			and not (SmashCombatService and SmashCombatService.inTownGroup(player))
			and not (SmashMatchService and SmashMatchService.isInMatch(player))
		send(player, "warpNo", { why = if onlyStreet then "fight" else "busy" })
		return
	end
	local target = warpTarget(row)
	local _, charSize = char:GetBoundingBox()
	local size = Vector3.new(math.max(charSize.X, charSize.Z) + 1, charSize.Y + 0.5, math.max(charSize.X, charSize.Z) + 1)
	local ground = if target then groundAt(target.X, target.Z, target.Y, size, char) else nil
	if not ground then
		send(player, "warpNo", { why = "busy" })
		return
	end
	lastWarp[player] = now
	send(player, "warpGo", { id = id })
	task.wait(R.WARP_FADE)
	-- 暗くなるあいだに、たおれた・体が変わった・大きくなった・何かを始めたら、とばない
	if not alive(player) or player.Character ~= char or busy(player) or hum.Health <= 0 or root.Parent ~= char
		or (player:GetAttribute("BodyScale") or 1) > 1.5 then
		return
	end
	-- とぶ直前にもう一度、着く所が空いているかを見る（暗くなるあいだに人が来たら、まわりを探しなおす）
	-- 足場が消えていないか・人が来ていないかを、地面の調べからやり直して確かめる
	ground = groundAt(target.X, target.Z, target.Y, size, char)
	if not ground then
		send(player, "warpNo", { why = "busy" })
		return
	end
	local lift = root.Position.Y - char:GetPivot().Position.Y
	local hip = hum.HipHeight + root.Size.Y / 2
	local at = Vector3.new(ground.X, ground.Y + hip - lift + 0.5, ground.Z)
	local pivot = CFrame.new(at) * char:GetPivot().Rotation
	if not poseFits(char, pivot) then
		send(player, "warpNo", { why = "busy" })
		return
	end
	char:PivotTo(pivot)
	root.AssemblyLinearVelocity = Vector3.zero
	RankService.event(player, "warp")
end

-- ---- つなぐ --------------------------------------------------------------------------------------------
local function watchGrow(player)
	player:GetAttributeChangedSignal("BodyScale"):Connect(function()
		local s = player:GetAttribute("BodyScale")
		if type(s) == "number" and s > 1.5 then
			local now = os.clock()
			if lastGrow[player] == nil or now - lastGrow[player] >= R.GROW_GAP then
				lastGrow[player] = now
				RankService.event(player, "grow")
			else
				-- パワーは間かくの中では入れない。ミッション（大きくなろう）だけは進める
				if progress(player, "grow", 1) > 0 then
					addXp(player, R.XP.mission, "grow")
				end
				sendState(player)
			end
		end
	end)
	player.CharacterAdded:Connect(function()
		task.wait(0.5)
		if alive(player) then
			applyAura(player)
		end
	end)
end

function RankService.init()
	if not enabled() then
		return
	end
	TownSmashService = require(script.Parent.TownSmashService)
	FukuokaTown = require(script.Parent.FukuokaTown)
	TownDistricts = require(script.Parent.TownDistricts)
	LandmarkGuideService = require(script.Parent.LandmarkGuideService)
	TownSparService = require(script.Parent.TownSparService)
	SmashCombatService = require(script.Parent.SmashCombatService)
	SmashMatchService = require(script.Parent.SmashMatchService)
	local okLm, lm = pcall(require, Shared:FindFirstChild("Town13LM100"))
	LM100 = okLm and lm or nil

	TownSmashService.onBuildingDown(function(_id, attacker)
		if attacker then
			RankService.event(attacker, "building")
		end
	end)
	TownSmashService.onVehicleDown(function(attacker)
		RankService.event(attacker, "vehicle")
	end)
	TownSmashService.setBurstOf(RankService.burstOf)

	local lastSync = {}
	Remotes.Rank.OnServerEvent:Connect(function(player, intent, id)
		if not enabled() then
			return
		end
		if intent == "warp" then
			-- 受けつけの間（できなかった頼みも数える。連打でサーバーに調べものをさせない。Codex P2）
			local now = os.clock()
			if lastAsk[player] and now - lastAsk[player] < 1 then
				return
			end
			lastAsk[player] = now
			task.spawn(onWarp, player, id)
		elseif intent == "sync" then
			local now = os.clock()
			if lastSync[player] == nil or now - lastSync[player] >= 2 then
				lastSync[player] = now
				sendState(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastSync[player] = nil
	end)

	local function onLoaded(player)
		if not alive(player) or started[player] then
			return
		end
		started[player] = true
		seenNow[player] = {}
		sendState(player)
		applyAura(player)
	end
	PlayerData.Loaded:Connect(onLoaded)
	Players.PlayerAdded:Connect(watchGrow)
	for _, player in ipairs(Players:GetPlayers()) do
		watchGrow(player)
		if PlayerData.get(player) then
			onLoaded(player)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		lastGrow[player], lastWarp[player], started[player] = nil, nil, nil
		lastAsk[player], seenNow[player], hereNow[player] = nil, nil, nil
	end)

	task.spawn(function()
		while true do
			task.wait(R.LANDMARK_CHECK)
			local ok, err = pcall(checkLandmarks)
			if not ok then
				warn("[RankService] 名所の見回りに失敗: " .. tostring(err))
			end
		end
	end)
end

return RankService
