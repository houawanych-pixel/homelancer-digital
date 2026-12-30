import sys;sys.path.insert(0,'/tmp/tri');from build import *;from sym import symplane;import bmesh
OUT='/tmp/tri/out/';os.makedirs(OUT,exist_ok=True)
def activate(*o):
    bpy.ops.object.select_all(action='DESELECT')
    for x in o:x.select_set(True)
    bpy.context.view_layer.objects.active=o[-1]
def light(name,src,parts,tris,tex,L,glow=False):
    """parts: {node: (P,U,I)} halves with x>=0 (game frame: nose -Z, up +Y); tris for the whole model"""
    reset();s=bpy.context.scene;s.render.engine='CYCLES';s.cycles.samples=4;m=mat(f'/tmp/tri/{src}/col.webp');hi=[];lo=[];tot=sum(len(v[2]) for v in parts.values())
    for n,(p,u,i) in parts.items():
        h=obj(n+'_hi',p,u,i,m);hi.append(h);w=obj(n,p,u,i);activate(w);bm=bmesh.new();bm.from_mesh(w.data);bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=2e-5);bmesh.ops.dissolve_degenerate(bm,edges=bm.edges,dist=1e-6);bmesh.ops.holes_fill(bm,edges=[e for e in bm.edges if e.is_boundary and not all(abs(v.co.x)<1e-5 for v in e.verts)],sides=60)
        # hold the centre line so the two halves meet
        for v in bm.verts:
            if abs(v.co.x)<2e-5:v.co.x=0
        bm.to_mesh(w.data);bm.free();w.data.uv_layers.remove(w.data.uv_layers[0])
        g=w.vertex_groups.new(name='c');g.add([v.index for v in w.data.vertices if v.co.x!=0],1,'REPLACE')
        d=w.modifiers.new('d','DECIMATE');d.ratio=min(1,tris/2/tot);d.vertex_group='c';d.vertex_group_factor=.6;bpy.ops.object.modifier_apply(modifier='d')
        bm=bmesh.new();bm.from_mesh(w.data)
        for v in bm.verts:
            if abs(v.co.x)<1.5e-4:v.co.x=0
        # faces lying in the centre plane are inside the model
        bmesh.ops.delete(bm,geom=[f for f in bm.faces if all(v.co.x==0 for v in f.verts)],context='FACES');bm.to_mesh(w.data);bm.free();lo.append(w)
    activate(*lo);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=.004,area_weight=.3,correct_aspect=True);bpy.ops.uv.pack_islands(margin=.004,rotate=True);bpy.ops.object.mode_set(mode='OBJECT')
    for w in lo:
        for q in w.data.polygons:q.use_smooth=True
        activate(w);bpy.ops.object.shade_auto_smooth(angle=math.radians(50)) if False else None
    dim=max(np.ptp(np.concatenate([p[0] for p in parts.values()]),0))
    B=bpy.data.materials.new('b');B.use_nodes=True;nt=B.node_tree;res={}
    for w in lo:w.data.materials.clear();w.data.materials.append(B)
    for h in hi:
        h.data.materials[0]=m
    nd=nt.nodes.new('ShaderNodeTexImage');nt.nodes.active=nd
    for kind,cs in(('col','sRGB'),('nrm','Non-Color')):
        im=bpy.data.images.new(kind,tex*2,tex*2);im.colorspace_settings.name=cs;nd.image=im;b=s.render.bake;b.use_selected_to_active=True;b.cage_extrusion=dim*.006;b.max_ray_distance=dim*.015;b.margin=10;b.use_clear=False;b.use_pass_direct=b.use_pass_indirect=False;b.use_pass_color=True
        if kind=='nrm':im.generated_color=(.5,.5,1,1)
        for h,w in zip(hi,lo):
            bsdf=m.node_tree.nodes['Principled BSDF'];bsdf.inputs['Metallic'].default_value=0;activate(h,w);bpy.ops.object.bake(type='DIFFUSE' if kind=='col' else 'NORMAL')
        a=np.array(im.pixels[:],np.float32).reshape(tex*2,tex*2,4)[::-1,:,:3];res[kind]=Image.fromarray((a.clip(0,1)*255).round().astype(np.uint8)).resize((tex,tex),Image.LANCZOS);res[kind].save(f'{OUT}{name}_{kind}.jpg',quality=88 if kind=='col' else 90)
    # final: mirror, game scale handled by the game table; one material
    F=bpy.data.materials.new(name);F.use_nodes=True;nt=F.node_tree;bs=nt.nodes['Principled BSDF'];t=nt.nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(f'{OUT}{name}_col.jpg');nt.links.new(t.outputs[0],bs.inputs['Base Color']);t2=nt.nodes.new('ShaderNodeTexImage');t2.image=bpy.data.images.load(f'{OUT}{name}_nrm.jpg');t2.image.colorspace_settings.name='Non-Color';nm=nt.nodes.new('ShaderNodeNormalMap');nt.links.new(t2.outputs[0],nm.inputs['Color']);nt.links.new(nm.outputs[0],bs.inputs['Normal']);bs.inputs['Metallic'].default_value=.35;bs.inputs['Roughness'].default_value=.5
    if glow:
        c=np.asarray(res['col'].convert('HSV')).astype(int);r=np.asarray(res['col']).astype(float);k=((c[...,0]>125)&(c[...,0]<175)&(c[...,1]>110)&(c[...,2]>95));e=Image.fromarray((r*k[...,None]).astype(np.uint8)).resize((tex//2,)*2);e.save(f'{OUT}{name}_glow.jpg',quality=85);t3=nt.nodes.new('ShaderNodeTexImage');t3.image=bpy.data.images.load(f'{OUT}{name}_glow.jpg');nt.links.new(t3.outputs[0],bs.inputs['Emission Color']);bs.inputs['Emission Strength'].default_value=1.0
    n=0
    for h in hi:bpy.data.objects.remove(h)
    for w in lo:
        w.data.materials[0]=F;activate(w);M=w.modifiers.new('m','MIRROR');M.use_axis=(True,False,False);M.use_clip=True;M.merge_threshold=1e-5;bpy.ops.object.modifier_apply(modifier='m');w.data.calc_loop_triangles();n+=len(w.data.loop_triangles)
        w.scale=(1/L,)*3;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    activate(*lo);bpy.ops.export_scene.gltf(filepath=f'{OUT}{name}.glb',use_selection=True,export_format='GLB',export_image_format='AUTO',export_tangents=False,export_yup=True);print('LIGHT',name,'from',tot*2,'to',n,'tris',os.path.getsize(f'{OUT}{name}.glb')//1024,'KB')
    for v,d in dict(q=(.75,1,.6),b=(-.7,-1,.5)).items():render(f'{OUT}{name}_{v}.png',d,res=(720,480))
def turn(P):return P*[-1,1,-1]
def half(P,U,I):   # best half, laid on x>=0
    S=[clip(P,U,I,k*P[:,0]) for k in(1,-1)];ar=[np.linalg.norm(np.cross(p[i[:,1]]-p[i[:,0]],p[i[:,2]]-p[i[:,0]]),axis=1).sum() for p,_,i in S];k=int(np.argmax(ar));p,u,i=S[k]
    return (p,u,i) if k==0 else (p*[-1,1,1],u,i[:,::-1])
if __name__=='__main__':
    todo=sys.argv[1:]
    if 'gun' in todo:
        z=np.load('/tmp/tri/gunship_half.npz');P=turn(z['P']);L=np.ptp(P[:,2]);assert P[:,0].min()>-1e-6;P[:,1]-=(P[:,1].min()+P[:,1].max())/2;P[:,2]-=(P[:,2].min()+P[:,2].max())/2;light('HL_Raven_Gunship','gunship',{'Raven':(P,z['U'],z['I'])},20000,1024,L,True)
    if 'tank' in todo:
        z=np.load('/tmp/tri/tank_half.npz');P=turn(z['P']);P,U,I=P*[-1,1,1],z['U'],z['I'][:,::-1];y0=float(open('/tmp/tri/ring').read());cr=((P[I][:,:,1].min(1)<y0)&(P[I][:,:,1].max(1)>=y0)&(np.abs(P[I][:,:,0]).max(1)<.062))
        l,c=comps(P,I[~cr]);J=I[~cr];top=[k for k in range(int((c>0).sum())) if P[J[l==k]][:,:,1].max()>.1];print('comps',c[:8],'turret',top);tu=np.isin(l,top);cm=P[I[cr]].mean(1);hi_=cm[:,1]>y0
        T=np.concatenate([J[tu],I[cr][hi_]]);H=np.concatenate([J[~tu],I[cr][~hi_]]);g=P[:,1].min();P[:,1]-=g
        mk=lambda f:(lambda u,i:(P[u],U[u],i.reshape(-1,3)))(*np.unique(f,return_inverse=True))
        light('HL_Walker_Tank','tank',{'Hull':mk(H),'Turret':mk(T)},18000,1024,np.ptp(P[:,2]))
    if 'fig' in todo:
        P,U,I=load('fighters');l=np.load('/tmp/tri/fighters/l.npy');A=np.array([[0,0,-1],[1,0,0],[0,-1,0.]]);assert np.linalg.det(A)>0
        for k in range(9):
            p,u,i=comp(P,U,I,l,[k]);c=(p.min(0)+p.max(0))/2;f={0:'Unity',1:'Orion',2:'Imperium'}[int(np.argmin(abs(np.array([.233,0,-.238])-c[1])))];mk=int(np.argmin(abs(np.array([.39,.05,-.31])-c[2])))
            q=(p-c)@A.T;fl=None;e,n,cc=symplane(q,i,(1,0,0));n=n if n[0]>0 else -n;up=np.array([0,1.,0]);up-=up@n*n;up/=np.linalg.norm(up);q=(q-cc)@np.stack([n,up,np.cross(n,up)],1);q[:,1]-=(q[:,1].min()+q[:,1].max())/2;q[:,2]-=(q[:,2].min()+q[:,2].max())/2
            h=half(q,u,i);print(k,f,mk,c.round(2));light(f'HL_{f}_Fighter_New_L{3-mk if False else mk+1}','fighters',{f'{f}{mk}':h},(9000,11000,13000)[mk],1024,np.ptp(h[0][:,2]))
