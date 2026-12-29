# Fetches what the trailers' picture sheet and props are made from, all of it CC0 (ambientCG and Poly Haven):  python3 fetch.py <source folder>
import sys,os,io,json,zipfile,urllib.request,concurrent.futures as cf
UA={"User-Agent":"CrossCountryCourierZ/1.0 (https://github.com/Wabbilly/Cross-County-Courier-Z; mobile game textures)"}
os.makedirs(sys.argv[1],exist_ok=True); os.chdir(sys.argv[1])
def get(u): return urllib.request.urlopen(urllib.request.Request(u,headers=UA),timeout=240).read()
def acg(a):
    if os.path.isdir(f"acg/{a}") and os.listdir(f"acg/{a}"): return
    z=zipfile.ZipFile(io.BytesIO(get(f"https://ambientcg.com/get?file={a}_1K-JPG.zip"))); os.makedirs(f"acg/{a}",exist_ok=True)
    for n in z.namelist():
        for k in ("Color","NormalGL","Roughness","AmbientOcclusion","Displacement","Metalness","Opacity"):
            if n.endswith(f"_{k}.jpg"): open(f"acg/{a}/{k}.jpg","wb").write(z.read(n))
def ph(a):
    j=json.loads(get(f"https://api.polyhaven.com/files/{a}")); os.makedirs(f"ph/{a}",exist_ok=True)
    for m,o in (("Diffuse","Color"),("nor_gl","NormalGL"),("Rough","Roughness"),("AO","AmbientOcclusion"),("Displacement","Displacement")):
        if m in j and "1k" in j[m]:
            x=j[m]["1k"].get("jpg") or j[m]["1k"].get("png"); p=f"ph/{a}/{o}.jpg"
            if not os.path.exists(p): open(p,"wb").write(get(x["url"]))
def model(a):
    j=json.loads(get(f"https://api.polyhaven.com/files/{a}")); r="1k" if "1k" in j["gltf"] else sorted(j["gltf"])[0]; g=j["gltf"][r]["gltf"]; d=f"models/{a}"; os.makedirs(d,exist_ok=True); open(f"{d}/{a}.gltf","wb").write(get(g["url"]))
    for k,v in g["include"].items():
        os.makedirs(os.path.dirname(f"{d}/{k}"),exist_ok=True)
        if not os.path.exists(f"{d}/{k}"): open(f"{d}/{k}","wb").write(get(v["url"]))
ACG="Wood034 Wood096 Wood098 PaintedMetal012 PaintedMetal013 CorrugatedSteel007A CorrugatedSteel007B CorrugatedSteel005 DiamondPlate008C Metal024 Metal025 Metal026 Rust004 Rust009 MetalPlates011 MetalWalkway014 TreeEnd001 TreeEnd002 TreeEnd003 TreeEnd004 TreeEnd005 Leather008".split()
PH="rusty_metal_04 weathered_planks hessian_230 metasequoia_bark".split()
MOD="covered_car old_tyre metal_jerrycan metal_jerrycan_green Barrel_02 barrel_03 wooden_crate_01 cardboard_box_01 old_military_crate small_lpg_tank".split()
def run(t):
    f,a=t
    try: f(a); return f"{a} ok"
    except Exception as e: return f"FAIL {a} {e}"
if __name__=="__main__":
    with cf.ThreadPoolExecutor(4) as ex:
        for s in ex.map(run,[(acg,a) for a in ACG]+[(ph,a) for a in PH]+[(model,a) for a in MOD]):
            if "FAIL" in s: print(s)
    print("done")
