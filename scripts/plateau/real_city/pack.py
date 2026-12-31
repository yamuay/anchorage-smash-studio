import json,os,shutil
os.makedirs('../place/d',exist_ok=True)
g=json.load(open('geo.json'));K=list(g);
# 1 本 180 KB くらいに分ける
for f in os.listdir('../place/d'):os.remove('../place/d/'+f)
n=0;cur={};sz=0
def fl():
    global n,cur,sz
    if cur:json.dump(cur,open(f'../place/d/g{n:03}.json','w'),separators=(',',':'));n+=1;cur={};sz=0
for k in K:
    s=len(json.dumps(g[k]));cur[k]=g[k];sz+=s
    if sz>150000:fl()
fl();shutil.copy('tenjin_g.json','../place/d/bld.json')
p=json.load(open('../place/default.project.json'));p['tree']['ServerStorage']={'$className':'ServerStorage','D':{'$path':'d'}};json.dump(p,open('../place/default.project.json','w'))
print(n)
shutil.copy('Build.luau','../place/Build.luau')
q=json.load(open('../place/default.project.json'));q['tree']['ServerStorage']['Build']={'$path':'Build.luau'}
q['tree']['Lighting']['$properties']={"GlobalShadows":True,"ClockTime":13.5,"GeographicLatitude":33.6,"Brightness":3,"ExposureCompensation":.2,"EnvironmentDiffuseScale":1,"EnvironmentSpecularScale":1,"Ambient":[.2,.2,.23],"OutdoorAmbient":[.43,.44,.46]}
shutil.copy("Far.luau","../place/Far.luau");q["tree"]["ServerStorage"]["Far"]={"$path":"Far.luau"}
json.dump(q,open('../place/default.project.json','w'))
