import bpy,sys,math,random,json,shutil,re,hashlib
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parent
import os
sys.path.insert(0,os.environ.get('WW1_GEM2_EXPORTER_ROOT',str(root.parent/'exporter')))
from gem2_goh_tools.vehicle_io import export_vehicle_folder,import_vehicle_folder
models={
 'ww1polish_packard_e':{'donor':'berliet','mdl':'berliet','color':(.45,.39,.22),'canvas':(.60,.54,.43),'reference':'https://www.mod.gov.rs/lat/8024/kamion-ratnik-8024','description':'Packard Model E visual interpretation from preserved Serbian vehicle, 1917 delivery. Original scalloped radiator, continuous tan canvas apron, ochre-gray sideboards, long hood.'},
 'ww1polish_ottoman_daimler':{'donor':'berliet','mdl':'berliet','color':(.39,.38,.28),'canvas':(.51,.47,.35),'reference':'https://bibliotecavirtual.defensa.gob.es/BVMDefensa/es/consulta/registro.do?control=BMDB20210678257','description':'German Daimler cargo truck serving Ottoman Army; stylized period open cab with flat roof, square long bonnet and canvas cargo compartment. Specific Daimler submodel not assumed.'},
 'ww1polish_pavesi_tolotti_a':{'donor':'austro_daimler_zugwagen_m12','mdl':'daimler_truck','color':(.30,.33,.23),'canvas':(.43,.39,.28),'reference':'https://www.cultura.trentino.it/Fotografia-Storica/TRATTRICE-CON-GRU-PAVESI-TOLOTTI-TIPO-A','description':'Open Pavesi-Tolotti Tipo A tractor interpretation based on Italian Army and Rovereto archive photos. Short exposed silhouette, no cargo compartment or fake equipment. Native wheel positions and collisions retained.'}
}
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
def create_one(asset,s):
 global art,extras,metal,wood,canvas,trim,brass,grille,glass,seat,rope,seam
 bpy.ops.wm.open_mainfile(filepath=str(root/(s['donor']+'.blend')))
 body=bpy.data.objects['body__body'];rig=bpy.data.objects[s['donor']]
 art=root/'textures'/asset;art.mkdir(parents=True,exist_ok=True);extras=[]
 base=s['color'];metal=make_material(asset+'_paint',base,'paint');wood=make_material(asset+'_wood',tuple(c*.92 for c in base),'wood')
 canvas=make_material(asset+'_canvas',s['canvas'],'canvas');trim=make_material(asset+'_dark',(.15,.16,.14),'paint')
 brass=make_material(asset+'_brass',(.48,.37,.17) if 'peugeot' in asset else (.31,.28,.19),'paint')
 grille=make_material(asset+'_grille',(.07,.08,.07),'paint');glass=make_material(asset+'_lamp',(.65,.62,.48),'paint')
 seat=make_material(asset+'_seat',(.12,.11,.08),'wood');rope=make_material(asset+'_rope',(.52,.46,.34),'canvas')
 seam=make_material(asset+'_seam',tuple(c*.86 for c in s['canvas']),'canvas')
 # Clear only original display body mesh; original animation rig and game behavior remain untouched.
 body.data.clear_geometry()
 if 'packard' in asset:
  y=1.5
  cube('Main decorative chassis',(0,y,12),(107,25,3),trim,.4)
  truck_bed(-55,11.5,-16.5,20,22,37,3)
  # Long one-piece period canvas slopes toward the open driver bay rather than a separate square cab shade.
  cargo_canopy(-54,11.6,-17,20.5,37,51.5,6.2,True)
  cab(21,y,22,29,53,34,48,1.3,False)
  surface_x('Continuous lowered canvas apron',[10.8,29,38],
    [arch_profile(-17,20.5,51.5,6.2),arch_profile(-16,19,49.5,4.0),arch_profile(-15,18,46.6,2.1)],canvas,False)
  # Packard's scalloped radiator outline and long side ornament.
  p0=[(y-10.2,15),(y+10.2,15),(y+10.2,29),(y+7.5,33),(y,35),(y-7.5,33),(y-10.2,29)]
  p1=[(y-9.2,15),(y+9.2,15),(y+9.2,29),(y+7.5,32.5),(y,34),(y-7.5,32.5),(y-9.2,29)]
  surface_x('Packard bonnet',[32.6,53.0],[p0,p1],metal,True)
  profile=[(y-9.5,15),(y+9.5,15),(y+9.5,30.5),(y+7.8,33),(y+6.6,32.8),(y+4,35),(y,35.8),(y-4,35),(y-6.6,32.8),(y-7.8,33),(y-9.5,30.5)]
  surface_x('Packard scalloped radiator',[53.0,53.9],[profile,profile],brass,True)
  inner=[(y+(a-y)*.86,25+(b-25)*.87) for a,b in profile];surface_x('Opaque radiator face',[53.92,54.1],[inner,inner],grille,True)
  for yy in (y-10.25,y+10.25):
   for j in range(10):cube('Bonnet decorative louver',(35+j*1.65,yy,25.8),(.42,.3,5.5),seam,.06)
  lamps(37,y,35)
  for yy in (y-16.5,y+16.5):
   fender('Front arched mudguard',47.3,yy,10.3,12,5.5,metal);fender('Rear arched mudguard',-27.7,yy,10,12,5.8,metal)
  cube('Canvas tie box',(-10,y-16.8,17),(14,4,6),metal,.3)
 elif 'ottoman_daimler' in asset:
  y=1.5
  cube('Main decorative chassis',(0,y,12),(107,25,3),trim,.4)
  truck_bed(-55,12,-16.5,20,22,37,3)
  cargo_canopy(-54.5,12,-17,20.5,37,51.5,2.7,True)
  cab(21,y,22,29,55,34,54,.4,False)
  # Distinct flat squared cab roof, wooden front panel, two open sides.
  cube('Flat cab roof',(22,y,55),(26,34,1.4),canvas,.45)
  for yy in (y-12,y+12):
   cube('Partial wood cab wall',(14.5,yy,31),(6,1.1,13),wood,.2)
  p0=[(y-10.5,15),(y+10.5,15),(y+10.5,31),(y+7,34),(y-7,34),(y-10.5,31)]
  p1=[(y-10.5,15),(y+10.5,15),(y+10.5,31),(y+7,34),(y-7,34),(y-10.5,31)]
  surface_x('Square long Daimler bonnet',[33,54],[p0,p1],metal,True)
  profile=[(y-9.5,15),(y+9.5,15),(y+9.5,31),(y+6,35),(y-6,35),(y-9.5,31)]
  surface_x('Broad tall radiator',[54,54.9],[profile,profile],metal,True)
  inner=[(y+(a-y)*.86,25+(b-25)*.85) for a,b in profile];surface_x('Dark grille display',[54.92,55.1],[inner,inner],grille,True)
  for i in range(5):rod('Horizontal grille decorative slat',(55.3,y-7,18.5+i*3),(55.3,y+7,18.5+i*3),.20,trim,6)
  lamps(55,y,24)
  for yy in (y-16.5,y+16.5):
   fender('Arched front mudguard',47.3,yy,10.3,12.0,6.0,metal);fender('Rear mudguard',-27.7,yy,10,12,5.8,metal)
  cube('Side wood utility case',(-10,y+17.5,17),(13,4,5.5),wood,.35)
 else:
  # Open Pavesi-style compact tractor silhouette, no weapon or operative mechanism.
  y=2.1
  cube('Tractor exterior base',(-2,y,13),(87,25,3.8),trim,.5)
  cube('Open rear platform',(-28,y,24),(42,32,1.7),metal,.4)
  cube('Open visual step',(13,y-12,18),(15,5,1.4),metal,.3)
  cube('Open visual step',(13,y+15,18),(15,5,1.4),metal,.3)
  cube('Simple driver seat',(-4,y,31),(7,18,1.7),seat,.6)
  cube('Simple seat back',(-7,y,34.8),(1.6,18,6),seat,.6)
  ring('Decorative steering hoop',(5,y-3.5,39.5),3.7,'Z',trim,.35,18)
  rod('Steering hoop visual support',(5,y-3.5,29),(5,y-3.5,39.5),.40,trim)
  cube('Low broad equipment chest',(19,y,21),(29,21,11),metal,.6)
  p0=[(y-10,15),(y+10,15),(y+10,26),(y+6,30),(y-6,30),(y-10,26)]
  p1=[(y-8.5,15),(y+8.5,15),(y+8.5,25),(y+5.5,28),(y-5.5,28),(y-8.5,25)]
  surface_x('Short simple bonnet shell',[22,42],[p0,p1],metal,True)
  # Single decorative rounded reservoir from archival silhouette, no functional internal structure.
  rod('Rounded period exterior cylinder',(-20,y-9.5,29),(-20,y+10,29),4.4,metal,12)
  for yy in (y-14,y+14):
   cube('Open side platform rail',(-21,yy,27),(35,1.2,3.0),metal,.2)
   fender('Front mudguard',29.9,yy,10,11.35,6.2,metal)
   # Short curved rear cover preserves native rig and geometry.
   fender('Rear upper guard',-28.4,yy,11.25,12.4,7,metal)
  cube('Rear decorative crossbeam',(-48,y,20),(3,34,3),trim,.4)
  old_engine=bpy.data.objects['engine__engine'];inv=old_engine.matrix_world.inverted()
  coords=[old_engine.matrix_world@v.co for v in old_engine.data.vertices];ctr=sum(coords,Vector())/len(coords)
  for v,p in zip(old_engine.data.vertices,coords):v.co=inv@(Vector((26,2,21))+(p-ctr)*.29)
 # Export new display surfaces through unchanged native body object and native bone binding.
 for o in extras:
  vg=o.vertex_groups.new(name='body');vg.add(list(range(len(o.data.vertices))),1.0,'REPLACE')
  bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
  mod=o.modifiers.new('Triangulate visual mesh','TRIANGULATE');bpy.ops.object.modifier_apply(modifier=mod.name)
 bpy.ops.object.select_all(action='DESELECT')
 for o in extras:o.select_set(True)
 body.select_set(True);bpy.context.view_layer.objects.active=body;bpy.ops.object.join()
 # Remove unused original body material slots, without affecting wheel or engine objects.
 bpy.ops.object.material_slot_remove_unused()
 bpy.ops.wm.save_as_mainfile(filepath=str(root/(asset+'.blend')))
 out=root/'export'/asset;out.mkdir(parents=True,exist_ok=True)
 result=export_vehicle_folder(str(out),root_obj=rig,target_game=None,rebuild_vehicle_def=False)
 print('EXPORT',asset,str(result)[:500])
for asset,s in models.items():create_one(asset,s)
