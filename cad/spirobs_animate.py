# SpiRobs 3-String Upside-Down 2D-Gantry Bounce-Into-Cup Physics Animation
# Run inside Blender:
#   blender -b --python cad/spirobs_animate.py
# Preview 6 key frames:
#   blender -b --python cad/spirobs_animate.py -- --previews
# Render full 720p MP4:
#   blender -b --python cad/spirobs_animate.py -- --render
import bpy, bmesh, os, sys, json, math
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

scn = bpy.context.scene
scn.render.fps = FPS
scn.frame_start, scn.frame_end = 1, END
if scn.rigidbody_world:
    bpy.ops.rigidbody.world_remove()

# ---------- color management (AgX cinematic tone mapping) ----------
try:
    scn.view_settings.view_transform = "AgX"
    scn.view_settings.look = "AgX - Medium High Contrast"
    scn.view_settings.exposure = -0.20
except Exception:
    pass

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

def make_optical_bench_mat():
    """Dark anodized precision optical bench surface with subtle engraved grid lines."""
    m = bpy.data.materials.new("OpticalBenchTop")
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    brick = nt.nodes.new("ShaderNodeTexBrick")
    brick.offset = 0.0
    brick.inputs["Scale"].default_value = 3.2
    brick.inputs["Mortar Size"].default_value = 0.012
    brick.inputs["Mortar Smooth"].default_value = 0.25
    brick.inputs["Brick Width"].default_value = 0.5
    brick.inputs["Row Height"].default_value = 0.5
    brick.inputs["Color1"].default_value = (0.095, 0.105, 0.125, 1.0)
    brick.inputs["Color2"].default_value = (0.100, 0.110, 0.130, 1.0)
    brick.inputs["Mortar"].default_value = (0.17, 0.19, 0.22, 1.0)
    nt.links.new(tex_coord.outputs["Object"], brick.inputs["Vector"])
    nt.links.new(brick.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = 0.35
    bsdf.inputs["Roughness"].default_value = 0.30
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.25
        bsdf.inputs["Coat Roughness"].default_value = 0.22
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

def make_box(name, size, loc, material, bevel=0.012, parent=None, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 0.0))
    o = bpy.context.object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        bv = o.modifiers.new("Bevel", "BEVEL")
        bv.width = bevel
        bv.segments = 2
        for poly in o.data.polygons:
            poly.use_smooth = True
        es = o.modifiers.new("EdgeSplit", "EDGE_SPLIT")
        es.split_angle = math.radians(38)
    o.data.materials.append(material)
    if parent:
        o.parent = parent
    o.location = loc
    o.rotation_euler = rot
    return o

def make_cyl(name, r, h, loc, rot=(0, 0, 0), material=None, segs=36, parent=None):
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

# ---------- studio materials ----------
mat_bench = make_optical_bench_mat()
mat_bench_trim = mat("BenchAluminum", (0.76, 0.78, 0.82), metal=0.88, rough=0.26)
mat_cyc = mat("StudioBackdrop", (0.045, 0.052, 0.068), metal=0.0, rough=0.78)
mat_extrusion = mat("AluminumExtrusion", (0.78, 0.80, 0.84), metal=0.88, rough=0.25)
mat_dark_metal = mat("AnodizedDark", (0.09, 0.10, 0.12), metal=0.78, rough=0.32)
mat_rail = mat("ChromeRail", (0.93, 0.94, 0.96), metal=0.98, rough=0.09)
mat_carriage = mat("CarriageCobalt", (0.09, 0.34, 0.68), metal=0.62, rough=0.24)
mat_brass = mat("MachinedBrass", (0.86, 0.66, 0.24), metal=0.90, rough=0.22)
mat_cup_out = mat("CupExterior", (0.07, 0.28, 0.38), metal=0.0, rough=0.22, coat=0.65)
mat_cup_in = mat("CupInteriorCream", (0.92, 0.89, 0.82), metal=0.0, rough=0.14, coat=0.85)
mat_ball = mat("BallCoral", (0.95, 0.18, 0.08), metal=0.0, rough=0.14, coat=0.85)
mat_ball_stripe = mat("BallIvory", (0.97, 0.95, 0.90), metal=0.0, rough=0.18, coat=0.65)
mat_housing = mat("Housing", (0.08, 0.09, 0.11), metal=0.35, rough=0.38)
mat_alu = mat("Aluminium", (0.88, 0.89, 0.92), metal=0.88, rough=0.20)
mat_cable = mat("Tendon", (0.12, 0.14, 0.18), metal=0.85, rough=0.22)

# ---------- seamless curved studio cyclorama backdrop ----------
def build_cyclorama():
    mesh = bpy.data.meshes.new("Cyclorama_Mesh")
    obj = bpy.data.objects.new("StudioCyclorama", mesh)
    scn.collection.objects.link(obj)
    bm = bmesh.new()
    # Curved profile in YZ extruded along X ∈ [-18, +18]
    pts_yz = []
    pts_yz.append((-12.0, -1.6))
    pts_yz.append((3.2, -1.6))
    # Smooth quarter-circle sweep from y=3.2, z=-1.6 up to y=7.4, z=2.6
    r = 4.2
    for i in range(1, 21):
        a = -math.pi * 0.5 + (math.pi * 0.5) * (i / 20.0)
        pts_yz.append((3.2 + r * math.cos(a), -1.6 + r + r * math.sin(a)))
    pts_yz.append((7.4, 12.0))
    left_v = [bm.verts.new((-18.0, y, z)) for y, z in pts_yz]
    right_v = [bm.verts.new((18.0, y, z)) for y, z in pts_yz]
    for i in range(len(pts_yz) - 1):
        bm.faces.new((left_v[i], right_v[i], right_v[i + 1], left_v[i + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = True
    obj.data.materials.append(mat_cyc)
    return obj

build_cyclorama()

# ---------- scene geometry constants ----------
TABLE_X = 2.95
TABLE_Y = 1.45
TABLE_THICK = 0.16
BASE_BOT_Z = rig["base_bot_z"] * S  # -0.34

# Open-front rear-portal 2D XY gantry (ZERO front beams blocking the camera!)
REAR_Y = 1.18                 # rear X-rail mounted cleanly at the back of the bench
GANTRY_Z = 2.54               # overhead X-rail height
GX_HALF = 2.65
BALL_R = 0.155
PICK_XY = Vector((-1.55, -0.32))
CUP_XY = Vector((1.58, 0.32))
CUP_H = 0.54
CUP_R_BOT_IN = 0.34
CUP_R_TOP_IN = 0.43
CUP_WALL = 0.048
CUP_FLOOR = 0.055

# ---------- precision optical lab workbench platform ----------
table = make_box("TablePlatform", (TABLE_X * 2.0, TABLE_Y * 2.0, TABLE_THICK),
                 (0.0, 0.0, -TABLE_THICK * 0.5), mat_bench, bevel=0.015)
# Brushed aluminum perimeter bezel around bench top + sturdy legs
make_box("TableBezel", (TABLE_X * 2.04, TABLE_Y * 2.04, TABLE_THICK * 0.68),
         (0.0, 0.0, -TABLE_THICK * 0.56), mat_bench_trim, bevel=0.010)
for sx in (-1, 1):
    for sy in (-1, 1):
        make_cyl(f"BenchLeg_{sx}_{sy}", 0.075, 1.45,
                 (sx * (TABLE_X - 0.28), sy * (TABLE_Y - 0.24), -TABLE_THICK - 0.725),
                 material=mat_dark_metal)

# ---------- sleek low chamfered aluminum pickup dock (height matched to arm reach below) ----------
def build_pickup_dock(xy, h):
    mesh = bpy.data.meshes.new("PickupDock_Mesh")
    obj = bpy.data.objects.new("PickupDock", mesh)
    scn.collection.objects.link(obj)
    obj.location = (xy.x, xy.y, 0.0)
    bm = bmesh.new()
    segs = 48
    profile = [
        (0.0, 0.0),
        (0.24, 0.0),
        (0.24, 0.025),
        (0.20, 0.045),
        (0.165, h - 0.03),
        (0.185, h),
        (0.145, h),
        (0.115, h - 0.045),
        (0.0, h - 0.055),
    ]
    rings = []
    for r, z in profile:
        if r < 1e-5:
            rings.append([bm.verts.new((0.0, 0.0, z))])
        else:
            rings.append([bm.verts.new((r * math.cos(2 * math.pi * s / segs),
                                        r * math.sin(2 * math.pi * s / segs), z)) for s in range(segs)])
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        if len(r0) == 1:
            for s in range(segs):
                bm.faces.new((r0[0], r1[(s + 1) % segs], r1[s]))
        elif len(r1) == 1:
            for s in range(segs):
                bm.faces.new((r0[s], r0[(s + 1) % segs], r1[0]))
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
    es.split_angle = math.radians(38)
    obj.data.materials.append(mat_extrusion)
    # Brass accent lip ring at top of dock
    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.165, minor_radius=0.016, major_segments=48, minor_segments=16,
        location=(0.0, 0.0, h)
    )
    lip = bpy.context.object
    lip.name = "DockBrassLip"
    for poly in lip.data.polygons:
        poly.use_smooth = True
    lip.data.materials.append(mat_brass)
    lip.parent = obj
    return obj

# ---------- dual-tone hollow ceramic cup (deep teal outside, warm cream glazed interior!) ----------
def build_hollow_cup(name, xy, r_bot_in, r_top_in, h, wall, floor_t):
    mesh = bpy.data.meshes.new(name + "_Mesh")
    obj = bpy.data.objects.new(name, mesh)
    scn.collection.objects.link(obj)
    obj.location = (xy.x, xy.y, 0.0)
    bm = bmesh.new()
    segs = 56
    r_bot_out = r_bot_in + wall
    r_top_out = r_top_in + wall
    # profile tuples: (r, z, is_interior)
    profile = [
        (0.0, 0.0, 0),
        (r_bot_out - 0.025, 0.0, 0),
        (r_bot_out, 0.03, 0),
        (r_top_out, h - 0.022, 0),
        (r_top_out - 0.014, h, 1),
        (r_top_in + 0.014, h, 1),
        (r_top_in, h - 0.022, 1),
        (r_bot_in, floor_t + 0.025, 1),
        (r_bot_in - 0.025, floor_t, 1),
        (0.0, floor_t, 1),
    ]
    rings = []
    for r, z, mat_idx in profile:
        if r < 1e-5:
            rings.append(([bm.verts.new((0.0, 0.0, z))], mat_idx))
        else:
            ring = [bm.verts.new((r * math.cos(2 * math.pi * s / segs),
                                  r * math.sin(2 * math.pi * s / segs), z)) for s in range(segs)]
            rings.append((ring, mat_idx))
    for idx in range(len(rings) - 1):
        r0, m0 = rings[idx]
        r1, m1 = rings[idx + 1]
        face_mat = 1 if (m0 == 1 and m1 == 1) else 0
        if len(r0) == 1:
            for s in range(segs):
                f = bm.faces.new((r0[0], r1[(s + 1) % segs], r1[s]))
                f.material_index = face_mat
        elif len(r1) == 1:
            for s in range(segs):
                f = bm.faces.new((r0[s], r0[(s + 1) % segs], r1[0]))
                f.material_index = face_mat
        else:
            for s in range(segs):
                sn = (s + 1) % segs
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.material_index = face_mat
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = True
    es = obj.modifiers.new("EdgeSplit", "EDGE_SPLIT")
    es.split_angle = math.radians(42)
    obj.data.materials.append(mat_cup_out)
    obj.data.materials.append(mat_cup_in)

    # Clean ceramic handle on +X side
    cd = bpy.data.curves.new("CupHandleCurve", "CURVE")
    cd.dimensions = "3D"
    cd.bevel_depth = 0.032
    cd.bevel_resolution = 8
    spl = cd.splines.new("BEZIER")
    h_pts = [
        (r_top_out - 0.03, 0.0, h * 0.78),
        (r_top_out + 0.19, 0.0, h * 0.72),
        (r_top_out + 0.18, 0.0, h * 0.28),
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
    ho.data.materials.append(mat_cup_out)
    ho.parent = obj
    return obj

cup = build_hollow_cup("Cup", CUP_XY, CUP_R_BOT_IN, CUP_R_TOP_IN, CUP_H, CUP_WALL, CUP_FLOOR)

# ---------- bouncy ball (glossy coral-red with crisp ivory equatorial band to reveal spin!) ----------
bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=24, radius=BALL_R,
                                     location=(PICK_XY.x, PICK_XY.y, BALL_R))
ball = bpy.context.object
ball.name = "BouncyBall"
ball.data.materials.append(mat_ball)
ball.data.materials.append(mat_ball_stripe)
for poly in ball.data.polygons:
    poly.use_smooth = True
    if abs(poly.center.z) < BALL_R * 0.19:
        poly.material_index = 1

# ---------- OPEN-FRONT 2D XY Cantilever-Portal Overhead Gantry (zero front bar blocking camera!) ----------
# 2 sturdy extruded aluminum vertical columns at rear left & right + diagonal support gussets
for sx in (-1, 1):
    make_box(f"RearCol_{sx}", (0.14, 0.16, GANTRY_Z + 0.12),
             (sx * GX_HALF, REAR_Y, (GANTRY_Z + 0.12) * 0.5), mat_extrusion, bevel=0.015)
    # Base mounting flange bolted to optical bench
    make_box(f"ColFoot_{sx}", (0.28, 0.34, 0.045),
             (sx * GX_HALF, REAR_Y - 0.04, 0.0225), mat_dark_metal, bevel=0.008)
    # Angled aluminum rear-to-front support brace at base of column
    make_box(f"ColBrace_{sx}", (0.07, 0.52, 0.08),
             (sx * GX_HALF, REAR_Y - 0.24, 0.22), mat_dark_metal, bevel=0.008, rot=(math.radians(-40), 0, 0))
    # Top corner gusset plate
    make_box(f"TopBracket_{sx}", (0.20, 0.19, 0.22),
             (sx * (GX_HALF - 0.08), REAR_Y, GANTRY_Z + 0.02), mat_dark_metal, bevel=0.010)

# Fixed horizontal X-axis gantry extrusion beam + twin polished chrome X-guide rods along rear (Y = REAR_Y)
make_box("XMainBeam", (GX_HALF * 2.0 + 0.20, 0.14, 0.16),
         (0.0, REAR_Y, GANTRY_Z + 0.06), mat_extrusion, bevel=0.014)
for dz in (-0.04, 0.06):
    make_cyl(f"XLinearRod_{dz:+.2f}", 0.024, GX_HALF * 2.0 - 0.12,
             (0.0, REAR_Y - 0.09, GANTRY_Z + dz), rot=(0.0, math.pi * 0.5, 0.0), material=mat_rail)
# NEMA-17 X-axis stepper motor & pulley mounted on right end of X-rail
make_box("XStepperMotor", (0.20, 0.18, 0.18), (GX_HALF + 0.17, REAR_Y - 0.02, GANTRY_Z + 0.06), mat_dark_metal, bevel=0.012)
make_cyl("XStepperCap", 0.065, 0.05, (GX_HALF + 0.28, REAR_Y - 0.02, GANTRY_Z + 0.06),
         rot=(0.0, math.pi * 0.5, 0.0), material=mat_brass)

# Moving X-axis Carriage + Cantilevered Y-axis Twin-Rod Arm (slides LEFT/RIGHT along X!)
Y_ARM_MIN = -0.82
Y_ARM_MAX = REAR_Y + 0.06
Y_ARM_LEN = Y_ARM_MAX - Y_ARM_MIN
Y_ARM_MID = 0.5 * (Y_ARM_MIN + Y_ARM_MAX)

x_bridge = bpy.data.objects.new("GantryXCarriage", None)
scn.collection.objects.link(x_bridge)
x_bridge.location = (0.0, 0.0, GANTRY_Z)

# Machined cobalt-blue X-saddle riding on the twin chrome X-rails
make_box("XSaddle", (0.36, 0.24, 0.22), (0.0, REAR_Y - 0.06, 0.02), mat_carriage, bevel=0.014, parent=x_bridge)
for dz in (-0.04, 0.06):
    make_cyl(f"XBearing_{dz:+.2f}", 0.042, 0.40,
             (0.0, REAR_Y - 0.09, dz), rot=(0.0, math.pi * 0.5, 0.0), material=mat_brass, parent=x_bridge)
# Cantilevered extruded aluminum Y-arm + twin polished chrome Y-rods extending forward over the bench!
make_box("YCantileverBeam", (0.13, Y_ARM_LEN, 0.09), (0.0, Y_ARM_MID, 0.065), mat_extrusion, bevel=0.012, parent=x_bridge)
for dx in (-0.088, 0.088):
    make_cyl(f"YLinearRod_{dx:+.2f}", 0.022, Y_ARM_LEN - 0.08,
             (dx, Y_ARM_MID, -0.025), rot=(math.pi * 0.5, 0.0, 0.0), material=mat_rail, parent=x_bridge)
# Front end-cap & rear Y-axis NEMA-17 stepper motor on the cantilevered Y-arm
make_box("YFrontCap", (0.24, 0.065, 0.14), (0.0, Y_ARM_MIN - 0.02, 0.02), mat_dark_metal, bevel=0.010, parent=x_bridge)
make_box("YStepperMotor", (0.16, 0.18, 0.16), (0.0, Y_ARM_MAX + 0.09, 0.04), mat_dark_metal, bevel=0.012, parent=x_bridge)
make_cyl("YStepperPulley", 0.052, 0.04, (0.0, Y_ARM_MIN - 0.06, 0.02),
         rot=(math.pi * 0.5, 0.0, 0.0), material=mat_brass, parent=x_bridge)

# Moving Y-axis Trolley Carriage (slides FORWARD/BACKWARD along Y on the cantilevered arm!)
xy_carriage = bpy.data.objects.new("GantryYTrolley", None)
scn.collection.objects.link(xy_carriage)
xy_carriage.parent = x_bridge
xy_carriage.location = (0.0, 0.0, -0.025)

make_box("YTrolleyBody", (0.34, 0.34, 0.11), (0.0, 0.0, 0.0), mat_carriage, bevel=0.014, parent=xy_carriage)
for dx in (-0.088, 0.088):
    make_cyl(f"YBearing_{dx:+.2f}", 0.038, 0.38,
             (dx, 0.0, 0.0), rot=(math.pi * 0.5, 0.0, 0.0), material=mat_brass, parent=xy_carriage)
make_cyl("SpiRobMountPlate", 0.38, 0.042, (0.0, 0.0, -0.076), material=mat_brass, parent=xy_carriage)

# Underside of SpiRobMountPlate in xy_carriage local space = -0.097 -> world Z = 2.52 - 0.025 - 0.097 = 2.398
# Flipped 180 deg around X, base_bot_z (-0.34) meets plate when robot_root local Z = -0.097 - 0.34 = -0.437!
# World pivot0 Z = 2.398 - 0.34 = 2.058!
ROBOT_LOCAL_Z = -0.097 + BASE_BOT_Z  # -0.437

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
    o.data.materials.append(mat("Link%02d" % i, (0.95, 0.44 - 0.22 * t, 0.07 + 0.24 * t), 0.0, 0.30, coat=0.25))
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

# ---------- TRUE 3D HORIZONTAL EQUATORIAL SPIRAL WRAP KINEMATICS (all 3 cables!) ----------
# Exact link lengths & outer radii from FreeCAD rig.json for mathematically flush sphere-tangent wrapping
HOLE_R_FRAC = rig.get("hole_r_frac", 0.72)
LINK_LEN = [
    ((rig["pivots"][j + 1][2] if j + 1 < N else rig["length_mm"]) - rig["pivots"][j][2]) * S
    for j in range(N)
]
LINK_R_OUT = [
    0.5 * (link_r_bot[j] + link_r_top[j]) * S / HOLE_R_FRAC
    for j in range(N)
]
J_WRAP_START = 6  # links 0..5 control reach & lift; links 6..21 wrap ~250 deg horizontally flush around ball!
WRAP_CLEARANCE = 0.005
THETA_WRAP = []
for j in range(N):
    if j < J_WRAP_START:
        THETA_WRAP.append(0.0)
    else:
        r_center = BALL_R + LINK_R_OUT[j] + WRAP_CLEARANCE
        ang = 2.0 * math.asin(min(0.99, LINK_LEN[j] / (2.0 * r_center)))
        THETA_WRAP.append(min(MAXA, ang))

print(f"Equatorial 3D wrap total angle (links {J_WRAP_START}..{N-1}): "
      f"{math.degrees(sum(THETA_WRAP[J_WRAP_START:])):.1f} deg around R={BALL_R:.3f} ball")

def set_equatorial_pose(lift_u, wrap_u, yaw_offset=0.0):
    """
    True 3-string 3D grasp pose:
      - At lift_u = 0.0 (pickup): links 0..1 hang straight down (reaching low to pickup dock!),
        links 2..5 bend 86 deg into horizontal plane right at the ball's equator.
      - At lift_u = 1.0 (lifted carry): links 0..5 all bend smoothly up to 118 deg total,
        hoisting the tightly encircled ball +0.65 units up into the air!
      - Links 6..21 curl orthogonally around local -X (HORIZONTAL equatorial spiral around the ball's waist!).
    """
    # Proximal joint angles smoothly interpolate from reach-low (lift_u=0) to hoisted-high (lift_u=1)
    # Reach-low: [0, 0, 21.5, 21.5, 21.5, 21.5] deg (sum=86 deg, hangs low!)
    # Hoisted:   [20.5, 20.5, 20.5, 20.5, 20.5, 16.0] deg (sum=118.5 deg, lifts high!)
    ang_low = [0.0, 0.0, 21.5, 21.5, 21.5, 21.5]
    ang_high = [20.5, 20.5, 20.5, 20.5, 20.5, 16.0]
    for j, o in enumerate(links):
        if j < J_WRAP_START:
            deg = ang_low[j] + (ang_high[j] - ang_low[j]) * lift_u
            rad = min(MAXA, math.radians(deg))
            if j == 0 and abs(yaw_offset) > 1e-5:
                o.rotation_quaternion = Quaternion(Vector((0.0, 0.0, 1.0)), yaw_offset) @ Quaternion(Vector((0.0, 1.0, 0.0)), rad)
            else:
                o.rotation_quaternion = Quaternion(Vector((0.0, 1.0, 0.0)), rad)
        else:
            t = (j - J_WRAP_START) / max(1.0, float(N - 1 - J_WRAP_START))
            u_j = smoothstep((wrap_u * 1.25) - 0.25 * t) if wrap_u < 0.999 else 1.0
            ang = THETA_WRAP[j] * u_j
            o.rotation_quaternion = Quaternion(Vector((-1.0, 0.0, 0.0)), ang)

def get_equatorial_ball_center():
    """Exact osculating sphere center tangent to the inner surface of wrapped links 7..20."""
    bpy.context.view_layer.update()
    centers = []
    for j in range(7, N - 1):
        mw = links[j].matrix_world
        rot3 = mw.to_3x3()
        mid = mw.translation + rot3 @ Vector((0.0, 0.0, LINK_LEN[j] * 0.5))
        n_in = (rot3 @ Vector((0.0, 1.0, 0.0))).normalized()
        centers.append(mid + n_in * (BALL_R + LINK_R_OUT[j] + WRAP_CLEARANCE))
    return sum(centers, Vector((0.0, 0.0, 0.0))) / len(centers)

def measure_wrap_gaps(ball_c):
    """Return (min_gap, max_gap, mean_gap) between link inner surfaces and ball surface for links 6..21."""
    bpy.context.view_layer.update()
    gaps = []
    for j in range(6, N):
        mw = links[j].matrix_world
        mid = mw.translation + mw.to_3x3() @ Vector((0.0, 0.0, LINK_LEN[j] * 0.5))
        gap = (mid - ball_c).length - (BALL_R + LINK_R_OUT[j])
        gaps.append(gap)
    return min(gaps), max(gaps), sum(gaps) / len(gaps)

x_bridge.location.x = 0.0
xy_carriage.location.y = 0.0
set_equatorial_pose(lift_u=0.0, wrap_u=1.0)
bpy.context.view_layer.update()
pick_ball_local = get_equatorial_ball_center()
gmin, gmax, gavg = measure_wrap_gaps(pick_ball_local)
print(f"Equatorial wrap contact check (links 6..21): min_gap={gmin:+.4f}, mean_gap={gavg:+.4f}, max_gap={gmax:+.4f}")

# Build sleek aluminum pickup dock supporting the ball cleanly from BELOW while the horizontal wrap hugs its equator!
PICK_BALL_Z = pick_ball_local.z
DOCK_H = max(0.14, PICK_BALL_Z - BALL_R * 0.88)
pickup_dock = build_pickup_dock(PICK_XY, DOCK_H)
ball.location = (PICK_XY.x, PICK_XY.y, PICK_BALL_Z)

set_equatorial_pose(lift_u=1.0, wrap_u=1.0)
bpy.context.view_layer.update()
lift_ball_local = get_equatorial_ball_center()

print(f"Studio SpiRob: pivot0 Z={links[0].matrix_world.translation.z:.3f} | "
      f"pickup ball Z={pick_ball_local.z:.3f} (dock H={DOCK_H:.3f}) | "
      f"lift/drop ball Z={lift_ball_local.z:.3f}")

GANTRY_PICK_XY = PICK_XY - Vector((pick_ball_local.x, pick_ball_local.y))
lift_pocket_local = lift_ball_local
get_pocket_center = get_equatorial_ball_center

# Timeline beats (240 frames @ 30 fps = 8.0s)
F_ARRIVE = 38
F_WRAP_START = 34
F_GRAB = 70
F_LIFT = 104
F_RELEASE = 126

# ---------- setup Blender Bullet Rigid Body World (TRUE Earth gravity for 65cm desktop SpiRob!) ----------
# 2.10 BU arm = 0.65 m real tabletop SpiRob -> 1 BU = 0.31 m -> g_earth = 9.81 / 0.31 = 31.6 BU/s^2!
scn.gravity = (0.0, 0.0, -31.6)
bpy.ops.rigidbody.world_add()
rbw = scn.rigidbody_world
rbw.substeps_per_frame = 60          # 1800 Hz physics substeps for exact substep-independent restitution!
rbw.solver_iterations = 32
rbw.use_split_impulse = True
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

# Combined table-ball restitution e_eff = 0.905 * 0.905 = 0.819 (exact ITTF ping-pong / elastomer ball on hard bench)
add_rb(table, "PASSIVE", "BOX", restitution=0.905, friction=0.22, margin=0.002)
add_rb(cup, "PASSIVE", "MESH", restitution=0.32, friction=0.60, margin=0.002, mesh_source="FINAL")
ball_rb = add_rb(ball, "ACTIVE", "SPHERE", mass=0.045, restitution=0.905, friction=0.22, margin=0.002)
ball_rb.linear_damping = 0.005
ball_rb.angular_damping = 0.04

# ---------- animate 2D XY gantry, 3-string SpiRob, coupled spools, and PURE moving-gantry drop ----------
# Zero fake downward velocity! The 2D XY gantry glides horizontally at constant speed v_xy = (vx, vy)
# while the SpiRob holds the ball at Z_rel = lift_pocket_local.z (~1.65), then opens its spiral at F_RELEASE!
def animate_all(v_xy):
    for o in [x_bridge, xy_carriage, ball] + links + spools:
        o.animation_data_clear()

    dt = 1.0 / FPS
    gantry_start = Vector((0.40, 0.55))
    # Target release gantry position: ball pocket at world XY = (-0.08, -0.04) when released
    gantry_rel_xy = Vector((-0.08 - lift_pocket_local.x, -0.04 - lift_pocket_local.y))
    # Constant-velocity cruise window: F_CRUISE .. F_RELEASE (8 frames of pure linear gantry glide at v_xy!)
    F_CRUISE = F_RELEASE - 8
    gantry_cruise_start = gantry_rel_xy - v_xy * ((F_RELEASE - F_CRUISE) * dt)
    # Smooth deceleration follow-through after release (crisp brake over 9 frames so arm stays cleanly left of bounce)
    gantry_follow = gantry_rel_xy + v_xy * (0.5 * 9 * dt)

    # 1) Keyframe 2D XY gantry + 3-string SpiRob links
    for f in range(1, END + 1):
        if f <= F_ARRIVE:
            u = smootherstep((f - 1.0) / (F_ARRIVE - 1.0))
            gxy = gantry_start.lerp(GANTRY_PICK_XY, u)
        elif f <= F_GRAB:
            gxy = GANTRY_PICK_XY.copy()
        elif f <= F_CRUISE:
            # Hermite C1 blend from rest at F_GRAB into exact velocity v_xy at F_CRUISE!
            T = (F_CRUISE - F_GRAB) * dt
            u = (f - F_GRAB) / float(F_CRUISE - F_GRAB)
            p0, p1 = GANTRY_PICK_XY, gantry_cruise_start
            m0 = Vector((0.0, 0.0))
            m1 = v_xy * T
            h00 = 2*u**3 - 3*u**2 + 1
            h10 = u**3 - 2*u**2 + u
            h01 = -2*u**3 + 3*u**2
            h11 = u**3 - u**2
            gxy = p0 * h00 + m0 * h10 + p1 * h01 + m1 * h11
        elif f <= F_RELEASE:
            # Pure constant horizontal velocity v_xy (vz = 0!)
            gxy = gantry_rel_xy + v_xy * ((f - F_RELEASE) * dt)
        elif f <= F_RELEASE + 9:
            # Smooth Hermite deceleration from v_xy to rest after opening gripper
            T = 9.0 * dt
            u = (f - F_RELEASE) / 9.0
            p0, p1 = gantry_rel_xy, gantry_follow
            m0 = v_xy * T
            m1 = Vector((0.0, 0.0))
            h00 = 2*u**3 - 3*u**2 + 1
            h10 = u**3 - 2*u**2 + u
            h01 = -2*u**3 + 3*u**2
            h11 = u**3 - u**2
            gxy = p0 * h00 + m0 * h10 + p1 * h01 + m1 * h11
        else:
            gxy = gantry_follow.copy()

        x_bridge.location.x = gxy.x
        xy_carriage.location.y = gxy.y
        x_bridge.keyframe_insert("location", index=0, frame=f)
        xy_carriage.keyframe_insert("location", index=1, frame=f)

        if f < F_WRAP_START:
            # Approach over pickup dock with distal arm open & ready to snake around the ball's equator!
            u = smootherstep((f - 1.0) / (F_WRAP_START - 1.0))
            lift_u = 0.35 * (1.0 - u)
            wrap_u = 0.08 * u
            yaw = 0.25 * (1.0 - u)
        elif f <= F_GRAB:
            # Snake the 3-string spiral ~240+ deg horizontally flush around the ball's waist!
            u = smootherstep((f - F_WRAP_START) / (F_GRAB - F_WRAP_START))
            lift_u = 0.0
            wrap_u = 0.08 + 0.92 * u
            yaw = 0.0
        elif f <= F_LIFT:
            # Lift the tightly encircled ball smoothly off the dock by curling proximal links upward!
            u = smootherstep((f - F_GRAB) / (F_LIFT - F_GRAB))
            lift_u = u
            wrap_u = 1.0
            yaw = 0.0
        elif f <= F_RELEASE:
            # Hold ball tightly gripped inside the equatorial spiral while 2D gantry cruises horizontally at v_xy!
            lift_u = 1.0
            wrap_u = 1.0
            yaw = 0.0
        elif f <= F_RELEASE + 10:
            # Rapidly uncoil the horizontal spiral radially outward so the ball drops straight down with ZERO clipping!
            u = smootherstep((f - F_RELEASE) / 10.0)
            lift_u = 1.0
            wrap_u = 1.0 - 0.92 * u
            yaw = -0.35 * u
        else:
            # Relaxed open pose overhead while watching the ball bounce cleanly into the cup
            u = (f - (F_RELEASE + 10)) / max(1.0, (END - (F_RELEASE + 10)))
            lift_u = 1.0 - 0.45 * smoothstep(u * 2.0)
            wrap_u = 0.08
            yaw = -0.35 + 0.35 * smoothstep(u * 2.0)

        set_equatorial_pose(lift_u, wrap_u, yaw_offset=yaw)
        for o in links:
            o.keyframe_insert("rotation_quaternion", frame=f)

    # 2) Keyframe ball strictly inside the real SpiRob pocket on frames 1..F_RELEASE!
    # ZERO artificial launch velocity override: ball's velocity at F_RELEASE IS the gantry's real (vx, vy, 0)!
    ball_pick_pos = Vector((PICK_XY.x, PICK_XY.y, PICK_BALL_Z))
    for f in range(1, F_RELEASE + 1):
        scn.frame_set(f)
        bpy.context.view_layer.update()
        if f <= F_GRAB:
            bpos = ball_pick_pos.copy()
        else:
            u = smoothstep((f - F_GRAB) / 12.0)
            pocket = get_pocket_center()
            bpos = ball_pick_pos.lerp(pocket, u)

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
                if kp.co.x >= F_CRUISE:
                    kp.interpolation = "LINEAR"

    # 3) Exact tendon-length coupled rotation of all 3 spools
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

# ---------- Bullet Rigid Body bake & gantry-speed calibration (pure Newtonian drop-bounce!) ----------
def bake_and_measure():
    bpy.ops.ptcache.free_bake_all()
    bpy.ops.ptcache.bake_all(bake=True)
    pts = []
    bounce_frame = None
    peak_after_bounce = 0.0
    scn.frame_set(F_RELEASE)
    bpy.context.view_layer.update()
    p_rel = ball.matrix_world.translation.copy()

    for f in range(F_RELEASE, END + 1):
        scn.frame_set(f)
        bpy.context.view_layer.update()
        p = ball.matrix_world.translation.copy()
        pts.append((f, p))

    # Detect exact first table bounce via vertical velocity sign flip (falling -> rising near table!)
    for idx in range(2, len(pts) - 1):
        f_cur, p_cur = pts[idx]
        dz_prev = p_cur.z - pts[idx - 1][1].z
        dz_next = pts[idx + 1][1].z - p_cur.z
        if dz_prev < 0.0 and dz_next > 0.0 and p_cur.z < BALL_R + 0.25:
            bounce_frame = f_cur
            break

    entry_xy = None
    entry_frame = None
    peak_frame = bounce_frame or F_RELEASE
    if bounce_frame is not None:
        best_z = -1.0
        for f, p in pts:
            if f > bounce_frame and f < bounce_frame + 22 and p.z > best_z:
                best_z = p.z
                peak_frame = f
        peak_after_bounce = best_z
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
        "p_rel": p_rel,
        "bounce_frame": bounce_frame,
        "peak_frame": peak_frame,
        "peak_z": peak_after_bounce,
        "entry_frame": entry_frame,
        "entry_xy": entry_xy,
        "final_p": final_p,
        "in_cup": in_cup,
        "pts": pts,
    }

# Analytic initial guess for horizontal gantry glide speed v_xy (vz = 0!)
v_gantry = Vector((2.60, 0.56))
best_res = None
for it in range(7):
    animate_all(v_gantry)
    res = bake_and_measure()
    best_res = res
    exy = res["entry_xy"]
    dt_fall = None if res["bounce_frame"] is None else (res["bounce_frame"] - F_RELEASE)
    h_drop = res["p_rel"].z - BALL_R
    h_rebound = res["peak_z"] - BALL_R
    ratio = h_rebound / max(1e-6, h_drop)
    print(f"[Calib {it}] v_xy=({v_gantry.x:.3f},{v_gantry.y:.3f}) | Z_rel={res['p_rel'].z:.3f} -> "
          f"fall={dt_fall}f, bounce_f={res['bounce_frame']}, peak_z={res['peak_z']:.3f} (e^2={ratio:.3f}), "
          f"entry={None if exy is None else (round(exy.x,3), round(exy.y,3))}, "
          f"final=({res['final_p'].x:.3f},{res['final_p'].y:.3f},{res['final_p'].z:.3f}), in_cup={res['in_cup']}")
    if res["in_cup"] and exy is not None and (exy - CUP_XY).length < 0.05:
        print("CALIBRATED: pure Newtonian moving-gantry drop-bounce dead-center into cup!")
        break
    if exy is not None:
        err = CUP_XY - exy
        t_flight = max(0.50, (res["entry_frame"] - F_RELEASE) / FPS)
        v_gantry.x += 0.90 * err.x / t_flight
        v_gantry.y += 0.90 * err.y / t_flight
    else:
        err = CUP_XY - Vector((res["final_p"].x, res["final_p"].y))
        v_gantry.x += 0.5 * err.x
        v_gantry.y += 0.5 * err.y

# Strict Newtonian physics sanity assertions!
z_rel = best_res["p_rel"].z
z_peak = best_res["peak_z"]
e2_measured = (z_peak - BALL_R) / max(1e-6, z_rel - BALL_R)
assert best_res["bounce_frame"] is not None, "Ball did not bounce on table!"
assert z_peak < z_rel - 0.30, f"Energy violation! peak_z={z_peak:.3f} must be strictly below release Z={z_rel:.3f}!"
assert 0.55 <= e2_measured <= 0.78, f"Unrealistic rebound ratio e^2={e2_measured:.3f}!"
assert z_peak > CUP_H + BALL_R + 0.15, f"peak_z={z_peak:.3f} did not cleanly clear cup rim!"
assert best_res["in_cup"], f"Ball ended at {best_res['final_p']}, not inside cup at {CUP_XY}!"

# Print frame-by-frame trajectory from release through cup settle to verify smoothness
print("--- Bullet trajectory (F_RELEASE .. entry+18) ---")
for f, p in best_res["pts"][:42]:
    tag = ""
    if f == F_RELEASE: tag = " <-- RELEASE (vz=0)"
    elif f == best_res["bounce_frame"]: tag = " <-- TABLE BOUNCE"
    elif f == best_res["peak_frame"]: tag = " <-- BOUNCE PEAK"
    elif f == best_res["entry_frame"]: tag = " <-- CUP ENTRY"
    print(f"  f={f:3d}: x={p.x:+.3f}, y={p.y:+.3f}, z={p.z:.3f}{tag}")

min_link_z = 999.0
for f in range(1, END + 1, 4):
    scn.frame_set(f)
    bpy.context.view_layer.update()
    for l in links:
        min_link_z = min(min_link_z, l.matrix_world.translation.z)
print(f"Min SpiRob link pivot Z: {min_link_z:.3f} | e^2={e2_measured:.3f} (theoretical 0.819^2=0.671)")

anchor_coll.hide_viewport = True
anchor_coll.hide_render = True

# ---------- cinematic camera & 3-point studio lighting ----------
target = bpy.data.objects.new("CamTarget", None)
scn.collection.objects.link(target)
cam_d = bpy.data.cameras.new("Cam")
cam_d.lens = 38
cam_d.dof.use_dof = True
cam_d.dof.focus_object = target
cam_d.dof.aperture_fstop = 7.1
cam = bpy.data.objects.new("Camera", cam_d)
scn.collection.objects.link(cam)
tc = cam.constraints.new("TRACK_TO")
tc.target = target
tc.track_axis = "TRACK_NEGATIVE_Z"
tc.up_axis = "UP_Y"
scn.camera = cam

# Clean unobstructed 3/4 view with generous headroom showing the full 2D XY gantry + cantilevered Y-arm -> hero finale into cup!
cam_keys = [
    (1,   (-0.05, 0.10, 1.32), (0.55, -7.15, 3.15)),
    (70,  (-0.35, 0.05, 1.24), (-0.15, -6.85, 2.95)),
    (128, (0.05,  0.05, 1.24), (0.35, -6.95, 2.95)),
    (175, (0.68,  0.15, 0.96), (0.95, -5.85, 2.85)),
    (END, (1.22,  0.26, 0.50), (1.58, -3.45, 2.95)),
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

# Balanced studio key + cool fill + crisp rim (no highlight clipping on cream cup interior!)
add_light("StudioKey", (4.2, -4.8, 5.8), 1850, 3.8, (1.0, 0.95, 0.88))
add_light("StudioFill", (-5.2, -3.6, 3.6), 720, 4.8, (0.78, 0.88, 1.0))
add_light("StudioRim", (-1.0, 4.8, 5.4), 1450, 3.2, (0.94, 0.97, 1.0))
add_light("TopSoftbox", (0.2, -0.4, 5.6), 420, 4.2, (0.98, 0.98, 1.0))

world = scn.world or bpy.data.worlds.new("World")
scn.world = world
world.node_tree.nodes["Background"].inputs[0].default_value = (0.04, 0.046, 0.06, 1.0)
world.node_tree.nodes["Background"].inputs[1].default_value = 0.65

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
    scn.eevee.taa_render_samples = 24
    scn.eevee.use_raytracing = True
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
    for f in (F_GRAB, F_LIFT, F_RELEASE, F_RELEASE + 4, best_res["bounce_frame"], best_res["peak_frame"]):
        scn.frame_set(f)
        r.filepath = os.path.join(out_dir, f"frame_{f:03d}.png")
        bpy.ops.render.render(write_still=True)
    print("Preview frames saved to", out_dir)
elif "--render" in args:
    bpy.ops.render.render(animation=True)
    print("Rendered full MP4 to", scn.render.filepath)
