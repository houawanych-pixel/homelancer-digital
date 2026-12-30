import sys;sys.path.insert(0,'/tmp/tri');from align import *
def symplane(X,I,n0):
    A=samp(X,I,9000,3);c=A.mean(0);n=np.array(n0,float);n/=np.linalg.norm(n);best=None
    for dy in range(-20,21,5):
        a=np.radians(dy);m=np.array([n[0]*np.cos(a)+n[2]*np.sin(a),0,-n[0]*np.sin(a)+n[2]*np.cos(a)]);M=np.eye(3)-2*np.outer(m,m);cc=c
        for _ in range(25):
            # match A with mirror of A, refit plane from midpoints/differences
            Y=(A-cc)@M+cc;d,i=cKDTree(A).query(Y);k=d<np.quantile(d,.7);D=A[i[k]]-A[k];w=np.linalg.norm(D,axis=1);k2=w>.05
            V=D[k2]*np.sign(D[k2]@m)[:,None];m=V.sum(0);m/=np.linalg.norm(m);M=np.eye(3)-2*np.outer(m,m);mid=(A[i[k]]+A[k])/2;cc=cc-m*((cc-mid.mean(0))@m)
        e=np.sort(cKDTree(A).query((A-cc)@M+cc)[0])[:int(.85*len(A))].mean()
        if best is None or e<best[0]: best=(e,m,cc)
    print('sym err',best);return best
