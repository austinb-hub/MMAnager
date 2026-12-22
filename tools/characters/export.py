import paths
import sys,json,time,os
from people import *;import glb
from solve import *;from full import *
OUT=paths.OUT;CORNER=['kneel_talk','kneel_treat','stand','walk'];REFC=[n for n in('ref_idle','ref_low','ref_walk','ref_back','ref_run','ref_side_l','ref_side_r','ref_stop','ref_go','ref_raise','ref_raise_l','stand','walk')];which=sys.argv[1:] or ['fighter','crew_m','crew_f','ref'];meta={}
LIMB=dict(jab='h1',cross='h0',hook='h1',uppercut='h0',body_cross='h0',body_hook='h1',elbow='h0',low_kick='ft0',body_kick='ft0',head_kick='ft0',front_kick='ft1',knee='ft0')
for w in which:
    t=time.time()
    if w=='fighter':sh=Shapes(FIT,BODIES,FACES,EXPR);P_=fighter(sh)
    elif w=='ref':sh,P_=crew(CR,ref=True)
    else:sh,P_=crew(CF if w=='crew_f' else CM,w=='crew_f')
    C=Full(Solver(sh.R))
    if w=='fighter':D=C.build()
    else:D=C.crew()
    groundpass(C,sh);names=[n for n in D if (n in CORNER if w[:4]=='crew' else n in REFC if w=='ref' else n not in REFC+['kneel_talk','kneel_treat'] or n in('stand','walk'))]
    glb.write(OUT+w+'.glb',sh,P_,BN,PA,names,lambda n:C.sample(n,.92 if w=='fighter' else .30));print(w,'%.1fs'%(time.time()-t),len(names))
    for n in names:
        tt,p,m=D[n]
        if n in meta:continue
        meta[n]=dict(len=round(float(tt[-1]),3),loop=bool(m['loop']),hit=m['hit'],root=m.get('root'));meta[n].update({'hits':m['hits']} if m.get('hits') else {})
        if n in LIMB and w=='fighter':
            i=int(round(m['hit']*60));M=C.sv(frame_(p,i));k,s=LIMB[n][:-1],'rl'[int(LIMB[n][-1])];b={'h':'hand_','ft':'foot_'}[k]+s
            if n=='knee':b='shin_r'
            if n=='elbow':b='farm_r'
            meta[n].update(limb=b,at=[round(float(x),3) for x in M[BI[b],:3,3]])
if os.path.exists(OUT+'moves.json') and not set(which)>={'fighter','ref','crew_m'}:meta={**json.load(open(OUT+'moves.json')),**meta}
if 1:json.dump(meta,open(OUT+'moves.json','w'),indent=1,sort_keys=True)
