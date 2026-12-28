# Trims what car_parts.gd drew and writes the files the pegboard loads:   python3 car_parts.py <folder with the .png> <folder of the car's parts>
import glob, os, sys
from PIL import Image
src, out = sys.argv[1:3]
os.makedirs(out, exist_ok=True)
for f in sorted(glob.glob(os.path.join(src, '*.png'))):
    im = Image.open(f).convert('RGBA'); im = im.crop(im.getchannel('A').point(lambda v: 255 if v > 8 else 0).getbbox())
    k = min(326 / im.width, 194 / im.height); im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)      # the same frame as assets/ui/parts
    im.save(os.path.join(out, os.path.basename(f)[:-4] + '.webp'), quality=88)
    print(os.path.basename(f)[:-4], im.size, end='  ')
print()
