import sys;sys.path.insert(0,'/tmp/tri');from align import *;from eng import fitcyl
def clip(P,U,I,s):  # keep s>=0, cut crossing triangles
    ins=s>=0;c=ins[I].sum(1);NP=[P];NU=[U];T=[I[c==3]];n=len(P);np_,nu,nt=[],[],[]
    for t in I[(c>0)&(c<3)]:
        po=[]
        for k in range(3):
            a,b=t[k],t[(k+1)%3]
            if ins[a]:po.append(a)
            if ins[a]!=ins[b]:
                w=s[a]/(s[a]-s[b]);np_.append(P[a]+(P[b]-P[a])*w);nu.append(U[a]+(U[b]-U[a])*w);po.append(n);n+=1
        for k in range(1,len(po)-1):nt.append([po[0],po[k],po[k+1]])
    P=np.concatenate([P,np.array(np_).reshape(-1,3)]);U=np.concatenate([U,np.array(nu).reshape(-1,2)]);I=np.concatenate([I[c==3],np.array(nt,int).reshape(-1,3)])
    u,i=np.unique(I,return_inverse=True);return P[u],U[u],i.reshape(-1,3)
def hr(P,o,ax): v=P-o;h=v@ax;return h,np.linalg.norm(v-np.outer(h,ax),axis=1)
def join(*L):
    P,U,I=[],[],[];n=0
    for p,u,i in L:P.append(p);U.append(u);I.append(i+n);n+=len(p)
    return np.concatenate(P),np.concatenate(U),np.concatenate(I)
def gunship():
    z=np.load('/tmp/tri/gunship_can.npz');d=np.load('/tmp/tri/donor.npz');P,U,I=z['P'],z['U'],z['I']
    o,ax,R,_=fitcyl(P,I,(-.0965,.0306),.03,(-.08,0));o2,a2,R2,_=fitcyl(d['P'],d['I'],(-.069,.0434),.039,(-.09,.03))
    P,U,I=clip(P,U,I,-P[:,0])
    h,r=hr(P,o,ax);bad=((h>1.2*R)&(r<.96*R)&(h<2.3*R))[I].all(1);I=I[~bad]
    # donor nozzle
    h,r=hr(d['P'],o2,a2);I2=d['I'][((h>.4*R2)&(r<1.09*R2))[d['I']].all(1)];p,u,i=clip(d['P'],d['U'],I2,h-.55*R2)
    l,c=comps(p,i);print('donor',c[:5]);p,u,i=comp(p,u,i,l,[0])
    # frames: donor axis -> engine axis, up kept
    def fr(a): x=np.cross([0,1,0],a);x/=np.linalg.norm(x);return np.stack([x,np.cross(a,x),a],1)
    s=.97*R/(1.0*R2);q=((p-o2)@fr(a2));q[:,2]-=.55*R2;q*=s;rr=np.hypot(q[:,0],q[:,1])
    # lip to close the sleeve in front
    e=np.sort(np.concatenate([i[:,[0,1]],i[:,[1,2]],i[:,[2,0]]]),1);k=np.abs(q[:,2])<1e-7;E=e[k[e].all(1)];n=len(q);A=q[E[:,0]].copy();B=q[E[:,1]].copy()
    for X in(A,B):X[:,:2]*=(.7*R/np.hypot(X[:,0],X[:,1]))[:,None]
    m=len(E);q2=np.concatenate([q,A,B]);u2=np.concatenate([u,u[E[:,0]],u[E[:,1]]]);j=np.arange(m);F=np.concatenate([np.c_[E[:,0],E[:,1],n+m+j],np.c_[E[:,0],n+m+j,n+j]]);F=np.concatenate([F,F[:,::-1]]);i=np.concatenate([i,F]);w=q2.copy();w[:,2]+=1.0*R
    pw=w@fr(ax).T+o;print('nozzle end',(w[:,2].max())/R)
    return join((P,U,I),(pw,u2,i))
def tank():
    z=np.load('/tmp/tri/tank_can.npz');P,U,I=z['P'].copy(),z['U'],z['I']
    k=(P[:,2]>.10)&(P[:,1]>.02);c=P[k].mean(0);ax=np.linalg.svd(P[k]-c,full_matrices=False)[2][0];ax*=np.sign(ax[2]);print('barrel axis',ax,'yaw',np.degrees(np.arctan2(ax[0],ax[2])),'pitch',np.degrees(np.arcsin(ax[1])))
    h,r=hr(P,c,ax)
    # centre line per slice, using the middle of its extent
    zs=np.linspace(.04,.30,27);cl=[]
    for a,b in zip(zs,zs[1:]):
        q=P[(P[:,2]>=a)&(P[:,2]<b)&(r<.03)&(P[:,1]>.0)];cl.append([(a+b)/2,(q[:,0].min()+q[:,0].max())/2,(q[:,1].min()+q[:,1].max())/2,np.ptp(q[:,0])/2,np.ptp(q[:,1])/2])
    print(np.round(cl,4));np.save('/tmp/tri/cl.npy',cl);return P,U,I,c,ax,np.array(cl)
if __name__=='__main__':
    P,U,I=gunship();np.savez('/tmp/tri/gunship_half.npz',P=P,U=U,I=I);M=P*[-1,1,1]
    F=join((P,U,I),(M,U,I[:,::-1]));tank()
    reset();obj('g',*F,mat('/tmp/tri/gunship/col.webp'))
    for v,d in dict(b=(0,1,0),t=(0,0,1),q=(-.8,1,.35),f=(.7,-1,.4),s=(1,0,0),n=(-.35,.9,.25)).items(): render(f'/tmp/tri/g_{v}.png',d,up=(0,1,0) if v=='t' else(0,0,1),res=(800,560))
    from PIL import Image
    S=Image.new('RGB',(2400,1120),(40,50,70))
    for i,v in enumerate('btqfsn'): im=Image.open(f'/tmp/tri/g_{v}.png');S.paste(im,(i%3*800,i//3*560),im)
    S.save('/tmp/x.png')
