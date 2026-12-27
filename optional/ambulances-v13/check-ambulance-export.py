import bpy,sys
from mathutils import Vector
from pathlib import Path
root=Path(__file__).resolve().parent
import os
sys.path.insert(0,os.environ.get('WW1_GEM2_EXPORTER_ROOT',str(root/'exporter')))
from gem2_goh_tools.vehicle_io import import_vehicle_folder
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
src=root/'fordt-ambulance-export'/'fordt-truck'
obj=import_vehicle_folder(str(src),mdl_path=str(src/'fordt-truck.mdl'),def_path=str(src/'fordt-truck.def'))
bpy.context.scene.world.color=(.2,.2,.2)
for o in bpy.data.objects:
    if o.name.startswith('VOL__'):o.hide_render=True
bpy.ops.object.camera_add(location=(140,-150,105))
cam=bpy.context.object;cam.rotation_euler=(Vector((-3,0,28))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=144;bpy.context.scene.camera=cam
for loc,power,size in [((60,-50,120),260000,100),((-40,60,90),150000,70)]:
    bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.data.energy=power;l.data.shape='DISK';l.data.size=size;l.rotation_euler=(Vector((0,0,20))-l.location).to_track_quat('-Z','Y').to_euler()
scene=bpy.context.scene;scene.render.engine='BLENDER_EEVEE';scene.render.resolution_x=900;scene.render.resolution_y=650;scene.render.resolution_percentage=100
scene.render.film_transparent=True
scene.render.image_settings.color_mode='RGBA'
scene.render.filepath=str(root/'fordt-ambulance-preview.png')
print('EXPORT_REIMPORT',[(o.name,len(o.data.vertices),len(o.data.materials)) for o in bpy.data.objects if o.type=='MESH' and not o.name.startswith('VOL__')])
bpy.ops.render.render(write_still=True)
