import sys, os, bpy, json
from pathlib import Path
root=Path(__file__).resolve().parent
import os
sys.path.insert(0,os.environ.get('WW1_GEM2_EXPORTER_ROOT',str(root/'exporter')))
import gem2_goh_tools
from gem2_goh_tools.vehicle_io import import_vehicle_folder, export_vehicle_folder
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
src=root/'fordt-source'
obj=import_vehicle_folder(str(src),mdl_path=str(src/'fordt-truck.mdl'),def_path=str(src/'fordt-truck.def'))
print('ROOT',type(obj), getattr(obj,'name',None))
for o in bpy.data.objects:
    if o.type=='MESH':
      print('OBJ',o.name,tuple(round(x,3) for x in o.location),tuple(round(x,3) for x in o.dimensions),len(o.data.vertices), len(o.data.polygons),[m.name for m in o.data.materials if m], 'parent',o.parent.name if o.parent else None, 'hasRig',[(mod.type,mod.name) for mod in o.modifiers])
bpy.ops.wm.save_as_mainfile(filepath=str(root/'fordt-source.blend'))
