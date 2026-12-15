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
   text(im,(960,525),'SIX ON SIX',256)
 if n%12<2:cut(im,n)
 return im
def wardrobe(b):
 im=plate(red)
 k=min(119,int((b-16)*15))
 text(im,(960,473),'CREATE',505,black)
 a=I.open('kit/%04d.png'%k)
 im.paste(a,(0,0),a)
 label(im,'MY PLAYER',106,899)
 if k%30<3:cut(im,k)
 return im
def progression(b):
 if b<28:
  im=zoom(I.open('career.jpg'),1.09+(b-24)*.04,.07,.29)
  label(im,'MY CAREER',1160,891)
 else:
  im=zoom(I.open('ratings.jpg'),1.48+(b-28)*.12,.64,.22)
  label(im,'ATTRIBUTES' if b<30 else 'PERKS',110,886)
  if b>=30:
   d=D.Draw(im)
   for i,word in enumerate(['HEAVY HAND','AIR TIME','QUICKSTEP']):
    x=751+i*372
    d.rectangle((x-160,805,x+160,965),fill=black)
    d.polygon([(x-31,826),(x+31,826),(x+38,857),(x,887),(x-38,857)],fill=red)
    text(im,(x,853),['III','II','I'][i],36)
    text(im,(x,924),word,39)
 return im
def endcard(b):
 im=plate(black)
 z=min(1,(b-64)*2)
 text(im,(960,293),'A N D R E   F O R E M A N ’ S',52,paper,'arialbd')
 text(im,(960,502),'VOLLEYBALL',318,red)
 D.Draw(im).rectangle((208,701,1712,708),fill=red)
 if b>=65:text(im,(960,805),'COMING SOON TO STEAM...',85)
 return zoom(im,1.0+.14*(1-z)**2+.004*(b-64))
# Beat boundaries, camera, impact sample, impact sound
shots=[(8,'load',None),(10,'serve','spike'),(12,'recv','pass'),(14,'set','set'),(16,None,None),
(31,'slam','spike'),(33,'top','block'),(35,'save','pass'),(37,'assist','set'),(39,'outside','spike'),(41,'up','pass'),(43,'fast','block'),(45,None,None),
(49,'bomb','spike'),(51,'receive','pass'),(53,'set2','set'),(55,'final','spike'),(57,'drop','floor'),(58,'left','spike'),(60,'seal','block'),(62,'close','block'),(63,'floor','floor'),(64,None,None)]
counts={k:len(list(Path(k).glob('*.jpg'))) for _,k,_ in shots if k}
def action(b):
 for (a,k,s),(end,_,_) in zip(shots,shots[1:]):
  if a<=b<end:
   u=(b-a)/(end-a)
   f=round((counts[k]-1)*u)
   img=I.open(f'{k}/{f:04d}.jpg')
   z=1.04+.065*u
   if k in ['seal','final','top','fast','floor']:z+=.16*u
   im=zoom(img,z)
   im=im.point([max(0,min(255,round((x-110)*1.17+110+v))) for v in [3,-2,0] for x in range(256)])
   if k in ['slam','final','seal'] and .49<u<.57:im=I.blend(im,plate(paper),.19)
   if k=='set2':label(im,'Y   MIDDLE',113,888)
   return im
def frame(n):
 b=n/30/beat
 if b<8:im=intro(b,n)
 elif 16<=b<24:im=wardrobe(b)
 elif 24<=b<31:im=progression(b)
 elif 45<=b<49:
  im=zoom(I.open('duel/%04d.jpg'%round(151+(b-45)*12.6)),1.03)
  label(im,'LOCAL SPLIT SCREEN',102,845)
 elif b>=64:im=endcard(b)
 else:im=action(b)
 if n<5:im=I.blend(plate(black),im,n/5)
 if n>=867:im=I.blend(im,plate('#000000'),(n-867)/32)
 return im
def sound():
 def decode(p,args=[]):
  return np.frombuffer(sp.check_output([exe,'-loglevel','error',*args,'-i',str(p),'-t','30','-ac','2','-ar','48000','-f','f32le','-']),np.float32).reshape(-1,2)
 music=decode(song,['-ss',str(224*beat)])*.61
 def fx(file,at,level):
  w=decode(root/'assets/audio'/file)
  w=w/(np.max(abs(w))+.00001)
  start=np.argmax(np.max(abs(w),axis=1)>.18)
  w=w[start:]
  j=round(48000*at)
  music[j:j+len(w)]+=w[:len(music)-j]*level
 for (a,k,s),(end,_,_) in zip(shots,shots[1:]):
  if s:fx(dict(spike='spike_smack.wav',block='hand_gym_01.wav',floor='ball_floor.wav',set='set_touch.wav',dig='forearm_contact.wav')['dig' if s=='pass' else s],beat*(a+end)/2,.50 if s in ['spike','floor'] else .36)
 fx('crowd_ooh.wav',32*beat,.14)
 fx('crowd_big_cheer.mp3',63.5*beat,.24)
 music[:2000]*=np.linspace(0,1,2000)[:,None]
 music[-96000:]*=np.linspace(1,0,96000)[:,None]**1.4
 np.clip(music,-.97,.97).astype('f4').tofile('mix.raw')
if __name__=='__main__':
 sound()
 output=Path.home()/'Videos'/'Andre Foremans Volleyball - Steam Teaser.mp4'
 proc=sp.Popen([exe,'-y','-loglevel','error','-f','rawvideo','-pixel_format','rgb24','-video_size','1920x1080','-framerate','30','-i','-','-f','f32le','-ar','48000','-ac','2','-i','mix.raw','-c:v','libx264','-threads','5','-preset','veryfast','-crf','15','-pix_fmt','yuv420p','-vf','scale=out_color_matrix=bt709:out_range=tv','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-c:a','aac','-b:a','320k','-movflags','+faststart',str(output)],stdin=sp.PIPE)
 for n in range(900):
  im=frame(n)
  if n%15==7:im.resize((480,270)).save(f'qc{n:03d}.jpg')
  proc.stdin.write(im.tobytes())
 proc.stdin.close()
 sys.exit(proc.wait())
