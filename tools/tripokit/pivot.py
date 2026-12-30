import json,struct,numpy as np,sys
sys.path.insert(0,'/tmp/tri')
src,dst=sys.argv[1:3];d=open(src,'rb').read();n=struct.unpack('<I',d[12:16])[0];j=json.loads(d[20:20+n]);b=bytearray(d[28+n:])
nd=[x for x in j['nodes'] if x['name'].startswith('Turret')][0]
def arr(a):
    a=j['accessors'][a];v=j['bufferViews'][a['bufferView']];o=v.get('byteOffset',0)+a.get('byteOffset',0);return a,o,np.frombuffer(bytes(b[o:o+a['count']*12]),np.float32).reshape(-1,3).copy()
pr=[p for p in j['meshes'][nd['mesh']]['primitives']]
A=[arr(p['attributes']['POSITION']) for p in pr];P=np.concatenate([a[2] for a in A])
print(nd,P.min(0),P.max(0))
hull=[x for x in j['nodes'] if x['name'].startswith('Hull')][0];H=arr(j['meshes'][hull['mesh']]['primitives'][0]['attributes']['POSITION'])[2];print('hull',H.min(0),H.max(0))
# ring: the lowest slice of the turret near the middle
low=P[(P[:,1]<P[:,1].min()+.02*np.ptp(P[:,1]))|(P[:,1]<P[:,1].min()+.01)];print('ring',low.min(0),low.max(0))
c=np.array([0,low[:,1].min(),(low[:,2].min()+low[:,2].max())/2],np.float32)
if len(sys.argv)>3:c[2]=float(sys.argv[3])
for a,o,p in A:
    p-=c;b[o:o+p.nbytes]=p.tobytes();a['min']=p.min(0).tolist();a['max']=p.max(0).tolist()
nd['translation']=c.tolist()
t=json.dumps(j,separators=(',',':')).encode();t+=b' '*(-len(t)%4)
open(dst,'wb').write(b'glTF'+struct.pack('<II',2,28+len(t)+len(b))+struct.pack('<I',len(t))+b'JSON'+t+struct.pack('<I',len(b))+b'BIN\0'+bytes(b));print('pivot',c)
