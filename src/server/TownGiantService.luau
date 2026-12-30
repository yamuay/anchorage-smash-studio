-- TOWN-GIANT-001: 実寸の街を歩き回る、オリジナルの大きなはにわ「大はにわ」（Config.TOWN_GIANTS の説明を見る）。
-- Ryota 2026-12-15「福岡市内の街に…巨人たちが徘徊して、大きくなったプレイヤーを襲って戦えるようにして。世界の人が30分以上、楽しく戦えるゲームに」。
-- ほかの作品の巨人は、見た目・名前・設定をまねると権利と Roblox の規約にふれるので作らない。九州の古墳のはにわから作ったオリジナルの土の人形にした。
-- 作り:
--   ・大はにわの体は Roblox の部品ではなく、サーバーが持つ「場所・向き・HP・状態」だけ。Workspace.TownGiants の Configuration の属性に書き、
--     見た目・合図の輪・たおれる動きはクライアント（client/TownGiants.luau）が自分の画面に作る（街の乗り物と同じ考え。物理を使わないのでスマホでも軽い）。
--   ・子の技は今までの CombatAttack だけ（SmashCombatService.onSwing で受け付けた技を知る）。当たったか・HP・勝ち負け・ウェーブは全部ここで決める。
--     クライアントから来る新しい通信はない。保存しない。
--   ・子の HP は StreetFightService が持つ（foeHit・heal）。1 発の強さの数（§8-SMASH の DAMAGE）と人どうしの戦いの決まりは変えない。
--   ・打つのは街のモンコンを着けた 13 倍の子だけ。1 倍の子・モンコンなしの子・ひと休み中・もどった直後・スパーや神さまとの勝負の間の子は打たない。
-- TOWN-GODS-GIANT-001（Ryota 2026-12-15「神々も大はにわと同じく巨大化させて、大きいときだけ襲ってくるようにして。」）:
--   ・街の神さま（TownGodsService）も、同じ決まりの「住んでいる大きな体」（g.res）としてここで動かす（addResident）。
--     ウェーブの数・MAX_ALIVE・clearAll には入らない。建物はふまない。自分の場所（home）から leash より遠くへは追わず、歩いて帰る。
--     子が wake より遠いときは止まって待つ。たおれたあとは TownGodsService が RESPAWN 秒あとに出し直す（res.onGone）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local TownScale = require(Shared.TownScale)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)
local WaterLeap = require(Shared.WaterLeap) -- GODS-WATER-001

local SmashCombatService = require(script.Parent.SmashCombatService)
local StreetFightService = require(script.Parent.StreetFightService)
local TownSmashService = require(script.Parent.TownSmashService)
local PlayTrackService = require(script.Parent.PlayTrackService) -- PLAY-TRACK-001（行動の記録・Roblox の解析だけ）
local FukuokaTown = require(script.Parent.FukuokaTown)

local G = Config.TOWN_GIANTS
-- GODS-SHADOW-001: 神さまどうしのスパー（OFF・ないときは nil = 前と同じ）
local SPAR_G = if type(Config.GODS_SHADOW) == "table" and Config.GODS_SHADOW.ENABLED == true and Config.GODS_SHADOW.GIANT.SPAR.ENABLED == true then Config.GODS_SHADOW.GIANT.SPAR else nil
local C = Config.SMASH.COMBAT

local TownGiantService = {}

local rng = Random.new()
local folder: Folder? = nil
local giants = {} -- { giant }
local nextId = 0
local wave = 0
local phase = "idle" -- "idle"（街にだれもいない）| "wait"（次のウェーブを待つ）| "fight"
local nextAt = 0
local pending = {} -- これから出す種類の id（出る所が見つかるまで待つ）
local emptyFor = 0
local holdUntil = {} -- [player] = この時刻まで 13 倍の時間を数えない
-- NAV-10MIN-001（Codex A3 P1）: 大はにわと打ち合っている子だけに、帯のウェーブの文を先に出すための印。
-- 13 倍の時間を止める時刻（holdUntil）と同じ時刻を、本人の属性 GiantFightUntil に書く（2 秒より大きく変わった時だけ書く。見た目だけに使う）
local function markFight(player: Player, untilT: number)
	local NV = Config.NAV_GUIDE
	if type(NV) ~= "table" or NV.ENABLED ~= true or phase ~= "fight" then
		return
	end
	local old = player:GetAttribute("GiantFightUntil")
	if type(old) ~= "number" or untilT - old > 2 then
		player:SetAttribute("GiantFightUntil", untilT)
	end
end
local breatherUntil = {} -- [player] = この時刻まで、どの大はにわも打たない
local detourBudget = 0 -- GODS-CHASE-002: この回（tick）にまだ回り道をさがせる神さまの数
local leapBudget = 0 -- GODS-WATER-001: この回（tick）にまだ水のジャンプをさがせる神さまの数
local kidRest = {} -- [player] = GODS-CHASE-001: この時刻まで、神さま（CHASE）はこの子を追わない・打たない
local hintAt = {} -- [player] = 案内を出した時刻
local downs = {} -- [player] = この回にたおした数
local downHooks = {}
local introGuard = {} -- [player] = NEXT-FOE-001: この時刻まで、神さまはこの子をねらわない・当てない（この子から当てた神さまは別）
local bossGuard = {} -- [player] = RUN-10MIN-001: { from, till }。ラッシュのボスと 1 対 1 の間の守り（introGuard とは別に持ち、ボスが終わったら消す・Codex A2 P2）
local introHoldUntil: number? = nil -- NEXT-FOE-001: はじめての 1 体が、はじめのウェーブを待たせてよい期限（1 つだけ・のびない）
-- RUSH-CLEAR-001: はじめてのラッシュの最中の子がいるかを聞く口（RushService が init で入れる。こちらから RushService は読まない＝輪にならない）
local firstRushProbe: (() -> boolean)? = nil
local rushHoldFrom: number? = nil -- はじめのウェーブを待たせ始めた時（1 つだけ・のびない。街が空になってウェーブ 1 にもどる時に消す）
local waveHitAt = {} -- GODS-CROWD-001: [player] = ウェーブの大はにわに自分の技を最後に当てた時刻
local waveStartAt = math.huge -- GODS-CROWD-001: 今のウェーブが始まった時刻
local waveCrowd = false -- GODS-CROWD-001: 今のウェーブの相手に、小さい神さまの仲間が当てたか
local waveNoticeAt = -math.huge -- ウェーブの知らせを出した時刻（案内の 1 行で上書きしないように）

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function notice(player, text)
	if typeof(player) == "Instance" and player.Parent then
		Remotes.Ui:FireClient(player, "notice", text)
	end
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function rootOf(player): (BasePart?, Humanoid?)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if hrp and hrp:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return hrp, humanoid
	end
	return nil, nil
end

local function isBig(player): boolean
	local scale = player:GetAttribute("BodyScale")
	return typeof(scale) == "number" and scale > 1 and player:GetAttribute("BodySizing") ~= true
end

-- 街の中にいる子（体がある）
local function townPlayers()
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local hrp = rootOf(p)
		if hrp and Arena.inTown(hrp.Position) then
			table.insert(list, p)
		end
	end
	return list
end

local doorAt: Vector3? = nil -- ジムの扉の前（街の原点）
local function door(): Vector3?
	if not doorAt then
		doorAt = FukuokaTown.toWorld(0, 0)
	end
	return doorAt
end

-- ジムの扉の前（KEEP_OUT）にいる子か。大はにわはそこへ入らず、そこの子もねらわない・打たない（Codex P1）
local function nearDoor(position: Vector3): boolean
	local d = door()
	return d ~= nil and flat(position - d).Magnitude < G.KEEP_OUT
end

-- 大はにわが打ってよい子か（街のモンコン・13 倍・ひと休みやもどった直後でない・ほかの勝負の間でない）
local function fightable(player): boolean
	if not StreetFightService.isActive(player) or not isBig(player) or StreetFightService.isProtected(player) then
		return false
	end
	if SmashCombatService.inTownPair(player) then
		return false
	end
	if player:GetAttribute("GiantTry") == true then
		return false -- ONBOARD-GIANT-001: はじめての人の「ビルを 1 発でドカーン！」の間は打たない
	end
	local hrp = rootOf(player)
	return hrp ~= nil and Arena.inTown(hrp.Position) and not nearDoor(hrp.Position)
end

-- 子の足の高さが、大はにわの足もとの地面と同じ段か（高架や屋根の上の子は、下の大はにわの技が当たらない・ねらいつづけない。Codex P1）
local function sameLevel(g, hrp: BasePart, player): boolean
	local body = math.max((player.Character :: Model):GetScale(), 1)
	local feet = hrp.Position.Y - 3 * body
	local gap = math.abs(feet - g.pos.Y)
	-- GODS-CHASE-001（Codex #414 P2）: 神さまか子が屋根の上（またげる物より高い所）にいて、子が足をついているときは、ジャンプで上がり下りする差（JUMP_MIN）までを同じ段にする
	-- （前の 30 のままだと、28 下のとなりの屋根に立つ子に、輪は上の屋根に出たまま当たる）。空中の子と、地面の近くは前と同じ 30
	local c = g.res and g.res.chase
	if c and c.ENABLED and c.ROOF and math.max(feet, g.pos.Y) > FukuokaTown.LAND_TOP + G.STEP_OVER + 2 then
		local humanoid = (player.Character :: Model):FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.FloorMaterial ~= Enum.Material.Air then
			return gap <= c.JUMP_MIN
		end
	end
	return gap <= G.LEVEL_BAND
end

-- はじめての人の「ビルを 1 発でドカーン！」の子の近くの建物は、大はにわがふみつぶさない（光る輪のビルが先になくならないように。Codex P1）
-- NEXT-FOE-001: はじめての 1 体と 1 対 1 の間（introGuard）、神さま g はこの子に手を出さないか。この子が g に当てたあとは別
local introSince = {} -- [player] = 守りが始まった時刻（これより後にこの子が当てた神さまは、相手をしてよい）
local function guarded(g, player): boolean
	if g.res == nil then
		return false
	end
	local t = now()
	local hit = g.hitBy and g.hitBy[player]
	if t < (introGuard[player] or 0) and not (hit and hit >= (introSince[player] or 0)) then
		return true
	end
	local b = bossGuard[player]
	return b ~= nil and t < b.till and not (hit and hit >= b.from)
end

local tryAt = {} -- GiantTry の子の場所（1 秒ごと）
local tryHold = 0 -- ウェーブを待たせる GiantTry の子の数（ONBOARD-WAIT-001: のばした分の待ち＝属性 GiantTryLong の子は数えない）
local function nearTry(position: Vector3): boolean
	for _, at in ipairs(tryAt) do
		if flat(position - at).Magnitude < G.TRY_CLEAR then
			return true
		end
	end
	return false
end

local function puff(position: Vector3, size: number)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = CFrame.new(position)
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	e.Transparency = NumberSequence.new(0.2, 1)
	e.Size = NumberSequence.new(10 * size, 26 * size)
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(20, 45)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rate = 0
	e.Parent = p
	p.Parent = Workspace
	e:Emit(30)
	task.delay(2, function()
		p:Destroy()
	end)
end

-- ---- 立てる所 -------------------------------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true -- 当たりのある物だけ（こわれている建物・水・見た目だけの物は通す）
local boxParams = OverlapParams.new() -- GODS-CHASE-001: 体の高さの空きを見る（rayParams と同じ物を外す）
boxParams.FilterType = Enum.RaycastFilterType.Exclude
boxParams.RespectCanCollide = true
boxParams.MaxParts = 1

local function refreshIgnore()
	local list = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = list
	boxParams.FilterDescendantsInstances = list
end

-- 大はにわ（高さ height）が立てる所か。立てれば足もとの位置。
-- 地面は街の平らな陸（LAND_TOP）。STEP_OVER より低い物はまたぐ。上に物があるとき（高架の下）は、体の高さより上ならよい。
-- 建物・山・水・街の外・ジムの扉の前は立てない
-- GODS-WATER-001: wade = true のときは、浅い水の中にも立てる（足もとは水の面）
local function standable(at: Vector3, height: number, wade: boolean?): Vector3?
	local land = FukuokaTown.LAND_TOP
	local low = Vector3.new(at.X, land + G.STEP_OVER + 1, at.Z)
	local ground = Workspace:Raycast(low, Vector3.new(0, -(G.STEP_OVER + 6), 0), rayParams)
	if not ground or ground.Position.Y < land - 4 then
		return nil
	end
	local pos = ground.Position
	if not Arena.inTown(pos) then
		return nil
	end
	if FukuokaTown.inWater(pos + Vector3.new(0, 1, 0)) then
		if not wade then
			return nil
		end
		pos = Vector3.new(pos.X, math.max(pos.Y, FukuokaTown.WATER_TOP), pos.Z)
	end
	if nearDoor(pos) then
		return nil
	end
	local top = Workspace:Raycast(Vector3.new(at.X, land + 2600, at.Z), Vector3.new(0, -(2600 - G.STEP_OVER - 1), 0), rayParams)
	if top then
		-- 上に何かある: 足もとの少し上から見上げて、体の高さより上の物（高架の下の面）に当たればよい。
		-- 物の中から出した光はその物に当たらないので、建物の中は「何にも当たらない」＝立てない
		local up = Workspace:Raycast(low, Vector3.new(0, top.Position.Y - low.Y + 1, 0), rayParams)
		if not up or up.Position.Y < pos.Y + height then
			return nil
		end
	end
	return pos
end

-- 歩く先の平らな位置が、水・街の外・扉の前でないか（建物をふみつぶす前に見る。だめな向きの建物をこわさない。Codex P2）
local function openGround(at: Vector3): boolean
	local probe = Vector3.new(at.X, FukuokaTown.LAND_TOP, at.Z)
	return Arena.inTown(probe) and not FukuokaTown.inWater(probe + Vector3.new(0, 1, 0)) and not nearDoor(probe)
end

-- ---- GODS-CHASE-001: 神さまの追う速さと、建物の上（res.chase = Config.TOWN_GODS.GIANT.CHASE） -----------------------------
local function chaseOf(g)
	local c = g.res and g.res.chase
	return if c and c.ENABLED then c else nil
end

-- 追う・帰る速さ（神さまは speed × CHASE.SPEED。大はにわは前と同じ）
local function runSpeed(g): number
	local c = chaseOf(g)
	return g.def.speed * (if c then c.SPEED else 1)
end

-- GODS-WATER-001: 水を飛びこえる数（Config CHASE.WATER）。神さまでない・切ってあれば nil = 前と同じ
local function waterOf(g)
	local c = chaseOf(g)
	local w = c and c.WATER
	return if w and w.ENABLED then w else nil
end

-- その平らな位置が、街の中の水か
local function isWater(at: Vector3): boolean
	local probe = Vector3.new(at.X, FukuokaTown.LAND_TOP, at.Z)
	return Arena.inTown(probe) and FukuokaTown.inWater(probe + Vector3.new(0, 1, 0))
end

-- GODS-WATER-001: 神さまが今、水の中に立っているか。場所が変わった時だけ数え直す（歩いた・飛んだ・帰りのワープのあとに古い答えを使わない。Codex A1）
local function wetNow(g): boolean
	if waterOf(g) == nil then
		return false
	end
	if g.wetAt ~= g.pos then
		g.wetAt = g.pos
		g.over = isWater(g.pos)
		g.wet = g.over and g.pos.Y <= FukuokaTown.LAND_TOP + 0.8
	end
	return g.wet
end

-- GODS-WATER-002: 水の上の低い台（海の島・さん橋など）に、水からのジャンプで着いた・行き先がなくなって立っている神さまか。
-- wetNow は「水の面に立っている」だけなので、台の上（高さ 15.6）では、帰る動きがはたらかず、海の島で 350 秒より長く止まった（main a5f856e の確認）。
-- wetHome のない神さま（歩いて低い橋をわたる間など）は入れない
local function marooned(g): boolean
	return waterOf(g) ~= nil and not wetNow(g) and g.over and g.wetHome == true and g.pos.Y <= FukuokaTown.LAND_TOP + G.STEP_OVER + 2 -- 高架・屋根の上は、前からの「下りる」動きにまかせる
end

-- 自分の場所のすぐそばか（自分の場所が海の台の上の神さまは、そこに立っていてよい。帰りつづけない）
local HOME_NEAR = 40
local function atHome(g): boolean
	return g.res ~= nil and flat(g.pos - g.res.home).Magnitude < HOME_NEAR
end

-- 建物・高架・山の上の立てる所。平らな地面と STEP_OVER より低い物は standable が見るので nil。街の外・扉の前・かべのような面は立てない。
-- ふつうは、いちばん上の面。wantY（ねらう子の足の高さ）があり、いちばん上の面がその段よりずっと上（高架の下の低い屋根など。Codex #414 P1）のときは、
-- 子の段の近くの面を先にさがす（体の高さの空きがあるときだけ。物の中・天井の低い所には立たない）
local function roofSpot(at: Vector3, slope: number, wantY: number?, height: number): Vector3?
	local land = FukuokaTown.LAND_TOP
	local probe = Vector3.new(at.X, land, at.Z)
	if not Arena.inTown(probe) or nearDoor(probe) then
		return nil
	end
	local top = Workspace:Raycast(Vector3.new(at.X, land + 2600, at.Z), Vector3.new(0, -2600, 0), rayParams)
	if not top then
		return nil
	end
	if wantY and top.Position.Y > wantY + G.LEVEL_BAND then
		local mid = Workspace:Raycast(Vector3.new(at.X, wantY + G.LEVEL_BAND, at.Z), Vector3.new(0, -2 * G.LEVEL_BAND, 0), rayParams)
		if mid and mid.Position.Y > land + G.STEP_OVER + 2 and mid.Normal.Y >= slope then
			local room = Workspace:GetPartBoundsInBox(CFrame.new(mid.Position + Vector3.new(0, height * 0.5 + 2, 0)), Vector3.new(6, height, 6), boxParams)
			if #room == 0 then
				return mid.Position
			end
		end
	end
	if top.Position.Y <= land + G.STEP_OVER + 2 or top.Normal.Y < slope then
		return nil
	end
	return top.Position
end

-- g が at に立つなら、その足もと。roofOk のときは建物の上も（地面と屋根の両方に立てる所＝高架の下は、wantY〔ねらう子の足の高さ〕に近いほう）
local function spotFor(g, at: Vector3, roofOk: boolean, wantY: number?): Vector3?
	local ground = standable(at, g.height, wetNow(g) or marooned(g)) -- GODS-WATER-001: 水の中にいる神さまは、水の中も歩ける
	local c = chaseOf(g)
	if not (roofOk and c and c.ROOF) then
		return ground
	end
	if ground and (wantY == nil or math.abs(ground.Y - wantY) <= G.LEVEL_BAND) then
		return ground -- 地面に立てて、子も同じ段: 屋根は見ない（長い光を 1 本へらす）
	end
	local roof = roofSpot(at, c.SLOPE, wantY, g.height)
	if ground and roof then
		return if wantY and math.abs(roof.Y - wantY) < math.abs(ground.Y - wantY) then roof else ground
	end
	return ground or roof
end

-- 建物の上にいるか（平らな地面と、またげる物の上は入れない）
-- ＋2: standable は、またげる物（高さ STEP_OVER＋1 まで）の上にも立つ。PC の確認で、高さ 25〜26 の物の上を「屋根」と数えて、歩き回る神さまが上へ上がった
local function roofLine(): number
	return FukuokaTown.LAND_TOP + G.STEP_OVER + 2
end

local function onRoof(g): boolean
	return g.pos.Y > roofLine()
end

-- a から b へ、足もとより上（STEP_OVER より高い所）から頭の少し下までの体の高さを、まっすぐ通れるか
-- （速い一歩が、点と点の間のうすいかべ・ひさしを通りぬけない。Codex #414 P1/P2）。
-- GODS-CHASE-002: 前は 2 本の光（足もと＋27・体の 0.7）だけで、その間の高さのはり（高さ 32〜44 など）を通りぬけた（Codex A6 P1）。
-- 体の高さぶんの細い箱（WALK_BODY studs）でなぞる。頭の上 2 studs はあける（高架の下を前と同じく歩ける）
local function walkClear(a: Vector3, b: Vector3, height: number, c): boolean
	if (b - a).Magnitude < 0.05 then
		return true
	end
	local bottom = G.STEP_OVER + 2
	local tall = math.max(height - 2 - bottom, 2)
	local w = if c and c.WALK_BODY then c.WALK_BODY else 2
	return Workspace:Blockcast(CFrame.new(a + Vector3.new(0, bottom + tall * 0.5, 0)), Vector3.new(w, tall, w), b - a, rayParams) == nil
end

-- from から to へのジャンプの道すじが空いているか（Codex #414 P1・PC の確認: 高架や屋根のふちを通りぬけて飛んだ）。
-- 道すじはクライアントの見た目とまったく同じ 3 本: 低いほうの所でまっすぐ上（高いほう＋CLEAR まで）→ その高さで横 → 高いほうの所でまっすぐ下。
-- 体のはば（JUMP_BODY studs の箱）でなぞる。上に天井がある所からは飛べない
local function jumpClear(from: Vector3, to: Vector3, c, height: number): boolean
	local low, high = from, to
	if from.Y > to.Y then
		low, high = to, from
	end
	local top = high.Y + c.CLEAR
	local w = c.JUMP_BODY
	-- 上がり下り: 足もとの 6 上から、頭が「高いほう＋CLEAR＋体の高さ」に着くまで（上のはり・ひさしに頭が当たらない。Codex #414 P1）
	local a = Vector3.new(low.X, low.Y + 6, low.Z)
	if Workspace:Blockcast(CFrame.new(a), Vector3.new(w, 2, w), Vector3.new(0, top + height - a.Y, 0), rayParams) then
		return false
	end
	-- 横: 体の高さぶんの箱でなぞる
	local side = Vector3.new(high.X - low.X, 0, high.Z - low.Z)
	if side.Magnitude > 0.5 and Workspace:Blockcast(CFrame.new(low.X, top + height * 0.5, low.Z), Vector3.new(w, height, w), side, rayParams) then
		return false
	end
	-- 高いほうの所で下りる: 手すり・かべぎわ・屋根のふちの段に体がかからない。
	-- GODS-CHASE-002: 前は着地の 3 studs 上で確かめが終わり、着地の所の低い物（屋根のふちの段など）に体がうまった（Codex A6 P1・PC 197 回中 24）。
	-- 箱の下が着地の面の 1 studs 上に着くまでなぞる
	if Workspace:Blockcast(CFrame.new(high.X, top + 1, high.Z), Vector3.new(w, 2, w), Vector3.new(0, -(c.CLEAR - 1), 0), rayParams) then
		return false
	end
	-- GODS-CHASE-002: 着地した体の高さぶん（足もとの上から頭まで）に物がないか（屋根の少し上のはり・ひさし。Codex A1 P1）。
	-- 地面へ下りる時は、前と同じく STEP_OVER より低い物はまたぐ
	local base = if to.Y > roofLine() then 1.5 else G.STEP_OVER + 2
	local tall = math.max(height - 2 - base, 2)
	return #Workspace:GetPartBoundsInBox(CFrame.new(to + Vector3.new(0, base + tall * 0.5, 0)), Vector3.new(w, tall, w), boxParams) == 0
end

-- at の、高さ y の近く（±JUMP_MIN）の面。今いる段（屋根・高架の上）をそのまま歩く先をさがす
local function levelSpot(at: Vector3, y: number, c): Vector3?
	local hit = Workspace:Raycast(Vector3.new(at.X, y + c.JUMP_MIN, at.Z), Vector3.new(0, -2 * c.JUMP_MIN, 0), rayParams)
	if hit and hit.Normal.Y >= c.SLOPE then
		return hit.Position
	end
	return nil
end

-- ---- 属性（クライアントが見る） ----------------------------------------------------------------------------
local function publishMove(g, force: boolean?)
	local t = now()
	if force or (g.vel - g.sentVel).Magnitude > 2 or t - g.sentAt > 0.5 then -- TOWN-GIANT-002: クライアントの先読み（1.2 秒まで）より短い間かくで送る
		g.sentVel, g.sentAt = g.vel, t
		g.node:SetAttribute("P", g.pos)
		g.node:SetAttribute("V", g.vel)
		g.node:SetAttribute("PT", t)
	end
	if (g.face - g.sentFace).Magnitude > 0.05 then
		g.sentFace = g.face
		g.node:SetAttribute("Face", g.face)
	end
end

local function setState(g, state: string, seconds: number?)
	g.state = state
	g.stateUntil = if seconds then now() + seconds else math.huge
	g.node:SetAttribute("State", state)
	g.node:SetAttribute("ST", now())
end

-- GODS-CHASE-001: 高さのちがう所（屋根の上・下）へ山なりにジャンプする。サーバーは場所を着地点に変え、状態 "jump"（打たない・歩かない）にする。
-- クライアントは、ふっとび（fly）と同じ FlyFrom・P・FlyH・FlyT から山なりの動きを作る（形はジャンプ）
local function jumpTo(g, spot: Vector3, dir: Vector3, c, checked: boolean?): boolean
	if not checked and not jumpClear(g.pos, spot, c, g.height) then
		return false
	end
	local dy = math.abs(spot.Y - g.pos.Y)
	local jumpT = math.clamp(c.JUMP_TIME[1] + dy / c.JUMP_PER, c.JUMP_TIME[1], c.JUMP_TIME[2])
	g.node:SetAttribute("FlyFrom", g.pos)
	g.node:SetAttribute("FlyH", c.CLEAR) -- クライアントは「高いほう＋CLEAR まで上がる → 横 → 下りる」の 3 本でえがく（jumpClear と同じ道すじ）
	g.node:SetAttribute("FlyT", jumpT)
	g.node:SetAttribute("FlyArc", nil) -- GODS-WATER-001: 建物へのジャンプは 3 本の道すじ
	if dir.Magnitude > 0.01 then
		g.face = dir.Unit
	end
	g.pos, g.vel = spot, Vector3.zero
	g.descend, g.detour = nil, nil -- 飛んだら、古い場所から作った道は捨てる
	g.waitFor = 0 -- GODS-CHASE-004（Codex A1 P2）: 飛べたら、待ちの秒も 0 にもどす
	g.jumpReadyAt = now() + jumpT + c.JUMP_GAP -- 着地してから JUMP_GAP 秒は次のジャンプをしない（当たらない時間を続けない。Codex #414 P2）
	setState(g, "jump", jumpT)
	publishMove(g, true)
	return true
end

-- GODS-WATER-001: from から to へ、高さ h の山なり（クライアントの TownGiants と同じ式）で、体が物に当たらないか。
-- 地面・水の面から STEP_OVER までの低い物は、歩く時と同じくまたぐ。それより高い物（橋・建物）には、足先から頭まで当てない
-- （前は足もとから 27 studs をいつも外したので、飛んでいる間の足が橋げたに重なりえた。Codex A1 P2）
local ARC_PARTS = 8
local function arcClear(from: Vector3, to: Vector3, h: number, height: number, body: number): boolean
	local base = G.STEP_OVER + 2
	local prev, prevRise = from, 0
	for i = 1, ARC_PARTS do
		local u = i / ARC_PARTS
		local rise = 4 * h * u * (1 - u)
		local at = from:Lerp(to, u) + Vector3.new(0, rise, 0)
		local low = math.max(2, base - math.min(prevRise, rise)) -- 足もとから箱の下まで
		local tall = math.max(height - low + h / (ARC_PARTS * ARC_PARTS), 2) -- 山なりは、区切りをむすぶ直線より h / 区切り² だけ高い（Codex A2 P2）
		local lift = Vector3.new(0, low + tall * 0.5, 0)
		if Workspace:Blockcast(CFrame.new(prev + lift), Vector3.new(body, tall, body), at - prev, rayParams) then
			return false
		end
		-- 逆向きにもなぞる: Blockcast は始めから重なっている物を返さないので、区切りの所でちょうど重なり始める柱を見のがし、
		-- 川の高架の柱に重なって着いた（写しの Studio の確認 12 回中 4 回）。飛び出す所だけは細い箱（柱のそばからも、はなれる向きへは飛べる）
		local back = if i == 1 then math.min(body, 4) else body
		if Workspace:Blockcast(CFrame.new(at + lift), Vector3.new(back, tall, back), prev - at, rayParams) then
			return false
		end
		prev, prevRise = at, rise
	end
	-- 着く所の体の高さに物がないか: うすい箱を頭の上から足もとの上へ下ろす。GetPartBoundsInBox はメッシュを外わくの箱で見るので使わない
	-- （大濠の池は、まわりの当たりを 1 つにまとめたメッシュの外わくに入っていて、どこにも着けなかった。写しの Studio の確認）
	return Workspace:Blockcast(CFrame.new(to + Vector3.new(0, height - 2, 0)), Vector3.new(body, 1, body), Vector3.new(0, base - height + 2, 0), rayParams) == nil
end

local function publishWave()
	local left = #pending
	for _, g in ipairs(giants) do
		if g.state ~= "down" and not g.res and not g.intro then
			left += 1
		end
	end
	Workspace:SetAttribute("GiantWave", wave)
	Workspace:SetAttribute("GiantLeft", left)
	Workspace:SetAttribute("GiantBreak", phase ~= "fight")
	return left
end

-- ---- 出す・消す -------------------------------------------------------------------------------------------
-- 子の近く（SPAWN_NEAR）で、どの子からも SPAWN_NEAR[1] より遠い、立てる所
local function spawnSpot(height: number): Vector3?
	local list = townPlayers()
	if #list == 0 then
		return nil
	end
	-- 街のモンコンの子の近くを先に
	local active = {}
	for _, p in ipairs(list) do
		if StreetFightService.isActive(p) then
			table.insert(active, p)
		end
	end
	local pool = if #active > 0 then active else list
	for _ = 1, G.SPAWN_TRIES do
		local anchor = rootOf(pool[rng:NextInteger(1, #pool)])
		if anchor then
			local a = rng:NextNumber(0, 2 * math.pi)
			local r = rng:NextNumber(G.SPAWN_NEAR[1], G.SPAWN_NEAR[2])
			local spot = standable(anchor.Position + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), height)
			if spot then
				local clear = true
				for _, p in ipairs(list) do
					local hrp = rootOf(p)
					if hrp and flat(hrp.Position - spot).Magnitude < G.SPAWN_NEAR[1] then
						clear = false
						break
					end
				end
				if clear then
					return spot
				end
			end
		end
	end
	return nil
end

local function activeCount(): number
	local n = 0
	for _, p in ipairs(townPlayers()) do
		if StreetFightService.isActive(p) then
			n += 1
		end
	end
	return n
end

-- ウェーブの大はにわの数（住んでいる神さま g.res は数えない）
local function waveCount(): number
	local n = 0
	for _, g in ipairs(giants) do
		if not g.res and not g.intro then -- NEXT-FOE-001: はじめての 1 体（g.intro）はウェーブの数・わくに入れない
			n += 1
		end
	end
	return n
end

-- res があれば「住んでいる大きな体」（TOWN-GODS-GIANT-001・神さま）: def は res.def・場所は at（かならず渡す）・HP はウェーブで増えない
local function spawnGiant(kindId: string, at: Vector3?, res: any?): any
	local def = if res then res.def else G.KINDS[kindId]
	if not def or not folder then
		return nil
	end
	local height = G.BODY.HEIGHT * def.size
	local spot = at or (if res then nil else spawnSpot(height))
	if not spot then
		return nil
	end
	local scaleHp = if res or def.first then 1 else math.min(G.HP_WAVE_MAX, 1 + G.HP_PER_WAVE * math.max(0, wave - 1))
	if def.boss then
		scaleHp *= 1 + G.HP_PER_PLAYER * math.max(0, activeCount() - 1)
	end
	local maxHp = math.floor(def.hp * scaleHp)
	nextId += 1
	local node = Instance.new("Configuration")
	node.Name = "Giant_" .. nextId
	local a = rng:NextNumber(0, 2 * math.pi)
	local face = Vector3.new(math.cos(a), 0, math.sin(a))
	local g = {
		id = nextId, kind = kindId, def = def, node = node,
		pos = spot, vel = Vector3.zero, face = face,
		sentVel = Vector3.zero, sentAt = 0, sentFace = face,
		hp = maxHp, maxHp = maxHp,
		height = height, radius = G.BODY.RADIUS * def.size,
		state = "walk", stateUntil = math.huge,
		target = nil, helloUntil = 0, nextAttackAt = 0, attack = nil,
		goal = nil, pauseUntil = now() + 1.5, stuckFor = 0, farFor = 0,
		gaveUp = {}, hitters = {}, footHits = {},
		res = res, returning = false, returnFor = 0,
	}
	node:SetAttribute("Kind", kindId)
	node:SetAttribute("Size", def.size)
	if res then
		-- クライアントは Config.TOWN_GIANTS.KINDS にない体を、この属性から作る（Look = ReplicatedStorage.TownGodLooks の見本の名前）
		node:SetAttribute("Label", def.name)
		node:SetAttribute("Look", res.look)
	end
	node:SetAttribute("Hp", maxHp)
	node:SetAttribute("MaxHp", maxHp)
	node:SetAttribute("Face", face)
	node:SetAttribute("Born", now())
	setState(g, "walk")
	publishMove(g, true)
	node.Parent = folder
	table.insert(giants, g)
	puff(spot + Vector3.new(0, height * 0.4, 0), def.size)
	return g
end

local function removeGiant(g)
	local i = table.find(giants, g)
	if i then
		table.remove(giants, i)
	end
	g.node:Destroy()
	if g.res and g.res.onGone then
		task.spawn(g.res.onGone, g.res) -- 神さま: TownGodsService が RESPAWN 秒あとに出し直す
	end
end

-- ウェーブの大はにわを全部消す（住んでいる神さまは残す）
local function clearAll()
	for i = #giants, 1, -1 do
		if not giants[i].res then
			giants[i].node:Destroy()
			table.remove(giants, i)
		end
	end
	table.clear(pending)
end

-- ---- ウェーブ ---------------------------------------------------------------------------------------------
local function pickKind(n: number): string
	local total, list = 0, {}
	for id, def in pairs(G.KINDS) do
		if not def.boss and not def.first and n >= (def.from or 1) then
			total += def.weight or 1
			table.insert(list, { id = id, w = def.weight or 1 })
		end
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	local r = rng:NextNumber(0, total)
	for _, e in ipairs(list) do
		r -= e.w
		if r <= 0 then
			return e.id
		end
	end
	return "clay"
end

local function startWave(n: number)
	wave = n
	phase = "fight"
	waveStartAt = now()
	waveCrowd = false
	rushHoldFrom = nil -- RUSH-CLEAR-001: ウェーブが始まったら起点を消す（Codex A1 P2）
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("GiantFightUntil") ~= nil then
			p:SetAttribute("GiantFightUntil", nil) -- NAV-10MIN-001（Codex A5 P2）: 前のウェーブの印を消す
		end
	end
	introHoldUntil = nil -- NEXT-FOE-001: ウェーブが始まったら、待たせる期限は終わり
	table.clear(pending)
	local boss = G.BOSS_EVERY > 0 and n % G.BOSS_EVERY == 0
	local count = math.min(G.MAX_ALIVE, G.COUNT_BASE + math.floor((n - 1) / G.COUNT_STEP))
	if boss then
		table.insert(pending, "king")
		for _ = 1, math.min(2, count - 1) do
			table.insert(pending, "clay")
		end
	else
		for _ = 1, count do
			table.insert(pending, pickKind(n))
		end
	end
	local text = if boss then string.format(G.TEXT.boss, n) else string.format(G.TEXT.wave, n, #pending)
	waveNoticeAt = now()
	for _, p in ipairs(townPlayers()) do
		notice(p, text)
	end
	publishWave()
end

local function waveCleared()
	phase = "wait"
	nextAt = now() + G.BREAK
	local text = string.format(G.TEXT.clear, wave)
	for _, p in ipairs(townPlayers()) do
		-- スパー・神さま・ロボとの勝負の間の子は、HP の表示がその勝負のものなので、もどさない・知らせない（Codex P1）
		if StreetFightService.isActive(p) and not SmashCombatService.inTownPair(p) then
			-- GODS-CROWD-001（Codex A2/A3 P2）: 小さい神さまの仲間がこのウェーブの相手に当てたときは、このウェーブの相手に
			-- 自分の技を当てた子だけ HP をもどし、「もどったよ」もその子だけに出す。仲間がかかわらなかったウェーブは前と同じ
			if not waveCrowd then
				StreetFightService.heal(p, nil)
				notice(p, text)
			elseif (waveHitAt[p] or -math.huge) >= waveStartAt then
				-- Codex A4 P2: ひと休み中・たおれている子は HP がもどらないので「もどったよ」も出さない
				if StreetFightService.heal(p, nil) then
					notice(p, text)
				end
			end
		end
	end
	publishWave()
end

-- ---- たおれる・よろける -------------------------------------------------------------------------------------
function TownGiantService.onGiantDown(fn)
	table.insert(downHooks, fn)
end

-- RUSH-GOD-001: 大きな神さまをたおした子ごとに fn(player, "god")、13 倍の技でふっとばした子に fn(player, "god_fly") を呼ぶ
-- （たおした時は、街の 1 対 1 の間の子には呼ばない。大はにわは上の onGiantDown）
local godHooks = {}
function TownGiantService.onGodBeat(fn)
	table.insert(godHooks, fn)
end

-- RUN-10MIN-001: ラッシュのボスがたおれた時に fn(持ち主, ボスの番号, 持ち主がこのボスに当てたか)
local bossHook: ((Player, number, boolean) -> ())? = nil
function TownGiantService.onRunBossDown(fn: (Player, number, boolean) -> ())
	bossHook = fn
end

local function downGiant(g, dir: Vector3)
	if g.state == "down" then
		return
	end
	g.target, g.attack = nil, nil
	g.vel = Vector3.zero
	g.node:SetAttribute("Atk", nil)
	g.node:SetAttribute("DownDir", if dir.Magnitude > 0.01 then dir.Unit else g.face)
	g.node:SetAttribute("Hp", 0)
	setState(g, "down", G.FADE)
	publishMove(g, true)
	local res = g.res
	for player in pairs(g.hitters) do
		if res then
			-- 神さま: 数えるのは TownGodsService（アンカレP・ランク・お知らせ）。大はにわの「合計 ○体」には入れない
			if player.Parent == Players then
				PlayTrackService.mark(player, "haniwa")
				local inPair = SmashCombatService.inTownPair(player)
				if not inPair then
					StreetFightService.heal(player, G.HEAL_ON_DOWN)
					for _, fn in ipairs(godHooks) do
						task.spawn(fn, player, "god")
					end
				end
				if res.onDown then
					task.spawn(res.onDown, res, player, not inPair)
				end
			end
		elseif player.Parent == Players then
			PlayTrackService.mark(player, "haniwa")
			downs[player] = (downs[player] or 0) + 1
			player:SetAttribute("GiantDowns", downs[player])
			if not SmashCombatService.inTownPair(player) then -- Codex P1: ほかの勝負の HP の表示を上書きしない
				StreetFightService.heal(player, G.HEAL_ON_DOWN)
				notice(player, string.format(G.TEXT.down, g.def.name, downs[player]))
			end
			for _, fn in ipairs(downHooks) do
				task.spawn(fn, player, g.kind, wave)
			end
		end
	end
	if g.runOwner then
		bossGuard[g.runOwner] = nil
	end
	if g.runOwner and bossHook then
		task.spawn(bossHook, g.runOwner, g.id, g.hitters[g.runOwner] == true) -- RUN-10MIN-001: 手つだった子がたおした時も、持ち主が 1 回でも当てていれば進む（Codex A3 P2）
	end
	publishWave()
end

local function stagger(g)
	g.footHits = {}
	g.attack = nil
	g.vel = Vector3.zero
	g.node:SetAttribute("Atk", nil)
	g.node:SetAttribute("Foot", nil)
	g.staggerReadyAt = now() + G.STAGGER + G.STAGGER_GAP
	setState(g, "stagger", G.STAGGER)
	publishMove(g, true)
end

-- GODS-FAST-001: 大きな神さまとの戦いを速くする数（Config.TOWN_GODS.GIANT.FIGHT.FAST）。神さまでない・切ってあれば nil = 前と同じ
local function fastOf(g)
	local F = g.res and g.res.fight
	local f = F and F.ENABLED and F.FAST
	return if f and f.ENABLED then f else nil
end

-- ふっとびの数（FAST.FLY にあればそれ・なければ前の FIGHT.FLY）
local function flyNum(g, key: string): number
	local f = fastOf(g)
	if f and f.FLY and f.FLY[key] ~= nil then
		return f.FLY[key]
	end
	return g.res.fight.FLY[key]
end

-- GODS-FAST-001: ぐんと飛び出して終わりにゆるむ飛び方（クライアントの TownGiants と同じ式: 進んだ割合 e = 1 − (1 − w)²・w = 時間の割合）。
-- 横に進んだ割合 u から時間の割合 w = 1 − √(1 − u) にもどし、山なりの高さの割合 4w(1 − w) を返す（クライアントは時間で高さをかくので、
-- 横の割合 u で高さを出すと、距離 340 で約 20 studs ずれ、屋上をこえて見えるビルがこわれた。Codex #458 A1 P1）。fast でなければ前と同じ 4u(1 − u)
local function arcAt(fast: boolean, u: number): number
	u = math.clamp(u, 0, 1)
	local w = if fast then 1 - math.sqrt(1 - u) else u
	return 4 * w * (1 - w)
end

-- ---- GODS-FIGHT-001: お互い大きくふっとぶ（神さまだけ・res.fight = Config.TOWN_GODS.GIANT.FIGHT） ------------------------
-- 13 倍の子の技で、神さまを当てられた向きへ山なりにふっとばす。サーバーは落ちる所へ場所を変え、状態 "fly"（打たない・歩かない）にする。
-- クライアントは FlyFrom（飛びはじめ）・P（落ちる所）・FlyH（高さ）・FlyT（秒）から山なりの動きを作る。ふっとんだら true
-- attacker（SMASH-CHAIN-001・B）= 技を当てた 13 倍の子（つながるドカーンの点をもらう子）
local function launchGod(g, technique: string, away: Vector3, attacker: Player?): boolean
	local F = g.res and g.res.fight
	if not (F and F.ENABLED) then
		return false
	end
	local base = F.FLY.DIST[technique]
	local t = now()
	if not base or g.state == "down" or g.state == "fly" or g.state == "land" or t < (g.flyReadyAt or 0) then
		return false
	end
	if g.state == "windup" and not F.FLY.BREAK[technique] then
		return false -- 合図は止めない（前と同じ）。前げりとスマッシュキックは止めてふっとばす（FIGHT.FLY.BREAK）
	end
	-- GODS-FAST-001（Codex #458 A1 P1）: ふっとんだあとは、神さまが 1 回打つ（strike）まで、次はふっとばない（合図も止めない）。
	-- 起き上がりの GAP だけだと、easy のふみつけ（合図 0.72 秒）が出る前にまたふっとばせ、何人かの前げりで合図も消せた。
	-- 子がいなくて打てないときも ずっと飛ばないままにしないよう、SWING_MAX 秒でとける
	if t < (g.swingLock or 0) then
		return false
	end
	-- PC 2 回目: ほかの神さまが子を打って みんなが REST 秒待つ間に SWING_MAX が切れ、最初の合図をスマッシュキックで消してまたふっとばせた
	-- → ふっとんだあとの最初の合図は、時間が切れていても止めない（打ち終わる〔strike〕まで）
	-- 前の戦いの分がいつまでも残らないよう、firstSwing は FIRST_SWING 秒で切れる（Codex #458 A3 P2）
	if g.state == "windup" and g.firstSwing and t < g.firstSwing then
		return false
	end
	local lost = 1 - math.clamp(g.hp / math.max(g.maxHp, 1), 0, 1)
	local dist = math.min(base * (1 + F.FLY.LOST * lost), F.FLY.MAX)
	-- SMASH-CHAIN-001（B）: 飛ぶ道すじ（体のはば・山なりの高さ）にかかる、こわせるビルを先に 1 けん選ぶ。
	-- 選べたら、着地できるかは そのビルがない時の地面で見る（このビルの当たりを外してさがす）。そのビルの四角の中には下ろさない（もどった時にうまる）
	local chainId, ctx = nil, nil
	local eased = fastOf(g) ~= nil -- GODS-FAST-001: ぐんと出てゆるむ飛び方（arcAt）
	if g.res and attacker then
		ctx = TownSmashService.newBodyChain("GOD", attacker)
	end
	if ctx then
		-- 先の見当: 着地の高さはまだ分からないので、いちばん低い地面（LAND_TOP）まで下りる道すじで見る（屋根の上から下へ飛ぶ時も入る）。
		-- 着地が決まったら、下で本当の道すじ（クライアントの TownGiants と同じ「飛びはじめ→着地の直線＋山なり」）で見直す（Codex P2）
		local arc = math.clamp(dist * flyNum(g, "ARC"), F.FLY.ARC_MIN, F.FLY.ARC_MAX)
		local y, land = g.pos.Y, FukuokaTown.LAND_TOP
		local id0, _, free = TownSmashService.firstInPath(g.pos, away, dist, g.radius, math.min(y, land) + G.STEP_OVER, math.huge, ctx, function(s: number): number
			local u = math.clamp(s / dist, 0, 1)
			return y + (math.min(y, land) - y) * u + arc * arcAt(eased, u)
		end)
		-- 手前のビルがこわせない（ほかの予約など）時は選ばない: 前と同じく、そのビルがある地面で着地をさがす（Codex A1 P1）
		chainId = if free then id0 else nil
	end
	local spot = nil
	local oldRay, oldBox = rayParams.FilterDescendantsInstances, boxParams.FilterDescendantsInstances
	if chainId then
		local ignore = table.clone(oldRay)
		for _, p in ipairs(TownSmashService.solidPartsOf(chainId)) do
			table.insert(ignore, p)
		end
		rayParams.FilterDescendantsInstances = ignore
		boxParams.FilterDescendantsInstances = ignore
	end
	local ok = pcall(function()
		for _, k in ipairs(F.FLY.TRY) do
			local at = g.pos + away * dist * k
			if not (chainId and TownSmashService.insideBuilding(chainId, at, g.radius)) then
				spot = spotFor(g, at, true, nil) -- GODS-CHASE-001: 屋根の上からは、地面か、となりの屋根へ
				if spot then
					dist *= k
					break
				end
			end
		end
	end)
	if chainId then
		rayParams.FilterDescendantsInstances = oldRay
		boxParams.FilterDescendantsInstances = oldBox
	end
	if not ok or not spot then
		return false
	end
	-- GODS-FAST-001: 当たった一しゅんの止まり（HITSTOP）も飛ぶ秒に入れる（その間は前と同じく打たない・技も当たらない）
	local fast = fastOf(g)
	local stop = if fast then flyNum(g, "HITSTOP") else 0
	local flyT = stop + flyNum(g, "TIME") + dist / flyNum(g, "TIME_PER")
	local hitId, hitU = nil, 0
	if ctx then
		-- 着地が決まった本当の道すじ（距離・山なり・着地の高さ）で、当たるビルを見直す（Codex P2）
		local arcF = math.clamp(dist * flyNum(g, "ARC"), F.FLY.ARC_MIN, F.FLY.ARC_MAX)
		local y0, y1 = g.pos.Y, spot.Y
		local finalId, finalAt, finalFree = TownSmashService.firstInPath(g.pos, away, dist, g.radius, math.min(y0, y1) + G.STEP_OVER, math.huge, ctx, function(s: number): number
			local u = math.clamp(s / dist, 0, 1)
			return y0 + (y1 - y0) * u + arcF * arcAt(eased, u)
		end)
		-- 確定した道すじで当たる時だけこわす（手前に落ちて当たらないビルはこわさない。Codex A1 P1）
		if finalId and finalFree and not TownSmashService.insideBuilding(finalId, spot, g.radius) then
			hitId, hitU = finalId, finalAt / math.max(dist, 1)
		end
	end
	if hitId and ctx then
		-- 体がビルに着く時刻に吹っ飛ばす
		local u = hitU
		local id, cctx = hitId, ctx
		-- GODS-FAST-001: 止まり（stop）のあと、ぐんと出てゆるむ（ease-out）ので、その割合の所に着く時刻へもどす
		local at = if fast then stop + (flyT - stop) * (1 - math.sqrt(1 - math.clamp(u, 0, 1))) else flyT * u
		task.delay(math.clamp(at, flyT * 0.1, flyT), function()
			TownSmashService.bodyHit(cctx, id, away)
		end)
	end
	g.attack = nil
	g.node:SetAttribute("Atk", nil)
	g.node:SetAttribute("FlyFrom", g.pos)
	g.node:SetAttribute("FlyH", math.clamp(dist * flyNum(g, "ARC"), F.FLY.ARC_MIN, F.FLY.ARC_MAX))
	g.node:SetAttribute("FlyT", flyT)
	g.node:SetAttribute("FlyStop", if fast then stop else nil) -- GODS-FAST-001: クライアントは、この秒止まってから ease-out で飛ぶ（nil = 前と同じ）
	g.face = -away -- 当てた子のほうを向いたまま、うしろへ飛ぶ
	g.pos, g.vel = spot, Vector3.zero
	g.descend, g.detour = nil, nil -- GODS-CHASE-003: ふっとんだら、古い場所から作った道は捨てる（Codex A1 P2）
	g.waitFor = 0 -- GODS-CHASE-004（Codex A2 P2）: ふっとばされたら、待ちの秒を 0 にもどす
	g.leapRec = nil -- GODS-WATER-001: 水で近づけない秒も、着いた所から数え直す
	g.flung = true -- GODS-WATER-002: ふっとんで着いた（水の上の台なら、歩いてわたる橋と区別して帰らせる）
	g.flyReadyAt = t + flyT + flyNum(g, "LAND") + flyNum(g, "GAP")
	g.swingLock = if fast and fast.FLY.SWING_MAX then t + flyT + flyNum(g, "LAND") + fast.FLY.SWING_MAX else nil
	g.firstSwing = if g.swingLock then g.swingLock + (fast.FLY.FIRST_SWING or 0) else nil
	setState(g, "fly", flyT)
	publishMove(g, true)
	return true
end

-- 神さまに打たれた 13 倍の子を、乗り物にはねられたときと同じ形（山なり・空中で回る・ころがって起き上がる）で大きくふっとばす。
-- HP（left）がへっているほど遠く高く
local function knockKid(g, player, dir: Vector3, left: number, move: string?)
	local K = g.res.fight.KNOCK
	local hpMax = if TownScale.FIGHT and TownScale.FIGHT.HP then TownScale.FIGHT.HP else 100
	local lost = 1 - math.clamp(left / math.max(hpMax, 1), 0, 1)
	local m = K.MOVE[move or ""] or { 1, 1, false }
	local fk = (fastOf(g) or {} :: any).KNOCK -- GODS-FAST-001: 低めに速く飛んで、早く起き上がる（とぶ距離は前と同じ）
	SmashCombatService.bump(player, dir, math.min(K.DIST * m[1] * (1 + K.LOST * lost), K.MAX), 0, {
		height = K.HEIGHT * m[2] * (1 + K.LOST_UP * lost) * (if fk then fk.HEIGHT else 1),
		turns = K.TURNS[rng:NextInteger(1, #K.TURNS)],
		side = m[3] == true,
		roll = if fk then fk.ROLL else K.ROLL,
		rollSpin = K.ROLL_SPIN,
		ceilGap = K.CEIL_GAP,
		getUp = K.GET_UP,
		wallCheck = K.WALL_CHECK,
	})
end

-- ---- 子の技が当たったか ------------------------------------------------------------------------------------
-- SmashCombatService が受け付けた技（冷却・モンコン・体の確かめはすんでいる）。届く距離は人への当たりと同じ REACH × 体の大きさ ＋ 大はにわの体の半径
-- RUN-10MIN-001: 13 倍の子の技が神さま・大はにわに当たるたびに fn(player) を呼ぶ／その子がへらす HP の倍（人どうしには使わない）
local hitHooks = {}
function TownGiantService.onKidHit(fn)
	table.insert(hitHooks, fn)
end
local damageOf: ((Player) -> number)? = nil
function TownGiantService.setDamageOf(fn: (Player) -> number)
	damageOf = fn
end

local function onSwing(attacker, technique)
	if #giants == 0 or C.REACH[technique] == nil or C.DAMAGE[technique] == nil then
		return
	end
	if not StreetFightService.isActive(attacker) or SmashCombatService.inTownPair(attacker) or StreetFightService.isProtected(attacker) then
		return
	end
	local hrp = rootOf(attacker)
	local char = attacker.Character
	if not hrp or not char or not Arena.inTown(hrp.Position) then
		return
	end
	local scale = math.max(char:GetScale(), 1)
	local look = flat(hrp.CFrame.LookVector)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	local feet = hrp.Position.Y - 3 * scale
	local best, bestGap = nil, math.huge
	for _, g in ipairs(giants) do
		-- GODS-FIGHT-002（Codex #389 P2）: ふっとんでいる神さまは、サーバーの場所（g.pos）がもう着地点なのに、見た目は空中を飛んでいる。
		-- 着地点で当たりを測ると、だれもいない所の近くの子が当て、空中の体を打っても外れるので、着地するまで技の当たりから外す
		-- GODS-CHASE-001: ジャンプの間も同じ（場所はもう着地点）。屋根の上の神さまには、下の子の技は届かない
		local c = chaseOf(g)
		local under = c ~= nil and c.ROOF and feet + 6 * scale + G.STEP_OVER < g.pos.Y
		if g.state ~= "down" and g.state ~= "fly" and g.state ~= "jump" and not under then
			local d = flat(g.pos - hrp.Position)
			local dist = d.Magnitude
			local gap = dist - g.radius
			local facing = dist < g.radius + 2 or look:Dot(d / dist) >= C.CONE_DOT
			-- 高さ: 子の足が大はにわの頭より上（屋根の上・高いジャンプの上）なら当たらない
			if gap <= C.REACH[technique] * scale and facing and feet <= g.pos.Y + g.height and gap < bestGap then
				best, bestGap = g, gap
			end
		end
	end
	local g = best
	if not g then
		return
	end
	local t = now()
	local big = scale > 1.5
	local damage = C.DAMAGE[technique] * StreetFightService.attackOf(attacker)
	if not big then
		-- 1 倍の子は大はにわに打たれないので、足もとの技は弱くする（Studio で 1 倍のジャブだけで土はにわを打たれずにたおせた）
		damage *= G.FOOT_DAMAGE
	elseif damageOf then
		local ok, k = pcall(damageOf, attacker)
		if ok and type(k) == "number" then
			damage *= math.clamp(k, 1, 4)
		end
	end
	g.hp = math.max(0, g.hp - damage)
	g.hitters[attacker] = true
	if big then
		for _, fn in ipairs(hitHooks) do
			task.spawn(fn, attacker)
		end
	end
	g.hitAt = t
	if g.res then
		g.hitBy = g.hitBy or {}
		g.hitBy[attacker] = t -- NEXT-FOE-002: 守りの間に、この子のほうから当てたか（hitters はごほうび用なので消さない）
	end
	holdUntil[attacker] = t + G.HOLD_SECONDS
	if not g.res and not g.intro then
		waveHitAt[attacker] = t -- GODS-CROWD-001: ウェーブの相手に自分の技を当てた時刻（はじめての 1 体は数えない・Codex A3 P2）
	end
	if not g.res and not g.intro then
		markFight(attacker, t + G.HOLD_SECONDS) -- Codex A4 P1: 今のウェーブの敵に当てた時だけ（街の神さま・はじめての 1 体は数えない）
	end
	local away = flat(g.pos - hrp.Position)
	away = if away.Magnitude > 0.01 then away.Unit else look
	g.node:SetAttribute("Hp", math.ceil(g.hp))
	g.node:SetAttribute("HitHeavy", technique == "smashKick")
	g.node:SetAttribute("HitAt", t)
	if g.hp <= 0 then
		downGiant(g, away)
		return
	end
	if g.returning and g.res and flat(hrp.Position - g.res.home).Magnitude < g.res.leash then
		g.returning = false -- 帰るとちゅうの神さまに、自分の場所の中から当てた: ふり向いて相手をする（帰る背中を打ちつづけられないように）
	end
	if big and g.target == nil and fightable(attacker) then
		local fast = fastOf(g)
		g.target, g.helloUntil = attacker, t + (if fast then fast.HELLO else G.HELLO) -- GODS-FAST-001: 早く打ち返す
		g.waitTarget, g.waitFor = nil, 0 -- GODS-CHASE-004（Codex A2 P2）: think の外でねらいを付けた時も、待ちの秒は 0 から
		g.leapRec = nil -- GODS-WATER-001（Codex A4 P1）: 水で近づけない秒も 0 から
	end
	if not big then
		-- 1 倍の子は足もと: FOOT_WINDOW 秒のうちに FOOT_HITS 回でよろける。
		-- よろけている間と、よろけたあと STAGGER_GAP 秒は数えない（前は、よろけている間の当たりも数えたので、
		-- 1 倍の子が打ちつづけると、よろけがおわった次の 1 発ですぐまたよろけ、ずっと打ち返せなかった）
		if g.state == "stagger" or g.state == "fly" or g.state == "land" or t < (g.staggerReadyAt or 0) then
			return -- GODS-FIGHT-001: ふっとんでいる・起き上がる間もよろけない
		end
		local keep = {}
		for _, at in ipairs(g.footHits) do
			if t - at <= G.FOOT_WINDOW then
				table.insert(keep, at)
			end
		end
		table.insert(keep, t)
		g.footHits = keep
		g.node:SetAttribute("Foot", #keep)
		if #keep >= G.FOOT_HITS and g.state ~= "stagger" then
			stagger(g)
			for player in pairs(g.hitters) do
				notice(player, if g.res then g.res.text.stagger else G.TEXT.stagger)
			end
		end
		return
	end
	-- GODS-FIGHT-001: 神さまは 13 倍の技で大きくふっとぶ（ふっとべないときは前と同じ）
	if launchGod(g, technique, away, attacker) then
		for _, fn in ipairs(godHooks) do
			task.spawn(fn, attacker, "god_fly") -- RUSH-GOD-001
		end
		return
	end
	-- 13 倍の技: 少し下がって、少し止まる（出している合図は止めない。合図を止めるのは足もとのよろけだけ）
	local push = G.PUSH[technique] or 0
	if push > 0 and g.state == "walk" then
		local spot = spotFor(g, g.pos + away * push, true, g.pos.Y)
		-- GODS-CHASE-001: 屋根の上では、同じ段の中だけ下がる。GODS-CHASE-002: 神さまは間の物を通りぬけて下がらない（Codex A6 P1）
		local c = chaseOf(g)
		if spot and math.abs(spot.Y - g.pos.Y) <= G.LEVEL_BAND and (not c or walkClear(g.pos, spot, g.height, c)) then
			g.pos = spot
		end
	end
	if g.state == "walk" and t >= (g.flinchReadyAt or 0) then
		-- 何人かで続けて当てても止まりつづけないように、止まったあと FLINCH_GAP 秒は止まらない（Codex P2）
		local fast = fastOf(g)
		local flinch, gap = G.FLINCH, G.FLINCH_GAP
		if fast then
			-- GODS-FAST-001: 当たるたびに短くのけぞる。ROW_WINDOW 秒の間をあけずに ROW 回のけぞったら、ARMOR 秒はのけぞらない（ずっと止めておけない）
			flinch = fast.FLINCH
			-- 前ののけぞりから ROW_WINDOW 秒の中なら続けて数える（Codex #458 A1 P2: 前は + FLINCH で 0.66 秒の幅になっていた）
			g.flinchRow = if t - (g.flinchLastAt or -math.huge) <= fast.ROW_WINDOW then (g.flinchRow or 0) + 1 else 1
			g.flinchLastAt = t
			if g.flinchRow >= fast.ROW then
				g.flinchRow = 0
				gap = fast.ARMOR
			else
				gap = fast.FLINCH_GAP
			end
		end
		g.vel = Vector3.zero
		g.flinchUntil = t + flinch
		g.flinchReadyAt = t + flinch + gap
		g.node:SetAttribute("FlinchAt", if fast then t else nil) -- GODS-FAST-001: クライアントが、のけぞる形を出す（見た目だけ）
		publishMove(g, true)
	end
end

-- ---- 大はにわの技 -----------------------------------------------------------------------------------------
-- GODS-CHASE-004: 神さまの「待ちの秒」。順番待ち（"crowd"）と、当てたあとの待ちの間に遠くて進めない時（"rest"）を合わせて数え、
-- WAIT_GIVE 秒でその子をいったんあきらめる。Studio の中だけ、出口の種類と秒を属性 WaitOut に書く（QA-012 手順 12 で 2 つの出口を見分ける。Codex A2 P2）
-- 進めたかは、同じ子とのきょりを前の回までのいちばん近い記録（g.waitBest）とくらべて見る（1 studs より近づいたら 0 にもどす）。
-- 同じ回の中の一歩の前後ではくらべない＝子が同じだけにげつづけても時計は止まらない（Codex A6 P2）。
-- g.waitFor を 0 にもどす所（打つ・飛ぶ・ふっとぶ・技がとどく・ねらう子が変わる など）のあとは、記録を今のきょりから取り直す
local function waitTick(g, target: Player, t: number, dt: number, dist: number, chase, kind: string)
	if (g.waitFor or 0) <= 0 or g.waitBest == nil or g.waitPos == nil then
		g.waitBest, g.waitPos = dist, g.pos
	elseif dist > g.waitBest then
		-- 子が遠ざかった: 記録を取り直す（追い直しの始まりからの近づきで見る）。時計は止めない（Codex A7 P2）
		g.waitBest, g.waitPos = dist, g.pos
	elseif dist < g.waitBest - 1 and flat(g.pos - g.waitPos).Magnitude >= 1 then
		-- 神さまが自分で動いて近づいた時だけ 0 にもどす（止まったままの神さまに、子がふっとんで近づいただけでは消さない）
		g.waitBest, g.waitPos, g.waitFor = dist, g.pos, 0
		return
	end
	g.waitFor = (g.waitFor or 0) + dt
	if g.waitFor < (chase.WAIT_GIVE or 8) then
		return
	end
	if RunService:IsStudio() then
		g.node:SetAttribute("WaitOut", string.format("%s %.1f %.1f", kind, g.waitFor, t))
	end
	g.gaveUp[target] = t + G.GIVE_UP
	g.target, g.goal, g.stuckFor = nil, nil, 0
	g.waitTarget, g.waitFor = nil, 0
	g.leapRec = nil -- GODS-WATER-001（Codex A4 P1）: 水で近づけない秒も 0 から
	g.swingLock, g.firstSwing = nil, nil
end

local function startAttack(g, kind: string, center: Vector3)
	local spec = g.def[kind]
	local t = now()
	local fast = fastOf(g)
	local wind = spec[1] * (if fast then fast.WINDUP else 1) -- GODS-FAST-001: 合図を短く（輪の大きさ・HP をへらす数は前と同じ）
	g.attack = { kind = kind, center = center, radius = spec[3], damage = spec[2], at = t + wind }
	g.waitFor = 0 -- GODS-CHASE-004（Codex A2 P2）: 打つ番が来たら、待ちの秒を 0 にもどす
	g.leapRec = nil -- GODS-WATER-001
	g.vel = Vector3.zero
	-- GODS-FIGHT-001: 神さまは技の名前をえらぶ（見た目と、打たれた子のふっとび方だけ。輪・合図の長さ・HP をへらす数は kind のまま）
	local F = g.res and g.res.fight
	if F and F.ENABLED then
		local move = "stomp"
		if kind ~= "stomp" then
			local list = if rng:NextNumber() < F.KICK_CHANCE then F.KICKS else F.PUNCHES
			move = list[rng:NextInteger(1, #list)]
			if move == g.lastMove and #list > 1 then
				move = list[(table.find(list, move) :: number) % #list + 1]
			end
		end
		g.lastMove = move
		g.attack.move = move
		g.node:SetAttribute("AtkMove", move)
	end
	-- Atk = (輪のまん中 x, 半径, z)・AtkAt = 当たる時刻。クライアントは地面に赤い輪を出す
	g.node:SetAttribute("AtkKind", kind)
	g.node:SetAttribute("AtkT", wind) -- 合図の長さ（クライアントの動きと輪の広がり。KINDS にない体〔神さま〕のため）
	g.node:SetAttribute("AtkAt", g.attack.at)
	g.node:SetAttribute("Atk", Vector3.new(center.X, spec[3], center.Z))
	setState(g, "windup", wind)
	publishMove(g, true)
end

local function strike(g)
	local atk = g.attack
	g.attack = nil
	g.node:SetAttribute("Atk", nil)
	local fast = fastOf(g)
	g.swingLock, g.firstSwing = nil, nil -- GODS-FAST-001: 1 回打ったので、またふっとばせる（GAP は別に見る）
	setState(g, "recover", if fast then fast.RECOVER else 0.7) -- GODS-FAST-001: 打ったあと早く動き出す
	g.nextAttackAt = now() + rng:NextNumber(g.def.cooldown[1], g.def.cooldown[2]) * (if fast then fast.COOLDOWN else 1)
	if not atk then
		return
	end
	local t = now()
	for _, player in ipairs(Players:GetPlayers()) do
		-- GODS-CHASE-001: 待ち（kidRest）の間の子には、別の子をねらった神さまの輪も当たらない（Codex #414 P1）
		if fightable(player) and t >= (breatherUntil[player] or 0) and not guarded(g, player) and not (chaseOf(g) and t < (kidRest[player] or 0)) then
			local hrp, humanoid = rootOf(player)
			if hrp and humanoid then
				local d = flat(hrp.Position - atk.center)
				local inRing = d.Magnitude <= atk.radius and sameLevel(g, hrp, player)
				local airborne = humanoid.FloorMaterial == Enum.Material.Air
				-- ふみつけはジャンプでよけられる。パンチは、頭より上にいればよけられる
				local body = math.max((player.Character :: Model):GetScale(), 1)
				local dodged = if atk.kind == "stomp" then airborne else (hrp.Position.Y - 3 * body) > g.pos.Y + g.height
				if inRing and not dodged then
					local guarding = SmashCombatService.isGuarding(player)
					local damage = atk.damage * (if guarding then G.GUARD_RATIO else 1)
					local left, down = StreetFightService.foeHit(player, damage)
					if left ~= nil then
						breatherUntil[player] = t + G.BREATHER
						local c = chaseOf(g)
						if c then
							-- GODS-CHASE-001: 当てたあとは、どの神さまもその子を REST 秒待つ（ふっとんだ子にすぐ追いついて打ちつづけない。
							-- 当てた 1 体だけ待つと、2 体目が BREATHER〔2.2 秒〕で打ち始める。Codex #414 P2）
							kidRest[player] = t + (if fast then fast.REST else c.REST) -- GODS-FAST-001: 子が早く起き上がる分、短く
						end
						holdUntil[player] = t + G.HOLD_SECONDS
						if not g.res and not g.intro then
							markFight(player, t + G.HOLD_SECONDS)
						end
						g.node:SetAttribute("StruckAt", t)
						if not down and not guarding then
							local away = flat(hrp.Position - g.pos)
							local dir = if away.Magnitude > 0.01 then away.Unit else g.face
							if g.res and g.res.fight and g.res.fight.ENABLED then
								knockKid(g, player, dir, left, atk.move) -- GODS-FIGHT-001
							else
								SmashCombatService.bump(player, dir, G.KNOCK.DIST, G.KNOCK.UP)
							end
						end
					end
				end
			end
		end
	end
end

-- ---- 歩く ------------------------------------------------------------------------------------------------
local TURNS = { 0, math.rad(40), math.rad(-40), math.rad(80), math.rad(-80) }

-- ほかの大はにわと重なる所か（Studio の 1 人 Play で、5 体が 1 か所に重なって札も体も読めなかった）。
-- 今より相手に近づくときだけ止める（重なったまま動けなくならないように、はなれる向きは通す）
local function crowded(g, to: Vector3): boolean
	for _, o in ipairs(giants) do
		if o ~= g and o.state ~= "down" then
			local need = (g.radius + o.radius) * G.SPACING
			local dNew = flat(to - o.pos).Magnitude
			if dNew < need and dNew < flat(g.pos - o.pos).Magnitude then
				return true
			end
		end
	end
	return false
end

-- GODS-CHASE-003: at に、ほかの大はにわ・神さまがもう立っているか（中心の間が、体の半径の合計 × SPACING × k より近い）。
-- 回り道・下りる道で、同じふち・同じ所に何体も重ならないために見る（Codex A1 P2・PC の確認で重なりが main の約 2.6 倍）
local function occupied(g, at: Vector3, k: number): boolean
	for _, o in ipairs(giants) do
		if o ~= g and o.state ~= "down" and math.abs(o.pos.Y - at.Y) <= G.LEVEL_BAND then
			if flat(at - o.pos).Magnitude < (g.radius + o.radius) * G.SPACING * k then
				return true
			end
		end
	end
	return false
end

-- 近くの大はにわから、はなれる向き（重なりをほどく・まわりをかこむように散らばる）
local function apart(g): Vector3
	local push = Vector3.zero
	for _, o in ipairs(giants) do
		if o ~= g and o.state ~= "down" then
			local d = flat(g.pos - o.pos)
			local need = (g.radius + o.radius) * G.SPACING
			local m = d.Magnitude
			if m < need then
				push += (if m > 0.01 then d / m else Vector3.new(math.cos(g.id), 0, math.sin(g.id))) * (1 - m / need)
			end
		end
	end
	return push
end

-- GODS-CHASE-001: 乗っていた屋根がなくなったときに、下りる先をさがす所（真下 → まわり 8 方向 × 2 つの距離）
local DROP_OFFSETS = { Vector3.zero }
for _, r in ipairs({ 30, 70 }) do
	for i = 0, 7 do
		table.insert(DROP_OFFSETS, Vector3.new(math.cos(i * math.pi / 4) * r, 0, math.sin(i * math.pi / 4) * r))
	end
end

-- GODS-CHASE-001: 子のすぐ近くにいるのに、子の段へ飛べない（真上・真下に高架の面などがある）ときの回り道をさがす（Codex #414 P1）。
-- 近くの「今の段の所 S」と、そこから飛べる「子の段の所 L」の組をさがし、S へ歩いて L へ飛ぶ。L は、S から子のほう（高架の下の神さま・上の子）と、
-- S から外のほう（高架の上の神さま・下の子）にさがす。かならず jumpClear で飛べる組だけをえらぶ
-- （前は、子の段の所を飛べるか見ずにえらび、高架の上の神さまが、真下の地面の真上で止まった。PC の確認 4 回目・Codex A5 P1）
-- GODS-CHASE-002: 回り道で着けなかった・飛べなかった所を、いくつか（3 つまで）覚える（1 つだけだと、2 つ目で失敗した時に 1 つ目を忘れて
-- 2 つの所を行き来した。Codex A4 P2）
local function markBad(g, at: Vector3, untilT: number)
	local list = g.detourBad or {}
	table.insert(list, 1, { at = at, untilT = untilT })
	list[4] = nil
	g.detourBad = list
end

local function badEdge(g, at: Vector3, r: number): boolean
	local t = now()
	for _, bad in ipairs(g.detourBad or {}) do
		if t < bad.untilT and flat(at - bad.at).Magnitude < r then
			return true
		end
	end
	return false
end

local function findDetour(g, kid: Vector3, feetY: number, c)
	local roof = onRoof(g)
	for _, off in ipairs(DROP_OFFSETS) do
		if off.Magnitude > 1 then
			local q = g.pos + off
			local here = if roof then levelSpot(q, g.pos.Y, c) else standable(q, g.height)
			if here and (badEdge(g, here, c.STEP_CHECK) or occupied(g, here, 1)) then -- GODS-CHASE-003: ほかの神さまが立っているふちはえらばない
				here = nil -- GODS-CHASE-002: さっき着けなかった・飛べなかった所は、近くのさがし方でもえらばない（Codex A3 P2）
			end
			if here and math.abs(here.Y - g.pos.Y) <= c.JUMP_MIN then
				local toKid = flat(kid - here)
				local ways = { off.Unit }
				if toKid.Magnitude > 1 then
					table.insert(ways, 1, toKid.Unit)
				end
				for _, way in ipairs(ways) do
					for along = c.STEP_CHECK, c.STEP_CHECK * c.DETOUR_ALONG, c.STEP_CHECK do
						local l = spotFor(g, here + way * along, true, feetY)
						if l and math.abs(l.Y - feetY) <= c.JUMP_MIN and math.abs(l.Y - here.Y) > c.JUMP_MIN and jumpClear(here, l, c, g.height) then
							return { to = here, jump = l, roof = roof, wantY = g.pos.Y }
						end
					end
				end
			end
		end
	end
	-- GODS-CHASE-002: 近くに組がない（はば 320 の高架のまん中など。Codex A6 P1・PC で 22 秒下りない）。屋根・高架の上の神さまは、
	-- 8 方向へ今の段をたどってふち（段が切れる所）を見つけ、そのふちから外へ飛べる所をさがす。いちばん近いふちをえらぶ
	if roof and c.DETOUR_FAR then
		local best, bestAlong = nil, math.huge
		for i = 0, 7 do
			local way = Vector3.new(math.cos(i * math.pi / 4), 0, math.sin(i * math.pi / 4))
			local last = nil
			local prev = g.pos
			for along = c.DETOUR_FAR_STEP, c.DETOUR_FAR, c.DETOUR_FAR_STEP do
				if along >= bestAlong then
					break
				end
				local q = levelSpot(g.pos + way * along, g.pos.Y, c)
				if q and math.abs(q.Y - g.pos.Y) <= c.JUMP_MIN and not walkClear(prev, q, g.height, c) then
					break -- GODS-CHASE-002: ふちまで歩けない向き（柱・手すり）はえらばない（Codex A1 P2）
				end
				if q and math.abs(q.Y - g.pos.Y) <= c.JUMP_MIN then
					last, prev = { q, along }, q
				else
					if last and (badEdge(g, last[1], c.DETOUR_FAR_STEP * 1.5) or occupied(g, last[1], 1)) then
						last = nil -- GODS-CHASE-002: さっき着けなかったふちは、ほかの向きをさがす（Codex A1 P2）
					end
					if last then
						for out = c.STEP_CHECK, c.STEP_CHECK * 3, c.STEP_CHECK do
							local l = spotFor(g, last[1] + way * (c.DETOUR_FAR_STEP * 0.5 + out), true, feetY)
							if l and math.abs(l.Y - feetY) <= c.JUMP_MIN and math.abs(l.Y - last[1].Y) > c.JUMP_MIN and jumpClear(last[1], l, c, g.height) then
								best, bestAlong = { to = last[1], jump = l, roof = roof, wantY = g.pos.Y }, last[2]
								break
							end
						end
					end
					break
				end
			end
		end
		return best
	end
	return nil
end

-- GODS-WATER-001: 水の向こう岸（遠ければ水の中）へ、山なりに飛ぶ。far = 飛んでよい長さ（子の手前まで）。
-- 飛んだ・着いたばかりで次のジャンプを待っている（その場で止まる）なら true。飛べる所がなければ false（呼んだがわは前と同じ歩き方をする）
local function leapWater(g, dir: Vector3, far: number, w): boolean
	local t = now()
	if far < w.MIN then
		return false
	end
	-- 水で進もうとしている: 子に近づけない秒（leapClock）を数え始める
	local rec = g.leapRec
	if rec and g.target == rec.target then
		if not rec.on then
			rec.on, rec.best, rec.at = true, rec.dist, t
		end
		rec.tryAt = t
	end
	if t < (g.leapTryAt or 0) then
		return false
	end
	-- 着いたばかり・この回（tick）にさがせる数（PER_TICK）を使い切った: その場で待つ（待った神さまは次の回に先にさがす）
	local ready = t >= (g.jumpReadyAt or 0)
	if ready and g.leapGrant then
		g.leapGrant = nil
		leapBudget += 1 -- この神さまの分として取ってあった
	end
	if not ready or leapBudget <= 0 then
		if ready then
			g.leapAskAt = g.leapAskAt or t
		end
		g.leaping = true
		g.vel = Vector3.zero
		g.face = dir
		return true
	end
	g.leapAskAt = nil
	leapBudget -= 1
	local leap = WaterLeap.plan(g.pos, dir, far, w, {
		isWater = isWater,
		dry = function(at)
			return standable(at, g.height)
		end,
		wet = function(at)
			-- GODS-WATER-002: 水の面だけ。水の上の台や岩の上には、水からのジャンプで着かない（着いたあと行き先がなくなる）
			local spot = standable(at, g.height, true)
			return if spot and spot.Y <= FukuokaTown.LAND_TOP + 0.8 then spot else nil
		end,
		free = function(at)
			return not occupied(g, at, 0.6)
		end,
		clear = function(from, to, h)
			return arcClear(from, to, h, g.height, w.BODY)
		end,
	})
	if not leap then
		g.leapTryAt = t + w.RETRY
		return false
	end
	local way = flat(leap.to - g.pos)
	local leapT = w.TIME + way.Magnitude / w.PER
	g.node:SetAttribute("FlyFrom", g.pos)
	g.node:SetAttribute("FlyH", leap.h)
	g.node:SetAttribute("FlyT", leapT)
	g.node:SetAttribute("FlyArc", if leap.wet then "wet" else "dry") -- クライアントは山なりにえがく（"wet" は着いた所で水の輪）
	g.face = way.Unit
	g.pos, g.vel = leap.to, Vector3.zero
	g.descend, g.detour = nil, nil
	g.leaping = true
	g.jumpReadyAt = t + leapT + w.GAP
	g.leapGap = w.GAP
	g.wetHome = true -- GODS-WATER-002: ねらう子がいなくなったら、水の上（台もふくむ）からは自分の場所へ帰る
	g.stuckFor, g.waitFor = 0, 0 -- 飛べた: 前にたまった待ちの秒で、着いてすぐあきらめない（近づけない秒は leapClock が数える）
	setState(g, "jump", leapT)
	publishMove(g, true)
	return true
end

-- GODS-WATER-001（Codex A1・A2 P1）: 水で進もうとしてから（rec.on）、子にいちばん近づいた時刻をおぼえ、歩き・待ち・さがして失敗・飛んでいる間を
-- ぜんぶふくめて WAIT_GIVE 秒 近づけなければ、いったんあきらめる（true）。think の頭（着地のあと）で、今のきょりを見て決める。
-- 水で進もうとしていない間は数えない（陸の追いかけは前と同じ）。hold = 技がとどく所・当てたあとの待ち（秒を進めない）
local function leapClock(g, target: Player, t: number, dt: number, dist: number, hold: boolean, chase): boolean
	local rec = g.leapRec
	if not rec or rec.target ~= target then
		rec = { target = target, best = dist, dist = dist, at = t, on = false }
		g.leapRec = rec
	end
	-- 子が動いて変わったきょりの分は、記録もずらす（神さまが自分で近づけた分だけを見る。子がにげた・ふっとんだあとに
	-- 追いついているのにあきらめない。Codex A4 P2）
	local kid = (rootOf(target) :: BasePart).Position
	if rec.kid then
		rec.best += flat(kid - g.pos).Magnitude - flat(rec.kid - g.pos).Magnitude
	end
	rec.kid = kid
	rec.dist = dist
	if not rec.on then
		return false
	end
	if dist < rec.best - 1 then
		-- いちばん近い記録より近づけた時だけ 0 にもどす（少し進んで少しもどる動きでは消さない。Codex A3 P2）
		rec.best, rec.at = dist, t
		return false
	end
	if t - rec.tryAt > 4 and not wetNow(g) then
		rec.on = false -- 陸に上がり、もう水ではなく陸を追っている（水の中では、歩く・待つ・回り道の間も数えつづける。Codex A4 P2）: 数えない（陸の追いかけは前と同じ）
		return false
	end
	if hold then
		rec.at += dt
		return false
	end
	if t - rec.at < (chase.WAIT_GIVE or 8) then
		return false
	end
	if RunService:IsStudio() then
		g.node:SetAttribute("WaitOut", string.format("leap %.1f %.1f", t - rec.at, t))
	end
	g.gaveUp[target] = t + G.GIVE_UP
	g.target, g.goal, g.stuckFor, g.waitFor, g.leapRec, g.detour = nil, nil, 0, 0, nil, nil
	g.swingLock, g.firstSwing = nil, nil
	return true
end

-- GODS-WATER-001: 一歩の先は水だが、今いる所からは飛べない（上に市場の屋根・横に店や木がある）時: 水ぎわまで短く進む。
-- 前は一歩（約 40 studs）の先が水だと少しも進まず、川の東岸の市場のほとりで 9 回中 7 回あきらめた（写しの Studio の確認）。
-- 進めたら、次の回に水ぎわからさがし直す
local CREEP = 2
local function creepToWater(g, dir: Vector3, dist: number, dt: number, c): boolean
	local at = g.pos
	dist = math.min(dist, c.STEP_CHECK * c.STEP_PARTS) -- ふつうの歩きと同じ上限（サーバーが重い回に調べすぎない。Codex A6 P2）
	for i = 1, math.floor(dist / CREEP) do
		local to = g.pos + dir * (i * CREEP)
		if isWater(to) or crowded(g, to) then
			break
		end
		local spot = standable(to, g.height)
		if not spot or math.abs(spot.Y - at.Y) > c.JUMP_MIN or not walkClear(at, spot, g.height, c) then
			break
		end
		at = spot
	end
	if flat(at - g.pos).Magnitude < CREEP - 0.1 then
		return false
	end
	g.vel = (at - g.pos) / math.max(dt, 1e-3)
	g.pos = at
	g.face = dir
	g.leapTryAt = 0
	return true
end

-- dir の向きへ dist 進む（だめなら少し曲がる）。進めたら true
-- GODS-CHASE-001: roofOk のとき、神さまは建物の上へも進む（高さが大きく変わる所へはジャンプ）。wantY = ねらう子の足の高さ
-- roofOk: true＝屋根へも（ジャンプあり）・"down"＝下りるだけ・"level"＝今の段だけ（ジャンプしない。GODS-CHASE-002 の待ちの間）
local function step(g, dir: Vector3, dist: number, dt: number, roofOk: (boolean | string)?, wantY: number?, noCrowd: boolean?, far: number?): boolean
	local c = chaseOf(g)
	g.leaping = false
	-- GODS-WATER-001: far（ねらう所までの長さ）があり、一歩の先が水なら、岸ぞいに曲がる前に飛びこえる。水の中なら、近い時は歩き、遠ければまた飛ぶ
	local w = if far then waterOf(g) else nil
	local high = w ~= nil and onRoof(g)
	if w and far and not high and (if wetNow(g) then far >= w.MIN * 2 else isWater(g.pos + dir * dist)) and leapWater(g, dir, far, w) then
		return true
	end
	if w and c and not high and not wetNow(g) and isWater(g.pos + dir * dist) and creepToWater(g, dir, dist, dt, c) then
		return true
	end
	-- 速い一歩（1 回 50〜65 studs）は STEP_CHECK ごとに区切って確かめる（行き先だけを見ると、間の細い建物を通りぬける。Codex #414 P1）
	-- サーバーが重い回（dt が長い）でも、1 歩で調べるのは STEP_PARTS か所まで（Codex #414 P2）
	if c then
		dist = math.min(dist, c.STEP_CHECK * c.STEP_PARTS)
	end
	local n = if c then math.max(1, math.ceil(dist / c.STEP_CHECK)) else 1
	local line = roofLine()
	for _, turn in ipairs(TURNS) do
		local d = if turn == 0 then dir else (CFrame.Angles(0, turn, 0) * dir)
		local to = g.pos + d * dist
		-- GODS-CHASE-003: 回り道・下りる道の途中（noCrowd）は、ほかの神さまに近づく向きでも止めない（はば 78 の高架の上で
		-- 神さまどうしが道をふさぎ合い、ふちへ行けずに上に残った見こみ）
		-- ただし、一歩の終わりがほかの神さまと大きく重なる所（半分より近い）へは進まない（Codex A1 P2）
		if (if noCrowd then crowded(g, to) and occupied(g, to, 0.5) else crowded(g, to)) or not (openGround(to) or ((wetNow(g) or marooned(g)) and isWater(to) and not nearDoor(to))) then
			continue
		end
		if G.SMASH_BUILDINGS and not g.res and not nearTry(to) then
			TownSmashService.smashAround(to, g.radius, d)
		end
		local at, moved, jump = g.pos, false, nil
		for i = 1, n do
			local spot = spotFor(g, g.pos + d * (dist * i / n), roofOk == true or roofOk == "down" or roofOk == "level", wantY)
			if not spot then
				break
			end
			if roofOk == "down" and c and spot.Y > at.Y + c.JUMP_MIN then
				break -- 歩き回る間は、屋根から下りるだけ（上へは上がらない）
			end
			-- ジャンプは、屋根へ上がる・屋根から下りる・屋根から屋根のときだけ（地面の低い物は、前と同じくまたいで歩く）
			if c and c.ROOF and math.abs(spot.Y - at.Y) > c.JUMP_MIN and (spot.Y > line or at.Y > line) then
				if roofOk ~= "level" and jumpClear(at, spot, c, g.height) then -- "level"（待ちの間の歩き）はジャンプしない
					if not moved then
						jump = spot
					end
					break -- 歩ける所まで歩いて止まり、次の回にそこからジャンプする
				end
				-- 飛べない（間に高架の面などがある）: 今いる段をそのまま歩く（ふちまで行けば、そこから飛べる。
				-- PC の確認: 高架の上のまん中に乗った神さまが、真下の地面へ飛べずに 100 秒より長く止まった）
				local same = levelSpot(g.pos + d * (dist * i / n), at.Y, c)
				if not same then
					break
				end
				spot = same
			end
			if c and not walkClear(at, spot, g.height, c) then
				break
			end
			at, moved = spot, true
		end
		if jump then
			if now() < (g.jumpReadyAt or 0) or not jumpTo(g, jump, d, c, true) then
				continue
			end
			return true
		end
		if moved then
			g.vel = (at - g.pos) / math.max(dt, 1e-3)
			g.pos = at
			g.face = d
			return true
		end
	end
	-- GODS-WATER-001: 屋根・高架の上から、すぐ先の水を飛びこえる（まず前と同じ道をさがしてから）
	if w and far and high and leapWater(g, dir, far, w) then
		return true
	end
	g.vel = Vector3.zero
	return false
end

local function pickTarget(g)
	local t = now()
	local best, bestDist = nil, G.AGGRO
	for _, player in ipairs(Players:GetPlayers()) do
		if fightable(player) and t >= (g.gaveUp[player] or 0) and not guarded(g, player) then
			local hrp = rootOf(player)
			local d = hrp and flat(hrp.Position - g.pos).Magnitude or math.huge
			if d < bestDist then
				best, bestDist = player, d
			end
		end
	end
	return best
end

-- GODS-SHADOW-001: 歩き回る神さまどうしのスパー（見た目はクライアントの client/GodShadow）。サーバーは相手をえらんで、
-- となりへ歩かせ、2 体とも TIME 秒止めて向き合わせるだけ（当たり・HP・おそう決まりは変えない。子が来たら今までどおり子をおそう）。
-- 属性: SparWith（相手の node の名前）・SparT（始まりの時刻・2 体で同じ）・SparUntil・SparA（先に打つがわ）
local function sparFree(p, t: number): boolean
	local by = p.sparBy
	local reserved = by ~= nil and by.sparWith == p and by.state ~= "down" and by.node.Parent ~= nil
	return p.res ~= nil and p.state == "walk" and p.target == nil and not p.returning and p.goal == nil and p.sparWith == nil
		and not reserved and (p.sparUntil or 0) <= t and (p.sparRestUntil or 0) <= t
end

-- となりへ歩いて行くのをやめた: 待ってもらっていた相手の待ちを、たのむ前の時刻へもどす（Codex A1 P1）
local function releaseReserve(g)
	local p = g.sparWith
	g.sparWith, g.sparGoUntil = nil, nil
	if p and p.sparBy == g then
		p.sparBy = nil
		if p.sparPause0 then
			p.pauseUntil = math.min(p.pauseUntil, p.sparPause0)
		end
		p.sparPause0 = nil
	end
end

-- スパーを終える（時間がすんだ・子をねらい始めた・帰る・たおれた）。相手がまだ自分と組んでいれば、相手も終える
local function clearSpar(g, t: number?)
	releaseReserve(g)
	local p = g.sparPartner
	g.sparPartner = nil
	if g.sparUntil then
		-- 早く終えた（子をねらった・相手がいなくなった）: スパーのためにのばした待ちだけを、スパーの前の時刻へもどす。
		-- そのあとに別の理由でのびた待ちは残す（Codex A2 P2）
		local tt = t or now()
		if tt < g.sparUntil and g.pauseUntil <= g.sparUntil + 0.01 then
			g.pauseUntil = math.min(g.pauseUntil, math.max(tt, g.sparPause1 or tt))
		end
		g.sparPause1 = nil
		g.sparUntil = nil
		g.sparRestUntil = (t or now()) + SPAR_G.COOLDOWN -- 同じ 2 体がすぐまた組まない（PC の確認: 180 秒で 6 回）
		g.node:SetAttribute("SparWith", nil)
		g.node:SetAttribute("SparT", nil)
		g.node:SetAttribute("SparUntil", nil)
		g.node:SetAttribute("SparA", nil)
	end
	if p and p.sparPartner == g then
		clearSpar(p, t) -- 相手も終える（待ちは上と同じく、スパーの前の時刻へもどる）
	end
end

-- 毎回の考える前に: 組みが続けられるかを見る（属性が古いまま残らない・待たせつづけない。Codex A1 P1・PC の確認）
local function watchSpar(g, t: number)
	if g.sparWith and (g.target ~= nil or g.returning or g.state ~= "walk" or g.goal == nil or t > (g.sparGoUntil or 0)) then
		releaseReserve(g)
	end
	local by = g.sparBy
	if by and (by.sparWith ~= g or by.node.Parent == nil or by.state == "down") then
		g.sparBy = nil
		if g.sparPause0 then
			g.pauseUntil = math.min(g.pauseUntil, g.sparPause0)
		end
		g.sparPause0 = nil
	end
	if g.sparUntil and (t >= g.sparUntil or g.target ~= nil or g.returning or g.state ~= "walk" or g.goal ~= nil) then
		clearSpar(g, t)
	end
end

-- 歩き回って止まる時: CHANCE の割合で、SEEK の中のいちばん近い止まっている神さまのとなり（とどく所）へ歩いて行く
local function trySpar(g, t: number): boolean
	if not (SPAR_G and g.res) or (g.sparRestUntil or 0) > t or rng:NextNumber() >= SPAR_G.CHANCE then
		return false
	end
	local best, bestD = nil, SPAR_G.SEEK
	for _, p in ipairs(giants) do
		if p ~= g and sparFree(p, t) then
			local d = flat(p.pos - g.pos).Magnitude
			if d < bestD then
				best, bestD = p, d
			end
		end
	end
	if not best then
		return false
	end
	local away = flat(g.pos - best.pos)
	local dir = if away.Magnitude > 1 then away.Unit else Vector3.xAxis
	local spot = standable(best.pos + dir * ((g.radius + best.radius) * SPAR_G.GAP), g.height)
	if not spot or math.abs(spot.Y - best.pos.Y) > G.LEVEL_BAND then
		return false
	end
	-- 神さまは自分の場所のまわりだけ（歩き回る時と同じ決まり）
	local d = flat(spot - g.res.home).Magnitude
	if d > g.res.leash * 0.5 and d > flat(g.pos - g.res.home).Magnitude then
		return false
	end
	local travel = flat(spot - g.pos).Magnitude / math.max(g.def.wander, 1) + 2
	g.goal, g.stuckFor, g.sparWith, g.sparGoUntil = spot, 0, best, t + travel
	best.sparBy = g
	best.sparPause0 = best.pauseUntil
	best.pauseUntil = math.max(best.pauseUntil, t + travel) -- 着くまで待ってもらう（やめたら releaseReserve でもどす）
	return true
end

-- となりに着いた: 相手がまだ止まって待っていれば、2 体とも TIME 秒止めて向き合わせる
local function startSpar(g, t: number)
	local p = g.sparWith
	if not p then
		return
	end
	releaseReserve(g)
	if not (SPAR_G and sparFree(p, t)) or g.target ~= nil or g.returning then
		return
	end
	local to = flat(p.pos - g.pos)
	if to.Magnitude < 1 or to.Magnitude > (g.radius + p.radius) * SPAR_G.GAP * 1.6 then
		return
	end
	-- ちがう段（屋根の上と地面）・かべの向こうでは組まない（Codex A1 P2）
	if math.abs(p.pos.Y - g.pos.Y) > G.LEVEL_BAND then
		return
	end
	local eye = Vector3.new(0, math.min(g.height, p.height) * 0.5, 0)
	local line = (p.pos + eye) - (g.pos + eye)
	if Workspace:Raycast(g.pos + eye, line, rayParams) then
		return
	end
	local dur = rng:NextNumber(SPAR_G.TIME[1], SPAR_G.TIME[2])
	g.face, p.face = to.Unit, -to.Unit
	for _, x in ipairs({ g, p }) do
		local other = if x == g then p else g
		x.sparPartner = other
		x.sparPause1 = x.pauseUntil
		x.pauseUntil = t + dur
		x.sparUntil = t + dur
		x.node:SetAttribute("SparWith", other.node.Name)
		x.node:SetAttribute("SparT", t)
		x.node:SetAttribute("SparUntil", t + dur)
		x.node:SetAttribute("SparA", x == g)
		publishMove(x)
	end
end

local function think(g, dt: number, anchors)
	local t = now()
	if SPAR_G then
		watchSpar(g, t) -- GODS-SHADOW-001
	end
	if g.state == "down" then
		if t >= g.stateUntil then
			removeGiant(g)
		end
		return
	end
	if g.state == "windup" then
		-- GODS-CHASE-002: 合図の間に足もとの屋根が吹っ飛ばされたら、技をやめて下の飛び下り（下）へ（空中から打たない。Codex A6 P2）
		local c = chaseOf(g)
		if c and c.ROOF and onRoof(g) and not Workspace:Raycast(g.pos + Vector3.new(0, 3, 0), Vector3.new(0, -9, 0), rayParams) then
			g.attack = nil
			g.node:SetAttribute("Atk", nil)
			setState(g, "walk")
		else
			if t >= g.stateUntil then
				strike(g)
			end
			return
		end
	end
	if g.state == "fly" then
		if t >= g.stateUntil then
			setState(g, "land", flyNum(g, "LAND")) -- GODS-FIGHT-001: 着地して起き上がる（GODS-FAST-001: FAST のときは短く）
		end
		return
	end
	if g.state == "stagger" or g.state == "recover" or g.state == "land" or g.state == "jump" then
		if t < g.stateUntil then
			return
		end
		if g.leapGap then
			-- GODS-WATER-001（Codex A3 P2）: 回がおくれても、水のジャンプから着いたあとの GAP 秒（子の技が当たる）を残す
			g.jumpReadyAt = math.max(g.jumpReadyAt or 0, t + g.leapGap)
			g.leapGap = nil
		end
		setState(g, "walk")
	end
	if g.flinchUntil and t < g.flinchUntil then
		return
	end
	-- GODS-FAST-001（Codex #458 A4・A5 P2）: 「1 回打つまでふっとばない」守りは、だれかをねらっている間だけ。ねらう子がいなくなった
	-- （見失った・帰る）ら その場で消す＝次の戦いへ引きつがない。ねらう子が別の子に替わっただけでは消さない
	-- （何人かで目当てを替えつづけて、最初の技の前にまたふっとばせないように）。飛んでいる・着地の間は上で return するので、ここへ来ない
	if g.target == nil and (g.swingLock or g.firstSwing) then
		g.swingLock, g.firstSwing = nil, nil
	end
	-- GODS-CHASE-001: 乗っていた建物が吹っ飛ばされた（足もとに何もない）: 下の立てる所へ飛び下りる。
	-- 子が遠くて止まって待つ（wake）神さまも空中に残らないように、その前に見る（Codex #414 P2）
	local chase = chaseOf(g)
	if chase and chase.ROOF and onRoof(g) and not Workspace:Raycast(g.pos + Vector3.new(0, 3, 0), Vector3.new(0, -9, 0), rayParams) then
		-- 真下に立てないとき（がれきの中・水）は、まわりもさがす（空中に残らない。Codex #414 P2）
		for _, off in ipairs(DROP_OFFSETS) do
			local spot = spotFor(g, g.pos + off, true, nil)
			if spot and spot.Y < g.pos.Y - 1 and jumpTo(g, spot, g.face, chase) then
				return
			end
		end
		if g.res then
			-- どこにも下りられない: 白いけむりで自分の場所へ（空中に残らない。Codex #414 P2）
			puff(g.pos + Vector3.new(0, g.height * 0.4, 0), g.def.size)
			g.pos, g.vel, g.goal, g.target, g.returning, g.detour = g.res.home, Vector3.zero, nil, nil, false, nil
			g.swingLock, g.firstSwing = nil, nil -- GODS-FAST-001（Codex #458 A7 P2）
			puff(g.pos + Vector3.new(0, g.height * 0.4, 0), g.def.size)
			publishMove(g, true)
			return
		end
	end
	-- 遠くにひとりぼっち: 白いけむりで子の近くへ出直す
	local near = math.huge
	for _, hrp in ipairs(anchors) do
		near = math.min(near, flat(hrp.Position - g.pos).Magnitude)
	end
	local res = g.res
	if res then
		-- 神さま: 子が遠いときは止まって待つ。自分の場所から leash より遠くへ出たら、ねらうのをやめて歩いて帰る
		local fromHome = flat(g.pos - res.home).Magnitude
		if g.wetHome and not wetNow(g) and (atHome(g) or (fromHome <= res.leash and not marooned(g))) then -- 陸にもどった・自分の場所に着いた。 leash の外では、ねらいが一瞬付いても消さない（Codex A5 P2）
			g.wetHome = nil
		end
		if g.flung and not wetNow(g) and not g.over then
			g.flung = nil -- 陸に着いた
		end
		-- GODS-WATER-002: ふっとんで水の上の台に着いた神さまも、子が遠くへ行ったら、休まずに帰る（だれも見ていない所）
		if near > res.wake and g.flung and waterOf(g) and not wetNow(g) and g.over and not onRoof(g) and not atHome(g) then
			g.wetHome = true
		end
		-- GODS-WATER-001（Codex A3 P1・A4 P2）: 水の中にいる間と、水から帰るとちゅう（wetHome。leash の中へもどるまで）は、子が遠くても休まない
		if near > res.wake and not wetNow(g) and not g.wetHome then
			g.wetFor, g.wetSeen, g.wetStuck = 0, nil, 0
			g.target, g.goal = nil, nil
			g.swingLock, g.firstSwing = nil, nil -- GODS-FAST-001: ねらう子がいなくなったら守りも消す（Codex #458 A6 P2）
			if g.vel.Magnitude > 0 then
				g.vel = Vector3.zero
				publishMove(g, true)
			end
			return
		end
		if fromHome > res.leash then
			if not g.returning then
				g.returning, g.returnFor, g.goal = true, 0, nil
			end
		elseif fromHome < res.leash * 0.5 then
			g.returning = false
		end
		if g.returning then
			g.target = nil
			g.swingLock, g.firstSwing = nil, nil -- GODS-FAST-001（Codex #458 A6 P2）
			g.returnFor += dt
			if g.returnFor >= res.leash / math.max(runSpeed(g), 1) + 8 then
				-- 歩いて帰れない（川や建物にはさまれた）: 白いけむりで自分の場所へ
				puff(g.pos + Vector3.new(0, g.height * 0.4, 0), g.def.size)
				g.pos, g.vel, g.goal, g.returning = res.home, Vector3.zero, nil, false
				puff(g.pos + Vector3.new(0, g.height * 0.4, 0), g.def.size)
				publishMove(g, true)
				return
			end
		end
	end
	g.farFor = if near > G.FAR and not res then g.farFor + dt else 0
	if g.farFor >= G.FAR_SECONDS then
		local spot = spawnSpot(g.height)
		g.farFor = 0
		if spot then
			puff(g.pos + Vector3.new(0, g.height * 0.4, 0), g.def.size)
			g.pos, g.vel, g.goal, g.target = spot, Vector3.zero, nil, nil
			g.swingLock, g.firstSwing = nil, nil -- GODS-FAST-001（Codex #458 A7 P2）
			puff(spot + Vector3.new(0, g.height * 0.4, 0), g.def.size)
			publishMove(g, true)
			return
		end
	end
	-- ねらう子
	local target = g.target
	if target and (not fightable(target) or guarded(g, target) or flat((rootOf(target) :: BasePart).Position - g.pos).Magnitude > G.LOSE) then
		target, g.target = nil, nil
	end
	if not target and not g.returning then
		target = pickTarget(g)
		if target then
			g.target, g.helloUntil, g.stuckFor = target, math.max(g.helloUntil, t + (if fastOf(g) then fastOf(g).HELLO else G.HELLO)), 0 -- GODS-FAST-001（Codex #458 A2 P3）: ねらい直しも早く。出たばかりの待ち（NEXT-FOE-001 の 3 秒）をちぢめない
			g.descend = nil -- GODS-CHASE-003: ねらいが付いたら、下りる道（古い場所の組）は捨てる（Codex A1 P2）
			g.leapRec = nil -- GODS-WATER-001（Codex A3 P1）: 前にねらった時の秒を引きつがない
			g.wetFor, g.wetSeen, g.wetStuck = 0, nil, 0 -- GODS-WATER-002（Codex A1 P2）: 前に帰る時に進めなかった秒も残さない
			g.offLevelFor, g.waitFor = 0, 0 -- 前の子の「段がちがう秒」「順番待ちの秒」を次の子に持ちこさない（Codex A2 P2）
		end
	end
	-- GODS-CHASE-004（Codex A1 P2）: 待ちの秒は「今ねらっている子」の分だけ。think の外（打ち返し・仲間に打たれた時など）で
	-- ねらう子が入れかわっても、前の子の秒を次の子に持ちこさない
	if g.waitTarget ~= target then
		g.waitTarget, g.waitFor = target, 0
	end
	if not target then
		g.leapRec = nil -- GODS-WATER-001
		g.swingLock, g.firstSwing = nil, nil -- GODS-FAST-001（Codex #458 A6 P2）: 選び直してもだれもいない＝戦いは終わり。守りを次へ引きつがない
	end
	if target then
		g.wetFor, g.wetSeen = 0, nil
		local hrp = rootOf(target) :: BasePart
		local to = flat(hrp.Position - g.pos)
		local dist = to.Magnitude
		local dir = if dist > 0.01 then to / dist else g.face
		local reach = G.BODY.REACH * g.def.size
		local strike = reach + g.def.punch[3] * 0.5 -- 技を出し始めるきょり（打ち合いの印 GiantFightUntil も同じきょり・Codex A6・A7 P2）
		local level = sameLevel(g, hrp, target)
		-- GODS-CHASE-001: 神さまは速くなっても子を通りこさない（1 回に進むのは、打てる近さまで）。大はにわは前と同じ
		local stride = if chase then math.min(runSpeed(g) * dt, math.max(dist - reach, 1)) else g.def.speed * dt
		local feetY = hrp.Position.Y - 3 * math.max((target.Character :: Model):GetScale(), 1)
		if level and dist <= reach + g.def.punch[3] + G.HOLD_NEAR then
			-- 13 倍の時間を止めるのは、本当に打ち合える近さ・同じ段のときだけ（屋根の上でずっと止まらないように。Codex P1）
			holdUntil[target] = math.max(holdUntil[target] or 0, t + G.HOLD_SECONDS)
		end
		if level and not g.res and not g.intro and dist <= strike then -- Codex A5 P1: 大はにわが技を出し始めるきょりと同じ
			markFight(target, t + G.HOLD_SECONDS) -- Codex A4 P1: 追われているだけの間は書かない。技がとどく近さのウェーブの敵だけ
		end
		-- GODS-CHASE-003: 子の近くにいるのに、段がちがうまま LEVEL_GIVE 秒たったら、その子をいったんあきらめる
		-- （屋根・高架の上なら、下の「ねらいがない時は走って下りる」で地面へ下りてから、もう一度ねらう）。
		-- 前は、歩けた回・回り道の回のたびに近づけない秒が 0 にもどり、高架の上を行き来して 38.7 秒下りない神さまがいた（PC の確認）
		if chase and chase.ROOF then
			g.offLevelFor = if level or dist > chase.LEVEL_NEAR then 0 else (g.offLevelFor or 0) + dt
			if g.offLevelFor >= chase.LEVEL_GIVE then
				g.gaveUp[target] = t + G.GIVE_UP
				g.target, g.goal, g.stuckFor, g.offLevelFor, g.detour = nil, nil, 0, 0, nil
				g.vel = Vector3.zero
				publishMove(g)
				return
			end
		end
		local resting = chase ~= nil and t < (kidRest[target] or 0)
		-- GODS-CHASE-002（PC の確認 6 回目）: 待ちで止めるのは、子と同じ段の神さまだけ。高架の上の神さまは、真下の子が打たれつづけて
		-- 待ちがくり返されると、下りるきっかけがなく 22 秒より長く上に残った（止まった 24 回とも、子が真下で打たれている間）。
		-- 段がちがう神さまは、待ちの間もジャンプ・回り道で子の段へ来る（打つのは待ちが終わってから＝下の ready）
		-- GODS-WATER-001: 水を飛んでも近づけないままなら、いったんあきらめる
		if waterOf(g) and leapClock(g, target, t, dt, dist, resting or (level and dist <= strike), chase) then
			g.vel = Vector3.zero
			publishMove(g)
			return
		end
		if resting and level then
			-- GODS-CHASE-001: 当てたあとの待ち（子のほうを向いて立つ。近くても打たない・ジャンプもしない。Codex #414 P2）
			-- GODS-CHASE-002: 遠い神さま（REST_NEAR × 技のきょりより遠い）は、待ちの間も地面を歩いて近づく（ジャンプ・屋根へは上がらない）。
			-- 前は待ちのたびに「近づけない秒」が 0 にもどり、打たれつづける子のまわりで遠くの神さまが 70 秒ほど立ったままだった（PC の確認 5 回目）。
			-- 近づけない秒は 0 にもどさない（待ちの間は数えないだけ）
			g.face = dir
			-- 屋根の上の神さまも、同じ屋根の上を歩いて近づく（"level"＝今の段だけ・ジャンプしない。Codex A2 P2）
			if dist > strike * chase.REST_NEAR and step(g, dir, math.min(stride, dist - strike * chase.REST_NEAR), dt, if onRoof(g) then "level" else false, if onRoof(g) then g.pos.Y else nil, nil, if onRoof(g) then nil else dist - strike * chase.REST_NEAR) then
				-- 子に近づいた時だけ、近づけない秒を 0 にもどす（横へ曲がって動いただけでは消さない。Codex A3 P2）
				-- 横へ行き来しても消えないように、この待ちの間にいちばん近づいたきょりより近くなった時だけ（Codex A4 P2）
				local now2 = flat(hrp.Position - g.pos).Magnitude
				if g.restBestFor ~= target or (g.restBestUntil or 0) < t then
					g.restBestFor, g.restBest = target, dist
				end
				g.restBestUntil = kidRest[target]
				if now2 < g.restBest - 1 then
					g.restBest = now2
					g.stuckFor = 0
				end
			else
				g.vel = Vector3.zero
			end
			-- GODS-CHASE-004: 遠くにいて近づけないまま待ちがくり返される時（子が打たれつづける間）は、WAIT_GIVE 秒でいったんあきらめる
			-- （main cc7e392 の確認: 地面の遠い神さまが、ねらいありのまま 13.3 秒止まった）。一歩が動けても動けなくても、
			-- この回の始めのきょりを前の回までの記録とくらべる（Codex A5・A6 P2）。
			-- 写しの Studio の確認（c121396）: 輪の中（技のきょりの外〜近づく線）で順番を待つ神さまは、待ちのたびに 0 にもどって
			-- 外れなかった（1 回も打たずに最長 37.5 秒）。0 にもどすのは、技がとどく所にいる時だけにした（打てずに待つ間は、輪の中でも数える）
			-- 線の中かどうか・進めたかは、一歩のあとのきょりで見る（道が空いた回に線へ着いた・歩き直した回にあきらめない。Codex A7・A8 P2）。
			-- にげる子は、前の回の一歩のあとのきょり（記録）とくらべるので、同じだけにげつづける間は数える
			local after = flat(hrp.Position - g.pos).Magnitude
			if after <= strike then
				g.waitFor = 0
			else
				waitTick(g, target, t, dt, after, chase, "rest")
			end
			publishMove(g)
			return
		end
		if g.detour then
			-- 回り道の途中（findDetour）。DETOUR_SECONDS で着かなければやめる
			local det = g.detour
			local way = flat(det.to - g.pos)
			if t > det.untilT or level then
				if not level then
					markBad(g, det.to, t + chase.DETOUR_BAD) -- GODS-CHASE-002: 着けなかったふちは、しばらくえらばない（Codex A1 P2）
				end
				g.detour = nil
			elseif way.Magnitude < 12 then
				-- 着いた: 今の段のまま（高さが変わっていない）なら、決めておいた所へ飛ぶ。飛べるまで（JUMP_GAP）は待つ
				if math.abs(g.pos.Y - det.to.Y) > chase.JUMP_MIN then
					g.detour = nil
				elseif t < (g.jumpReadyAt or 0) then
					g.vel = Vector3.zero
					publishMove(g)
					return
				else
					g.detour = nil
					if jumpTo(g, det.jump, flat(det.jump - g.pos), chase) then
						return
					end
					markBad(g, det.to, t + chase.DETOUR_BAD) -- GODS-CHASE-002: ふちから飛べなかった時も、そのふちはしばらくえらばない（Codex A2 P2）
				end
			elseif step(g, way.Unit, math.min(runSpeed(g) * dt, way.Magnitude), dt, det.roof, det.wantY, true) then
				g.stuckFor, g.waitFor = 0, 0 -- GODS-CHASE-004（Codex A1 P2）: 回り道を進めたら、待ちの秒も 0 にもどす
				publishMove(g)
				return
			else
				markBad(g, det.to, t + chase.DETOUR_BAD)
				g.detour = nil
			end
		end
		local ready = t >= g.helloUntil and t >= g.nextAttackAt and t >= (breatherUntil[target] or 0) and not resting
		if dist <= strike and not level then
			-- GODS-CHASE-001: 神さまは、子のいる段（屋根の上・下の地面）へジャンプする。子の少し手前 → 子の足もとの順にさがす
			if chase and chase.ROOF and t >= (g.jumpReadyAt or 0) then
				for _, back in ipairs({ math.min(dist, reach * 0.6), 0 }) do
					local spot = spotFor(g, g.pos + dir * (dist - back), true, feetY)
					if spot and math.abs(spot.Y - feetY) <= G.LEVEL_BAND and math.abs(spot.Y - g.pos.Y) > chase.JUMP_MIN then
						if jumpTo(g, spot, dir, chase) then
							g.stuckFor = 0
							return
						end
					end
				end
			end
			if chase and chase.ROOF and t >= (g.detourTryAt or 0) and detourBudget > 0 then
				detourBudget -= 1 -- GODS-CHASE-002: 1 回（tick）にさがすのは DETOUR_PER_TICK 体まで（何体も同じ回に重ならない。Codex A6 P2）
				g.detourTryAt = t + chase.DETOUR_GAP
				local det = findDetour(g, hrp.Position, feetY, chase)
				if det then
					det.untilT = t + chase.DETOUR_SECONDS + flat(det.to - g.pos).Magnitude / math.max(runSpeed(g), 1) -- GODS-CHASE-002: 遠いふちへ歩く分をたす
					g.detour = det
				end
			end
			-- 真上（高架・屋根）の子には届かない: 動けないのと同じに数えて、あきらめる
			g.face, g.vel = dir, Vector3.zero
			g.stuckFor += dt
			if g.stuckFor >= G.STUCK_SECONDS then
				g.gaveUp[target] = t + G.GIVE_UP
				g.target, g.goal, g.stuckFor = nil, nil, 0
				g.swingLock, g.firstSwing = nil, nil -- GODS-FAST-001（Codex #458 A7 P2）: ねらう子を外したら守りも消す
			end
		elseif dist <= strike then
			g.face, g.vel = dir, Vector3.zero
			g.stuckFor, g.waitFor = 0, 0 -- GODS-CHASE-004（Codex A3 P2）: 技がとどく所にいる間は、待ちの秒を数えない（体をはなす動きの前に 0 にもどす）
			-- ほかの大はにわと重なっていたら、横へずれて子をかこむ
			local push = apart(g)
			if push.Magnitude > 0.05 then
				local spot = spotFor(g, g.pos + push.Unit * math.min(g.def.speed * dt, 40), true, g.pos.Y)
				if spot and math.abs(spot.Y - g.pos.Y) <= G.LEVEL_BAND and (not chase or walkClear(g.pos, spot, g.height, chase)) then -- GODS-CHASE-002: 横ずれも通りぬけない（Codex A6 P1）
					g.vel = (spot - g.pos) / math.max(dt, 1e-3)
					g.pos = spot
				end
			end
			if ready then
				if dist <= g.def.stomp[3] * 0.6 and rng:NextNumber() < 0.5 then
					startAttack(g, "stomp", g.pos)
				else
					startAttack(g, "punch", g.pos + dir * math.min(dist, reach))
				end
				return
			end
		elseif step(g, dir, stride, dt, true, feetY, nil, dist - reach * 0.6) then
			if not g.leaping then -- GODS-WATER-001: 水を飛ぶ・待つ間は leapClock が数える
				g.stuckFor, g.waitFor = 0, 0
			end
		elseif dist <= reach * 3 and crowded(g, g.pos + dir * stride) then
			-- 子のまわりがほかの大はにわでいっぱい: あきらめずに、順番を待つ
			g.vel = Vector3.zero
			-- GODS-CHASE-004: 神さまは、順番待ちが WAIT_GIVE 秒続いたら、いったんあきらめて歩き回る（GIVE_UP 秒後にまたねらう）。
			-- main cc7e392 の確認: 高架の上の子を、遠くの地面でねらったまま 21.5 秒止まった（大はにわは前と同じく待つ）
			if chase then
				waitTick(g, target, t, dt, dist, chase, "crowd")
			end
		else
			g.stuckFor += dt
			if g.stuckFor >= G.STUCK_SECONDS then
				g.gaveUp[target] = t + G.GIVE_UP
				g.target, g.goal, g.stuckFor = nil, nil, 0
				g.swingLock, g.firstSwing = nil, nil -- GODS-FAST-001（Codex #458 A7 P2）: ねらう子を外したら守りも消す
			elseif chase then
				-- GODS-CHASE-004（写しの Studio の確認 c121396）: 待ちの外で進めない間も、同じ時計で数える。前は待ちの間しか進まず、
				-- 止まり始めてから外れるまで 10.8 秒かかった（8 秒たまるのに、待ちと待ちの間の分だけ長い）
				waitTick(g, target, t, dt, dist, chase, "stuck")
			end
		end
		publishMove(g)
		return
	end
	-- GODS-CHASE-003: ねらう子がいない（あきらめた・待っている）のに屋根・高架の上にいる神さまは、まず下りる。
	-- 前は歩き回る速さ（wander）で「下りるだけ」の道をゆっくりさがし、あきらめ（STUCK 5 秒）＋待ち（GIVE_UP 8 秒）の間、
	-- 高架の上に 13 秒より長く残った（main 296ee78 の確認で 14.7 秒・22 秒下りない神さま）。
	-- findDetour で「今の段のふち → 地面」の組をさがし、走る速さで行って飛び下りる
	if chase and chase.ROOF and onRoof(g) then
		local d = g.descend
		if d and t > d.untilT then
			markBad(g, d.to, t + chase.DETOUR_BAD)
			g.descend, d = nil, nil
		end
		if not d and t >= (g.detourTryAt or 0) and detourBudget > 0 then
			detourBudget -= 1
			g.detourTryAt = t + chase.DETOUR_GAP
			local det = findDetour(g, g.pos, FukuokaTown.LAND_TOP, chase)
			if det then
				det.untilT = t + chase.DETOUR_SECONDS + flat(det.to - g.pos).Magnitude / math.max(runSpeed(g), 1)
				g.descend, d = det, det
			end
		end
		if d then
			local way = flat(d.to - g.pos)
			if way.Magnitude < 12 then
				if t >= (g.jumpReadyAt or 0) then
					g.descend = nil
					if jumpTo(g, d.jump, flat(d.jump - g.pos), chase) then
						return
					end
					markBad(g, d.to, t + chase.DETOUR_BAD)
				end
				g.vel = Vector3.zero
				publishMove(g)
				return
			elseif step(g, way.Unit, math.min(runSpeed(g) * dt, way.Magnitude), dt, "level", g.pos.Y, true) then
				publishMove(g)
				return
			else
				markBad(g, d.to, t + chase.DETOUR_BAD)
				g.descend = nil
			end
		end
	else
		g.descend = nil
	end
	-- GODS-WATER-001: ねらう子がいないのに水の中にいる神さまは、自分の場所へ帰る（前は、近くに陸がない沖で行き先が決まらず、立ったままだった。
	-- 写しの Studio の確認）。HOME_WAIT 秒たっても陸に上がれなければ、白いけむりで自分の場所へ
	local water = waterOf(g)
	local wetIdle = water ~= nil and res ~= nil and (wetNow(g) or marooned(g))
	if water and res and wetIdle then
		g.wetFor = (g.wetFor or 0) + (if g.wetSeen then math.min(t - g.wetSeen, 2) else 0)
		g.wetSeen = t
		if g.wetFor >= water.HOME_WAIT or (g.wetStuck or 0) >= water.HOME_STUCK then
			puff(g.pos + Vector3.new(0, g.height * 0.4, 0), g.def.size)
			g.pos, g.vel, g.goal, g.returning, g.wetFor, g.wetSeen, g.wetStuck, g.wetHome = res.home, Vector3.zero, nil, false, 0, nil, 0, nil
			puff(g.pos + Vector3.new(0, g.height * 0.4, 0), g.def.size)
			publishMove(g, true)
			return
		end
		g.goal = res.home
		g.wetHome = true
	else
		g.wetFor, g.wetSeen, g.wetStuck = 0, nil, 0
	end
	-- 歩き回る
	if g.goal == nil and g.returning and res then
		g.goal, g.stuckFor = res.home, 0
	elseif g.goal == nil then
		g.vel = Vector3.zero
		if t >= g.pauseUntil then
			clearSpar(g, t) -- GODS-SHADOW-001: スパーの時間がすんだ
		end
		if t >= g.pauseUntil and not trySpar(g, t) then
			for _ = 1, 6 do
				local a = rng:NextNumber(0, 2 * math.pi)
				local r = rng:NextNumber(G.WANDER_STEP[1], G.WANDER_STEP[2])
				local spot = standable(g.pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), g.height)
				if spot and res then
					-- 神さまは自分の場所のまわりだけ（遠ざかる向きは、leash の半分まで）
					local d = flat(spot - res.home).Magnitude
					if d > res.leash * 0.5 and d > flat(g.pos - res.home).Magnitude then
						spot = nil
					end
				end
				if spot then
					g.goal, g.stuckFor = spot, 0
					break
				end
			end
			if g.goal == nil then
				if water and g.flung and g.over and not onRoof(g) and not atHome(g) then
					g.wetHome = true -- GODS-WATER-002: 水の上の台で行き先が見つからない（ふっとんで着いた時など）→ 次の回から帰る
				end
				g.pauseUntil = t + 1
			end
		end
	else
		local to = flat(g.goal - g.pos)
		local dist = to.Magnitude
		if dist < 12 then
			g.goal, g.vel = nil, Vector3.zero
			g.pauseUntil = t + rng:NextNumber(G.WANDER_PAUSE[1], G.WANDER_PAUSE[2])
			startSpar(g, t) -- GODS-SHADOW-001: スパーの相手のとなりに着いた
		elseif step(g, to / dist, math.min(dist, (if g.returning or wetIdle then runSpeed(g) else g.def.wander) * dt), dt, if onRoof(g) then "down" else false, nil, nil, if g.returning or wetIdle then dist else nil) then -- 帰る間・歩き回る間は、屋根から下りるだけ（PC の確認: 帰る途中に高さ 332 のビルへ上がった）
			g.stuckFor, g.wetStuck = 0, 0
		else
			g.stuckFor += dt
			if wetIdle then
				g.wetStuck = (g.wetStuck or 0) + dt -- GODS-WATER-002: 帰る道がない: HOME_STUCK 秒で白いけむり
			end
			if g.stuckFor >= 1.5 then
				if water and g.flung and g.over and not onRoof(g) and not atHome(g) then
					g.wetHome = true
				end
				g.goal, g.stuckFor = nil, 0
				g.pauseUntil = t + 0.5
			end
		end
	end
	publishMove(g)
end

-- 近くに大はにわがいるのに戦えない子（モンコンなし・1 倍）に、戦い方を 1 行（HINT_GAP 秒に 1 回まで）
local function hints(list)
	local t = now()
	if t - waveNoticeAt < 4 then
		return -- Studio で、ウェーブの知らせのすぐあとに案内が出て、知らせが読めなかった
	end
	for _, player in ipairs(list) do
		-- ONBOARD-FIRST10-001: はじめての体験の間は出さない（「ドカーン！ 1/5 次の光る輪へ！」を上書きした）
		if player:GetAttribute("GiantTry") ~= true and not fightable(player) and not SmashCombatService.inTownPair(player) and not StreetFightService.isProtected(player) and t - (hintAt[player] or -math.huge) >= G.HINT_GAP then
			local hrp = rootOf(player)
			for _, g in ipairs(giants) do
				if hrp and g.state ~= "down" and flat(hrp.Position - g.pos).Magnitude <= G.HINT_DIST then
					hintAt[player] = t
					notice(player, if g.res then g.res.text.hint else G.TEXT.hint)
					break
				end
			end
		end
	end
end

local function tick(dt: number, slow: boolean)
	detourBudget = Config.TOWN_GODS.GIANT.CHASE.DETOUR_PER_TICK or 2
	-- GODS-WATER-001: 1 回にさがす数は PER_TICK まで。前の回までに待った神さまへ、長く待った順に先に分ける
	-- （think の順番が決まっているので、分けないと、いつも同じ神さまだけがさがせる。Codex A2 P1）
	leapBudget = if Config.TOWN_GODS.GIANT.CHASE.WATER then Config.TOWN_GODS.GIANT.CHASE.WATER.PER_TICK else 0
	local asking = {}
	for _, g in ipairs(giants) do
		g.leapGrant = nil
		if g.leapAskAt then
			table.insert(asking, g)
		end
	end
	table.sort(asking, function(a, b)
		return a.leapAskAt < b.leapAskAt
	end)
	for i = 1, math.min(#asking, leapBudget) do
		asking[i].leapGrant, asking[i].leapAskAt = true, nil
		leapBudget -= 1
	end
	local list = townPlayers()
	local t = now()
	if #list == 0 then
		emptyFor += dt
		if emptyFor >= G.EMPTY_RESET and phase ~= "idle" then
			introHoldUntil = nil
			rushHoldFrom = nil
			clearAll()
			wave, phase = 0, "idle"
			publishWave()
		end
	else
		emptyFor = 0
		-- ONBOARD-FIRST10-001: はじめての体験（属性 GiantTry）の子が街にいる間は、はじめのウェーブを始めない。
		-- 体験が終わってから FIRST_DELAY 秒あとに始める（Studio の確かめで、1 こ目のすぐあとにウェーブ 1 が始まった）。もう始まっているウェーブは止めない
		-- ONBOARD-WAIT-001: 1 こ目を長く待っている子（GiantTryLong）は数えない（みんなのウェーブを前より長く待たせない）
		if phase == "wait" and tryHold > 0 then
			nextAt = math.max(nextAt, t + G.FIRST_DELAY)
		end
		-- NEXT-FOE-001: はじめての 1 体（g.intro）。相手の子（g.first）が打ってよい子でいる間だけ、はじめのウェーブを待たせる。
		-- 待たせる期限は 1 つ（introHoldUntil・はじめに出た時から LIFE 秒。次の子の分でのびない・ウェーブが始まったら消す）。
		-- LIFE 秒をすぎて、さいごに当てられてから INTRO_KEEP 秒たっていたら、白いけむりで消える（ウェーブの土はにわにはならない）
		for i = #giants, 1, -1 do
			local g = giants[i]
			if g.intro and g.state ~= "down" then
				if g.first and (g.first.Parent ~= Players or not fightable(g.first)) then
					g.first = nil
				end
				if g.first and not g.runOwner and phase == "wait" and wave == 0 and introHoldUntil and t < introHoldUntil then
					nextAt = math.max(nextAt, math.min(t + G.FIRST_FOE.WAVE_AFTER, introHoldUntil))
				end
				if t >= g.introUntil and (g.runOwner ~= nil or t - (g.hitAt or -math.huge) >= G.FIRST_FOE.KEEP) then
					puff(g.pos + Vector3.new(0, g.height * 0.4, 0), g.def.size)
					removeGiant(g)
				end
			end
		end
		-- RUSH-CLEAR-001: はじめてのラッシュの最中の子がいる間は、はじめのウェーブ（wave == 0 の待ち）だけを AFTER 秒先へ送る。
		-- 待たせ始めた時（rushHoldFrom）から MAX 秒まで。起点は 1 つで、あとから来た子のラッシュでは のばし直さない
		local C = G.RUSH_CLEAR
		if type(C) == "table" and C.ENABLED == true and phase == "wait" and wave == 0 and firstRushProbe ~= nil then
			local okProbe, running = pcall(firstRushProbe)
			if okProbe and running == true then
				-- Codex A1 P1: 起点は、ラッシュの分ではじめて nextAt を後ろへ送る時に決める（ほかの待ち＝体験・はじめての 1 体が
				-- 先に待たせている間は、60 秒を数え始めない）。決めたあとは同じ起点を使う
				local want = t + C.AFTER
				if rushHoldFrom == nil and want > nextAt then
					rushHoldFrom = t
				end
				if rushHoldFrom ~= nil then
					local limit = rushHoldFrom + C.MAX
					if t < limit then
						nextAt = math.max(nextAt, math.min(want, limit))
					end
				end
			end
		end
		if phase == "idle" then
			phase, nextAt = "wait", t + G.FIRST_DELAY
		elseif phase == "wait" and t >= nextAt and door() ~= nil then
			startWave(wave + 1)
		end
	end
	if phase == "fight" then
		if slow and #pending > 0 and waveCount() < G.MAX_ALIVE and spawnGiant(pending[#pending], nil) then
			table.remove(pending)
			publishWave()
		end
		if #pending == 0 and waveCount() == 0 then
			waveCleared()
		end
	end
	local anchors = {}
	for _, p in ipairs(list) do
		local hrp = rootOf(p)
		if hrp then
			table.insert(anchors, hrp)
		end
	end
	for i = #giants, 1, -1 do
		think(giants[i], dt, anchors)
	end
	if slow then
		hints(list)
	end
end

-- テスト用（Studio のコマンドバー・MCP）: 状態を見る・その場に出す・ウェーブを進める
function TownGiantService.debugState()
	local list = {}
	for _, g in ipairs(giants) do
		table.insert(list, string.format("#%d %s hp=%d/%d state=%s pos=(%.0f, %.0f, %.0f) target=%s", g.id, g.kind, g.hp, g.maxHp, g.state, g.pos.X, g.pos.Y, g.pos.Z, tostring(g.target)))
	end
	return { wave = wave, phase = phase, pending = #pending, giants = list }
end

-- NEXT-FOE-001: はじめての体験が終わった子の目の前に、弱い土はにわ（KINDS.first）を 1 体だけ出す（OnboardService がよぶ）。出したら true。
-- 出さないとき: 止めてある・その子が打ってよい子でない（街のモンコン・13 倍・守りの間でない…＝fightable）・もう近くに大はにわや神さまがいる・
-- 数が上限・立てる所がない。場所はサーバーが決める（子の向いている方の前から順に）。クライアントからは何も受け取らない
-- NEXT-FOE-002（Codex #397 P1）: 体験が終わってから はじめての 1 体が出るまで（ほめる文の間）も、神さまはこの子に手を出さない。
-- OnboardService が、体験の守り（属性 GiantTry）を外す前によぶ。seconds は短い秒（FIRST_FOE.BRIDGE）。1 体が出たら firstFoe が LIFE 秒に書きかえる。
-- 出なかったときは、この秒がすぎれば前と同じ
function TownGiantService.introBridge(player, seconds: number)
	local F = G and G.FIRST_FOE
	if not folder or type(F) ~= "table" or F.ENABLED ~= true or type(seconds) ~= "number" or player.Parent ~= Players then
		return
	end
	local t = now()
	if t >= (introGuard[player] or 0) then
		introSince[player] = t
	end
	introGuard[player] = math.max(introGuard[player] or 0, t + math.clamp(seconds, 0, 10))
end

-- つなぎの守りを消す（体験のあとの 1 体を出さないと決まったとき: 出直した・ほめる文の間に自分で外した。Codex P2）。
-- もう 1 体が出ている子（g.first）の守りは消さない
function TownGiantService.introClear(player)
	for _, g in ipairs(giants) do
		if g.first == player and g.state ~= "down" then
			return
		end
	end
	introGuard[player], introSince[player] = nil, nil
end

-- その子の前から順に、大はにわが立てる所をさがす（はじめての 1 体と、RUN-10MIN-001 のボスで同じ決まり）
local function frontSpot(player, hrp: BasePart, def): Vector3?
	local F = G.FIRST_FOE
	local here = hrp.Position
	local height = G.BODY.HEIGHT * def.size
	local look = flat(hrp.CFrame.LookVector)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	local others = {}
	for _, p in ipairs(townPlayers()) do
		local o = if p ~= player then rootOf(p) else nil
		if o then
			table.insert(others, o.Position)
		end
	end
	refreshIgnore()
	local spot = nil
	local radius = G.BODY.RADIUS * def.size
	-- 向きを先に（前の 150 がだめなら前の 220。うしろは さいご。Codex P2）
	for _, deg in ipairs(F.ANGLES) do
		local dir = CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(look)
		for _, dist in ipairs(F.DIST) do
			local at = standable(here + dir * dist, height)
			-- 体の半径の 4 方も立てる所か（中心だけだと、かべに体がめりこむ所でも通る。Codex P2）
			if at then
				for _, side in ipairs({ Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }) do
					if not standable(at + side * radius, height) then
						at = nil
						break
					end
				end
			end
			if at and not nearDoor(at) then
				local clear = true
				for _, o in ipairs(giants) do -- 神さま・大はにわの体と重ならない
					if o.state ~= "down" and flat(o.pos - at).Magnitude < (o.radius + radius) * G.SPACING then
						clear = false
						break
					end
				end
				for _, o in ipairs(others) do
					if flat(o - at).Magnitude < F.CLEAR then
						clear = false
						break
					end
				end
				if clear then
					spot = at
					break
				end
			end
		end
		if spot then
			break
		end
	end
	return spot
end

function TownGiantService.firstFoe(player): boolean
	local F = G and G.FIRST_FOE
	if not folder or type(F) ~= "table" or F.ENABLED ~= true or G.KINDS.first == nil then
		return false
	end
	if not fightable(player) or waveCount() >= G.MAX_ALIVE then
		return false
	end
	local intros = 0
	for _, g in ipairs(giants) do
		if g.intro and not g.runOwner and g.state ~= "down" then
			intros += 1
		end
	end
	if intros >= F.MAX then
		return false -- はじめての 1 体は、街ぜんたいで同時に MAX 体まで（体験の子が続いても、大はにわの数がふえすぎない）
	end
	local hrp = rootOf(player)
	if not hrp then
		return false
	end
	local here = hrp.Position
	-- もう近くに大はにわがいる・この子のはじめての 1 体がまだいるときは出さない。
	-- 神さまは数えない（Studio 2026-12-19: 体験の間に神さまが歩いて来て、7 回のうち 5 回がここで止まった）
	for _, g in ipairs(giants) do
		if g.state ~= "down" and not g.res and (g.first == player or flat(g.pos - here).Magnitude < F.SKIP_NEAR) then
			return false
		end
	end
	local spot = frontSpot(player, hrp, G.KINDS.first)
	if not spot then
		return false
	end
	local g = spawnGiant("first", spot)
	if not g then
		return false
	end
	local t = now()
	g.intro, g.introUntil = true, t + F.LIFE
	g.first = player
	g.target, g.helloUntil = player, t + F.HELLO
	g.waitTarget, g.waitFor = nil, 0 -- GODS-CHASE-004（Codex A2 P2）: think の外でねらいを付けた時も、待ちの秒は 0 から
	g.leapRec = nil -- GODS-WATER-001（Codex A4 P1）: 水で近づけない秒も 0 から
	if phase ~= "fight" and introHoldUntil == nil then
		introHoldUntil = t + F.LIFE
	end
	-- LIFE 秒のあいだ、神さまはこの子をねらわない・当てない（はじめての 1 体と 1 対 1 にする。あとから出直した神さまも同じ＝子ごとに持つ。
	-- Studio 2026-12-19: 体験のすぐあとに神さまに打たれて HP がへっていた）。この子のほうから当てた神さまは、前と同じで相手をする。
	-- 今この子をねらっている神さまは、次の考える番（think）でねらいを外す。出している合図は、当たる時にこの子を外す
	-- 体験の間の当たりは数えない（ごほうび用の hitters は消さない）。つなぎの守り（introBridge）が続いているときは、
	-- 始まりの時刻を書きかえない（ほめる文の間に子が当てた神さまは、土はにわが出たあとも相手をする。Codex P2）
	if t >= (introGuard[player] or 0) then
		introSince[player] = t
	end
	introGuard[player] = t + F.LIFE
	local to = flat(here - spot)
	if to.Magnitude > 0.01 then
		g.face = to.Unit
		g.node:SetAttribute("Face", g.face)
		publishMove(g, true)
	end
	-- NEXT-GOAL-001: 体験のあとの目当てを「次の光るビル」1 つにする間は、この知らせを出さない（土はにわは来る・記録の印もそのまま）
	-- Codex A1 P2: スイッチだけでなく、本人の属性 FirstGoal（サーバーが付ける）が立っている間だけ止める
	if player:GetAttribute("FirstGoal") ~= true then
		notice(player, F.TEXT.come)
	end
	PlayTrackService.mark(player, "foeCome")
	publishWave()
	return true
end

-- RUN-10MIN-001: ラッシュのボスを、その子の前に 1 体だけ出す（RushService がよぶ）。出したら、ボスの番号と画面の部品の名前。出せなければ nil。
-- ウェーブの数・わくに入らない。seconds 秒で白いけむりで消える。その間、神さまはこの子に手を出さない（ボスと 1 対 1）
function TownGiantService.runBoss(player, seconds: number): (number?, string?)
	local def = G and G.KINDS.runboss
	if not folder or def == nil or type(G.FIRST_FOE) ~= "table" or not fightable(player) then
		return nil, nil
	end
	local bosses = 0
	for _, o in ipairs(giants) do
		if o.runOwner and o.state ~= "down" then
			if o.runOwner == player then
				return nil, nil
			end
			bosses += 1
		end
	end
	local hrp = rootOf(player)
	if not hrp or bosses >= 2 then
		return nil, nil -- 街ぜんたいで同時に 2 体まで（重さ）
	end
	local spot = frontSpot(player, hrp, def)
	local g = if spot then spawnGiant("runboss", spot) else nil
	if not g then
		return nil, nil
	end
	local t = now()
	g.intro, g.introUntil = true, t + seconds
	g.first, g.runOwner = player, player
	g.target, g.helloUntil = player, t + G.FIRST_FOE.HELLO
	g.waitTarget, g.waitFor = nil, 0
	g.leapRec = nil -- GODS-WATER-001（Codex A4 P1）: 水で近づけない秒も 0 から
	bossGuard[player] = { from = t, till = t + seconds }
	local to = flat(hrp.Position - g.pos)
	if to.Magnitude > 0.01 then
		g.face = to.Unit
		g.node:SetAttribute("Face", g.face)
		publishMove(g, true)
	end
	publishWave()
	return g.id, g.node.Name
end

-- 回が終わった・とちゅうで切れた: まだ立っているボスを消し、神さまの守りも終わりにする
function TownGiantService.endRunBoss(player)
	bossGuard[player] = nil
	for i = #giants, 1, -1 do
		local g = giants[i]
		if g.runOwner == player then
			g.runOwner = nil
			if g.state ~= "down" then
				puff(g.pos + Vector3.new(0, g.height * 0.4, 0), g.def.size)
				removeGiant(g)
			end
		end
	end
end

function TownGiantService._spawn(kindId: string, at: Vector3?): boolean
	return spawnGiant(kindId, at) ~= nil
end

-- TOWN-GODS-GIANT-001: 住んでいる大きな体（街の神さま）を出す。動いていないとき（ENABLED = false・実寸の街でない）は false。
-- res = { key, look, def = { name, size, hp, speed, wander, punch, stomp, cooldown }, home, leash, wake,
--         text = { hint, stagger }, onDown = fn(res, player, tell), onGone = fn(res) }
function TownGiantService.addResident(res): boolean
	if not folder or type(res) ~= "table" or type(res.def) ~= "table" or typeof(res.home) ~= "Vector3" then
		return false
	end
	return spawnGiant("god", res.home, res) ~= nil
end

function TownGiantService.active(): boolean
	return folder ~= nil
end

-- ---- GODS-CROWD-001: 仲間の小さい神さま（TownMinisService）が、大きな体と戦う ---------------------------------------
-- その子の近く（range の中）で、仲間が向かう相手の名前（Workspace.TownGiants の子の名前）・場所・距離。
-- その子をねらっている相手を先に。今の相手（keep）は keepRange の中なら、そのまま。飛んでいる・たおれた相手はえらばない。
-- Codex A1 P1: はじめての 1 体（g.intro）は、その子の体験の 1 対 1 なので、だれの仲間もねらわない。
-- Codex A1 P2・A2 P1: 相手が打ち返せる所だけ。段は相手の技と同じ決まり（sameLevel・屋根の上は JUMP_MIN）、
-- 子の胸から相手の体のまん中までに かべ（当たりのある物）がない。えらぶ時も、続けて戦う時も、HP をへらす時も見る
local crowdRay = RaycastParams.new()
crowdRay.FilterType = Enum.RaycastFilterType.Exclude
crowdRay.RespectCanCollide = true
local function crowdTarget(g): boolean
	return not g.intro and g.state ~= "down" and g.state ~= "fly" and g.state ~= "jump"
end
local function crowdReach(g, hrp: BasePart, player): boolean
	if not sameLevel(g, hrp, player) then
		return false
	end
	crowdRay.FilterDescendantsInstances = rayParams.FilterDescendantsInstances
	local from = hrp.Position
	local to = g.pos + Vector3.new(0, g.height * 0.5, 0)
	local d = to - from
	local dist = d.Magnitude
	if dist < 1 then
		return true
	end
	-- 相手の体のまん中まで見る（Codex A3 P1: 半径の手前で止めると、そこのかべを見のがす。体は部品がないので当たらない）
	return Workspace:Raycast(from, d, crowdRay) == nil
end

function TownGiantService.crowdFoe(player, hrp: BasePart, range: number, keep: string?, keepRange: number?): (string?, Vector3?, number?)
	refreshIgnore()
	local at = hrp.Position
	local best, bestScore, bestDist = nil, math.huge, 0
	for _, g in ipairs(giants) do
		-- Codex A6 P2: はじめての 1 体との守りの間（guarded）の神さまは、仲間もねらわない
		if crowdTarget(g) and not guarded(g, player) and sameLevel(g, hrp, player) then
			local dist = flat(g.pos - at).Magnitude - g.radius
			if keep ~= nil and g.node.Name == keep and dist <= (keepRange or range) and crowdReach(g, hrp, player) then
				return keep, g.pos, dist
			end
			local score = if g.target == player then dist * 0.5 else dist
			if dist <= range and score < bestScore and crowdReach(g, hrp, player) then
				best, bestScore, bestDist = g, score, dist
			end
		end
	end
	if best then
		return best.node.Name, best.pos, bestDist
	end
	return nil, nil, nil
end

-- 仲間が相手（id）の HP を damage へらす。0 になったら、子のいる所（from）からはなれる向きへ。
-- ごほうび（たおした数・HP +・アンカレP・ランク）は、その相手に自分の技も当てた子だけ（g.hitters は onSwing だけが入れる。
-- Codex A1 P1・オーナーの決まり「長くいることへのごほうびを作らない」: 仲間だけでたおしても、立っているだけではもらえない）
function TownGiantService.crowdHit(player, hrp: BasePart, id: string, damage: number): boolean
	if damage <= 0 then
		return false
	end
	local from = hrp.Position
	for _, g in ipairs(giants) do
		if g.node.Name == id then
			if not crowdTarget(g) or guarded(g, player) or not crowdReach(g, hrp, player) then
				return false
			end
			local t = now()
			g.hp = math.max(0, g.hp - damage)
			g.hitAt = t
			if not g.res then
				waveCrowd = true
			end
			-- Codex A6 P3: あきらめた（gaveUp）すぐあとの相手は、仲間に打たれても追い直さない（ふつうのねらい方と同じ）
			if fightable(player) and t >= (g.gaveUp[player] or 0) then
				if g.target == nil and g.state == "walk" then
					g.target, g.helloUntil = player, t + (if fastOf(g) then fastOf(g).HELLO else G.HELLO) -- 仲間に打たれたら、その子の方を向いて相手をする
					g.waitTarget, g.waitFor = nil, 0 -- GODS-CHASE-004（Codex A2 P2）: think の外でねらいを付けた時も、待ちの秒は 0 から
					g.leapRec = nil -- GODS-WATER-001（Codex A4 P1）: 水で近づけない秒も 0 から
				end
			end
			g.node:SetAttribute("Hp", math.ceil(g.hp))
			if g.hp <= 0 then
				downGiant(g, flat(g.pos - from))
			end
			return true
		end
	end
	return false
end

-- 高さ height の大きな体が立てる所か（TownGodsService が神さまの場所をさがすのに使う）
function TownGiantService.standable(at: Vector3, height: number): Vector3?
	refreshIgnore()
	return standable(at, height)
end

function TownGiantService._startWave(n: number)
	clearAll()
	startWave(n)
end

-- RUSH-CLEAR-001: RushService が「はじめてのラッシュの最中の子がいるか」を答える関数を入れる
function TownGiantService.setFirstRushProbe(fn: () -> boolean)
	firstRushProbe = fn
end

function TownGiantService.init()
	if not (G and G.ENABLED) or not TownScale.FIGHT then
		return -- 実寸の街の HP の戦いが動いているときだけ
	end
	folder = Instance.new("Folder")
	folder.Name = "TownGiants"
	folder.Parent = Workspace
	publishWave()
	SmashCombatService.onSwing(onSwing)
	StreetFightService.setGiantHold(function(player)
		return now() < (holdUntil[player] or 0)
	end)
	Players.PlayerRemoving:Connect(function(player)
		kidRest[player] = nil
		holdUntil[player], breatherUntil[player], hintAt[player], downs[player], introGuard[player], introSince[player], bossGuard[player] = nil, nil, nil, nil, nil, nil, nil
		waveHitAt[player] = nil
		for _, g in ipairs(giants) do
			g.hitters[player], g.gaveUp[player] = nil, nil
			if g.hitBy then
				g.hitBy[player] = nil
			end
			if g.target == player then
				g.target = nil
				g.swingLock, g.firstSwing = nil, nil -- GODS-FAST-001（Codex #458 A6 P2）
			end
		end
	end)
	task.spawn(function()
		local last = os.clock()
		local slowAt = 0
		while true do
			task.wait(G.TICK)
			local clock = os.clock()
			local dt = math.min(clock - last, 0.5)
			last = clock
			local slow = clock - slowAt >= 1
			if slow then
				slowAt = clock
				refreshIgnore()
				table.clear(tryAt)
				tryHold = 0
				for _, p in ipairs(Players:GetPlayers()) do
					local hrp = if p:GetAttribute("GiantTry") == true then rootOf(p) else nil
					if hrp then
						table.insert(tryAt, hrp.Position)
						if p:GetAttribute("GiantTryLong") ~= true then
							tryHold += 1
						end
					end
				end
			end
			local ok, err = pcall(tick, dt, slow)
			if not ok then
				warn("[TownGiantService] " .. tostring(err))
			end
		end
	end)
end

return TownGiantService
