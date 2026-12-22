"""Skeleton: joints from the MakeHuman joint markers, weights merged from its default rig."""
import json,numpy as np
from scipy.spatial.transform import Rotation as Ro
from mh import B
import paths
D=paths.MAKEHUMAN+'rigs/'
SK=json.load(open(D+'default.mhskel'));JV=SK['joints'];MHB=SK['bones']
nm=lambda a:a/(np.linalg.norm(a,axis=-1,keepdims=True)+1e-12)
def jt(v,n):return v[JV[n]].mean(0)
F5=[f'{f}{s}' for f in('thumb','index','middle','ring','pinky') for s in'123']
BONES=[('hips',None),('spine','hips'),('spine2','spine'),('chest','spine2'),('neck','chest'),('head','neck'),('jaw','head'),('eye_l','head'),('eye_r','head')]
for s in'rl':
    BONES+=[(f'clav_{s}','chest'),(f'uarm_{s}',f'clav_{s}'),(f'uarm2_{s}',f'uarm_{s}'),(f'farm_{s}',f'uarm2_{s}'),(f'farm2_{s}',f'farm_{s}'),(f'hand_{s}',f'farm2_{s}')]
    for f in('thumb','index','middle','ring','pinky'):
        for k in'123':BONES.append((f'{f}{k}_{s}',f'hand_{s}' if k=='1' else f'{f}{int(k)-1}_{s}'))
    BONES+=[(f'thigh_{s}','hips'),(f'thigh2_{s}',f'thigh_{s}'),(f'shin_{s}',f'thigh2_{s}'),(f'shin2_{s}',f'shin_{s}'),(f'foot_{s}',f'shin2_{s}'),(f'toes_{s}',f'foot_{s}')]
BN=[b for b,_ in BONES];BI={b:i for i,b in enumerate(BN)};PA=[BI[p] if p else -1 for _,p in BONES];NB=len(BN)
def target_bone(n):
    s='';b=n
    if n[-2:] in('.L','.R'):s='_'+n[-1].lower();b=n[:-2]
    if b in('root','spine05','pelvis'):return[('hips',1)]
    if b=='spine04':return[('spine',1)]
    if b=='spine03':return[('spine2',1)]
    if b in('spine02','spine01','breast'):return[('chest',1)]
    if b in('neck01','neck02'):return[('neck',1)]
    if b=='neck03':return[('neck',.5),('head',.5)]
    if b=='jaw' or b.startswith('tongue') or b in('special04','oris04','oris03','oris06','oris07') or b in('oris01','oris02'):return[('jaw' if b in('jaw','special04','oris01','oris02','oris06','oris07') or b.startswith('tongue') else 'head',1)]
    if b=='eye':return[('eye'+s,1)]
    m=dict(clavicle='clav',shoulder01='clav',upperarm01='uarm',upperarm02='uarm2',lowerarm01='farm',lowerarm02='farm2',wrist='hand',upperleg01='thigh',upperleg02='thigh2',lowerleg01='shin',lowerleg02='shin2',foot='foot')
    if b=='shoulder01':return[('clav'+s,.55),('uarm'+s,.45)]
    if b in m:return[(m[b]+s,1)]
    if b.startswith('metacarpal'):return[('hand'+s,1)]
    if b.startswith('finger'):return[(('thumb','index','middle','ring','pinky')[int(b[6])-1]+b[8]+s,1)]
    if b.startswith('toe'):return[('toes'+s,1)]
    return[('head',1)]
def weights():
    w=json.load(open(D+'default_weights.mhw'))['weights'];W=np.zeros((len(B.v),NB))
    for n,l in w.items():
        a=np.array(l)
        for b,k in target_bone(n):np.add.at(W[:,BI[b]],a[:,0].astype(int),a[:,1]*k)
    e=W.sum(1)<1e-6;W[e,BI['head']]=1;return W/W.sum(1,keepdims=True)
W0=weights()
def fr(f,u):
    """columns x (left), y (along), z (front) from a front hint and the bone direction"""
    y=nm(u);x=nm(np.cross(y,f));return np.stack([x,y,np.cross(x,y)],1)
def rest(v):
    """world matrices of every bone in the bind pose"""
    j=lambda b,e='head':jt(v,f'{b}____{e}');O={};up=np.array([0,1.,0]);fw=np.array([0,0,1.])
    O['hips']=(np.array([0,(j('upperleg01.L')[1]+j('upperleg01.R')[1])/2,(j('upperleg01.L')[2])]),fr(fw,up))
    for b,m in(('spine','spine04'),('spine2','spine03'),('chest','spine02'),('neck','neck01'),('head','neck03')):O[b]=(j(m)*[0,1,1],fr(fw,up))
    O['jaw']=(j('jaw')*[0,1,1],fr(fw,up))
    for s in'lr':
        S='.'+s.upper();O['eye_'+s]=(j('eye'+S),fr(fw,up));sh,el,wr=j('upperarm01'+S),j('lowerarm01'+S),j('wrist'+S);sg=1 if s=='l' else -1
        pole=nm(el-(sh+(wr-sh)*((el-sh)@(wr-sh))/((wr-sh)@(wr-sh))));O['clav_'+s]=(j('clavicle'+S),fr(fw,sh-j('clavicle'+S)))
        A=fr(-pole,el-sh);O['uarm_'+s]=(sh,A);O['uarm2_'+s]=(j('upperarm02'+S),A);C=fr(-pole,wr-el);O['farm_'+s]=(el,C);O['farm2_'+s]=(j('lowerarm02'+S),C)
        k2,k3,k5=j('finger2-1'+S),j('finger3-1'+S),j('finger5-1'+S);pn=nm(np.cross(k2-wr,k5-wr));pn=pn*np.sign(pn[1]) # back of the hand
        O['hand_'+s]=(wr,fr(pn,k3-wr));bk=O['hand_'+s][1][:,2]
        for i,f in enumerate(('thumb','index','middle','ring','pinky')):
            for k in(1,2,3):
                h,t=j(f'finger{i+1}-{k}{S}'),j(f'finger{i+1}-{k}{S}','tail');z=bk if i else nm((h-j('finger5-1'+S))*.8+bk*.55*.06);O[f'{f}{k}_{s}']=(h,fr(z,t-h))
        hp,kn,an=j('upperleg01'+S),j('lowerleg01'+S),j('foot'+S);T=fr(fw,kn-hp);O['thigh_'+s]=(hp,T);O['thigh2_'+s]=(j('upperleg02'+S),T);C=fr(fw,an-kn);O['shin_'+s]=(kn,C);O['shin2_'+s]=(j('lowerleg02'+S),C)
        t=j('toe3-1'+S);d=(t-an)*[1,0,1];O['foot_'+s]=(an,np.stack([nm(np.cross(up,d)),up,nm(d)],1));t1=(j('toe1-1'+S)+t+j('toe5-1'+S))/3;O['toes_'+s]=(np.array([t1[0],t1[1],t1[2]]),O['foot_'+s][1])
    M=np.zeros((NB,4,4));M[:,3,3]=1
    for b,(o,R) in O.items():M[BI[b],:3,3]=o;M[BI[b],:3,:3]=R
    return M
def lbs(v,W,A):
    """A: NB x 4x4 skin matrices"""
    T=np.tensordot(W,A,1);return np.einsum('nij,nj->ni',T[:,:3,:3],v)+T[:,:3,3]
def invlbs(v,W,A):
    T=np.linalg.inv(np.tensordot(W,A,1));return np.einsum('nij,nj->ni',T[:,:3,:3],v)+T[:,:3,3]
def seg_scale(Mv,Mb):
    """match bone lengths too: scale along each bone's own axis"""
    A=np.zeros((NB,4,4));ch={i:[j for j in range(NB) if PA[j]==i] for i in range(NB)}
    for i in range(NB):
        k=1.
        long_=[j for j in ch[i] if BN[j].split('_')[0] in('uarm2','farm','farm2','hand','thigh2','shin','shin2','foot','spine2','chest','neck','head','spine')]
        if long_ and BN[i].split('_')[0] not in('foot','hand'):
            j=long_[0];a=np.linalg.norm(Mv[j,:3,3]-Mv[i,:3,3]);b=np.linalg.norm(Mb[j,:3,3]-Mb[i,:3,3]);k=b/a
        S=np.diag([1,k,1,1.]);A[i]=Mb[i]@S@np.linalg.inv(Mv[i])
    return A
def fk(Mr,local={},root=None):
    """pose from local rotations (Rotation in the bone's own frame), starting at the bind pose"""
    M=Mr.copy()
    for i in range(NB):
        p=PA[i];L=np.linalg.inv(Mr[p])@Mr[i] if p>=0 else (Mr[i] if root is None else root)
        if BN[i] in local:L=L.copy();L[:3,:3]=L[:3,:3]@local[BN[i]].as_matrix()
        M[i]=M[p]@L if p>=0 else L
    return M
def fingers(s,curl,thumb=None,spread=0.):
    """curl 0 open .. 1 tight fist"""
    o={};thumb=curl if thumb is None else thumb;g=-1
    for i,f in enumerate(('index','middle','ring','pinky')):
        for k,a in zip('123',(72+3*i,84,48)):o[f'{f}{k}_{s}']=Ro.from_euler('x',g*a*curl-(-12)*(1-curl)*0,degrees=True)
    sg=1 if s=='l' else -1
    o[f'thumb1_{s}']=Ro.from_euler('xz',[g*14*thumb,-sg*0],degrees=True)*Ro.from_euler('y',sg*TH[0]*thumb,degrees=True);o[f'thumb2_{s}']=Ro.from_euler('x',g*TH[1]*thumb,degrees=True);o[f'thumb3_{s}']=Ro.from_euler('x',g*TH[2]*thumb,degrees=True);return o
TH=[35,30,55]
