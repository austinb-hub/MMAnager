import numpy as np
def value_noise(P,s,seed):
    g=np.random.default_rng(seed).random((64,64,64)).astype(np.float32);q=P*s;i=np.floor(q).astype(int);f=(q-i).astype(np.float32);f=f*f*(3-2*f);o=0
    for a in(0,1):
        for b in(0,1):
            for c in(0,1):o=o+g[(i[:,0]+a)&63,(i[:,1]+b)&63,(i[:,2]+c)&63]*(f[:,0] if a else 1-f[:,0])*(f[:,1] if b else 1-f[:,1])*(f[:,2] if c else 1-f[:,2])
    return o
def fbm(P,s,seed,n=4):
    o=0;a=.5
    for k in range(n):o=o+a*value_noise(P,s*2**k,seed+k);a*=.5
    return o/(1-.5**n)
