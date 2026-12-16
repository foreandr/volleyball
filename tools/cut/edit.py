from PIL import Image as I,ImageDraw as D,ImageFont as F,ImageOps
from pathlib import Path
import math,numpy as np,subprocess as sp,imageio_ffmpeg as ff,os,sys,functools
root=Path(__file__).resolve().parents[2]
os.chdir(Path.home()/'Videos/VolleyCut')
song=next((Path.home()/'Downloads').glob('Matryoshka - Extended *mp3'))
exe=ff.get_ffmpeg_exe()
W,H=1920,1080
size=(W,H)
red='#f30921';paper='#f5f2e9';black='#09090c'
beat=60/145
def plate(c):return I.new('RGB',size,c)
@functools.lru_cache(None)
def font(sz,face):return F.truetype('C:/Windows/Fonts/'+face+'.ttf',sz)
def text(im,xy,msg,sz,col=paper,face='impact',anchor='mm'):
 D.Draw(im).text(xy,msg,font=font(sz,face),fill=col,anchor=anchor)
def zoom(im,z=1,x=.5,y=.5):
 w,h=im.size
 dx=w-w/z;dy=h-h/z
 return im.resize(size,I.Resampling.BILINEAR,box=(dx*x,dy*y,w-dx*(1-x),h-dy*(1-y)))
def label(im,s,x=95,y=850):
 d=D.Draw(im)
 w=int(font(85,'impact').getlength(s))
 d.polygon([(x-6,y-52),(x+w+66,y-52),(x+w+46,y+58),(x-26,y+58)],fill=black)
 d.polygon([(x-6,y-52),(x+6,y-52),(x-14,y+58),(x-26,y+58)],fill=red)
 text(im,(x+24,y),s,85,paper,'impact','lm')
def cut(im,n):
 for j in range(3):
  y=(n*183+j*371)%1000
  im.paste(im.crop((0,y,W,y+23+j*8)),((1-2*(j%2))*(42+j*28),y))
@functools.lru_cache(20)
def face(k,j):
 a=I.open(f'face{k}-{j}.png').convert('RGBA')
 v=ImageOps.grayscale(a)
 v=ImageOps.autocontrast(v,cutoff=1)
 b=ImageOps.colorize(v,'#020205','#9b2224',mid='#190c10',midpoint=95)
 im=plate(red);im.paste(b,(0,0),a)
 return im
def intro(b,n):
 j=int(b)
 im=face([1,7,9,0,5,1,3,7][j],[0,0,2,0,2,1,0,0][j])
 im=zoom(im,1+.09*b%0.09)
 if 4<=b<7:
  im=plate(black)
  for m in range(min(3,int((b-4)*2)+1)):
   piece=face([1,3,7][m],1)
   im.paste(piece.crop((0,[325,370,282][m],W,[325,370,282][m]+328)),(int((b-5)*40*(-1)**m),36+m*340))
  if b>=6:
   im=I.blend(im,plate(black),.46)
   text(im,(960,525),'VOLLEYBALL',245)
 if n%12<2:cut(im,n)
 return im
def wardrobe(n):
 im=plate(red)
 k=min(36,n-math.ceil(7*beat*30))
 a=I.open(f'kit15/{k:04d}.png')
 im.paste(a,(0,0),a)
 text(im,(90,460),'CREATE',187,black,'impact','lm')
 text(im,(92,627),'CUSTOM',165,black,'impact','lm')
 text(im,(1825,535),'CHARACTER',137,black,'impact','rm')
 return im

def toss_pair(b):
 t=(b-10)/2
 im=plate(black)
 for j in [0,1]:
  frame=round((13 if j==0 else 3)+24*t)
  pic=I.open(f'toss{j}/{frame:04d}.jpg')
  center=1020 if j==0 else 893
  width=round(431-26*t)
  height=round(width*1.13)
  mid=524-25*t
  panel=pic.resize((956,1080),I.Resampling.LANCZOS,box=(center-width,mid-height,center+width,mid+height))
  im.paste(panel,(j*964,0))
 return im
@functools.lru_cache(None)
def logo(name):
 return I.open(name+'.png').convert('RGBA').resize((104,104),I.Resampling.LANCZOS)
def endcard(b):
 im=plate(black)
 z=min(1,(b-64)*2)
 text(im,(960,223),'A N D R E   F O R E M A N ’ S',52,paper,'arialbd')
 text(im,(960,435),'VOLLEYBALL',318,red)
 D.Draw(im).rectangle((208,626,1712,633),fill=red)
 if b>=64.4:
  text(im,(960,720),'COMING SOON TO',73)
  for name,x in [('steam',528),('xbox',1043)]:
   mark=logo(name)
   im.paste(mark,(x,803),mark)
   text(im,(x+128,855),name.upper(),67,paper,'arialbd','lm')
  D.Draw(im).rectangle((960,816,962,895),fill='#69686c')
 return zoom(im,1.0+.14*(1-z)**2+.004*(b-64))
# Each skill gets four beats, divided evenly across its clips.
groups={
 'HITTING':('drive9','angle9'),
 'SETTING':('set','setQuick'),
 'BLOCKING':('roof9','seal9'),
 'SERVING':('clubServe12','serve','clubJump12','bomb'),
}
shots=[(12,'premier12'),(15,'sixWide'),(18,'park'),(22,'sand9'),(26,'vollace'),(33,'shortcourt9'),
       (36,None),(42,'line9')]
titles={}
for group,(title,clips) in enumerate(groups.items()):
 for i,clip in enumerate(clips):
  start=44+4*group+4*i/len(clips)
  titles[start]=title
  shots.append((start,clip))
shots.extend([(60,'sand9'),(62,'kill12'),(64,'stands15'),(67,None)])
# Caption only the first appearance of each venue or mode.
titles.update({12:'STADIUM',15:'GYM',18:'GRASS',22:'BEACH',26:'VOLLACE',33:'SHORT COURT'})
counts={k:len(list(Path(k).glob('*.jpg'))) for _,k in shots if k}

# Keep the closest rendered floor sample even when downsampling to 30 fps.
floor_samples={'line9':36,'drive9':35,'kill12':35,'angle9':35,'roof9':35,'seal9':36,'sand9':39,'shortcourt9':42}
def action(b):
 for (a,k),(end,_) in zip(shots,shots[1:]):
  if a<=b<end:
   u=(b-a)/(end-a)
   if k=='sixWide':u=.31+.69*u
   f=round((counts[k]-1)*u)
   if k in floor_samples:
    impact=floor_samples[k]
    tick=(a+(end-a)*impact/(counts[k]-1))*beat*30
    if round(b*beat*30)==round(tick):f=impact
   img=I.open(f'{k}/{f:04d}.jpg')
   z=1. if k in ('shortcourt9','vollace','sixWide','park','sand9') else 1.02+.047*u
   if k=='premier12':z=1.
   if a==60:z=1.12+.10*u
   if a==62:z=1.06+.05*u
   if a==64:z=1.
   im=zoom(img,z)
   im=im.point([max(0,min(255,round((x-110)*1.17+110+v))) for v in [3,-2,0] for x in range(256)])
   if a in titles:label(im,titles[a],96,117)
   return im

def frame(n):
 b=n/30/beat
 if b<7:im=intro(b,n)
 elif b<10:im=wardrobe(n)
 elif b<12:im=toss_pair(b)
 elif 36<=b<39:
  t=b-int(b)
  if b<37:im=zoom(I.open('navarro.jpg'),1.02+t*.045,.44,.25)
  elif b<38:im=zoom(I.open('ratings.jpg'),1.26+t*.045,.97,.52)
  else:im=zoom(I.open('perkboard12.jpg'),1.83+t*.07,.5,.355)
  label(im,'CAREER MODE')
 elif 39<=b<42:
  im=zoom(I.open('duel/%04d.jpg'%round(151+(b-39)*16)),1.12,.5,.03)
  label(im,'SPLIT SCREEN OR ONLINE PLAY',102,847)
 elif b>=67:im=endcard(b-3)
 else:im=action(b)
 if n<5:im=I.blend(plate(black),im,n/5)
 if n>=867:im=I.blend(im,plate('#000000'),(n-867)/32)
 return im

def sound():
 def decode(p,args=[]):
  return np.frombuffer(sp.check_output([exe,'-loglevel','error',*args,'-i',str(p),'-t','30','-ac','2','-ar','48000','-f','f32le','-']),np.float32).reshape(-1,2)
 music=decode(song,['-ss',str(224*beat)])*.86
 music[:2000]*=np.linspace(0,1,2000)[:,None]
 # Bring up the arena on the final kill, then let the tail decay under the title.
 start=round(63.52*beat*48000)
 tail=music[start:]
 t=np.arange(len(tail))/48000
 tail*=1-.49*np.clip(t/.35,0,1)[:,None]
 for name,gain in [('crowd_chant.mp3',.72),('point_cheer.ogg',1.38)]:
  crowd=decode(root/'assets/audio'/name)[:len(tail)]
  sec=t[:len(crowd)]
  env=np.clip(sec/.12,0,1)*np.clip((3.2-sec)/1.94,0,1)**1.35
  tail[:len(crowd)]+=crowd*(gain*env[:,None])
 tail[:]=.95*np.tanh(tail/.95)
 music[-96000:]*=np.linspace(1,0,96000)[:,None]**1.4
 np.clip(music,-.97,.97).astype('f4').tofile('mix.raw')
if __name__=='__main__':
 sound()
 output=Path.home()/'Videos'/'Andre Foremans Volleyball - Steam Teaser v15.mp4'
 proc=sp.Popen([exe,'-y','-loglevel','error','-f','rawvideo','-pixel_format','rgb24','-video_size','1920x1080','-framerate','30','-i','-','-f','f32le','-ar','48000','-ac','2','-i','mix.raw','-c:v','libx264','-threads','5','-preset','veryfast','-crf','15','-pix_fmt','yuv420p','-vf','scale=out_color_matrix=bt709:out_range=tv','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-c:a','aac','-b:a','320k','-movflags','+faststart',str(output)],stdin=sp.PIPE)
 for n in range(900):
  im=frame(n)
  if n%15==7:im.resize((480,270)).save(f'v15qc{n:03d}.jpg')
  proc.stdin.write(im.tobytes())
  if n%90==0:print(n,flush=True)
 proc.stdin.close()
 sys.exit(proc.wait())
