import sys;sys.path.insert(0,'/tmp/tri');from build import *
z=np.load('engax.npz');o,ax,R=z['o'],z['ax'],float(z['R']);G=np.load('gunship_half.npz') if not os.path.exists('gunship_half0.npz') else np.load('gunship_half0.npz')
P,U,I=G['P'],G['U'],G['I']
if not os.path.exists('gunship_half0.npz'):np.savez('gunship_half0.npz',P=P,U=U,I=I)
im=np.asarray(Image.open('gunship/col.webp').convert('RGB')).astype(float);S=im.shape[0]
h,r=hr(P,o,ax);k=np.where((h/R>1.05)&(h/R<2)&(r/R>.88)&(r/R<1.02))[0]
c=im[(U[k,1]*S).astype(int).clip(0,S-1),(U[k,0]*S).astype(int).clip(0,S-1)];lum=c.mean(1);sat=np.ptp(c,axis=1);ok=sat<18
def pick(v): j=np.argmin(abs(lum-v)+1e3*~ok);print(c[j]);return U[k[j]]
base,dark,lite=pick(82),pick(28),pick(125)
x=np.cross([0,1,0],ax);x/=np.linalg.norm(x);y=np.cross(ax,x)
prof=[(.80,.90,dark),(.80,1.03,base),(.83,1.055,lite),(.95,1.055,base),(.955,1.02,dark),(.985,1.02,dark),(.99,1.055,base),(1.20,1.055,base),(1.23,1.03,lite),(1.23,.90,dark)]
n=64;t=np.linspace(0,2*np.pi,n,endpoint=False);V=[];W=[];F=[]
for a,b in zip(prof,prof[1:]):   # each strip its own colour
    m=len(V)*n
    for(hh,rr,_)in(a,b):V.append(o+ax*hh*R+rr*R*(np.cos(t)[:,None]*x+np.sin(t)[:,None]*y));W.append(np.tile(b[2] if b[2] is not lite else b[2],(n,1)))
    i=np.arange(n);j=(i+1)%n;F+=[np.c_[m+i,m+j,m+n+j],np.c_[m+i,m+n+j,m+n+i]]
V=np.concatenate(V);W=np.concatenate(W);F=np.concatenate(F)
a=V[F];N=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]);C=a.mean(1)-o;rad=C-np.outer(C@ax,ax)
mid=F[(6)*2*n:(6)*2*n+1];s=(N*rad).sum(1)[6*2*n]   # a cylinder strip must face out
if s<0:F=F[:,::-1]
np.savez('gunship_half.npz',**dict(zip('PUI',join((P,U,I),(V,W,F)))))
