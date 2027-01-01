# Synthesises every sound effect; voices come from the Piper Sinhala voice.
import numpy as np, wave
R=22050; O='D:/IOT/lanka-bus-godot/assets/sfx/'; rng=np.random.default_rng(3)
def save(n,x,peak=.8):
    x=np.asarray(x); x=x/abs(x).max()*peak
    with wave.open(O+n+'.wav','wb') as w: w.setnchannels(1);w.setsampwidth(2);w.setframerate(R);w.writeframes((x*32767).astype('<i2').tobytes())
def T(d): return np.arange(int(R*d))/R
def band(n,lo,hi):
    f=np.fft.rfft(rng.standard_normal(n)); q=np.fft.rfftfreq(n,1/R); f*=np.exp(-(np.log(np.maximum(q,1)/np.sqrt(lo*hi))/np.log(hi/lo)*1.6)**2); x=np.fft.irfft(f,n); return x/x.std()
# Diesel at 1200 rpm: 60 firings a second, slightly uneven cylinders. Loops exactly after 2 s.
t=T(2); ph=(t*60)%1; cyl=(t*60).astype(int)%6; amp=np.array([1,.86,.95,1.05,.82,.97])[cyl]
def eng(knock,low):
    x=amp*np.exp(-ph*7)*np.sin(2*np.pi*ph*2.2)*1.4
    for k,a in((1,.5),(.5,.35),(2,.3),(3,.18),(1.5,.15),(4,.1)): x+=a*np.sin(2*np.pi*60*k*t+k)
    x+=knock*band(len(t),700,2600)*np.exp(-ph*9)*amp*.35; x+=low*band(len(t),60,300)*.2
    return np.tanh(x*.9)
save('engine_idle',eng(1.0,.5)); save('engine_load',eng(.45,1.2)+.25*np.sin(2*np.pi*15*t))
save('turbo',band(len(t),2200,3400)*.3+np.sin(2*np.pi*2800*t)*.12,.4)
save('road',band(len(t)*2,80,500)); save('rain',band(len(t)*2,1500,7000)+.4*band(len(t)*2,300,900))
def horn(fs,d):
    t=T(d); x=sum(np.sign(np.sin(2*np.pi*f*t))*.4+sum(np.sin(2*np.pi*f*k*t)/k for k in range(1,9)) for f in fs); e=np.minimum(1,np.minimum(t/.02,(d-t)/.04)); return np.tanh(x*.5)*e
save('horn',np.tanh(sum(sum(np.sin(2*np.pi*f*k*T(1))/k for k in range(1,10)) for f in(311,392))*.6)); save('horn_car',horn((420,520),.45)); save('horn_tuk',horn((610,),.3))
save('melody',np.concatenate([horn((n,n*1.26),.13) for n in(392,523,659,523,659,784,659,523)]))
t=T(1.0); save('air',band(len(t),2500,8000)*np.exp(-t*4.5)*np.minimum(1,t/.01))
t=T(.9); save('door',band(len(t),1800,6000)*np.exp(-t*3)*.5+np.where(t>.6,band(len(t),90,500)*np.exp(-(t-.6)*25)*2,0))
def ping(f,d,k): t=T(d); return sum(a*np.sin(2*np.pi*f*m*t)*np.exp(-t*k*m**.5) for m,a in((1,1),(2.76,.5),(5.4,.25)))
b=ping(2350,.7,7); g=np.zeros(int(R*1.0)); g[:len(b)]+=b; i=int(.24*R); g[i:i+len(b)]+=b; save('bell2',g); save('bell1',b)
save('coin',ping(3900,.25,18),.4); save('tick',ping(1500,.05,90),.4)
t=T(1.0); save('crash',(band(len(t),60,500)*1.5+band(len(t),1500,6000)*.8*(rng.random(len(t))<.5))*np.exp(-t*5)+.3*np.sin(2*np.pi*70*t)*np.exp(-t*8))
t=T(3); f=950+400*np.sin(2*np.pi*t/3-np.pi/2); x=np.sin(2*np.pi*np.cumsum(f)/R); save('siren',np.tanh(x*2)+.2*np.sin(2*2*np.pi*np.cumsum(f)/R),.7)
def whistle(d): t=T(d); f=2900+130*np.sign(np.sin(2*np.pi*38*t)); return (np.sin(2*np.pi*np.cumsum(f)/R)+.25*band(len(t),2500,5000))*(.7+.3*np.sin(2*np.pi*38*t))*np.minimum(1,np.minimum(t/.02,(d-t)/.05))
save('whistle',np.concatenate([whistle(.25),np.zeros(1800),whistle(.75)])); save('whistle_go',np.concatenate([whistle(.15),np.zeros(1500)]*3))
# Street bed: distant traffic, murmur, horns, birds.
n=R*16; x=band(n,70,400)*(1+.3*np.sin(2*np.pi*np.arange(n)/n*3))+.25*band(n,300,1400)
for at in rng.uniform(.5,14.5,16): h=horn((rng.choice([420,520,610,350]),),rng.uniform(.12,.4))*rng.uniform(.1,.45); i=int(at*R); x[i:i+len(h)]+=h
for at in rng.uniform(.5,14.5,9):
    t=T(.28); c=np.tanh(3*np.sin(2*np.pi*np.cumsum(780-900*(t-.12)**2*8)/R)+2*rng.standard_normal(len(t))*.4)*np.hanning(len(t))*.5
    for j in range(3): i=int((at+j*.34)*R); s=x[i:i+len(c)]; s+=c[:len(s)]*.6
save('city',x,.7)
