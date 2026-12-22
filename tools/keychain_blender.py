# PT UM logo keychain (acrylic charm) that hangs under the wind chime.
# Run:  blender -b -P tools/keychain_blender.py -- <charm.json> <charm_tex.png> <out.glb> [out.blend]
# charm.json holds the cut line (outer edge and the key-ring hole) made from the logo picture,
# in 0..1 of the picture, y down. The charm is 0.24 wide, 0.01 thick, and hangs from its hole (= origin).
import bpy, bmesh, json, sys, math
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
JSON, TEX, OUT = argv[0], argv[1], argv[2]
BLEND = argv[3] if len(argv) > 3 else ""
WIDTH = 0.24
THICK = 0.01

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
d = json.load(open(JSON))
ru, rv = d["ring"]
Wd = WIDTH
Hd = WIDTH / d["aspect"]

def to3(p):
    # picture (u, v) -> Blender: x to the right, z up, the front looks to -Y
    return Vector(((p[0] - ru) * Wd, -THICK / 2, -(p[1] - rv) * Hd))

bm = bmesh.new()
edges = []
for loop in (d["outer"], d["hole"]):
    vs = [bm.verts.new(to3(p)) for p in loop]
    for i in range(len(vs)):
        edges.append(bm.edges.new((vs[i], vs[(i + 1) % len(vs)])))
bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=edges)
faces = list(bm.faces)
ext = bmesh.ops.extrude_face_region(bm, geom=faces)
moved = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
bmesh.ops.translate(bm, vec=Vector((0, THICK, 0)), verts=moved)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
uv = bm.loops.layers.uv.new("UVMap")
for f in bm.faces:
    flat = abs(f.normal.y) > 0.9
    f.material_index = 0 if flat else 1
    f.smooth = False
    for l in f.loops:
        co = l.vert.co
        l[uv].uv = (co.x / Wd + ru, 1.0 - (rv - co.z / Hd))
me = bpy.data.meshes.new("pt_keychain")
bm.to_mesh(me)
bm.free()
ob = bpy.data.objects.new("PT_keychain", me)
scene.collection.objects.link(ob)

face = bpy.data.materials.new("M_acrylic_face")
face.use_nodes = True
nt = face.node_tree
bsdf = nt.nodes["Principled BSDF"]
img = nt.nodes.new("ShaderNodeTexImage")
img.image = bpy.data.images.load(TEX)
nt.links.new(img.outputs["Color"], bsdf.inputs["Base Color"])
nt.links.new(img.outputs["Alpha"], bsdf.inputs["Alpha"])
bsdf.inputs["Roughness"].default_value = 0.08
bsdf.inputs["Coat Weight"].default_value = 1.0
edge = bpy.data.materials.new("M_acrylic_edge")
edge.use_nodes = True
eb = edge.node_tree.nodes["Principled BSDF"]
eb.inputs["Base Color"].default_value = (0.85, 0.94, 1.0, 1.0)
eb.inputs["Roughness"].default_value = 0.05
eb.inputs["Alpha"].default_value = 0.55
me.materials.append(face)
me.materials.append(edge)

bev = ob.modifiers.new("soft edge", 'BEVEL')     # acrylic edges are a little rounded
bev.width = 0.0018
bev.segments = 2
bev.limit_method = 'ANGLE'
bev.harden_normals = True

for x in scene.objects:
    x.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_apply=True, export_yup=True)
print("SAVED", OUT, "faces", len(me.polygons), "height", round(Hd, 4),
      "bottom", round(-(max(p[1] for p in d["outer"]) - rv) * Hd, 4))

if BLEND:
    img.image.pack()
    for sc in bpy.data.screens:
        for area in sc.areas:
            if area.type == 'VIEW_3D':
                sp = area.spaces.active
                sp.shading.type = 'MATERIAL'
                r = sp.region_3d
                r.view_location = (0, 0, -Hd / 2)
                r.view_distance = 0.45
                r.view_rotation = (__import__("mathutils").Euler((math.radians(80), 0, math.radians(-20)))).to_quaternion()
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    print("BLEND", BLEND)
