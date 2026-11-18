-- Gear Loadout の型と許可リスト（FR-5）。見た目だけで、能力値・スコアには関係しない。
local LoadoutTypes = {}

local function c(id, name, r, g, b, unlockClears)
	return { id = id, name = name, color = Color3.fromRGB(r, g, b), unlockClears = unlockClears or 0 }
end

-- 先頭の色が初期装備。unlockClears が 1 以上の色は、ミニゲームのクリアで無料解禁（FR-5.8）
LoadoutTypes.CATEGORIES = {
	{
		id = "gloves",
		label = "グローブ",
		group = "fight",
		colors = {
			c("red", "あか", 230, 60, 60),
			c("blue", "あお", 40, 110, 230),
			c("yellow", "きいろ", 250, 200, 40),
			c("pink", "ピンク", 255, 120, 190, 1),
		},
	},
	{
		id = "kickPants",
		label = "キックパンツ",
		group = "fight",
		colors = {
			c("green", "みどり", 60, 180, 90),
			c("purple", "むらさき", 150, 90, 220),
			c("orange", "オレンジ", 255, 140, 30),
			c("white", "しろ", 240, 240, 240, 1),
		},
	},
	{
		id = "anklePads",
		label = "アンクルサポーター",
		group = "fight",
		colors = {
			c("white", "しろ", 240, 240, 240),
			c("red", "あか", 230, 60, 60),
			c("gold", "きん", 240, 190, 60, 1),
		},
	},
	{
		id = "mouthguard",
		label = "モンコン",
		group = "fight",
		colors = {
			c("mint", "ミント", 120, 230, 200),
			c("pink", "ピンク", 255, 150, 200),
			c("sky", "そらいろ", 80, 170, 255, 1),
		},
	},
	{
		id = "entranceRobe",
		label = "にゅうじょうガウン",
		group = "entrance",
		colors = {
			c("crimson", "くれない", 220, 50, 70),
			c("royal", "ロイヤルブルー", 50, 90, 220),
			c("violet", "すみれ", 150, 60, 220, 1),
		},
	},
	{
		id = "entranceMask",
		label = "にゅうじょうマスク",
		group = "entrance",
		colors = {
			c("star", "スターイエロー", 255, 220, 60),
			c("snow", "ゆきしろ", 245, 245, 250),
			c("flame", "ほのお", 255, 110, 60, 1),
		},
	},
}

local byId = {}
for _, cat in ipairs(LoadoutTypes.CATEGORIES) do
	local colors = {}
	for _, entry in ipairs(cat.colors) do
		colors[entry.id] = entry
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

function LoadoutTypes.isUnlocked(entry, clears)
	return clears >= entry.unlockClears
end

function LoadoutTypes.default()
	local loadout = {}
	for _, cat in ipairs(LoadoutTypes.CATEGORIES) do
		loadout[cat.id] = cat.colors[1].id
	end
	return loadout
end

-- 保存データやクライアントの値を、許可リストにある解禁済みの色だけに直す
function LoadoutTypes.sanitize(loadout, clears)
	local result = LoadoutTypes.default()
	if type(loadout) ~= "table" then
		return result
	end
	for _, cat in ipairs(LoadoutTypes.CATEGORIES) do
		local entry = LoadoutTypes.getColor(cat.id, loadout[cat.id])
		if entry and LoadoutTypes.isUnlocked(entry, clears) then
			result[cat.id] = entry.id
		end
	end
	return result
end

-- ちょうどその回数のクリアで解禁される色の名前（「グローブ ピンク」の形）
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
