-- 写しに新しい街を組む（自分の写しの編集画面だけ）。部品はテスト用 place から上げた fk_*
assert(game.PlaceId==0) local H,Ins,SS=game:GetService("HttpService"),game:GetService("InsertService"),game:GetService("ServerStorage") local U="http://localhost:8797/" local t=os.clock()
local GP=require(game.ReplicatedStorage.Shared.GymPlan:Clone()) local C=require(game.ReplicatedStorage.Shared.Config:Clone())
local o=C.GYM_PLAN.ORIGIN local d=GP.FACADE.glass[1] local D=H:JSONDecode(H:GetAsync(U.."data/places.json",true)).door
local root=CFrame.new(o.X+GP.planVector((d[1]+d[2])/2,0,0).X,0,o.Z+GP.planVector(0,0,GP.HALL_STRIP.y0).Z)*CFrame.Angles(0,math.rad(D.yaw),0)*CFrame.new(-D.x,-D.y,-D.z)
local old=SS:FindFirstChild("RealCity") if old then old:Destroy() task.wait() end
local kit=Instance.new("Folder") kit.Name="RealCity" kit.Parent=SS
local city=workspace.Fukuoka city:SetAttribute("Root",root) -- 先に pre.luau と lm3 で地面と名所を置いてある（回す前）
 do local P,CF={},{} for _,p in city:GetDescendants() do if p:IsA("BasePart") then P[#P+1]=p CF[#CF+1]=root*p.CFrame end end for i,p in P do p.CFrame=CF[i] end end task.wait() local far=Instance.new("Model") far.Name="Far" far.Parent=kit
local function fo(n) local f=Instance.new("Folder") f.Name=n f.Parent=city return f end local F={trees=fo("Trees"),cells=fo("Cells"),far=far}
local n,moved=0,0
for _,a in {{"far",72373300946307},{"trees",99865129573335},{"trees",105764300953835},{"trees",75762154813621},{"cells",128752399839961},{"cells",101227535656558},{"cells",73772144483030},{"cells",87434595901871},{"cells",103481942466148},{"cells",132860379991140},{"cells",92199322712882},{"cells",92697697751069}} do
 local c=Ins:LoadAsset(a[2]) local f=c:GetChildren()[1] local P,CF={},{}
 for _,p in f:GetDescendants() do if p:IsA("BasePart") then P[#P+1]=p CF[#CF+1]=root*p.CFrame end end
 for i,p in P do p.CFrame=CF[i] end moved+=#P task.wait()
 for i,x in f:GetChildren() do x.Parent=F[a[1]] n+=1 if i%60==0 then task.wait() end end c:Destroy() task.wait() end
city.ModelStreamingMode=Enum.ModelStreamingMode.Nonatomic
local rows=Instance.new("Folder") rows.Name="Rows" rows.Parent=kit
for _,f in H:JSONDecode(H:GetAsync(U.."rows/index.json",true)) do local v=Instance.new("StringValue") v.Name=f:gsub("%.txt$","") v.Value=H:GetAsync(U.."rows/"..f,true) v.Parent=rows end
for n,f in {Places="places.json",Traffic="traffic.json"} do local v=Instance.new("StringValue") v.Name=n v.Value=H:GetAsync(U.."data/"..f,true) v.Parent=kit end
local s=Instance.new("StringValue") s.Name="Safe" s.Value=H:GetAsync(U.."safe.txt",true) s.Parent=kit
return {root=tostring(root),top=n,parts=moved,t=os.clock()-t,cells=#F.cells:GetChildren(),far=#far:GetChildren()}
