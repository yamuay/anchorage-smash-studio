-- TOWN-011: 街の乗り物（車・バス・高架の電車・飛行機）を動かす（クライアントだけ・通信なし）。
-- 道すじと時刻表は src/shared/TownTrafficLayout.json（scripts/gen-town-traffic.py が作って確かめる）。
-- サーバーは Workspace の属性 TrafficOrigin（街の基準点）と TrafficMode（"parked" / "clear"）を書くだけ。
-- 位置は Workspace:GetServerTimeNow() で決まるので、だれの画面でもだいたい同じ所を走る。
-- 乗り物は当たりなし（CanCollide・CanQuery・CanTouch なし）＝人を押したり、ふっとばしたりしない。
-- 車とバスは、前に人（だれか）が立っていると、その道の車がみんな止まって待つ（ひかない・見た目だけ。自分の画面の中だけの待ち時間）。
-- 空港: 滑走路のさくの中に入ってしまった自分の体は、さくの外へ出す（ふっとばされて入ったときなど）。
-- スマホ: 部品は少なく（車 4・バス 17・電車 1 両 4〜7・飛行機 7）、1 秒に RATE 回だけまとめて動かす（BulkMoveTo）。ロッカーなど街の外の画面では消す。
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Town13Layout = require(Shared.Town13Layout)
local TownScale = require(Shared.TownScale) -- TOWN-REAL1X-001

local RealTraffic = require(Shared.RealTraffic) -- TOWN-REALMAP-001
local ClientState = require(script.Parent.ClientState)

local TT = Config.FUKUOKA_TOWN.TRAFFIC
local SM = Config.FUKUOKA_TOWN.SMASH -- TOWN-REAL1X-002: 乗り物の高さの半分

local TownTraffic = {}

local player = Players.LocalPlayer
local Layout = nil
local folder: Folder? = nil
local origin: Vector3? = nil
local roads = {}
local rails = {}
local planes = {}
local allParts: { BasePart } = {}
local allCFrames: { CFrame } = {}
local windows: { BasePart } = {}
local nightOn: boolean? = nil
-- TOWN-015: 吹っ飛んで消えている乗り物（key = road_<道の番号>_<何台目>・rail_<線路の番号>・plane_<番号>。サーバーの TownSmashService と同じ）
local hidden: { [string]: boolean } = {}
local FAR_AWAY = CFrame.new(0, -500, 0)
local cullRange: number? = nil -- TOWN-REALMAP-001: カメラからこれより遠い車は動かさない（1/13 の数字・地図どおりの街だけ）

local ROAD_Y = 0.1 -- 道の板の上
local TRAIN_RANGE = 2.2 -- 電車は cullRange の何倍の遠さまで動かすか
local GLASS_DAY = Color3.fromRGB(58, 70, 86)
-- FIX-NATURAL-001: 255, 226, 160 は Neon で白く飛んで、夜の電車が光る白い帯に見えた。少し暗いあたたかい色にする
local GLASS_NIGHT = Color3.fromRGB(226, 182, 112)

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- TOWN-REAL1X-001: 乗り物の動き（rig.cf・道すじ）は 1/13 の街の数字のまま計算し、部品を置くときだけ
-- 街の原点を中心に S 倍の位置・大きさにする（サーバーの TownSmashService も 1/13 の数字で確かめる）
local S = TownScale.S
local function toWorldCF(cf: CFrame): CFrame
	if S == 1 then
		return cf
	end
	local o = origin :: Vector3
	return cf.Rotation + (o + (cf.Position - o) * S)
end
local function toMini(v: Vector3): Vector3
	if S == 1 then
		return v
	end
	local o = origin :: Vector3
	return o + (v - o) / S
end
local function scaleOffset(offset: CFrame, fit: Vector3?): CFrame
	local f = fit or Vector3.one
	if S == 1 and f == Vector3.one then
		return offset
	end
	return offset.Rotation + offset.Position * f * S
end

-- TOWN-SIZE-002: 乗り物の向きでの倍率 fit（はば X・高さ Y・長さ Z）を、向き rot の部品の軸の倍率にする（軸にそろった向きのとき正しい）
local function partFit(rot: CFrame, fit: Vector3): Vector3
	if fit == Vector3.one then
		return fit
	end
	local function along(v: Vector3): number
		return math.abs(v.X) * fit.X + math.abs(v.Y) * fit.Y + math.abs(v.Z) * fit.Z
	end
	return Vector3.new(along(rot.RightVector), along(rot.UpVector), along(-rot.LookVector))
end
TownTraffic.toWorldCF = toWorldCF

-- 街の座標 → Roblox の位置（TownKit の K.w と同じ）
local function W(x: number, y: number, z: number): Vector3
	local o = origin :: Vector3
	return Vector3.new(o.X + x, o.Y + y, o.Z - z)
end

-- 乗り物 1 台＝部品と、乗り物の向き（-Z が前・Y が上）から見た部品の位置
-- fit = TOWN-SIZE-002 の実物の大きさの倍率（TownScale.vehicleFit・なければ 1）
local function newRig(fit: Vector3?)
	return { parts = {}, offsets = {}, cf = CFrame.new(), fit = fit or Vector3.one }
end

local function addPart(rig, size: Vector3, offset: CFrame, color: Color3, o)
	local p = Instance.new(o and o.wedge and "WedgePart" or "Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Locked = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = (o and o.mat) or Enum.Material.SmoothPlastic
	p.Color = color
	p.Size = size * partFit(offset, rig.fit) * S
	if o and o.shape and p:IsA("Part") then
		p.Shape = o.shape
	end
	if o and o.window then
		table.insert(windows, p)
	end
	p.CFrame = CFrame.new(0, -500, 0)
	p.Parent = folder
	table.insert(rig.parts, p)
	table.insert(rig.offsets, scaleOffset(offset, rig.fit))
	return p
end

-- TOWN-024・025: 新しい街（ENABLED = true）で、Assets.Town13 に veh_<名前> があれば、箱の代わりに見た目に使う（無い種類だけ、今の箱のまま）。
-- veh_<名前> = 画像つきの本体、veh_<名前>_Paint = 色をコードで付ける所（車体・しっぽ。なくてもよい）、
-- veh_<名前>_Window = 夜に光る窓（なくてもよい）。どれも基準点は乗り物の基準点と同じで、正面は Blender の -Y。
-- 大きさの数字（len・wid）・動き・当たりの決まりは、箱のときと同じ。back = うしろの顔（同じメッシュを反対に向ける）
-- dark = true: 夜も窓を光らせない（FIX-NATURAL-001: 乗用車。車の中は夜に明るくないので、光るのは電車・バス・飛行機だけ）
local function addMesh(rig, name: string, paint: Color3?, back: boolean?, dark: boolean?): boolean
	if Town13Layout.ENABLED ~= true then
		return false
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local library = assets and assets:FindFirstChild("Town13")
	local base = library and library:FindFirstChild("veh_" .. name)
	if not (library and base and base:IsA("MeshPart")) then
		return false
	end
	-- 部品は正面が +Z、乗り物は正面が -Z なので 180 度回す（うしろの顔は、そのまま）
	local turn = if back then CFrame.new() else CFrame.Angles(0, math.pi, 0)
	for _, suffix in ipairs({ "", "_Paint", "_Window" }) do
		local template = if suffix == "" then base else library:FindFirstChild("veh_" .. name .. suffix)
		if template and template:IsA("MeshPart") then
			local p = template:Clone()
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Locked = true
			p.Transparency = 0
			if suffix == "_Paint" and paint then
				p.Color = paint
			elseif suffix == "_Window" then
				p.Material = Enum.Material.SmoothPlastic
				p.Color = GLASS_DAY
				if not dark then
					table.insert(windows, p)
				end
			end
			local offset = turn * p.PivotOffset:Inverse()
			p.Size *= partFit(offset, rig.fit) * S -- TOWN-SIZE-002: 実物の大きさ
			p.CFrame = CFrame.new(0, -500, 0)
			p.Parent = folder
			table.insert(rig.parts, p)
			table.insert(rig.offsets, scaleOffset(offset, rig.fit))
		end
	end
	return true
end

local CYL_Z = CFrame.Angles(0, math.pi / 2, 0) -- 円柱（X が軸）を前後（Z）に向ける

-- 車（長さ 2.6・はば 1.4。Blender の駐車中の車と同じ大きさ）
local CAR_MESHES = { "car_a", "car_b", "car_c" } -- TOWN-025: 車の形 3 種類（順番に使う）
local function makeCar(color: Color3, index: number)
	local r = newRig(TownScale.vehicleFit("car"))
	r.len, r.wid = 2.6 * r.fit.Z, 1.4 * r.fit.X -- TOWN-SIZE-002: 止まる判定も実物の大きさ（サーバーの vehicleLen と同じ）
	if addMesh(r, CAR_MESHES[(index - 1) % #CAR_MESHES + 1], color, nil, true) then
		return r
	end
	addPart(r, Vector3.new(1.4, 0.55, 2.6), CFrame.new(0, 0.5, 0), color)
	addPart(r, Vector3.new(1.26, 0.5, 1.4), CFrame.new(0, 1.0, 0.15), color:Lerp(Color3.new(1, 1, 1), 0.25))
	addPart(r, Vector3.new(1.46, 0.5, 0.5), CFrame.new(0, 0.3, -0.85), Color3.fromRGB(34, 34, 38), { shape = Enum.PartType.Cylinder })
	addPart(r, Vector3.new(1.46, 0.5, 0.5), CFrame.new(0, 0.3, 0.85), Color3.fromRGB(34, 34, 38), { shape = Enum.PartType.Cylinder })
	return r
end

-- 路線バス（福岡の街の路線バスふう: アイボリーの車体・すその赤い帯と細い赤の線・こい色の窓・オレンジの行き先の表示・
-- 左がわに前と中の 2 つの扉・屋根のエアコン。実在の会社のマークや字は入れない。2026-11-30 オーナー「今の特徴を活かしてクオリティを上げて」）
local IVORY = Color3.fromRGB(246, 242, 228)
local BUS_RED = Color3.fromRGB(200, 30, 40)
local DARK = Color3.fromRGB(34, 34, 38)
local LED = Color3.fromRGB(255, 92, 0) -- Neon は明るく黄色っぽく見えるので、赤めのオレンジ
local function makeBus()
	local r = newRig(TownScale.vehicleFit("bus"))
	r.len, r.wid = 4.4 * r.fit.Z, 1.7 * r.fit.X
	if addMesh(r, "bus") then
		return r
	end
	local neon = { mat = Enum.Material.Neon }
	addPart(r, Vector3.new(1.7, 1.65, 4.4), CFrame.new(0, 1.175, 0), IVORY) -- 車体（低い床）
	addPart(r, Vector3.new(1.72, 0.32, 4.42), CFrame.new(0, 0.55, 0), BUS_RED) -- すその赤い帯
	addPart(r, Vector3.new(1.72, 0.07, 4.42), CFrame.new(0, 0.84, 0), BUS_RED) -- 細い赤の線
	addPart(r, Vector3.new(1.72, 0.55, 3.7), CFrame.new(0, 1.5, 0.25), GLASS_DAY, { window = true }) -- 横の窓
	addPart(r, Vector3.new(1.5, 1.0, 0.06), CFrame.new(0, 1.32, -2.21), GLASS_DAY, { window = true }) -- 前の大きな窓
	addPart(r, Vector3.new(1.2, 0.2, 0.06), CFrame.new(0, 1.88, -2.215), LED, neon) -- 前の行き先の表示（字なし）
	addPart(r, Vector3.new(0.06, 0.16, 0.9), CFrame.new(-0.865, 1.88, -1.2), LED, neon) -- 横の行き先の表示（左がわ）
	addPart(r, Vector3.new(0.06, 1.25, 0.5), CFrame.new(-0.865, 0.98, -1.86), DARK) -- 前の扉（左がわ・前輪より前）
	addPart(r, Vector3.new(0.06, 1.25, 0.6), CFrame.new(-0.865, 0.98, 0.25), DARK) -- 中の扉（左がわ）
	addPart(r, Vector3.new(1.1, 0.2, 1.4), CFrame.new(0, 2.1, 0.4), Color3.fromRGB(214, 216, 218)) -- 屋根のエアコン
	addPart(r, Vector3.new(1.68, 0.22, 0.12), CFrame.new(0, 0.46, -2.2), DARK) -- 前のバンパー
	addPart(r, Vector3.new(1.3, 0.5, 0.05), CFrame.new(0, 1.55, 2.215), GLASS_DAY, { window = true }) -- うしろの窓
	addPart(r, Vector3.new(1.4, 0.12, 0.05), CFrame.new(0, 0.98, 2.215), Color3.fromRGB(220, 40, 40), neon) -- うしろのランプ
	for _, x in ipairs({ -0.9, 0.9 }) do
		addPart(r, Vector3.new(0.08, 0.36, 0.08), CFrame.new(x, 1.55, -2.12), DARK) -- ミラー（車体の横の前のはしにつける）
	end
	addPart(r, Vector3.new(1.76, 0.6, 0.6), CFrame.new(0, 0.3, -1.2), DARK, { shape = Enum.PartType.Cylinder }) -- 前輪（前の扉のうしろ）
	addPart(r, Vector3.new(1.76, 0.6, 0.6), CFrame.new(0, 0.3, 1.45), DARK, { shape = Enum.PartType.Cylinder })
	return r
end

-- 電車 1 両。look = "jr"（銀色に赤い前の顔）/ "nishitetsu"（銀色に紺と赤の帯）/ "omuta"（大牟田線ふう: 薄いグリーンの車体に赤い帯）。
-- front / back = 先頭・最後の顔をつけるか
local function makeTrainCar(rail, look: string, front: boolean, back: boolean)
	-- rail = 表のままの数（形を作る）。TOWN-SIZE-002: 見た目は fit 倍・len と wid は実物の大きさ（並べる数は TownScale.fitRail の写し）
	local r = newRig(TownScale.vehicleFit(if look == "shinkansen" then "shinkansen" else "train"))
	local L, Wd, H = rail.carLen, rail.carW, rail.carH
	r.len, r.wid = L * r.fit.Z, Wd * r.fit.X
	if addMesh(r, look .. (if front or back then "_head" else "_mid"), nil, back and not front) then
		return r
	end
	if look == "shinkansen" then
		-- 2026-11-30 オーナー「JRの電車や新幹線も動くように」: 白い車体に青い帯・先頭は長い鼻（会社のマークや字は入れない）
		local white = Color3.fromRGB(250, 250, 250)
		local blue = Color3.fromRGB(40, 92, 190)
		local body = L
		local zc = 0
		for _, e in ipairs({ { front, -1 }, { back, 1 } }) do
			if e[1] then
				body -= 3
				zc -= e[2] * 1.5
			end
		end
		addPart(r, Vector3.new(Wd, H - 0.3, body), CFrame.new(0, 0.25 + (H - 0.3) / 2, zc), white)
		addPart(r, Vector3.new(Wd + 0.04, 0.45, body - 0.4), CFrame.new(0, H * 0.68, zc), GLASS_DAY, { window = true })
		addPart(r, Vector3.new(Wd + 0.06, 0.16, body + 0.02), CFrame.new(0, H * 0.42, zc), blue)
		for _, e in ipairs({ { front, -1 }, { back, 1 } }) do
			if e[1] then
				-- 鼻: 前へ低くなる坂（WedgePart の低いほう（-Z）を外へ）と、運転席の窓
				local zEnd = e[2] * (L / 2 - 1.5)
				addPart(r, Vector3.new(Wd, H - 0.3, 3), CFrame.new(0, 0.25 + (H - 0.3) / 2, zEnd) * CFrame.Angles(0, e[2] > 0 and math.pi or 0, 0), white, { wedge = true })
				-- 運転席の窓: 鼻の坂の上（坂は外へ atan(高さ / 3) ほど低くなる）。坂の面と同じ向きにかたむけ、少しだけ外へ出す
				local slope = math.atan((H - 0.3) / 3)
				local u = 0.3 -- 坂のうしろのはしから外へ（坂にそって 0〜1 の割合）
				local zw = e[2] * (L / 2 - 3 + 3 * u)
				local yw = 0.25 + (H - 0.3) * (1 - u) + 0.04
				addPart(r, Vector3.new(Wd - 0.6, 0.06, 1.1), CFrame.new(0, yw, zw) * CFrame.Angles(e[2] * slope, 0, 0), Color3.fromRGB(30, 34, 42))
			end
		end
		return r
	end
	if look == "omuta" then
		-- 2026-11-30 オーナー「車両は薄グリーンの西鉄ならではのものにして」。会社のマークや字は入れない
		local green = Color3.fromRGB(186, 226, 204)
		addPart(r, Vector3.new(Wd, H - 0.35, L), CFrame.new(0, 0.25 + (H - 0.35) / 2, 0), green)
		addPart(r, Vector3.new(Wd + 0.04, 0.6, L - 0.6), CFrame.new(0, H * 0.66, 0), GLASS_DAY, { window = true })
		addPart(r, Vector3.new(Wd - 0.3, 0.2, L - 0.2), CFrame.new(0, H - 0.05, 0), Color3.fromRGB(150, 158, 156))
		addPart(r, Vector3.new(Wd + 0.06, 0.2, L + 0.02), CFrame.new(0, H * 0.42, 0), Color3.fromRGB(204, 34, 44)) -- 赤い帯
		addPart(r, Vector3.new(Wd + 0.06, 0.08, L + 0.02), CFrame.new(0, H * 0.32, 0), Color3.fromRGB(250, 250, 246)) -- 細い白の線
		for _, e in ipairs({ { front, -1 }, { back, 1 } }) do
			if e[1] then
				addPart(r, Vector3.new(Wd - 0.3, 0.85, 0.12), CFrame.new(0, H * 0.66, e[2] * (L / 2 + 0.02)), Color3.fromRGB(30, 34, 42)) -- 前の窓
				addPart(r, Vector3.new(Wd - 0.6, 0.14, 0.1), CFrame.new(0, H * 0.24, e[2] * (L / 2 + 0.03)), Color3.fromRGB(255, 244, 214), { mat = Enum.Material.Neon }) -- 前の明かり
			end
		end
		return r
	end
	local silver = Color3.fromRGB(206, 210, 216)
	addPart(r, Vector3.new(Wd, H - 0.35, L), CFrame.new(0, 0.25 + (H - 0.35) / 2, 0), silver, { mat = Enum.Material.Metal })
	addPart(r, Vector3.new(Wd + 0.04, 0.6, L - 0.6), CFrame.new(0, H * 0.66, 0), GLASS_DAY, { window = true })
	addPart(r, Vector3.new(Wd - 0.3, 0.2, L - 0.2), CFrame.new(0, H - 0.05, 0), Color3.fromRGB(150, 154, 160))
	if look == "jr" then
		addPart(r, Vector3.new(Wd + 0.06, 0.22, L + 0.02), CFrame.new(0, H * 0.36, 0), Color3.fromRGB(206, 40, 44))
		local faceColor = Color3.fromRGB(214, 38, 42)
		for _, e in ipairs({ { front, -1 }, { back, 1 } }) do
			if e[1] then
				addPart(r, Vector3.new(Wd + 0.06, H - 0.4, 0.3), CFrame.new(0, 0.25 + (H - 0.4) / 2, e[2] * (L / 2 - 0.1)), faceColor)
			end
		end
	else
		addPart(r, Vector3.new(Wd + 0.06, 0.2, L + 0.02), CFrame.new(0, H * 0.46, 0), Color3.fromRGB(34, 52, 120))
		addPart(r, Vector3.new(Wd + 0.06, 0.12, L + 0.02), CFrame.new(0, H * 0.34, 0), Color3.fromRGB(206, 40, 44))
		for _, e in ipairs({ { front, -1 }, { back, 1 } }) do
			if e[1] then
				addPart(r, Vector3.new(Wd - 0.2, 0.8, 0.12), CFrame.new(0, H * 0.66, e[2] * (L / 2 + 0.02)), Color3.fromRGB(30, 34, 42))
			end
		end
	end
	return r
end

-- 飛行機（長さ 20・つばさのはば 18）。しっぽの色だけ 2 機でちがう（会社のマークなし）
local function makePlane(plane, tail: Color3)
	local r = newRig(TownScale.vehicleFit("plane"))
	if addMesh(r, "plane", tail) then
		return r
	end
	local L, S = plane.len, plane.span
	local white = Color3.fromRGB(250, 250, 250)
	addPart(r, Vector3.new(L - 2.6, 2.4, 2.4), CYL_Z, white, { shape = Enum.PartType.Cylinder })
	addPart(r, Vector3.new(2.4, 2.4, 2.4), CFrame.new(0, 0, -(L / 2 - 1.3)), white, { shape = Enum.PartType.Ball })
	addPart(r, Vector3.new(S, 0.3, 3.6), CFrame.new(0, -0.4, 0.4), Color3.fromRGB(240, 242, 246))
	addPart(r, Vector3.new(7.2, 0.22, 2.0), CFrame.new(0, 0.5, L / 2 - 1.4), Color3.fromRGB(240, 242, 246))
	addPart(r, Vector3.new(0.28, 3.2, 2.8), CFrame.new(0, 2.4, L / 2 - 1.6) * CFrame.Angles(math.rad(18), 0, 0), tail) -- 上の辺がしっぽのほうへたおれる
	for _, x in ipairs({ -4.2, 4.2 }) do
		addPart(r, Vector3.new(2.6, 1.0, 1.0), CFrame.new(x, -1.0, -0.6) * CYL_Z, Color3.fromRGB(196, 200, 208), { shape = Enum.PartType.Cylinder })
	end
	return r
end

-- 折れ線（街の座標）を Roblox の座標の表にする。closed = 1 周する道
-- ys（無くてよい）= 点ごとの高さ（TOWN-040: 都市高速が大牟田線ふうの高架をまたぐ所で高くなる）
local function makeLine(pts, closed: boolean, ys: { number }?)
	local xs, zs, cum = {}, {}, { 0 }
	for i, p in ipairs(pts) do
		local v = W(p[1], 0, p[2])
		xs[i], zs[i] = v.X, v.Z
	end
	local hs = nil
	if ys and #ys == #pts then
		hs = table.clone(ys)
	end
	if closed then
		table.insert(xs, xs[1])
		table.insert(zs, zs[1])
		if hs then
			table.insert(hs, hs[1])
		end
	end
	for i = 2, #xs do
		local dx, dz = xs[i] - xs[i - 1], zs[i] - zs[i - 1]
		cum[i] = cum[i - 1] + math.sqrt(dx * dx + dz * dz)
	end
	return { xs = xs, zs = zs, ys = hs, cum = cum, length = cum[#cum], closed = closed }
end

-- 線の上の距離 s の点（X, Z）
local function pointAt(line, s: number): (number, number)
	local cum = line.cum
	if line.closed then
		s %= line.length
	else
		s = math.clamp(s, 0, line.length)
	end
	local lo, hi = 1, #cum
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if cum[mid] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local seg = cum[hi] - cum[lo]
	local t = seg > 0 and (s - cum[lo]) / seg or 0
	return line.xs[lo] + (line.xs[hi] - line.xs[lo]) * t, line.zs[lo] + (line.zs[hi] - line.zs[lo]) * t
end

-- 線の上の距離 s の高さ（line.ys がある線だけ。無ければ nil）
local function heightAt(line, s: number): number?
	local ys = line.ys
	if not ys then
		return nil
	end
	local cum = line.cum
	if line.closed then
		s %= line.length
	else
		s = math.clamp(s, 0, line.length)
	end
	local lo, hi = 1, #cum
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if cum[mid] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local seg = cum[hi] - cum[lo]
	local t = seg > 0 and (s - cum[lo]) / seg or 0
	return ys[lo] + (ys[hi] - ys[lo]) * t
end

-- 前のはし・後ろのはしの点から、乗り物のまん中と向き（曲がり角でもなめらか）
local function placeBetween(line, sFront: number, sBack: number, y: number): CFrame
	local fx, fz = pointAt(line, sFront)
	local bx, bz = pointAt(line, sBack)
	local mid = Vector3.new((fx + bx) / 2, y, (fz + bz) / 2)
	local dir = Vector3.new(fx - bx, 0, fz - bz)
	-- TOWN-040: 点ごとの高さがある線（都市高速）は、前と後ろの高さで上下とかたむきを決める（y は街の基準の高さ）
	local fy, by = heightAt(line, sFront), heightAt(line, sBack)
	if fy and by then
		mid = Vector3.new(mid.X, y + (fy + by) / 2, mid.Z)
		dir = Vector3.new(dir.X, fy - by, dir.Z)
	end
	if dir.Magnitude < 1e-4 then
		return CFrame.new(mid)
	end
	return CFrame.lookAt(mid, mid + dir)
end

local function clearAll()
	if folder then
		folder:Destroy()
	end
	folder = nil
	roads, rails, planes, allParts, allCFrames, windows = {}, {}, {}, {}, {}, {}
	nightOn = nil
end

local function build()
	clearAll()
	local f = Instance.new("Folder")
	f.Name = "TownTrafficLocal"
	folder = f
	local mode = Workspace:GetAttribute("TrafficMode")
	local colors = TT.CAR_COLORS
	local colorIndex = 0
	for ri, road in ipairs(Layout.roads) do
		if road.when == "always" or road.when == mode then
			local line = makeLine(road.loop, true, road.ys)
			-- TOWN-015: 待ち時間はサーバーが数えて配る（TrafficDelay_<道の番号>）。はじめはその値から
			local sd = Workspace:GetAttribute("TrafficDelay_" .. ri)
			-- TOWN-040: y = 車の下の高さ（都市高速の橋げたの上。無ければ地面の道の板の上）
			local y = if typeof(road.y) == "number" then road.y else ROAD_Y
			local item = { line = line, speed = road.speed, vehicles = {}, delay = typeof(sd) == "number" and sd or 0, blocked = false, index = ri, y = y, high = y > 1, lift = road.lift == true, bounds = RealTraffic.bounds(line) }
			local n = #road.vehicles
			for i, kind in ipairs(road.vehicles) do
				local rig
				if kind == "bus" then
					rig = makeBus()
				else
					colorIndex += 1
					rig = makeCar(rgb(colors[(colorIndex - 1) % #colors + 1]), colorIndex)
				end
				rig.offset = line.length * (i - 1) / n
				rig.key, rig.kind, rig.a, rig.b = string.format("road_%d_%d", ri, i), "road", ri, i
				table.insert(item.vehicles, rig)
			end
			table.insert(roads, item)
		end
	end
	local trackNo = 0
	for _, rail in ipairs(Layout.rails) do
		-- flag = Config の TRAFFIC.<flag> が true のときだけ走る線（サーバーの TownSmashService と同じ並び＝同じ番号）
		if rail.flag ~= nil and TT[rail.flag] ~= true then
			continue
		end
		for _, tr in ipairs(rail.tracks) do
			trackNo += 1
			-- 途中から入った子も、サーバーの今の待ち時間（TrainDelay_<線路の番号>）から始める（Codex PR #116 P2・車とバスと同じ）
			local sd = Workspace:GetAttribute("TrainDelay_" .. trackNo)
			-- TOWN-SIZE-002: 並べる・止まる判定は実物の大きさの写し（サーバーの TownSmashService と同じ）。形は表のままの rail から作る
			local item = { line = makeLine(tr.pts, false), track = tr, rail = TownScale.fitRail(rail), cars = {}, index = trackNo, delay = typeof(sd) == "number" and sd or 0 }
			for k = 1, rail.cars do
				local rig = makeTrainCar(rail, rail.look, k == 1, k == rail.cars)
				rig.key, rig.kind, rig.a = "rail_" .. trackNo, "rail", trackNo
				table.insert(item.cars, rig)
			end
			table.insert(rails, item)
		end
	end
	local ap = Layout.airport -- TOWN-REALMAP-001: 地図どおりの街には無い
	local pm = if ap then ap.modes[mode] or ap.modes.clear else { phases = {} }
	for i, phase in ipairs(pm.phases) do
		local tail = TT.PLANE_TAILS[(i - 1) % #TT.PLANE_TAILS + 1]
		local rig = makePlane(ap.plane, rgb(tail))
		rig.len, rig.wid = ap.plane.len * rig.fit.Z, ap.plane.span * rig.fit.X -- TOWN-SIZE-002
		rig.key, rig.kind, rig.a = "plane_" .. i, "plane", i
		table.insert(planes, { rig = rig, phase = phase, mode = pm })
	end
	f.Parent = Workspace
end

-- 1 台ぶんの部品の位置を、まとめて動かす表に入れる
local function push(rig, cf: CFrame)
	if rig.key and hidden[rig.key] then
		cf = FAR_AWAY -- TOWN-015: 吹っ飛んで消えている（もどるまで地面の下へ）
	end
	rig.cf = cf
	local world = toWorldCF(cf)
	for i, p in ipairs(rig.parts) do
		table.insert(allParts, p)
		table.insert(allCFrames, world * rig.offsets[i])
	end
end

local function lerpSample(samples, dt: number, period: number, t: number)
	local n = #samples
	t %= period
	local k = math.floor(t / dt)
	local u = t / dt - k
	local a = samples[k % n + 1]
	local b = samples[(k + 1) % n + 1]
	return a, b, u
end

local function update(now: number)
	table.clear(allParts)
	table.clear(allCFrames)
	-- 車とバス
	local eye = if cullRange and Workspace.CurrentCamera then toMini(Workspace.CurrentCamera.CFrame.Position) else nil
	for _, road in ipairs(roads) do
		local base = (now - road.delay) * road.speed
		local roadNear = eye == nil or RealTraffic.near(road.bounds, eye, cullRange :: number)
		for _, rig in ipairs(road.vehicles) do
			local s = base + rig.offset
			-- TOWN-REALMAP-001: 遠い車は地面の下へ 1 回だけ移して、近づくまで動かさない（スマホの重さ）
			if eye then
				local away = not roadNear
				if not away then
					local x, z = pointAt(road.line, s)
					away = (x - eye.X) ^ 2 + (z - eye.Z) ^ 2 > (cullRange :: number) ^ 2
				end
				if away then
					if not rig.away then
						rig.away = true
						push(rig, FAR_AWAY)
					end
					continue
				end
				rig.away = false
			end
			local half = rig.len * 0.4
			-- 点ごとの高さ（ys）がある道は、placeBetween が街の基準の高さに足す
			push(rig, placeBetween(road.line, s + half, s - half, (origin :: Vector3).Y + (if road.line.ys then 0 else road.y)))
		end
	end
	-- 電車（前のはしの位置 p の時刻表から、1 両ずつ）
	for _, item in ipairs(rails) do
		local tr, rail = item.track, item.rail
		local p = RealTraffic.front(tr, now + tr.phase - item.delay)
		local y = (origin :: Vector3).Y + rail.deckTop + 0.12
		for k, rig in ipairs(item.cars) do
			-- TOWN-REALMAP-001: 遠い電車も、車と同じく動かさない（1 両ずつ見る）
			local front = p - (k - 1) * (rail.carLen + rail.gap)
			if eye then
				local x, z = pointAt(item.line, p - (k - 0.5) * (rail.carLen + rail.gap))
				-- REAL-RAIL-HWY-001: 高架の電車は遠くからも見えるので、車より遠くまで動かす
				if not RealTraffic.carShown(tr, item.line.length, front, rail.carLen) or (x - eye.X) ^ 2 + (z - eye.Z) ^ 2 > ((cullRange :: number) * TRAIN_RANGE) ^ 2 then
					if not rig.away then
						rig.away = true
						push(rig, FAR_AWAY)
					end
					continue
				end
				rig.away = false
			end
			push(rig, placeBetween(item.line, front, front - rail.carLen, y))
		end
	end
	-- 飛行機（1 周の表から。y は地面からの胴体のまん中の高さ。TOWN-SIZE-002: 1.7 は実物の大きさの倍率をかける＝車輪が地面に着く）
	for _, pl in ipairs(planes) do
		local m = pl.mode
		local a, b, u = lerpSample(m.samples, m.dt, m.period, now + pl.phase)
		local pos = W(a[1] + (b[1] - a[1]) * u, a[2] + (b[2] - a[2]) * u + 1.7 * pl.rig.fit.Y, a[3] + (b[3] - a[3]) * u)
		local fwd = Vector3.new(a[4] + (b[4] - a[4]) * u, a[5] + (b[5] - a[5]) * u, -(a[6] + (b[6] - a[6]) * u))
		local roll = a[7] + (b[7] - a[7]) * u
		if fwd.Magnitude < 1e-4 then
			fwd = Vector3.new(1, 0, 0)
		end
		push(pl.rig, CFrame.lookAt(pos, pos + fwd) * CFrame.Angles(0, 0, math.rad(roll)))
	end
	Workspace:BulkMoveTo(allParts, allCFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- 車とバスの前に人がいるか（だれの体でも。自分の画面の中だけで決める）
local function checkBlocked()
	local roots = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		-- TOWN-VEHICLE-SIZE-001: 乗り物でふっとぶ 1 倍の子（サーバーが属性 TrafficBump をつける）の前では止まらない（サーバーと同じ）
		if hrp and hrp:IsA("BasePart") and plr:GetAttribute("TrafficBump") ~= true then
			table.insert(roots, toMini(hrp.Position))
		end
	end
	local ahead = TT.STOP_AHEAD or 4
	for _, road in ipairs(roads) do
		local blocked = false
		for _, rig in ipairs(road.vehicles) do
			if rig.away then
				continue
			end
			for _, pos in ipairs(roots) do
				local rel = rig.cf:PointToObjectSpace(pos)
				local fwd = -rel.Z
				-- 高さ: 地面の道は上下 6 まで。都市高速（high）は橋げたの上の人だけ（下の大通りの人では止まらない・TOWN-040）
				if fwd > -rig.len / 2 - 0.5 and fwd < rig.len / 2 + ahead and math.abs(rel.X) < rig.wid / 2 + 1.4 and RealTraffic.sameLevel(road, rel.Y) then
					blocked = true
					break
				end
			end
			if blocked then
				break
			end
		end
		road.blocked = blocked
	end
end

-- 夜は電車とバスの窓に明かり
local function applyNight()
	local NIGHT = TT.NIGHT or { from = 18, to = 6 }
	local h = Lighting.ClockTime
	local on = h >= NIGHT.from or h < NIGHT.to
	if on == nightOn then
		return
	end
	nightOn = on
	for _, p in ipairs(windows) do
		p.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
		p.Color = on and GLASS_NIGHT or GLASS_DAY
	end
end

-- 滑走路のさくの中に入ってしまった自分の体を、近いほうのさくの外へ出す
local function rescueFromRunway()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not (hrp and hrp:IsA("BasePart") and humanoid) or humanoid.Health <= 0 then
		return
	end
	local o = origin :: Vector3
	local at = toMini(hrp.Position)
	local x, z = at.X - o.X, o.Z - at.Z
	if not Layout.airport then
		return
	end
	local f = Layout.airport.fence
	if x <= f.x0 or x >= f.x1 or z <= f.z0 or z >= f.z1 or at.Y > o.Y + 14 then
		return
	end
	local options = {
		{ f.z1 - z, x, f.z1 + 3 }, -- 南（ターミナルの前）
		{ z - f.z0, x, f.z0 - 3 }, -- 北
		{ f.x1 - x, f.x1 + 3, z }, -- 陸のはし
	}
	table.sort(options, function(p, q)
		return p[1] < q[1]
	end)
	local best = options[1]
	local spot = toWorldCF(CFrame.new(W(best[2], 0, best[3]))).Position + Vector3.new(0, 3.5, 0)
	char:PivotTo(CFrame.new(spot) * (hrp.CFrame - hrp.CFrame.Position))
end

-- TOWN-015: すべての乗り物（消えているものはのぞく）
local function eachRig(fn)
	for _, road in ipairs(roads) do
		for _, rig in ipairs(road.vehicles) do
			fn(rig)
		end
	end
	for _, item in ipairs(rails) do
		for _, rig in ipairs(item.cars) do
			fn(rig)
		end
	end
	for _, pl in ipairs(planes) do
		fn(pl.rig)
	end
end

-- TOWN-015: 目の前（pos から look の向き・reach studs 以内）のいちばん近い乗り物。戻り値: kind, a, b, 位置（無ければ nil）。
-- 当たったかどうかはサーバーが決める（ここは申し出るだけ）
function TownTraffic.findHit(pos: Vector3, look: Vector3, reach: number, vertical: number)
	if not folder then
		return nil
	end
	local best, bestDist = nil, math.huge
	-- TOWN-REAL1X-001: 乗り物は 1/13 の数字で持っているので、体の位置ととどく距離も 1/13 にしてくらべる
	pos = toMini(pos)
	reach /= S
	vertical /= S
	eachRig(function(rig)
		if hidden[rig.key] or not rig.len then
			return
		end
		local rel = rig.cf:PointToObjectSpace(pos)
		local dx = math.max(0, math.abs(rel.X) - rig.wid / 2)
		local dz = math.max(0, math.abs(rel.Z) - rig.len / 2)
		local dist = math.sqrt(dx * dx + dz * dz)
		local to = Vector3.new(rig.cf.Position.X - pos.X, 0, rig.cf.Position.Z - pos.Z)
		local facing = dist < 1 or to.Magnitude < 0.01 or to.Unit:Dot(look) >= -0.1
		-- TOWN-REAL1X-002（Codex PR #341 P2）: 実寸の街では、乗り物の上下のはば（まん中 ± 高さの半分）とのきょり。1/13 の街は前と同じ
		local gap = math.abs(rig.cf.Position.Y - pos.Y)
		if S ~= 1 then
			-- TOWN-SIZE-002（Codex P2 PR #360）: 高さの半分に、その乗り物の実物の大きさの高さの倍率（rig.fit.Y）をかける（サーバーの vehicleGap と同じ）
			local half = ((SM.VEHICLE_HALF_HEIGHT and SM.VEHICLE_HALF_HEIGHT[rig.kind]) or 0) * (if rig.fit then rig.fit.Y else 1)
			if rig.kind == "plane" then
				gap = math.max(0, (rig.cf.Position.Y - half) - pos.Y, pos.Y - (rig.cf.Position.Y + half))
			else
				-- 車・バス・電車の rig.cf は下の高さ（道の板・高架の上）。下から高さ（半分の 2 倍）までのはば（Codex P2 PR #361）
				local bottom = rig.cf.Position.Y
				gap = math.max(0, bottom - pos.Y, pos.Y - (bottom + 2 * half))
			end
		end
		if dist <= reach and dist < bestDist and facing and gap <= vertical then
			best, bestDist = rig, dist
		end
	end)
	if not best then
		return nil
	end
	return best.kind, best.a, best.b, toWorldCF(best.cf).Position
end

-- TOWN-015: 消えている乗り物の一覧を入れかえる（key の集まり）。次に動かすとき、地面の下へ
function TownTraffic.setHidden(keys: { [string]: boolean })
	hidden = keys
end

-- TOWN-015: その乗り物の今の見た目の写し（吹っ飛ぶ動き用）。部品と、乗り物の向きから見た部品の位置
function TownTraffic.snapshot(key: string): ({ BasePart }, CFrame?)
	local out, base = {}, nil
	eachRig(function(rig)
		if rig.key == key and rig.cf ~= FAR_AWAY then
			base = base or rig.cf
			for _, p in ipairs(rig.parts) do
				local c = p:Clone()
				c.CFrame = p.CFrame
				table.insert(out, c)
			end
		end
	end)
	return out, if base then toWorldCF(base) else nil
end

function TownTraffic.init()
	if not TT or TT.ENABLED ~= true then
		return
	end
	local ok, layout = pcall(function()
		-- TOWN-022: 1/13 の新しい街（Town13Layout.ENABLED = true）のときだけ、新しい街の道すじ。false なら今の街のまま（サーバーと同じ決まり）
		local name = if Town13Layout.ENABLED == true then "Town13TrafficLayout" else "TownTrafficLayout"
		return require(Shared:WaitForChild(name, 10))
	end)
	if not ok or type(layout) ~= "table" then
		warn("[TownTraffic] TownTrafficLayout を読めない。乗り物は出さない")
		return
	end
	Layout = layout
	local function refresh()
		local o = Workspace:GetAttribute("TrafficOrigin")
		if typeof(o) == "Vector3" then
			origin = o
			-- TOWN-REALMAP-001: 地図どおりの街なら、その道すじ。カメラから 450 m（タッチの画面は 280 m）より遠い車は動かさない
			local real = RealTraffic.active()
			Layout = if real then RealTraffic.read() else layout
			cullRange = if real then (if UserInputService.TouchEnabled then 1000 else 1200) / S else nil
			build()
		else
			origin = nil
			clearAll()
		end
	end
	Workspace:GetAttributeChangedSignal("TrafficOrigin"):Connect(refresh)
	Workspace:GetAttributeChangedSignal("TrafficMode"):Connect(refresh)
	refresh()

	local rate = 1 / math.max(5, TT.RATE or 30)
	local acc, blockAcc, slowAcc = 0, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		if not folder or not origin then
			return
		end
		local inTown = ClientState.mode == "lobby"
		if not inTown then
			if folder.Parent then
				folder.Parent = nil
			end
			return
		elseif not folder.Parent then
			folder.Parent = Workspace
		end
		-- 止まっている道は、待ち時間をふやす（＝その道の車がみんなその場で止まる）
		for _, road in ipairs(roads) do
			if road.blocked then
				road.delay += dt
			end
			-- TOWN-015: サーバーの待ち時間に合わせる（全員の画面で同じ所を走る。サーバーは、この位置で「車に当たった」を確かめる・Codex P1）。
			-- 自分の画面で止めた分が多ければ、少し速く走って追いつく。サーバーのほうが多ければ、止まって待つ。大きくずれたら合わせ直す
			local sd = Workspace:GetAttribute("TrafficDelay_" .. road.index)
			if typeof(sd) == "number" then
				if math.abs(road.delay - sd) > 3 then
					road.delay = sd
				elseif not road.blocked and road.delay < sd - 0.3 then
					road.delay = math.min(sd, road.delay + dt)
				elseif not road.blocked and road.delay > sd + 0.6 then
					road.delay = math.max(sd, road.delay - dt * 0.25)
				end
			end
		end
		-- 電車の待ち時間（線路に人がいると止まる）。サーバーの TrainDelay_<線路の番号> に合わせる（ふえるときは同じ速さで＝その場で止まる）
		for _, item in ipairs(rails) do
			local sd = Workspace:GetAttribute("TrainDelay_" .. item.index)
			if typeof(sd) == "number" then
				if math.abs(item.delay - sd) > 3 then
					item.delay = sd
				elseif item.delay < sd then
					item.delay = math.min(sd, item.delay + dt)
				end
			end
		end
		blockAcc += dt
		if blockAcc >= 0.1 then
			blockAcc = 0
			checkBlocked()
		end
		slowAcc += dt
		if slowAcc >= 0.5 then
			slowAcc = 0
			rescueFromRunway()
			applyNight()
		end
		acc += dt
		if acc >= rate then
			acc = 0
			update(Workspace:GetServerTimeNow())
		end
	end)
end

return TownTraffic
