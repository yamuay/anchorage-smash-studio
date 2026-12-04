-- GEAR-REAL-001: 装備のメッシュ（実物らしい質感）を体の部品に付ける。GearService（グローブ・トランクス）と MongkolService（モンコン・パープラチアット）が使う。
-- 見本 = ReplicatedStorage.Assets.Gear（assets/studio/build_gear.luau が作る）:
--   Gear_<名前>            MeshPart（SurfaceAppearance なし・CFrame は回転なし。メッシュの中は Blender の (x, y, z) = Roblox の (x, z, -y)）
--   Looks.<物>.<柄>        SurfaceAppearance（AlphaMode Overlay。画像の透明な所 = MeshPart.Color = プレイヤーがえらんだ色）
-- SurfaceAppearance の画像と MeshId は、ゲームの中のスクリプトでは書きかえられないので、見本を複製して使う。
-- 見本が無いときは nil を返す（呼ぶ側が、今までの部品で出す）。見た目だけ: 当たりなし（CanCollide/CanTouch/CanQuery = false）・重さなし。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local GearLook = {}

local G = Config.GEAR_REAL

local function folder()
	if not G or G.ENABLED ~= true then
		return nil
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local gear = assets and assets:FindFirstChild("Gear")
	return gear
end

local function swapName(name)
	if G.SWAP_LR then
		if string.sub(name, -2) == "_R" then
			return string.sub(name, 1, -3) .. "_L"
		elseif string.sub(name, -2) == "_L" then
			return string.sub(name, 1, -3) .. "_R"
		end
	end
	return name
end

-- 見本のメッシュと柄がそろっているか（kind = glove・trunks・mongkol・prajiad）
function GearLook.has(meshName, kind, pattern)
	local gear = folder()
	if not gear then
		return false
	end
	local mesh = gear:FindFirstChild(swapName(meshName))
	local looks = gear:FindFirstChild("Looks")
	local set = looks and looks:FindFirstChild(kind)
	local look = set and (set:FindFirstChild(pattern) or set:FindFirstChild("plain") or set:FindFirstChildOfClass("SurfaceAppearance"))
	return mesh ~= nil and mesh:IsA("MeshPart") and look ~= nil and look:IsA("SurfaceAppearance")
end

-- メッシュを 1 つ付ける。
--   parent  入れる所（Folder か Model）
--   base    溶接する体の部品
--   attach  base から見た、メッシュの原点の場所（CFrame）
--   scale   メッシュをのばす割合（Vector3・Roblox の向き x 左右・y 上下・z 前後）
--   color   MeshPart.Color（えらんだ色）
-- 返す: 作った MeshPart か、見本が無ければ nil
function GearLook.put(parent, base, meshName, kind, pattern, color, attach, scale)
	local gear = folder()
	if not gear then
		return nil
	end
	local template = gear:FindFirstChild(swapName(meshName))
	local looks = gear:FindFirstChild("Looks")
	local set = looks and looks:FindFirstChild(kind)
	local look = set and (set:FindFirstChild(pattern) or set:FindFirstChild("plain") or set:FindFirstChildOfClass("SurfaceAppearance"))
	if not (template and template:IsA("MeshPart") and look and look:IsA("SurfaceAppearance")) then
		return nil
	end
	local info = G.MESHES[meshName]
	local center = info and info.center or Vector3.zero
	local part = template:Clone()
	for _, child in ipairs(part:GetChildren()) do
		child:Destroy()
	end
	part.Name = meshName
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Size = template.Size * scale
	look:Clone().Parent = part
	-- MONGKOL-FIT-001: メッシュごとの turn（モンコンは取りこんだ向きが前後逆）と、全体の TURN の両方が true なら回さない
	local turnOn = (G.TURN == true) ~= (info ~= nil and info.turn == true)
	local turn = turnOn and CFrame.Angles(0, math.pi, 0) or CFrame.identity
	part.CFrame = base.CFrame * attach * turn * CFrame.new(center * scale)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = base
	weld.Part1 = part
	weld.Parent = part
	part.Parent = parent
	return part
end

return GearLook
