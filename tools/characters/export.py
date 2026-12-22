import paths
import sys,json,time
from people import *;import glb
from solve import *;from clips import *
OUT=paths.OUT;CREWC=['kneel_talk','kneel_treat','stand','ref_idle','ref_stop','celebrate','dejected'];which=sys.argv[1:] or ['fighter','crew_m','crew_f'];meta={}
for w in which:
    t=time.time()
    if w=='fighter':sh=Shapes(FIT,BODIES,FACES,EXPR);P_=fighter(sh)
    else:sh,P_=crew(CF if w=='crew_f' else CM,w=='crew_f')
    C=Clips(Solver(sh.R));D=C.build();u=np.unique(BF);G=lambda *b:u[W0[u][:,[BI[x] for x in b]].sum(1)>.5]
    C.ground(sh.v,W0,{'f0':(G('foot_r','toes_r'),'ft0'),'f1':(G('foot_l','toes_l'),'ft1'),'h0':(G('hand_r'),'h0'),'h1':(G('hand_l'),'h1'),'l':(G('thigh_l','thigh2_l','shin_l','thigh_r','thigh2_r','shin_r','hips'),'pel')},np.linalg.inv(sh.R))
    names=[n for n in D if (n in CREWC if w!='fighter' else n not in('kneel_talk','kneel_treat','ref_idle','ref_stop'))]
    glb.write(OUT+w+'.glb',sh,P_,BN,PA,names,lambda n:C.sample(n,.92 if w=='fighter' else .30));print(w,'%.1fs'%(time.time()-t))
    if w=='fighter' or len(which)==1 or w=='crew_m':
        for n in names:
            tt,p,m=D[n]
            if n not in meta:meta[n]=dict(len=round(float(tt[-1]),3),loop=bool(m['loop']),hit=m['hit'],root=m.get('root'));meta[n].update({'hits':m['hits']} if m.get('hits') else {})
if len(which)==3:json.dump(meta,open(OUT+'moves.json','w'),indent=1,sort_keys=True)
