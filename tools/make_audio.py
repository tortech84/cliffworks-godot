"""Müzik ve ses efektleri. Hepsi burada hesaplanır, dışarıdan kayıt kullanılmaz.
python tools/make_audio.py   (numpy ve ffmpeg gerekir)"""
import numpy as np, subprocess, os
R=32000; rng=np.random.default_rng(4); ROOT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..')
f=lambda m:440*2**((m-69)/12)
def pluck(m,d,b=.5):
    """tel sesi: Karplus-Strong"""
    n=int(d*R);p=R/f(m);N=int(p);x=rng.uniform(-1,1,N);k=max(1,int((1-b)*6));x=np.convolve(np.r_[x,x],np.ones(k)/k,'same')[:N];x-=x.mean()
    out=np.empty(n+N);out[:N]=x;i=N;damp=.996 if m<60 else .992
    while i<len(out):
        j=min(N-1,len(out)-i);s=out[i-N:i-N+j];q=np.r_[out[i-N-1] if i>N else s[0],s[:-1]];out[i:i+j]=damp*.5*(s+q);i+=j
    # tam sayı gecikmesinin perde kayması düzeltilir
    y=np.interp(np.arange(n)*((N+.5)/p),np.arange(len(out)),out,right=0);return y*np.minimum(1,(n-np.arange(n))/(.03*R))
def tone(m,d,h=(1,.5,.25),a=.02,r=.1,vib=0):
    t=np.arange(int(d*R))/R;ph=2*np.pi*f(m)*t+vib*np.sin(2*np.pi*5.2*t)*np.minimum(1,t*2)
    y=sum(c*np.sin(ph*(i+1)) for i,c in enumerate(h));return y*np.minimum(1,t/a)*np.minimum(1,(d-t)/r).clip(0)
def bell(m,d=1.6):
    t=np.arange(int(d*R))/R;w=2*np.pi*f(m)*t;return np.exp(-t*4)*np.sin(w)+.4*np.exp(-t*7)*np.sin(2.76*w)+.2*np.exp(-t*12)*np.sin(5.4*w)
def noise(d,lo,hi):
    n=int(d*R);X=np.fft.rfft(rng.normal(size=n));q=np.fft.rfftfreq(n,1/R);X*=((q>lo)&(q<hi));y=np.fft.irfft(X,n);return y/np.abs(y).max()
def env(n,a,k):t=np.arange(n)/R;return np.minimum(1,t/a)*np.exp(-t*k)
class Mix:
    """döngü: sona taşan kuyruk başa eklenir"""
    def __init__(s,d):s.n=int(d*R);s.b=np.zeros((s.n,2))
    def add(s,t,y,g=1,pan=0):
        i=(int(t*R)+np.arange(len(y)))%s.n
        np.add.at(s.b,(i,0),y*g*min(1,1-pan));np.add.at(s.b,(i,1),y*g*min(1,1+pan))
    def verb(s,w=.22):
        L=int(1.4*R);h=rng.normal(size=(L,2))*np.exp(-np.arange(L)/R*4.2)[:,None];h/=np.sqrt((h**2).sum(0))
        for c in(0,1):s.b[:,c]+=w*np.fft.irfft(np.fft.rfft(s.b[:,c])*np.fft.rfft(np.r_[h[:,c],np.zeros(s.n-L)]),s.n)
def save(y,p,ogg=False,peak=.7):
    y=y/np.abs(y).max()*peak;raw=(y*32767).astype('<i2').tobytes();ch=1 if y.ndim==1 else 2
    args=['-c:a','libvorbis','-q:a','3'] if ogg else ['-ar','32000']
    subprocess.run(['ffmpeg','-y','-loglevel','error','-f','s16le','-ar',str(R),'-ac',str(ch),'-i','-',*args,os.path.join(ROOT,p)],input=raw,check=True)
CH={'D':(50,[62,66,69]),'G':(43,[62,67,71]),'A':(45,[61,64,69]),'Bm':(47,[62,66,71]),'Em':(40,[59,64,67]),'F#m':(42,[61,66,69]),'A7':(45,[61,67,69])}
def song(path,bpm,chords,melody,lead,strum,perc,third=None):
    q=60/bpm;M=Mix(len(chords)*3*q)
    for b,c in enumerate(chords):   # 3/4, her ölçü bir akor
        t=b*3*q;root,tri=CH[c];M.add(t,pluck(root,2.6*q+.4,.35),.75,-.1)
        for k in(1,2):
            for j,n in enumerate(tri):M.add(t+k*q+j*.012*(1 if k==1 else -1)+.03,pluck(n,q*1.1,.55),strum,.35)
        for n in tri:M.add(t,tone(n-12,3*q+.25,(1,.3,.12),.35,.35),.03,-.3)
        if perc:
            M.add(t,env(int(.2*R),.002,22)*np.sin(2*np.pi*78*np.arange(int(.2*R))/R),.3)
            for k in(1,2,2.5):M.add(t+k*q,noise(.07,3500,9000)*env(int(.07*R),.002,55),.05 if k!=2.5 else .03,.5)
    t=0
    for n,d in melody:
        if n:
            hum=rng.uniform(-.008,.008)
            if lead=='pluck':M.add(t*q+hum+.01,pluck(n,d*q+.7,.8),.62,.12);M.add(t*q+hum+.012,pluck(n+12,d*q+.4,.9),.14,-.4)
            else:M.add(t*q+hum+.01,tone(n,d*q+.06,(1,.12,.16,.04),.05,.09,.12),.17,.1)
            if third and d>=1:M.add(t*q+.02,bell(n+12),.035,-.5)
        t+=d
    assert abs(t-len(chords)*3)<1e-6,(path,t,len(chords)*3)
    M.verb();save(np.tanh(M.b*1.1/np.abs(M.b).max()),path,True,.62)
# menü: sakin vals, flüt; oyun: daha hareketli, telli çalgı
A1=[(69,2),(66,1),(67,1),(69,1),(71,1),(69,3),(62,1.5),(64,.5),(66,1)]
menu_c=['D','G','D','A','Bm','G','A','D','G','D','Em','A','Bm','G','A7','D']
menu_m=[(69,2),(74,1),(71,2),(67,1),(66,1),(67,1),(69,1),(64,3),(66,2),(71,1),(67,1),(71,1),(74,1),(73,1.5),(71,.5),(69,1),(69,3),
        (71,2),(74,1),(78,2),(74,1),(76,1),(74,1),(71,1),(73,3),(74,2),(71,1),(67,1),(69,1),(71,1),(69,1),(67,1),(64,1),(62,3)]
game_c=['D','D','G','A','D','Bm','Em','A','G','A','F#m','Bm','G','D','A7','D']*2
gA=[(62,.5),(66,.5),(69,1),(66,1),(74,1),(73,.5),(71,.5),(69,1),(71,.5),(69,.5),(67,1),(71,1),(69,1),(64,1),(0,1),
    (66,.5),(67,.5),(69,1),(74,1),(73,1),(71,2),(67,.5),(69,.5),(71,1),(67,1),(64,2),(0,1),
    (74,1),(71,.5),(74,.5),(79,1),(76,1),(73,1),(69,1),(73,.5),(71,.5),(69,1),(66,1),(71,2),(0,1),
    (71,.5),(69,.5),(67,1),(71,1),(69,1),(66,1),(62,1),(64,.5),(66,.5),(67,1),(61,1),(62,2),(0,1)]
gB=[(74,2),(69,1),(66,2),(69,1),(71,1),(67,1),(71,1),(73,2),(0,1),(74,1),(69,1),(66,1),(66,1),(67,1),(71,1),(67,2),(64,1),(69,2),(0,1),
    (79,1),(78,.5),(76,.5),(74,1),(76,1),(73,1),(69,1),(73,2),(69,1),(74,1),(73,1),(71,1),(67,1),(71,1),(74,1),(69,2),(66,1),(64,1),(67,1),(61,1),(62,2),(0,1)]
if __name__=='__main__':
    song('music/menu.ogg',84,menu_c,menu_m,'flute',.2,False,True)
    song('music/game.ogg',104,game_c,gA+gB,'pluck',.2,True)
    d=16;s=Mix(d);t=np.arange(d*R)/R   # deniz
    for lo,hi,p,g in((90,500,8,1),(300,1600,5.333,.45)):
        for pan in(-.4,.4):s.add(0,noise(d,lo,hi)*(.45+.55*np.sin(np.pi*t/p+pan)**2),g,pan)
    save(s.b,'music/sea.ogg',True,.5)
    T=lambda d:np.arange(int(d*R))/R
    def cat(*p):
        n=max(int(a*R)+len(y) for a,y,g in p);o=np.zeros(n)
        for a,y,g in p:o[int(a*R):int(a*R)+len(y)]+=y*g
        return o
    creak=lambda f0,d:np.sign(np.sin(2*np.pi*np.cumsum(f0*(1+.25*np.sin(2*np.pi*3*T(d))))/R))*noise(d,250,1400)*env(int(d*R),.02,9)
    save(cat((0,pluck(50,.4,.9),.8),(.05,noise(.12,700,4000)*env(int(.12*R),.004,30),.4)),'sfx/tie.wav')
    save(cat((0,creak(46,.14),1),(0,noise(.05,300,1500)*env(int(.05*R),.001,70),.8)),'sfx/tick.wav',peak=.5)
    n=1.5;save(noise(n,250,5200)*np.minimum(1,T(n)*7)*np.exp(-np.maximum(0,T(n)-.75)*5)*(1+.3*np.sin(2*np.pi*11*T(n)+3*np.sin(9*T(n)))),'sfx/pour.wav')
    save(cat(*[(i*.055,np.sin(2*np.pi*(300+45*i)*T(.09)*(1+T(.09)*3))*env(int(.09*R),.004,25),.5) for i in range(11)],(0,noise(.7,400,3000)*env(int(.7*R),.05,4),.35)),'sfx/fill.wav')
    save(cat((0,tone(43,.13,(1,.6,.4),.005,.05),1),(.12,tone(41,.2,(1,.6,.4),.005,.12),1)),'sfx/no.wav',peak=.5)
    m=1.6;save(noise(m,60,420)*(.6+.4*np.sin(2*np.pi*7*T(m)))*np.minimum(1,T(m)*5)*np.minimum(1,(m-T(m))*2),'sfx/mill.wav')
    save(cat((0,noise(.8,90,900)*env(int(.8*R),.08,4),.7),(.12,bell(81),.35),(.24,bell(86),.35)),'sfx/bake.wav')
    save(cat(*[(i*.13,pluck(x,1.4,.8),.6) for i,x in enumerate((62,66,69,74))],*[(.52,bell(x,2.2),.25) for x in(74,78,81)],(.52,pluck(38,1.8,.4),.6)),'sfx/win.wav')
    save(cat((0,bell(88,.7),.5),(.0,pluck(76,.4,.9),.3)),'sfx/star.wav',peak=.5)
    save(np.sin(2*np.pi*520*T(.06))*env(int(.06*R),.002,60)+.5*noise(.06,900,3000)*env(int(.06*R),.001,90),'sfx/click.wav',peak=.4)
    b=1.1;save(cat(*[(i*.09,np.sin(2*np.pi*(240+30*(i%4))*T(.12)*(1+T(.12)*4))*env(int(.12*R),.01,18),.5) for i in range(9)],(1.0,bell(74),.5),(1.12,bell(81),.4)),'sfx/intro.wav',peak=.5)
