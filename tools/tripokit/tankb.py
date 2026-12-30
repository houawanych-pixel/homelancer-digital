import sys;sys.path.insert(0,'/tmp/tri');from build import *
P,U,I,c,ax,cl=tank();k=cl[:,0]>.055;b,a=np.polyfit(cl[k,0],cl[k,2],1);bx,axx=np.polyfit(cl[k,0],cl[k,1],1);z0=.045;pv=np.array([axx+bx*z0,a+b*z0,z0]);print('pivot',pv,'slopes',np.degrees(np.arctan([b,bx])))
sel=(P[:,2]>.02)&(P[:,1]>.03)&(abs(P[:,0])<.034);w=np.clip((P[:,2]-.022)/.03,0,1);w=w*w*(3-2*w)*sel
th=w*(np.arctan(b)-np.radians(2));ph=-w*np.arctan(bx);v=P-pv
y=v[:,1]*np.cos(th)-v[:,2]*np.sin(th);zz=v[:,1]*np.sin(th)+v[:,2]*np.cos(th);x=v[:,0]*np.cos(ph)+zz*np.sin(ph);zz=-v[:,0]*np.sin(ph)+zz*np.cos(ph)
Q=np.where(sel[:,None],np.c_[x,y,zz]+pv,P);Q[:,0]-=pv[0]*w
# take out the last wobble, slice by slice
h=Q[:,2]>.055;zs=np.arange(.055,.33,.008);cc=[]
for s in zs:
    q=Q[sel&(abs(Q[:,2]-s)<.006)]
    if len(q)>20: cc.append((s,(q[:,0].min()+q[:,0].max())/2,(np.quantile(q[:,1],.0)+q[:,1].max())/2))
cc=np.array(cc);print('left over: side',np.abs(cc[:,1]).max(),'up',np.abs(cc[:,2]-np.polyval(np.polyfit(cc[:,0],cc[:,2],1),cc[:,0])).max());m=sel&h;Q[m,0]-=np.interp(Q[m,2],cc[:,0],cc[:,1])*w[m]
H=clip(Q,U,I,Q[:,0]);np.savez('/tmp/tri/tank_half.npz',P=H[0],U=H[1],I=H[2]);F=join(H,(H[0]*[-1,1,1],H[1],H[2][:,::-1]))
reset();m=mat('/tmp/tri/tank/col.webp')
S=[]
for tag,g in(('m',F),('o',(Q,U,I))):
    o=obj(tag,*g,m)
    for v,d in dict(f=(0,-1,0),t=(0,0,1),q=(.8,-1,.5),b=(-.7,1,.6),s=(1,0,0)).items(): render(f'/tmp/tri/t{tag}_{v}.png',d,up=(0,1,0) if v=='t' else(0,0,1),res=(800,560))
    bpy.data.objects.remove(o)
from PIL import Image
S=Image.new('RGB',(2400,1680),(40,50,70))
for i,v in enumerate(['m_f','m_t','m_q','m_s','m_b','o_f','o_t','o_q','o_b']): im=Image.open(f'/tmp/tri/t{v}.png');S.paste(im,(i%3*800,i//3*560),im)
S.save('/tmp/x.png')
