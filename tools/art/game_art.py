"""Oyunun görselleri. Blender (bpy) ile: python game_art.py <çıktı klasörü> <parça> [ölçek] [örnek]
Kat şeritleri üst üste dizilebilir: bir kat 225 temel piksel, genişlik 1400."""
import sys,os;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
import kit
from PIL import Image,ImageFilter,ImageChops
OUT,WHAT=sys.argv[1],sys.argv[2];S=float(sys.argv[3]) if len(sys.argv)>3 else 1.5;SPP=int(sys.argv[4]) if len(sys.argv)>4 else 40
H=1.45;EL=math.radians(22);FP=225.0;PPU=FP/(H*math.cos(EL))
X=lambda px:(px-540)/PPU          # temel piksel -> sahne x
OC,OC2='#dd9f60','#c47f4b';TRIM='#fbeccb';YL=-.8   # YL: çıkıntının ön kenarı
BAY=X(160);EDGE=(X(-160),X(1240))
def snap(name,cx,sy,w,h,spp=None,el=EL,opaque=False,bloom=True,amb=.8,s=None):
    """cx: sahne x; sy: ekranda dikey merkez (sahne birimi, yukarı artı); w,h: temel piksel"""
    s=s or S;flush();sc=bpy.context.scene;c=bpy.data.cameras.new('c');o=bpy.data.objects.new('c',c);bpy.context.collection.objects.link(o);sc.camera=o
    up=Vector((0,math.sin(el),math.cos(el)));d=Vector((0,-math.cos(el),math.sin(el)))
    o.location=Vector((cx,0,0))+up*sy+d*40;o.rotation_euler=(math.pi/2-el,0,0);c.type='ORTHO';c.clip_end=200;c.ortho_scale=max(w,h)/PPU
    wd=bpy.data.worlds.new('w');sc.world=wd;wd.use_nodes=True;bg=wd.node_tree.nodes['Background'];bg.inputs[0].default_value=hexc('#bfe0f0');bg.inputs[1].default_value=amb
    r=sc.render;r.film_transparent=True;r.engine='CYCLES';cy=sc.cycles;cy.samples=spp or SPP;cy.use_denoising=True;cy.use_adaptive_sampling=True;cy.adaptive_threshold=.04;cy.max_bounces=5;cy.sample_clamp_indirect=4
    r.resolution_x,r.resolution_y=round(w*s),round(h*s);sc.view_settings.view_transform='AgX';sc.view_settings.look='AgX - Medium High Contrast';sc.view_settings.exposure=.1
    r.image_settings.file_format='PNG';r.image_settings.color_mode='RGBA';p=f'{OUT}/{name}.png';r.filepath=p;bpy.ops.render.render(write_still=True)
    im=Image.open(p).convert('RGBA')
    if bloom:
        W,HH=im.size;a=im.getchannel('A');g=Image.new('RGB',im.size);g.paste(im,(0,0),im)
        sm=g.resize((W//4,HH//4)).point(lambda v:max(0,v-205)*3).filter(ImageFilter.GaussianBlur(7)).resize((W,HH)).point(lambda v:int(v*.3))
        g=ImageChops.screen(im.convert('RGB'),sm);g.putalpha(a);im=g
    if opaque:
        os.remove(p);im.convert('RGB').save(f'{OUT}/{name}.webp',quality=90,method=5)
    else:im.save(f'{OUT}/{name}.webp',quality=92,method=5);os.remove(p)
    print('OK',name,im.size,flush=True)
def lights():sun(4.0,(50,4,30),'#ffe0b0',3)
def blocks(x0,x1,z,h,skip=()):
    n=4;hh=h/n
    for l in range(n):
        x=x0-(.28 if l%2 else 0)
        while x<x1:
            w=R.uniform(.45,.68);cx=x+w/2
            if not any(a<cx<b and z+l*hh<t for a,b,t in skip):
                box(cx,.25+R.uniform(-.05,.04),z+l*hh,w-.005,.5,hh+.01,hexc(OC if (l+int(cx*3))%2 else OC2),ROCK,.05,(0,0,R.uniform(-2,2)),.1)
            x+=w
def ledge(z,variant=0):
    m=30;L=EDGE[1]-EDGE[0]
    box((EDGE[0]+EDGE[1])/2,-.36,z-.13,L,.75,.1,OC2,ROCK,0)
    for i in range(m):
        for q in range(2):box(EDGE[0]+(i+.5)*L/m,-.2-q*.33,z-.04,L/m-.012,.32,.05,'#f0dab0',STONE,.012,j=.08)
    k=11
    for i in range(k):box(EDGE[0]+(i+.5)*L/k,YL+.05,z-.13,L/k-.012,.16,.145,'#a5693a',WOOD,.018,j=.1)
    for i in range(k):
        xx=EDGE[0]+(i+.5)*L/k;tube([(xx,.0,z-.55),(xx,YL+.12,z-.12)],.04,'#7a4b2c')
def arch(x,z,w,h,inside='#4a2c22',depth=.5,trim=True):
    """w: iç genişlik, h: toplam iç yükseklik"""
    r=w/2;zs=z+h-r
    n=11
    vs=[(x-r,-.09,z),(x+r,-.09,z)]+[(x+r*math.cos(math.pi*i/18),-.09,zs+r*math.sin(math.pi*i/18)) for i in range(19)]
    put(vs,[tuple(range(len(vs)))],inside,PLA,0,False,G[-1])
    if trim:
        for a in range(n):
            t=math.pi*a/(n-1);box(x+(r+.06)*math.cos(t),-.1,zs+(r+.06)*math.sin(t)-.07,.15,.16,.14,TRIM,STONE,.02,(0,R.uniform(-3,3),0))
        q=max(1,round((zs-z)/.17))
        for s in(-1,1):
            for i in range(q):box(x+s*(r+.06),-.1,z+i*(zs-z)/q,.16,.16,(zs-z)/q-.005,TRIM,STONE,.02)
def pilaster(z):
    for e,sg in((EDGE[0],1),(EDGE[1],-1)):
        for i in range(4):box(e+sg*.1,-.05,z+i*H/4,.34,.3,H/4,OC2 if i%2 else OC,ROCK,.04,j=.08)
def deco(z,v):
    """yüklerin arkası: sakin ama canlı"""
    if v==0:
        for px in(430,680,930):
            arch(X(px),z,.6,.8,'#5a3527');sph(X(px),-.16,z+.93,.05,'#ffc766',GLOW,2,j=0)
        for px in(555,805):
            cyl(X(px),-.22,z,.09,.13,'#b9785a',PLA,.12);bush(X(px),-.22,z+.1,.15,'#7fae4a','#f0628a')
    elif v==1:
        a,b=X(350),X(1010);box((a+b)/2,-.03,z,b-a,.1,1.18,'#e2a878',PLA,.02,j=0)
        box((a+b)/2,-.06,z+.97,b-a+.1,.2,.07,'#d4553a',ROOF,.02)
        for i in range(24):box(a+(i+.5)*(b-a)/24,-.12,z+.95,(b-a)/24-.01,.26,.05,'#d4553a',ROOF,.012,(18,0,0),.16)
        for px,c in((445,'#2d8c8a'),(680,'#2d8c8a'),(915,'#2d8c8a')):
            window(X(px),-.09,z+.36,.3,.4,'s',True,shut=c)
            box(X(px),-.2,z+.24,.5,.14,.09,'#9a5f36',WOOD,.01);[sph(X(px)+R.uniform(-.2,.2),-.22,z+.35,.05,c2,LEAF,1) for c2 in('#f0628a','#7fae4a','#ffd05a','#f0628a','#7fae4a')]
    else:
        for px in(400,960):
            tree(X(px),-.2,z,.72,'#4e8a4f','selvi')
        arch(X(680),z,.6,.8,'#5a3527');door(X(680),-.12,z,.4,.58,'s','#2d6f77')
        window(X(530),-.06,z+.36,.24,.34,'s',True,shut='#e8b23c');window(X(830),-.06,z+.36,.24,.34,'s',True,shut='#e8b23c')
        tube(arc((X(330),-.3,z+1.08),(X(1040),-.3,z+1.08),.12,20),.008,'#5b3d29')
        for i in range(1,12):
            t=i/12;px=330+710*t;sph(X(px),-.31,z+1.05-.12*4*t*(1-t),.035,['#ffd36a','#ff9d6a','#8fe0d6'][i%3],GLOW,1,j=0)
def floor(z,st='',v=0):
    blocks(EDGE[0]-.2,EDGE[1]+.2,z,H);ledge(z);pilaster(z)
    box(BAY,.6,z,1.7,.2,H,'#3b241c',PLA,0)
    arch(BAY,z,1.06,.92,'#3f271f');deco(z,v)
    if st in('oven','oven_hot'):
        hot=st=='oven_hot';sph(BAY,-.2,z+.18,(.5,.34,.56),'#d58f66',STONE,3,j=0);box(BAY,-.24,z,1.08,.6,.2,'#b9785a',STONE,.02)
        for a in range(7):
            t=math.pi*a/6;box(BAY+.24*math.cos(t),-.53,z+.3+.22*math.sin(t),.1,.1,.1,'#7c4636',STONE,.015)
        box(BAY,-.5,z+.2,.4,.04,.27,'#ff8a2a' if hot else '#2e1c18',GLOW if hot else PLA,.02,j=0)
        chimney(BAY+.3,-.05,z+.5,.42)
        for i in range(4):cyl(BAY-.46+.0*i,-.55,z+.0+i*.055,.03,.3,'#8f5a34',WOOD,n=8,rot=(0,90,0))
        if hot:light((BAY,-.95,z+.4),16,'#ff9a40',.15)
    elif st=='mill':
        for s in(-1,1):cyl(BAY+s*.0,-.1-.02*s,z+.55,.12,.08,'#5b3d29',WOOD,rot=(90,0,0))
        bag(BAY-.42,-.3,z,.13,'#e9c46a');bag(BAY+.44,-.3,z,.13,'#fff4da')
    elif st=='' and v==0:
        for x,q in((-.28,0),(.12,0),(-.08,.3)):
            with at(TR((BAY+x,-.16,z+.17+q),(90,0,0))):barrel(0,0,-.15,.17,.34,'#b06f3e');cyl(0,0,.17,.03,.05,'#4a2c22',WOOD,n=10)
        crate(BAY+.4,-.3,z,.24,rot=10)
    elif st=='' and v==1:
        door(BAY-.17,-.1,z,.34,.62,'s','#2d6f77');door(BAY+.19,-.1,z,.34,.62,'s','#2d6f77');sph(BAY,-.2,z+.8,.055,'#ffc766',GLOW,2,j=0)
        for q in(-1,1):cyl(BAY+q*.45,-.25,z,.08,.13,'#b9785a',PLA,.11);bush(BAY+q*.45,-.25,z+.1,.13,'#7fae4a','#ffd05a')
    elif st=='' and v==2:
        crate(BAY-.25,-.2,z,.32,rot=-8);crate(BAY+.12,-.2,z,.3,rot=6);crate(BAY-.08,-.2,z+.31,.26,rot=14);bag(BAY+.4,-.3,z,.13,'#fff4da')
    elif st in('spring','spring_dry'):
        box(BAY,-.1,z+.42,.5,.12,.4,TRIM,STONE,.03);sph(BAY,-.17,z+.66,.12,'#2d8c8a',MET,3,j=0);cyl(BAY,-.17,z+.58,.035,.2,'#d99a3a',MET,rot=(90,0,0),n=12)
        lathe(BAY,-.36,z,[(.3,0),(.34,.06),(.46,.3),(.48,.36),(.42,.36),(.38,.2),(0,.18)],TRIM,STONE,28)
        if st=='spring':
            cyl(BAY,-.36,z+.27,.42,.06,'#5fe0d6',water('#9ff4ec','#4fcac6'),n=28);tube([(BAY,-.34,z+.59),(BAY,-.4,z+.5),(BAY,-.42,z+.32)],.035,'#d8fbf7',dict(kind='kopuk',rough=.2,bump=.2,scale=8,grain=.05))
def strip(name,st,v):
    reset(5+v);lights()
    for k,(s,q) in enumerate((('',(v+1)%3),(st,v),('',(v+2)%3))):floor(k*H,s,q)
    ledge(3*H);blocks(EDGE[0]-.2,EDGE[1]+.2,3*H,H/2)
    # alt kenar: çıkıntının ön altı
    bot=lambda z:(z-.13)*math.cos(EL)+(YL-.03)*math.sin(EL)
    snap(name,0,(bot(H)+bot(2*H))/2,1400,FP,opaque=True)
BOT=(-.13)*math.cos(EL)+(YL-.03)*math.sin(EL)   # z=0 katının alt kenarı, ekranda
def cap():
    """çatı terası, kasaba ve vinç kirişi; alt kenarı en üst katın tavanı"""
    reset(21);lights();F0=0
    ledge(0);blocks(EDGE[0]-.2,EDGE[1]+.2,-H-.09,H);box(0,2.6,-.3,EDGE[1]-EDGE[0]+.3,5.3,.255,OC2,PLA,0);box(0,4.2,0,EDGE[1]-EDGE[0],3.0,.79,OC2,PLA,0)
    L=EDGE[1]-EDGE[0]
    for i in range(24):
        for q in range(9):box(EDGE[0]+(i+.5)*L/24,.15+q*.33,-.04,L/24-.012,.32,.05,'#f0dab0',STONE,.012,j=.09)
    # arka teras
    for i in range(16):box(EDGE[0]+(i+.5)*L/16,2.7,0,L/16+.02,.5,.8,OC if i%2 else OC2,ROCK,.05,(0,0,R.uniform(-2,2)),.12)
    box(0,4.28,.72,L,2.8,.09,'#f0dab0',STONE,0)
    house(-3.1,1.55,0,1.15,.8,1.0,'#fbf0da','#d4553a',shut='#2d8c8a',dcol='#2d6f77',lit=.6,smoke=0)
    house(2.05,1.65,0,1.25,.8,.95,'#f7ecd6','#c9472f',shut='#e8b23c',lit=.7);house(3.5,1.6,0,1.0,.8,1.1,'#fbe3c6','#d4553a',shut='#3d7fb0',lit=.6)
    house(-1.75,3.5,.8,1.1,.8,.95,'#fff3e0','#c9472f',shut='#c4506a',lit=.6);house(1.0,3.6,.8,1.2,.8,1.0,'#fbe3c6','#d4553a',shut='#2d8c8a',lit=.7);house(2.9,3.6,.8,1.1,.8,.9,'#f7ecd6','#c9472f',shut='#2d8c8a',lit=.5);house(-3.5,3.6,.8,1.1,.8,1.05,'#f7ecd6','#d4553a',shut='#e8b23c',lit=.5)
    cx,cy=-.55,1.9
    cyl(cx,cy,0,.62,.5,TRIM,n=28);cyl(cx,cy,.36,.54,.16,'#2fb5ad',water('#7fe8de','#35b3b8'),n=28,smooth=False)
    for a in range(8):
        t=a*.785+.2;cyl(cx+.56*math.cos(t),cy+.56*math.sin(t),.5,.045,.75,'#fff6e0',n=10)
    lathe(cx,cy,1.25,[(.68,0),(.7,.06),(.69,.16),(.63,.31),(.52,.45),(.37,.55),(.2,.62),(.06,.67),(.03,.8),(0,.82)],'#2d8c8a',ROOF,32);sph(cx,cy,2.12,.06,'#ffc940',MET)
    for x,y,z,s,k in((-2.1,1.5,0,.8,'selvi'),(1.05,1.6,0,.85,'selvi'),(.55,1.3,0,.75,'yuvarlak'),(-.3,3.4,.8,1,'selvi'),(2.0,3.4,.8,.9,'yuvarlak'),(-2.7,3.3,.8,.9,'selvi')):tree(x,y,z,s,'#4e8a4f' if k=='selvi' else '#7fae4a',k)
    for x in(-1.5,.25,1.3,2.9):bush(x,.95,0,.16,'#7fae4a','#f0628a')
    # vinç kirişi: y=-0.95, makaralar önünde
    a,b=X(285),X(1075);zb=.62
    for x in(X(300),X(1062)):
        box(x,-.35,0,.15,.15,zb+.02,'#7a4b2c',WOOD);tube([(x,.3,0),(x,-.35,zb-.05)],.045,'#7a4b2c');box(x,-.65,zb-.02,.13,.85,.13,'#8f5a34',WOOD)
    box((a+b)/2,-.98,zb+.08,b-a,.15,.16,'#8f5a34',WOOD,.02);box((a+b)/2,-.98,zb+.235,b-a+.06,.2,.035,'#a5693a',WOOD,.01)
    h=700;snap('cap',0,BOT+h/2/PPU,1400,h)
    print('kiris ekranda',((zb+.14)*math.cos(EL)-.98*math.sin(EL)-BOT)*PPU)
def base():
    """rıhtım ve deniz; üst kenarı 1. katın alt kenarı"""
    reset(33);lights();zw=-1.0
    ledge(0);
    blocks(EDGE[0]-.2,EDGE[1]+.2,-.9,.9);blocks(EDGE[0]-.2,EDGE[1]+.2,-1.6,.8)
    put([(-9,.6,zw),(9,.6,zw),(9,-9,zw),(-9,-9,zw)],[(3,2,1,0)],'#1f9ea0',water('#38bfb4','#14839a',foam=1),0)
    for i in range(9):
        for q in range(4):box(X(560)+i*.3,-.35-q*.3,zw-.1,.285,.285,.3,'#d9c3a0',STONE,.025,j=.1)
    for x in(X(560),X(560)+2.4):cyl(x,-1.25,zw,.06,.45,'#7a4b2c',WOOD)
    crate(X(650),-.6,zw+.2,.3,rot=12);barrel(X(720),-.55,zw+.2,.13,.33);crate(X(960),-.6,zw+.2,.26,rot=-8)
    for i in range(16):rock(R.uniform(-4.2,4.2),R.choice((-.45,-2.2,-3.2,-3.9))+R.uniform(-.3,.3),zw-.02,R.uniform(.12,.3),'#b98a5e')
    h=620;snap('base',0,BOT-h/2/PPU,1400,h,opaque=True)
    print('su cizgisi',(BOT-((zw)*math.cos(EL)))*PPU)
CORD='#fff3d6'
def cords(r,z,top=1.0,n=3,sq=False):
    for a in range(4 if sq else n):
        t=a*math.pi/2+.785 if sq else a*2.0944+math.pi/2;q=r*1.36 if sq else r;tube([(q*math.cos(t),q*math.sin(t),z),(0,0,top)],.011,CORD)
    ring(0,0,top+.03,.045,.014,'#d99a3a',MET,(90,0,0),16)
def tray():
    for i in range(5):box(-.32+i*.16,0,0,.15,.68,.06,'#b06f3e',WOOD,.01,j=.12)
    for s in(-1,1):box(0,s*.31,-.03,.8,.06,.04,'#7a4b2c',WOOD,.008)
def item(k):
    reset(3);lights();area((0,-6,3),(0,0,.4),60,3,'#fff2dd')
    if k in('bucket','bucket_empty'):
        lathe(0,0,0,[(0,0),(.27,0),(.36,.55),(.325,.55),(.28,.12)],'#b06f3e',WOOD,28)
        for a in range(14):
            t=a*2*math.pi/14;tube([(.272*math.cos(t),.272*math.sin(t),.01),(.362*math.cos(t),.362*math.sin(t),.54)],.006,'#7a4b2c')
        for q,rr in((.13,.297),(.43,.345)):ring(0,0,q,rr,.02,'#4c4c52',MET,(0,0,0))
        if k=='bucket':cyl(0,0,.42,.325,.09,'#5fe0d6',water('#9ff4ec','#4fcac6'),n=28)
        else:cyl(0,0,.12,.28,.01,'#4a2c22',WOOD,n=28)
        cords(.345,.55)
    else:
        tray();cords(.27,.04,1.05,sq=True)
        with at(TR((0,0,.06))):
            if k=='flour':
                bag(-.13,.05,0,.23,'#fff6e4');bag(.15,-.08,0,.21,'#fbeed6')
                for x,y,s in((-.13,.05,.23),(.15,-.08,.21)):ring(x,y,s*1.42,s*.33,.014,'#3d7fb0',WOOL,(0,0,0),14)
            elif k=='grain':
                sph(0,0,.2,(.3,.25,.23),'#a98a4c',dict(kind='cuval',rough=1,bump=.5,scale=40),3,rough=.08);ring(0,0,.39,.17,.035,'#94763e',WOOL,(8,0,0))
                for i in range(26):
                    a=R.uniform(0,6.28);r=.15*R.random()**.5;x,y=r*math.cos(a),r*math.sin(a);e=(x*2.0,y*1.6,.72+R.uniform(-.08,.06))
                    tube([(x,y,.38),e],.007,'#d9a83a',LEAF,5);sph(*e,(.026,.026,.075),'#f2c14e',PLA,2,(R.uniform(-15,15),x*90,0),j=.12)
            elif k=='bread':
                lathe(0,0,0,[(0,0),(.27,0),(.34,.17),(.31,.17),(.26,.04)],'#c98d4e',WOOD,20)
                for i in range(3):ring(0,0,.04+.055*i,.285+.02*i,.018,'#a86c36',WOOD,(0,0,0))
                for x,y,z,rz in((-.13,.03,.2,20),(.13,.05,.21,-25),(0,-.1,.27,5)):
                    with at(TR((x,y,z),(0,0,rz))):
                        sph(0,0,0,(.2,.125,.115),'#d98a3a',PLA,3,j=.03)
                        for s in(-1,0,1):sph(s*.09,-.045,.088,(.018,.06,.02),'#f7dba6',PLA,2,(0,0,20),j=0)
            elif k=='stone':
                box(0,0,0,.56,.46,.44,'#93a0a8',ROCK,.07,(0,0,6),.02);ring(0,-.0,.47,.08,.022,'#4c4c52',MET,(90,0,0),16)
                for z in(.12,.3):box(0,0,z,.58,.48,.035,'#5c656c',MET,.01,(0,0,6))
    w,h=200,230;sy=.52*math.cos(EL)+(-.02);snap('i_'+k,0,sy,w,h,opaque=False,spp=max(SPP,48),bloom=False,s=S*1.25)
    print('taban px',(h/2+sy*PPU))
def flat(name):
    reset(9);sun(3.6,(40,-25,0),'#ffe6c0',4)
    if name=='pulley':
        cyl(0,.05,0,.2,.03,'#6d3f1c',WOOD,rot=(90,0,0),n=32)
        ring(0,-.03,0,.205,.036,'#f0b43a',MET);[tube([(0,-.03,0),(.2*math.cos(a*math.pi/3),-.03,.2*math.sin(a*math.pi/3))],.024,'#f0b43a',MET,8) for a in range(6)];cyl(0,-.02,0,.06,.06,'#c9472f',PLA,rot=(90,0,0));snap('pulley',0,0,84,84,el=0,bloom=False,s=S*1.25,spp=64)
    elif name=='wheel':
        wheel(0,0,0,.5,.2,'s','#a5673a',12,6);ring(0,-.1,0,.5,.045,'#b5763f',WOOD);ring(0,-.1,0,.33,.026,'#8f5a34',WOOD);[tube([(0,-.1,0),(.5*math.cos(a*math.pi/3),-.1,.5*math.sin(a*math.pi/3))],.032,'#b5763f',WOOD,8) for a in range(6)];cyl(0,-.18,0,.07,.05,'#d99a3a',MET,rot=(90,0,0));snap('wheel',0,0,212,212,el=0,bloom=False,s=S*1.25,spp=64)
def fig(name):
    reset(9);lights();area((0,-6,3),(0,0,.4),40,3,'#fff2dd')
    if name=='apprentice':person(0,0,0,1.25,'#d5493a','#e8b23c',rot=0,scarf='#2d8c8a')
    elif name=='baker':person(0,0,0,1.25,'#ffffff','#ffffff')
    elif name=='boat':
        with at(TR((0,0,0),(0,0,-12))):
            lathe(0,0,0,[(0,0),(.3,.02),(.4,.2),(.36,.2),(.28,.08),(0,.07)],'#a5673a',WOOD,18);cyl(0,0,.05,.025,1.15,'#7a4b2c',WOOD,n=8)
            put([(.03,0,.35),(.03,0,1.15),(.62,0,.4)],[(0,1,2)],'#fff3d6',PLA,0,False,G[-1]);put([(-.03,0,.4),(-.03,0,1.05),(-.4,0,.42)],[(0,2,1)],'#d5493a',PLA,0,False,G[-1])
        snap('boat',.1,.55,220,230,bloom=False);return
    elif name=='cloud':
        for x,z,q in((-.75,0,.34),(-.35,.16,.5),(.15,.24,.58),(.62,.08,.42),(.95,-.04,.27)):sph(x,0,z,(q,.4,q*.82),'#ffffff',dict(kind='bulut',rough=1,bump=0,grain=0),3,rough=.1,j=0)
        snap('cloud',.08,.2,400,230,bloom=False,s=1,spp=32);return
    snap(name,0,.36,110,150,bloom=False,s=S*1.25)
def hero(lit):
    """menüdeki ada: tasarım dosyasındaki ana sahne; fırın ancak bölüm bitince yanar"""
    import re;src=open('s_cliff.py').read().split('def go(')[0]
    src=src.replace('hot=step in(0,3)','hot=LIT');ns={'LIT':lit,'__file__':__file__};exec(src,ns);ns['scene'](0);sun(4.2,(48,6,28),'#ffe0b0',2.5)
    global EL
    flush();sc=bpy.context.scene;p=OUT+'/tmp_hero'
    import PIL.Image as PI
    shoot(p,(16,-17,14.5),(.35,.2,4.0),scale=12.6,res=(int(1080*S),int(1350*S)),spp=SPP,sky=('#7cc7d6','#fbe7c4'),amb=.75,ambc='#bfe0f0',expo=.1)
STR={'plain0':('',0),'plain1':('',1),'plain2':('',2),'oven':('oven',1),'oven_hot':('oven_hot',1),'mill':('mill',0),'spring':('spring',2),'spring_dry':('spring_dry',2)}
for w in WHAT.split(','):
    if w in STR:strip(w,*STR[w])
    elif w=='cap':cap()
    elif w=='base':base()
    elif w.startswith('i_'):item(w[2:])
    elif w in('pulley','wheel'):flat(w)
    elif w in('hero','hero_lit'):(hero(w=='hero_lit'),os.replace(OUT+'/tmp_hero_a.webp',f'{OUT}/{w}.webp'),print('OK',w))
    else:fig(w)
