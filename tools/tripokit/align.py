import sys;sys.path.insert(0,'/tmp/tri');from lib import *
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation as R
def samp(P,I,n,seed=0):
    r=np.random.default_rng(seed);a,b,c=(P[I[:,k]] for k in range(3));ar=np.linalg.norm(np.cross(b-a,c-a),axis=1);t=r.choice(len(I),n,p=ar/ar.sum());u,v=r.random((2,n));f=u+v>1;u[f]=1-u[f];v[f]=1-v[f];return a[t]+(b[t]-a[t])*u[:,None]+(c[t]-a[t])*v[:,None]
def umeyama(A,B):
    ma,mb=A.mean(0),B.mean(0);H=(B-mb).T@(A-ma)/len(A);U,S,V=np.linalg.svd(H);D=np.diag([1,1,np.sign(np.linalg.det(U@V))]);Q=U@D@V;s=np.trace(np.diag(S)@D)/((A-ma)**2).sum(1).mean();return s,Q,mb-s*Q@ma
def fit(A,B,its=40,s=1,Q=np.eye(3),trim=.8,t=None):
    kb=cKDTree(B)
    if t is None:t=B.mean(0)-s*Q@A.mean(0)
    for _ in range(its):
        X=s*A@Q.T+t;d,i=kb.query(X);k=d<np.quantile(d,trim);ka=cKDTree(X);d2,j=ka.query(B);k2=d2<np.quantile(d2,trim)
        s,Q,t=umeyama(np.r_[A[k],A[j[k2]]],np.r_[B[i[k]],B[k2]])
    X=s*A@Q.T+t;return np.mean(np.sort(kb.query(X)[0])[:int(.9*len(X))])+np.mean(np.sort(cKDTree(X).query(B)[0])[:int(.9*len(B))]),s,Q,t
def best(PA,IA,PB,IB,yaws,pit=(-30,0,30),roll=(-20,0,20)):
    A,B=samp(PA,IA,1200),samp(PB,IB,1200);s0=np.sqrt(((B-B.mean(0))**2).sum(1).mean()/((A-A.mean(0))**2).sum(1).mean());o=[]
    for y in yaws:
        for p in pit:
            for r in roll: o.append(fit(A,B,18,s0,R.from_euler('yxz',[y,p,r],degrees=True).as_matrix()))
    o.sort(key=lambda x:x[0]);A,B=samp(PA,IA,12000,1),samp(PB,IB,12000,2);z=[fit(A,B,40,*x[1:3],t=x[3]) for x in o[:4]];z.sort(key=lambda x:x[0]);print([round(x[0],4) for x in o[:6]],'->',[round(x[0],4) for x in z],'scale',z[0][1],'eul',R.from_matrix(z[0][2]).as_euler('yxz',degrees=True).round(1));return z[0]
def comp(P,U,I,l,ks):
    f=I[np.isin(l,ks)];u,i=np.unique(f,return_inverse=True);return P[u],U[u],i.reshape(-1,3)
if __name__=='__main__':
    for n,a,b in(('tank',[0,5],[1]),('gunship',[0],[2])):
        P,U,I=load(n);l=np.load(f'/tmp/tri/{n}/l.npy');PA,UA,IA=comp(P,U,I,l,a);PB,UB,IB=comp(P,U,I,l,b);e,s,Q,t=best(PA,IA,PB,IB,range(0,360,20));X=s*PA@Q.T+t;np.savez(f'/tmp/tri/{n}_al.npz',s=s,Q=Q,t=t)
        reset();m=mat(f'/tmp/tri/{n}/col.webp')
        for tag,(p,u,i) in dict(iso=(X,UA,IA),side=(PB,UB,IB)).items():
            for o in list(bpy.context.scene.objects):
                if o.type=='MESH': bpy.data.objects.remove(o)
            obj(tag,p,u,i,m)
            for v,d in dict(side=(1,0,0),side2=(-1,0,0),top=(0,0,1),f=(0,1,0),b=(0,-1,0)).items(): render(f'/tmp/tri/{n}_{tag}_{v}.png',d,up=(0,1,0) if v=='top' else (0,0,1),res=(700,460))
    from PIL import Image
    s=Image.new('RGB',(2500,1320),(40,50,70))
    for r,(n,tg) in enumerate([('tank','iso'),('tank','side'),('gunship','iso'),('gunship','side')]):
        for k,v in enumerate(('side','side2','top','f','b')):
            im=Image.open(f'/tmp/tri/{n}_{tg}_{v}.png').resize((500,329));s.paste(im,(k*500,r*330),im)
    s.save('/tmp/x.png')
