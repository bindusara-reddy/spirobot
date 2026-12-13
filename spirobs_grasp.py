# SpiRobs grab: wrap a ball (contact-limited, from grasp_sim.py), lift it, set it down, let go.
# Run in Blender: exec(open(os.path.expanduser('~/skunkworks/spirobot/spirobs_grasp.py')).read())
import bpy, os, json, math
DIR = os.path.expanduser("~/skunkworks/spirobot")
exec(open(os.path.join(DIR, "spirobs_animate.py")).read())     # builds robot, stage, render settings
from mathutils import Vector

g = json.load(open(os.path.join(DIR, "grasp.json")))
F, R = g["frames"], g["ball_r_mm"] * S
scn.frame_end = F

# spools ride on the base when it lifts
for sp in spools:
    bpy.context.view_layer.update()
    sp.parent = base
    sp.matrix_parent_inverse = base.matrix_world.inverted()

for o in links + spools:
    o.animation_data_clear()

# ball and pedestal
cx, cz = g["ball_rest_mm"]
bpy.ops.mesh.primitive_uv_sphere_add(radius=R, segments=48, ring_count=24, location=(cx * S, 0, cz * S))
ball = bpy.context.object; ball.name = "Ball"
bpy.ops.object.shade_smooth()
ball.data.materials.append(mat("Rubber", (0.05, 0.55, 0.6), 0.0, 0.55))
post_top = (cz - g["ball_r_mm"]) * S
bpy.ops.mesh.primitive_cylinder_add(radius=0.07, depth=post_top + 0.34, location=(cx * S, 0, (post_top - 0.34) / 2))
post = bpy.context.object; post.name = "Pedestal"
post.data.materials.append(alu)
bpy.ops.mesh.primitive_cylinder_add(radius=0.12, depth=0.03, location=(cx * S, 0, -0.325))
foot = bpy.context.object; foot.name = "PedestalFoot"; foot.data.materials.append(alu)

# per-frame keys from the contact simulation
for f in range(1, F + 1):
    a = g["angles"][f - 1]
    for j, o in enumerate(links):
        o.rotation_euler = (0, a[j], 0)
        o.keyframe_insert("rotation_euler", index=1, frame=f)
    base.location = (0, 0, g["base_z_mm"][f - 1] * S)
    base.keyframe_insert("location", index=2, frame=f)
    bx, bz = g["ball_xz_mm"][f - 1]
    ball.location = (bx * S, 0, bz * S)
    ball.keyframe_insert("location", frame=f)
    wind = sum(a) * 0.35
    for k, sp in enumerate(spools):
        sp.rotation_euler = (0, wind if k == 0 else -wind, 0)
        sp.keyframe_insert("rotation_euler", index=1, frame=f)

target.location = (0.35, 0, 0.8)
scn.render.filepath = os.path.join(DIR, "spirobs_grab_")
scn.frame_set(1)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(DIR, "spirobs_grab.blend"))
print("SpiRobs grab ready:", F, "frames")
