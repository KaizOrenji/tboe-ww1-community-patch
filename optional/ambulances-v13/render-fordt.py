import bpy, math, sys
from mathutils import Vector
from pathlib import Path
root=Path(__file__).resolve().parent
bpy.ops.wm.open_mainfile(filepath=str(root/'fordt-source.blend'))
scene=bpy.context.scene
for o in bpy.data.objects:
    if o.name.startswith('VOL__'): o.hide_render=True
bpy.ops.object.camera_add(location=(140,-150,105))
cam=bpy.context.object;cam.rotation_euler=(Vector((0,0,20))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=130;scene.camera=cam
scene.render.engine='BLENDER_EEVEE';scene.render.resolution_x=900;scene.render.resolution_y=650;scene.render.resolution_percentage=100
scene.world.color=(0.2,0.2,0.2)
for loc,power,size in [((60,-50,120),140000,100),((-40,60,90),90000,70)]:
    bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.data.energy=power;l.data.shape='DISK';l.data.size=size;l.rotation_euler=(Vector((0,0,20))-l.location).to_track_quat('-Z','Y').to_euler()
scene.render.filepath=str(root/'fordt-preview.png');bpy.ops.render.render(write_still=True)
