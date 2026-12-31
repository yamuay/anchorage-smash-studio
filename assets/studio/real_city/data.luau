-- 扉と名所の場所（Places）・乗り物の道すじ（Traffic）を ServerStorage.RealCity に入れる（自分の写しの編集画面だけ・何度流しても同じ）
assert(game.PlaceId==0) local H=game:GetService("HttpService") local U="http://localhost:8797/data/" local kit=game:GetService("ServerStorage").RealCity local out={}
for n,f in {Places="places.json",Traffic="traffic.json"} do local s=H:GetAsync(U..f,true) H:JSONDecode(s) local v=kit:FindFirstChild(n) or Instance.new("StringValue") v.Name=n v.Value=s v.Parent=kit out[n]=#v.Value end
return out
