"""Original electric-drive sound design. All sources synthesized; no vehicle samples."""
import math,os
from pathlib import Path
import numpy as np
from scipy.signal import butter,sosfilt
from scipy.io.wavfile import write
from cues import *
R=48000; stereo=np.zeros((DURATION*R,2)); rng=np.random.default_rng(125); pi=np.pi
T=lambda d:np.arange(round(d*R))/R
wave=lambda p:np.sin(2*pi*p)

def add(a,v,pan=0):
    i=round(a*R); j=min(len(stereo),i+len(v)); v=v[:j-i];
    if len(v):stereo[i:j]+=v[:,None]*np.sqrt([1-pan,1+pan])

def noise(t,lo,hi):return sosfilt(butter(2,(lo,hi),'bandpass',fs=R,output='sos'),rng.normal(size=t.size))
def env(t,attack,release):return -np.expm1(-t/attack)*np.exp(-t/release)*np.minimum(1,(t[-1]-t)/.028)

def thump(a,s=.8):
    t=T(.50); x=48*t+1.9*(1-np.exp(-t*63)); v=(wave(x)+.21*wave(2*x))*env(t,.002,.093)
    add(a,s*(v+.21*noise(t,950,3800)*env(t,.001,.008)))

def click(a,s=.25,p=0):
    t=T(.15);v=(noise(t,2400,10600)+.46*wave(1740*t)+.21*wave(3345*t))*env(t,.0006,.025);add(a,v*s,p)

def motor(a,d,f0,f1,vol,arrive=.90,pan=0):
    t=T(d);z=t/d
    # Torque arrives fast; rising shaft tone plus staggered, narrow inverter harmonics.
    rpm=f0+(f1-f0)*np.minimum(z/arrive,1)**.78
    phase=np.cumsum(rpm)/R
    body=.48*wave(phase)+.37*wave(2*phase+.073*wave(6.6*t))+.19*wave(3.98*phase)+.12*wave(6.013*phase+.12*wave(11*t))
    edge=.09*wave(9.006*phase)+.043*wave(12.033*phase)
    gain=(1-np.exp(-t*20))*(1-np.clip((z-arrive+.14)/(1-arrive+.14),0,1)**2)
    add(a,vol*gain*(body+.40*noise(t,130,1400)),pan)
    add(a,vol*gain*edge,-pan*.6)

def swell(end,d,s=.18,p=0):
    t=T(d);u=t/d;add(end-d,s*(noise(t,480,5400)+.30*wave(92*t+238*t**2))*np.sin(pi*u)**.65*u**1.5,p)

def tone(a,hz,d,s,p=0):
    t=T(d);v=(wave(hz*t)+.23*wave(hz*2.009*t))*env(t,.012,d/3);add(a,s*v,p)

# The first thing we hear is the drivetrain, not the music bed.
thump(0,.72);motor(0,1.98,41,289,.43);click(0,.18)
for a,s in [(2,.82),(4,.82),(6,.97),(8,.91),(12,.62),(13,1),(17,.68),(19,.76),(21,.88),(22,.99),(26,.91)]:thump(a,s)
for a,s in [(2,.23),(4,.23),(6,.30),(12,.24),(13,.36),(17,.22),(19,.25),(22,.21),(26,.20)]:swell(a,.47,s,(-1 if a%2 else 1)*.43)
motor(3.57,.48,77,207,.17);motor(5.10,.86,61,258,.19);motor(11.70,1.27,51,369,.43,pan=-.22)
motor(13,3.42,78,376,.27,pan=.18);motor(20.78,1.18,61,416,.48,pan=-.21)
for i,a in enumerate(MONTAGE):
    click(a,.39,(-1)**i*.58)
    if i not in (0,4,6):thump(a,.36 if i<6 else .30)
    tone(a, (82.4,98,110,123.47,130.8,146.8,164.8,196,220,246.94)[i],.20,.12)
for a,root in [(2,55),(4,49),(6,65.4),(13,55),(15,65.4),(17,49),(19,55)]:
    for j in range(4):
        b=a+j*.5
        if j:thump(b,.43)
        tone(b,root*(2 if j==3 else 1),.27,.22)
        if j in [1,3]:click(b+.25,.13,(-1)**j*.5)
for i,beat in enumerate(sorted(set(TILE_BEATS))):
    at=GRID+beat;click(at,.29,(-1)**i*.53);tone(at,[164.8,196,220,246.9,329.6][i],.55,.21,(-1)**i*.44)
# No wall of music under the reading window. Let the title's sonic signature land cleanly.
for i,hz in enumerate((110,164.81,220,329.63,440)):
    tone(TITLE+(.085*i),hz,2.36,.26 if i<2 else .13,(-1)**i*.28)
for d,g in [(.057,.065),(.132,.045),(.249,.038)]:
    delay=round(R*d);stereo[delay:]+=g*stereo[:-delay,::-1]
cache=Path(os.getenv('APEX_RENDER_DIR','/tmp/apexfilm'));cache.mkdir(parents=True,exist_ok=True)
write(cache/'v2-score.wav',R,(np.tanh(stereo*1.28)*28300).astype('int16'))
