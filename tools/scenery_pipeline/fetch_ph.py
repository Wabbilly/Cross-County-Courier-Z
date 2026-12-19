import json,sys,os,urllib.request,concurrent.futures as cf
UA={"User-Agent":"CrossCountryCourierZ/1.0 (https://github.com/Wabbilly/Cross-County-Courier-Z; mobile game scenery textures)"}
def j(u): return json.load(urllib.request.urlopen(urllib.request.Request(u,headers=UA),timeout=60))
def dl(u,p):
    if os.path.exists(p): return
    os.makedirs(os.path.dirname(p),exist_ok=True)
    open(p,'wb').write(urllib.request.urlopen(urllib.request.Request(u,headers=UA),timeout=180).read())
def model(slug,res='1k'):
    f=j(f"https://api.polyhaven.com/files/{slug}"); g=f['gltf'][res]['gltf']; d=f"ph/{slug}"
    dl(g['url'],f"{d}/{slug}.gltf")
    for k,v in g['include'].items(): dl(v['url'],f"{d}/{k}")
    return slug,sum(os.path.getsize(os.path.join(r,x)) for r,_,fs in os.walk(d) for x in fs)
def tex(slug,res='1k'):
    f=j(f"https://api.polyhaven.com/files/{slug}")
    for m in ('Diffuse','diff','AO','Displacement'):
        if m in f and res in f[m]:
            x=f[m][res].get('jpg') or f[m][res].get('png'); dl(x['url'],f"ph/{slug}/{m}.{x['url'].split('.')[-1]}")
    return slug,1
if __name__=='__main__':
    fn={'model':model,'tex':tex}[sys.argv[1]]
    with cf.ThreadPoolExecutor(3) as ex:
        for s in [ex.submit(fn,a) for a in sys.argv[2:]]:
            try: print(*s.result())
            except Exception as e: print('FAIL',e)
