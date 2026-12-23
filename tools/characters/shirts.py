"""Puts the T-shirts that drape.py sewed (tees.npz) into a model. python shirts.py crew_m|crew_f|ref, after arms.py. It can be run again and again.
The referee wears the shirt of the men, a size larger. Shape "other" is the same shirt with its folds the other way round.
For cloth.gdshader: COLOR_0 g is how near the collar is, b a hem, a the seam of a sleeve: 1 there, 0 four centimetres on. TEXCOORD_0 x is metres to the line over
the shoulders and down the sides, y the way round the neck. TEXCOORD_1 and COLOR_0 r are the place on the pattern, in front or behind."""
import os,sys
os.environ['MODEL']=NAME=sys.argv[1]
import numpy as np,muscle as M
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import cKDTree
from headtex import nz
from drape import loops
S3,G=M.S3,M.G;FROM='crew_f' if NAME=='crew_f' else 'crew_m';T={k[7:]:v for k,v in np.load(os.path.dirname(os.path.abspath(__file__))+'/tees.npz').items() if k.startswith(FROM+'_')};THICK=.0032
assert list(T['bones'])==M.BN
def move(q,w):
    """from the coach the shirt was hung on to somebody of another size"""
    if NAME==FROM:return q
    h=T['joints'];s=M.HEAD['neck'][1]/h[M.BN.index('neck')][1];o=np.zeros_like(q)
    for i,b in enumerate(M.BN):o+=w[:,i:i+1]*((q-h[i])*s+M.HEAD[b])
    return o
def lip(q,n,t,A,rings):
    """turns the cloth in at its open edges, so that it has a thickness: two more rings of points at each"""
    out,no,tr=[q],[n],[t];k=len(q)
    for r in rings:
        i=np.arange(len(r));even=lambda v:nz(gaussian_filter1d(v,3,axis=0,mode='wrap'));m=even(n[r]);d=(A@(A@(A@q)))[r]-q[r];d=even(d-m*(d*m).sum(1,keepdims=True));out+=[q[r]-m*THICK,q[r]-m*THICK*1.2+d*.009];no+=[nz(-d-m*.6),-m];j=np.roll(i,-1)
        for a,b in((r,k+i),(k+i,k+len(r)+i)):tr+=[np.c_[a[j],a,b],np.c_[a[j],b,b[j]]]
        k+=2*len(r)
    return np.concatenate(out),np.concatenate(no),np.concatenate(tr)
t=T['t'].astype(int);w=T['w']/255.;w/=w.sum(1,keepdims=True);_,A=M.lap(t,len(w));rings=loops(t);q0=T['q']/20000.;made={}
for k,v in(('',q0),('heavy',q0+T['heavy']/20000.),('lean',q0+T['lean']/20000.),('other',q0[T['mirror']]*[-1,1,1])):v=move(v,w);made[k]=lip(v,M.normals(v,t),t,A,rings)
q,n,tri=made[''];take=np.concatenate([np.arange(len(w))]+[np.r_[r,r] for r in rings]);near=lambda k:np.clip(1-T[k].astype(float)/.04,0,1)[take];flat=T['flat'].astype(float)[take];flat[:,1]+=M.HEAD['neck'][1]-T['joints'][M.BN.index('neck')][1]
p=M.PRIM['shirt'];p['attributes']=a={};a['POSITION'],a['NORMAL']=M.store(q),M.store(n);x=np.cross([0,1.,0],n);x[np.abs(n[:,1])>.99]=[1,0,0];a['TANGENT']=M.store(np.c_[nz(x),np.ones(len(q))]);a['TEXCOORD_0']=M.store(np.c_[T['line'],T['round']].astype(float)[take]);a['TEXCOORD_1']=M.store(flat[:,:2])
a['COLOR_0']=M.store(np.c_[(flat[:,2]+.3)/.9,near('neck'),near('hems'),near('hole')]);M.hang(a,w[take]);p['indices']=M.raw_(tri.astype(np.uint32).reshape(-1,1),5125,'SCALAR')
mesh=next(m for m in G['meshes'] if p in m['primitives'])
if 'other' not in mesh['extras']['targetNames']:
    mesh['extras']['targetNames'].append('other')
    for o in mesh['primitives']:
        if o is not p:o['targets'].append(dict(POSITION=M.store(np.zeros((G['accessors'][o['attributes']['POSITION']]['count'],3)))))
p['targets']=[dict(POSITION=M.store(made[k][0]-q),NORMAL=M.store(made[k][1]-n)) for k in mesh['extras']['targetNames']]
# what of his skin and trousers stands out of the shirt goes under it, in every shape. What is well under it is not drawn, or it comes through when he moves
edge=np.minimum(T['neck'],T['hems']).astype(float)
for part,off,deep_,reach in(('skin_body',.0065 if NAME!='crew_f' else .011,.021 if NAME!='crew_f' else .013,.045),('pants',.016,.010,.09)):
    o=M.PRIM[part];at=M.keep(part+'0',o['attributes']['POSITION']);zn=M.dense(o['attributes']['NORMAL']);base=None;hidden=np.ones(len(at),bool)
    for k,(v,vn,_) in made.items():
        g=o['targets'][mesh['extras']['targetNames'].index(k)] if k else None;z=at+M.keep(part+'0'+k,g['POSITION']) if k else at;d,i=cKDTree(v[:len(w)]).query(z,k=4);h=((z[:,None]-v[i])*vn[i]).sum(2).max(1);same=(zn[:,None]*vn[i]).sum(2).mean(1)
        aside=np.sqrt(np.maximum(d[:,0]**2-np.minimum(np.abs(h),d[:,0])**2,0));cover=(same>(.2 if part=='skin_body' else -2))*np.where(edge[i[:,0]]>.002,1.,S3(.035,.0,aside))*(d[:,0]<reach);hidden&=(same>(.1 if part=='skin_body' else -2))&(edge[i[:,0]]>deep_)&(d[:,0]<reach);push=np.maximum(h+off,0);push=np.where((edge[i[:,0]]>.002)|(part=='pants'),push,np.minimum(push,.010));push*=S3(.004,.016,T['neck'][i[:,0]].astype(float));z=z-nz(vn[i].mean(1))*(push*cover)[:,None]
        if k:g['POSITION']=M.store(z-base)
        else:base=z
    o['attributes']['POSITION']=M.store(base);M.KEPT.setdefault(part+'I',o['indices']);f=M.view(M.KEPT[part+'I']).reshape(-1,3).astype(int);o['indices']=M.raw_(f[~hidden[f].all(1)].astype(np.uint32).reshape(-1,1),5125,'SCALAR')
M.save();print(NAME,'shirt',len(q),'points, shapes',list(made))
