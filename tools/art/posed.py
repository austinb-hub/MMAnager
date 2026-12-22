import sys,subprocess,numpy as np
sys.path.insert(0,'/home/claude/anim')
from moves import *
from skimage.measure import marching_cubes
def make(n,who,p):
    with open('/tmp/p.txt','w') as o:o.write('1\n0 0 0 0 0 0 -1\n%d '%who+' '.join('%.5f'%x for x in vec(p)))
    subprocess.check_call(['/home/claude/anim/m','g','/tmp/p.txt','.0062','-9','9','/tmp/pg.bin'],cwd='/home/claude/anim');d=np.fromfile('/tmp/pg.bin',np.float32);nx,ny,nz=map(int,d[:3]);h=d[6]
    v,f,_,_=marching_cubes(d[7:].reshape(nx,ny,nz),0,spacing=(h,)*3,gradient_direction='ascent');v=(v+d[3:6]).astype(np.float32);v.tofile('/tmp/pv.bin')
    subprocess.check_call(['/home/claude/anim/m','c','/tmp/p.txt','/tmp/pv.bin','/tmp/pc.bin'],cwd='/home/claude/anim');c=np.fromfile('/tmp/pc.bin',np.float32).reshape(-1,10)[:,7:]
    np.savez_compressed(f'/home/claude/r3d/{n}.npz',v=v,f=f.astype(np.int32),c=np.clip(c,0,1));print(n,len(v))
make('p_kick',0,at('body_kick',.36));make('p_sit',0,at('sit',0));make('p_kneel',2,at('kneel_treat',0));make('p_stand',0,at('stand',0));make('p_coach',2,at('stand',0));make('p_lie',0,at('rest',0));make('p_talk',2,at('kneel_talk',.45));make('p_stance2',1,at('idle',0));make('p_shoot',0,at('takedown_att',.42));make('p_shot',1,at('takedown_def',.42))
