"""Run uv run --with numpy --with pillow Tools/RearFrames.py /path/to/Documents/Rear
after running the Debug simulator app with -face Slipstream -exportRearFrames.
Black and white passes isolate the original RealityKit silhouette without a chroma key.
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image

source = Path(sys.argv[1])
output = Path(sys.argv[2]) if len(sys.argv) > 2 else Path('Binna')
paints = ['Graphite','Pearl White','Carmine','Ocean Blue','Sun Yellow','Satin Silver','Racing Red']
for white in source.glob('*WhiteBG.png'):
    car = white.stem.removesuffix('WhiteBG')
    legacy = car == 'Road930'
    crop = (slice(450, 990), slice(330, 870)) if legacy else (slice(312, 1032), slice(240, 960))
    def read(file):
        image = Image.open(file).convert('RGB')
        assert image.width == image.height
        return np.asarray(image.resize((1200,1200)), dtype=float)[crop]
    alpha = np.clip(255 - np.median(read(white)-read(source/f'{car}1.png'),axis=2),0,255)
    alpha[alpha < 12] = 0
    assert np.count_nonzero(alpha) > 500, f'No silhouette for {car}'
    assert not any(np.any(edge) for edge in (alpha[0],alpha[-1],alpha[:,0],alpha[:,-1])), f'Clipped crop for {car}'
    for index, paint in enumerate(paints):
        rgb = read(source/f'{car}{index}.png')
        rgb = np.clip(rgb * 255 / np.maximum(alpha[...,None], 1), 0, 255)
        pixels = np.dstack((rgb,alpha)).astype('uint8')
        pixels[alpha == 0] = 0
        Image.fromarray(pixels).save(output/f'{car}-{paint}.png')
