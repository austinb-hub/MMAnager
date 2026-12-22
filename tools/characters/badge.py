"""The lettering on the referee's shirt."""
import paths
from PIL import Image,ImageDraw,ImageFont
F=lambda s:ImageFont.truetype(paths.REPO+'assets/fonts/Archivo-SemiCondensedBold.ttf',s)
im=Image.new('L',(1024,256),0);d=ImageDraw.Draw(im);b=d.textbbox((0,0),'REFEREE',font=F(214));f=F(int(214*min(1,980/(b[2]-b[0]))));b=d.textbbox((0,0),'REFEREE',font=f)
d.text((512-(b[0]+b[2])/2,128-(b[1]+b[3])/2),'REFEREE',font=f,fill=255);im.save(paths.OUT+'ref_back.png')
