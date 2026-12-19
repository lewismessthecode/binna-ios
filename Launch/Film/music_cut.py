"""Apex v3: a continuous song is the master. Remap the v2 visuals to song landmarks."""
import subprocess as sp
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.io.wavfile import write
from scipy.signal import butter, sosfilt

root = Path(__file__).parent
R = 48000
FPS = 60
DURATION = 30
# Pairs: (selected landmark in the actual score, equivalent picture time in v2).
# Quantize the song landmarks to video frames, rather than quantizing the song.
CUES = [(0,0),(2.015,2),(3.98,4),(6.07,6),(8.025,8),(11.96,12),(12.75,13),
        (16.885,17),(18.72,19),(20.56,21),(22.66,22),(26.10,26),(30,29)]


def score():
    raw = sp.check_output(['ffmpeg','-v','error','-i',str(root/'Score/Apex-v3-music.flac'),
                           '-f','f32le','-c:a','pcm_f32le','-ar',str(R),'-ac','2','-'])
    music = np.frombuffer(raw,np.float32).reshape(-1,2)[:DURATION*R].copy().astype('float64')
    t=np.arange(len(music))/R
    music *= (.805*(1-np.exp(-t/.007))*np.clip((DURATION-t)/.7,0,1))[:,None]
    fx=np.zeros_like(music)
    rng=np.random.default_rng(1940)

    def drive(start,duration,f0,f1,gain,pan):
        s=np.arange(round(duration*R))/R
        u=s/duration
        # Smooth torque onset and release; speed never resets during a shot.
        rate=f0+(f1-f0)*(.18*u+.82*(1-np.exp(-2.45*u))/(1-np.exp(-2.45)))
        p=np.cumsum(rate)/R
        sig=.28*np.sin(2*np.pi*p)+.38*np.sin(2*np.pi*(2.004*p))
        sig+=.17*np.sin(2*np.pi*(3.996*p+.065*np.sin(2*np.pi*8*s)))
        sig+=.063*np.sin(2*np.pi*(8.013*p))
        layer=sosfilt(butter(2,[135,2320],btype='bandpass',fs=R,output='sos'),rng.normal(size=len(s)))
        release=(1-np.clip((u-.60)/.40,0,1)**2)**2
        env=(1-np.exp(-s/.115))*release
        sig=(sig+layer*.35)*env*gain
        j=round(start*R)
        fx[j:j+len(s)]+=sig[:,None]*np.sqrt([1-pan,1+pan])

    drive(0,2.64,43,223,.152,-.1)
    drive(11.83,4.65,52,295,.102,.22)
    # A single short stereo reflection; the drive stays beneath the music.
    for delay,wet in [(.036,.095),(.072,.048)]:
        d=round(delay*R);fx[d:]+=wet*fx[:-d,::-1]
    mix=music+fx
    mix *= min(1,.86/(np.abs(mix).max()+1e-9))
    write('/tmp/apexfilm/v3-mix.wav',R,mix.astype('float32'))


def picture():
    from continuous import render
    frames=np.rint(np.array([i for i,j in CUES])*FPS).astype(int)
    mapping=PchipInterpolator(frames,[j for i,j in CUES])
    dst='/tmp/apexfilm/v3-picture.mp4'
    enc=sp.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pixel_format','bgr24','-video_size','1920x1080',
                  '-framerate',str(FPS),'-i','-','-c:v','libx264','-preset','fast','-crf','14','-threads','5',
                  '-vf','scale=out_color_matrix=bt709','-pix_fmt','yuv420p',
                  '-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709',dst],stdin=sp.PIPE)
    for i,v in enumerate(mapping(np.arange(DURATION*FPS))):
        frame=render(float(v)+1e-9)
        enc.stdin.write(frame.tobytes())
    enc.stdin.close()
    if enc.wait():raise RuntimeError('ffmpeg failed')

if __name__=='__main__':
    import sys
    Path('/tmp/apexfilm').mkdir(exist_ok=True)
    score()
    if '--audio-only' not in sys.argv:picture()
