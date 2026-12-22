"""blender -b -P Tools/RoadCollection.py -- Neon|Stratos|F40|M3|F1 source.glb
F40 uses scene.gltf with scene.bin alongside. Sources: ThirdPartyNotices.txt.
"""
import math
import sys
from pathlib import Path
import bpy
import bmesh
from mathutils import Matrix, Vector

slug, source = sys.argv[sys.argv.index('--')+1:]
turn = {'Stratos': -math.pi/2, 'Neon': 0,
        'F40': math.pi, 'M3': math.pi, 'F1': -math.pi/2}[slug]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(Path(source).resolve(strict=True)))
scene = bpy.context.scene


def bounds(points):
    axes = list(zip(*points))
    return [Vector(fn(axis) for axis in axes) for fn in (min,max)]


def islands(mesh):
    # Follow UV seams without welding split normals.
    edges = {}
    for face in mesh.faces:
        for v in face.verts:
            edges.setdefault(tuple(v.co), []).append(face)
    for face in mesh.faces:
        if face.tag:
            continue
        queue = [face]
        face.tag = True
        for f in queue:
            for v in f.verts:
                for other in edges.pop(tuple(v.co), ()):
                    if not other.tag:
                        other.tag = True
                        queue.append(other)
        yield queue


def group(obj, mid):
    mat = obj.active_material.name
    if slug == 'Stratos' and mat in ('tyre','mechanical'):
        for x, name in [(-104.64,'AxleFront'),(112.9,'AxleRear')]:
            if abs(mid.y)>60 and abs(mid.x-x)<3 and abs(mid.z-30.66)<3:
                return name
    if slug == 'Neon' and abs(mid.x)>102 and abs(abs(mid.y)-213)<4 and abs(mid.z+80)<3:
        return 'AxleFront' if mid.y>0 else 'AxleRear'
    if slug == 'F1':
        if obj.name.endswith('-wheel'):
            return 'AxleFront' if mid.x<1500 else 'AxleRear'
        if obj.name in ('chassis','left-sidepod','right-sidepod','engine-cover','rear-wing'):
            return 'Enamel'
    if slug == 'M3' and obj.name.lower().startswith(('wheel_rb','rays_te37','brakedisc','bolts','tire_cap','axle')):
        return 'AxleFront' if mid.y<0 else 'AxleRear'
    if slug == 'F40' and mat in ('Scene_-_Root.002','F40_Rrims','F40_Brake'):
        return 'AxleFront' if mid.y<0 else 'AxleRear'
    if mat in ('body','material'):
        return 'Enamel'
    if mat in ('glass','glass_window','glass_window_back','F40_Window','F40_Glass'):
        return 'Glazing'
    return 'Body'


def finish(mat, rgb, metal, rough):
    nodes = mat.node_tree.nodes
    nodes.clear()
    shader = nodes.new('ShaderNodeBsdfPrincipled')
    shader.inputs['Base Color'].default_value = (*rgb,1)
    shader.inputs['Metallic'].default_value = metal
    shader.inputs['Roughness'].default_value = rough
    mat.node_tree.links.new(shader.outputs[0],nodes.new('ShaderNodeOutputMaterial').inputs[0])


for mat in bpy.data.materials:
    key = mat.name.lower()
    if slug == 'F1':
        if 'wheel' in key:
            finish(mat,(.016,.018,.022),.05,.61)
        else:
            finish(mat,(.035,.042,.055),.48,.32)
    if slug not in ('F40','M3'):
        continue
    if slug == 'F40' and key == 'f40_headlights':
        # Closed, unlit fixed nose lenses: smoked neutral surface, not opaque white.
        finish(mat,(.115,.14,.16),.44,.17)
    elif slug == 'F40' and key == 'super_headlight':
        # The reflector should catch a highlight without making the entire lens glow.
        finish(mat,(.31,.34,.36),.67,.24)
    elif slug == 'F40' and key == 'f40_window.001':
        finish(mat,(.039,.049,.058),.30,.32)
    elif key in ('glass_light','light_inner','super_reverselight'):
        finish(mat,(.67,.71,.74),.38,.24)
    elif key in ('super_brakelight','red_light_glass','emission_back'):
        finish(mat,(.66,.005,.008),.17,.19)
    elif 'orange_glass' in key or key=='super_signal_l':
        finish(mat,(.94,.21,.004),.12,.25)
    elif key in ('wheel_rim','f40_rrims','f40_chrome'):
        finish(mat,(.46,.48,.51),.79,.26)
    elif key in ('rubber','scene_-_root.002','f40_gridd','f40_grid','f40_cockpit','f40_carbon','black_plastic'):
        finish(mat,(.012,.014,.018),.08,.57)
    elif key=='f40_glass.001':
        finish(mat,(.035,.045,.055),.46,.22)


groups = {}
for obj in list(scene.objects):
    if obj.type != 'MESH':
        continue
    mat = obj.active_material.name
    if slug == 'M3' and mat == 'asphalt':
        continue
    data = obj.data.copy()
    data.transform(obj.matrix_world)
    split = slug=='Neon' or (slug=='Stratos' and mat in ('tyre','mechanical')) or (slug=='F40' and mat in ('F40_Rrims','F40_Brake'))
    parts = {}
    if split:
        mesh = bmesh.new()
        mesh.from_mesh(data)
        mesh.faces.index_update()
        for faces in islands(mesh):
            lo,hi = bounds(v.co for f in faces for v in f.verts)
            parts.setdefault(group(obj,(lo+hi)/2),set()).update(f.index for f in faces)
    else:
        lo,hi = bounds(v.co for v in data.vertices)
        mid = (lo+hi)/2
        name = group(obj,mid)
        # Undo the posed steering around each hub, including the fixed calipers.
        if slug=='M3' and mid.y<0 and (name=='AxleFront' or mat=='wheel_caliper'):
            sign = 1 if mid.x>0 else -1
            pivot = Vector((sign*.777, -1.708-sign*.0315, .3745))
            target = Vector((sign*.777,-1.708,.3745))
            data.transform(Matrix.Translation(target) @ Matrix.Rotation(.229,4,'Z') @ Matrix.Translation(-pivot))
        parts[name] = None
    for name, indices in parts.items():
        result = data
        if split:
            result = data.copy()
            cut = mesh.copy()
            bmesh.ops.delete(cut,geom=[f for f in cut.faces if f.index not in indices],context='FACES')
            cut.to_mesh(result)
            cut.free()
        new = bpy.data.objects.new(name,result)
        scene.collection.objects.link(new)
        groups.setdefault(name,[]).append(new)
    if split:
        mesh.free()

bpy.ops.object.select_all(action='DESELECT')
lo,hi = bounds(v.co for objs in groups.values() for obj in objs for v in obj.data.vertices)
center = (lo+hi)/2
center.z = lo.z
length = 4.95 if slug=='F1' else 4.4
transform = Matrix.Rotation(turn,4,'Z') @ Matrix.Scale(length/max(hi-lo),4) @ Matrix.Translation(-center)
export = []
for name, objects in groups.items():
    for obj in objects:
        obj.data.transform(transform)
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects)>1:
        bpy.ops.object.join()
    obj = objects[0]
    obj.name = name
    obj.data.name = name+'_Geometry'
    if name.startswith('Axle'):
        bpy.ops.object.origin_set(type='ORIGIN_GEOMETRY',center='BOUNDS')
        print(name,obj.location,obj.dimensions)
        assert obj.dimensions.x > 1.4 and abs(obj.dimensions.y-obj.dimensions.z)<0.025
        assert abs(obj.location.z-obj.dimensions.z/2)<.025 and abs(obj.location.x)<.04
        assert obj.location.y * (1 if name=='AxleFront' else -1) > .9
    export.append(obj)
    obj.select_set(False)
assert {'AxleFront','AxleRear'} <= groups.keys()
for obj in export:
    obj.select_set(True)
bpy.ops.wm.usd_export(filepath=str(Path(f'Binna/Road{slug}.usdz').resolve()),selected_objects_only=True,
    export_animation=False,export_materials=True,convert_orientation=True,
    export_global_forward_selection='NEGATIVE_Z',export_global_up_selection='Y')
