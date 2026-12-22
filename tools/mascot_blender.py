# PT mascot (rabbit in a blue lion-dance hat) for the tip screen.
# Run:  blender -b -P tools/mascot_blender.py -- <out.glb> [preview_dir]
# Builds the model from simple shapes, puts every part on a bone, makes three
# animations (idle, talk, hop) and saves a .glb that Godot imports.
# Materials are only rough colours here; the game gives them fur, enamel scales etc. by name.
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else os.path.abspath("mascot.glb")
PREVIEW = argv[1] if len(argv) > 1 else ""

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 24

# ------------------------------------------------------------------ materials
MATS = {}
def mat(name, col, rough=0.6, metal=0.0, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit > 0:
        b.inputs["Emission Color"].default_value = (*col, 1.0)
        b.inputs["Emission Strength"].default_value = emit
    MATS[name] = m
    return m

mat("M_fur", (0.93, 0.80, 0.52), 0.9)
mat("M_trim", (0.95, 0.94, 0.90), 0.95)
mat("M_scale", (0.10, 0.25, 0.75), 0.3, 0.2)
mat("M_felt", (0.62, 0.70, 0.92), 0.9)
mat("M_letter", (0.16, 0.36, 0.80), 0.5)
mat("M_eye", (0.01, 0.03, 0.10), 0.1)
mat("M_iris", (0.12, 0.33, 0.85), 0.15)
mat("M_pupil", (0.0, 0.0, 0.02), 0.1)
mat("M_shine", (1.0, 1.0, 1.0), 0.1, 0.0, 3.0)
mat("M_nose", (0.55, 0.32, 0.30), 0.5)
mat("M_mouth", (0.30, 0.15, 0.12), 0.6)
mat("M_mark", (0.85, 0.45, 0.18), 0.8)
mat("M_lion_white", (0.98, 0.97, 0.94), 0.3)
mat("M_lion_iris", (0.95, 0.55, 0.10), 0.2)
mat("M_red", (0.80, 0.06, 0.05), 0.25)
mat("M_mouth_red", (0.45, 0.04, 0.05), 0.5)
mat("M_gold", (1.0, 0.75, 0.30), 0.3, 1.0)
mat("M_brush_red", (0.55, 0.04, 0.03), 0.25)
mat("M_brush_dark", (0.12, 0.06, 0.04), 0.35)
mat("M_bristle", (0.95, 0.93, 0.88), 0.8)

PARTS = []      # (object, bone name)

def _finish(o, m, bone, smooth=True):
    o.data.materials.append(MATS[m])
    if smooth:
        for p in o.data.polygons:
            p.use_smooth = True
    PARTS.append((o, bone))
    return o

def _mesh_obj(name, bm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    scene.collection.objects.link(o)
    return o

def ell(name, loc, size, m, bone, rot=(0, 0, 0), seg=40, rings=20, R=None):
    """An ellipsoid: loc = middle, size = half sizes (x, y, z), rot in degrees (or a ready rotation R)."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    R = R if R is not None else Matrix.Rotation(math.radians(rot[2]), 4, 'Z') @ Matrix.Rotation(math.radians(rot[1]), 4, 'Y') @ Matrix.Rotation(math.radians(rot[0]), 4, 'X')
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(loc)) @ R, verts=bm.verts)
    return _finish(_mesh_obj(name, bm), m, bone)

def tube(name, a, b, r1, r2, m, bone, seg=24):
    """A cylinder / cone from point a to point b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=d.length)
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2) @ q.to_matrix().to_4x4(), verts=bm.verts)
    return _finish(_mesh_obj(name, bm), m, bone)

FONT = None
for f in ["C:/Windows/Fonts/georgiab.ttf", "C:/Windows/Fonts/timesbd.ttf", "C:/Windows/Fonts/arialbd.ttf"]:
    if os.path.exists(f):
        FONT = bpy.data.fonts.load(f)
        break

def letter(name, ch, loc, size, m, bone, rot=(90, 0, 0), depth=0.0025):
    cu = bpy.data.curves.new(name, 'FONT')
    cu.body = ch
    cu.size = size
    cu.extrude = depth
    cu.bevel_depth = depth * 0.4
    cu.align_x = 'CENTER'
    cu.align_y = 'CENTER'
    if FONT:
        cu.font = FONT
    o = bpy.data.objects.new(name, cu)
    scene.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = [math.radians(v) for v in rot]
    bpy.context.view_layer.objects.active = o
    for x in scene.objects:
        x.select_set(x == o)
    bpy.ops.object.convert(target='MESH')
    o = bpy.context.view_layer.objects.active
    o.name = name
    return _finish(o, m, bone, smooth=False)

def curve_tube(name, pts, r, m, bone, cyclic=False):
    cu = bpy.data.curves.new(name, 'CURVE')
    cu.dimensions = '3D'
    cu.bevel_depth = r
    cu.bevel_resolution = 4
    cu.use_fill_caps = True
    sp = cu.splines.new('NURBS')
    sp.points.add(len(pts) - 1)
    for i, p in enumerate(pts):
        sp.points[i].co = (*p, 1.0)
    sp.use_cyclic_u = cyclic
    sp.use_endpoint_u = not cyclic
    sp.order_u = 3
    sp.resolution_u = 6
    o = bpy.data.objects.new(name, cu)
    scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    for x in scene.objects:
        x.select_set(x == o)
    bpy.ops.object.convert(target='MESH')
    o = bpy.context.view_layer.objects.active
    o.name = name
    return _finish(o, m, bone)

# ------------------------------------------------------------------ body (front of the rabbit = -Y)
ell("fur_body", (0, 0.0, 0.17), (0.155, 0.135, 0.165), "M_fur", "body")
ell("fur_belly", (0, -0.065, 0.15), (0.11, 0.08, 0.12), "M_fur", "body")
for s in (-1, 1):
    ell("fur_foot_%d" % (s > 0), (s * 0.095, -0.095, 0.045), (0.072, 0.108, 0.052), "M_fur", "root", rot=(0, 0, s * 14))
    for k in (-1, 1):
        ell("mark_foot_%d_%d" % (s > 0, k > 0), (s * 0.095 + k * 0.022 + s * 0.004, -0.178, 0.072), (0.0045, 0.02, 0.0035), "M_mark", "root", rot=(-38, 0, s * 14 + k * 6))

# head and face
ell("fur_head", (0, -0.01, 0.42), (0.165, 0.15, 0.145), "M_fur", "head")
ell("fur_cheek_0", (-0.075, -0.09, 0.375), (0.07, 0.06, 0.055), "M_fur", "head")
ell("fur_cheek_1", (0.075, -0.09, 0.375), (0.07, 0.06, 0.055), "M_fur", "head")
for s in (-1, 1):
    x = s * 0.058
    ell("eye_%d" % (s > 0), (x, -0.137, 0.418), (0.038, 0.02, 0.042), "M_eye", "head", rot=(0, 0, -s * 12))
    ell("iris_%d" % (s > 0), (x, -0.152, 0.416), (0.028, 0.007, 0.031), "M_iris", "head", rot=(0, 0, -s * 12))
    ell("pupil_%d" % (s > 0), (x, -0.157, 0.414), (0.015, 0.005, 0.017), "M_pupil", "head", rot=(0, 0, -s * 12))
    ell("shine_%d" % (s > 0), (x - 0.011, -0.161, 0.43), (0.008, 0.003, 0.009), "M_shine", "head", seg=12, rings=8)
    ell("shine2_%d" % (s > 0), (x + 0.01, -0.16, 0.403), (0.004, 0.002, 0.004), "M_shine", "head", seg=10, rings=6)
    ell("mark_head_%d" % (s > 0), (s * 0.024, -0.147, 0.468), (0.008, 0.004, 0.016), "M_letter", "head", rot=(-20, 0, -s * 12))
ell("nose", (0, -0.158, 0.383), (0.013, 0.008, 0.009), "M_nose", "head")
curve_tube("mouth", [(-0.02, -0.15, 0.371), (-0.01, -0.157, 0.362), (0, -0.158, 0.37), (0.01, -0.157, 0.362), (0.02, -0.15, 0.371)], 0.0017, "M_mouth", "head")

# ------------------------------------------------------------------ lion-dance hat
bm = bmesh.new()
bmesh.ops.create_uvsphere(bm, u_segments=56, v_segments=32, radius=1.0)
bmesh.ops.scale(bm, vec=Vector((0.18, 0.168, 0.165)), verts=bm.verts)
bmesh.ops.translate(bm, vec=Vector((0, -0.004, 0.43)), verts=bm.verts)
def cut_z(v):
    return 0.43 + 0.075 * (-v.co.y / 0.168)     # front edge high, back edge low
bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < cut_z(v)], context='VERTS')
edge = sorted({v for e in bm.edges if e.is_boundary for v in e.verts}, key=lambda v: math.atan2(v.co.y, v.co.x))
rim = [(v.co.x * 1.02, (v.co.y + 0.004) * 1.02 - 0.004, v.co.z) for v in edge]
hat = _finish(_mesh_obj("hat", bm), "M_scale", "head")
sol = hat.modifiers.new("thick", 'SOLIDIFY')
sol.thickness = 0.008
curve_tube("hat_trim", rim[::2], 0.016, "M_trim", "head", cyclic=True)
# side flaps with the 2 and 6 pom-poms
for s in (-1, 1):
    ell("flap_%d" % (s > 0), (s * 0.168, 0.005, 0.335), (0.03, 0.07, 0.12), "M_scale", "flap_%s" % ("R" if s > 0 else "L"), rot=(0, s * 8, 0))
    ell("pom_%d" % (s > 0), (s * 0.172, -0.028, 0.215), (0.04, 0.038, 0.038), "M_trim", "flap_%s" % ("R" if s > 0 else "L"))
    letter("num_%d" % (s > 0), "6" if s > 0 else "2", (s * 0.172, -0.067, 0.214), 0.048, "M_letter", "flap_%s" % ("R" if s > 0 else "L"))
# lion face on top of the hat
for s in (-1, 1):
    x = s * 0.047
    ell("lion_eye_%d" % (s > 0), (x, -0.134, 0.556), (0.031, 0.016, 0.029), "M_lion_white", "head")
    ell("lion_iris_%d" % (s > 0), (x, -0.149, 0.556), (0.022, 0.005, 0.021), "M_lion_iris", "head")
    ell("lion_pupil_%d" % (s > 0), (x, -0.153, 0.556), (0.011, 0.003, 0.011), "M_pupil", "head")
    ell("lion_shine_%d" % (s > 0), (x - 0.008, -0.156, 0.564), (0.005, 0.002, 0.005), "M_shine", "head", seg=10, rings=6)
    ell("lion_brow_%d" % (s > 0), (s * 0.058, -0.124, 0.594), (0.05, 0.017, 0.016), "M_trim", "head", rot=(0, s * 18, 0))
    ell("lion_cheek_%d" % (s > 0), (s * 0.08, -0.13, 0.505), (0.06, 0.016, 0.017), "M_trim", "head", rot=(0, -s * 14, s * 18))
    ell("lion_rim_%d" % (s > 0), (x, -0.14, 0.556), (0.034, 0.006, 0.032), "M_gold", "head")
ell("lion_nose", (0, -0.152, 0.522), (0.021, 0.015, 0.017), "M_red", "head")
ell("lion_mouth", (0, -0.147, 0.497), (0.036, 0.01, 0.013), "M_mouth_red", "head")
for k in (-1, 1):
    ell("lion_tooth_%d" % (k > 0), (k * 0.014, -0.155, 0.502), (0.005, 0.003, 0.006), "M_lion_white", "head", seg=10, rings=6)
ell("lion_horn", (0, -0.095, 0.615), (0.014, 0.012, 0.022), "M_gold", "head", rot=(-30, 0, 0))

# ------------------------------------------------------------------ ears (two bones each, so the tips flop)
for s, side in ((-1, "L"), (1, "R")):
    ell("fur_ear_low_%s" % side, (s * 0.068, 0.01, 0.64), (0.047, 0.026, 0.09), "M_fur", "ear_%s1" % side, rot=(0, s * 9, 0))
    ell("fur_ear_high_%s" % side, (s * 0.088, 0.01, 0.745), (0.048, 0.026, 0.08), "M_fur", "ear_%s2" % side, rot=(0, s * 12, 0))
    ell("felt_low_%s" % side, (s * 0.068, -0.012, 0.645), (0.026, 0.008, 0.07), "M_felt", "ear_%s1" % side, rot=(0, s * 9, 0))
    ell("felt_high_%s" % side, (s * 0.088, -0.012, 0.745), (0.027, 0.008, 0.066), "M_felt", "ear_%s2" % side, rot=(0, s * 12, 0))
    letter("ear_letter_%s" % side, "T" if s > 0 else "P", (s * 0.087, -0.021, 0.74), 0.052, "M_letter", "ear_%s2" % side, rot=(90, s * -12, 0))

# ------------------------------------------------------------------ arms and the brush
for s in (-1, 1):
    ell("fur_arm_%d" % (s > 0), (s * 0.085, -0.09, 0.235), (0.042, 0.075, 0.045), "M_fur", "hands", rot=(-25, 0, -s * 38))
    ell("fur_paw_%d" % (s > 0), (s * 0.042, -0.148, 0.205), (0.042, 0.04, 0.04), "M_fur", "hands")
A = Vector((-0.13, -0.175, 0.115))
B = Vector((0.12, -0.18, 0.3))
d = (B - A).normalized()
tube("brush_handle", A, B, 0.011, 0.011, "M_brush_red", "hands")
tube("brush_cap", A - d * 0.012, A, 0.009, 0.011, "M_brush_dark", "hands")
tube("brush_ferrule", B, B + d * 0.04, 0.012, 0.016, "M_brush_dark", "hands")
ell("brush_bulb", B + d * 0.085, (0.03, 0.03, 0.048), "M_bristle", "hands", R=Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4())
tube("brush_tip", B + d * 0.095, B + d * 0.17, 0.026, 0.001, "M_bristle", "hands")

# ------------------------------------------------------------------ skeleton
arm_data = bpy.data.armatures.new("rig")
rig = bpy.data.objects.new("PT_mascot", arm_data)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
for x in scene.objects:
    x.select_set(x == rig)
bpy.ops.object.mode_set(mode='EDIT')
BONES = {
    "root": ((0, 0, 0), (0, 0, 0.1), None),
    "body": ((0, 0, 0.05), (0, 0, 0.3), "root"),
    "head": ((0, 0, 0.3), (0, 0, 0.55), "body"),
    "ear_L1": ((-0.06, 0.01, 0.56), (-0.075, 0.01, 0.69), "head"),
    "ear_L2": ((-0.075, 0.01, 0.69), (-0.1, 0.01, 0.82), "ear_L1"),
    "ear_R1": ((0.06, 0.01, 0.56), (0.075, 0.01, 0.69), "head"),
    "ear_R2": ((0.075, 0.01, 0.69), (0.1, 0.01, 0.82), "ear_R1"),
    "flap_L": ((-0.165, 0.0, 0.44), (-0.17, 0.0, 0.2), "head"),
    "flap_R": ((0.165, 0.0, 0.44), (0.17, 0.0, 0.2), "head"),
    "hands": ((0, -0.03, 0.27), (0, -0.15, 0.27), "body"),
}
for n, (h, t, p) in BONES.items():
    b = arm_data.edit_bones.new(n)
    b.head = h
    b.tail = t
    b.roll = 0.0
    if p:
        b.parent = arm_data.edit_bones[p]
bpy.ops.object.mode_set(mode='OBJECT')

# apply modifiers, then hang every part on its bone (rigid, no skin weights)
for o, bone in PARTS:
    if o.modifiers:
        bpy.context.view_layer.objects.active = o
        for x in scene.objects:
            x.select_set(x == o)
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
bpy.context.view_layer.update()
for o, bone in PARTS:
    mw = o.matrix_world.copy()
    o.parent = rig
    o.parent_type = 'BONE'
    o.parent_bone = bone
    bpy.context.view_layer.update()
    o.matrix_world = mw

# ------------------------------------------------------------------ animations
for pb in rig.pose.bones:
    pb.rotation_mode = 'XYZ'
rig.animation_data_create()

def key_action(name, frames, fn, cyclic=True):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data.action = act
    for f in range(0, frames + 1):
        t = f / frames
        for pb in rig.pose.bones:
            pb.location = (0, 0, 0)
            pb.rotation_euler = (0, 0, 0)
            pb.scale = (1, 1, 1)
        fn(t, f)
        for pb in rig.pose.bones:
            pb.keyframe_insert("location", frame=f)
            pb.keyframe_insert("rotation_euler", frame=f)
            pb.keyframe_insert("scale", frame=f)
    act.use_frame_range = True
    act.frame_start = 0
    act.frame_end = frames
    act.use_cyclic = cyclic
    return act

P = rig.pose.bones
TAU = math.tau
rad = math.radians

def idle(t, f):           # 4 s: breathe, look around a little, ears sway, brush rocks
    w = TAU * t
    br = math.sin(w * 2)
    P["body"].scale = (1 + 0.012 * br, 1 + 0.022 * br, 1 + 0.012 * br)
    P["head"].rotation_euler = (rad(2.5 * math.sin(w * 2 + 0.6)), rad(5 * math.sin(w)), rad(4 * math.sin(w + 1.2)))
    for side, ph in (("L", 0.0), ("R", 1.7)):
        P["ear_%s1" % side].rotation_euler = (rad(4 * math.sin(w * 2 + ph)), 0, rad(3 * math.sin(w + ph)))
        P["ear_%s2" % side].rotation_euler = (rad(9 * math.sin(w * 2 + ph - 0.8)), 0, rad(6 * math.sin(w + ph - 0.8)))
        P["flap_%s" % side].rotation_euler = (rad(3 * math.sin(w * 2 + ph - 1.2)), 0, 0)
    P["hands"].rotation_euler = (rad(4 * math.sin(w * 2 - 0.4)), rad(5 * math.sin(w)), 0)

def talk(t, f):           # 1 s: little nods and bounces, ears flop, brush waves while speaking
    w = TAU * t
    nod = math.sin(w * 3)
    P["root"].location = (0, 0.006 * abs(math.sin(w * 3)), 0)
    P["body"].scale = (1 - 0.015 * nod, 1 + 0.03 * nod, 1 - 0.015 * nod)
    P["head"].rotation_euler = (rad(-5 * nod), rad(4 * math.sin(w)), rad(5 * math.sin(w * 2)))
    for side, ph in (("L", 0.0), ("R", 0.9)):
        P["ear_%s1" % side].rotation_euler = (rad(6 * math.sin(w * 3 + ph)), 0, rad(4 * math.sin(w * 2 + ph)))
        P["ear_%s2" % side].rotation_euler = (rad(16 * math.sin(w * 3 + ph - 1.0)), 0, rad(8 * math.sin(w * 2 + ph - 1.0)))
        P["flap_%s" % side].rotation_euler = (rad(6 * math.sin(w * 3 + ph - 1.4)), 0, 0)
    P["hands"].rotation_euler = (rad(-10 * math.sin(w * 2)), rad(8 * math.sin(w)), 0)

def hop(t, f):            # 0.75 s: jumps in, lands with a squash
    up = math.sin(math.pi * min(1.0, t / 0.7)) if t < 0.7 else 0.0
    land = max(0.0, 1.0 - abs(t - 0.78) / 0.2) if t > 0.6 else 0.0
    P["root"].location = (0, 0.14 * up, 0)
    s = 1.0 + 0.08 * up - 0.12 * land
    P["root"].scale = (1.0 / math.sqrt(s), s, 1.0 / math.sqrt(s))
    for side in ("L", "R"):
        P["ear_%s1" % side].rotation_euler = (rad(-14 * up + 10 * land), 0, 0)
        P["ear_%s2" % side].rotation_euler = (rad(-26 * up + 22 * land), 0, 0)
    P["hands"].rotation_euler = (rad(-18 * up), 0, 0)

key_action("idle", 96, idle)
key_action("talk", 24, talk)
key_action("hop", 18, hop, cyclic=False)

def ouch(t, f):           # 1.25 s: hit by the bead, rocks back, ears fly, shakes the head, sits up again
    k = math.exp(-4.0 * t)
    back = -28 * math.sin(math.pi * min(1.0, t / 0.35)) if t < 0.35 else 10 * math.sin(TAU * (t - 0.35) * 1.6) * k
    P["root"].rotation_euler = (rad(back), 0, rad(6 * math.sin(TAU * t * 2) * k))
    P["root"].location = (0, 0.03 * math.sin(math.pi * min(1.0, t / 0.3)) if t < 0.3 else 0.0, 0)
    P["head"].rotation_euler = (rad(-10 * k), rad(22 * math.sin(TAU * t * 3) * k), rad(8 * math.sin(TAU * t * 3) * k))
    for side, ph in (("L", 0.0), ("R", 0.5)):
        P["ear_%s1" % side].rotation_euler = (rad(30 * math.sin(TAU * t * 2.5 + ph) * k), 0, rad((-1 if side == "L" else 1) * 15 * k))
        P["ear_%s2" % side].rotation_euler = (rad(45 * math.sin(TAU * t * 2.5 + ph - 0.8) * k), 0, 0)
        P["flap_%s" % side].rotation_euler = (rad(18 * math.sin(TAU * t * 2.5 + ph - 1.2) * k), 0, 0)
    P["hands"].rotation_euler = (rad(-30 * math.sin(math.pi * min(1.0, t / 0.4)) if t < 0.4 else 0.0), 0, 0)

key_action("ouch", 30, ouch, cyclic=False)
rig.animation_data.action = bpy.data.actions["idle"]

# ------------------------------------------------------------------ preview pictures
if PREVIEW:
    os.makedirs(PREVIEW, exist_ok=True)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.lens = 85
    for n, e, r in (("key", 900.0, (rad(55), 0, rad(-35))), ("fill", 250.0, (rad(60), 0, rad(140)))):
        L = bpy.data.objects.new(n, bpy.data.lights.new(n, 'AREA'))
        L.data.energy = e * 0.05
        L.data.size = 1.0
        L.location = Matrix.Rotation(r[2], 3, 'Z') @ Matrix.Rotation(r[0], 3, 'X') @ Vector((0, 0, 1.6))
        L.location.z += 0.4
        L.rotation_euler = (L.location - Vector((0, 0, 0.4))).to_track_quat('Z', 'Y').to_euler()
        scene.collection.objects.link(L)
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.25, 0.22, 0.2, 1)
    scene.world = w
    try:
        scene.render.engine = 'BLENDER_EEVEE'
    except Exception:
        scene.render.engine = 'BLENDER_WORKBENCH'
    scene.render.resolution_x = 640
    scene.render.resolution_y = 720
    for name, ang, frame in (("front", 0, 0), ("three_q", 35, 30), ("side", 80, 0)):
        p = Matrix.Rotation(rad(ang), 3, 'Z') @ Vector((0, -2.6, 0.55))
        cam.location = p
        cam.rotation_euler = (Vector((0, 0, 0.42)) - p).to_track_quat('-Z', 'Y').to_euler()
        scene.frame_set(frame)
        scene.render.filepath = os.path.join(PREVIEW, name + ".png")
        bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam)
    for n in ("key", "fill"):
        bpy.data.objects.remove(bpy.data.objects[n])

# ------------------------------------------------------------------ save
for x in scene.objects:
    x.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_animation_mode='ACTIONS',
                          export_apply=True, export_yup=True, export_force_sampling=True)
print("SAVED", OUT, len(PARTS), "parts")

# ------------------------------------------------------------------ optional: keep a .blend to open in Blender
BLEND = argv[2] if len(argv) > 2 else ""
if BLEND:
    from mathutils import Quaternion
    rig.animation_data.action = bpy.data.actions["idle"]
    scene.frame_start = 0
    scene.frame_end = 96
    scene.frame_set(0)
    if scene.world is None:
        w = bpy.data.worlds.new("w")
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs[0].default_value = (0.2, 0.19, 0.18, 1)
        scene.world = w
    for n, e, loc in (("Key light", 60, (-1.5, -2, 2.5)), ("Rim light", 80, (1.5, 2, 1.5)), ("Fill light", 20, (2, -2, 0.5))):
        if n not in bpy.data.objects:
            L = bpy.data.objects.new(n, bpy.data.lights.new(n, 'AREA'))
            L.data.energy = e
            L.data.size = 1.5
            L.location = loc
            L.rotation_euler = (Vector((0, 0, 0.4)) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
            scene.collection.objects.link(L)
    for sc in bpy.data.screens:
        for area in sc.areas:
            if area.type == 'VIEW_3D':
                sp = area.spaces.active
                sp.shading.type = 'MATERIAL'
                sp.overlay.show_relationship_lines = False
                r = sp.region_3d
                r.view_location = (0, 0, 0.42)
                r.view_distance = 1.9
                r.view_rotation = (Matrix.Rotation(rad(-25), 4, 'Z') @ Matrix.Rotation(rad(78), 4, 'X')).to_quaternion()
                r.view_perspective = 'PERSP'
    for x in scene.objects:
        x.select_set(False)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    print("BLEND", BLEND)
