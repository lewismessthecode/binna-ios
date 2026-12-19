from PIL import Image,ImageDraw,ImageFont
import cv2 as c,numpy as n,math,sys,subprocess as sp,functools as ft
from pathlib import Path
c.setNumThreads(4)
P=Path(__file__).parent
W,H=1920,1080
fps=60
src=Path('Preview')
clip=c.VideoCapture(str(src/'Studio/Slipstream-flow.mp4'))
frames=[]
def road(t):
 i=int(t*40)
 while len(frames)<=i:
  ok,f=clip.read()
  if not ok:break
  frames.append(f)
 return frames[min(i,len(frames)-1)]
@ft.lru_cache(None)
def face(k):return c.imread(str(src/('Studio' if k=='Bento' else 'StandBy')/(k+'.png')))
def clamp(x):return max(0,min(1,x))
def e(x):x=clamp(x);return x*x*x*(10+x*(-15+6*x))
def out(x):return 1-(1-clamp(x))**4
white=(250,249,246);gold=(4,197,255);blue=(255,172,112)
@ft.lru_cache(100)
def letters(s,size,idx,track):
 f=ImageFont.truetype('/System/Library/Fonts/HelveticaNeue.ttc',size,index=idx)
 im=Image.new('L',(int(f.getlength(s)+len(s)*max(track,0)+size),size*2));d=ImageDraw.Draw(im);x=size//4
 for ch in s:
  d.text((x,0),ch,font=f,fill=255);x+=f.getlength(ch)+track
 return n.array(im.crop(im.getbbox()))
def text(s,y,size,col=white,x=960,idx=1,tr=None,a=1):
 if a<=0:return
 m=letters(s,size,idx,-int(size*.052) if tr is None else tr);h,w=m.shape;l=round(x-w/2);u=round(y-h/2);r=min(l+w,W);b=min(u+h,H);L=max(l,0);U=max(u,0)
 if L>=r or U>=b:return
 al=m[U-u:b-u,L-l:r-l,None].astype('float32')*(a/255);region=im[U:b,L:r];region[:]=region*(1-al)+n.float32(col)*al
Y,X=n.mgrid[-1:1:180j,-1:1:320j].astype('float32')
def bg(color,p=0,amp=1):
 z=n.exp(-((X-.38*math.sin(p))**2*1.35+(Y-.28*math.cos(p))**2*1.65))*amp
 return c.resize(n.clip(z[:,:,None]*n.float32(color)+3,0,255).astype('uint8'),(W,H),interpolation=c.INTER_CUBIC)
def rim(w,h,r):
 pts=[]
 for i,(x,y) in enumerate([(w-r,h-r),(-w+r,h-r),(-w+r,-h+r),(w-r,-h+r)]):
  for a in n.linspace(i*math.pi/2,(i+1)*math.pi/2,40):pts.append((x+r*math.cos(a),y+r*math.sin(a)))
 return n.float32(pts)
body=rim(1.033,.493,.146);glass=rim(1,.46,.117);box=n.float32([[-1,-.46],[1,-.46],[1,.46],[-1,.46]])
def phone(k,w,x=960,y=540,yaw=0,roll=0,pitch=0,shine=0):
 a,b,d=n.radians([yaw,roll,pitch]);S,C=math.sin,math.cos
 def proj(pt,z=0):
  u,v=pt.T;v,j=v*C(d)-z*S(d),v*S(d)+z*C(d);u,j=u*C(a)+j*S(a),j*C(a)-u*S(a);s=.5*w/(1+j*.32)
  return n.stack([x+s*(u*C(b)-v*S(b)),y+s*(v*C(b)+u*S(b))],axis=1).astype('float32')
 def poly(pts):return n.rint(pts*16).astype('int32')
 for z,val in [(.086,46),(.081,112),(.075,63),(.06,49),(.044,39),(.027,68),(.012,139),(0,225)]:
  q=poly(proj(body,z));c.fillConvexPoly(im,q,(val+7,val+3,val),c.LINE_AA,4)
 c.fillConvexPoly(im,poly(proj(body*.996)),(13,12,11),c.LINE_AA,4)
 c.polylines(im,[poly(proj(body*.989))],True,(48,46,43),1,c.LINE_AA,4)
 pic=face(k) if isinstance(k,str) else k;h0,w0=pic.shape[:2];dst=proj(box);l,u=n.maximum(0,n.floor(dst.min(0)).astype(int));r,b0=n.minimum([W,H],n.ceil(dst.max(0)).astype(int))
 if l>=r or u>=b0:return
 M=c.getPerspectiveTransform(n.float32([[0,0],[w0,0],[w0,h0],[0,h0]]),n.float32(dst-[l,u]));v=c.warpPerspective(pic,M,(r-l,b0-u));mask=n.zeros((b0-u,r-l),n.uint8);c.fillConvexPoly(mask,poly(proj(glass)-[l,u]),255,c.LINE_AA,4)
 if shine:
  lum=(n.exp(-((X+.26*Y-shine)/.3)**2)*17+n.exp(-((X+.26*Y-shine)/.83)**2)*6).astype('uint8');v=c.add(v,c.cvtColor(c.resize(lum,(r-l,b0-u)),c.COLOR_GRAY2BGR))
 c.copyTo(v,mask,im[u:b0,l:r]);c.polylines(im,[poly(proj(glass))],True,(26,25,24),2,c.LINE_AA,4)
# Light trails from a common vanishing point
rng=n.random.default_rng(30);stars=rng.random((360,3))
def tunnel(t,amp):
 layer=n.zeros_like(im)
 for a,b,s in stars:
  angle=a*6.283;v=((b+t*(.42+s*.6))%1);R=50+1300*v**3;dx,dy=math.cos(angle),math.sin(angle)*.76
  col=n.array([blue,gold,white,(255,46,141),(64,56,255)])[int(s*5)]*(.1+.9*v)*amp
  c.line(layer,(int(960+R*dx),int(540+R*dy)),(int(960+R*(1.08+s*.48)*dx),int(540+R*(1.08+s*.48)*dy)),tuple(col),1+int(3*s*v),c.LINE_AA)
 c.add(im,layer,im);c.add(im,c.resize(c.GaussianBlur(c.resize(layer,(480,270)),(15,15),3),(W,H)),im)
def render(t):
 global im
 if t<2:
  q=out(t/2);im=bg((8,148,207),t,1.1);phone('Corsa',4300-2880*q,960,540+225*(1-q),-32*(1-q),-27*(1-q)-3,21*(1-q),-2+2*t)
 elif t<4:
  u=t-2;im=bg((120,58,21),u);q=out(u/1.3);phone('Bento',1490-230*q,960,690+300*(1-q),32*(1-q),7*(1-q),-11*(1-q),2-2*u)
  text('Your iPhone.',179+60*(1-q),146,a=out(u/.4));
 elif t<6:
  u=t-4;im=bg((67,67,68),u);q=out(u/1.4);phone('Cyber',1260+55*u,960,690,8*q,-2*q,5*q,-2+2*u);text('Your dashboard.',180+55*(1-q),146,a=out(u/.32))
 elif t<8:
  u=t-6;im=bg((9,182,250),u,0);im[:]=gold
  text('13',486,691,(10,11,12),idx=9,tr=-28,a=out(u/.17));text('D A S H B O A R D S',927,42,(10,11,12),tr=3,a=out((u-.15)/.22))
  for i,k in enumerate(['Pure','Heritage','Horizon','Corsa','Orbit','Sprint']):
   sign=1 if i%2 else -1;v=out((u-.26-.085*i)/.72);phone(k,700,960+sign*(1280-390*v),173+360*(i//2)+sign*20*u,-sign*14,sign*-7)
 elif t<12:
  u=t-8;j=int(u*2) if u<3 else 6+int((u-3)*4);k=['Heritage','Rosso','Orbit','Autobahn','Maranello','Aurelia','Pure','Sprint','Corsa','Horizon'][j];col=[(33,81,72),(18,9,201),(156,79,4),(82,41,23),(29,78,99),(71,122,151),(200,91,23),(24,96,205),(6,181,240),(152,34,131)][j];v=u*(2 if u<3 else 4)%1;im=bg(col,u*2);phone(k,1530+62*(1-out(v)),yaw=5*math.cos(u*2),roll=2*math.sin(u*2));text(k.upper(),1002,28,tr=8)
 elif t<13:
  u=t-12;im=bg((47,8,30),u);tunnel(u,1);text('Pick your ride.',540,177,a=out(u/.23))
 elif t<17:
  u=t-13;q=out(u/1.6);r=e((u-3)/1);im=bg((129,33,78),u);tunnel(t,.85-.44*q);phone(road(u),3600-2180*q+2120*r,960-830*(1-q)-800*r,540,24*(1-q)-14*r,-14*(1-q)+7*r,-8*q+8*r);text('SLIPSTREAM',987,30,tr=9,a=e((u-.65)/.5)*(1-e((u-3)/.3)))
 elif t<19:
  u=t-17;im=bg((10,75,114),u);q=out(u/1.4);phone('Autobahn',1570,1700+550*(1-q),535,-23+7*u,-11+2*u,10,2-2*u);text('GPS',447+70*(1-q),206,x=402);text('Speed from your iPhone.',645,49,x=399,idx=10,tr=-1,a=out((u-.15)/.4))
 elif t<21:
  u=t-19;im=bg((133,65,26),u);q=out(u/1.4);phone('Cyber',1550,235-510*(1-q),540,23-5*u,9-2*u,7,-2+2*u);text('Tesla',419+70*(1-q),160,x=1510);text('via Bluetooth',584,68,x=1510,idx=10,tr=-2);text('EXPERIMENTAL',711,24,blue,x=1510,tr=6)
 elif t<22:
  u=t-21;im=bg((15,135,197),u);tunnel(t,1);phone('Corsa',1470+3600*e(u),roll=18*e(u))
 else:
  u=t-22;im=bg((0,0,0));q=out(u/.7);text('Apex',470+48*(1-q),373,gold,idx=3,tr=-22,a=out(u/.2));text('Dashboard for iPhone',752,52,tr=0,idx=10,a=out((u-.32)/.5))
 if t<22 and not 6<=t<8 and not 12<=t<13:text('DEMO',1032,17,(185,184,183),x=101,tr=4)
 return im
if __name__ == '__main__' and 'proof' in sys.argv:
 shots=[0,.7,2.7,4.8,7.6,8.2,9.3,11.8,12.6,13.2,15,16.8,18,20,23];c.imwrite('/tmp/proof.jpg',n.vstack([n.hstack([c.resize(render(t),(480,270),interpolation=c.INTER_AREA) for t in shots[i:i+3]]) for i in range(0,len(shots),3)]))
elif __name__ == '__main__':
 enc=sp.Popen('ffmpeg -loglevel error -y -f rawvideo -pixel_format bgr24 -video_size 1920x1080 -framerate 60 -i - -c:v libx264 -threads 5 -preset veryfast -crf 14 -pix_fmt yuv420p -vf scale=out_color_matrix=bt709 -colorspace bt709 -color_primaries bt709 -color_trc bt709 /tmp/apexfilm/picture.mp4'.split(),stdin=sp.PIPE)
 for i in range(25*fps):
  f=render(i/fps);enc.stdin.write(f.tobytes())
  if i==95:c.imwrite(str(P/'Corsa.jpg'),f)
 enc.stdin.close();assert enc.wait()==0
