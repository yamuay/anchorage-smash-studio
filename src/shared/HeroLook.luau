-- HERO-CHARS-001: 作りこんだ体の見本（ReplicatedStorage.HeroLooks）を写す。ナカマル（TownRobotService）と大はにわ（TownGiants）で使う。
-- 見本は assets/studio/build_hero_looks.luau が Edit で作って place に置く。画像（SurfaceAppearance）はゲームの中では書きかえられないため。
-- 写したあとの形を確かめる: names の部品が 1 こずつ、直下にあり、名前が __hero で終わる部品には画像が付いていること。
-- 欠ける・重なる・知らない物がある・画像がない・まだとどいていない・写せない時は nil と、そのわけ。使う側は前の体で出す
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HeroLook = {}

local function textured(part: Instance): boolean
	local s = part:FindFirstChildOfClass("SurfaceAppearance")
	local uri = s and s.ColorMapContent.Uri -- ColorMap はゲーム中のスクリプトから読めない
	return uri ~= nil and uri ~= ""
end

local function check(copy: Instance, names: { string }): ({ [string]: MeshPart }?, string?)
	local wanted = {}
	for _, name in ipairs(names) do
		wanted[name] = true
	end
	local parts = {}
	for _, d in ipairs(copy:GetDescendants()) do
		if d:IsA("MeshPart") and d.Parent == copy then
			if not wanted[d.Name] or parts[d.Name] then
				return nil, "unknown or duplicate part: " .. d.Name
			end
			parts[d.Name] = d
		elseif not (d:IsA("SurfaceAppearance") and d.Parent and d.Parent.Parent == copy) then
			return nil, "unknown object: " .. d.Name
		end
	end
	for _, name in ipairs(names) do
		local part = parts[name]
		if not part then
			return nil, "missing part: " .. name
		elseif string.find(name, "__hero$") and not textured(part) then
			return nil, "no texture: " .. name
		end
	end
	return parts, nil
end

-- 見本がないときは nil だけ（わけなし）。使い終わったら、返した container を Destroy する
function HeroLook.clone(look: string, names: { string }): ({ container: Instance, parts: { [string]: MeshPart } }?, string?)
	local looks = ReplicatedStorage:FindFirstChild("HeroLooks")
	local source = looks and looks:FindFirstChild(look)
	if not source then
		return nil, nil
	end
	local copy = source:Clone() -- Archivable = false なら nil
	if not copy then
		return nil, "cannot clone"
	end
	local parts, why = check(copy, names)
	if not parts then
		copy:Destroy()
		return nil, why
	end
	return { container = copy, parts = parts }, nil
end

return HeroLook
