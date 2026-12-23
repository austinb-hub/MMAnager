import bpy,sys,time,numpy as np
i,o=sys.argv[sys.argv.index('--')+1:][:2];D=np.load(i);S=bpy.context.scene
for x in list(bpy.data.objects):bpy.data.objects.remove(x)
def mesh(n,q,t):
    m=bpy.data.meshes.new(n);m.from_pydata(np.c_[q[:,0],-q[:,2],q[:,1]].tolist(),[],t.tolist());m.update();x=bpy.data.objects.new(n,m);S.collection.objects.link(x);return x
b=mesh('body',D['b'],D['bt']);d=b.modifiers.new('d','DECIMATE');d.ratio=min(1,16000/len(D['bt']));bpy.context.view_layer.objects.active=b;b.select_set(True);bpy.ops.object.modifier_apply(modifier='d');print('collider',len(b.data.polygons));
v=np.zeros(len(b.data.vertices)*3);b.data.vertices.foreach_get('co',v);v=v.reshape(-1,3);from mathutils import kdtree;T=kdtree.KDTree(len(D['b']))
for n,x in enumerate(D['b']):T.insert((x[0],-x[2],x[1]),n)
T.balance();near=np.array([T.find(x)[1] for x in v]);d=(D['low']-D['b'])[near];down=np.c_[d[:,0],-d[:,2],d[:,1]];K=float(D['k'])
b.shape_key_add(name='rest')
def key(n,co,frames):
    s_=b.shape_key_add(name=n,from_mix=False);s_.data.foreach_set('co',co.astype(np.float32).ravel())
    for f,x in frames:s_.value=x;s_.keyframe_insert('value',frame=f)
def turned(a):      # the hips turn under the shoulders
    a=np.radians(a)*np.clip((1.24*K-v[:,2])/(.22*K),0,1);return np.c_[v[:,0]*np.cos(a)-v[:,1]*np.sin(a),v[:,0]*np.sin(a)+v[:,1]*np.cos(a),v[:,2]]
key('down',v+down,((1,0),(25,0),(60,1)));key('left',turned(16),((1,0),(25,0),(42,1),(62,0)));key('right',turned(-13),((1,0),(62,0),(76,1),(92,0)))
c=b.modifiers.new('c','COLLISION');b.collision.thickness_outer=.003;b.collision.thickness_inner=.02;b.collision.cloth_friction=30
s=mesh('shirt',D['q'],D['t']);g=s.vertex_groups.new(name='pin')
for k in np.nonzero(D['pin']>.01)[0]:g.add([int(k)],float(D['pin'][k]),'REPLACE')
m=s.modifiers.new('cloth','CLOTH');k=m.settings;k.quality=10;k.mass=.30;k.air_damping=2;k.tension_stiffness=k.compression_stiffness=20;k.shear_stiffness=8;k.bending_stiffness=1.6;k.tension_damping=k.compression_damping=k.shear_damping=12;k.bending_damping=1.;k.vertex_group_mass='pin'
z=m.collision_settings;z.collision_quality=3;z.distance_min=.003;z.use_self_collision=bool(int(__import__('os').environ.get('SELF','0')));z.self_distance_min=.003;z.self_friction=6
F=int(__import__('os').environ.get('FRAMES','110'));S.frame_end=F;m.point_cache.frame_end=F;t0=time.time()
for f in range(1,F+1):(S.frame_set(f),f%10==0 and print(f,round(time.time()-t0),flush=True))
e=s.evaluated_get(bpy.context.evaluated_depsgraph_get()).data;q=np.zeros(len(e.vertices)*3);e.vertices.foreach_get('co',q);q=q.reshape(-1,3);np.savez(o,q=np.c_[q[:,0],q[:,2],-q[:,1]]);print('took',time.time()-t0)
