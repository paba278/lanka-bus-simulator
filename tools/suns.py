# Finds the sun in each sky so the game's light matches it.
import numpy as np
def read(p):
    b=open(p,'rb').read(); i=b.index(b'\n\n')+2; j=b.index(b'\n',i); a=b[i:j].split(); h,w=int(a[1]),int(a[3]); d=np.frombuffer(b,np.uint8,offset=j+1); o=np.zeros((h,w,4),np.uint8); k=0
    for y in range(h):
        k+=4
        for c in range(4):
            x=0
            while x<w:
                n=int(d[k]);k+=1
                if n>128: o[y,x:x+n-128,c]=d[k];k+=1;x+=n-128
                else: o[y,x:x+n,c]=d[k:k+n];k+=n;x+=n
    return o[...,:3]*np.exp2(o[...,3:].astype(float)-136)
for n in('day','sunset','rain','night'):
    a=read(f'D:/IOT/lanka-bus-godot/assets/sky/{n}.hdr'); l=a.mean(-1); h,w=l.shape; y,x=np.unravel_index(l[:h//2].argmax(),l[:h//2].shape)
    print(n,'u',round(x/w,3),'elev',round(90-y/h*180,1),'max',round(l.max()),'mean',round(l[:h//2].mean(),3),'horizon',a[h//2-12:h//2-2].mean((0,1)).round(2))
