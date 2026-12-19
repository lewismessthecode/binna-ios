"""Generate Apex's Cybertruck illustration with Blender Python 4.3 and ImageMagick.
Run from the project root. No external geometry or textures are used.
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

steel = material('Satin stainless', (.56,.58,.61), .78, .34)
facet = material('Lower steel', (.39,.41,.44), .71, .40)
black = material('Wheel cladding', (.019,.023,.028), .04)
rubber = material('Rubber', (.021,.022,.024), rough=.75)
windows = material('Smoked glass', (.027,.034,.043), .39, .14)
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

def skin(name, profile, mat):
    verts = [(sign*x,y,z) for sign in (1,-1) for x,y,z in profile]
    n = len(profile)
    return mesh(name, verts, [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)] + [tuple(range(n-1,-1,-1)),tuple(range(n,n*2))], mat)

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

soften(skin('Lower body', [(1.00,-2.83,.60),(1.06,2.78,.62),(1.03,2.83,1.05),(1.09,-2.86,1.02)], facet),.045)
# Separate flat panels, with open wheel arch cutouts built into the side outline.
for sign in (1,-1):
    def side(name, points, mat, offset=0):
        vertices=[(sign*(x+offset),y,z) for x,y,z in points]
        # Consistent normals on both sides.
        mesh(name,vertices,[tuple(range(len(vertices)))[::sign]],mat)
    base = [(-2.91,.77),(-2.25,.70),(-2.10,1.03),(-1.93,1.16),(-1.39,1.16),(-1.22,1.01),(-1.08,.70),(1.04,.70),(1.17,1.02),(1.37,1.16),(1.94,1.16),(2.13,1.01),(2.24,.72),(2.89,.79)]
    shoulder = [(2.84,1.27),(1.46,1.47),(.40,1.56),(-2.86,1.38)]
    side('Stainless door and fender',[(1.08,y,z) for y,z in base+shoulder],steel)
    for y in [-1.65,1.67]:
        side('Hexagonal wheel flare',[(1.085,y+dy,z) for dy,z in [(-.59,.70),(-.51,1.03),(-.34,1.19),(.33,1.19),(.54,1.02),(.59,.70),(.45,.71),(.38,.96),(.24,1.07),(-.27,1.07),(-.39,.96),(-.47,.71)]],black)
        cylinder('Tire', (sign*.94,y,.43),.43,.33,rubber,.065)
        cylinder('Dark alloy', (sign*1.111,y,.43),.277,.022,black,.009)
        cylinder('Faceted aero hub', (sign*1.127,y,.43),.223,.027,facet,.012,7)
        cylinder('Center cap', (sign*1.148,y,.43),.106,.021,black,.009,7)
    side('Window opening',[(1.08,-1.14,1.48),(.89,.49,1.976),(.87,.78,1.91),(1.08,1.93,1.43)], windows,.003)
    side('Sail panel',[(1.08,-2.86,1.38),(1.08,-1.14,1.48),(.89,.49,1.976),(.916,-.50,1.76)], steel,.004)
    side('Door pillar',[(1.08,-.10,1.52),(.90,.08,1.85),(.90,.15,1.875),(1.08,-.03,1.526)],black,.005)
    for y,z in [(.15,1.47),(-.74,1.43)]:
        box('Flush handle',(sign*1.083,y,z),(.013,.18,.027),black,.004)
    box('Mirror',(sign*1.155,1.38,1.50),(.23,.19,.098),black,.035)

def panel(name, a, ya, za, d, yd, zd, mat):
    mesh(name,[(-a,ya,za),(a,ya,za),(d,yd,zd),(-d,yd,zd)],[(0,1,2,3)],mat)

panel('Hood',1.08,2.84,1.27,1.08,1.93,1.43,steel)
panel('Windshield',1.08,1.93,1.43,.87,.78,1.91,windows)
panel('Glass roof',.87,.78,1.91,.89,.49,1.976,windows)
panel('Roof ridge',.89,.49,1.976,.90,.32,1.924,steel)
panel('Tonneau cover',.90,.32,1.924,1.04,-2.86,1.38,cover)
for i in range(1,26):
    t=i/26
    rib = box('Tonneau rib',(0,.32-3.18*t,1.924-.544*t+.004),(1.8+.28*t,.014,.01),black,.002)
    rib.rotation_euler.x=.17
panel('Tailgate',1.08,-2.86,1.38,1.08,-2.91,.77,steel)
box('Rear bumper',(0,-2.89,.62),(2.17,.26,.26),black,.045)
box('Rear light bar',(0,-2.882,1.30),(2.13,.031,.043),red,.009)
box('Rear trim',(0,-2.915,1.245),(2.10,.024,.038),black,.007)
box('Front bumper',(0,2.81,.82),(2.14,.24,.30),black,.045)
box('Front light bar',(0,2.846,1.25),(2.13,.034,.041),white,.008)

s.world=b.data.worlds.new('Studio')
s.world.use_nodes=True
s.world.node_tree.nodes['Background'].inputs[0].default_value=(.41,.43,.48,1)
s.world.node_tree.nodes['Background'].inputs[1].default_value=.55

def aim(o, at):
    o.rotation_euler=(Vector(at)-o.location).to_track_quat('-Z','Y').to_euler()

for loc, power, size, depth in [((4,-5,7),1550,6,3),((-4,-2,5),1050,4,2),((3.5,6,5.2),1850,6,1.6),((7,2,2.5),500,6,2)]:
    b.ops.object.light_add(type='AREA',location=loc)
    o=b.context.object; aim(o,(0,0,1)); o.data.energy=power
    o.data.shape='RECTANGLE'; o.data.size=size; o.data.size_y=depth
b.ops.object.camera_add()
s.camera=b.context.object
s.render.engine='CYCLES'; s.cycles.samples=24; s.cycles.use_denoising=True
s.render.resolution_x=1100; s.render.resolution_y=840; s.render.film_transparent=True
# Use independent compositions. The road angle is centered, with the nose pointing away.
views = {
    'CyberTruck': ((6.4,-9.4,4.35), 6.55),
    'CyberTruckRear': ((0,-11.5,4.25), 5.05),
}
with TemporaryDirectory() as scratch:
    for name, (camera, span) in views.items():
        s.camera.location=camera; aim(s.camera,(0,-.12,.98))
        s.camera.data.type = 'PERSP' if name.endswith('Rear') else 'ORTHO'
        s.camera.data.ortho_scale=span; s.camera.data.lens=78
        s.render.filepath=str(Path(scratch)/(name+'.png'))
        b.ops.render.render(write_still=True)
        folder=Path('Apex/Assets.xcassets')/(name+'.imageset')
        folder.mkdir(exist_ok=True)
        subprocess.run(['magick',s.render.filepath,'-trim','+repage','-resize','960x960>',
                        str(folder/(name+'.png'))],check=True)
        (folder/'Contents.json').write_text(json.dumps({'images':[{'filename':name+'.png','idiom':'universal','scale':'1x'}],'info':{'version':1,'author':'xcode'}},indent=2)+'\n')
