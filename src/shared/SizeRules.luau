--!strict
-- TOWN-REAL1X-002（試作 experiments/real_block/shared/SizeRules.luau〔METAVERSE-SIZE-001〕を本編へ）: 大きさの切りかえで、サーバーとクライアントが同じに使う計算（データと計算だけ。通信なし）。
-- サーバーは「大きくなってよいか」を決めるのに使い、クライアントはボタンを先に灰色にするためだけに使う（決めるのはサーバー）。
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local SizeRules = {}

-- 足もとの高さ（HumanoidRootPart のまん中から、HipHeight と体の半分を引く。TownGodsService の setScale と同じ考え方）
function SizeRules.footY(root: BasePart, humanoid: Humanoid): number
	return root.Position.Y - (humanoid.HipHeight + root.Size.Y / 2)
end

local CORNERS = {
	Vector3.new(-1, -1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, 1, 1),
	Vector3.new(1, -1, -1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1), Vector3.new(1, 1, 1),
}

-- 1 倍のときの体の大きさ。HumanoidRootPart から見た向きで、部品の角を数え、今の大きさで割ってもどす。
--   footprint = かべに当たる部品（CanCollide = true。R15 では HumanoidRootPart・UpperTorso・LowerTorso）のはばとおくゆきの大きい方
--   height = 見える部品（帽子や髪もふくむ）の高さ
-- （Model:GetBoundingBox は、2026-12-13 の Play で体の約 2 倍の高さ 11.5 を返したので使わない。
--   見える部品の全部のはばは、腕までで約 3.5 studs。13 倍では 46 studs になり、実寸の車道〔約 40 studs〕にも街路樹にも入らない。
--   腕や足は Roblox でもかべをすりぬけるので、かべに当たる部品のはばで決める）
function SizeRules.baseBody(character: Model): (number, number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return 2, 6
	end
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	local wide = 0
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") and (part.Transparency < 1 or part.CanCollide) then
			local cLow, cHigh = Vector3.one * math.huge, -Vector3.one * math.huge
			for _, corner in CORNERS do
				local q = root.CFrame:PointToObjectSpace(part.CFrame:PointToWorldSpace(part.Size / 2 * corner))
				cLow, cHigh = cLow:Min(q), cHigh:Max(q)
			end
			low, high = low:Min(cLow), high:Max(cHigh)
			if part.CanCollide then
				wide = math.max(wide, 2 * math.max(math.abs(cLow.X), math.abs(cHigh.X), math.abs(cLow.Z), math.abs(cHigh.Z)))
			end
		end
	end
	local scale = math.max(character:GetScale(), 1e-3)
	return wide / scale, (high.Y - low.Y) / scale
end

-- FIX-HUD-OVERLAP-001: 「広場の当たり」（size.OPEN_GROUND に名前のある、前もって作った当たり CollideShape）の本当の形が、調べる箱の中にあるか。
-- GetPartBoundsInBox は部品を囲む箱で数えるので、木・ベンチ・街灯を 1 つにまとめた広場の当たり（囲む箱は広場の全部・高さは木のてっぺんまで）は、
-- 何もない敷石の上でも「当たる」になっていた（モールの広場は、どこでも「ここではせまいよ」。確認 2026-12-29）。
-- 調べ方: 箱と同じはば・おくゆきのうすい板を、上から下へ 1 回すべらせる（Blockcast）。板は箱の全面をなぞるので、細い街灯やベンチも見落とさない
-- （前は 4 studs ごとの線で調べていて、線の間に入る細い街灯を見落とした。Codex PR #474 P2）。
-- 板は、箱の上のはしと 当たりのいちばん高い所の 高い方より上から始める（始めから板にかさなっている物は Blockcast が数えないため）。
-- 当たりが箱より高い時は、箱の上にある枝や屋根でも「ある」になる（前と同じく入らないがわにたおす）
local SLAB = 0.2
local function shapeInBox(shapes: { BasePart }, center: Vector3, side: number, height: number): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = shapes
	local bottom = center.Y - height / 2
	local top = center.Y + height / 2
	for _, shape in ipairs(shapes) do
		-- 向きがどうでも外に出ないように、いちばん長い辺の半分を足す
		local reach = math.max(shape.Size.X, shape.Size.Y, shape.Size.Z) / 2
		top = math.max(top, shape.Position.Y + reach)
	end
	local start = top + SLAB
	local distance = math.min(start - bottom - SLAB / 2, 1000)
	if distance <= 0 then
		return true
	end
	local slab = Vector3.new(side, SLAB, side)
	return Workspace:Blockcast(CFrame.new(center.X, start, center.Z), slab, Vector3.new(0, -distance, 0), params) ~= nil
end

-- 足もとを固定して target 倍の体になったときに、ぶつかる物があるか。ある → false
-- 調べる箱: 足もとから FLOOR_SKIP 上から、体の高さまで。はばとおくゆきは、かべに当たる部品の大きい方 × FOOT_MARGIN の四角（向きを変えても同じ）
-- size.OPEN_GROUND（無くてもよい）: 囲む箱ではなく本当の形で調べる「広場の当たり」の名前（属性 TownCollide）。ほかの部品は前と同じく囲む箱で数える
function SizeRules.fits(character: Model, target: number, size: { FLOOR_SKIP: number, FOOT_MARGIN: number, OPEN_GROUND: { string }? }, foot: Vector3?): boolean
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return false
	end
	local wide, tall = SizeRules.baseBody(character)
	local side = wide * size.FOOT_MARGIN * target
	local height = tall * target - size.FLOOR_SKIP
	if height <= 0 then
		return true
	end
	-- foot（TOWN-REALMAP-001）: 今の所ではなく、この足もとに立ったとして調べる
	local stand = foot or Vector3.new(root.Position.X, SizeRules.footY(root, humanoid), root.Position.Z)
	local bottom = stand.Y + size.FLOOR_SKIP
	local center = Vector3.new(stand.X, bottom + height / 2, stand.Z)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true -- 見た目だけの部品（当たりなし）は数えない
	local ignore: { Instance } = {}
	for _, player in Players:GetPlayers() do -- 人どうしはすりぬけるので、人の体は数えない
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.MaxParts = 1
	local box = Vector3.new(side, height, side)
	local hits = Workspace:GetPartBoundsInBox(CFrame.new(center), box, params)
	-- FIX-HUD-OVERLAP-001: 当たったのが「広場の当たり」なら、それをのけて調べ直す（ほかの部品が 1 つでも箱にかかれば、前と同じく入らない）。
	-- のけた広場の当たりは、あとで本当の形で調べる。広場の当たりは多くても数こなので、回数に上限を付ける
	local open = size.OPEN_GROUND
	local shapes: { BasePart } = {}
	while open ~= nil and #hits > 0 and #shapes < 24 do -- 地図どおりの街では、地面・道・歩道・ふちが重なるので多めに
		local hit = hits[1]
		local name = hit:GetAttribute("TownCollide")
		if type(name) ~= "string" or table.find(open, name) == nil then
			break
		end
		table.insert(shapes, hit)
		table.insert(ignore, hit)
		params.FilterDescendantsInstances = ignore
		hits = Workspace:GetPartBoundsInBox(CFrame.new(center), box, params)
	end
	if #hits > 0 then
		return false
	end
	return #shapes == 0 or not shapeInBox(shapes, center, side, height)
end

-- TOWN-REAL1X-003（Codex PR #343 P2）: 13 倍の体の技の出始めのおそさ（秒・足す）。サーバーの SmashCombatService と、クライアントの SmashHud が同じ式を使う。
-- サーバーは「当たりまでの遅れ」と「次の技を受けるまでの間」に足し、クライアントは「次の技を出せるまでの間」に足す（サーバーが受けない技で、動きやコンビ・かんたん操作の順が進まないように）。
-- character の大きさ（Model:GetScale）が 1.5 より大きいときだけ fight.GIANT_WINDUP。fight が nil（実寸の街でない）なら 0
function SizeRules.giantWindup(character: Model?, fight: { GIANT_WINDUP: number }?): number
	if fight == nil or character == nil then
		return 0
	end
	return if character:GetScale() > 1.5 then fight.GIANT_WINDUP else 0
end

-- P2-RAPID-001: 次の技を出せるまでの間（秒）。サーバーの SmashCombatService と、クライアントの SmashHud が同じ式を使う。
-- base は Config.SMASH.COMBAT.COOLDOWN[区分]。street は「街のモンコンを着けているか」。gym は Config.SMASH.COMBAT.RAPID（ジムの本物のプレイヤーの手の技）。
-- 街のモンコンで fight.RAPID が入っていれば その GAP[区分]（大きさによらない）、切ってあれば前と同じ base ＋ 13 倍の出始めのおそさ。
-- 街のモンコンでない（ジム）なら gym の GAP[区分]、切ってあれば base
-- P2-RAPID-002（Codex P2）: 0・負・NaN・とても大きい数は使わない（前と同じ数え方にもどる）
local function rapidGap(rapid: any, technique: string): number?
	if rapid ~= nil and rapid.ENABLED == true and type(rapid.GAP) == "table" then
		local v = rapid.GAP[technique]
		if typeof(v) == "number" and v == v and v > 0 and v < 10 then
			return v
		end
	end
	return nil
end

function SizeRules.attackGap(technique: string, base: number, character: Model?, fight: any, street: boolean, gym: any): number
	if not street or fight == nil then
		return rapidGap(gym, technique) or base
	end
	return rapidGap(fight.RAPID, technique) or (base + SizeRules.giantWindup(character, fight))
end

-- P2-RAPID-002（Codex P1）: 前の技の当たりを、あとの技の当たりが追いこさないための、いちばん短い間（秒）。
-- 当たるまでの遅れ（WINDUP）は技ごとにちがう（ジャブ 0.08・ハイキック 0.3）。ハイキックの 0.2 秒あとにジャブを出すと、ジャブが
-- 0.28 秒に先に当たり、当たった相手の「続けて当たらない間」（HIT_IMMUNE）でハイキックが消えていた。
-- 次の技は、前の技の当たりより pad 秒あとに当たる間をあける = WINDUP[前] − WINDUP[次] ＋ pad（0 より小さければ 0）。
-- 13 倍の出始めのおそさ（giantWindup）は、前の技を受けた時の分（prevExtra）と次の技の分（nextExtra）を足してくらべる
-- （13 倍から縮む途中など、前の技にだけ付いていると、その差だけ次の技が先に当たるため・Codex PR #425 P1）。prev が nil（はじめの技）なら 0
function SizeRules.orderGap(prev: string?, nextTechnique: string, windup: { [string]: number }, pad: number, prevExtra: number?, nextExtra: number?): number
	if prev == nil then
		return 0
	end
	local a, b = windup[prev], windup[nextTechnique]
	if typeof(a) ~= "number" or typeof(b) ~= "number" then
		return 0
	end
	return math.max(0, (a + (prevExtra or 0)) - (b + (nextExtra or 0)) + pad)
end

return SizeRules
