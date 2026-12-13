# SpiRobs curl animation -- run inside Blender
# exec(open(os.path.expanduser('~/skunkworks/spirobot/spirobs_animate.py')).read())
import bpy, os, json, math
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..")) if "__file__" in globals() else os.path.expanduser("~/skunkworks/spirobot")
CAD_DIR = os.path.join(ROOT, "cad")
DIR = os.path.join(ROOT, "game", "robot", "cad")
MEDIA_DIR = os.path.join(ROOT, "media")
S = 0.01                      # mm -> scene units
FPS, END = 30, 240
rig = json.load(open(os.path.join(DIR, "rig.json")))
N = rig["N"]
MAXA = math.radians(rig["max_joint_deg"])

# ---------- clean scene ----------
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
for coll in (
    bpy.data.meshes, bpy.data.curves, bpy.data.materials,
    bpy.data.cameras, bpy.data.lights, bpy.data.actions
):
    for b in list(coll):
        if b.users == 0:
            coll.remove(b)

def imp(name, smooth_angle_deg=None):
    p = os.path.join(DIR, name + ".obj")
    bpy.ops.wm.obj_import(filepath=p, forward_axis="Y", up_axis="Z", global_scale=S)
    o = bpy.context.selected_objects[0]
    o.name = name
    o.data.transform(o.matrix_basis)          # bake importer scale/rotation into mesh
    o.matrix_basis = Matrix.Identity(4)
    if smooth_angle_deg is not None:
        for poly in o.data.polygons:
            poly.use_smooth = True
        es = o.modifiers.new("EdgeSplit", "EDGE_SPLIT")
        es.split_angle = math.radians(smooth_angle_deg)
        es.use_edge_angle = True
    else:
        for poly in o.data.polygons:
            poly.use_smooth = False
    return o

def mat(name, rgb, metal=0.0, rough=0.4):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    return m

def get_fcurves(obj):
    ad = obj.animation_data
    if not ad or not ad.action:
        return []
    act = ad.action
    if hasattr(act, "fcurves"):
        return list(act.fcurves)
    try:
        from bpy_extras import anim_utils
        cb = anim_utils.action_get_channelbag_for_slot(act, ad.action_slot)
        return list(cb.fcurves) if cb else []
    except Exception:
        fcs = []
        for layer in getattr(act, "layers", []):
            for strip in getattr(layer, "strips", []):
                for cb in getattr(strip, "channelbags", []):
                    fcs.extend(cb.fcurves)
        return fcs

def smooth_keys(obj):
    for fc in get_fcurves(obj):
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.handle_left_type = "AUTO_CLAMPED"
            kp.handle_right_type = "AUTO_CLAMPED"

# ---------- base, spools, links ----------
base = imp("Base", smooth_angle_deg=35)
base.data.materials.append(mat("Housing", (0.07, 0.075, 0.09), 0.25, 0.45))

spool_centers = rig.get("spool_centers", [[-14.0, 0.0, -19.5], [14.0, 0.0, -19.5]])
spool_r = rig.get("spool_radius", 6.5) * S
spools = [imp("Spool%d" % k, smooth_angle_deg=32) for k in range(2)]
alu = mat("Aluminium", (0.86, 0.87, 0.90), 0.85, 0.22)
for k, sp in enumerate(spools):
    c = Vector(spool_centers[k]) * S
    sp.data.transform(Matrix.Translation(-c))
    sp.location = c
    sp.data.materials.append(alu)

links, parent = [], base
for i in range(N):
    o = imp("Link%02d" % i, smooth_angle_deg=35 if i == N - 1 else None)
    p = Vector(rig["pivots"][i]) * S
    o.data.transform(Matrix.Translation(-p))
    o.location = p
    t = i / (N - 1)
    o.data.materials.append(mat("Link%02d" % i, (0.95, 0.42 - 0.22 * t, 0.06 + 0.25 * t), 0.0, 0.35))
    bpy.context.view_layer.update()
    o.parent = parent
    o.matrix_parent_inverse = parent.matrix_world.inverted()
    links.append(o)
    parent = o

# ---------- animated actuation cables (native HOOK modifiers) ----------
scn = bpy.context.scene
cable_mat = mat("Tendon", (0.12, 0.14, 0.17), 0.75, 0.32)
base_top_z = rig.get("base_top_z", -4.775) * S
base_hole_x = rig.get("base_hole_x", 14.4) * S
link_hole_x = rig.get("link_hole_x", [0.36 * 40.0 * (rig["q"] ** (i + 0.5)) for i in range(N)])
link_z_bot = rig.get("link_z_bot", [rig["pivots"][i][2] + 4.0 for i in range(N)])
link_z_top = rig.get("link_z_top", [rig["pivots"][i][2] + 18.0 for i in range(N)])

anchor_coll = bpy.data.collections.new("CableAnchors")
scn.collection.children.link(anchor_coll)

cable_anchors = [[], []]   # per-side list of anchor empties (for exact tendon length measurement)
for k, sx in enumerate((-1, 1)):
    sp_c = Vector(spool_centers[k]) * S
    pts = [
        # (world_pos, parent_obj, radius_factor)
        (Vector((sx * base_hole_x, 0.0, sp_c.z + spool_r * 0.75)), base, 1.0),
        (Vector((sx * base_hole_x, 0.0, base_top_z)), base, 1.0),
    ]
    for i in range(N):
        t = i / (N - 1)
        rf = 1.0 - 0.62 * t    # tapers from ~0.52 mm at base down to ~0.20 mm at tip
        xh = sx * link_hole_x[i] * S
        pts.append((Vector((xh, 0.0, link_z_bot[i] * S)), links[i], rf))
        pts.append((Vector((xh, 0.0, link_z_top[i] * S)), links[i], rf))

    cd = bpy.data.curves.new("Cable%d" % k, "CURVE")
    cd.dimensions = "3D"
    cd.bevel_depth = 0.0052
    cd.bevel_resolution = 3
    cd.use_fill_caps = True
    spl = cd.splines.new("POLY")
    spl.points.add(len(pts) - 1)
    for idx, (pos, _, rf) in enumerate(pts):
        spl.points[idx].co = (pos.x, pos.y, pos.z, 1.0)
        spl.points[idx].radius = rf

    co = bpy.data.objects.new("Cable_%s" % ("Left" if k == 0 else "Right"), cd)
    scn.collection.objects.link(co)
    co.data.materials.append(cable_mat)

    for idx, (pos, par, _) in enumerate(pts):
        emp = bpy.data.objects.new("C%d_A%02d" % (k, idx), None)
        emp.empty_display_size = 0.01
        anchor_coll.objects.link(emp)
        emp.location = pos
        bpy.context.view_layer.update()
        emp.parent = par
        emp.matrix_parent_inverse = par.matrix_world.inverted()
        cable_anchors[k].append(emp)

        hm = co.modifiers.new("Hook_%02d" % idx, "HOOK")
        hm.object = emp
        hm.vertex_indices_set([idx])
        hm.matrix_inverse = Matrix.Translation(-pos)

anchor_coll.hide_viewport = True
anchor_coll.hide_render = True

# ---------- animation: tip curls first, then releases ----------
scn.render.fps = FPS
scn.frame_start, scn.frame_end = 1, END

def key(o, f, ang):
    o.rotation_euler = (0, ang, 0)
    o.keyframe_insert("rotation_euler", index=1, frame=f)

for j, o in enumerate(links):
    lag = N - 1 - j
    c0 = 15 + lag * 2.5;  c1 = c0 + 45      # curl (tip first)
    u0 = 150 + j * 1.6;   u1 = u0 + 40      # uncurl (base first)
    key(o, 1, 0); key(o, c0, 0); key(o, c1, MAXA); key(o, u0, MAXA); key(o, u1, 0); key(o, END, 0)
    smooth_keys(o)

# Physically coupled spool rotation from exact frame-by-frame tendon length delta
def tendon_length(k):
    emps = cable_anchors[k]
    tot = 0.0
    prev = emps[0].matrix_world.translation
    for e in emps[1:]:
        cur = e.matrix_world.translation
        tot += (cur - prev).length
        prev = cur
    return tot

scn.frame_set(1)
bpy.context.view_layer.update()
L0 = [tendon_length(0), tendon_length(1)]

sample_frames = sorted(set([1, 15] + list(range(20, 230, 6)) + [120, 150, 225, END]))
for f in sample_frames:
    scn.frame_set(f)
    bpy.context.view_layer.update()
    for k, sp in enumerate(spools):
        dl = tendon_length(k) - L0[k]     # >0 when outer tendon lengthens, <0 when inner shortens
        # Positive Y rotation (clockwise from front) pays out left (-X) and winds in right (+X)
        ang = (dl / spool_r) if k == 0 else (-dl / spool_r)
        sp.rotation_euler = (0, ang, 0)
        sp.keyframe_insert("rotation_euler", index=1, frame=f)
for sp in spools:
    smooth_keys(sp)

# ---------- stage & dynamic camera ----------
bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, rig.get("base_bot_z", -34.0) * S))
floor = bpy.context.object; floor.name = "Floor"
floor.data.materials.append(mat("Floor", (0.64, 0.66, 0.70), 0.0, 0.55))

target = bpy.data.objects.new("CamTarget", None)
scn.collection.objects.link(target)
cam_d = bpy.data.cameras.new("Cam"); cam_d.lens = 45
cam = bpy.data.objects.new("Camera", cam_d); scn.collection.objects.link(cam)
tc = cam.constraints.new("TRACK_TO"); tc.target = target
tc.track_axis = "TRACK_NEGATIVE_Z"; tc.up_axis = "UP_Y"
scn.camera = cam

# Smooth camera framing: stays tall while tip curls (1..60), pushes in as base bends (60..115),
# holds curled hero view (115..150), then pulls back as base uncurls (150..190)
cam_keys = [
    (1,   (0.18, 0.0, 0.88), (1.05, -6.5, 1.65)),
    (60,  (0.18, 0.0, 0.88), (1.05, -6.5, 1.65)),
    (115, (0.34, 0.0, 0.18), (0.72, -3.5, 0.95)),
    (150, (0.34, 0.0, 0.18), (0.72, -3.5, 0.95)),
    (190, (0.18, 0.0, 0.88), (1.05, -6.5, 1.65)),
    (END, (0.18, 0.0, 0.88), (1.05, -6.5, 1.65)),
]
for f, tloc, cloc in cam_keys:
    target.location = tloc; target.keyframe_insert("location", frame=f)
    cam.location = cloc;    cam.keyframe_insert("location", frame=f)
smooth_keys(target)
smooth_keys(cam)

def light(name, loc, energy, size, rgb=(1, 1, 1), aim=None):
    d = bpy.data.lights.new(name, "AREA"); d.energy = energy; d.size = size; d.color = rgb
    o = bpy.data.objects.new(name, d); scn.collection.objects.link(o); o.location = loc
    c = o.constraints.new("TRACK_TO"); c.target = aim or target
    c.track_axis = "TRACK_NEGATIVE_Z"; c.up_axis = "UP_Y"

light("Key", (3.2, -4.2, 4.0), 950, 3.0)
light("Fill", (-4.0, -3.2, 2.0), 300, 4.0, (0.84, 0.90, 1.0))
light("CavityFill", (0.0, -2.5, -0.05), 45, 1.2, (0.95, 0.97, 1.0), aim=base)
light("Rim", (-1.0, 4.0, 4.0), 650, 2.2)

world = scn.world or bpy.data.worlds.new("World"); scn.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.08, 0.085, 0.10, 1)

# ---------- render settings ----------
for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
    try:
        scn.render.engine = eng; break
    except TypeError:
        pass
scn.render.resolution_x, scn.render.resolution_y = 1280, 720
scn.render.filepath = os.path.join(MEDIA_DIR, "spirobs_curl_")
try:
    scn.render.image_settings.media_type = "VIDEO"      # Blender 5.x
except Exception:
    pass
scn.render.image_settings.file_format = "FFMPEG"
scn.render.ffmpeg.format = "MPEG4"
scn.render.ffmpeg.codec = "H264"
scn.render.ffmpeg.constant_rate_factor = "HIGH"
try:
    scn.eevee.taa_render_samples = 48
except Exception:
    pass

scn.frame_set(1)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(CAD_DIR, "spirobs_anim.blend"))
print("SpiRobs animation ready:", N, "links,", END, "frames")

def preview(frames=(1, 60, 115, 190)):
    """Render a few PNG stills to check the motion before the full video."""
    r = scn.render; fmt = r.image_settings.file_format; fp = r.filepath
    try:
        r.image_settings.media_type = "IMAGE"
    except Exception:
        pass
    r.image_settings.file_format = "PNG"; r.resolution_percentage = 50
    for f in frames:
        scn.frame_set(f); r.filepath = os.path.join(DIR, "preview_%03d.png" % f)
        bpy.ops.render.render(write_still=True)
    try:
        r.image_settings.media_type = "VIDEO"
    except Exception:
        pass
    r.image_settings.file_format = fmt; r.filepath = fp; r.resolution_percentage = 100
    scn.frame_set(1)
    print("previews done")
