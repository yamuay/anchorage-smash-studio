-- TOWN-015: 街のモンコンで乗り物・建物を吹っ飛ばす（クライアントの見た目と申し出）。決めるのはサーバー（TownSmashService）。
-- ・"townSwing"（自分の技をサーバーが受け付けた）: 目の前の乗り物を 1 台さがして、TownSmash で申し出る（サーバーが確かめる）
-- ・"townHit"（建物がたたかれた）: その建物を点滅させ、上に「あと○回」を少し出す
-- ・"townDown"（吹っ飛んだ）: 写しを作って、くるくる回りながら空へ飛ばす（本物はサーバーが消す・乗り物はここで地面の下へ）
-- ・ReplicatedStorage.TownSmashState の属性 "v_<key>" がある乗り物は消しておく（あとから入った子も同じに見える）
-- 血・こわれた破片・大きな音は出さない（子ども向け。スマッシュのふっとびと同じ「キラーン」と飛んでいく形）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local TownScale = require(Shared.TownScale) -- TOWN-REAL1X-001
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)
local TownSmashGeom = require(Shared:WaitForChild("TownSmashGeom")) -- TOWN-SMASH-TIMING-001
local HttpService = game:GetService("HttpService")

local TownTraffic = require(script.Parent.TownTraffic)
local ClientState = require(script.Parent.ClientState)

local S = Config.FUKUOKA_TOWN.SMASH
local C = Config.SMASH.COMBAT

local TownSmash = {}

local player = Players.LocalPlayer
local fxFolder: Folder? = nil
local labels = {} -- [建物の id] = { gui, token }
-- TOWN-SMASH-TIMING-001: 先読み（自分の技が当たる瞬間に、サーバーの知らせを待たずに見た目を出す）
local P = TownSmashGeom.PREDICT
local smashState: Instance? = nil -- ReplicatedStorage.TownSmashState（属性 "b_<id>" = こわれている建物）
local boxList: { { id: string, center: Vector3, boxes: { TownSmashGeom.Box } } }? = nil
local partsById: { [string]: { BasePart } }? = nil
local hpLeft: { [string]: { left: number, at: number } } = {} -- サーバーの「あと○回」（だれがたたいても来る）
local predicted: { [string]: { at: number, saved: { [BasePart]: number } } } = {} -- 先に吹っ飛ばした建物
local predictedHit: { [string]: number } = {} -- 先に点滅させた建物（その時刻）
local chainRun: (any, Vector3) -> number? -- SMASH-CHAIN-001（下で決める）

local function fx(): Folder
	if not fxFolder or not fxFolder.Parent then
		local f = Instance.new("Folder")
		f.Name = "TownSmashFx"
		f.Parent = Workspace
		fxFolder = f
	end
	return fxFolder :: Folder
end

-- ---- 申し出 ----------------------------------------------------------------------------------------------
local function onSwing(data)
	if type(data) ~= "table" or typeof(data.n) ~= "number" or typeof(data.reach) ~= "number" then
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not (hrp and hrp:IsA("BasePart")) then
		return
	end
	local look = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	local kind, a, b, pos = TownTraffic.findHit(hrp.Position, look, data.reach, (C.VERTICAL + 3) * (if hrp.Parent and hrp.Parent:IsA("Model") then hrp.Parent:GetScale() else 1)) -- TOWN-REAL1X-002: 13 倍の体は高さの差も大きさ倍
	if kind then
		Remotes.TownSmash:FireServer(data.n, kind, a, b, pos)
	end
end

-- ---- 点滅と「あと○回」 --------------------------------------------------------------------------------------
local function flash(parts)
	-- 「遊び方」の「光の演出：OFF」・ロッカーの画面のときは点滅させない（あと何回・消える・もどるは出す。HitFeel.flash と同じ決まり・Codex P2）
	if not ClientState.lightFx or ClientState.mode ~= "lobby" then
		return
	end
	-- 1 けんの部品は 1〜3 つ（メッシュの街は 1 つ）。部品ごとに Highlight（全部で上限 31 をこえないよう、4 つまで）
	local hls = {}
	for i, p in ipairs(parts) do
		if i > 4 then
			break
		end
		local hl = Instance.new("Highlight")
		hl.FillColor = Color3.fromRGB(255, 255, 255)
		hl.OutlineColor = Color3.fromRGB(255, 90, 70)
		hl.FillTransparency = 0.35
		hl.OutlineTransparency = 0
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Adornee = p
		hl.Enabled = false
		hl.Parent = fx()
		table.insert(hls, hl)
	end
	task.spawn(function()
		for _ = 1, S.FLASH.times do
			for _, hl in ipairs(hls) do
				hl.Enabled = true
			end
			task.wait(S.FLASH.period)
			for _, hl in ipairs(hls) do
				hl.Enabled = false
			end
			task.wait(S.FLASH.period)
		end
		for _, hl in ipairs(hls) do
			hl:Destroy()
		end
	end)
end

local function showLeft(id: string, position: Vector3, left: number, total: number)
	local entry = labels[id]
	if not entry then
		local anchor = Instance.new("Part")
		anchor.Name = "SmashLabel_" .. id
		anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
		anchor.Transparency = 1
		anchor.Size = Vector3.new(0.2, 0.2, 0.2)
		anchor.Parent = fx()
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(150, 54)
		gui.AlwaysOnTop = true
		gui.MaxDistance = 90
		gui.Adornee = anchor
		gui.Parent = anchor
		local text = Instance.new("TextLabel")
		text.Name = "Left"
		text.BackgroundTransparency = 1
		text.Size = UDim2.new(1, 0, 0.62, 0)
		text.Font = Enum.Font.GothamBlack
		text.TextScaled = true
		text.TextColor3 = Color3.fromRGB(255, 255, 255)
		text.TextStrokeTransparency = 0.2
		text.Parent = gui
		local bar = Instance.new("Frame")
		bar.Name = "Bar"
		bar.AnchorPoint = Vector2.new(0.5, 0)
		bar.Position = UDim2.new(0.5, 0, 0.7, 0)
		bar.Size = UDim2.new(0.8, 0, 0.2, 0)
		bar.BackgroundColor3 = Color3.fromRGB(40, 40, 48)
		bar.BorderSizePixel = 0
		bar.Parent = gui
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.new(1, 0, 1, 0)
		fill.BackgroundColor3 = Color3.fromRGB(255, 200, 60)
		fill.BorderSizePixel = 0
		fill.Parent = bar
		entry = { anchor = anchor, text = text, fill = fill, token = 0 }
		labels[id] = entry
	end
	entry.anchor.CFrame = CFrame.new(position)
	entry.text.Text = string.format(S.TEXT.left, left)
	entry.fill.Size = UDim2.new(math.clamp(left / math.max(1, total), 0, 1), 0, 1, 0)
	entry.fill.BackgroundColor3 = left <= 3 and Color3.fromRGB(255, 90, 70) or Color3.fromRGB(255, 200, 60)
	entry.token += 1
	local token = entry.token
	task.delay(2.5, function()
		if labels[id] == entry and entry.token == token then
			entry.anchor:Destroy()
			labels[id] = nil
		end
	end)
end

local function clearLabel(id: string)
	local entry = labels[id]
	if entry then
		entry.anchor:Destroy()
		labels[id] = nil
	end
end

-- ---- 吹っ飛ぶ動き ---------------------------------------------------------------------------------------------
-- parts（写し・見えるようにしてから渡す）を base のまわりで回しながら、dir の向き＋上へ飛ばし、最後に小さくなって消える
-- run（SMASH-CHAIN-001）: 前に次のビルがある時、そこまでの距離（studs）。はじめは低くまっすぐ進み、run 進んだ所（次のビルに当たった所）で
-- 上へはね上がる（そこから先は今の飛び方）。nil なら今の飛び方のまま
local CH = S and S.CHAIN
local function fly(parts: { BasePart }, base: CFrame, dir: Vector3, big: boolean, run: number?)
	if #parts == 0 then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Flying"
	local offsets = {}
	for i, p in ipairs(parts) do
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.CastShadow = false
		offsets[i] = base:ToObjectSpace(p.CFrame)
		p.Parent = model
	end
	model.Parent = fx()
	dir = Vector3.new(dir.X, 0, dir.Z)
	dir = dir.Magnitude > 0.01 and dir.Unit or Vector3.xAxis
	-- TOWN-REAL1X-001: 街が S 倍なら、飛ぶ速さ・高さ・重さも S 倍（同じ形の飛び方を大きく）
	local TS = TownScale.S
	local speed = (big and 26 or 42) * TS
	local up = (big and 46 or 52) * TS
	local spinAxis = dir:Cross(Vector3.yAxis)
	spinAxis = spinAxis.Magnitude > 0.01 and spinAxis.Unit or Vector3.xAxis
	-- SMASH-CHAIN-001: まっすぐ進む秒（サーバーが次のビルを吹っ飛ばす時刻と同じ式）
	local tRun, lift = 0, 0
	if run and run > 0 and type(CH) == "table" then
		tRun = math.clamp(run / math.max((CH.RUN_SPEED or 26) * TS, 1), CH.DELAY_MIN or 0.12, CH.DELAY_MAX or 0.45)
		lift = (CH.RUN_LIFT or 3) * TS
	end
	local t, total = 0, S.FLY_SECONDS + tRun
	local list, cfs = {}, {}
	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		t += dt
		local k = math.min(1, t / total)
		local pos
		if t < tRun then
			-- 低くまっすぐ（次のビルへ）
			pos = base.Position + dir * (run :: number) * (t / tRun) + Vector3.new(0, lift * math.min(1, t / 0.08), 0)
		else
			-- 当たった所（tRun = 0 なら base）から上へ。当たったあとは前へ進む速さを半分に
			local t2 = t - tRun
			local from = if tRun > 0 then base.Position + dir * (run :: number) + Vector3.new(0, lift, 0) else base.Position
			pos = from + dir * speed * (if tRun > 0 then 0.5 else 1) * t2 + Vector3.new(0, up * t2 - 9 * TS * t2 * t2, 0)
		end
		local rot = CFrame.fromAxisAngle(spinAxis, t * (big and 4 or 9)) * CFrame.Angles(0, t * 5, 0)
		local cf = CFrame.new(pos) * rot * (base - base.Position)
		table.clear(list)
		table.clear(cfs)
		for i, p in ipairs(parts) do
			table.insert(list, p)
			table.insert(cfs, cf * offsets[i])
			if k > 0.7 then
				p.Transparency = math.min(1, (k - 0.7) / 0.3)
			end
		end
		Workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
		if k >= 1 then
			conn:Disconnect()
			model:Destroy()
			if not ClientState.lightFx then
				return -- 「光の演出：OFF」のときは、最後の光（キラーン）を出さない
			end
			-- キラーン（小さな星が光って消える）
			local star = Instance.new("Part")
			star.Shape = Enum.PartType.Ball
			star.Material = Enum.Material.Neon
			star.Color = Color3.fromRGB(255, 240, 150)
			star.Anchored, star.CanCollide, star.CanQuery, star.CanTouch = true, false, false, false
			star.CastShadow = false
			star.Size = Vector3.new(1, 1, 1)
			star.CFrame = CFrame.new(pos)
			star.Parent = fx()
			local tw = TweenService:Create(star, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(4, 4, 4), Transparency = 1 })
			tw.Completed:Connect(function()
				star:Destroy()
			end)
			tw:Play()
		end
	end)
end

-- RETAIN-RANK-001: ランクのドカーンの色（吹っ飛ばした子のランクで手に入れた色・サーバーが送る）。その場所で色つきのつぶを 1 回はじけさせる。
-- 「光の演出：OFF」では出さない。乗り物は位置だけ、建物はまん中
local function rankBurst(position: Vector3, color: Color3, big: boolean)
	if not ClientState.lightFx then
		return
	end
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = CFrame.new(position)
	local em = Instance.new("ParticleEmitter")
	em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	em.Color = ColorSequence.new(color)
	em.LightEmission = 0.8
	em.Rate = 0
	em.Lifetime = NumberRange.new(0.8, 1.4)
	em.Speed = NumberRange.new(big and 60 or 25, big and 140 or 60)
	em.SpreadAngle = Vector2.new(180, 180)
	em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, big and 10 or 4), NumberSequenceKeypoint.new(1, 0) })
	em.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	em.Parent = holder
	holder.Parent = Workspace
	em:Emit(big and 60 or 30)
	task.delay(2, function()
		holder:Destroy()
	end)
end

local function onDown(data)
	if type(data) ~= "table" or typeof(data.key) ~= "string" then
		return
	end
	local dir = typeof(data.dir) == "Vector3" and data.dir or Vector3.xAxis
	if typeof(data.burst) == "Color3" and typeof(data.position) == "Vector3" then
		rankBurst(data.position, data.burst, data.kind == "building")
	end
	if data.kind == "vehicle" then
		local key = string.sub(data.key, 3) -- "v_" をとる
		local parts, base = TownTraffic.snapshot(key)
		if base then
			fly(parts, base, dir, false)
		end
	elseif data.kind == "building" and type(data.parts) == "table" then
		local id = string.sub(data.key, 3)
		clearLabel(id)
		hpLeft[id] = nil
		if predicted[id] then
			predicted[id] = nil -- TOWN-SMASH-TIMING-001: もう先に吹っ飛ばして見せている（サーバーが本物を消した）
			return
		end
		if data.quiet == true then
			return -- SMASH-CHAIN-001: 同時に飛ぶ写しが多い時（重さ）。写しを出さずに消える
		end
		local parts = {}
		local center = nil
		for _, p in ipairs(data.parts) do
			-- 夜の窓（Night_）は昼は透明・夜はサーバーが消しているので、写さない（TOWN-015 v2）
			if typeof(p) == "Instance" and p:IsA("BasePart") and string.find(p.Name, "^Night_") == nil then
				local c = p:Clone()
				c.Transparency = 0 -- 本物はサーバーが消している（写しは見せる）
				for _, d in ipairs(c:GetChildren()) do
					if not d:IsA("SurfaceAppearance") then
						d:Destroy()
					end
				end
				table.insert(parts, c)
				center = center or p.Position
			end
		end
		if center then
			local pos = typeof(data.position) == "Vector3" and data.position or center
			-- メッシュの基準点は街の原点のことがあるので、回すまん中は建物の足もとのまん中にする（サーバーが送る。お城のやぐらのように台の上の物は台の高さ）
			fly(parts, CFrame.new(pos), dir, true, if typeof(data.run) == "number" then data.run else nil) -- SMASH-CHAIN-001
		end
	end
end

-- ---- TOWN-SMASH-TIMING-001: 先読み ---------------------------------------------------------------------------
-- サーバーは「技を受け取ってから WINDUP 秒」で建物を決め、その知らせが届くまで通信の行き来の分（スマホで 0.1〜0.2 秒）おくれる。
-- 自分の画面では、こぶしが届く瞬間（押してから WINDUP 秒）に同じ式（TownSmashGeom.pick）で建物を選び、最後の 1 発なら先に吹っ飛ばす。
-- サーバーの「吹っ飛んだ」が CONFIRM 秒のうちに来なければ（受け付けられなかった・ほかの子と数がずれた）、見た目をもどす。
-- TOWN-REALMAP-001: 地図どおりの街（約 35,500 けん）は、近くのますが届いた時に、そのますの四角の表（Boxes）を読んで、ますの表に足す
local boxGrid: any = nil
local realParent: { [string]: Instance } = {} -- [建物の id] = 部品の入れ物（ます・名所のフォルダ）

local function readBoxes(text: string)
	local ok, raw = pcall(HttpService.JSONDecode, HttpService, text)
	local list = {}
	for _, item in ipairs(if ok and type(raw) == "table" then raw else {}) do
		if type(item) == "table" and type(item.id) == "string" and type(item.b) == "table" then
			local boxes = {}
			for _, q in ipairs(item.b) do
				if type(q) == "table" and (#q == 6 or #q == 8) then
					table.insert(boxes, { center = Vector3.new(q[1], q[2], q[3]), hx = q[4], hz = q[5], top = q[6], ax = if #q == 8 then Vector3.new(q[7], 0, q[8]) else nil })
				end
			end
			if #boxes > 0 then
				table.insert(list, { id = item.id, center = boxes[1].center, boxes = boxes })
			end
		end
	end
	return list
end

local function watchRealCity(city: Instance)
	boxList = {}
	boxGrid = TownSmashGeom.newGrid(200)
	local known = {}
	local function read(holder: Instance)
		local v = holder:WaitForChild("Boxes", 20)
		if not (v and v:IsA("StringValue")) then
			return
		end
		for _, item in ipairs(readBoxes(v.Value)) do
			realParent[item.id] = holder -- ますは離れると消え、もどると新しくなる
			if not known[item.id] then
				known[item.id] = true
				TownSmashGeom.addToGrid(boxGrid, item, item.boxes)
			end
		end
	end
	local cells = city:WaitForChild("Cells")
	cells.ChildAdded:Connect(read)
	for _, m in ipairs(cells:GetChildren()) do
		task.spawn(read, m)
	end
	task.spawn(read, city:WaitForChild("Landmarks"))
	task.spawn(function() -- 別エリア（太宰府・モールなど）も同じ表を持つ
		local areas = Workspace:WaitForChild("RealAreas", 60)
		if areas then
			areas.ChildAdded:Connect(read)
			for _, m in ipairs(areas:GetChildren()) do
				task.spawn(read, m)
			end
		end
	end)
end

-- pos から r までにかかる建物（今までの街では全部の表）
local function boxesNear(pos: Vector3, r: number)
	return if boxGrid then TownSmashGeom.near(boxGrid, pos, r) else boxList :: any
end

local function loadBoxes(state: Instance)
	if ReplicatedStorage:FindFirstChild("RealCityDown") then
		watchRealCity(Workspace:WaitForChild("Fukuoka"))
		return
	end
	local v = state:WaitForChild("Boxes", 30)
	if not (v and v:IsA("StringValue")) then
		return
	end
	boxList = readBoxes(v.Value)
end

-- 建物の見た目の部品（サーバーが属性 SmashId を付けた物。夜の窓は入れない）
local function partsOf(id: string): { BasePart }
	if boxGrid then
		local list = {}
		local holder = realParent[id]
		for _, p in ipairs(if holder then holder:GetDescendants() else {}) do
			-- こわれている部品（透明）と、名所の当たりだけの箱は入れない
			if p:IsA("BasePart") and p.Transparency < 1 and (p.Name == id or p:GetAttribute("B") == id or p:GetAttribute("TownId") == id) then
				table.insert(list, p)
			end
		end
		return list
	end
	local function scan()
		local map = {}
		local world = Workspace:FindFirstChild("SmashWorld")
		local town = world and world:FindFirstChild("FukuokaTown")
		if town then
			for _, d in ipairs(town:GetDescendants()) do
				if d:IsA("BasePart") then
					local sid = d:GetAttribute("SmashId")
					if typeof(sid) == "string" and string.find(d.Name, "^Night_") == nil then
						map[sid] = map[sid] or {}
						table.insert(map[sid], d)
					end
				end
			end
		end
		partsById = map
	end
	if not partsById then
		scan()
	end
	local list = (partsById :: any)[id]
	if list then
		for _, p in ipairs(list) do
			if not p.Parent then
				scan() -- 消えた部品がある（作り直された）ので、さがし直す
				return (partsById :: any)[id] or {}
			end
		end
	end
	return list or {}
end

local function isDownHere(item): boolean
	if predicted[item.id] then
		return true
	end
	return smashState ~= nil and (smashState :: Instance):GetAttribute("b_" .. item.id) ~= nil
end

-- SMASH-CHAIN-001: 先読みで吹っ飛ばすビルの前に、次のビルがあるか（サーバーの TownSmashService.pickNext と同じ式・TownSmashGeom.chainNext）。
-- あれば、そこまでの距離。見た目だけ（次のビルを吹っ飛ばすのはサーバーの知らせ）。自分が体験中・体験の子のそばなら nil
local function tryPositions(): { Vector3 }
	local list = {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other:GetAttribute("GiantTry") ~= nil then
			local hrp = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then
				table.insert(list, hrp.Position)
			end
		end
	end
	return list
end
local function nearTryBoxes(boxes, tries: { Vector3 }): boolean
	local scale = math.max(TownScale.S, 1) / 13
	local clear = (CH.TRY_CLEAR or 600) * scale
	for _, p in ipairs(tries) do
		for _, q in ipairs(boxes) do
			if TownSmashGeom.toEdge(q, p).Magnitude < clear then
				return true
			end
		end
	end
	return false
end

chainRun = function(item, look: Vector3): number?
	if not (type(CH) == "table" and CH.ENABLED == true and CH.BUILDING == true and boxList) or player:GetAttribute("GiantTry") ~= nil then
		return nil
	end
	local tries = tryPositions()
	local range = CH.RANGE * math.max(TownScale.S, 1) / 13
	local far = 0
	for _, q in ipairs(item.boxes) do
		far = math.max(far, (q.center - item.center).Magnitude + math.sqrt(q.hx * q.hx + q.hz * q.hz))
	end
	local nextItem, gap = TownSmashGeom.chainNext(boxesNear(item.center, range + far), function(x)
		return x.boxes
	end, function(x)
		return x == item or isDownHere(x) or (#tries > 0 and nearTryBoxes(x.boxes, tries))
	end, item.boxes, item.center, look, range, CH.ANGLE)
	return if nextItem then gap else nil
end

local function predictDown(item, look: Vector3)
	local id = item.id
	local parts = partsOf(id)
	if #parts == 0 then
		return
	end
	local clones = {}
	local saved = {}
	for _, p in ipairs(parts) do
		local c = p:Clone()
		c.Transparency = 0
		for _, d in ipairs(c:GetChildren()) do
			if not d:IsA("SurfaceAppearance") then
				d:Destroy()
			end
		end
		table.insert(clones, c)
		saved[p] = p.Transparency
		p.Transparency = 1 -- 自分の画面だけ先に消す（サーバーもすぐ消す）
	end
	local at = os.clock()
	predicted[id] = { at = at, saved = saved }
	clearLabel(id)
	fly(clones, CFrame.new(item.center), look, true, chainRun(item, look)) -- SMASH-CHAIN-001: なぐった本人の画面でも、次のビルへまっすぐ飛ぶ
	task.delay(P.CONFIRM, function()
		local entry = predicted[id]
		if entry and entry.at == at then
			predicted[id] = nil
			-- サーバーが吹っ飛ばさなかった（受け付けられなかった）。本物がこわれていなければ、見た目をもどす
			if not (smashState and (smashState :: Instance):GetAttribute("b_" .. id) ~= nil) then
				for p, t in pairs(entry.saved) do
					if p.Parent then
						p.Transparency = t
					end
				end
			end
		end
	end)
end

-- SmashHud が技を送った直後に呼ぶ（technique = 区分）。街のモンコンを着けているときだけ
-- ONBOARD-SEE-001: 建物の見た目の部品（はじめての体験の輪のビルを光らせる GiantTryUI が使う。まだ届いていなければ空）
function TownSmash.partsOf(id: string): { BasePart }
	local list = partsOf(id)
	if #list == 0 then
		partsById = nil -- 表を作った時にまだ届いていなかった部品かもしれない: 次によばれた時にさがし直す（よぶ側は 0.5 秒おき・見つかるまでだけ）
	end
	return list
end

function TownSmash.predict(technique: string)
	if not (P.ENABLED and S and S.ENABLED == true and boxList) then
		return
	end
	local windup = C.WINDUP[technique]
	if windup == nil or C.REACH[technique] == nil or player:GetAttribute("StreetReady") ~= true then
		return
	end
	task.delay(windup, function()
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not (char and hrp and hrp:IsA("BasePart")) or player:GetAttribute("StreetReady") ~= true or not Arena.inTown(hrp.Position) then
			return
		end
		local look = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
		look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
		local body = char:GetScale()
		local reach = C.REACH[technique] * S.BUILDING_REACH_RATIO * body
		-- ONBOARD-AIM-001: はじめての体験の間（属性 GiantTry）は、サーバー（TownSmashService.findBuilding）と同じく
		-- 向きを見ず、とどく距離を ASSIST.REACH 倍にする（先読みとサーバーで選ぶ建物がずれないように・Codex #391 P2）
		local facing = S.FACING_DOT
		local A = Config.ONBOARD and Config.ONBOARD.GIANT and Config.ONBOARD.GIANT.ASSIST
		local assist = type(A) == "table" and A.ENABLED == true and player:GetAttribute("GiantTry") == true
		if assist then
			reach *= math.clamp(tonumber(A.REACH) or 1, 1, 3)
			facing = -1
		end
		local item = TownSmashGeom.pick(boxesNear(hrp.Position, reach), function(x)
			return x.boxes
		end, isDownHere, hrp.Position, look, reach, body, facing)
		if not item then
			return
		end
		if assist then
			local c = item.center or (item.boxes[1] and item.boxes[1].center)
			local to = c and Vector3.new(c.X - hrp.Position.X, 0, c.Z - hrp.Position.Z)
			if to and to.Magnitude > 0.01 then
				look = to.Unit -- 吹っ飛ぶ向きは、体から建物へ（サーバーと同じ）
			end
		end
		-- サーバーと同じ決まり: 13 倍（BodyScale > 1・大きくなる途中でない）は 1 発、1 倍は「あと 1 回」のとき
		local scale = player:GetAttribute("BodyScale")
		local giant = S.GIANT_ONE_HIT == true and typeof(scale) == "number" and scale > 1 and player:GetAttribute("BodySizing") ~= true
		local now = os.clock()
		local h = hpLeft[item.id]
		local left = if h and now - h.at <= S.RESET then h.left else S.BUILDING_HITS
		if giant or left <= 1 then
			predictDown(item, look)
		else
			predictedHit[item.id] = now
			flash(partsOf(item.id))
		end
	end)
end

-- ---- 消えている乗り物 ------------------------------------------------------------------------------------------
local function watchState(state: Instance)
	local shown: { [string]: boolean } = {}
	local function refresh()
		local keys = {}
		for name in pairs(state:GetAttributes()) do
			if string.sub(name, 1, 2) == "v_" then
				keys[string.sub(name, 3)] = true
			end
		end
		-- 新しく消えた乗り物は、吹っ飛ぶ動きの写しをとるまで少し待ってから消す（townDown より属性が先に届いたとき）
		local newOnes = false
		for k in pairs(keys) do
			if not shown[k] then
				newOnes = true
			end
		end
		shown = keys
		if newOnes then
			task.delay(0.1, function()
				if shown == keys then
					TownTraffic.setHidden(keys)
				end
			end)
		else
			TownTraffic.setHidden(keys)
		end
	end
	state.AttributeChanged:Connect(refresh)
	refresh()
end

function TownSmash.init()
	if not (S and S.ENABLED == true) then
		return
	end
	Remotes.CombatEvent.OnClientEvent:Connect(function(event, data)
		if event == "townSwing" then
			onSwing(data)
		elseif event == "townHit" then
			if type(data) == "table" and typeof(data.id) == "string" and typeof(data.left) == "number" then
				hpLeft[data.id] = { left = data.left, at = os.clock() }
				local skipFlash = predictedHit[data.id] ~= nil and os.clock() - predictedHit[data.id] <= P.HIT_FLASH_SKIP
				predictedHit[data.id] = nil
				if type(data.parts) == "table" and not skipFlash then
					local parts = {}
					for _, p in ipairs(data.parts) do
						if typeof(p) == "Instance" and p:IsA("BasePart") and string.find(p.Name, "^Night_") == nil then
							table.insert(parts, p)
						end
					end
					if #parts > 0 then
						flash(parts)
					end
				end
				if typeof(data.position) == "Vector3" then
					showLeft(data.id, data.position, data.left, typeof(data.total) == "number" and data.total or S.BUILDING_HITS)
				end
			end
		elseif event == "townDown" then
			onDown(data)
		end
	end)
	task.spawn(function()
		local state = ReplicatedStorage:WaitForChild("TownSmashState", 30)
		if state then
			smashState = state
			watchState(state)
			loadBoxes(state)
		end
	end)
end

return TownSmash
