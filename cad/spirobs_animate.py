# SpiRobs 3-String Upside-Down 2D-Gantry Bounce-Into-Cup Physics Animation
# Run inside Blender:
#   blender -b --python cad/spirobs_animate.py
# To also render full 720p MP4:
#   blender -b --python cad/spirobs_animate.py -- --render
import bpy, bmesh, os, sys, json, math
from mathutils import Matrix, Vector, Quaternion

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..")) if "__file__" in globals() else os.path.expanduser("~/skunkworks/spirobot")
CAD_DIR = os.path.join(ROOT, "cad")
DIR = os.path.join(ROOT, "game", "robot", "cad")
MEDIA_DIR = os.path.join(ROOT, "media")
S = 0.01                      # mm -> scene units (1 BU = 100 mm)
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

scn = bpy.context.scene
scn.render.fps = FPS
scn.frame_start, scn.frame_end = 1, END
if scn.rigidbody_world:
    bpy.ops.rigidbody.world_remove()

# ---------- helpers ----------
def mat(name, rgb, metal=0.0, rough=0.4, coat=0.0):
    m = bpy.data.materials.new(name)
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    if coat > 0.0 and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
    return m

def imp(name, smooth_angle_deg=32):
    p = os.path.join(DIR, name + ".obj")
    bpy.ops.wm.obj_import(filepath=p, forward_axis="Y", up_axis="Z", global_scale=S)
    o = bpy.context.selected_objects[0]
    o.name = name
    o.data.transform(o.matrix_basis)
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

def make_box(name, size, loc, material, parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.0))
    o = bpy.context.object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    o.data.materials.append(material)
    if parent:
        o.parent = parent
    o.location = loc
    return o

def make_cyl(name, r, h, loc, rot=(0, 0, 0), material=None, segs=32, parent=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segs, radius=r, depth=h, location=(0.0, 0.0, 0.0), rotation=rot)
    o = bpy.context.object
    o.name = name
    for poly in o.data.polygons:
        poly.use_smooth = True
    es = o.modifiers.new("EdgeSplit", "EDGE_SPLIT")
    es.split_angle = math.radians(35)
    if material:
        o.data.materials.append(material)
    if parent:
        o.parent = parent
    o.location = loc
    return o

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

def smooth_keys(obj, interp="BEZIER"):
    for fc in get_fcurves(obj):
        for kp in fc.keyframe_points:
            kp.interpolation = interp
            if interp == "BEZIER":
                kp.handle_left_type = "AUTO_CLAMPED"
                kp.handle_right_type = "AUTO_CLAMPED"

def smoothstep(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3.0 - 2.0 * x)

def smootherstep(x):
    x = max(0.0, min(1.0, x))
    return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)

# ---------- materials ----------
mat_table = mat("TableTop", (0.78, 0.74, 0.67), metal=0.0, rough=0.38)
mat_table_trim = mat("TableTrim", (0.13, 0.15, 0.18), metal=0.65, rough=0.32)
mat_floor = mat("StudioFloor", (0.18, 0.20, 0.24), metal=0.0, rough=0.68)
mat_frame = mat("GantryFrame", (0.17, 0.19, 0.23), metal=0.72, rough=0.30)
mat_rail = mat("SteelRail", (0.88, 0.90, 0.93), metal=0.95, rough=0.12)
mat_carriage = mat("CarriageBlue", (0.12, 0.42, 0.78), metal=0.50, rough=0.25)
mat_accent = mat("BrassAccent", (0.86, 0.66, 0.22), metal=0.85, rough=0.22)
mat_cup = mat("CeramicCup", (0.10, 0.46, 0.58), metal=0.0, rough=0.16, coat=0.7)
mat_ball = mat("BouncyBall", (0.95, 0.16, 0.07), metal=0.0, rough=0.14, coat=0.8)
mat_ball_stripe = mat("BallStripe", (0.98, 0.90, 0.74), metal=0.0, rough=0.20, coat=0.5)
mat_housing = mat("Housing", (0.07, 0.075, 0.09), metal=0.25, rough=0.45)
mat_alu = mat("Aluminium", (0.86, 0.87, 0.90), metal=0.85, rough=0.22)
mat_cable = mat("Tendon", (0.11, 0.13, 0.17), metal=0.82, rough=0.25)
mat_bounce_ring = mat("BounceMark", (0.16, 0.52, 0.66), metal=0.15, rough=0.40)

# ---------- scene geometry constants ----------
TABLE_X = 3.25
TABLE_Y = 1.65
TABLE_THICK = 0.18
# Gantry frame sits high at Z = 2.74 so:
# - Overhead X-beams & sliding 2D XY carriage are completely above the cup (Z=0.68) & bounce arc (Z=1.35)
# - Hanging upside-down SpiRob base sits at Z = 2.54..2.20, pivot0 at Z = 2.20, straight tip hovers at Z = 0.10!
GANTRY_Z = 2.74
GX_HALF = 2.95
GY_HALF = 1.44
BASE_BOT_Z = rig["base_bot_z"] * S  # -0.34

BALL_R = 0.20
PICK_XY = Vector((-1.68, -0.45))
CUP_XY = Vector((1.72, 0.44))
CUP_H = 0.66
CUP_R_BOT_IN = 0.35
CUP_R_TOP_IN = 0.44
CUP_WALL = 0.052
CUP_FLOOR = 0.06

# ---------- studio floor & table platform ----------
bpy.ops.mesh.primitive_plane_add(size=45.0, location=(0.0, 0.0, -2.0))
floor = bpy.context.object
floor.name = "StudioFloor"
floor.data.materials.append(mat_floor)

table = make_box("TablePlatform", (TABLE_X * 2.0, TABLE_Y * 2.0, TABLE_THICK),
                 (0.0, 0.0, -TABLE_THICK * 0.5), mat_table)
make_box("TableApron", (TABLE_X * 2.04, TABLE_Y * 2.04, TABLE_THICK * 0.72),
         (0.0, 0.0, -TABLE_THICK * 0.62), mat_table_trim)
for sx in (-1, 1):
    for sy in (-1, 1):
        make_box(f"TableLeg_{sx}_{sy}", (0.14, 0.14, 1.85),
                 (sx * (TABLE_X - 0.25), sy * (TABLE_Y - 0.22), -TABLE_THICK - 0.925), mat_table_trim)

# Brass pickup ring + pedestal placeholder (exact height matched to 3-string grasp pocket below)
pick_pedestal = make_cyl("PickupPedestal", 0.13, 0.50, (PICK_XY.x, PICK_XY.y, 0.25), material=mat_frame)
pick_ped_base = make_cyl("PickupPedestalFoot", 0.22, 0.04, (PICK_XY.x, PICK_XY.y, 0.02), material=mat_accent)
bpy.ops.mesh.primitive_torus_add(
    major_radius=0.17, minor_radius=0.022, major_segments=48, minor_segments=16,
    location=(PICK_XY.x, PICK_XY.y, 0.50)
)
pick_ring = bpy.context.object
pick_ring.name = "PickupRing"
for poly in pick_ring.data.polygons:
    poly.use_smooth = True
pick_ring.data.materials.append(mat_accent)

# ---------- hollow ceramic cup (real hollow interior for Bullet MESH collision) ----------
def build_hollow_cup(name, xy, r_bot_in, r_top_in, h, wall, floor_t, material):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    scn.collection.objects.link(obj)
    obj.location = (xy.x, xy.y, 0.0)
    bm = bmesh.new()
    segs = 48
    r_bot_out = r_bot_in + wall
    r_top_out = r_top_in + wall
    profile = [
        (0.0, 0.0),
        (r_bot_out - 0.02, 0.0),
        (r_bot_out, 0.025),
        (r_top_out, h - 0.02),
        (r_top_out - 0.012, h),
        (r_top_in + 0.012, h),
        (r_top_in, h - 0.02),
        (r_bot_in, floor_t + 0.02),
        (r_bot_in - 0.02, floor_t),
        (0.0, floor_t),
    ]
    rings = []
    for r, z in profile:
        if r < 1e-5:
            rings.append([bm.verts.new((0.0, 0.0, z))])
        else:
            ring = []
            for s in range(segs):
                a = 2.0 * math.pi * s / segs
                ring.append(bm.verts.new((r * math.cos(a), r * math.sin(a), z)))
            rings.append(ring)
    for idx in range(len(rings) - 1):
        r0, r1 = rings[idx], rings[idx + 1]
        if len(r0) == 1 and len(r1) > 1:
            c = r0[0]
            for s in range(segs):
                bm.faces.new((c, r1[(s + 1) % segs], r1[s]))
        elif len(r0) > 1 and len(r1) == 1:
            c = r1[0]
            for s in range(segs):
                bm.faces.new((r0[s], r0[(s + 1) % segs], c))
        else:
            for s in range(segs):
                sn = (s + 1) % segs
                bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = True
    es = obj.modifiers.new("EdgeSplit", "EDGE_SPLIT")
    es.split_angle = math.radians(40)
    obj.data.materials.append(material)

    # Ceramic handle on +X side
    cd = bpy.data.curves.new("CupHandleCurve", "CURVE")
    cd.dimensions = "3D"
    cd.bevel_depth = 0.034
    cd.bevel_resolution = 6
    spl = cd.splines.new("BEZIER")
    h_pts = [
        (r_top_out - 0.03, 0.0, h * 0.78),
        (r_top_out + 0.21, 0.0, h * 0.72),
        (r_top_out + 0.20, 0.0, h * 0.28),
        (r_bot_out - 0.02, 0.0, h * 0.20),
    ]
    spl.bezier_points.add(len(h_pts) - 1)
    for k, pt in enumerate(h_pts):
        bp = spl.bezier_points[k]
        bp.co = pt
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"
    ho = bpy.data.objects.new("CupHandle", cd)
    scn.collection.objects.link(ho)
    ho.data.materials.append(material)
    ho.parent = obj
    return obj

cup = build_hollow_cup("Cup", CUP_XY, CUP_R_BOT_IN, CUP_R_TOP_IN, CUP_H, CUP_WALL, CUP_FLOOR, mat_cup)

# ---------- bouncy ball ----------
bpy.ops.mesh.primitive_uv_sphere_add(segments=36, ring_count=20, radius=BALL_R,
                                     location=(PICK_XY.x, PICK_XY.y, BALL_R))
ball = bpy.context.object
ball.name = "BouncyBall"
ball.data.materials.append(mat_ball)
ball.data.materials.append(mat_ball_stripe)
for poly in ball.data.polygons:
    poly.use_smooth = True
    if abs(poly.center.z) < BALL_R * 0.18:
        poly.material_index = 1

# ---------- overhead 2D XY moving gantry platform (clean local-space hierarchy!) ----------
# 4 corner columns rising from table corners
for sx in (-1, 1):
    for sy in (-1, 1):
        make_box(f"GantryPost_{sx}_{sy}", (0.11, 0.11, GANTRY_Z + 0.08),
                 (sx * GX_HALF, sy * GY_HALF, (GANTRY_Z + 0.08) * 0.5), mat_frame)
        make_box(f"PostFoot_{sx}_{sy}", (0.20, 0.20, 0.04),
                 (sx * GX_HALF, sy * GY_HALF, 0.02), mat_accent)

# Fixed outer X-axis rails & linear guide rods
for sy in (-1, 1):
    make_box(f"XBeam_{sy}", (GX_HALF * 2.0 + 0.16, 0.10, 0.11),
             (0.0, sy * GY_HALF, GANTRY_Z + 0.05), mat_frame)
    make_cyl(f"XGuideRod_{sy}", 0.026, GX_HALF * 2.0,
             (0.0, sy * (GY_HALF - 0.075), GANTRY_Z - 0.02),
             rot=(0.0, math.pi * 0.5, 0.0), material=mat_rail)
for sx in (-1, 1):
    make_box(f"EndTie_{sx}", (0.10, GY_HALF * 2.0 + 0.12, 0.10),
             (sx * GX_HALF, 0.0, GANTRY_Z + 0.08), mat_frame)

# Moving X-axis Bridge (slides smoothly along X!)
x_bridge = bpy.data.objects.new("GantryXBridge", None)
scn.collection.objects.link(x_bridge)
x_bridge.location = (0.0, 0.0, GANTRY_Z - 0.02)
for sy in (-1, 1):
    make_box(f"XSliderBlock_{sy}", (0.30, 0.18, 0.16),
             (0.0, sy * (GY_HALF - 0.06), 0.0), mat_carriage, parent=x_bridge)
    # Brass bearing collars on X guide rods
    make_cyl(f"XBearing_{sy}", 0.044, 0.34,
             (0.0, sy * (GY_HALF - 0.075), 0.0),
             rot=(0.0, math.pi * 0.5, 0.0), material=mat_accent, parent=x_bridge)
# Twin polished Y-axis guide rods + bridge spine spanning Y
for dx in (-0.095, 0.095):
    make_cyl(f"YGuideRod_{dx:+.2f}", 0.024, GY_HALF * 2.0 - 0.18,
             (dx, 0.0, -0.025), rot=(math.pi * 0.5, 0.0, 0.0), material=mat_rail, parent=x_bridge)
make_box("YBridgeSpine", (0.16, GY_HALF * 2.0 - 0.14, 0.055),
         (0.0, 0.0, 0.065), mat_frame, parent=x_bridge)

# Moving Y-axis Carriage / Trolley (slides along Y on the X-bridge -> visible 2D XY platform!)
xy_carriage = bpy.data.objects.new("GantryXYCarriage", None)
scn.collection.objects.link(xy_carriage)
xy_carriage.parent = x_bridge
xy_carriage.location = (0.0, 0.0, -0.025)
make_box("TrolleyBody", (0.38, 0.36, 0.12), (0.0, 0.0, 0.0), mat_carriage, parent=xy_carriage)
for dx in (-0.095, 0.095):
    make_cyl(f"YBearing_{dx:+.2f}", 0.042, 0.40,
             (dx, 0.0, 0.0), rot=(math.pi * 0.5, 0.0, 0.0), material=mat_accent, parent=xy_carriage)
make_cyl("MountPlate", 0.39, 0.045, (0.0, 0.0, -0.082), material=mat_accent, parent=xy_carriage)

# Underside of MountPlate in xy_carriage local space is at z = -0.1045 -> world Z = 2.74 - 0.02 - 0.025 - 0.1045 = 2.5905.
# Flipped 180 deg around X, base_bot_z (-0.34) meets underside when robot_root local z = -0.1045 - 0.34 = -0.4445!
# That puts pivot0 at world Z = 2.5905 - 0.34 = 2.2505, and straight hanging tip at Z = 2.2505 - 2.0985 = 0.152!
ROBOT_LOCAL_Z = -0.1045 + BASE_BOT_Z  # -0.4445

# ---------- 3-string SpiRob built at identity under robot_root, then mounted UPSIDE DOWN ----------
robot_root = bpy.data.objects.new("SpiRobRoot", None)
scn.collection.objects.link(robot_root)
robot_root.location = (0.0, 0.0, 0.0)

base = imp("Base", smooth_angle_deg=34)
base.data.materials.append(mat_housing)
base.parent = robot_root

spool_centers = rig["spool_centers"]
spool_axes = rig["spool_axes"]
spool_r = rig["spool_radius"] * S
spools = [imp("Spool%d" % k, smooth_angle_deg=32) for k in range(N_CAB)]
for k, sp in enumerate(spools):
    c = Vector(spool_centers[k]) * S
    sp.data.transform(Matrix.Translation(-c))
    sp.location = c
    sp.rotation_mode = "AXIS_ANGLE"
    ax = spool_axes[k]
    sp.rotation_axis_angle = (0.0, ax[0], ax[1], ax[2])
    sp.data.materials.append(mat_alu)
    sp.parent = base

links, parent_obj = [], base
for i in range(N):
    o = imp("Link%02d" % i, smooth_angle_deg=36)
    p = Vector(rig["pivots"][i]) * S
    o.data.transform(Matrix.Translation(-p))
    o.location = p
    o.rotation_mode = "QUATERNION"
    t = i / (N - 1)
    o.data.materials.append(mat("Link%02d" % i, (0.95, 0.44 - 0.22 * t, 0.07 + 0.24 * t), 0.0, 0.34))
    bpy.context.view_layer.update()
    o.parent = parent_obj
    o.matrix_parent_inverse = parent_obj.matrix_world.inverted()
    links.append(o)
    parent_obj = o

# 3 animated actuation cables at 0, 120, 240 deg (HOOK modifiers in robot_root local space)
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
    co.data.materials.append(mat_cable)
    co.parent = robot_root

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

# Mount robot_root UPSIDE DOWN on the underside of xy_carriage!
bpy.context.view_layer.update()
robot_root.parent = xy_carriage
robot_root.location = (0.0, 0.0, ROBOT_LOCAL_Z)
robot_root.rotation_euler = (math.pi, 0.0, 0.0)
bpy.context.view_layer.update()

print(f"Upside-down SpiRob: base_top Z={base.matrix_world.translation.z + 0.34:.3f}, "
      f"pivot0 Z={links[0].matrix_world.translation.z:.3f}, "
      f"straight tip Z={links[-1].matrix_world.translation.z:.3f}")

# ---------- two-zone 3-string spiral pose (proximal reach + distal wrap!) ----------
# Proximal links (0..5) control elevation/lift & throw whip; distal links (6..21) wrap tightly around ball!
def set_arm_pose(prox_curl, dist_curl, phi_rad):
    phi_local = -phi_rad
    bend_axis = Vector((-math.sin(phi_local), math.cos(phi_local), 0.0))
    for j, o in enumerate(links):
        t = j / (N - 1)
        # Smooth blend from proximal curl (j=0..5) to distal spiral wrap (j=6..21)
        blend = smoothstep((t - 0.16) / 0.24)
        c = prox_curl * (1.0 - blend) + dist_curl * blend
        ang = MAXA * c
        o.rotation_quaternion = Quaternion(bend_axis, ang)

def get_pocket_center():
    """Center of the distal spiral loop (links 9..20) where the ball sits cradled."""
    bpy.context.view_layer.update()
    pts = [links[i].matrix_world.translation for i in range(9, 21)]
    return sum(pts, Vector((0.0, 0.0, 0.0))) / len(pts)

TOSS_DIR = (CUP_XY - PICK_XY).normalized()
PHI_TOSS = math.atan2(TOSS_DIR.y, TOSS_DIR.x)

# Measure distal-wrap grasp pocket when proximal stays nearly vertical (reaches right down to pickup pedestal!)
x_bridge.location.x = 0.0
xy_carriage.location.y = 0.0
set_arm_pose(prox_curl=0.06, dist_curl=0.90, phi_rad=PHI_TOSS)
bpy.context.view_layer.update()
pick_pocket_local = get_pocket_center()
# Match pickup pedestal height so the ball sits EXACTLY inside the 3-string curled spiral pocket at grab!
PICK_BALL_Z = pick_pocket_local.z
PEDESTAL_H = max(0.08, PICK_BALL_Z - BALL_R * 0.96)
pick_pedestal.scale.z = PEDESTAL_H / 0.50
pick_pedestal.location = (PICK_XY.x, PICK_XY.y, PEDESTAL_H * 0.5)
pick_ring.location = (PICK_XY.x, PICK_XY.y, PEDESTAL_H)
ball.location = (PICK_XY.x, PICK_XY.y, PICK_BALL_Z)

# Measure lifted pocket when proximal curls up to 0.72 (lifts ball cleanly high above pedestal!)
set_arm_pose(prox_curl=0.72, dist_curl=0.95, phi_rad=PHI_TOSS)
bpy.context.view_layer.update()
lift_pocket_local = get_pocket_center()
print(f"Grasp pocket Z (distal wrap): {pick_pocket_local.z:.3f} (pedestal H={PEDESTAL_H:.3f}, ball Z={PICK_BALL_Z:.3f}), "
      f"Lifted pocket Z: {lift_pocket_local.z:.3f}")

GANTRY_PICK_XY = PICK_XY - Vector((pick_pocket_local.x, pick_pocket_local.y))

# Timeline beats
F_ARRIVE = 42
F_WRAP_START = 34
F_GRAB = 74
F_WINDUP = 118
F_RELEASE = 134

# Subtle bounce target ring on table (moved to exact calibrated Bullet contact after bake)
bpy.ops.mesh.primitive_torus_add(
    major_radius=0.25, minor_radius=0.012, major_segments=48, minor_segments=12,
    location=(0.15, 0.05, 0.004)
)
bounce_ring = bpy.context.object
bounce_ring.name = "BounceZoneRing"
for poly in bounce_ring.data.polygons:
    poly.use_smooth = True
bounce_ring.data.materials.append(mat_bounce_ring)

# ---------- setup Blender Bullet Rigid Body World ----------
bpy.ops.rigidbody.world_add()
rbw = scn.rigidbody_world
rbw.substeps_per_frame = 20
rbw.solver_iterations = 30
rbw.point_cache.frame_start = 1
rbw.point_cache.frame_end = END

def add_rb(obj, rb_type, shape, mass=1.0, restitution=0.5, friction=0.5, margin=0.002, mesh_source="FINAL"):
    bpy.context.view_layer.objects.active = obj
    bpy.ops.rigidbody.object_add(type=rb_type)
    rb = obj.rigid_body
    rb.collision_shape = shape
    rb.mass = mass
    rb.restitution = restitution
    rb.friction = friction
    rb.use_margin = True
    rb.collision_margin = margin
    if shape == "MESH":
        rb.mesh_source = mesh_source
    return rb

add_rb(table, "PASSIVE", "BOX", restitution=0.90, friction=0.14, margin=0.002)
add_rb(cup, "PASSIVE", "MESH", restitution=0.24, friction=0.70, margin=0.002, mesh_source="FINAL")
ball_rb = add_rb(ball, "ACTIVE", "SPHERE", mass=0.08, restitution=0.90, friction=0.14, margin=0.002)
ball_rb.linear_damping = 0.01
ball_rb.angular_damping = 0.06

# ---------- keyframe 2D XY gantry, 3-string SpiRob, coupled spools, and ball handoff ----------
def animate_all(v_release):
    for o in [x_bridge, xy_carriage, ball] + links + spools:
        o.animation_data_clear()

    P_REL = Vector((-0.24, -0.05, 1.08))
    dt = 1.0 / FPS

    gantry_start = Vector((0.35, 0.65))     # starts offset in BOTH X and Y!
    gantry_carry = Vector((-0.92, -0.18))   # mid-transport XY
    gantry_rel_xy = Vector((P_REL.x - lift_pocket_local.x * 0.65, P_REL.y - lift_pocket_local.y * 0.65))
    gantry_follow = gantry_rel_xy + Vector((0.12, 0.08))

    for f in range(1, END + 1):
        # 1) 2D XY Gantry motion along BOTH X-bridge and Y-trolley
        if f <= F_ARRIVE:
            u = smootherstep((f - 1.0) / (F_ARRIVE - 1.0))
            gxy = gantry_start.lerp(GANTRY_PICK_XY, u)
        elif f <= F_GRAB:
            gxy = GANTRY_PICK_XY.copy()
        elif f <= F_WINDUP:
            u = smootherstep((f - F_GRAB) / (F_WINDUP - F_GRAB))
            gxy = GANTRY_PICK_XY.lerp(gantry_carry, u)
        elif f <= F_RELEASE:
            u = smoothstep((f - F_WINDUP) / (F_RELEASE - F_WINDUP))
            gxy = gantry_carry.lerp(gantry_rel_xy, u)
        elif f <= F_RELEASE + 26:
            u = smootherstep((f - F_RELEASE) / 26.0)
            gxy = gantry_rel_xy.lerp(gantry_follow, u)
        else:
            gxy = gantry_follow.copy()

        x_bridge.location.x = gxy.x
        xy_carriage.location.y = gxy.y
        x_bridge.keyframe_insert("location", index=0, frame=f)
        xy_carriage.keyframe_insert("location", index=1, frame=f)

        # 2) 3-String SpiRob pose: stay safely clear of table -> distal wrap around ball -> proximal lift -> whip release!
        if f < F_WRAP_START:
            u = smoothstep((f - 1.0) / (F_WRAP_START - 1.0))
            prox = 0.36 - 0.30 * u
            dist = 0.16 * u
            phi = PHI_TOSS + 0.30 * (1.0 - u)
        elif f <= F_GRAB:
            u = smootherstep((f - F_WRAP_START) / (F_GRAB - F_WRAP_START))
            prox = 0.06
            dist = 0.16 + (0.90 - 0.16) * u
            phi = PHI_TOSS
        elif f <= F_WINDUP:
            # Coil proximal links to LIFT the wrapped ball high off the pedestal while gantry glides across!
            u = smootherstep((f - F_GRAB) / (F_WINDUP - F_GRAB))
            prox = 0.06 + (0.72 - 0.06) * u
            dist = 0.90 + 0.05 * u
            phi = PHI_TOSS
        elif f <= F_RELEASE:
            # Whip & open distal links to sling the ball downward-forward toward the bounce zone!
            u = smoothstep((f - F_WINDUP) / (F_RELEASE - F_WINDUP))
            prox = 0.72 - 0.26 * u
            dist = 0.96 - 0.62 * u
            phi = PHI_TOSS
        elif f <= F_RELEASE + 26:
            # Open follow-through pose high above the table (zero clipping!)
            u = smootherstep((f - F_RELEASE) / 26.0)
            prox = 0.46 - 0.06 * u
            dist = 0.34 - 0.18 * u
            phi = PHI_TOSS
        else:
            # Gentle 3-string 3D celebration wave overhead while watching ball settle in cup
            u = (f - (F_RELEASE + 26)) / max(1.0, (END - (F_RELEASE + 26)))
            prox = 0.40 + 0.08 * math.sin(u * math.pi)
            dist = 0.16 + 0.18 * math.sin(u * math.pi)
            phi = PHI_TOSS + 0.55 * math.sin(u * math.pi)

        set_arm_pose(prox, dist, phi)
        for o in links:
            o.keyframe_insert("rotation_quaternion", frame=f)

    # Second pass: ball kinematic ride inside pocket -> exact launch trajectory handoff at F_RELEASE
    ball_pick_pos = Vector((PICK_XY.x, PICK_XY.y, PICK_BALL_Z))
    for f in range(1, F_RELEASE + 1):
        scn.frame_set(f)
        bpy.context.view_layer.update()
        if f <= F_GRAB:
            bpos = ball_pick_pos.copy()
        elif f <= F_RELEASE - 10:
            u = smoothstep((f - F_GRAB) / 14.0)
            pocket = get_pocket_center()
            pocket.z = max(BALL_R, pocket.z)
            bpos = ball_pick_pos.lerp(pocket, u)
        else:
            u = smoothstep((f - (F_RELEASE - 10)) / 7.0)
            pocket = get_pocket_center()
            launch_pos = P_REL + v_release * ((f - F_RELEASE) * dt)
            bpos = pocket.lerp(launch_pos, u)

        ball.location = bpos
        ball.keyframe_insert("location", frame=f)
        if f in (1, F_RELEASE - 1):
            ball_rb.kinematic = True
            ball_rb.keyframe_insert("kinematic", frame=f)

    ball_rb.kinematic = False
    ball_rb.keyframe_insert("kinematic", frame=F_RELEASE)

    for fc in get_fcurves(ball):
        if "kinematic" in fc.data_path:
            for kp in fc.keyframe_points:
                kp.interpolation = "CONSTANT"
        elif fc.data_path == "location":
            for kp in fc.keyframe_points:
                if kp.co.x >= F_RELEASE - 4:
                    kp.interpolation = "LINEAR"

    # Third pass: exact tendon-length coupled rotation of all 3 spools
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
    for f in range(1, END + 1, 2):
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

# ---------- Bullet Rigid Body bake & calibration loop ----------
def bake_and_measure():
    bpy.ops.ptcache.free_bake_all()
    bpy.ops.ptcache.bake_all(bake=True)
    pts = []
    bounce_frame = None
    peak_after_bounce = 0.0
    for f in range(F_RELEASE, END + 1):
        scn.frame_set(f)
        bpy.context.view_layer.update()
        p = ball.matrix_world.translation.copy()
        pts.append((f, p))
        if bounce_frame is None and p.z < BALL_R + 0.06 and f > F_RELEASE + 2:
            bounce_frame = f
        if bounce_frame is not None and f > bounce_frame and p.z > peak_after_bounce:
            peak_after_bounce = p.z

    entry_xy = None
    entry_frame = None
    peak_frame = bounce_frame or F_RELEASE
    if bounce_frame is not None:
        best_z = -1.0
        for f, p in pts:
            if f > bounce_frame and p.z > best_z:
                best_z = p.z
                peak_frame = f
        for idx in range(1, len(pts)):
            f0, p0 = pts[idx - 1]
            f1, p1 = pts[idx]
            if f0 >= peak_frame and p0.z >= CUP_H + BALL_R * 0.5 and p1.z <= CUP_H + BALL_R * 0.5:
                t = (p0.z - (CUP_H + BALL_R * 0.5)) / max(1e-6, p0.z - p1.z)
                p_cross = p0.lerp(p1, t)
                entry_xy = Vector((p_cross.x, p_cross.y))
                entry_frame = f1
                break

    final_p = pts[-1][1]
    in_cup = (
        math.hypot(final_p.x - CUP_XY.x, final_p.y - CUP_XY.y) < CUP_R_TOP_IN - BALL_R * 0.15
        and CUP_FLOOR <= final_p.z <= CUP_H
    )
    return {
        "bounce_frame": bounce_frame,
        "peak_frame": peak_frame,
        "peak_z": peak_after_bounce,
        "entry_frame": entry_frame,
        "entry_xy": entry_xy,
        "final_p": final_p,
        "in_cup": in_cup,
    }

v_rel = Vector((2.15, 0.52, -5.15))
best_res = None
for it in range(7):
    animate_all(v_rel)
    res = bake_and_measure()
    best_res = res
    exy = res["entry_xy"]
    print(f"[Calib {it}] v=({v_rel.x:.3f},{v_rel.y:.3f},{v_rel.z:.3f}) -> "
          f"bounce_f={res['bounce_frame']}, peak_z={res['peak_z']:.3f}, "
          f"entry={None if exy is None else (round(exy.x,3), round(exy.y,3))}, "
          f"final=({res['final_p'].x:.3f},{res['final_p'].y:.3f},{res['final_p'].z:.3f}), "
          f"in_cup={res['in_cup']}")
    if res["in_cup"] and exy is not None and (exy - CUP_XY).length < 0.07:
        print("CALIBRATED: dead-center bounce into cup verified in Bullet Rigid Body!")
        break
    if res["bounce_frame"] is None:
        v_rel.z -= 0.6
        continue
    if res["peak_z"] < CUP_H + BALL_R + 0.30:
        v_rel.z -= 0.50
    elif res["peak_z"] > CUP_H + BALL_R + 0.72:
        v_rel.z += 0.35
    if exy is not None:
        err = CUP_XY - exy
        t_flight = max(0.45, (res["entry_frame"] - F_RELEASE) / FPS)
        v_rel.x += 0.85 * err.x / t_flight
        v_rel.y += 0.85 * err.y / t_flight
    else:
        err = CUP_XY - Vector((res["final_p"].x, res["final_p"].y))
        v_rel.x += 0.6 * err.x
        v_rel.y += 0.6 * err.y

assert best_res["bounce_frame"] is not None, "Ball did not bounce on table!"
assert best_res["peak_z"] > CUP_H + BALL_R * 0.8, f"peak_z={best_res['peak_z']:.3f} too low!"
assert best_res["in_cup"], f"Ball ended at {best_res['final_p']}, not inside cup at {CUP_XY}!"

# Verify no SpiRob link ever clips below table top Z=0
min_link_z = 999.0
for f in range(1, END + 1, 4):
    scn.frame_set(f)
    bpy.context.view_layer.update()
    for l in links:
        z = l.matrix_world.translation.z
        if z < min_link_z:
            min_link_z = z
print(f"Minimum SpiRob link pivot Z across animation: {min_link_z:.3f} (table top = 0.000)")

# Center subtle bounce ring right on the actual Bullet bounce impact point
scn.frame_set(best_res["bounce_frame"])
bpy.context.view_layer.update()
bp = ball.matrix_world.translation
bounce_ring.location = (bp.x, bp.y, 0.004)
print(f"Real Bullet bounce at ({bp.x:.3f}, {bp.y:.3f}) on frame {best_res['bounce_frame']}")

anchor_coll.hide_viewport = True
anchor_coll.hide_render = True

# ---------- camera & studio lighting ----------
target = bpy.data.objects.new("CamTarget", None)
scn.collection.objects.link(target)
cam_d = bpy.data.cameras.new("Cam")
cam_d.lens = 38
cam = bpy.data.objects.new("Camera", cam_d)
scn.collection.objects.link(cam)
tc = cam.constraints.new("TRACK_TO")
tc.target = target
tc.track_axis = "TRACK_NEGATIVE_Z"
tc.up_axis = "UP_Y"
scn.camera = cam

# Camera elevated cleanly ABOVE the overhead gantry (or clear 3/4 view) so you clearly see:
# 1) Both X and Y rails + blue XY moving platform gliding in 2D overhead,
# 2) Upside-down 3-string SpiRob wrapping & lifting the ball,
# 3) Crisp table bounce & arc into the cup,
# 4) Finale glide up & closer looking right DOWN into the cup so the red ball inside is unmistakably visible!
cam_keys = [
    (1,   (-0.05, 0.00, 1.38), (0.30, -7.20, 4.05)),
    (74,  (-0.35, -0.10, 1.18), (-0.30, -6.70, 3.55)),
    (130, (0.05,  0.00, 1.20), (0.25, -6.95, 3.65)),
    (180, (0.75,  0.22, 0.90), (1.05, -5.85, 3.45)),
    (END, (1.28,  0.34, 0.55), (1.72, -3.55, 3.35)),
]
for f, tloc, cloc in cam_keys:
    target.location = tloc; target.keyframe_insert("location", frame=f)
    cam.location = cloc;    cam.keyframe_insert("location", frame=f)
smooth_keys(target)
smooth_keys(cam)

def add_light(name, loc, energy, size, rgb=(1, 1, 1), aim=None):
    d = bpy.data.lights.new(name, "AREA")
    d.energy = energy
    d.size = size
    d.color = rgb
    o = bpy.data.objects.new(name, d)
    scn.collection.objects.link(o)
    o.location = loc
    c = o.constraints.new("TRACK_TO")
    c.target = aim or target
    c.track_axis = "TRACK_NEGATIVE_Z"
    c.up_axis = "UP_Y"

add_light("Key", (4.5, -5.5, 6.8), 2100, 4.2, (1.0, 0.97, 0.92))
add_light("Fill", (-5.5, -4.0, 4.2), 750, 5.0, (0.84, 0.91, 1.0))
add_light("Rim", (-1.5, 5.5, 5.5), 1150, 3.5, (0.95, 0.98, 1.0))

world = scn.world or bpy.data.worlds.new("World")
scn.world = world
world.node_tree.nodes["Background"].inputs[0].default_value = (0.075, 0.085, 0.105, 1.0)

# ---------- render settings ----------
for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
    try:
        scn.render.engine = eng
        break
    except TypeError:
        pass
scn.render.resolution_x, scn.render.resolution_y = 1280, 720
os.makedirs(MEDIA_DIR, exist_ok=True)
scn.render.filepath = os.path.join(MEDIA_DIR, "spirobs_curl.mp4")
try:
    scn.render.image_settings.media_type = "VIDEO"
except Exception:
    pass
scn.render.image_settings.file_format = "FFMPEG"
scn.render.ffmpeg.format = "MPEG4"
scn.render.ffmpeg.codec = "H264"
scn.render.ffmpeg.constant_rate_factor = "HIGH"
try:
    scn.eevee.taa_render_samples = 32
except Exception:
    pass

scn.frame_set(1)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(CAD_DIR, "spirobs_anim.blend"))
print("Saved baked Blender physics scene:", os.path.join(CAD_DIR, "spirobs_anim.blend"))

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if "--previews" in args:
    out_dir = os.path.join(CAD_DIR, "_previews")
    os.makedirs(out_dir, exist_ok=True)
    r = scn.render
    try:
        r.image_settings.media_type = "IMAGE"
    except Exception:
        pass
    r.image_settings.file_format = "PNG"
    r.resolution_percentage = 50
    for f in (1, 74, 118, best_res["bounce_frame"], best_res["peak_frame"], 228):
        scn.frame_set(f)
        r.filepath = os.path.join(out_dir, f"frame_{f:03d}.png")
        bpy.ops.render.render(write_still=True)
    print("Preview frames saved to", out_dir)
elif "--render" in args:
    bpy.ops.render.render(animation=True)
    print("Rendered full MP4 to", scn.render.filepath)
