"""Cliffworks: yükseklikten başka enerji yok."""
import sys,os;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)));from kit import *
H=1.45;X0,X1=-2.3,1.9;Y1=2.6;D=[4.9,4.0,3.1,2.2,1.4]
F=lambda k:(k+1)*H+.03
def scene(step=0):
    reset(11);OC='#dd9f60';OC2='#c47f4b';w=X1-X0
    put([(4.75*math.cos(i*.0982)*(1+.02*math.sin(i*1.7)),4.75*math.sin(i*.0982)*(1+.02*math.sin(i*1.3)),0) for i in range(64)],[tuple(range(64))],'#1f9ea0',water('#38bfb4','#14839a',foam=1),0)
    put([(4.75*math.cos(i*.0982),4.75*math.sin(i*.0982),z) for z in(-.02,-.5) for i in range(64)],[(64+i,64+(i+1)%64,(i+1)%64,i) for i in range(64)],'#0f6d86',water('#1f8fa0','#0d5f7a'),0)
    for k,d in enumerate(D):
        z=k*H-.3*(k==0);h=H+.3*(k==0);nx=8;ny=max(3,int(d/.5))
        for lay in range(4):
            hh=h/4;zz=z+lay*hh;c=hexc(OC if lay%2 else OC2)
            for i in range(nx):box(X0+(i+.5)*w/nx,Y1-d+.16+R.uniform(-.1,.03),zz,w/nx+.02,.5,hh+.015,c,ROCK,.05,(0,0,R.uniform(-3,3)),.13)
            for i in range(ny):box(X1-.18+R.uniform(-.03,.06),Y1-(i+.5)*d/ny,zz,.5,d/ny+.02,hh+.015,c,ROCK,.05,(0,0,R.uniform(-2,2)),.13)
        box((X0+X1)/2,Y1-d/2,z,w-.4,d-.4,h-.01,OC2,ROCK,0)
        n=int(w/.3);m=int(d/.3)
        for i in range(n):
            for q in range(m):
                Y=Y1-(q+.5)*d/m
                if k<4 and Y>Y1-D[k+1]+.1:continue
                box(X0+(i+.5)*w/n,Y,z+h-.02,w/n-.012,d/m-.012,.05,'#f0dab0',STONE,.012,j=.09)
        for i in range(10):
            if R.random()<.85:box(X0+.21+i*.42,Y1-d+.06,F(k),.3,.12,.15,'#fbeccb',STONE,.02)
        # doğu yüzünde kapı ağzı ve çıkıntı: yüklerin durduğu yer
        yy=1.9
        if k<5:
            for a in range(9):
                t=math.pi*a/8;box(X1+.06,yy+.42*math.cos(t),F(k)-.03+(.55+.42*math.sin(t))*(1 if k<4 else 0) if k<4 else F(k)-.1,.14,.16,.16,'#fbeccb',STONE,.02,(R.uniform(-3,3),0,0)) if k<4 else 0
            if k<4:
                for s in(-1,1):
                    for q in range(3):box(X1+.06,yy+s*.42,F(k)+q*.18,.14,.16,.17,'#fbeccb',STONE,.02)
                box(X1+.075,yy,F(k),.06,.68,.62,'#4a2c22',WOOD,0);sph(X1+.1,yy,F(k)+.72,.05,'#ffc766',GLOW,2,j=0)
    # iskeleler (doğuda)
    for k in range(5):
        for i in range(6):box(X1+.12+i*.12,1.9,F(k)-.06,.11,.72 if k else 1.5,.055,'#b5793f',WOOD,.008,j=.13)
        for s in(-1,1):tube([(X1+.05,1.9+s*.3,F(k)-.5),(X1+.7,1.9+s*.3,F(k)-.06)],.035,'#7a4b2c')
        # kat işareti: k+1 nokta
        for q in range(k+1):sph(X1+.09,1.02-q*.13,F(k)-.35,(.03,.05,.05),'#fff3d6',PLA,2,j=0)
    # evler
    house(-1.55,-1.85,F(0),1.15,.62,1.0,'#fbf0da','#d4553a',shut='#2d8c8a',dcol='#2d6f77',lit=.4)
    house(.0,-1.85,F(0),.9,.62,.85,'#f6d9b0','#c9472f',shut='#e8b23c',lit=.4)
    house(-1.6,-.95,F(1),1.0,.62,.95,'#fbe3c6','#c9472f',shut='#3d7fb0',lit=.6)
    house(1.15,-.93,F(1),1.0,.6,.8,'#fff3e0','#d4553a',shut='#c4506a',lit=.6)
    house(-.95,-.03,F(2),1.2,.62,.95,'#f7ecd6','#d4553a',shut='#2d8c8a',lit=.5)
    house(-1.5,.85,F(3),1.1,.6,.9,'#fbe3c6','#c9472f',shut='#e8b23c',lit=.6)
    for x,y,k,s,c in((1.35,-1.8,0,.9,'#7fae4a'),(-.35,-.95,1,.8,'#8fb84f'),(1.4,.02,2,.75,'#7fae4a'),(-2.0,-.0,2,.7,'#6c9f45')):tree(x,y,F(k),s,c)
    for x,y,k in((.75,-1.95,0),(.3,-.95,1),(.2,.0,2),(-.5,.8,3),(-2.1,.8,3)):tree(x,y,F(k),.62,'#4e8a4f','selvi')
    for x,y,k in((-.6,-2.1,0),(1.75,-1.15,1),(.55,-.15,2),(-2.1,-2.15,0)):bush(x,y,F(k),.14,'#7fae4a','#f0628a')
    # fırın 4. kat, doğuda
    hot=step in(0,3)
    with at(TR((1.05,.98,F(3)))):
        box(0,0,0,1.0,.55,.2,'#b9785a',STONE,.02);sph(0,.0,.2,(.46,.3,.46),'#d58f66',STONE,3,j=0)
        box(0,-.27,.2,.36,.1,.28,'#7c4636',STONE,.02);box(0,-.315,.22,.26,.03,.2,'#ff8a2a' if hot else '#3a2622',GLOW if hot else STONE,.01,j=0)
        chimney(.25,.1,.45,.5,smoke=5 if hot else 0)
        if hot:light(G[-1]@Vector((0,-.6,.3)),12,'#ff9a40')
    if hot:
        for i in range(5):sph(.75+.13*i,.45,F(3)+.32,(.075,.05,.045),'#d98a3a',PLA,2)
        box(1.0,.45,F(3)+.24,.75,.2,.04,'#a5673a',WOOD);[box(1.0+s*.32,.45,F(3),.05,.16,.24,'#7a4b2c',WOOD) for s in(-1,1)]
        person(.4,.5,F(3),.95,'#ffffff','#ffffff',rot=30)
    # tepe sarnıcı
    cx,cy=-1.2,1.85
    cyl(cx,cy,F(4),.62,.5,'#fbeccb',n=28);cyl(cx,cy,F(4)+.36,.54,.16,'#2fb5ad',water('#7fe8de','#35b3b8'),n=28,smooth=False)
    for a in range(8):
        t=a*.785;cyl(cx+.56*math.cos(t),cy+.56*math.sin(t),F(4)+.5,.045,.75,'#fff6e0',n=10)
    lathe(cx,cy,F(4)+1.25,[(.68,0),(.7,.06),(.69,.16),(.63,.31),(.52,.45),(.37,.55),(.2,.62),(.06,.67),(.03,.8),(0,.82)],'#2d8c8a',ROOF,32);sph(cx,cy,F(4)+2.12,.06,'#ffc940',MET)
    # su oluğu tepeden iskeleye
    for i in range(9):
        x=cx+.75+i*.25;box(x,1.9,F(4)+.42-i*.012,.25,.22,.03,'#a5673a',WOOD,.005);box(x,1.8,F(4)+.42-i*.012,.25,.03,.12,'#8f5a34',WOOD,.005);box(x,2.0,F(4)+.42-i*.012,.25,.03,.12,'#8f5a34',WOOD,.005);box(x,1.9,F(4)+.47-i*.012,.25,.16,.02,'#5fe0d6',water('#9ff4ec','#4fcac6'),0)
        if i%3==1:box(x,1.9,F(4),.07,.07,.42,'#7a4b2c',WOOD)
    # vinç
    top=F(4)+1.35;px=X1+.42
    for y in(1.35,2.45):box(X1-.25,y,F(4),.14,.14,1.4,'#7a4b2c',WOOD);tube([(X1-.95,y,F(4)),(X1-.25,y,F(4)+1.05)],.045,'#7a4b2c')
    box(X1-.25,1.9,top,.16,1.4,.16,'#8f5a34',WOOD)
    for y in(1.62,2.18):box(X1+.1,y,top+.12,1.1,.12,.14,'#8f5a34',WOOD)
    wheel(px,1.9,top+.2,.42,.1,'e','#d99a3a',0,8,MET)
    ya,yb=1.9-.42,1.9+.42
    # yükler: su (3) önde, un (2) arkada
    z5,z2=F(4)-.02,F(1)-.02
    zw={0:F(3)+.15,1:z5,2:F(2)+.75,3:z2}[step];zf={0:F(1)+.72,1:F(0)-.02,2:F(1)+1.1,3:F(3)-.02}[step]
    def bucket(x,y,z,full=True):
        lathe(x,y,z,[(0,0),(.2,0),(.26,.4),(.235,.4),(.2,.1)],'#b06f3e',WOOD,20);cyl(x,y,z+.28,.235,.07,'#5fe0d6',water('#9ff4ec','#4fcac6'),n=20) if full else 0
        for q,rr in((.1,.217),(.32,.25)):ring(x,y,z+q,rr,.016,'#4c4c52',MET,(0,0,0))
        for a in range(3):
            t=a*2.09;tube([(x+.24*math.cos(t),y+.24*math.sin(t),z+.4),(x,y,z+.8)],.013,'#fff3d6')
    bucket(px,ya,zw,step!=3);tube([(px,ya,zw+.8),(px,ya,top+.2)],.018,'#fff3d6')
    box(px,yb,zf,.52,.52,.05,'#b06f3e',WOOD);bag(px-.1,yb-.08,zf+.05,.17,'#fff4da');bag(px+.12,yb+.05,zf+.05,.16,'#f3e2bd')
    for a in range(4):tube([(px+(-1)**a*.24,yb+(.24 if a<2 else-.24),zf+.05),(px,yb,zf+.8)],.012,'#fff3d6')
    tube([(px,yb,zf+.8),(px,yb,top+.2)],.018,'#fff3d6')
    # 2. kattan 1. kata değirmen çarkı
    wy=.35;run=step in(0,3)
    wheel(X1+.4,wy,F(0)+.55,.62,.42,'e','#a5673a',14,8)
    with at(TR((X1+.42,.98,F(1)-.05))):
        for i in range(5):box(0,-i*.14,-.02*i,.3,.14,.03,'#a5673a',WOOD,.004);box(-.14,-i*.14,-.02*i,.03,.14,.12,'#8f5a34',WOOD,.004);box(.14,-i*.14,-.02*i,.03,.14,.12,'#8f5a34',WOOD,.004)
        if run:
            for i in range(5):box(0,-i*.14,.03-.02*i,.24,.14,.03,'#5fe0d6',water('#9ff4ec','#4fcac6'),0)
    if run:
        tube([(X1+.42,.38,F(1)-.1),(X1+.42,.12,F(0)+1.05),(X1+.42,-.12,F(0)+.7),(X1+.42,-.2,F(0)+.1),(X1+.42,-.22,0)],[.1,.09,.1,.11,.14],'#bff5f0',dict(kind='kopuk',rough=.25,bump=.3,scale=8,grain=.05),10)
        for i in range(16):sph(X1+.42+R.uniform(-.35,.35),-.22+R.uniform(-.35,.35),.03,R.uniform(.05,.13),'#f4fffd',SNOW,1)
    # rıhtım
    for i in range(9):
        for q in range(4):box(X1+.2+q*.24,2.4-i*.24-.0,.0,.23,.23,.16,'#d9c3a0',STONE,.02,j=.1) if i<3 else 0
    person(X1+.55,2.45,F(0),.95,'#d5493a','#e8b23c',rot=70) if step!=1 else person(X1+.62,1.35,F(4),.95,'#d5493a','#e8b23c',rot=70)
    person(X1-.35,.95,F(1),.9,'#2d6f77',None,rot=60,scarf='#e8b23c');person(-.85,-2.25,F(0),.9,'#7a4a9a','#f0c060',rot=-20);person(.75,-1.2,F(1),.9,'#e8853a',None,rot=20)
    for x,y,k in((.35,1.9,4),):crate(x,y+.3,F(k),.26,rot=12);barrel(x+.35,y-.35,F(k))
    crate(1.55,-1.25,F(1),.22);barrel(.35,-2.2,F(0));bag(.62,-2.2,F(0),.13)
    for i in range(14):
        a=R.uniform(-2.7,.2);r=R.uniform(3.1,4.6);rock(r*math.cos(a),r*math.sin(a),-.05,R.uniform(.12,.32),'#b98a5e')
    for bx,by,rr,cc in((3.9,-.6,35,'#d5493a'),(-1.2,-3.6,-15,'#2d6f77')):
        with at(TR((bx,by,.02),(0,0,rr))):
            lathe(0,0,0,[(0,0),(.3,.02),(.4,.2),(.36,.2),(.28,.08),(0,.07)],'#a5673a',WOOD,18);0
            cyl(0,0,.05,.025,1.15,'#7a4b2c',WOOD,n=8);put([(.03,0,.35),(.03,0,1.15),(.62,0,.4)],[(0,1,2)],'#fff3d6',PLA,0,False,G[-1]);put([(-.03,0,.4),(-.03,0,1.05),(-.4,0,.42)],[(0,2,1)],cc,PLA,0,False,G[-1])
    for i in range(5):sph(-3.1+i*.32,3.6,7.6+.1*math.sin(i*2),(.42,.26,.24),'#ffffff',dict(kind='bulut',rough=1,bump=0,grain=0),3,rough=.12,j=0)
def go(step,out,res=(960,1200),spp=96):
    scene(step);sun(4.2,(48,6,28),'#ffe0b0',2.5)
    sky=('#7cc7d6','#fbe7c4')
    if step==0:shoot(out,(16,-17,14.5),(.35,.2,4.0),scale=12.6,res=res,spp=spp,sky=sky,amb=.75,ambc='#bfe0f0',expo=.1)
    else:shoot(out,(17,-14,12),(1.9,1.2,4.35),scale=9.6,res=res,spp=spp,sky=sky,amb=.75,ambc='#bfe0f0',expo=.1)
if __name__=='__main__':go(int(sys.argv[1]),sys.argv[2],tuple(map(int,sys.argv[3].split('x'))),int(sys.argv[4]))
