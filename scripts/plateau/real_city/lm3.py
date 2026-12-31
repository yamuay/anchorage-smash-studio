# 名所15か所の置き方と当たりを、hero_modern_assets.json と _footprint.json から作る（place には触らない）。出力: work/lm3.luau
import json
A=json.load(open('C:/tmp/hero-modern/hero_modern_assets.json',encoding='utf8'));d=A['kits'];HS=1/.28
L4={'hero_cityhall':(1131,-483,-74.1),'hero_stepgreen':(1206,-333,15.8),'hero_sunpalace':(1180,1037,-50),'hero_asiaart':(1513,66,52)}
F=dict(hero_canal='canal',hero_canal_g='canal',hero_station='hakata_station',hero_one='tenjin_one',hero_museum='museum',hero_kokusai='kokusai',hero_dome='dome',hero_ezo='ezo',hero_seatower='seatower',hero_marizon='marizon',hero_shipgarden='shipgarden',hero_kego='kego',hero_kego_g='kego',hero_shipgarden_g='shipgarden')
OLD=dict(hero_dome='t13m_dome',hero_ezo='t13m_ezo',hero_seatower='seatower_b',hero_marizon='lm_marizon',hero_shipgarden='lm_shipgarden',hero_kego='lm_kego',hero_kego_g='lm_kego_g',hero_shipgarden_g='lm_shipgarden_g')
S={k:[v['color'],v['normal'],v['roughness'],v['metalness'] or 0] for k,v in A['sets'].items()};K=[]
R=lambda v:round(v,2)
B={}
for l in open('kit3/C/lm.txt').read().split('\n'):
    if l.startswith('hero_'):
        n,r=l.split('|');B[n]=min(B.get(n,1e9),float(r.split(',')[5]))
print(B)
for k,v in d.items():
    if k in L4:x,y,a=L4[k]
    else:
        j=json.load(open(f'share/{F[k]}_footprint.json',encoding='utf8'));(x,y),a=j['origin_m'],j.get('yaw_deg') or 0
    C=[]
    for q in v['colliders']:
        y0,y1=q['y']
        if q['k']=='box':
            assert not q.get('yaw');C.append([R(sum(q['x'])*6.5),R((y0+y1)*6.5),R(-sum(q['z'])*6.5),R((q['x'][1]-q['x'][0])*13),R((y1-y0)*13),R((q['z'][1]-q['z'][0])*13),0])
        else:C.append([R(q['at'][0]*13),R((y0+y1)*6.5),R(-q['at'][1]*13),R(q['d']*13),R((y1-y0)*13),R(q['d']*13),1])
    M=[[n,m['set'],[(p+q)/2 for p,q in zip(m['min_studs'],m['max_studs'])]] for n,m in v['meshes'].items()]
    K.append(dict(n=k,m=v['model'],x=R((x+400)*HS),z=R(-(y+400)*HS),a=a,p=M,c=C,old=OLD.get(k,''),b=B.get(k[:-2] if k.endswith('_g') else k),brk=k!='hero_kego' and not k.endswith('_g')))
j=json.dumps(dict(S=S,K=K),separators=(',',':'))
t=open('work/lm3_tpl.luau',encoding='utf8').read().replace('@@',j)
open('work/lm3.luau','w',encoding='utf8').write(t);print(len(t),len(K))
