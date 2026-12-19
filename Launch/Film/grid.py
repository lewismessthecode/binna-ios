"""Apex keynote board; genuine app captures, vector graphics, no external art."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np
import math, cv2 as cv
from functools import lru_cache
S=2
W,H=1920,1080
P=Path(__file__).parent
FONT='/System/Library/Fonts/HelveticaNeue.ttc'
YELLOW=(255,199,32); IVORY=(249,248,244); MUTED=(190,190,194)
canvas=Image.new('RGB',(W*S,H*S),(17,19,22))

def tile(box,bg=(8,9,11),glow=(19,17,13),focus=(.8,.3),radius=25):
 x,y,w,h=box; gy,gx=np.mgrid[0:1:150j,0:1:230j]; g=np.exp(-((gx-focus[0])**2*3.5+(gy-focus[1])**2*4.2)); a=np.uint8(np.clip(np.array(bg)+g[...,None]*np.array(glow),0,255)); im=Image.fromarray(a).resize((w*S,h*S),Image.Resampling.BICUBIC)
 return im,ImageDraw.Draw(im),box,radius

def stamp(t):
 im,d,(x,y,w,h),r=t
 mask=Image.new('L',im.size); ImageDraw.Draw(mask).rounded_rectangle((0,0,w*S-1,h*S-1),r*S,fill=255)
 d.rounded_rectangle((1,1,w*S-2,h*S-2),r*S,outline=(61,62,66),width=1)
 canvas.paste(im,(x*S,y*S),mask)

def label(t,txt,x,y,s=21,col=IVORY,idx=10,anchor='mm'):
 t[1].text((round(x*S),round(y*S)),txt,font=font(s*S,idx),fill=col,anchor=anchor)
@lru_cache(None)
def font(sz,idx):return ImageFont.truetype(FONT,sz,index=idx)

def draw_line(t,pts,col,w=1):t[1].line([(int(x*S),int(y*S)) for x,y in pts],fill=col,width=w*S,joint='curve')

def glow_image(t,image,crop,rect):
 im=t[0];x,y,w,h=rect;a=image.crop(crop).resize((int(w*S),int(h*S)),Image.Resampling.LANCZOS).convert('RGB')
 faded=Image.new('L',a.size); Y,X=np.mgrid[0:1:100j,0:1:100j]; fade=np.clip(np.minimum.reduce([X*13,(1-X)*13,Y*11,(1-Y)*9]),0,1); faded=Image.fromarray(np.uint8(fade*255)).resize(a.size)
 im.paste(a,(int(x*S),int(y*S)),faded)
@lru_cache(None)
def capture(name):return Image.open(f'Preview/StandBy/{name}.png').convert('RGB')

def device(t,name,rect,skew=1):
 x,y,w,h=rect; im=t[0]; pic=capture(name); dest=np.float32([[x+10*skew,y+17*skew],[x+w-7*skew,y],[x+w,y+h-12*skew],[x,y+h]])*S
 pad=5*S; sw,sh=int(w*S)+2*pad,int(h*S)+2*pad; metal=Image.new('RGB',(sw,sh)); d=ImageDraw.Draw(metal); m=Image.new('L',metal.size); md=ImageDraw.Draw(m)
 md.rounded_rectangle((0,0,sw-1,sh-1),37*S,fill=255)
 for j in range(sh):
  z=j/sh;v=int(26+106*math.exp(-z*41)+64*math.exp(-(1-z)*43));d.line((0,j,sw,j),fill=(v,v+2,v+5))
 d.rounded_rectangle((2*S,2*S,sw-2*S-1,sh-2*S-1),35*S,fill=(7,8,9),outline=(62,65,70),width=S)
 inner=Image.new('L',(sw-2*pad,sh-2*pad)); ImageDraw.Draw(inner).rounded_rectangle((0,0,inner.width-1,inner.height-1),29*S,fill=255)
 metal.paste(pic.resize(inner.size,Image.Resampling.LANCZOS),(pad,pad),inner)
 mat=cv.getPerspectiveTransform(np.float32([[0,0],[sw,0],[sw,sh],[0,sh]]),dest)
 a=cv.warpPerspective(np.asarray(m),mat,im.size); offset=np.roll(a,12*S,axis=0);offset[:12*S]=0
 im.paste((0,0,0),(0,0,*im.size),Image.fromarray(offset).filter(ImageFilter.GaussianBlur(13*S)))
 im.paste(Image.fromarray(cv.warpPerspective(np.asarray(metal),mat,im.size)),(0,0),Image.fromarray(a))

# Feature board: narrow tool cards, full-bleed product fragments, and a hero spanning the center.
x0,x1,x2,x3=32,445,991,1450
label((canvas,ImageDraw.Draw(canvas)), 'A P E X   /   O V E R V I E W',33,30,14,MUTED,1,'lm')
label((canvas,ImageDraw.Draw(canvas)), 'I N D E P E N D E N T   I P H O N E   A P P',1888,30,14,MUTED,1,'rm')
a=tile((x0,55,399,215),(14,12,8),(95,61,4),(.34,.61));label(a,'13',109,98,142,YELLOW,9);label(a,'Dashboards',110,185,23,IVORY,1)
for name,pos in [('Orbit',(220,16,211,96)),('Corsa',(203,110,212,97))]:device(a,name,pos)
stamp(a)
a=tile((x1,55,532,215),(9,10,15),(18,28,56));p=capture('Orbit');w,h=p.size;glow_image(a,p,(w*.26,h*.05,w*.82,h*.97),(147,-20,395,255));label(a,'Orbit',34,57,38,IVORY,1,'lm');label(a,'Digital dial',35,102,20,MUTED,10,'lm');stamp(a)
a=tile((x2,55,445,215),(14,10,6),(39,27,11));p=capture('Heritage');w,h=p.size;glow_image(a,p,(.26*w,.03*h,.7*w,.98*h),(202,-14,280,245));label(a,'Heritage',32,62,38,IVORY,1,'lm');label(a,'Classic dial',33,108,20,MUTED,10,'lm');stamp(a)
a=tile((x3,55,438,215),(7,12,20),(13,31,54));label(a,'Tesla via Bluetooth',219,129,32,IVORY,1);label(a,'EXPERIMENTAL',219,174,15,(142,189,239),1)
draw_line(a,[(212,34),(212,96),(234,76),(196,48)],(146,205,255),4);draw_line(a,[(195,83),(234,53),(212,34)],(146,205,255),4);stamp(a)

a=tile((x0,284,399,416),(11,8,20),(34,13,42),(.55,.48));p=capture('RainbowModel3');w,h=p.size;glow_image(a,p,( .49*w,0,.84*w,h),(14,-13,372,359));label(a,'Slipstream',200,350,39,IVORY,1);label(a,'Animated visuals',200,388,19,MUTED,10);stamp(a)
a=tile((x0,714,399,302),(4,8,13),(14,27,53),(.49,.35));d=a[1]
for r in [20,43,68]: d.ellipse(((200-r)*S,(109-r)*S,(200+r)*S,(109+r)*S),outline=(52,83,114),width=S)
draw_line(a,[(198,62),(229,129),(200,116),(172,129),(198,62)],(153,211,255),3);label(a,'GPS speed',199,220,41,IVORY,1);label(a,'From your iPhone',199,263,20,MUTED);stamp(a)

a=tile((x1,284,991,524),(7,8,11),(31,32,38),(.58,.60));label(a,'Apex',495,111,133,YELLOW,3);label(a,'Tesla Dashboard for iPhone',495,200,35,IVORY,10);device(a,'Bento',(159,249,675,310),1.5);stamp(a)
a=tile((x1,822,376,194),(12,11,10),(30,27,22));label(a,'km/h   /   mph',188,72,51,IVORY,1);label(a,'Switch units',188,139,22,MUTED);stamp(a)
a=tile((835,822,601,194),(8,9,12),(27,24,35));label(a,'Night dimming',210,76,47,IVORY,1);label(a,'Lower the glow',210,136,22,MUTED);
d=a[1];d.ellipse((437*S,54*S,526*S,143*S),fill=(171,174,204));d.ellipse((462*S,42*S,533*S,115*S),fill=(25,24,34));stamp(a)

a=tile((x3,284,438,465),(9,9,10),(34,30,27),(.56,.45));p=capture('Cyber');w,h=p.size;glow_image(a,p,(.46*w,.12*h,.955*w,.9*h),(-32,35,497,321));label(a,'Speed · Gear · Power',219,389,33,IVORY,1);label(a,'With compatible Tesla telemetry',219,431,19,MUTED);stamp(a)
a=tile((x3,763,438,253),(12,11,7),(47,36,13),(.28,.51));a[1].polygon([(59*S,96*S),(59*S,140*S),(96*S,118*S)],fill=YELLOW);label(a,'Demo mode',263,110,38,IVORY,1);label(a,'Try it without a car',263,157,22,MUTED);stamp(a)
label((canvas,ImageDraw.Draw(canvas)), 'SIMULATED UI   /   NOT AFFILIATED WITH TESLA',960,1047,14,MUTED,10)
canvas.save(P/'Apex-Bento-4K.png',optimize=True)
canvas.resize((1920,1080),Image.Resampling.LANCZOS).save(P/'Apex-Bento.jpg',quality=94,subsampling=0)
