"""Original Slipstream roadster. Run with Blender Python; outputs transparent artwork.

    python Tools/Speedster.py /tmp/speedster.png
    blender -b --python Tools/Speedster.py -- /tmp/speedster.png
"""
import math
import sys
import bpy as b
from mathutils import Vector

args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
output = args[0] if args else '/tmp/apex-speedster.png'
b.ops.wm.read_factory_settings(use_empty=True)
scene = b.context.scene


def material(name, color, roughness=.4, metallic=0, coat=0, emit=0):
    mat = b.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get('Principled BSDF')
    for key, value in {'Base Color': (*color, 1), 'Roughness': roughness,
                       'Metallic': metallic, 'Coat Weight': coat,
                       'Emission Color': (*color, 1), 'Emission Strength': emit}.items():
        bsdf.inputs[key].default_value = value
    return mat


paint = material('Sea-glass enamel', (.115, .415, .305), .27, .25, .48)
seam = material('Recessed panel gap', (.021, .063, .052), .69)
metal = material('Brushed nickel', (.59, .66, .62), .28, .76)
black = material('Anthracite', (.028, .034, .033), .36)
rubber = material('Tire rubber', (.022, .027, .025), .59)
leather = material('Saddle leather', (.48, .257, .112), .58)
piping = material('Leather welting', (.69, .406, .205), .6)
red = material('Ruby lenses', (.48, .021, .014), .24, .08, .4, .35)
redline = material('Tail lamp optics', (.85, .063, .036), .27, 0, .25, .47)
glass = material('Blue-gray windscreen', (.061, .152, .17), .22, .32, .65)
plate = material('Warm ivory plate', (.72, .68, .49), .55)


def finish(obj, name, mat):
    obj.name = name
    obj.data.materials.append(mat)
    return obj


def block(name, loc, size, mat, radius=.025, angle=0):
    b.ops.mesh.primitive_cube_add(size=1, location=loc)
    obj = finish(b.context.object, name, mat)
    obj.dimensions = size
    b.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.x = angle
    bevel = obj.modifiers.new('Rounded tool edges', 'BEVEL')
    bevel.width = radius
    bevel.segments = 6
    obj.modifiers.new('Panel normals', 'WEIGHTED_NORMAL')
    return obj


def tube(name, points, radius, mat):
    data = b.data.curves.new(name, 'CURVE')
    data.dimensions = '3D'
    spline = data.splines.new('POLY')
    spline.points.add(len(points) - 1)
    for handle, p in zip(spline.points, points):
        handle.co = (*p, 1)
    data.bevel_depth = radius
    data.bevel_resolution = 4
    obj = b.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    finish(obj, name, mat)


def wheel(name, loc):
    # Lathed tire profile, with a rounded shoulder rather than a beveled box.
    profile = [(-.166,.19),(-.192,.27),(-.182,.355),(-.145,.401),(-.104,.419),
               (.104,.419),(.145,.401),(.182,.355),(.192,.27),(.166,.19)]
    n = 72
    verts = [(loc[0]+x, loc[1]+r*math.sin(a*math.tau/n), loc[2]+r*math.cos(a*math.tau/n))
             for x,r in profile for a in range(n)]
    faces = [(j*n+i,j*n+(i+1)%n,((j+1)%len(profile))*n+(i+1)%n,((j+1)%len(profile))*n+i)
             for j in range(len(profile)) for i in range(n)]
    mesh(name, verts, faces, rubber)
    for offset in [-.075, -.025, .025, .075]:
        tube('Tread channel', [(loc[0]+offset, loc[1]+.418*math.sin(a*math.tau/72),
             loc[2]+.418*math.cos(a*math.tau/72)) for a in range(73)], .005, black)
    for sign in [-1,1]:
        b.ops.mesh.primitive_cylinder_add(vertices=64, radius=.213, depth=.036,
            location=(loc[0]+sign*.169,loc[1],loc[2]), rotation=(0,math.pi/2,0))
        finish(b.context.object, 'Nickel wheel face', metal)


def mesh(name, verts, faces, mat):
    data = b.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    obj = b.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    finish(obj, name, mat)
    for poly in data.polygons:
        poly.use_smooth = True
    return obj


# Coachwork loft: y, half-width, sill height, shoulder height, crown.
sections = [(-1.90,.72,.59,1.01,.025),(-1.86,.88,.52,1.10,.045),
            (-1.75,1.00,.49,1.16,.065),(-1.46,1.05,.49,1.17,.063),
            (-.88,1.045,.49,1.16,.046),(-.38,1.005,.49,1.13,.029),
            (.18,.993,.49,1.10,.026),(.79,1.015,.5,1.08,.048),
            (1.42,1.01,.52,1.07,.082),(1.74,.91,.54,1.004,.073),
            (1.87,.72,.59,.934,.048)]
verts = []
for y,w,bottom,shoulder,crown in sections:
    for a,h in [(0,1),(.45,.90),(.79,.57),(.95,.08),(1,-.30),(.89,-.85),(.74,-1),
                (-.74,-1),(-.89,-.85),(-1,-.30),(-.95,.08),(-.79,.57),(-.45,.90)]:
        verts.append((a*w, y, shoulder+h*(crown if h>=0 else shoulder-bottom)))
n = len(verts)//len(sections)
faces = [tuple(reversed(range(n)))] + [(j*n+i,(j+1)*n+i,(j+1)*n+(i+1)%n,j*n+(i+1)%n)
    for j in range(len(sections)-1) for i in range(n)] + [tuple(range(len(verts)-n,len(verts)))]
body = mesh('Hand-shaped rear haunches and deck', verts, faces, paint)
body.modifiers.new('Coachwork surfacing', 'SUBSURF').levels = 2
body.modifiers[-1].render_levels = 3

for side in [-1, 1]:
    for y in [-1.26, 1.16]:
        wheel('Touring tire', (side*.845,y,.425))
    block('Leather backrest', (side*.454,-.27,1.28), (.46,.25,.50), leather, .105, -.17)
    block('Leather headrest', (side*.454,-.28,1.53), (.275,.193,.18), leather, .072, -.13)
    for x in [-.106,.106]:
        tube('Seat welting', [(side*.454+x,-.406+.09*t,1.19+.31*t) for t in [0,.18,.36,.54,.72,.90,1]], .006, piping)
    for name, y, radius, depth, mat in [
        ('Lamp housing', -1.815, .131, .122, black),
        ('Polished bezel', -1.884, .126, .035, metal),
        ('Ruby lens', -1.913, .108, .043, red),
        ('Optic core', -1.938, .056, .012, redline)]:
        b.ops.mesh.primitive_cylinder_add(vertices=64, radius=radius, depth=depth,
            location=(side*.72,y,.944), rotation=(math.pi/2,0,0))
        lamp = finish(b.context.object, name, mat)
        bevel = lamp.modifiers.new('Lens edge', 'BEVEL')
        bevel.width, bevel.segments = min(.012, depth*.45), 5
        lamp.modifiers.new('Lens normals', 'WEIGHTED_NORMAL')
    b.ops.mesh.primitive_torus_add(major_radius=.085, minor_radius=.009,
        location=(side*.72,-1.936,.944), rotation=(math.pi/2,0,0))
    finish(b.context.object, 'Optical ring', redline)
    block('Lower reflector', (side*.756,-1.80,.676), (.1,.052,.025), red, .011)
    block('Rubber overrider', (side*.47,-1.916,.692), (.104,.083,.166), black, .031)
    block('Oval exhaust surround', (side*.55,-1.79,.468), (.25,.23,.094), metal, .04)
    block('Recessed tailpipe', (side*.55,-1.907,.468), (.182,.008,.053), black, .023)

bumper = [(-.98,-1.66,.667),(-.84,-1.80,.663),(-.62,-1.895,.659),(-.30,-1.932,.656),
          (0,-1.94,.655),(.30,-1.932,.656),(.62,-1.895,.659),(.84,-1.80,.663),(.98,-1.66,.667)]
tube('Wraparound nickel bumper', bumper, .047, metal)
tube('Fine rubber bumper insert', [(x,y-.032,z+.004) for x,y,z in bumper], .019, black)
block('Number plate frame', (0,-1.887,.819), (.405,.046,.127), black, .025)
block('Ivory plate', (0,-1.913,.82), (.366,.013,.095), plate, .012)
block('Boot latch', (0,-1.909,.982), (.079,.026,.023), metal, .01)
block('Deck badge', (0,-1.669,1.184), (.13,.044,.013), metal, .005)

# Inlaid grilles pick up grazing light on each side of the rear deck.
for side in [-1,1]:
    for k in range(4):
        y = -1.276 + k*.043
        block('Deck cooling louver', (side*.29,y,1.224), (.22,.016,.026), seam, .005)

# Padded tonneau around the seat backs.
block('Cockpit recess', (0,-.11,1.184), (1.60,.91,.094), black, .046)
block('Saddle trim', (0,-.56,1.215), (1.5,.06,.047), leather, .022)
# A curved, framed screen.
for z in [1.23, 1.63]:
    tube('Windscreen frame', [(i*.055,.53+.10*(1-(i/15)**2)-(z-1.23)*.44,z+.022*(1-(i/15)**2))
                             for i in range(-15,16)], .024, metal)
for x in [-.825,.825]:
    tube('Windscreen side pillar', [(x,.53,1.23),(x,.354,1.63)], .026, metal)
verts = [(i*.055,.53+.10*(1-(i/15)**2)-(z-1.23)*.44,z+.022*(1-(i/15)**2))
         for z in [1.23,1.63] for i in range(-15,16)]
mesh('Curved windscreen', verts, [(i,i+1,i+32,i+31) for i in range(30)], glass)

# Wide, soft key, a rim strip and fill keep the miniature readable on a black UI.
scene.world = b.data.worlds.new('Studio')
scene.world.use_nodes = True
scene.world.node_tree.nodes.get('Background').inputs['Color'].default_value = (.35,.39,.43,1)
scene.world.node_tree.nodes.get('Background').inputs['Strength'].default_value = .45

def aim(obj, at):
    obj.rotation_euler = (Vector(at) - obj.location).to_track_quat('-Z', 'Y').to_euler()

for loc, power, size, color in [((-3,-4,5),475,4.0,(.89,.95,1)),
                                ((3,-1,3.4),225,2.4,(1,.86,.70)),
                                ((0,2.5,5),510,2.8,(.78,.89,1))]:
    b.ops.object.light_add(type='AREA', location=loc)
    light = b.context.object
    light.data.energy, light.data.size, light.data.color = power, size, color
    aim(light, (0,0,1))
b.ops.object.camera_add(location=(0,-9.7,3.33))
scene.camera = b.context.object
scene.camera.data.lens = 76
aim(scene.camera, (0,0,1.0))
scene.render.engine = 'CYCLES'
scene.cycles.samples = 28
scene.cycles.use_denoising = True
scene.render.film_transparent = True
scene.render.resolution_x = scene.render.resolution_y = 900
scene.render.filepath = output
b.ops.render.render(write_still=True)
