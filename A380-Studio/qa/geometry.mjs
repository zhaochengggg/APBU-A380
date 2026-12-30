import assert from 'node:assert/strict'
import * as G from '../src/model.js'
const clean=()=>G.sync(G.basic())
const m=clean()
const cargo=G.cargoExample()
assert.deepEqual(G.stats(cargo),[8,12])
assert.equal(G.cargoCount(cargo),60)
assert.deepEqual(G.inspect(cargo).issues,[])
assert.deepEqual(G.normalize(cargo),cargo)
assert.deepEqual(G.stats(m),[10,10])
const ex=G.exportsFor(m)
assert.deepEqual(ex.floors.map(f=>[f.z,f.holes.length]),[[0,1],[224,1],[-166,0]])
const lower=ex.nodes.find(o=>o.id==='holdStair')
assert.equal(lower.toFloor,0)
assert.equal(lower.centreline[0][2],-166)
assert.equal(lower.centreline.at(-1)[2],0)
assert.equal(ex.nodes.filter(o=>o.freight&&o.location[2]===-166).length,5)
assert.equal(ex.freight.bound,7);assert.equal(ex.freight.pieces,4)
const prev=clean()
prev.parts=prev.parts.filter(o=>o.deck!==2)
delete prev.hull.hold;prev.hull.height=612;prev.hull.belly=134
assert.equal(G.exportsFor(G.normalize(prev)).floors.length,2)
assert.equal(G.inspect(G.equipHold(G.normalize(prev))).issues.length,0)
const blocked=clean()
blocked.parts.push(G.obj('wall',0,0,2,{w:330,l:12,h:146}))
assert(G.inspect(blocked).issues.some(o=>o.deck===2))
const overlap=clean()
const crate=G.obj('cargo',380,111,2);overlap.parts.push(crate)
crate.x=380;crate.y=111
assert(!G.inspect(overlap).issues.some(p=>p.ids.includes('seat00b')))
crate.h=160
assert(G.inspect(overlap).issues.some(p=>p.ids.includes(crate.id)&&p.message.includes('顶部'))) 
assert.deepEqual(G.inspect(m).issues,[])
assert.deepEqual(G.normalize(JSON.parse(JSON.stringify(m))),m)
assert.equal(G.exportsFor(m).floors[1].holes.length,1)
assert.equal(G.exportsFor(m).nodes.filter(o=>o.type==='Seat').length,20)
for(let [sub,l,w]of [[0,395,112],[1,305,195],[2,185,185]]){
 let plan=clean(),o=plan.parts[0]
 Object.assign(o,{sub,l,w})
 assert.deepEqual(G.inspect(plan).issues,[])
 let t=G.steps(o)
 assert.equal(t.at(-1).z,plan.hull.gap)
 for(let f of t)for(let p of f.poly)assert(G.distance(G.footprint(o),...G.point(o,...p))<.1)
 let c=G.stairEnds(o)
 const travel=G.stairTrack(o)
 assert.deepEqual(travel[0],[...c[0],0])
 assert.deepEqual(travel.at(-1),[...c[1],o.h])
 for(let k=1;k<travel.length-1;k++){
  assert(travel[k-1][2]<=travel[k][2])
  assert(G.distance(G.footprint(o),...travel[k].slice(0,2))<0)
 }
 const map=G.inspect(plan).maps
 c.forEach(([x,y],i)=>assert.equal(map[i].at(x,y)?.zone,map[i].big))
}
let x=clean(),st=x.parts[0]
st.x=250;st.y=110
const collisions=G.inspect(x).issues.filter(p=>p.code==='stair-overlap')
assert.equal(collisions.length,5)
assert.deepEqual(collisions.map(p=>p.deck).sort(),[0,0,0,1,1])
st.x=740;st.y=-253
assert(G.inspect(x).issues.some(p=>p.message.includes('地板边界')))
x=clean()
x.parts.push(G.obj('wall',-415,0,0,{w:455,l:12,id:'block'}))
const flags=G.inspect(x).issues
assert(flags.some(q=>q.message.includes('无法到达')))
assert(!flags.some(q=>q.ids.includes('block')))
x=clean()
x.parts.push(G.obj('cart',1100,-199))
assert(G.inspect(x).issues.some(q=>q.message.includes('80 cm')))
x=clean()
x.parts.push(G.obj('wall',520,0,1,{l:20,w:102,h:165}))
assert(G.inspect(x).issues.some(q=>q.message.includes('梯口')))
x=clean()
x.hull.height=445
assert(G.inspect(x).issues.some(q=>q.message.includes('顶部触碰')))
x=clean()
for(let s of [-1,1])for(let w of [481,599,680])for(let q of [-1000,340,1125]){
 x.hull.width=w
 let door=x.parts.find(o=>o.type==='door');door.x=q;door.side=s;G.sync(x)
 assert(Math.abs(door.y-s*G.half(x.hull,q,0))<1e-6)
}
for(const d of m.parts.filter(o=>o.type==='door')){
 const fit=G.doorFit(m.hull,d)
 assert.equal(fit.samples,664)
 assert(fit.error<.17)
 if(d.id==='doorL'||d.id==='doorR')assert(fit.error<.08)
 const pt=G.doorPoint(m.hull,d,0,.5)
 for(const angle of [0,15,45,75,98]){
  const out=G.rotatedDoor(m.hull,d,angle,pt)
  assert.equal(out[2],pt[2])
  assert((out[1]-pt[1])*d.side>=-1e-5)
  const back=G.rotatedDoor(m.hull,d,-angle,out)
  assert(Math.hypot(...pt.map((v,i)=>v-back[i]))<1e-6)
 }
}
for(let [type,bad]of [['l',-2],['x',NaN],['type','<bad>'],['type','__proto__'],['id','" onclick="']]){
 x=clean();x.parts[0][type]=bad;assert.throws(()=>G.normalize(x))
}
x=clean();x.parts[0].id=x.parts[1].id;assert.throws(()=>G.normalize(x))
console.log('PASS 20 seat sample, 3 staircase openings, 5 collisions, ramp access, door zone, wall separation, headroom, curved side stations, cargo deck offsets, upgrade, 4 x 664 closed door samples, reversible swing, import validation')


import {staircaseCase} from './staircase-case.mjs'
{
 const m=staircaseCase(),id='holdStair',stair=m.parts.find(o=>o.id===id)
 const rack=m.parts.find(o=>o.name==='左侧行李架')
 const first=G.inspect(m),q=first.issues[0]
 assert.deepEqual(G.stats(m),[8,18])
 assert.equal(G.cargoCount(m),60)
 assert.equal(first.issues.length,1)
 assert.deepEqual(q.ids,[id,rack.id])
 assert.equal(q.deck,0);assert.equal(q.code,'stair-overlap');assert(q.opening)
 assert.equal(q.depth,6)
 assert.deepEqual(G.bounds(q.patch),{x0:-956,x1:-791,y0:-87,y1:-81})
 assert.deepEqual(G.inspect({...m,parts:[...m.parts].reverse()}).issues,first.issues)
 assert.equal(G.stairIndicators(m,first,2)[0].other,rack)
 assert.equal(G.stairIndicators(m,first,2)[0].remote,true)
 assert.equal(G.stairIndicators(m,first,0)[0].remote,false)
 assert.equal(G.stairIndicators(m,first,1).length,0)
 assert(!G.solidSet(m,2).some(p=>p.o===rack))
 assert(G.walkable(m,2,rack.x,rack.y,first.maps[2].solid))
 assert(!G.walkable(m,0,rack.x,rack.y,first.maps[0].solid))
 const before=G.clone(m)
 const move=G.stairClearance(m,id,first)
 assert.deepEqual(move,{x:-920,y:-30,dx:0,dy:10})
 assert.deepEqual(m,before)
 stair.locked=true;assert.equal(G.stairClearance(m,id,first),null);stair.locked=false
 stair.y=move.y
 const clear=G.inspect(m)
 assert.deepEqual(clear.issues,[])
 assert.deepEqual(G.stairIndicators(m,clear,2),[])
 assert.equal(G.stairClearance(m,id,clear),null)
 for(const [i,d] of [2,0].entries())assert.equal(clear.maps[d].at(...G.stairEnds(stair)[i]).zone,clear.maps[d].big)
 stair.y=-34;assert.deepEqual(G.inspect(m).issues,[])
 stair.y=-35;assert.equal(G.inspect(m).issues[0].depth,1)
 stair.y=40;assert.equal(G.stairClearance(m,id).dy,-10)
 stair.y=-40
 m.parts=m.parts.filter(p=>p.id!==rack.id)
 const removed=G.inspect(m)
 assert.deepEqual(removed.issues,[])
 assert.deepEqual(G.stairIndicators(m,removed,2),[])
 rack.deck=1;m.parts.push(rack)
 assert.equal(G.sharedDeck(stair,rack),null)
 assert(!G.inspect(m).issues.some(i=>i.ids.includes(id)))
 assert(!G.solidSet(m,2).some(p=>p.o===rack))
 for(const sub of [0,1,2]){
  rack.deck=0;Object.assign(stair,{sub,a:27,l:sub===2?185:258,w:sub===2?185:sub===1?168:94})
  const hit=G.inspect(m,false).issues.find(q=>q.ids.includes(id)&&q.ids.includes(rack.id))
  assert(hit&&hit.deck===0&&hit.patch.length>=3&&hit.depth>0)
  for(const [x,y] of hit.patch)for(const shape of [stair,rack])assert(G.distance(G.footprint(shape),x,y)<.001)
 }
}
{
 const m=G.basic(),stairs=m.parts[0]
 const door=m.parts.find(o=>o.id==='doorL')
 const lower=m.parts.find(o=>o.id==='holdStair')
 Object.assign(lower,{x:door.x,y:-165,l:114})
 const hit=G.inspect(m).issues.find(i=>i.ids.includes(door.id)&&i.ids.includes(lower.id))
 assert.equal(hit.deck,0);assert.equal(hit.opening,true)
 assert.equal(hit.code,'stair-overlap');assert.match(hit.message,/80 cm/)
 assert.deepEqual(G.bounds(hit.area),G.bounds(G.footprint(G.doorEntry(m.hull,door))))
 Object.assign(lower,{x:stairs.x,y:stairs.y})
 const r=G.inspect(m),contact=r.issues.find(t=>t.ids.includes(lower.id)&&t.ids.includes(stairs.id))
 assert.equal(contact.deck,0)
 assert(G.stairIndicators(m,r,2).some(k=>k.remote&&k.other===stairs))
 assert(G.stairIndicators(m,r,1).some(k=>k.remote&&k.other===lower))
}
console.log('PASS stair projections on 8+18, true contact polygons, reversed order, both floors, obstacle removed, no phantom solids, 3 stair types, lock, 10 cm clearance and common landing')

