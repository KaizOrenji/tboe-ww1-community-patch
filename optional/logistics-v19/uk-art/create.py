import bpy,sys,math,random,json,shutil,re,hashlib
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parent
import os
sys.path.insert(0,os.environ.get('WW1_GEM2_EXPORTER_ROOT',str(root.parent/'exporter')))
from gem2_goh_tools.vehicle_io import export_vehicle_folder,import_vehicle_folder
models={
 'ww1polish_fwd_type_b':{'donor':'berliet','mdl':'berliet','color':(.26,.32,.20),'canvas':(.45,.44,.33),'reference':'https://www.awm.gov.au/collection/C1093055','description':'Forward-control tall open cab, short upright radiator, distinct central lamp, exposed wood cargo bed; visual interpretation of museum FWD Model B. Original donor skeleton, collision, noncombat behavior retained.'},
 'ww1polish_peerless_lorry':{'donor':'berliet','mdl':'berliet','color':(.31,.33,.23),'canvas':(.48,.45,.34),'reference':'https://www.awm.gov.au/collection/C296905','description':'Longer squared bonnet, flat projecting driver shade, slightly draped rear cargo canvas and distinct rectangular radiator surround. Visual interpretation of Peerless lorry in Australian War Memorial period photograph; native rig and behavior retained.'}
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
 def badge(name,word,pos,size,mat):
  cu=bpy.data.curves.new(name,'FONT');cu.body=word;cu.align_x='CENTER';cu.align_y='CENTER';cu.size=size;cu.extrude=.01;cu.resolution_u=2;cu.render_resolution_u=2
  o=bpy.data.objects.new(name,cu);bpy.context.scene.collection.objects.link(o);o.location=pos;o.rotation_euler=(math.pi/2,0,math.pi/2)
  bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o;bpy.ops.object.convert(target='MESH');o.data.materials.append(mat);extras.append(o)
 if 'fwd' in asset:
  y=1.5
  cube('Main decorative chassis',(0,y,12),(107,25,3),trim,.4)
  truck_bed(-54,8.5,-16.5,20,22,36,3)
  # Exposed wood load space (as museum open-bed example), compact cab-forward visual silhouette.
  for xx,yy in [(-40,-8),(-40,9),(-23,0)]:cube('Closed wood cargo crate',(xx,yy,26),(12,10,7),wood,.30)
  # Broad raised forward-control open cabin. The original driver location remains on existing animation socket.
  cube('Raised cab deck',(29,y,18),(43,31.0,2.4),metal,.3)
  cube('Open seat base',(18,y,22),(10,28,2.1),metal,.3)
  cube('Seat cushion',(19,y,24.3),(8.4,27.5,1.3),seat,.6)
  cube('Open seat back',(14.8,y,28.5),(1.6,27.5,7.1),seat,.6)
  cube('Broad front cab panel',(49,y,28),(2.0,28,20),metal,.5)
  for yy in (y-15,y+15):
   cube('Side control cab panel',(37,yy,22),(26,.85,9),metal,.20)
   cube('External step',(25,yy+(-2.2 if yy<y else 2.2),15.5),(20,4.7,1.2),metal,.3)
   rod('Awning support',(13,yy,24),(13,yy,54),.42,trim)
   rod('Forward shade support',(49,yy,37),(49,yy,54),.42,trim)
  curved_roof('Forward-control canvas awning',12,53,y-16.5,y+16.5,54,1.6,canvas)
  # Little vertical radiator directly against the front cab rather than a projecting bonnet.
  pro=[(y-10.9,17),(y+10.9,17),(y+10.9,33),(y+7.5,36.5),(y,38),(y-7.5,36.5),(y-10.9,33)]
  surface_x('Upright radiator bezel',[50,52.4],[pro,pro],metal,True)
  inr=[(y+(a-y)*.83,27.2+(b-27.2)*.80) for a,b in pro]
  surface_x('Dark grille display',[52.45,52.68],[inr,inr],grille,True)
  for j in range(10):rod('Vertical grille ornament',(52.78,y-8+j*1.6,20),(52.78,y-8+j*1.6,33),.13,trim,5)
  badge('Historic brand display','F W D',(53.0,y,27.2),3.7,brass)
  ring('Decorative steering hoop',(29,y+5,35.8),3.2,'Z',trim,.30,14)
  rod('Steering hoop support',(29,y+5,26),(29,y+5,35.8),.32,trim)
  # Single larger upper lamp and two small corner lamps found in museum photo.
  rod('Central front lamp housing',(48,y+4.0,41),(50,y+4.0,41),2.6,brass,14)
  rod('Central opaque glass',(50.01,y+4.0,41),(50.2,y+4.0,41),2.15,glass,14)
  lamps(51,y,34)
  for yy in (y-16.5,y+16.5):
   fender('Front wheel cover',47.3,yy,10.3,11.8,5.3,metal);fender('Rear wheel cover',-27.7,yy,10,12,5.8,metal)
  # Shrink redundant donor decorative engine display into new under-cab silhouette; no nonvisual asset changed.
  old_engine=bpy.data.objects['engine__engine'];inv=old_engine.matrix_world.inverted()
  coords=[old_engine.matrix_world@v.co for v in old_engine.data.vertices];ctr=sum(coords,Vector())/len(coords)
  for v,p in zip(old_engine.data.vertices,coords):v.co=inv@(Vector((36,2,18))+(p-ctr)*.36)
 else:
  y=1.5
  cube('Main decorative chassis',(0,y,12),(107,25,3),trim,.4)
  truck_bed(-55,11.5,-16.5,20,22,39,4)
  cargo_canopy(-54,11.5,-17,20.5,39,51.2,6.0,True)
  cab(21,y,22,29,53,34,48,1.2,False)
  surface_x('Low draped front canvas',[10.9,21,34,36.2],
    [arch_profile(-17,20.5,51.2,6.0),arch_profile(-16,19,49.5,4.2),arch_profile(-15.5,18.5,47.8,2.0),arch_profile(-14.6,17.6,46.6,1.5)],canvas,False)
  # Long narrower hood with squared period radiator cap and downward projecting body step.
  p0=[(y-9.0,15),(y+9.0,15),(y+9.0,30),(y+6.6,33),(y-6.6,33),(y-9.0,30)]
  p1=[(y-8.3,15),(y+8.3,15),(y+8.3,31),(y+7,33.2),(y-7,33.2),(y-8.3,31)]
  surface_x('Peerless long hood',[31,53.0],[p0,p1],metal,True)
  pro=[(y-8.7,15),(y+8.7,15),(y+8.7,30.5),(y+5.5,34.0),(y-5.5,34.0),(y-8.7,30.5)]
  surface_x('Square-capped radiator',[53.1,54],[pro,pro],trim,True)
  inr=[(y+(a-y)*.85,25+(b-25)*.83) for a,b in pro];surface_x('Dark radiator face',[54.05,54.25],[inr,inr],grille,True)
  for yy in (y-9.1,y+9.1):
   for j in range(10):cube('Bonnet side ornament',(34+j*1.75,yy,25.5),(.38,.25,5.3),seam,.05)
  cube('Brass badge panel',(54.36,y,32.4),(.22,12,1.6),brass,.10)
  badge('Historic maker display','PEERLESS',(54.6,y,32.3),1.2,trim)
  lamps(43,y,28)
  for yy in (y-16.5,y+16.5):
   fender('Front wheel cover',47.3,yy,10.3,11.6,5.4,metal);fender('Rear wheel cover',-27.7,yy,10,12,5.8,metal)
  cube('Front decorative number plate',(55,y,16),(1,19,2.1),metal,.17)
  for yy in (y-17,y+17):cube('Small side cargo case',(-6,yy,18),(9,3.8,5.4),wood,.3)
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
