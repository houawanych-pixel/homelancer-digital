import sys;sys.path.insert(0,'/tmp/tri');from align import *
def fitcyl(P,I,c,R,zr):
    # points on side wall: near radius R around axis; refine axis with normals perpendicular to it
    a,b,d=(P[I[:,k]] for k in range(3));N=np.cross(b-a,d-a);A=np.linalg.norm(N,axis=1);N/=A[:,None]+1e-12;M=(a+b+d)/3;ax=np.array([0,0,-1.]);o=np.array([*c,np.mean(zr)])
    for it in range(12):
        v=M-o;h=v@ax;r=np.linalg.norm(v-np.outer(h,ax),axis=1);rad=(v-np.outer(h,ax))/(r[:,None]+1e-9);k=(abs(M[:,2]-np.mean(zr))<np.ptp(zr)/2)&(r<R*1.3)&(r>R*.7)&((N*rad).sum(1)>.85)
        w=A[k];n=N[k];C=(n*w[:,None]).T@n;ax=np.linalg.eigh(C)[1][:,0];ax*=-np.sign(ax[2]);
        # circle fit in plane
        e1=np.cross(ax,[0,1,0]);e1/=np.linalg.norm(e1);e2=np.cross(ax,e1);v=M[k]-o;x,y=v@e1,v@e2;W=np.sqrt(w);S=np.linalg.lstsq(np.c_[2*x,2*y,np.ones(len(x))]*W[:,None],(x*x+y*y)*W,rcond=None)[0];o=o+S[0]*e1+S[1]*e2;R=np.sqrt(S[2]+S[0]**2+S[1]**2)
    return o,ax,R,k.sum()
if __name__=="__main__":
  z=np.load('/tmp/tri/gunship_can.npz');d=np.load('/tmp/tri/donor.npz')
def prof(P,I,o,ax,R):
    M=P[I].mean(1);v=M-o;h=v@ax;r=np.linalg.norm(v-np.outer(h,ax),axis=1)
    for q in np.arange(-3,3.6,.25): k=(h/R>=q)&(h/R<q+.25)&(r<1.3*R);print('%5.2f n%5d rmin %.2f p10 %.2f p90 %.2f'%(q,k.sum(),*( (r[k].min()/R,np.quantile(r[k],.1)/R,np.quantile(r[k],.9)/R) if k.any() else (0,0,0))))


