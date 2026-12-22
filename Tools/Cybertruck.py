"""Generate Binna's Cybertruck illustration with Blender Python 4.3 and ImageMagick.
From the project root: blender --background --python Tools/Cybertruck.py
Append -- --save-model to also export Cybertruck.blend for editing.
No external geometry or textures are used.
"""
import bpy as b
from math import pi
from mathutils import Vector
from pathlib import Path
from tempfile import TemporaryDirectory
import json, subprocess

b.ops.wm.read_factory_settings(use_empty=True)
s = b.context.scene

def material(name, rgb, metal=0, rough=.35, emission=0):
    m = b.data.materials.new(name)
    m.use_nodes = True
    shader = m.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = (*rgb, 1)
    shader.inputs['Metallic'].default_value = metal
    shader.inputs['Roughness'].default_value = rough
    shader.inputs['Emission Color'].default_value = (*rgb, 1)
    shader.inputs['Emission Strength'].default_value = emission
    return m

steel = material('Satin stainless', (.56,.58,.61), .81, .42)
facet = material('Lower steel', (.39,.41,.44), .71, .40)
black = material('Wheel cladding', (.019,.023,.028), .04)
rubber = material('Rubber', (.021,.022,.024), rough=.75)
windows = material('Smoked glass', (.027,.034,.043), .12, .34)
cover = material('Tonneau', (.026,.029,.035), .19, .58)
red = material('Tail light', (1,.012,.03), emission=2.3)
white = material('Front light', (.76,.88,1), emission=1.9)

# x spans the body, y points forward, z starts at the ground.
def mesh(name, verts, faces, mat):
    data = b.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    o = b.data.objects.new(name, data)
    s.collection.objects.link(o)
    o.data.materials.append(mat)
    return o

def soften(o, bevel):
    if bevel:
        m = o.modifiers.new('Edge radius', 'BEVEL'); m.width = bevel; m.segments = 3
    o.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
    return o

def box(name, loc, dims, mat, bevel=.016):
    b.ops.mesh.primitive_cube_add(size=1,location=loc)
    o=b.context.object; o.name=name; o.dimensions=dims
    b.ops.object.transform_apply(location=False,rotation=False,scale=True)
    o.data.materials.append(mat)
    return soften(o,bevel)

def cylinder(name, loc, radius, depth, mat, bevel, sides=64):
    b.ops.mesh.primitive_cylinder_add(vertices=sides,radius=radius,depth=depth,location=loc,rotation=(0,pi/2,0))
    o=b.context.object; o.name=name; o.data.materials.append(mat)
    for face in o.data.polygons: face.use_smooth = len(face.vertices) == 4
    return soften(o, bevel)

# Metres, medium ride height. Dimensions reference: Tesla Cybertruck Owner's Manual,
# Dimensions - Exterior, GUID-12A976DD-EB60-431B-AFF1-5A37E95006DB.
from math import sin, cos
trim = material('Graphite', (.044,.048,.054), .28, .34)
void = material('Recess', (.004,.005,.006), rough=.7)
alloy = material('Machined charcoal', (.092,.099,.108), .76,.29)
reflector = material('Reflector', (.44,.006,.009), .24,.19)
rear, front = -1.67185, 1.96315

def sheet(name, pts, mat, thickness=.005, edge=.0015):
    obj = mesh(name, pts, [tuple(range(len(pts)))], mat)
    mod = obj.modifiers.new('Panel thickness','SOLIDIFY')
    mod.offset = 0
    mod.thickness = thickness
    return soften(obj,edge)

def cross(name, a, d, mat):
    x,y,z = a
    u,v,w = d
    sheet(name,[(-x,y,z),(x,y,z),(u,v,w),(-u,v,w)],mat)

# Floor, wheel wells and rocker. Keep the dark liner behind the tire.
box('Floor',(0,.11,.391),(1.51,4.99,.268),void,.05)
box('Cabin core',(0,0,.791),(1.49,5.39,.63),void,.04)
box('Sill',(0,.15,.351),(1.91,2.59,.147),black,.022)
box('Undertray',(0,-2.40,.49),(1.73,.62,.24),black,.06)

def wheel(k,y):
    def disc(name,x,r,d,m,e=.003,n=80):
        cylinder(name,(k*x,y,.442),r,d,m,e,n)
    disc('All terrain',.886,.431,.282,rubber,.048)
    disc('Shoulder',.886,.406,.294,rubber,.025)
    disc('Bead',1.032,.303,.009,black)
    disc('Rim lip',1.038,.27,.011,alloy)
    disc('Barrel',1.044,.254,.006,void)
    def radial(name,count,profile,faces,mat):
        vs,fs=[],[]
        for i in range(count):
            a=i*2*pi/count
            base=len(vs)
            for x,r,t in profile:
                vs.append((k*x,y+r*cos(a)-t*sin(a),.442+r*sin(a)+t*cos(a)))
            fs.extend(tuple(base+j for j in f)[::k] for f in faces)
        return mesh(name,vs,fs,mat)
    for side in [-1,1]:
        for j in range(3):
            x=.886+side*(.014+.041*j)
            p=[(x+side*dx,r,t+dx*.45+side*.012*(j%2)) for r in [.423,.442-.004*j] for dx,t in [(-.018,-.017),(.018,-.017),(.018,.017),(-.018,.017)]]
            radial('Chevron tread',57,p,[(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],rubber)
    radial('Sidewall ribs',56,[(1.032,.352,-.01),(1.033,.405,.001),(1.029,.416,.019),(1.035,.365,.012)],[(0,1,2,3)],black)
    spoke=[(1.06,.066,-.031),(1.05,.219,-.084),(1.038,.344,-.064),(1.055,.365,0),(1.038,.344,.064),(1.05,.219,.084),(1.06,.066,.031),(1.078,.176,0)]
    radial('Seven folded blades',7,spoke,[(i,(i+1)%7,7) for i in range(7)],trim)
    radial('Blade inset',7,[(1.08,.169,-.008),(1.062,.32,-.021),(1.062,.32,.021),(1.08,.169,.008)],[(0,1,2,3)],black)
    disc('Hub',1.066,.099,.025,black,.003,7)
    disc('Cap',1.08,.063,.007,trim,.002,7)

# Straight shoulder and continuous triangular roofline.
def belt(y): return 1.216-.055*y
def roof(y): return 1.794-.132*(.41-y) if y<.41 else 1.794-.298*(y-.41)
def width(y,z): return .987-.292*(z-belt(y))
def top(y): return (width(y,roof(y)),y,roof(y))
for k in (-1,1):
    def side(name,pts,m,offset=0,upper=False):
        sheet(name,[(k*((width(y,z) if upper else .987+.067*(z-belt(y)))+offset),y,z) for y,z in pts][::k],m)
    def glass(name,pts,m,offset=.003): side(name,pts,m,offset,True)
    base=[(-2.803,.635)]
    for y in (rear,front):
        wheel(k,y)
        path=[(-.565,.393),(-.529,.692),(-.274,.991),(.274,.991),(.529,.692),(.565,.393)]
        inner=[(-.49,.375),(-.463,.651),(-.226,.891),(.226,.891),(.463,.651),(.49,.375)]
        base.extend([(y+u,z) for u,z in inner])
        for a,c,x,m in [(path,inner,1.032,black),(inner,inner,.76,void)]:
            for i in range(5):
                def pt(q,j,w): return (k*w,y+q[j][0],q[j][1])
                sheet('Arch', [pt(a,i,x),pt(a,i+1,x),pt(c,i+1,1.054),pt(c,i,1.054)],m)
                if a==path:
                    sheet('Flare shoulder',[pt(a,i,.919),pt(a,i+1,.919),pt(a,i+1,x),pt(a,i,x)],trim)
    base.extend([(2.809,.60),(2.809,belt(2.809)),(-2.803,belt(-2.803))])
    side('Lower doors',base,steel)
    glass('Sail and pillars',[(-2.803,belt(-2.803)),(2.809,belt(2.809)),(2.809,roof(2.809)),(.41,1.794),(-2.803,roof(-2.803))],facet,0)
    glass('Side daylight opening',[(-1.091,belt(-1.091)+.021),(2.196,belt(2.196)+.021),(.407,1.769),(-1.067,roof(-1.067)-.029)],black,.007)
    for a,d in [(-1.018,.012),(.072,2.034)]:
        g=[(a,belt(a)+.045),(d,belt(d)+.045),(d,roof(d)-.054)]
        if a<.41<d:g.append((.41,1.74))
        glass('Tinted window',g+[(a,roof(a)-.054)],windows,.014)
    for y,z in [(-1.084,.686),(.042,.407),(1.347,.742)]:
        side('Door gap',[(y-.007,z),(y+.007,z),(y+.007,belt(y)),(y-.007,belt(y))],black,.005)
    glass('Back door cut',[(-1.094,belt(-1.094)),(-1.08,belt(-1.08)),(-1.056,roof(-1.056)),(-1.069,roof(-1.069))],black,.012)
    side('Rocker accent',[(-1.13,.383),(1.42,.383),(1.42,.44),(-1.13,.44)],trim,.013)
    box('Mirror stem',(k*1.022,1.234,1.215),(.19,.085,.046),black)
    box('Mirror',(k*1.123,1.204,1.274),(.204,.156,.105),black,.032)
    box('Mirror glass',(k*1.123,1.125,1.274),(.17,.006,.07),alloy,.009)
    for y,d in [(-2.803,-1.05),(-1.05,.41),(.41,2.809)]:
        def rail(v,dx): return (k*(top(v)[0]-dx),v,roof(v)+.004)
        sheet('Rail',[rail(y,0),rail(d,0),rail(d,.095),rail(y,.095)],steel)
    box('Corner lamp',(k*.946,-2.804,1.273),(.088,.028,.114),reflector,.007)
    box('Reverse',(k*.947,-2.821,1.259),(.063,.006,.026),facet,.002)
    box('Rear step',(k*.731,-2.788,.536),(.548,.18,.157),black,.027)
    box('Reflex',(k*.699,-2.884,.55),(.193,.009,.029),reflector,.004)

def inset(y,depth=.009):return (top(y)[0]-.038,y,roof(y)-depth)
cross('Bed',inset(-2.803),inset(-1.05),cover)
for i in range(1,34):
    y=-2.8+i*.051
    cross('Slat',inset(y,.005),inset(y+.008,.005),black)
cross('Roof glass',inset(-1.05),inset(.41),windows)
cross('Roof beam',inset(-1.05,0),inset(-.988,0),trim)
cross('Windshield',inset(.41),inset(2.19),windows)
cross('Frunk',inset(2.19),inset(2.809),steel)
cross('Front',(.95,2.809,.59),top(2.809),steel)
box('Front bumper',(0,2.787,.514),(1.98,.11,.24),black)
box('Daylight strip',(0,2.817,1.04),(1.94,.021,.027),white)
cross('Tailgate',top(-2.803),(.938,-2.804,.641),steel)
box('Light housing',(0,-2.817,1.329),(1.984,.049,.099),void,.007)
box('Tail strip',(0,-2.845,1.343),(1.963,.014,.031),red,.005)
box('Tailgate lip',(0,-2.789,1.379),(1.976,.079,.021),trim,.004)
box('Camera',(0,-2.821,1.263),(.081,.038,.036),black,.008)
box('Step bumper',(0,-2.774,.561),(1.962,.179,.19),trim,.023)
box('Valance',(0,-2.747,.427),(1.764,.187,.143),black,.036)
box('Plate well',(0,-2.867,.552),(.449,.009,.205),void,.008)
box('Blank plate',(0,-2.874,.552),(.311,.008,.151),trim,.006)
box('Receiver',(0,-2.846,.374),(.108,.061,.092),void,.006)
s.world=b.data.worlds.new('Studio')
s.world.use_nodes=True
s.world.node_tree.nodes['Background'].inputs[0].default_value=(.41,.43,.48,1)
s.world.node_tree.nodes['Background'].inputs[1].default_value=.55

def aim(o, at):
    o.rotation_euler=(Vector(at)-o.location).to_track_quat('-Z','Y').to_euler()

for loc, power, size, depth in [((4,-5,7),740,6,3),((-4,-2,5),1050,4,2),((3.5,6,5.2),990,6,1.6),((7,2,2.5),170,6,2)]:
    b.ops.object.light_add(type='AREA',location=loc)
    o=b.context.object; aim(o,(0,0,1)); o.data.energy=power
    o.visible_glossy = abs(loc[0]) > 3
    o.data.shape='RECTANGLE'; o.data.size=size; o.data.size_y=depth
b.ops.object.camera_add()
s.camera=b.context.object
s.camera.location=(7.8,-9.4,3.96)
aim(s.camera,(0,-.12,.98))
s.camera.data.type="ORTHO"
s.camera.data.ortho_scale=6.55
s.render.engine='CYCLES'; s.cycles.samples=40; s.cycles.use_denoising=True
s.render.resolution_x=1860; s.render.resolution_y=1420; s.render.film_transparent=True
# Use independent compositions. The road angle is centered, with the nose pointing away.
views = {
    'CyberTruck': ((7.8,-9.4,3.96), 6.55),
    'CyberTruckRear': ((0,-12.8,3.02), 5.05),
}
if __name__ == '__main__' and '--save-model' in __import__('sys').argv:
    b.ops.wm.save_as_mainfile(filepath=str(Path('Cybertruck.blend').resolve()))
with TemporaryDirectory() as scratch:
    for name, (camera, span) in views.items():
        if '--rear-only' in __import__('sys').argv and name != 'CyberTruckRear':
            continue
        s.camera.location=camera; aim(s.camera,(0,-.12,.98))
        s.camera.data.type = 'PERSP' if name.endswith('Rear') else 'ORTHO'
        s.camera.data.ortho_scale=span; s.camera.data.lens=59
        s.render.filepath=str(Path(scratch)/(name+'.png'))
        b.ops.render.render(write_still=True)
        folder=Path('Binna/Assets.xcassets')/(name+'.imageset')
        folder.mkdir(exist_ok=True)
        subprocess.run(['magick',s.render.filepath,'-trim','+repage','-resize','1600x1600>',
                        str(folder/(name+'.png'))],check=True)
        (folder/'Contents.json').write_text(json.dumps({'images':[{'filename':name+'.png','idiom':'universal','scale':'1x'}],'info':{'version':1,'author':'xcode'}},indent=2)+'\n')
