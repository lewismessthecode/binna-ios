"""Continuous-camera inserts for the music-led cut. Original compositor."""
import math
import cv2 as c
import numpy as n
import release as base
import film as f
from cues import MONTAGE

FACES=('Heritage','Rosso','Orbit','Autobahn','Maranello','Aurelia','Pure','Sprint','Corsa','Horizon')
LIGHTS=((33,81,72),(18,9,201),(156,79,4),(82,41,23),(29,78,99),(71,122,151),
        (200,91,23),(24,96,205),(6,181,240),(152,34,131))


def skin_reveal(old,new,w):
    # A wipe travels across the glass while the chassis stays fixed in the scene.
    if w<=0:return old
    if w>=1:return new
    h,l=new.shape[:2];old=c.resize(old,(l,h));x=n.linspace(0,1,l,dtype='float32');y=n.linspace(-1,1,h,dtype='float32')
    distance=x[None,:]+y[:,None]*.06-(-.10+w*1.21)
    a=n.clip(.5-distance*18,0,1)[...,None]
    g=(6*n.exp(-(distance/.023)**2))[...,None]
    return n.uint8(n.clip(old*(1-a)+new*a+g,0,255))


def gallery(t):
    u=t-8
    i=max(j for j,k in enumerate(MONTAGE) if k<=t)
    p=f.e((t-MONTAGE[i]+.018)/.133) if i else 1
    old=i-1 if i else i
    pic=skin_reveal(f.face(FACES[old]),f.face(FACES[i]),p)
    hue=tuple(a+(b-a)*p for a,b in zip(LIGHTS[old],LIGHTS[i]))
    f.im=base.grade(hue,t*.7)
    travel=f.e(u/3.95)
    f.phone(pic,1440+104*travel,960,554-18*travel,13-24*travel,-5+8*travel,9-13*travel,1.30-u*.68)
    f.text(FACES[i].upper(),1001,28,tr=7,a=.68+.32*p)
    f.text('DEMO',1032,17,(185,184,183),x=101,tr=4)
    return f.im


def flyout(t):
    # Begin inside the center card, anchored to the 93 mph/km/h display.
    # Pull back on one affine camera to reveal the feature wall around it.
    u=t-21
    zoom=1+2.36*(1-f.e(u/2.50))
    drift=f.e(u/2.5)
    cx=935+(960-935)*drift;cy=707+(540-707)*drift
    canvas=base.board if u>=2.5 else base.bento(1.36)
    # Peripheral panel light-up travels out from the hero before the camera settles.
    if u<2.5:
        for j,(x,y,w,h) in enumerate(base.TILES[1:]):
            p=f.e((u-[.52,.52,.78,.78,.68,.68,.99,1.15,1.15,.99][j])/.92)
            part=canvas[y:y+h,x:x+w];part[:]=c.addWeighted(part,.14+.86*p,part,0,0)
    return c.warpAffine(canvas,n.float32([[zoom,0,960-zoom*cx],[0,zoom,540-zoom*cy]]),(1920,1080),
        flags=c.INTER_LINEAR,borderMode=c.BORDER_CONSTANT,borderValue=(22,19,17))


def render(t):
    if 8<=t<12:return gallery(t)
    if 21<=t<23.5:
        frame=flyout(t)
        # Start with a 120ms glass reflection instead of a stack of hard impact cuts.
        u=t-21
        if u<.12:
            a=f.e(u/.12)
            frame=c.addWeighted(base.render(20.999),1-a,frame,a,0)
        return frame
    return base.render(t)
