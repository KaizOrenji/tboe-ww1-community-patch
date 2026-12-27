import bpy, sys, random, math
from mathutils import Vector
from pathlib import Path
root=Path(__file__).resolve().parent
import os
sys.path.insert(0,os.environ.get('WW1_GEM2_EXPORTER_ROOT',str(root/'exporter')))
from gem2_goh_tools.vehicle_io import export_vehicle_folder
bpy.ops.wm.open_mainfile(filepath=str(root/'fordt-source.blend'))
scene=bpy.context.scene
body=bpy.data.objects['body__body']
rootobj=bpy.data.objects['fordt-source']
# Original artistic canvas + dark trim textures, generated locally. No donor assets other than installed original Ford model.
def mat(name, rgb, emblem=False):
    rng=random.Random(1918);size=128
    pixels=[]
    for y in range(size):
      for x in range(size):
        wave=0.024*math.sin(x*.45)+0.017*math.sin(y*.65)
        noise=(rng.random()-.5)*.045+wave
        base=rgb
        if emblem and 27<x<101 and 27<y<101:
          base=(.73,.72,.64)
          if (53<x<75 and 35<y<93) or (35<x<93 and 53<y<75):base=(.57,.065,.055)
        pixels.extend([min(1,max(0,c+noise)) for c in base]+[1])
    im=bpy.data.images.new(name,width=size,height=size,alpha=True)
    im.pixels.foreach_set(pixels);im.filepath_raw=str(root/(name+'.tga'));im.file_format='TARGA';im.save()
    m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*rgb,1);n=m.node_tree.nodes.new('ShaderNodeTexImage');n.image=im
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Roughness'].default_value=.9
    m.node_tree.links.new(n.outputs['Color'],p.inputs['Base Color'])
    m['gem2_export_mtl_name']=name+'.mtl';m['gem2_diffuse_tex']=name+'.tga';return m
canvas=mat('ww1_ambulance_canvas',(.29,.30,.21))
panel=mat('ww1_ambulance_cross',(.29,.30,.21),True)
trim=mat('ww1_ambulance_trim',(.17,.18,.12))
extras=[]
def box(name,c,size,m):
    bpy.ops.mesh.primitive_cube_add(size=1,location=c);o=bpy.context.object;o.name=name;o.dimensions=size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.data.materials.append(m);extras.append(o);return o
def quad(name, coords, m):
    me=bpy.data.meshes.new(name);me.from_pydata(coords,[],[(0,1,2,3)]);me.update()
    o=bpy.data.objects.new(name,me);scene.collection.objects.link(o);o.data.materials.append(m)
    uv=me.uv_layers.new(name='UVMap')
    for loop,co in zip(me.loops,[(0,0),(1,0),(1,1),(0,1)]):uv.data[loop.index].uv=co
    extras.append(o);return o
# Rear canvas compartment, covering the open cargo bed with a slightly arched cap.
x0,x1=-53,-9;y0,y1=-19.8,17.7;bottom,shoulder,roof=18,50,54
for y in (y0,y1): box('canvas side',((x0+x1)/2,y,(bottom+shoulder)/2),(x1-x0,.55,shoulder-bottom),canvas)
box('front panel',(x1,(y0+y1)/2,(bottom+shoulder)/2),(.55,y1-y0,shoulder-bottom),canvas)
for y in ((y0+y1)/2-8.8,(y0+y1)/2+8.8):box('rear canvas door',(x0,y,(bottom+shoulder)/2),(.6,17.5,shoulder-bottom),canvas)
# Continuous arched canvas cap; no detached surfaces.
profile=[(y0,shoulder),(y0+3,shoulder+2.4),(y0+8,roof-0.8),((y0+y1)/2,roof),(y1-8,roof-0.8),(y1-3,shoulder+2.4),(y1,shoulder)]
for i in range(len(profile)-1):
 a,za=profile[i];b,zb=profile[i+1]
 quad('roof panel',[(x0-.4,a,za),(x1+.4,a,za),(x1+.4,b,zb),(x0-.4,b,zb)],canvas)
# Close the two curved end caps using continuous triangular canvas pieces.
for xx in (x0-.35,x1+.35):
 verts=[(xx,y0,shoulder)]+[(xx,y,z) for y,z in profile[1:]]
 me=bpy.data.meshes.new('canvas roof cap')
 me.from_pydata(verts,[],[(0,j,j+1) for j in range(1,len(verts)-1)])
 me.update();ob=bpy.data.objects.new('canvas roof cap',me);scene.collection.objects.link(ob);ob.data.materials.append(canvas);extras.append(ob)
# canvas seams, frame edge and rear doors
for y in [y0-.32,y1+.32]:
 for x in [x0+1,x1-1,-31.5]:box('canvas seam',(x,y,(bottom+shoulder)/2),(.4,.22,shoulder-bottom),trim)
 box('lower seam',((x0+x1)/2,y,bottom+1),(x1-x0,.3,.5),trim)
box('rear middle seam',(x0-.4,(y0+y1)/2,(bottom+shoulder)/2),(.22,.6,shoulder-bottom),trim)
# Flush painted recognition panel on each side and rear in historical game art.
quad('left emblem',[(-43,y0-.35,27),(-23,y0-.35,27),(-23,y0-.35,47),(-43,y0-.35,47)],panel)
quad('right emblem',[(-23,y1+.35,27),(-43,y1+.35,27),(-43,y1+.35,47),(-23,y1+.35,47)],panel)
quad('rear emblem',[(x0-.36,-10,27),(x0-.36,10,27),(x0-.36,10,47),(x0-.36,-10,47)],panel)
# Give newly added geometry the existing rigid art attachment. Joining retains the original mesh and original vertex group.
for o in extras:
  vg=o.vertex_groups.new(name='body');vg.add(list(range(len(o.data.vertices))),1.0,'REPLACE')
bpy.ops.object.select_all(action='DESELECT')
for o in extras:o.select_set(True)
body.select_set(True);bpy.context.view_layer.objects.active=body;bpy.ops.object.join()
print('AMBULANCE visual mesh',len(body.data.vertices),len(body.data.polygons),[m.name for m in body.data.materials])
bpy.ops.wm.save_as_mainfile(filepath=str(root/'fordt-ambulance.blend'))
# Export a separate game asset from the existing non-combat truck rig; don't alter the original.
out=root/'fordt-ambulance-export';out.mkdir(exist_ok=True)
result=export_vehicle_folder(str(out),root_obj=rootobj,target_game=None,rebuild_vehicle_def=False)
print('EXPORT_RESULT',str(result)[:1000])
