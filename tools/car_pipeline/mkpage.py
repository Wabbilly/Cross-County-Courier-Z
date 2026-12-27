# Build a local copy of the Dev Tool garage page that loads three.js from disk and exposes its internals for export.
import re, sys
src = open(sys.argv[1]).read()      # garage.html saved from the Dev Tool artifact
src = src.replace('https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js', 'node_modules/three/build/three.min.js')
src = src.replace("fetch('data/extras.json')", "Promise.reject()")      # the page borrows the bolt-on extras from the game; they do not go into the car file
src = src.replace('const rockets=rocketMount(body,RKCAR);', 'const rockets={fit(){}};')      # nor does the rocket launcher: the game builds its own (scripts/rocket_rig.gd)
src = re.sub(r'<link[^>]*fonts\.g[^>]*>', '', src)
hook = "window.__int={parts,hoodVar,stripeSets,trunk,back,liv,roofItems,BR,GL,glassM,crackM,holeMesh,holes,flash,pistolFlashes,drvGun,gunPistol,armedGun,driver,gunner,captive,armed,pitch,yaw,carriage,gSeat,poseCrew:(typeof solveAll!=='undefined'?solveAll:(typeof poseCrew!=='undefined'?poseCrew:null)),WIN,M,wheel,buildWheels,STV,smk,plight,trc,body,scene,T,steerW,doorMesh,pWin,CLIPS:(typeof CLIPS!=='undefined'?CLIPS:null)};\nwindow.__rrz="
assert 'window.__rrz=' in src
src = src.replace('window.__rrz=', hook, 1)
src = src.replace('</body>', '<script src="node_modules/three/examples/js/exporters/GLTFExporter.js"></script></body>')
open('page.html', 'w').write(src)
print('ok')
