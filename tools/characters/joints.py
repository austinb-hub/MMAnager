"""Measures every clip: how far each joint is from the way the body was modelled, and how fast it turns. python3 joints.py [clip ...]
The limits themselves are LIM in solve.py. characters/body_layer.gd has the same ones for the running game, and tests/joints.tscn checks real fights."""
import sys
from solve import *
def twist(R,ax=1):
    """angle about the bone's own axis, and what is left over"""
    q=Ro.from_matrix(R).as_quat();t=np.zeros(4);t[ax]=q[ax];t[3]=q[3];n=np.linalg.norm(t)
    if n<1e-6:return 180.,180.
    t/=n;a=np.degrees(2*np.arctan2(t[ax],t[3]));a=(a+180)%360-180;s=Ro.from_quat(q)*Ro.from_quat(t).inv();return a,s
def joints(M,R):
    o={}
    for k,sg in(('r',-1),('l',1)):
        rel=lambda a,b:(np.linalg.inv(R[BI[a],:3,:3])@R[BI[b],:3,:3]).T@(np.linalg.inv(M[BI[a],:3,:3])@M[BI[b],:3,:3])
        # ankle: in the shin's frame, so yaw is about the shin
        r=M[BI['shin2_'+k],:3,:3].T@M[BI['foot_'+k],:3,:3]@R[BI['foot_'+k],:3,:3].T@R[BI['shin2_'+k],:3,:3];t,s=twist(r);v=np.degrees(s.as_rotvec());o['foot_yaw_'+k]=t*sg;o['foot_pitch_'+k]=v[0];o['foot_roll_'+k]=v[2]*sg
        r=M[BI['thigh2_'+k],:3,:3].T@M[BI['shin_'+k],:3,:3]@R[BI['shin_'+k],:3,:3].T@R[BI['thigh2_'+k],:3,:3];e=Ro.from_matrix(r).as_euler('xyz',degrees=True);o['knee_'+k]=e[0];o['knee_side_'+k]=np.hypot(e[1],e[2])
        r=M[BI['hips'],:3,:3].T@M[BI['thigh2_'+k],:3,:3]@R[BI['thigh2_'+k],:3,:3].T@R[BI['hips'],:3,:3];t,s=twist(r);v=np.degrees(s.as_rotvec());o['hip_twist_'+k]=t*sg;o['hip_flex_'+k]=-v[0];o['hip_side_'+k]=v[2]*sg
        r=M[BI['farm_'+k],:3,:3].T@M[BI['hand_'+k],:3,:3]@R[BI['hand_'+k],:3,:3].T@R[BI['farm_'+k],:3,:3];t,s=twist(r);o['hand_twist_'+k]=t*sg;o['wrist_'+k]=np.degrees(s.magnitude())
        r=M[BI['uarm2_'+k],:3,:3].T@M[BI['farm_'+k],:3,:3]@R[BI['farm_'+k],:3,:3].T@R[BI['uarm2_'+k],:3,:3];e=Ro.from_matrix(r).as_euler('xyz',degrees=True);o['elbow_'+k]=e[0];o['elbow_side_'+k]=np.hypot(e[1],e[2])
    return o
UP=dict(thigh2='hips',shin='thigh2',foot='shin2',uarm2='chest',farm='uarm2',hand='farm')
def whips(sv,tt,p,fr):
    out={};last=None
    for i in range(len(tt)):
        M=sv(fr(p,i));q={}
        for k in'rl':
            for b,u in UP.items():q[b+'_'+k]=M[BI[u if u in('hips','chest') else u+'_'+k],:3,:3].T@M[BI[b+'_'+k],:3,:3]
        if last:
            for b in q:
                a=np.degrees(Ro.from_matrix(last[b].T@q[b]).magnitude());out.setdefault(b,[]).append(a)
        last=q
    return out
if __name__=='__main__':
    from pv import SV,SH;from sheet2 import moves_;from fc import frame_
    S,D=moves_();ks=['foot_yaw','foot_pitch','foot_roll','knee','hip_twist','hand_twist','elbow'];print('%-22s'%'clip'+' '.join('%13s'%k for k in ks)+'  fastest turn in 1/60 s')
    for n in sys.argv[1:] or D:
        tt,p,m=D[n];J=[joints(SV(frame_(p,i)),SH.R) for i in range(0,len(tt),3)];W=whips(SV,tt,p,frame_);b=max(W,key=lambda k:max(W[k]))
        print('%-22s'%n+' '.join('%13s'%('%4.0f..%4.0f'%(min(j[k+x] for j in J for x in('_r','_l')),max(j[k+x] for j in J for x in('_r','_l')))) for k in ks)+'  %s %.0f'%(b,max(W[b])))
