"""Install cleaned art into the asset catalog.

Usage: python3 Tools/export_catalog.py <cutout_dir> <source_dir>
  cutout_dir: output of cutout_awards.py (masters + *-catalog.png renditions)
  source_dir: the supplied originals (AppIcon.jpg, horizon-atmosphere.jpg, award-*.jpg)
"""
import sys, os, glob, json, shutil
from PIL import Image

cut, src = sys.argv[1], sys.argv[2]
cat = 'OnePercent/Assets.xcassets'
info = {"author": "xcode", "version": 1}

os.makedirs('Art/Masters', exist_ok=True)
os.makedirs('Art/Source', exist_ok=True)
for f in glob.glob(os.path.join(src, '*.jpg')):
    shutil.copy(f, 'Art/Source/')

for f in sorted(glob.glob(f'{cut}/award-*.png')):
    base = os.path.basename(f)
    if 'catalog' in base:
        continue
    name = base[:-4]
    shutil.copy(f, f'Art/Masters/{base}')
    d = f'{cat}/{name}.imageset'
    shutil.rmtree(d, ignore_errors=True)
    os.makedirs(d)
    images = []
    for scale, suffix in (('1x', ''), ('2x', '@2x'), ('3x', '@3x')):
        fn = f'{name}{suffix}.png'
        shutil.copy(f'{cut}/{name}{suffix}-catalog.png', f'{d}/{fn}')
        images.append({"filename": fn, "idiom": "universal", "scale": scale})
    json.dump({"images": images, "info": info}, open(f'{d}/Contents.json', 'w'), indent=2)

# App icon: one opaque 1024 px sRGB PNG; iOS applies the mask.
d = f'{cat}/AppIcon.appiconset'
os.makedirs(d, exist_ok=True)
icon = Image.open(f'{src}/AppIcon.jpg').convert('RGB').resize((1024, 1024), Image.LANCZOS)
icon.save(f'{d}/AppIcon-1024.png', optimize=True)
icon.save('Art/Masters/AppIcon-1024.png', optimize=True)
json.dump({"images": [{"filename": "AppIcon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
           "info": info}, open(f'{d}/Contents.json', 'w'), indent=2)

# Sky plate, downsampled to the widest hero at 3x.
d = f'{cat}/horizon-atmosphere.imageset'
os.makedirs(d, exist_ok=True)
atmo = Image.open(f'{src}/horizon-atmosphere.jpg').convert('RGB')
w = 1320
atmo.resize((w, round(atmo.height * w / atmo.width)), Image.LANCZOS).save(f'{d}/horizon-atmosphere.jpg', quality=92)
json.dump({"images": [{"filename": "horizon-atmosphere.jpg", "idiom": "universal"}], "info": info},
          open(f'{d}/Contents.json', 'w'), indent=2)
print('installed')
