"""Rear-view studio miniatures. Run with Blender Python from the project root."""

from math import sin, cos, tau, pi
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess
import bpy as b
from mathutils import Vector


def material(name, rgb, rough=0.36, metal=0.25, emit=0):
    m = b.data.materials.new(name)
    m.use_nodes = True
    shader = m.node_tree.nodes["Principled BSDF"]
    for key, value in [
        ("Base Color", (*rgb, 1)),
        ("Metallic", metal),
        ("Roughness", rough),
        ("Emission Color", (*rgb, 1)),
        ("Emission Strength", emit),
    ]:
        shader.inputs[key].default_value = value
    return m


def finish(mat, r):
    o = b.context.object
    o.data.materials.append(mat)
    if r:
        bevel = o.modifiers.new("Machined edges", "BEVEL")
        bevel.width = r
        bevel.segments = 5
        o.modifiers.new("Normals", "WEIGHTED_NORMAL")
    return o


def block(x, y, z, w, d, h, mat, r=0.018):
    b.ops.mesh.primitive_cube_add(size=1, location=(x, y, z))
    b.context.object.dimensions = (w, d, h)
    b.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(mat, r)


def disk(x, y, z, r, d, mat, axis=pi / 2):
    b.ops.mesh.primitive_cylinder_add(
        vertices=72, radius=r, depth=d, location=(x, y, z), rotation=(axis, 0, 0)
    )
    return finish(mat, min(0.014, d * 0.24))


def rail(points, depth, mat):
    curve = b.data.curves.new("Trim", "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = depth
    curve.bevel_resolution = 4
    path = curve.splines.new("POLY")
    path.points.add(len(points) - 1)
    for p, xyz in zip(path.points, points):
        p.co = (*xyz, 1)
    obj = b.data.objects.new("Trim", curve)
    b.context.collection.objects.link(obj)
    curve.materials.append(mat)


def tire(x, y, z, r, w):
    for i in range(5):
        b.ops.mesh.primitive_cylinder_add(
            vertices=96,
            radius=r - (0.012 if i in (0, 4) else 0),
            depth=w * 0.194,
            location=(x + (i - 2) * w * 0.2, y, z),
            rotation=(0, pi / 2, 0),
        )
        finish(rubber, 0.009)
    for i in range(24):
        a = i * tau / 24
        for sign in (-1, 1):
            o = block(
                x + sign * w * 0.25,
                y - r * cos(a),
                z + r * sin(a),
                w * 0.43,
                0.009,
                0.023,
                rubber,
                0.004,
            )
            o.rotation_euler = (-a, sign * 0.28, 0)


def motorcycle():
    tire(0, -0.56, 0.357, 0.357, 0.232)
    block(0, 0, 0.554, 0.42, 0.792, 0.39, trim, 0.103)
    block(0, 0.23, 1.014, 0.552, 0.76, 0.462, paint, 0.156)
    block(0, -0.356, 1.019, 0.442, 0.72, 0.179, rubber, 0.081)
    block(0, -0.696, 0.996, 0.51, 0.408, 0.202, paint, 0.086)
    block(0, -0.905, 0.99, 0.409, 0.044, 0.079, black)
    rail(
        [(-0.172, -0.934, 1.012), (0, -0.934, 0.968), (0.172, -0.934, 1.012)],
        0.017,
        led,
    )
    block(0, -0.949, 0.78, 0.211, 0.03, 0.119, ivory)
    block(0, 0.542, 1.298, 0.375, 0.098, 0.336, glass, 0.042)
    for k in [-1, 1]:
        rail(
            [(0, 0.481, 1.206), (k * 0.29, 0.435, 1.315), (k * 0.524, 0.39, 1.33)],
            0.022,
            metal,
        )
        block(k * 0.465, 0.393, 1.329, 0.192, 0.069, 0.069, rubber)
        rail([(k * 0.342, 0.476, 1.329), (k * 0.499, 0.534, 1.535)], 0.015, black)
        block(k * 0.509, 0.52, 1.545, 0.19, 0.071, 0.125, black, 0.034)
        block(k * 0.509, 0.477, 1.545, 0.159, 0.024, 0.091, metal, 0.011)
        rail([(k * 0.131, -0.619, 0.354), (k * 0.181, -0.259, 0.873)], 0.047, metal)
        rail([(k * 0.139, -0.619, 0.354), (k * 0.166, 0.36, 0.44)], 0.048, trim)
        disk(k * 0.281, -0.626, 0.581, 0.09, 0.512, metal)
        disk(k * 0.281, -0.888, 0.581, 0.073, 0.029, black)
        disk(k * 0.279, -0.867, 0.89, 0.034, 0.071, amber)
        for j in range(6):
            block(k * 0.186, -0.262, 0.681 + j * 0.031, 0.138, 0.27, 0.015, metal)


b.ops.wm.read_factory_settings(use_empty=True)
s = b.context.scene
paint = material("Enamel", (0.61, 0.065, 0.012), 0.32, 0.31)
black = material("Graphite", (0.012, 0.016, 0.021))
trim = material("Gunmetal", (0.073, 0.086, 0.104), 0.32, 0.61)
rubber = material("Tire", (0.016, 0.018, 0.021), 0.66, 0)
metal = material("Alloy", (0.43, 0.47, 0.51), 0.31, 0.82)
ivory = material("Ceramic", (0.79, 0.769, 0.672))
glass = material("Tinted glass", (0.017, 0.036, 0.059), 0.21, 0.47)
red = material("Reflector", (0.51, 0.008, 0.003))
led = material("Diode", (0.91, 0.012, 0.004), 0.25, 0.09, 1.8)
amber = material("Amber", (0.91, 0.27, 0.01), 0.31, 0.16, 0.4)
motorcycle()
s.world = b.data.worlds.new("Studio")
s.world.color = (0.23, 0.265, 0.33)
target = Vector((0, 0, 0.84))


def aim(o):
    o.rotation_euler = (target - o.location).to_track_quat("-Z", "Y").to_euler()


for loc, power, w in [
    ((-3, -3.4, 4), 560, 3),
    ((4, 1, 3), 460, 2),
    ((0, 3, 6), 710, 4),
    ((1, -5, 1.3), 83, 3),
]:
    b.ops.object.light_add(type="AREA", location=loc)
    o = b.context.object
    aim(o)
    o.data.energy = power
    o.data.size = w
b.ops.object.camera_add(location=(0, -10, 2.67))
s.camera = b.context.object
aim(s.camera)
s.camera.data.lens = 103
s.render.engine = "CYCLES"
s.cycles.samples = 24
s.cycles.use_denoising = True
s.render.film_transparent = True
s.render.resolution_x = s.render.resolution_y = 1080
with TemporaryDirectory() as tmp:
    s.render.filepath = tmp + "/view.png"
    b.ops.render.render(write_still=True)
    folder = Path("Binna/Assets.xcassets") / "Moto.imageset"
    subprocess.run(
        [
            "magick",
            s.render.filepath,
            "-trim",
            "+repage",
            "-resize",
            "840x840>",
            str(folder / "Moto.png"),
        ],
        check=True,
    )
