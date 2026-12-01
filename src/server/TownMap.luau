-- TOWN-008: 広場の床の絵地図（磨きこみ案の 5 番）。見た目だけ・当たりなし・レイに当たらない・影なし・新しい素材のアップロードなし。
-- 街の形を小さくした紙の色の板に、海・川・扉の点（いまここ）と、4 つの地区の色のますを置く。字は無い（漢字を読まない子にも分かる）。
-- 向きは街と同じ（扉から前＝地図の上・右＝右）。ますの色は広場の道しるべの帯と同じ（Config.FUKUOKA_TOWN.DISTRICT_COLORS）。
-- サーバーが作るますは、どれも「明かりがつく前」のうすい色。明かりをつけるのはクライアント（DistrictMap）で、
-- その子が「その地区のかけ声」を聞いたことがある地区だけ、その子の画面で明るくする（保存は TOWN-004 の calls をそのまま使う）。
-- ますには、タグ "TownMapTile" と属性 District（地区の id）だけを付ける。どの地区がどの技か・かけ声は付けない。
-- 座標は街の座標（TownKit）: x = 扉を出て右が＋・z = 扉から前へが＋。FukuokaTown.build が、景色の仕上げのあとに呼ぶ。
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local TownDistricts = require(script.Parent.TownDistricts)
local Town13Play = require(script.Parent.Town13Play) -- TOWN-023: 新しい街では、陸・川・海と縮める割合を Town13Play.MAP にする

local T = Config.FUKUOKA_TOWN
local M = T.MAP

local TownMap = {}

TownMap.TAG = "TownMapTile"

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- 明かりがつく前の色（地区の色を紙の色にまぜる）。クライアントも同じ式を使う
function TownMap.dimColor(id: string): Color3
	local c = T.DISTRICT_COLORS[id]
	local base = rgb(M.BASE)
	if not c then
		return base
	end
	return rgb(c):Lerp(base, M.DIM_MIX)
end

-- parent: 街の Model の中の Folder。world = { land, river, seaFront }（FukuokaTown の数字をそのまま受け取る）
function TownMap.build(K, parent, world)
	if not M or M.ENABLED ~= true then
		return nil
	end
	local s = M.SCALE
	if Town13Play.enabled() then
		-- 新しい街（Town13Layout.ENABLED = true）: 呼ぶ側が何を渡しても、新しい街の陸・川・海で描く（絵地図と地区のますがずれないように）
		s = Town13Play.MAP.SCALE
		world = Town13Play.MAP.WORLD
	end
	local land = world.land
	-- 街の座標 → 絵地図の街の座標（扉の点 = DOOR_X, DOOR_Z）
	local function mx(x)
		return M.DOOR_X + x * s
	end
	local function mz(z)
		return M.DOOR_Z + z * s
	end
	local y0 = M.Y
	local n = 0
	local function plate(name, x0, x1, z0, z1, layer, color)
		-- layer: 重ねる順（上ほど高い。ちらつかないように 0.01 ずつ上げる）
		local part = K.box(parent, name, x0, x1, y0 + layer * 0.01, y0 + layer * 0.01 + 0.02, z0, z1, color, { collide = false, keep = true })
		if part then
			n += 1
		end
		return part
	end

	-- 紙の板（陸）と、扉の後ろの海
	plate("Map_Base", mx(land.x0), mx(land.x1), mz(land.z0), mz(land.z1), 0, rgb(M.BASE))
	plate("Map_Sea", mx(land.x0), mx(land.x1), mz(-world.seaFront), mz(land.z0), 0, rgb(M.SEA))

	-- 4 つの地区のます（街の陸の中に切りそろえる・となりとの間にすき間）
	local g = M.GAP / 2
	for _, r in ipairs(TownDistricts.mapRects()) do
		if T.DISTRICT_COLORS[r.id] then
			local x0 = math.max(r.x0, land.x0)
			local x1 = math.min(r.x1, land.x1)
			local z0 = math.max(r.z0, -world.seaFront)
			local z1 = math.min(r.z1, land.z1)
			if x1 > x0 and z1 > z0 then
				local part = plate("Map_" .. r.id, mx(x0) + g, mx(x1) - g, mz(z0) + g, mz(z1) - g, 1, TownMap.dimColor(r.id))
				if part then
					part:SetAttribute("District", r.id)
					CollectionService:AddTag(part, TownMap.TAG)
				end
			end
		end
	end

	-- 川（博多と天神の間）と、扉の点（いまここ）
	local river = world.river
	plate("Map_River", mx(river.x0), mx(river.x1), mz(land.z0), mz(land.z1), 2, rgb(M.RIVER))
	local dot = K.cyl(parent, "Map_Door", M.DOOR_X, M.DOOR_Z, y0, y0 + 0.06, 0.7, rgb(M.DOOR), { collide = false, keep = true })
	if dot then
		n += 1
	end

	parent:SetAttribute("PartCount", n)
	return parent
end

return TownMap
