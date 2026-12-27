import bpy,sys,math,random,json,shutil,re
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parent
import os
sys.path.insert(0,os.environ.get('WW1_GEM2_EXPORTER_ROOT',str(root/'exporter')))
from gem2_goh_tools.vehicle_io import export_vehicle_folder, import_vehicle_folder
bpy.ops.wm.open_mainfile(filepath=str(root/'fiat15-ambulance-source.blend'))
scene=bpy.context.scene
body=bpy.data.objects['body__body'];rootobj=bpy.data.objects['fiat15-ambulance-source']
# Decorative game art only. Historical visual references: Italian Red Cross historical ambulance article and Rovereto museum archive.
asset_id='ww1polish_fiat15_ambulance';art=root/'fiat15-ambulance-art';art.mkdir(exist_ok=True)
def mat(name,rgb,emblem=False):
 rng=random.Random(1915);size=256;pixels=[]
 for y in range(size):
  for x in range(size):
   wave=.012*math.sin(x*.45)+.010*math.sin(y*.65)+.016*math.sin(x*.12+y*.17)
   noise=(rng.random()-.5)*.045+wave
   base=rgb
   if emblem:
    # Flat painted historical visual emblem, weathered ivory rather than luminous white.
    if 20<x<236 and 20<y<236:
     base=(.73,.72,.64)
     if (100<x<156 and 50<y<206) or (50<x<206 and 100<y<156):base=(.57,.065,.055)
   pixels.extend([min(1,max(0,c+noise)) for c in base]+[1])
 im=bpy.data.images.new(name,width=size,height=size,alpha=True);im.pixels.foreach_set(pixels);im.filepath_raw=str(art/(name+'.tga'));im.file_format='TARGA';im.save()
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*rgb,1);n=m.node_tree.nodes.new('ShaderNodeTexImage');n.image=im
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Roughness'].default_value=.9;m.node_tree.links.new(n.outputs['Color'],p.inputs['Base Color'])
 m['gem2_export_mtl_name']=name+'.mtl';m['gem2_diffuse_tex']=name+'.tga';return m
canvas=mat('ww1_fiat15_canvas',(.34,.34,.25));lower=mat('ww1_fiat15_panel',(.26,.30,.24));trim=mat('ww1_fiat15_trim',(.17,.18,.13));emblem=mat('ww1_fiat15_emblem',(.34,.34,.25),True)
extras=[]
def box(name,c,size,m):
 bpy.ops.mesh.primitive_cube_add(size=1,location=c);o=bpy.context.object;o.name=name;o.dimensions=size
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m);extras.append(o);return o
def polygon(name,coords,m,uvs=None):
 me=bpy.data.meshes.new(name);me.from_pydata(coords,[],[tuple(range(len(coords)))]);me.update()
 o=bpy.data.objects.new(name,me);scene.collection.objects.link(o);o.data.materials.append(m)
 uv=me.uv_layers.new(name='UVMap')
 if uvs is None:uvs=[(0,0),(1,0),(1,1),(0,1)] if len(coords)==4 else [(i/max(1,len(coords)-1),.5) for i in range(len(coords))]
 for loop,co in zip(me.loops,uvs):uv.data[loop.index].uv=co
 extras.append(o);return o
# Dimensions are scene units inferred from the existing imported cargo-bed bounding box; no engineering parameters modified.
x0,x1=-54.65,1.0;y0,y1=-18.55,18.75;floor=20.0;panel_top=37.0;shoulder=55.5;roof=60.3;mid=(y0+y1)/2
# Solid lower panels flush with old cargo-bed wooden faces and weathered upper canvas.
for y in (y0,y1):
 box('ambulance grey green panel',((x0+x1)/2,y,(floor+panel_top)/2),(x1-x0,.54,panel_top-floor),lower)
 box('ambulance upper canvas',((x0+x1)/2,y,(panel_top+shoulder)/2),(x1-x0,.48,shoulder-panel_top),canvas)
 for x in (x0+1,x1-1,-35.3,-17.5):box('ambulance canvas tie seam',(x,y+(-.28 if y<0 else .28),(panel_top+shoulder)/2),(.42,.25,shoulder-panel_top),trim)
 box('ambulance lower rail',((x0+x1)/2,y+(-.31 if y<0 else .31),floor+1),(x1-x0,.24,.8),trim)
 box('ambulance upper rail',((x0+x1)/2,y+(-.31 if y<0 else .31),panel_top),(x1-x0,.24,.75),trim)
# Enclosed canvas front and two rear curtain panels.
box('front canvas',(x1,mid,(floor+shoulder)/2),(.55,y1-y0,shoulder-floor),canvas)
for yy in (mid-(y1-y0)/4,mid+(y1-y0)/4):
 box('rear canvas curtain',(x0,yy,(panel_top+shoulder)/2),(.56,(y1-y0)/2-.5,shoulder-panel_top),canvas)
 box('rear lower panel',(x0,yy,(floor+panel_top)/2),(.56,(y1-y0)/2-.5,panel_top-floor),lower)
box('rear centre closing seam',(x0-.35,mid,(floor+shoulder)/2),(.28,.65,shoulder-floor),trim)
# Symmetric curved canvas cap, closed ends, with subtle seams and natural draped curvature.
profile=[(y0,shoulder),(y0+2.7,shoulder+2.5),(y0+7.8,roof-.9),(mid,roof),(y1-7.8,roof-.9),(y1-2.7,shoulder+2.5),(y1,shoulder)]
for i in range(len(profile)-1):
 y,z=profile[i];yy,zz=profile[i+1]
 polygon('canvas roof',[(x0-.30,y,z),(x1+.30,y,z),(x1+.30,yy,zz),(x0-.30,yy,zz)],canvas)
for xx in (x0-.25,x1+.25):
 verts=[(xx,y,z) for y,z in profile]
 if xx>x1:verts=list(reversed(verts))
 polygon('closed canvas arched end',verts,canvas,[( (v[1]-y0)/(y1-y0),(v[2]-shoulder)/(roof-shoulder) ) for v in verts])
# Pinned recognition panels and subdued folds; all attached to the existing body for rendering.
side_min,side_max=-34,-19;z0,z1=38.5,53.5
polygon('left painted medical panel',[(side_min,y0-.34,z0),(side_max,y0-.34,z0),(side_max,y0-.34,z1),(side_min,y0-.34,z1)],emblem)
polygon('right painted medical panel',[(side_max,y1+.34,z0),(side_min,y1+.34,z0),(side_min,y1+.34,z1),(side_max,y1+.34,z1)],emblem)
polygon('rear painted medical panel',[(x0-.37,mid-8,38),(x0-.37,mid+8,38),(x0-.37,mid+8,54),(x0-.37,mid-8,54)],emblem)
# Triangulate caps consistently and attach all extra art vertices using the original body's exact art binding.
for ob in extras:
 vg=ob.vertex_groups.new(name='body');vg.add(list(range(len(ob.data.vertices))),1.0,'REPLACE')
 bpy.context.view_layer.objects.active=ob;ob.select_set(True)
 mod=ob.modifiers.new('Triangulate visual mesh','TRIANGULATE');bpy.ops.object.modifier_apply(modifier=mod.name);ob.select_set(False)
bpy.ops.object.select_all(action='DESELECT')
for ob in extras:ob.select_set(True)
body.select_set(True);bpy.context.view_layer.objects.active=body;bpy.ops.object.join()
print('FIAT15 AMBULANCE VISUAL',len(body.data.vertices),len(body.data.polygons),[m.name for m in body.data.materials]);bpy.ops.wm.save_as_mainfile(filepath=str(root/'fiat15-ambulance.blend'))
out=root/'fiat15-ambulance-export';out.mkdir(exist_ok=True)
result=export_vehicle_folder(str(out),root_obj=rootobj,target_game=None,rebuild_vehicle_def=False)
print('EXPORT_RESULT',str(result)[:1000])