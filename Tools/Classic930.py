"""Render Karol Miklas's CC BY 4.0 930. See ThirdPartyNotices.txt for the source.

Run from the project root: python Tools/Classic930.py /path/to/930.glb
"""

from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

import bpy as b
from mathutils import Vector

b.ops.wm.read_factory_settings(use_empty=True)
b.ops.import_scene.gltf(filepath=str(Path(sys.argv[-1]).resolve(strict=True)))
s = b.context.scene

for obj in s.objects:
    if (
        obj.type == "MESH"
        and obj.active_material
        and obj.active_material.name in {"material_0", "930_stickers"}
    ):
        obj.hide_render = True

for name, color, roughness in [
    ("paint", (0.53, 0.014, 0.057, 1), 0.28),
    ("plate", (0.05, 0.05, 0.055, 1), 0.55),
]:
    mat = b.data.materials.get(name)
    if mat is None:
        continue
    nodes = mat.node_tree.nodes
    nodes.clear()
    shader = nodes.new("ShaderNodeBsdfPrincipled")
    shader.inputs["Base Color"].default_value = color
    shader.inputs["Roughness"].default_value = roughness
    if name == "paint":
        shader.inputs["Metallic"].default_value = 0.24
        shader.inputs["Coat Weight"].default_value = 0.41
    mat.node_tree.links.new(
        shader.outputs[0], nodes.new("ShaderNodeOutputMaterial").inputs[0]
    )

s.world = b.data.worlds.new("Garage")
s.world.color = (0.28, 0.32, 0.39)


def aim(obj, at):
    obj.rotation_euler = (Vector(at) - obj.location).to_track_quat("-Z", "Y").to_euler()


for pos, power, width, height in [
    ((4, -3, 6), 950, 6, 2),
    ((-4, 1, 4), 680, 5, 2),
    ((-2.2, 5, 3.1), 650, 5, 1.1),
]:
    b.ops.object.light_add(type="AREA", location=pos)
    o = b.context.object
    aim(o, (0, 0, 0.9))
    o.data.energy, o.data.shape = power, "RECTANGLE"
    o.data.size, o.data.size_y = width, height

b.ops.object.camera_add(location=(0, 14, 3.12))
s.camera = b.context.object
s.camera.data.lens = 73
aim(s.camera, (0, 0, 1.1))
s.render.engine = "CYCLES"
s.cycles.samples = 36
s.cycles.use_denoising = True
s.render.resolution_x, s.render.resolution_y = 1440, 1080
s.render.film_transparent = True
with TemporaryDirectory() as temp:
    s.render.filepath = str(Path(temp) / "930.png")
    b.ops.render.render(write_still=True)
    folder = Path("Binna/Assets.xcassets/Classic930.imageset")
    folder.mkdir(exist_ok=True)
    subprocess.run(
        [
            "magick",
            s.render.filepath,
            "-trim",
            "+repage",
            "-resize",
            "940x940>",
            str(folder / "Classic930.png"),
        ],
        check=True,
    )
    (folder / "Contents.json").write_text("""{
  "images" : [{ "filename" : "Classic930.png", "idiom" : "universal" }],
  "info" : { "author" : "xcode", "version" : 1 }
}
""")
