"""Run uv run --with numpy --with pillow Tools/RearFrames.py /path/to/Documents/Rear
after running the Debug simulator app with -face Slipstream -exportRearFrames.
Black and white passes isolate the original RealityKit silhouette without a chroma key.
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image

source = Path(sys.argv[1])
paints = ['Graphite','Pearl White','Carmine','Ocean Blue','Sun Yellow','Satin Silver','Racing Red']
for white in source.glob('*WhiteBG.png'):
    car = white.stem.removesuffix('WhiteBG')
    def read(file):
        image = Image.open(file).convert('RGB')
        assert image.width == image.height
        return np.asarray(image.resize((1200,1200)), dtype=float)[450:990,330:870]
    alpha = np.clip(255 - np.median(read(white)-read(source/f'{car}1.png'),axis=2),0,255)
    alpha[alpha < 12] = 0
    alpha[:32] = 0  # Remove the road fog above the roofline.
    for index, paint in enumerate(paints):
        rgb = read(source/f'{car}{index}.png')
        pixels = np.dstack((rgb,alpha)).astype('uint8')
        pixels[alpha == 0] = 0
        Image.fromarray(pixels).save(Path('Binna')/f'{car}-{paint}.png')
