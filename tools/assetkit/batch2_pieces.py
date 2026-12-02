import sys,numpy as np
sys.path.insert(0,'/home/claude/assetwork/kit')
from glbio import load_raw
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
D=sys.argv[1].rstrip('/')+'/'
pos,nrm,uv,idx=load_raw(D+'raw/')
q=np.round(pos*20000).astype(np.int64); _,inv=np.unique(q,axis=0,return_inverse=True); inv=inv.ravel(); t=inv[idx]; nv=inv.max()+1
a=np.concatenate([t[:,0],t[:,1]]); b=np.concatenate([t[:,1],t[:,2]])
n,lab=connected_components(coo_matrix((np.ones(len(a),np.int8),(a,b)),shape=(nv,nv)),directed=False); tl=lab[t[:,0]]
cnt=np.bincount(tl)
for k in np.argsort(-cnt)[:30]:
    if cnt[k]<3000: break
    p=pos[idx[tl==k]].reshape(-1,3); mn,mx=p.min(0),p.max(0)
    print(cnt[k],'x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f ext %.3f %.3f %.3f'%(mn[0],mx[0],mn[1],mx[1],mn[2],mx[2],*(mx-mn)))
