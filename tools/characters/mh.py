"""Loads the MakeHuman base mesh and its shape targets (CC0) and builds people from them."""
import numpy as np,os,functools
import paths
D=paths.MAKEHUMAN
class Base:
    def __init__(s):
        v=[];vt=[];F=[];FT=[];G=[];g=None;s.groups=[]
        for l in open(D+'3dobjs/base.obj'):
            p=l.split()
            if not p:continue
            if p[0]=='v':v.append([float(x) for x in p[1:4]])
            elif p[0]=='vt':vt.append([float(x) for x in p[1:3]])
            elif p[0]=='g':
                if p[1] not in s.groups:s.groups.append(p[1])
                g=s.groups.index(p[1])
            elif p[0]=='f':
                a=[q.split('/') for q in p[1:]];i=[int(q[0])-1 for q in a];t=[int(q[1])-1 if len(q)>1 and q[1] else 0 for q in a]
                if len(i)==3:i.append(i[0]);t.append(t[0])
                F.append(i);FT.append(t);G.append(g)
        s.v=np.array(v);s.vt=np.array(vt);s.f=np.array(F);s.ft=np.array(FT);s.g=np.array(G)
    def faces(s,*names):return np.isin(s.g,[s.groups.index(n) for n in names])
    def joint(s,v,n):
        i=np.unique(s.f[s.faces('joint-'+n)]);return v[i].mean(0)
B=Base()
@functools.lru_cache(None)
def target(n):
    d=np.zeros_like(B.v)
    for l in open(D+'targets/'+n+'.target'):
        if l[0]=='#':continue
        p=l.split()
        if len(p)==4:d[int(p[0])]=[float(x) for x in p[1:]]
    return d
def lerp3(x,names): # 0..1 across min, average, max
    if x<.5:return [(names[0],1-2*x),(names[1],2*x)]
    return [(names[1],2-2*x),(names[2],2*x-1)]
def macro(g='male',race=dict(caucasian=1.),muscle=.5,weight=.5,height=.5,prop=.5,age='young',old=0.):
    out=np.zeros_like(B.v);tot=sum(race.values())
    ages=[('young',1-old),('old',old)] if old>0 else [('young',1.)]
    for a,aw in ages:
        for r,w in race.items():out+=target(f'macrodetails/{r}-{g}-{a}')*w/tot*aw
        for m,mw in lerp3(muscle,['minmuscle','averagemuscle','maxmuscle']):
            for q,qw in lerp3(weight,['minweight','averageweight','maxweight']):
                w=mw*qw*aw
                if w<1e-4:continue
                out+=target(f'macrodetails/universal-{g}-{a}-{m}-{q}')*w
                if height!=.5:out+=target(f"macrodetails/height/{g}-{a}-{m}-{q}-{'max' if height>.5 else 'min'}height")*w*abs(height-.5)*2
                if prop!=.5:out+=target(f"macrodetails/proportions/{g}-{a}-{m}-{q}-{'ideal' if prop>.5 else 'uncommon'}proportions")*w*abs(prop-.5)*2
    return out
def build(detail={},**k):
    v=B.v+macro(**k)
    for n,w in detail.items():
        for m in(([n.replace('*','l',1),n.replace('*','r',1)]) if '*' in n else [n]):v=v+target(m)*w
    v=v*.1;ground=B.joint(v,'ground')[1];v=v-[0,ground,0];return v
