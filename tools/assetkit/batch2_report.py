import re, os, sys, glob, json, struct
W='/home/claude/assetwork/work'
C=["Capital","Cruiser","Destroyer","Resupply","TroopTransport","Frigate","Escort","Scout","Bomber"]
def faces(p):
    d=open(p,'rb').read(); n=struct.unpack('<I',d[12:16])[0]; j=json.loads(d[20:20+n])
    return sum(j['accessors'][pr['indices']]['count']//3 for m in j['meshes'] for pr in m['primitives'])
rows=[]
for F in sys.argv[1:]:
    L=F.lower(); r=[F]
    tot=0
    for c in C:
        p='%s/%s/clean/HL_%s_%s.glb'%(W,L,F,c)
        if not os.path.exists(p): r.append('missing'); continue
        sz=os.path.getsize(p); tot+=sz; r.append('%s / %.2f MB'%(format(faces(p),','),sz/1e6))
    r.append('%.1f MB'%(tot/1e6)); rows.append(r)
print('| Faction | '+' | '.join(C)+' | Total |'); print('|'+'---|'*(len(C)+2))
for r in rows: print('| '+' | '.join(r)+' |')
