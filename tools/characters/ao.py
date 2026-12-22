import sys;sys.argv=['x'];from bake import *
import bpy
def bake_ao(name,win,W,H,head):
    prev_=bpy.ops.wm.read_factory_settings(use_empty=True);S=bpy.context.scene;S.render.engine='CYCLES';S.cycles.samples=24;S.cycles.device='CPU'
    v=v1+normals(v1,f1)*D1[:,None];hf=head_faces(t1,T1@B.vt);uvv=T1@B.vt
    me=bpy.data.meshes.new('b');me.from_pydata(v.tolist(),[],f1.tolist());ul=me.uv_layers.new(name='u');u=(uvv[t1.ravel()]-[win[0],win[1]])/[win[2],win[3]]
    keep=hf if head else ~hf;u=u.reshape(-1,4,2);u[~keep]=-5-0*u[~keep];ul.data.foreach_set('uv',u.ravel().astype(np.float32));me.polygons.foreach_set('use_smooth',np.ones(len(f1),bool));me.update();o=bpy.data.objects.new('b',me);S.collection.objects.link(o)
    im=bpy.data.images.new('ao',W,H,float_buffer=False);mt=bpy.data.materials.new('m');mt.use_nodes=True;nd=mt.node_tree.nodes.new('ShaderNodeTexImage');nd.image=im;mt.node_tree.nodes.active=nd;me.materials.append(mt)
    w=bpy.data.worlds.new('w');S.world=w;w.light_settings.distance=.35;bpy.context.view_layer.objects.active=o;o.select_set(True);S.render.bake.margin=6;bpy.ops.object.bake(type='AO')
    px=np.empty(W*H*4,np.float32);im.pixels.foreach_get(px);a=px.reshape(H,W,4)[::-1,:,0];a=cv2.bilateralFilter(np.ascontiguousarray(a),7,.15,3);np.save(f'tex/ao_{name}.npy',a);cv2.imwrite(f'tex/ao_{name}.png',a*255)
bake_ao('body',(0,0,1,1),1024,1024,False);bake_ao('head',(HU0,HV0,HU,HV),1024,1024,True)
