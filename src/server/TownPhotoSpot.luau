-- INTL-001: きめポーズ写真の場所（磨きこみ案の 6 番）。百道の浜に、丸い台・浜の鳥居・小さな看板を置く（コードの部品だけ・アップロードなし）。
-- 台に立ったときのカメラは、クライアント（PhotoSpot）が動かす。サーバーは位置を Workspace の属性で教えるだけ
-- （PhotoSpot・PhotoCamera・PhotoFrame1〜N・PhotoRadius）。だれが立っているかは数えない・保存しない・送らない。
-- 実在の神社の名前や印は入れない（形だけの赤い鳥居）。看板の字は Config.FUKUOKA_TOWN.PHOTO.SIGN_TEXT だけ。
-- 座標は街の座標（TownKit）。FukuokaTown.build が、行事の飾りのあとに呼ぶ。
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local P = Config.FUKUOKA_TOWN.PHOTO
local Town13Play = require(script.Parent.Town13Play)

-- TOWN-023: 新しい街（Town13Layout.ENABLED = true）では、カメラ・1 枚に入れる点・鳥居の場所だけ Town13Play.PHOTO にする
-- （新しい海のタワーが台のうしろに入る向き）。TOWN-039: 台と看板の場所も Town13Play.PHOTO（浜といっしょに x +95）。文・半径・大きさは今のまま。false なら今と同じ
local function settings()
	if not Town13Play.enabled() then
		return P
	end
	local N = Town13Play.PHOTO
	local out = table.clone(P)
	out.CAMERA = N.CAMERA
	out.FRAME = N.FRAME
	local torii = table.clone(P.TORII)
	torii.x, torii.z = N.TORII.x, N.TORII.z
	out.TORII = torii
	out.SPOT = { x = N.SPOT.x, z = N.SPOT.z }
	local sign = table.clone(P.SIGN)
	sign.x, sign.z = N.SIGN.x, N.SIGN.z
	out.SIGN = sign
	return out
end

local TownPhotoSpot = {}

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

function TownPhotoSpot.build(K, parent)
	local P = if P then settings() else nil
	if not P or P.ENABLED ~= true then
		Workspace:SetAttribute("PhotoSpot", nil)
		return nil
	end
	local keep = { keep = true } -- メッシュの街でも見える（この台と鳥居はメッシュに入っていない）
	local deco = { keep = true, collide = false }
	local s = P.SPOT
	-- 丸い台（低い・上を歩ける）とふちの輪
	K.cyl(parent, "Photo_Stage", s.x, s.z, 0, 0.2, P.RADIUS * 2, Color3.fromRGB(250, 248, 240), keep)
	K.cyl(parent, "Photo_Ring", s.x, s.z, 0.2, 0.24, P.RADIUS * 2 - 0.3, rgb(P.TORII.color), deco)
	K.cyl(parent, "Photo_Center", s.x, s.z, 0.2, 0.26, P.RADIUS * 2 - 0.9, Color3.fromRGB(250, 248, 240), deco)
	-- 浜の鳥居（along "x" の形: 柱は z にならぶ＝ x の方向から正面に見える）
	local t = P.TORII
	local col = rgb(t.color)
	local hz = t.width / 2
	local th = math.max(0.5, t.height * 0.09)
	K.cyl(parent, "Photo_Torii_PillarL", t.x, t.z - hz, 0, t.height, th * 1.1, col, keep)
	K.cyl(parent, "Photo_Torii_PillarR", t.x, t.z + hz, 0, t.height, th * 1.1, col, keep)
	K.box(parent, "Photo_Torii_Kasagi", t.x - th * 0.7, t.x + th * 0.7, t.height, t.height + th, t.z - hz * 1.35, t.z + hz * 1.35, col, deco)
	K.box(parent, "Photo_Torii_Nuki", t.x - th * 0.4, t.x + th * 0.4, t.height * 0.74, t.height * 0.74 + th * 0.7, t.z - hz * 1.12, t.z + hz * 1.12, col, deco)
	-- 台の後ろの小さな看板（日本語と英語）
	local g = P.SIGN
	K.signPost(parent, "Photo_Sign", g.x, g.z, g.w, g.h, g.yTop, P.SIGN_TEXT, { fg = col })
	-- クライアントへ位置を教える（Roblox の座標）
	Workspace:SetAttribute("PhotoSpot", K.w(s.x, 0.2, s.z))
	Workspace:SetAttribute("PhotoCamera", K.w(P.CAMERA.x, P.CAMERA.y, P.CAMERA.z))
	for i, f in ipairs(P.FRAME) do
		Workspace:SetAttribute("PhotoFrame" .. i, K.w(f.x, f.y, f.z)) -- 1 枚に入れたい点（クライアントが向きと画角を決める）
	end
	Workspace:SetAttribute("PhotoRadius", P.RADIUS)
	return parent
end

return TownPhotoSpot
