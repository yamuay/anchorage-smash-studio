-- 街一式を place に入れる（編集画面）。本番と、本番の写しで使う。何度流しても同じ。docs/REALMAP_RELEASE.md の順番で流す。
-- スイッチ（REALMAP.ENABLED）が入ったコードの place にしか入れない: ふだんの改善の公開に、街のデータが混ざらないように。
local ASSETS = { city = 0, kit = 0, mats = 0 } -- pack.luau のファイルを上げた番号。写しだけは 0 のままでよい（この PC のファイルから読む）
local MAIN = 99163873058291
local copy = game.PlaceId == 0
assert((copy or game.PlaceId == MAIN) and not game:GetService("RunService"):IsRunning(), "本番か自分の写しの、編集画面だけ")
local SS, MS, Shared = game:GetService("ServerStorage"), game:GetService("MaterialService"), game:GetService("ReplicatedStorage").Shared
local C = require(Shared.Config:Clone()) :: any
assert(C.FUKUOKA_TOWN.REALMAP.ENABLED == true, "スイッチが入っていないコードなので、街は入れない")
local t0 = os.clock()

local function load(name: string): { Instance }
	if ASSETS[name] ~= 0 then
		local m = game:GetService("InsertService"):LoadAsset(ASSETS[name])
		local list = m:GetChildren()
		for _, x in list do
			x.Parent = nil
		end
		return list
	end
	assert(copy, name .. " の番号が無い")
	local body = game:GetService("HttpService"):GetAsync("http://localhost:8797/out/" .. name .. ".rbxm", true)
	return game:GetService("SerializationService"):DeserializeInstancesAsync(buffer.fromstring(body))
end

-- 先に全部読んで調べる。おかしければ、place は何も変わらない
local city, kit, mats = load("city")[1] :: any, load("kit")[1] :: any, load("mats")
assert(city and city.Name == "Fukuoka" and kit and kit.Name == "RealCity" and #mats == 7, "中身がちがう")
local nCity, nKit = #city:GetDescendants(), #kit:GetDescendants()
assert(nCity == kit:GetAttribute("PackCity") and nKit == kit:GetAttribute("PackKit"), "部品の数が合わない")
local GP = require(Shared.GymPlan:Clone()) :: any
local o, d = C.GYM_PLAN.ORIGIN, GP.FACADE.glass[1]
local D = game:GetService("HttpService"):JSONDecode(kit.Places.Value).door
local root = CFrame.new(o.X + GP.planVector((d[1] + d[2]) / 2, 0, 0).X, 0, o.Z + GP.planVector(0, 0, GP.HALL_STRIP.y0).Z) * CFrame.Angles(0, math.rad(D.yaw), 0) * CFrame.new(-D.x, -D.y, -D.z)
assert(city:GetAttribute("Root"):FuzzyEq(root, 0.01), "ジムの扉の場所が、組み立てた時とちがう（組み立て直す）")

for _, x in { workspace:FindFirstChild("Fukuoka") or false, SS:FindFirstChild("RealCity") or false } do
	if x then
		x:Destroy()
		task.wait()
	end
end
for _, m in mats do
	local old = MS:FindFirstChild(m.Name)
	if old then
		old:Destroy()
	end
	m.Parent = MS
end
-- 大きいので、少しずつ入れる（1 回で入れると Studio が止まる）
local function put(top: Instance, parent: Instance)
	local all = {}
	for _, f in top:GetChildren() do
		local kids = f:GetChildren()
		if #kids > 0 then
			all[#all + 1] = { f, kids }
			for _, k in kids do
				k.Parent = nil
			end
		end
	end
	top.Parent = parent
	for _, e in all do
		for i, k in e[2] do
			k.Parent = e[1]
			if i % 40 == 0 then
				task.wait()
			end
		end
	end
end
put(kit, SS)
put(city, workspace)
assert(#city:GetDescendants() == nCity and #kit:GetDescendants() == nKit, "入れたあとの数が合わない。保存しない")
-- 扉から NEAR studs より遠いますは ServerStorage に置く。サーバーが始まって最初の子のキャラが出たあとに、RealCity.bringLater が出す
-- （はじめから全部 Workspace にあると、できたばかりのサーバーで、キャラが出るまで約 10 秒かかる）
local NEAR = 1500
local door = root * Vector3.new(D.x, D.y, D.z)
local old = kit:FindFirstChild("Later") -- もう分けた写しから作ったファイルの時
local later = old or Instance.new("Folder")
later.Name = "Later"
later.Parent = kit
local nLater = 0
for _, m in city.Cells:GetChildren() do
	local p = m:FindFirstChildWhichIsA("BasePart", true)
	if p and ((p.Position - door) * Vector3.new(1, 0, 1)).Magnitude > NEAR then
		m.Parent = later
		nLater += 1
		if nLater % 20 == 0 then
			task.wait()
		end
	end
end
assert(#city:GetDescendants() + #kit:GetDescendants() == nCity + nKit + (if old then 0 else 1), "分けたあとの数が合わない。保存しない")
return { later = nLater, near = #city.Cells:GetChildren(), city = nCity, kit = nKit, sec = os.clock() - t0 }
