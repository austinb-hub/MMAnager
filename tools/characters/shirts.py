"""Puts the T-shirts that drape.py hung (tees.npz) into a model. python shirts.py crew_m|crew_f|ref, after arms.py. It can be run again and again.
The referee wears the shirt of the men, a size larger. COLOR_0 g is how near a point is to the neckline, b to a hem: 1 there, 0 four centimetres on."""
import os,sys
os.environ['MODEL']=NAME=sys.argv[1]
import numpy as np,muscle as M
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import cKDTree
from headtex import nz
from drape import loops,outside,MUCH
S3,G=M.S3,M.G;T=np.load(os.path.dirname(os.path.abspath(__file__))+'/tees.npz');FROM='crew_f' if NAME=='crew_f' else 'crew_m';THICK=.0032
assert list(T[FROM+'_bones'])==M.BN
def move(q,w):
    """from the coach the shirt was hung on to somebody of another size"""
    if NAME==FROM:return q
    h=T[FROM+'_joints'];s=M.HEAD['neck'][1]/h[M.BN.index('neck')][1];o=np.zeros_like(q)
    for i,b in enumerate(M.BN):o+=w[:,i:i+1]*((q-h[i])*s+M.HEAD[b])
    return o
def lip(q,n,t,A,rings):
    """turns the cloth in at its open edges, so that it has a thickness: two more rings of points at each"""
    out,no,tr=[q],[n],[t];k=len(q)
    for r in rings:
        i=np.arange(len(r));even=lambda v:nz(gaussian_filter1d(v,5,axis=0,mode='wrap'));m=even(n[r]);d=(A@(A@(A@q)))[r]-q[r];d=even(d-m*(d*m).sum(1,keepdims=True));out+=[q[r]-m*THICK,q[r]-m*THICK*1.2+d*.007];no+=[nz(-d-m*.6),-m];j=np.roll(i,-1)
        for a,b in((r,k+i),(k+i,k+len(r)+i)):tr+=[np.c_[a[j],a,b],np.c_[a[j],b,b[j]]]
        k+=2*len(r)
    return np.concatenate(out),np.concatenate(no),np.concatenate(tr)
if 'bulk' not in M.KEPT:      # heavy and lean go further than on a fighter. First the belly, which starts from the plain one
    if FROM+'_qbelly' in T.files and 'belly' not in M.NAMES['shirt']:      # the same shape for what else he wears, and for his arms
        for m in G['meshes']:
            for o in m['primitives']:
                k=G['materials'][o['material']]['name']
                if k not in('skin_body','pants','shoes'):continue
                v=M.dense(o['attributes']['POSITION']);z=np.zeros_like(v)
                if k=='pants':z=(np.exp(-((v[:,1]-1.085)/.105)**2-(v[:,0]/.155)**2)*S3(-.02,.10,v[:,2]))[:,None]*[0,0,.045]
                if k=='skin_body':z=M.dense(o['targets'][0]['POSITION'])*S3(.12,.18,np.abs(v[:,0]))[:,None]
                o['targets'].append(dict(POSITION=M.store(z)))
                if m['extras']['targetNames'][-1]!='belly':m['extras']['targetNames'].append('belly')
    for m in G['meshes']:
        for o in m['primitives']:
            for k,z in zip(m['extras']['targetNames'],o.get('targets',[])):
                if k in('heavy','lean') and G['materials'][o['material']]['name']!='shirt':
                    for x in z:z[x]=M.store(M.dense(z[x])*MUCH[NAME])
    M.KEPT['bulk']=1
t=T[FROM+'_t'].astype(int);w=T[FROM+'_w']/255.;w/=w.sum(1,keepdims=True);_,A=M.lap(t,len(w));w=M.soft(w,A,.5,4);rings=loops(t);made={}
for k in T.files:
    if k.startswith(FROM+'_q'):
        q=move(T[k]/20000.,w);case=k[len(FROM)+2:];edge=np.minimum(T[FROM+'_neck'],T[FROM+'_hems']).astype(float)
        # clear of the trousers, for each shape he can have
        o=M.PRIM['pants'];v=M.dense(o['attributes']['POSITION']);have=M.NAMES['pants']
        if case in have[:len(o['targets'])]:v=v+M.dense(o['targets'][have.index(case)]['POSITION'])
        u,i=np.unique(v.round(5),axis=0,return_inverse=True);f=i.ravel()[M.view(o['indices']).reshape(-1,3).astype(int)]
        for _ in range(8):q=q+1.2*M.soft(outside(q,u,f,.005)*((edge<.045)&(q[:,1]<M.HEAD['hips'][1]+.12))[:,None],A,.5,18)
        for r in [max(rings,key=lambda r:q[r][:,1].mean())]:      # an even collar
            e=gaussian_filter1d(q[r],3,axis=0,mode='wrap')-q[r];d,i=cKDTree(q[r]).query(q);q=q+e[i]*S3(.014,.0,d)[:,None]
        made[k[len(FROM)+2:]]=lip(q,M.normals(q,t),t,A,rings)
q,n,tri=made[''];take=np.concatenate([np.arange(len(w))]+[np.r_[r,r] for r in rings]);near=lambda k:np.clip(1-T[FROM+k].astype(float)/.04,0,1)[take]
p=M.PRIM['shirt'];p['attributes']=a={};a['POSITION'],a['NORMAL']=M.store(q),M.store(n);x=np.cross([0,1.,0],n);x[np.abs(n[:,1])>.99]=[1,0,0];a['TANGENT']=M.store(np.c_[nz(x),np.ones(len(q))]);flat=M.soft(move(T[FROM+'_p'].astype(float),w),A,.5,120)[take];a['TEXCOORD_0']=a['TEXCOORD_1']=M.store(flat[:,:2])      # where a point is on the shirt before it hung: seams run straight there
a['COLOR_0']=M.store(np.c_[(flat[:,2]+.3)/.9,near('_neck'),near('_hems'),np.ones(len(q))]);M.hang(a,w[take]);p['indices']=M.raw_(tri.astype(np.uint32).reshape(-1,1),5125,'SCALAR')
p['targets']=[]
for k in dict.fromkeys(next(m for m in G['meshes'] if p in m['primitives'])['extras']['targetNames']):
    v,vn,_=made.get(k,made['']);p['targets'].append(dict(POSITION=M.store(v-q),NORMAL=M.store(vn-n)))
# what little of his skin stands out of the shirt goes under it, in every shape he can have
o=M.PRIM['skin_body'];z0=M.dense(o['attributes']['POSITION']);zn=M.dense(o['attributes']['NORMAL']);base=None
for k,(v,vn,_) in made.items():
    g=o['targets'][M.NAMES['skin_body'].index(k)] if k else None;z=z0+M.dense(g['POSITION']) if k else z0;d,i=cKDTree(v[:len(w)]).query(z,k=4);h=((z[:,None]-v[i])*vn[i]).sum(2).max(1)
    cover=((zn[:,None]*vn[i]).sum(2).mean(1)>.2)&(np.minimum(T[FROM+'_neck'],T[FROM+'_hems'])[i[:,0]]>.004)&(d[:,0]<.045);z=z-nz(vn[i].mean(1))*(np.maximum(h+.009,0)*cover)[:,None]
    if k:g['POSITION']=M.store(z-base)
    else:base=z
M.store(base,o['attributes']['POSITION'])
# what is well under the shirt is not drawn, or a shoulder comes through when he moves
for k in('skin_body','pants'):
    o=M.PRIM[k];M.KEPT.setdefault(k+'I',o['indices']);tri=M.view(M.KEPT[k+'I']).reshape(-1,3).astype(int);z,zn=[M.dense(o['attributes'][x]) for x in('POSITION','NORMAL')];deep=np.ones(len(z),bool)
    for v,vn,_ in made.values():d,i=cKDTree(v[:len(w)]).query(z);deep&=((zn*vn[i]).sum(1)>.1)&(np.minimum(T[FROM+'_neck'],T[FROM+'_hems'])[i]>(.021 if k=='skin_body' else .014))&(d<(.04 if k=='skin_body' else .09))
    o['indices']=M.raw_(tri[~deep[tri].all(1)].astype(np.uint32).reshape(-1,1),5125,'SCALAR')
M.save();print(NAME,'shirt',len(q),'points, shapes',list(made))
