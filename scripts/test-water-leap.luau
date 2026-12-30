-- GODS-WATER-001: src/shared/WaterLeap.luau の確かめ。動かし方: python scripts/test-water-leap.py（luau CLI が要る）
-- W（Config の数）・Vector3 の代わり・WaterLeap は、上の .py が先につなぐ
local function check(c, msg)
	if not c then
		error("FAIL: " .. msg)
	end
	print("ok  " .. msg)
end
-- 世界: water(x, z) = 水か。dryOk(x, z) = 岸に立てるか。roof(from, to, h) = 道すじが空いているか
local function world(water, dryOk, clear, free)
	return {
		isWater = function(p) return water(p.X, p.Z) end,
		dry = function(p) return if not water(p.X, p.Z) and (dryOk == nil or dryOk(p.X, p.Z)) then p else nil end,
		wet = function(p) return if water(p.X, p.Z) then p else nil end,
		free = free or function() return true end,
		clear = clear or function() return true end,
	}
end
local X = Vector3.new(1, 0, 0)
local function at(x) return Vector3.new(x, 0, 0) end
-- goal の gap 手前まで、何回飛べば着くか（飛べる所がなければ nil）
local function hops(q, x0, goal, gap)
	local pos, n = at(x0), 0
	while n < 40 do
		local far = goal - pos.X - gap
		if not q.isWater(pos) or far < W.MIN * 2 then
			return n, pos
		end
		local l = WaterLeap.plan(pos, X, far, W, q)
		if not l then
			return nil, pos
		end
		pos, n = l.to, n + 1
	end
	return nil, pos
end

-- 1. 那珂川（はば 156）: 1 回で向こう岸
local river = function(x) return x > 0 and x < 156 end
local l = WaterLeap.plan(at(-10), X, 600, W, world(river))
check(l and not l.wet and l.to.X >= 156 and l.to.X < 156 + W.STEP and l.h > W.ARC_LOW, "川は 1 回で向こう岸のいちばん手前へ")
-- 2. 水がなければ飛ばない
check(WaterLeap.plan(at(-900), X, 600, W, world(river)) == nil, "すぐ先に水がなければ飛ばない")
-- 3. 大濠の池（はば 936）: 続けて飛んで渡る
local pond = function(x) return x > 0 and x < 936 end
l = WaterLeap.plan(at(-10), X, 2000, W, world(pond))
check(l and l.wet and l.to.X > 250, "広い水は、水の中のいちばん遠い所へ")
local n, pos = hops(world(pond), l.to.X, 2000, 0)
check(n and n <= 4 and pos.X >= 936, "池を " .. tostring(n and n + 1) .. " 回で渡る")
-- 4. 子が海の中（どこまでも水）: 子の手前に着く
local sea = function(x) return x > 0 end
l = WaterLeap.plan(at(-10), X, 200, W, world(sea))
check(l and l.wet and l.to.X <= 190 and l.to.X >= 160, "海の中の子の手前に着く（通りこさない）")
-- 5. 向こう岸がビルでふさがっている: 岸ぎわの水の中へ
l = WaterLeap.plan(at(-10), X, 600, W, world(river, function() return false end))
check(l and l.wet and l.to.X < 156 and l.to.X > 156 - 2 * W.STEP, "岸に立てなければ、岸ぎわの水の中へ")
-- 6. 上に高架: 低い山なりなら通れる
l = WaterLeap.plan(at(-10), X, 600, W, world(river, nil, function(_, _, h) return h <= W.ARC_LOW end))
check(l and l.h == W.ARC_LOW and not l.wet, "高架の下は低い山なりで飛ぶ")
-- 7. 道すじがどれもだめ: nil（前と同じ歩き方へ）
check(WaterLeap.plan(at(-10), X, 600, W, world(river, nil, function() return false end)) == nil, "通れなければ飛ばない")
-- 8. まっすぐがだめなら横の向き
l = WaterLeap.plan(at(-10), X, 600, W, world(river, nil, function(_, to) return math.abs(to.Z) > 10 end))
check(l and math.abs(l.to.Z) > 10, "まっすぐがだめなら少し横へ")
-- 9. 岸にほかの神さまがいる: そこへは着かない
l = WaterLeap.plan(at(-10), X, 600, W, world(river, nil, nil, function(p) return p.X < 156 or p.X > 200 end))
check(l and (l.to.X < 156 or l.to.X > 200), "ほかの神さまのいる岸には着かない")
-- 10. 太宰府の池（はば 416 × 208）を水の中から出る
l = WaterLeap.plan(at(100), X, 600, W, world(function(x) return x > 0 and x < 208 end))
check(l and not l.wet and l.to.X >= 208, "水の中から岸へ上がる")
-- 11. MIN より短い長さでは飛ばない・水が SEE（5 こ）より先なら飛ばない（Codex A1）
check(WaterLeap.plan(at(-10), X, W.MIN - 1, W, world(sea)) == nil, "MIN より短い長さでは飛ばない")
check(WaterLeap.plan(at(-5 * W.STEP + 1), X, 600, W, world(river)) ~= nil, "5 こ先が水なら飛ぶ")
check(WaterLeap.plan(at(-6 * W.STEP + 1), X, 600, W, world(river)) == nil, "6 こ先の水では飛ばない")
-- 12. 遠い水の 3 か所がどれもふさがっていれば nil
check(WaterLeap.plan(at(-10), X, 300, W, world(sea, nil, function(_, to) return math.sqrt((to.X + 10) ^ 2 + to.Z ^ 2) < 230 end)) == nil, "遠い 3 か所がふさがっていれば飛ばない")
print("PASS")
