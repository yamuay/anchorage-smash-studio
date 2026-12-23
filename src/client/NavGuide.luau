-- NAV-10MIN-001（オーナー 2026-12-23「プレイ時間が10分を超えるまで、次にやることと向かうところのナビゲーションが出るようにしてください」）:
-- 入ってから Config.NAV_GUIDE.SECONDS 秒（10 分）の間、上の細い帯に「次にやること」を 1 つだけ出し、向かう所があれば帯の下に矢印と きょりを出す。
-- 本人の画面だけの見た目。もう届いている様子（属性 StreetReady・BodyScale・BodySizing・BodyCoolEnd・FightReady、光る輪の場所、街の範囲）から
-- クライアントで決める。サーバーへは何も送らない・新しい Remote なし・保存なし・解析に送らない・ごほうびなし・時間で引きとめる文は出さない。
-- 出す文は 1 つだけ（NEXT-GOAL-001 の「目当ては 1 つ」と同じ考え）:
--   ジム・ホール                         → とびらから街へ（矢印 = 街がわの扉の前・サーバーが Workspace の属性 NavTownDoor に書く）
--   街・モンコンなし                     → 緑のボタンでモンコン
--   街・モンコンあり・1 倍・待ちの間     → あと○秒でまた大きくなれる
--   街・モンコンあり・1 倍               → 「大きく」で 13 倍
--   街・モンコンあり・13 倍              → 次の光るビル（矢印 = 光る輪のビル）
-- 帯そのもの（出す・かくす・ほかの文との順番）は SmashHud が決める。はじめての体験・試合・リングのそば・大はにわのウェーブの文が先。
-- Config.NAV_GUIDE.ENABLED = false で前と同じ
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local Arena = require(Shared.Arena)
local TownScale = require(Shared.TownScale)

local UI = require(script.Parent.UI)
local ClientState = require(script.Parent.ClientState)

local N = Config.NAV_GUIDE
local player = Players.LocalPlayer

local NavGuide = {}

local startAt = os.clock()
local ringAt: Vector3? = nil -- 今の光る輪のビルの場所（サーバーの giantTarget）
local arrowHolder, arrowMark, arrowDist
local shown = false
local onChange: (() -> ())? = nil
local lastText: string? = nil
local expired = false -- 入ってから SECONDS 秒がすぎた（もう出さない）
local ringConn: RBXScriptConnection? = nil

local function enabled(): boolean
	return type(N) == "table" and N.ENABLED == true and type(N.SECONDS) == "number" and type(N.TEXT) == "table"
end

local function rootPos(): Vector3?
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position
	end
	return nil
end

-- 今の「次にやること」と、向かう所（なければ nil）と、着いたと見るきょり。出さない時は nil
local function current(): (string?, Vector3?, number?)
	if expired or not enabled() then
		return nil, nil, nil
	end
	if ClientState.mode ~= "lobby" or player:GetAttribute("FightReady") == true or player:GetAttribute("GiantTry") == true then
		return nil, nil, nil
	end
	local pos = rootPos()
	if not pos then
		return nil, nil, nil
	end
	local T = N.TEXT
	if not Arena.inTown(pos) then
		local door = Workspace:GetAttribute("NavTownDoor")
		if typeof(door) ~= "Vector3" then
			return nil, nil, nil -- 街がない place・まだ場所が届いていない
		end
		-- Codex A1 P2: 扉は、通るまで矢印を出す（街に入ると次の案内に変わる）
		return T.to_town, door, if type(N.NEAR_DOOR) == "number" then N.NEAR_DOOR else 6
	end
	if player:GetAttribute("StreetReady") ~= true then
		return T.mongkol, nil, nil
	end
	local scale = player:GetAttribute("BodyScale")
	local big = type(scale) == "number" and scale > 1
	if player:GetAttribute("BodySizing") == true then
		return nil, nil, nil -- 大きさが変わっている最中は出さない（ちらつかせない）
	end
	if big then
		-- Codex A1 P2: 光る輪が出ていない時（輪が無効・近くにビルがない）は「次の光るビル」と言わない
		if ringAt == nil then
			return nil, nil, nil
		end
		return T.smash, ringAt, if type(N.NEAR) == "number" then N.NEAR else 30
	end
	-- Codex A1 P2: 今は大きくなれない時（大きさの切りかえがない・街の 1 対 1 などで止められている）は「大きく」と言わない
	local sizeOn = (TownScale :: any).SIZE ~= nil -- 「大きく」のボタンがある時だけ（SizeClient と同じ見方）
	if not sizeOn or player:GetAttribute("BodySizeLocked") == true then
		return nil, nil, nil
	end
	local coolEnd = player:GetAttribute("BodyCoolEnd")
	if type(coolEnd) == "number" then
		local left = math.ceil(coolEnd - Workspace:GetServerTimeNow())
		if left > 0 then
			return string.format(T.cool, left), nil, nil
		end
	end
	return T.grow, nil, nil
end

-- 矢印と赤い線を、いっしょに消す（Codex A2 P1: 線だけ古い場所に残さない）
local beamRef: Beam? = nil
local function hideAll()
	if arrowHolder then
		arrowHolder.Visible = false
	end
	if beamRef then
		beamRef.Enabled = false
	end
end

-- 見直した結果（CHECK 秒ごと。Codex A1 P2: 毎コマは調べない）
local curText: string? = nil
local curTarget: Vector3? = nil
local curNear: number? = nil

-- SmashHud が、帯に出す文を聞く
function NavGuide.text(): string?
	return curText
end

-- SmashHud が、今この案内を帯に出しているか（出していなければ矢印もかくす）と、帯の板・矢印を下げる高さを知らせる
function NavGuide.setShown(on: boolean, pill: GuiObject?, extraY: number?)
	shown = on
	if arrowHolder then
		if pill and arrowHolder.Parent ~= pill then
			arrowHolder.Parent = pill
		end
		local y = 4 + (extraY or 0)
		if arrowHolder.Position.Y.Offset ~= y then
			arrowHolder.Position = UDim2.new(0.5, 0, 1, y)
		end
		if not on then
			hideAll() -- Codex A2 P1: 矢印といっしょに赤い線も消す
		end
	end
end

-- 文が変わった時（秒の数字が変わった時もふくむ）に呼ぶ先（SmashHud の帯の書き直し）
function NavGuide.onChange(fn: () -> ())
	onChange = fn
end

function NavGuide.init()
	if not enabled() then
		return
	end
	arrowHolder = UI.frame(UI.gui, UDim2.fromOffset(112, 32), UDim2.new(0.5, 0, 1, 4), UI.colors.panel, { anchor = Vector2.new(0.5, 0), radius = 16, transparency = 0.2 })
	arrowHolder.Name = "NavArrow"
	arrowHolder.Active = false
	arrowHolder.Visible = false
	-- オーナー 2026-12-23「ナビゲーションの赤い矢印が出ると、次の行動につながりやすいです。」: 矢印は赤（色だけに頼らないよう、形ときょりの数字も出す）
	arrowMark = UI.label(arrowHolder, "▲", UDim2.fromOffset(28, 28), UDim2.fromOffset(6, 2), { color = UI.colors.red, maxSize = 28 })
	arrowDist = UI.label(arrowHolder, "", UDim2.new(1, -44, 1, -6), UDim2.fromOffset(38, 3), { color = UI.colors.ink, maxSize = 18 })
	-- 足もとから向かう所へのびる赤い線（本人の画面だけ・当たりなし）
	local beam, a0, a1 = nil, nil, nil
	if N.BEAM == true then
		a0 = Instance.new("Attachment")
		a0.Name = "NavFrom"
		a0.Parent = Workspace.Terrain
		a1 = Instance.new("Attachment")
		a1.Name = "NavTo"
		a1.Parent = Workspace.Terrain
		beam = Instance.new("Beam")
		beam.Name = "NavBeam"
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Color = ColorSequence.new(Color3.fromRGB(235, 50, 50))
		beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.6) })
		beam.FaceCamera = true
		beam.LightEmission = 0.4
		beam.Segments = 1
		beam.Enabled = false
		beam.Parent = Workspace.Terrain
	end
	beamRef = beam
	ringConn = Remotes.Ui.OnClientEvent:Connect(function(event, data)
		if event == "giantTarget" and type(data) == "table" and typeof(data.center) == "Vector3" then
			ringAt = data.center
		elseif event == "giantTargetOff" then
			ringAt = nil
		end
	end)
	local hideArrow = hideAll
	local nextCheck = 0
	local lastMeters, lastWidth = -1, -1
	local conn: RBXScriptConnection? = nil
	conn = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now >= nextCheck then
			nextCheck = now + (if type(N.CHECK) == "number" then N.CHECK else 0.25)
			if now - startAt >= N.SECONDS then
				-- 時間がすぎた: 案内を終わらせ、部品を消して、毎コマの見回りも止める（Codex A1 P2）
				expired = true
				curText, curTarget, curNear = nil, nil, nil
				hideArrow()
				if conn then
					conn:Disconnect()
				end
				if ringConn then
					ringConn:Disconnect()
				end
				arrowHolder:Destroy()
				arrowHolder = nil
				beamRef = nil
				if beam then
					beam:Destroy()
					a0:Destroy()
					a1:Destroy()
				end
				lastText = nil
				if onChange then
					onChange()
				end
				return
			end
			curText, curTarget, curNear = current()
			if curText ~= lastText then
				lastText = curText
				if onChange then
					onChange()
				end
			end
		end
		-- ここから下は、矢印が見える間だけ
		if not (shown and curText ~= nil and curTarget ~= nil) then
			if arrowHolder.Visible or (beam and beam.Enabled) then
				hideArrow()
			end
			return
		end
		local pos = rootPos()
		local cam = Workspace.CurrentCamera
		if not (pos and cam) then
			hideArrow()
			return
		end
		local target = curTarget
		local flat = Vector3.new(target.X - pos.X, 0, target.Z - pos.Z)
		if flat.Magnitude < math.max(curNear or 30, 0.5) then
			hideArrow() -- もう着いている
			return
		end
		local v = cam.CFrame:VectorToObjectSpace(flat)
		arrowMark.Rotation = math.deg(math.atan2(v.X, -v.Z)) -- 上 = カメラの前
		local meters = math.floor(flat.Magnitude * (if type(N.METERS_PER_STUD) == "number" then N.METERS_PER_STUD else 0.28) + 0.5)
		if meters ~= lastMeters then
			lastMeters = meters
			arrowDist.Text = string.format(N.TEXT.dist, meters)
		end
		arrowHolder.Visible = true
		if beam and a0 and a1 then
			-- 足もと（体の大きさに合わせた高さ）から、向かう所の同じ高さへ。太さも体の大きさに合わせる
			local scale = player:GetAttribute("BodyScale")
			local k = if type(scale) == "number" and scale > 1 then scale else 1
			local y = pos.Y - 2.5 * k + 0.6 * k
			a0.WorldPosition = Vector3.new(pos.X, y, pos.Z) + flat.Unit * (3 * k)
			a1.WorldPosition = Vector3.new(target.X, y, target.Z)
			local w = (if type(N.BEAM_WIDTH) == "number" then N.BEAM_WIDTH else 0.8) * k
			if w ~= lastWidth then
				lastWidth = w
				beam.Width0 = w
				beam.Width1 = w
			end
			beam.Enabled = true
		end
	end)
end

return NavGuide
