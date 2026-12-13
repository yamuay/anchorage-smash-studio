-- P2-SPAR-001: スパーのコーチの動き（近づく・合図・打つ・すき・ガード）。ジムと街で同じ頭を使う（街は TOWN-SPAR-001 で足す）。
-- 打つのは、子と同じ技の通り道（SmashCombatService.attack）に、コーチの代役を通すだけ。1 発のダメージ・ふっとび・届く距離・発生・間かくは
-- §8-SMASH の凍結値のまま（コーチはハイキック・ひざ・必殺技を使わない）。
-- SPAR-LEVEL-002（オーナー 2026-12-07「いまのつよいをよわいにして、ふつう・つよいをもっと上げて」）: 強さの差は
-- 合図の長さ（tell）・すき（recover）・間かく（gap）に加えて、コーチの「頭のよさ」だけで出す（Config.SPAR.LEVEL の表）:
--   react  … 子が技を出した瞬間に、前でガードする確率（読み）。recoverGuard ならすきの間もガードできる
--   punish … 子が技を出した直後（子の次の技が出せないあいだ）に、すぐ打ち返す確率（打ち終わりをねらう）
--   combo / chain … 2 発目・3 発目を続ける確率と最大の数（間は手でいちばん速く押したときと同じ COOLDOWN）
--   chase  … 子をふっとばしたら、落ちる所へ追いかけて、立ったところを打つ
--   corner … リングのまん中がわへ回りこみ、子をふちへ向けて打つ（ジムだけ）。edge … 自分はふちに近づかない
--   guardWait / flank … 子がガードしていたら、待つ（ふつう）か、横へ回りこんで横から打つ（つよい。ガードは前だけ止める）
--   finisher … 子のゲージがこの % 以上なら、よくとぶ前げりをえらぶ。speed … 歩く速さ。tick … 考える間かく
-- 合図: 打つ前に、コーチの体のふちが黄色く光り、頭の上に「！」（全員に見える・光の演出 OFF でも出す＝ガードの合図なので）。どの強さでも必ず出す。
-- ガード: 同じ技を 2 回続けて当てられると、コーチが体のふちを青くして、次の 1 発を止める（どの強さでも）。
-- 物理はサーバーが持つ（CoachDummy が SetNetworkOwner(nil) 済み）。歩く道は MoveTo だけ（道さがしはしない）。
local Players = game:GetService("Players")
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

-- TOWN-GODS-005: 2 人の「中心どうしの水平の距離」から、大きくした体（Model:ScaleTo）で横にふえた分を引いた距離。
-- ふつうの大きさどうしは、今までどおりの中心どうしの距離（届く距離・近づく所は、この距離で比べる）
local function edgeDist(aModel, aPos, bModel, bPos)
	local d = flat(bPos - aPos)
	local extra = SmashCombatService.wideExtra(aModel, d) + SmashCombatService.wideExtra(bModel, -d)
	return math.max(0, d.Magnitude - extra), extra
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

-- 子が技を出した瞬間を、その子と戦っているコーチの頭へ知らせる（SmashCombatService.onAttack は本物のプレイヤーだけ・当たりの確かめより前に呼ばれる）
local watchers = {} -- [Player] = { [頭] = function() }
SmashCombatService.onAttack(function(attacker)
	local list = watchers[attacker]
	if not list then
		return
	end
	for _, fn in pairs(list) do
		fn()
	end
end)
Players.PlayerRemoving:Connect(function(player)
	watchers[player] = nil
end)

local function watch(player, key, fn)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return
	end
	local list = watchers[player]
	if not list then
		list = {}
		watchers[player] = list
	end
	list[key] = fn
end

local function unwatch(player, key)
	local list = player and watchers[player]
	if list then
		list[key] = nil
		if next(list) == nil then
			watchers[player] = nil
		end
	end
end

local function pick(list)
	return list[math.random(1, #list)]
end

-- o = {
--   coach = 代役の表（CoachDummy）, level = "easy" | "normal" | "hard",
--   target = function() -> Player?（打つ相手。いなければ home へもどる）,
--   alive = function() -> boolean（false になったら止まる。スパーの番号・コーチが同じかを見る）,
--   home = Vector3?（相手がいないときにもどる場所。nil ならその場で待つ＝街）,
--   center = Vector3?, radius = number?（リングのまん中と、コーチが入っていたい半径。ジムだけ。nil なら corner・edge は使わない＝街）,
--   canFight = function(Player) -> boolean?（相手が打てる場所にいるか。省略は常に true）,
--   ready = number?（はじめに打たない秒。省略は SP.READY）,
--   guardText = string?（同じ技 2 回でガードしたときのお知らせ。省略は SP.TEXT.guard_up。TOWN-GODS-001 の神さまは自分の名前で言う）,
--   waitDist = function() -> number?（TOWN-GODS-001 の総攻撃: 数を返すあいだは、子からその距離に立って待ち、打たない＝順番待ち。省略は待たない）,
--   pace = number?（TOWN-GODS-002: すき（recover）と攻める間かく（gap）にかける倍率。1 より小さいほど速く打ってくる。合図（tell）・技の COOLDOWN・
--          1 発の強さは変えない。省略は 1＝ジムと街のスパーは今までどおり）,
--   speedMult = number?, baseSpeed = number?（TOWN-GODS-003: 動く速さ〔表の speed。無い強さは baseSpeed〕にかける倍率。省略は 1＝今までどおり）,
--   speedFor = function(dist: number) -> number?（ROBOT-CHASE-001: 相手との距離〔体のはしから〕に合わせた速さ。nil を返すと表の速さ。省略は表の速さ）,
-- }
-- 戻り値: { noteHit = function(gesture), hold = function(seconds) }
--   noteHit: 相手がコーチに技を当てたときに呼ぶ（同じ技 2 回でガード）。hold: この秒は打たない（街で出直したあと・TOWN-SPAR-001）
function SparCoach.start(o)
	local L = SP.LEVEL[o.level]
	local pace = tonumber(o.pace)
	if L and pace and pace > 0 and pace ~= 1 then
		-- 表（Config.SPAR.LEVEL）はジムのスパーと分け合っているので、写しの数だけ変える
		L = table.clone(L)
		L.recover = L.recover * pace
		L.gap = L.gap * pace
	end
	local speedMult = tonumber(o.speedMult)
	if L and speedMult and speedMult > 0 and speedMult ~= 1 then
		local base = L.speed or tonumber(o.baseSpeed)
		if base then
			L = table.clone(L)
			L.speed = base * speedMult
		end
	end
	local self = {}
	if not L then
		self.noteHit = function() end
		self.hold = function() end
		return self
	end
	local lastGesture, guardUntil = nil, 0
	local nextAt = os.clock() + (o.ready or SP.READY)
	local floorAt = nextAt -- 「よーい」と hold() の、かならず待つ時刻。打ち返し・追いかけで nextAt を早めても、これより前にはしない（Codex #275 P2）
	local holdNo = 0 -- hold() のたびに 1 上げる。合図のあと・2 発目の前に変わっていたら、その攻撃は出さない（Codex #235 P2）
	local state = "idle" -- "tell"（合図）| "swing"（打っている）| "recover"（すき）| "idle"
	local kidSwingAt, punishedAt = -math.huge, -math.huge -- 子が最後に技を出した時刻・打ち返しを決めた（決めなかった）子の技の時刻
	local guardSince = nil -- 子がガードを始めたのを見た時刻（guardWait 用）
	local flankSign = 1
	local key = {} -- この頭のしるし（watchers の鍵）
	local watched = nil -- いま知らせを受けている子
	function self.hold(seconds)
		holdNo += 1
		floorAt = math.max(floorAt, os.clock() + seconds)
		nextAt = math.max(nextAt, floorAt)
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
			local text = o.guardText or SP.TEXT.guard_up
			if target and typeof(target) == "Instance" and text then
				Remotes.Ui:FireClient(target, "notice", text)
			end
		else
			lastGesture = gesture
		end
	end

	-- 子が技を出した瞬間（当たりの確かめは WINDUP 秒あと）。react の確率で、前でガードする（止めるのは次の 1 発だけ・SmashCombatService.blockHit）
	local function onKidSwing()
		local now = os.clock()
		kidSwingAt = now
		if (L.react or 0) <= 0 or not o.alive() then
			return
		end
		if state == "tell" or state == "swing" or (state == "recover" and not L.recoverGuard) then
			return -- 合図・打っている最中はガードできない。すきの間は recoverGuard の強さだけ
		end
		if SmashCombatService.isGuarding(o.coach) then
			return
		end
		local model = o.coach.Character
		local root = model and model:FindFirstChild("HumanoidRootPart")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		if not (root and humanoid and humanoid.Health > 0) or humanoid.PlatformStand then
			return
		end
		local target = o.target()
		local thrp = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
		if not thrp or edgeDist(model, root.Position, target.Character, thrp.Position) > C.REACH.frontKick + 1 then
			return -- とどかない所の空ぶりにはガードしない
		end
		if math.random() >= L.react then
			return
		end
		local p = root.Position
		root.CFrame = CFrame.lookAt(p, Vector3.new(thrp.Position.X, p.Y, thrp.Position.Z)) -- 前で受ける
		SmashCombatService.setCoachGuard(o.coach, true)
		guardUntil = math.max(guardUntil, now + (L.reactHold or 0.6))
		local hl = model:FindFirstChild("SparMark")
		if hl then
			hl.OutlineColor = rgb(SP.GUARD_COLOR)
			hl.OutlineTransparency = 0
		end
	end

	-- ジム: まん中から radius より外の点は、半径の上へもどす（edge の強さだけ）
	local function keepIn(v, y)
		if L.edge and o.center and o.radius then
			local off = flat(v - o.center)
			if off.Magnitude > o.radius then
				v = o.center + off.Unit * o.radius
			end
		end
		return Vector3.new(v.X, y, v.Z)
	end

	-- 打つまえに、相手がまだ打てる所にいるか
	local function stillOn(humanoid)
		local t = o.target()
		return o.alive() and not humanoid.PlatformStand and humanoid.Health > 0 and not (o.canFight and not (t and o.canFight(t)))
			and not (o.waitDist and o.waitDist()), t -- 順番待ちになったら、合図のあと・連打の続きも打たない（Codex #281 P2）
	end

	task.spawn(function()
		while o.alive() do
			task.wait(L.tick or 0.1)
			if not o.alive() then
				break
			end
			local model = o.coach.Character
			local root = model and model:FindFirstChild("HumanoidRootPart")
			local humanoid = model and model:FindFirstChildOfClass("Humanoid")
			if not (root and humanoid and humanoid.Health > 0) then
				continue
			end
			local wantSpeed = L.speed
			if o.speedFor then
				local t0 = o.target()
				local thrp0 = t0 and t0.Character and t0.Character:FindFirstChild("HumanoidRootPart")
				if thrp0 then
					wantSpeed = tonumber(o.speedFor(edgeDist(model, root.Position, t0.Character, thrp0.Position))) or wantSpeed
				end
			end
			if wantSpeed and humanoid.WalkSpeed ~= wantSpeed then
				humanoid.WalkSpeed = wantSpeed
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
			if target ~= watched then
				unwatch(watched, key)
				watched = target
				watch(target, key, onKidSwing)
			end
			local thrp = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
			if not thrp or (o.canFight and not o.canFight(target)) then
				if o.home and flat(root.Position - o.home).Magnitude > 2.5 then
					humanoid:MoveTo(o.home)
				elseif not o.home then
					humanoid:MoveTo(root.Position) -- 街: その場で待つ
				end
				continue
			end
			local now = os.clock()
			local thum = target.Character:FindFirstChildOfClass("Humanoid")
			local p = root.Position
			-- 先に向きを変えてから MoveTo（MoveTo のあとに CFrame を書くと移動が取り消される）
			root.CFrame = CFrame.lookAt(p, Vector3.new(thrp.Position.X, p.Y, thrp.Position.Z))
			local d = flat(thrp.Position - p)
			local dist, wide = edgeDist(model, p, target.Character, thrp.Position) -- TOWN-GODS-005: 大きい神さまは、体のはしから測る（wide = 横にふえた分）
			local reach = C.REACH.jab
			-- 順番待ち（総攻撃で、打つ神さまの数をしぼる）: 子のまわりの輪に立ち、打たない。順番が来ても、すぐには打たない（合図より前に少し間）
			local waitDist = o.waitDist and o.waitDist()
			if waitDist then
				local toMe = dist > 0.01 and -d.Unit or Vector3.xAxis
				if math.abs(dist - waitDist) > 1.5 then
					humanoid:MoveTo(thrp.Position + toMe * (waitDist + wide))
				else
					humanoid:MoveTo(p)
				end
				nextAt = math.max(nextAt, now + 0.8)
				continue
			end
			-- 追いかける: 子がふっとんでいる間は、落ちる所へ走り、立ったらすぐ打てるようにする
			if L.chase and thum and thum.PlatformStand then
				local v = flat(thrp.AssemblyLinearVelocity)
				local land = thrp.Position + v * 0.25
				local toMe = flat(p - land)
				local stop = land + (toMe.Magnitude > 0.01 and toMe.Unit or Vector3.zero) * (reach * 0.6 + wide)
				humanoid:MoveTo(keepIn(stop, p.Y))
				nextAt = math.max(floorAt, math.min(nextAt, now + C.KB_STUN * 0.5))
				continue
			end
			-- 子のガードを読む
			local kidGuard = SmashCombatService.isGuarding(target)
			if kidGuard then
				guardSince = guardSince or now
			else
				guardSince = nil
			end
			local kidLook = flat(thrp.CFrame.LookVector)
			local inFront = kidLook.Magnitude > 0.01 and dist > 0.01 and kidLook.Unit:Dot(-d.Unit) >= (Config.SMASH.GUARD.FRONT_DOT - 0.1)
			local flanking = kidGuard and inFront and L.flank
			-- 立つ場所を決める
			local stop
			if flanking then
				-- 横へ回りこむ（ガードは前から来た技だけ止める）
				local right = flat(thrp.CFrame.RightVector)
				right = right.Magnitude > 0.01 and right.Unit or Vector3.xAxis
				if right:Dot(-d) < 0 then
					flankSign = -1
				elseif right:Dot(-d) > 0 then
					flankSign = 1
				end
				stop = thrp.Position + right * flankSign * (reach * 0.7 + wide)
			elseif dist > reach * SP.APPROACH or (L.corner and o.center) then
				local toMe = dist > 0.01 and -d.Unit or Vector3.xAxis
				local dir = toMe
				if L.corner and o.center then
					-- リングのまん中がわから打つ（ふっとぶ向き＝コーチ → 子なので、子はふちへとぶ）
					local toC = flat(o.center - thrp.Position)
					if toC.Magnitude > 2 then
						local mix = toMe + toC.Unit * 1.5
						dir = mix.Magnitude > 0.01 and mix.Unit or toMe
					end
				end
				stop = thrp.Position + dir * (reach * 0.6 + wide)
			end
			if stop then
				humanoid:MoveTo(keepIn(stop, p.Y))
			else
				humanoid:MoveTo(p)
			end
			-- 打ち返し: 子が技を出した直後（子の次の技はまだ出せない）。1 回の技につき 1 回だけ確率を見る
			local punishing = false
			if (L.punish or 0) > 0 and now >= floorAt and kidSwingAt > punishedAt and now - kidSwingAt <= C.COOLDOWN.jab and dist <= reach + 1.5 then
				punishedAt = kidSwingAt
				if math.random() < L.punish then
					punishing = true
					nextAt = math.max(floorAt, math.min(nextAt, now))
				end
			end
			if os.clock() < nextAt or dist > reach + 1.5 then
				continue
			end
			-- 子がガード中で、前にいる: ふつうは少し待つ・つよいは回りこむまで打たない
			if kidGuard and inFront and not punishing then
				if flanking then
					continue
				end
				if L.guardWait and guardSince and now - guardSince < L.guardWait then
					continue
				end
			end
			local myHold = holdNo
			local move
			if L.finisher and SmashCombatService.gaugeOf(target) >= L.finisher then
				move = { "frontKick", "middleKick" } -- よくとぶ前げりでしめる
			else
				move = pick(L.moves)
			end
			local technique, gesture = move[1], move[2]
			-- 合図（体のふちが黄色・頭の上に「！」）。どの強さでも出す
			state = "tell"
			humanoid:MoveTo(root.Position)
			hl.OutlineColor = rgb(SP.TELL_COLOR)
			hl.OutlineTransparency = 0
			if bang then
				bang.Enabled = true
			end
			task.wait(punishing and (L.punishTell or L.tell) or L.tell)
			if bang then
				bang.Enabled = false
			end
			hl.OutlineTransparency = 1
			-- 合図のあいだに相手が水・コートに入ったら打たない（Codex #235 P2）
			local ok, t2 = stillOn(humanoid)
			if holdNo ~= myHold then
				state = "idle"
				continue -- 合図のあいだに出直した（「さあ、こい！」の 1 秒は打たない。nextAt は hold() が決めた）
			end
			if not ok then
				state = "idle"
				nextAt = os.clock() + L.gap
				continue
			end
			local function face()
				local hrp = t2 and t2.Character and t2.Character:FindFirstChild("HumanoidRootPart")
				if hrp then
					local q = root.Position
					root.CFrame = CFrame.lookAt(q, Vector3.new(hrp.Position.X, q.Y, hrp.Position.Z))
				end
				return hrp
			end
			face()
			state = "swing"
			SmashCombatService.attack(o.coach, technique, gesture)
			-- 続けて打つ（combo の確率で、chain 回まで）。間は前と次の技の COOLDOWN の長いほう（手で押せる間かく）。
			-- 1 発目をガードされていれば、子はおしたままで続きも止められる
			local prev = technique
			for i = 1, (L.chain or 0) do
				if math.random() >= (L.combo or 0) then
					break
				end
				local nx = SP.CHAIN[i] or SP.CHAIN[#SP.CHAIN]
				-- 前の技と次の技の COOLDOWN の長いほうを待つ（SmashCombatService.attack は「次の技」の COOLDOWN で受け付けを見る。Codex #275 P2。
				-- 前の技の分も待つのは、やさしい＝前のつよいの 2 発目の間を変えないため）
				task.wait(math.max(C.COOLDOWN[prev] or 0.5, C.COOLDOWN[nx[1]] or 0.5) + 0.05)
				local ok2
				ok2, t2 = stillOn(humanoid)
				if holdNo ~= myHold or not ok2 then
					break
				end
				local hrp = face()
				if not hrp or edgeDist(model, root.Position, t2.Character, hrp.Position) > C.REACH.frontKick + 0.5 then
					break -- とどかない（ふっとんで遠い）なら空ぶりしない。追いかけるほうにまかせる
				end
				SmashCombatService.attack(o.coach, nx[1], nx[2])
				prev = nx[1]
			end
			state = "recover"
			humanoid:MoveTo(root.Position)
			task.wait(L.recover) -- すき（止まっている。子が打ち返せる時間）
			state = "idle"
			nextAt = math.max(nextAt, os.clock() + L.gap * (0.85 + 0.3 * math.random())) -- すきのあいだに hold() された分は残す
		end
		-- 片づけ（コーチが残っていれば、印を消す）
		unwatch(watched, key)
		watched = nil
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
