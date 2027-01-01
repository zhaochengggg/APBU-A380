import {readFileSync} from 'node:fs'
import assert from 'node:assert/strict'
import * as M from '../src/model.js'
import * as F from '../src/freight.js'
import * as T from '../src/motion.js'
import {trialReason,exitRisk} from '../src/loader.js'
const m=M.basic(),rail=m.parts.find(o=>o.type==='tie'),shelf=m.parts.find(o=>o.type==='shelf')
const load=F.load
let cases=0
for(const type of ['shelf','tie']){
 for(const cols of type==='shelf'?[2]:Array.from({length:F.maxColumns-1},(_,i)=>i+2)){
  for(let at=0;at<cols*2;at++)for(const n of [1,2,4])for(const turned of n===2?[false,true]:[false])for(const tall of [false,true]){
   const o=M.obj(type,0,0,2,{cols})
   const p=load(at,n,tall,turned)
   const x=at%cols,y=Math.floor(at/cols)
   const expected=type==='shelf'?!tall&&n===1:n===1?true:n===4?x<cols-1&&y===0:turned?y===0:x<cols-1
   assert.equal(!F.invalid(o,p),expected)
   if(expected){
    const b=F.fit(o,p)
    assert(Math.abs(b.x)+b.l/2<o.l/2&&Math.abs(b.y)+b.w/2<o.w/2)
    assert.equal(new Set(F.cells(o,p)).size,n)
    o.loads.push(p)
    assert(F.invalid(o,p))
    for(let q of F.cells(o,p)){
     assert.equal(F.owner(o,q),p)
     assert(F.invalid(o,load(q)))
    }
   }
   cases++
  }
 }
}
assert.deepEqual(F.totals(m),{floor:44,shelf:16,bound:7,pieces:4,loose:0,count:60})
assert.deepEqual(F.cells(rail,rail.loads[0]),[5,6,27,28])
assert.deepEqual(F.cells(rail,load(2,2,true,true)),[2,24])
assert.equal(F.recols({...rail,loads:[load(2)]},2),null)
assert.deepEqual(F.recols({...rail,loads:[load(23)]},4).loads,[load(5)])
assert.equal(F.invalid(shelf,load(3,1,true)).includes('限高'),true)
const legacyShelf=M.obj('shelf',0,0,2)
assert.match(F.invalid(legacyShelf,load(0,2)),/单格矮货/)
F.parseMount(legacyShelf,{cols:2,loads:[load(0,2)]})
assert.equal(F.owner(legacyShelf,1).n,2)
assert.throws(()=>F.parseMount(M.obj('shelf',0,0,2),{cols:2,loads:[load(0,2,false,true)]}),/跨层/)
const full=M.basic()
for(const o of full.parts.filter(F.isMount)){
 o.loads=o.type==='shelf'?[0,1,2,3].map(i=>load(i)):o.cols===3?[load(0,4,true),load(2,2,true,true)]:Array.from({length:o.cols/2},(_,i)=>load(2*i,4,true))
}
M.sync(full)
assert.equal(F.totals(full).bound,60)
assert.equal(F.totals(full).pieces,27)
assert.deepEqual(M.inspect(full).issues,[])
assert.deepEqual(M.normalize(JSON.parse(JSON.stringify(full))),full)
const tags=M.exportsFor(full).nodes.flatMap(o=>o.freight?.slots.map(s=>s.key)||[])
assert.equal(tags.length,60);assert.equal(new Set(tags).size,60)
const old=M.normalize(JSON.parse(readFileSync('qa/legacy-50.json','utf8')))
const snapshot=JSON.stringify(old)
const upgraded={...old,parts:M.continuousHold(old)}
assert.equal(snapshot,JSON.stringify(old))
assert.deepEqual(F.totals(upgraded),{floor:44,shelf:16,pieces:18,bound:50,count:60,loose:0})
assert.deepEqual(M.inspect(upgraded).issues,[])
assert.deepEqual(M.normalize(upgraded),upgraded)
for(const v of old.parts.filter(o=>o.type==='tie')){
 for(const p of v.loads){
  const b=F.fit(v,p)
  const next=upgraded.parts.find(o=>o.type==='tie')
  assert(next.loads.some(q=>{
   const a=F.fit(next,q)
   return p.n===q.n&&p.tall===q.tall&&p.turned===q.turned&&a.y===b.y&&Math.abs((v.x+b.x)-(next.x+a.x))<=36
  }))
 }
}
const previous=M.clone(old)
previous.parts=previous.parts.filter(o=>!['holdTieE','holdTieG','holdTieH','holdShelfC','holdShelfD'].includes(o.id))
const kept=JSON.stringify(previous)
assert.equal(F.totals(previous).count,14)
assert.equal(F.totals({parts:M.continuousHold(previous)}).count,60)
assert.equal(kept,JSON.stringify(previous))
previous.parts.push(M.obj('cargo',352,108,2,{locked:true}))
assert.equal(M.continuousHold(previous),null)
for(const edit of [{x:355},{locked:true},{a:90},{name:'定制地绑'}]){
 const test=M.clone(old)
 Object.assign(test.parts.find(o=>o.id==='holdTieG'),edit)
 assert.equal(M.continuousHold(test),null)
}
const empty={...rail,loads:[]}
for(let i=0;i<21;i++){
 const p=load(i,4,true)
 assert.equal(F.invalid(empty,p),'')
 assert.deepEqual(F.cells(empty,p),[i,i+1,i+22,i+23])
 assert.equal(F.fit(empty,load(i+1)).x-F.fit(empty,load(i)).x,F.railPitch)
}
assert.match(trialReason(empty,load(20,4,true),m.hull,{x:-650,y:-35}),/太远/)
assert.equal(trialReason(empty,load(20,4,true),m.hull,{x:1099,y:-35}),'')
assert.throws(()=>F.syncMount({...empty,cols:23}))
for(const scheme of [full,M.cargoExample()]){
 if(scheme!==full)for(let o of scheme.parts.filter(F.isMount)){
  o.loads=Array.from({length:o.cols*2},(_,i)=>load(i,1,o.type==='tie'))
 }
 M.sync(scheme)
 const state=M.inspect(scheme),map=state.maps[2]
 assert.deepEqual(state.issues,[])
 assert.equal(F.totals(scheme).bound,60)
 assert.equal(M.continuousHold(scheme),null)
 for(const unit of scheme.parts.filter(F.isMount)){
  for(let i=0;i<unit.cols;i++){
   const x=unit.x+F.fit(unit,load(i)).x
   assert.equal(map.at(x,-35)?.zone,map.big)
   assert(M.distance(M.footprint(unit),x,-35)<155)
  }
 }
 const door=M.doorEntry(scheme.hull,scheme.parts.find(o=>o.id==='holdDoor'))
 const [sx,sy]=M.stairEnds(scheme.parts.find(o=>o.id==='holdStair'))[0]
 const walker={x:door.x,y:door.y,d:2,z:-166}
 const move=(x,y)=>{T.movePlanar(walker,scheme,map.solid,x-walker.x,y-walker.y);assert(Math.hypot(walker.x-x,walker.y-y)<.001)}
 move(door.x,0);move(sx,sy);move(-1090,0);move(-1090,-80);move(-685,-80);move(-685,-35);move(1214,-35)
 move(-685,-35);move(-685,-80);move(-1090,-80);move(-1090,0);move(door.x,0);move(door.x,door.y)
}
console.log('PASS 60 distinct slots, 2x22 contiguous ground grid, both full loads, all columns, stairs and door, safe migration')
const copy=M.clone(full)
copy.parts.find(o=>o.id==='holdTie').loads.push(load(0,1,true))
assert.throws(()=>M.normalize(copy))
copy.parts.find(o=>o.id==='holdTie').loads=[load(21,4,true)]
assert.throws(()=>M.normalize(copy))
assert.match(trialReason({...rail,loads:[]},load(0,4,true),{...m.hull,hold:129}),/空间不足/)
const r=M.exportsFor(full).nodes.find(n=>n.id==='holdTie')
assert.equal(new Set(r.freight.loads.flatMap(t=>t.cells)).size,44)
assert.equal(r.freight.slots[1].centre[0]-r.freight.slots[0].centre[0],88)
assert.equal(r.freight.slots[22].centre[1]-r.freight.slots[0].centre[1],80)
assert(!M.walkable(m,2,-194,rail.y,M.solidSet(m,2)))
assert(M.walkable(m,2,rail.x+88,rail.y,M.solidSet(m,2)))
const trap=M.basic()
trap.parts=trap.parts.filter(p=>p.deck!==2||p.type==='door'||p.type==='stair')
const platform=M.obj('tie',0,0,2)
trap.parts.push(platform,M.obj('wall',0,-130,2,{w:99,l:14,h:146}),M.obj('wall',0,130,2,{w:99,l:14,h:146}))
assert.equal(exitRisk(platform,load(0,4,true),trap,{d:2,x:210,y:0}).includes('切断'),true)
assert.equal(exitRisk(platform,load(0,1,true),trap,{d:2,x:210,y:0}),'')
assert.match(trialReason(platform,load(0,4,true),trap.hull,{d:2,x:0,y:0}),/人物/)
console.log('PASS',cases,'footprints including rotation, rack height limits, overlap, full 60/60, invalid imports, export and empty floor')
const actor=(h,d,x=0,y=-33)=>({x,y,z:M.floorZ(h,d),d,flight:null,tour:null})
const h=m.hull,solid=M.solidSet(full,2)
const c=actor(h,2,-620,-33)
assert.equal(T.headroom(h,c.d,c.x,c.y),22)
let low=0
for(const dt of [1/15,1/30,1/60,1/120,1/144,.25]){
 const before=c.x
 for(let i=0;i<1000;i++){
  const dir=i%200<100?1:-1
  assert(!T.requestJump(c,h))
  T.advanceJump(c,h,dt)
  T.movePlanar(c,full,solid,dir*2,0)
  assert.equal(c.d,2);assert.equal(c.z,-166);assert.equal(c.flight,null);low++
 }
 assert.equal(c.x,before)
}
T.movePlanar(c,full,solid,500,0);assert.equal(c.x,-120)
T.movePlanar(c,full,solid,0,300)
assert(c.y<8)
const pos=c.y
T.movePlanar(c,full,solid,0,-20);assert(c.y<pos)
T.movePlanar(c,full,solid,0,-320);assert(c.y>-92)
const byWall=c.y;T.movePlanar(c,full,solid,0,30);assert(c.y>byWall)
for(const level of [2,0]){
 for(let space of [0,1,22,43,43.999,44,45,80]){
  const q={...h,[level===2?'hold':'gap']:M.PLAYER.height+h.slab+space}
  const u=actor(q,level)
  assert.equal(T.requestJump(u,q),space>=44)
  for(let i=0;i<200;i++){
   T.advanceJump(u,q,1/120)
   assert(u.z-M.floorZ(q,level)<=space+.001)
   assert(u.z>=M.floorZ(q,level))
   assert.equal(u.d,level)
  }
  assert.equal(u.z,M.floorZ(q,level))
 }
}
let jumps=0
for(const deck of [0,1])for(let step of [1/15,1/30,1/60,1/120,1/144,.25]){
 const a=actor(h,deck),base=a.z
 for(let k=0;k<100;k++){
  assert(T.requestJump(a,h))
  let down=false,prev=a.z
  for(let i=0;i<160&&a.flight;i++){
   assert(!T.requestJump(a,h))
   T.advanceJump(a,h,step)
   assert(a.d===deck&&a.z>=base&&a.z<=base+42.00001)
   if(down)assert(a.z<=prev+1e-6)
   if(a.z<prev-1e-5)down=true
   prev=a.z
  }
  assert(!a.flight&&a.z===base)
  jumps++
 }
 a.tour={};assert(!T.requestJump(a,h))
}
const airborne=actor(h,1,0,0)
assert(T.requestJump(airborne,h))
T.advanceJump(airborne,h,.29)
T.movePlanar(airborne,m,[],0,600)
assert(T.headroom(h,1,airborne.x,airborne.y)>=44)
const last=airborne.y
T.advanceJump(airborne,h,.4);T.movePlanar(airborne,m,[],0,-40)
assert.equal(airborne.y,last-40)
console.log('PASS',low,'inhibited jumps,',jumps,'single arcs, stair interlock, wall recovery, 44 cm boundary, curved ceiling')

// Layout 06 has opposite inner rows. Pack every 2x2 footprint, then
// round-trip the editor's geometry and contents without a legacy upgrade.
{
 const layout06=M.normalize(JSON.parse(readFileSync(new URL('../../layouts/06.json',import.meta.url),'utf8')))
 const banks=layout06.parts.filter(F.isMount)
 assert.equal(banks.length,2)
 assert.equal(F.totals(layout06).floor,88)
 assert.equal(F.totals(layout06).shelf,0)
 for(const bank of banks){
  assert.equal(F.unitLabel(bank,0),bank.y<0?'01外':'01内')
  assert.equal(F.unitLabel(bank,22),bank.y<0?'01内':'01外')
  bank.loads=[]
  for(let i=0;i<22;i+=2){
   const unit=F.load(i,4,true)
   assert.equal(F.invalid(bank,unit),'')
   bank.loads.push(unit)
  }
  F.syncMount(bank)
 }
 const restored=M.normalize(JSON.parse(JSON.stringify(layout06)))
 assert.equal(F.totals(restored).bound,88)
 assert.deepEqual(M.inspect(restored).issues,[])
 console.log('PASS 06 mirrored labels and 22 four-cell loads, 88/88 slots')
}
