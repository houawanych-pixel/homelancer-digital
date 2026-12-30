import json,io,numpy as np,bpy,math,os
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
def load(n):
    h=json.load(open(f'/tmp/tri/{n}/h.json'));v=np.fromfile(f'/tmp/tri/{n}/v.bin',np.uint16).reshape(-1,6);i=np.fromfile(f'/tmp/tri/{n}/i.bin',np.uint32).reshape(-1,3)
    mn,mx,um,ux=[np.array(h[k],float) for k in('mn','mx','um','ux')]
    return v[:,:3]/65535*(mx-mn)+mn, v[:,3:5]/65535*(ux-um)+um, i
def comps(P,I):
    q=np.round(P*20000).astype(np.int64);_,inv=np.unique(q,axis=0,return_inverse=True);t=inv.ravel()[I];n=t.max()+1
    _,l=connected_components(coo_matrix((np.ones(2*len(t),np.int8),(np.r_[t[:,0],t[:,1]],np.r_[t[:,1],t[:,2]])),shape=(n,n)),directed=False);l=l[t[:,0]]
    c=np.bincount(l);o=np.argsort(-c);r=np.empty(len(c),int);r[o]=range(len(c));return r[l],c[o]
def reset(): bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(col,orm=None,name='m',flat=True):
    m=bpy.data.materials.new(name);m.use_nodes=True;nt=m.node_tree;b=nt.nodes['Principled BSDF'];t=nt.nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(col,check_existing=True);nt.links.new(t.outputs[0],b.inputs['Base Color']);b.inputs['Roughness'].default_value=.55;b.inputs['Metallic'].default_value=.25;return m
def obj(name,P,uv,I,m=None):
    # glTF y-up -> blender z-up
    B=np.c_[P[:,0],-P[:,2],P[:,1]];me=bpy.data.meshes.new(name);me.from_pydata(B.tolist(),[],I.tolist());l=me.uv_layers.new(name='UVMap');f=I.reshape(-1);u=uv[f].copy();u[:,1]=1-u[:,1];l.data.foreach_set('uv',u.astype(np.float32).ravel());me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
    if m: me.materials.append(m)
    o=bpy.data.objects.new(name,me);bpy.context.scene.collection.objects.link(o);return o
def render(path,direction,up=(0,0,1),size=None,center=None,res=(900,700),objs=None,film=(.05,.07,.1)):
    from mathutils import Vector
    s=bpy.context.scene;obs=objs or [o for o in s.objects if o.type=='MESH' and not o.hide_render];pts=np.concatenate([np.array([o.matrix_world@Vector(c) for c in o.bound_box]) for o in obs]);c=Vector(center) if center is not None else Vector((pts.min(0)+pts.max(0))/2);d=Vector(direction).normalized()
    cam=s.camera
    if not cam: cd=bpy.data.cameras.new('c');cam=bpy.data.objects.new('c',cd);s.collection.objects.link(cam);s.camera=cam;cd.type='ORTHO';cd.clip_end=100
    z=d;x=Vector(up).cross(z).normalized();y=z.cross(x)
    from mathutils import Matrix
    cam.matrix_world=Matrix.Translation(c+d*20)@Matrix((x,y,z)).transposed().to_4x4()
    pr=pts-np.array(c);w=np.ptp(pr@np.array(x));hh=np.ptp(pr@np.array(y));cam.data.ortho_scale=size or max(w,hh*res[0]/res[1])*1.06
    if not s.world: s.world=bpy.data.worlds.new('w')
    s.world.use_nodes=True
    s.world.node_tree.nodes['Background'].inputs[0].default_value=(1,1,1,1);s.world.node_tree.nodes['Background'].inputs[1].default_value=.7
    if not bpy.data.lights:
        for r,e in(((.6,.3,.4),3),((.9,-.4,3.4),1.6)):
            l=bpy.data.lights.new('s','SUN');l.energy=e;lo=bpy.data.objects.new('s',l);lo.rotation_euler=r;s.collection.objects.link(lo)
    s.render.engine='CYCLES';s.cycles.samples=16;s.cycles.use_denoising=False;s.render.resolution_x,s.render.resolution_y=res;s.render.film_transparent=True;s.view_settings.view_transform='Standard';s.render.filepath=path;bpy.ops.render.render(write_still=True)
