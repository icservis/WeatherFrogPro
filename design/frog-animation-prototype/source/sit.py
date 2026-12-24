import sys
from PIL import Image
import numpy as np
S='/private/tmp/claude-501/s/928268643403/scratchpad/'
im=Image.open(sys.argv[1]).convert('RGBA');a=np.asarray(im).astype(np.float32);H,W=a.shape[:2];al=a[...,3]
print('edge alpha max  L',al[:,0].max(),'R',al[:,-1].max(),'T',al[0].max(),'B',al[-1].max())
yy,xx=np.mgrid[:H,:W];d=np.minimum.reduce([xx,W-1-xx,H-1-yy]).astype(np.float32);r=np.clip(d/46,0,1);r=r*r*(3-2*r)
solid=np.clip((al-150)/90,0,1)            # the frog itself stays, only its soft shadow fades
a[...,3]=al*(solid+(1-solid)*r)
Image.fromarray(a.clip(0,255).astype(np.uint8),'RGBA').save(S+'page/img/sit.webp',quality=92,method=6)
