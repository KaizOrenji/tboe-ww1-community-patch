import sys,bpy,os
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parent
sys.path.insert(0,os.environ.get('WW1_GEM2_EXPORTER_ROOT',str(root.parent/'exporter')))
from gem2_goh_tools.vehicle_io import import_vehicle_folder
bpy.ops.wm.read_factory_settings(use_empty=True)
src=root/'donors'/'opel1912'
import_vehicle_folder(str(src),mdl_path=str(src/'opel1912.mdl'),def_path=str(src/'opel1912.def'))
meshes=[o for o in bpy.context.scene.objects if o.type=='MESH' and not o.name.startswith('VOL')]
assert len(meshes)>=5
for o in bpy.context.scene.objects:
 if o.name.startswith('VOL'):o.hide_render=True
scene=bpy.context.scene
scene.world=bpy.data.worlds.new('Studio');scene.world.color=(.3,.3,.3)
scene.render.engine='BLENDER_EEVEE';scene.render.resolution_x=960;scene.render.resolution_y=720;scene.render.resolution_percentage=100
scene.render.film_transparent=True
for loc,power,size in [((60,-50,120),160000,100),((-40,60,90),100000,70),((-90,-80,70),95000,75)]:
 bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.data.energy=power;l.data.shape='DISK';l.data.size=size;l.rotation_euler=(Vector((0,0,20))-l.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add(location=(140,-150,105));cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=145;scene.camera=cam
cam.rotation_euler=(Vector((0,0,25))-cam.location).to_track_quat('-Z','Y').to_euler()
scene.render.filepath=str(root/'opel1912-front.png')
bpy.ops.render.render(write_still=True)
print('Verified original Opel display model, rendered exact local game asset; no model editing.')
