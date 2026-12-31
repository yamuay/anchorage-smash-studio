-- 地面の色分けと新しい木（自分の写しの編集画面だけ・何度流しても同じ）
assert(game.PlaceId==0) local H,Ins=game:GetService("HttpService"),game:GetService("InsertService") local U="http://localhost:8797/" local t0=os.clock()
local city=workspace.Fukuoka local root=city:GetAttribute("Root") local C=Color3.fromRGB local M=Enum.Material
local MAT={sand={M.Sand,C(214,196,152)},grass={M.Grass,C(92,122,62)},rail={M.Pebble,C(122,112,102)},plaza={M.Pavement,C(172,146,122)},soil={M.Ground,C(168,142,106)},lot={M.Asphalt,C(98,98,100)}}
local old=city:FindFirstChild("Look") if old then old:Destroy() end local F=Instance.new("Folder") F.Name="Look" F.Parent=city
local P={} for l in H:GetAsync(U.."look.txt",true):gmatch("[^\n]+") do local n,x,y,z=l:match("^(.-)|([^,]+),([^,]+),([^,]+)") P[n]=CFrame.new(tonumber(x),tonumber(y),tonumber(z)) end
local a=Ins:LoadAsset(122264470272218) local n,miss=0,0
for _,m in a:GetDescendants() do if m:IsA("MeshPart") then local c=P[m.Name] local k=MAT[m.Name:match("^%a+")] if not c then miss+=1 else local p=m:Clone() p:ClearAllChildren() p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false p.CastShadow=false p.TextureID="" p.Material=k[1] p.Color=k[2] p.CFrame=root*c*CFrame.Angles(0,math.pi,0) p.Parent=F n+=1 end end end a:Destroy()
for _,p in game.ServerStorage.RealCity.Far:GetChildren() do if p.Name:sub(1,2)=="fg" then p.TextureID="rbxassetid://119891115529137" end end
if _G.LOOK_GROUND_ONLY then return {ground=n,miss=miss} end
local b=Ins:LoadAsset(118518789988610) local T={} local CEN={Vector3.new(-.015,13.345,-.378),Vector3.new(.265,12.965,.574),Vector3.new(-.348,13.014,0),Vector3.new(-.558,12.993,.215)}
for _,m in b:GetDescendants() do if m:IsA("MeshPart") then local i=tonumber(m.Name:match("%d")) local p=m:Clone() p:ClearAllChildren() p.Name="Tree" p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false p.TextureID="rbxassetid://88585026435698" p.Material=M.Grass T[i]=p end end b:Destroy()
local L=H:JSONDecode(H:GetAsync(U.."trees.json",true)) local TF=city.Trees for i,c in TF:GetChildren() do c:Destroy() if i%4==0 then task.wait() end end
local G={} for i,t in L do local k=(t[1]//714).."_"..(t[3]//714) G[k]=G[k] or {} table.insert(G[k],t) end
local cnt=0 for k,g in G do local m=Instance.new("Model") m.Name="T"..k for i,t in g do local s=t[4] local p=T[t[5]]:Clone() p.Size=T[t[5]].Size*s p.CFrame=root*CFrame.new(t[1],t[2]-.3,t[3])*CFrame.Angles(0,i*2.4,0)*CFrame.new(CEN[t[5]]*s)*CFrame.Angles(0,math.pi,0) p.Parent=m cnt+=1 end m.Parent=TF task.wait() end
return {ground=n,miss=miss,trees=cnt,t=os.clock()-t0,size=tostring(T[1].Size)}
