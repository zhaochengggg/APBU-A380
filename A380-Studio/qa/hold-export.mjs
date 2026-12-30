// Cross-check the optional cargo-only configuration without touching a user's draft.
import {gameHold} from '../src/hold-game.js'
import {basic} from '../src/model.js'
import assert from 'node:assert/strict'
import {writeFileSync} from 'node:fs'
const records=[],base=basic()
for(let n=2;n<=22;n++)for(let r=0;r<=4;r++)for(const x of [-1400,0,1433]){
 const m=structuredClone(base)
 const t=m.parts.find(o=>o.type==='tie')
 Object.assign(t,{x,cols:n,l:88*n,loads:[]})
 const rack=m.parts.filter(o=>o.type==='shelf')
 rack.forEach((s,i)=>s.x=[-492,-324,766,934][i])
 m.parts=m.parts.filter(o=>o.type!=='shelf'||rack.indexOf(o)<r)
 const before=JSON.stringify(m)
 const {config,issues,capacity}=gameHold(m)
 assert.deepEqual(issues,[])
 assert.equal(JSON.stringify(m),before)
 assert.equal(config.cols,n)
 assert.equal(capacity,n*2+r*4)
 assert.ok(config.x-n*44>=-996&&config.x+n*44<=1048)
 assert.equal(config.x,Math.max(-996+n*44,Math.min(1048-n*44,x)))
 assert.deepEqual(config.bays,[-492,-324,766,934].slice(0,r))
 assert.deepEqual(Object.keys(config).sort(),['bays','build','cols','format','x'])
 assert.equal(config.format,'cabinlab.cargo.1')
 assert.equal(config.build,27472029)
 records.push(config)
}
for(const [type,attr] of [
 ['tie',{cols:1,l:88}],['tie',{cols:23,l:2024}],['tie',{a:90}],['tie',{y:-30}],['tie',{x:NaN}],['tie',{y:undefined}],
 ['shelf',{a:180}],['shelf',{x:Infinity}],['shelf',{x:935}],['shelf',{x:-493}],['shelf',{y:25}],['shelf',{x:-103}],['shelf',{l:155}]
]){
 const m=structuredClone(base)
 Object.assign(m.parts.find(o=>o.type===type),attr)
 assert.equal(gameHold(m).config,undefined)
}
for(const type of ['shelf','tie']){
 const m=structuredClone(base)
 m.parts.push(structuredClone(m.parts.find(o=>o.type===type)))
 assert.ok(gameHold(m).issues.length)
}
const m=structuredClone(base);m.hull.hold=0
assert.ok(gameHold(m).issues.length)
if(process.argv[2])writeFileSync(process.argv[2],JSON.stringify(records))
console.log('PASS',records.length,'layouts with 2-22 columns, 0-4 racks, both end walls and midpoint. Rejected 16 invalid layouts.')

