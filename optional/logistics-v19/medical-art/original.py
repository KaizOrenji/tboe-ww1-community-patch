import bpy,sys
from pathlib import Path
from mathutils import Vector
import os
p=Path(__file__).resolve().parent
r=Path(os.environ['WW1_V18_ART_ROOT'])
bpy.ops.wm.open_mainfile(filepath=str(r/'berliet.blend'))
o=bpy.data.objects['body__body']
print('MATERIALS',[(i,m.name) for i,m in enumerate(o.data.materials)])
for idx,m in enumerate(o.data.materials):
 pts=[o.matrix_world@o.data.vertices[v].co for f in o.data.polygons if f.material_index==idx for v in f.vertices]
 if pts:print('MAT BOUNDS',idx,m.name,[(round(min(v[i] for v in pts),2),round(max(v[i] for v in pts),2)) for i in range(3)])
s=bpy.context.scene
for ob in s.objects:
 if ob.name.startswith('VOL'):ob.hide_render=True
bpy.ops.object.camera_add(location=(140,-150,105));cam=bpy.context.object;cam.rotation_euler=(Vector((0,0,20))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=145;s.camera=cam
s.render.engine='BLENDER_EEVEE';s.render.resolution_x=850;s.render.resolution_y=600;s.render.resolution_percentage=100;s.render.film_transparent=True
for loc,pw,sz in [((60,-50,120),160000,100),((-40,60,90),100000,70),((-90,-80,70),95000,75)]:
 bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.data.energy=pw;l.data.shape='DISK';l.data.size=sz;l.rotation_euler=(Vector((0,0,20))-l.location).to_track_quat('-Z','Y').to_euler()
s.render.filepath=str(p/'berliet-original.png');bpy.ops.render.render(write_still=True)
