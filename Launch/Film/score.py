import numpy as np
from scipy.io.wavfile import write
from scipy.signal import butter,sosfilt
R=48000;mix=np.zeros((25*R,2));rng=np.random.default_rng(88);pi=np.pi
T=lambda d:np.arange(round(d*R))/R
sin=lambda x:np.sin(2*pi*x)
def add(at,v,p=0):
 i=round(at*R);v=v*np.minimum(1,np.arange(len(v))[::-1]/400);mix[i:i+len(v)]+=v[:len(mix)-i,None]*np.sqrt([1-p,1+p])
def air(t,l,h):return sosfilt(butter(2,[l,h],'bandpass',fs=R,output='sos'),rng.normal(size=len(t)))
def hit(at):
 t=T(.46);add(at,.79*sin(49*t-2.65*np.exp(-t*51))*np.exp(-9*t)+.19*air(t,1500,6000)*np.exp(-175*t))
def note(at,m,d,vol,pan=0,bass=False):
 t=T(d);f=440*2**((m-69)/12);a=t*f
 if bass:v=np.tanh(1.5*sin(a)+.55*sin(2*a)+.32*sin(3*a))*np.exp(-2*t)
 else:v=(sin(a+.29*sin(a*2)*np.exp(-13*t))+.45*sin(2.006*a)+.22*sin(3*a))*np.exp(-5.6*t)
 add(at,v*vol*(1-np.exp(-t*300)),pan)
for j,m in enumerate([38,34,29,36,38,34,38,38,34,29,36]):
 start=j*2 if j<6 else j*2+1
 for k in range(8):
  a=start+k*.25
  if a>=21.6:break
  if k in [0,4,7] or j>=4 and k==3:hit(a)
  if k in [2,6]:
   t=T(.25);add(a,.38*air(t,1100,8000)*np.exp(-23*t)+.18*sin(180*t)*np.exp(-35*t))
  if k%2 or j>=3:
   t=T(.1);add(a+.125,air(t,7600,15500)*np.exp(-63*t)*.135,(-1)**k*.48)
  if k in [0,3,4,6]:note(a,m+(12 if k==3 else 0),.24 if k else .65,.32,0,True)
  if j>0:
   n=[62,69,72,77,76,69,65,60][k]+(12 if j in [5,7] else 0);note(a,n,.65,.122,(-1)**k*.46);note(a+.375,n,.6,.043,(-1)**(k+1)*.7)
 for n in [m+24,m+31,m+36]:
  t=T(2.35);f=440*2**((n-69)/12);add(start,.042*(sin(t*f)+sin(t*f*1.005))*np.sin(pi*t/2.35)**2,np.sin(n)*.78)
for a in [2,4,6,8,12,13,17,19,22]:
 t=T(.86);add(a-.68,air(t,340,4300)*.31*np.exp(-((t-.66)/.185)**2),.34);add(a-.68,.12*sin(80*t+460*t**3)*np.exp(-((t-.58)/.18)**2),-.44)
for i in range(10):
 t=T(.09);add(8+min(i,6)*.5+max(0,i-6)*.25,(air(t,950,10500)*.44+.105*sin(1200*t))*np.exp(-95*t),.5*(-1)**i)
hit(22);note(22,38,1.9,.49,0,True)
for i,n in enumerate([62,69,76,77,81]):
 t=T(2.2);f=440*2**((n-69)/12);add(22+i*.093,(sin(t*f)+.3*sin(t*f*2.003))*np.exp(-2.6*t)*.154*(1-np.exp(-t*290)),.33*(-1)**i)
for d in [.183,.287,.417]:mix[int(R*d):]+=.086*mix[:-int(R*d),::-1]
write('/tmp/apexfilm/music.wav',R,(np.tanh(mix*1.36)*28600).astype('int16'))
