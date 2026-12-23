"""Makes people stand up straight. The clips came out in a crouch: knees bent 39 degrees at rest and 55 in the stance, pushed out over the toes.
Here the hips rise until the leg is as straight as a real one, and the knees follow. Feet on the floor stay where they are, a foot in the air goes up
with the hips. Whoever sits, kneels or lies is left alone. python stand.py fighter|crew_m|crew_f|ref, once, after gloves.py or arms.py"""
import os,sys
os.environ['MODEL']=NAME=sys.argv[1]
import numpy as np,muscle as M
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation as Ro
from headtex import nz
G,S3=M.G,M.S3;NODE={n['name']:i for i,n in enumerate(G['nodes'])};PAR={c:i for i,n in enumerate(G['nodes']) for c in n.get('children',[])}
SIZE=(M.HEAD['thigh_l'][1]-M.HEAD['foot_l'][1])/.881      # how big he is next to the fighter
REACH=[0,.78,.85,.883,.906,.943,.97,1],[0,.78,.905,.950,.966,.995,.998,.9985]      # hip to ankle, as a part of the whole leg: as it was, as it should be
def angle(r):return 2*np.degrees(np.arccos(np.clip(r,-1,1)))
def swing(a,b):
    a,b=nz(a),nz(b);c=np.cross(a,b);s=np.linalg.norm(c,axis=1);return Ro.from_rotvec(c/np.maximum(s,1e-9)[:,None]*np.arctan2(s,(a*b).sum(1))[:,None])
def rise(an):
    ch={(G['nodes'][c['target']['node']]['name'],c['target']['path']):an['samplers'][c['sampler']] for c in an['channels']};KEYS=max((c['input'] for c in ch.values()),key=lambda i:G['accessors'][i]['count']);T=M.view(KEYS).ravel().copy();n=len(T);done={}
    def track(b,p):
        s=ch.get((b,p));rest=G['nodes'][NODE[b]].get(p,[0,0,0,1] if p=='rotation' else [0,0,0])
        if s is None:return np.tile(np.array(rest,float),(n,1))
        v=M.view(s['output']).astype(float).copy();t=M.view(s['input']).ravel()
        if len(v)==n:return v
        if len(v)==1:return np.repeat(v,n,0)
        raise SystemExit('%s: %s has %d keys, the hips %d'%(an['name'],b,len(v),n))
    def world(i):
        if i not in done:
            b=G['nodes'][i]['name'];r,t=Ro.from_quat(track(b,'rotation')),track(b,'translation')
            if i in PAR and 'name' in G['nodes'][PAR[i]] and PAR[i] in USED:R,P=world(PAR[i]);r,t=R*r,P+R.apply(t)
            done[i]=r,t
        return done[i]
    H=track('hips','translation');legs=[];lift=np.full(n,9.)
    for s in 'lr':
        h,k,a=[world(NODE[b+'_'+s])[1] for b in('thigh','shin','foot')];A,B=np.linalg.norm(k-h,axis=1),np.linalg.norm(a-k,axis=1);d=a-h;r=np.linalg.norm(d,axis=1)/(A+B);on=S3(.20,.11,a[:,1]/SIZE);want=np.maximum(np.interp(r,*REACH),.993*(an['name'] in('stand','ref_raise','ref_raise_l')))*(A+B);flat=np.hypot(d[:,0],d[:,2])
        lift=np.minimum(lift,np.maximum(np.sqrt(np.maximum(want**2-flat**2,0))+d[:,1],0)+(1-on)*.08*SIZE);legs.append((s,h,k,a,A,B,r,on))
    hip=world(NODE['hips'])[1][:,1]/SIZE;lift=np.clip(lift,0,.085*SIZE)*S3(.60,.80,hip);fps=(n-1)/max(T[-1]-T[0],1e-6) if n>1 else 30
    if n>3:lift=gaussian_filter1d(lift,.05*fps,mode='wrap' if np.abs(H[0]-H[-1])[1]<.004 else 'nearest')
    up=np.c_[0*lift,lift,0*lift];p=PAR[NODE['hips']] if NODE['hips'] in PAR and PAR[NODE['hips']] in USED else None;ch['hips','translation']['input']=KEYS;ch['hips','translation']['output']=M.raw_((H+(world(p)[0].inv().apply(up) if p is not None else up)).astype(np.float32),5126,'VEC3');now=[]
    for s,h,k,a,A,B,r,on in legs:
        h2=h+up;a2=a+up*(1-on)[:,None];d=a2-h2;L=np.linalg.norm(d,axis=1);most=.9992*(A+B);a2=h2+d*np.minimum(1,most/L)[:,None];L=np.minimum(L,most);u=nz(a2-h2);u0=nz(a-h);pole=(k-h)-u0*((k-h)*u0).sum(1)[:,None];pole=nz(pole-u*(pole*u).sum(1)[:,None]);x=(A*A-B*B+L*L)/(2*L);k2=h2+u*x[:,None]+pole*np.sqrt(np.maximum(A*A-x*x,0))[:,None]
        turn={'thigh_'+s:swing(k-h,k2-h2),'shin_'+s:swing(a-k,a2-k2)};fix={};now.append(angle(L/(A+B))[lift>.01])
        def new(i):      # the way a bone points now
            b=G['nodes'][i]['name']
            if b in fix:return fix[b]
            if b in turn:return turn[b]*world(i)[0]
            if b=='foot_'+s:return world(i)[0]
            if b=='hips' or i not in PAR:return world(i)[0]
            return new(PAR[i])*Ro.from_quat(track(b,'rotation'))
        for b in('thigh_'+s,'shin_'+s,'foot_'+s):
            i=NODE[b];q=(new(PAR[i]).inv()*new(i)).as_quat();c=ch[b,'rotation'];q*=np.sign((q*track(b,'rotation')).sum(1))[:,None];c['input']=KEYS;c['output']=M.raw_(q.astype(np.float32),5126,'VEC4')
    # and arms hang down, not bent like a robot's
    if an['name'] in('stand','walk','dejected','raised','raised_r','ref_raise','ref_raise_l','ref_walk','ref_back'):
        for s in 'lr':
            u,e,h=[world(NODE[b+'_'+s])[1] for b in('uarm','farm','hand')];up_,lo=nz(e-u),nz(h-e);hangs=S3(45,25,np.degrees(np.arccos(np.clip(-up_[:,1],-1,1))));to=up_.copy();to[:,2]*=1-.8*hangs;to=nz(to);first=swing(up_,to);lo=first.apply(lo);bend=np.degrees(np.arccos(np.clip((to*lo).sum(1),-1,1)));second=Ro.from_rotvec(swing(lo,to).as_rotvec()*(.50*hangs*S3(10,25,bend))[:,None])
            for b,turned,above in(('uarm_',first*world(NODE['uarm_'+s])[0],world(PAR[NODE['uarm_'+s]])[0]),('farm_',second*first*world(NODE['farm_'+s])[0],first*world(PAR[NODE['farm_'+s]])[0])):
                c=ch[b+s,'rotation'];q=(above.inv()*turned).as_quat();q*=np.sign((q*track(b+s,'rotation')).sum(1))[:,None];c['input']=KEYS;c['output']=M.raw_(q.astype(np.float32),5126,'VEC4')
    return lift,[angle(l[6])[lift>.01] for l in legs],now
if __name__=='__main__':
    if 'tall' in M.KEPT:raise SystemExit('he stands already')
    USED=set(NODE[b] for b in M.BN)
    for i in list(USED):
        while i in PAR:i=PAR[i];USED.add(i) if 'name' in G['nodes'][i] else None
    for an in G['animations']:
        lift,was,now=rise(an)
        if lift.max()>.01:print('%-22s up %2.0f to %2.0f mm, knees %s, were %s'%(an['name'],lift.min()*1000,lift.max()*1000,*['/'.join('%.0f'%np.median(x) if len(x) else '-' for x in y) for y in(now,was)]))
    M.KEPT['tall']=1;M.save()
