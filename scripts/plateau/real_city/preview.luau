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
