import numpy as np,cv2,random,wave
from PIL import Image,ImageDraw,ImageFont,ImageFilter
G='/home/claude/mmanager/assets/';T=G+'textures/';rng=np.random.default_rng(2);random.seed(2)
F=lambda s:ImageFont.truetype(G+'fonts/Archivo-CondensedBlackItalic.ttf',s)
def noise(n,o=5,seed=0):
    r=np.random.default_rng(seed);a=np.zeros((n,n),np.float32);w=1;t=0
    for i in range(o):
        k=4*2**i;s=r.random((k,k),np.float32);s=np.pad(s,1,mode='wrap');b=cv2.resize(s,None,fx=n/k,fy=n/k,interpolation=cv2.INTER_CUBIC);p=int(n/k);a+=b[p:p+n,p:p+n]*w;t+=w;w*=.55
    return a/t
def normal(h,s):
    dx=(np.roll(h,-1,1)-np.roll(h,1,1))*s;dy=(np.roll(h,-1,0)-np.roll(h,1,0))*s;n=np.dstack([-dx,dy,np.ones_like(h)]);n/=np.linalg.norm(n,axis=2,keepdims=True);return ((n*.5+.5)*255).astype(np.uint8)
def save(n,a):Image.fromarray(a).save(T+n)
# brick 1024 = 2 m
N=1024;h=np.zeros((N,N),np.float32);al=np.zeros((N,N,3),np.float32)+np.array([.36,.33,.31]);rows=24;bh=N/rows
for r in range(rows):
    cols=8;bw=N/cols
    for c in range(cols+1):
        x0=c*bw-(bw/2 if r%2 else 0);k=random.uniform(.78,1.12);t=np.array([.47,.235,.185])*k+rng.normal(0,.012,3)
        y0,y1=int(r*bh+3),int((r+1)*bh-3);X0,X1=int(x0+3),int(x0+bw-3)
        for off in(0,N):
            a,b=max(0,X0+off),min(N,X1+off)
            if a<b:al[y0:y1,a:b]=t;h[y0:y1,a:b]=.8+random.uniform(-.08,.08)
h=cv2.GaussianBlur(h,(0,0),1.6);n1=noise(N,6,1);h+=n1*.35;al*=(.72+.55*n1)[...,None];save('brick.png',(np.clip(al,0,1)*255).astype(np.uint8));save('brick_n.png',normal(h,5))
# rubber floor
n2=noise(N,7,3);sp=(rng.random((N,N))>.985).astype(np.float32);sp=cv2.GaussianBlur(sp,(0,0),.9);f=np.array([.085,.095,.11])*(.75+.5*n2)[...,None]+sp[...,None]*np.array([.16,.18,.2]);save('rubber.png',(np.clip(f,0,1)*255).astype(np.uint8));save('rubber_n.png',normal(noise(N,8,9)*1.0,6))
# skin detail normal (pores) + sweat mask
p=cv2.GaussianBlur(rng.random((512,512)).astype(np.float32),(0,0),1.1);p=(p-p.mean())*3+noise(512,4,4)*.6;save('skin_n.png',normal(p,2.2))
d=np.zeros((512,512),np.float32)
for _ in range(700):
    x,y,r=random.random()*512,random.random()*512,random.uniform(1.5,5)
    for ox in(-512,0,512):
        for oy in(-512,0,512):cv2.circle(d,(int(x+ox),int(y+oy)),int(r),float(random.uniform(.5,1)),-1,cv2.LINE_AA)
save('sweat.png',(np.clip(cv2.GaussianBlur(d,(0,0),1),0,1)*255).astype(np.uint8))
# cloth weave
yy,xx=np.mgrid[0:512,0:512];w=np.sin(xx*np.pi/4)*np.sin(yy*np.pi/4)*.25+noise(512,4,8)*1.2;save('cloth_n.png',normal(w.astype(np.float32),2.5))
# fence, one diamond per tile
im=Image.new('L',(1024,1024),0);dr=ImageDraw.Draw(im)
for i in range(-4,8):
    dr.line((i*256,0,i*256+1024,1024),fill=255,width=26);dr.line((i*256+1024,0,i*256,1024),fill=255,width=26)
im=im.resize((512,512),Image.LANCZOS);a=np.array(im);save('fence.png',np.dstack([np.full_like(a,38)]*3+[a]))
# arena canvas, 9.6 m
C=2048;im=Image.new('RGB',(C,C),(198,200,201));dr=ImageDraw.Draw(im);c=C//2
def ring(r,w,col):dr.ellipse((c-r,c-r,c+r,c+r),outline=col,width=w)
ring(905,16,(28,38,56));ring(360,9,(28,38,56))
def word(t,s,y,col,ang=0):
    f=F(s);w=dr.textlength(t,font=f);l=Image.new('RGBA',(int(w)+60,int(s*1.3)),(0,0,0,0));ImageDraw.Draw(l).text((30,0),t,font=f,fill=col);im.paste(l,(int(c-w/2-30),int(y)),l)
word('IRONWORKS',210,c-150,(28,38,56,255));word('FIGHTING CHAMPIONSHIP',74,c+58,(176,40,32,255))
for a,t in((0,'GABLE TAPE'),(90,'NORTHLINE'),(180,'GABLE TAPE'),(270,'NORTHLINE')):
    f=F(96);w=int(dr.textlength(t,font=f));l=Image.new('RGBA',(C,C),(0,0,0,0));ImageDraw.Draw(l).text((c-w/2,c+500),t,font=f,fill=(28,38,56,205));l=l.rotate(a);im.paste(l,(0,0),l)
sm=Image.new('RGBA',(C,C),(0,0,0,0));s=ImageDraw.Draw(sm)
for _ in range(160):
    x,y=random.gauss(c,380),random.gauss(c,380);a=random.random()*6.3;l=random.randint(20,130);s.line((x,y,x+l*np.cos(a),y+l*np.sin(a)),fill=(80,82,88,random.randint(12,34)),width=random.randint(3,12))
for _ in range(30):
    x,y=random.gauss(c,220),random.gauss(c,220);r=random.choice([2,3,3,5]);s.ellipse((x-r,y-r,x+r,y+r),fill=(110,24,20,130))
sm=sm.filter(ImageFilter.GaussianBlur(1.5));im.paste(sm,(0,0),sm);a=np.array(im).astype(np.float32)*(.93+.12*noise(C,7,11))[...,None];save('canvas.png',np.clip(a,0,255).astype(np.uint8))
# soft round sprite, dust, halo
yy,xx=np.mgrid[-1:1:128j,-1:1:128j];r=np.sqrt(xx*xx+yy*yy);a=(np.clip(1-r,0,1)**2*255).astype(np.uint8);save('soft.png',np.dstack([np.full_like(a,255)]*3+[a]))
# blueprint sheet
im=Image.new('RGB',(1000,640),(28,66,116));dr=ImageDraw.Draw(im)
for i in range(0,1000,40):dr.line((i,0,i,640),fill=(44,86,140),width=1)
for i in range(0,640,40):dr.line((0,i,1000,i),fill=(44,86,140),width=1)
L=(214,228,244)
dr.rectangle((90,80,900,500),outline=L,width=6);dr.rectangle((130,120,420,330),outline=L,width=4);dr.regular_polygon((700,260,130),10,outline=L,width=4);[dr.ellipse((150+i*80,400,190+i*80,440),outline=L,width=4) for i in range(4)];dr.arc((420,440,540,560),180,270,fill=L,width=4);dr.text((560,540),'THE GYM',font=F(80),fill=L);im.save('/home/claude/bl/t_blue.png')
# ---- sound
SR=44100
def sv(n,x,g=.9):
    x=np.asarray(x,float);x=x/np.abs(x).max()*g;w=wave.open(G+f'audio/{n}.wav','wb');w.setnchannels(1);w.setsampwidth(2);w.setframerate(SR);w.writeframes((x*32767).astype('<i2').tobytes());w.close()
t=lambda d:np.arange(int(SR*d))/SR
def bp(x,lo,hi):
    f=np.fft.rfft(x);q=np.fft.rfftfreq(len(x),1/SR);m=1/(1+(q/hi)**6)*(1-1/(1+(q/max(lo,1))**6));return np.fft.irfft(f*m,len(x))
def punch(f0,d,slap,seed):
    r=np.random.default_rng(seed);x=t(d);b=np.sin(2*np.pi*(f0*x+f0*1.2*(1-np.exp(-x*40))/40))*np.exp(-x*22);s=bp(r.normal(size=len(x)),500,4200)*np.exp(-x*75)*slap;return b+s
for i in range(3):sv(f'hit_{i}',punch(95-i*9,.32,5+i,i))
sv('hit_heavy',punch(58,.55,9,7)+np.pad(punch(120,.25,8,8),(0,int(SR*.55)-int(SR*.25))))
sv('block',punch(150,.18,2.5,9),.6);sv('body',punch(70,.4,2,10));x=t(.9);sv('slam',punch(44,.9,3,12)+bp(rng.normal(size=len(x)),40,320)*np.exp(-x*7)*3)
x=t(.22);sv('whoosh',bp(rng.normal(size=len(x)),500,2600)*np.sin(np.pi*x/.22)**2,.35)
x=t(2.6);bell=sum(a*np.sin(2*np.pi*f*x)*np.exp(-x*d) for f,a,d in((830,1,1.6),(1246,.6,2.2),(2093,.5,3.5),(2811,.3,5),(415,.4,1.2)));sv('bell',np.pad(bell,(0,int(SR*.4)))+np.pad(bell,(int(SR*.4),0))*.95,.7)
def crowd(d,lvl,seed):
    r=np.random.default_rng(seed);n=int(SR*d);x=bp(r.normal(size=n+SR),180,1500);k=np.repeat(r.random(n//2205+40),2205)[:n+SR];k=np.convolve(k,np.ones(8000)/8000,'same');x=x*(.55+.9*k);v=bp(r.normal(size=n+SR),600,900)*.8;x+=v*np.roll(k,9000);f=np.linspace(0,1,SR);y=x[:n].copy();y[:SR]=y[:SR]*f+x[n:n+SR]*(1-f);return y*lvl
sv('crowd',crowd(8,1,21),.5);c=crowd(3.2,1,22);e=t(3.2);sv('roar',c*np.minimum(1,e*6)*np.exp(-np.maximum(0,e-.9)*1.3),.9);sv('ooh',bp(crowd(1.5,1,23),250,900)*np.sin(np.pi*np.minimum(1,t(1.5)/1.5))**1.3,.7)
def click(f,d):x=t(d);return np.sin(2*np.pi*f*x)*np.exp(-x*60)+bp(rng.normal(size=len(x)),1500,6000)*np.exp(-x*160)*.8
sv('ui_tap',click(420,.09),.45);sv('ui_open',np.concatenate([click(300,.05),click(520,.12)]),.45);sv('ui_no',np.concatenate([click(190,.07),click(150,.12)]),.5)
x=t(.5);sv('cash',sum(np.sin(2*np.pi*f*x)*np.exp(-x*12) for f in(1568,2093,3136)),.4)
x=t(1.6);ri=(np.sin(2*np.pi*440*x)+np.sin(2*np.pi*480*x))*((x%.1)<.05)*(x<1.2);sv('phone',ri,.35)
x=t(.7);sv('good',sum(np.sin(2*np.pi*f*x)*np.exp(-np.maximum(0,x-i*.09)*7)*(x>i*.09) for i,f in enumerate((523,659,784))),.4);sv('bad',sum(np.sin(2*np.pi*f*x)*np.exp(-np.maximum(0,x-i*.13)*7)*(x>i*.13) for i,f in enumerate((392,311))),.4)
x=t(12);sv('room',bp(rng.normal(size=len(x)),30,160)*.5+np.sin(2*np.pi*120*x)*.02,.10)
