# swapimg.py SRC.glb DEC.glb OUT.glb : put SRC's original JPEG images into the decimated GLB (same order), rewrite buffer
import json,struct,sys
def rd(p):
    d=open(p,'rb').read();n=struct.unpack('<I',d[12:16])[0];j=json.loads(d[20:20+n]);b=d[20+n+8:];return j,b
sj,sb=rd(sys.argv[1]); dj,db=rd(sys.argv[2])
simgs=[sb[sj['bufferViews'][im['bufferView']].get('byteOffset',0):][:sj['bufferViews'][im['bufferView']]['byteLength']] for im in sj.get('images',[])]
# map decimated textures by material slot: assume same count/order
assert len(dj.get('images',[]))==len(simgs), (len(dj.get('images',[])),len(simgs))
imgviews={im['bufferView'] for im in dj['images']}
out=bytearray(); views=[]; remap={}
for i,bv in enumerate(dj['bufferViews']):
    if i in imgviews: continue
    while len(out)%4: out.append(0)
    o=bv.get('byteOffset',0); nb=dict(bv); nb['byteOffset']=len(out); out+=db[o:o+bv['byteLength']]; remap[i]=len(views); views.append(nb)
for k,im in enumerate(dj['images']):
    while len(out)%4: out.append(0)
    views.append({'buffer':0,'byteOffset':len(out),'byteLength':len(simgs[k])}); out+=simgs[k]
    im['bufferView']=len(views)-1; im['mimeType']='image/jpeg'; im.pop('uri',None)
for a in dj['accessors']:
    if 'bufferView' in a: a['bufferView']=remap[a['bufferView']]
dj['bufferViews']=views; dj['buffers']=[{'byteLength':len(out)}]
jb=json.dumps(dj,separators=(',',':')).encode()
while len(jb)%4: jb+=b' '
while len(out)%4: out.append(0)
with open(sys.argv[3],'wb') as f:
    f.write(b'glTF'+struct.pack('<II',2,12+8+len(jb)+8+len(out)));f.write(struct.pack('<I',len(jb))+b'JSON'+jb);f.write(struct.pack('<I',len(out))+b'BIN\x00'+bytes(out))
