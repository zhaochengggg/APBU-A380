import assert from 'node:assert/strict'
import './hold-export.mjs'
import {readFileSync} from 'node:fs'
import {KIND,basic,cargoExample,clone,inspect,normalize,sync,stats} from '../src/model.js'
import {auditDesign,auditView,checkedBuild,gameplay,inLibrary,standardRacks} from '../src/gameplay.js'
import {staircaseCase} from './staircase-case.mjs'
assert.deepEqual(Object.keys(gameplay).sort(),Object.keys(KIND).sort())
assert.deepEqual(Object.keys(KIND).filter(x=>!inLibrary(x)).sort(),['bench','rack'])
for(const m of [basic(),cargoExample(),basic(true)]){
 const before=JSON.stringify(m)
 const a=auditDesign(m)
 assert.equal(a.byType.rack+a.byType.bench+a.wideShelf,0)
 assert.deepEqual(a.seats,stats(m))
 if(!m.parts.length)assert.equal(a.slots.count,0)
 else assert.deepEqual(a.slots,{count:60,bound:7,pieces:4,floor:44,shelf:16,loose:0})
 assert.match(auditView(m,true),/当前草稿未自动载入游戏/)
 assert.equal(JSON.stringify(m),before)
}
const test=normalize(staircaseCase()),before=clone(test)
assert.equal(standardRacks(test).length,2)
assert.equal(auditDesign(test).wideShelf,1)
assert.doesNotMatch(auditView(test,false),/data-do="clearLegacyRacks"/)
assert.match(auditView(test,true),/data-do="clearLegacyRacks"/)
assert.deepEqual(before,test)
for(const field of [{x:-854},{y:-128},{deck:1},{l:203},{w:91},{h:124},{a:10},{sub:1},{locked:true},{name:'自定义'},{side:1}]){
 const copy=clone(test)
 const a=copy.parts.find(o=>o.name==='左侧行李架')
 Object.assign(a,field)
 assert.deepEqual(standardRacks(copy).map(o=>o.name),['右侧行李架'])
}
const dupe=clone(test)
dupe.parts.push({...dupe.parts.find(o=>o.name==='右侧行李架'),id:'twin'})
assert.deepEqual(standardRacks(dupe).map(o=>o.name),['左侧行李架'])
const ids=new Set(standardRacks(test).map(o=>o.id))
const cleaned=sync({...test,parts:test.parts.filter(o=>!ids.has(o.id))})
assert.deepEqual(stats(cleaned),[8,18])
assert.deepEqual(cleaned.parts,before.parts.filter(o=>o.type!=='rack'))
assert.deepEqual(inspect(cleaned).issues,[])
assert.equal(auditDesign(cleaned).slots.bound,7)
assert.equal(auditDesign(cleaned).byType.bench,1)
const evidence=JSON.parse(readFileSync(new URL('./gameplay/verified.json',import.meta.url),'utf8'))
assert.equal(String(evidence.build),checkedBuild)
assert.equal(evidence.native_rack_cells.length,8)
assert.equal(evidence.native_rail_cells.length,6)
assert.equal(Object.keys(evidence.sampled_kinds).length,16)
assert.equal(evidence.web_layout_imported_by_old_mod,false)
const trials=readFileSync(new URL('./gameplay/cargoRules.txt',import.meta.url),'utf8')
const loads=trials.split(/\r?\n/).filter(v=>/^TRY \d+ \d+ \d+ LOAD /.test(v)).map(v=>v.split(' '))
assert.equal(loads.length,104)
assert.equal(loads.filter(v=>v[7]!=='0').length,70)
assert.equal(new Set(loads.map(v=>v[2])).size,29)
for(const [kind,rack] of [[40,1],[41,1],[42,0],[33,1],[47,0]]){
 for (const n of [0,8]) assert.equal(Number(loads.find(v=>+v[2]===kind&&+v[3]===n)[8]),n?1:rack)
}
console.log('PASS 14 type audit, draft safety, controlled removal, native 8 + 6, 104 trial records, 29 IDs')

