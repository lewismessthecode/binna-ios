"""Build a 72-view, badge-free Porsche 930 Slipstream orbit and road projection.

Run from the repository root with Blender 4.3+ and ImageMagick installed:
  blender --background --python Tools/Slipstream930.py -- /path/to/930.glb

The car remains a transparent sprite. A four-corner road projection is emitted
for each matching camera so the live SwiftUI rainbow can follow the same orbit.
"""

from __future__ import annotations

import json
import math
import subprocess
import sys
from pathlib import Path

import bpy as b
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector

FRAME_COUNT = 72
WIDTH, HEIGHT = 360, 400
PIXEL_SCALE = 2
ASSET_ROOT = Path("Apex/Assets.xcassets")
OUTPUT = Path("Apex/SlipstreamOrbit930.json")

args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
if len(args) != 1:
    raise SystemExit("usage: blender --background --python Tools/Slipstream930.py -- /path/to/930.glb")
source = Path(args[0]).resolve(strict=True)

b.ops.wm.read_factory_settings(use_empty=True)
b.ops.import_scene.gltf(filepath=str(source))
scene = b.context.scene

# The source model labels removable logo/decal surfaces by material. Its
# separate 4 cm chrome rear badge is Object_107 in this credited GLB.
for obj in scene.objects:
    if obj.type == "MESH" and (
        obj.name == "Object_107"
        or (obj.active_material and obj.active_material.name in {"material_0", "930_stickers"})
    ):
        obj.hide_render = True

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

for name, color, roughness in [
    ("paint", (0.64, 0.008, 0.038, 1), 0.22),
    ("plate", (0.035, 0.04, 0.05, 1), 0.5),
]:
    material = b.data.materials.get(name)
    if material is None:
        continue
    material.use_nodes = True
    nodes = material.node_tree.nodes
    nodes.clear()
    shader = nodes.new("ShaderNodeBsdfPrincipled")
    shader.inputs["Base Color"].default_value = color
    shader.inputs["Roughness"].default_value = roughness
    if name == "paint":
        shader.inputs["Metallic"].default_value = 0.37
        shader.inputs["Coat Weight"].default_value = 0.48
        shader.inputs["Coat Roughness"].default_value = 0.19
    material.node_tree.links.new(
        shader.outputs["BSDF"], nodes.new("ShaderNodeOutputMaterial").inputs["Surface"]
    )

scene.world = b.data.worlds.new("Slipstream midnight softbox")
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
# Camera-matched projection values are expressed in logical points, not pixels.
scene.render.resolution_x = WIDTH * PIXEL_SCALE
scene.render.resolution_y = HEIGHT * PIXEL_SCALE
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.film_transparent = True

# World-space road edges run from just behind the car toward its nose and far
# into the distance. They are projected using the exact matching car camera.
road_half_width = 1.55 * unit
road_near_y = 3.2 * unit
road_far_y = -3.2 * unit
road_z = low.z + 0.016 * unit
road_corners = {
    "nearLeft": Vector((-road_half_width, road_near_y, road_z)),
    "nearRight": Vector((road_half_width, road_near_y, road_z)),
    "farRight": Vector((road_half_width, road_far_y, road_z)),
    "farLeft": Vector((-road_half_width, road_far_y, road_z)),
}

frames = []
with subprocess.Popen(["magick", "-version"], stdout=subprocess.DEVNULL) as probe:
    if probe.wait() != 0:
        raise SystemExit("ImageMagick (magick) is required")

for index in range(FRAME_COUNT):
    angle = math.tau * index / FRAME_COUNT + math.pi
    camera.location = center + Vector((8.5 * math.sin(angle), 8.5 * math.cos(angle), 2.1)) * unit
    aim(camera, center + Vector((0, 0, 0.75)) * unit)
    b.context.view_layer.update()
    scene.render.filepath = "/tmp/apex-slipstream-930-orbit.png"
    b.ops.render.render(write_still=True)

    frame_name = f"Slipstream930-{index:02d}"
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

    projected = {}
    for key, point in road_corners.items():
        uv = world_to_camera_view(scene, camera, point)
        projected[key] = [round(max(0.0, min(1.0, uv.x)), 6), round(max(0.0, min(1.0, 1 - uv.y)), 6)]
    frames.append(projected)

OUTPUT.write_text(
    json.dumps({"defaultIndex": 36, "frames": frames}, indent=2) + "\n"
)
print(f"Rendered {FRAME_COUNT} frames to {ASSET_ROOT}; projection data: {OUTPUT}")
