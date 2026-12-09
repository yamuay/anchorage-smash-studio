-- TOWN-LM100 段階 1: 福岡市のランドマーク 100 のうち、新しい 74 か所を置く（docs/proposals/town_lm100/PLAN.md）。見た目と当たりだけ。
-- 置き場所: src/shared/Town13LM100.json（scripts/gen-town13-lm100.py が作る。ジムからの距離と方角〔案A〕で、空いている陸をさがした所）。
-- 見た目: ReplicatedStorage.Assets.Town13 の MeshPart lm_<id>（本体）・lm_<id>_g（木や芝）・lm_<id>_s（西公園の社）。基準点 = 底のまん中・正面 = Blender の −Y。
--   Blender の台本は assets/blender/lm100_<組>_kit.py、FBX は assets/meshes/lm100/。アップロードと Assets への組みこみは PC のスレッド。
-- 当たり: その組の kit.json の colliders（Town13Colliders と同じ形: box・cyl・ramp・丘の山はだの tri。tri をのぞいて 1 か所 10 こまで）。
--   作るのは Town13.addColliders（部品の名前は Town13_<id>・TownId 属性）。
--   部品ごとのずれ（offsets）は、台本が当たりにも足してある。
-- 部品がまだ無い名所: Studio だけ、外わくの薄い板と低い箱を色つきで見せる（置き場所の確かめ用）。本番のサーバーでは何も置かない
--   （オーナー 2026-12-09「すべてのランドマークは本物のようにクオリティの高いものを Blender で再現して取り込むようにして」。箱の名所を見せない）。
-- 部品はすべて Anchored・CanTouch なし・こわれない（TownSmashService の Brk_ ではない）。新しい Remote・保存はない。
-- 呼ぶのは Town13.luau（Town13.AREAS）。Town13Geo.ENABLED が false なら何も作らない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Geo = require(Shared:WaitForChild("Town13Geo"))
local Places = require(Shared:WaitForChild("Town13LM100")) :: any
local TownKit = require(script.Parent.TownKit)

local rgb = TownKit.rgb

local Town13LM100 = {}

local MARK = { tenjin = rgb(217, 72, 15), port = rgb(25, 113, 194), east = rgb(47, 158, 68), west = rgb(156, 54, 181) }

local function lib(): Instance?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	return assets and assets:FindFirstChild("Town13")
end

local function prep(part: BasePart, collide: boolean)
	part.Anchored = true
	part.CanTouch = false
	part.CanCollide = collide
	part.CanQuery = collide
end

-- 部品が無い名所の目じるし（Studio だけ）: 外わくの薄い板と、まん中の低い箱
local function marker(K, r: any, parent: Instance)
	local c = MARK[r.group] or rgb(120, 120, 120)
	local x0, x1, z0, z1 = r.rect[1], r.rect[2], r.rect[3], r.rect[4]
	K.box(parent, "LM100Mark_" .. r.id, x0, x1, 0, 0.12, z0, z1, c, { keep = true, collide = false, trans = 0.35 })
	local w, d = (x1 - x0) * 0.5, (z1 - z0) * 0.5
	K.box(parent, "LM100Mark_" .. r.id, r.x - w / 2, r.x + w / 2, 0, math.min(r.top or 6, 6), r.z - d / 2, r.z + d / 2, c, { keep = true, trans = 0.2 })
end

function Town13LM100.build(K: any, parent: Folder): number
	if Geo.ENABLED ~= true then
		return 0
	end
	local library = lib()
	local visual = K.folder(parent, "Visual")
	local hits = K.folder(parent, "Colliders")
	local studio = RunService:IsStudio()
	local n, placed, missing = 0, 0, {}
	for _, r in ipairs(Places.landmarks) do
		if r.build then
			local base = CFrame.new(K.w(r.x, 0, r.z)) * CFrame.Angles(0, math.rad(r.turn or 0), 0)
			local shown = 0
			for i, name in ipairs(r.meshes or {}) do
				local template = library and library:FindFirstChild(name)
				if template and template:IsA("BasePart") then
					local part = template:Clone()
					part.Name = name
					prep(part, false)
					part.CastShadow = i == 1 -- 本体だけ影あり。木や芝・2 つめの部品は影なし（スマホで軽く）
					-- 部品ごとのずれ（船 lm_cruise_b は岸壁の前の水面）: { x, 高さ, おく〔Roblox の Z〕}
					local o = r.offsets and r.offsets[name]
					part:PivotTo(if o then base * CFrame.new(o[1], o[2], o[3]) else base)
					part.Parent = visual
					shown += 1
					n += 1
				end
			end
			if shown > 0 then
				placed += 1
				-- Town13.addColliders（box・cyl・ramp・丘の tri）。数の上限（tri をのぞいて 10）は台本が確かめる
				n += require(script.Parent.Town13).addColliders(r.id, r.colliders or {}, base, hits, nil)
			else
				table.insert(missing, r.id)
				if studio then
					marker(K, r, visual)
					n += 2
				end
			end
		end
	end
	parent:SetAttribute("Placed", placed)
	parent:SetAttribute("Missing", #missing)
	if #missing > 0 and studio then
		warn(("[Town13LM100] 見た目の部品がまだ無い名所 %d か所（Studio では目じるしの箱を出す）: %s"):format(#missing, table.concat(missing, ", ")))
	end
	return n
end

return Town13LM100
