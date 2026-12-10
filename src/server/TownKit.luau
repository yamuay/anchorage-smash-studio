-- TOWN-001: 福岡の街の部品（箱・円柱・玉・板・屋根・木・鳥居・看板）。見た目と当たりだけ（ゲームの状態には触らない）。
-- 座標は「街の座標」: x = 扉を出て右（+）・左（-）、z = 扉から前へ（+）、y = 高さ。単位は studs。
--   Roblox の位置 = (ox + x, y, oz - z)。ox・oz は扉の前の広場の基準点（FukuokaTown が GymPlan から決める）。
-- モバイル配慮: すべて Anchored・CanTouch なし。影は既定でなし（opts.shadow = true のものだけ）。飾りは当たりなし（CanQuery も切る）。
-- K.meshMode = true（Blender で作った見た目のメッシュがあるとき）: ここで作る部品は「当たり」だけになる。
--   当たりありの部品は透明にして残し、当たりなしの飾りは作らない。opts.keep = true の部品（地面・水・看板など）だけ、そのまま見せる。
local TownKit = {}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Map = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Town13Map"))

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
TownKit.rgb = rgb

-- 木の種類ごとの色と形（crown = 葉の玉の直径・trunk = 幹の高さ）
local TREES = {
	round = { crown = rgb(96, 168, 88), size = 4.2, trunk = 2.4 },
	dark = { crown = rgb(58, 122, 72), size = 5, trunk = 2 },
	plum = { crown = rgb(244, 170, 196), size = 3.2, trunk = 2 }, -- うめ
	white = { crown = rgb(250, 240, 244), size = 3.2, trunk = 2 }, -- しろい うめ
	sakura = { crown = rgb(250, 200, 214), size = 4.4, trunk = 2.4 }, -- さくら
	maple = { crown = rgb(226, 96, 52), size = 3.6, trunk = 2 }, -- もみじ
	maple2 = { crown = rgb(240, 160, 50), size = 3.4, trunk = 2 },
}
local TRUNK = rgb(122, 92, 66)

function TownKit.new(ox: number, oz: number)
	local K = {}
	K.meshMode = false

	-- 街の座標 → Roblox の位置。TOWN-RELAYOUT: 地区ごとに地図どおりの場所へ動かす（Shared/Town13Map。ジム・広場・港は動かさない）
	function K.w(x: number, y: number, z: number): Vector3
		local sx, sz = Map.shift(x, z)
		return Vector3.new(ox + sx, y, oz - sz)
	end
	-- もう動かしたあとの座標（Town13Map.shiftLine の点）→ Roblox の位置
	function K.wr(x: number, y: number, z: number): Vector3
		return Vector3.new(ox + x, y, oz - z)
	end
	local baseW = K.w

	function K.folder(parent: Instance, name: string): Folder
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
		return f
	end

	local function finish(part: BasePart, parent: Instance, name: string, color: Color3, o: any?)
		part.Name = name
		part.Anchored = true
		part.CanTouch = false
		local collide = not (o and o.collide == false)
		part.CanCollide = collide
		if not collide then
			part.CanQuery = false -- 飾りはレイにも当てない（軽くする）
		end
		part.CastShadow = (o ~= nil and o.shadow == true)
		part.Color = color
		part.Material = (o and o.mat) or Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if o and o.trans then
			part.Transparency = o.trans
		end
		if o and o.refl then
			part.Reflectance = o.refl
		end
		if K.meshMode and not (o and o.keep) then
			if not collide then
				part:Destroy() -- 飾りはメッシュの側にある
				return nil
			end
			part.Transparency = 1 -- 当たりだけ残す
			part.CastShadow = false
		end
		part.Parent = parent
		return part
	end
	K.finish = finish

	-- 軸に平行な箱。o.yaw（度）で中心のまわりに回せる。o.raw = true なら、もう動かしたあとの座標（K.wr・切らない）
	function K.box(parent, name, x0, x1, y0, y1, z0, z1, color, o)
		-- TOWN-RELAYOUT: 地区のさかいをまたぐ箱（地面・道の板・川）は、地区ごとに切って別々に動かす。
		-- 区画のモジュールが K.w をずらしているあいだ（太宰府・大濠）は切らない（その中だけの物なので）
		local raw = o ~= nil and o.raw == true
		if not raw and K.w == baseW and Map.ENABLED and not (o and o.yaw) then
			local cells = Map.split(x0, x1, z0, z1)
			if #cells > 1 then
				local first = nil
				for _, c in ipairs(cells) do
					local p = K.box(parent, name, c[1], c[2], y0, y1, c[3], c[4], color, o)
					first = first or p
				end
				return first
			end
		end
		local part = Instance.new("Part")
		part.Size = Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0))
		local cf = CFrame.new((if raw then K.wr else K.w)((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
		if o and o.yaw then
			cf *= CFrame.Angles(0, math.rad(o.yaw), 0)
		end
		part.CFrame = cf
		return finish(part, parent, name, color, o)
	end

	-- 立った円柱（中心 x, z・高さ y0〜y1・直径 dia）
	function K.cyl(parent, name, x, z, y0, y1, dia, color, o)
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(math.abs(y1 - y0), dia, dia)
		part.CFrame = CFrame.new(K.w(x, (y0 + y1) / 2, z)) * CFrame.Angles(0, 0, math.pi / 2)
		return finish(part, parent, name, color, o)
	end

	-- 寝かせた円柱（a → b を結ぶ・直径 dia）。a・b は {x, y, z}
	function K.rod(parent, name, a, b, dia, color, o)
		local A, B = K.w(a[1], a[2], a[3]), K.w(b[1], b[2], b[3])
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new((B - A).Magnitude, dia, dia)
		part.CFrame = CFrame.lookAt((A + B) / 2, B) * CFrame.Angles(0, math.pi / 2, 0)
		return finish(part, parent, name, color, o)
	end

	-- 玉（当たりも玉の形）
	function K.ball(parent, name, x, y, z, dia, color, o)
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(dia, dia, dia)
		part.CFrame = CFrame.new(K.w(x, y, z))
		return finish(part, parent, name, color, o)
	end

	-- つぶれた玉（見た目だけ・当たりなし）。木の葉・丸い屋根など
	function K.blob(parent, name, x, y, z, sx, sy, sz, color, o)
		local part = Instance.new("Part")
		part.Size = Vector3.new(sx, sy, sz)
		part.CFrame = CFrame.new(K.w(x, y, z))
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
		local opts = o and table.clone(o) or {}
		opts.collide = false
		return finish(part, parent, name, color, opts)
	end

	-- 板（上の面が a → b を結ぶ）。坂・橋・階段に使う。a・b は {x, y, z}
	function K.plank(parent, name, a, b, width, thick, color, o)
		local A, B = K.w(a[1], a[2], a[3]), K.w(b[1], b[2], b[3])
		local part = Instance.new("Part")
		part.Size = Vector3.new(width, thick, (B - A).Magnitude)
		part.CFrame = CFrame.lookAt((A + B) / 2, B) * CFrame.new(0, -thick / 2, 0)
		return finish(part, parent, name, color, o)
	end

	-- 切妻の屋根（くさび 2 つ）。中心 x, z・軒の高さ y0・幅 w（x 方向）・奥行き d（z 方向）・高さ h。ridge = "x" なら棟が x 方向
	function K.gable(parent, name, x, z, y0, w, d, h, color, ridge, o)
		local c = K.w(x, y0 + h / 2, z)
		local opts = o and table.clone(o) or {}
		if opts.collide == nil then
			opts.collide = false -- 屋根は見た目だけ（下の箱が当たりを持つ）
		end
		local function wedge(n, size, cf)
			local part = Instance.new("WedgePart")
			part.Size = size
			part.CFrame = cf
			return finish(part, parent, name .. n, color, opts)
		end
		-- WedgePart は +Z 側が高い。高い側を棟（中心）へ向ける
		if ridge == "x" then
			wedge("_a", Vector3.new(w, h, d / 2), CFrame.new(c + Vector3.new(0, 0, -d / 4)))
			wedge("_b", Vector3.new(w, h, d / 2), CFrame.new(c + Vector3.new(0, 0, d / 4)) * CFrame.Angles(0, math.pi, 0))
		else
			wedge("_a", Vector3.new(d, h, w / 2), CFrame.new(c + Vector3.new(-w / 4, 0, 0)) * CFrame.Angles(0, math.pi / 2, 0))
			wedge("_b", Vector3.new(d, h, w / 2), CFrame.new(c + Vector3.new(w / 4, 0, 0)) * CFrame.Angles(0, -math.pi / 2, 0))
		end
	end

	-- 文字の看板（板の両面に同じ文字）。中心 x, y, z・幅 w・高さ h。o.yaw = 90 で x 方向から読む向き。
	-- o.gymSideOnly = true なら、ジムから来た人に見える面だけ（「ひだり・みぎ」の案内は裏から読むと逆になるため）
	function K.sign(parent, name, x, y, z, w, h, text, o)
		local bg = (o and o.bg) or rgb(255, 250, 236)
		local part = K.box(parent, name, x - w / 2, x + w / 2, y - h / 2, y + h / 2, z - 0.2, z + 0.2, bg, { collide = false, yaw = o and o.yaw, keep = true })
		local faces = { Enum.NormalId.Front, Enum.NormalId.Back }
		if o and o.gymSideOnly then
			faces = { Enum.NormalId.Back } -- +Z＝ジムの側を向く面
		end
		for _, face in ipairs(faces) do
			local gui = Instance.new("SurfaceGui")
			gui.Name = "Sign_" .. face.Name
			gui.Face = face
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = (o and o.pps) or 24
			gui.LightInfluence = 0
			gui.Parent = part
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Text = text
			label.TextColor3 = (o and o.fg) or rgb(40, 60, 90)
			label.Font = Enum.Font.GothamBold
			label.TextScaled = true
			label.TextWrapped = true
			label.Parent = gui
			local pad = Instance.new("UIPadding")
			pad.PaddingTop, pad.PaddingBottom = UDim.new(0.1, 0), UDim.new(0.1, 0)
			pad.PaddingLeft, pad.PaddingRight = UDim.new(0.04, 0), UDim.new(0.04, 0)
			pad.Parent = label
		end
		return part
	end

	-- 看板を 2 本の柱で立てる（下をくぐれる・柱は当たりなし）
	function K.signPost(parent, name, x, z, w, h, yTop, text, o)
		local yaw = o and o.yaw
		local dx, dz = w / 2 - 0.3, 0
		if yaw == 90 then
			dx, dz = 0, w / 2 - 0.3
		end
		local post = rgb(120, 96, 72)
		K.cyl(parent, name .. "_PostL", x - dx, z - dz, 0, yTop - h, 0.5, post, { collide = false, keep = true })
		K.cyl(parent, name .. "_PostR", x + dx, z + dz, 0, yTop - h, 0.5, post, { collide = false, keep = true })
		return K.sign(parent, name, x, yTop - h / 2, z, w, h, text, o)
	end

	-- 木（幹と葉の玉。幹だけ当たりあり＝すり抜けない。葉は見た目だけ）
	function K.tree(parent, x, z, kind, scale, y0)
		local t = TREES[kind] or TREES.round
		local s = scale or 1
		local base = y0 or 0
		K.cyl(parent, "TreeTrunk", x, z, base, base + t.trunk * s, 0.7 * s, TRUNK)
		K.blob(parent, "TreeCrown", x, base + (t.trunk + t.size * 0.35) * s, z, t.size * s, t.size * 0.85 * s, t.size * s, t.crown)
	end

	-- ヤシの木（幹と葉 2 枚）
	function K.palm(parent, x, z, height)
		K.cyl(parent, "PalmTrunk", x, z, 0, height, 0.6, rgb(170, 140, 100))
		K.box(parent, "PalmLeaf", x - 2.6, x + 2.6, height, height + 0.3, z - 0.6, z + 0.6, rgb(70, 160, 90), { collide = false })
		K.box(parent, "PalmLeaf", x - 0.6, x + 0.6, height + 0.1, height + 0.4, z - 2.6, z + 2.6, rgb(70, 160, 90), { collide = false })
	end

	-- 鳥居（柱 2 本・上の横木・下の横木）。along = "z" なら z 方向へくぐる（横木は x 方向）。柱だけ当たりあり
	function K.torii(parent, name, x, z, width, height, color, along, y0)
		local base = y0 or 0
		local t = math.max(0.5, height * 0.09)
		local hx, hz = width / 2, 0
		if along == "x" then
			hx, hz = 0, width / 2
		end
		K.cyl(parent, name .. "_PillarL", x - hx, z - hz, base, base + height, t * 1.1, color)
		K.cyl(parent, name .. "_PillarR", x + hx, z + hz, base, base + height, t * 1.1, color)
		local ex = 1.35 -- 上の横木は柱より外へ出る
		if along == "x" then
			K.box(parent, name .. "_Kasagi", x - t * 0.7, x + t * 0.7, base + height, base + height + t, z - hz * ex, z + hz * ex, color, { collide = false })
			K.box(parent, name .. "_Nuki", x - t * 0.4, x + t * 0.4, base + height * 0.74, base + height * 0.74 + t * 0.7, z - hz * 1.12, z + hz * 1.12, color, { collide = false })
		else
			K.box(parent, name .. "_Kasagi", x - hx * ex, x + hx * ex, base + height, base + height + t, z - t * 0.7, z + t * 0.7, color, { collide = false })
			K.box(parent, name .. "_Nuki", x - hx * 1.12, x + hx * 1.12, base + height * 0.74, base + height * 0.74 + t * 0.7, z - t * 0.4, z + t * 0.4, color, { collide = false })
		end
	end

	-- 石の灯ろう（柱と頭。柱だけ当たりあり）
	function K.lantern(parent, x, z, y0)
		local base = y0 or 0
		K.box(parent, "LanternPost", x - 0.25, x + 0.25, base, base + 1.6, z - 0.25, z + 0.25, rgb(168, 166, 158))
		K.box(parent, "LanternHead", x - 0.55, x + 0.55, base + 1.6, base + 2.4, z - 0.55, z + 0.55, rgb(246, 226, 150), { collide = false })
	end

	-- ふつうの建物（箱と屋上の板）。屋上の板は見た目だけ
	function K.building(parent, name, x, z, w, d, h, color, roofColor, o)
		local body = K.box(parent, name, x - w / 2, x + w / 2, 0, h, z - d / 2, z + d / 2, color, o)
		K.box(parent, name .. "_Roof", x - w / 2 + 0.4, x + w / 2 - 0.4, h, h + 0.4, z - d / 2 + 0.4, z + d / 2 - 0.4, roofColor, { collide = false })
		if h >= 5.5 then
			-- 高い建物だけ、窓の帯を 1 本（部品を増やしすぎない）
			K.box(parent, name .. "_Windows", x - w / 2 - 0.06, x + w / 2 + 0.06, h * 0.45, h * 0.8, z - d / 2 - 0.06, z + d / 2 + 0.06, rgb(96, 132, 168), { collide = false, refl = 0.1 })
		end
		return body
	end

	-- 社殿（台・壁・切妻の屋根・金の棟）。ridge は屋根の棟の向き
	function K.shrine(parent, name, x, z, w, d, h, y0, wall, roof, ridge)
		local base = y0 or 0
		K.box(parent, name .. "_Base", x - w / 2 - 0.6, x + w / 2 + 0.6, base, base + 0.6, z - d / 2 - 0.6, z + d / 2 + 0.6, rgb(190, 188, 180))
		K.box(parent, name .. "_Body", x - w / 2, x + w / 2, base + 0.6, base + 0.6 + h, z - d / 2, z + d / 2, wall, { shadow = true })
		local rh = math.max(1.6, h * 0.6)
		K.gable(parent, name .. "_Roof", x, z, base + 0.6 + h, w + 2.4, d + 2.4, rh, roof, ridge)
		if ridge == "x" then
			K.box(parent, name .. "_Ridge", x - w / 2 - 1.3, x + w / 2 + 1.3, base + 0.6 + h + rh - 0.2, base + 0.6 + h + rh + 0.3, z - 0.3, z + 0.3, rgb(222, 184, 80), { collide = false })
		else
			K.box(parent, name .. "_Ridge", x - 0.3, x + 0.3, base + 0.6 + h + rh - 0.2, base + 0.6 + h + rh + 0.3, z - d / 2 - 1.3, z + d / 2 + 1.3, rgb(222, 184, 80), { collide = false })
		end
	end

	return K
end

return TownKit
