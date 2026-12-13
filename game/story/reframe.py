"""Blender post-process for spirobs_grab.blend. Keep the full assembly in view."""
import bpy
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view

s = bpy.context.scene
camera = s.camera
target = bpy.data.objects['CamTarget']
target.animation_data_clear()
camera.animation_data_clear()
camera.data.lens=43
for f, height, distance in [(1,.91,6.5),(56,.91,6.5),(124,.64,5.25),(166,.81,5.6),(203,.81,5.6),(231,.64,5.25),(275,.91,6.5),(300,.91,6.5)]:
    target.location = (.355,0,height)
    camera.location = (1.0,-distance,height+.64)
    for o in [target,camera]:
        o.keyframe_insert('location',frame=f)
parts = [o for o in s.objects if o.type=='MESH' and o.name.startswith(('Base','Ball','Link','Spool','Pedestal'))]
assert len(parts)>=26
for attempt in range(8):
    margin = 1
    for frame in range(1,301):
        s.frame_set(frame)
        for o in parts:
            for corner in o.bound_box:
                p = world_to_camera_view(s,camera,o.matrix_world @ Vector(corner))
                margin = min(margin,p.x,p.y,1-p.x,1-p.y)
    print('Framing margin:', margin, 'lens:', camera.data.lens,flush=True)
    if margin > .045:
        break
    camera.data.lens *= .92
assert margin>.045
s.eevee.taa_render_samples=16
s.frame_set(1)
