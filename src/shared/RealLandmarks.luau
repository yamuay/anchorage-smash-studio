--!strict
-- TOWN-REALMAP-001: 地図どおりの街の、名所の場所。x = 東・y = 北（m・起点は長浜 北緯 33.5945 東経 130.3895）・r = 名所の中とみなす半径（m）。
-- hero = その名所の本体（Workspace.Fukuoka.Landmarks の部品の名前）。ある物は、地図の輪郭から出した正しい場所。
-- 無い物は地図からの読み取り（±100 m ほどの目安・Studio で見て直す）。
-- 名前と話の文は LandmarkBook・LandmarkBook100 の表（ここには書かない）。この街の範囲（百道〜博多駅）の外の名所は入れない
-- up = 近くの札と重ならないように、札を上げる高さ（studs・load が決める）
export type Place = { id: string, x: number, y: number, r: number, hero: string?, up: number? }

local Config = require(script.Parent.Config)
local RealLinkMap = require(script.Parent.RealLinkMap)

local RealLandmarks = {}

-- LM-REAL-COVER-001（オーナー 2027-01-02「プレイしたときに柳橋連合市場のランドマーク表記がなくなってました。原因を特定し、新しい街並みでも
-- ランドマークの説明パネルが漏れないように修正してください。」）: 話の表にある名所は、かならず下の 3 つの表のどれか 1 つに入れる。
-- CI の scripts/check-real-landmarks.py が入れ忘れを止め、サーバーは街を出したあとに本当に札があるかを見る（RealAreas・gaps）。
-- 1) CITY = 地図どおりの街の中。札がかならず出る
RealLandmarks.CITY = {
	"lm_station", "lm_canal", "lm_yatai", "lm_kushida", "lm_sumiyoshi", "lm_rakusui", "lm_tochoji", "lm_jotenji", "lm_shofukuji",
	"lm_machiya", "lm_kawabata", "lm_asiaart", "lm_deaibashi", "lm_sennenmon", "lm_higashikoen", "lm_redbrick", "lm_tenjin",
	"lm_chikagai", "lm_kego", "lm_suikyo", "lm_kihinkan", "lm_stepgreen", "lm_cityhall", "lm_shipgarden", "lm_nagahamayatai",
	"lm_fishmarket", "lm_porttower", "lm_bayside", "lm_kokusai", "lm_sunpalace", "lm_castle", "lm_ohori", "lm_artmuseum",
	"lm_korokan", "lm_heiwadai", "lm_gokoku", "lm_science", "lm_zoo", "lm_nishikoen", "lm_tojinmachi", "lm_torikai", "lm_nishijin",
	"lm_genko", "lm_momiji", "lm_tower", "lm_dome", "lm_ezo", "lm_citymuseum", "lm_sawaralib", "lm_beach", "lm_marizon",
	"lm_anc_hakata", "lm_yanagibashi", "lm_toka", "lm_yoshizuka",
}
-- 2) AREAS = 別エリア（RealAreas）の中。[名所] = エリアの id
RealLandmarks.AREAS = {
	lm_tenmangu = "dazaifu",
	lm_kamado_ge = "dazaifu",
	lm_homan = "dazaifu",
	lm_kamado_jo = "dazaifu",
	lm_marineworld = "aqua",
	lm_nokonoshima = "noko",
	lm_aburayama = "abura",
	lm_shiomi = "shika",
	lm_genkaijima = "genkai",
	lm_sefuri = "sefuri",
	lm_anc_ohashi = "ohashi",
	lm_anc_arae = "arae",
} :: { [string]: string }
-- 3) OUTSIDE = まだ作っていない所（街の範囲の外）。街を広げて中に入ったら、CITY か AREAS へ移す
RealLandmarks.OUTSIDE = {
	"lm_hakozaki", "lm_airport", "lm_yusentei", "lm_uminaka", "lm_kasuga", "lm_futami", "lm_keya", "lm_shiraito", "lm_munakata",
	"lm_miyajidake", "lm_marinemesse", "lm_botanical", "lm_minamikoen", "lm_cruise", "lm_sofukuji", "lm_atago", "lm_najimabashi",
	"lm_kaizuka", "lm_muromi", "lm_najima", "lm_hibaru", "lm_seinanmori", "lm_minato100", "lm_meinohama", "lm_outlet", "lm_itazuke",
	"lm_stadium", "lm_odo", "lm_hanahata", "lm_uminakapark", "lm_islandpark", "lm_yoshitake", "lm_bokujo", "lm_kashiigu",
	"lm_ganosu", "lm_ikinomatsubara", "lm_nagatare", "lm_wajiro", "lm_shikaumi", "lm_kinin", "lm_imazu", "lm_tachibana",
	"lm_umizuri", "lm_magaribuchi", "lm_kyudai",
}

-- CITY のうち、place の一覧（Places）に入っていなかった名所の場所。公開されている緯度と経度から読んだ目安で、街の地図のデータ（PLATEAU）の数字ではない。
-- 出どころは docs/proposals/lm_real_cover_001/README.md。Places に同じ id が入ったら、そちらを使う
RealLandmarks.GEO = {
	{ id = "lm_yanagibashi", lat = 33.5831, lon = 130.4083, r = 60 }, -- 柳橋連合市場
	{ id = "lm_toka", lat = 33.6042, lon = 130.4186, r = 45 }, -- 十日恵比須神社
	{ id = "lm_yoshizuka", lat = 33.6035, lon = 130.4237, r = 60 }, -- 吉塚の市場（番地からの読み取り・±100 m ほど）
}

-- 札の高さの上限（足もとの地面から・studs）。高い建物（百道のタワー 約 840・ドーム 約 300）のてっぺんに出すと、近くの道からは真上を見ないと見えない。
-- 札はいつも手前に描くので、建物の中ほどにあっても見えて押せる
RealLandmarks.LABEL_MAX = 260
local NEAR_LABEL = 40 -- この m より近い札どうしは、あとのほうを上げる
local LABEL_STEP = 30 -- 上げる高さ（studs）

-- 場所の一覧は、もとの地図のデータから作った物なので、コード（Git・公開する版）に入れない。place の ServerStorage.RealCity.Places（JSON）を
-- RealCity が始まる時に読んで load に渡す。サーバーだけが使う。街を出していない時は空
RealLandmarks.LIST = {} :: { Place }

-- 1 つでも形がおかしければ何も入れずに false
function RealLandmarks.load(rows: any): boolean
	if type(rows) ~= "table" or #rows == 0 then
		return false
	end
	local out: { Place } = {}
	for _, v in ipairs(rows) do
		if type(v) ~= "table" or type(v.id) ~= "string" or type(v.x) ~= "number" or type(v.y) ~= "number" or type(v.r) ~= "number" then
			return false
		end
		table.insert(out, { id = v.id, x = v.x, y = v.y, r = v.r, hero = if type(v.hero) == "string" then v.hero else nil })
	end
	RealLandmarks.LIST = RealLandmarks.complete(out)
	return true
end

-- 緯度・経度 → 街の地図の m（x = 東・y = 北・起点は長浜）
function RealLandmarks.fromGeo(lat: number, lon: number): (number, number)
	local x, z = RealLinkMap.toTable(lat, lon)
	return x / RealLinkMap.M - 400, -z / RealLinkMap.M - 400
end

-- 一覧に無い GEO の名所を足し、近すぎる札の高さをずらす
function RealLandmarks.complete(rows: { Place }): { Place }
	local have = {}
	for _, q in ipairs(rows) do
		have[q.id] = true
	end
	for _, g in ipairs(RealLandmarks.GEO) do
		if not have[g.id] then
			local x, y = RealLandmarks.fromGeo(g.lat, g.lon)
			table.insert(rows, { id = g.id, x = x, y = y, r = g.r })
		end
	end
	for i, q in ipairs(rows) do
		local up = 0
		for j = 1, i - 1 do
			local other = rows[j]
			if (other.x - q.x) ^ 2 + (other.y - q.y) ^ 2 < NEAR_LABEL * NEAR_LABEL then
				up = math.max(up, (other.up or 0) + LABEL_STEP)
			end
		end
		q.up = up
	end
	return rows
end

-- 札の漏れの一覧（開発者向け・空なら漏れなし）。shown[id] = 札が本当にある名所・hasText = 説明の文があるか
function RealLandmarks.gaps(shown: { [string]: boolean }, hasText: (string) -> boolean): { string }
	local out = {}
	local function need(id: string, where: string)
		if not hasText(id) then
			table.insert(out, id .. " (" .. where .. ": no text)")
		elseif not shown[id] then
			table.insert(out, id .. " (" .. where .. ": no label)")
		end
	end
	local known: { [string]: boolean } = {}
	for _, id in ipairs(RealLandmarks.CITY) do
		known[id] = true
		need(id, "city")
	end
	local ids = {}
	for id in pairs(RealLandmarks.AREAS) do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ipairs(ids) do
		need(id, RealLandmarks.AREAS[id])
	end
	-- place の一覧（Places）の側のおかしい所: CITY の表に無い id（字のまちがい・次に消えても気づけない）と、街の外の場所
	local Z, M = Config.FUKUOKA_TOWN.REALMAP.SIZE, RealLinkMap.M
	for _, q in ipairs(RealLandmarks.LIST) do
		if not known[q.id] then
			table.insert(out, q.id .. " (Places: not in CITY)")
		end
		local x, z = (q.x + 400) * M, -(q.y + 400) * M
		if x < Z.x0 or x > Z.x1 or z < Z.z0 or z > Z.z1 then
			table.insert(out, q.id .. " (Places: outside the city)")
		end
	end
	return out
end

-- (x, y)（m）にある名所。重なる時は、半径の小さい（細かい）ほう
function RealLandmarks.at(x: number, y: number): Place?
	local best: Place? = nil
	for _, q in ipairs(RealLandmarks.LIST) do
		if (q.x - x) ^ 2 + (q.y - y) ^ 2 <= q.r * q.r and (best == nil or q.r < (best :: Place).r) then
			best = q
		end
	end
	return best
end

function RealLandmarks.get(id: string): Place?
	for _, q in ipairs(RealLandmarks.LIST) do
		if q.id == id then
			return q
		end
	end
	return nil
end

return RealLandmarks
