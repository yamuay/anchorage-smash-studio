assert(game.PlaceId==0) local Ins=game:GetService("InsertService") local U="http://localhost:8797/"
local e=workspace:FindFirstChild("Fukuoka") if e then e:Destroy() end
local city=Instance.new("Model") city.Name="Fukuoka" city.Parent=workspace
for n,id in {Ground=130842701121349,Landmarks=133330499858929} do local c=Ins:LoadAsset(id) local f=c:GetChildren()[1] f.Name=n f.Parent=city c:Destroy() task.wait() end
local IDS=game:GetService("HttpService"):JSONDecode([[{"office":["78399281520521","138922059407007","91502735931724","135497953879868"],"curtain":["87854267021887","88651739957387","97046843031660","120916887413743"],"apart":["135027048938939","128199800566383","105368098323739"],"punched":["79944556311608","115866064714518","102712576985248"],"house":["114991444861764","103575720615130","98522319900643"],"shop":["93322830150822","72958516267649","134477483925792"],"roof":["130859902214585","92794025990054"]}]])
local ms=game:GetService("MaterialService") local function a(i) return i and "rbxassetid://"..i or "" end
for k,v in IDS do local o=ms:FindFirstChild("F_"..k) if o then o:Destroy() end local mv=Instance.new("MaterialVariant") mv.Name="F_"..k mv.BaseMaterial=Enum.Material.Concrete mv.StudsPerTile=12/.28 mv.ColorMap=a(v[1]) mv.NormalMap=a(v[2]) mv.RoughnessMap=a(v[3]) mv.MetalnessMap=a(v[4]) mv.Parent=ms end
BASEY={hero_marizon=0} task.wait(1)
local f=assert(loadstring("local BASEY={hero_marizon=0}\n"..game:GetService("HttpService"):GetAsync(U.."lm3.txt",true)))
local r=f() game:GetService("HttpService"):PostAsync(U.."lm.txt",r.rows) return {out=r.out,g=#city.Ground:GetChildren(),lm=#city.Landmarks:GetChildren()}
