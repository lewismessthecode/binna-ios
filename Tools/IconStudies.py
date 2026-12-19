from PIL import Image,ImageDraw,ImageFont,ImageColor
from pathlib import Path
import math
out=Path('Launch/Icons');out.mkdir(parents=True,exist_ok=True)
board=Image.new('RGB',(1350,380),'#eeece6');pen=ImageDraw.Draw(board)
for i,(name,bg,base,fg,accent) in enumerate([('Meridian','#3f5368','#152739','#ecede3','#d7986f'),('Stack','#d8e0d4','#a1b3a9','#314947','#f6f3df'),('Ribbon','#514f66','#262536','#c4b9d1','#f6ddc7'),('Orbit','#f5e7cf','#c9b398','#533e32','#aa5d43'),('Pass','#516464','#203435','#cedbd2','#f0d7b9')]):
 im=Image.new('RGB',(1024,1024));d=ImageDraw.Draw(im);a,b=map(ImageColor.getrgb,(bg,base))
 for y in range(1024):d.line((0,y,1024,y),fill=tuple(round(u+(v-u)*y/1024) for u,v in zip(a,b)))
 def dot(x,y,r,c):d.ellipse((x-r,y-r,x+r,y+r),fill=c)
 def stroke(points,w,c):
  for pt in points:dot(*pt,w/2,c)
  if len(points)==2:d.line(points,fill=c,width=w)
 def arc(r,start,end,w,c,cy=512):stroke([(512+r*math.cos(math.radians(t)),cy+r*math.sin(math.radians(t))) for t in range(start,end+1)],w,c)
 if i==0:
  arc(299,161,308,86,fg,580);arc(299,341,379,86,fg,580);stroke([(512,580),(756,324)],55,accent);dot(512,580,83,accent);dot(512,580,31,base)
 if i==1:
  for rect,c in [((196,207,473,817),fg),((532,207,828,481),accent),((532,541,828,817),fg)]:d.rounded_rectangle(rect,92,fill=c)
  dot(680,344,66,fg)
 if i==2:
  for x,c in [(407,fg),(619,accent)]:stroke([(x+119*math.sin(t*math.pi/300),212+t) for t in range(601)],95,c)
 if i==3:
  arc(294,-76,231,82,fg);arc(154,25,310,63,accent);dot(731,308,48,accent)
 if i==4:
  dot(512,363,140,accent);stroke([(208+i,580-83*math.cos(i/105)) for i in range(609)],66,fg);stroke([(208+i,722-83*math.cos(i/105)) for i in range(609)],54,fg)
 im.save(out/(name+'.png'));mask=Image.new('L',im.size);ImageDraw.Draw(mask).rounded_rectangle((0,0,1023,1023),230,fill=255);x=135+i*270
 for size,y in [(204,28),(54,285)]:board.paste(im.resize((size,size)),(x-size//2,y),mask.resize((size,size)))
 pen.text((x,257),name,fill='#262829',anchor='mm',font=ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc',22))
board.save(out/'Compare.png')
