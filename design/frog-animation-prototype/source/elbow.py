from PIL import Image
import numpy as np
S='/private/tmp/claude-501/s/928268643403/scratchpad/'
im=Image.open(S+'page/img/close2.webp').convert('RGBA');a=np.asarray(im).astype(np.float32).copy()
x0,x1,y0,y1=900,1020,130,200
r=a[y0:y1,x0:x1];ch=np.ptp(r[...,:3],axis=2);br=r[...,:3].min(2);al=r[...,3]
print('pale pixels',int(((ch<45)&(br>120)&(al>8)).sum()))
def show(arr):
    o=Image.fromarray(arr.clip(0,255).astype(np.uint8),'RGBA').crop((860,110,1060,250)).resize((800,560),Image.LANCZOS);b=Image.new('RGBA',o.size,(28,42,35,255));b.alpha_composite(o);return b
before=show(a)
# soft pale halo only: low colour, bright; greens keep full strength
k=np.clip((ch-30)/45,0,1);k=k*k*(3-2*k);halo=np.where((br>70)&(al<247),k,1)
yy=np.arange(y0,y1)[:,None]*np.ones((1,x1-x0));r[...,3]=al*halo;a[y0:y1,x0:x1]=r
s=Image.new('RGBA',(1620,560),(255,255,255,255));s.paste(before,(0,0));s.paste(show(a),(820,0));s.convert('RGB').save(S+'elbow.png')
Image.fromarray(a.clip(0,255).astype(np.uint8),'RGBA').save(S+'unused/close2-clean.webp',quality=92,method=6)
