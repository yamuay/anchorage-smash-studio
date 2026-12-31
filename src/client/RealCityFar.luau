-- TOWN-REALMAP-001: 地図どおりの街の、遠くの軽い形（Workspace.Far の fc_<i>_<j>）と、近くの細かいます（Workspace.Fukuoka.Cells の c_<i>_<j>）の切りかえ。
-- ・細かいますが届いたら、そのますの遠い形をかくす。離れて消えたら、また見せる
-- ・こわれた建物があるますは、遠い形（ます 1 つが 1 つのメッシュ）を使わず、残っている建物だけの箱に置きかえる（こわした建物が遠くから見えない）
-- 見た目だけ（当たりなし・本人の画面だけ）。街が無い place・今までの街では何もしない
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local RealCityFar = {}

-- 遠くの箱の色（遠い形のメッシュの絵と同じ並び）
local TINT = {
	Color3.fromRGB(150, 140, 124), Color3.fromRGB(136, 139, 142), Color3.fromRGB(142, 122, 104), Color3.fromRGB(123, 122, 116),
	Color3.fromRGB(158, 149, 137), Color3.fromRGB(115, 123, 130), Color3.fromRGB(132, 108, 91), Color3.fromRGB(108, 102, 96),
}

local function start(down: Instance)
	local far = Workspace:WaitForChild("Far")
	local cells = Workspace:WaitForChild("Fukuoka"):WaitForChild("Cells")
	local rootAttr = down:GetAttribute("Root")
	local root = if typeof(rootAttr) == "CFrame" then rootAttr else CFrame.new()
	local holder = Instance.new("Folder")
	holder.Name = "RealCityFarBoxes"
	holder.Parent = Workspace
	local built: { [string]: Model } = {}

	local function boxes(value: string): Model
		local model = Instance.new("Model")
		for line in string.gmatch(value, "[^\n]+") do
			local id, x, z, hx, hz, a, y0, y1 = string.match(line, "^([^|]+)|([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+)$")
			local nx, nz, nhx, nhz, na, ny0, ny1 = tonumber(x), tonumber(z), tonumber(hx), tonumber(hz), tonumber(a), tonumber(y0), tonumber(y1)
			if id and nx and nz and nhx and nhz and na and ny0 and ny1 then
				local p = Instance.new("Part")
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CastShadow = false
				p.Size = Vector3.new(nhx * 2, ny1 - ny0, nhz * 2)
				p.CFrame = root * CFrame.new(nx, (ny0 + ny1) / 2, nz) * CFrame.Angles(0, math.rad(na), 0)
				p.Material = Enum.Material.Concrete
				p.Color = TINT[(tonumber(string.sub(id, 1, 6), 16) or 0) % #TINT + 1]
				p.Parent = model
			end
		end
		return model
	end

	local function refresh(k: string)
		local near, gone, mesh = cells:FindFirstChild("c_" .. k), down:FindFirstChild(k), far:FindFirstChild("fc_" .. k)
		if mesh and mesh:IsA("BasePart") then
			mesh.Transparency = if near or gone then 1 else 0
		end
		if built[k] then
			built[k]:Destroy();
			(built :: any)[k] = nil
		end
		if gone and gone:IsA("StringValue") and not near then
			local model = boxes(gone.Value)
			model.Parent = holder
			built[k] = model
		end
	end

	local function watchDown(v: Instance)
		if v:IsA("StringValue") then
			v.Changed:Connect(function()
				refresh(v.Name)
			end)
			refresh(v.Name)
		end
	end
	cells.ChildAdded:Connect(function(m)
		refresh(string.sub(m.Name, 3))
	end)
	cells.ChildRemoved:Connect(function(m)
		task.defer(refresh, string.sub(m.Name, 3))
	end)
	down.ChildAdded:Connect(watchDown)
	down.ChildRemoved:Connect(function(v)
		task.defer(refresh, v.Name)
	end)
	far.ChildAdded:Connect(function(m)
		if string.sub(m.Name, 1, 3) == "fc_" then
			refresh(string.sub(m.Name, 4))
		end
	end)
	for _, m in ipairs(cells:GetChildren()) do
		refresh(string.sub(m.Name, 3))
	end
	for _, v in ipairs(down:GetChildren()) do
		watchDown(v)
	end
end

function RealCityFar.init()
	local R = Config.FUKUOKA_TOWN.REALMAP
	if not (type(R) == "table" and R.ENABLED == true and Config.FUKUOKA_TOWN.ENABLED) then
		return
	end
	task.spawn(function()
		-- 用意が無くて今までの街になった place では、いつまでも来ない（ここで待つだけ）
		local down = ReplicatedStorage:WaitForChild("RealCityDown", 120)
		if down then
			start(down)
		end
	end)
end

return RealCityFar
