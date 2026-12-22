"""Render credited classic car GLBs. Run with Blender Python from the root.

python Tools/ClassicGarage.py Countach /path/to/countach.glb
python Tools/ClassicGarage.py Stratos /path/to/stratos.glb
See ThirdPartyNotices.txt for sources and licenses.
"""

import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

import bpy as b
from mathutils import Matrix, Vector

kind, source = sys.argv[-2:]
settings = {
    "Countach": ("CARO", (0.72, 0.325, 0.017), 0, -1),
    "Stratos": ("bodywork", (0.022, 0.29, 0.183), 1.5707963268, 1),
}
paint, color, yaw, side = settings[kind]
b.ops.wm.read_factory_settings(use_empty=True)
b.ops.import_scene.gltf(filepath=str(Path(source).resolve(strict=True)))
s = b.context.scene

for obj in s.objects:
    if obj.parent is None:
        obj.matrix_world = Matrix.Rotation(yaw, 4, "Z") @ obj.matrix_world
b.context.view_layer.update()
vertices = [
    obj.matrix_world @ Vector(p)
    for obj in s.objects
    if obj.type == "MESH"
    for p in obj.bound_box
]
low, high = [Vector([fn(a) for a in zip(*vertices)]) for fn in (min, max)]
scale = 4.5 / (high.y - low.y)
transform = Matrix.Scale(scale, 4) @ Matrix.Translation(
    (-(high.x + low.x) / 2, -(high.y + low.y) / 2, -low.z)
)
for obj in s.objects:
    if obj.parent is None:
        obj.matrix_world = transform @ obj.matrix_world

mat = b.data.materials[paint]
shader = mat.node_tree.nodes.get("Principled BSDF")
for key, value in [
    ("Base Color", (*color, 1)),
    ("Roughness", 0.27),
    ("Metallic", 0.35),
    ("Coat Weight", 0.35),
    ("Coat Roughness", 0.25),
]:
    port = shader.inputs[key]
    for link in list(port.links):
        mat.node_tree.links.remove(link)
    port.default_value = value

s.world = b.data.worlds.new("Ambient fill")
s.world.color = (0.28, 0.32, 0.37)
target = Vector((0, 0, 0.66))


def aim(obj):
    obj.rotation_euler = (target - obj.location).to_track_quat("-Z", "Y").to_euler()


for loc, power, w, h in [
    ((-3.5, 2 * side, 4.4), 780, 5, 1.1),
    ((4, -1, 4), 380, 5, 1.8),
    ((0, 5 * side, 2.2), 110, 5, 3),
    ((0, -4 * side, 3), 470, 5, 2),
]:
    b.ops.object.light_add(type="AREA", location=loc)
    light = b.context.object
    aim(light)
    light.data.energy, light.data.shape = power, "RECTANGLE"
    light.data.size, light.data.size_y = w, h

b.ops.object.camera_add(location=(0, 10.8 * side, 2.36))
s.camera = b.context.object
s.camera.data.lens = 68
aim(s.camera)
s.render.engine = "CYCLES"
s.cycles.samples = 32
s.cycles.use_denoising = True
s.render.resolution_x, s.render.resolution_y = 1460, 1060
s.render.film_transparent = True

with TemporaryDirectory() as tmp:
    s.render.filepath = str(Path(tmp) / "road.png")
    b.ops.render.render(write_still=True)
    folder = Path("Binna/Assets.xcassets") / (kind + ".imageset")
    folder.mkdir(exist_ok=True)
    subprocess.run(
        [
            "magick",
            s.render.filepath,
            "-trim",
            "+repage",
            "-resize",
            "940x940>",
            str(folder / (kind + ".png")),
        ],
        check=True,
    )
    (folder / "Contents.json").write_text(
        json.dumps(
            {
                "images": [{"filename": kind + ".png", "idiom": "universal"}],
                "info": {"author": "xcode", "version": 1},
            },
            indent=2,
        )
        + "\n"
    )
