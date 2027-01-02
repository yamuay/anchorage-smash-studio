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
local RealCity = require(script.Parent.RealCity) -- TOWN-REALMAP-001: 地図どおりの街（はじめは OFF）
local RealLandmarks = require(Shared.RealLandmarks) -- TOWN-REALMAP-001
local PlayTrackService = require(script.Parent.PlayTrackService) -- PLAY-TRACK-001（行動の記録・Roblox の解析だけ）

local R = Config.RANK

local RankService = {}

-- init でつなぐ（ここで require すると、SmashMatchService などからこのモジュールを読むときに輪になる）
local TownSmashService, FukuokaTown, TownDistricts, LandmarkGuideService, TownSparService, SmashCombatService, SmashMatchService
local LM100 = nil

local lastGrow = {} -- [player] = os.clock()（大きくなったパワーの間かく）
local lastWarp = {} -- [player] = os.clock()（ワープできた時刻）
local lastTry = {} -- [player] = os.clock()（ワープの行き先をさがした時刻・Codex A1 P1）
local WARP_RETRY = 2 -- 秒
local lastAsk = {} -- [player] = os.clock()（ワープを頼まれた時刻。できなくても受けつけの間をあける）
local lastSpot = {} -- [player] = { p = 前の見回りの位置, t = 時刻 }
local MAX_SPEED = 300 -- studs/秒（横の動き。13 倍で走る〔約 210〕・乗り物にはねられる より速い動きは、とびうつりとみなす）
local MAX_SPEED_FIGHT = 1200 -- 街のモンコン中（設定上 約 1,040 まで速く走れる）
local hereNow = {} -- [player] = いま立っている名所の id（入ったときだけ数える）
local seenNow = {} -- [player] = { [ミッション番号] = { [名所の id] = true } }（そのミッションで数えた名所）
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
		PlayTrackService.mark(player, "rankUp")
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
local function progress(player, kind, n, onlyIdx)
	local m = PlayerData.missions(player)
	if not m then
		return 0
	end
	local cleared = 0
	for i, idx in ipairs(m.slots) do
		local mission = RankBook.mission(idx)
		if mission.kind == kind and (onlyIdx == nil or onlyIdx[idx]) then
			m.prog[i] = (m.prog[i] or 0) + n
			if m.prog[i] >= mission.need then
				cleared += 1
				if mission.kind ~= "grow" then
					-- PLAY-TRACK-001: 「大きくなろう」は数えない（はじめての体験でサーバーが大きくした時にもできてしまい、ほぼ全員に付くため）
					PlayTrackService.mark(player, "mission")
				end
				PlayerData.completeMission(player, i) -- できた印（ミッション番号）・次のミッション・見こみのパワー
				send(player, "missionDone", { kind = mission.kind, need = mission.need, xp = R.XP.mission })
				if mission.kind == "landmark" and seenNow[player] then
					seenNow[player][idx] = nil -- できたミッションの印は もう使わない
				end
			end
		end
	end
	PlayerData.markDirty(player)
	return cleared
end

-- 出来事（サーバーのほかの係が呼ぶ）。kind は Config.RANK.XP のキーか、"warp"（パワーなし・ミッションだけ）
-- onlyIdx: 進めるミッション番号の集合（名所は、その名所をまだ数えていないミッションだけ進める）。nil なら同じ種類の全部
function RankService.event(player, kind: string, count: number?, onlyIdx: { [number]: boolean }?)
	-- PLAY-TRACK-001: した事の印（その回で 1 回だけ）。godsAll は god。
	-- grow（SizeService が本人のおした分だけ知らせる）と landmark（名所に入った所で付ける）は、ここでは付けない
	if kind ~= "grow" and kind ~= "landmark" and kind ~= "landmarkXp" and kind ~= "landmarkAgain" then
		PlayTrackService.mark(player, if kind == "godsAll" then "god" else kind, kind == "godsAll") -- NAV-STORY-001: 全員に勝った時の分は、案内のミッションに数えない
	end
	if not enabled() or not alive(player) or PlayerData.missions(player) == nil then
		return
	end
	local n = math.max(1, math.floor(count or 1))
	local xp = (R.XP[kind] or 0) * n
	if kind == "landmarkXp" then
		xp = R.XP.landmark * n -- はじめての名所のパワーだけ（ミッションは進めない）
	end
	local missionKind = if kind == "godsAll" or kind == "landmarkXp" then nil elseif kind == "landmarkAgain" then "landmark" else kind
	local cleared = missionKind and progress(player, missionKind, n, onlyIdx) or 0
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
	if RealCity.enabled() and RealCity.toMap(position) then
		return RealCity.landmarkAt(position) -- TOWN-REALMAP-001
	end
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
-- いま出ている「名所に行こう」のミッション番号の一覧
local function landmarkMissions(player): { number }
	local list = {}
	local m = PlayerData.missions(player)
	if m then
		for _, idx in ipairs(m.slots) do
			if RankBook.mission(idx).kind == "landmark" then
				table.insert(list, idx)
			end
		end
	end
	return list
end

local function checkLandmarks()
	for player in pairs(started) do
		local char = alive(player) and player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not (hrp and hrp:IsA("BasePart") and Arena.inTown(hrp.Position)) then
			hereNow[player] = nil -- 街の外（ジム）に出たら、いまの名所の印を消す（もどって入れば また入った扱い）
		end
		-- 体の位置は子の画面が動かすので、前の見回りから速すぎる動き（とびうつり）のあとは、その回は名所を数えない（Codex P1）。
		-- サーバーのワープ・ジムからの出入りは moved でおぼえ直す
		local jumped = false
		if hrp and hrp:IsA("BasePart") then
			local now = os.clock()
			local last = lastSpot[player]
			if last and now > last.t then
				-- 横の動きだけを見る（大きくなる・はねられるの上下は入れない）。街のモンコン中は速く走れるので上限を上げる（Codex P1）
				local d = Vector2.new(hrp.Position.X - last.p.X, hrp.Position.Z - last.p.Z).Magnitude
				local cap = if player:GetAttribute("StreetReady") == true then MAX_SPEED_FIGHT else MAX_SPEED
				jumped = d > cap * (now - last.t) + 30
			end
			lastSpot[player] = { p = hrp.Position, t = now }
		end
		if jumped and hrp and hrp:IsA("BasePart") and Arena.inTown(hrp.Position) then
			-- とびうつった先の名所は「もういる」扱い（あとで歩いて出入りすれば数える）
			hereNow[player] = lmAt(hrp.Position)
		end
		if not jumped and hrp and hrp:IsA("BasePart") and Arena.inTown(hrp.Position) then
			local id = lmAt(hrp.Position)
			local seen = seenNow[player]
			local entered = id ~= nil and id ~= hereNow[player] -- 名所に入った（立ち続けているだけでは数えない）
			hereNow[player] = id
			if id and entered then
				PlayTrackService.mark(player, "landmark", false, id) -- PLAY-TRACK-001: 名所に入った（パワーやミッションに数えられなくても）
			end
			-- TRY-QUIET-001: はじめての体験の間（属性 GiantTry）は、名所のパワー・ミッション・お知らせを出さない（輪のビルに気が向くように）。
			-- 「もういる」扱いにして、体験のあとに歩いて出入りすれば今までどおり数える。行動の記録の印（上）はそのまま
			local quiet = R.TRY_QUIET == true and player:GetAttribute("GiantTry") == true
			if id and entered and seen and not quiet then
				-- 2 つの記録を分ける（Codex P2）: はじめての名所のパワー（保存の lm）と、ミッションで数えた名所（seen[ミッション番号]）。
				-- seen はミッションごと。出ていないあいだの訪問や、ほかのミッションで数えた所は、このミッションでは数える
				local first = PlayerData.markLandmark(player, id)
				local counted = false
				local only = {}
				for _, idx in ipairs(landmarkMissions(player)) do
					seen[idx] = seen[idx] or {}
					if not seen[idx][id] then
						seen[idx][id] = true
						only[idx] = true -- このミッションでは まだ数えていない名所（ほかのミッションでは数えない。Codex P2）
						counted = true
					end
				end
				if first then
					send(player, "landmark", { id = id })
					RankService.event(player, if counted then "landmark" else "landmarkXp", 1, only)
				elseif counted then
					-- 前に来た名所: パワーはなし・ミッションだけ進める（全部まわったあとも「名所に行こう」が終わるように）
					RankService.event(player, "landmarkAgain", 1, only)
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

-- 水の板（名前が Water で始まる BasePart）の箱。はじめて使うときに 1 回だけ集める（街の水は動かない）
local waterCache = nil
local function waterBoxes(): { { cf: CFrame, half: Vector3 } }
	if waterCache then
		return waterCache
	end
	waterCache = {}
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 5) == "Water" then
			table.insert(waterCache, { cf = d.CFrame, half = d.Size / 2 })
		end
	end
	return waterCache
end

-- 立てる面か: 急な坂・水・海の底はだめ（Codex P1）
local function goodFooting(hit: RaycastResult): boolean
	if hit.Normal.Y < 0.75 or hit.Material == Enum.Material.Water then
		return false
	end
	local name = hit.Instance.Name
	if string.sub(name, 1, 6) == "Seabed" or string.sub(name, 1, 5) == "Water" then
		return false
	end
	if RealCity.live() and RealCity.wetAt(hit.Position) then
		return false -- TOWN-REALMAP-001: 地図どおりの街の川・池・運河の底（Codex A1 P2）
	end
	-- 街の水の板は当たりも調べ（CanQuery）も無いので、レイでは見えない。名前が Water の板の箱の中（水面より下）かを形で見る（Codex P1）
	for _, w in ipairs(waterBoxes()) do
		local lp = w.cf:PointToObjectSpace(hit.Position)
		if math.abs(lp.X) <= w.half.X and math.abs(lp.Z) <= w.half.Z and lp.Y <= w.half.Y + 0.5 then
			return false
		end
	end
	return true
end

-- 予定の姿勢（pivot）で: 体の外わく（向きこみ）が空いている・ほかの子の体がない・足もとに立てる面がある（Codex P1）
local function poseFits(char: Model, pivot: CFrame): boolean
	local bcf, bsize = char:GetBoundingBox()
	local box = pivot * char:GetPivot():ToObjectSpace(bcf)
	-- 足の下のはしは地面にふれるので、下を 0.6 だけ上げた箱で見る
	local inner = Vector3.new(bsize.X, math.max(0.5, bsize.Y - 0.6), bsize.Z)
	local innerCf = box * CFrame.new(0, 0.3, 0)
	local world = OverlapParams.new()
	world.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = RealCity.groundFolders()
	table.insert(ignore, char)
	world.FilterDescendantsInstances = ignore -- TOWN-REALMAP-001: 地面はメッシュなので囲む箱では見ない（足もとは下のレイで見る）
	world.RespectCanCollide = true
	if #Workspace:GetPartBoundsInBox(innerCf, inner, world) > 0 then
		return false
	end
	if #Workspace:GetPartBoundsInBox(box, bsize, othersParams(char)) > 0 then
		return false
	end
	-- 調べに出ない部品（CanQuery=false）の体もあるので、ほかの子の体の外わく（体積）とも重ならないかを見る（Codex P1）
	local myHalf = bsize / 2
	for _, other in ipairs(Players:GetPlayers()) do
		local oc = other.Character
		if oc and oc ~= char then
			local ok, ocf, osize = pcall(oc.GetBoundingBox, oc)
			if ok then
				-- 相手の外わくを、こちらの箱の向きで包む箱にして重なりを見る（向きがちがっても少し大きめに見る＝安全な側）
				local lp = box:PointToObjectSpace(ocf.Position)
				local r = osize.Magnitude / 2
				if math.abs(lp.X) < myHalf.X + r and math.abs(lp.Y) < myHalf.Y + osize.Y / 2 and math.abs(lp.Z) < myHalf.Z + r then
					return false
				end
			end
		end
	end
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = allChars()
	rayParams.RespectCanCollide = true
	-- 足もと: まん中と 4 すみ（体の幅の 4 割）の 5 点が、どれも 4 studs 以内の立てる面に乗るか（Codex P1）
	local fx, fz = bsize.X * 0.4, bsize.Z * 0.4
	for _, o in ipairs({ Vector2.zero, Vector2.new(fx, fz), Vector2.new(-fx, fz), Vector2.new(fx, -fz), Vector2.new(-fx, -fz) }) do
		local bottom = (box * CFrame.new(o.X, -bsize.Y / 2 + 0.3, o.Y)).Position
		local foot = Workspace:Raycast(bottom, Vector3.new(0, -4, 0), rayParams)
		if not foot or not goodFooting(foot) then
			return false
		end
	end
	return true
end

-- とぶ先の姿勢をさがす: 名所の前と まわり 6 か所の 1 か所ずつで、上から下へ当たる面を順に見る。
-- 名所の高さ＋60 より上の面（屋根・高架）は通りぬけて下を調べ、立てる面で、予定の姿勢が入る所を返す。
-- 通りぬけた面のリストは 1 か所ごとに作りなおす（となりの候補で同じ床を無視しない。Codex P1）
local function findPivot(x: number, z: number, fromY: number, char: Model, hum: Humanoid, root: BasePart, maxUp: number?, budget: { n: number }?, face: Vector3?): CFrame?
	local _, charSize = char:GetBoundingBox()
	local step = math.max(4, math.max(charSize.X, charSize.Z) + 1)
	local offsets = { Vector2.zero, Vector2.new(step, 0), Vector2.new(-step, 0), Vector2.new(0, -step), Vector2.new(step, -step), Vector2.new(-step, -step), Vector2.new(0, -2 * step) }
	local lift = root.Position.Y - char:GetPivot().Position.Y
	local hip = hum.HipHeight + root.Size.Y / 2
	-- face = 着いた時に向く方（STORE-GYMS-001: 大橋・荒江はジムのビルの方）。無ければ今の向きのまま
	local rot = if face then CFrame.lookAt(Vector3.zero, face) else char:GetPivot().Rotation
	for _, o in ipairs(offsets) do
		local px, pz = x + o.X, z + o.Y
		local skip = allChars()
		local topY = fromY + 1500
		for _ = 1, 8 do
			local rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
			rayParams.FilterDescendantsInstances = skip
			rayParams.RespectCanCollide = true
			if budget then
				budget.n -= 1
				if budget.n < 0 then
					return nil -- 1 回のワープで調べる数の上限（Codex A1 P1）
				end
			end
			local hit = Workspace:Raycast(Vector3.new(px, topY, pz), Vector3.new(0, -(topY - fromY + 1500), 0), rayParams)
			if not hit then
				break
			end
			if hit.Position.Y <= fromY + (maxUp or 60) and goodFooting(hit) then
				local pivot = CFrame.new(hit.Position.X, hit.Position.Y + hip - lift + 0.5, hit.Position.Z) * rot
				if poseFits(char, pivot) then
					return pivot
				end
			end
			if hit.Instance == Workspace.Terrain then
				break -- 地形の下は調べない
			end
			topY = hit.Position.Y - 0.05 -- その面の すぐ下から続ける（屋根の下の地面を探す）
			table.insert(skip, hit.Instance)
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
	-- TOWN-REALMAP-001: 地図どおりの街では、名所の輪のはし（扉のある側）に立つ
	local area = if RealCity.enabled() then RealCity.area(row.id) else nil
	if area then
		return area.front -- 別エリア（太宰府・モールなど）の手前のはし
	end
	local real = if row.lm and RealCity.enabled() then RealLandmarks.get(row.lm) else nil
	if real then
		return RealCity.fromMap(real.x, real.y - real.r)
	end
	if not (LM100 and FukuokaTown) or RealCity.toMap(Vector3.zero) then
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

local WARP_RAYS = 300 -- 地図どおりの街で、1 回にまわりを調べる数の上限
-- 立てる所をさがす。地図どおりの街の名所は、輪のはしが建物や街の外のことがあるので、輪のまわりを順に見る
local function warpPivot(row, char: Model, hum: Humanoid, root: BasePart): CFrame?
	local target = warpTarget(row)
	if not target then
		return nil
	end
	RealCity.bringNear(target) -- TOWN-REALMAP-001: まだ出していないビルの中に立たせない
	local real = if row.lm and RealCity.enabled() and not RealCity.area(row.id) then RealLandmarks.get(row.lm) else nil
	if real then
		local budget = { n = WARP_RAYS }
		for _, far in ipairs({ 1, 0.6, 0.3 }) do
			for i = 0, 7 do
				local a = (i - 2) * math.pi / 4 -- はじめは南（扉のある側）
				local at = RealCity.fromMap(real.x + math.cos(a) * real.r * far, real.y + math.sin(a) * real.r * far)
				if at and Arena.inTown(at) then
					RealCity.bringNear(at) -- 大きい名所は、反対がわが target から 700 studs より遠いことがある
					local pivot = findPivot(at.X, at.Z, at.Y, char, hum, root, 6, budget) -- 屋根の上でなく地面
					if pivot then
						return pivot
					end
				end
			end
		end
	end
	local area = if RealCity.enabled() then RealCity.area(row.id) else nil
	return findPivot(target.X, target.Z, target.Y, char, hum, root, nil, nil, area and area.look)
end

local function busy(player, streetOk: boolean?): boolean
	if player:GetAttribute("FightReady") == true or (player:GetAttribute("StreetReady") == true and not streetOk) then
		return true -- ジムのモンコン・試合・観戦・街のモンコン
	end
	if player:GetAttribute("GiantTry") == true or player:GetAttribute("OnboardMoving") == true or player:GetAttribute("BodySizing") == true then
		return true -- はじめての体験（街へ運ぶじゅんびもふくむ）・大きさの切りかえ中
	end
	-- 乗り物にはねられて飛んでいる・ころがって起き上がるまで（Codex P1: とんだ先で残りの飛ぶ動きが続かないように）
	local tumble = player:GetAttribute("TumbleUntil")
	if type(tumble) == "number" and Workspace:GetServerTimeNow() < tumble then
		return true
	end
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		local v = hrp.AssemblyLinearVelocity
		if Vector2.new(v.X, v.Z).Magnitude > 60 or v.Y > 60 then
			return true -- ふっとんでいる（はねられた・技でとばされた）
		end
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

-- STORE-GYMS-001: エレベーター（StoreLift）も、ワープと同じ時は動かさない。ただし街のモンコンを着けているだけなら乗れる
function RankService.moveBusy(player): boolean
	if (player:GetAttribute("BodyScale") or 1) > 1.5 then
		return true
	end
	return busy(player, true)
end

-- サーバーが体を動かした（とびうつりに数えない）
function RankService.moved(player, position: Vector3)
	lastSpot[player] = { p = position, t = os.clock() }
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
	-- 立つ所をさがすのは重いので、見つからなかった時も WARP_RETRY 秒は次を受けない（Codex A1 P1）
	if RealCity.live() and lastTry[player] and now - lastTry[player] < WARP_RETRY then
		send(player, "warpNo", { why = "busy" })
		return
	end
	lastTry[player] = now
	local pivot = warpPivot(row, char, hum, root)
	if not pivot then
		send(player, "warpNo", { why = "busy" })
		return
	end
	lastWarp[player] = now
	local area = if RealCity.enabled() then RealCity.area(id) else nil
	send(player, "warpGo", { id = id, look = area and area.look }) -- look = 着いた時にカメラが向く方（大橋・荒江だけ）
	-- LOAD-WAIT-001: 行き先のまわりを先に届けはじめる（届くまでは待たない。着いた時に体が止まる時間を短くする）
	task.spawn(function()
		pcall(function()
			player:RequestStreamAroundAsync(pivot.Position, 5)
		end)
	end)
	task.wait(R.WARP_FADE)
	-- 暗くなるあいだに、たおれた・体が変わった・大きくなった・何かを始めたら、とばない
	if not alive(player) or player.Character ~= char or busy(player) or hum.Health <= 0 or root.Parent ~= char
		or (player:GetAttribute("BodyScale") or 1) > 1.5 then
		return
	end
	-- とぶ直前に、地面の調べからやり直す（暗くなるあいだに足場が消えた・人が来たら、まわりを探しなおすか断る）
	pivot = warpPivot(row, char, hum, root)
	if not pivot then
		send(player, "warpNo", { why = "busy" })
		return
	end
	char:PivotTo(pivot)
	lastSpot[player] = { p = pivot.Position, t = os.clock() } -- サーバーのワープは とびうつりに数えない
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
				local cleared = progress(player, "grow", 1)
				if cleared > 0 then
					-- ミッションのパワーは completeMission で見こみに入っている（ここで足すと二重。Codex P1）
					addXp(player, 0, "grow", cleared * R.XP.mission)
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

	TownSmashService.onBuildingDown(function(_id, attacker, chained)
		if attacker and not chained then -- SMASH-CHAIN-001: つながって吹っ飛んだビルは数えない（直接なぐったビルだけ）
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
	PlayerData.onRankSaved(function(player)
		if started[player] and alive(player) then
			sendState(player)
			applyAura(player)
		end
	end)
	Players.PlayerAdded:Connect(watchGrow)
	for _, player in ipairs(Players:GetPlayers()) do
		watchGrow(player)
		if PlayerData.get(player) then
			onLoaded(player)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		lastGrow[player], lastWarp[player], lastTry[player], started[player] = nil, nil, nil, nil
		lastAsk[player], seenNow[player], hereNow[player], lastSpot[player] = nil, nil, nil, nil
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
