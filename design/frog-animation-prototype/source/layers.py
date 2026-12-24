from PIL import Image,ImageDraw,ImageFont,ImageFilter
import numpy as np, json
from scipy.ndimage import gaussian_filter as G, label, binary_dilation as DL
S='/private/tmp/claude-501/s/928268643403/scratchpad/';A=S+'art/';O=S+'page/img/'
def up(im,k=2):
    # premultiplied upscale so edges stay clean
    a=np.asarray(im.convert('RGBA')).astype(np.float32);al=a[...,3:]/255;p=np.dstack([a[...,:3]*al,a[...,3:]])
    ch=[np.asarray(Image.fromarray(p[...,i]).resize((im.width*k,im.height*k),Image.LANCZOS)) for i in range(4)]
    q=np.dstack(ch);A2=np.clip(q[...,3:],0,255);rgb=np.where(A2>1,q[...,:3]/np.maximum(A2/255,1e-3),0)
    r=Image.fromarray(np.dstack([np.clip(rgb,0,255),A2]).astype(np.uint8),'RGBA');b=r.split()
    c=Image.merge('RGB',b[:3]).filter(ImageFilter.UnsharpMask(1.6,70,0));return Image.merge('RGBA',(*c.split(),b[3]))
o,m,c=[Image.open(A+f+'.png').convert('RGBA') for f in('open','mid','close')]
up(o).save(O+'open2.webp',quality=92,method=6);up(c).save(O+'close2.webp',quality=92,method=6)
a,d=np.asarray(o).astype(int),np.asarray(c).astype(int);df=np.abs(a-d).max(2)>40
eyes=[]
for x0,x1 in((205,268),(362,428)):
    xs=[];t=[];b=[]
    for x in range(x0,x1):
        ys=np.where(df[:97,x])[0]
        if len(ys)>6:xs.append(x);t.append(int(ys.min()));b.append(int(ys.max()))
    k=np.linspace(0,len(xs)-1,15).round().astype(int);eyes.append([[xs[i],t[i],b[i]] for i in k]);print('eye',xs[0],xs[-1],min(t),max(b))
json.dump(eyes,open(S+'page/eyes.json','w'),separators=(',',':'))
# ---- stopwatch frog ----
q=Image.open(S+'legacy2014/WeatherFrog/Images.xcassets/system/waiting-frog-portrait.imageset/waitingFrogPortrait@2x.png').convert('RGBA');print('portrait corner',q.getpixel((2,2)))
w=Image.open(A+'wait.png').convert('RGB');W=np.asarray(w).astype(np.float32);H,V=W.shape[:2];yy,xx=np.mgrid[:H,:V]
P=lambda x,y:(90+x/2,330+y/2)
def poly(pts,k=4):
    im=Image.new('L',(V*k,H*k));ImageDraw.Draw(im).polygon([(x*k,y*k) for x,y in pts],fill=255);return im.resize((V,H),Image.LANCZOS)
hand=[P(692,232),P(457,658),P(521,737)];small=[P(471,713),P(443,732),P(520,782)]
red=(W[...,0]-np.maximum(W[...,1],W[...,2])>14)
hm=np.asarray(poly(hand))/255.;sm=np.asarray(poly(small))/255.
def cut(mask,f):
    al=mask.copy();im=Image.fromarray(np.dstack([W,al*255]).clip(0,255).astype(np.uint8),'RGBA');im.crop((300,430,460,730)).save(O+f)
    return im
cut(hm,'hand.webp');cut(sm,'small.webp')
# clean dial: fill hands, "60" and the small ring from the smooth paint around them
hole=DL((hm>.02)|(sm>.02),iterations=3)
cx,cy=P(469,731);rr=np.hypot(xx-cx,yy-cy);hole|=(abs(rr-35.5)<4)
x0,y0=P(596,284);x1,y1=P(684,372);hole|=((xx>x0)&(xx<x1)&(yy>y0)&(yy<y1))
inside=np.hypot(xx-355.5,yy-627)<194
gray=W.min(2);known=(inside&~hole&(gray>205)).astype(np.float32)
fill=np.dstack([G(W[...,i]*known,11)/np.maximum(G(known,11),1e-4) for i in range(3)])
soft=G((hole&inside).astype(np.float32),.8)[...,None];C=W*(1-soft)+fill*soft
im=Image.fromarray(C.clip(0,255).astype(np.uint8));k=4;ov=Image.new('RGBA',(V*k,H*k));dr=ImageDraw.Draw(ov)
dr.ellipse([(cx-35)*k,(cy-35)*k,(cx+35)*k,(cy+35)*k],outline=(168,168,168,255),width=8)
dr.line([(P(683,228)[0]*k,P(683,228)[1]*k),(P(655,298)[0]*k,P(655,298)[1]*k)],fill=(140,140,140,255),width=5)
ft=ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc',int(31*k));t=Image.new('RGBA',(60*k,46*k));ImageDraw.Draw(t).text((30*k,23*k),'60',font=ft,fill=(126,126,126,255),anchor='mm');t=t.rotate(-14,resample=Image.BICUBIC,expand=True)
tx,ty=P(638,331);ov.alpha_composite(t,(int(tx*k-t.width/2),int(ty*k-t.height/2)))
im=im.convert('RGBA');im.alpha_composite(ov.resize((V,H),Image.LANCZOS))
# paper = white connected to the border; everything enclosed (eyes, highlights) stays
R=np.hypot(xx-355.5,yy-627);B=np.asarray(im).astype(np.float32)[...,:3].copy()
paper=(B.min(2)>206)&(np.ptp(B,axis=2)<9)&(R>253.5)
lb,_=label(paper);bg=lb==lb[2,2]
al=np.where(bg,np.clip((255-B.min(2))/255*1.0,0,1),1.);al=np.minimum(al,1);rgb=np.where((bg&(al>0))[...,None],0,B)
al=np.where(bg,al,G((~bg).astype(np.float32),.6).clip(0,1)*(~bg)+0);al=np.where(~bg&(al>.98),1,al)
org=DL((np.ptp(B,axis=2)>40)&(yy>800)&(R>246),iterations=2)&(R>246)&~bg
for n,(fx0,fx1) in(('footl',(80,260)),('footr',(480,665))):
    z=org&(xx>fx0)&(xx<fx1)
    Image.fromarray(np.dstack([B,al*255*z]).clip(0,255).astype(np.uint8),'RGBA').crop((fx0,800,fx1,940)).save(O+n+'.webp',quality=92,method=6)
under=org&(yy>800);al=np.where(under&(R>254),0,al);rim=under&(R<=254);rgb=np.where(rim[...,None],np.array([200,200,200.]),rgb)
Image.fromarray(np.dstack([rgb,al*255]).clip(0,255).astype(np.uint8),'RGBA').save(O+'watch.webp',quality=92,method=6)
# review sheet
z=Image.new('RGBA',(1500,1024),(15,61,46,255));f=Image.open(O+'watch.webp').convert('RGBA');z.alpha_composite(f,(0,0));z.alpha_composite(f.crop((130,390,590,860)).resize((690,705),Image.LANCZOS),(790,0))
for i,n in enumerate(('hand','small')):
    h=Image.open(O+n+'.webp').convert('RGBA');z.alpha_composite(h,(800+i*180,740))
for i,n in enumerate(('footl','footr')):z.alpha_composite(Image.open(O+n+'.webp'),(1060+i*200,780))
z.convert('RGB').save(A+'layers.png')
