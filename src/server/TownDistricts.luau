--!strict
-- TOWN-004: 街の地区の区切りと、「その地区の技」とかけ声の表（docs/phase2/PHASE2_DESIGN.md 4-3）。サーバーだけが持つ
-- （どの地区がどの技かをクライアントに置かない。クライアントへは、出たかけ声の文と、本人が聞いたことのあるかけ声の一覧だけを送る）。
-- 強さ（ダメージ・ふっとび）には関係しない（見た目と記録だけ。§8-SMASH の凍結値は変えない）。
--
-- ★ 表の中身（地区ごとの技・かけ声の文・光の種類）は Claude の案で、確定待ち（設計書 7 章の 5: Ryota さんとコーチが決める）。
--   直すときは、下の LIST だけを直す。id は保存データに残るので、公開したあとは id を変えない・使い回さない（技・文・光は変えてよい）。
--   かけ声は、短く、ほめる言い方だけ（博多の言葉を笑いの種にしない）。実在の祭り・店・会社の名前は入れない。
--
-- 地区の区切り: 街の座標（x = 扉を出て右が＋・z = 扉から前へが＋）での四角。数字は、街を作る側（FukuokaTown の街の広さと川・
-- FukuokaAreas の天神の範囲）と同じもとから作る（ずれないように）。大きな四角だけで、細かい場所は持たない
-- （「この店の前」「この角」のような、子どもの生活の場所が分かるような細かさにしない）。
--   ・四角のふちから EDGE だけ内側を地区とする（ふちで声が出たり出なかったりしないように）。となりの地区との間は、どの地区でもない。
--   ・重なる所があれば、LIST の上の行を取る（今の数字では重ならない）。
--   ・扉の前の広場・地区の間の道と川・ホール・ジムは、どの地区でもない（かけ声は出ない）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Town13Map = require(Shared:WaitForChild("Town13Map")) -- TOWN-RELAYOUT
local Config = require(Shared.Config)
local Arena = require(Shared.Arena)
local CombatMotionConfig = require(Shared.CombatMotionConfig)
local RealCity = require(script.Parent.RealCity) -- TOWN-REALMAP-001: 地図どおりの街（はじめは OFF）
local FukuokaTown = require(script.Parent.FukuokaTown)
local FukuokaAreas = require(script.Parent.FukuokaAreas)
-- TOWN-023: 1/13 の新しい街（Town13Layout.ENABLED = true）のときだけ、地区の四角を Town13Play.DISTRICT_RECTS にする。
-- id・名前・技・かけ声・光は下の表のまま（保存に残る id は変えない）。false なら今と同じ四角
local Town13Play = require(script.Parent.Town13Play)

export type District = {
	id: string,
	name: string, -- ノートに出す地区の名前
	move: string, -- その地区の技（CombatMotionConfig.CLASS_OF にある id）
	call: string, -- かけ声（画面に出す文）
	light: string, -- 光の種類（クライアントの DistrictCall が知っている名前だけ）
	rect: { x0: number, x1: number, z0: number, z1: number }, -- 街の座標（ふちを引く前）
}

local TownDistricts = {}

local LAND = FukuokaTown.LAND
local RIVER = FukuokaTown.RIVER
local TENJIN = FukuokaAreas.TENJIN_WINDOW -- { x0, x1, z0, z1 }
local PLAZA_FAR = 30 -- 扉の前の広場のおくのふち（ここから大通りが始まる。FukuokaTown の Road_Avenue の始まり）
-- 太宰府の始まり: 天神 → 太宰府の道（FukuokaTown の Road_AvenueSouth・z 140〜150）の先。参道（Dazaifu_Sando）は z 150 から。
-- 道の上は「地区の間」なので、かけ声を出さない（Codex PR #57 P2）
local DAZAIFU_START = TENJIN[4] + 10
local SEA = -FukuokaTown.SEA_FRONT -- 海側の見えない壁（浜辺と浅い海も地区に入れる）

TownDistricts.LIGHTS = { neon = true, lantern = true, splash = true, plum = true }

-- ノートに出す順（上から）。重なったときも、この順で取る
local LIST: { District } = {
	{
		id = "d_tenjin",
		name = "天神",
		move = "middleKick",
		call = "天神 ミドル、よかばい！",
		light = "neon", -- ネオンの色の光
		rect = { x0 = TENJIN[1], x1 = TENJIN[2], z0 = TENJIN[3], z1 = TENJIN[4] },
	},
	{
		id = "d_hakata",
		name = "博多",
		move = "straight",
		call = "博多 ストレート、よかね！",
		light = "lantern", -- ちょうちんの色の光
		rect = { x0 = LAND.x0, x1 = RIVER.x0, z0 = PLAZA_FAR, z1 = LAND.z1 }, -- 川の東がわ（駅・お祭りの神社・空港まで）
	},
	{
		id = "d_west",
		name = "大濠・百道",
		move = "teep",
		call = "百道 前げり、すごかー！",
		light = "splash", -- 水しぶき
		rect = { x0 = TENJIN[2], x1 = LAND.x1, z0 = SEA, z1 = TENJIN[4] }, -- 天神の西がわ（浜辺・池・お城の石垣）
	},
	{
		id = "d_dazaifu",
		name = "太宰府・宝満山",
		move = "highKick",
		call = "宝満山 ハイキック、高かー！",
		light = "plum", -- うめの花びら
		rect = { x0 = RIVER.x1, x1 = LAND.x1, z0 = DAZAIFU_START, z1 = LAND.z1 }, -- 天神よりおく（参道・本殿・山）。天神 → 太宰府の道は入れない
	},
}

if Town13Play.enabled() then
	for _, d in ipairs(LIST) do
		local r = Town13Play.DISTRICT_RECTS[d.id]
		if r then
			d.rect = { x0 = r.x0, x1 = r.x1, z0 = r.z0, z1 = r.z1 }
		else
			d.rect = { x0 = 0, x1 = 0, z0 = 0, z1 = 0 } -- 新しい街の四角が無い地区は、下で外す（古い街の四角を新しい街で使わない）
		end
	end
end

-- 正しい行だけを使う（id の重なり・知らない技・知らない光・こわれた四角は、表の書きまちがいとして外す）
local byId: { [string]: District } = {}
local ordered: { District } = {}
for _, d in ipairs(LIST) do
	local r = d.rect
	local ok = byId[d.id] == nil
		and CombatMotionConfig.CLASS_OF[d.move] ~= nil
		and TownDistricts.LIGHTS[d.light] == true
		and r.x1 > r.x0
		and r.z1 > r.z0
	if ok then
		byId[d.id] = d
		table.insert(ordered, d)
	else
		warn("[TownDistricts] 表の行を外した: " .. tostring(d.id))
	end
end

local RealLinkMap = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").RealLinkMap)

local function edge(): number
	local calls = Config.FUKUOKA_TOWN.CALLS
	local e = calls and calls.EDGE
	return (type(e) == "number" and e >= 0) and e or 2
end

function TownDistricts.get(id: any): District?
	if typeof(id) ~= "string" then
		return nil
	end
	return byId[id]
end

-- 街の座標 (x, z) の地区（どの地区でもなければ nil）。ふちから EDGE だけ内側を地区とする
function TownDistricts.atTown(x: number, z: number): District?
	if x ~= x or z ~= z then
		return nil -- こわれた値（NaN）
	end
	local e = edge()
	for _, d in ipairs(ordered) do
		local r = d.rect
		if x >= r.x0 + e and x <= r.x1 - e and z >= r.z0 + e and z <= r.z1 - e then
			return d
		end
	end
	return nil
end

local MALL_HOME = { x = -92.5, z = 175.0 } -- Town13Mall.ROBOT（動かす前のロボの台）と同じ

-- Roblox の位置 → 街の座標 (x, z)。街の外（ホール・ジム）・街を作っていない place では nil
-- TOWN-010（コーチのランドマーク案内）も使う
function TownDistricts.townXZ(position: Vector3): (number?, number?)
	if RealCity.enabled() and RealCity.toMap(position) then
		return nil, nil -- TOWN-REALMAP-001: 地図どおりの街に、1/13 の図面の座標は無い（地区は at・名所は RealCity.landmarkAt）
	end
	if not Arena.inTown(position) then
		return nil, nil
	end
	-- MALL-MOVE-SE-001（Codex 指摘）: 南へ動かしたモールの区画の中は、ぜんぶロボの台の前の場所（動かす前・博多）と同じにする
	local rx, rz = FukuokaTown.toTownRaw(position)
	if rx == nil or rz == nil then
		local world = workspace:FindFirstChild("SmashWorld")
		local town = world and world:FindFirstChild("FukuokaTown")
		local ox, oz = town and town:GetAttribute("OriginX"), town and town:GetAttribute("OriginZ")
		if typeof(ox) == "number" and typeof(oz) == "number" then
			rx, rz = position.X - ox, oz - position.Z
		end
	end
	if rx ~= nil and rz ~= nil and Town13Map.inMall(rx, rz) then
		return MALL_HOME.x, MALL_HOME.z
	end
	local x, z = FukuokaTown.toTown(position)
	if (x == nil or z == nil) and Town13Play.enabled() then
		-- TOWN-023: 新しい街は TOWN-019 の組み立て（Town13）が作るので、街の Model の属性 OriginX・OriginZ から直す（TownKit の K.w の逆）
		local world = workspace:FindFirstChild("SmashWorld")
		local town = world and world:FindFirstChild("FukuokaTown")
		local ox, oz = town and town:GetAttribute("OriginX"), town and town:GetAttribute("OriginZ")
		if typeof(ox) == "number" and typeof(oz) == "number" then
			x, z = Town13Map.unshift(position.X - ox, oz - position.Z) -- TOWN-RELAYOUT: 動かす前の街の座標にもどす
		end
	end
	return x, z
end

-- Roblox の位置の地区。街の外（ホール・ジム）・街を作っていない place では nil。
-- position はサーバーが見たキャラクターの位置だけを渡す（クライアントから「地区」は受け取らない）
function TownDistricts.at(position: Vector3): District?
	if RealCity.enabled() then
		-- TOWN-REALMAP-001: 地図の m で分ける（天神 = 渡辺通りのまわり・博多 = 那珂川の東・大濠・百道 = 長浜より西。間は地区の外）
		local mx, my = RealCity.toMap(position)
		if mx and my then
			if not Arena.inTown(position) then
				return nil
			end
			local area = RealCity.areaAt(position)
			if area then
				return byId[area.district or ""]
			end
			-- EXPAND-AREAS-002: 街の外のつなぐ道は、街の地区に入れない
			if RealLinkMap.contains(position) then
				return nil
			end
			return byId[if mx > 1420 then "d_hakata" elseif mx < -300 then "d_west" elseif mx > 500 and my < 100 then "d_tenjin" else ""]
		end
	end
	local x, z = TownDistricts.townXZ(position)
	if x == nil or z == nil then
		return nil
	end
	return TownDistricts.atTown(x, z)
end

-- 保存データから読んだ印（[id] = true）のうち、表にある id だけを残す
function TownDistricts.clean(value: any): { [string]: boolean }
	local out = {}
	if type(value) == "table" then
		for id in pairs(byId) do
			if value[id] == true then
				out[id] = true
			end
		end
	end
	return out
end

-- ノートの「街のかけ声」に出す一覧（聞いたことのあるかけ声だけ・表の順）。本人にだけ送る。
-- どの技かは、かけ声の文に入っている（聞けた子はもう知っている）。まだの地区は送らない
function TownDistricts.noteEntries(found: { [string]: boolean }): { { id: string, name: string, call: string } }
	local out = {}
	for _, d in ipairs(ordered) do
		if found[d.id] == true then
			table.insert(out, { id = d.id, name = d.name, call = d.call })
		end
	end
	return out
end

-- 地区の数（サーバーの中だけで使う。バッジ「4 地区の全部で聞いた」の判定）
function TownDistricts.count(): number
	return #ordered
end

-- TOWN-008: 広場の絵地図に描く地区の四角（街の座標・ふちを引く前）。サーバーの中だけで使う（TownMap が板を作る）。
-- 技・かけ声は入れない（絵地図には色のますだけ。どの地区がどの技かは今までどおりサーバーだけ）
function TownDistricts.mapRects(): { { id: string, x0: number, x1: number, z0: number, z1: number } }
	local out = {}
	for _, d in ipairs(ordered) do
		local r = d.rect
		table.insert(out, { id = d.id, x0 = r.x0, x1 = r.x1, z0 = r.z0, z1 = r.z1 })
	end
	return out
end

-- 確認用（テスト）
TownDistricts._ordered = ordered

return TownDistricts
