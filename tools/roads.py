"""Turns the real roads into the game's: around every halt the real bends and climbs at true size, the long way between left out.
Writes src/roads.gd: turn and climb every STEP metres for each route, and the lines for the map of the island."""
import json,math,os,sys,time,urllib.request
import numpy as np
STEP=10.0; S0=-300.0
KEYS=['138','100','120','187','1','2','EX']
AT={'EX':[-10,3420,4020,4640,5620,6180,6720,7260,7820]}
END={'EX':8220.0}
OLD={'138':[-10,640,1220,1820,2440,3060,3640,4200,4800],'100':[-10,560,1180,1760,2380,3020,3660,4260,4800],'120':[-10,620,1220,1840,2460,3140,3700,4240,4800],'187':[-10,580,1200,1820,2440,3060,3640,4220,4800],'1':[-10,600,1180,1760,2380,3000,3620,4220,4800],'2':[-10,620,1240,1840,2440,3060,3660,4260,4800]}
# Extra places taken at true size between halts: game metre -> (lon, lat).
VIA={'EX':{1150:(80.02,6.72),2000:(80.23,6.10),2700:(80.90,6.20),5130:(81.0544,6.8411)}}
LAT=math.cos(math.radians(6.9))
def load(k):
    j=json.load(open('r_%s.json'%k,encoding='utf8'))['routes'][0]
    g=np.array(j['geometry']['coordinates'],float); keep=np.r_[True,np.abs(np.diff(g,axis=0)).sum(1)>1e-9]; g=g[keep]
    xy=np.c_[g[:,0]*111320*LAT,g[:,1]*110574]
    c=np.r_[0,np.cumsum(np.hypot(*np.diff(xy,axis=0).T))]
    return g,xy,c,[l['distance'] for l in j['legs']]
def anchors(k):
    """(game metre, metre along the real road)"""
    g,xy,c,legs=load(k); at=AT.get(k,OLD.get(k)); r=np.r_[0,np.cumsum(legs)]*c[-1]/sum(legs)
    a=list(zip(at,r))
    for s,(lo,la) in VIA.get(k,{}).items():
        q=np.array([lo*111320*LAT,la*110574]); i=int(np.argmin(((xy-q)**2).sum(1))); print(k,'via',s,'is %.0f m off the road, km %.1f'%(math.hypot(*(xy[i]-q)),c[i]/1000)); a.append((s,c[i]))
    return sorted(a)
def real_at(k):
    g,xy,c,legs=load(k); a=anchors(k); end=END.get(k,5200.0); ss=np.arange(S0,end+1,STEP); r=np.zeros(len(ss)); piece=np.zeros(len(ss),int)
    for n,s in enumerate(ss):
        i=min(range(len(a)),key=lambda q:abs(a[q][0]-s)); r[n]=np.clip(a[i][1]+s-a[i][0],0,c[-1]); piece[n]=i
    return ss,r,piece,g,xy,c
def heights(k):
    """Ground heights from open SRTM data, about every 60 m of road that is used."""
    f='h_%s.json'%k
    if os.path.exists(f): return
    ss,r,piece,g,xy,c=real_at(k); pts=[]
    for i in range(0,len(ss),6): pts.append((float(np.interp(r[i],c,g[:,1])),float(np.interp(r[i],c,g[:,0]))))
    out=[]
    for i in range(0,len(pts),100):
        body=json.dumps({'locations':'|'.join('%.5f,%.5f'%p for p in pts[i:i+100]),'interpolation':'cubic'}).encode()
        q=urllib.request.Request('https://api.opentopodata.org/v1/srtm30m',data=body,headers={'Content-Type':'application/json','User-Agent':'route-tool/1.0'})
        out+=[x['elevation'] or 0 for x in json.load(urllib.request.urlopen(q,timeout=30))['results']]; time.sleep(1.1)
    json.dump(out,open(f,'w'))
def smooth(v,w):
    n=max(1,int(w/STEP)); k=np.hanning(n*2+1)[1:-1] if n>1 else np.ones(1); k/=k.sum(); p=len(k)//2
    return np.convolve(np.r_[[v[0]]*p,v,[v[-1]]*p],k,'valid')
def make(k):
    ss,r,piece,g,xy,c=real_at(k)
    P=lambda d:np.array([np.interp(d,c,xy[:,0]),np.interp(d,c,xy[:,1])])
    # Direction of the real road every STEP metres, measured over 24 m.
    a,b=P(r-12),P(r+12); h=np.unwrap(np.arctan2(b[0]-a[0],b[1]-a[1])); t=np.r_[np.diff(h),0]
    t[np.r_[np.diff(piece)!=0,False]]=0; t=(t+math.pi)%(2*math.pi)-math.pi
    # Crossroads in the real line turn on the spot; a bus road here bends no tighter than this.
    tight=np.full(len(ss),1/130.0)
    if k=='EX': tight[(ss>4900)&(ss<7300)]=1/75.0; tight[(ss>450)&(ss<3150)]=1/500.0
    if k=='1': tight[(ss>3700)&(ss<4600)]=1/95.0
    t=smooth(t,50); t=np.clip(t,-tight*STEP,tight*STEP)
    t[(ss<150)]*=.15
    # Keeps the road from winding back on itself: a slow pull towards straight on.
    H=np.zeros(len(ss)); x=0.
    for i in range(len(ss)):
        H[i]=x; x+=t[i]; lim=1.25; x-=x*STEP/(420 if abs(x)<lim else 90)
    H=smooth(H,60)
    e=np.array(json.load(open('h_%s.json'%k)),float); e=np.interp(ss,ss[::6][:len(e)],e)
    dz=np.r_[np.diff(e),0]; dz[np.r_[np.diff(piece)!=0,False]]=0; dz=np.clip(smooth(dz,260),-.085*STEP,.085*STEP); dz[ss<120]*=0.2
    Z=smooth(np.cumsum(np.r_[0,dz[:-1]]),60); Z-=np.interp(-10,ss,Z)
    X=np.cumsum(np.sin(H)*STEP); Y=np.cumsum(np.cos(H)*STEP)
    D=np.hypot(X[:,None]-X[None],Y[:,None]-Y[None]); far=np.abs(ss[:,None]-ss[None])>450; near=D[far].min()
    real=np.array([np.interp(r,c,g[:,0]),np.interp(r,c,g[:,1])]).T
    print(k,'end',ss[-1],'turn max R %.0f'%(STEP/np.abs(np.diff(H)).max()),'heading %.2f..%.2f'%(H.min(),H.max()),'height %.0f..%.0f slope %.3f'%(Z.min(),Z.max(),np.abs(np.diff(Z)).max()/STEP),'comes within %.0f m of itself'%near,'real km %.0f'%(c[-1]/1000))
    return ss,H,Z,r,g,c
def simple(p,eps):
    """Douglas-Peucker."""
    p=np.asarray(p,float); keep=np.zeros(len(p),bool); keep[[0,-1]]=True; st=[(0,len(p)-1)]
    while st:
        a,b=st.pop()
        if b-a<2: continue
        v=p[b]-p[a]; w=p[a+1:b]-p[a]; L=math.hypot(*v); d=np.abs(v[0]*w[:,1]-v[1]*w[:,0])/L if L>1e-9 else np.hypot(*w.T); i=int(np.argmax(d))
        if d[i]>eps: keep[a+1+i]=True; st+=[(a,a+1+i),(a+1+i,b)]
    return p[keep]
if __name__=='__main__':
    for k in KEYS: heights(k)
    o=['class_name Roads','## The real roads, written by tools/roads.py: bends from OpenStreetMap (© OpenStreetMap contributors, ODbL), heights from SRTM, the coast from Natural Earth.','## Around every halt they are at true size; the long way between is left out.','','const STEP := %.1f'%STEP]
    al=[]
    for k in KEYS:
        ss,H,Z,r,g,c=make(k); line=simple(np.c_[g[:,0],g[:,1]],.0012)
        lc=[]; full=np.c_[g[:,0],g[:,1]]
        for q in line: lc.append(c[int(np.argmin(((full-q)**2).sum(1)))]/1000)
        al.append('\t{"head": [%s],\n\t"high": [%s],\n\t"km": [%s],\n\t"line": [%s],\n\t"line_km": [%s]}'%(','.join('%.4g'%v for v in np.round(H,4)),','.join('%.4g'%v for v in np.round(Z,2)),','.join('%.1f'%(v/1000) for v in r[::5]),','.join('%.4f,%.4f'%tuple(q) for q in line),','.join('%.1f'%v for v in np.maximum.accumulate(lc))))
    o.append('const ALL := [\n'+',\n'.join(al)+']')
    isl=[simple(q,.004) for q in json.load(open('lk.json'))]
    o.append('## The coast of the island, as longitude and latitude.\nconst COAST := ['+', '.join('['+','.join('%.3f,%.3f'%tuple(q) for q in p)+']' for p in isl)+']')
    open(sys.argv[1],'w',encoding='utf8',newline='\n').write('\n'.join(o)+'\n'); print(os.path.getsize(sys.argv[1]),'bytes')
