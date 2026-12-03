-- P2-SPAR-001: スパーのコーチの動き（近づく・合図・打つ・すき・ガード）。ジムと街で同じ頭を使う（街は TOWN-SPAR-001 で足す）。
-- 打つのは、子と同じ技の通り道（SmashCombatService.attack）に、コーチの代役を通すだけ。1 発のダメージ・ふっとび・届く距離・発生・間かくは
-- §8-SMASH の凍結値のまま。強さの差は Config.SPAR.LEVEL の tell（合図の長さ）・recover（すき）・gap（間かく）だけ。
-- 合図: 打つ前に、コーチの体のふちが黄色く光り、頭の上に「！」（全員に見える・光の演出 OFF でも出す＝ガードの合図なので）。
-- ガード: 同じ技を 2 回続けて当てられると、コーチが体のふちを青くして、次の 1 発を止める（ふつう・つよい）。
-- 物理はサーバーが持つ（CoachDummy が SetNetworkOwner(nil) 済み）。歩く道は MoveTo だけ（道さがしはしない）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local SmashCombatService = require(script.Parent.SmashCombatService)

local SP = Config.SPAR
local C = Config.SMASH.COMBAT

local SparCoach = {}

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

-- 体のふち（Highlight）と頭の上の「！」。1 つのコーチに 1 つずつ作って使い回す
local function marks(model)
	local hl = model:FindFirstChild("SparMark")
	if not hl then
		hl = Instance.new("Highlight")
		hl.Name = "SparMark"
		hl.FillTransparency = 1
		hl.OutlineTransparency = 1
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Adornee = model
		hl.Parent = model
	end
	local head = model:FindFirstChild("Head")
	local bang = head and head:FindFirstChild("SparBang")
	if head and not bang then
		bang = Instance.new("BillboardGui")
		bang.Name = "SparBang"
		bang.Adornee = head
		bang.Size = UDim2.fromOffset(48, 48)
		bang.StudsOffset = Vector3.new(0, 4.2, 0)
		bang.MaxDistance = 80
		bang.AlwaysOnTop = true
		bang.Enabled = false
		bang.Parent = head
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "！"
		label.TextColor3 = rgb(SP.TELL_COLOR)
		label.TextStrokeTransparency = 0
		label.Font = Enum.Font.SourceSansBold
		label.TextScaled = true
		label.Parent = bang
	end
	return hl, bang
end

-- o = {
--   coach = 代役の表（CoachDummy）, level = "easy" | "normal" | "hard",
--   target = function() -> Player?（打つ相手。いなければ home へもどる）,
--   alive = function() -> boolean（false になったら止まる。スパーの番号・コーチが同じかを見る）,
--   home = Vector3?（相手がいないときにもどる場所。nil ならその場で待つ＝街）,
--   canFight = function(Player) -> boolean?（相手が打てる場所にいるか。省略は常に true）,
--   ready = number?（はじめに打たない秒。省略は SP.READY）,
-- }
-- 戻り値: { noteHit = function(gesture), hold = function(seconds) }
--   noteHit: 相手がコーチに技を当てたときに呼ぶ（同じ技 2 回でガード）。hold: この秒は打たない（街で出直したあと・TOWN-SPAR-001）
function SparCoach.start(o)
	local L = SP.LEVEL[o.level]
	local self = {}
	if not L then
		self.noteHit = function() end
		self.hold = function() end
		return self
	end
	local lastGesture, guardUntil = nil, 0
	local nextAt = os.clock() + (o.ready or SP.READY)
	local holdNo = 0 -- hold() のたびに 1 上げる。合図のあと・2 発目の前に変わっていたら、その攻撃は出さない（Codex #235 P2）
	function self.hold(seconds)
		holdNo += 1
		nextAt = math.max(nextAt, os.clock() + seconds)
	end
	function self.noteHit(gesture)
		if not L.guard or typeof(gesture) ~= "string" then
			return
		end
		if gesture == lastGesture then
			lastGesture = nil
			guardUntil = os.clock() + SP.GUARD_SECONDS
			SmashCombatService.setCoachGuard(o.coach, true)
			local target = o.target()
			if target and typeof(target) == "Instance" and SP.TEXT.guard_up then
				Remotes.Ui:FireClient(target, "notice", SP.TEXT.guard_up)
			end
		else
			lastGesture = gesture
		end
	end

	task.spawn(function()
		while o.alive() do
			task.wait(0.1)
			if not o.alive() then
				break
			end
			local model = o.coach.Character
			local root = model and model:FindFirstChild("HumanoidRootPart")
			local humanoid = model and model:FindFirstChildOfClass("Humanoid")
			if not (root and humanoid and humanoid.Health > 0) then
				continue
			end
			local hl, bang = marks(model)
			-- ガードの見た目（真実はサーバーの guarding。止めたら SmashCombatService が外す）
			local guardingNow = SmashCombatService.isGuarding(o.coach)
			if guardingNow and os.clock() > guardUntil then
				SmashCombatService.setCoachGuard(o.coach, false)
				guardingNow = false
			end
			if not (bang and bang.Enabled) then
				hl.OutlineColor = rgb(SP.GUARD_COLOR)
				hl.OutlineTransparency = guardingNow and 0 or 1
			end
			if humanoid.PlatformStand then
				continue -- ふっとんでいる最中は動かない
			end
			local target = o.target()
			local thrp = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
			if not thrp or (o.canFight and not o.canFight(target)) then
				if o.home and flat(root.Position - o.home).Magnitude > 2.5 then
					humanoid:MoveTo(o.home)
				elseif not o.home then
					humanoid:MoveTo(root.Position) -- 街: その場で待つ
				end
				continue
			end
			-- 先に向きを変えてから MoveTo（MoveTo のあとに CFrame を書くと移動が取り消される）
			local p = root.Position
			root.CFrame = CFrame.lookAt(p, Vector3.new(thrp.Position.X, p.Y, thrp.Position.Z))
			local d = flat(thrp.Position - p)
			local dist = d.Magnitude
			local reach = C.REACH.jab
			if dist > reach * SP.APPROACH then
				local stop = thrp.Position - (dist > 0.01 and d.Unit or Vector3.zero) * reach * 0.6
				humanoid:MoveTo(Vector3.new(stop.X, p.Y, stop.Z))
			else
				humanoid:MoveTo(p)
			end
			if os.clock() >= nextAt and dist <= reach + 1.5 then
				local myHold = holdNo
				local move = L.moves[math.random(1, #L.moves)]
				local technique, gesture = move[1], move[2]
				-- 合図（体のふちが黄色・頭の上に「！」）
				humanoid:MoveTo(root.Position)
				hl.OutlineColor = rgb(SP.TELL_COLOR)
				hl.OutlineTransparency = 0
				if bang then
					bang.Enabled = true
				end
				task.wait(L.tell)
				if bang then
					bang.Enabled = false
				end
				hl.OutlineTransparency = 1
				-- 合図のあいだに相手が水・コートに入ったら打たない（Codex #235 P2）
				local t2 = o.target()
				if holdNo ~= myHold then
					continue -- 合図のあいだに出直した（「さあ、こい！」の 1 秒は打たない。nextAt は hold() が決めた）
				end
				if not o.alive() or humanoid.PlatformStand or humanoid.Health <= 0 or (o.canFight and not (t2 and o.canFight(t2))) then
					nextAt = os.clock() + L.gap
					continue
				end
				local t2hrp = t2 and t2.Character and t2.Character:FindFirstChild("HumanoidRootPart")
				if t2hrp then
					local q = root.Position
					root.CFrame = CFrame.lookAt(q, Vector3.new(t2hrp.Position.X, q.Y, t2hrp.Position.Z))
				end
				SmashCombatService.attack(o.coach, technique, gesture)
				-- つよい: ときどき 2 発目（ジャブ → ストレート）。1 発目をガードしていれば、おしたままで 2 発目も止まる
				if L.combo > 0 and math.random() < L.combo then
					task.wait((C.COOLDOWN[technique] or 0.5) + 0.05)
					local t3 = o.target()
					if holdNo == myHold and o.alive() and not humanoid.PlatformStand and not (o.canFight and not (t3 and o.canFight(t3))) then
						SmashCombatService.attack(o.coach, "jab", "straight")
					end
				end
				humanoid:MoveTo(root.Position)
				task.wait(L.recover) -- すき（止まっている。子が打ち返せる時間）
				nextAt = math.max(nextAt, os.clock() + L.gap * (0.85 + 0.3 * math.random())) -- すきのあいだに hold() された分は残す
			end
		end
		-- 片づけ（コーチが残っていれば、印を消す）
		local model = o.coach.Character
		if model and model.Parent then
			local hl = model:FindFirstChild("SparMark")
			if hl then
				hl:Destroy()
			end
			local head = model:FindFirstChild("Head")
			local bang = head and head:FindFirstChild("SparBang")
			if bang then
				bang:Destroy()
			end
		end
		SmashCombatService.setCoachGuard(o.coach, false)
	end)
	return self
end

return SparCoach
