"""Run in Blender with the animated scene open. Export CAD and planar poses."""
import bpy, json, shutil, math
from pathlib import Path
from mathutils import Vector

root = Path(__file__).resolve().parent
dest = root / 'reach'
rig = json.loads((root / 'rig.json').read_text())
objects = {f'Link{i:02}': p for i,p in enumerate(rig['pivots'])}
objects.update({f'Spool{i}': p for i,p in enumerate(rig['spool_centers'])})
for name in [*objects, 'Base']:
    shutil.copy(root / (name+'.obj'), dest / 'parts')
scene = bpy.context.scene
frames = []
for frame in range(15,121):
    scene.frame_set(frame)
    pose = {}
    for name,pivot in objects.items():
        m = scene.objects[name].matrix_world
        axis = m.to_3x3() @ Vector((0,0,1))
        angle = math.atan2(axis.x,axis.z)
        pos = m.translation * 100
        if name.startswith('Spool'):
            pos = Vector(pivot)
        pose[name] = [round(v,6) for v in (pos.x,pos.z,angle)]
    frames.append(pose)
data = dict(pivots=objects, frames=frames, length=rig['length_mm'])
(dest/'motion.json').write_text(json.dumps(data))
