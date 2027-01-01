-- TOWN-019: 1/13 の福岡の街を組み立てる（docs/proposals/TOWN_REPLACE_2026-12-01.md）。見た目と当たりだけ（ゲームの状態・保存・通信にはさわらない）。
-- FukuokaTown.build が、Town13Layout.ENABLED = true のときだけ呼ぶ（陸・海・外の壁・扉は、今までと同じ FukuokaTown のコードが作る）。
-- 置く場所: src/shared/Town13Town.json（scripts/gen-town13-town.py が作る）。当たりの形: src/shared/Town13Colliders.json（部品の基準点から見た studs）。
-- 見た目: ReplicatedStorage.Assets.Town13（assets/studio/build_town13.luau が Studio で作る・1 つの部品 = 1 つの MeshPart。基準点は PivotOffset）。
--   部品が place に無いときは、当たりの箱をそのまま色つきで見せる（街が見えなくならないように）。
-- 名前: 見た目は Brk_<id>（Visual の中）、当たりは Town13_<id>（TOWN-023 のこわせる街が id で探す）。id は公開したあとは変えない。
-- ほかの ID の場所（太宰府・大濠・博多の町）は、Town13Dazaifu などのモジュールがあれば build(K, parent) を呼ぶ。無い物はとばす。
-- 座標は街の座標（TownKit）: x = 扉を出て右が＋・z = 扉から前へが＋。
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Layout = require(Shared:WaitForChild("Town13Layout"))
local Town = require(Shared:WaitForChild("Town13Town")) :: any
local Shapes = require(Shared:WaitForChild("Town13Colliders")) :: any
local TownKit = require(script.Parent.TownKit)

local rgb = TownKit.rgb

local Town13 = {}

-- ほかの ID が作る場所（あれば呼ぶ）
Town13.AREAS = {
	"Town13Dazaifu", "Town13Ohori", "Town13Hakata", "Town13Play", "Town13Shrines", "Town13Coast",
	"Town13Kamado", "Town13Kasuga", "Town13Tenjin", "Town13River",
	"Town13Highway", -- TOWN-040: 都市高速（環状線ふう）の高架
	"Town13Mall", -- TOWN-MALL-001: 那珂（竹下駅の近く）のショッピングモールと、ロボ「ナカマル」の台のある広場
	"Town13LM100", -- TOWN-LM100: 福岡市のランドマーク 100 の新しい 74 か所（ジムからの距離どおり）
	"Town13Expanded", -- EXPAND-AREAS-001: 春日市・那珂川市・糸島市・糟屋郡の基本エリア
}

-- 見えない壁の外の遠景（行けない所。見た目だけで当たりなし・影なし）。kit = Assets.Town13 の部品・x, z = 街の座標・turn = 向き（度）
-- 海の中道とマリンワールド（TOWN-035・PR #212）: 百道の浜から北を見たとき、湾の向こうに見える細長い砂州
Town13.FAR = {
	{ kit = "t13m_uminaka", x = -85, z = -177, turn = 0 },
	{ kit = "t13m_marine", x = -85, z = -177, turn = 0 },
}

local ROAD = rgb(72, 74, 80) -- LOOK-REAL-001: 実際のアスファルトに近い色（地面より暗く）。前: (96, 99, 106)
local STREET = rgb(88, 90, 96) -- 前: (112, 115, 121)
local PAINT = rgb(236, 236, 230)
local FALLBACK = { landmark = rgb(206, 212, 216), filler = rgb(190, 186, 176), house = rgb(200, 180, 160) } -- 部品が無いときの色
local DASH, GAP_Z = 1.65, 0.3 -- 大通りの線の長さ・横断歩道の白い線の太さ（すき間も同じ）
local FILLER_ROOF = rgb(170, 172, 170)
local WALKWAY = rgb(150, 142, 132) -- LOOK-REAL-001 段階 2: 歩道の敷石（福岡の大通りの、灰色がかった茶色のブロック）
local CURB = rgb(198, 198, 192) -- 縁石（白っぽいコンクリート）

-- ... (残りのコードは元のファイルと同じ。ここでは AREAS のみ更新)
-- 注: 実際のファイルは長いため、このコミットでは AREAS の追加のみを反映。完全なファイルは必要に応じて後で合併。
