-- TOWN-LM100 段階 1: 福岡市のランドマーク 100 のうち、新しい 74 か所を置く（docs/proposals/town_lm100/PLAN.md）。見た目と当たりだけ。
-- 置き場所: src/shared/Town13LM100.json（scripts/gen-town13-lm100.py が作る。ジムからの距離と方角〔案A〕で、空いている陸をさがした所）。
-- 見た目: ReplicatedStorage.Assets.Town13 の MeshPart lm_<id>（本体）・lm_<id>_g（木や芝）・lm_<id>_s（西公園の社）。基準点 = 底のまん中・正面 = Blender の −Y。
--   Blender の台本は assets/blender/lm100_<組>_kit.py、FBX は assets/meshes/lm100/。アップロードと Assets への組みこみは PC のスレッド。
-- 当たり: その組の kit.json の colliders（Town13Colliders と同じ形: box・cyl・ramp・丘の山はだの tri。tri をのぞいて 1 か所 10 こまで）。
--   作るのは Town13.addColliders（部品の名前は Town13_<id>・TownId 属性）。
--   部品ごとのずれ（offsets）は、台本が当たりにも足してある。
-- 部品がまだ無い名所: Studio だけ、外わくの薄い板と低い箱を色つきで見せる（置き場所の確かめ用）。本番のサーバーでは何も置かない
--   （オーナー 2026-12-09「すべてのランドマークは本物のようにクオリティの高いものを Blender で再現して取り込むようにして」。箱の名所を見せない）。
-- 部品はすべて Anchored・CanTouch なし。BREAKABLE の名所だけ、パンチ・キックで吹っ飛ぶ（TOWN-SMASH-ALL-003・TownId と Smashable）。新しい Remote・保存はない。
-- 呼ぶのは Town13.luau（Town13.AREAS）。Town13Geo.ENABLED が false なら何も作らない。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Geo = require(Shared:WaitForChild("Town13Geo"))
local Places = require(Shared:WaitForChild("Town13LM100")) :: any
local TownKit = require(script.Parent.TownKit)

local rgb = TownKit.rgb

local Town13LM100 = {}
local LandmarkBook = require(Shared:WaitForChild("LandmarkBook"))

-- 名所の名前の小さい文字（オーナー 2026-12-10「ランドマークには名前が分かるように小さくテキストを表示して」）。
-- 名前の表は Shared/LandmarkBook100（ガネーシャの一言といっしょ）。7 言語の訳は i18n/lm100_names.json。
local NAME = {}
for _, card in ipairs(require(Shared:WaitForChild("LandmarkBook100")).LIST) do
	NAME[card.id] = card.name
end
Town13LM100.NAME = NAME
local LABEL_UP = 2.5 -- 建物のてっぺんから上へ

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
	K.box(parent, "LM100Mark_" .. r.id, x0, x1, 0, 0.12, z0, z1, c, { keep = true, collide = false, trans = 0.35, raw = true })
	local w, d = (x1 - x0) * 0.5, (z1 - z0) * 0.5
	K.box(parent, "LM100Mark_" .. r.id, r.x - w / 2, r.x + w / 2, 0, math.min(r.top or 6, 6), r.z - d / 2, r.z + d / 2, c, { keep = true, trans = 0.2, raw = true })
end

-- TOWN-SMASH-ALL-003（Ryota 2026-12-15「神社仏閣以外のすべての建物は吹っ飛ばせるようにしてください」）: こわせる名所（建物）。
-- 本体のメッシュ（_g = 木や芝・_s = 社 はのぞく）に属性 TownId = id と Smashable = true を付ける。当たり（Town13_<id>）は addColliders が TownId を付けてある。
-- TownSmashService（②''）が同じ TownId の部品を 1 けんにまとめる。
-- 入れない物: 神社・お寺（警固・水鏡・護国・鳥飼・承天寺・聖福寺・崇福寺・十日恵比須・紅葉八幡・愛宕・香椎宮・志賀海・博多千年門）、
--   山・島・浜・干潟・公園・遺跡・城あと・橋・ダム・やな・海づり公園・牧場・動物園・展望台の丘（地面ごと消えるため。建物ではない）
Town13LM100.BREAKABLE = {
	lm_nagahamayatai = true, -- 長浜の屋台
	lm_kihinkan = true, -- 古い洋館
	lm_stepgreen = true, -- 緑のビル
	lm_cityhall = true, -- 市役所
	lm_korokan = true, -- むかしの館のあと
	lm_heiwadai = true, -- 競技場
	lm_botanical = true, -- 植物園の温室
	lm_science = true, -- 科学館
	lm_tojinmachi = true, -- 商店街
	lm_asiaart = true, -- アジア美術館
	lm_bayside = true, -- 港の商業しせつ
	lm_kawabata = true, -- 川端の商店街
	lm_kokusai = true, -- 国際センター
	lm_sunpalace = true, -- 港のコンサートホール
	lm_marinemesse = true, -- 港の大きなホール
	lm_cruise = true, -- クルーズ船の港
	lm_machiya = true, -- 博多の町家
	lm_yoshizuka = true, -- 市場
	lm_stadium = true, -- 博多の森の競技場
	lm_marineworld = true, -- 海の水族館
	lm_nishijin = true, -- 西新の商店街
	lm_sawaralib = true, -- 総合図書館
	lm_marizon = true, -- 海の上の白い館
	lm_meinohama = true, -- わたし場
	lm_outlet = true, -- 海ぞいのアウトレット
	lm_kyudai = true, -- 大学のキャンパス
}

-- LM-HALL-TAG-001（Ryota 2026-12-27「宮地嶽神社の説明パネルが鳥居にあるので、パネルが見つかりませんでした。説明パネルは社にしてください。
--   その他のすべてのランドマークも同じようにしてください」）: 札を、名所の本体（神社なら拝殿と本殿・お寺なら本堂／仏殿）の真上に出す。
-- 基準点（底のまん中）が本体から外れている名所だけ、本体のまん中を書く。数は当たり（kit.json の colliders）と同じ向きの { x, z }
--   （x = 横・z = 正面〔Blender の −Y〕と反対の奥へ＋）。台本の拝殿・本殿の場所から取った（assets/blender/lm100_*_kit.py）。
-- 書いていない名所は、今までどおり基準点の真上（警固・水鏡・鳥飼は基準点 = 社のまん中）。
-- 3 つめの数（あれば）は札の下の屋根の高さ。部品のてっぺん（r.top）が木などで高すぎる名所だけ書く（PC の Studio 確認 2026-12-27: 屋根から浮いていた）。
Town13LM100.HALL = {
	lm_gokoku = { 0, 7.0 }, -- 護国神社: 拝殿（参道の奥）
	lm_jotenji = { 0, 3.3 }, -- 承天寺: 仏殿（門は手前の −8.8）
	lm_shofukuji = { 0, 5.5 }, -- 聖福寺: 仏殿（山門は手前）
	lm_sofukuji = { 0, 6.6 }, -- 崇福寺: 仏殿（やぐらの門は手前）
	lm_toka = { 0, 3.6 }, -- 十日恵比須神社: 拝殿と本殿のあいだ（鳥居 2 つは手前）
	lm_momiji = { 0, 7.0 }, -- 紅葉八幡宮: 丘の上の拝殿（下の鳥居は −9）
	lm_atago = { 0, 6.0 }, -- 愛宕神社: 山のてっぺんの拝殿（下の鳥居は −17.5）
	lm_kashiigu = { 0, 6.0, 6.3 }, -- 香椎宮: 拝殿と本殿（高さ 6.3 = 本殿の大屋根の棟。r.top 11 は綾杉の木の高さで、札が屋根から浮いていた）
	lm_shikaumi = { 0, 8.0 }, -- 志賀海神社: 拝殿と本殿（海がわの鳥居は −18）
}

local usedLabels: { Vector3 } = {} -- 出した札の位置（ずかんの札が重ならないように）

-- 名前の札の場所（見えない小さな部品）。札そのものはクライアントの LandmarkTags が作る。raw = true なら (x, z) はもう地区を動かしたあとの座標（Town13LM100.json）
-- at: 位置をそのまま（Roblox の位置）わたすときだけ（LM-HALL-TAG-001 の本体の上）
local function label(K, parent: Instance, id: string, text: string, x: number, y: number, z: number, raw: boolean?, at: Vector3?)
	local anchor = Instance.new("Part")
	anchor.Name = "LM100Label_" .. id
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = false, false, false
	anchor.CastShadow = false
	anchor.Position = at or (if raw then K.wr else K.w)(x, y, z)
	table.insert(usedLabels, anchor.Position)
	-- 札の見た目とタップはクライアント（LandmarkTags）が作る（Workspace の BillboardGui はタップできないので、PlayerGui に作る）。
	-- サーバーは場所と、表の id・名前だけを置く（名前は表の文字そのまま。Localizer が訳す）
	anchor:SetAttribute("LandmarkId", id)
	anchor:SetAttribute("LabelText", text)
	CollectionService:AddTag(anchor, "LandmarkTag")
	anchor.Parent = parent
end

-- only = 出す名所の id（TOWN-REALMAP-001 の別エリア）。nil なら今までどおり全部
function Town13LM100.build(K: any, parent: Folder, only: { [string]: boolean }?): number
	if Geo.ENABLED ~= true then
		return 0
	end
	table.clear(usedLabels)
	local library = lib()
	local visual = K.folder(parent, "Visual")
	local hits = K.folder(parent, "Colliders")
	local studio = RunService:IsStudio()
	local n, placed, missing = 0, 0, {}
	for _, r in ipairs(Places.landmarks) do
		if r.build and (only == nil or only[r.id]) then
			-- TOWN-RELAYOUT: Town13LM100.json の x, z は地区を動かしたあとの座標（K.wr）
			local base = CFrame.new(K.wr(r.x, 0, r.z)) * CFrame.Angles(0, math.rad(r.turn or 0), 0)
			local shown = 0
			for i, name in ipairs(r.meshes or {}) do
				local template = library and library:FindFirstChild(name)
				if template and template:IsA("BasePart") then
					local part = template:Clone()
					part.Name = name
					prep(part, false)
					part.CastShadow = i == 1 -- 本体だけ影あり。木や芝・2 つめの部品は影なし（スマホで軽く）
					local smash = Town13LM100.BREAKABLE[r.id]
					if smash and not string.find(name, "_[gs]$") then
						part:SetAttribute("TownId", r.id)
						part:SetAttribute("Smashable", true)
					end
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
				local text = NAME[r.id]
				if text then
					local hall = Town13LM100.HALL[r.id]
					local at: Vector3? = nil
					if hall then -- 本体のまん中（当たりと同じ向き: 奥 z は Roblox の −Z）
						local p = base * Vector3.new(hall[1], 0, -hall[2])
						at = Vector3.new(p.X, (hall[3] or r.top or 6) + LABEL_UP, p.Z)
					end
					label(K, visual, r.id, text, r.x, (r.top or 6) + LABEL_UP, r.z, true, at)
					n += 1
				end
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

-- 前からある街の名所（LandmarkBook）にも同じ名前の板を付ける。街をぜんぶ作ったあと Town13.build がよぶ。
-- 札はずかんの場所（at）の真上。ただし表に tag（本体のまん中）があれば、その真上（LM-HALL-TAG-001: 宮地嶽神社の札が鳥居にあった）。高さは近く（半径 rad）の部品のてっぺん（大きな地面・水・壁はのぞく）。
-- 近くに無ければ、少し広く（r + 20）さがした部品のてっぺん（6〜30 におさめる）。どちらにも無い所（今の街に無い地区）は出さない。
-- 高さをさがすとき、ほかの名所（Town13LM100）・都市高速・モール・札そのものの部品は見ない（となりの建物の上に出ないように）。
-- 近くにほかの札があるとき（宝満山と竈門神社の上宮・名所 100 の札）は、上へずらして重ねない。
-- only = 札を出す名所の id（TOWN-REALMAP-001 の別エリア）。nil なら今までどおり全部
function Town13LM100.bookLabels(K, model: Instance, only: { [string]: boolean }?): number
	if Geo.ENABLED ~= true then
		return 0
	end
	if only then
		table.clear(usedLabels) -- 前のエリアの札は、もう別の場所へ動かした
	end
	local spots = {}
	for _, card in ipairs(LandmarkBook.LIST) do
		local p = card.tag or (card.at and card.at[1])
		if p and (only == nil or only[card.id]) then
			table.insert(spots, {
				card = card,
				c = K.w(p[1], 0, p[2]),
				rad = math.clamp(card.r * 0.5, 4, 16),
				rad2 = card.r + 20,
				top = nil :: number?,
				top2 = nil :: number?,
			})
		end
	end
	local skip = {}
	for _, name in ipairs({ "Town13LM100", "Town13Highway", "Town13Mall", "LandmarkNames" }) do
		local f = model:FindFirstChild(name)
		if f then
			skip[f] = true
		end
	end
	local function skipped(d: Instance): boolean
		local a = d.Parent
		while a and a ~= model do
			if skip[a] then
				return true
			end
			a = a.Parent
		end
		return false
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 1 and not skipped(d) then
			local size = d.Size
			if math.max(size.X, size.Z) < 120 then
				local pos = d.Position
				local top = pos.Y + size.Y / 2
				for _, s in ipairs(spots) do
					local dx, dz = math.abs(pos.X - s.c.X), math.abs(pos.Z - s.c.Z)
					if dx <= s.rad and dz <= s.rad and (s.top == nil or top > s.top) then
						s.top = top
					end
					if dx <= s.rad2 and dz <= s.rad2 and (s.top2 == nil or top > s.top2) then
						s.top2 = top
					end
				end
			end
		end
	end
	local folder = K.folder(model, "LandmarkNames")
	local n = 0
	for _, s in ipairs(spots) do
		-- まん中の部品が低い（地面・石だたみ・段など 6 未満）ときは、まわり（r + 20）のいちばん高い所を使う
		-- （宮地嶽神社の札が高さ 3 で鳥居にかかっていた）
		local around: number? = if s.top2 then math.clamp(s.top2, 6, 30) else nil
		local y: number? = if s.top and (s.top >= 6 or around == nil) then s.top else around
		-- tagY（表に書いた屋根の高さ）があれば、それを使う（櫛田神社・筥崎宮は近くの舁き山や木のてっぺんを拾って、札が屋根から 90〜115 studs 浮いていた。PC の Studio 確認 2026-12-27）
		if type(s.card.tagY) == "number" then
			y = s.card.tagY
		end
		if y then
			local pos = s.c
			local yy = y + LABEL_UP
			local moved = true
			while moved do -- 近くの札（12 studs 以内・高さの差 4 未満）があれば、その 4 上へ
				moved = false
				for _, u in ipairs(usedLabels) do
					if math.abs(u.X - pos.X) < 12 and math.abs(u.Z - pos.Z) < 12 and math.abs(u.Y - yy) < 4 then
						yy = u.Y + 4
						moved = true
					end
				end
			end
			local p = s.card.tag or s.card.at[1]
			label(K, folder, s.card.id, s.card.name, p[1], yy, p[2])
			n += 1
		end
	end
	folder:SetAttribute("Count", n)
	return n
end

return Town13LM100
