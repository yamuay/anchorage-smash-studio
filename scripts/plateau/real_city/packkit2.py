# 箱の建物・木・メッシュの置き場所だけのデータ（地面と複雑な建物は near の GLB）
import json,os,shutil,glob
os.chdir('C:/tmp/plateau-real');shutil.rmtree('kit2',ignore_errors=True);os.makedirs('kit2/d')
for d in glob.glob('place3/d/*'):
    k=os.path.basename(d);os.makedirs(f'kit2/d/{k}')
    for f in glob.glob(d+'/box*.txt')+glob.glob(d+'/tree*.txt'):shutil.copy(f,f'kit2/d/{k}')
m=json.load(open('work/near_manifest.json'));L=[f"{k}|{','.join(map(str,v))}" for k,v in m.items()];os.makedirs('kit2/m')
for i in range(0,len(L),2500):open(f'kit2/m/m{i//2500}.txt','w').write('\n'.join(L[i:i+2500]))
shutil.copy('place3/Landmarks.luau','kit2');shutil.copy('place3/Build2.luau','kit2')
json.dump({"name":"FukuokaKit2","tree":{"$className":"Folder","D":{"$path":"d"},"M":{"$path":"m"},"Build2":{"$path":"Build2.luau"},"Landmarks":{"$path":"Landmarks.luau"}}},open('kit2/default.project.json','w'))
s=open('kit2/Build2.luau',encoding='utf8').read()
x='for i=1,3 do B[i]=blob(i,2.3*HS,8) end';assert x in s
# EditableMesh の木は保存されないので、葉は丸い Part（仮）
s=s.replace(x,'for i=1,3 do local g=Instance.new("Part") g.Shape=Enum.PartType.Ball g.Size=Vector3.one*4.4*HS g.Anchored=true g.CanCollide=false g.Material=M.Grass g.TopSurface=0 g.BottomSurface=0 B[i]=g end')
s=s.replace('return st\nend','return st,{COL=COL,MAT=MAT,TINT=TINT,ROOF=ROOF,IDS=IDS}\nend')
open('kit2/Build2.luau','w',encoding='utf8',newline='\n').write(s)
