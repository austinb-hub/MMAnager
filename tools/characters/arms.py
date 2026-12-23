"""Gives the coaches and the referee the forearms, elbows and hands of the fighters. python arms.py crew_m|crew_f|ref
Their bodies stay as export.py made them, as shirt and trousers cover those. The referee's thin gloves follow his hands.
It can be run again and again: the untouched skin is kept in the model."""
import os,sys
os.environ['MODEL']=NAME=sys.argv[1]
import numpy as np,muscle as M,gloves as H
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation as Ro
from headtex import nz
GIRTH,CUT,THICK={'crew_m':(.89,.75,.85),'crew_f':(.70,.40,.25),'ref':(.92,.9,.85)}[NAME]      # next to the fighter's: forearm, its muscles, hands
S3,G,BN,V,W,REST=M.S3,M.G,M.BN,M.V,M.VW,H.REST
def knuckles(q):
    """the heads of the hand bones, with the tendons that run to them, on the left hand"""
    o=np.zeros(len(q));h=REST[BN.index('hand_l')][:3,3]
    for b in H.FINGERS:
        for i,mm,r in(('1',1.7,.0075),('2',.8,.0055)):
            R=REST[BN.index(b+i+'_l')];l=(q-R[:3,3])@R[:3,:3];up=S3(.0,.006,l[:,2]);o+=up*mm*.001*np.exp(-((l[:,0]/r)**2+(l[:,1]/r)**2))
        R=REST[BN.index(b+'1_l')];l=(q-R[:3,3])@R[:3,:3];t=nz((h-R[:3,3])@R[:3,:3]);a=l@t;o+=S3(0,.006,l[:,2])*.0007*S3(.0,.012,a)*S3(.065,.035,a)*np.exp(-(((l-np.outer(a,t))[:,0])/.0032)**2)
    return o
def relax():
    """in every clip the hands hang the way loose hands do: fingers together, curled more toward the little one, thumb close by. A hand that stops a fight is open"""
    h=np.linalg.inv(REST[BN.index('hand_l')]);way=lambda b:(lambda d:np.degrees(np.arctan2(d[0],d[1])))((h@REST[BN.index(b+'1_l')])[:3,1]);mid=way('middle')
    for a in G['animations']:
        k=.45 if a['name'] in('ref_stop','ref_go','ref_raise','ref_raise_l') else 1
        for c in a['channels']:
            n=G['nodes'][c['target']['node']];b,s=n['name'][:-2],n['name'][-1];f=b[:-1]
            if c['target']['path']!='rotation' or f not in H.FINGERS+('thumb',):continue
            i=int(b[-1])-1
            if f=='thumb':v=np.array([(-10,16,6),(-14,0,0),(-20,0,0)][i],float)
            else:j=H.FINGERS.index(f);v=np.array([-k*((16,22,27,31)[j],(26,31,34,36)[j],(12,15,17,18)[j])[i],0,(way(f)-mid)*.6 if i==0 else 0])
            q=Ro.from_quat(n.get('rotation',[0,0,0,1]))*Ro.from_rotvec(np.radians(v*([1,1,1] if s=='l' else [1,-1,-1])));y=a['samplers'][c['sampler']];y['output']=M.raw_(np.tile(q.as_quat().astype(np.float32),(G['accessors'][y['input']]['count'],1)),5126,'VEC4')
if __name__=='__main__':
    left=V[:,0]>0;m=np.where(left[:,None],V,V*H.FLIP);w=np.where(left[:,None],W,W[:,H.SWAP])      # everything as a left arm
    e,h=M.HEAD['farm_l'],M.HEAD['hand_l'];arm=M.ARM;t=((m-e)@nz(h-e))/np.linalg.norm(h-e);on=w[:,[i for i,b in enumerate(BN) if b.endswith('_l') and b[:4] in('hand','thum','inde','midd','ring','pink')]].sum(1)*arm
    q=M.forearm(V,GIRTH,CUT);q=np.where(left[:,None],q,q*H.FLIP);q=q+H.thicker(m,w)*THICK*arm[:,None];near=arm*S3(-.42,-.12,t)*S3(1.10,1.0,t);q=q+(M.soft(q,M.A,.5,3)-q)*near[:,None]
    fold=arm*S3(-.42,-.22,t)*S3(.16,.02,t)*S3(.005,.030,(m-e)@nz(nz(h-e)-nz(e-M.HEAD['uarm_l'])));q=q+(M.soft(q,M.A,.5,16)-q)*fold[:,None]      # no ledge in the crook of the elbow
    n=M.normals(np.where(left[:,None],q,q*H.FLIP),M.f)*M.SIGN;n=np.where(left[:,None],n,n*H.FLIP);q=q+n*(knuckles(m)*on*(.8 if NAME!='crew_f' else .45))[:,None]
    q=np.where(left[:,None],q,q*H.FLIP);n=M.normals(q,M.f)*M.SIGN;n=nz(M.soft(n,M.A,.5,1));fade=arm*S3(-.45,-.25,t);far=M.soft(q,M.A,.65,26);rise=((q-far)*n).sum(1)*fade;near_=M.soft(q,M.A,.6,12);dent=np.clip(-((q-near_)*n).sum(1)/.0012,0,1)
    d,nail=H.fingers(m,w);hand=S3(.93,1.06,t)*(on>0)
    p=M.PRIM['skin_body'];a=p['attributes'];k=slice(M.at[0],M.at[1]);i=M.inv[k];z=fade[i,None];N=nz(n[i]*z+M.N[k]*(1-z));tg=M.keep('skin_bodyT',a['TANGENT'])
    M.store(M.P[k]+(q-V)[i],a['POSITION']);M.store(N,a['NORMAL']);M.store(np.c_[nz(tg[:,:3]-N*(tg[:,:3]*N).sum(1,keepdims=True)),tg[:,3]],a['TANGENT'])
    c=M.dense(a['COLOR_0'])/(255. if G['accessors'][a['COLOR_0']]['componentType']==5121 else 1.);c[:,1],c[:,2]=(np.clip(-rise/.0045,0,1)*(1-hand)*(1-.8*fold)+dent*hand)[i],np.clip(rise/.006,0,1)[i]
    a['COLOR_0'],a['TEXCOORD_2'],a['TEXCOORD_3']=M.store(c),M.store(d[i]),M.store(np.c_[nail,hand][i])
    if 'latex' in M.PRIM:
        p=M.PRIM['latex'];a=p['attributes'];x=M.keep('latexP',a['POSITION']);j=cKDTree(np.c_[M.P[k],M.dense(M.PRIM['skin_body']['attributes']['TEXCOORD_0'])*.3]).query(np.c_[x,M.dense(a['TEXCOORD_0'])*.3])[1];g=i[j]
        M.store(x+(q-V)[g]+N[j]*(.0011*S3(.935,.905,t[g]))[:,None],a['POSITION']);M.store(N[j],a['NORMAL']);a['TEXCOORD_2']=M.store(d[g]);a['TEXCOORD_3']=M.store(np.c_[dent,t][g])      # a rolled edge at the wrist
    relax();M.still_neck();M.face(M.MEN if NAME!='crew_f' else {});M.save();print(NAME,'skin moved by up to %.0f mm'%(np.linalg.norm(q-V,axis=1).max()*1000))
