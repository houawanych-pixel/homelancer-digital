# lowbuoy.py IN.glb OUT.glb TARGET : low-poly copy with the texture baked into vertex colours (for tiny far props)
import json,struct,sys,io,numpy as np
from PIL import Image
import fast_simplification
from scipy.spatial import cKDTree
d=open(sys.argv[1],'rb').read();n=struct.unpack('<I',d[12:16])[0];j=json.loads(d[20:20+n]);b=d[20+n+8:]
def acc(i):
    a=j['accessors'][i];bv=j['bufferViews'][a['bufferView']];off=bv.get('byteOffset',0)+a.get('byteOffset',0)
    c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']];dt={5126:np.float32,5125:np.uint32,5123:np.uint16,5121:np.uint8}[a['componentType']]
    st=bv.get('byteStride',0);isz=np.dtype(dt).itemsize
    if st and st!=c*isz:
        raw=np.frombuffer(b,np.uint8,a['count']*st,off).reshape(-1,st)[:,:c*isz].copy();return raw.view(dt).reshape(-1,c)
    return np.frombuffer(b,dt,a['count']*c,off).reshape(-1,c)
def node_mats():
    out=[]
    def walk(ni,M):
        nd=j['nodes'][ni];L=np.eye(4)
        if 'matrix' in nd: L=np.array(nd['matrix'],float).reshape(4,4).T
        else:
            if 'scale' in nd: L=np.diag(list(nd['scale'])+[1.0])@L
            if 'rotation' in nd:
                x,y,z,w=nd['rotation'];R=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w),0],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w),0],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y),0],[0,0,0,1]]);L=R@L
            if 'translation' in nd: T=np.eye(4);T[:3,3]=nd['translation'];L=T@L
        G=M@L
        if 'mesh' in nd: out.append((nd['mesh'],G))
        for c in nd.get('children',[]): walk(c,G)
    for r in j['scenes'][j.get('scene',0)]['nodes']: walk(r,np.eye(4))
    return out
imgs={}
def img(ti):
    if ti not in imgs:
        im=j['images'][j['textures'][ti]['source']];bv=j['bufferViews'][im['bufferView']]
        imgs[ti]=np.asarray(Image.open(io.BytesIO(b[bv.get('byteOffset',0):bv.get('byteOffset',0)+bv['byteLength']])).convert('RGB'),np.float32)/255.0
    return imgs[ti]
P=[];C=[];F=[];base=0
for mi,G in node_mats():
    for pr in j['meshes'][mi]['primitives']:
        p=acc(pr['attributes']['POSITION']).astype(np.float64);p=(G[:3,:3]@p.T).T+G[:3,3]
        mat=j['materials'][pr.get('material',0)] if 'materials' in j else {}
        pbr=mat.get('pbrMetallicRoughness',{});fac=np.array(pbr.get('baseColorFactor',[1,1,1,1])[:3])
        if 'baseColorTexture' in pbr and 'TEXCOORD_0' in pr['attributes']:
            uv=acc(pr['attributes']['TEXCOORD_0']).astype(np.float64);T=img(pbr['baseColorTexture']['index']);h,w,_=T.shape
            x=np.clip((uv[:,0]%1.0)*w,0,w-1).astype(int);y=np.clip((uv[:,1]%1.0)*h,0,h-1).astype(int);col=T[y,x]*fac
        else: col=np.tile(fac,(len(p),1))
        idx=acc(pr['indices']).reshape(-1,3).astype(np.int64)+base
        P.append(p);C.append(col);F.append(idx);base+=len(p)
P=np.concatenate(P);C=np.concatenate(C);F=np.concatenate(F)
# weld by position so the simplifier sees one surface
q=np.round(P*1e4).astype(np.int64);u,first,inv=np.unique(q,axis=0,return_index=True,return_inverse=True);inv=inv.ravel()
Pw=P[first];Fw=inv[F];Fw=Fw[(Fw[:,0]!=Fw[:,1])&(Fw[:,1]!=Fw[:,2])&(Fw[:,0]!=Fw[:,2])]
Cw=np.zeros((len(Pw),3));cnt=np.zeros(len(Pw));np.add.at(Cw,inv,C);np.add.at(cnt,inv,1);Cw/=cnt[:,None]
tgt=int(sys.argv[3]);red=1.0-tgt/len(Fw)
P2,F2=fast_simplification.simplify(Pw.astype(np.float32),Fw.astype(np.int32),target_reduction=max(0.0,red))
C2=Cw[cKDTree(Pw).query(P2)[1]]
# flat-ish normals: unweld per face for a crisp hard-surface look at distance
V=P2[F2].reshape(-1,3);Cv=np.repeat(C2[F2].reshape(-1,3),1,axis=0)
fn=np.cross(P2[F2[:,1]]-P2[F2[:,0]],P2[F2[:,2]]-P2[F2[:,0]]);fn/=np.maximum(np.linalg.norm(fn,axis=1,keepdims=True),1e-9);N=np.repeat(fn,3,axis=0)
I=np.arange(len(V),dtype=np.uint32)
print('tris',len(Fw),'->',len(F2))
bin_=bytearray();views=[];accs=[]
def add(arr,ctype,typ,target,mm=False):
    while len(bin_)%4: bin_.append(0)
    views.append({'buffer':0,'byteOffset':len(bin_),'byteLength':arr.nbytes,'target':target});bin_.extend(arr.tobytes())
    a={'bufferView':len(views)-1,'componentType':ctype,'count':len(arr),'type':typ}
    if mm: a['min']=arr.min(0).tolist();a['max']=arr.max(0).tolist()
    accs.append(a);return len(accs)-1
at={'POSITION':add(V.astype(np.float32),5126,'VEC3',34962,True),'NORMAL':add(N.astype(np.float32),5126,'VEC3',34962),'COLOR_0':add(np.clip(Cv,0,1).astype(np.float32),5126,'VEC3',34962)}
ii=add(I,5125,'SCALAR',34963)
js={'asset':{'version':'2.0'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'name':'BuoyLow','mesh':0}],'meshes':[{'primitives':[{'attributes':at,'indices':ii,'material':0}]}],
 'materials':[{'name':'buoy_low','pbrMetallicRoughness':{'baseColorFactor':[1,1,1,1],'metallicFactor':0.4,'roughnessFactor':0.6}}],'accessors':accs,'bufferViews':views,'buffers':[{'byteLength':len(bin_)}]}
jb=json.dumps(js,separators=(',',':')).encode()
while len(jb)%4: jb+=b' '
while len(bin_)%4: bin_.append(0)
open(sys.argv[2],'wb').write(b'glTF'+struct.pack('<II',2,12+8+len(jb)+8+len(bin_))+struct.pack('<I',len(jb))+b'JSON'+jb+struct.pack('<I',len(bin_))+b'BIN\x00'+bytes(bin_))
