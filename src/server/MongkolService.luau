-- P2-MONGKOL-001: モンコンとパープラチアット（設計 docs/phase2/FUKUOKA_MUAYTHAI_DESIGN.md 4-1）。見た目だけ。
-- 本物のムエタイでは、モンコン（頭にかける輪）を着けてリングに上がり、試合が始まる前に先生が外す。
-- うでのパープラチアット（布の輪）は、戦っているあいだも着けたまま。
-- P2-MONGKOL-002（オーナー 2026-11-30「戦闘中はモンコンが付けっぱなしになるようにして」「使う度に色が変わって様々な色のモンコンを」）:
-- ゲームでは、モンコンを着けて戦うのが「戦うモード」の目じるし。小学 5 年生なら着けたまま戦いたい、と考えて、
-- 頭の輪もうでの輪と同じく、戦っているあいだずっと着けたままにする（本物の順番は、ジムのコーチのひとこと〔LoreBook〕で伝える）:
--   準備 OK（FightReady）・街のモンコン（StreetReady） → 頭にモンコン・両うでにパープラチアット（技を出しても、試合が始まっても外れない）
--   モンコンを外した（やめる・リングアウト・試合が終わった・街で 3 回ふっとばされた） → 頭のモンコンがふわっと上がって消える
--   うでの輪は前と同じく、試合や練習に出ているあいだ（SmashMatchService.isInMatch・リングアウト・観戦席でも）は残る
--   モンコンを着けるたびに、頭の輪の色が変わる（MG.HEAD.PALETTE から、前とちがう色。白いひもと交互によったように見せる）
-- GEAR-REAL-001（オーナー 2026-12-02）: 頭の輪とうでの輪を、実物らしい布のメッシュ（Config.GEAR_REAL・GearLook）にした（見本が無ければ前の部品）。
--   頭の輪は着けるたびに色とよりの柄（白・金の糸・黒）が変わる。うでの輪の色ともようはロッカーでえらぶ（初めは今までの赤）。
-- 当たり・ふっとび・時間（§8-SMASH）・カメラ（S5）・保存・通信（Remote）は変えない。部品は当たりなし（CanCollide/CanTouch/CanQuery = false）。
-- モンコンは床に落ちる・ふまれる見た目にしない（設計 3 章 M4）: 外れるときは上へ上がって消える。
-- Config.SMASH.MONGKOL.ENABLED = false で何もしない（前と同じ）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local LoadoutTypes = require(Shared.LoadoutTypes)
local GearLook = require(script.Parent.GearLook)
local PlayerData = require(script.Parent.PlayerData)

local MongkolService = {}

local MG = Config.SMASH.MONGKOL
local FOLDER_NAME = "MongkolGear"

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function newPart(name, size, color)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Fabric
	p.Massless = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Anchored = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local function weld(base, part)
	local w = Instance.new("WeldConstraint")
	w.Part0 = base
	w.Part1 = part
	w.Parent = part
end

-- 小さな部品を、まるい輪・だ円の輪にならべる。center は輪の中心と向き（輪は center の XZ 面に広がる）。
-- rx・rz は左右・前後の半径（部品のまん中まで）、thick は内から外への厚み、height は高さ。colors は順番に使う。
-- base があれば溶接し、無ければ固定（Anchored）にする
local function ringPieces(parent, name, center, rx, rz, thick, height, segments, colors, base)
	for i = 1, segments do
		local a = (i - 1) / segments * 2 * math.pi
		local sin, cos = math.sin(a), math.cos(a)
		local tangent = Vector3.new(rx * sin, 0, rz * cos) -- 輪にそった向き（長さは、その所の進む速さ）
		local seg = 2 * math.pi * tangent.Magnitude / segments * 1.08 -- すき間が見えないように少し長く
		local p = newPart(name, Vector3.new(thick, height, seg), colors[(i % #colors) + 1])
		p.CFrame = center * CFrame.new(rx * cos, 0, -rz * sin) * CFrame.Angles(0, math.atan2(tangent.X, tangent.Z), 0)
		if base then
			weld(base, p)
		else
			p.Anchored = true
		end
		p.Parent = parent
	end
end

-- 輪（モンコンの形）。2 色を交互にして、ひもをよったように見せる。
-- radiusZ（前後の半径）を渡すと、だ円になる。渡さなければ、まるい輪（モンコン台の輪は前と同じ）。
-- colors（Color3 の表）を渡さなければ、白と赤（MG.HEAD.COLORS。モンコン台の輪は前と同じ）
function MongkolService.buildRing(parent, center, radius, thick, segments, base, radiusZ, colors)
	if not colors then
		colors = {}
		for i, c in ipairs(MG.HEAD.COLORS) do
			colors[i] = rgb(c)
		end
	end
	ringPieces(parent, "Rope", center, radius, radiusZ or radius, thick, thick, segments, colors, base)
end

-- P2-MONGKOL-002: 頭のモンコンの色（PALETTE の番号）→ ひもの 2 色（白と、その色を交互に）
local function headColors(index)
	local H = MG.HEAD
	local main = rgb(H.PALETTE[index] or H.COLORS[2])
	return { rgb(H.COLORS[1]), main }, main
end

-- 前とちがう色の番号をえらぶ（同じ色が続かない）
local function nextColor(last)
	local n = #MG.HEAD.PALETTE
	if n <= 1 then
		return 1
	end
	if not last then
		return math.random(1, n)
	end
	local pick = math.random(1, n - 1)
	if pick >= last then
		pick += 1
	end
	return pick
end

local function findPart(char, names)
	for _, name in ipairs(names) do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			return p
		end
	end
	return nil
end

-- 頭の輪の大きさ（頭から見た、まん中のずれ x・z と、左右・前後の半径）。
-- 髪・ぼうしが頭より外へ出ているアバターでは、その外がわに輪を出す（頭の大きさだけで決めると、髪にかくれる。2026-11-29 Play で確認）。
-- 髪・ぼうしの場所は、頭と同じ名前の Attachment から計算する。輪の高さ y にとどく物だけを見て、外へ出すのは H.HAIR_MAX まで（大きなぼうしで輪が大きくなりすぎないように）
local function headFit(char, head, y)
	local H = MG.HEAD
	local hx, hz = head.Size.X / 2, head.Size.Z / 2
	local x1, x2, z1, z2 = -hx, hx, -hz, hz
	for _, acc in ipairs(char:GetChildren()) do
		local handle = acc:IsA("Accessory") and acc:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			for _, name in ipairs(H.HAIR_ATTACHMENTS) do
				local a, b = head:FindFirstChild(name), handle:FindFirstChild(name)
				if a and b and a:IsA("Attachment") and b:IsA("Attachment") then
					local rel = a.CFrame * b.CFrame:Inverse()
					local s, r, u, l = handle.Size / 2, rel.RightVector, rel.UpVector, rel.LookVector
					local ex = math.abs(r.X) * s.X + math.abs(u.X) * s.Y + math.abs(l.X) * s.Z
					local ey = math.abs(r.Y) * s.X + math.abs(u.Y) * s.Y + math.abs(l.Y) * s.Z
					local ez = math.abs(r.Z) * s.X + math.abs(u.Z) * s.Y + math.abs(l.Z) * s.Z
					if math.abs(y - rel.Y) < ey then
						x1, x2 = math.min(x1, rel.X - ex), math.max(x2, rel.X + ex)
						z1, z2 = math.min(z1, rel.Z - ez), math.max(z2, rel.Z + ez)
					end
					break
				end
			end
		end
	end
	local m = H.HAIR_MAX
	x1, x2 = math.max(x1, -hx - m), math.min(x2, hx + m)
	z2 = math.min(z2, hz + m)
	-- MONGKOL-FIT-001: 前（-Z・額）は髪で広げない。輪のひものまん中を、頭の前の面から FRONT_PAD だけ前に置く（PAD は buildHead で足すので引いておく）
	z1 = -hz - (H.FRONT_PAD or 0.07) + H.PAD
	return (x1 + x2) / 2, (z1 + z2) / 2, (x2 - x1) / 2, (z2 - z1) / 2
end

-- 頭・うでの輪を作ったときの大きさの目印。髪・ぼうし・体は、輪を着けたあとに読みこまれることがある。
-- 見回り（update）で今の目印とくらべ、変わっていたら輪を作り直す（Codex PR #105 P2）
local FIT = "Fit"

local function headKey(char)
	local head = findPart(char, { "Head" })
	if not head then
		return nil
	end
	local y = head.Size.Y * MG.HEAD.LIFT
	local cx, cz, rx, rz = headFit(char, head, y)
	return string.format("%.2f,%.2f,%.2f,%.2f,%.2f", y, cx, cz, rx, rz)
end

local ARM_NAMES = { { "LeftUpperArm", "Left Arm" }, { "RightUpperArm", "Right Arm" } }

local function armKey(char)
	local key = ""
	for _, names in ipairs(ARM_NAMES) do
		local base = findPart(char, names)
		if base then
			key ..= string.format("%s:%.2f,%.2f,%.2f;", base.Name, base.Size.X, base.Size.Y, base.Size.Z)
		end
	end
	return key
end

-- 頭のモンコン（輪＋後ろにたれる 2 本のひも）。colorIndex は MG.HEAD.PALETTE の番号
-- GEAR-REAL-001: メッシュ（布を巻いてよった輪と後ろのしっぽ・Config.GEAR_REAL）があれば、それを頭の大きさにのばして付ける。
-- pattern = よりの 1 本目の色（white・gold・black）。2 本目がえらんだ色。メッシュが無ければ前と同じ部品の輪
local function buildHead(folder, char, colorIndex, pattern)
	local head = findPart(char, { "Head" })
	if not head then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Mongkol"
	model:SetAttribute(FIT, headKey(char))
	local H = MG.HEAD
	local y = head.Size.Y * H.LIFT
	local cx, cz, rx, rz = headFit(char, head, y)
	rx, rz = rx + H.PAD, rz + H.PAD
	-- MONGKOL-FIT-001: 部品の輪のときも、前（額）が低く後ろが高いようにかたむける（Roblox は -Z が前。X の軸で -TILT 回すと後ろが上がる）
	local center = head.CFrame * CFrame.new(cx, y, cz) * CFrame.Angles(math.rad(-(H.TILT or 0)), 0, 0)
	local colors, main = headColors(colorIndex)
	model:SetAttribute("ColorIndex", colorIndex)
	model:SetAttribute("Pattern", pattern)
	local N = Config.GEAR_REAL and Config.GEAR_REAL.NOMINAL
	local R = N and N.mongkolRadius or 0.66
	local scale = Vector3.new(rx / R, (rx + rz) / 2 / R, rz / R)
	-- MONGKOL-FIT-001: 新しい形（Gear_Mongkol2）があればそれ、無ければ前の形（向きと中心は直した）
	-- MONGKOL-FIT-002（Studio で、前が低い形と髪に合わせた広げ方が重なり、前の布が目にかかった）:
	--   新しい形は tiltFix だけ前を上げて付け（12 → 6 度に見せる）、前のひものまん中が FRONT_Y（おでこ）の高さに来るよう、輪のまん中の高さを決める
	local info2 = Config.GEAR_REAL and Config.GEAR_REAL.MESHES and Config.GEAR_REAL.MESHES.Gear_Mongkol2
	local fix = info2 and info2.tiltFix or 0
	local eff = math.rad((info2 and info2.tilt or 0) - fix)
	local y2 = head.Size.Y * (H.FRONT_Y or H.LIFT) + R * math.sin(eff) * scale.Y
	local attach2 = CFrame.new(cx, y2, cz) * CFrame.Angles(math.rad(fix), 0, 0) -- X の軸で + に回すと前（-Z）が上がる
	local mesh = GearLook.put(model, head, "Gear_Mongkol2", "mongkol", pattern or "white", main, attach2, scale)
		or GearLook.put(model, head, "Gear_Mongkol", "mongkol", pattern or "white", main, CFrame.new(cx, y, cz), scale)
	if not mesh then
		MongkolService.buildRing(model, center, rx, H.THICK, H.SEGMENTS, head, rz, colors)
		-- MONGKOL-FIT-001: 後ろ（頭の +Z）へ長くのびて少し上へそる尾 1 本（本物のモンコンの尾）。根元が太く、先が細い。先は白い布
		local L = H.TAIL_BACK or 0.95
		local pieces = 3
		for i = 1, pieces do
			local t0, t1 = (i - 1) / pieces, i / pieces
			local function at(t)
				return Vector3.new(0, 0.2 * t * t, rz - 0.02 + L * t)
			end
			local a, b = at(t0), at(t1)
			local w = H.THICK * (1.2 - 0.6 * t1)
			local piece = newPart("Tail", Vector3.new(w, w, (b - a).Magnitude + 0.04), i % 2 == 1 and main or colors[1])
			piece.CFrame = center * CFrame.lookAt((a + b) / 2, b)
			weld(head, piece)
			piece.Parent = model
		end
		local tip = newPart("TailTip", Vector3.new(H.THICK * 0.7, H.THICK * 0.7, 0.12), colors[1])
		tip.CFrame = center * CFrame.new(0, 0.2, rz - 0.02 + L)
		weld(head, tip)
		tip.Parent = model
	end
	model.Parent = folder
end

-- うでの輪 1 つ分。四角いうでは箱、細いうでは小さな部品をならべただ円の輪
-- （箱だと、角が板のように外へ出る。SpecialMesh の筒は断面がまるにしかならない。2026-11-29 Studio で確認・Codex PR #105 P2）。
-- x・z は外がわの左右・前後の大きさ、height は高さ
local function armPiece(parent, base, name, x, height, z, y, color, boxy)
	local center = base.CFrame * CFrame.new(0, y, 0)
	if boxy then
		local p = newPart(name, Vector3.new(x, height, z), color)
		p.CFrame = center
		weld(base, p)
		p.Parent = parent
	else
		local thick = MG.ARM.THICK
		ringPieces(parent, name, center, (x - thick) / 2, (z - thick) / 2, thick, height, MG.ARM.SEGMENTS, { color }, base)
	end
end

-- 両うでのパープラチアット（上のうでの細い輪）。
-- GEAR-REAL-001（オーナー 2026-12-02「バリエーションも増やして」）: 色ともようをロッカーでえらぶ（前は赤に白い線だけ）。初めは今までと同じ赤。
-- メッシュ（布をよった輪・外がわの結び目・たれる 2 本のはし）があれば、上のうで（R15）の大きさにのばして付ける。無ければ前と同じ部品の輪
local ARM_MESH = { "Gear_PraJiad_L", "Gear_PraJiad_R" }
local function buildArms(folder, char, color, pattern)
	local A = MG.ARM
	local model = Instance.new("Model")
	model.Name = "PraJiad"
	model:SetAttribute(FIT, armKey(char))
	local N = Config.GEAR_REAL and Config.GEAR_REAL.NOMINAL
	for i, names in ipairs(ARM_NAMES) do
		local base = findPart(char, names)
		if base then
			local isUpper = string.find(base.Name, "Upper") ~= nil
			local y = isUpper and 0 or base.Size.Y * 0.3
			local s = base.Size
			local boxy = not isUpper or math.min(s.X, s.Z) >= s.Y * A.BOXY
			local fit = boxy and 1 or A.SLIM_FIT
			local x, z = s.X * fit + A.PAD, s.Z * fit + A.PAD
			local mesh = nil
			if isUpper and N then
				local R, pad = N.praJiadRadius, N.praJiadArmPad
				local hx, hz = s.X * fit / 2 + pad, s.Z * fit / 2 + pad
				mesh = GearLook.put(model, base, ARM_MESH[i], "prajiad", pattern or "plain", color, CFrame.new(0, y, 0),
					Vector3.new(hx / R, (hx + hz) / 2 / R, hz / R))
			end
			if not mesh then
				armPiece(model, base, "Band", x, A.HEIGHT, z, y, color, boxy)
				armPiece(model, base, "Stripe", x + 0.02, A.HEIGHT * 0.3, z + 0.02, y + A.HEIGHT * 0.2, rgb(A.STRIPE), boxy)
			end
		end
	end
	model.Parent = folder
end

-- ロッカーでえらんだうでの輪の色ともよう（データがまだ無ければ初めの赤・無地）
local function armLook(player)
	local data = PlayerData.get(player)
	local loadout = data and data.loadout
	local c = LoadoutTypes.pick(loadout, "praJiad")
	local p = LoadoutTypes.pick(loadout, "praJiadPattern")
	return c and c.color or rgb(MG.ARM.COLOR), p and p.id or "plain", (c and c.id or "red") .. "/" .. (p and p.id or "plain")
end

-- モンコンのよりの柄（着けるたびに 1 つえらぶ）
local function nextPattern()
	local list = Config.GEAR_REAL and Config.GEAR_REAL.MONGKOL_PATTERNS or { "white" }
	return list[math.random(1, #list)]
end

-- 頭のモンコンを外す。ふわっと上がりながら、モンコン台のほうへ動いて消える（だれのモンコンかは出さない）
local function liftOff(model)
	local stand = Workspace:FindFirstChild("MongkhonStand", true)
	local target = stand and stand:IsA("BasePart") and (stand.Position + Vector3.new(0, stand.Size.Y / 2 + 1, 0)) or nil
	local info = TweenInfo.new(MG.LIFT.SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local first = true
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			for _, c in ipairs(p:GetChildren()) do
				if c:IsA("WeldConstraint") then
					c:Destroy()
				end
			end
			p.Anchored = true
			local goal = p.Position + Vector3.new(0, MG.LIFT.UP, 0)
			if target then
				-- 台の近くなら台のほうへ少しよせる（遠いときは上へ上がるだけ）
				-- 横だけ台へよせ、高さは必ず上がる（リングのマットは台より高いので、台の高さへよせると下がって見えた。PR #115 の Studio 確認）
				local toStand = target - p.Position
				if toStand.Magnitude < MG.LIFT.NEAR then
					local side = p.Position:Lerp(target, 0.5)
					goal = Vector3.new(side.X, math.max(p.Position.Y, target.Y) + MG.LIFT.UP * 0.5, side.Z)
				end
			end
			TweenService:Create(p, info, { Position = goal, Transparency = 1 }):Play()
			first = false
		end
	end
	model.Parent = Workspace -- キャラから外す（キャラが消えても、消えるまで動きを見せる）
	task.delay(MG.LIFT.SECONDS + 0.1, function()
		model:Destroy()
	end)
	return not first
end

local state = {} -- [player] = { on = 頭の輪を着けているか, color = 今の色の番号 }
local isInMatch = function(_)
	return false
end
local coachCharacter = function()
	return nil
end

-- P2-MONGKOL-002: 頭の輪は、モンコンを着けているあいだ（準備 OK・街のモンコン）ずっと着けたまま。
-- 試合や練習に出ているかは見ない（「やめる」を押したあと、練習が ABANDON_SECONDS 続くあいだも頭の輪が残っていた。PR #115 の Studio 確認）。
-- リングアウトしたときは FightReady が外れる（FR-2C.2）ので、頭の輪もふわっと外れ、台で着け直すと新しい色になる。
-- うでの輪は前と同じく、試合のあいだ（リングアウト・観戦席でも）も残す
-- GEAR-REAL-001: ロッカーでうでの輪をえらんだときは、少しのあいだ、うでの輪を見せる（えらんだ色ともようが分かるように）
local previewUntil = {} -- [player] = os.clock() の時刻
local PREVIEW_SECONDS = 8

local function wanted(player)
	local head = player:GetAttribute("FightReady") == true or player:GetAttribute("StreetReady") == true
	return head, head or isInMatch(player) or (previewUntil[player] or 0) > os.clock()
end

-- ロッカーでうでの輪の色・もようを変えたとき（Main の SetLoadout から）
function MongkolService.previewArms(player)
	previewUntil[player] = os.clock() + PREVIEW_SECONDS
end

local function update(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char then
		return
	end
	if not hum or hum.Health <= 0 then
		-- たおれたキャラ: 頭の輪はすぐ消す（体といっしょに床へ落ちる見た目にしない・M4。Codex PR #98 P2）。
		-- 生き返ったら、同じ色で着け直す（st.on は変えない）
		local folder = char:FindFirstChild(FOLDER_NAME)
		local headModel = folder and folder:FindFirstChild("Mongkol")
		if headModel then
			headModel:Destroy()
		end
		return
	end
	local st = state[player]
	if not st then
		st = { on = false }
		state[player] = st
	end
	local on, arms = wanted(player)
	if on and not st.on then
		st.color = nextColor(st.color) -- 着けるたびに、前とちがう色
		st.pattern = nextPattern() -- GEAR-REAL-001: よりの柄も、着けるたびにえらぶ
	end
	st.on = on
	local folder = char:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = char
	end
	local headModel = folder:FindFirstChild("Mongkol")
	local armModel = folder:FindFirstChild("PraJiad")
	-- 髪・ぼうし・体があとから読みこまれて大きさが変わったら、同じ色で作り直す（外す動きは出さない）
	if on and headModel and (headModel:GetAttribute(FIT) ~= headKey(char) or headModel:GetAttribute("ColorIndex") ~= st.color) then
		headModel:Destroy()
		headModel = nil
	end
	local armColor, armPattern, armId = armLook(player)
	if arms and armModel and (armModel:GetAttribute(FIT) ~= armKey(char) or armModel:GetAttribute("Look") ~= armId) then
		armModel:Destroy()
		armModel = nil
	end
	if on and not headModel then
		buildHead(folder, char, st.color, st.pattern)
	elseif not on and headModel then
		liftOff(headModel) -- 戦うのをやめた: ふわっと上がって消える（床に落とさない・M4）
	end
	if arms and not armModel then
		buildArms(folder, char, armColor, armPattern)
		local built = folder:FindFirstChild("PraJiad")
		if built then
			built:SetAttribute("Look", armId)
		end
	elseif not arms and armModel then
		armModel:Destroy()
	end
end

-- コーチの人形（1 人の練習）は、パープラチアットだけ着けている（白）
local function updateCoach()
	local char = coachCharacter()
	if typeof(char) == "Instance" and char.Parent and not char:FindFirstChild(FOLDER_NAME) then
		local folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		local look = Config.GEAR_REAL and Config.GEAR_REAL.COACH_PRAJIAD
		local entry = look and LoadoutTypes.getColor("praJiad", look.color)
		buildArms(folder, char, entry and entry.color or rgb(MG.ARM.COACH), look and look.pattern or "plain")
		folder.Parent = char
	end
end

-- deps.isInMatch(player) → bool・deps.coachCharacter() → Model?（SmashMatchService から）
function MongkolService.init(deps)
	if not MG or MG.ENABLED ~= true then
		return
	end
	if deps then
		isInMatch = deps.isInMatch or isInMatch
		coachCharacter = deps.coachCharacter or coachCharacter
	end
	Players.PlayerRemoving:Connect(function(player)
		state[player] = nil
		previewUntil[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(MG.TICK)
			for _, player in ipairs(Players:GetPlayers()) do
				local ok, err = pcall(update, player)
				if not ok then
					warn("[MongkolService] " .. tostring(err))
				end
			end
			pcall(updateCoach)
		end
	end)
end

return MongkolService
