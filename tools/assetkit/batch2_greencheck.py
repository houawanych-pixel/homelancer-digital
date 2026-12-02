import sys,glob,numpy as np
from PIL import Image
for f in sorted(glob.glob('/mnt/user-data/uploads/Homelancer_Fleet_GLBs/sheets_v4_chatgpt/*.png')):
    a=np.asarray(Image.open(f).convert('RGB').resize((600,340))).astype(int); r,g,b=a[...,0],a[...,1],a[...,2]
    bg=(g>180)&(r<120)&(b<120)   # the green screen
    from scipy.ndimage import binary_dilation
    near=binary_dilation(bg,iterations=3)
    ship=~near
    gr=ship&(g>r+30)&(g>b+30)
    print('%-28s green paint %.2f%%'%(f.split('/')[-1].split('_Fleet')[0][3:],100*gr.sum()/ship.sum()))
