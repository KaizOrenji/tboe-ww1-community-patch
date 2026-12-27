import bpy,sys
from mathutils import Vector
from pathlib import Path
root=Path(__file__).resolve().parent
import os
sys.path.insert(0,os.environ.get('WW1_GEM2_EXPORTER_ROOT',str(root/'exporter')))
from gem2_goh_tools.vehicle_io import import_vehicle_folder
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
src=root/'fiat15-ambulance-final'/'ww1polish_fiat15_ambulance'
obj=import_vehicle_folder(str(src),mdl_path=str(src/'ww1polish_fiat15_ambulance.mdl'),def_path=str(src/'ww1polish_fiat15_ambulance.def'))
coords=[]
for o in bpy.data.objects:
    if o.type=='MESH':
      if o.name.startswith('VOL__'):o.hide_render=True
      else:coords.extend([o.matrix_world@Vector(v) for v in o.bound_box])
low=Vector(tuple(min(v[i] for v in coords) for i in range(3)));high=Vector(tuple(max(v[i] for v in coords) for i in range(3)));center=(low+high)/2;largest=max(high-low)
print('Visible mesh bounds',tuple(low),tuple(high))
# Artistic preview; no physical simulation or testing beyond native visual import.
bpy.ops.object.camera_add(location=center+Vector((1.1,-1.2,.72))*largest)
cam=bpy.context.object;cam.rotation_euler=(center-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=largest*1.35;bpy.context.scene.camera=cam
for v,power in [(Vector((.4,-.7,1.1)),16),(Vector((-.5,.8,.8)),8)]:
 bpy.ops.object.light_add(type='AREA',location=center+v*largest);l=bpy.context.object;l.data.energy=largest*largest*power;l.data.shape='DISK';l.data.size=largest*.7;l.rotation_euler=(center-l.location).to_track_quat('-Z','Y').to_euler()
scene=bpy.context.scene;scene.world.color=(.2,.2,.2);scene.render.engine='BLENDER_EEVEE';scene.render.resolution_x=900;scene.render.resolution_y=650;scene.render.resolution_percentage=100;scene.render.film_transparent=True;scene.render.image_settings.color_mode='RGBA';scene.render.filepath=str(root/'fiat15-ambulance-transparent.png')
bpy.ops.render.render(write_still=True)
