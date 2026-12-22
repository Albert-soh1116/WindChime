# Little surprise animals: a crow (flies off when the bead hits it) and a sleeping cat (jumps up).
# Run:  blender -b -P tools/critters_blender.py -- <out_dir> [blend_dir]
# Saves crow.glb (idle, flap) and cat.glb (sleep, startle, awake). The front of each animal looks to -Y.
import bpy, bmesh, math, sys, os
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
BLEND = argv[1] if len(argv) > 1 else ""
rad = math.radians
TAU = math.tau

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 24

MATS = {}
PARTS = []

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

def _obj(name, bm, m, bone):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(MATS[m])
    for p in me.polygons:
        p.use_smooth = True
    PARTS.append((o, bone))
    return o

def ell(name, loc, size, m, bone, rot=(0, 0, 0), seg=32, rings=16):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    R = Matrix.Rotation(rad(rot[2]), 4, 'Z') @ Matrix.Rotation(rad(rot[1]), 4, 'Y') @ Matrix.Rotation(rad(rot[0]), 4, 'X')
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(loc)) @ R, verts=bm.verts)
    return _obj(name, bm, m, bone)

def tube(name, a, b, r1, r2, m, bone, seg=16):
    a, b = Vector(a), Vector(b)
    d = b - a
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=d.length)
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2) @ q.to_matrix().to_4x4(), verts=bm.verts)
    return _obj(name, bm, m, bone)

def rig(name, bones):
    sc = bpy.context.scene
    ad = bpy.data.armatures.new(name + "_rig")
    r = bpy.data.objects.new(name, ad)
    sc.collection.objects.link(r)
    bpy.context.view_layer.objects.active = r
    for x in sc.objects:
        x.select_set(x == r)
    bpy.ops.object.mode_set(mode='EDIT')
    for n, (h, t, p) in bones.items():
        b = ad.edit_bones.new(n)
        b.head, b.tail, b.roll = h, t, 0.0
        if p:
            b.parent = ad.edit_bones[p]
    bpy.ops.object.mode_set(mode='OBJECT')
    bpy.context.view_layer.update()
    for o, bone in PARTS:
        mw = o.matrix_world.copy()
        o.parent = r
        o.parent_type = 'BONE'
        o.parent_bone = bone
        bpy.context.view_layer.update()
        o.matrix_world = mw
    for pb in r.pose.bones:
        pb.rotation_mode = 'XYZ'
    r.animation_data_create()
    return r

def action(r, name, frames, fn, cyclic=True):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    r.animation_data.action = act
    for f in range(frames + 1):
        for pb in r.pose.bones:
            pb.location = (0, 0, 0)
            pb.rotation_euler = (0, 0, 0)
            pb.scale = (1, 1, 1)
        fn(r.pose.bones, f / frames)
        for pb in r.pose.bones:
            for k in ("location", "rotation_euler", "scale"):
                pb.keyframe_insert(k, frame=f)
    act.use_frame_range = True
    act.frame_start, act.frame_end = 0, frames
    act.use_cyclic = cyclic

def save(r, name, first):
    r.animation_data.action = bpy.data.actions[first]
    bpy.context.scene.frame_set(0)
    for x in bpy.context.scene.objects:
        x.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format='GLB',
                              export_animation_mode='ACTIONS', export_apply=True, export_yup=True, export_force_sampling=True)
    print("SAVED", name, len(PARTS), "parts")
    if BLEND:
        for sc in bpy.data.screens:
            for area in sc.areas:
                if area.type == 'VIEW_3D':
                    sp = area.spaces.active
                    sp.shading.type = 'MATERIAL'
                    rv = sp.region_3d
                    rv.view_location = (0, 0, 0.12)
                    rv.view_distance = 0.9
                    rv.view_rotation = (Matrix.Rotation(rad(-35), 4, 'Z') @ Matrix.Rotation(rad(75), 4, 'X')).to_quaternion()
        for x in bpy.context.scene.objects:
            x.select_set(False)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BLEND, "PT_" + name + ".blend"))

# ================================================================== crow (about 0.3 long, stands at z = 0)
reset()
MATS.clear(); PARTS.clear()
mat("M_feather", (0.025, 0.027, 0.035), 0.35)
mat("M_beak", (0.08, 0.08, 0.09), 0.3)
mat("M_eye", (0.02, 0.01, 0.0), 0.05)
mat("M_shine", (1, 1, 1), 0.1, 0.0, 2.0)
mat("M_leg", (0.12, 0.11, 0.1), 0.5)
ell("body", (0, 0.01, 0.12), (0.062, 0.105, 0.068), "M_feather", "body", rot=(-12, 0, 0))
ell("chest", (0, -0.05, 0.115), (0.055, 0.06, 0.06), "M_feather", "body")
ell("head", (0, -0.095, 0.19), (0.043, 0.05, 0.044), "M_feather", "head")
tube("beak", (0, -0.13, 0.19), (0, -0.195, 0.178), 0.016, 0.002, "M_beak", "head")
for s in (-1, 1):
    ell("eye_%d" % (s > 0), (s * 0.03, -0.115, 0.2), (0.009, 0.008, 0.009), "M_eye", "head", seg=12, rings=8)
    ell("eyeshine_%d" % (s > 0), (s * 0.036, -0.12, 0.204), (0.003, 0.003, 0.003), "M_shine", "head", seg=8, rings=6)
    side = "R" if s > 0 else "L"
    ell("wing_%s" % side, (s * 0.058, 0.03, 0.13), (0.016, 0.115, 0.05), "M_feather", "wing_" + side, rot=(-14, s * 8, 0))
    ell("wingtip_%s" % side, (s * 0.06, 0.12, 0.115), (0.012, 0.07, 0.028), "M_feather", "wing_" + side, rot=(-20, 0, 0))
    tube("leg_%s" % side, (s * 0.022, -0.005, 0.075), (s * 0.024, -0.01, 0.0), 0.005, 0.004, "M_leg", "body")
    for k in (-1, 0, 1):
        tube("toe_%s%d" % (side, k), (s * 0.024, -0.01, 0.003), (s * 0.024 + k * 0.014, -0.04, 0.002), 0.003, 0.002, "M_leg", "body")
ell("tail", (0, 0.15, 0.09), (0.035, 0.08, 0.01), "M_feather", "tail", rot=(-18, 0, 0))
r = rig("crow", {
    "root": ((0, 0, 0), (0, 0, 0.06), None),
    "body": ((0, 0, 0.06), (0, 0, 0.14), "root"),
    "head": ((0, -0.07, 0.15), (0, -0.07, 0.24), "body"),
    "wing_L": ((-0.05, -0.04, 0.15), (-0.05, 0.12, 0.15), "body"),
    "wing_R": ((0.05, -0.04, 0.15), (0.05, 0.12, 0.15), "body"),
    "tail": ((0, 0.09, 0.11), (0, 0.2, 0.08), "body"),
})
def crow_idle(P, t):          # 2 s: looks around, bobs, flicks the tail
    w = TAU * t
    P["head"].rotation_euler = (rad(8 * max(0, math.sin(w * 2))), rad(25 * math.sin(w) ** 3), 0)
    P["body"].rotation_euler = (rad(3 * math.sin(w * 2)), 0, 0)
    P["tail"].rotation_euler = (rad(10 * max(0, math.sin(w * 4 - 1)) ** 4), 0, 0)
def crow_flap(P, t):          # 0.33 s: wings beat up and down (flying)
    w = TAU * t
    a = math.sin(w)
    P["wing_L"].rotation_euler = (0, rad(-75 * a), 0)
    P["wing_R"].rotation_euler = (0, rad(75 * a), 0)
    P["body"].rotation_euler = (rad(-25), 0, 0)
    P["root"].location = (0, 0.01 * math.cos(w), 0)
    P["tail"].rotation_euler = (rad(-10 + 6 * a), 0, 0)
    P["head"].rotation_euler = (rad(20), 0, 0)
action(r, "idle", 48, crow_idle)
action(r, "flap", 8, crow_flap)
save(r, "crow", "idle")

# ================================================================== cat (a ginger loaf, sleeping, about 0.3 long)
reset()
MATS.clear(); PARTS.clear()
mat("M_catfur", (0.85, 0.5, 0.2), 0.9)
mat("M_catwhite", (0.95, 0.92, 0.86), 0.9)
mat("M_nose", (0.85, 0.45, 0.45), 0.5)
mat("M_eye", (0.02, 0.01, 0.0), 0.05)
mat("M_inner", (0.9, 0.6, 0.55), 0.8)
mat("M_stripe", (0.55, 0.26, 0.08), 0.9)
ell("body", (0, 0.03, 0.065), (0.085, 0.13, 0.07), "M_catfur", "body")
ell("chest", (0, -0.075, 0.06), (0.07, 0.05, 0.055), "M_catwhite", "body")
for s in (-1, 1):
    ell("paw_%d" % (s > 0), (s * 0.03, -0.11, 0.015), (0.022, 0.03, 0.016), "M_catwhite", "body")
ell("head", (0, -0.1, 0.11), (0.062, 0.055, 0.052), "M_catfur", "head")
ell("muzzle", (0, -0.145, 0.097), (0.03, 0.02, 0.02), "M_catwhite", "head")
ell("nose", (0, -0.163, 0.106), (0.007, 0.004, 0.005), "M_nose", "head", seg=10, rings=6)
for s in (-1, 1):
    side = "R" if s > 0 else "L"
    tube("ear_%s" % side, (s * 0.035, -0.1, 0.145), (s * 0.045, -0.1, 0.2), 0.022, 0.002, "M_catfur", "head", seg=12)
    tube("earin_%s" % side, (s * 0.035, -0.112, 0.148), (s * 0.044, -0.112, 0.19), 0.013, 0.001, "M_inner", "head", seg=10)
    ell("eye_%s" % side, (s * 0.024, -0.149, 0.118), (0.012, 0.004, 0.0035), "M_eye", "head", seg=12, rings=6)    # closed, asleep
tube("tail1", (0.06, 0.13, 0.02), (0.09, 0.02, 0.018), 0.017, 0.015, "M_catfur", "tail1")
tube("tail2", (0.09, 0.02, 0.018), (0.07, -0.08, 0.018), 0.015, 0.012, "M_catfur", "tail2")
ell("tailtip", (0.07, -0.085, 0.018), (0.013, 0.016, 0.013), "M_catwhite", "tail2")
r = rig("cat", {
    "root": ((0, 0, 0), (0, 0, 0.05), None),
    "body": ((0, 0.03, 0.02), (0, 0.03, 0.12), "root"),
    "head": ((0, -0.08, 0.08), (0, -0.08, 0.17), "body"),
    "tail1": ((0.06, 0.13, 0.02), (0.09, 0.02, 0.018), "body"),
    "tail2": ((0.09, 0.02, 0.018), (0.07, -0.08, 0.018), "tail1"),
})
def cat_sleep(P, t):          # 3 s: breathes, an ear flicks once
    w = TAU * t
    b = math.sin(w)
    P["body"].scale = (1 + 0.025 * b, 1, 1 + 0.025 * b)
    P["head"].rotation_euler = (rad(-6 + 1.5 * b), 0, rad(-4))
    P["tail2"].rotation_euler = (0, 0, rad(4 * math.sin(w * 0.5)))
def cat_startle(P, t):        # 0.9 s: jumps straight up with a puffed tail, lands
    up = math.sin(math.pi * min(1, t / 0.6)) if t < 0.6 else 0.0
    land = max(0.0, 1 - abs(t - 0.68) / 0.18)
    P["root"].location = (0, 0.16 * up, 0)
    s = 1 + 0.18 * up - 0.12 * land
    P["root"].scale = (1 / math.sqrt(s), s, 1 / math.sqrt(s))
    P["head"].rotation_euler = (rad(18 * up), 0, 0)
    P["tail1"].rotation_euler = (rad(70 * up), 0, rad(20 * up))
    P["tail2"].rotation_euler = (rad(45 * up), 0, 0)
def cat_awake(P, t):          # 3 s: sits up a bit, looks around, tail swishes
    w = TAU * t
    P["body"].scale = (1, 1.08, 1)
    P["head"].rotation_euler = (rad(14), rad(30 * math.sin(w)), rad(8 * math.sin(w * 2)))
    P["tail2"].rotation_euler = (0, 0, rad(25 * math.sin(w * 2)))
    P["tail1"].rotation_euler = (0, 0, rad(10 * math.sin(w * 2 - 0.5)))
action(r, "sleep", 72, cat_sleep)
action(r, "startle", 22, cat_startle, cyclic=False)
action(r, "awake", 72, cat_awake)
save(r, "cat", "sleep")
