from PIL import Image, ImageDraw, ImageFont
import os, math
S=1024
im=Image.new("RGB",(S,S),"#0b1422")
p=im.load()
for y in range(S):
 for x in range(S):
  glow=max(0.0,1.0-math.sqrt(((x-300)/850)**2+((y-150)/700)**2))
  t=y/(S-1)
  p[x,y]=(int(9+12*glow-2*t),int(18+18*glow-3*t),int(34+28*glow-4*t))
mask=Image.new("L",(S,S),0); md=ImageDraw.Draw(mask)
md.rounded_rectangle((18,18,1006,1006),radius=190,fill=255)
tile=Image.new("RGB",(S,S),"#101d31"); tp=tile.load()
for y in range(S):
 for x in range(S):
  t=y/(S-1); tp[x,y]=(int(15+7*(1-t)),int(28+10*(1-t)),int(47+16*(1-t)))
im.paste(tile,(0,0),mask); d=ImageDraw.Draw(im)
d.rounded_rectangle((18,18,1006,1006),radius=190,outline="#b98b4d",width=7)
d.rounded_rectangle((43,43,981,981),radius=165,outline="#d9bd83",width=3)
d.arc((55,55,970,970),190,350,fill="#26394b",width=14)
gold="#d9b879"
d.line([(275,430),(512,245),(749,430)],fill=gold,width=15,joint="curve")
d.line([(310,405),(310,620),(405,620)],fill=gold,width=15,joint="curve")
d.line([(405,620),(405,515),(560,515),(560,620),(714,620),(714,405)],fill=gold,width=15,joint="curve")
d.line([(650,320),(650,250),(715,250),(715,372)],fill=gold,width=15,joint="curve")
font="/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
try: f1=ImageFont.truetype(font,104); f2=ImageFont.truetype(font,100)
except OSError: f1=ImageFont.load_default(); f2=ImageFont.load_default()
def centered(txt,y,ft,color):
 b=d.textbbox((0,0),txt,font=ft); d.text(((S-(b[2]-b[0]))/2,y),txt,font=ft,fill=color)
centered("Booking",675,f1,"#e6d3ae"); centered("Home",790,f2,"#d7b574")
os.makedirs("assets/branding",exist_ok=True)
im.save("assets/branding/booking_home_icon.png",optimize=True)
print("Generated Booking Home demo icon")
