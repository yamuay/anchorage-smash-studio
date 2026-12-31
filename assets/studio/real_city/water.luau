-- 運河の水: 1 枚の四角（こわしたあとに運河の形からはみ出す）を、運河の形にそった 12 枚に入れかえる。Edit で 1 回だけ（2 回目は何もしない）
local L=workspace.Fukuoka.Landmarks local old={} for _,d in L:GetChildren() do if d.Name=="hero_canal_water" then old[#old+1]=d end end
if #old~=1 then return "すでに "..#old end
local w=old[1] local HS=1/.28 local base=w.CFrame*CFrame.new(-9.9075*13,.0824*13-.2,-7.3991*13):Inverse()
for i,b in {{-27.69,-8.29,50,8,60},{-27.17,47.09,50,8,120},{-47.46,80.13,36,8,100},{-51.52,-34.74,24,8,60},{-17.75,23.65,50,6,90},{-54.49,96.96,10,6,170},{-23.57,-9.15,24,4,60},{-25.12,51.53,16,4,130},{-43.47,62.55,24,4,140},{-42.83,-28.42,10,4,90},{-45.57,92.46,6,4,70},{-14.19,15.43,6,4,80}} do
 local p=w:Clone() p.Size=Vector3.new(b[3]*HS,.4,b[4]*HS) p.CFrame=base*CFrame.new(b[1]*HS,.0824*13-.2-(i-1)*.01,-b[2]*HS)*CFrame.Angles(0,math.rad(b[5]),0) p.Parent=L end
w:Destroy() return "12"
