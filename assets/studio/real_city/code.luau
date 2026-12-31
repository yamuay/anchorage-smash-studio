-- 写しのスクリプトを pr にそろえる（自分の写しの編集画面だけ）
assert(game.PlaceId==0) local H,SE=game:GetService("HttpService"),game:GetService("ScriptEditorService") local U="http://localhost:8797/"
local idx=H:JSONDecode(H:GetAsync(U.."pr/index.json",true)) local new,ch,same={},{},0
for n,x in idx do local segs=x[1]:split(".") local at=game local name=segs[#segs]
 -- 名前に . が入る json はそのまま
 for i=1,#segs-1 do at=at:FindFirstChild(segs[i]) or error(x[1]) end
 local s=at:FindFirstChild(name) if not s then s=Instance.new(x[2]) s.Name=name s.Parent=at new[#new+1]=x[1] end
 local src=H:GetAsync(U.."pr/"..x[5]..".txt",true) assert(#src==x[3])
 local cur="" pcall(function() cur=s.Source end)
 if cur:gsub("\r\n","\n")~=src then SE:UpdateSourceAsync(s,function() return src end) if new[#new]~=x[1] then ch[#ch+1]=x[1] end else same+=1 end
 if n%20==0 then task.wait() end end
return {new=new,ch=ch,same=same}
