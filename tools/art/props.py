import re,sys
src=open('/home/claude/bl/scene.py').read()
i=src.index("LAB={}");sys.argv=['x','none','100','100','1','/tmp/x']
exec(src[:i])
import os
G='/home/claude/mmanager/assets/models/'
def m(h,ro=.6,me=0,em=0):return mat(h,ro,me,em=em)
def export(n):
    bpy.ops.object.select_all(action='DESELECT')
    for o in C.objects:o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=G+n+'.glb',export_format='GLB',use_selection=True,export_apply=True,export_yup=True,export_animations=False,export_materials='EXPORT')
    for o in list(C.objects):bpy.data.objects.remove(o,do_unlink=True)
    MC.clear()
def cv(pts,r,ma):
    o=tube(pts,r,ma);return o
# heavy bag, origin on the floor under it
def heavy(c1,c2,h=1.05,z=1.27,r=.17):
    cyl((0,0,z),r,h,m(c1,.42),bev=.035);[cyl((0,0,z+s*(h/2-.12)),r+.004,.05,m(c2,.6),bev=.004) for s in(-1,1)]
    for i in range(4):
        a=i*1.571+.78;cv([(r*.85*math.cos(a),r*.85*math.sin(a),z+h/2-.01),(0,0,z+h/2+.40)],.007,m('a8a8a8',.3,1))
    cyl((0,0,z+h/2+.41),.02,.03,m('a8a8a8',.3,1));cv([(0,0,z+h/2+.41),(0,0,3.3)],.009,m('a8a8a8',.3,1))
heavy('7a2a22','1c1c20');export('bag_old')
heavy('17181c','d8362a',1.25,1.2,.19);cyl((0,0,1.2),.194,.22,m('ffc65c',.5));export('bag_pro')
# treadmill along +y (blender) facing -y
def tread(c):
    box((0,0,.10),(.72,1.75,.16),m('22252a',.5),bev=.03);box((0,.02,.185),(.52,1.55,.012),m('0d0e10',.85),bev=.002)
    for s in(-1,1):cv([(s*.33,.70,.15),(s*.34,.86,1.12)],.028,m('b8bcc0',.3,1));cv([(s*.34,.86,1.05),(s*.34,.45,1.02)],.02,m('1a1b1e',.6))
    box((0,.88,1.20),(.76,.10,.26),m('22252a',.45),rot=(18,0,0),bev=.03);box((0,.825,1.215),(.42,.012,.15),m(c,.3,em=2.2),rot=(18,0,0),bev=.004)
tread('3fa37a');export('treadmill')
# bench + dumbbells
box((0,0,.46),(1.2,.32,.08),m('8a1f1a',.45),bev=.03);[box((s*.45,0,.21),(.06,.30,.42),m('1c1c20',.5)) for s in(-1,1)];export('bench')
def rack(n):
    for s in(-1,1):box((s*.85,0,.45),(.06,.42,.9),m('1c1d21',.45),bev=.01)
    for k in range(2):
        z=.35+k*.38;box((0,0,z),(1.7,.30,.03),m('2a2c31',.5),rot=(-14,0,0))
        for i in range(n):
            x=-.68+i*1.36/(n-1)
            for q in(-1,1):cyl((x,q*.10,z+.085),.062,.07,m('17181b',.55),rot=(90,0,0),bev=.01,seg=8)
            cyl((x,0,z+.085),.016,.16,m('b8bcc0',.25,1),rot=(90,0,0))
rack(6);export('dumbbells')
# mats: grappling square
box((0,0,.03),(4.2,3.2,.06),m('26394a',.75),bev=.01)
for x in(-1.4,0,1.4):box((x,0,.0605),(.012,3.2,.002),m('131c24',.9),bev=0)
box((0,1.55,.061),(4.2,.10,.004),m('d8362a',.8),bev=0);box((0,-1.55,.061),(4.2,.10,.004),m('d8362a',.8),bev=0);export('mats')
# ice bath
def ring(z0,z1,r,ma):
    prim(lambda b:bmesh.ops.create_cone(b,cap_ends=False,segments=64,radius1=r*.92,radius2=r,depth=z1-z0),ma,(0,0,(z0+z1)/2),smooth=True).modifiers.new('s','SOLIDIFY').thickness=.03
ring(0,.72,.52,m('2f6f9f',.35));tor((0,0,.72),.515,.025,m('e8e8e4',.4));cyl((0,0,.60),.49,.01,m('9fd8ee',.08),bev=0)
import random;random.seed(5)
for i in range(26):
    a,r=random.random()*6.28,random.random()**.5*.42;box((r*math.cos(a),r*math.sin(a),.615),(.07,.07,.05),m('eef8ff',.12),rot=(random.random()*90,random.random()*90,random.random()*90),bev=.01)
export('ice_bath')
# mirror wall
box((0,0,1.35),(3.6,.05,2.0),m('30343a',.4),bev=.01);box((0,-.03,1.35),(3.5,.01,1.9),m('c8d4dc',.03,1),bev=0);export('mirror')
# training cage corner (two panels + posts)
def post(x,y):
    cyl((x,y,.95),.075,1.9,m('121317',.6),bev=.02);cyl((x,y,.95),.0765,1.3,m('b3261d',.55),bev=0)
for a in((-1.6,0),(1.6,0),(1.6,-2.4)):post(*a)
for a,b in(((-1.6,0),(1.6,0)),((1.6,0),(1.6,-2.4))):
    for z in(.05,1.85):cv([(a[0],a[1],z),(b[0],b[1],z)],.05,m('121317',.6))
export('cage_corner')
# bag stand for speed bag
box((0,0,2.05),(.7,.7,.05),m('5a3a1e',.6),bev=.01);cyl((0,0,1.98),.02,.1,m('b8bcc0',.3,1));sph((0,0,1.82),(.085,.085,.13),m('8a1f1a',.35));[cv([(s*.3,.3,2.05),(s*.3,.55,2.6)],.02,m('1c1c20',.5)) for s in(-1,1)];export('speed_bag')
# stool and bucket
cyl((0,0,.505),.17,.04,m('15161a',.6),bev=.015);[cv([(.11*math.cos(a),.11*math.sin(a),.49),(.17*math.cos(a),.17*math.sin(a),.0)],.013,m('b8bcc0',.25,1)) for a in(.78,2.35,3.93,5.5)];tor((0,0,.2),.142,.008,m('b8bcc0',.25,1));export('stool')
ring(0,.28,.15,m('e8e8e6',.5));cyl((0,0,.02),.135,.02,m('e8e8e6',.5));cv([(-.15,0,.27),(-.10,0,.40),(.10,0,.40),(.15,0,.27)],.005,m('a8a8a8',.3,1))
cyl((.27,.05,.10),.036,.18,m('c4302b',.4),bev=.012);cyl((.27,.05,.21),.016,.05,m('eeeeee',.4));export('bucket')
# arena cage: ten sides
R0=4.6;N=10;st=6.28318/N
for k in range(N):
    a=(k+.5)*st;rv=R0/math.cos(st/2);x,y=rv*math.cos(a),rv*math.sin(a)
    cyl((x,y,.93),.095,1.86,m('14151a',.55),bev=.03);cyl((x,y,.93),.0965,1.25,m('b3261d' if k%2 else '1f4e96',.55),bev=0);sph((x,y,1.88),(.10,.10,.06),m('14151a',.55))
    b=(k+1.5)*st;x2,y2=rv*math.cos(b),rv*math.sin(b)
    cv([(x,y,1.83),(x2,y2,1.83)],.062,m('14151a',.55));cv([(x,y,.07),(x2,y2,.07)],.07,m('1c1e25',.6))
prim(lambda b:bmesh.ops.create_cone(b,cap_ends=True,segments=N,radius1=R0/math.cos(st/2)+1.1,radius2=R0/math.cos(st/2)+1.1,depth=.9),m('0c0d11',.7),(0,0,-.47),rot=(0,0,18))
export('arena_cage')
# lighting truss
def truss(L):
    for y,z in((-.2,0),(.2,0),(0,.32)):cv([(-L/2,y,z),(L/2,y,z)],.022,m('8d9096',.35,1))
    k=int(L/.5)
    for i in range(k):
        x=-L/2+i*.5;cv([(x,-.2,0),(x+.25,0,.32),(x+.5,.2,0)],.010,m('8d9096',.35,1));cv([(x,-.2,0),(x+.5,.2,0)],.009,m('8d9096',.35,1))
truss(9);[ (cyl((x,0,-.22),.11,.26,m('121317',.5),bev=.02),cyl((x,0,-.355),.095,.01,m('fff2dc',.4,em=30),bev=0)) for x in(-3.6,-1.8,0,1.8,3.6)];export('truss')
print(os.listdir(G))
