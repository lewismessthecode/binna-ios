"""Render the independent yellow 992 study credited in ThirdPartyNotices.txt.

From the project root: python Tools/Yellow911.py /path/to/992.glb
"""

import json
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
    if any(
        word in obj.name.lower()
        for word in (
            "crest",
            "lettering",
            "model designation",
            "plate legend",
            "side stripe",
            "side script",
            "side decal",
        )
    ):
        obj.hide_render = True
    if obj.name == "Rear wing adjustable flap":
        obj.data.materials[0] = b.data.materials["Clear coated carbon twill"]

for name, color, rough, metal, coat in [
    ("Racing yellow clearcoat", (0.82, 0.33, 0.005), 0.25, 0.15, 0.36),
    ("Smoked blue black glazing", (0.005, 0.009, 0.015), 0.26, 0.16, 0.12),
]:
    mat = b.data.materials[name]
    shader = mat.node_tree.nodes.get("Principled BSDF")
    for key, value in [
        ("Base Color", (*color, 1)),
        ("Roughness", rough),
        ("Metallic", metal),
        ("Coat Weight", coat),
        ("Coat Roughness", 0.23),
    ]:
        for link in list(shader.inputs[key].links):
            mat.node_tree.links.remove(link)
        shader.inputs[key].default_value = value

lamp = b.data.materials["Ruby red tail LEDs"].node_tree.nodes.get("Principled BSDF")
lamp.inputs["Emission Color"].default_value = (1, 0.013, 0.006, 1)
lamp.inputs["Emission Strength"].default_value = 1.8

s.world = b.data.worlds.new("Studio fill")
s.world.color = (0.23, 0.25, 0.3)
target = Vector((0, 0, 0.62))


def aim(obj):
    obj.rotation_euler = (target - obj.location).to_track_quat("-Z", "Y").to_euler()


for pos, power, w, h in [
    ((-3.5, -1.5, 4), 725, 6, 1.65),
    ((4, 1.7, 3.7), 560, 5, 1.7),
    ((0, -5, 2), 270, 4, 2),
    ((0, 5, 1.9), 115, 4, 2.2),
    ((-3.3, 4.4, 2.8), 290, 4, 0.65),
]:
    b.ops.object.light_add(type="AREA", location=pos)
    light = b.context.object
    aim(light)
    light.data.energy = power
    light.data.shape = "RECTANGLE"
    light.data.size = w
    light.data.size_y = h
    light.visible_glossy = pos[0] != 0

b.ops.object.camera_add()
s.camera = b.context.object
s.camera.data.lens = 66
s.render.engine = "CYCLES"
s.cycles.use_denoising = True
s.render.film_transparent = True
assets = Path("Binna/Assets.xcassets")


def write_asset(name, src, extension, *args):
    folder = assets / (name + ".imageset")
    folder.mkdir(exist_ok=True)
    filename = name + "." + extension
    subprocess.run(["magick", src, *args, str(folder / filename)], check=True)
    (folder / "Contents.json").write_text(
        json.dumps(
            {
                "images": [{"filename": filename, "idiom": "universal"}],
                "info": {"author": "xcode", "version": 1},
            },
            indent=2,
        )
        + "\n"
    )


with TemporaryDirectory() as tmp:
    s.render.filepath = tmp + "/view.png"
    s.camera.location = (0, 10.2, 2.17)
    aim(s.camera)
    s.cycles.samples = 32
    s.render.resolution_x, s.render.resolution_y = 1440, 1040
    b.ops.render.render(write_still=True)
    write_asset(
        "Yellow911", s.render.filepath, "png", "-trim", "+repage", "-resize", "950x950>"
    )
