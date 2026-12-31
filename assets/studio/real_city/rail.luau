-- 電車の高架（自分の写しの編集画面だけ・何度流しても同じ）
assert(game.PlaceId==0) local H,Ins=game:GetService("HttpService"),game:GetService("InsertService") local U="http://localhost:8797/"
local city=workspace.Fukuoka local root=city:GetAttribute("Root") local C=Color3.fromRGB local M=Enum.Material local S=1/.28
local MAT={conc={M.Concrete,C(186,184,178)},ball={M.Pebble,C(122,112,102)},steel={M.Metal,C(112,116,122)}}
local old=city:FindFirstChild("Rail") if old then old:Destroy() end local F=Instance.new("Folder") F.Name="Rail" F.Parent=city
local P={} for l in H:GetAsync(U.."rail.txt",true):gmatch("[^\n]+") do local n,x,y,z=l:match("^(.-)|([^,]+),([^,]+),([^,]+)") P[n]=CFrame.new(tonumber(x),tonumber(y),tonumber(z)) end
local a=Ins:LoadAsset(tonumber(H:GetAsync(U.."railid.txt",true))) local n,miss=0,0
for _,m in a:GetDescendants() do if m:IsA("MeshPart") then local c=P[m.Name] if not c then miss+=1 else local k=MAT[m.Name:match("^rail_(%a+)")] local p=m:Clone() p:ClearAllChildren() p.Anchored=true p.CanCollide=false p.CanQuery=false p.CanTouch=false p.CastShadow=m.Name:find("conc")~=nil p.TextureID="" p.Material=k[1] p.Color=k[2] p.CFrame=root*c*CFrame.Angles(0,math.pi,0) p.Parent=F n+=1 end end end a:Destroy()
-- 当たり: 橋げたの上に乗れる・柱にぶつかる（見えない箱）
local col=0 local function box(cf,size) local p=Instance.new("Part") p.Name="RailCol" p.Anchored=true p.CanTouch=false p.CastShadow=false p.Transparency=1 p.Size=size p.CFrame=root*cf p.Parent=F col+=1 end
for _,v in H:JSONDecode(H:GetAsync(U.."railcol.json",true)) do local cf=CFrame.new(v[1],v[2],v[3])*CFrame.Angles(0,math.rad(v[4]),0)
 box(cf,Vector3.new(14.8*S,1.6*S,v[5])) if v[6]~=0 then local top=v[2]-.8*S box(cf*CFrame.new(0,-(v[2]-(v[6]+top)/2),-v[5]/2),Vector3.new(3.4*S,top-v[6],1.6*S)) end end
return {n=n,miss=miss,col=col}
