# Run using Blender Python from the project root.
import bpy as b, math, mathutils as m, pathlib, subprocess
for kind,paint in [('Trail',(1,.32,.02)),('Camper',(.04,.64,.64)),('RallyMini',(.85,.025,.045))]:
 b.ops.wm.read_factory_settings(use_empty=True)
 s=b.context.scene
 dark=(.012,.018,.03); glass=(.025,.055,.095);white=(1,.9,.74);red=(1,.004,.015)
 def box(x,y,z,w,d,h,color,r=.04):
  b.ops.mesh.primitive_cube_add(size=1,location=(x,y,z));o=b.context.object;o.dimensions=(w,d,h);b.ops.object.transform_apply(location=False,rotation=False,scale=True);bev=o.modifiers.new('soft','BEVEL');bev.width=r;bev.segments=6;o.modifiers.new('normals','WEIGHTED_NORMAL');a=b.data.materials.new('paint');a.diffuse_color=(*color,1);a.roughness=.27;o.data.materials.append(a)
 van=kind=='Camper';off=kind=='Trail';height=1.0 if van else .79 if off else .55
 for side in [-1,1]:
  for y in [-.9,.9]:box(side*.88,y,.36,.42,.76,.78,dark,.14)
 box(0,0,.8,2.08,3,.94,paint,.23);box(0,-.15,1.18+height/2,1.87,2.64 if van else 2.27,height+.19,white if van else paint,.21)
 box(0,-1.48 if van else -1.285,1.22+height/2,1.61,.075,height*.77,glass,.036)
 if van:box(0,-1.53,1.22+height/2,.055,.04,.79,white,.018)
 box(0,-1.51,.58,2.03,.22,.22,dark,.1);box(0,-1.53,.83,.56,.05,.19,white,.023)
 for side in [-1,1]:
  box(side*.79,-1.5,1.04,.23 if off or van else .43,.09,.31 if off or van else .14,red,.04);box(side*1.07,.45,1.42,.27,.24,.18,dark,.08)
  if off or van:box(side*.63,-.1,1.33+height,.08,1.8,.11,dark,.035)
 if off:
  for radius,depth,col in [(.39,-1.63,dark),(.22,-1.8,paint),(.11,-1.84,dark)]:
   b.ops.mesh.primitive_cylinder_add(vertices=64,radius=radius,depth=.25,location=(0,depth,1.24),rotation=(math.pi/2,0,0));o=b.context.object;bev=o.modifiers.new('edge','BEVEL');bev.width=.04;bev.segments=4;a=b.data.materials.new('tire');a.diffuse_color=(*col,1);o.data.materials.append(a)
 elif van:box(0,0,2.54,1.48,1.93,.32,(1,.42,.05),.14)
 else:
  box(0,-1.4,1.82,2.02,.33,.095,dark,.04)
  for x in [-.18,.18]:box(x,-.12,1.834,.2,2,.02,white,.008)
 s.world=b.data.worlds.new('studio');s.world.color=(.38,.39,.46)
 def aim():o=b.context.object;o.rotation_euler=(m.Vector((0,0,1.2))-o.location).to_track_quat('-Z','Y').to_euler()
 for loc,power in [((-3,-4,6),650),((3,2,4),530)]:
  b.ops.object.light_add(type='AREA',location=loc);aim();b.context.object.data.energy=power;b.context.object.data.size=4
 b.ops.object.camera_add(location=(0,-10,3.45));aim();s.camera=b.context.object;s.camera.data.lens=64;s.render.engine='CYCLES';s.cycles.samples=5;s.render.film_transparent=True;s.render.resolution_x=s.render.resolution_y=850;s.render.filepath='/tmp/apex-'+kind+'.png';b.ops.render.render(write_still=True)
 folder=pathlib.Path('Apex/Assets.xcassets/'+kind+'.imageset');folder.mkdir(exist_ok=True);subprocess.run(['magick',s.render.filepath,'-trim','+repage','-resize','480x480',str(folder/(kind+'.png'))],check=True);(folder/'Contents.json').write_text(pathlib.Path('Apex/Assets.xcassets/Concept.imageset/Contents.json').read_text().replace('Concept.png',kind+'.png'))
