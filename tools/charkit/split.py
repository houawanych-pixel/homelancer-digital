import sys,os,json,numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from PIL import Image
d=sys.argv[1]
pos=np.fromfile(d+'/pos.bin',np.float32).reshape(-1,3); uv=np.fromfile(d+'/uv.bin',np.float32).reshape(-1,2); idx=np.fromfile(d+'/idx.bin',np.uint32).reshape(-1,3)
q=np.round(pos*20000).astype(np.int64); _,inv=np.unique(q,axis=0,return_inverse=True); inv=inv.ravel()
t=inv[idx]; n=inv.max()+1
a=np.concatenate([t[:,0],t[:,1]]); b=np.concatenate([t[:,1],t[:,2]])
nc,lab=connected_components(coo_matrix((np.ones(len(a),np.int8),(a,b)),shape=(n,n)),directed=False)
tl=lab[t[:,0]]; cnt=np.bincount(tl,minlength=nc)
tc=pos[idx].mean(1)
print('components',nc,'top',sorted(cnt)[-16:])
# up axis: y (rows), across: z
big=np.argsort(-cnt)[:12]
cen=np.array([tc[tl==c].mean(0) for c in big]); 
info=[]
for c in big:
    v=tc[tl==c]; info.append((int(c),int(cnt[c]),v.min(0).round(3).tolist(),v.max(0).round(3).tolist()))
for i in info: print(i)
np.save(d+'/tl.npy',tl); json.dump([int(c) for c in big],open(d+'/big.json','w'))
# picture: project y up, z across, coloured by texture
tex=np.asarray(Image.open(d+'/tex.webp').convert('RGB')); T=tex.shape[0]
S=1400; im=np.zeros((S,S,3),np.uint8)+40; zb=np.full((S,S),-9.0)
c3=pos[idx].mean(1); u=uv[idx].mean(1)
col=tex[np.clip((u[:,1]%1*T).astype(int),0,T-1),np.clip((u[:,0]%1*T).astype(int),0,T-1)]
for flip,name in ((1,'front'),(-1,'back')):
    im[:]=40; zb[:]=-9
    px=((c3[:,2]*flip+0.5)*S).astype(int).clip(0,S-1); py=((0.5-c3[:,1])*S).astype(int).clip(0,S-1)
    o=np.argsort(c3[:,0]*flip); im[py[o],px[o]]=col[o]
    Image.fromarray(im).save(d+'/view_%s.jpg'%name,quality=85)
