"""Render Grand Prix rear or Windtunnel side artwork with Blender Python 4.3 and ImageMagick.
Run from the project root: python Tools/GrandPrix.py /path/to/qvist-2026-assemblies.glb
Pass --side before the model path to render the wind-tunnel profile.
Source and license: ThirdPartyNotices.txt. The imported geometry is unmodified.
"""
import bpy as b
import json, subprocess, sys
from pathlib import Path
from tempfile import TemporaryDirectory
from mathutils import Vector, Matrix

source = Path(sys.argv[-1]).resolve(strict=True)
side = "--side" in sys.argv
b.ops.wm.read_factory_settings(use_empty=True)
b.ops.import_scene.gltf(filepath=str(source))
s = b.context.scene
# Source axes: +X rear, Y axle, Z up; source units are mm.
transform = Matrix.Translation((-1.4,0,.031)) @ Matrix.Scale(.001,4)
for obj in s.objects:
    obj.matrix_world = transform @ obj.matrix_world

for material in b.data.materials:
    shader = material.node_tree.nodes.get('Principled BSDF')
    if not shader:
        continue
    name = material.name.lower()
    original = shader.inputs['Base Color'].default_value[:]
    red = original[0] > 0.3 or 'rear wing' in name
    tire = 'wheel' in name
    if red:
        shader.inputs['Base Color'].default_value = ((.36,.40,.43,1) if side else (.39,.004,.009,1))
        shader.inputs['Metallic'].default_value = .22
        shader.inputs['Roughness'].default_value = .255
        shader.inputs['Coat Weight'].default_value = .38
        shader.inputs['Coat Roughness'].default_value = .2
    elif tire:
        shader.inputs['Base Color'].default_value = (.014,.014,.015,1)
        shader.inputs['Roughness'].default_value = .73
    elif 'wing' in name or 'floor' in name:
        shader.inputs['Base Color'].default_value = (.025,.026,.028,1)
        shader.inputs['Roughness'].default_value = .35
        shader.inputs['Coat Weight'].default_value = .2

s.world = b.data.worlds.new('Studio')
s.world.use_nodes = True
background = s.world.node_tree.nodes.get('Background')
background.inputs[0].default_value = (.40,.48,.61,1)
background.inputs[1].default_value = .43

def aim(o, target):
    o.rotation_euler = (Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()

for loc, power, w, h, color in [
    ((2,-3,5.5),1600,5,2.6,(1,.90,.83)),
    ((-3,2.5,4.5),1550,4,2,(.74,.83,1)),
    ((5,3,2.7),590,3,2.3,(1,.94,.89)),
    ((0,0,6),590,4,1.4,(1,1,1)),
]:
    b.ops.object.light_add(type='AREA',location=loc)
    o = b.context.object; aim(o,(0,0,.45)); o.data.energy=power; o.data.color=color
    o.data.shape='RECTANGLE'; o.data.size=w; o.data.size_y=h

b.ops.object.camera_add(location=(0,-10,1.20) if side else (9.5,0,4.65))
s.camera = b.context.object
s.camera.data.lens = 59
aim(s.camera,(0,0,.58) if side else (.05,0,.38))
if side:
    s.camera.data.type = 'ORTHO'
    s.camera.data.ortho_scale = 6.55
s.view_settings.view_transform = 'Khronos PBR Neutral'
s.view_settings.exposure = -.18
s.render.engine='CYCLES'; s.cycles.samples=32; s.cycles.use_denoising=True
s.render.resolution_x=1380 if side else 1220; s.render.resolution_y=620 if side else 1040; s.render.film_transparent=True
name='GrandPrixSide' if side else 'GrandPrix'
folder=Path('Apex/Assets.xcassets')/(name+'.imageset'); folder.mkdir(exist_ok=True)
with TemporaryDirectory() as scratch:
    s.render.filepath=str(Path(scratch)/(name+'.png'))
    b.ops.render.render(write_still=True)
    subprocess.run(['magick', s.render.filepath,'-trim','+repage','-resize','840x840>',str(folder/(name+'.png'))],check=True)
(folder/'Contents.json').write_text(json.dumps({'images':[{'filename':name+'.png','idiom':'universal','scale':'1x'}],'info':{'version':1,'author':'xcode'}},indent=2)+'\n')
