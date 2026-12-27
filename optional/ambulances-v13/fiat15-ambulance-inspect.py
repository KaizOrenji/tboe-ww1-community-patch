import sys,bpy,json
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parent
import os
sys.path.insert(0,os.environ.get('WW1_GEM2_EXPORTER_ROOT',str(root/'exporter')))
from gem2_goh_tools.vehicle_io import import_vehicle_folder
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
src=root/'fiat15-ambulance-source'
obj=import_vehicle_folder(str(src),mdl_path=str(src/'fiat15.mdl'),def_path=str(src/'fiat15.def'))
print('ROOT',type(obj), getattr(obj,'name',None))
for o in bpy.data.objects:
 if o.type=='MESH':
  p=[o.matrix_world@Vector(v) for v in o.bound_box]
  print('OBJ',o.name, 'BOUNDS',[(round(min(v[i] for v in p),3),round(max(v[i] for v in p),3)) for i in range(3)],'parent',o.parent.name if o.parent else None,'MAT',[m.name if m else None for m in o.data.materials], 'groups',[v.name for v in o.vertex_groups])
bpy.ops.wm.save_as_mainfile(filepath=str(root/'fiat15-ambulance-source.blend'))