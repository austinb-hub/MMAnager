"""Where the free source data lives. Set these before running, see README.md in this folder."""
import os,subprocess
HERE=os.path.dirname(os.path.abspath(__file__));REPO=os.path.normpath(HERE+'/../..')+'/'
OUT=os.environ.get('OUT',REPO+'assets/characters/')
MAKEHUMAN=os.environ.get('MAKEHUMAN','../makehuman')+'/makehuman/data/'
MPFB=os.environ.get('MPFB','../mpfb2')+'/src/mpfb/data/textures/'
CMU=os.environ.get('CMU_MOCAP','../cmu-mocap')+'/data/'
ACCAD=os.environ.get('ACCAD','../accad')+'/'
os.makedirs('tex',exist_ok=True)
def lib(n):
    so=HERE+f'/{n}.so'
    if not os.path.exists(so):subprocess.check_call(['gcc','-O3','-march=native','-ffast-math','-shared','-fPIC',HERE+f'/{n}.c','-o',so,'-lm'])
    return so
