-- TOWN-006: 福岡の季節の行事の飾り（コードの部品だけ・新しい素材のアップロードなし）。街を作るとき（サーバーの起動時）に、
-- その日が行事の期間（Config.WORLD_CLOCK.EVENTS・日本の時間）なら置く。期間の外では何も作らない。
-- 形はすべて自分で作った簡単な形（箱・円柱・玉）。実在の団体・流（ながれ）の名前、紋、ロゴ、人形の顔は作らない。字は一般の言葉だけ（ひらがな）。
-- 決まり: 飾りは見た目だけ。すりぬけないように、まん中に見えない当たりの箱を 1 つだけ置く（期間中だけ当たりの部品が増える）。
-- 座標は街の座標（TownKit）。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local TownKit = require(script.Parent.TownKit)

local rgb = TownKit.rgb

local TownEvents = {}

local WOOD = rgb(150, 110, 76)
local RED = rgb(206, 62, 50)
local WHITE = rgb(250, 246, 236)
local GOLD = rgb(226, 184, 80)
local PINE = rgb(60, 128, 78)

local V = { collide = false, keep = true } -- 見た目だけ（メッシュの街でも残す）

-- 舁き棒（かきぼう）: 台の下を前後に通る丸太
local function poles(K, parent, name, cx, cz, half, length, y, count)
	for i = 1, count do
		local x = cx - half + (i - 1) * (2 * half / (count - 1))
		K.rod(parent, name .. "_Pole" .. i, { x, y, cz - length / 2 }, { x, y, cz + length / 2 }, 0.42, WOOD, V)
	end
end

-- 飾り山（かざりやま）: 高い山。段ごとに色を変え、雲と波（白と水色の玉）・松（緑の玉）・金の玉で飾る
local function kazariyama(K, parent, cx, cz)
	K.box(parent, "Kazariyama_Collider", cx - 2.7, cx + 2.7, 0, 15, cz - 2.7, cz + 2.7, WHITE, { trans = 1, keep = true })
	for _, sx in ipairs({ -2.1, 2.1 }) do
		for _, sz in ipairs({ -2.1, 2.1 }) do
			K.box(parent, "Kazariyama_Leg", cx + sx - 0.25, cx + sx + 0.25, 0, 1.2, cz + sz - 0.25, cz + sz + 0.25, WOOD, V)
		end
	end
	poles(K, parent, "Kazariyama", cx, cz, 2.0, 9.5, 1.0, 4)
	K.box(parent, "Kazariyama_Base", cx - 2.6, cx + 2.6, 1.2, 2.0, cz - 2.6, cz + 2.6, WOOD, V)
	local tiers = {
		{ 2.0, 4.8, 2.3, RED },
		{ 5.1, 7.7, 1.9, rgb(122, 76, 164) },
		{ 8.0, 10.3, 1.5, rgb(60, 112, 190) },
		{ 10.6, 12.4, 1.1, rgb(84, 160, 112) },
	}
	for i, t in ipairs(tiers) do
		K.box(parent, "Kazariyama_Tier" .. i, cx - t[3], cx + t[3], t[1], t[2], cz - t[3], cz + t[3], t[4], V)
		-- 段の上の白と金のふち
		K.box(parent, "Kazariyama_Band" .. i, cx - t[3] - 0.2, cx + t[3] + 0.2, t[2], t[2] + 0.3, cz - t[3] - 0.2, cz + t[3] + 0.2, (i % 2 == 1) and WHITE or GOLD, V)
		-- 4 すみの飾り（雲・波・松）
		local deco = { WHITE, rgb(120, 190, 226), PINE, GOLD }
		for j, s in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
			local d = 1.5 - i * 0.18
			K.blob(parent, "Kazariyama_Deco", cx + s[1] * t[3], t[1] + (t[2] - t[1]) * (0.35 + 0.1 * j), cz + s[2] * t[3], d, d * 0.8, d, deco[(i + j) % #deco + 1], { keep = true })
		end
	end
	K.cyl(parent, "Kazariyama_Mast", cx, cz, 12.7, 14.4, 0.3, GOLD, V)
	K.ball(parent, "Kazariyama_Top", cx, 14.8, cz, 1.0, GOLD, V)
end

-- 舁き山（かきやま）: 低い山。台と丸太と、松の飾り
local function kakiyama(K, parent, cx, cz)
	K.box(parent, "Kakiyama_Collider", cx - 1.7, cx + 1.7, 0, 5.4, cz - 1.7, cz + 1.7, WHITE, { trans = 1, keep = true })
	for _, sx in ipairs({ -1.3, 1.3 }) do
		for _, sz in ipairs({ -1.3, 1.3 }) do
			K.box(parent, "Kakiyama_Leg", cx + sx - 0.2, cx + sx + 0.2, 0, 1.0, cz + sz - 0.2, cz + sz + 0.2, WOOD, V)
		end
	end
	poles(K, parent, "Kakiyama", cx, cz, 1.4, 7.5, 0.85, 6)
	K.box(parent, "Kakiyama_Base", cx - 1.6, cx + 1.6, 1.0, 1.6, cz - 1.6, cz + 1.6, WOOD, V)
	K.box(parent, "Kakiyama_Body", cx - 1.3, cx + 1.3, 1.6, 3.4, cz - 1.3, cz + 1.3, RED, V)
	K.box(parent, "Kakiyama_Band", cx - 1.45, cx + 1.45, 3.4, 3.65, cz - 1.45, cz + 1.45, WHITE, V)
	K.blob(parent, "Kakiyama_Pine", cx - 0.5, 4.3, cz, 1.6, 1.4, 1.6, PINE, { keep = true })
	K.blob(parent, "Kakiyama_Pine", cx + 0.6, 4.1, cz + 0.3, 1.3, 1.1, 1.3, PINE, { keep = true })
	K.ball(parent, "Kakiyama_Top", cx, 5.1, cz, 0.6, GOLD, V)
end

local BUILDERS = {
	yamakasa = function(K, parent, E)
		kazariyama(K, parent, E.kazari[1], E.kazari[2])
		kakiyama(K, parent, E.kaki[1], E.kaki[2])
		if E.sign then
			K.signPost(parent, "Yamakasa_Sign", E.sign[1], E.sign[2], 6.5, 1.3, 3.4, E.text, { fg = rgb(190, 50, 44) })
		end
	end,
}

-- parent: 街の Model の中の Folder・ids: WorldClock.eventsOn の戻り値。戻り値: 作った行事の数
function TownEvents.build(K, parent, ids)
	local n = 0
	for _, id in ipairs(ids) do
		local builder = BUILDERS[id]
		local E
		for _, e in ipairs(Config.WORLD_CLOCK.EVENTS) do
			if e.id == id then
				E = e
			end
		end
		if builder and E then
			builder(K, K.folder(parent, id), E)
			n += 1
		end
	end
	parent:SetAttribute("EventCount", n)
	return n
end

return TownEvents
