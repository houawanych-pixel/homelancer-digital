import fs from 'fs';
import {MeshoptDecoder as D} from 'meshoptimizer';
await D.ready;
const dir=process.argv[2]; const b=fs.readFileSync(dir+'/pack.bin');
const hl=b.readUInt32LE(0); const h=JSON.parse(b.slice(4,4+hl).toString()); let o=4+hl;
const vb=new Uint8Array(h.nv*12); D.decodeVertexBuffer(vb,h.nv,12,b.subarray(o,o+h.ve)); o+=h.ve;
const ib=new Uint8Array(h.ni*4); D.decodeIndexBuffer(ib,h.ni,4,b.subarray(o,o+h.ie)); o+=h.ie;
fs.writeFileSync(dir+'/tex.webp',b.subarray(o,o+h.tex));
const q=new Uint16Array(vb.buffer); const pos=new Float32Array(h.nv*3), uv=new Float32Array(h.nv*2);
for(let i=0;i<h.nv;i++){for(let c=0;c<3;c++)pos[i*3+c]=h.mn[c]+q[i*6+c]/65535*(h.mx[c]-h.mn[c]);for(let c=0;c<2;c++)uv[i*2+c]=h.um[c]+q[i*6+3+c]/65535*(h.ux[c]-h.um[c]);}
fs.writeFileSync(dir+'/pos.bin',Buffer.from(pos.buffer));fs.writeFileSync(dir+'/uv.bin',Buffer.from(uv.buffer));fs.writeFileSync(dir+'/idx.bin',Buffer.from(ib.buffer));
console.log(JSON.stringify({nv:h.nv,tris:h.ni/3,mn:h.mn,mx:h.mx}));
