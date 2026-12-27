import bpy,sys,math,random,json,shutil,re,hashlib
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parent
import os
sys.path.insert(0,os.environ.get('WW1_GEM2_EXPORTER_ROOT',str(root.parent/'exporter')))
from gem2_goh_tools.vehicle_io import export_vehicle_folder,import_vehicle_folder
# Every custom dimension below is a fictional game scene coordinate derived from imported display bounding boxes, not engineering geometry.
def make_material(name,rgb,kind):
 rng=random.Random(name);size=128;pix=[]
 for y in range(size):
  for x in range(size):
   wave=(.016*math.sin(x*.31)*math.sin(y*.19))+(rng.random()-.5)*.045
   if kind=='wood': wave+=.02*math.sin(y*0.68)+.016*math.sin(y*0.17+x*.018)
   if kind=='canvas': wave+=.016*math.sin(x*1.6)+.012*math.sin(y*1.8)
   pix.extend([max(0,min(1,c+wave)) for c in rgb]+[1])
 im=bpy.data.images.new(name,width=size,height=size,alpha=True);im.pixels.foreach_set(pix)
 im.filepath_raw=str(art/(name+'.tga'));im.file_format='TARGA';im.save()
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*rgb,1);n=m.node_tree.nodes.new('ShaderNodeTexImage');n.image=im
 bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Roughness'].default_value=.82;m.node_tree.links.new(n.outputs['Color'],bs.inputs['Base Color'])
 m['gem2_export_mtl_name']=name+'.mtl';m['gem2_diffuse_tex']=name+'.tga';return m
def apply_mat(o,name,m):
 o.name=name;o.data.materials.append(m);extras.append(o);return o
def cube(name,center,size,m,bev=0):
 bpy.ops.mesh.primitive_cube_add(size=1,location=center);o=bpy.context.object;o.dimensions=size
 bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
 if bev:
  mod=o.modifiers.new('Exterior edge rounding','BEVEL');mod.width=bev;mod.segments=1
  bpy.ops.object.modifier_apply(modifier=mod.name)
 return apply_mat(o,name,m)
def poly(name,coords,faces,m):
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(coords,[],faces);mesh.update()
 o=bpy.data.objects.new(name,mesh);bpy.context.scene.collection.objects.link(o)
 uv=mesh.uv_layers.new(name='UVMap')
 for p in mesh.polygons:
  # Select planar projection from face normal to keep grain plausible.
  axis=max(range(3),key=lambda d:abs(p.normal[d]));idx=[i for i in range(3) if i!=axis]
  vals=[mesh.vertices[mesh.loops[l].vertex_index].co for l in p.loop_indices]
  for l,v in zip(p.loop_indices,vals):uv.data[l].uv=(v[idx[0]]*.065,v[idx[1]]*.065)
 return apply_mat(o,name,m)
def rod(name,p1,p2,r,m,n=6):
 a,b=Vector(p1),Vector(p2);d=b-a
 bpy.ops.mesh.primitive_cylinder_add(vertices=n,radius=r,depth=d.length,location=(a+b)/2)
 o=bpy.context.object;o.rotation_euler=d.to_track_quat('Z','Y').to_euler()
 bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
 return apply_mat(o,name,m)
def ring(name,center,rad,axis,m,tube=.28,n=18):
 pts=[]
 for i in range(n):
  a=i*math.tau/n
  pts.append((center[0]+rad*math.cos(a),center[1]+rad*math.sin(a),center[2]) if axis=='Z' else (center[0],center[1]+rad*math.sin(a),center[2]+rad*math.cos(a)))
 for a,b in zip(pts,pts[1:]+pts[:1]):rod(name,a,b,tube,m,5)
def surface_x(name,xs,profiles,m,closed=True):
 # Each profile is a (y,z) silhouette cross-section, joined across display length.
 coords=[(x,y,z) for x,pr in zip(xs,profiles) for y,z in pr];n=len(profiles[0]);faces=[]
 for j in range(len(xs)-1):
  for i in range(n-1):faces.append((j*n+i,j*n+i+1,(j+1)*n+i+1,(j+1)*n+i))
  if closed:faces.append((j*n+n-1,j*n,(j+1)*n,(j+1)*n+n-1))
 if closed:
  faces+=[tuple(reversed(range(n))),tuple(range((len(xs)-1)*n,len(xs)*n))]
 return poly(name,coords,faces,m)
def curved_roof(name,x0,x1,y0,y1,z,arch,m):
 mid=(y0+y1)/2;profile=[(y0,z),(y0+2.5,z+arch*.55),(y0+6,z+arch*.91),(mid,z+arch),(y1-6,z+arch*.91),(y1-2.5,z+arch*.55),(y1,z)]
 return surface_x(name,[x0,x1],[profile,profile],m,False)
def arch_profile(y0,y1,z,arch):
 mid=(y0+y1)/2;return [(y0,z),(y0+2.5,z+arch*.55),(y0+6,z+arch*.91),(mid,z+arch),(y1-6,z+arch*.91),(y1-2.5,z+arch*.55),(y1,z)]
def arch_bars(x,y0,y1,z,arch,r,m):
 pts=[(x,y,h) for y,h in arch_profile(y0,y1,z,arch)]
 for a,b in zip(pts,pts[1:]):rod('Curved canopy strips',a,b,r,m,6)
def fender(name,x,y,z,rad,width,m):
 coords=[];n=16
 for j in range(n+1):
  a=math.radians(18+144*j/n);xx=x+rad*math.cos(a);zz=z+rad*math.sin(a)
  coords.extend([(xx,y-width/2,zz),(xx,y+width/2,zz)])
 return poly(name,coords,[(i,i+1,i+3,i+2) for i in range(0,n*2,2)],m)
def scaffold(x0,x1,y0,y1,z,n=4):
 for x in (x0,x1):
  for y in (y0,y1):rod('Canopy corner',(x,y,z-15),(x,y,z),.42,trim)
def truck_bed(x0,x1,y0,y1,floor,top,plankN=4):
 cube('Wood cargo deck',((x0+x1)/2,(y0+y1)/2,floor-.5),(x1-x0,y1-y0,.7),wood,.14)
 for y in (y0,y1):
  for n in range(plankN):
   h=(top-floor)/plankN;cube('Individual wood sideboard',((x0+x1)/2,y,floor+h*(n+.5)),(x1-x0,.8,h-.15),wood,.12)
  for n in range(5):
   x=x0+(x1-x0)*n/4;cube('Iron sideboard bracket',(x,y+(-.62 if y<0 else .62),(floor+top)/2),(.85,.47,top-floor+1.2),trim,.06)
 for x in (x0,x1):
  for n in range(plankN):
   h=(top-floor)/plankN;cube('Wood tailgate',(x,(y0+y1)/2,floor+h*(n+.5)),(.7,y1-y0,h-.16),wood,.1)
  for y in (y0+5,y1-5):cube('Tailboard hinge',(x-.4 if x==x0 else x+.4,y,(floor+top)/2),(.35,.8,top-floor+1),trim)
 # Existing passenger sockets remain clear.
 for y in (y0+3,y1-3):cube('Wood passenger bench',((x0+x1)/2,y,floor+1),(x1-x0-1,4,1.3),wood,.2)
def cab(x,y,seat_z,w,top,front_x,awning_z,sloped,canopy=True):
 cube('Open cab platform',(x,y,seat_z-5),(22,w,1.9),metal,.3)
 cube('Seat base',(x-4,y,seat_z),(7,w-2,1.8),metal,.4)
 cube('Seat cushion',(x-4,y,seat_z+1.6),(6.5,w-2,1.5),seat,.6)
 cube('Seat back',(x-7.5,y,seat_z+4),(1.6,w-2,6),seat,.6)
 cube('Dashboard',(front_x,y,seat_z+7),(1.6,w-3,13),metal,.35)
 for yy in (y-w/2,y+w/2):
  cube('Footstep',(x+1,yy,seat_z-8),(15,5,1.1),metal,.28)
  rod('Cab support',(x-8,yy,seat_z+1),(x-8,yy,top),.4,trim)
  rod('Front awning support',(front_x,yy,seat_z+7),(front_x,yy,awning_z),.35,trim)
 if canopy:
  # Small canvas cab shade with curved leading edge; visible sides remain open.
  surface_x('Cab awning',[x-9,front_x,front_x+4],[[(y-w/2-1,top),(y,top+1.8),(y+w/2+1,top)],[(y-w/2-1,awning_z),(y,awning_z+2),(y+w/2+1,awning_z)],[(y-w/2,awning_z-sloped),(y,awning_z-sloped+1),(y+w/2,awning_z-sloped)]],canvas,False)
 # Purely decorative steering wheel hoop and dash bezels.
 ring('Steering wheel',(front_x-5,y+5,seat_z+11),2.6,'Z',trim,.30,14)
 rod('Decorative steering centre',(front_x-5,y+5,seat_z+5),(front_x-5,y+5,seat_z+11),.33,trim)
def radiator(x,y,z,w,h,angulated=False):
 # Layered silhouette panel: no operative mechanical components.
 pr=[(y-w/2,z-h/2),(y+w/2,z-h/2),(y+w/2,z+h/2-4),(y+w/2-3,z+h/2),(y-w/2+3,z+h/2),(y-w/2,z+h/2-4)] if angulated else [(y-w/2,z-h/2),(y+w/2,z-h/2),(y+w/2,z+h/2-3),(y+w/2-2,z+h/2),(y,z+h/2+1.7),(y-w/2+2,z+h/2),(y-w/2,z+h/2-3)]
 surface_x('Radiator casing',[x,x+.8],[pr,pr],brass,True)
 inner=[(y+(a-y)*.87,z+(b-z)*.88) for a,b in pr]
 surface_x('Dark radiator face',[x+.84,x+1.02],[inner,inner],grille,True)
 for a in range(8):
  yy=y-w*.36+a*w*.105;rod('Decorative grille ornament',(x+1.1,yy,z-h*.35),(x+1.1,yy,z+h*.26),.12,trim,6)
def lamps(x,y,z):
 for yy in (y-11,y+11):
  rod('Lamp housing',(x-1.6,yy,z),(x+.7,yy,z),2.0,brass,14)
  rod('Opaque headlamp glass',(x+.71,yy,z),(x+.88,yy,z),1.6,glass,14)
  rod('Lamp visual support',(x-1,yy,z-5),(x-1,yy,z),.45,metal)
def cargo_canopy(x0,x1,y0,y1,top,z,arch,covered=True):
 if covered:
  for yy in (y0,y1):
   cube('Canvas cargo side',((x0+x1)/2,yy,(top+z)/2),(x1-x0,.48,z-top),canvas,.25)
   for xx in (x0+2,x1-2,(x0+x1)/2-12,(x0+x1)/2+12):cube('Canvas seam',(xx,yy+(-.28 if yy<0 else .28),(top+z)/2),(.45,.24,z-top),seam)
   # Short zigzag canvas fastenings are decorative strips.
   for i in range(6):
    xx=x0+2+i*(x1-x0-4)/6;xx2=xx+(x1-x0-4)/12
    rod('Canvas tie ornament',(xx,yy+(-.4 if yy<0 else .4),top+1),(xx2,yy+(-.4 if yy<0 else .4),top-3),.15,rope,6)
    rod('Canvas tie ornament',(xx2,yy+(-.4 if yy<0 else .4),top-3),(xx+(x1-x0-4)/6,yy+(-.4 if yy<0 else .4),top+1),.15,rope,6)
  curved_roof('Cargo canvas roof',x0,x1,y0,y1,z,arch,canvas)
  for xx in (x0,x1):
   cube('Canvas end panel',(xx,(y0+y1)/2,(top+z)/2),(.45,y1-y0,z-top),canvas)
   ps=arch_profile(y0,y1,z,arch);poly('Canvas arch end',[(xx,y,h) for y,h in ps],[tuple(range(len(ps)))],canvas)
  for i in range(4):arch_bars(x0+(x1-x0)*i/3,y0,y1,z+.13,arch,.15,seam)
 else:
  for i in range(5):
   x=x0+(x1-x0)*i/4
   for yy in (y0,y1):rod('Exposed cargo hoop',(x,yy,top),(x,yy,z),.30,trim)
   arch_bars(x,y0,y1,z,arch,.30,trim)
  for yy in (y0,y1,(y0+y1)/2):
   zz=z+arch if yy==(y0+y1)/2 else z
   rod('Upper exposed bow rail',(x0,yy,zz),(x1,yy,zz),.28,trim)
asset='ww1polish_puch_1438_sanitaire'
bpy.ops.wm.open_mainfile(filepath=str(Path(os.environ['WW1_FORD_ART_ROOT'])/'fordt-source.blend'))
body=bpy.data.objects['body__body'];rig=bpy.data.objects['fordt-source'];extras=[]
art=root/'textures'/asset;art.mkdir(parents=True,exist_ok=True)
metal=make_material(asset+'_paint',(.38,.39,.33),'paint')
wood=make_material(asset+'_wood',(.34,.35,.30),'wood')
trim=make_material(asset+'_trim',(.13,.14,.12),'paint')
canvas=make_material(asset+'_canvas',(.52,.51,.42),'canvas')
cream=make_material(asset+'_mark',(.73,.71,.60),'paint')
glass=make_material(asset+'_glass',(.09,.12,.12),'paint')
brass=make_material(asset+'_brass',(.42,.34,.21),'paint')
seat=make_material(asset+'_seat',(.18,.15,.11),'wood')
grille=make_material(asset+'_radiator',(.09,.10,.08),'paint')
body.data.clear_geometry()
# Original stylized display geometry, fitted only to existing game rig bounds.
y=-1.05
cube('Decorative vehicle base',(-2,y,12),(104,24,3.8),trim,.4)
cube('Open cab display deck',(6,y,18),(33,29,1.8),metal,.3)
cube('Period running board',(9,y-17,14),(27,6,1.2),metal,.25)
cube('Period running board',(9,y+17,14),(27,6,1.2),metal,.25)
# Cargo body lower panel and rounded flat canvas canopy are visually distinct from small Ford covered wagon.
x0,x1=-53,-10;y0,y1=-18.7,16.7;bottom,edge=18.6,49.8
cube('Rear carriage deck',((x0+x1)/2,y,bottom),(x1-x0,y1-y0,1.5),trim,.3)
for yy in (y0,y1):
 for j in range(5):cube('Painted lower body plank',((x0+x1)/2,yy,22.0+j*3),(x1-x0,.7,2.85),wood,.14)
 # Flat upper panels with two shaded opaque inset decorative windows; cannot imply medical functionality.
 for j in range(2):
  xx=x0+11+j*20.8
  cube('Upper window frame panel',(xx,yy,42.2),(20.3,.75,15.2),metal,.15)
  cube('Opaque dark canvas window',(xx,yy+math.copysign(.48,yy),42.2),(16.0,.22,10.5),glass,.25)
  cube('Window center stile',(xx,yy+math.copysign(.64,yy),42.2),(.85,.28,10.8),trim,.09)
 for xx in (x0+.8,x1-.8,x0+21.4):cube('External body trim',(xx,yy+math.copysign(.48,yy),34.4),(1,.5,31),metal,.13)
 cube('Sanitary lettering panel',(-41.5,yy+math.copysign(.55,yy),29),(17,.28,4.7),cream,.2)
 sy=math.copysign(1,yy)
 bpy.ops.object.text_add(location=(-41.5,yy+sy*.8,29),rotation=(math.pi/2,0,0 if sy<0 else math.pi))
 t=bpy.context.object;t.data.body='SANITAETSDIENST';t.data.align_x='CENTER';t.data.align_y='CENTER';t.data.size=1.55;t.data.extrude=.01
 bpy.ops.object.convert(target='MESH');apply_mat(bpy.context.object,'Painted lettering',trim)
# Back doors and forward bulkhead.
for xx in (x0,x1):
 cube('Carriage end panel',(xx,y,34.2),(.8,y1-y0,31.2),wood,.2)
 for yy in (y0+1,y1-1,y):cube('Vertical door framing',(xx+(-.46 if xx==x0 else .46),yy,34.2),(.45,1.2,31.3),metal,.14)
for yy in (y-8.5,y+8.5):cube('Rear opaque inset window',(x0-.6,yy,42.2),(.24,13.3,9.1),glass,.21)
for yy in (y-2,y+2):cube('Rear decorative latch',(x0-.75,yy,31.7),(.35,1.6,.5),trim,.1)
surface_x('Long continuous shallow canopy',[x0-.8,x1,18.3],[arch_profile(y0-.6,y1+.6,edge,2.4),arch_profile(y0-.6,y1+.6,edge,2.4),arch_profile(y0+.5,y1-.5,edge-.3,1.0)],canvas,False)
for xx in (x0-.5,x1):
 pr=arch_profile(y0-.6,y1+.6,edge,2.4);poly('Rear roof cap',[(xx,yy,h) for yy,h in pr],[tuple(range(len(pr)))],metal)
# Clear, open driver's area; a single bench and low front panel visible in the period photo.
cube('Seat base',(-5.4,y,23),(8.3,26,2),metal,.5)
cube('Seat cushion',(-5.1,y,25),(8.3,25.0,2.3),seat,.6)
cube('Seat back',(-9.1,y,29.3),(2,25,9.4),seat,.6)
cube('Cab low dash',(19,y,27),(2.3,27,15),metal,.4)
for yy in (y-15,y+15):
 cube('Cab low side panel',(6,yy,23),(24,.7,9.0),metal,.2)
 rod('Front roof stay',(18,yy,27),(18.3,yy,49.6),.42,trim,8)
ring('Decorative steering ring',(13,y+5,35),2.6,'Z',trim,.24,16)
rod('Decorative wheel support',(17,y+5,27),(13,y+5,35),.38,trim,8)
# Distinct longer, flattened bonnet and rounded brass face; no native Ford branded geometry.
profile0=[(y-10.7,15),(y+10.7,15),(y+10.7,29),(y+8.5,32.4),(y+4,33.8),(y-4,33.8),(y-8.5,32.4),(y-10.7,29)]
profile1=[(y-9.2,15),(y+9.2,15),(y+9.2,27),(y+7.5,30.5),(y+3.0,32),(y-3.0,32),(y-7.5,30.5),(y-9.2,27)]
surface_x('Puch bonnet display',[20,44.4],[profile0,profile1],metal,True)
radiator(44.0,y,23.5,17.4,18,False)
for yy in (y-10.65,y+10.65):
 for j in range(8):cube('Bonnet decorative rib',(24+j*1.95,yy,26.8),(.35,.25,6.1),trim,.04)
lamps(42,y,25)
# Cosmetic curved fenders, anchored to existing native wheel positions.
for yy in (-15.2,13.86):fender('Front curved fender',43.25,yy,8.19,10.7,6.4,metal)
for yy in (-16.95,13.86):fender('Rear curved fender',-35.96,yy,8.19,10.7,6.3,metal)
cube('Front display crossbar',(49,y,12),(2.3,28,2.0),trim,.25)
cube('Rear utility case',(-17,y-18,15),(12,4,4.5),metal,.25)
for o in extras:
 vg=o.vertex_groups.new(name='body');vg.add(list(range(len(o.data.vertices))),1.0,'REPLACE')
 bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
 mod=o.modifiers.new('Triangulate Visual','TRIANGULATE');bpy.ops.object.modifier_apply(modifier=mod.name)
bpy.ops.object.select_all(action='DESELECT')
for o in extras:o.select_set(True)
body.select_set(True);bpy.context.view_layer.objects.active=body;bpy.ops.object.join();bpy.ops.object.material_slot_remove_unused()
bpy.ops.wm.save_as_mainfile(filepath=str(root/(asset+'.blend')))
out=root/'export'/asset;out.mkdir(parents=True,exist_ok=True)
result=export_vehicle_folder(str(out),root_obj=rig,target_game=None,rebuild_vehicle_def=False)
print('EXPORT',asset,str(result)[:500])

