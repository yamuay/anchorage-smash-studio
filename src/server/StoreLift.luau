--!strict
-- STORE-GYMS-001（オーナー 2027-01-01「長浜のジムはキテラタウン福岡長浜にあるので、建物を再現してその上に長浜のジムを配置してください」）:
-- 長浜のジムはビルの屋上にある。下の道の入口と屋上を、エレベーターで行き来する。赤い戸の前に立つだけで動く（おすボタンは作らない）。
-- 場所は RealCity.lift()（place の ServerStorage.RealCity.Places）。無い place では何もしない。
-- 決めるのはサーバーだけ（Remote なし・保存なし）。1 倍の体の時だけ。だれかと勝負している間・はじめての体験の間は動かない。
-- 街から帰る道なので、街のモンコンを着けたままでも乗れる（モンコンの決まりは、今までどおり StreetFightService が見る）
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local RealCity = require(script.Parent.RealCity)
local RankService = require(script.Parent.RankService)

local StoreLift = {}

local L = Config.STORE_GYMS.LIFT
local lastRide: { [Player]: number } = {}
local outside: { [Player]: boolean } = {} -- 着いた戸の前から、いちど はなれたか（はなれるまで、次は動かない）

-- 戸の前（戸から前へ DEPTH・幅 WIDTH）に立っているか。cf = 戸の前の床のまん中・前が −Z
local function atDoor(cf: CFrame, foot: Vector3): boolean
	local p = cf:PointToObjectSpace(foot)
	return math.abs(p.X) <= L.WIDTH / 2 and math.abs(p.Z) <= L.DEPTH / 2 and p.Y > -2 and p.Y < 8
end

local function sign(parent: Instance, name: string, cf: CFrame, text: string)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.CFrame = cf * CFrame.new(0, L.SIGN_HEIGHT, 0)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(12, 2.6)
	gui.MaxDistance = L.SIGN_DISTANCE
	gui.LightInfluence = 0
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(24, 30, 46)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Text = text
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = label
	part.Parent = parent
end

local function step(player: Player, lift: { low: CFrame, high: CFrame })
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and hum and hum.Health > 0 and root and root:IsA("BasePart")) then
		return
	end
	local lift_ = hum.HipHeight + root.Size.Y / 2
	local foot = root.Position - Vector3.new(0, lift_, 0)
	local low, high = atDoor(lift.low, foot), atDoor(lift.high, foot)
	if not (low or high) then
		outside[player] = true
		return
	end
	local now = os.clock()
	if outside[player] == false or now - (lastRide[player] or -math.huge) < L.GAP then
		return
	end
	if RankService.moveBusy(player) then
		return
	end
	local to = if low then lift.high else lift.low
	-- 何人かが続けて乗っても重ならないように、少しずつ横へずらす
	local side = ((player.UserId % 3) - 1) * 3
	local at = to * CFrame.new(side, lift_ + 0.5, -L.DEPTH / 2 - 4)
	local offset = root.CFrame:ToObjectSpace(char:GetPivot())
	lastRide[player] = now
	outside[player] = false
	char:PivotTo(at * offset)
	root.AssemblyLinearVelocity = Vector3.zero
	RankService.moved(player, at.Position)
end

function StoreLift.init()
	task.spawn(function()
		local lift = nil
		for _ = 1, 60 do -- 街ができるまで待つ
			lift = RealCity.lift()
			if lift then
				break
			end
			task.wait(1)
		end
		if not lift then
			return
		end
		local folder = Instance.new("Folder")
		folder.Name = "StoreLift"
		sign(folder, "LiftUp", lift.low, L.TEXT.up)
		sign(folder, "LiftDown", lift.high, L.TEXT.down)
		folder.Parent = Workspace
		Players.PlayerRemoving:Connect(function(player)
			lastRide[player], outside[player] = nil, nil
		end)
		while true do
			task.wait(L.CHECK)
			for _, player in ipairs(Players:GetPlayers()) do
				step(player, lift)
			end
		end
	end)
end

return StoreLift
