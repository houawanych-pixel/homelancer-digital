import sys,os,re,json,glob,base64,hashlib,struct
tag,sha,out=sys.argv[1],sys.argv[2],sys.argv[3]
D='/tmp/claude-tool-results/e65fb2f5-d5f4-5859-9eff-b8569a3f100e/'
parts={}
for f in glob.glob(D+'*'):
    s=open(f,errors='ignore').read()
    m=re.search(r'PART(\d+):'+re.escape(tag)+r':([A-Za-z0-9+/=]*):END',s)
    if m: parts[int(m.group(1))]=m.group(2)
n=max(parts)+1; assert all(i in parts for i in range(n)),sorted(parts)
b=base64.b64decode(''.join(parts[i] for i in range(n)))
h=hashlib.sha256(b).hexdigest(); print(n,'parts',len(b),'bytes',h==sha)
assert h==sha
os.makedirs(out,exist_ok=True); open(out+'/pack.bin','wb').write(b)
