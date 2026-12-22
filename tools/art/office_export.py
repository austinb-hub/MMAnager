"""Exports the office: every collection of the 'office' scene becomes assets/models/office/<collection>.glb.
Read docs/office_3d.md first. Objects keep their place in the shared office/gym frame, nothing is re-centred.

Run inside Blender with tools/art/office.blend open (or with the 'office' scene in the session):
    exec(compile(open(r'<repo>/tools/art/office_export.py').read(), 'office_export.py', 'exec'), {'REPO': r'<repo>'})
Pass 'ONLY': ['lamp'] in that dict to export just some collections.
"""
import bpy, os

OUT = REPO + '/assets/models/office/'
S = bpy.data.scenes['office']
ONLY = globals().get('ONLY')
os.makedirs(OUT, exist_ok=True)

win = bpy.context.window
was = win.scene
win.scene = S
try:
    done = []
    for lc in S.view_layers[0].layer_collection.children:
        if ONLY and lc.name not in ONLY:
            continue
        S.view_layers[0].active_layer_collection = lc
        bpy.ops.export_scene.gltf(filepath=OUT + lc.name + '.glb', export_format='GLB', use_active_scene=True,
                                  use_active_collection=True, use_active_collection_with_nested=True,
                                  export_apply=True, export_yup=True, export_animations=False,
                                  export_materials='EXPORT', export_cameras=False, export_lights=False)
        done.append(lc.name)
finally:
    win.scene = was
print('exported', done)
