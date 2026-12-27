import sys,bpy,shutil,re,json,hashlib
from mathutils import Vector
from pathlib import Path
root=Path(__file__).resolve().parent;import os
sys.path.insert(0,os.environ.get('WW1_GEM2_EXPORTER_ROOT',str(root/'exporter')))
from gem2_goh_tools.vehicle_io import import_vehicle_folder,export_vehicle_folder
source=root/'fiat15-ambulance-source';export=root/'fiat15-ambulance-export'/'fiat15';asset='ww1polish_fiat15_ambulance';final=root/'fiat15-ambulance-final'/asset
final.mkdir(parents=True,exist_ok=True)
# Preserve original non-visual rig, collisions, seats, and scripts byte-for-byte; export changes visual body only.
for p in export.rglob('*'):
 if p.is_file() and p.name!='.gem2_export_assets.json':
  rel=p.relative_to(export)
  if p.name=='fiat15.def':dst=final/(asset+'.def');dst.write_bytes(p.read_bytes().replace(b'fiat15.mdl', (asset+'.mdl').encode()))
  elif p.name=='fiat15.mdl':shutil.copy2(p,final/(asset+'.mdl'))
  else:
   dst=final/rel;dst.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(p,dst)
assert (final/(asset+'.mdl')).read_bytes()==(source/'fiat15.mdl').read_bytes()
assert (final/(asset+'.def')).read_bytes().replace((asset+'.mdl').encode(),b'fiat15.mdl')==(source/'fiat15.def').read_bytes()
for p in source.iterdir():
 if p.is_file() and p.name not in ['body.ply','fiat15.def','fiat15.mdl']:
  assert (final/p.name).read_bytes()==p.read_bytes(),p.name
# Ensure all material paths referenced in exported PLY exist; texture basenames resolve in each material folder.
refs=re.findall(rb'[A-Za-z0-9_./-]+\.mtl',(final/'body.ply').read_bytes());resolved=[]
for m in refs:
 name=m.decode();p=final/name
 if not p.exists():
  # Binary string length prefixes can appear as an ASCII digit; extract known suffix safely.
  idx=name.find('_gem2_parts/');p=final/name[idx:] if idx>=0 else p
 assert p.exists(),name
 for tex in re.findall(r'\{(?:diffuse|bump|specular)\s+"([^"\n]+)"',p.read_text(encoding='utf-8-sig')):
  assert any(q.exists() for folder in [p.parent,final] for q in [folder/tex,folder/(tex+'.dds'),folder/(tex+'.tga'),folder/(tex+'.bmp')]),(p,tex)
 resolved.append(str(p.relative_to(final)))
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
obj=import_vehicle_folder(str(final),mdl_path=str(final/(asset+'.mdl')),def_path=str(final/(asset+'.def')))
mesh=[o for o in bpy.data.objects if o.type=='MESH' and not o.name.startswith('VOL__')];body=bpy.data.objects['body__body'];assert len(mesh)==7
assert len(body.data.materials)>=5;assert len(body.data.vertices)>1702
scene=bpy.context.scene
for o in bpy.data.objects:
 if o.name.startswith('VOL__'):o.hide_render=True
scene.world.color=(.2,.2,.2);scene.render.engine='BLENDER_EEVEE';scene.render.resolution_x=900;scene.render.resolution_y=650;scene.render.resolution_percentage=100
for loc,power,size in [((60,-50,120),140000,100),((-40,60,90),90000,70),((-90,-80,70),85000,75)]:
 bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.data.energy=power;l.data.shape='DISK';l.data.size=size;l.rotation_euler=(Vector((0,0,20))-l.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add(location=(140,-150,105));cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=145;scene.camera=cam
for label,position in [('front',(140,-150,105)),('rear',(-145,-135,100)),('right',(105,150,95))]:
 cam.location=position;cam.rotation_euler=(Vector((0,0,25))-cam.location).to_track_quat('-Z','Y').to_euler();scene.render.filepath=str(root/('fiat15-ambulance-'+label+'-preview.png'));bpy.ops.render.render(write_still=True)
report={'id':asset,'native_folder':str(final),'new_visual_mesh_vertices':len(body.data.vertices),'visual_meshes':len(mesh),'material_references':resolved,'material_count':len(body.data.materials),'original_nonvisual_assets_identical':True,'def_changed_only_model_path':True,'notes':'Native reimport and presentation renders succeeded; no game engine test, no gameplay changes; original collision remains truck hull. Never publish generated local donor assets.'}
(root/'fiat15-ambulance-validation.json').write_text(json.dumps(report,indent=2),encoding='utf-8');print('FIAT15_VALIDATION',json.dumps(report))