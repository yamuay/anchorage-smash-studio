-- Gear Loadout の型と許可リスト（FR-5）。見た目だけで、能力値・スコアには関係しない。
local LoadoutTypes = {}

local function c(id, name, r, g, b, unlockClears, price)
	return { id = id, name = name, color = Color3.fromRGB(r, g, b), unlockClears = unlockClears or 0, price = price }
end

-- 先頭の色が初期装備。unlockClears が 1 以上の色は、試合（コーチとの練習も）をその回数終えると無料解禁（FR-5.8）。回数は PlayerData.addClear が数える
-- GEAR-REAL-001（オーナー 2026-12-02「バリエーションも増やして」）: 色を増やし、グローブ・トランクス・パープラチアットに「もよう」を足した。
-- もようのカテゴリは pattern = of（どの装備のもようか）。もようの id は画像の名前（assets/textures/gear/<物>_<id>.png）と同じ。
-- 解禁は 1・3・5 回（5 年生がめざしやすいように、少しずつ増える）。id は保存データに入るので、今までの id は変えない
-- ANCHOR-P-001（オーナー 2026-12-07「版2のおすすめで段1から作る」）: 7 番目の値 price がある色は、試合の回数ではなく
-- アンカレP と交換して使えるようになる（見た目だけ・強さは変わらない・1 回交換すればずっと使える）。交換したかは
-- PlayerData の ap.owned（key は「カテゴリの id:色の id」）。値段は出したあと変えない（変えても交換ずみの子の のこりはずれない）
-- I18N-001: 数の入る文（string.format の型。scripts/i18n.py の訳の表と同じ形のまま直す）
LoadoutTypes.TEXT = {
	locked = "ロック\n試合%d回\nで解放", -- GEAR-REAL-001: ロッカーの、まだ使えない色のボタン
	locked_note = "試合を%d回終えると使えるよ",
	unlocked_more = "%s・%s など %dこ", -- GEAR-REAL-001: 一度に多く解禁されたとき（2 つと数だけ）
}

LoadoutTypes.CATEGORIES = {
	{
		id = "gloves",
		label = "グローブ",
		group = "fight",
		colors = {
			c("red", "赤", 230, 60, 60),
			c("blue", "青", 40, 110, 230),
			c("yellow", "黄色", 250, 200, 40),
			c("black", "黒", 34, 34, 40),
			c("pink", "ピンク", 255, 120, 190, 1),
			c("white", "白", 240, 240, 236, 1),
			c("green", "緑", 50, 160, 80, 3),
			c("gold", "金", 214, 168, 58, 5),
			c("sky", "水色", 120, 200, 240, 0, 100), -- ANCHOR-P-001: アンカレP 100
			c("purple", "むらさき", 140, 80, 200, 0, 100), -- ANCHOR-P-001: アンカレP 100
		},
	},
	{
		id = "glovesPattern",
		label = "グローブのもよう",
		group = "fight",
		pattern = "gloves",
		colors = {
			c("plain", "無地", 200, 200, 210),
			c("star", "星", 255, 206, 60),
			c("twotone", "ツートン", 246, 246, 244, 1),
			c("wave", "波", 90, 190, 240, 3),
			c("bolt", "いなずま", 255, 228, 70, 5),
		},
	},
	{
		id = "kickPants", -- id は保存データに入っているので変えない
		label = "トランクス", -- GEAR-REAL-001: ムエタイのパンツの名前に合わせた（前は「キックパンツ」）
		group = "fight",
		colors = {
			c("green", "緑", 60, 180, 90),
			c("purple", "むらさき", 150, 90, 220),
			c("orange", "オレンジ", 255, 140, 30),
			c("red", "赤", 210, 40, 50),
			c("blue", "青", 30, 60, 160),
			c("white", "白", 240, 240, 240, 1),
			c("black", "黒", 30, 30, 36, 3),
			c("pink", "ピンク", 255, 130, 190, 5),
			c("gold", "金", 214, 168, 58, 0, 100), -- ANCHOR-P-001: アンカレP 100
		},
	},
	{
		id = "kickPantsPattern",
		label = "トランクスのもよう",
		group = "fight",
		pattern = "kickPants",
		colors = {
			c("plain", "無地", 200, 200, 210),
			c("side", "ライン", 240, 190, 50), -- スマホで「サイドライン」が 2 行に折れたので短くした（GEAR-REAL-001 の Studio 確認）
			c("star", "星", 255, 206, 60, 1),
			c("wave", "波", 90, 190, 240, 3),
			c("flame", "ほのお", 250, 120, 30, 5),
		},
	},
	{
		id = "anklePads",
		label = "アンクルサポーター",
		group = "fight",
		colors = {
			c("white", "白", 240, 240, 240),
			c("red", "赤", 230, 60, 60),
			c("black", "黒", 34, 34, 40),
			c("gold", "金", 240, 190, 60, 1),
		},
	},
	{
		id = "praJiad",
		label = "パープラチアット（うでの輪）",
		group = "fight",
		colors = {
			c("red", "赤", 200, 40, 44),
			c("blue", "青", 30, 90, 200),
			c("white", "白", 245, 243, 236, 1),
			c("black", "黒", 40, 40, 48, 3),
			c("green", "緑", 40, 150, 70, 3),
			c("gold", "金", 214, 168, 58, 5),
		},
	},
	{
		id = "praJiadPattern",
		label = "うでの輪のもよう",
		group = "fight",
		pattern = "praJiad",
		colors = {
			c("plain", "無地", 200, 200, 210),
			c("stripes", "しま", 250, 248, 240),
			c("checker", "格子", 230, 230, 236, 1),
			c("gold", "金の糸", 238, 192, 64, 3),
		},
	},
	-- LOCKER-SPIN-001（オーナー 2026-12-04「マウスピースは口の中で見えないので不要です」）: マウスピース（id mouthguard）を外した。
	--   保存データに mouthguard が残っていても、読みこみの sanitize は今のカテゴリだけを残すので、自然に消える（壊れない）。
	--   クライアントから mouthguard を送られても、setPick が getColor で nil になり受け付けない。
}

local byId = {}
for _, cat in ipairs(LoadoutTypes.CATEGORIES) do
	local colors = {}
	for _, entry in ipairs(cat.colors) do
		colors[entry.id] = entry
		entry.key = cat.id .. ":" .. entry.id -- ANCHOR-P-001: 交換の印の key
	end
	byId[cat.id] = { category = cat, colors = colors }
end

function LoadoutTypes.getCategory(categoryId)
	local e = byId[categoryId]
	return e and e.category or nil
end

function LoadoutTypes.getColor(categoryId, colorId)
	local e = byId[categoryId]
	return e and e.colors[colorId] or nil
end

-- 今えらんでいる色・もようの entry（無ければ初めの物）
function LoadoutTypes.pick(loadout, categoryId)
	local e = byId[categoryId]
	if not e then
		return nil
	end
	local entry = type(loadout) == "table" and e.colors[loadout[categoryId]] or nil
	return entry or e.category.colors[1]
end

-- owned: 交換した品の印（{ [key] = 値段 }・無ければ nil）。値段のある色は、交換したときだけ使える
function LoadoutTypes.isUnlocked(entry, clears, owned)
	if entry.price ~= nil then
		return type(owned) == "table" and owned[entry.key] ~= nil
	end
	return clears >= entry.unlockClears
end

-- ANCHOR-P-001: 交換できる品の値段（key は「カテゴリの id:色の id」。交換できない品は nil）
function LoadoutTypes.priceOf(key)
	if type(key) ~= "string" then
		return nil
	end
	local catId, colorId = string.match(key, "^([%w]+):([%w]+)$")
	local entry = catId and LoadoutTypes.getColor(catId, colorId) or nil
	return entry and entry.price or nil
end

function LoadoutTypes.default()
	local loadout = {}
	for _, cat in ipairs(LoadoutTypes.CATEGORIES) do
		loadout[cat.id] = cat.colors[1].id
	end
	return loadout
end

-- 保存データやクライアントの値を、許可リストにある解禁済みの色だけに直す
function LoadoutTypes.sanitize(loadout, clears, owned)
	local result = LoadoutTypes.default()
	if type(loadout) ~= "table" then
		return result
	end
	for _, cat in ipairs(LoadoutTypes.CATEGORIES) do
		local entry = LoadoutTypes.getColor(cat.id, loadout[cat.id])
		if entry and LoadoutTypes.isUnlocked(entry, clears, owned) then
			result[cat.id] = entry.id
		end
	end
	return result
end

-- ちょうどその回数で解禁される色の名前（「グローブ ピンク」の形）
function LoadoutTypes.newlyUnlocked(clears)
	local names = {}
	for _, cat in ipairs(LoadoutTypes.CATEGORIES) do
		for _, entry in ipairs(cat.colors) do
			if entry.unlockClears == clears and clears > 0 then
				table.insert(names, cat.label .. " " .. entry.name)
			end
		end
	end
	return names
end

return LoadoutTypes
