# Resizes the Rocketbox character textures and gives the police Sri Lankan style uniforms.
import glob,os,shutil,sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
SRC,OUT='D:/Godot/rb','D:/IOT/lanka-bus-godot/assets'
KHAKI=np.array([.66,.55,.37])
def hsv(a):
    mx,mn=a.max(-1),a.min(-1); d=mx-mn+1e-6; r,g,b=a[...,0],a[...,1],a[...,2]
    h=np.where(mx==r,((g-b)/d)%6,np.where(mx==g,(b-r)/d+2,(r-g)/d+4))*60
    return h,d/(mx+1e-6),mx
def one(f):
    who,name=os.path.basename(f)[:-4].split('__')
    if name.startswith('m172') or 'pistol' in name: return
    im=Image.open(f); size=1024
    if name.endswith('normal'):
        a=np.asarray(im.convert('RGB').resize((512,512),Image.LANCZOS)).copy(); a[...,1]=a[...,1]
        Image.fromarray(a).save(f'{OUT}/people/{name}.jpg',quality=92); return
    if name.endswith('opacity_color'):
        a=np.asarray(im.convert('RGBA').resize((512,512),Image.LANCZOS)).astype(float)
        if not name.startswith('f202'): a[...,:3]*=.45
        Image.fromarray(a.astype('uint8')).save(f'{OUT}/people/{name}.png'); return
    a=np.asarray(im.convert('RGB').resize((size,size),Image.LANCZOS)).astype(float)/255
    h,s,v=hsv(a); lum=a.mean(-1,keepdims=True)
    yy,xx=np.mgrid[0:size,0:size]/size
    if name=='m220_body_color':       # blue uniform to khaki, badges painted out
        cloth=np.array([.36,.5,.68])
        for x0,x1,y0,y1 in((.1,.19,.49,.55),(.8,.9,.49,.56),(.38,.62,.35,.4)):
            m=(xx>x0)&(xx<x1)&(yy>y0)&(yy<y1); a[m]=cloth*.95
        h,s,v=hsv(a); lum=a.mean(-1,keepdims=True)
    if name.startswith('m220'):
        m=((h>185)&(h<235)&(s>.2))[...,None]; a=np.where(m,KHAKI*lum/.5,a)
    if name=='m169_body_color':       # traffic police: khaki with white sleeves and cap
        torso=(xx>.32)&(xx<.68)&(yy<.86); legs=((xx<.33)|(xx>.67))&(yy<.36)
        a=np.where(torso[...,None],KHAKI*lum/.82,a); a=np.where(legs[...,None],KHAKI*(.45+lum*2.6),a)
    skin=(h<33)&(s>.22)&(s<.7)&(v>.3)
    if name.endswith('body_color'): skin&=~((h>24)&(s<.35))
    if who in('Police_Male_01','Male_Adult_15'): k=np.array([1.,.97,.95])
    else: k=np.array([.83,.75,.69])
    soft=skin.astype(float)
    if name.endswith('head_color'):
        eye=(yy>.88)&(xx<.36); soft=np.where(eye,0,soft)
        dark=(~skin)&(v<.75)&(h<50)&~eye&(name[:4]not in('m220','m169','m156','f202','m204'))
        a=np.where(dark[...,None],a*.5,a)       # darker hair
    from PIL import ImageFilter
    soft=np.asarray(Image.fromarray((soft*255).astype('uint8')).filter(ImageFilter.GaussianBlur(1.5))).astype(float)[...,None]/255
    a=a*(1-soft)+a*k*soft
    Image.fromarray((a.clip(0,1)*255).astype('uint8')).save(f'{OUT}/people/{name}.jpg',quality=92)
if __name__=='__main__':
    fs=glob.glob(SRC+'/src/*.tga')
    with ProcessPoolExecutor(5) as ex: list(ex.map(one,fs))
    for f in glob.glob(SRC+'/src/*.fbx'):
        n=os.path.basename(f).split('__')[1]
        if n!='Police_Male_03.fbx': shutil.copy(f,f'{OUT}/people/{n}')
    for f in glob.glob(SRC+'/anim/*.fbx'): shutil.copy(f,f'{OUT}/anim/')
    print(len(os.listdir(OUT+'/people')))
