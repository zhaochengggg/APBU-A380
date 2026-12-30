import {cargoExample,obj,sync} from '../src/model.js'
// Reproduction from the reported plan. The upper-deck rows are synthetic.
export function staircaseCase(){
 const m=cargoExample()
 // Preserve the original problem even though new templates omit these props.
 for(const s of [-1,1])m.parts.push(obj('rack',-855,s*127,0,{name:(s<0?'左':'右')+'侧行李架'}))
 m.parts.push(obj('bench',-807,116,1,{name:'休息长椅'}))
 m.parts.find(o=>o.id==='holdShelfA').loads=[{at:0,n:2,tall:false,turned:false},{at:2,n:1,tall:false,turned:false}]
 m.name='楼梯避让测试 · 8 + 18 座'
 m.parts=m.parts.filter(t=>t.deck!==1||t.type!=='seat')
 for(let j=0;j<9;j++)for(let s of [-1,1])m.parts.push(obj('seat',335-j*120,97*s,1,{name:'上舱 '+(j+1)+(s<0?'A':'B')}))
 Object.assign(m.parts.find(o=>o.id==='holdStair'),{x:-920,y:-40})
 return sync(m)
}
