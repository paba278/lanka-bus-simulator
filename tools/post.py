# Turns facade height maps into normal maps and bleeds colour under transparent edges.
import numpy as np,os
from PIL import Image,ImageFilter
G='D:/IOT/lanka-bus-godot/assets/gen/'
for k in range(5):
    h=np.asarray(Image.open(f'{G}facade{k}_h.png').convert('L').filter(ImageFilter.GaussianBlur(1.2))).astype(float)/255*9
    dx=np.roll(h,1,1)-np.roll(h,-1,1); dy=np.roll(h,-1,0)-np.roll(h,1,0); n=np.dstack([dx,dy,np.ones_like(h)]); n/=np.linalg.norm(n,axis=-1,keepdims=True)
    Image.fromarray(((n*.5+.5)*255).astype('uint8')).save(f'{G}facade{k}_n.png'); os.remove(f'{G}facade{k}_h.png')
for f,c in(('leaves',(70,92,36)),('frond',(80,100,42))):
    a=np.asarray(Image.open(G+f+'.png').convert('RGBA')).copy(); m=a[...,3]<40; a[m,:3]=c; Image.fromarray(a).save(G+f+'.png')
