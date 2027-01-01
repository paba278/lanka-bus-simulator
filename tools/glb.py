"""Small reader of .glb files: data only, nothing in the file is run."""
import json,struct,io
import numpy as np
CT={5120:'<i1',5121:'<u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'}; NC=dict(SCALAR=1,VEC2=2,VEC3=3,VEC4=4,MAT4=16)
class Glb:
    def __init__(s,p):
        b=open(p,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; s.j=json.loads(b[20:20+n]); s.b=b[20+n+8:]
    def acc(s,i):
        a=s.j['accessors'][i]; v=s.j['bufferViews'][a['bufferView']]; t=np.dtype(CT[a['componentType']]); c=NC[a['type']]; o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',0) or t.itemsize*c
        if st==t.itemsize*c: x=np.frombuffer(s.b,t,a['count']*c,o).reshape(-1,c)
        else: x=np.lib.stride_tricks.as_strided(np.frombuffer(s.b,'<u1',offset=o)[:st*(a['count']-1)+t.itemsize*c],(a['count'],t.itemsize*c),(st,1)).copy().view(t).reshape(-1,c)
        x=x.astype(float)
        return x/np.iinfo(t).max if a.get('normalized') else x
    def image(s,tex):
        from PIL import Image
        im=s.j['images'][s.j['textures'][tex]['source']]; v=s.j['bufferViews'][im['bufferView']]; o=v.get('byteOffset',0); return Image.open(io.BytesIO(s.b[o:o+v['byteLength']]))
    def parts(s):
        """[(node name, material index, positions, normals, uv, triangles)] in world space"""
        out=[]
        def M(n):
            if 'matrix' in n: return np.array(n['matrix']).reshape(4,4).T
            m=np.eye(4); x,y,z,w=n.get('rotation',[0,0,0,1]); R=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]); m[:3,:3]=R*np.array(n.get('scale',[1,1,1])); m[:3,3]=n.get('translation',[0,0,0]); return m
        def go(i,m,path):
            n=s.j['nodes'][i]; m=m@M(n); path=path+'/'+n.get('name','')
            if 'mesh' in n:
                for p in s.j['meshes'][n['mesh']]['primitives']:
                    if p.get('mode',4)!=4: continue
                    A=p['attributes']; P=s.acc(A['POSITION'])@m[:3,:3].T+m[:3,3]; N=s.acc(A['NORMAL'])@np.linalg.inv(m[:3,:3]) if 'NORMAL' in A else np.zeros_like(P); N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-12
                    T=s.acc(p['indices']).astype(int).reshape(-1,3) if 'indices' in p else np.arange(len(P)).reshape(-1,3)
                    if np.linalg.det(m[:3,:3])<0: T=T[:,::-1]
                    out.append((path,p.get('material',-1),P,N,s.acc(A['TEXCOORD_0']) if 'TEXCOORD_0' in A else np.zeros((len(P),2)),T,s.acc(A['COLOR_0'])[:,:3] if 'COLOR_0' in A else None))
            for c in n.get('children',[]): go(c,m,path)
        for r in s.j['scenes'][s.j.get('scene',0)]['nodes']: go(r,np.eye(4),'')
        return out
