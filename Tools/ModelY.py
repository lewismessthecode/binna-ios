"""Render the CC BY 4.0 Model Y. Source and download are in ThirdPartyNotices.txt.

Run from the project root: python Tools/ModelY.py /path/to/model-y.glb
"""

from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess
import sys

import bpy as b
from mathutils import Matrix, Vector

b.ops.wm.read_factory_settings(use_empty=True)
b.ops.import_scene.gltf(filepath=str(Path(sys.argv[-1]).resolve(strict=True)))
s = b.context.scene
for obj in s.objects:
    if obj.parent is None:
        obj.matrix_world = Matrix.Scale(3.6, 4) @ obj.matrix_world

for name, color, rough, metal, coat in [
    ("body", (0.031, 0.16, 0.41, 1), 0.27, 0.49, 0.37),
    ("glass_body", (0.011, 0.027, 0.042, 1), 0.36, 0.035, 0.0),
    ("glass_lights", (0.33, 0.008, 0.017, 1), 0.29, 0.14, 0.18),
    ("chrome_rear_lights", (0.18, 0.007, 0.012, 1), 0.33, 0.19, 0.15),
]:
    material = b.data.materials[name]
    nodes = material.node_tree.nodes
    nodes.clear()
    shader = nodes.new("ShaderNodeBsdfPrincipled")
    shader.inputs["Base Color"].default_value = color
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Metallic"].default_value = metal
    if name == "glass_body":
        shader.inputs["Specular IOR Level"].default_value = 0.065
    elif name == "glass_lights":
        shader.inputs["Emission Color"].default_value = (.68, .009, .018, 1)
        shader.inputs["Emission Strength"].default_value = .35
    shader.inputs["Coat Weight"].default_value = coat
    material.node_tree.links.new(
        shader.outputs[0], nodes.new("ShaderNodeOutputMaterial").inputs[0]
    )

s.world = b.data.worlds.new("Garage")
s.world.color = (0.27, 0.30, 0.35)
target = Vector((0, 0.44, 0.48))


def aim(obj):
    obj.rotation_euler = (target - obj.location).to_track_quat("-Z", "Y").to_euler()


for pos, power, width, height in [
    ((-3.7, 2, 4.2), 700, 5, 1.2),
    ((4, 0.3, 3.4), 570, 5, 1.4),
    ((0, -4, 4), 520, 4, 3),
    ((1, 6, 1), 105, 3, 2),
]:
    b.ops.object.light_add(type="AREA", location=pos)
    o = b.context.object
    aim(o)
    o.data.energy, o.data.shape = power, "RECTANGLE"
    o.data.size, o.data.size_y = width, height

b.ops.object.camera_add(location=(0, 11, 2.18))
s.camera = b.context.object
s.camera.data.lens = 73
aim(s.camera)
s.render.engine = "CYCLES"
s.cycles.samples = 32
s.cycles.use_denoising = True
s.render.resolution_x, s.render.resolution_y = 1400, 1000
s.render.film_transparent = True
with TemporaryDirectory() as tmp:
    s.render.filepath = str(Path(tmp) / "model-y.png")
    b.ops.render.render(write_still=True)
    folder = Path("Binna/Assets.xcassets/ModelY.imageset")
    folder.mkdir(exist_ok=True)
    subprocess.run(
        [
            "magick",
            s.render.filepath,
            "-trim",
            "+repage",
            "-resize",
            "900x900>",
            str(folder / "ModelY.png"),
        ],
        check=True,
    )
    (folder / "Contents.json").write_text(
        '{"images":[{"filename":"ModelY.png","idiom":"universal"}],"info":{"author":"xcode","version":1}}\n'
    )
