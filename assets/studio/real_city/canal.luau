-- 運河のまち: 部品2つ＋地面＋水の板（studio で execute_luau に貼る）。番号は C:/tmp/hero-modern/hero_modern_assets.json
local HS,V=1/.28,Vector3.new
local lm=workspace.Fukuoka.Landmarks
local base=CFrame.new((2006.71+400)*HS,11.33,-(-547.62+400)*HS)
local S={m={"130673434901123","75605727399506","72660107039310","80772551031503"},b={"112191209067701","73504964276521","77230102805459"}}
for _,q in {{122920808027045,"hero_canal","m",V(-21.665,-46.962,0),V(21.609,45.932,17.445)},{122920808027045,"hero_canal_brick","b",V(-21.679,-46.962,0),V(21.609,45.932,17.445)},{98875936719114,"hero_canal_g","m",V(-21.642,-46.957,0),V(21.603,45.927,.124)}} do
 local e=lm:FindFirstChild(q[2]) if e then e:Destroy() end
 local c=game:GetService("InsertService"):LoadAsset(q[1]) local s=c:FindFirstChild(q[2],true)
 local p=s:Clone() p:ClearAllChildren() p.Name=q[2] p.Anchored=true p.Material=Enum.Material.SmoothPlastic p.Color=Color3.new(1,1,1) p.TextureID=""
 local t=S[q[3]] local sa=Instance.new("SurfaceAppearance") sa.ColorMap="rbxassetid://"..t[1] sa.NormalMap="rbxassetid://"..t[2] sa.RoughnessMap="rbxassetid://"..t[3] if t[4] then sa.MetalnessMap="rbxassetid://"..t[4] end sa.Parent=p
 local mid=(q[4]+q[5])/2 p.Size*=13 p.CFrame=base*CFrame.new(V(mid.X,mid.Z,-mid.Y)*13)*CFrame.Angles(0,math.pi,0)*s.CFrame.Rotation p.Parent=lm c:Destroy()
end
local e=lm:FindFirstChild("hero_canal_water") if e then e:Destroy() end
local w=Instance.new("Part") w.Name="hero_canal_water" w.Anchored=true w.CanCollide=false w.Material=Enum.Material.Glass w.Color=Color3.fromRGB(46,110,130) w.Reflectance=.1 w.Size=V(12.3268*13,.4,40.1528*13)
w.CFrame=base*CFrame.new(-9.9075*13,.0824*13-.2,-7.3991*13) w.Parent=lm
