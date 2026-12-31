-- TOWN-LIGHT-001: 街の空気と細かい部品。クライアントだけ・見た目だけ（当たりなし・通信なし・保存なし）。
--   ① 空気のつぶ: カメラのまわりに、小さなつぶがゆっくりただよう（季節と時間帯で色が変わる）
--   ② 光の筋: 朝と夕方は近くの木から太陽の向きにのびるうすい光の帯（木もれ日）・夜は道の灯りの下のうすい光
--   ③ 葉のすけ: 太陽の方を見たとき、近くの木の葉を明るくあたたかい色にする（光が葉を通る見え方。Roblox に光の散り方の機能が無いので色で近づける）
--   ④ 屋上の部品: 近くのビルの屋上に、室外機と水のタンクを決まった並びで置く（プロシージャル。上から下へのレイで屋上をさがすので、
--      街の形が変わってもそのまま使える。ビルが吹っ飛んでいる間はかくす）
-- 街の形・部品の名前の決まりには、名前の頭（Season_・Night_HwyLamp）と属性 TownId だけを使う。
-- 「遊び方」の「光の演出：OFF」（ClientState.lightFx）では ①② を出さない。数値は Config.FUKUOKA_TOWN.LOOK.AIR。
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ClientState = require(script.Parent.ClientState)
local TownLook = require(script.Parent.TownLook)

local LOOK = Config.FUKUOKA_TOWN.LOOK
local AIR = LOOK and LOOK.AIR

local TownAir = {}

local leaves: { [BasePart]: { base: Color3, set: Color3? } } = {}
local lamps: { [BasePart]: boolean } = {}
local buildings: { [string]: { BasePart } } = {} -- TownId → 部品
local roofs: { [string]: { folder: Folder, on: { [BasePart]: boolean }, hidden: boolean, dirty: boolean? } } = {}
local retryAt: { [string]: number } = {} -- 屋上が見つからなかったビルを、次にためす時刻
local folder: Folder
local holder: Part
local motes: ParticleEmitter
local shafts: { { beam: Beam, a: Attachment, b: Attachment } } = {}
local lit: { [BasePart]: boolean } = {} -- 今、明るい色にしている葉

local function near(list, position: Vector3, range: number, count: number): { BasePart }
	local found = {}
	for part in pairs(list) do
		local d = (part.Position - position).Magnitude
		if d < range then
			table.insert(found, { part = part, d = d })
		end
	end
	table.sort(found, function(x, y)
		return x.d < y.d
	end)
	local out = {}
	for i = 1, math.min(count, #found) do
		out[i] = found[i].part
	end
	return out
end

local function watch(d: Instance)
	if not d:IsA("BasePart") then
		return
	end
	if string.find(d.Name, "^Season_") then
		-- 山の木をまとめた大きなメッシュは、近くの木ではないので入れない
		if math.max(d.Size.X, d.Size.Z) <= AIR.LEAF.MAX_SIZE then
			leaves[d] = { base = d.Color, set = nil }
		end
	elseif d.Name == AIR.SHAFT.LAMP then
		lamps[d] = true
	end
	local id = d:GetAttribute("TownId")
	if type(id) == "string" and string.find(id, AIR.ROOF.ID) then
		local list = buildings[id]
		if not list then
			list = {}
			buildings[id] = list
		end
		if not table.find(list, d) then
			table.insert(list, d) -- さがしている間に届いた部品を、2 回入れない
			retryAt[id] = nil -- 新しい部品が届いたら、すぐためし直す
			if roofs[id] then
				roofs[id].dirty = true -- 上の階があとから届くと、屋上の部品が中にうまるため、作り直す
			end
		end
	end
end

local function clearRoof(id: string)
	local r = roofs[id]
	if r then
		r.folder:Destroy()
		roofs[id] = nil
	end
end

-- 葉を、もとの色にもどす（季節で色が変わったあとなら、そのまま）
local function unlight(part: BasePart)
	local rec = leaves[part]
	if rec and rec.set ~= nil then
		if part.Color == rec.set then
			part.Color = rec.base
		end
		rec.set = nil
	end
	lit[part] = nil
end

local function unwatch(d: Instance)
	if not d:IsA("BasePart") then
		return
	end
	unlight(d)
	leaves[d] = nil
	lamps[d] = nil
	local id = d:GetAttribute("TownId")
	local list = if type(id) == "string" then buildings[id] else nil
	if list then
		local i = table.find(list, d)
		if i then
			table.remove(list, i)
		end
		-- 屋上をのせていた部品だけが消えたら、残りの部品か、次に届く部品の上に作り直す
		local r = roofs[id :: string]
		if r and r.on[d] then
			clearRoof(id :: string)
		end
		if #list == 0 then
			buildings[id :: string] = nil
			retryAt[id :: string] = nil
			clearRoof(id :: string)
		end
	end
end

-- ① 空気のつぶ
local function updateMotes(phase: string, camera: Camera)
	local M = AIR.MOTES
	holder.CFrame = CFrame.new(camera.CFrame.Position + camera.CFrame.LookVector * M.AHEAD)
	local season = ReplicatedStorage:GetAttribute("WorldSeason")
	local color = if phase == "night" then M.NIGHT else (M.SEASON[season] or M.SEASON.summer)
	motes.Color = ColorSequence.new(color)
end

-- ② 光の筋
local function updateShafts(phase: string, position: Vector3)
	local S = AIR.SHAFT
	local list, from, down, width, color, alpha = {}, nil, nil, nil, nil, 1
	if phase == "night" then
		list = near(lamps, position, S.LAMP_RANGE, #shafts)
		down, width, color, alpha = Vector3.new(0, -S.LAMP_LENGTH, 0), S.LAMP_WIDTH, S.LAMP_COLOR, S.LAMP_ALPHA
	elseif phase == "morning" or phase == "evening" then
		local sun = Lighting:GetSunDirection()
		-- 日の当たっている木だけ（ビルのかげの木から光がさすと、うそに見える）。太陽の向きへのレイが何かに当たれば、かげ
		if sun.Y > 0.05 then
			for _, tree in ipairs(near(leaves, position, S.TREE_RANGE, #shafts * 2)) do
				if #list < #shafts and not Workspace:Raycast(tree.Position + sun * 16, sun * S.SUN_CHECK) then
					table.insert(list, tree)
				end
			end
		end
		-- 太陽が低いと帯が長くのびすぎるので、向きのたての大きさに下限をつける
		down = -Vector3.new(sun.X, math.max(sun.Y, S.MIN_SLOPE), sun.Z).Unit * S.TREE_LENGTH
		width, color, alpha = S.TREE_WIDTH, S.TREE_COLOR, S.TREE_ALPHA
	end
	for i, shaft in ipairs(shafts) do
		local part = list[i]
		if part and down then
			from = part.Position
			shaft.a.WorldPosition = from
			shaft.b.WorldPosition = from + down
			shaft.beam.Width0 = width[1]
			shaft.beam.Width1 = width[2]
			shaft.beam.Color = ColorSequence.new(color)
			shaft.beam.Transparency = NumberSequence.new(alpha)
		end
		shaft.beam.Enabled = part ~= nil
	end
end

local function hideFx()
	if motes.Enabled then
		motes.Enabled = false
		motes:Clear() -- もう出ているつぶも、すぐ消す
	end
	for _, shaft in ipairs(shafts) do
		shaft.beam.Enabled = false
	end
end

-- ③ 葉のすけ
local function updateLeaves(phase: string, camera: Camera)
	local want: { [BasePart]: boolean } = {}
	local amount = 0
	if phase ~= "night" then
		amount = math.clamp(camera.CFrame.LookVector:Dot(Lighting:GetSunDirection()), 0, 1) * AIR.LEAF.AMOUNT
		if amount > 0.02 then
			for _, part in ipairs(near(leaves, camera.CFrame.Position, AIR.LEAF.RANGE, AIR.LEAF.COUNT)) do
				want[part] = true
			end
		end
	end
	for part in pairs(want) do
		local rec = leaves[part]
		if rec.set == nil or part.Color ~= rec.set then
			rec.base = part.Color -- はじめて、または季節の色が変わった（サーバーが色を書きかえた）
		end
		-- その葉の色のまま、赤と緑を明るく・青を弱くする（春の花・秋のもみじ・冬のかれ木でも、色がまざらない）
		local b, g = rec.base, AIR.LEAF.GAIN
		part.Color = b:Lerp(Color3.new(math.min(1, b.R * g[1]), math.min(1, b.G * g[2]), b.B * g[3]), amount)
		rec.set = part.Color -- 入れた値を読み直して覚える（色は 8 ビットに丸められるため）
		lit[part] = true
	end
	for part in pairs(lit) do
		if not want[part] then
			unlight(part)
		end
	end
end

-- ④ 屋上の部品
local function solidPart(list: { BasePart }): BasePart?
	local best: BasePart? = nil
	for _, p in ipairs(list) do
		if p.CanQuery and p.CanCollide and (best == nil or p.Size.X * p.Size.Z > best.Size.X * best.Size.Z) then
			best = p
		end
	end
	return best
end

local function roofPart(parent: Instance, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3)
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.Metal
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
end

local function buildRoof(id: string, list: { BasePart })
	local base = solidPart(list)
	if not base then
		-- 吹っ飛んでいる・まだ届いていない。同じビルばかりためして、ほかのビルの番が来ないのをふせぐ
		retryAt[id] = os.clock() + AIR.ROOF.RETRY
		return
	end
	local R = AIR.ROOF
	local seed = 0
	for i = 1, #id do
		seed = seed * 31 + string.byte(id, i)
	end
	local rng = Random.new(seed % 1000003) -- ビルの名前から決める（だれの画面でも、いつ来ても同じ並び）
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = list
	local f = Instance.new("Folder")
	f.Name = "Roof_" .. id
	local on: { [BasePart]: boolean } = {} -- 本当に部品をのせた相手（ビルが何こかの部品でできていることがある）
	local half = Vector3.new(base.Size.X, 0, base.Size.Z) * 0.5 * R.INSET
	-- 上からの線は、ビルの全部の部品より高い所から始める（いちばん広い部品が下の階のこともある）
	local top, bottom = -math.huge, math.huge
	for _, p in ipairs(list) do
		top = math.max(top, p.Position.Y + p.Size.Magnitude * 0.5 + 1)
		bottom = math.min(bottom, p.Position.Y - p.Size.Magnitude * 0.5 - 1)
	end
	for _ = 1, rng:NextInteger(R.MIN, R.MAX) do
		local at = base.CFrame:PointToWorldSpace(Vector3.new(rng:NextNumber(-half.X, half.X), 0, rng:NextNumber(-half.Z, half.Z)))
		local hit = Workspace:Raycast(Vector3.new(at.X, top, at.Z), Vector3.new(0, bottom - top, 0), params)
		if hit and hit.Normal.Y > 0.98 then
			on[hit.Instance :: BasePart] = true
			local turn = CFrame.new(hit.Position) * base.CFrame.Rotation
			if turn.UpVector.Y < 0.98 then
				turn = CFrame.new(hit.Position)
			end
			if rng:NextNumber() < R.TANK_SHARE then
				local s = R.TANK
				roofPart(f, Enum.PartType.Cylinder, Vector3.new(s[1], s[2], s[2]), turn * CFrame.new(0, s[1] / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), R.TANK_COLOR)
			else
				local s = R.UNIT
				roofPart(f, Enum.PartType.Block, Vector3.new(s[1], s[2], s[3]), turn * CFrame.new(0, s[2] / 2, 0), R.UNIT_COLOR)
			end
		end
	end
	if next(on) == nil then
		-- 平らな所が無かった。空のまま覚えると、あとで届いた屋上に作れない
		f:Destroy()
		retryAt[id] = os.clock() + R.RETRY
		return
	end
	f.Parent = folder
	roofs[id] = { folder = f, on = on, hidden = false }
end

local function updateRoofs(position: Vector3)
	local R = AIR.ROOF
	local found = {}
	for id, list in pairs(buildings) do
		local p = list[1]
		if p then
			table.insert(found, { id = id, d = (p.Position - position).Magnitude })
		end
	end
	table.sort(found, function(x, y)
		return x.d < y.d
	end)
	local keep, built = {}, 0
	for i = 1, math.min(R.BUILDINGS, #found) do
		if found[i].d < R.RANGE then
			keep[found[i].id] = true
			local r = roofs[found[i].id]
			if (not r or r.dirty) and built < R.PER_CHECK and os.clock() >= (retryAt[found[i].id] or 0) then
				built += 1 -- 1 回に作る数を少なくして、画面が止まらないようにする
				clearRoof(found[i].id)
				buildRoof(found[i].id, buildings[found[i].id])
			end
		end
	end
	for id, r in pairs(roofs) do
		if not keep[id] then
			clearRoof(id)
		else
			-- 吹っ飛んでいるビルは、サーバーが当たりを消している（TownSmashService.showBuilding）
			local hide = false
			for part in pairs(r.on) do
				if part.Parent == nil or not part.CanCollide then
					hide = true
					break
				end
			end
			if hide ~= r.hidden then
				r.hidden = hide
				r.folder.Parent = if hide then nil else folder
			end
		end
	end
end

local function clearAll()
	hideFx()
	for part in pairs(lit) do
		unlight(part)
	end
	for id in pairs(roofs) do
		clearRoof(id)
	end
end

local function makeFx()
	holder = Instance.new("Part")
	holder.Name = "TownAirHolder"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	holder.Transparency = 1
	local M = AIR.MOTES
	holder.Size = Vector3.new(M.BOX[1], M.BOX[2], M.BOX[3])
	motes = Instance.new("ParticleEmitter")
	motes.Name = "Motes"
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds" -- Roblox に入っている画像
	motes.Rate = M.RATE
	motes.Lifetime = NumberRange.new(5, 8)
	motes.Speed = NumberRange.new(0.6, 1.6)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Acceleration = Vector3.new(0.12, -0.1, 0)
	motes.Rotation = NumberRange.new(0, 360)
	motes.RotSpeed = NumberRange.new(-30, 30)
	motes.Size = NumberSequence.new(M.SIZE)
	motes.LightEmission = 0.4
	motes.LightInfluence = 0.6
	motes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, M.ALPHA),
		NumberSequenceKeypoint.new(0.75, M.ALPHA),
		NumberSequenceKeypoint.new(1, 1),
	})
	motes.Enabled = false
	motes.Parent = holder
	holder.Parent = folder
	local anchor = holder:Clone()
	anchor:ClearAllChildren()
	anchor.Name = "TownShaftHolder"
	anchor.Size = Vector3.one
	anchor.CFrame = CFrame.new()
	anchor.Parent = folder
	for i = 1, AIR.SHAFT.COUNT do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = anchor, anchor
		local beam = Instance.new("Beam")
		beam.Name = "Shaft_" .. i
		beam.Attachment0, beam.Attachment1 = a, b
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Texture = AIR.SHAFT.TEXTURE -- ふちがすけていく白い画像（自作）
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureSpeed = 0
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Enabled = false
		beam.Parent = anchor
		shafts[i] = { beam = beam, a = a, b = b }
	end
end

function TownAir.init()
	if not (LOOK and LOOK.ENABLED == true and AIR and AIR.ENABLED == true and Config.FUKUOKA_TOWN.ENABLED == true) then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "TownAir"
	folder.Parent = Workspace
	makeFx()
	task.spawn(function()
		local world = Workspace:WaitForChild(Config.WORLD_CLOCK.WORLD_NAME, 60)
		local town = world and world:WaitForChild("FukuokaTown", 60)
		if not town then
			return
		end
		town.DescendantAdded:Connect(watch)
		town.DescendantRemoving:Connect(unwatch)
		for i, d in ipairs(town:GetDescendants()) do
			if d:IsDescendantOf(town) and leaves[d :: any] == nil then
				watch(d)
			end
			if i % 2000 == 0 then
				task.wait()
			end
		end
	end)
	local passed, slow, active = 0, 0, false
	RunService.Heartbeat:Connect(function(dt)
		passed += dt
		if passed < AIR.CHECK then
			return
		end
		slow += passed
		passed = 0
		local camera = Workspace.CurrentCamera
		local phase = TownLook.phase()
		if not camera or not phase then
			if active then
				active = false
				clearAll()
			end
			return
		end
		active = true
		updateLeaves(phase, camera)
		if ClientState.lightFx then
			motes.Enabled = true
			updateMotes(phase, camera)
		else
			hideFx()
		end
		if slow >= AIR.SLOW_CHECK then
			slow = 0
			if ClientState.lightFx then
				updateShafts(phase, camera.CFrame.Position)
			end
			updateRoofs(camera.CFrame.Position)
		end
	end)
end

return TownAir
