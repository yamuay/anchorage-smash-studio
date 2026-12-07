-- COACH-LOOK-001: コーチの見た目をガネーシャ（オーナーの別のゲーム「アンカレッジの神々のキック」のキャラクター）にする。
-- 15 個の R15 の部品（assets/meshes/coach/ganesha_r15_skin.fbx・部品の名前の骨で skin してあるので、関節で曲げても切れ目が出ない・
-- 上の 2 本のうではあたまの部品にふくめて、体に固定）を 1 回だけ読みこみ、関節（Motor6D）でつないだ R15 の人形を作る。
-- 技の動き（BodyMotion）は R15 の部品の名前で動くので、そのまま使える。読みこんだときに付いてくる関節・骨・AnimationController は使わない。
-- 読みこめないとき（番号なし・審査中・つながらない）は nil を返し、CoachDummy が今までのマネキンを出す。
local InsertService = game:GetService("InsertService")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config)

local CoachLook = {}

local L = Config.COACH_LOOK

-- 関節の位置（足のうらが y=0・前は -Z・studs）。assets/meshes/coach/ganesha_r15.json の joints を Roblox の向き（x→-x, z→y, y→z）に直したもの
local JOINTS = {
	-- 名前 = { 親の部品, 子の部品, 位置 }
	Root = { "HumanoidRootPart", "LowerTorso", Vector3.new(-0.007, 1.436, 0.293) },
	Waist = { "LowerTorso", "UpperTorso", Vector3.new(-0.007, 2.0, 0.321) },
	Neck = { "UpperTorso", "Head", Vector3.new(-0.007, 2.737, 0.359) },
	LeftShoulder = { "UpperTorso", "LeftUpperArm", Vector3.new(-0.807, 2.478, 0.367) },
	LeftElbow = { "LeftUpperArm", "LeftLowerArm", Vector3.new(-1.037, 1.906, 0.39) },
	LeftWrist = { "LeftLowerArm", "LeftHand", Vector3.new(-1.308, 1.397, 0.39) },
	RightShoulder = { "UpperTorso", "RightUpperArm", Vector3.new(0.792, 2.478, 0.351) },
	RightElbow = { "RightUpperArm", "RightLowerArm", Vector3.new(1.023, 1.906, 0.38) },
	RightWrist = { "RightLowerArm", "RightHand", Vector3.new(1.294, 1.396, 0.38) },
	LeftHip = { "LowerTorso", "LeftUpperLeg", Vector3.new(-0.509, 1.291, 0.28) },
	LeftKnee = { "LeftUpperLeg", "LeftLowerLeg", Vector3.new(-0.509, 0.755, 0.271) },
	LeftAnkle = { "LeftLowerLeg", "LeftFoot", Vector3.new(-0.379, 0.274, 0.268) },
	RightHip = { "LowerTorso", "RightUpperLeg", Vector3.new(0.494, 1.291, 0.278) },
	RightKnee = { "RightUpperLeg", "RightLowerLeg", Vector3.new(0.494, 0.755, 0.269) },
	RightAnkle = { "RightLowerLeg", "RightFoot", Vector3.new(0.364, 0.274, 0.267) },
}
local ROOT_SIZE = Vector3.new(2, 2, 1)
-- ぶつかる部品（ほかは CanCollide を切る。R15 のマネキンと同じく、体のまん中と頭だけ）
local SOLID = { LowerTorso = true, UpperTorso = true, Head = true }

local templates = {} -- [PARTS_MODEL] = 作った人形の見本（ServerStorage には置かず、ここで持つ）
local tried = {} -- [PARTS_MODEL] = true（一度ためした）

-- TOWN-GODS-001: 街を歩く神さま（TownGodsService）も同じ作り方で作る。look = { PARTS_MODEL, TEXTURE, JOINTS? }（JOINTS が無ければガネーシャの関節）
local function loadParts(look)
	local ok, container = pcall(function()
		return InsertService:LoadAsset(look.PARTS_MODEL)
	end)
	if not ok or not container then
		warn("[CoachLook] コーチの部品を読みこめない（マネキンで出す）: " .. tostring(container))
		return nil
	end
	local parts = {}
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("MeshPart") then
			parts[d.Name] = d
			for _, ch in ipairs(d:GetChildren()) do
				if ch:IsA("JointInstance") then
					ch:Destroy() -- 読みこみで付いた関節（下で R15 の名前の関節を作り直す）
				end
			end
		end
	end
	return parts, container
end

local function build(look)
	local joints = look.JOINTS or JOINTS
	local parts, container = loadParts(look)
	if not parts then
		return nil
	end
	for _, info in pairs(joints) do
		if not parts[info[2]] then
			warn("[CoachLook] 部品が足りない: " .. info[2])
			container:Destroy()
			return nil
		end
	end
	local model = Instance.new("Model")
	model.Name = "CoachDummy"
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = ROOT_SIZE
	root.Transparency = 1
	root.CanCollide = false
	root.TopSurface, root.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	root.CFrame = CFrame.new(joints.Root[3])
	root.Parent = model
	model.PrimaryPart = root
	local byName = { HumanoidRootPart = root }
	for name, part in pairs(parts) do
		part.Anchored = false
		part.TextureID = "rbxassetid://" .. tostring(look.TEXTURE)
		part.CanCollide = SOLID[name] == true
		part.CanTouch = true
		part.CanQuery = true
		part.CastShadow = true
		part.Massless = false
		part.Parent = model
		byName[name] = part
	end
	for jointName, info in pairs(joints) do
		local p0, p1 = byName[info[1]], byName[info[2]]
		local at = CFrame.new(info[3])
		local m = Instance.new("Motor6D")
		m.Name = jointName
		m.Part0 = p0
		m.Part1 = p1
		m.C0 = p0.CFrame:ToObjectSpace(at)
		m.C1 = p1.CFrame:ToObjectSpace(at)
		m.Parent = p1
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.AutomaticScalingEnabled = false
	humanoid.HipHeight = joints.Root[3].Y - ROOT_SIZE.Y / 2 -- 根の箱の下から足のうら（y=0）まで
	Instance.new("Animator").Parent = humanoid
	humanoid.Parent = model
	container:Destroy()
	return model
end

-- look の人形（R15）を返す。作れないときは nil（一度失敗した look は、その回のサーバーではくり返さない＝待たせない）
local function createFrom(look)
	local key = look.PARTS_MODEL
	if not templates[key] then
		if tried[key] then
			return nil
		end
		tried[key] = true
		local ok, built = pcall(build, look)
		if not ok then
			warn("[CoachLook] 人形を作れない: " .. tostring(built))
			return nil
		end
		templates[key] = built
	end
	return templates[key] and templates[key]:Clone() or nil
end

-- 新しいコーチの人形（R15）を返す。作れないときは nil（CoachDummy がマネキンを出す）
function CoachLook.create()
	if not L or L.ENABLED ~= true or not L.PARTS_MODEL then
		return nil
	end
	return createFrom(L)
end

-- TOWN-GODS-001: 神さまの人形。look = { PARTS_MODEL, TEXTURE, JOINTS = { 名前 = Vector3 } }（足のうらが y=0・前は -Z）
function CoachLook.createLook(look)
	if type(look) ~= "table" or not look.PARTS_MODEL or not look.TEXTURE or type(look.JOINTS) ~= "table" then
		return nil
	end
	local joints = {}
	for name, info in pairs(JOINTS) do
		local at = look.JOINTS[name]
		if typeof(at) ~= "Vector3" then
			warn("[CoachLook] 関節が足りない: " .. name)
			return nil
		end
		joints[name] = { info[1], info[2], at }
	end
	return createFrom({ PARTS_MODEL = look.PARTS_MODEL, TEXTURE = look.TEXTURE, JOINTS = joints })
end

return CoachLook
