"""Run with Blender 4.3 Python and the unpacked Model 3 GLB credited in ThirdPartyNotices.txt."""

from math import sin, cos, tau
from pathlib import Path
import subprocess, sys, json
from tempfile import TemporaryDirectory
import bpy as b
from mathutils import Vector

b.ops.wm.read_factory_settings(use_empty=True)
b.ops.import_scene.gltf(filepath=str(Path(sys.argv[-1]).resolve(strict=True)))
s = b.context.scene
points = [
    o.matrix_world @ Vector(v)
    for o in s.objects
    if o.type == "MESH"
    for v in o.bound_box
]
low, high = [Vector([fn(axis) for axis in zip(*points)]) for fn in (min, max)]
center = (low + high) / 2
unit = max(high - low) / 4.7
for mat in b.data.materials:
    name = mat.name.lower()
    if name.startswith("primary"):
        color, metal, rough = (0.42, 0.47, 0.55), 0.44, 0.29
    elif name.startswith("glass"):
        color, metal, rough = (0.009, 0.017, 0.027), 0.035, 0.37
    else:
        continue
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    nodes.clear()
    shader = nodes.new("ShaderNodeBsdfPrincipled")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Specular IOR Level"].default_value = (
        0.055 if name.startswith("glass") else 0.28
    )
    if name.startswith("primary"):
        shader.inputs["Coat Weight"].default_value = 0.34
        shader.inputs["Coat Roughness"].default_value = 0.23
    mat.node_tree.links.new(
        shader.outputs[0], nodes.new("ShaderNodeOutputMaterial").inputs[0]
    )

s.world = b.data.worlds.new("Softbox")
s.world.color = (0.28, 0.32, 0.39)


def aim(obj, offset):
    obj.location = center + Vector(offset) * unit
    obj.rotation_euler = (center - obj.location).to_track_quat("-Z", "Y").to_euler()


for pos, watts, width, height in [
    ((4, 1, 3.2), 530, 6, 1.8),
    ((-4, -1, 3), 340, 6, 2.5),
    ((0, 4, 2), 185, 4, 2),
    ((0, -4, 2), 155, 4, 2),
]:
    b.ops.object.light_add(type="AREA")
    light = b.context.object
    aim(light, pos)
    light.visible_glossy = pos[0] != 0
    light.data.energy = watts * unit**2
    light.data.shape = "RECTANGLE"
    light.data.size = width * unit
    light.data.size_y = height * unit

b.ops.object.camera_add()
s.camera = b.context.object
cam = s.camera.data
cam.clip_start, cam.clip_end = 0.01 * unit, 100 * unit
cam.lens = 73
b.ops.mesh.primitive_plane_add(size=60 * unit, location=(center.x, center.y, low.z))
floor = b.context.object
floor.is_shadow_catcher = True
s.render.engine = "CYCLES"
s.cycles.samples = 8
s.cycles.use_denoising = True
s.render.film_transparent = True
s.render.resolution_x, s.render.resolution_y = 960, 600
s.render.image_settings.file_format = "PNG"
assets = Path("Binna/Assets.xcassets")
with TemporaryDirectory() as tmp:
    s.render.filepath = tmp + "/view.png"
    frames = () if "--rear-only" in sys.argv else range(72)
    for i in frames:
        angle = tau * i / 72
        aim(s.camera, (10.8 * sin(angle), 10.8 * cos(angle), 3.85))
        b.ops.render.render(write_still=True)
        name = f"Studio{i}"
        folder = assets / (name + ".imageset")
        folder.mkdir(exist_ok=True)
        subprocess.run(
            [
                "magick",
                s.render.filepath,
                "-background",
                "#242933",
                "-alpha",
                "remove",
                "-quality",
                "93",
                str(folder / (name + ".jpg")),
            ],
            check=True,
        )
        meta = {
            "images": [
                {"filename": name + ".jpg", "idiom": "universal", "scale": "1x"}
            ],
            "info": {"version": 1, "author": "xcode"},
        }
        (folder / "Contents.json").write_text(json.dumps(meta, indent=2) + "\n")
    floor.hide_render = True
    aim(s.camera, (0, -9, 1.67))
    cam.lens = 60
    s.cycles.samples = 28
    s.render.resolution_x, s.render.resolution_y = 1600, 1000
    b.ops.render.render(write_still=True)
    subprocess.run(
        [
            "magick",
            s.render.filepath,
            "-trim",
            "+repage",
            "-resize",
            "768x",
            str(assets / "Model3.imageset/Model3.png"),
        ],
        check=True,
    )
