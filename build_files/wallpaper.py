# Draws the Free Range OS wallpaper: misty ridges at first light.
import numpy as np
from PIL import Image, ImageFilter
import sys
from pathlib import Path
OUT=Path(sys.argv[1]); OUT.mkdir(parents=True,exist_ok=True)
W,H=3840,2160
rng=np.random.default_rng(11)
x=np.arange(W)/W; y=(np.arange(H)/H)[:,None]
def fbm(freq,octaves,gain,ridge=False):
    out=np.zeros(W);amp=1.;tot=0
    for _ in range(octaves):
        n=int(freq)+3; p=rng.random(n); t=x*freq; i=t.astype(int); f=t-i; f=f*f*(3-2*f)
        v=p[i]*(1-f)+p[i+1]*f
        if ridge: v=1-abs(2*v-1)
        out+=amp*v; tot+=amp; amp*=gain; freq*=2.03
    return out/tot
mix=lambda a,b,t:np.asarray(a,float)*(1-t)+np.asarray(b,float)*t
def ramp(stops,t):
    ps=[s[0] for s in stops]; return np.stack([np.interp(t,ps,[s[1][c] for s in stops]) for c in range(3)],-1)
sky=ramp([(0,(16,44,58)),(.22,(38,84,94)),(.40,(118,150,140)),(.52,(236,190,132)),(.62,(250,214,160)),(1,(250,214,160))],y[:,0])
img=np.repeat(sky[:,None,:],W,1)
sx,sy=.69,.50; asp=W/H
d=np.sqrt(((x[None,:]-sx)*asp)**2+(y-sy)**2)
glow=np.exp(-(d/.10)**2)*.75+np.exp(-(d/.34)**1.5)*.5
img+=(np.array([255,232,190])-img)*np.clip(glow,0,1)[...,None]
L=9
for k in range(L):
    t=k/(L-1)
    base=.50+.46*t**1.12; amp=.085+.055*np.sin(t*2.6)
    r=fbm(2.2+1.6*t,9,.50,True)*.7+fbm(1.3,3,.5)*.5
    r=(r-r.mean())/(r.max()-r.min())
    top=base-amp*r*1.5
    if t>.55:
        tr=fbm(520-170*t,2,.6); top-=(tr**2)*.016*(t-.35)
    ker=np.hanning(901); ker/=ker.sum(); soft=np.convolve(np.pad(top,450,mode='edge'),ker,'valid')
    near=ramp([(0,(150,164,150)),(.25,(92,132,128)),(.5,(44,98,96)),(.75,(20,62,62)),(1,(7,30,32))],np.array([t]))[0]
    fog=ramp([(0,(246,212,164)),(.3,(190,186,160)),(.6,(96,140,132)),(1,(26,66,66))],np.array([t]))[0]
    depth=np.clip((y-soft[None,:]+.02)/(.19+.05*t),0,1)
    warm=np.exp(-((x-sx)/.30)**2)*(1-t)**1.6*.55
    c=near[None,None,:]*(1-depth[...,None]**1.3*.62)+fog[None,None,:]*(depth[...,None]**1.3*.62)
    c=c+(np.array([255,214,158])-c)*(warm[None,:,None]*.8)
    a=np.clip((y-top[None,:])*H/1.6+.5,0,1)[...,None]
    img=img*(1-a)+c*a
v=1-.30*((x[None,:]-.5)**2*2.2+(y-.45)**2*1.2); img*=v[...,None]
img+=rng.normal(0,1.5,(H,W,1))
im=Image.fromarray(np.clip(img,0,255).astype(np.uint8))
im.save(OUT/'wallpaper.jpg',quality=93)
lg=im.resize((960,540),Image.LANCZOS).filter(ImageFilter.GaussianBlur(9))
a=np.asarray(lg).astype(float); a=a*.66+np.array([6,30,38])*.26; yy=np.linspace(0,1,540)[:,None,None]; a*=1-.35*yy**2
a=np.asarray(Image.fromarray(np.clip(a,0,255).astype(np.uint8)).resize((1920,1080),Image.BICUBIC)).astype(float)+rng.normal(0,1.1,(1080,1920,1))
Image.fromarray(np.clip(a,0,255).astype(np.uint8)).save(OUT/'login.jpg',quality=93)
im.resize((1920,1080),Image.LANCZOS).save(OUT/'small.jpg',quality=90)
