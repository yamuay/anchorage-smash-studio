--!strict
-- TOWN-REAL1X-001: できた 1/13 の街を、街の原点（ジムの扉の中心・高さ 0）を中心に TownScale.S 倍にする。
-- 1. 広げると 1 辺が 2048 studs をこえる箱（陸・水・海の底・外のかべ・長い道など）を、先に TILE の長さのタイルに切る
-- 2. Model:ScaleTo で、部品の大きさと位置・メッシュ・アタッチメント・溶接・光などをまとめて広げる
-- メッシュ（MeshPart）は切れないので、こえる物は名前を Output に出す（広げたあと 2048 で止まる）
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TownScale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TownScale"))

local TownScaler = {}

local LIMIT = 2048

-- 1 つの箱を、各辺が tile 以下になるように切る。切ったら元の部品は消す。戻り値: 切ってできた数（切らなければ 0）
local function splitPart(part: BasePart, tile: number): number
	local size = part.Size
	local nx = math.max(1, math.ceil(size.X / tile))
	local ny = math.max(1, math.ceil(size.Y / tile))
	local nz = math.max(1, math.ceil(size.Z / tile))
	if part:IsA("WedgePart") then
		-- くさびは X（横）だけで切る（Y と Z で切ると坂の形が変わる）
		ny, nz = 1, 1
	end
	if nx * ny * nz <= 1 then
		return 0
	end
	local piece = Vector3.new(size.X / nx, size.Y / ny, size.Z / nz)
	local parent = part.Parent
	local made = 0
	for ix = 1, nx do
		for iy = 1, ny do
			for iz = 1, nz do
				local offset = Vector3.new(
					(ix - 0.5) * piece.X - size.X / 2,
					(iy - 0.5) * piece.Y - size.Y / 2,
					(iz - 0.5) * piece.Z - size.Z / 2
				)
				local p = part:Clone()
				p.Size = piece
				p.CFrame = part.CFrame * CFrame.new(offset)
				p.Parent = parent
				made += 1
			end
		end
	end
	part:Destroy()
	return made
end

-- root の中の、広げると上限をこえる部品を切る。戻り値: { split = 切った元の数, pieces = できた数, meshes = こえるメッシュの名前 }
function TownScaler.splitBig(root: Instance, s: number, tile: number)
	local report = { split = 0, pieces = 0, meshes = {} :: { string }, big = {} :: { any } }
	local list = {}
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			local m = math.max(d.Size.X, d.Size.Y, d.Size.Z)
			if m * s > LIMIT then
				table.insert(list, d)
			end
		end
	end
	for _, d in ipairs(list) do
		local box = (d.ClassName == "Part" and (d :: Part).Shape == Enum.PartType.Block) or d:IsA("WedgePart")
		if box then
			local n = splitPart(d, tile)
			if n > 0 then
				report.split += 1
				report.pieces += n
			end
		elseif d:IsA("MeshPart") and not d.CanCollide then
			-- 見た目だけのメッシュ（地区の地面など）: 広げたあとに、SpecialMesh の Scale で大きさを出す（MeshPart は 2048 で止まるため）
			table.insert(report.big, {
				part = d,
				name = d.Name,
				parent = d.Parent,
				cf = d.CFrame,
				size = d.Size,
			})
		elseif #report.meshes < 40 then
			table.insert(report.meshes, d:GetFullName() .. string.format(" (%.0f)", math.max(d.Size.X, d.Size.Y, d.Size.Z)))
		end
	end
	return report
end

-- 見た目だけの MeshPart → 同じメッシュを SpecialMesh で target の大きさに出す Part（2048 studs をこえられる）。
-- 色は SurfaceAppearance の ColorMap（なければ TextureID）を使う。法線などの画像は使えない（平らな地面なので見た目はほぼ同じ）
local function bigMesh(src: MeshPart, target: Vector3): Part?
	local native = src.MeshSize
	if native.X <= 0 or native.Y <= 0 or native.Z <= 0 then
		return nil
	end
	local part = Instance.new("Part")
	part.Name = src.Name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = src.CastShadow
	part.Transparency = src.Transparency
	part.Color = src.Color
	part.Material = src.Material
	part.Size = Vector3.new(math.min(target.X, LIMIT), math.min(target.Y, LIMIT), math.min(target.Z, LIMIT))
	for name, value in pairs(src:GetAttributes()) do
		part:SetAttribute(name, value)
	end
	part:SetAttribute("TownScaleMesh", true)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = src.MeshId
	local function colorOf(sa: Instance?): string?
		if not sa then
			return nil
		end
		local ok, uri = pcall(function()
			local c = (sa :: any).ColorMapContent
			return if typeof(c) == "Content" then c.Uri else (sa :: any).ColorMap
		end)
		if ok and type(uri) == "string" and uri ~= "" then
			return uri
		end
		return nil
	end
	local texture = colorOf(src:FindFirstChildOfClass("SurfaceAppearance"))
	if not texture then
		-- 街に置くときに画像が外れていたら、見本（ReplicatedStorage.Assets）の同じ名前のメッシュから読む
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local same = assets and assets:FindFirstChild(src.Name, true)
		texture = colorOf(same and same:FindFirstChildOfClass("SurfaceAppearance"))
	end
	texture = texture or src.TextureID
	mesh.TextureId = texture
	mesh.Scale = Vector3.new(target.X / native.X, target.Y / native.Y, target.Z / native.Z)
	mesh.Parent = part
	return part
end

-- 子どもたちを、(ox, 0, oz) を中心に s 倍にする（root が Model なら root ごと・Folder なら一時の Model に入れて）
function TownScaler.scale(root: Instance, ox: number, oz: number, s: number)
	if s == 1 then
		return
	end
	local pivot = CFrame.new(ox, 0, oz)
	if root:IsA("Model") then
		root.WorldPivot = pivot
		root:ScaleTo(root:GetScale() * s)
		return
	end
	local temp = Instance.new("Model")
	temp.Name = "TownScaleTemp"
	local kids = root:GetChildren()
	for _, c in ipairs(kids) do
		c.Parent = temp
	end
	temp.WorldPivot = pivot
	temp:ScaleTo(s)
	for _, c in ipairs(kids) do
		c.Parent = root
	end
	temp:Destroy()
end

-- 街の Model をまるごと広げる（切ってから広げる）。戻り値: 切った数などの報告
function TownScaler.apply(model: Model, ox: number, oz: number)
	local s = TownScale.S
	if s == 1 then
		return nil
	end
	local report = TownScaler.splitBig(model, s, TownScale.TILE)
	-- 大きすぎる見た目のメッシュは、いったん外して、広げたあとに作り直す
	for _, b in ipairs(report.big) do
		b.part.Parent = nil
	end
	TownScaler.scale(model, ox, oz, s)
	for _, b in ipairs(report.big) do
		local carrier = bigMesh(b.part, b.size * s)
		if carrier then
			local p = b.cf.Position
			carrier.CFrame = b.cf.Rotation + Vector3.new(ox + (p.X - ox) * s, p.Y * s, oz + (p.Z - oz) * s)
			carrier.Parent = b.parent
		end
		b.part:Destroy()
	end
	if #report.meshes > 0 then
		warn(("[TownScaler] %d 個のメッシュは %d 倍で %d studs をこえる: %s"):format(#report.meshes, s, LIMIT, table.concat(report.meshes, ", ")))
	end
	return report
end

-- 世界の位置（1/13 の街の数字で置いた位置）→ 広げたあとの位置
-- Codex PR #340 P1: 高さだけを 1/13 の街の値にもどす（水と水の底など）。横の広さは S 倍のまま。
-- 街は高さ 0 を中心に広げたので、高さと厚みを s で割れば、もとの高さになる（切った箱も、同じ名前のまま 1 つずつ直す）。
-- exact = 名前が同じ物・prefix = 名前がこれで始まる物。戻り値: 直した部品の数
function TownScaler.keepHeight(root: Instance, s: number, exact: { string }, prefix: { string }): number
	local names: { [string]: boolean } = {}
	for _, n in exact do
		names[n] = true
	end
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			local hit = names[d.Name] == true
			if not hit then
				for _, p in prefix do
					if string.sub(d.Name, 1, #p) == p then
						hit = true
						break
					end
				end
			end
			if hit then
				local cf = d.CFrame
				d.Size = Vector3.new(d.Size.X, d.Size.Y / s, d.Size.Z)
				d.CFrame = cf + Vector3.new(0, cf.Position.Y / s - cf.Position.Y, 0)
				n += 1
			end
		end
	end
	return n
end

-- TOWN-REAL1X-002: 部品のまとまりを、base（足もとの点）を中心に f 倍にする（大きさと、base からの位置）。
-- SpecialMesh（大きなメッシュの代わりの入れ物）の Scale も f 倍
local function shrinkAround(parts: { BasePart }, base: Vector3, f: number)
	for _, p in parts do
		local cf = p.CFrame
		p.Size *= f
		p.CFrame = cf.Rotation + (base + (cf.Position - base) * f)
		local mesh = p:FindFirstChildOfClass("SpecialMesh")
		if mesh then
			mesh.Scale *= f
		end
	end
end

-- TOWN-SIZE-001: 部品のいちばん下の高さ（回っている部品も、世界の上下の向きで測る）
local function bottomOf(p: BasePart): number
	local cf, s = p.CFrame, p.Size
	local e = math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z
	return p.Position.Y - e / 2
end

local function matches(name: string, patterns: { string }): boolean
	for _, pat in patterns do
		if string.find(name, pat) then
			return true
		end
	end
	return false
end

-- TOWN-REAL1X-002: 13 倍にすると大きすぎる人の大きさの物（屋台など）を、もとの大きさ × factor にもどす（Config REAL1X.PROPS）。
-- groups の順に、anchor に名前が合う部品を 1 つずつ見て、その足もと（四角の下のまん中）を中心に、
-- anchor の横の四角（1.4 倍に広げた中）にある with に合う部品といっしょに小さくする。1 つの部品は 1 回だけ。戻り値: 小さくしたまとまりの数
function TownScaler.fitProps(root: Instance, s: number, factor: number, groups: { any }): number
	local all: { BasePart } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(all, d)
		end
	end
	local done: { [BasePart]: boolean } = {}
	local f = factor / s
	local count = 0
	for _, g in groups do
		local made: { { base: Vector3, list: { BasePart } } } = {}
		for _, a in all do
			if done[a] or not string.find(a.Name, g.anchor) then
				continue
			end
			local cf, size = a.CFrame, a.Size
			local base = Vector3.new(cf.Position.X, cf.Position.Y - size.Y / 2, cf.Position.Z)
			local half = Vector3.new(size.X, 0, size.Z) * 0.7 -- 1.4 倍の四角の半分
			local list = { a }
			done[a] = true
			for _, p in all do
				if not done[p] and matches(p.Name, g.with) and not string.find(p.Name, g.anchor) then -- となりの屋台の本体は入れない
					local rel = cf:PointToObjectSpace(p.Position)
					if math.abs(rel.X) <= half.X + 2 and math.abs(rel.Z) <= half.Z + 2 then
						table.insert(list, p)
						done[p] = true
					end
				end
			end
			shrinkAround(list, base, f)
			table.insert(made, { base = base, list = list })
			count += 1
		end
		if g.pack then
			TownScaler.packRows(made, g.pack.link, g.pack.k)
		end
	end
	return count
end

-- YATAI-SCALE-002（Ryota 2026-12-14「屋台が小さいです。他の建物と同じスケールにしてください」）: 小さくした屋台は 13 倍の間かく
-- （中洲で約 84 studs = 23.5 m）のまま広い道にぽつんと並び、まわりとくらべて小さく見えた。となりどうしが link（studs）より
-- 近いまとまりを 1 つの列として、列のまん中へ、間かくを k 倍につめる（実物の屋台通りのように肩を並べる）。
-- items = fitProps の { base, list }（list の部品をまとめて動かす）
function TownScaler.packRows(items: { any }, link: number, k: number)
	local n = #items
	if n < 2 then
		return
	end
	local group: { number } = {}
	for i = 1, n do
		group[i] = i
	end
	local function root(i: number): number
		while group[i] ~= i do
			i = group[i]
		end
		return i
	end
	for i = 1, n do
		for j = i + 1, n do
			local d = items[i].base - items[j].base
			if Vector3.new(d.X, 0, d.Z).Magnitude <= link then
				group[root(j)] = root(i)
			end
		end
	end
	local sums: { [number]: Vector3 } = {}
	local counts: { [number]: number } = {}
	for i = 1, n do
		local r = root(i)
		sums[r] = (sums[r] or Vector3.zero) + items[i].base
		counts[r] = (counts[r] or 0) + 1
	end
	for i = 1, n do
		local r = root(i)
		if counts[r] < 2 then
			continue
		end
		local center = sums[r] / counts[r]
		local b = items[i].base
		local to = center + (b - center) * k
		local move = Vector3.new(to.X - b.X, 0, to.Z - b.Z)
		for _, p in items[i].list do
			p.CFrame += move
		end
	end
end

-- TOWN-SIZE-001: 大きさを実物にそろえる（Config REAL1X.FIT）。どれも 13 倍に広げたあとに 1 回だけ呼ぶ。
-- groups = { { anchor, with, f } }: anchor に名前が合う部品のまわりの with の部品を、足もと（anchor の下のまん中・高さはまとまりのいちばん下）を中心に f 倍（fitProps と同じ集め方）。
-- 戻り値: f 倍にしたまとまりの数
function TownScaler.fitGroups(root: Instance, groups: { any }): number
	local all: { BasePart } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(all, d)
		end
	end
	local done: { [BasePart]: boolean } = {}
	local count = 0
	for _, g in groups do
		for _, a in all do
			if done[a] or not string.find(a.Name, g.anchor) then
				continue
			end
			local cf, size = a.CFrame, a.Size
			local base = Vector3.new(cf.Position.X, cf.Position.Y - size.Y / 2, cf.Position.Z)
			local half = Vector3.new(size.X, 0, size.Z) * 0.7
			local list = { a }
			done[a] = true
			for _, p in all do
				if not done[p] and matches(p.Name, g.with or {}) and not string.find(p.Name, g.anchor) then
					local rel = cf:PointToObjectSpace(p.Position)
					if math.abs(rel.X) <= half.X + 2 and math.abs(rel.Z) <= half.Z + 2 then
						table.insert(list, p)
						done[p] = true
					end
				end
			end
			-- 足もとは、まとまりのいちばん下（行事の舁き山は、見た目のメッシュが脚の上にのっている。メッシュの下を中心にすると脚が地面から浮いた）
			local low = base.Y
			for _, p in list do
				low = math.min(low, bottomOf(p))
			end
			shrinkAround(list, Vector3.new(base.X, low, base.Z), g.f)
			count += 1
		end
	end
	return count
end

-- TOWN-SIZE-001: 名前が合う Model を、その基準点（くり返し部品は足もとのまん中）を中心に f 倍。
-- with があれば、Model の外にある、名前が合い中心が Model の横の四角（ゆとり 2 studs）の中の部品（柳の見えない幹の当たりなど）も、
-- 同じ基準点を中心に f 倍（Codex P2 PR #359: 見た目だけ小さくなり、当たりが大きいまま残った）。戻り値: 数
function TownScaler.fitModels(root: Instance, rules: { any }): number
	local loose: { BasePart }? = nil -- with に使う部品の候補（はじめて要るときに 1 回だけ集める）
	local done: { [BasePart]: boolean } = {}
	local count = 0
	for _, d in root:GetDescendants() do
		if d:IsA("Model") then
			for _, r in rules do
				if string.find(d.Name, r.name) then
					local extra: { BasePart } = {}
					if r.with then
						if not loose then
							local list: { BasePart } = {}
							for _, q in root:GetDescendants() do
								if q:IsA("BasePart") then
									table.insert(list, q)
								end
							end
							loose = list
						end
						local cf, size = d:GetBoundingBox()
						for _, p in loose :: { BasePart } do
							if not done[p] and matches(p.Name, r.with) and not p:IsDescendantOf(d) then
								local rel = cf:PointToObjectSpace(p.Position)
								if math.abs(rel.X) <= size.X / 2 + 2 and math.abs(rel.Z) <= size.Z / 2 + 2 then
									table.insert(extra, p)
									done[p] = true
								end
							end
						end
					end
					local base = d:GetPivot().Position
					d:ScaleTo(d:GetScale() * r.f)
					shrinkAround(extra, base, r.f)
					count += 1
					break
				end
			end
		end
	end
	return count
end

-- TOWN-SIZE-001: 名前が合う部品の高さだけ f 倍（長い柵・らんかん）。names（または name）に合う部品を、親のフォルダごとに
-- まとめて、その中のいちばん下の高さを足もとにする（手すりの上の横木と柱が同じ地面を使う・Codex P2 PR #359）。戻り値: 数
function TownScaler.fitHeights(root: Instance, rules: { any }): number
	local count = 0
	for _, r in rules do
		local names: { string } = r.names or { r.name }
		local byParent: { [Instance]: { BasePart } } = {}
		local floorOf: { [Instance]: number } = {}
		for _, d in root:GetDescendants() do
			if d:IsA("BasePart") and d.Parent and matches(d.Name, names) then
				local par = d.Parent :: Instance
				local list = byParent[par]
				if not list then
					list = {}
					byParent[par] = list
					floorOf[par] = math.huge
				end
				table.insert(list, d)
				floorOf[par] = math.min(floorOf[par], bottomOf(d))
			end
		end
		for par, list in byParent do
			local floor = floorOf[par]
			for _, p in list do
				local cf = p.CFrame
				p.Size = Vector3.new(p.Size.X, p.Size.Y * r.f, p.Size.Z)
				p.CFrame = cf + Vector3.new(0, floor + (cf.Position.Y - floor) * r.f - cf.Position.Y, 0)
				count += 1
			end
		end
	end
	return count
end

-- TOWN-SIZE-001: こわせる建物（defs = Town13SmashLayout の buildings）を、きまり（rules = { id, f, with }）の f 倍にする。
-- 建物の部品 = 名前が Brk_<id>（_Glass などのつづきも）・Night_Brk_<id>・Town13_<id>・属性 TownId = id・Model Brk_<id> の中、と
-- with に合い中心が四角（ゆとり margin）の中にある部品。toWorld(def) = 四角の足もとのまん中（世界）と、世界の四角の半分の幅 hx・hz。
-- 戻り値: { [id] = f }
function TownScaler.fitBuildings(root: Instance, defs: { any }, rules: { any }, toWorld: (any) -> (Vector3, number, number), margin: number): { [string]: number }
	local ruleOf: { [string]: any } = {}
	for _, d in defs do
		for _, r in rules do
			if string.find(d.id, r.id) then
				ruleOf[d.id] = r
				break
			end
		end
	end
	local parts: { [string]: { BasePart } } = {}
	local seen: { [BasePart]: boolean } = {}
	local function idOf(p: BasePart): string?
		local id = p:GetAttribute("TownId")
		if type(id) == "string" and ruleOf[id] then
			return id
		end
		-- 名前から（Brk_dh01_Glass → dh01 のように、うしろの _ のつづきを外しながら）
		local function fromName(name: string): string?
			local n = string.gsub(name, "^Night_", "")
			local a = string.match(n, "^Brk_(.+)$") or string.match(n, "^Town13_(.+)$")
			while a and not ruleOf[a] do
				a = string.match(a, "^(.+)_[^_]+$")
			end
			return a
		end
		local a = fromName(p.Name)
		if a then
			return a
		end
		-- 入れ物の Model（Visual.Breakables.Brk_hk01 など）から
		local m = p:FindFirstAncestorWhichIsA("Model")
		while m do
			a = fromName(m.Name)
			if a then
				return a
			end
			m = m.Parent and m.Parent:FindFirstAncestorWhichIsA("Model")
		end
		return nil
	end
	local all: { BasePart } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(all, d)
			local id = idOf(d)
			if id then
				parts[id] = parts[id] or {}
				table.insert(parts[id], d)
				seen[d] = true
			end
		end
	end
	local out: { [string]: number } = {}
	for _, d in defs do
		local r = ruleOf[d.id]
		if not r then
			continue
		end
		local base, hx, hz = toWorld(d)
		local list = parts[d.id] or {}
		if r.with then
			for _, p in all do
				if not seen[p] and matches(p.Name, r.with) then
					local pos = p.Position
					if math.abs(pos.X - base.X) <= hx + margin and math.abs(pos.Z - base.Z) <= hz + margin then
						table.insert(list, p)
						seen[p] = true
					end
				end
			end
		end
		if #list > 0 then
			shrinkAround(list, base, r.f)
			out[d.id] = r.f
		end
	end
	return out
end

-- TOWN-REAL1X-002: 入れ物の中の部品を全部、base を中心に f 倍にする（写真の台）
function TownScaler.shrinkFolder(folder: Instance, base: Vector3, f: number)
	local list: { BasePart } = {}
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	shrinkAround(list, base, f)
end

function TownScaler.point(p: Vector3, ox: number, oz: number): Vector3
	local s = TownScale.S
	return Vector3.new(ox + (p.X - ox) * s, p.Y * s, oz + (p.Z - oz) * s)
end

return TownScaler
