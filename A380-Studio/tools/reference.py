"""Prepare amvlab's CC BY 4.0 A380 for offline use. No game binaries required."""
import json,struct,hashlib
from pathlib import Path
base=Path(__file__).resolve().parents[1]
data=(base/'reference/A380_nologo.glb').read_bytes()
assert hashlib.sha256(data).hexdigest()=='785045c8467e8db10ba3b89a01a2d3c0184669b977964487a3a57825fa7c4619'
n=int.from_bytes(data[12:16],'little')
doc=json.loads(data[20:20+n]);buf=data[n+28:]
def unpack(i,fmt):
    rec=doc['accessors'][i];view=doc['bufferViews'][rec['bufferView']]
    start=view['byteOffset']+rec.get('byteOffset',0)
    return list(struct.iter_unpack('<'+fmt,buf[start:start+struct.calcsize('<'+fmt)*rec['count']]))
p=doc['meshes'][0]['primitives'][0]
pts=[tuple(round(a/1000,3)for a in q) for q in unpack(p['attributes']['POSITION'],'fff')]
links={}
def find(q):
    while q in links:
        q=links[q]
    return q
tris=[tuple(pts[j[0]] for j in r)for r in zip(*[iter(unpack(p['indices'],'H'))]*3)]
for t in tris:
    for a in t[1:]:
        if find(a)!=find(t[0]):links[find(a)]=find(t[0])
groups={}
for t in tris:groups.setdefault(find(t[0]),[]).append(t)
groups=sorted(groups.values(),key=len,reverse=True)
assert len(groups)==26 and len(tris)==3338
def cut(t,d):
    out=[]
    for a,b in zip(t,t[1:]+t[:1]):
        aa=a[0]*d-3.93;bb=b[0]*d-3.93
        if aa>=0:out.append(a)
        if (aa>=0)!=(bb>=0):out.append(tuple(round(u+aa/(aa-bb)*(v-u),4) for u,v in zip(a,b)))
    return [*out]if len(out)>2 else []
wings=[p for tri in groups[0] for side in [-1,1] if (p:=cut(tri,side))]
def pack(groups):
    index={};g=[]
    for faces in groups:
        fs=[]
        for face in faces:
            f=[]
            for v in face:
                if v not in index:index[v]=len(index)
                f.append(index[v])
            fs.append(f)
        g.append(fs)
    return {'v':list(index),'g':g}
air=pack(groups+[wings])
(base/'src/amv.json').write_text(json.dumps(air,separators=(',',':')),'utf8')
print('CC BY 4.0 amvlab A380',len(tris),'source faces',len(wings),'outboard polygons')

