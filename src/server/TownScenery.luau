-- TOWN-005: 福岡の街の「景色の仕上げ」（見た目だけ・当たりなし・新しい素材のアップロードなし）。docs/proposals/QUALITY_PASS_2026-11-25.md 4 章。
--   1. 3 つの水の色分け（海＝深い青は FukuokaTown の Water／ここでは 那珂川・大濠の池・太宰府の池 に、うすい色の板を重ねる）
--   2. 百道の浜の白い波の帯
--   3. 広場の床の「道しるべの帯」（左＝博多・まっすぐ＝天神と太宰府・右＝大濠と百道。字を読まなくても方向が分かるように）
--   4. 湾の向こうの島の影（遠くの景色。ごく少ない部品）
--   5. 大濠の池をまわるジョギングのコース（TOWN-009 大濠・赤茶色の板と白い線）
-- 決まり: ここで足す部品はすべて「当たりなし・レイに当たらない・影なし」。街の戦い・地区の判定（TownDistricts）・保存に関係しない。
-- 座標は街の座標（TownKit）: x = 扉を出て右が＋・z = 扉から前へが＋。FukuokaTown.build が、当たりの部品を作ったあとに呼ぶ。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local TownKit = require(script.Parent.TownKit)

local rgb = TownKit.rgb
local SC = Config.FUKUOKA_TOWN.SCENERY
local Town13Map = require(Shared.Town13Map) -- TOWN-RELAYOUT
local Town13Play = require(script.Parent.Town13Play)

local TownScenery = {}

local function color(t)
	return rgb(t[1], t[2], t[3])
end

-- 見た目だけの板（K.box は collide = false で CanQuery も切る。keep = true でメッシュの街でも残す）
local function plate(K, parent, name, x0, x1, y0, y1, z0, z1, col, trans)
	return K.box(parent, name, x0, x1, y0, y1, z0, z1, col, { collide = false, keep = true, trans = trans })
end

-- parent: 街の Model の中の Folder。water = { top = 水面の高さ, holes = { 那珂川, 大濠の池, 太宰府の池 } }（FukuokaTown の数字をそのまま受け取る）
function TownScenery.build(K, parent, water)
	if not SC or SC.ENABLED == false then
		return nil
	end
	local n = 0
	local function count(part)
		if part then
			n += 1
		end
		return part
	end

	-- 1. 水の色分け: 水面のすぐ上に、うすい色の板を重ねる（穴の内側だけ）
	local top = water.top
	local holes = if Town13Play.enabled() then Town13Play.SCENERY.WATER_HOLES else water.holes -- TOWN-023: 新しい街の池と川
	for i, key in ipairs({ "river", "ohori", "dazaifu" }) do
		local h = holes[i]
		local w = SC.WATER[key]
		if h and w then
			count(plate(K, parent, "WaterTint_" .. key, h.x0, h.x1, top + 0.02, top + 0.06, h.z0, h.z1, color(w.color), w.trans))
		end
	end

	-- 2. 浜の白い波の帯（砂の坂と水面が交わるあたり）
	local F = SC.FOAM
	local fx, fz = 0, 0
	if Town13Play.enabled() then -- TOWN-039: 新しい街では、浜といっしょに Town13Play.BEACH_MOVE だけずらす
		fx, fz = Town13Play.BEACH_MOVE.x, Town13Play.BEACH_MOVE.z
	end
	count(plate(K, parent, "BeachFoam", F.x0 + fx, F.x1 + fx, top + 0.03, top + 0.08, F.z0 + fz, F.z1 + fz, color(F.color), F.trans))

	-- 3. 広場の床の道しるべの帯（だんだん短くなる 3 つの板＝向きが分かる）
	for _, g in ipairs(SC.GUIDES) do
		for i, d in ipairs(g.dashes) do
			-- d = { 中心, 長さ }。axis "z" なら z 方向へのびる（x = g.at）・"x" なら x 方向へのびる（z = g.at）
			local half, w = d[2] / 2, g.width / 2
			if g.axis == "z" then
				count(plate(K, parent, ("Guide_%s_%d"):format(g.id, i), g.at - w, g.at + w, SC.GUIDE_Y, SC.GUIDE_Y + 0.04, d[1] - half, d[1] + half, color(g.color)))
			else
				count(plate(K, parent, ("Guide_%s_%d"):format(g.id, i), d[1] - half, d[1] + half, SC.GUIDE_Y, SC.GUIDE_Y + 0.04, g.at - w, g.at + w, color(g.color)))
			end
		end
	end

	-- 5. 大濠の池をまわるジョギングのコース（TOWN-009 大濠）: 散歩道の 4 辺に赤茶色の板、まん中に白い線（すみは板どうしが重なる）
	-- TOWN-023: 新しい街では、大濠のジョギングのコースは TOWN-020 が作るので、ここでは作らない（Town13Play.SCENERY.JOG = false）
	local J = SC.JOG
	if Town13Play.enabled() and Town13Play.SCENERY.JOG == false then
		J = nil
	end
	if J then
		local r, w, y = J.ring, J.w, J.y
		local sides = {
			{ "S", r.x0, r.x1, r.z0, r.z0 + w },
			{ "N", r.x0, r.x1, r.z1 - w, r.z1 },
			{ "W", r.x0, r.x0 + w, r.z0, r.z1 },
			{ "E", r.x1 - w, r.x1, r.z0, r.z1 },
		}
		for _, sd in ipairs(sides) do
			local id, x0, x1, z0, z1 = sd[1], sd[2], sd[3], sd[4], sd[5]
			count(plate(K, parent, "Jog_" .. id, x0, x1, y, y + 0.03, z0, z1, color(J.color)))
			if x1 - x0 > z1 - z0 then -- 東西にのびる辺: 線は z のまん中（すみの重なりの所は引かない）
				local zm = (z0 + z1) / 2
				count(plate(K, parent, "JogLine_" .. id, x0 + w, x1 - w, y + 0.03, y + 0.045, zm - 0.07, zm + 0.07, color(J.line)))
			else
				local xm = (x0 + x1) / 2
				count(plate(K, parent, "JogLine_" .. id, xm - 0.07, xm + 0.07, y + 0.03, y + 0.045, z0 + w, z1 - w, color(J.line)))
			end
		end
	end

	-- 4. 湾の向こうの島の影（つぶれた玉。街の外・見えない壁の向こうなので行けない）。
	-- TOWN-RELAYOUT: 百道などを海の側へ動かし、島の名所（能古島・志賀島など）も本物を置いたので、影は出さない（地区や名所の台に重なる）
	for _, isl in ipairs(if Town13Map.ENABLED then {} else SC.ISLANDS) do
		count(K.blob(parent, "Island_" .. isl.id, isl.x, isl.y, isl.z, isl.sx, isl.sy, isl.sz, color(isl.color), { keep = true, mat = Enum.Material.Grass }))
	end

	parent:SetAttribute("PartCount", n)
	return parent
end

return TownScenery
