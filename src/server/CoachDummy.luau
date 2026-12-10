-- P1-SMASH-004: コーチダミー（1 人で練習するときの相手）。常に FightReady・攻撃しない（SPEC S4）。
-- 本物の Player ではない「代役」の表（Character・UserId・SetAttribute・Parent）として、FightReadyService・SmashCombatService にそのまま渡せる
-- （それらは Instance かどうかを見て、通信は本物の Player にだけ送る）。
-- 見た目は COACH-LOOK-001 のガネーシャ（CoachLook）。読みこめなければ R15 のマネキン、それも取れなければ四角い人形。
local Players = game:GetService("Players")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)
local CoachLook = require(script.Parent.CoachLook)

local CoachDummy = {}

local COACH_USER_ID = -1000

local function paint(model)
	local C = Config.COLORS
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			local n = d.Name
			if n:find("Hand") or n:find("Head") then
				d.Color = Color3.fromRGB(255, 214, 170)
			elseif n:find("Leg") or n:find("Foot") then
				d.Color = C.navy
			else
				d.Color = C.yellow
			end
		end
	end
end

-- 取れなければ四角い人形（R6 の関節）
local function blockyRig()
	local model = Instance.new("Model")
	local function part(name, size, color)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local C = Config.COLORS
	local root = part("HumanoidRootPart", Vector3.new(2, 2, 1), C.yellow)
	root.Transparency = 1
	local torso = part("Torso", Vector3.new(2, 2, 1), C.yellow)
	local head = part("Head", Vector3.new(2, 1, 1), Color3.fromRGB(255, 214, 170))
	local la = part("Left Arm", Vector3.new(1, 2, 1), Color3.fromRGB(255, 214, 170))
	local ra = part("Right Arm", Vector3.new(1, 2, 1), Color3.fromRGB(255, 214, 170))
	local ll = part("Left Leg", Vector3.new(1, 2, 1), C.navy)
	local rl = part("Right Leg", Vector3.new(1, 2, 1), C.navy)
	local function joint(name, p0, p1, c0, c1)
		local m = Instance.new("Motor6D")
		m.Name, m.Part0, m.Part1, m.C0, m.C1 = name, p0, p1, c0, c1
		m.Parent = p0
	end
	local rootRot = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
	joint("RootJoint", root, torso, rootRot, rootRot)
	joint("Neck", torso, head, CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0))
	joint("Right Shoulder", torso, ra, CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), CFrame.new(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0))
	joint("Left Shoulder", torso, la, CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), CFrame.new(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0))
	joint("Right Hip", torso, rl, CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), CFrame.new(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0))
	joint("Left Hip", torso, ll, CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), CFrame.new(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0))
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.Parent = model
	model.PrimaryPart = root
	return model
end

local function makeModel(godLook)
	local look = if godLook then CoachLook.createLook(godLook) else CoachLook.create()
	if look then
		return look
	end
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	end)
	if ok and model then
		paint(model)
		return model
	end
	return blockyRig()
end

-- position: 立たせる場所（足もとの少し上）。parent: Workspace など。戻り値: 代役の表（fighter）・モデル
-- opts（TOWN-GODS-001・なくてよい）: { look = 神さまの見た目（CoachLook.createLook の表）, tag = 名前札の言葉, model = できあがった R15 の人形（TOWN-ROBOT-001） }
function CoachDummy.create(position, parent, opts)
	opts = opts or {}
	local model = opts.model or makeModel(opts.look) -- TOWN-ROBOT-001: できあがった人形（R15）をそのまま使うときは opts.model
	model.Name = "CoachDummy"
	local root = model:FindFirstChild("HumanoidRootPart")
	model:PivotTo(CFrame.new(position))
	model.Parent = parent
	-- 物理はサーバーが持つ（近くのプレイヤーに渡るとサーバーのふっとび・MoveTo が効かなくなる）
	if root then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- 頭上の名前は自分で付ける
		humanoid.BreakJointsOnDeath = false
	end

	-- 頭の上の名前札（固定の短い言葉）
	local head = model:FindFirstChild("Head")
	if head then
		local gui = Instance.new("BillboardGui")
		gui.Name = "CoachTag"
		gui.Adornee = head
		gui.Size = UDim2.fromOffset(110, 34)
		gui.StudsOffset = Vector3.new(0, 2.2, 0)
		gui.MaxDistance = 60
		gui.Parent = head
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundColor3 = Color3.fromRGB(255, 250, 240)
		label.BackgroundTransparency = 0.05
		label.Text = opts.tag or "ガネーシャ"
		label.TextColor3 = Color3.fromRGB(30, 40, 70)
		label.Font = Enum.Font.SourceSansBold
		label.TextScaled = true
		label.Parent = gui
		Instance.new("UICorner", label).CornerRadius = UDim.new(0, 10)
	end

	local fighter = {
		Character = model,
		UserId = COACH_USER_ID,
		Name = "Coach",
		Parent = true,
		IsCoach = true,
		SetAttribute = function() end,
		GetAttribute = function()
			return nil
		end,
	}
	return fighter, model, root
end

function CoachDummy.isCoach(fighter)
	return type(fighter) == "table" and fighter.IsCoach == true
end

return CoachDummy
