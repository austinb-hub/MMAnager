"""Draws the desk, the main menu picture, in the same poster print as the game.

Run it inside Blender 5 (in a new scene, nothing else in the file is touched):
    exec(compile(open(r'<repo>/tools/art/desk.py').read(), 'desk.py', 'exec'), {'REPO': r'<repo>'})
Writes assets/ui/desk.png. SCALE 1 is a quick look, 2 is the real one. Objects have to stay where
desk/spots.json says they are, or the buttons miss them.

Three renders without any soft light (flat inks, sun, lamp) are put together by the same rules as
fight/poster.gdshaderinc and fight/outline.gdshader. The window is a hole, the live gym shows through it.
"""
import bpy, bmesh, math, random, tempfile
import numpy as np, OpenImageIO as oiio
from mathutils import Vector

SCALE = globals().get('SCALE', 2)
OUT = globals().get('OUT', REPO + '/assets/ui/desk.png')
W, H = 1920, 1080
TMP = tempfile.mkdtemp()
INK, PAPER = '17120f', 'f0e3c4'

old = bpy.data.scenes.get('MMA Desk')
if old:
    for o in list(old.objects): bpy.data.objects.remove(o)
    bpy.data.scenes.remove(old)
for coll in (bpy.data.materials, bpy.data.meshes, bpy.data.curves, bpy.data.lights, bpy.data.cameras, bpy.data.worlds):
    for d in [d for d in coll if d.name.startswith('desk.') and d.users == 0]: coll.remove(d)
S = bpy.data.scenes.new('MMA Desk')
C = S.collection
random.seed(3)

# ------------------------------------------------------------------ inks and shapes

def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x < .04045 else ((x + .055) / 1.055) ** 2.4 for x in c) + (1,)

inks = {}
def ink(h, img=None, second=None, scale=(1, 1, 1), size=6.0, cover=.5):
    """One flat ink; `second` is printed over it in blots stretched by `scale` (wood grain, cork)."""
    key = (h, img, second, scale, size, cover)
    if key in inks: return inks[key]
    m = inks[key] = bpy.data.materials.new('desk.ink')
    m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    N.clear()
    e, o = N.new('ShaderNodeEmission'), N.new('ShaderNodeOutputMaterial')
    L.new(e.outputs[0], o.inputs[0])
    e.inputs[0].default_value = lin(h)
    if img:
        t = N.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(img, check_existing=True)
        L.new(t.outputs[0], e.inputs[0])
    if second:
        tc, mp, n, r = N.new('ShaderNodeTexCoord'), N.new('ShaderNodeMapping'), N.new('ShaderNodeTexNoise'), N.new('ShaderNodeValToRGB')
        mp.inputs['Scale'].default_value = scale
        n.inputs['Scale'].default_value = size; n.inputs['Detail'].default_value = 1.5
        r.color_ramp.interpolation = 'CONSTANT'
        r.color_ramp.elements[0].color = lin(h)
        r.color_ramp.elements[1].position = cover; r.color_ramp.elements[1].color = lin(second)
        L.new(tc.outputs['Object'], mp.inputs[0]); L.new(mp.outputs[0], n.inputs['Vector'])
        L.new(n.outputs[0], r.inputs[0]); L.new(r.outputs[0], e.inputs[0])
    return m

GROUP = [0]
def group():
    """Everything made from here on is one thing: no line between its parts unless there is an edge."""
    GROUP[0] += 1

def put(o, m, loc=(0, 0, 0), rot=(0, 0, 0), par=None, bev=0, smooth=False):
    C.objects.link(o)
    o.location, o.rotation_euler, o.parent = loc, [math.radians(a) for a in rot], par
    o.pass_index = GROUP[0]
    if m: o.data.materials.append(m)
    if bev:
        b = o.modifiers.new('b', 'BEVEL'); b.width = bev; b.segments = 4; b.limit_method = 'ANGLE'
    if (smooth or bev) and o.type == 'MESH':
        for p in o.data.polygons: p.use_smooth = True
        if bev: o.modifiers.new('w', 'WEIGHTED_NORMAL')
    return o

def mesh(f, m, **k):
    me = bpy.data.meshes.new('desk.m'); b = bmesh.new(); f(b); b.to_mesh(me); b.free()
    return put(bpy.data.objects.new('desk.o', me), m, **k)
def box(l, s, m, rot=(0, 0, 0), bev=.004, par=None):
    def f(b): bmesh.ops.create_cube(b, size=1); bmesh.ops.scale(b, vec=s, verts=b.verts)
    return mesh(f, m, loc=l, rot=rot, bev=bev, par=par)
def cyl(l, r, h, m, rot=(0, 0, 0), bev=.003, r2=None, par=None, caps=True):
    return mesh(lambda b: bmesh.ops.create_cone(b, cap_ends=caps, segments=72, radius1=r, radius2=r if r2 is None else r2, depth=h), m, loc=l, rot=rot, bev=bev, par=par, smooth=True)
def sph(l, s, m, rot=(0, 0, 0), par=None):
    def f(b): bmesh.ops.create_uvsphere(b, u_segments=64, v_segments=32, radius=1); bmesh.ops.scale(b, vec=s, verts=b.verts)
    return mesh(f, m, loc=l, rot=rot, par=par, smooth=True)
def tor(l, r, q, m, rot=(0, 0, 0), par=None):
    def f(b):
        n, k = 72, 20
        v = [[b.verts.new(((r + q * math.cos(j * math.tau / k)) * math.cos(i * math.tau / n), (r + q * math.cos(j * math.tau / k)) * math.sin(i * math.tau / n), q * math.sin(j * math.tau / k))) for j in range(k)] for i in range(n)]
        for i in range(n):
            for j in range(k): b.faces.new((v[i][j], v[(i + 1) % n][j], v[(i + 1) % n][(j + 1) % k], v[i][(j + 1) % k]))
    return mesh(f, m, loc=l, rot=rot, par=par, smooth=True)
def tube(pts, r, m, par=None):
    c = bpy.data.curves.new('desk.c', 'CURVE'); c.dimensions = '3D'; c.bevel_depth = r; c.bevel_resolution = 8; c.resolution_u = 24
    s = c.splines.new('NURBS'); s.points.add(len(pts) - 1); s.use_endpoint_u = True; s.order_u = min(4, len(pts))
    for p, q in zip(s.points, pts): p.co = (*q, 1)
    return put(bpy.data.objects.new('desk.o', c), m, par=par)
def empty(l, rz=0, par=None):
    e = bpy.data.objects.new('desk.e', None); C.objects.link(e); e.location = l; e.rotation_euler = (0, 0, math.radians(rz)); e.parent = par
    return e

# Flat art on a sheet: x right, y up, in metres from the middle of the sheet. `z` keeps the layers apart.
def quad(x, y, w, h, m, par, z=.0004, lean=0.0, turn=0.0):
    def f(b): b.faces.new([b.verts.new(p) for p in ((-w / 2 - lean, -h / 2, 0), (w / 2 - lean, -h / 2, 0), (w / 2 + lean, h / 2, 0), (-w / 2 + lean, h / 2, 0))])
    return mesh(f, m, loc=(x, y, z), rot=(0, 0, turn), par=par)
def sheet(l, w, h, m, rot=(0, 0, 0), par=None):
    o = empty(l, par=par); o.rotation_euler = [math.radians(a) for a in rot]
    q = quad(0, 0, w, h, m, o, 0)
    u = q.data.uv_layers.new()
    for i, c in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))): u.data[i].uv = c
    return o
def stroke(pts, w, m, par, z=.0006):
    for a, b in zip(pts, pts[1:]):
        d = math.dist(a, b)
        quad((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, d + w * .6, w, m, par, z, turn=math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])))
def blob(pts, m, par, z=.0008):
    mesh(lambda b: b.faces.new([b.verts.new((x, y, z)) for x, y in pts]), m, par=par)
def ring(x, y, rx, ry, w, m, par, n=40, a0=0, a1=360, z=.0006):
    stroke([(x + rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)), y + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)], w, m, par, z)
FONT = bpy.data.fonts.load(REPO + '/assets/fonts/Archivo-CondensedBlackItalic.ttf', check_existing=True)
def text(s, x, y, size, m, par, z=.0008, align='CENTER'):
    c = bpy.data.curves.new('desk.t', 'FONT'); c.body = s; c.font = FONT; c.size = size; c.align_x = align; c.align_y = 'CENTER'
    return put(bpy.data.objects.new('desk.o', c), m, loc=(x, y, z), par=par)

# ------------------------------------------------------------------ the office

ink_, paper, red, gold, blue = ink(INK), ink(PAPER), ink('c8321f'), ink('e2a832'), ink('2a62a8')
steel, dark = ink('a9b3ac'), ink('2b2b30')
no_shadow = []

def desk():
    group(); wood = ink('b5672a', second='8f4c1d', scale=(.9, 13, 13), size=3.4, cover=.56)
    box((0, .36, .735), (2.3, 1.02, .05), wood, bev=.008)
    group(); box((0, -.13, .62), (2.2, .03, .2), ink('8f4c1d'))
    # the wall, built round the window hole
    group(); wall, frame, Y = ink('8a3a27'), ink('e0cfa6'), 1.02
    X0, X1, Z0, Z1 = -.56, .60, 1.10, 1.98
    for x, z, w, h in ((-1.78, 1.5, 2.44, 3), (1.8, 1.5, 2.4, 3), (.02, .55, 1.16, 1.1), (.02, 2.5, 1.16, 1.04)): box((x, Y, z), (w, .08, h), wall, bev=0)
    group()
    for x in (X0, X1): box((x, Y - .03, (Z0 + Z1) / 2), (.045, .09, Z1 - Z0 + .05), frame, bev=0)
    for z in (Z0, Z1): box((.02, Y - .03, z), (X1 - X0 + .05, .1, .045), frame, bev=0)
    # calendar
    group(); c = sheet((-.90, .974, 1.56), .44, .545, paper, (90, 0, 1.5))
    quad(0, .235, .44, .075, red, c); text('FIGHT CAMP', 0, .233, .066, paper, c)
    dx, dy = .059, .079
    for i, d in enumerate('MTWTFSS'): text(d, (i - 3) * dx, .168, .034, ink_, c)
    for i in range(8): stroke([((i - 3.5) * dx, .140), ((i - 3.5) * dx, .140 - 5 * dy)], .0022, ink('8f836a'), c)
    for j in range(6): stroke([(-3.5 * dx, .140 - j * dy), (3.5 * dx, .140 - j * dy)], .0022, ink('8f836a'), c)
    for n in range(17):
        x, y, k = (n % 7 - 3) * dx, .140 - (n // 7 + .5) * dy, .019
        a, b = random.uniform(-.004, .004), random.uniform(-.004, .004)
        stroke([(x - k, y + k * 1.2 + a), (x + k, y - k * 1.2 + b)], .0062, red, c); stroke([(x - k + b, y - k * 1.2), (x + k, y + k * 1.2 + a)], .0062, red, c)
    ring(2 * dx, .140 - 3.5 * dy, .026, .029, .0055, red, c)
    # corkboard with three of the team
    group(); box((.98, .972, 1.575), (.60, .02, .50), ink('4c2a16'), bev=0)
    group(); box((.98, .965, 1.575), (.555, .02, .455), ink('d3984f', second='b57c39', size=90, cover=.60), bev=0)
    for i, (x, z, r, who) in enumerate(((.80, 1.60, -4, 'hank'), (.985, 1.585, 3, 'duda'), (1.165, 1.61, -2, 'lou'))):
        group(); p = sheet((x, .950 - .003 * i, z), .165, .198, paper, (90, r, 0))
        f = sheet((0, .014, .0005), .142, .142, ink(PAPER, img=REPO + '/assets/ui/staff_%s.jpg' % who), par=p)
        for l, (u, v) in zip(f.children[0].data.uv_layers[0].data, ((.14, .50), (.86, .50), (.86, .98), (.14, .98))): l.uv = (u, v)
        group(); sph((x, .942, z + .094), (.009, .009, .009), red)
    # lamp
    group(); lm = ink('2f7a63')
    cyl((-.86, .70, .775), .095, .03, lm, bev=.01)
    tube([(-.86, .70, .78), (-.90, .76, 1.05), (-.92, .74, 1.26), (-.80, .62, 1.33), (-.70, .55, 1.27)], .011, gold)
    group(); sh = empty((-.66, .52, 1.235)); sh.rotation_euler = (math.radians(-24), math.radians(-30), 0)
    o = cyl((0, 0, 0), .115, .13, lm, r2=.036, par=sh, bev=0, caps=False); o.modifiers.new('s', 'SOLIDIFY').thickness = .004
    cyl((0, 0, .075), .038, .03, lm, par=sh)
    group(); no_shadow.append(cyl((0, 0, -.004), .110, .122, ink('f3c765'), r2=.032, par=sh, bev=0, caps=False))
    group(); no_shadow.append(sph((0, 0, -.022), (.034, .034, .040), ink('fff0c0'), par=sh))
    l = bpy.data.lights.new('desk.lamp', 'SPOT'); l.energy = 60; l.spot_size = math.radians(118); l.spot_blend = 0; l.shadow_soft_size = 0
    q = bpy.data.objects.new('desk.lamp', l); q.parent = sh; q.location = (0, 0, -.03); C.objects.link(q)
    # phone
    group(); P, R = empty((-.43, .50, .76), 14), (7, 0, 0)
    box((0, 0, .03), (.21, .22, .05), dark, rot=R, bev=.014, par=P)
    group(); box((-.068, 0, .085), (.050, .235, .03), dark, rot=R, bev=.014, par=P)
    for s in (-1, 1): box((-.068, s * .092, .072), (.058, .055, .045), dark, rot=R, bev=.016, par=P)
    for i in range(3):
        for j in range(4): group(); box((.008 + i * .032, -.066 + j * .029, .058 + (-.066 + j * .029) * .12), (.023, .019, .010), paper, rot=R, bev=.003, par=P)
    group(); box((.04, .070, .068), (.090, .034, .006), ink('9fc79a'), rot=R, bev=0, par=P)
    group(); sph((.09, .098, .075), (.009, .009, .008), red, par=P)
    group(); tube([(-.09, -.12, .03), (-.15, -.16, .012), (-.19, -.10, .012), (-.20, .02, .012), (-.15, .10, .012), (-.10, .11, .02)], .006, dark, par=P)
    # clipboard with his report
    group(); B = empty((-.03, .17, .762), -5); box((0, 0, .004), (.30, .41, .008), ink('7d4a24'), par=B)
    group(); c = sheet((0, -.008, .0095), .272, .362, paper, par=B)
    quad(0, .138, .252, .038, ink_, c); text('FIGHTER REPORT', 0, .137, .037, paper, c)
    quad(-.070, .062, .100, .092, ink('b8a884'), c)
    blob([(-.070 + .014 * math.cos(i * math.tau / 24), .080 + .018 * math.sin(i * math.tau / 24)) for i in range(24)], ink_, c)
    blob([(-.114, .017), (-.026, .017), (-.030, .044), (-.040, .053), (-.060, .058), (-.062, .068), (-.078, .068), (-.080, .058), (-.100, .053), (-.110, .044)], ink_, c)
    for i, (t, k) in enumerate((('BOXING', .8), ('WRESTLING', .55), ('CARDIO', .7), ('CHIN', .85))):
        y = .098 - i * .025
        text(t, -.008, y, .0155, ink_, c, align='LEFT'); quad(.0585, y - .0115, .133, .005, ink('cdbd97'), c); quad(-.008 + .133 * k / 2, y - .0115, .133 * k, .005, red, c, z=.0008)
    for j in range(5):
        x, y, end = -.112, -.022 - j * .030, random.uniform(.06, .112)
        while x < end:                                       # words of handwriting
            n = random.randint(4, 9)
            stroke([(x + i * .0042, y + random.choice((-.0045, -.002, .002, .0045, .007))) for i in range(n)], .0022, blue, c)
            x += n * .0042 + .008
    group(); box((0, .185, .018), (.12, .035, .014), steel, par=B); cyl((0, .192, .032), .008, .075, steel, rot=(0, 90, 0), par=B)
    group(); cyl((.185, -.02, .012), .0065, .17, gold, rot=(90, 0, 12), par=B)
    # gloves and wraps
    G = empty((-.60, .17, .76))
    def glove(x, y, rz, fl):
        e = empty((x, y, 0), rz, G)
        group(); sph((0, .035, .064), (.064, .086, .062), red, par=e); cyl((0, -.055, .055), .046, .09, red, rot=(90, 0, 0), r2=.053, bev=.008, par=e)
        group(); sph((fl * .060, .008, .064), (.025, .050, .029), red, rot=(0, 0, fl * -16), par=e)
        group(); cyl((0, -.108, .055), .049, .036, paper, rot=(90, 0, 0), par=e)
        group(); cyl((0, -.1265, .055), .040, .002, ink('5e1712'), rot=(90, 0, 0), bev=0, par=e)
    glove(-.085, .02, 18, 1); glove(.075, .0, -20, -1)
    for x, y, r in ((.205, -.105, .034), (.135, -.145, .030)):
        group(); cyl((x, y, .022), r, .044, paper, bev=.006, par=G)
        for k in (.35, .6, .85): ring(x, y, r * k, r * k, .0024, ink('8f836a'), G, z=.0446)
    # blueprint, the way into the gym menu
    group(); Q = empty((.075, .60, .7615), 7); line = ink('d9e6ea')
    c = sheet((0, 0, .001), .46, .295, blue, par=Q)
    def rect(x, y, w, h, t): stroke([(x, y), (x + w, y), (x + w, y + h), (x, y + h), (x, y)], t, line, c)
    rect(-.189, -.083, .373, .194, .0034); rect(-.170, -.004, .133, .097, .0026)
    ring(.092, .030, .060, .060, .0026, line, c, n=10)
    for i in range(4): ring(-.152 + i * .037, -.048, .010, .010, .0026, line, c, n=20)
    text('THE GYM', .118, -.114, .046, line, c)
    group(); cyl((-.235, 0, .016), .016, .30, blue, rot=(90, 0, 0), par=Q); group(); cyl((.235, 0, .013), .013, .30, blue, rot=(90, 0, 0), par=Q)
    group(); cyl((.10, -.19, .012), .0065, .17, red, rot=(90, 0, 70), par=Q)
    # television and tapes
    group(); V = empty((.70, .60, .76), -16); box((0, 0, .17), (.42, .34, .32), ink('39424a'), bev=.02, par=V)
    group(); box((-.035, -.168, .18), (.325, .02, .262), ink_, bev=.012, par=V)
    group(); s = sheet((-.035, -.1795, .18), .292, .226, ink(PAPER, img=REPO + '/tools/art/desk_tv.png'), (90, 0, 0), V)
    no_shadow.append(s.children[0]); quad(-.098, .088, .070, .028, ink_, s); text('PLAY', -.098, .0875, .028, paper, s)
    for z in (.26, .205): group(); cyl((.17, -.172, z), .018, .02, paper, rot=(90, 0, 0), par=V)
    for i in range(4): box((.17, -.171, .145 - i * .016), (.05, .004, .006), ink_, bev=0, par=V)
    for i, (r, k) in enumerate(((4, paper), (-5, gold), (8, red))):
        group(); e = empty((.955, .40, .774 + i * .027), -14 + r); box((0, 0, 0), (.19, .105, .025), dark, bev=.002, par=e); box((0, -.0532, 0), (.15, .001, .017), k, bev=0, par=e)
    # recovery: pills, tape, ice pack
    group(); M = empty((.345, .24, .76)); cyl((0, 0, .045), .030, .09, ink('dd6f1c'), par=M); cyl((0, 0, .046), .0306, .045, paper, bev=0, par=M)
    group(); cyl((0, 0, .102), .034, .027, paper, par=M)
    group(); tor((.085, -.055, .018), .028, .016, paper, par=M)
    group(); sph((.02, -.135, .02), (.085, .055, .022), ink('3f8fd0'), rot=(0, 0, 16), par=M)
    # cash tin
    group(); K = empty((.68, .13, .76), -10); gr = ink('2f6b45')
    box((0, 0, .006), (.27, .19, .012), gr, par=K)
    for a, b in (((0, -.09, .04), (.27, .008, .07)), ((0, .09, .04), (.27, .008, .07)), ((-.131, 0, .04), (.008, .19, .07)), ((.131, 0, .04), (.008, .19, .07))): box(a, b, gr, bev=0, par=K)
    group(); box((0, .127, .128), (.272, .012, .19), gr, rot=(-16, 0, 0), par=K)
    for x, n in ((-.068, 7), (.052, 5)):
        for i in range(n): group(); box((x, -.005 + .003 * (i % 3), .016 + i * .0075), (.100, .155, .006), ink('a9c48c'), rot=(0, 0, (i * 7) % 9 - 4), bev=0, par=K)
        group(); box((x, 0, .016 + n * .0075), (.030, .158, .003), paper, bev=0, par=K)
    # mug
    group(); U = empty((-.30, .76, .76), 30); cyl((0, 0, .05), .041, .10, paper, bev=.006, par=U); tor((.05, 0, .05), .026, .007, paper, rot=(90, 0, 0), par=U)
    group(); cyl((0, 0, .0985), .035, .004, ink('3a1c10'), bev=0, par=U)

desk()
sun = bpy.data.objects.new('desk.sun', bpy.data.lights.new('desk.sun', 'SUN')); C.objects.link(sun)
sun.data.angle = 0; sun.data.energy = 3; sun.rotation_euler = Vector((.50, .42, -1)).to_track_quat('-Z', 'Y').to_euler()
cam = bpy.data.objects.new('desk.cam', bpy.data.cameras.new('desk.cam')); C.objects.link(cam); S.camera = cam
cam.data.lens = 25.5; cam.location = (.02, -1.16, 1.70); cam.rotation_euler = (Vector((.02, .62, 1.045)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
S.world = bpy.data.worlds.new('desk.world'); S.world.use_nodes = True; S.world.node_tree.nodes['Background'].inputs[0].default_value = (0, 0, 0, 1)

S.view_layers[0].update()

# ------------------------------------------------------------------ three renders

white = bpy.data.materials.new('desk.white'); white.use_nodes = True
N = white.node_tree.nodes; N.clear(); d, o = N.new('ShaderNodeBsdfDiffuse'), N.new('ShaderNodeOutputMaterial'); white.node_tree.links.new(d.outputs[0], o.inputs[0]); d.inputs[0].default_value = (1, 1, 1, 1)
for o in no_shadow: o.visible_shadow = False
V = S.view_layers[0]; V.use_pass_z = V.use_pass_normal = V.use_pass_object_index = True
R = S.render; R.engine = 'CYCLES'; R.film_transparent = True; R.resolution_x, R.resolution_y, R.resolution_percentage = W * SCALE, H * SCALE, 100
Y_ = S.cycles; Y_.samples = 1; Y_.use_denoising = False; Y_.use_adaptive_sampling = False; Y_.max_bounces = 0; Y_.pixel_filter_type = 'BOX'; Y_.filter_width = .01
F = R.image_settings
if hasattr(F, 'media_type'): F.media_type = 'MULTI_LAYER_IMAGE'
F.file_format = 'OPEN_EXR_MULTILAYER'; F.color_depth = '32'

def shoot(name, mat, sun_on, lamp_on):
    V.material_override = mat
    sun.hide_render = not sun_on
    bpy.data.objects[[o.name for o in S.objects if o.type == 'LIGHT' and o != sun][0]].hide_render = not lamp_on
    R.filepath = TMP + '/' + name + '.exr'
    bpy.ops.render.render(write_still=True, scene=S.name)
    f = oiio.ImageInput.open(R.filepath); out, i = {}, 0
    while f.seek_subimage(i, 0):
        sp = f.spec(); a = np.nan_to_num(np.asarray(f.read_image(i, 0, 0, sp.nchannels, 'float')), posinf=1e6)
        a = a.reshape(sp.height, sp.width, sp.nchannels)
        for c, n in enumerate(sp.channelnames): out['.'.join((sp.get_string_attribute('name') + '.' + n).split('.')[-2:])] = a[..., c]
        i += 1
    f.close()
    return out
flat = shoot('flat', None, False, False)
key = shoot('key', white, True, False)
lamp = shoot('lamp', white, False, True)
V.material_override = None
CH = list(flat)

# ------------------------------------------------------------------ the print

def get(d, p, cs): return np.stack([d[p + '.' + c] for c in cs], -1)
def step(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
col, alpha = get(flat, 'Combined', 'RGB'), flat['Combined.A']
z, n, idx = flat['Depth.V'] if 'Depth.V' in flat else flat['Depth.Z'], get(flat, 'Normal', 'XYZ'), flat.get('Object Index.V', flat.get('Object Index.X'))
M3 = np.array(cam.matrix_world.to_3x3().inverted()); view = n @ M3.T
k = np.array((-.62, .62, .48)); k /= np.linalg.norm(k)
dark = 1 - step(.24, .66, (view @ k) * .5 + .5)
hit = key['Combined.R'] > .001                                 # the sun reaches it
pool = lamp['Combined.R'] > .06                                # the lamp does
glow = np.isin(idx, [o.pass_index for o in no_shadow])
shade = (dark > .27) | (~hit)
black = (dark > .80) & ~pool
SHADE, NIGHT = np.array((.50, .40, .38)), np.array((.46, .40, .46))
out = col * np.where((shade & ~glow)[..., None], SHADE, 1) * np.where((pool | glow)[..., None], 1, NIGHT)
inkc = np.array(lin(INK)[:3])
out = np.where((black & ~glow)[..., None], inkc, out)

inv = 1 / np.maximum(z, 1e-3) * (alpha > .5)
line = np.zeros(z.shape)
for a in range(4):
    ax, ay = math.cos(a * math.pi / 4), math.sin(a * math.pi / 4)
    def at(v, r, s=1):
        x, y = round(ax * r * SCALE) * s, round(ay * r * SCALE) * s
        return np.roll(v, (y, x), (0, 1))
    p, m = at(inv, 1.9), at(inv, 1.9, -1)
    line = np.maximum(line, step(.018, .04, np.abs(p + m - 2 * inv) / np.maximum(np.maximum(p, m), np.maximum(inv, 1e-6))))
    line = np.maximum(line, (at(idx, 1.3) != at(idx, 1.3, -1)) * 1.0)
    line = np.maximum(line, step(.30, .55, 1 - (at(n, 1.1) * at(n, 1.1, -1)).sum(-1)) * .95)
line[:4], line[-4:], line[:, :4], line[:, -4:] = 0, 0, 0, 0
line = line * np.maximum(alpha, at(alpha, 2))
out = out * (1 - line[..., None]) + inkc * line[..., None]
a2 = np.maximum(alpha, line)

def small(v):
    return v.reshape(H, SCALE, W, SCALE, -1).mean((1, 3))
rgb, al = small(out * a2[..., None]), small(a2)
rgb = rgb / np.maximum(al, 1e-4)
rgb = np.where(rgb < .0031308, rgb * 12.92, 1.055 * np.maximum(rgb, 1e-9) ** (1 / 2.4) - .055)
# paper: fibres and a few specks the ink missed, as in fight/press.gdshader
rng = np.random.default_rng(5)
def noise(c):
    g = rng.random((int(H / c) + 3, int(W / c) + 3)); y, x = np.mgrid[0:H, 0:W] / c; i, j = y.astype(int), x.astype(int); u, v = y - i, x - j
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    return (g[i, j] * (1 - v) + g[i, j + 1] * v) * (1 - u) + (g[i + 1, j] * (1 - v) + g[i + 1, j + 1] * v) * u
fibre = noise(1.3) * .6 + noise(3.6) * .4 - .5
speck = step(.80, .90, noise(2.9) * .62 + noise(7) * .38)
rgb = rgb + (np.array([int(PAPER[i:i + 2], 16) / 255 for i in (0, 2, 4)]) - rgb) * speck[..., None] * .15
rgb = np.clip(rgb * (1 + .09 * fibre[..., None]), 0, 1)
px = np.ascontiguousarray((np.concatenate([rgb, np.clip(al, 0, 1)], -1) * 255 + .5).astype(np.uint8))
o = oiio.ImageOutput.create(OUT); o.open(OUT, oiio.ImageSpec(W, H, 4, 'uint8')); o.write_image(px); o.close()
