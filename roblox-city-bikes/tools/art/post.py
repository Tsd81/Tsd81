"""Colour, glow and title. python post.py in.png out.png WxH font.ttf|- """
import sys
from PIL import Image,ImageEnhance,ImageFilter,ImageDraw,ImageFont,ImageChops
import numpy as np
a,b,size,font=sys.argv[1:5]; W,H=map(int,size.split("x"))
im=Image.open(a).convert("RGB")
x=np.asarray(im).astype(float)/255; glow=np.clip((x[...,2:]-.8)/.2,0,1)*x*.6
g=Image.fromarray((glow*255).astype("uint8")).filter(ImageFilter.GaussianBlur(im.width/70)); im=ImageChops.screen(im,ImageEnhance.Brightness(g).enhance(.8))
im=ImageEnhance.Color(im).enhance(1.38); im=ImageEnhance.Contrast(im).enhance(1.07); im=ImageEnhance.Brightness(im).enhance(1.1)
im=im.resize((W,H),Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.2,60,2))
if font!="-":
    q=2; L=Image.new("RGBA",(W*q,H*q),(0,0,0,0)); d=ImageDraw.Draw(L)
    for t,y,sz,top,bot in (("WHEELIE",150,205,(255,238,70),(255,150,20)),("OUTLAWS",310,205,(255,255,255),(205,220,240))):
        f=ImageFont.truetype(font,int(sz*q*H/1080)); X=int(W*q*.78); Y=int(y*q*H/1080)
        d.text((X+10*q,Y+12*q),t,font=f,anchor="mm",fill=(0,0,0,190),stroke_width=14*q,stroke_fill=(0,0,0,190))
        d.text((X,Y),t,font=f,anchor="mm",fill=(12,14,22,255),stroke_width=14*q,stroke_fill=(12,14,22,255))
        m=Image.new("L",L.size,0); ImageDraw.Draw(m).text((X,Y),t,font=f,anchor="mm",fill=255); bb=m.getbbox()
        r=np.zeros((L.height,L.width,4),"uint8"); k=np.clip((np.arange(L.height)-bb[1])/(bb[3]-bb[1]),0,1)[:,None]
        r[...,:3]=(np.array(top)*(1-k)+np.array(bot)*k)[:,None,:]; r[...,3]=255; L.paste(Image.fromarray(r),(0,0),m); d=ImageDraw.Draw(L)
    L=L.rotate(4,Image.BICUBIC,center=(W*q*.78,H*q*.21)).resize((W,H),Image.LANCZOS); im=im.convert("RGBA"); im.alpha_composite(L); im=im.convert("RGB")
im.save(b)
