# Fetches the ambientCG building fronts (CC0) used in solid.webp:  cd <source folder>; python3 fetch_acg.py Facade001 Facade006 Facade018A Facade020A Facade021A Facade025A
import sys,zipfile,io,os,urllib.request
UA={"User-Agent":"CrossCountryCourierZ/1.0 (https://github.com/Wabbilly/Cross-County-Courier-Z; mobile game scenery textures)"}
for a in sys.argv[1:]:
    try:
        z=zipfile.ZipFile(io.BytesIO(urllib.request.urlopen(urllib.request.Request(f"https://ambientcg.com/get?file={a}_1K-JPG.zip",headers=UA),timeout=180).read()))
        os.makedirs(f"acg/{a}",exist_ok=True)
        for n in z.namelist():
            if any(k in n for k in ('Color','AmbientOcc','Displacement','Opacity')): open(f"acg/{a}/{os.path.basename(n)}",'wb').write(z.read(n))
        print(a,os.listdir(f"acg/{a}"))
    except Exception as e: print('FAIL',a,e)
