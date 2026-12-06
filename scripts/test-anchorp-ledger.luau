-- ANCHOR-P-001: アンカレP の帳面（AnchorPLedger）の計算の確かめ。Roblox の外の luau CLI で動く（CI にはまだ入れていない）。
-- 動かし方: リポのいちばん上で  luau scripts/test-anchorp-ledger.luau
local L = require("../src/server/AnchorPLedger")
local rules = { DAILY_CAP = 200, SEVEN = 7, SEVEN_P = 50 }
local prices = { ["gloves:sky"] = 100, ["gloves:purple"] = 100 }
local function priceOf(k) return prices[k] end
local function check(c, msg) if not c then error("FAIL: " .. msg) end print("ok  " .. msg) end

-- 1 once is idempotent
local ap = L.clean(nil)
local pend = { { id = "waza:jab", kind = "once", p = 5 }, { id = "waza:jab", kind = "once", p = 5 } }
L.apply(ap, pend, rules)
check(ap.earned == 5, "once twice in one batch = 5")
L.apply(ap, pend, rules) -- retry of the same save
check(ap.earned == 5, "retry does not double once")

-- 2 play cap and dedupe
local items = {}
for i = 1, 25 do table.insert(items, { id = "m:x:" .. i, kind = "play", p = 10, day = "20261207" }) end
L.apply(ap, items, rules)
check(ap.earned == 205, "play capped at 200/day")
L.apply(ap, items, rules)
check(ap.earned == 205, "play retry not double")
L.apply(ap, { { id = "m:x:1", kind = "play", p = 10, day = "20261208" } }, rules)
check(ap.earned == 215 and ap.today.day == "20261208" and ap.today.got == 10, "new day resets cap")
L.apply(ap, { { id = "m:x:99", kind = "play", p = 10, day = "20261207" } }, rules)
check(ap.earned == 215, "old-day play dropped")

-- 3 visit + seven
local v = L.clean(nil)
for d = 1, 7 do
  local day = string.format("202612%02d", d)
  L.apply(v, { { id = "day:" .. day, kind = "visit", p = 20, day = day } }, rules)
end
check(L.stamps(v) == 7 and v.earned == 7 * 20 + 50, "7 stamps -> +50 once")
L.apply(v, { { id = "day:20261201", kind = "visit", p = 20, day = "20261201" } }, rules)
check(v.earned == 190, "same day visit not double, seven not double")

-- 4 buy atomic: two servers both saw 150, each buys 100
local stored = L.clean(nil); stored.earned = 150
local a = L.clean(stored); local _, r1 = L.apply(a, {}, rules, "gloves:sky", priceOf)
check(r1 == "bought" and L.balance(a) == 50, "first buy ok")
-- second server's UpdateAsync runs on the NEW stored value (a)
local b = L.clean(a); local _, r2 = L.apply(b, {}, rules, "gloves:purple", priceOf)
check(r2 == "short" and L.balance(b) == 50, "second buy short, no negative")
local _, r3 = L.apply(L.clean(a), {}, rules, "gloves:sky", priceOf)
check(r3 == "owned", "already owned")
local _, r4 = L.apply(L.clean(a), {}, rules, "gloves:red", priceOf)
check(r4 == "bad", "not for trade")
-- buy uses pending earned in same write
local c = L.clean(nil)
local _, r5 = L.apply(c, { { id = "m:y:1", kind = "play", p = 10, day = "20261207" }, { id = "day:20261207", kind = "visit", p = 20, day = "20261207" }, { id="seed", kind="once", p=70 } }, rules, "gloves:sky", priceOf)
check(r5 == "bought" and L.balance(c) == 0, "pending counted before buy")

-- 5 clean garbage
local g = L.clean({ earned = -5, owned = { ["x"] = "a", [1] = 3 }, days = { bad = true, ["20261207"] = true }, today = { day = 5 } })
check(g.earned == 0 and next(g.owned) == nil and L.stamps(g) == 1 and g.today.day == "", "clean garbage")
check(L.dayKey(1765062000) == "20251207", "jst day key") -- 2025-12-06 23:00Z = 12-07 08:00 JST
print("ALL PASS")
