"""Waiting (stopwatch) frog: cuts the drumming fingers and one cheek finger, rebuilds what is behind them, fits painted lids."""
from PIL import Image,ImageDraw
import numpy as np,json
from scipy.ndimage import gaussian_filter as G,binary_dilation as DL,binary_fill_holes as FH,binary_closing as CL,binary_opening as OP,label
S='/private/tmp/claude-501/s/928268643403/scratchpad/';O=S+'page/img/'
src=Image.open(S+'page/watch-before.webp').convert('RGBA');W=np.asarray(src).astype(np.float32);H,V=W.shape[:2];yy,xx=np.mgrid[:H,:V].astype(np.float32)
R,Gn,B,Al=[W[...,i] for i in range(4)]
CX,CY=355.5,627.
def poly(pts,k=4):
    im=Image.new('L',(V*k,H*k));ImageDraw.Draw(im).polygon([(x*k,y*k) for x,y in pts],fill=255);return np.asarray(im.resize((V,H),Image.LANCZOS)).astype(np.float32)/255
orange=(R-B>25)&(R>=Gn+4)&(Al>200)
B12=[(310,396),(335,392),(350,384),(365,379.5),(380,376.5),(400,372.5),(420,370.5),(445,371)]
B23=[(353.5,475),(353.5,436),(356,424),(371,404.5),(390,392.5),(410,388.5),(427,386.5),(450,386)]
B34=[(392,480),(392,445),(398,430),(411,415),(430,404),(453.5,397),(475,396)]
FING=[dict(n='f1',poly=[(305,350),(450,350)]+B12[::-1],piv=(430,369),d=(-1,-.05)),
      dict(n='f2',poly=B12+B23[::-1]+[(305,475)],piv=(428,379),d=(-1,.02)),
      dict(n='f3',poly=B23+B34[::-1],piv=(446,391),d=(-.97,.22)),
      dict(n='f4',poly=B34+[(500,404),(500,480)],piv=(468,402),d=(-.9,.42)),
      dict(n='f5',poly=[(204,322),(203,300),(206,288),(213,283.5),(223,280),(232,277.5),(238,271),(250,264),(272,268),(272,300),(236,298),(226,306),(226,318),(234,334),(208,336)],piv=(219,328),d=(0,-1))]
hole=np.zeros((H,V),np.float32);out={};allf=np.zeros((H,V),bool)
for f in FING:
    m=orange&(poly(f['poly'])>.5);m=FH(CL(m,iterations=1));lb,n=label(m)
    if n>1: m=lb==np.argmax(np.bincount(lb.ravel())[1:])+1
    allf|=DL(m,iterations=2);a=G(m.astype(np.float32),.65);dx,dy=np.array(f['d'])/np.hypot(*f['d']);p=(xx-f['piv'][0])*dx+(yy-f['piv'][1])*dy
    al=a*np.clip((p+6)/12,0,1)                                   # finger fades out inside the palm
    hole=np.maximum(hole,G(DL(m,iterations=3).astype(np.float32),.8)*np.clip((p-9)/7,0,1))   # palm stays until the finger is fully opaque
    f['m'],f['fade']=m,np.clip((p+6)/12,0,1)
hole=np.maximum(hole,np.clip((9-np.hypot(xx-434.5,yy-446))/3,0,1))   # leftover speck of the old red hand
nb=OP(orange&~allf&(xx<262),iterations=1);hole*=1-G(DL(nb,iterations=1).astype(np.float32),.6).clip(0,1)   # neighbours on the cheek stay
# --- rebuild behind the fingers: along the rings on the watch, smoothly on the skin
rad=np.hypot(xx-CX,yy-CY);th=np.arctan2(yy-CY,xx-CX);known=~DL(orange,iterations=3)&(Al>250)&~((rad<197)&((xx>415)|(np.abs(xx-333.5)<4)))
fill=W[...,:3].copy();need=(hole>.004)&(rad<=252.5)
nr=int(np.ceil(2*np.pi*254));A=(np.arange(nr)/nr*2*np.pi)-np.pi
from scipy.ndimage import map_coordinates as MC
rr=np.arange(150,254,.5);RR,TT=np.meshgrid(rr,A,indexing='ij');px,py=CX+RR*np.cos(TT),CY+RR*np.sin(TT)
pol=np.stack([MC(W[...,i],[py,px],order=1) for i in range(3)],-1);pk=MC(known.astype(np.float32),[py,px],order=1)>.99
pk&=~((px>425)&(py<400))                                         # crown and palm side: not rim
sel=(TT>-2.25)&(TT<-.95)
for i in range(len(rr)):
    k=np.where(pk[i]&sel[i])[0]
    if len(k)>3:
        for c in range(3): 
            q=np.where(sel[i])[0];v=np.interp(q,k,pol[i,k,c]);pol[i,q,c]=np.where(pk[i,q],pol[i,q,c],v)
pol=np.stack([G(pol[...,c],(0,1.2)) for c in range(3)],-1)
ri=(rad-150)/.5;ti=(th+np.pi)/(2*np.pi)*nr
ring=np.stack([MC(pol[...,c],[ri,ti],order=1,mode='nearest') for c in range(3)],-1)
skin=(known&(Gn>R+8)&(Gn>B+30)&(rad>255)).astype(np.float32)
def smooth(box):                                                 # calm surface through the hole, held by the skin around it
    x0,y0,x1,y1=box;s=skin[y0:y1,x0:x1]>0;C=W[y0:y1,x0:x1,:3].copy();wt=G(s.astype(np.float32),10);
    for i in range(3): C[...,i]=np.where(s,C[...,i],G(C[...,i]*s,10)/np.maximum(wt,1e-6))
    ok=(rad[y0:y1,x0:x1]>252).astype(np.float32)
    for _ in range(4000):
        n=np.zeros_like(C);w=np.zeros(ok.shape,np.float32)
        for ax,sh in((0,1),(0,-1),(1,1),(1,-1)): k=np.roll(ok,sh,ax);n+=np.roll(C,sh,ax)*k[...,None];w+=k
        C=np.where(s[...,None],C,n/np.maximum(w,1)[...,None])
    return C
sk=W[...,:3].copy()
for bx_ in((296,340,446,384),(196,256,280,340)): sk[bx_[1]:bx_[3],bx_[0]:bx_[2]]=smooth(bx_)
t=np.clip(rad-252.5,0,1)[...,None];fill=ring*(1-t)+sk*t
h=hole[...,None];base=W.copy();base[...,:3]=W[...,:3]*(1-h)+fill*h
Image.fromarray(base.clip(0,255).astype(np.uint8),'RGBA').save(O+'watch.webp',quality=93,method=6)
# --- finger layers: with the rebuilt background known, each edge pixel gives its true coverage: original = c * finger + (1-c) * background
others=lambda f:np.any([g['m'] for g in FING if g is not f],0)
for f in FING:
    m=f['m'];core=(~DL(~m,iterations=2)).astype(np.float32);g=G(core,1.2);F=np.dstack([G(W[...,i]*core,1.2)/np.maximum(g,1e-6) for i in range(3)])
    B_=base[...,:3];v=F-B_;c=np.clip(((W[...,:3]-B_)*v).sum(2)/np.maximum((v*v).sum(2),1),0,1)*np.clip((np.ptp(W[...,:3],axis=2)-10)/14,0,1)
    band=DL(m,iterations=2)&(core<1)&(g>.002)&~(others(f)&~m);cov=np.where(core>0,1.,np.where(band,c,0))*np.clip(poly(f['poly'])+m,0,1)
    col=np.where((core>0)[...,None],W[...,:3],np.where((cov>.97)[...,None],W[...,:3],F));al=cov*f['fade']*Al
    ys,xs=np.where(al>2);x0,y0,x1,y1=xs.min()-2,ys.min()-2,xs.max()+3,ys.max()+3
    Image.fromarray(np.dstack([col,al]).clip(0,255).astype(np.uint8),'RGBA').crop((x0,y0,x1,y1)).save(O+f['n']+'.webp',lossless=True,method=6)
    out[f['n']]=[int(x0),int(y0),int(x1-x0),int(y1-y0)]
# --- lids: the painted closed eyes of the branch frog, in this frog's green
close=Image.open(O+'close2.webp').convert('RGBA')
green=(Gn>R+14)&(Gn>B+40)
warm=(R>150)&(R-B>22)&(R>=Gn+4)
finger=FH(CL(warm&((np.hypot(xx-154.5,yy-233)<14)|((xx<161)&(yy>240))|(poly([(196,266),(200,257),(207,252.5),(222,252.5),(232,260),(238,276),(198,279)])>.5)),iterations=1))
E=[dict(n='lidl',c=(212,204),r=(51.5,59.5),a=.27,b=(237.4,38,27,31)),dict(n='lidr',c=(413.5,201),r=(48,55.5),a=-.25,b=(392,38,28,31))]
stops=np.array([[0,(18,84,8)],[60,(38,120,16)],[105,(84,158,28)],[140,(112,182,40)],[190,(168,212,112)],[255,(226,242,200)]],dtype=object)
lx=np.array([s[0] for s in stops],float);lc=np.array([s[1] for s in stops],float)
for e in E:
    (cx,cy),(rx,ry),a=e['c'],e['r'],e['a'];ca,sa=np.cos(a),np.sin(a);X=(xx-cx)*ca+(yy-cy)*sa;Y=-(xx-cx)*sa+(yy-cy)*ca
    d=np.hypot(X/rx,Y/ry);eye=(d<1.12)&~green&(Al>20)&~finger;eye=OP(eye,iterations=2);lb,_=label(eye);eye=lb==lb[int(cy),int(cx)];eye=FH(CL(eye,iterations=3))&~finger
    bx,by,brx,bry=e['b'];q=.93;sx,sy=(bx+X/rx*brx*q)*2,(by+Y/ry*bry*q)*2;C=np.asarray(close).astype(np.float32)
    sxc,syc=np.clip(sx,(bx-brx)*2+2,(bx+brx)*2-2),np.clip(sy,(by-bry)*2+2,(by+bry)*2-2)
    lid=np.stack([MC(C[...,i],[syc,sxc],order=1,mode='nearest') for i in range(3)],-1);lum=lid@np.array([.3,.59,.11]);lum=G(lum,.5)
    s=eye&(d<.9);lo,hi=np.percentile(lum[s],(2,98));print(e['n'],'lum',lo,hi);v=np.clip(72+(lum-lo)/(hi-lo)*118,0,225)
    rgb=np.stack([np.interp(v,lx,lc[:,i]) for i in range(3)],-1)
    al=np.clip((G(DL(eye|(finger&(d<1.05)),iterations=1).astype(np.float32),2.6)-.5)*3.2+.62,0,1)*(1-G(finger.astype(np.float32),.6))
    ys,xs=np.where(al>.01);x0,y0,x1,y1=xs.min()-1,ys.min()-1,xs.max()+2,ys.max()+2
    Image.fromarray(np.dstack([rgb,al*255]).clip(0,255).astype(np.uint8),'RGBA').crop((x0,y0,x1,y1)).save(O+e['n']+'.webp',quality=94,method=6);out[e['n']]=[int(x0),int(y0),int(x1-x0),int(y1-y0)];print(e['n'],out[e['n']],int(eye.sum()))
json.dump(out,open(S+'page/waiting.json','w'));print(json.dumps(out))
# --- review sheet: rebuilt base, rest pose difference, lids closed
im=lambda n:Image.open(O+n+'.webp').convert('RGBA')
bg=Image.new('RGBA',(V,H),(225,235,240,255));b=bg.copy();b.alpha_composite(im('watch'));rest=b.copy()
for f in FING: rest.alpha_composite(im(f['n']),tuple(out[f['n']][:2]))
o=bg.copy();o.alpha_composite(src);df=np.abs(np.asarray(rest).astype(int)-np.asarray(o).astype(int)).max(2);print('rest pose vs original: max',df.max(),'mean',df.mean().round(3),'pixels over 24:',int((df>24).sum()))
cl=rest.copy()
for e in E: cl.alpha_composite(im(e['n']),tuple(out[e['n']][:2]))
bx=(130,120,530,480);sh=Image.new('RGB',(1650,1450))
for i,z in enumerate((b,rest,cl)): sh.paste(z.crop(bx).resize((820,738) if i else (820,738),Image.LANCZOS).convert('RGB'),((i%2)*830,(i//2)*720 if i<2 else 725))
sh.save(S+'dl/waiting.png');cl.crop((140,130,480,300)).resize((1700,850),Image.LANCZOS).convert('RGB').save(S+'dl/lids.png')
