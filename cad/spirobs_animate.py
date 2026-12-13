# SpiRobs 3-String 3D Omnidirectional Curl & Sweep animation -- run inside Blender
# blender -b --python cad/spirobs_animate.py
import bpy, os, json, math
from mathutils import Matrix, Vector, Quaternion

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..")) if "__file__" in globals() else os.path.expanduser("~/skunkworks/spirobot")
CAD_DIR = os.path.join(ROOT, "cad")
DIR = os.path.join(ROOT, "game", "robot", "cad")
MEDIA_DIR = os.path.join(ROOT, "media")
S = 0.01                      # mm -> scene units
FPS, END = 30, 240
rig = json.load(open(os.path.join(DIR, "rig.json")))
N = rig["N"]
N_CAB = rig.get("n_cables", 3)
CABLE_ANGLES = [math.radians(a) for a in rig.get("cable_angles_deg", [0.0, 120.0, 240.0])]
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

def imp(name, smooth_angle_deg=32):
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

def smoothstep(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3.0 - 2.0 * x)

# ---------- base, 3 spoked spools at 120 deg, 22 conical links ----------
base = imp("Base", smooth_angle_deg=34)
base.data.materials.append(mat("Housing", (0.07, 0.075, 0.09), 0.25, 0.45))

spool_centers = rig["spool_centers"]
spool_axes = rig["spool_axes"]
spool_r = rig["spool_radius"] * S
spools = [imp("Spool%d" % k, smooth_angle_deg=32) for k in range(N_CAB)]
alu = mat("Aluminium", (0.86, 0.87, 0.90), 0.85, 0.22)
for k, sp in enumerate(spools):
    c = Vector(spool_centers[k]) * S
    sp.data.transform(Matrix.Translation(-c))
    sp.location = c
    sp.rotation_mode = "AXIS_ANGLE"
    ax = spool_axes[k]
    sp.rotation_axis_angle = (0.0, ax[0], ax[1], ax[2])
    sp.data.materials.append(alu)

links, parent = [], base
for i in range(N):
    o = imp("Link%02d" % i, smooth_angle_deg=36)
    p = Vector(rig["pivots"][i]) * S
    o.data.transform(Matrix.Translation(-p))
    o.location = p
    o.rotation_mode = "QUATERNION"
    t = i / (N - 1)
    o.data.materials.append(mat("Link%02d" % i, (0.95, 0.42 - 0.22 * t, 0.06 + 0.25 * t), 0.0, 0.34))
    bpy.context.view_layer.update()
    o.parent = parent
    o.matrix_parent_inverse = parent.matrix_world.inverted()
    links.append(o)
    parent = o

# ---------- 3 animated actuation cables at 0, 120, 240 deg (HOOK modifiers) ----------
scn = bpy.context.scene
cable_mat = mat("Tendon", (0.14, 0.16, 0.20), 0.80, 0.28)
base_top_z = rig["base_top_z"] * S
base_hole_r = rig["base_hole_r"] * S
link_r_bot = rig["link_hole_r_bot"]
link_r_top = rig["link_hole_r_top"]
link_z_bot = rig["link_z_bot"]
link_z_top = rig["link_z_top"]

anchor_coll = bpy.data.collections.new("CableAnchors")
scn.collection.children.link(anchor_coll)

cable_anchors = [[] for _ in range(N_CAB)]
for k, ang in enumerate(CABLE_ANGLES):
    ca, sa = math.cos(ang), math.sin(ang)
    sp_c = Vector(spool_centers[k]) * S
    # Spool drum inner tangent near base_hole_r
    pts = [
        (Vector((base_hole_r * ca, base_hole_r * sa, sp_c.z + spool_r * 0.65)), base, 1.0),
        (Vector((base_hole_r * ca, base_hole_r * sa, base_top_z)), base, 1.0),
    ]
    for i in range(N):
        t = i / (N - 1)
        rf = 1.0 - 0.60 * t
        rb = link_r_bot[i] * S
        rt = link_r_top[i] * S
        pts.append((Vector((rb * ca, rb * sa, link_z_bot[i] * S)), links[i], rf))
        pts.append((Vector((rt * ca, rt * sa, link_z_top[i] * S)), links[i], rf))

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

    co = bpy.data.objects.new("Cable_%d" % k, cd)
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

# ---------- 3D omnidirectional animation: curl -> 360 deg azimuthal sweep -> uncurl ----------
scn.render.fps = FPS
scn.frame_start, scn.frame_end = 1, END

sample_frames = sorted(set(list(range(1, END + 1, 3)) + [END]))
for f in sample_frames:
    # Azimuthal sweep around 3D space (0 -> 2*pi during frames 90..175)
    phi = 2.0 * math.pi * smoothstep((f - 90.0) / 85.0)
    bend_axis = Vector((-math.sin(phi), math.cos(phi), 0.0))
    for j, o in enumerate(links):
        lag = N - 1 - j
        c_on = smoothstep((f - (10.0 + lag * 1.8)) / 36.0)
        c_off = smoothstep((f - (178.0 + j * 1.1)) / 34.0)
        ang_j = MAXA * max(0.0, c_on - c_off)
        # Joint 0 bends in world azimuth phi; child joints continue curving in the same plane
        # (local +Y axis bends in plane phi=0, so joint 0 sets azimuth and child joints keep bend_axis=(0,1,0)
        #  OR rotating joint 0 around Z by phi then bending around Y keeps zero twist along the links!)
        if j == 0:
            q_az = Quaternion(Vector((0.0, 0.0, 1.0)), phi)
            q_b = Quaternion(Vector((0.0, 1.0, 0.0)), ang_j)
            # Bending around (-sin phi, cos phi, 0) without twisting the arm:
            o.rotation_quaternion = Quaternion(bend_axis, ang_j)
        else:
            # Because parent frame rotated by bend_axis (no twist), child's local bend_axis is identical!
            o.rotation_quaternion = Quaternion(bend_axis, ang_j)
        o.keyframe_insert("rotation_quaternion", frame=f)

for o in links:
    smooth_keys(o)

# Physically coupled rotation of all 3 spools from exact frame-by-frame tendon length deltas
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
L0 = [tendon_length(k) for k in range(N_CAB)]

for f in sample_frames:
    scn.frame_set(f)
    bpy.context.view_layer.update()
    for k, sp in enumerate(spools):
        dl = tendon_length(k) - L0[k]
        ang = -dl / spool_r
        ax = spool_axes[k]
        sp.rotation_axis_angle = (ang, ax[0], ax[1], ax[2])
        sp.keyframe_insert("rotation_axis_angle", frame=f)

for sp in spools:
    smooth_keys(sp)

anchor_coll.hide_viewport = True
anchor_coll.hide_render = True

# ---------- stage & dynamic camera ----------
bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, rig["base_bot_z"] * S))
floor = bpy.context.object; floor.name = "Floor"
floor.data.materials.append(mat("Floor", (0.64, 0.66, 0.70), 0.0, 0.55))

target = bpy.data.objects.new("CamTarget", None)
scn.collection.objects.link(target)
cam_d = bpy.data.cameras.new("Cam"); cam_d.lens = 45
cam = bpy.data.objects.new("Camera", cam_d); scn.collection.objects.link(cam)
tc = cam.constraints.new("TRACK_TO"); tc.target = target
tc.track_axis = "TRACK_NEGATIVE_Z"; tc.up_axis = "UP_Y"
scn.camera = cam

# Elevated 3/4 view showing all 3 spools, 3 cables at 120 deg, and the full 3D spiral sweep
cam_keys = [
    (1,   (0.05, 0.0, 0.85), (1.8, -6.2, 2.2)),
    (50,  (0.05, 0.0, 0.85), (1.8, -6.2, 2.2)),
    (95,  (0.10, 0.0, 0.22), (1.4, -3.9, 1.75)),
    (175, (0.10, 0.0, 0.22), (1.4, -3.9, 1.75)),
    (215, (0.05, 0.0, 0.85), (1.8, -6.2, 2.2)),
    (END, (0.05, 0.0, 0.85), (1.8, -6.2, 2.2)),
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

light("Key", (3.2, -4.2, 4.2), 950, 3.0)
light("Fill", (-4.0, -3.2, 2.0), 320, 4.0, (0.84, 0.90, 1.0))
light("CavityFill", (0.8, -2.5, 0.15), 55, 1.2, (0.95, 0.97, 1.0), aim=base)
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
os.makedirs(MEDIA_DIR, exist_ok=True)
scn.render.filepath = os.path.join(MEDIA_DIR, "spirobs_curl_")
try:
    scn.render.image_settings.media_type = "VIDEO"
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
print("SpiRobs 3-string animation ready:", N, "links,", N_CAB, "cables,", END, "frames")

def preview(frames=(1, 85, 130, 160), out_dir=None):
    out_dir = out_dir or CAD_DIR
    r = scn.render; fmt = r.image_settings.file_format; fp = r.filepath
    try:
        r.image_settings.media_type = "IMAGE"
    except Exception:
        pass
    r.image_settings.file_format = "PNG"; r.resolution_percentage = 50
    for f in frames:
        scn.frame_set(f); r.filepath = os.path.join(out_dir, "preview3_%03d.png" % f)
        bpy.ops.render.render(write_still=True)
    try:
        r.image_settings.media_type = "VIDEO"
    except Exception:
        pass
    r.image_settings.file_format = fmt; r.filepath = fp; r.resolution_percentage = 100
    scn.frame_set(1)
    print("previews done")
