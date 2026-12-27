import sys,bpy,shutil,re,json,hashlib
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parent
import os
sys.path.insert(0,os.environ.get('WW1_GEM2_EXPORTER_ROOT',str(root.parent/'exporter')))
from gem2_goh_tools.vehicle_io import import_vehicle_folder
models={
 'ww1polish_fwd_type_b':('berliet','berliet','https://www.awm.gov.au/collection/C1093055'),
 'ww1polish_peerless_lorry':('berliet','berliet','https://www.awm.gov.au/collection/C296905')
}
reports=[]
for asset,(donor,mdl,url) in models.items():
 bpy.ops.wm.read_factory_settings(use_empty=True)
 source=root/'donors'/donor;export=root/'export'/asset/donor;final=root/'final'/asset
 final.mkdir(parents=True,exist_ok=True)
 # Copy native unchanged game runtime data, not duplicate original variant definitions.
 for p in source.iterdir():
  if p.is_file() and p.suffix.lower() not in ('.def','.mdl') and p.name not in ('body.ply','wheell1.ply','wheell2.ply','wheelr1.ply','wheelr2.ply') and not (asset=='ww1polish_fwd_type_b' and p.name=='engine.ply'):
   shutil.copy2(p,final/p.name)
 for p in (export/'_gem2_parts').rglob('*'):
  if p.is_file():
   dest=final/p.relative_to(export);dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(p,dest)
 shutil.copy2(export/'body.ply',final/'body.ply')
 for wheel in ('wheell1.ply','wheell2.ply','wheelr1.ply','wheelr2.ply'):
  shutil.copy2(export/wheel,final/wheel)
  assert (final/wheel).read_bytes()!=(source/wheel).read_bytes()
 if asset=='ww1polish_fwd_type_b':shutil.copy2(export/'engine.ply',final/'engine.ply')
 shutil.copy2(source/(mdl+'.mdl'),final/(asset+'.mdl'))
 srcdef=(source/(donor+'.def')).read_bytes();assert (mdl+'.mdl').encode() in srcdef
 (final/(asset+'.def')).write_bytes(srcdef.replace((mdl+'.mdl').encode(),(asset+'.mdl').encode()))
 assert (final/(asset+'.mdl')).read_bytes()==(source/(mdl+'.mdl')).read_bytes()
 assert (final/(asset+'.def')).read_bytes().replace((asset+'.mdl').encode(),(mdl+'.mdl').encode())==srcdef
 for p in source.iterdir():
  if p.is_file() and p.suffix.lower() not in ('.def','.mdl') and p.name not in ('body.ply','wheell1.ply','wheell2.ply','wheelr1.ply','wheelr2.ply') and not (asset=='ww1polish_fwd_type_b' and p.name=='engine.ply'):
   assert (final/p.name).read_bytes()==p.read_bytes(),p.name
 assert len(list(final.glob('*.def')))==1
 # Check emitted PLY material paths and referenced textures.
 mats=[]
 for m in re.findall(rb'[A-Za-z0-9_./-]+\.mtl',b''.join((final/f).read_bytes() for f in ('body.ply','wheell1.ply','wheell2.ply','wheelr1.ply','wheelr2.ply'))):
  name=m.decode();p=final/name
  if not p.exists():
   idx=name.find('_gem2_parts/');p=final/name[idx:] if idx>=0 else p
  assert p.exists(),(asset,name)
  for tex in re.findall(r'\{(?:diffuse|bump|specular)\s+"([^"\n]+)"',p.read_text(encoding='utf-8-sig')):
   assert any(q.exists() for folder in [p.parent,final] for q in [folder/tex,folder/(tex+'.dds'),folder/(tex+'.tga'),folder/(tex+'.bmp')]),(p,tex)
  mats.append(str(p.relative_to(final)))
 obj=import_vehicle_folder(str(final),mdl_path=str(final/(asset+'.mdl')),def_path=str(final/(asset+'.def')))
 mesh=[o for o in bpy.context.scene.objects if o.type=='MESH' and not o.name.startswith('VOL')]
 body=bpy.data.objects['body__body']
 assert len(mesh)==6,[(o.name) for o in mesh]
 assert len(body.data.materials)>=7
 # Distinct native visual body, not donor rename. Preserve other meshes exactly.
 assert (final/'body.ply').read_bytes()!=(source/'body.ply').read_bytes()
 for o in bpy.context.scene.objects:
  if o.name.startswith('VOL'):o.hide_render=True
 scene=bpy.context.scene
 scene.world=bpy.data.worlds.new('Studio');scene.world.color=(.3,.3,.3)
 scene.render.engine='BLENDER_EEVEE';scene.render.resolution_x=1440;scene.render.resolution_y=1080;scene.render.resolution_percentage=100
 scene.render.film_transparent=True
 for loc,power,size in [((60,-50,120),160000,100),((-40,60,90),100000,70),((-90,-80,70),95000,75)]:
  bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.data.energy=power;l.data.shape='DISK';l.data.size=size;l.rotation_euler=(Vector((0,0,20))-l.location).to_track_quat('-Z','Y').to_euler()
 bpy.ops.object.camera_add(location=(140,-150,105));cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=145;scene.camera=cam
 for label,position in [('front',(140,-150,75)),('rear',(-145,-135,90)),('right',(0,180,60))]:
  cam.location=position;cam.rotation_euler=(Vector((0,0,25))-cam.location).to_track_quat('-Z','Y').to_euler();scene.render.filepath=str(root/(asset+'-'+label+'.png'));bpy.ops.render.render(write_still=True)
 p=[body.matrix_world@Vector(v) for v in body.bound_box]
 report={'id':asset,'native_folder':str(final),'new_visual_mesh_vertices':len(body.data.vertices),'visual_meshes':len(mesh),'body_bounds':[(round(min(v[i] for v in p),2),round(max(v[i] for v in p),2)) for i in range(3)],'material_references':list(dict.fromkeys(mats)),'material_count':len(body.data.materials),'native_rig_collision_crew_animation_and_nonvisual_assets_identical':True,'visual_wheels_changed':True,'visual_engine_mesh_changed':asset=='ww1polish_fwd_type_b','def_changed_only_model_path':True,'visual_reference':url,'notes':'New decorative exterior visual art only. Native rig/behavior/collision preserved. Native reimport and presentation renders succeeded; no game engine test. Do not publish generated donor files without permission.'}
 reports.append(report);print('VALIDATION',json.dumps(report))
(root/'validation.json').write_text(json.dumps(reports,indent=2),encoding='utf-8')
