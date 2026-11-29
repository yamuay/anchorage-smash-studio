-- P2-MONGKOL-001: モンコンとパープラチアット（設計 docs/phase2/FUKUOKA_MUAYTHAI_DESIGN.md 4-1）。見た目だけ。
-- 本物のムエタイでは、モンコン（頭にかける輪）を着けてリングに上がり、試合が始まる前に先生が外す。
-- うでのパープラチアット（布の輪）は、戦っているあいだも着けたまま。ゲームの遊び方（FR-2C.1「モンコンで準備 OK」）は
-- 変えずに、見た目だけをこの順番にする:
--   準備 OK（FightReady）で、試合に出ていない → 頭にモンコン・両うでにパープラチアット
--   試合・練習が始まって出ている（SmashMatchService.isInMatch） → 頭のモンコンがふわっと上がって、モンコン台のほうへ消える。うでの輪は残る
--   街のモンコン（StreetReady） → 着けて STREET_SECONDS 秒で頭のモンコンが外れる（ゴングが無いので）。うでの輪は残る
--   技を出したら（街でもジムでも）、その場で頭のモンコンが外れる＝モンコンを着けたまま戦わない（準備をやめるまで着けない）
--   どれでもない → 何も着けない
-- 当たり・ふっとび・時間（§8-SMASH）・カメラ（S5）・保存・通信（Remote）は変えない。部品は当たりなし（CanCollide/CanTouch/CanQuery = false）。
-- モンコンは床に落ちる・ふまれる見た目にしない（設計 3 章 M4）: 外れるときは上へ上がって消える。
-- Config.SMASH.MONGKOL.ENABLED = false で何もしない（前と同じ）。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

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
-- radiusZ（前後の半径）を渡すと、だ円になる。渡さなければ、まるい輪（モンコン台の輪は前と同じ）
function MongkolService.buildRing(parent, center, radius, thick, segments, base, radiusZ)
	local colors = {}
	for i, c in ipairs(MG.HEAD.COLORS) do
		colors[i] = rgb(c)
	end
	ringPieces(parent, "Rope", center, radius, radiusZ or radius, thick, thick, segments, colors, base)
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
	z1, z2 = math.max(z1, -hz - m), math.min(z2, hz + m)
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

-- 頭のモンコン（輪＋後ろにたれる 2 本のひも）
local function buildHead(folder, char)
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
	local center = head.CFrame * CFrame.new(cx, y, cz)
	MongkolService.buildRing(model, center, rx, H.THICK, H.SEGMENTS, head, rz)
	-- 後ろ（頭の +Z）にたれる短いひも 2 本
	for _, dx in ipairs({ -0.08, 0.08 }) do
		local tail = newPart("Tail", Vector3.new(H.THICK * 0.8, H.TAIL, H.THICK * 0.8), rgb(H.COLORS[1]))
		tail.CFrame = center * CFrame.new(dx, -H.TAIL / 2, rz + H.THICK * 0.3) * CFrame.Angles(math.rad(-12), 0, 0)
		weld(head, tail)
		tail.Parent = model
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

-- 両うでのパープラチアット（上のうでの細い輪。赤に白い細い線。ゲームの色が本物の意味に見えないよう、自分で色はえらばない＝Grok の講評 2026-11-29）
local function buildArms(folder, char, color)
	local A = MG.ARM
	local model = Instance.new("Model")
	model.Name = "PraJiad"
	model:SetAttribute(FIT, armKey(char))
	for _, names in ipairs(ARM_NAMES) do
		local base = findPart(char, names)
		if base then
			local isUpper = string.find(base.Name, "Upper") ~= nil
			local y = isUpper and 0 or base.Size.Y * 0.3
			local s = base.Size
			local boxy = not isUpper or math.min(s.X, s.Z) >= s.Y * A.BOXY
			local fit = boxy and 1 or A.SLIM_FIT
			local x, z = s.X * fit + A.PAD, s.Z * fit + A.PAD
			armPiece(model, base, "Band", x, A.HEIGHT, z, y, color, boxy)
			armPiece(model, base, "Stripe", x + 0.02, A.HEIGHT * 0.3, z + 0.02, y + A.HEIGHT * 0.2, rgb(A.STRIPE), boxy)
		end
	end
	model.Parent = folder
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
				local toStand = target - p.Position
				if toStand.Magnitude < MG.LIFT.NEAR then
					goal = p.Position:Lerp(target, 0.5) + Vector3.new(0, MG.LIFT.UP * 0.5, 0)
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

local state = {} -- [player] = { wasReady, wasInMatch, readyAt, streetAt, taken, notes }
local isInMatch = function(_)
	return false
end
local coachCharacter = function()
	return nil
end

-- 頭の輪を出すか・うでの輪を出すか・外すときに「ふわっと外す」か（試合・街・技で外れた）を決める。
-- 見回りの間（TICK）に「準備 OK → すぐ試合が始まった」となっても、着けた姿を HOLD 秒は見せてから外す（Codex PR #98 P2）。
-- ただし、試合の途中で着け直したとき（前の見回りでもう試合に出ていた）は見せない。
-- 技を出したら（onAttack）、準備をやめるまで頭の輪は着けない（taken）＝モンコンを着けたまま戦わない（Codex PR #97 P2）
local function wanted(player, st, now)
	local ready = player:GetAttribute("FightReady") == true
	local street = player:GetAttribute("StreetReady") == true
	local inMatch = isInMatch(player)
	if not ready and not street then
		st.taken = false
	end
	if ready and not st.wasReady then
		st.readyAt = (not st.wasInMatch) and now or nil
	elseif not ready then
		st.readyAt = nil
	end
	st.wasReady = ready
	st.wasInMatch = inMatch
	if street then
		st.streetAt = st.streetAt or now
	else
		st.streetAt = nil
	end
	local head = false
	if st.taken then
		head = false
	elseif ready then
		head = (not inMatch) or (st.readyAt ~= nil and now - st.readyAt < MG.HOLD)
	elseif street then
		head = now - st.streetAt < MG.STREET_SECONDS
	end
	local arms = ready or street or inMatch
	return head, arms, inMatch or street or st.taken
end

local function update(player, now)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char then
		return
	end
	if not hum or hum.Health <= 0 then
		-- たおれたキャラ: 頭の輪はすぐ消す（体といっしょに床へ落ちる見た目にしない・M4。Codex PR #98 P2）
		local folder = char:FindFirstChild(FOLDER_NAME)
		local headModel = folder and folder:FindFirstChild("Mongkol")
		if headModel then
			headModel:Destroy()
		end
		return
	end
	local st = state[player]
	if not st then
		st = { notes = 0 }
		state[player] = st
	end
	local head, arms, removedByBell = wanted(player, st, now)
	local folder = char:FindFirstChild(FOLDER_NAME)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = char
	end
	local headModel = folder:FindFirstChild("Mongkol")
	local armModel = folder:FindFirstChild("PraJiad")
	-- 髪・ぼうし・体があとから読みこまれて大きさが変わったら、作り直す（外す動き・1 行は出さない）
	if head and headModel and headModel:GetAttribute(FIT) ~= headKey(char) then
		headModel:Destroy()
		headModel = nil
	end
	if arms and armModel and armModel:GetAttribute(FIT) ~= armKey(char) then
		armModel:Destroy()
		armModel = nil
	end
	if head and not headModel then
		buildHead(folder, char)
	elseif not head and headModel then
		if removedByBell then
			-- ゴング（試合・練習の始まり）・街・技を出したときに外れた: ふわっと外す。はじめの NOTE_TIMES 回だけ、本人の画面に 1 行
			liftOff(headModel)
			if st.notes < MG.NOTE_TIMES then
				st.notes += 1
				task.delay(MG.NOTE_DELAY, function()
					if player.Parent then
						Remotes.Ui:FireClient(player, "notice", MG.TEXT.note)
					end
				end)
			end
		else
			headModel:Destroy() -- 準備をやめた: すぐ外す
		end
	end
	if arms and not armModel then
		buildArms(folder, char, rgb(MG.ARM.COLOR))
	elseif not arms and armModel then
		armModel:Destroy()
	end
end

-- 技を受け付けたとき（SmashCombatService.onAttack）。頭の輪を、その場で外す（当たりの確かめより前）
local function onAttack(player)
	if typeof(player) ~= "Instance" then
		return
	end
	local st = state[player]
	if not st then
		st = { notes = 0 }
		state[player] = st
	end
	if not st.taken and (player:GetAttribute("FightReady") == true or player:GetAttribute("StreetReady") == true) then
		st.taken = true
		update(player, os.clock())
	end
end

-- コーチの人形（1 人の練習）は、パープラチアットだけ着けている（白）
local function updateCoach()
	local char = coachCharacter()
	if typeof(char) == "Instance" and char.Parent and not char:FindFirstChild(FOLDER_NAME) then
		local folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		buildArms(folder, char, rgb(MG.ARM.COACH))
		folder.Parent = char
	end
end

-- deps.isInMatch(player) → bool・deps.coachCharacter() → Model?（SmashMatchService から）・deps.onAttack(fn)（SmashCombatService.onAttack）
function MongkolService.init(deps)
	if not MG or MG.ENABLED ~= true then
		return
	end
	if deps then
		isInMatch = deps.isInMatch or isInMatch
		coachCharacter = deps.coachCharacter or coachCharacter
		if deps.onAttack then
			deps.onAttack(function(player)
				local ok, err = pcall(onAttack, player)
				if not ok then
					warn("[MongkolService] " .. tostring(err))
				end
			end)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		state[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(MG.TICK)
			local now = os.clock()
			for _, player in ipairs(Players:GetPlayers()) do
				local ok, err = pcall(update, player, now)
				if not ok then
					warn("[MongkolService] " .. tostring(err))
				end
			end
			pcall(updateCoach)
		end
	end)
end

return MongkolService
