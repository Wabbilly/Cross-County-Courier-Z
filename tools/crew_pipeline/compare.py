import json,sys
# compare.py before.json after.json : the deepest overlap per crew piece and obstacle over all clips, two clipcheck reports side by side
old=json.load(open(sys.argv[1])); new=json.load(open(sys.argv[2]))
O={c['id']:c for c in old['clips']}
agg={}
for c in new['clips']:
    oh={(h['who'],h['piece'],h['into']):h for h in O[c['id']]['hits']}
    for h in c['hits']:
        k=(h['who'],h['piece'],h['into']); a=agg.setdefault(k,dict(new=0,old=0,clip='',t=0,n=0,clips=0))
        o=oh.get(k,{'mm':0})['mm']
        if h['mm']>=3: a['clips']+=1
        if h['mm']>a['new']: a.update(new=h['mm'],clip=c['id'],t=h['t'],n=h['n'],oldsame=o)
    for k,h in oh.items():
        a=agg.setdefault(k,dict(new=0,old=0,clip='',t=0,n=0,clips=0)); a['old']=max(a['old'],h['mm'])
print('%-8s %-16s %-18s %6s %6s  %s'%('who','piece','into','new mm','old mm','worst clip (time, verts over 3 mm, clips affected)'))
for k,a in sorted(agg.items(),key=lambda kv:(kv[0][0],-kv[1]['new'])):
    if max(a['new'],a['old'])<3: continue
    print('%-8s %-16s %-18s %6.0f %6.0f  %s @%.1fs n=%d clips=%d'%(k[0],k[1],k[2],a['new'],a['old'],a['clip'],a['t'],a['n'],a['clips']))
# planes
ext={}
for c in new['clips']:
    for k,v in c['extent'].items():
        e=ext.setdefault(k,dict(top=-9,low=9,zmin=9,zmax=-9,tc='',lc=''))
        if v['top']>e['top']: e['top']=v['top']; e['tc']=c['id']
        if v['low']<e['low']: e['low']=v['low']; e['lc']=c['id']
        e['zmin']=min(e['zmin'],v['zmin']); e['zmax']=max(e['zmax'],v['zmax'])
print('\nextents over all clips (roof 1.342, floor 0.676, door inner faces z=+-0.716):')
for k in sorted(ext):
    e=ext[k]
    if 'head' in k or 'torso' in k or 'legs' in k: print('  %-18s top %.3f (%s)  low %.3f (%s)  z %.3f..%.3f'%(k,e['top'],e['tc'],e['low'],e['lc'],e['zmin'],e['zmax']))
