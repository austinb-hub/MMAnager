import bpy,sys,math,json,numpy as np
from mathutils import Vector,Matrix
from bpy_extras.object_utils import world_to_camera_view
MODE,W,H,SPP,OUT=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),int(sys.argv[4]),sys.argv[5]
T='/home/claude/bl/';R='/home/claude/r3d/'
bpy.ops.wm.read_factory_settings(use_empty=True);S=bpy.context.scene;C=S.collection
def lin(h):
    c=[int(h[i:i+2],16)/255 for i in (0,2,4)];return tuple(x/12.92 if x<.04045 else ((x+.055)/1.055)**2.4 for x in c)+(1,)
MC={}
def mat(h,ro=.6,me=0,no=0,sc=8,bump=0,tr=0,em=0,img=None,stretch=None):
    k=(h,ro,me,no,sc,bump,tr,em,img,stretch)
    if k in MC:return MC[k]
    m=bpy.data.materials.new('m%d'%len(MC));m.use_nodes=True;N=m.node_tree.nodes;L=m.node_tree.links;B=N.get('Principled BSDF')
    B.inputs['Base Color'].default_value=lin(h);B.inputs['Roughness'].default_value=ro;B.inputs['Metallic'].default_value=me
    if tr:B.inputs['Transmission Weight'].default_value=tr
    if img:
        t=N.new('ShaderNodeTexImage');t.image=bpy.data.images.load(T+img,check_existing=True);L.new(t.outputs[0],B.inputs['Base Color'])
        if em:L.new(t.outputs[0],B.inputs['Emission Color']);B.inputs['Emission Strength'].default_value=em
    elif em:B.inputs['Emission Color'].default_value=lin(h);B.inputs['Emission Strength'].default_value=em
    if no:
        tc=N.new('ShaderNodeTexCoord');mp=N.new('ShaderNodeMapping');n=N.new('ShaderNodeTexNoise');n.inputs['Scale'].default_value=sc;n.inputs['Detail'].default_value=8
        if stretch:mp.inputs['Scale'].default_value=stretch
        L.new(tc.outputs['Object'],mp.inputs[0]);L.new(mp.outputs[0],n.inputs['Vector'])
        r=N.new('ShaderNodeValToRGB');c=lin(h);r.color_ramp.elements[0].position=.32;r.color_ramp.elements[1].position=.68;r.color_ramp.elements[0].color=tuple(x*(1-no) for x in c[:3])+(1,);r.color_ramp.elements[1].color=tuple(min(1,x*(1+no*.8)) for x in c[:3])+(1,)
        L.new(n.outputs['Fac'] if 'Fac' in n.outputs else n.outputs[0],r.inputs[0]);L.new(r.outputs[0],B.inputs['Base Color'])
        if bump:
            b=N.new('ShaderNodeBump');b.inputs['Strength'].default_value=bump;b.inputs['Distance'].default_value=.01;L.new(n.outputs[0],b.inputs['Height']);L.new(b.outputs[0],B.inputs['Normal'])
    MC[k]=m;return m
def add(o,m,bev=0,smooth=False):
    if o.name not in C.objects:C.objects.link(o)
    if m:o.data.materials.append(m)
    if bev:
        b=o.modifiers.new('b','BEVEL');b.width=bev;b.segments=3;b.limit_method='ANGLE'
    if smooth or bev:
        for p in o.data.polygons:p.use_smooth=True
        if bev:
            w=o.modifiers.new('w','WEIGHTED_NORMAL')
    return o
import bmesh
def prim(f,m,loc=(0,0,0),rot=(0,0,0),scl=(1,1,1),bev=0,smooth=False,par=None):
    me=bpy.data.meshes.new('x');b=bmesh.new();f(b);b.to_mesh(me);b.free();o=bpy.data.objects.new('x',me);o.location=loc;o.rotation_euler=[math.radians(a) for a in rot];o.scale=scl
    if par:o.parent=par
    return add(o,m,bev,smooth)
def box(l,s,m,rot=(0,0,0),bev=.004,par=None):
    def f(b):
        bmesh.ops.create_cube(b,size=1);bmesh.ops.scale(b,vec=s,verts=b.verts)
    return prim(f,m,l,rot,(1,1,1),bev,par=par)
def cyl(l,r,h,m,rot=(0,0,0),bev=.003,r2=None,par=None,seg=48):
    return prim(lambda b:bmesh.ops.create_cone(b,cap_ends=True,segments=seg,radius1=r,radius2=r if r2 is None else r2,depth=h),m,l,rot,(1,1,1),bev,par=par)
def sph(l,s,m,rot=(0,0,0),par=None):return prim(lambda b:bmesh.ops.create_uvsphere(b,u_segments=48,v_segments=24,radius=1),m,l,rot,s,0,True,par)
def tor(l,r,q,m,rot=(0,0,0),par=None):
    bpy.ops.mesh.primitive_torus_add(location=l,major_radius=r,minor_radius=q,major_segments=48,rotation=[math.radians(a) for a in rot]);o=bpy.context.object;o.data.materials.append(m)
    for p in o.data.polygons:p.use_smooth=True
    if par:o.parent=par
    return o
def pic(l,w,h,img,rot=(90,0,0),em=0,ro=.75,par=None):
    me=bpy.data.meshes.new('p');me.from_pydata([(-w/2,-h/2,0),(w/2,-h/2,0),(w/2,h/2,0),(-w/2,h/2,0)],[],[(0,1,2,3)]);u=me.uv_layers.new();
    for i,c in enumerate([(0,0),(1,0),(1,1),(0,1)]):u.data[i].uv=c
    o=bpy.data.objects.new('p',me);o.location=l;o.rotation_euler=[math.radians(a) for a in rot]
    if par:o.parent=par
    return add(o,mat('ffffff',ro,img=img,em=em))
def tube(pts,r,m,par=None):
    c=bpy.data.curves.new('c','CURVE');c.dimensions='3D';c.bevel_depth=r;c.bevel_resolution=6;s=c.splines.new('NURBS');s.points.add(len(pts)-1);s.use_endpoint_u=True;s.order_u=min(4,len(pts))
    for p,q in zip(s.points,pts):p.co=(*q,1)
    o=bpy.data.objects.new('c',c);C.objects.link(o);c.materials.append(m)
    if par:o.parent=par
    return o
def empty(l,rz=0):
    e=bpy.data.objects.new('e',None);C.objects.link(e);e.location=l;e.rotation_euler=(0,0,math.radians(rz));return e
def person(n,loc,rz=0):
    d=np.load(R+n+'.npz');v=d['v'];v=np.stack([v[:,0],-v[:,2],v[:,1]],1);f=d['f'];me=bpy.data.meshes.new(n);me.from_pydata(v.tolist(),[],f.tolist());a=me.color_attributes.new('Col','FLOAT_COLOR','POINT');a.data.foreach_set('color',np.hstack([d['c'],np.ones((len(v),1))]).astype(np.float32).ravel())
    m=bpy.data.materials.get('skin')
    if not m:
        m=bpy.data.materials.new('skin');m.use_nodes=True;N=m.node_tree.nodes;L=m.node_tree.links;B=N['Principled BSDF'];q=N.new('ShaderNodeVertexColor');q.layer_name='Col';L.new(q.outputs[0],B.inputs['Base Color']);B.inputs['Roughness'].default_value=.42;B.inputs['Subsurface Weight'].default_value=.12;B.inputs['Subsurface Radius'].default_value=(.02,.007,.004)
    me.materials.append(m);[setattr(p,'use_smooth',True) for p in me.polygons];o=bpy.data.objects.new(n,me);o.location=loc;o.rotation_euler=(0,0,math.radians(rz));C.objects.link(o);o.pass_index=5;return o
def area(l,to,sx,sy,p,h):
    a=bpy.data.lights.new('a','AREA');a.shape='RECTANGLE';a.size=sx;a.size_y=sy;a.energy=p;a.color=lin(h)[:3];o=bpy.data.objects.new('a',a);o.location=l;o.rotation_euler=(Vector(to)-Vector(l)).to_track_quat('-Z','Y').to_euler();C.objects.link(o);return o
def bag(l,m='7a2a22'):
    cyl(l,.17,1.05,mat(m,.45,no=.25,sc=5,bump=.15),bev=.03);cyl((l[0],l[1],l[2]+.40),.174,.05,mat('1c1c20',.6));cyl((l[0],l[1],l[2]-.40),.174,.05,mat('1c1c20',.6))
    for i in range(3):
        a=i*2.09;tube([(l[0]+.15*math.cos(a),l[1]+.15*math.sin(a),l[2]+.52),(l[0],l[1],l[2]+.95)],.006,mat('9a9a9a',.3,1))
    tube([(l[0],l[1],l[2]+.95),(l[0],l[1],3.4)],.008,mat('9a9a9a',.3,1))
def gym(oy=0):
    box((0,4+oy,-.05),(14,9,.1),mat('2e3d4a',.7,no=.18,sc=3),bev=0)
    for i in range(-3,4):box((i*1.6,4+oy,.004),(.012,9,.006),mat('151b22',.9),bev=0)
    pic((0,7.2+oy,1.9),10.2,3.82,'t_wall.png')
    box((0,7.15+oy,.16),(14,.06,.36),mat('20262c',.7),bev=0)
    for x in (-3,0,3):
        o=box((x,4.6+oy,3.35),(1.5,.12,.05),mat('e8f4ff',.5,em=16),bev=0)
    for x in(-2.6,2.7,3.6):bag((x,5.6+oy,1.25),'2b2b30' if x>3 else '7a2a22')
    # bench and dumbbells
    box((-1.4,6.4+oy,.45),(1.1,.3,.07),mat('8a1f1a',.5));[box((-1.4+s*.45,6.4+oy,.21),(.05,.26,.42),mat('1c1c20',.5)) for s in(-1,1)]
    for i in range(4):
        for s in(-1,1):cyl((1.0+i*.34,6.7+oy,.1+0),.09,.09,mat('26282c',.5),rot=(0,90,0)) if s>0 else cyl((1.2+i*.34,6.7+oy,.1),.09,.09,mat('26282c',.5),rot=(0,90,0))
LAB={}
def desk():
    wood=mat('6d3f22',.48,no=.55,sc=3.2,bump=.12,stretch=(1.2,14,14))
    box((0,.36,.735),(2.3,1.02,.05),wood,bev=.008)
    box((0,-.13,.62),(2.2,.03,.2),mat('54301a',.6,no=.4,sc=3,stretch=(1.2,14,14)))
    # office wall with window
    pl=mat('5b6a62',.85,no=.12,sc=5);wn=mat('2f3a37',.6)
    X0,X1,Z0,Z1=-.56,.60,1.10,1.98;Y=1.02
    box((-1.78,Y,1.5),(2.44,.08,3),pl,bev=0);box((1.8,Y,1.5),(2.4,.08,3),pl,bev=0);box((.02,Y,.55),(1.17,.08,1.1),pl,bev=0);box((.02,Y,2.5),(1.17,.08,1.04),pl,bev=0)
    for x in(X0,X1):box((x,Y-.03,(Z0+Z1)/2),(.045,.09,Z1-Z0+.05),wn)
    for z in(Z0,Z1):box((.02,Y-.03,z),(X1-X0+.05,.1,.045),wn)
    # calendar, poster, corkboard
    pic((-.90,.975,1.56),.44,.545,'t_cal.png',rot=(90,0,1.5));cyl((-.90,.968,1.822),.009,.012,mat('c9a227',.3,1),rot=(90,0,0))
    box((.98,.972,1.575),(.60,.02,.50),mat('5a3a1e',.6));box((.98,.965,1.575),(.555,.02,.455),mat('b08552',.9,no=.35,sc=60,bump=.2),bev=0)
    for i,(x,z,r) in enumerate([(.80,1.60,-4),(.985,1.585,3),(1.165,1.61,-2)]):
        pic((x,.948-.002*i,z),.165,.198,f't_team{i}.png',rot=(90,r,0));sph((x,.945,z+.088),(.009,.009,.009),mat('c4302b',.3))
    # lamp
    lm=mat('2b5a4c',.35,.2);cyl((-.86,.70,.775),.095,.03,lm,bev=.01);tube([(-.86,.70,.78),(-.90,.76,1.05),(-.92,.74,1.26),(-.80,.62,1.33),(-.70,.55,1.27)],.011,mat('b89a4a',.3,1))
    sh=empty((-.66,.52,1.235));sh.rotation_euler=(math.radians(-24),math.radians(-30),0)
    o=prim(lambda b:bmesh.ops.create_cone(b,cap_ends=False,segments=64,radius1=.115,radius2=.036,depth=.13),lm,(0,0,0),par=sh,smooth=True);o.modifiers.new('s','SOLIDIFY').thickness=.004
    cyl((0,0,.075),.038,.03,lm,par=sh);sph((0,0,-.015),(.033,.033,.038),mat('ffd9a0',.5,em=26),par=sh)
    l=bpy.data.lights.new('l','SPOT');l.energy=46;l.color=(1,.66,.36);l.spot_size=math.radians(128);l.spot_blend=.7;l.shadow_soft_size=.05;q=bpy.data.objects.new('l',l);q.parent=sh;q.location=(0,0,-.05);C.objects.link(q)
    # phone
    P=empty((-.43,.50,.76),14);bk=mat('1f2226',.32);box((0,0,.03),(.21,.22,.05),bk,rot=(7,0,0),bev=.014,par=P)
    box((-.068,0,.075),(.05,.235,.03),bk,rot=(7,0,0),bev=.014,par=P);[box((-.068,s*.092,.062),(.058,.055,.045),bk,rot=(7,0,0),bev=.016,par=P) for s in(-1,1)]
    for i in range(3):
        for j in range(4):box((.008+i*.03,-.062+j*.027,.058+(-.062+j*.027)*.12),(.022,.018,.008),mat('d9d4c6',.5),rot=(7,0,0),bev=.003,par=P)
    box((.04,.065,.066),(.085,.032,.006),mat('8fae86',.4,em=.8),rot=(7,0,0),par=P);sph((.09,.092,.07),(.008,.008,.006),mat('ff3b22',.3,em=22),par=P)
    tube([(-.09,-.12,.03),(-.15,-.16,.012),(-.19,-.10,.012),(-.20,.02,.012),(-.15,.10,.012),(-.10,.11,.02)],.006,bk,par=P)
    # clipboard
    B=empty((-.03,.17,.762),-5);box((0,0,.004),(.30,.41,.008),mat('7a5430',.6,no=.3,sc=30),par=B);pic((0,-.008,.0095),.272,.362,'t_clip.png',rot=(0,0,0),par=B);box((0,.185,.016),(.12,.035,.014),mat('b8bcc0',.25,1),par=B);cyl((0,.192,.03),.008,.075,mat('b8bcc0',.25,1),rot=(0,90,0),par=B)
    cyl((.185,-.02,.012),.0055,.17,mat('c9a227',.4),rot=(90,0,12),par=B)
    # boxing gloves and wraps
    G=empty((-.60,.17,.76),0);rd=mat('b3261d',.30,no=.12,sc=14,bump=.05)
    def glove(x,y,rz,fl):
        e=empty((x,y,0),rz);e.parent=G;sph((0,.03,.062),(.062,.082,.060),rd,par=e);sph((0,.055,.068),(.058,.066,.058),rd,par=e);sph((fl*.062,.012,.062),(.026,.05,.028),rd,rot=(0,0,fl*-16),par=e);cyl((0,-.075,.055),.045,.09,rd,rot=(90,0,0),r2=.052,bev=.008,par=e);cyl((0,-.098,.055),.0475,.032,mat('ece6d6',.7),rot=(90,0,0),par=e)
    glove(-.085,.02,18,1);glove(.075,.0,-20,-1)
    for x,y,r in((.205,-.105,.034),(.135,-.145,.030)):
        cyl((x,y,.022),r,.044,mat('e4dcc6',.9,no=.12,sc=60,bump=.1),bev=.006,par=G);[tor((x,y,.044),r*k,.0014,mat('a59c86',.9),par=G) for k in(.35,.6,.85)]
    # blueprint, the way into the gym menu
    Q=empty((.075,.60,.7615),7);pic((0,0,.001),.46,.295,'t_blue.png',rot=(0,0,0),par=Q);cyl((-.235,0,.016),.016,.30,mat('1c4274',.6),rot=(90,0,0),par=Q);cyl((.235,0,.013),.013,.30,mat('1c4274',.6),rot=(90,0,0),par=Q);cyl((.10,-.19,.012),.0055,.17,mat('c4302b',.4),rot=(90,0,70),par=Q)
    # TV and tapes
    V=empty((.70,.60,.76),-16);tb=mat('26272b',.45,no=.1,sc=30);box((0,0,.17),(.42,.34,.32),tb,bev=.02,par=V);box((-.035,-.168,.18),(.325,.02,.262),mat('121316',.4),bev=.012,par=V);pic((-.035,-.1795,.18),.292,.226,'t_tv.png',em=1.7,ro=.15,par=V)
    for z in(.26,.205):cyl((.17,-.172,z),.017,.02,mat('b8b2a2',.4),rot=(90,0,0),par=V)
    for i in range(5):box((.17,-.171,.14-i*.013),(.05,.004,.005),mat('0c0c0e',.8),bev=0,par=V)
    for i,(c,r) in enumerate([('17181b',4),('17181b',-5),('17181b',8)]):
        e=empty((.955,.40,.774+i*.027),-14+r);box((0,0,0),(.19,.105,.025),mat(c,.4),par=e);box((0,-.0532,0),(.15,.001,.017),mat(('e8dfc8','e3b23c','d8cdb4')[i],.8),bev=0,par=e)
    # recovery
    M=empty((.345,.24,.76),0);cyl((0,0,.045),.030,.09,mat('e0701a',.18,tr=.55),par=M);cyl((0,0,.101),.033,.026,mat('eeeeea',.5),par=M);cyl((0,0,.046),.0305,.045,mat('f0ece0',.8),bev=0,par=M)
    tor((.085,-.055,.018),.028,.016,mat('ece6d6',.9),par=M);prim(lambda b:bmesh.ops.create_uvsphere(b,u_segments=40,v_segments=20,radius=1),mat('3f8fd0',.25,no=.15,sc=20,bump=.4),(.02,-.135,.02),(0,0,16),(.085,.055,.020),0,True,M)
    # cash tin
    K=empty((.68,.13,.76),-10);gr=mat('3e6b45',.35,.55,no=.12,sc=20);box((0,0,.006),(.27,.19,.012),gr,par=K)
    for a,b,c in(((0,-.09,.04),(.27,.008,.07),0),((0,.09,.04),(.27,.008,.07),0),((-.131,0,.04),(.008,.19,.07),0),((.131,0,.04),(.008,.19,.07),0)):box(a,b,gr,par=K)
    box((0,.127,.128),(.272,.012,.19),gr,rot=(-16,0,0),par=K)
    for x,n in((-.075,7),(.045,4)):
        for i in range(n):box((x,-.005+.003*(i%3),.016+i*.0075),(.095,.15,.006),mat('9fb58a',.85,no=.2,sc=40),rot=(0,0,(i*7)%9-4),bev=.001,par=K)
        box((x,0,.016+n*.0075),(.028,.152,.002),mat('d8cdb4',.8),bev=0,par=K)
    for x,y in((.105,-.05),(.108,-.02),(.10,.03)):cyl((x,y,.018),.012,.012,mat('c9a227',.3,1),par=K)
    # mug
    U=empty((-.30,.76,.76),30);cyl((0,0,.05),.041,.10,mat('d8d2c2',.35),bev=.006,par=U);cyl((0,0,.0985),.035,.004,mat('2a140a',.15),par=U);tor((.05,0,.05),.026,.007,mat('d8d2c2',.35),rot=(90,0,0),par=U)
    area((.3,-1.6,2.7),(0,.3,.8),2.2,1.4,20,'9fb4d0');area((0,.0,2.6),(.1,1.0,1.5),1.6,.4,9,'c8d4e8')
    cam((.02,-1.16,1.70),(.02,.62,1.045),25.5);box((0,Y-.003,.53),(6,.08,1.10),pl,bev=0);area((.02,1.35,1.75),(.05,.2,.7),1.0,.7,16,'cfe0ff')
    SP=dict(phone=(-.43,.50,.90),training=(-.60,.17,.94),cal=(-.03,.12,.97),recovery=(.36,.22,.93),money=(.68,.02,.80),scouting=(.68,.60,1.16),team=(.98,.96,1.30),gym=(.075,.62,.86),lamp=(-.66,.5,1.2))
    for n,p in SP.items():LAB[n]=p
    LAB['_boxes']=dict(phone=((-.56,.38,.76),(-.30,.62,.86)),training=((-.78,.0,.76),(-.36,.30,.90)),cal=((-.19,-.04,.76),(.14,.38,.78)),recovery=((.27,.06,.76),(.47,.30,.88)),money=((.53,.01,.76),(.84,.26,.97)),scouting=((.47,.42,.76),(1.06,.80,1.10)),team=((.68,.96,1.32),(1.28,.96,1.83)),gym=((-.17,.44,.76),(.32,.76,.80)),tv=((.50,.42,.83),(.80,.46,1.06)))

def cam(l,to,mm):
    c=bpy.data.cameras.new('c');c.lens=mm;o=bpy.data.objects.new('c',c);o.location=l;o.rotation_euler=(Vector(to)-Vector(l)).to_track_quat('-Z','Y').to_euler();C.objects.link(o);S.camera=o;bpy.context.view_layer.update()
w=bpy.data.worlds.new('w');S.world=w;w.use_nodes=True;w.node_tree.nodes['Background'].inputs[0].default_value=(.02,.026,.035,1)
def glb(n,loc,rz=0,sc=1):
    before=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath='/home/claude/mmanager/assets/models/%s.glb'%n)
    e=empty(loc,rz);e.scale=(sc,)*3
    for o in set(bpy.data.objects)-before-{e}:
        if o.parent is None:o.parent=e
def lit(k=1.0):area((-2.4,.4,3.0),(0,3.2,.9),1.6,1.2,170*k,'ffd2a0');area((3.0,5.2,2.8),(0,3.2,1.0),1.2,1.2,150*k,'9cc4ff');area((-3.0,4.6,2.2),(0,3.2,1.0),1,1,70*k,'ff9a6a')
if MODE=='desk':desk();S.render.film_transparent=True
else:
    gym();lit()
    P0=(0,3.2,0)
    if MODE=='bag':bag((.66,3.2,1.30));person('cal_cross',P0);cam((-.95,.55,1.30),(.18,3.2,1.16),44)
    elif MODE=='spar':person('cal_cross',(-.1,3.2,0));person('str_cross',(-.1,3.2,0));cam((.5,.15,1.15),(.12,3.2,1.10),42)
    elif MODE=='wrestle':person('p_shoot',(-.3,3.2,0));person('p_shot',(.75,3.2,0),180);cam((-.55,.55,1.10),(.12,3.2,.88),44)
    elif MODE=='run':
        person('cal_run',(0,3.2,-.25),0);glb('treadmill',(.05,3.2,0),-90);cam((1.7,.75,1.05),(0,3.2,.80),44)
    elif MODE=='kicks':bag((.78,3.2,1.22));person('p_kick',P0);cam((-.45,.35,1.15),(.28,3.2,1.02),40)
    elif MODE in('sleep','nap'):
        glb('mats',(0,3.4,0));person('p_lie',(.35,3.2,.06));box((-.72,3.2,.12),(.34,.46,.12),mat('d8d2c2',.9),bev=.05);cam((-.9,1.2,1.7),(-.1,3.2,.22),46)
        if MODE=='sleep':[bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o.type=='LIGHT'];area((-1.5,3.0,2.6),(0,3.2,0),.8,.8,40,'7fa4ff');area((1.6,1.6,.7),(.2,3.2,.2),.3,.3,7,'ffb070')
    elif MODE=='physio':glb('stool',(0,3.2,0));person('p_sit',P0);person('p_kneel',(1.02,3.2,0),180);glb('bucket',(.35,3.75,0));cam((-.35,.65,1.25),(.42,3.2,.78),40)
    elif MODE=='ice':glb('ice_bath',(0,3.2,0));person('p_sit',(-.12,3.2,.08));cam((.75,.75,1.35),(0,3.2,.92),44)
    elif MODE=='dayoff':person('p_stand',P0,-60);box((-1.6,4.6,1.0),(.06,1.4,2.2),mat('3a2a20',.6));area((2.6,3.6,1.7),(0,3.2,1.2),1.0,2.0,420,'ffb066');cam((-.4,.75,1.25),(.05,3.2,1.12),44)
    elif MODE=='tape':
        [bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o.type=='LIGHT']
        V=empty((0,3.1,.75),0);tb=mat('26272b',.45);box((0,3.1,.70),(1.2,.6,.06),mat('6d3f22',.5));box((0,0,.17),(.42,.34,.32),tb,bev=.02,par=V);box((-.035,-.168,.18),(.325,.02,.262),mat('121316',.4),bev=.012,par=V);pic((-.035,-.1795,.18),.292,.226,'t_tv.png',em=2.6,ro=.15,par=V)
        for z in(.26,.205):cyl((.17,-.172,z),.017,.02,mat('b8b2a2',.4),rot=(90,0,0),par=V)
        for i in range(4):box((.36,3.02,.745+i*.028),(.19,.105,.025),mat('17181b',.4),rot=(0,0,i*7-9));box((.36,2.967,.745+i*.028),(.15,.002,.017),mat(('e8dfc8','e3b23c','d8cdb4','d8362a')[i],.8),rot=(0,0,i*7-9),bev=0)
        area((.2,2.2,1.2),(0,3.1,.8),.5,.4,3,'9fc4ff');area((-1.2,2.6,1.7),(0,3.1,.8),.4,.4,9,'ffb070');cam((-.18,2.05,1.22),(.03,3.1,.90),42)
    elif MODE=='talk':person('p_stand',(-.42,3.2,0));person('p_coach',(.46,3.2,0),180);cam((.1,.70,1.40),(.02,3.2,1.28),46)
    elif MODE.startswith('up_'):
        k=MODE[3:]
        if k=='bag_pro':glb('bag_pro',P0);cam((-.5,1.0,1.1),(0,3.2,1.25),40)
        elif k=='bag_two':glb('bag_pro',(-.35,3.0,0));glb('bag_pro',(.40,3.7,0));cam((-.3,.6,1.1),(.05,3.2,1.25),40)
        elif k=='mats':glb('mats',(0,3.6,0));cam((-1.2,.9,2.0),(0,3.6,.1),34)
        elif k=='treadmill_pro':glb('treadmill',P0,-35);cam((-.8,.9,1.6),(0,3.2,.62),40)
        elif k=='ice_bath':glb('ice_bath',P0);cam((-.4,1.3,1.75),(0,3.2,.42),44)
        elif k=='weights':glb('dumbbells',P0,12);cam((-.3,1.0,1.35),(0,3.2,.55),40)
        elif k=='cage':glb('arena_cage',(0,6.9,0));cam((-1.0,.3,1.5),(.4,4.0,1.0),36)
        elif k=='lights':
            for x in(-1.1,0,1.1):box((x,3.6,2.5),(.8,.1,.05),mat('fff1de',.5,em=22));cam((-.2,.2,.8),(0,3.8,1.9),32)
        elif k=='mirrors':glb('mirror',(0,4.2,0),0);person('p_stance2',(-.35,3.1,0),80);cam((1.1,.7,1.45),(-.1,3.8,1.15),36)
        elif k=='showers':
            box((0,4.0,1.3),(3,.1,2.8),mat('9fb4b8',.25,no=.1,sc=30));[tube([(x,3.95,2.2),(x,3.6,2.3),(x,3.5,2.15)],.025,mat('c8ccd0',.15,1)) for x in(-.5,.5)];[cyl((x,3.48,2.12),.09,.04,mat('c8ccd0',.15,1)) for x in(-.5,.5)];area((0,2.6,2.7),(0,3.9,1.6),1,.6,60,'bfe4ff');cam((-.5,1.2,1.5),(0,3.9,1.75),36)
        elif k=='lease':glb('bag_old',(-.9,4.2,0));glb('speed_bag',(.8,4.6,0));cam((-1.2,-.6,1.7),(.2,4.0,1.1),26)
        elif k=='sign':
            c=bpy.data.curves.new('t','FONT');c.body='GYM';c.font=bpy.data.fonts.load('/home/claude/mmanager/assets/fonts/Archivo-CondensedBlackItalic.ttf');c.size=.95;c.align_x='CENTER';c.extrude=.03;c.bevel_depth=.012;o=bpy.data.objects.new('t',c);o.location=(0,4.0,1.35);o.rotation_euler=(math.pi/2,0,0);c.materials.append(mat('ff4a36',.4,em=7));C.objects.link(o);box((0,4.08,1.7),(2.2,.06,1.3),mat('1a1b1f',.5));cam((-.6,1.5,1.4),(0,4.0,1.68),40)
    elif MODE.startswith('st_'):
        [bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o.type=='LIGHT']
        k=json.loads(sys.argv[7]);o=person('p_coach',P0,-90+k['turn']);L=lin(k['skin']);H0=lin(k['hair']);a=o.data.color_attributes['Col'];n=len(a.data);v=np.zeros(n*4,np.float32);a.data.foreach_get('color',v);v=v.reshape(-1,4)
        co=np.zeros(n*3,np.float32);o.data.vertices.foreach_get('co',co);co=co.reshape(-1,3);base=np.array([.36,.205,.135]);r=v[:,:3];skin=np.abs(r/np.maximum(r.sum(1,keepdims=True),1e-4)-base/base.sum()).sum(1)<.12;grey=(np.ptp(r,axis=1)<.06)&(co[:,2]>1.52)&(r.sum(1)>.12)
        v[skin,:3]=np.clip(r[skin]/base*np.array(L[:3]),0,1);v[grey,:3]=np.array(H0[:3])*(.6+r[grey].mean(1,keepdims=True));cl=(co[:,2]>.95)&(co[:,2]<1.56)&~skin&~grey;v[cl,:3]=np.array(lin(k['shirt'])[:3]);a.data.foreach_set('color',v.ravel())
        area((-1.6,1.5,2.5),(0,3.2,1.5),.9,.9,75,'ffd9ae');area((1.8,4.2,2.2),(0,3.2,1.5),.6,.6,90,'8fb8ff');area((-1.7,4.3,1.9),(0,3.2,1.4),.5,.5,45,'ff8a5c');cam((0,1.05,1.62),(0,3.2,1.42),62)
S.render.engine='CYCLES';S.cycles.device='CPU';S.cycles.samples=SPP;S.cycles.use_denoising=True;S.cycles.denoiser='OPENIMAGEDENOISE';S.cycles.max_bounces=5;S.cycles.use_adaptive_sampling=True;S.cycles.adaptive_threshold=.03;S.cycles.sample_clamp_indirect=6;S.cycles.caustics_reflective=False;S.cycles.caustics_refractive=False
S.render.threads_mode='AUTO';S.render.resolution_x=W;S.render.resolution_y=H

for i,o in enumerate(bpy.data.objects):
    if o.type in('MESH','CURVE'):o.pass_index=i+1
S.view_settings.view_transform='AgX';S.view_settings.look='AgX - Medium High Contrast' if 'AgX - Medium High Contrast' in [x.name for x in type(S.view_settings).bl_rna.properties['look'].enum_items] else 'None'
S.view_settings.exposure=float(sys.argv[6]) if len(sys.argv)>6 else 0
S.render.image_settings.media_type='MULTI_LAYER_IMAGE' if hasattr(S.render.image_settings,'media_type') else 'IMAGE'
S.render.image_settings.file_format='OPEN_EXR_MULTILAYER';S.render.image_settings.color_depth='16';S.render.filepath=OUT+'.exr'
BX=LAB.pop('_boxes',{})
R_=lambda b:[(lambda q:(q.x*W,(1-q.y)*H))(world_to_camera_view(S,S.camera,Vector((x,y,z)))) for x in(b[0][0],b[1][0]) for y in(b[0][1],b[1][1]) for z in(b[0][2],b[1][2])]
AR={k:(lambda p:[round(min(a for a,_ in p)),round(min(b for _,b in p)),round(max(a for a,_ in p)-min(a for a,_ in p)),round(max(b for _,b in p)-min(b for _,b in p))])(R_(b)) for k,b in BX.items()}
json.dump({**{'areas':AR},**{n:[round(q.x*W),round((1-q.y)*H)] for n,q in((n,world_to_camera_view(S,S.camera,Vector(p))) for n,p in LAB.items())}},open(OUT+'.json','w'))
bpy.ops.render.render(write_still=True)
im=bpy.data.images['Render Result'];S.render.image_settings.media_type='IMAGE';S.render.image_settings.file_format='PNG';S.render.image_settings.color_mode='RGBA';im.save_render(OUT+'.png',scene=S)
