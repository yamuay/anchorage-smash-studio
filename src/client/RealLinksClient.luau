-- EXPAND-AREAS-002: ほかの人のためにサーバーが出しているまも、自分から 1 km より遠ければ、この画面ではかくす。
-- 見た目だけ。当たりはサーバーが決める。
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Map = require(Shared.RealLinkMap)
local Details = require(script.Parent.RealLinkDetails)

local RealLinksClient = {}

function RealLinksClient.init()
	if not Map.enabled() then
		return
	end
	task.spawn(function()
		local data = ReplicatedStorage:WaitForChild("RealLinkData", 120)
		if not data then
			return
		end
		local known: { [Model]: boolean } = {}
		local hidden: { [Instance]: any } = {}
		local late: { [Model]: RBXScriptConnection } = {} -- かくしたあとで届いた部品もかくす

		local function watch(d: Instance)
			if d:IsA("Model") and d:GetAttribute("LinkBounds") ~= nil then
				known[d] = true
			end
		end
		local function scan()
			local links = Workspace:FindFirstChild("RealLinks")
			if links then
				for _, folder in ipairs(links:GetChildren()) do
					for _, d in ipairs(folder:GetChildren()) do
						watch(d)
					end
				end
			end
			local areas = Workspace:FindFirstChild("RealAreas")
			if areas then
				for _, area in ipairs(areas:GetChildren()) do
					if area:GetAttribute("Connected") == true then
						for _, d in ipairs(area:GetChildren()) do
							watch(d)
						end
					end
				end
			end
		end

		local function hidePart(p: Instance)
			if hidden[p] ~= nil then
				return
			end
			if p:IsA("BasePart") then
				hidden[p] = p.LocalTransparencyModifier
				p.LocalTransparencyModifier = 1
			elseif p:IsA("BillboardGui") or p:IsA("SurfaceGui") or p:IsA("ProximityPrompt") then
				hidden[p] = (p :: any).Enabled
				;(p :: any).Enabled = false
			end
		end
		local function setHidden(m: Model, hide: boolean)
			for _, d in ipairs(m:GetDescendants()) do
				if hide then
					hidePart(d)
				else
					local old = hidden[d]
					if old ~= nil then
						if d:IsA("BasePart") then
							d.LocalTransparencyModifier = old
						elseif d:IsA("BillboardGui") or d:IsA("SurfaceGui") or d:IsA("ProximityPrompt") then
							(d :: any).Enabled = old
						end
						hidden[d] = nil
					end
				end
			end
		end

		local state: { [Model]: boolean } = {}
		local function stopLate(m: Model)
			if late[m] then
				late[m]:Disconnect()
				late[m] = nil
			end
		end
		while true do
			scan()
			local root = data:GetAttribute("Root")
			local player = Players.LocalPlayer
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local at: Vector3? = nil
			if hrp and hrp:IsA("BasePart") then
				at = hrp.Position
			elseif Workspace.CurrentCamera then
				at = Workspace.CurrentCamera.CFrame.Position
			end
			if typeof(root) == "CFrame" and at then
				local q = (root :: CFrame):PointToObjectSpace(at :: Vector3)
				local show = {}
				local near: { [Model]: boolean } = {}
				for m in pairs(known) do
					if not m:IsDescendantOf(Workspace) then
						-- しまったますは、次に出た時に新しく届く
						for _, d in ipairs(m:GetDescendants()) do
							local old = hidden[d]
							if old ~= nil then
								if d:IsA("BasePart") then
									d.LocalTransparencyModifier = old
								elseif d:IsA("BillboardGui") or d:IsA("SurfaceGui") or d:IsA("ProximityPrompt") then
									(d :: any).Enabled = old
								end
								hidden[d] = nil
							end
						end
						stopLate(m)
						known[m] = nil
						state[m] = nil
					else
						local lo, hi = m:GetAttribute("LinkBounds"), m:GetAttribute("LinkMax")
						if typeof(lo) == "Vector3" and typeof(hi) == "Vector3" then
							local dist = Map.rectDistance(q.X, q.Z, lo.X, lo.Z, hi.X, hi.Z)
							if dist <= 105 * Map.M and m:GetAttribute("NearDetails") then
								near[m] = true
							end
							if dist > Map.RADIUS then
								if state[m] ~= false then
									late[m] = m.DescendantAdded:Connect(hidePart)
									setHidden(m, true)
									state[m] = false
								end
							elseif state[m] ~= true then
								table.insert(show, { m = m, d = dist })
							end
						end
					end
				end
				table.sort(show, function(a, b)
					return a.d < b.d
				end)
				for i, item in ipairs(show) do
					local m = item.m
					if m:IsDescendantOf(Workspace) then
						stopLate(m)
						setHidden(m, false)
						state[m] = true
					end
					if i % 6 == 0 then
						task.wait()
					end
				end
				Details.update(near, at :: Vector3, Map.M)
			end
			task.wait(0.25)
		end
	end)
end

return RealLinksClient
