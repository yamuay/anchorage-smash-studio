--!strict
-- TOWN-019: 1/13 の福岡の街の「約束」（座標と、区画ごとの場所）。docs/proposals/TOWN_REPLACE_2026-12-01.md
-- オーナー 2026-12-01 22:08 JST「Bで進めてください。なくなる機能は、同じクオリティで複数のスレッドで再実装して再現してください。」
--
-- 座標は、今の街と同じ「街の座標」（TownKit）: x = 扉を出て右が＋（西）・z = 扉から前へが＋（南）・y = 高さ（studs）。
--   Roblox の位置 = (ox + x, y, oz - z)。だから +x が西、+z が南になる。左右は反対にしない（実物と同じ向き）。
--   試作（experiments/real_block の段階 J）の位置 (X, Z) からは: x = -(X + ずらす数)・z = Z + CENTER_Z。部品の向きは、試作の turn に 180 度を足す。
--   ずらす数: 試作の X が -24 より小さい物は -WEST_SHIFT（高架の通り道を空ける）・30 より大きい物は +EAST_SHIFT（那珂川を通す）・ほかは 0。
--   例外: 港のタワーと魚市場は、ジムの近くの港（LOTS.harbor）へ移す。
--
-- ランドマークと間のビルの場所は src/shared/Town13Town.json（scripts/gen-town13-town.py が作り、重ならないことも確かめる）。
--
-- 決まり: このファイルと LOTS の数字は、TOWN-019 のスレッドだけが直す。ほかのスレッドは、自分の区画の中だけに物を置く。
--   数字を変えたいときは、自分で直さずに TOWN-019 のスレッドに知らせる。
local Town13Layout = {}

export type Rect = { x0: number, x1: number, z0: number, z1: number }

Town13Layout.CENTER_Z = 115 -- 大通りのまん中（街の z）
Town13Layout.WEST_SHIFT = 8.5
Town13Layout.EAST_SHIFT = 18
Town13Layout.AVENUE = 12 -- 大通りの、ビルの面から面まで

-- 陸の広さ。海は z < 0。外には見えない壁を置く（海側の壁は、今の街と同じ z = -11）
Town13Layout.LAND = { x0 = -245, x1 = 340, z0 = 0, z1 = 292 } :: Rect -- 糸島（東）と宗像・福津（西）の地区まで広げた（TOWN-037・PR #208）
Town13Layout.SEA_FRONT = 11

-- 区画（街の座標）。owner = その区画に物を置く機能 ID。重ならないことは、計画の表で確かめてある
Town13Layout.LOTS = {
	plaza = { owner = "TOWN-019", rect = { x0 = -22, x1 = 22, z0 = 0, z1 = 30 } }, -- 扉の前の広場（絵地図は TOWN-023）
	harbor = { owner = "TOWN-019", rect = { x0 = 23, x1 = 84, z0 = 2, z1 = 30 } }, -- 魚市場と港のタワー（広場の前の道〔z 30.2〜〕の手前まで）
	river = { owner = "TOWN-019", rect = { x0 = -43.5, x1 = -31.5, z0 = -11, z1 = 155.5 } }, -- 那珂川（水と橋。南の道〔z 156〜〕の手前で終わる）
	beach = { owner = "TOWN-023", rect = { x0 = 84, x1 = 190, z0 = -11, z1 = 30 } }, -- 百道の浜（ラリー・波・写真・海の家。場所は今の街と同じ）
	hakataOld = { owner = "TOWN-021", rect = { x0 = -150, x1 = -52, z0 = 4, z1 = 48 } }, -- 博多の町（お祭りの神社・走る舁き山・アーケード）
	nakasu = { owner = "TOWN-021", rect = { x0 = -50, x1 = -43.5, z0 = 4, z1 = 108 } }, -- 那珂川の東の岸（屋台）
	dazaifu = { owner = "TOWN-020", rect = { x0 = -46, x1 = 42, z0 = 168, z1 = 272 } }, -- 太宰府
	homan = { owner = "TOWN-020", rect = { x0 = 42, x1 = 160, z0 = 164, z1 = 284 } }, -- 宝満山（中心 x 100・z 224）
	ohori = { owner = "TOWN-020", rect = { x0 = 192, x1 = 280, z0 = 56, z1 = 150 } }, -- 大濠の池
	jr = { owner = "TOWN-022", rect = { x0 = -178, x1 = -84, z0 = 60, z1 = 72 } }, -- 博多駅のうしろの JR ふう・新幹線ふう
	tenjinRail = { owner = "TOWN-022", rect = { x0 = 23.8, x1 = 30.2, z0 = 34, z1 = 160 } }, -- 天神の高架（大通りの上も通る）
	airport = { owner = "TOWN-022", rect = { x0 = -175, x1 = -72, z0 = 150, z1 = 212 } }, -- 滑走路とさく（今の街の場所 x -171〜-76・z 184〜206 は、この中に入る）
	hakozaki = { owner = "TOWN-033", rect = { x0 = -184, x1 = -152, z0 = 0.5, z1 = 58 } }, -- 筥崎宮（参道が海へ向く）
	sumiyoshi = { owner = "TOWN-033", rect = { x0 = -184, x1 = -151, z0 = 86, z1 = 107.6 } }, -- 住吉神社と楽水園
	tochoji = { owner = "TOWN-033", rect = { x0 = -71.5, x1 = -50.5, z0 = 139, z1 = 155 } }, -- 東長寺（五重の塔の南。北の間のビル f47・f48〔z 〜138.5〕をよける）
	tochojiPath = { owner = "TOWN-033", rect = { x0 = -87, x1 = -71.5, z0 = 139, z1 = 150 } }, -- 東長寺の参道（空港の区画〔z 150〜〕の手前まで）
	itoshima = { owner = "TOWN-037", rect = { x0 = 285, x1 = 340, z0 = -11, z1 = 292 } }, -- 糸島（二見ヶ浦・芥屋の大門・白糸の滝）
	munakata = { owner = "TOWN-037", rect = { x0 = -245, x1 = -199, z0 = -11, z1 = 292 } }, -- 宗像・福津（宮地嶽神社・宗像大社〔x 〜-205.7〕）。東どなりの x -199〜-185 は JR ふうの高架と柱（区画に入れない）。z 184〜206 は飛行機の着陸の通り道なので物を置かない
	kasuga = { owner = "TOWN-036", rect = { x0 = -72, x1 = -46.5, z0 = 163, z1 = 268 } }, -- 春日神社（参道は南の道〔z 156〜163〕の x -61〜-57 から北へ）
	castle = { owner = "TOWN-034", rect = { x0 = 55.6, x1 = 69.4, z0 = 138.3, z1 = 153.4 } }, -- 福岡城跡（お城のやぐらのうしろ・Town13Tenjin.SITES と同じ）
	museum = { owner = "TOWN-034", rect = { x0 = 192, x1 = 218, z0 = 166, z1 = 184 } }, -- 美術館（大濠の池の南東のかどの外）
	garden = { owner = "TOWN-034", rect = { x0 = 225, x1 = 255, z0 = 170, z1 = 198 } }, -- 友泉亭（大濠の南）
	market = { owner = "TOWN-032", rect = { x0 = -31, x1 = -9, z0 = 55, z1 = 63.5 } }, -- 柳橋の市場（那珂川の西の岸）
} :: { [string]: { owner: string, rect: Rect } }

-- 水（陸に開ける穴。水と底は TOWN-019 が作る）。river = 那珂川・ohori = 大濠の池・dazaifu = 太宰府の心字池（広さは今の街と同じ）
Town13Layout.WATER = {
	river = { x0 = -43.5, x1 = -31.5, z0 = 0, z1 = 155.5 },
	ohori = { x0 = 198, x1 = 270, z0 = 75, z1 = 131 },
	dazaifu = { x0 = 4, x1 = 36, z0 = 196, z1 = 212 },
} :: { [string]: Rect }

-- 道の面（見た目だけの薄い板。TOWN-019 が作る）。車の道すじ（TOWN-022）は、この上か、Town13Town.json の streets の上を通る
Town13Layout.ROADS = {
	avenue = { x0 = -185, x1 = 190, z0 = 109, z1 = 121 }, -- 大通り
	bay = { x0 = -30, x1 = 190, z0 = 30.2, z1 = 34.2 }, -- 広場の前の道（海の側）
	south = { x0 = -72, x1 = 190, z0 = 156, z1 = 163 }, -- 太宰府・宝満山・大濠へ行く道
} :: { [string]: Rect }

-- 那珂川の橋（z のまん中・はば）。上の面は地面と同じ高さ 0
Town13Layout.BRIDGES = { { z = 26, w = 8 }, { z = 115, w = 14 }, { z = 149, w = 8 } } :: { { z: number, w: number } }

-- 今の街と同じ形で置きなおすときに使うずれ（今の街の座標に足す）
Town13Layout.MOVE = {
	dazaifu = { x = 0, z = 24 }, -- 太宰府と宝満山（今の z 150〜244 → 174〜268・宝満山の中心 z 200 → 224）
	ohori = { x = 102, z = 3 }, -- 大濠の池（今の池 x 96〜168・z 72〜128 → x 198〜270・z 75〜131）
} :: { [string]: { x: number, z: number } }

-- 新しい街で遊ぶか。作っているあいだは false（今の街のまま）。全部の再現と確認が終わったら true にして、最後に古い街を消す
Town13Layout.ENABLED = true

return Town13Layout
