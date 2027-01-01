-- 組み上がった街一式を rbxm のファイル 3 つにまとめる（自分の写しの編集画面だけ）。本番では、これを上げた部品 3 つを place.luau で 1 回で入れる。
-- 出る所: この PC の作業フォルダの serve/out/（city.rbxm・kit.rbxm・mats.rbxm）。地図のデータから作った物なので Git に入れない
assert(game.PlaceId == 0 and not game:GetService("RunService"):IsRunning(), "自分の写しの編集画面だけ")
local H, S = game:GetService("HttpService"), game:GetService("SerializationService")
local U = "http://localhost:8797/"
local city = assert(workspace:FindFirstChild("Fukuoka"), "街が無い")
local kit = assert(game:GetService("ServerStorage"):FindFirstChild("RealCity"), "RealCity が無い")
assert(typeof(city:GetAttribute("Root")) == "CFrame", "印 Root が無い")
for _, n in { "Far", "Rows", "Safe", "Places", "Traffic" } do
	assert(kit:FindFirstChild(n), n .. " が無い")
end
local mats = {}
for _, n in { "office", "curtain", "apart", "punched", "house", "shop", "roof" } do
	mats[#mats + 1] = assert(game:GetService("MaterialService"):FindFirstChild("F_" .. n), "F_" .. n .. " が無い")
end
-- 入れたあとに数え直すための数
kit:SetAttribute("PackCity", #city:GetDescendants())
kit:SetAttribute("PackKit", #kit:GetDescendants())
local out = {}
for name, list in { city = { city }, kit = { kit }, mats = mats } do
	local b = S:SerializeInstancesAsync(list)
	assert(buffer.len(b) < 20 * 1024 * 1024, name .. " が 20 MB をこえた（上げられない）")
	local r = H:RequestAsync({ Url = U .. name .. ".rbxm", Method = "POST", Headers = { ["Content-Type"] = "application/octet-stream" }, Body = buffer.tostring(b) })
	assert(r.Success, r.StatusCode)
	out[name] = buffer.len(b)
	task.wait()
end
out.PackCity, out.PackKit = kit:GetAttribute("PackCity"), kit:GetAttribute("PackKit")
return out
