"""Blender (bpy) ile diyorama kurma takımı. Her fikir sahnesi bunu kullanır."""
import bpy, math, random, sys
from mathutils import Vector, Matrix, Euler, noise
R=random.Random(7)
def hexc(h,a=1):
    h=h.lstrip('#');c=[int(h[i:i+2],16)/255 for i in(0,2,4)]
    return tuple(x/12.92 if x<=.04045 else((x+.055)/1.055)**2.4 for x in c)+(a,)
def jit(c,k=.08,r=None):
    r=r or R;f=1+r.uniform(-k,k);g=r.uniform(-k,k)*.35
    return(min(1,c[0]*f*(1+g)),min(1,c[1]*f),min(1,c[2]*f*(1-g)),1)
def reset(seed=7):
    global R
    bpy.ops.wm.read_factory_settings(use_empty=True);R.seed(seed);_m.clear();_b.clear()
_m={};_b={}
def mat(kind='mat',rough=.75,bump=.15,scale=6,metal=0,glow=0,sheen=0,alpha=None,grain=.12):
    k=(kind,rough,bump,scale,metal,glow,sheen,grain)
    if k in _m:return _m[k]
    m=bpy.data.materials.new(kind);m.use_nodes=True;n=m.node_tree.nodes;l=m.node_tree.links;p=n['Principled BSDF']
    a=n.new('ShaderNodeVertexColor');a.layer_name='Col'
    g=n.new('ShaderNodeNewGeometry')
    t=n.new('ShaderNodeTexNoise');t.inputs['Scale'].default_value=scale;t.inputs['Detail'].default_value=6;l.new(g.outputs['Position'],t.inputs['Vector'])
    if glow:
        l.new(a.outputs['Color'],p.inputs['Emission Color']);p.inputs['Emission Strength'].default_value=glow;l.new(a.outputs['Color'],p.inputs['Base Color'])
    else:
        mr=n.new('ShaderNodeMapRange');mr.inputs[1].default_value=.25;mr.inputs[2].default_value=.75;mr.inputs[3].default_value=1-grain*1.4;mr.inputs[4].default_value=1+grain
        l.new(t.outputs['Factor' if 'Factor' in t.outputs else 0],mr.inputs[0])
        mx=n.new('ShaderNodeVectorMath');mx.operation='SCALE';l.new(a.outputs['Color'],mx.inputs[0]);l.new(mr.outputs[0],mx.inputs['Scale']);l.new(mx.outputs[0],p.inputs['Base Color'])
        if bump:
            b=n.new('ShaderNodeBump');b.inputs['Strength'].default_value=bump;b.inputs['Distance'].default_value=.05;l.new(t.outputs[0],b.inputs['Height']);l.new(b.outputs[0],p.inputs['Normal'])
        if sheen:
            p.inputs['Sheen Weight'].default_value=sheen;p.inputs['Sheen Roughness'].default_value=.4
    p.inputs['Roughness'].default_value=rough;p.inputs['Metallic'].default_value=metal
    _m[k]=m;return m
def water(c1='#1f9ea0',c2='#0d5f7a',rough=.12,bump=.35,scale=2.2,foam=.0):
    m=bpy.data.materials.new('su');m.use_nodes=True;n=m.node_tree.nodes;l=m.node_tree.links;p=n['Principled BSDF']
    g=n.new('ShaderNodeNewGeometry');t=n.new('ShaderNodeTexNoise');t.inputs['Scale'].default_value=scale;t.inputs['Detail'].default_value=3;t.inputs['Distortion'].default_value=1.2;l.new(g.outputs['Position'],t.inputs['Vector'])
    r=n.new('ShaderNodeValToRGB');e=r.color_ramp.elements;e[0].position=.35;e[0].color=hexc(c2);e[1].position=.62;e[1].color=hexc(c1)
    x=r.color_ramp.elements.new(.70);x.color=hexc(c1)
    y=r.color_ramp.elements.new(.715);y.color=(.85,.97,.95,1)if foam else hexc(c1)
    l.new(t.outputs[0],r.inputs[0]);l.new(r.outputs[0],p.inputs['Base Color'])
    b=n.new('ShaderNodeBump');b.inputs['Strength'].default_value=bump;b.inputs['Distance'].default_value=.08;l.new(t.outputs[0],b.inputs['Height']);l.new(b.outputs[0],p.inputs['Normal'])
    p.inputs['Roughness'].default_value=rough;return m
STONE=dict(kind='tas',rough=.85,bump=.35,scale=5);WOOD=dict(kind='ahsap',rough=.7,bump=.2,scale=9);PLA=dict(kind='siva',rough=.9,bump=.12,scale=7)
LEAF=dict(kind='yaprak',rough=.8,bump=.5,scale=5,grain=.3);MET=dict(kind='metal',rough=.32,bump=.05,scale=8,metal=.85);GLOW=dict(kind='isik',glow=6);GRASS=dict(kind='cim',rough=.95,bump=.4,scale=4,grain=.25)
ROCK=dict(kind='kaya',rough=.9,bump=.6,scale=2.2,grain=.3);WOOL=dict(kind='yun',rough=.95,bump=.9,scale=26,sheen=.6,grain=.18);SNOW=dict(kind='kar',rough=.6,bump=.12,scale=3,grain=.04);ROOF=dict(kind='cati',rough=.7,bump=.2,scale=8)
class B: # aynı malzemeli parçaları tek örgüde toplar
    def __init__(s,m,bev):s.v=[];s.f=[];s.c=[];s.m=m;s.bev=bev;s.sm=[]
def put(vs,fs,col,m,bev=.02,smooth=False,M=None):
    mm=m if isinstance(m,bpy.types.Material) else mat(**m)
    b=_b.setdefault((mm.name,round(bev,3)),B(mm,bev));o=len(b.v)
    if M is not None:vs=[M@Vector(v) for v in vs]
    b.v+=[tuple(v) for v in vs];b.f+=[tuple(i+o for i in f) for f in fs]
    c=hexc(col) if isinstance(col,str) else col
    b.c+=[c]*len(fs);b.sm+=[smooth]*len(fs)
def TR(loc=(0,0,0),rot=(0,0,0),s=1):
    s=(s,)*3 if not hasattr(s,'__len__') else s
    return Matrix.LocRotScale(Vector(loc),Euler([math.radians(a) for a in rot]),Vector(s))
G=[Matrix.Identity(4)]
class at: # yerel eksen: with at(TR(...)):
    def __init__(s,M):s.M=M
    def __enter__(s):G.append(G[-1]@s.M)
    def __exit__(s,*a):G.pop()
def box(x,y,z,w,d,h,col,m=STONE,bev=.02,rot=(0,0,0),j=.04):
    """x,y merkez; z taban"""
    c=hexc(col) if isinstance(col,str) else col
    vs=[(sx*w/2,sy*d/2,sz*h) for sz in(0,1) for sx,sy in((-1,-1),(1,-1),(1,1),(-1,1))]
    put(vs,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],jit(c,j) if j else c,m,min(bev,.3*min(w,d,h)) if bev else 0,False,G[-1]@TR((x,y,z),rot))
def cyl(x,y,z,r,h,col,m=STONE,r2=None,n=20,bev=.015,rot=(0,0,0),j=.04,smooth=True):
    r2=r if r2 is None else r2;c=hexc(col) if isinstance(col,str) else col;c=jit(c,j) if j else c;M=G[-1]@TR((x,y,z),rot)
    a=[(math.cos(2*math.pi*i/n),math.sin(2*math.pi*i/n)) for i in range(n)]
    vs=[(r*p,r*q,0) for p,q in a]+[(max(r2,1e-4)*p,max(r2,1e-4)*q,h) for p,q in a]
    put(vs,[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)],c,m,0,smooth,M);put(vs,[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))],c,m,0,False,M)
def lathe(x,y,z,prof,col,m=STONE,n=24,rot=(0,0,0),j=.04):
    c=hexc(col) if isinstance(col,str) else col;c=jit(c,j) if j else c
    vs=[(r*math.cos(2*math.pi*i/n),r*math.sin(2*math.pi*i/n),h) for r,h in prof for i in range(n)]
    put(vs,[(k*n+i,k*n+(i+1)%n,(k+1)*n+(i+1)%n,(k+1)*n+i) for k in range(len(prof)-1) for i in range(n)],c,m,0,True,G[-1]@TR((x,y,z),rot))
_ico={}
def ico(d):
    if d not in _ico:
        import bmesh
        b=bmesh.new();bmesh.ops.create_icosphere(b,subdivisions=d,radius=1);b.verts.ensure_lookup_table()
        _ico[d]=([tuple(v.co) for v in b.verts],[tuple(v.index for v in f.verts) for f in b.faces]);b.free()
    return _ico[d]
def sph(x,y,z,s,col,m=PLA,d=3,rot=(0,0,0),j=.04,rough=0,f=1.6,smooth=True,seed=None):
    vs,fs=ico(d);c=hexc(col) if isinstance(col,str) else col;s=(s,)*3 if not hasattr(s,'__len__') else s
    if rough:
        o=Vector((R.random()*99,R.random()*99,R.random()*9)) if seed is None else Vector((seed,seed*2.1,3))
        vs=[tuple(Vector(v)*(1+rough*noise.noise(Vector(v)*f+o)*1.6)) for v in vs]
    put(vs,fs,jit(c,j) if j else c,m,0,smooth,G[-1]@TR((x,y,z),rot,s))
def rock(x,y,z,s,col='#8d8478',m=ROCK,rough=.35):sph(x,y,z,s,col,m,2,(R.uniform(0,360),R.uniform(0,40),R.uniform(0,360)),rough=rough,smooth=False)
def tube(pts,r,col,m=WOOD,n=8,j=.03,closed=False):
    P=[Vector(p) for p in pts];c=hexc(col) if isinstance(col,str) else col;vs=[];K=len(P)
    for i,p in enumerate(P):
        t=(P[(i+1)%K]-P[i-1]) if closed else (P[min(i+1,K-1)]-P[max(i-1,0)]);t.normalize()
        u=t.cross(Vector((0,0,1)));u=u.normalized() if u.length>.05 else Vector((1,0,0));w=u.cross(t);rr=r[i] if hasattr(r,'__len__') else r
        vs+=[p+(u*math.cos(2*math.pi*k/n)+w*math.sin(2*math.pi*k/n))*rr for k in range(n)]
    fs=[(i*n+k,i*n+(k+1)%n,((i+1)%K)*n+(k+1)%n,((i+1)%K)*n+k) for i in range(K if closed else K-1) for k in range(n)]
    if not closed:fs+=[tuple(range(n-1,-1,-1)),tuple(range((K-1)*n,K*n))]
    put(vs,fs,jit(c,j) if j else c,m,0,True,G[-1])
def arc(a,b,sag=.3,n=14):
    a,b=Vector(a),Vector(b);return[a.lerp(b,i/n)+Vector((0,0,-sag*4*(i/n)*(1-i/n))) for i in range(n+1)]
def ring(x,y,z,Rr,r,col,m=WOOD,rot=(90,0,0),n=28):
    with at(TR((x,y,z),rot)):tube([(Rr*math.cos(2*math.pi*i/n),Rr*math.sin(2*math.pi*i/n),0) for i in range(n)],r,col,m,closed=True)
def prism(x,y,z,w,d,h,col,m=PLA,rot=0):
    vs=[(-w/2,-d/2,0),(w/2,-d/2,0),(0,-d/2,h),(-w/2,d/2,0),(w/2,d/2,0),(0,d/2,h)]
    put(vs,[(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)],col,m,0,False,G[-1]@TR((x,y,z),(0,0,rot)))
def window(x,y,z,w,h,face,lit=True,frame='#7a4a2e',shut=None,pane=None,arch=False):
    """face: 's' (-y) ya da 'e' (+x)"""
    with at(TR((x,y,z),(0,0,0 if face=='s' else 90))):
        box(0,-.01,0,w+.07,.05,h+.07,frame,WOOD,.008)
        box(0,-.035,.035,w,.02,h,pane or('#ffb545' if lit else '#33506b'),GLOW if lit else dict(kind='cam',rough=.15,bump=0),0,j=.12)
        if lit is True or lit is False:
            box(0,-.05,.035,.018,.02,h,frame,WOOD,0);box(0,-.05,.035+h*.5,w,.02,.018,frame,WOOD,0)
        box(0,-.05,-.035,w+.14,.1,.035,frame,WOOD,.008)
        if shut:
            for s in(-1,1):box(s*(w/2+.035+w*.24),-.03,.0,w*.45,.03,h+.06,shut,WOOD,.006)
def door(x,y,z,w,h,face,col='#8a3b2a',frame='#e8dcc4'):
    with at(TR((x,y,z),(0,0,0 if face=='s' else 90))):
        box(0,-.01,0,w+.1,.06,h+.06,frame,STONE,.01)
        for i in range(4):box((i-1.5)*w/4,-.045,.0,w/4-.008,.03,h,col,WOOD,.004,j=.1)
        sph(w*.3,-.08,h*.48,.018,'#e0b050',MET,1);box(0,-.13,-.05,w+.2,.2,.05,'#b9ad98',STONE,.01)
def gable(x,y,z,w,d,h,col,axis='x',over=.09,snow=0,rowh=.11,gcol='#e8dcc4'):
    """kiremitli beşik çatı; axis: mahya yönü"""
    c=hexc(col)
    with at(TR((x,y,z),(0,0,0 if axis=='x' else 90))):
        if axis!='x':w,d=d,w
        prism(0,0,0,d,w-.02,h,hexc(gcol),PLA,90)
        L=math.hypot(d/2+over,h*(d/2+over)/(d/2));ang=math.degrees(math.atan2(h,d/2));n=max(3,int(L/rowh));W=w+2*over;k=max(3,int(W/.12))
        for s in(-1,1):
            with at(TR((0,0,h+.02),(0,0,0 if s<0 else 180))@TR(rot=(ang,0,0))):
                box(0,-L/2,-.03,W,L,.035,'#6d4a35',WOOD,0)
                for i in range(n):
                    for q in range(k):
                        if snow>=.9:continue
                        box(-W/2+(q+.5)*W/k+(.02 if i%2 else -.02),-(i+.5)*L/n,.0+.006*R.random(),W/k-.006,L/n*1.35,.035,c if R.random()>=snow else hexc('#f2f8fd'),ROOF,.006,(3,0,0),.16)
                if snow>=.9:box(0,-L/2-.0,.02,W+.03,L+.05,.06,'#eef5fb',SNOW,.025,j=0)
        tube([(-W/2,0,h+.05),(W/2,0,h+.05)],.035,tuple(v*.8 for v in c[:3])+(1,) if snow<.9 else'#eef5fb',ROOF if snow<.9 else SNOW)
def chimney(x,y,z,h=.4,col='#a5654a',smoke=0):
    for i in range(int(h/.07)):box(x,y,z+i*.07,.15,.15,.066,col,STONE,.006,j=.14)
    box(x,y,z+int(h/.07)*.07,.2,.2,.04,'#6b5b50',STONE,.008)
    for i in range(smoke):sph(x+.05*i+.03*i*i,y+.03*i,z+h+.16+.2*i,.08+.045*i,'#ffffff',dict(kind='duman',rough=1,bump=0,grain=0),2,rough=.2,j=0)
def house(x,y,z,w=1,d=.9,h=.9,wall='#f1e3c8',roof='#c4532f',axis='x',rot=0,lit=.6,shut=None,dcol='#8a3b2a',dface='s',snow=0,beams=None,chim=True,smoke=0,rh=None,base='#9b9184'):
    with at(TR((x,y,z),(0,0,rot))):
        box(0,0,0,w+.06,d+.06,.12,base,STONE,.015)
        box(0,0,.1,w,d,h-.1,wall,PLA,.012)
        gable(0,0,h,w,d,rh or .55*min(w,d)+.1,roof,axis,snow=snow,gcol=wall)
        if beams:
            for s in(-1,1):
                for zz in(.1,h-.07):box(0,-d/2-.012,zz,w+.03,.03,.06,beams,WOOD,.005)
                box(s*(w/2-.03),-d/2-.012,.1,.06,.03,h-.1,beams,WOOD,.005);box(w/2+.012,s*(d/2-.03),.1,.03,.06,h-.1,beams,WOOD,.005)
            box(w/2+.012,0,h-.07,.03,d+.03,.06,beams,WOOD,.005);box(w/2+.012,0,.1,.03,d+.03,.06,beams,WOOD,.005)
        fl=max(1,round(h/.75));fh=(h-.1)/fl;ww=.17;wh=.26
        for f in range(fl):
            zz=.1+f*fh+fh*.34
            for face,L,off in(('s',w,-d/2),('e',d,w/2)):
                n=max(1,int(L/.42));
                for i in range(n):
                    p=(i+.5)*L/n-L/2
                    if f==0 and face==dface and i==n//2:
                        door(*((p,off,.1) if face=='s' else(off,p,.1)),.24,.46,face,dcol);continue
                    window(*((p,off,zz) if face=='s' else(off,p,zz)),ww,wh,face,R.random()<lit,shut=shut)
        if chim:chimney(w*.28,d*.18,h+.18,.5,smoke=smoke)
def tree(x,y,z,s=1,col='#5c9a45',kind='yuvarlak',trunk='#6b4a33',snow=False):
    c=hexc(col)
    if kind=='cam':
        cyl(x,y,z,.05*s,.3*s,trunk,WOOD,n=8)
        for i in range(4):
            r=(.36-.075*i)*s;cyl(x,y,z+(.2+.23*i)*s,r,.36*s,c,LEAF,r*.18,9,rot=(0,0,R.uniform(0,40)),j=.12,smooth=False)
            if snow:cyl(x,y,z+(.29+.23*i)*s,r*.74,.29*s,'#f2f8fd',SNOW,r*.16,9,rot=(0,0,R.uniform(0,40)),j=0,smooth=False)
    elif kind=='selvi':
        cyl(x,y,z,.04*s,.2*s,trunk,WOOD,n=8);lathe(x,y,z+.12*s,[(.02*s,0),(.13*s,.2*s),(.15*s,.5*s),(.1*s,1*s),(.01,1.35*s)],c,LEAF,10,j=.1)
    else:
        tube([(x,y,z),(x+.03*s,y,z+.25*s),(x,y+.02*s,z+.5*s)],[.07*s,.05*s,.04*s],trunk,WOOD)
        for i in range(7):
            a=R.uniform(0,6.28);q=.2*s*R.random()**.5 if i else 0
            sph(x+q*math.cos(a),y+q*math.sin(a),z+(.58+.26*R.random())*s,R.uniform(.17,.26)*s,c,LEAF,2,rough=.28,f=2.2,j=.2,smooth=False)
def bush(x,y,z,s=.15,col='#5c9a45',fl=None):
    for i in range(3):sph(x+R.uniform(-s,s)*.6,y+R.uniform(-s,s)*.6,z+s*.35,s*R.uniform(.5,.8),col,LEAF,2,rough=.3,j=.18,smooth=False)
    if fl:
        for i in range(7):
            a=R.uniform(0,6.28);sph(x+s*.8*math.cos(a),y+s*.8*math.sin(a)*.9,z+s*R.uniform(.4,.95),s*.13,fl,PLA,1)
def person(x,y,z,s=1,coat='#d5493a',hat=None,skin='#e8b48c',rot=0,scarf=None,hair='#4a2f22',arm=None):
    with at(TR((x,y,z),(0,0,rot),s)):
        for q in(-1,1):cyl(q*.035,0,0,.028,.12,'#3b3140',PLA,n=8);sph(q*.035,-.015,.02,(.035,.05,.025),'#33262a',PLA,2)
        lathe(0,0,.08,[(.11,0),(.115,.04),(.085,.17),(.055,.23),(.02,.25)],coat,dict(kind='kumas',rough=.95,bump=.2,scale=30,sheen=.4),14)
        for q in(-1,1):
            e=arm if arm and q==1 else(q*.13,-.03,.17);tube([(q*.06,0,.29),(q*.11,-.01,.24),e],.024,coat,dict(kind='kumas',rough=.95,bump=.2,scale=30,sheen=.4),7);sph(*e,.026,skin,PLA,1)
        sph(0,0,.4,.082,skin,PLA,3);sph(0,.018,.415,(.088,.085,.082),hair,PLA,2)
        for q in(-1,1):sph(q*.03,-.079,.4,.011,'#1c1616',PLA,1)
        if scarf:ring(0,0,.325,.058,.024,scarf,WOOL,(0,0,0),14)
        if hat:cyl(0,0,.45,.13,.015,hat,PLA,n=18);lathe(0,0,.46,[(.082,0),(.078,.07),(.05,.1),(0,.105)],hat,PLA,16)
def wheel(x,y,z,r,w,face='s',col='#8a5a36',paddles=12,spokes=6,m=WOOD):
    with at(TR((x,y,z),(0,0,0 if face=='s' else 90))):
        for s in(-1,1):
            ring(0,s*w/2,0,r,r*.055,col,m)
            for i in range(spokes):
                a=2*math.pi*i/spokes;tube([(0,s*w/2,0),(r*math.cos(a),s*w/2,r*math.sin(a))],r*.035,col,m,6)
        for i in range(paddles):
            a=360*i/paddles;b=math.radians(a)
            with at(TR((r*math.cos(b),0,r*math.sin(b)),(0,-a,0))):box(0,0,-r*.02,r*.28,w,r*.04,col,m,.005,j=.12)
        tube([(0,-w*.8,0),(0,w*.8,0)],r*.09,'#5b3d29',m)
def bag(x,y,z,s=.14,col='#d9c39a'):sph(x,y,z+s*.75,(s,s*.8,s*.85),col,dict(kind='cuval',rough=1,bump=.5,scale=40),2,rough=.12);cyl(x,y,z+s*1.45,s*.3,s*.25,col,n=8,r2=s*.4)
def crate(x,y,z,s=.22,col='#a87545',rot=0):
    with at(TR((x,y,z),(0,0,rot))):
        box(0,0,0,s*.94,s*.94,s*.96,col,WOOD,.004)
        for a in(-1,1):
            for zz in(0,s*.82):
                box(0,a*s*.48,zz,s,.02,s*.18,'#8a5a36',WOOD,.004);box(a*s*.48,0,zz,.02,s,s*.18,'#8a5a36',WOOD,.004)
def barrel(x,y,z,r=.1,h=.26,col='#a06a3c'):
    lathe(x,y,z,[(0,0),(r*.8,0),(r,h*.5),(r*.8,h),(0,h)],col,WOOD,14)
    for q in(.18,.82):ring(x,y,z+h*q,r*.92,.01,'#4c4c52',MET,(0,0,0),18)
def lamp(x,y,z,h=.7,col='#ffc766',post='#3c3a44',pw=14):
    cyl(x,y,z,.022,h,post,MET,n=8);cyl(x,y,z,.05,.05,post,MET,n=10);sph(x,y,z+h+.05,.055,col,GLOW,2,j=0);cyl(x,y,z+h+.1,.075,.05,post,MET,.01,8)
    if pw:light(G[-1]@Vector((x,y,z+h+.05)),pw,col,.06)
def light(p,w,col='#ffc27a',r=.1):
    d=bpy.data.lights.new('l','POINT');d.energy=w;d.color=hexc(col)[:3];d.shadow_soft_size=r;o=bpy.data.objects.new('l',d);o.location=p;bpy.context.collection.objects.link(o)
def area(p,to,w,size,col='#ffffff'):
    d=bpy.data.lights.new('a','AREA');d.energy=w;d.size=size;d.color=hexc(col)[:3];o=bpy.data.objects.new('a',d);o.location=p;o.rotation_euler=(Vector(to)-Vector(p)).to_track_quat('-Z','Y').to_euler();o.visible_camera=False;bpy.context.collection.objects.link(o)
def spot(p,to,w,deg=20,col='#fff0d0',blend=.4,r=.05):
    d=bpy.data.lights.new('s','SPOT');d.energy=w;d.spot_size=math.radians(deg);d.spot_blend=blend;d.color=hexc(col)[:3];d.shadow_soft_size=r;o=bpy.data.objects.new('s',d);o.location=p;o.rotation_euler=(Vector(to)-Vector(p)).to_track_quat('-Z','Y').to_euler();bpy.context.collection.objects.link(o)
def sun(e=4,rot=(50,0,35),col='#ffe2bd',ang=2):
    d=bpy.data.lights.new('g','SUN');d.energy=e;d.angle=math.radians(ang);d.color=hexc(col)[:3];o=bpy.data.objects.new('g',d);o.rotation_euler=[math.radians(a) for a in rot];bpy.context.collection.objects.link(o)
def slab(x,y,z,r,h,top,side,m=GRASS,n=64,wob=.06,seed=3,f=1.4):
    """dalgalı kenarlı ada tabanı: üst yüz + kaya etek"""
    a=[2*math.pi*i/n for i in range(n)];q=[r*(1+wob*2*noise.noise(Vector((math.cos(t)*f+seed,math.sin(t)*f,seed)))) for t in a]
    lev=[(1,0),(1.0,-.08),(.97,-.12),(.93,-.35*h),(.8,-.65*h),(.55,-.9*h),(.25,-1.0*h)]
    P=lambda k,i:(x+q[i]*lev[k][0]*math.cos(a[i])*(1+(.06*noise.noise(Vector((i*.6,k*2.1,seed)))if k>2 else 0)),y+q[i]*lev[k][0]*math.sin(a[i]),z+lev[k][1]+(.12*noise.noise(Vector((i*.4,k*3,seed))) if k>2 else 0))
    put([P(0,i) for i in range(n)],[tuple(range(n))],top,m,0,False,G[-1]);put([P(k,i) for k in(0,1,2) for i in range(n)],[(k*n+n+i,k*n+n+(i+1)%n,k*n+(i+1)%n,k*n+i) for k in(0,1) for i in range(n)],top,m,0,True,G[-1])
    put([P(k,i) for k in range(2,7) for i in range(n)],[(k*n+n+i,k*n+n+(i+1)%n,k*n+(i+1)%n,k*n+i) for k in range(4) for i in range(n)]+[tuple(4*n+i for i in range(n-1,-1,-1))],side,ROCK,0,False,G[-1])
def flush():
    for (nm,bev),b in _b.items():
        me=bpy.data.meshes.new(nm);me.from_pydata(b.v,[],b.f);me.materials.append(b.m)
        at_=me.attributes.new('Col','FLOAT_COLOR','CORNER');cols=[]
        for f,c in zip(b.f,b.c):cols+=list(c)*len(f)
        at_.data.foreach_set('color',cols);me.polygons.foreach_set('use_smooth',b.sm);me.update()
        o=bpy.data.objects.new(nm,me);bpy.context.collection.objects.link(o)
        if bev>0:
            md=o.modifiers.new('b','BEVEL');md.width=bev;md.segments=2;md.limit_method='ANGLE';md.use_clamp_overlap=True
    _b.clear()
def shoot(path,cam,to,scale=None,lens=70,res=(960,1200),spp=96,sky=('#bfe3ea','#f6e3c8'),amb=.7,ambc=None,expo=0,look='AgX - Medium High Contrast',shift=0):
    flush();s=bpy.context.scene;c=bpy.data.cameras.new('c');o=bpy.data.objects.new('c',c);bpy.context.collection.objects.link(o);s.camera=o
    o.location=cam;o.rotation_euler=(Vector(to)-Vector(cam)).to_track_quat('-Z','Y').to_euler();c.clip_end=500;c.shift_y=shift
    if scale:c.type='ORTHO';c.ortho_scale=scale
    else:c.lens=lens
    w=bpy.data.worlds.new('w');s.world=w;w.use_nodes=True;n=w.node_tree.nodes;l=w.node_tree.links;bg=n['Background']
    bg.inputs[0].default_value=hexc(ambc or sky[0]);bg.inputs[1].default_value=amb
    s.render.film_transparent=True;s.render.engine='CYCLES';s.cycles.samples=spp;s.cycles.use_denoising=True;s.cycles.use_adaptive_sampling=True;s.cycles.adaptive_threshold=.03;s.cycles.max_bounces=6;s.cycles.sample_clamp_indirect=4
    s.render.resolution_x,s.render.resolution_y=res;s.view_settings.view_transform='AgX';s.view_settings.look=look;s.view_settings.exposure=expo
    s.render.image_settings.file_format='PNG';s.render.image_settings.color_mode='RGBA';s.render.filepath='/tmp/r.png' if not path else path+'.png';bpy.ops.render.render(write_still=True)
    from PIL import Image,ImageFilter,ImageChops
    im=Image.open(s.render.filepath).convert('RGBA');W,H=im.size;im.save(path+'_a.webp',quality=92);a,b=[tuple(int(k[i:i+2],16) for i in(1,3,5)) for k in sky]
    g=Image.new('RGB',(1,H));g.putdata([tuple(round(a[i]+(b[i]-a[i])*y/H) for i in range(3)) for y in range(H)]);g=g.resize((W,H));g.paste(im,(0,0),im)
    sm=g.resize((W//4,H//4)).point(lambda v:max(0,v-205)*3).filter(ImageFilter.GaussianBlur(9)).resize((W,H)).point(lambda v:int(v*.32));g=ImageChops.screen(g,sm)
    g.save(path+'.jpg',quality=90);import os;os.remove(s.render.filepath)
