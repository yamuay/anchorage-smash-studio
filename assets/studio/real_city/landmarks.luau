-- 名所をそろえて置く（編集画面）。今ある同じ名所は、基準の高さを保って入れかえる。戻り値の rows が、こわす一覧の行
local D=game:GetService("HttpService"):JSONDecode(game:GetService("HttpService"):GetAsync("http://localhost:8797/data/landmarks.json",true)) local V=Vector3.new
local lm=workspace.Fukuoka.Landmarks local rows,out={"#lm"},{} local BY={}
local rp=RaycastParams.new() rp.FilterType=Enum.RaycastFilterType.Include rp.FilterDescendantsInstances={workspace.Fukuoka.Ground}
for _,p in lm:GetChildren() do if p:GetAttribute("Col") or p.Name=="lm_cityhall_g" then p:Destroy() end end
for _,k in D.K do local yaw=CFrame.Angles(0,math.rad(k.a),0) local by,old=nil,lm:FindFirstChild(k.n)
 if old then for _,m in k.p do if m[1]==k.n then by=old.Position.Y-m[3][3]*13 end end end
 local hs={} for _,o in {{0,0},{.8,.8},{-.8,.8},{.8,-.8},{-.8,-.8}} do local s=k.c[1] or {0,0,0,100,0,100} local p=(CFrame.new(k.x,0,k.z)*yaw):PointToWorldSpace(V(s[1]+o[1]*s[4]/2,0,s[3]+o[2]*s[6]/2)) local h=workspace:Raycast(V(p.X,900,p.Z),V(0,-1200,0),rp) if h then hs[#hs+1]=h.Position.Y end end
 table.sort(hs) if k.n=="hero_kego_g" then by=BY.hero_kego end by=k.b or by or (#hs>0 and (hs[1]+hs[#hs])/2 or 0)
 BY[k.n]=by local base=CFrame.new(k.x,by,k.z)*yaw
 local c=game:GetService("InsertService"):LoadAsset(k.m)
 for _,m in k.p do local s=c:FindFirstChild(m[1],true) if s and not s:IsA("MeshPart") then s=s:FindFirstChildWhichIsA("MeshPart",true) end s=s or c:FindFirstChildWhichIsA("MeshPart",true)
  for _,n in {m[1],k.old} do local e=n~="" and lm:FindFirstChild(n) if e then e:Destroy() end end
  local p=s:Clone() p:ClearAllChildren() p.Name=m[1] p.Anchored=true p.Material=Enum.Material.SmoothPlastic p.Color=Color3.new(1,1,1) p.TextureID=""
  local t=D.S[m[2]] local a=Instance.new("SurfaceAppearance") a.ColorMap="rbxassetid://"..t[1] a.NormalMap="rbxassetid://"..t[2] a.RoughnessMap="rbxassetid://"..t[3] if t[4]~=0 then a.MetalnessMap="rbxassetid://"..t[4] end a.Parent=p
  p.Size*=13 p.CFrame=base*CFrame.new(m[3][1]*13,m[3][3]*13,-m[3][2]*13)*CFrame.Angles(0,math.pi,0)*s.CFrame.Rotation
  local ground=k.n=="hero_canal_g" p.CanCollide=ground p.CanQuery=ground if k.brk then p:SetAttribute("B",k.n) end p.Parent=lm end c:Destroy()
 for _,q in k.c do local cf=base*CFrame.new(q[1],q[2],q[3]) local b=Instance.new("Part") b.Name=k.n b.Anchored=true b.Transparency=1 b.CastShadow=false b.TopSurface=0 b.BottomSurface=0 b:SetAttribute("Col",true) if k.brk then b:SetAttribute("B",k.n) end
  if q[7]==1 then b.Shape=Enum.PartType.Cylinder b.Size=V(q[5],q[4],q[6]) b.CFrame=cf*CFrame.Angles(0,0,math.pi/2) else b.Size=V(q[4],q[5],q[6]) b.CFrame=cf end b.Parent=lm
  if k.brk then rows[#rows+1]=("%s|%.1f,%.1f,%.1f,%.1f,%.1f,%.1f,%.1f"):format(k.n,cf.X,cf.Z,q[4]/2,q[6]/2,k.a,cf.Y-q[5]/2,cf.Y+q[5]/2) end end
 out[k.n]=("base %.1f %.2f %.1f ground %s col %d"):format(k.x,by,k.z,#hs>0 and ("%.1f〜%.1f"):format(hs[1],hs[#hs]) or "-",#k.c) end
return {rows=table.concat(rows,"\n"),out=out}
