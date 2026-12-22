"""Build 72-view Slipstream car orbits and matching tire contact outlines.

Run from the repository root with Blender 4.3+ and ImageMagick installed:
  blender --background --python Tools/SlipstreamOrbit.py -- 930 /path/to/930.glb
  blender --background --python Tools/SlipstreamOrbit.py -- Countach /path/to/countach.glb

The cars remain transparent 2x sprites. Each angle gets a measured ground
contact outline so SwiftUI can rotate the live rainbow with the vehicle.
"""

from __future__ import annotations

import json
import math
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path

import bpy as b
from mathutils import Matrix, Vector

FRAME_COUNT = 72
WIDTH, HEIGHT = 360, 400
PIXEL_SCALE = 2
ASSET_ROOT = Path("Apex/Assets.xcassets")


@dataclass(frozen=True)
class Vehicle:
    slug: str
    paint_material: str
    paint_color: tuple[float, float, float, float]
    default_index: int
    remove_objects: frozenset[str] = frozenset()
    sticker_materials: frozenset[str] = frozenset()
    normalize_length: float | None = None
    camera_side: int = -1
    camera_distance: float = 8.5
    camera_height: float = 2.1
    target_height: float = 0.75


VEHICLES = {
    "930": Vehicle(
        slug="930",
        paint_material="paint",
        paint_color=(0.64, 0.008, 0.038, 1),
        default_index=36,
        remove_objects=frozenset({"Object_107"}),
        sticker_materials=frozenset({"material_0", "930_stickers"}),
    ),
    "Countach": Vehicle(
        slug="Countach",
        paint_material="CARO",
        paint_color=(0.92, 0.012, 0.31, 1),
        default_index=0,
        normalize_length=4.5,
        camera_distance=12.5,
        camera_height=2.25,
        target_height=0.8,
    ),
}

args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
if len(args) != 2 or args[0] not in VEHICLES:
    raise SystemExit(
        "usage: blender --background --python Tools/SlipstreamOrbit.py -- "
        "930|Countach /path/to/model.glb"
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

scene.world = b.data.worlds.new(f"Slipstream {vehicle.slug} midnight softbox")
scene.world.color = (0.1, 0.12, 0.16)


def aim(obj, target: Vector) -> None:
    obj.rotation_euler = (target - obj.location).to_track_quat("-Z", "Y").to_euler()


for position, power, width, height in [
    ((4, -3, 6), 950, 6, 2),
    ((-4, 1, 4), 680, 5, 2),
    ((-2.2, 5, 3.1), 650, 5, 1.1),
]:
    b.ops.object.light_add(type="AREA")
    light = b.context.object
    light.location = center + Vector(position) * unit
    aim(light, center + Vector((0, 0, 0.8 * unit)))
    light.data.energy = power * unit**2
    light.data.shape = "RECTANGLE"
    light.data.size = width * unit
    light.data.size_y = height * unit

b.ops.object.camera_add()
camera = b.context.object
scene.camera = camera
camera.data.lens = 60
camera.data.clip_start = 0.01 * unit
camera.data.clip_end = 200 * unit

scene.render.engine = "CYCLES"
scene.cycles.samples = 12
scene.cycles.use_denoising = True
scene.render.resolution_x = WIDTH * PIXEL_SCALE
scene.render.resolution_y = HEIGHT * PIXEL_SCALE
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.film_transparent = True

def footprint(path):
    alpha = subprocess.check_output(['magick', str(path), '-alpha', 'extract', '-depth', '8', 'gray:-'])
    width = WIDTH * PIXEL_SCALE
    bottom = [max((y for y, a in enumerate(alpha[x::width]) if a > 127), default=0) for x in range(width)]
    if bottom[0] or bottom[-1] or max(bottom) >= HEIGHT * PIXEL_SCALE - 1:
        raise ValueError(f'Clipped car in {path}')
    left = next(x for x, y in enumerate(bottom) if y)
    right = max(x for x, y in enumerate(bottom) if y)
    edge = [max(bottom[x:x+12]) for x in range(left, right+1, 12)]
    return dict(left=left, right=right, edge=edge)


frames = []
with subprocess.Popen(["magick", "-version"], stdout=subprocess.DEVNULL) as probe:
    if probe.wait() != 0:
        raise SystemExit("ImageMagick (magick) is required")

for index in range(FRAME_COUNT):
    angle = math.tau * index / FRAME_COUNT
    camera.location = center + Vector(
        (
            vehicle.camera_distance * math.sin(angle),
            vehicle.camera_side * vehicle.camera_distance * math.cos(angle),
            vehicle.camera_height,
        )
    ) * unit
    aim(camera, center + Vector((0, 0, vehicle.target_height)) * unit)
    b.context.view_layer.update()
    scene.render.filepath = f"/tmp/apex-slipstream-{vehicle.slug}-orbit.png"
    b.ops.render.render(write_still=True)

    frame_name = f"Slipstream{vehicle.slug}-{index:02d}"
    folder = ASSET_ROOT / f"{frame_name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        [
            "magick",
            scene.render.filepath,
            "-strip",
            str(folder / f"{frame_name}.png"),
        ],
        check=True,
    )
    (folder / "Contents.json").write_text(
        json.dumps(
            {
                "images": [{"filename": f"{frame_name}.png", "idiom": "universal", "scale": "2x"}],
                "info": {"author": "xcode", "version": 1},
            },
            indent=2,
        )
        + "\n"
    )

    frames.append(footprint(folder / f"{frame_name}.png"))

manifest = Path(f"Apex/SlipstreamOrbit{vehicle.slug}.json")
manifest.write_text(
    json.dumps({"defaultIndex": vehicle.default_index, "frames": frames}, indent=2) + "\n"
)
print(f"Rendered {FRAME_COUNT} frames to {ASSET_ROOT}; contact data: {manifest}")
