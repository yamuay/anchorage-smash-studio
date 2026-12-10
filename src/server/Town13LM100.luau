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
local LandmarkBook = require(Shared:WaitForChild("LandmarkBook"))

-- 名所の名前の小さい文字（オーナー 2026-12-10「ランドマークには名前が分かるように小さくテキストを表示して」）。
-- 7 言語の訳は i18n/lm100_names.json（Localizer が Workspace の看板の字を訳す）。字は小 5 までの漢字ルール・地名は漢字。
local NAME = {
	lm_nagahamayatai = "長浜の屋台",
	lm_kego = "警固神社",
	lm_korokan = "鴻臚館あと",
	lm_suikyo = "水鏡天満宮",
	lm_nishikoen = "西公園のてんぼう台",
	lm_shipgarden = "船の形の水上公園",
	lm_cityhall = "市役所前の広場",
	lm_heiwadai = "平和台の競技場",
	lm_stepgreen = "かいだんの緑のビル",
	lm_deaibashi = "中洲の出会い橋",
	lm_kihinkan = "天神中央公園と古い洋館",
	lm_gokoku = "護国神社",
	lm_asiaart = "アジア美術館",
	lm_bayside = "港の商業しせつ",
	lm_kawabata = "川端の商店街",
	lm_kokusai = "国際センター",
	lm_tojinmachi = "唐人町の商店街",
	lm_sunpalace = "港のコンサートホール",
	lm_science = "科学館",
	lm_zoo = "動物園",
	lm_machiya = "博多の町家",
	lm_marinemesse = "港の大きなホール",
	lm_botanical = "植物園",
	lm_jotenji = "承天寺",
	lm_torikai = "鳥飼八幡宮",
	lm_minamikoen = "南公園のてんぼう台",
	lm_sennenmon = "博多千年門",
	lm_cruise = "クルーズ船の港",
	lm_shofukuji = "聖福寺",
	lm_sofukuji = "崇福寺",
	lm_higashikoen = "東公園の大きな像",
	lm_toka = "十日恵比須神社",
	lm_nishijin = "西新の商店街",
	lm_sawaralib = "総合図書館",
	lm_genko = "元寇防塁",
	lm_yoshizuka = "吉塚の市場",
	lm_marizon = "海の上の白い館",
	lm_momiji = "紅葉八幡宮",
	lm_atago = "愛宕神社",
	lm_najimabashi = "名島橋",
	lm_kaizuka = "じょう気機関車の公園",
	lm_muromi = "室見川のやな",
	lm_najima = "名島城あと",
	lm_hibaru = "桧原桜",
	lm_seinanmori = "西南杜の湖畔公園",
	lm_minato100 = "みなと100年公園",
	lm_meinohama = "能古島へのわたし場",
	lm_outlet = "海ぞいのアウトレット",
	lm_itazuke = "板付いせき",
	lm_stadium = "博多の森の競技場",
	lm_odo = "小戸公園",
	lm_marineworld = "海の水族館",
	lm_hanahata = "花畑園芸公園",
	lm_aburayama = "油山",
	lm_uminakapark = "海の中道の公園",
	lm_islandpark = "アイランドシティ中央公園",
	lm_yoshitake = "吉武高木いせき",
	lm_bokujo = "油山の牧場",
	lm_kashiigu = "香椎宮",
	lm_nokonoshima = "能古島の花畑",
	lm_ganosu = "雁の巣の運動公園",
	lm_ikinomatsubara = "生の松原",
	lm_nagatare = "長垂の浜",
	lm_wajiro = "和白ひがた",
	lm_shikaumi = "志賀海神社",
	lm_kinin = "金印公園",
	lm_shiomi = "志賀島のてんぼう台",
	lm_imazu = "今津のひがた",
	lm_tachibana = "立花山",
	lm_umizuri = "海づり公園",
	lm_magaribuchi = "曲渕ダム",
	lm_kyudai = "大学の新しいキャンパス",
	lm_sefuri = "背振山",
	lm_genkaijima = "玄界島",
}
Town13LM100.NAME = NAME
local LABEL_MAX = 110 -- これより遠いと見えない（街のまん中で字が重なりすぎないように）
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

local usedLabels: { Vector3 } = {} -- 出した札の位置（ずかんの札が重ならないように）

-- 名前の小さい板（BillboardGui）。見えない小さな部品に付ける。raw = true なら (x, z) はもう地区を動かしたあとの座標（Town13LM100.json）
local function label(K, parent: Instance, id: string, text: string, x: number, y: number, z: number, raw: boolean?)
	local anchor = Instance.new("Part")
	anchor.Name = "LM100Label_" .. id
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = false, false, false
	anchor.CastShadow = false
	anchor.Position = (if raw then K.wr else K.w)(x, y, z)
	table.insert(usedLabels, anchor.Position)
	local gui = Instance.new("BillboardGui")
	gui.Name = "NameTag"
	gui.Size = UDim2.fromOffset(240, 24)
	gui.MaxDistance = LABEL_MAX
	gui.LightInfluence = 0
	gui.Parent = anchor
	local t = Instance.new("TextLabel")
	t.AnchorPoint = Vector2.new(0.5, 1)
	t.Position = UDim2.fromScale(0.5, 1)
	t.Size = UDim2.fromOffset(0, 20)
	t.AutomaticSize = Enum.AutomaticSize.X
	t.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
	t.BackgroundTransparency = 0.35
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Font = Enum.Font.GothamBold
	t.TextSize = 13
	t.Text = text
	t.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
	pad.Parent = t
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = t
	anchor.Parent = parent
end

function Town13LM100.build(K: any, parent: Folder): number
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
		if r.build then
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
					label(K, visual, r.id, text, r.x, (r.top or 6) + LABEL_UP, r.z, true)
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
-- 札はいつもずかんの場所（at）の真上。高さは近く（半径 rad）の部品のてっぺん（大きな地面・水・壁はのぞく）。
-- 近くに無ければ、少し広く（r + 20）さがした部品のてっぺん（6〜30 におさめる）。どちらにも無い所（今の街に無い地区）は出さない。
-- 高さをさがすとき、ほかの名所（Town13LM100）・都市高速・モール・札そのものの部品は見ない（となりの建物の上に出ないように）。
-- 近くにほかの札があるとき（宝満山と竈門神社の上宮・名所 100 の札）は、上へずらして重ねない。
function Town13LM100.bookLabels(K, model: Instance): number
	if Geo.ENABLED ~= true then
		return 0
	end
	local spots = {}
	for _, card in ipairs(LandmarkBook.LIST) do
		local p = card.at and card.at[1]
		if p then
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
		local y: number? = s.top or (if s.top2 then math.clamp(s.top2, 6, 30) else nil)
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
			local p = s.card.at[1]
			label(K, folder, s.card.id, s.card.name, p[1], yy, p[2])
			n += 1
		end
	end
	folder:SetAttribute("Count", n)
	return n
end

return Town13LM100
