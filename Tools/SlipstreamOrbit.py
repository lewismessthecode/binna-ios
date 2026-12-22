"""Run blender --background --python Tools/SlipstreamOrbit.py -- 930|Countach|Model3|Truck|Trueno source.glb"""
from __future__ import annotations

import math
import sys
from dataclasses import dataclass
from pathlib import Path

import bpy as b
from mathutils import Matrix, Vector

@dataclass(frozen=True)
class Vehicle:
    slug: str
    paint_material: str
    paint_color: tuple[float, float, float, float]
    remove_objects: frozenset[str] = frozenset()
    sticker_materials: frozenset[str] = frozenset()
    normalize_length: float | None = None


VEHICLES = {
    "Model3": Vehicle("Model3", "primary", (0.14, 0.17, 0.22, 1)),
    "Truck": Vehicle("Truck", "Base", (0.35, 0.38, 0.4, 1)),
    "Trueno": Vehicle("Trueno", "Primary", (0.84, 0.82, 0.78, 1)),
    "930": Vehicle(
        slug="930",
        paint_material="paint",
        paint_color=(0.64, 0.008, 0.038, 1),
        remove_objects=frozenset({"Object_107"}),
        sticker_materials=frozenset({"material_0", "930_stickers"}),
    ),
    "Countach": Vehicle(
        slug="Countach",
        paint_material="CARO",
        paint_color=(0.83, 0.85, 0.88, 1),
        normalize_length=4.5,
    ),
}

args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
if len(args) != 2 or args[0] not in VEHICLES:
    raise SystemExit(
        "usage: blender --background --python Tools/SlipstreamOrbit.py -- "
        "930|Countach|Model3|Truck|Trueno /path/to/model.glb"
    )
vehicle = VEHICLES[args[0]]
source = Path(args[1]).resolve(strict=True)

b.ops.wm.read_factory_settings(use_empty=True)
b.ops.import_scene.gltf(filepath=str(source))
scene = b.context.scene

for obj in scene.objects:
    if obj.type == "MESH" and (
        obj.name in vehicle.remove_objects
        or (obj.active_material and obj.active_material.name in vehicle.sticker_materials)
    ):
        obj.hide_render = True

# Normalize the low-poly Countach to a known length before measuring the orbit.
if vehicle.normalize_length:
    vertices = [
        obj.matrix_world @ Vector(corner)
        for obj in scene.objects
        if obj.type == "MESH"
        for corner in obj.bound_box
    ]
    low = Vector([min(point[axis] for point in vertices) for axis in range(3)])
    high = Vector([max(point[axis] for point in vertices) for axis in range(3)])
    scale = vehicle.normalize_length / (high.y - low.y)
    transform = Matrix.Scale(scale, 4) @ Matrix.Translation(
        (-(high.x + low.x) / 2, -(high.y + low.y) / 2, -low.z)
    )
    for obj in scene.objects:
        if obj.parent is None:
            obj.matrix_world = transform @ obj.matrix_world
    b.context.view_layer.update()

points = [
    obj.matrix_world @ Vector(corner)
    for obj in scene.objects
    if obj.type == "MESH"
    for corner in obj.bound_box
]
low = Vector([min(point[axis] for point in points) for axis in range(3)])
high = Vector([max(point[axis] for point in points) for axis in range(3)])
center = (low + high) / 2
unit = max(high - low) / 4.7

paint = b.data.materials.get(vehicle.paint_material)
if paint is None:
    raise SystemExit(f"required paint material {vehicle.paint_material!r} not found in {source}")
paint.use_nodes = True
nodes = paint.node_tree.nodes
nodes.clear()
shader = nodes.new("ShaderNodeBsdfPrincipled")
shader.inputs["Base Color"].default_value = vehicle.paint_color
shader.inputs["Metallic"].default_value = 0.38
shader.inputs["Roughness"].default_value = 0.21
shader.inputs["Coat Weight"].default_value = 0.48
shader.inputs["Coat Roughness"].default_value = 0.18
paint.node_tree.links.new(
    shader.outputs["BSDF"], nodes.new("ShaderNodeOutputMaterial").inputs["Surface"]
)

if vehicle.slug == "930":
    plate = b.data.materials.get("plate")
    if plate is not None:
        plate.use_nodes = True
        plate.node_tree.nodes.clear()
        plate_shader = plate.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
        plate_shader.inputs["Base Color"].default_value = (0.035, 0.04, 0.05, 1)
        plate_shader.inputs["Roughness"].default_value = 0.5
        plate.node_tree.links.new(
            plate_shader.outputs["BSDF"],
            plate.node_tree.nodes.new("ShaderNodeOutputMaterial").inputs["Surface"],
        )


# Flatten the source hierarchy. Both cars face +Y in Blender and -Z in RealityKit.
slug = vehicle.slug
for obj in scene.objects:
    if obj.type != 'MESH' or not obj.active_material:
        continue
    name = obj.active_material.name
    if slug == 'Model3':
        if 'platnomor' in obj.name.lower() or name.startswith('platnomor'):
            obj.hide_render = True
    if slug == 'Trueno' and name.startswith(('Interior', 'Steering', 'Seatbelt', 'LicensePlate')):
        obj.hide_render = True
    if slug == 'Truck' and name == 'TeslaBlack' and len(obj.data.vertices)>10000:
        obj.active_material = obj.active_material.copy()
        obj.active_material.name = 'TruckWheel' + obj.name
meshes = [obj for obj in scene.objects if obj.type == 'MESH' and not obj.hide_render]
for obj in list(scene.objects):
    if obj not in meshes:
        continue
    matrix = obj.matrix_world.copy()
    obj.parent = None
    obj.matrix_world = matrix
    obj.select_set(True)
for obj in list(scene.objects):
    if obj not in meshes:
        b.data.objects.remove(obj, do_unlink=True)
b.context.view_layer.objects.active = meshes[0]
b.ops.object.join()
car = b.context.object
b.ops.object.transform_apply(location=True, rotation=True, scale=True)
coords = [v.co.copy() for v in car.data.vertices]
lo = Vector([min(v[i] for v in coords) for i in range(3)])
hi = Vector([max(v[i] for v in coords) for i in range(3)])
origin = Vector(((lo.x + hi.x)/2, (lo.y + hi.y)/2, lo.z))
scale = (4.75 if slug == 'Truck' else 4.4) / max(hi.y - lo.y, hi.x - lo.x)
rotate = Matrix.Rotation(math.pi if slug in ('930', 'Trueno') else math.pi / 2 if slug == 'Truck' else 0, 4, 'Z')
car.data.transform(rotate @ Matrix.Scale(scale, 4) @ Matrix.Translation(-origin))
car.name = 'Body'
car.data.update()
# Keep paint separate so RealityKit can recolor only the exterior panels.
b.ops.object.mode_set(mode='EDIT')
b.ops.mesh.select_all(action='SELECT')
b.ops.mesh.separate(type='MATERIAL')
b.ops.object.mode_set(mode='OBJECT')
for part in list(scene.objects):
    mat = part.active_material
    if not mat: continue
    name = mat.name
    if (slug == 'Model3' and name in ('breaklight_l', 'right_rear_light', 'tembus_red.0')) or (slug == 'Trueno' and name in ('LampCovers', 'TailightFrame')):
        # A single source material covers lenses at both ends of the car.
        clear = mat.copy()
        clear.name = 'FrontLens_' + name
        clear.node_tree.nodes.clear()
        lens = clear.node_tree.nodes.new('ShaderNodeBsdfPrincipled')
        lens.inputs['Base Color'].default_value = (0.34, 0.42, 0.52, 1)
        lens.inputs['Metallic'].default_value = 0.55
        lens.inputs['Roughness'].default_value = 0.16
        clear.node_tree.links.new(lens.outputs[0], clear.node_tree.nodes.new('ShaderNodeOutputMaterial').inputs[0])
        part.data.materials.append(clear)
        for face in part.data.polygons:
            if face.center.y > 0:
                face.material_index = len(part.data.materials) - 1
        print('Lens', name, sum(f.material_index > 0 for f in part.data.polygons))
    if slug in ('Model3', 'Truck', 'Trueno'):
        key = name.lower()
        color, metal, rough = (0.017, 0.019, 0.024), 0.18, 0.43
        if key.startswith(('wheels.6','wheels.2','rimmaterial','brake_disc','aluminium','mirror')):
            color, metal, rough = (0.26,0.28,0.32), 0.8, 0.24
        elif 'rear_light' in key or 'rearlight' in key or 'breaklight' in key or key in ('tembus_red.0','tailightframe','lampcovers'):
            color, metal, rough = ((0.17,0.006,0.012) if slug == 'Model3' else (0.58,0.004,0.008)), 0.12, 0.24
        elif 'frontlight' in key or 'headlight' in key:
            color = (0.75,0.85,0.98)
        elif 'truckwheel' in key or key in ('tirematerial','wheels.3'):
            color, metal, rough = (0.009,0.009,0.012), 0.04, 0.67
        elif name == vehicle.paint_material:
            color = vehicle.paint_color[:3]
        mat.use_nodes = True
        mat.node_tree.nodes.clear()
        bs = mat.node_tree.nodes.new('ShaderNodeBsdfPrincipled')
        bs.inputs['Base Color'].default_value = (*color,1)
        bs.inputs['Metallic'].default_value = metal
        bs.inputs['Roughness'].default_value = rough
        mat.node_tree.links.new(bs.outputs[0],mat.node_tree.nodes.new('ShaderNodeOutputMaterial').inputs[0])
    if (name.startswith(('930_rim','930_tire','wheels.', 'TruckWheel')) or name in ('RimMaterial','TireMaterial','Brake_Disc') or (slug == 'Countach' and name in ('Material.012','Material.013','Material.014','Material.016','Material.017'))):
        b.ops.object.select_all(action='DESELECT')
        part.select_set(True)
        b.context.view_layer.objects.active = part
        b.ops.object.mode_set(mode='EDIT')
        b.ops.mesh.select_all(action='DESELECT')
        b.ops.object.mode_set(mode='OBJECT')
        for v in part.data.vertices:
            v.select = v.co.y > 0
        if any(v.select for v in part.data.vertices) and not all(v.select for v in part.data.vertices):
            b.ops.object.mode_set(mode='EDIT')
            b.ops.mesh.separate(type='SELECTED')
            b.ops.object.mode_set(mode='OBJECT')
        for p in b.context.selected_objects:
            p.name = 'AxleFront' if sum(v.co.y for v in p.data.vertices)>0 else 'AxleRear'
        if slug == 'Countach' and name == 'Material.012':
            mat.name = 'Alloy'
    elif slug == 'Countach' and name in ('Black','Material.001'):
        part.name = 'Trim'
    elif slug == 'Trueno' and name in ('Secondary','Trim1','Trim2'):
        part.name = 'Trim'
    elif slug == 'Truck' and name == 'Material.004':
        part.name = 'Glazing'
    elif slug == 'Model3' and name.startswith('primary'):
        part.name = 'Enamel_' + name
    elif mat and mat.name in {vehicle.paint_material, 'coat'}:
        part.name = 'Enamel_' + mat.name
    elif mat and mat.name.lower().startswith(('glass','windows')):
        part.name = 'Glazing'
b.ops.object.select_all(action='DESELECT')
for prefix in ('AxleFront','AxleRear'):
    wheels = [o for o in scene.objects if o.name.startswith(prefix)]
    if not wheels: raise ValueError(prefix)
    for o in wheels: o.select_set(True)
    b.context.view_layer.objects.active = wheels[0]
    if len(wheels)>1: b.ops.object.join()
    axle = b.context.object
    axle.name = prefix
    if slug == '930' and prefix == 'AxleFront':
        import numpy as np
        # The source wheels are steered. Align the tire's shortest principal axis with X.
        for sign in (-1, 1):
            side = [v for v in axle.data.vertices if v.co.x * sign > 0]
            pts = np.array([tuple(v.co) for v in side])
            normal = np.linalg.eigh(np.cov(pts.T))[1][:,0]
            rotation = Vector(normal).rotation_difference(Vector((1 if normal[0]>0 else -1,0,0)))
            aligned = np.array([tuple(rotation @ v.co) for v in side])
            center = (aligned.min(axis=0)+aligned.max(axis=0))/2
            for v, point in zip(side, aligned):
                v.co = point - center + np.array([sign*0.765,1.259,0.3224])
        axle.data.update()
    b.ops.object.origin_set(type='ORIGIN_GEOMETRY', center='BOUNDS')
    print(prefix, axle.location, axle.dimensions)
    axle.select_set(False)

# Details in normalized car coordinates (+Y forward, +Z up).
def finish(name, rgb, metallic=0.25, roughness=0.3):
    material = b.data.materials.new(name)
    material.diffuse_color = (*rgb, 1)
    material.use_nodes = True
    shader = material.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value = (*rgb, 1)
    shader.inputs['Metallic'].default_value = metallic
    shader.inputs['Roughness'].default_value = roughness
    return material


def box(name, pos, size, material, bevel=0.003):
    b.ops.mesh.primitive_cube_add(size=1, location=pos)
    obj = b.context.object
    obj.name = name
    obj.dimensions = size
    b.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material)
    edge = obj.modifiers.new('Rolled edges', 'BEVEL')
    edge.width = bevel
    edge.segments = 3
    b.ops.object.modifier_apply(modifier=edge.name)
    return obj


if slug == 'Countach':
    # Close the open underside between the axles and behind the side scoops.
    liner = finish('Undertray', (0.009,0.012,0.016), 0.12, 0.54)
    box('Floor', (0,-0.04,0.219), (1.74,1.85,0.085), liner)
    box('Tunnel', (0,0,0.23), (1.18,3.75,0.09), liner)
    box('Cockpit', (0,0.26,0.48), (1.54,1.34,0.42), liner)
    box("Engine bay", (0,-1.08,0.69), (1.64,1.26,0.065), liner)
    box("Intake backing", (0,-0.58,0.57), (1.53,0.43,0.38), liner)
    for part in scene.objects:
        if part.name.startswith('Glazing'):
            part.active_material = finish('Smoke', (0.009,0.018,0.031), 0.43, 0.15)

if slug == 'Truck':
    alloy = finish('Machined alloy', (0.32,0.35,0.39), 0.82, 0.24)
    charcoal = finish('Graphite', (0.035,0.043,0.055), 0.62, 0.32)
    rubber = finish('Bed liner', (0.012,0.014,0.019), 0.08, 0.54)
    ruby = finish('Rear blade', (0.9,0.006,0.002), 0.08, 0.16)
    box('Tail strip', (0,-2.376,1.102), (1.515,0.014,0.028), ruby)
    box('Tail cap', (0,-2.376,1.134), (1.545,0.012,0.026), rubber)
    for prefix in ('AxleFront','AxleRear'):
        axle = scene.objects[prefix]
        for sign in (-1,1):
            for x, radius, width, mat in [(0.882,0.238,0.014,charcoal),(0.898,0.062,0.012,alloy)]:
                b.ops.mesh.primitive_cylinder_add(vertices=48, radius=radius, depth=width, rotation=(0,math.pi/2,0))
                disc = b.context.object
                disc.parent = axle
                disc.location = (sign*x,0,0)
                disc.data.materials.append(mat)
            for i in range(7):
                a = i * math.tau / 7
                blade = box('Facet', (0,0,0), (0.009,0.156,0.048), alloy, 0.004)
                blade.parent = axle
                blade.location = (sign*0.894,0.143*math.cos(a),0.143*math.sin(a))
                blade.rotation_euler.x = a+0.16

if slug == 'Trueno':
    for part in scene.objects:
        part.data.name = part.name + '_Geometry'
        for layer in list(part.data.color_attributes):
            part.data.color_attributes.remove(layer)
        if part.name.startswith('Enamel'):
            part.active_material = finish('Ivory', (0.9,0.91,0.87), 0.15, 0.23)
    # Project the right-door lettering directly onto the original body panels.
    font = next(Path('/System/Library/Fonts').glob('*W6.ttc'))
    b.ops.object.text_add()
    label = b.context.object
    label.data.font = b.data.fonts.load(str(font))
    label.data.body = '藤原とうふ店（自家用）'
    label.data.align_x = label.data.align_y = 'CENTER'
    label.data.size = 0.106
    label.data.materials.append(finish('DoorInk', (0.004,0.004,0.005),0.01,0.6))
    b.ops.object.convert(target='MESH')
    body_panel = scene.objects['Enamel_Primary']
    for vert in label.data.vertices:
        y,z = vert.co.x+0.075,vert.co.y+0.672
        hit,pt,_,_ = body_panel.ray_cast(Vector((2,y,z)),Vector((-1,0,0)))
        vert.co = (pt.x+0.003 if hit else 0.854,y,z)
    label.data.update()
    lamp = finish('Ruby', (0.63,0.004,0.003), 0.08, 0.18)
    for sign in (-1,1):
        box('Rear lamp', (sign*0.525,-2.133,0.71), (0.42,0.012,0.078), lamp)

b.ops.object.select_all(action='SELECT')
b.ops.wm.usd_export(filepath=str(Path('Binna/Road' + vehicle.slug + '.usdz').resolve()),
    selected_objects_only=True, export_animation=False, export_materials=True,
    convert_orientation=True, export_global_forward_selection='NEGATIVE_Z', export_global_up_selection='Y')
