from PIL import Image
import numpy as np, os
SRC=os.path.expanduser('~/workspace/afzal-academy-branding/export/Logos 2.png')
NAVY=(28,27,46); GOLD=(202,168,75)
im=Image.open(SRC).convert('RGB').crop((24,24,1833,1833))  # drop thin frame border
a=np.array(im).astype(int)
# mask: dark (black A) or gold-ish
lum=a.mean(axis=2)
dark=lum<90
gold=(a[:,:,0]>140)&(a[:,:,1]>100)&(a[:,:,2]<140)
mask=dark|gold
ys,xs=np.where(mask)
crop_box=(xs.min(),ys.min(),xs.max()+1,ys.max()+1)
print('mark box',crop_box)
# build RGBA mark: dark->white, gold->exact gold, alpha from darkness/gold
sub_a=a[crop_box[1]:crop_box[3],crop_box[0]:crop_box[2]]
sub_dark=dark[crop_box[1]:crop_box[3],crop_box[0]:crop_box[2]]
sub_gold=gold[crop_box[1]:crop_box[3],crop_box[0]:crop_box[2]]
h,w=sub_dark.shape
rgba=np.zeros((h,w,4),dtype='uint8')
rgba[sub_dark]=[255,255,255,255]
rgba[sub_gold]=[GOLD[0],GOLD[1],GOLD[2],255]
mark=Image.fromarray(rgba,'RGBA')
mark.save(os.path.expanduser('~/workspace/afzal-academy-branding/A-mark-white-gold.png'))

def icon(size, frac, bg=NAVY):
    canvas=Image.new('RGBA',(size,size),bg+(255,) if bg else (0,0,0,0))
    target=int(size*frac)
    scale=target/max(mark.size)
    m=mark.resize((int(mark.size[0]*scale),int(mark.size[1]*scale)),Image.LANCZOS)
    canvas.alpha_composite(m,((size-m.size[0])//2,(size-m.size[1])//2))
    return canvas

root=os.path.expanduser('~/workspace/afzal-prep')
# Play 512 + assets: mark 53% height (darmiyan: asal 35% aur v1.3.6 72% ke beech)
icon(512,0.53).convert('RGB').save(f'{root}/assets/branding/icon-512.png')
icon(512,0.53).convert('RGB').save(os.path.expanduser('~/workspace/your_files/Afzal-Academy-Icon-512.png'))
# legacy mipmaps 53%
for name,size in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
    icon(size,0.53).convert('RGB').save(f'{root}/android/app/src/main/res/mipmap-{name}/ic_launcher.png')
# adaptive foreground: transparent, mark 44% of 108dp canvas (safe zone)
for name,size in [('mdpi',108),('hdpi',162),('xhdpi',216),('xxhdpi',324),('xxxhdpi',432)]:
    icon(size,0.44,bg=None).save(f'{root}/android/app/src/main/res/drawable-{name}/ic_launcher_foreground.png')
print('icons done')
