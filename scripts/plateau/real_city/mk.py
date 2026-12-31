import json,os,shutil
import xml.etree.ElementTree as ET
def walk(item,path,out):
    name=src=None
    for p in item.find('Properties'):
        if p.get('name')=='Name':name=p.text
        if p.get('name')=='Source':src=p.text or ''
    full=path+[name]
    if src is not None:out.append(('.'.join(full),item.get('class'),src))
    for c in item.findall('Item'):walk(c,full,out)
out=[]
for it in ET.parse('pr.rbxlx').getroot().findall('Item'):walk(it,[],out)
import glob
for d in ('pr','rows'):
    os.makedirs('serve/'+d,exist_ok=True)
    for f in glob.glob('serve/'+d+'/*'):os.remove(f)
idx=[]
def h(b):
    x=0
    for c in b:x=(x*31+c)&0xFFFFFFFF
    return x
for i,(p,c,s) in enumerate(out):
    s=s.replace('\r\n','\n')
    if p.endswith('Shared.Config'):
        a='	REALMAP = {\n		ENABLED = false,';assert s.count(a)==1;s=s.replace(a,a.replace('false','true'))
    b=s.encode('utf-8');open(f'serve/pr/{i}.txt','wb').write(b);idx.append([p,c,len(b),h(b),i])
json.dump(idx,open('serve/pr/index.json','w'))
rows=sorted(os.listdir('../kit3/C'))
for f in rows:shutil.copy('../kit3/C/'+f,'serve/rows/'+f)
shutil.copy('../kit3/safe.txt','serve/safe.txt');json.dump(rows,open('serve/rows/index.json','w'));print(len(idx),len(rows),max(os.path.getsize('serve/rows/'+f) for f in rows))
