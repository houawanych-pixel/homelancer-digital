"""cut9.py DIR : the 9 top-down ships of a Tripo fleet-lineup relief -> DIR/ships/tri_lab.npy (labels 0..8 in ROLES order)
Side views (the flat wide rows), the banner (thin, floating in front) and plaques are left out (label -1)."""
import sys, os, json, numpy as np
sys.path.insert(0, '/home/claude/assetwork/kit')
from glbio import load_raw
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
ROLES=["Capital","Cruiser","Destroyer","Resupply","TroopTransport","Frigate","Escort","Scout","Bomber"]
D=sys.argv[1].rstrip('/')+'/'
pos,nrm,uv,idx=load_raw(D+'raw/')
q=np.round(pos*20000).astype(np.int64); _,inv=np.unique(q,axis=0,return_inverse=True); inv=inv.ravel(); t=inv[idx]; nv=inv.max()+1
c=pos[idx].mean(1)
def comps(mask):
    ii=np.where(mask)[0]; tt=t[ii]
    a=np.concatenate([tt[:,0],tt[:,1]]); b=np.concatenate([tt[:,1],tt[:,2]])
    n,lab=connected_components(coo_matrix((np.ones(len(a),np.int8),(a,b)),shape=(nv,nv)),directed=False)
    return ii, lab[tt[:,0]]
# side-view rows: whole pieces that are wide and short
ii,lab=comps(np.ones(len(t),bool))
sv=[]
for k in np.unique(lab):
    m=ii[lab==k]; p=pos[idx[m]].reshape(-1,3); mn,mx=p.min(0),p.max(0); ext=mx-mn
    if ext[1]<0.095 and ext[0]>0.12 and ext[2]>0.03: sv.append((mn[1],mx[1]))
lo_row=[s for s in sv if s[0]<0.1]; hi_row=[s for s in sv if s[0]>0.2]
top2=max(s[1] for s in lo_row); top1=max(s[1] for s in hi_row); bot1=min(s[0] for s in hi_row)
print('side rows: row2 top %.3f, row1 %.3f..%.3f'%(top2,bot1,top1))
out=np.full(len(t),-1,np.int32)
def info(m):
    p=pos[idx[m]].reshape(-1,3); return p.min(0),p.max(0)
cands=[]   # (m) top-down ship pieces
# v13.383 (batch 2: a capital fused to the title banner): a wide piece reaching into the banner band has the banner
# cut off at its bottom edge (the median of the lowest point per 1 cm column of the part above y 0.45), and what is
# left splits into its own pieces
pieces=[ii[lab==k] for k in np.unique(lab)]
more=[]
for m in pieces:
    mn,mx=info(m); ext=mx-mn
    if len(m)<3000 or ext[0]<0.25 or mx[1]<0.5: more.append(m); continue
    up=m[c[m,1]>0.45]; bx=np.floor(c[up,0]/0.01).astype(int)
    lows=[c[up[bx==q],1].min() for q in np.unique(bx) if (bx==q).sum()>20]
    cut=float(np.median(lows))-0.003
    jj,l2=comps(np.isin(np.arange(len(t)),m)&(c[:,1]<cut))
    print('  banner cut at y %.3f from a piece x %.3f..%.3f'%(cut,mn[0],mx[0]))
    for k2 in np.unique(l2): more.append(jj[l2==k2])
for m in more:
    mn,mx=info(m); ext=mx-mn
    if len(m)<3000: continue
    if ext[1]<0.095 and ext[0]>0.12: continue          # a side view (or a row of them)
    if mn[2]>0.0 and ext[2]<0.04: continue              # the banner: thin, floating in front
    if ext[0]<0.25:
        if ext[1]>0.1: cands.append(m)                   # one whole ship (a short scrap is banner or plaque)
        continue
    # a ship fused to the side-view row: cut it off along the row's top edge
    rtop=top1 if mn[1]>0.2 else top2
    jj,l2=comps(np.isin(np.arange(len(t)),m)&(c[:,1]>rtop))
    for k2 in np.unique(l2):
        m2=jj[l2==k2]; a2,b2=info(m2)
        if len(m2)>3000 and (b2-a2)[0]<0.3 and (b2-a2)[1]>0.1: cands.append(m2); print('  cut from a fused piece at y %.3f'%rtop)
# v13.383 (Cybermorph: small ships fused to the name plaques of the row above): the plaques' band is measured from
# the loose ones (flat, plaque-wide, between the rows); a row-2 ship reaching into it is cut at its bottom edge
pl=[info(m) for m in more if len(m)>3000 and 0.012<(info(m)[1]-info(m)[0])[1]<0.035 and 0.12<(info(m)[1]-info(m)[0])[0]<0.22 and 0.15<info(m)[0][1]<bot1+0.01]
if pl:
    plo=float(np.median([a[1] for a,b in pl]))
    keep=[]
    for m in cands:
        mn,mx=info(m)
        if mn[1]<0.2 and mx[1]>plo+0.004:
            jj,l2=comps(np.isin(np.arange(len(t)),m)&(c[:,1]<plo-0.002))
            for k2 in np.unique(l2):
                m2=jj[l2==k2]; a2,b2=info(m2)
                if len(m2)>3000 and (b2-a2)[1]>0.1: keep.append(m2); print('  plaque cut at y %.3f'%plo)
        else: keep.append(m)
    cands=keep
# v13.383 (Celestine Choir, Corsairs: a strip of the banner's lower edge stayed on the capital's nose): a ship whose
# top is just under the banner cut is cut again at its narrowest neck in the top 3 cm when it widens out above it
if 'cut' in dir():
    keep=[]
    for m in cands:
        mn,mx=info(m); cm=c[m]
        if mn[1]>0.2 and mx[1]>cut-0.012:
            ys=np.arange(cut-0.03,mx[1]+0.002,0.002); w=[]
            for y0 in ys:
                q=cm[(cm[:,1]>=y0)&(cm[:,1]<y0+0.002)]
                w.append(q[:,0].max()-q[:,0].min() if len(q)>5 else 0.0)
            w=np.array(w); ok=np.where(w>0)[0]
            if len(ok)>3:
                k=ok[np.argmin(w[ok])]
                if w[ok[ok>k]].max(initial=0)>2.0*w[k]+0.01:
                    y=ys[k]+0.002; print('  neck cut at y %.3f (width %.3f, above %.3f)'%(y,w[k],w[ok[ok>k]].max()))
                    jj,l2=comps(np.isin(np.arange(len(t)),m)&(c[:,1]<y))
                    big=np.argmax(np.bincount(l2)); m=jj[l2==big]
        keep.append(m)
    cands=keep
r1=sorted([m for m in cands if info(m)[0][1]>0.2],key=lambda m:info(m)[0][0])
r2=sorted([m for m in cands if info(m)[0][1]<=0.2],key=lambda m:info(m)[0][0])
# v13.381 (Solrath: Tripo made 8 of the 9): each piece takes the role whose place on the sheet is nearest (sheet x of
# each ship's middle, -0.5..0.5), so a missing ship leaves only its own role empty
SHEET_X=[[-0.376,-0.180,0.006,0.196,0.386],[-0.376,-0.164,0.055,0.285]]
for rowi,row in enumerate([r1,r2]):
    for m in row:
        mn,mx=info(m); cx=(mn[0]+mx[0])/2
        j=min(range(len(SHEET_X[rowi])),key=lambda q:abs(SHEET_X[rowi][q]-cx))
        k=j if rowi==0 else 5+j
        print('row',rowi+1,'piece at x %.3f -> %s'%(cx,ROLES[k])); out[m]=k
os.makedirs(D+'ships',exist_ok=True)
np.save(D+'ships/tri_lab.npy',out)
for k,r in enumerate(ROLES):
    m=out==k; p=pos[idx[m]].reshape(-1,3); mn,mx=p.min(0),p.max(0)
    print(r,m.sum(),'x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f'%(mn[0],mx[0],mn[1],mx[1],mn[2],mx[2]))
print('left out',(out<0).sum())
