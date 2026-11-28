from PIL import Image, ImageDraw
import math
S=1024
im=Image.new('RGBA',(S,S),(16,35,63,255)); d=ImageDraw.Draw(im)
mask=Image.new('L',(S,S),0); ImageDraw.Draw(mask).rounded_rectangle((0,0,S-1,S-1),radius=232,fill=255)
im.putalpha(mask); d=ImageDraw.Draw(im)
def arc(points,color,width):
    d.line(points,fill=color,width=width,joint='curve')
def bezier(p0,p1,p2,p3,n=50):
    out=[]
    for i in range(n+1):
        t=i/n; u=1-t
        out.append((int(u**3*p0[0]+3*u*u*t*p1[0]+3*u*t*t*p2[0]+t**3*p3[0]),int(u**3*p0[1]+3*u*u*t*p1[1]+3*u*t*t*p2[1]+t**3*p3[1])))
    return out
teal=(18,184,176,255); lime=(180,232,90,255); white=(245,248,252,255)
arc(bezier((336,230),(495,114),(719,161),(783,352)),teal,48)
d.line([(783,352),(713,326)],fill=teal,width=48); d.line([(783,352),(809,282)],fill=teal,width=48)
arc(bezier((710,794),(527,912),(303,849),(240,665)),lime,48)
d.line([(240,665),(309,690)],fill=lime,width=48); d.line([(240,665),(214,736)],fill=lime,width=48)
# Center Z
z=[(382,370),(656,370),(656,435),(478,648),(658,648),(658,726),(350,726),(350,661),(532,448),(382,448),(382,370)]
d.polygon(z,fill=white)
im.resize((512,512),Image.Resampling.LANCZOS).save('assets/zeeconvertaio-icon.ico',sizes=[(256,256),(128,128),(64,64),(48,48),(32,32),(16,16)])
