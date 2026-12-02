--!strict
-- TOWN-021: 1/13 の新しい街での、季節の行事の場所（docs/proposals/TOWN_REPLACE_2026-12-01.md 4 章・5 章）。
-- 今の街の場所は Config.WORLD_CLOCK.EVENTS のまま（このファイルは読まない）。Town13Layout.ENABLED = true のときだけ、
-- TownEvents が id ごとに、ここの場所で Config の場所を上書きする（期間・文・部品の形・数の上限は Config のまま）。
--
-- 場所は、このスレッドの区画（Town13Layout.LOTS の hakataOld と nakasu）の中だけ（TOWN-038: 区画といっしょに x を 40 引いた）。scripts/gen-town13-yamakasa.py が、
-- 行事の飾りの広さが区画の中にあり、舁き山のコース・博多の町の建物とぶつからないことを確かめる（同じ日に出る行事どうしも）。
--   A = 商店街の北の広場・B = 商店街の南の広場・P = お祭りの神社の中（北東）・N = 中洲の川ぞい（屋台の列の切れ目）
-- 例外（区画の外。今の街と同じ場所のまま）:
--   shogatsu = ようこその門（広場。TOWN-019 の区画で、今の街と同じ座標）。hanabi = 海の上の空の光（地面に置く物なし）。
-- 書き方の決まり: 1 行に 1 つの行事。数字は { x, z }（街の座標）。台本が正規表現で読むので、形を変えない。
local Town13Events = {}

export type Spot = {
	spot: { number }?,
	sign: { number }?,
	signYaw: number?,
	kazari: { number }?,
	kaki: { number }?,
	along: string?,
}

Town13Events.SPOTS = {
	tamaseseri = { spot = { -112, 13.5 }, sign = { -112, 17.6 } }, -- A
	ebisu = { spot = { -112, 41 }, sign = { -112, 36.4 } }, -- B
	setsubun = { spot = { -150, 13.5 }, sign = { -150, 18 } }, -- P
	sakura = { spot = { -150, 13.5 }, sign = { -150, 18 } }, -- P（神社の中の花見）
	dontaku = { spot = { -112, 13.5 }, sign = { -112, 17.6 } }, -- A
	yamakasa = { kazari = { -161, 14.6 }, kaki = { -161, 39 }, sign = { -161, 19.2 } }, -- 神社の中（飾り山は一年中・本物の神社と同じ）
	hanabi = { sign = { -86.8, 70 }, signYaw = 90 }, -- 光は今の街と同じ海の上の空。看板だけ中洲の川ぞい（屋台の列の切れ目）
	hojoya = { spot = { -112, 13.5 }, sign = { -112, 17.6 } }, -- A
	tsukimi = { spot = { -150, 13.5 }, sign = { -150, 18 } }, -- P
	tomyo = { spot = { -150, 13.5 }, sign = { -150, 18 } }, -- P
	okunchi = { spot = { -112, 13.5 }, sign = { -112, 17.6 } }, -- A
	nakasu = { spot = { -86.6, 70 }, sign = { -86.8, 77.2 }, along = "z", signYaw = 90 }, -- N（みこしとちょうちんの列を川ぞいにならべる）
	sumo = { spot = { -112, 13.5 }, sign = { -112, 17.6 } }, -- A
	christmas = { spot = { -112, 41 }, sign = { -112, 36.4 } }, -- B
} :: { [string]: Spot }

-- id の行事を、新しい街の場所にした表を返す（E = Config の行事の表。こわさない・コピーを返す）。ここに無い id は E のまま
function Town13Events.apply(E: { [string]: any }): { [string]: any }
	local s = Town13Events.SPOTS[E.id]
	if not s then
		return E
	end
	local out = table.clone(E)
	for k, v in pairs(s :: any) do
		out[k] = v
	end
	return out
end

return Town13Events
