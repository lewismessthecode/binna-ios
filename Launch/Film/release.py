"""Frame-accurate second cut. Run from the repository root after grid.py."""
import math, os, subprocess as sp, sys
from pathlib import Path
import cv2 as c
import numpy as n
import film as f
from cues import *
ROOT=Path(__file__).parent
board=c.imread(str(ROOT/'Apex-Bento-4K.png'));board=c.resize(board,(1920,1080),interpolation=c.INTER_AREA)
f.face = __import__('functools').lru_cache(None)(lambda k:c.imread('Preview/StandBy/'+k+'.png'))
_orig=f.bg
def grade(color,p=0,amp=1):
    im=_orig(color,p,amp*.68)
    y,x=n.ogrid[:1080,:1920]; ax=(x-960)/960;ay=(y-540)/540
    # A soft diagonal studio reflection and gently darkened corners.
    gleam=12*n.exp(-((ay+ax*.66+.49-.34*math.sin(p*.6))/.28)**2)
    return c.add(im,c.cvtColor(gleam.astype('uint8'),c.COLOR_GRAY2BGR))
f.bg=grade

def edge_sweep(im,t,accent):
    if not 0<=t<.34:return
    r=f.out(t/.34);x=int(1920*r);s=18+int(r*70)
    w=5*s;a=max(0,x-w);b=min(1920,x+w)
    g=.20*n.exp(-((n.arange(a,b)-x)/s)**2)*(1-r)
    im[:,a:b]=n.uint8(n.clip(im[:,a:b]+g[None,:,None]*n.float32(accent),0,255))

def bento(u):
    if u>=1.36:return board.copy()
    im=n.broadcast_to(board[37,12],board.shape).copy()
    a=f.out((u-.06)/.7)
    for y0,y1 in [(0,49),(1030,1080)]:
        im[y0:y1]=c.addWeighted(board[y0:y1],a,im[y0:y1],1-a,0)
    for (x,y,w,h),beat in zip(TILES,TILE_BEATS):
        p=f.out((u-beat)/.36)
        if p<=0:continue
        target=y+round(13*(1-p));im[target:target+h,x:x+w]=c.addWeighted(board[y:y+h,x:x+w],p,im[target:target+h,x:x+w],1-p,0)
    return im

def render(t):
    if t<GRID:
        im=f.render(t)
        if 8<=t<12:
            last=max(m for m in MONTAGE if m<=t);edge_sweep(im,t-last,(147,180,255))
        elif 13<=t<17:edge_sweep(im,t-13,(223,117,255))
        if 0<=t<6:
            # A compact series identifier, held in a fixed safe area.
            f.im=im
            f.text('A P E X   /   0 1',55,20,(216,212,205),x=1778,tr=2,a=f.out(t/.25))
        return im
    if t<TITLE:return bento(t-GRID)
    u=t-TITLE
    f.im=_orig((8,26,56),.84,0.46*math.exp(-2.7*u));q=f.out(u/.55)
    f.text('Apex',454+28*(1-q),347,f.gold,idx=3,tr=-22,a=f.out(u/.18))
    f.text('Tesla Dashboard for iPhone',716,59,idx=10,tr=-2,a=f.out((u-.11)/.42))
    f.text('INDEPENDENT IPHONE APP  /  NOT AFFILIATED WITH TESLA',988,18,(174,174,177),idx=10,tr=3,a=f.out((u-.6)/.5))
    return f.im

if __name__=='__main__':
    if '--proof' in sys.argv:
        ts=[0,1.3,2.5,4.8,7.6,8.2,13.4,16.8,18.3,20.3,21.6,22.33,22.9,24,27.8]
        out=[c.resize(render(t),(480,270),interpolation=c.INTER_AREA) for t in ts];c.imwrite('/tmp/apex-v2-proof.jpg',n.vstack([n.hstack(out[i:i+3]) for i in range(0,len(out),3)]));raise SystemExit
    cache=Path(os.getenv('APEX_RENDER_DIR','/tmp/apexfilm'));cache.mkdir(parents=True,exist_ok=True)
    enc=sp.Popen(['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pixel_format','bgr24','-video_size','1920x1080','-framerate',str(FPS),'-i','-','-vf','scale=out_color_matrix=bt709','-pix_fmt','yuv420p','-c:v','libx264','-preset','fast','-crf','14','-threads','5','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709',str(cache/'v2-picture.mp4')],stdin=sp.PIPE)
    for i in range(FPS*DURATION):enc.stdin.write(render(i/FPS).tobytes())
    enc.stdin.close();assert enc.wait()==0
