-- EXPAND-AREAS-003: ローカル検証用。pack.luau の出力を Rojo の空の写しに入れる。
-- lune run scripts/plateau/real_city/preview.luau <pack folder> <code.rbxl> <centres.json> <new.rbxl> [ground folder]
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local args = require("@lune/process").args
local surface = require("./link_surface")
assert(#args == 4 or #args == 5, "pack folder, code.rbxl, centres.json, new.rbxl, [ground folder]")
local output = args[4]
assert(output:match("%.rbxl$") and not fs.isFile(output), "新しい .rbxl を指定")
local function loadPack(name)
	return roblox.deserializeModel(fs.readFile(args[1] .. "/" .. name .. ".rbxm"))
end

local function checkStores(kit)
	for _, id in { "ohashi", "arae" } do
		local area = kit.Areas[id]
		assert(area:IsA("Model") and area:GetAttribute("Half") > 0)
		assert(area:GetAttribute("Far") >= area:GetAttribute("Half"))
		assert(typeof(area:GetAttribute("Front")) == "Vector3")
		assert(area:GetAttribute("Radius") > 0 and area:GetAttribute("LabelY") > 0)
		local found = false
		for _, part in area:GetChildren() do
			if part.Name == "hero_" .. id and part:IsA("MeshPart") then
				assert(part:FindFirstChildOfClass("SurfaceAppearance"), id .. " の材質が無い")
				found = true
			end
		end
		assert(found, id .. " のジムのメッシュが無い")
		print(id, #area:GetChildren(), "parts")
	end
end

local function assemble()
	local place = roblox.deserializePlace(fs.readFile(args[2]))
	local city = loadPack("city")[1]
	local kit = loadPack("kit")[1]
	local mats = loadPack("mats")
	assert(city.Name == "Fukuoka" and kit.Name == "RealCity" and #mats == 7)
	assert(typeof(city:GetAttribute("Root")) == "CFrame")
	assert(#city:GetDescendants() == kit:GetAttribute("PackCity"))
	assert(#kit:GetDescendants() == kit:GetAttribute("PackKit"))
	assert(kit:FindFirstChild("Later"), "place.luau で遠いますを分けたパックが必要")
	checkStores(kit)
	local centres = serde.decode("json", fs.readFile(args[3]))
	for _, id in { "ohashi", "arae", "kasugaCity", "nakagawaCity", "itoshimaCity", "kasuyaDistrict" } do
		local point = centres[id]
		assert(point.lat > 33 and point.lat < 34 and point.lon > 130 and point.lon < 131, id)
		assert(point.elevation > -10 and point.elevation < 300, id)
		kit:SetAttribute("Link_" .. id, roblox.Vector3.new(point.lat, point.elevation, point.lon))
		if args[5] then
			local mesh = surface(args[5], id, kit.Areas:FindFirstChild(id))
			kit:SetAttribute("LinkSurface_" .. id, serde.encode("json", mesh))
			-- link_town.py の道と建物。無ければ、コードの仮の町のまま
			local town = args[5] .. "/" .. id .. "_town.json"
			if not kit.Areas:FindFirstChild(id) and fs.isFile(town) then
				local raw = fs.readFile(town)
				local data = serde.decode("json", raw)
				assert(#data.roads > 0 and #data.roads <= 2500 and #data.buildings > 0 and #data.buildings <= 1000, town)
				kit:SetAttribute("LinkTown_" .. id, raw)
				print(id, #data.roads, "roads", #data.buildings, "buildings", #raw, "bytes")
			end
		end
	end
	local workspace = place:GetService("Workspace")
	local storage = place:GetService("ServerStorage")
	local materials = place:GetService("MaterialService")
	assert(not workspace:FindFirstChild(city.Name) and not storage:FindFirstChild(kit.Name))
	for _, mat in mats do
		assert(mat:IsA("MaterialVariant") and not materials:FindFirstChild(mat.Name))
		mat.Parent = materials
	end
	city.Parent = workspace
	kit.Parent = storage
	if args[5] then
		assert(fs.isFile(args[5] .. "/ohashi_district.json") == fs.isFile(args[5] .. "/arae_district.json"),
			"Build both PLATEAU districts together")
		for _, id in { "ohashi", "arae" } do
			local path = args[5] .. "/" .. id .. "_district.json"
			if not fs.isFile(path) then
				continue
			end
			local store = kit.Areas[id]
			assert(store and kit:GetAttribute("LinkSurface_" .. id), id)
			local district = roblox.Instance.new("Folder")
			district.Name = "Plateau_" .. id
			local half = store:GetAttribute("Half") * 0.28
			local total = 0
			for i, rows in serde.decode("json", fs.readFile(path)) do
				local kept = {}
				local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
				for _, row in rows do
					local x, z, w, d, h, yaw = table.unpack(row)
					assert(#row == 6 and w > 0 and d > 0 and h >= 0 and h <= 500 and x*x + z*z <= 1001^2)
					local c, s = math.abs(math.cos(math.rad(yaw))), math.abs(math.sin(math.rad(yaw)))
					local dx, dz = (w*c + d*s)/2, (w*s + d*c)/2
					local exclude = if h == 0 then 150 else half
					if math.abs(x) < exclude + dx and math.abs(z) < exclude + dz then
						continue
					end
					table.insert(kept, row)
					x0, z0 = math.min(x0, x-dx), math.min(z0, z-dz)
					x1, z1 = math.max(x1, x+dx), math.max(z1, z+dz)
				end
				if #kept == 0 then
					continue
				end
				local cell = roblox.Instance.new("StringValue")
				cell.Name = tostring(i)
				cell.Value = serde.encode("json", kept)
				cell:SetAttribute("Min", roblox.Vector3.new(x0, 0, z0))
				cell:SetAttribute("Max", roblox.Vector3.new(x1, 0, z1))
				cell.Parent = district
				total += #kept
			end
			assert(total > 0)
			district:SetAttribute("Source", "Project PLATEAU / MLIT, Fukuoka 2024, CC BY 4.0 (modified)")
			district.Parent = storage
			print(id, total, "PLATEAU parts", #district:GetChildren(), "cells")
		end
	end
	return roblox.serializePlace(place)
end

local data = assemble()
local copy = roblox.deserializePlace(data)
local kit = copy:GetService("ServerStorage").RealCity
checkStores(kit)
assert(#kit:GetDescendants() == kit:GetAttribute("PackKit"))
assert(#copy:GetService("Workspace").Fukuoka:GetDescendants() == kit:GetAttribute("PackCity"))
fs.writeFile(output, data)
print(output, #data, "bytes")
