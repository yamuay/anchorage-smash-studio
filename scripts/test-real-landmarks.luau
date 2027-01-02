-- LM-REAL-COVER-001: scripts/test-real-landmarks.py が --@ の行へ本物のコードを入れて動かす
local SIZE: any =
--@SIZE
local ROUGH: any =
--@ROUGH
local warned: { string } = {}
local function warn(text: string)
	table.insert(warned, text)
end

-- ---- Roblox のまね ----
local tagged: { any } = {}
local attributes: { [string]: any } = {}
local function instance(class: string): any
	local attrs = {}
	local o: any = { ClassName = class }
	function o.SetAttribute(_, k: string, v: any)
		attrs[k] = v
	end
	function o.GetAttribute(_, k: string): any
		return attrs[k]
	end
	function o.IsA(_, k: string): boolean
		return k == class or (k == "BasePart" and class == "Part")
	end
	return o
end
local Instance = { new = instance }
local Vector3 = {
	one = setmetatable({}, { __mul = function(_, k: number)
		return k
	end }),
	new = function(x: number, y: number, z: number)
		return { X = x, Y = y, Z = z }
	end,
}
local CollectionService = {
	AddTag = function(_, part: any, _tag: string)
		table.insert(tagged, part)
	end,
	GetTagged = function(_, _tag: string)
		return tagged
	end,
}
local Workspace = { SetAttribute = function(_, k: string, v: any)
	attributes[k] = v
end }
local game: any = { GetService = function()
	return {}
end }
local script: any = { Parent = { Config = "Config", RealLinkMap = "RealLinkMap", LandmarkBook100 = "LandmarkBook100" } }
local modules: any = { Config = { FUKUOKA_TOWN = { REALMAP = { SIZE = SIZE, CONNECTED = true } } } }
local function require(name: any): any
	return modules[name]
end

modules.LandmarkBook100 =
--@BOOK100
local LandmarkBook: any =
--@BOOK
modules.RealLinkMap =
--@LINK
local RealLandmarks: any =
--@MARKS
local GROUND = 7
local RealCity = { fromMap = function(x: number, y: number)
	return Vector3.new(x / 0.28, GROUND, -y / 0.28)
end }
--@buildLabels
--@checkLabels

-- ---- 確かめ ----
local failed = 0
local function ok(name: string, pass: boolean, got: any?)
	print((if pass then "ok   " else "FAIL ") .. name .. (if pass then "" else ": " .. tostring(got)))
	if not pass then
		failed += 1
	end
end
local function at(id: string): any
	for _, p in ipairs(tagged) do
		if p:GetAttribute("LandmarkId") == id then
			return p
		end
	end
	return nil
end
local isGeo = {}
for _, g in ipairs(RealLandmarks.GEO) do
	isGeo[g.id] = true
end
-- place の一覧のまね（今の place と同じく、GEO の名所は入っていない）
local function places(): { any }
	local rows = {}
	for _, id in ipairs(RealLandmarks.CITY) do
		if not isGeo[id] then
			local q = ROUGH[id] or { 33.59, 130.418 } -- 博多のジムは表に無い
			local x, y = RealLandmarks.fromGeo(q[1], q[2])
			table.insert(rows, { id = id, x = x, y = y, r = 60 })
		end
	end
	return rows
end
local function run(rows: { any }, landmarks: any?): string
	table.clear(tagged)
	table.clear(warned)
	assert(RealLandmarks.load(rows), "load")
	buildLabels({}, landmarks)
	for id in pairs(RealLandmarks.AREAS) do -- 別エリアの札は、ほかのモジュールが置く
		local p = instance("Part")
		p:SetAttribute("LandmarkId", id)
		p:SetAttribute("LabelText", LandmarkBook.get(id).name)
		table.insert(tagged, p)
	end
	checkLabels()
	return attributes.LandmarkGaps
end

local gaps = run(places())
ok("今の place の一覧のままで、札の漏れ 0", gaps == "" and #warned == 0, gaps)
ok("札の数 = 街 + 別エリア", attributes.LandmarkLabels == #RealLandmarks.CITY + 12, attributes.LandmarkLabels)
for _, id in ipairs({ "lm_yanagibashi", "lm_toka", "lm_yoshizuka" }) do
	local p, card = at(id), LandmarkBook.get(id)
	ok(card.name .. " の札に名前が入り、話の文が出る", p ~= nil and p:GetAttribute("LabelText") == card.name and #card.story > 0 and #card.naruhodo > 0 and #card.kick > 0)
end
local q = RealLandmarks.get("lm_yanagibashi")
ok("柳橋の市場は、起点から東へ約 1.75 km・南へ約 1.26 km", math.abs(q.x - 1745) < 15 and math.abs(q.y + 1264) < 15, q.x .. ", " .. q.y)
ok("その場に立つと、柳橋の市場と分かる（ランクの「はじめての名所」）", (RealLandmarks.at(q.x + 10, q.y) :: any).id == "lm_yanagibashi")

-- 近い札は高さがちがう
local rows = places()
local t = RealLandmarks.fromGeo(33.6042, 130.4186)
for _, r in ipairs(rows) do
	if r.id == "lm_higashikoen" then
		local _, y = RealLandmarks.fromGeo(33.6042, 130.4186)
		r.x, r.y = t, y - 29
	end
end
run(rows)
ok("東公園のすぐそばの十日恵比須神社は、札を 30 上げる", at("lm_toka").Position.Y - at("lm_higashikoen").Position.Y == 30)

-- 高い建物の札
rows = places()
for _, r in ipairs(rows) do
	r.hero = if r.id == "lm_tower" then "tall" elseif r.id == "lm_station" then "low" else nil
end
local hero = { tall = 836, low = 214 }
run(rows, { FindFirstChild = function(_, name: string)
	local h = (hero :: any)[name]
	local p = h and instance("Part")
	if p then
		p.Position, p.ExtentsSize = Vector3.new(0, GROUND + h / 2, 0), Vector3.new(1, h, 1)
	end
	return p
end })
ok("タワーの札は、見上げなくても入る高さ", at("lm_tower").Position.Y == GROUND + RealLandmarks.LABEL_MAX, at("lm_tower").Position.Y)
ok("ふつうの高さの建物の札は、今までと同じ（てっぺん + 12）", at("lm_station").Position.Y == GROUND + 214 + 12, at("lm_station").Position.Y)

-- place の一覧が本物の場所を持ったら、そちらを使う
rows = places()
table.insert(rows, { id = "lm_yanagibashi", x = 1700, y = -1200, r = 50 })
ok("一覧に市場が入っても、札は 1 つで漏れ 0", run(rows) == "" and RealLandmarks.get("lm_yanagibashi").x == 1700 and attributes.LandmarkLabels == #RealLandmarks.CITY + 12)

-- 漏れると警告
rows = places()
table.remove(rows, 1)
gaps = run(rows)
ok("一覧から博多駅が消えると警告", gaps == "lm_station (city: no label)" and #warned == 1, gaps)
rows = places()
table.insert(rows, { id = "lm_typo", x = 0, y = 0, r = 50 })
gaps = run(rows)
ok("文の無い id が一覧にあると警告", gaps == "lm_typo (Places: not in CITY)", gaps)
rows = places()
rows[1].x = 9000
gaps = run(rows)
ok("街の外の場所だと警告", gaps == "lm_station (Places: outside the city)", gaps)
ok("形のおかしい一覧は読まない", RealLandmarks.load({ { id = "lm_station" } }) == false)
assert(failed == 0, failed .. " FAIL")
