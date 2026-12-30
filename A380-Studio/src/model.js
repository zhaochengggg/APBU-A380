import polygonClipping from 'polygon-clipping'
import {isMount,load,syncMount,parseMount,totals,fit,exportSlots,railPitch,maxColumns,invalid} from './freight.js'
// CabinLab. Right-facing aircraft, x forward, y starboard, z up. Centimetres.
export const clamp=(x,a,b)=>Math.max(a,Math.min(b,x))
export const lerp=(a,b,u)=>a+u*(b-a)
export const deg=Math.PI/180
export const rnd=(x,p=1)=>Math.round(x*10**p)/10**p
export const clone=x=>JSON.parse(JSON.stringify(x))
export const snap=(x,g=5)=>Math.round(x/g)*g
export const sides=[-1,1]
export const LEVEL=['主舱','上舱','货舱']
export const KIND={
 seat:['乘客座椅',84,74,118,'#418da3'],stair:['楼梯',395,112,224,'#d29040'],
 door:['侧舱门',108,9,177,'#288a8b'],wall:['隔断',14,148,178,'#8194a6'],
 wc:['洗手间',161,140,177,'#7c83ad'],galley:['厨房',148,82,160,'#629788'],
 rack:['行李架',202,92,125,'#8296aa'],tools:['工具柜',169,67,137,'#599a93'],
 tie:['地绑位',264,160,3,'#b17728'],shelf:['矮货架',168,81,149,'#478782'],
 cargo:['占位箱',86,73,63,'#ac8866'],hatch:['检修口预留',76,76,205,'#c57949'],
 bench:['长椅',148,70,104,'#6497af'],cart:['餐车',83,45,105,'#738a93']
}
export const codeNames={seat:'Seat',stair:'Stair',door:'Door',wall:'Partition',wc:'Lavatory',rack:'LuggageRack',tools:'Tools',galley:'Galley',cargo:'Cargo',shelf:'LowCargoRack',tie:'FloorTie',hatch:'RoofHatch',bench:'Bench',cart:'Cart'}
export const PROCEDURES=['直梯','折返梯','螺旋梯']
export const paint=['#166463','#2c5994','#b44c38','#5f5391','#264158','#89975b']
export const HULL={len:3960,width:578,height:724,belly:246,hold:166,gap:224,slab:12,skin:9,nose:0.70,tail:0.59,color:'#166463'}
export const bound={len:[2800,7400],width:[380,930],height:[420,1030],belly:[45,390],gap:[155,370],slab:[6,28],skin:[4,22],nose:[.50,.84],tail:[.34,.78]}
export function uid(){return 'i'+(globalThis.crypto?.randomUUID?.().replaceAll('-','').slice(0,14)||Math.random().toString(36).slice(2,16))}
export function obj(type,x=0,y=0,deck=0,p={}){
 let [name,l,w,h]=KIND[type]
 return syncMount({id:uid(),type,name,x,y,deck,l,w,h,a:0,sub:0,side:y>0?1:-1,locked:false,...p})
}
export function basic(blank=false){
 const parts=[],plane={format:'cabinlab.1',name:blank?'空白双层机体':'A380 双层客舱',hull:{...HULL},parts}
 if(blank)return plane
 const add=(...p)=>parts.push(obj(...p))
 add('stair',775,0,0,{name:'前舱楼梯',a:180,id:'stair01'})
 for(const d of [0,1]){
  for(let i=0;i<5;i++)for(const s of sides){
   const x=d?335-i*207:380-i*175
   add('seat',x,s*(d?97:111),d,{name:LEVEL[d]+' '+(i+1)+(s<0?'A':'B'),id:'seat'+d+i+(s<0?'a':'b')})
  }
 }
 for(const s of sides)add('door',1125,s*250,0,{name:(s<0?'左':'右')+'前舱门',id:s<0?'doorL':'doorR'})
 add('door',-1145,-240,0,{name:'左后舱门'})
 add('tools',-550,-149,0,{name:'维修工具柜'})
 add('wc',-552,121,0,{name:'后舱洗手间'})
 add('galley',1085,-89,1,{name:'上舱备餐区',h:153,w:68})
 add('wall',990,-98,1,{name:'备餐区隔板',w:104,h:141})
 add('hatch',-866,0,1,{name:'机顶通路预留',id:'hatch01'})
 return equipHold(plane)
}
export const levels=h=>h.hold?[0,1,2]:[0,1]
export const landing=o=>o.deck===2?0:1
export const opensAt=(o,d)=>o.type==='stair'&&landing(o)===d
export const cargoCount=m=>totals(m).count
// The former E/F/G/H banks map to one 88 cm lattice. Keep F fixed and shift
// the other banks by +6, -18 and -36 cm. Preserve both rows and all footprints.
const oldBanks=[
 ['holdTieE',-552,4,0],['holdTie',-150,3,5],['holdTieG',352,6,9],['holdTieH',898,4,16]
]
const floorStrip=loads=>obj('tie',246,99,2,{id:'holdTie',name:'连续地绑位',cols:22,loads})
const extraRacks=()=>['C','D'].map((s,i)=>obj('shelf',397+i*168,-131,2,{id:'holdShelf'+s,name:'矮货架 '+s}))
export function canExpand(m){
 return !!m.hull.hold&&m.parts.some(p=>p.id==='holdTie'&&p.deck===2&&p.type==='tie'&&p.cols===3)
}
export function continuousHold(m){
 if(!canExpand(m))return null
 const bank=floorStrip([]),replace=new Set()
 for(const [id,x,n,start] of oldBanks){
  const o=m.parts.find(t=>t.id===id)
  if(!o)continue
  const name='地绑位 '+(id==='holdTie'?'F':id.slice(-1))
  if(o.type!=='tie'||o.deck!==2||o.cols!==n||o.locked||o.a||o.x!==x||o.y!==99||o.name!==name)return null
  for(const item of o.loads){
   const p={...item,at:Math.floor(item.at/n)*bank.cols+start+item.at%n}
   if(invalid(bank,p))return null
   bank.loads.push(p)
  }
  replace.add(id)
 }
 syncMount(bank)
 const parts=m.parts.filter(o=>!replace.has(o.id)||o.id==='holdTie').map(o=>o.id==='holdTie'?bank:o)
 // Restore C/D only for a complete pre-expansion A/B layout. An intentionally
 // removed rack in an already expanded design must stay removed.
 const has=id=>parts.some(o=>o.id===id)
 if(replace.size===1&&has('holdShelfA')&&has('holdShelfB')&&!has('holdShelfC')&&!has('holdShelfD'))parts.push(...extraRacks())
 if(parts.length>240)return null
 const baseline=new Set(inspect(m).issues.map(q=>JSON.stringify(q)))
 const safe=items=>inspect({...m,parts:items}).issues.every(q=>!q.ids.includes(bank.id)&&baseline.has(JSON.stringify(q)))
 if(!safe(parts))return null
 const full=syncMount({...bank,loads:Array.from({length:bank.cols/2},(_,i)=>load(2*i,4,true))})
 if(!safe(parts.map(o=>o===bank?full:o)))return null
 return parts
}
export function cargoStations(m){
 const add=(type,x,y,name,id,loads)=>m.parts.push(obj(type,x,y,2,{name,id:m.parts.some(o=>o.id===id)?uid():id,loads}))
 add('tie',-150,99,'地绑位 F','holdTie',[load(0,4,true)])
 add('shelf',-240,-131,'矮货架 A','holdShelfA',[load(0),load(1),load(2)])
 add('shelf',-72,-131,'矮货架 B','holdShelfB',[])
 sync(m)
 m.parts=continuousHold(m)??m.parts
 return sync(m)
}
export function equipHold(m){
 const h=m.hull
 if(!h.hold){
  let extra=Math.max(0,246-h.belly)
  h.belly+=extra;h.height=Math.min(1030,h.height+extra);h.hold=166
 }
 const add=(type,x,y,name,id,p={})=>m.parts.push(obj(type,x,y,2,{name,id:m.parts.some(o=>o.id===id)?uid():id,...p}))
 add('stair',-895,0,'后舱货梯','holdStair',{l:258,w:94})
 add('door',-1060,161,'右后货舱门','holdDoor',{l:148,h:144,side:1})
 return cargoStations(m)
}
export function cargoExample(){
 const m=basic()
 m.name='折返梯 · 8 + 12 座'
 const stair=m.parts[0]
 Object.assign(stair,{name:'右前折返梯',sub:1,l:305,w:195,x:565,y:100})
 m.parts=m.parts.filter(o=>o.type!=='seat')
 for(const d of [0,1]){
  for(let i=0;i<(d?6:4);i++)for(let s of sides){
   const x=d?335-i*166:205-i*175
   m.parts.push(obj('seat',x,s*(d?97:111),d,{name:LEVEL[d]+' '+(i+1)+(s<0?'A':'B'),id:'seat'+d+i+(s<0?'a':'b')}))
  }
 }

 return sync(m)
}
// Matched side and plan silhouettes. Smoothstep and elliptical terminal caps keep
// tangents continuous at stations. The shape does not expand to clear objects.
export function section(h,x){
 const t=clamp(x*2/h.len,-1,1),nose=t>=0,k=nose?h.nose:h.tail
 const u=clamp((Math.abs(t)-k)/(1-k),0,1),ease=u*u*(3-2*u)
 const top=h.height-h.belly
 const ratio=nose?Math.sqrt(Math.max(0,1-u*u)):(1-ease*.94)*Math.sqrt(Math.max(0,1-u**6))
 const ww=h.width*.5*ratio*(1-(nose?.09:.03)*ease)
 const shift=nose?-.205:.215
 const vc=h.height*(.5+shift*ease)-h.belly
 const r=h.height*.5*ratio
 return {w:ww,lo:vc-r,hi:vc+r,c:vc,r}
}
export function spanAt(s,z){
 if(s.r<.0001)return 0
 let v=Math.min(1,Math.abs(z-s.c)/s.r)
 return s.w*Math.pow(Math.max(0,1-v**2.23),1/2.23)
}
export function arcHeight(s,y){
 if(s.w<.0001)return s.c
 return s.c+s.r*Math.pow(Math.max(0,1-Math.min(1,Math.abs(y)/s.w)**2.23),1/2.23)
}
export const half=(h,x,z)=>spanAt(section(h,x),z)
export const clearWidth=(h,x,z)=>Math.max(0,half(h,x,z)-h.skin)
export const floorZ=(h,d)=>d===2?-h.hold:d*h.gap
export const ceilZ=(h,d,x,y)=>Math.min(d===2?-h.slab:d?Infinity:h.gap-h.slab,arcHeight(section(h,x),Math.abs(y)+h.skin)-h.skin)
export const doorY=(h,o)=>o.side*half(h,o.x,floorZ(h,o.deck))
export function sync(m){
 const h=m.hull
 for(let o of m.parts){
  if(isMount(o))syncMount(o)
  if(o.type==='door'){o.a=0;o.w=h.skin;o.y=doorY(h,o);o.sub=0}
  if(o.type==='stair'){o.deck=o.deck===2?2:0;o.h=o.deck===2?h.hold:h.gap;if(o.sub===2)o.w=o.l}
  if(o.type==='hatch'){o.deck=1;o.h=Math.max(1,arcHeight(section(h,o.x),o.y)-h.gap);o.a=0}
 }
 return m
}
export const activeOn=(o,d)=>o.deck===d||opensAt(o,d)
// A stair stands on its origin deck and cuts one opening in the next floor.
// Never infer which surface contains the obstruction from the order of parts.
export function sharedDeck(a,b){
 if(a.deck===b.deck)return a.deck
 if(opensAt(a,b.deck))return b.deck
 if(opensAt(b,a.deck))return a.deck
 return null
}
export function point(o,a,b){
 const c=Math.cos(o.a*deg),s=Math.sin(o.a*deg)
 return [o.x+c*a-s*b,o.y+s*a+c*b]
}
export function relative(o,x,y){
 const c=Math.cos(o.a*deg),s=Math.sin(o.a*deg)
 return [(x-o.x)*c+(y-o.y)*s,(y-o.y)*c-(x-o.x)*s]
}
export function footprint(o,expand=0){
 let a=o.l/2+expand,b=o.w/2+expand
 if(o.type==='stair'&&o.sub===2)return Array.from({length:32},(_,i)=>point(o,Math.cos(i*Math.PI/16)*a,Math.sin(i*Math.PI/16)*b))
 return [[-a,-b],[a,-b],[a,b],[-a,b]].map(q=>point(o,...q))
}
export function bounds(o){
 let p=Array.isArray(o)?o:footprint(o)
 let x=p.map(r=>r[0]),y=p.map(r=>r[1])
 return {x0:Math.min(...x),x1:Math.max(...x),y0:Math.min(...y),y1:Math.max(...y)}
}
export function cutLine(poly,x,ix=0){
 const a=[]
 poly.forEach((p,i)=>{
  const q=poly[(i+1)%poly.length],u=p[ix],v=q[ix]
  if(Math.abs(x-u)<1e-6)a.push(p[1-ix])
  if((x-u)*(x-v)<0)a.push(lerp(p[1-ix],q[1-ix],(x-u)/(v-u)))
 })
 return a.length?[Math.min(...a),Math.max(...a)]:null
}
export function overlapDepth(a,b,slack=.5){
 let depth=Infinity
 for(const p of [a,b])for(let i=0;i<p.length;i++){
  const [x,y]=p[i],[u,v]=p[(i+1)%p.length]
  const dx=u-x,dy=v-y,n=Math.hypot(dx,dy)
  if(n<1e-6)continue
  const pr=q=>(q[0]*dy-q[1]*dx)/n
  const A=a.map(pr),B=b.map(pr)
  depth=Math.min(depth,Math.min(Math.max(...A),Math.max(...B))-Math.max(Math.min(...A),Math.min(...B)))
  if(depth<=slack)return 0
 }
 return Number.isFinite(depth)?depth:0
}
export const intersect=(a,b,slack=.5)=>overlapDepth(a,b,slack)>0
export function distance(poly,x,y){
 let d=Infinity,sign=0,inside=true
 for(let i=0;i<poly.length;i++){
  const [a,b]=poly[i],[u,v]=poly[(i+1)%poly.length],dx=u-a,dy=v-b
  let t=clamp(((x-a)*dx+(y-b)*dy)/(dx*dx+dy*dy||1),0,1)
  let s=Math.sign((x-a)*dy-(y-b)*dx)
  if(sign&&s&&s!==sign)inside=false
  if(s)sign=s
  d=Math.min(d,Math.hypot(x-a-t*dx,y-b-t*dy))
 }
 return inside?-d:d
}
export const cabinLimits=h=>[-h.len*.327,h.len*.337]
export function doorEntry(h,o){
 const z=floorZ(h,o.deck),y=half(h,o.x,z)-h.skin
 return {...o,y:o.side*(y-40),w:80,l:o.l+8}
}
export const SPIRAL = {start:15*deg, turn:330*deg, treadRatio:.64}
export function stairInfo(o){
 const n=Math.max(6,Math.ceil(o.h/16/2)*2)
 const r=o.w/2
 const run=o.sub===2?SPIRAL.turn*r*SPIRAL.treadRatio:o.sub===1?2*(o.l-r):o.l
 return {n,run,depth:run/n,rise:o.h/n,clear:o.sub===2?r-14:o.sub===1?r-9:o.w-10,angle:Math.atan2(o.h,Math.max(1,run))/deg}
}
export function stairEnds(o){
 const half=o.l/2,side=o.w/4
 if(o.sub===2)return [point(o,half+33,side*.8),point(o,half+33,-side*.8)]
 if(o.sub===1)return [point(o,-half-33,-side),point(o,-half-33,side)]
 return [point(o,-half-33,0),point(o,half+33,0)]
}
export function steps(o){
 let {n,depth,rise}=stairInfo(o),arr=[]
 const L=o.l/2,B=o.w/2
 if(o.sub===2){
  let r=B-4,da=SPIRAL.turn/n
  for(let i=0;i<n;i++){
   let a=SPIRAL.start+da*i,poly=[]
   for(let j=0;j<=5;j++)poly.push([r*Math.cos(a+da*j/5),r*Math.sin(a+da*j/5)])
   poly.push([7*Math.cos(a+da),7*Math.sin(a+da)],[7*Math.cos(a),7*Math.sin(a)])
   arr.push({poly,z:rise*(i+1),hand:[r*Math.cos(a),r*Math.sin(a)],centre:[B*SPIRAL.treadRatio*Math.cos(a+da/2),B*SPIRAL.treadRatio*Math.sin(a+da/2)]})
  }
 }else{
  function add(x1,x2,y1,y2,z,hand){arr.push({poly:[[x1,y1],[x2,y1],[x2,y2],[x1,y2]],z,hand})}
  for(let i=0;i<n;i++){
   let a=-L+depth*i,b=a+depth,z=(i+1)*rise
   if(!o.sub)add(a,b,-B,B,z,[a,B])
   else if(i<n/2)add(a,b,-B,-2,z,[a,-B])
   else{
    if(i===n/2)add(L-B,L,-B,B,o.h/2,[L-4,-B])
    let u=L-B-depth*(i-n/2)
    add(u-depth,u,2,B,z,[u,B])
   }
  }
 }
 return arr
}
export function stairTrack(o){
 const S=steps(o),g=stairEnds(o)
 const path=S.map(s=>{
  const avg=i=>s.poly.reduce((sum,p)=>sum+p[i],0)/s.poly.length
  return [...point(o,...(s.centre||[avg(0),avg(1)])),s.z]
 })
 if(o.sub===1)path.splice(S.length>>1,1,...sides.map(s=>[...point(o,o.l/2-o.w/4,s*o.w/4),o.h/2]))
 return [[...g[0],0],...path,[...g[1],o.h]]
}
export function floorPolygon(h,deck,step=24){
 const z=floorZ(h,deck),ps=[]
 const start=-h.len*.495,end=h.len*(deck?.39:.465)
 for(let i=0,N=Math.ceil((end-start)/step);i<=N;i++){
  const x=lerp(start,end,i/N),y=clearWidth(h,x,z)
  if(y>3)ps.push([x,y])
 }
 return ps.concat(ps.slice().reverse().map(([a,b])=>[a,-b]))
}
export function stats(m){
 const count=d=>m.parts.filter(o=>o.type==='seat'&&o.deck===d).length
 return [count(0),count(1)]
}
export function outline(h,count=160){
 return Array.from({length:count+1},(_,i)=>{
  let x=h.len*(i/count-.5)
  return {x,...section(h,x)}
 })
}


export const PLAYER={radius:21,height:132}
export function solidSet(m,d){
 return m.parts.filter(o=>activeOn(o,d)&&o.type!=='door').flatMap(o=>{
  const polyset=o.type==='tie'?o.loads.map(p=>{
   const b=fit(o,p),[x,y]=point(o,b.x,b.y)
   return footprint({...o,l:b.l,w:b.w,x,y})
  }):[footprint(o)]
  return polyset.map(poly=>({o,poly,b:bounds(poly)}))
 })
}
export function headroom(h,d,x,y,r=PLAYER.radius){
 const edge=Math.abs(y)+r
 return Math.min(ceilZ(h,d,x-r,edge),ceilZ(h,d,x,edge),ceilZ(h,d,x+r,edge))-floorZ(h,d)-PLAYER.height
}
export function walkable(m,d,x,y,solids,exclude=null,r=PLAYER.radius){
 let h=m.hull,z=floorZ(h,d)
 if(Math.abs(x)>h.len*.335||Math.abs(y)+r>clearWidth(h,x,z)||headroom(h,d,x,y,r)<0)return false
 if(Math.abs(x)+r>h.len*.5*Math.min(h.nose,h.tail)){
  if(Math.abs(y)+r>Math.min(clearWidth(h,x-r,z),clearWidth(h,x+r,z)))return false
 }
 for(let {o,b,poly}of solids){
  if(o.id===exclude||x<b.x0-r||x>b.x1+r||y<b.y0-r||y>b.y1+r)continue
  if(distance(poly,x,y)<r)return false
 }
 return true
}
// Conservative route preview. The capsule is checked at 10 cm grid nodes. Endpoints
// attach only to adjacent open nodes on the correct deck. No game physics involved.
export function graph(m,d){
 const h=m.hull,solid=solidSet(m,d),[left,right]=cabinLimits(h)
 const s=10,nx=Math.ceil((right-left+100)/s),ny=Math.ceil(h.width/s)
 const x0=Math.round((left-50)/s)*s, y0=-Math.floor(ny/2)*s
 const zone=new Int32Array(nx*ny),q=new Int32Array(nx*ny)
 for(let k=0;k<zone.length;k++){
  let x=x0+k%nx*s,y=y0+Math.floor(k/nx)*s
  if(!walkable(m,d,x,y,solid))zone[k]=-1
 }
 let id=0,big=0,vol=0
 for(let k=0;k<zone.length;k++)if(!zone[k]){
  zone[k]=++id
  let read=0,write=1;q[0]=k
  while(read<write){
   const i=q[read++]
   for(let j of [i+nx,i-nx,i-1,i+1])if(zone[j]===0&&(Math.abs(i%nx-j%nx)<=1)){
    zone[j]=id;q[write++]=j
   }
  }
  if(vol<write){vol=write;big=id}
 }
 function at(x,y,rad=22){
  const a=Math.round((x-x0)/s),b=Math.round((y-y0)/s),r=Math.ceil(rad/s)
  let dist=Infinity,index=-1
  for(let i=a-r;i<=a+r;i++)for(let j=b-r;j<=b+r;j++){
   if(i<0||j<0||i>=nx||j>=ny||zone[j*nx+i]<=0)continue
   const t=Math.hypot(x0+i*s-x,y0+j*s-y)
   if(t<dist&&t<=rad){index=j*nx+i;dist=t}
  }
  return index<0?null:{zone:zone[index],x:x0+index%nx*s,y:y0+Math.floor(index/nx)*s}
 }
 return {zone,nx,ny,x0,y0,s,at,big,solid}
}
export function inspect(m,routes=true){
 const h=m.hull,items=m.parts,issues=[],ids=new Set(),errors=new Set(),boxes=new Map()
 function warn(o,t,k='danger',other=null,extra={}){
  let targets=[o,other].filter(Boolean).map(i=>i.id)
  for(let id of targets){ids.add(id);if(k==='danger')errors.add(id)}
  issues.push({message:t,ids:targets,level:k,deck:o?.deck??0,...extra})
 }
 const [left,right]=cabinLimits(h)
 const stairs=items.filter(o=>o.type==='stair'),doors=items.filter(o=>o.type==='door')
 if(h.gap-h.slab<PLAYER.height||h.height-h.belly-h.gap-h.skin<PLAYER.height)warn(null,'舱内净高低于 132 cm')
 if(h.hold){
  if(h.hold-h.slab<PLAYER.height||h.belly-h.hold<h.slab+h.skin)warn(null,'货舱净高或地板下方空间不足')
  if(!stairs.some(o=>o.deck===2))warn(null,'货舱与主舱缺少连接楼梯','warn')
  if(!doors.some(o=>o.deck===2))warn(null,'货舱没有装卸门','warn')
 }
 if(!stairs.some(o=>o.deck===0))warn(null,'上下舱之间缺少楼梯','warn')
 if(!doors.some(o=>!o.deck))warn(null,'主舱没有侧舱门','warn')
 for(let o of items){
  let poly=footprint(o),b=bounds(poly),base=floorZ(h,o.deck)
  boxes.set(o.id,{poly,b})
  if(b.x0<left||b.x1>right)warn(o,'超出客舱工作区，进入机头或机尾')
  if(o.type==='door'){
   for(let x of [b.x0,o.x,b.x1]){
    if(half(h,x,base)<h.width*.24||half(h,x,base+o.h)<h.width*.22||(o.deck!==1&&o.h>(o.deck===2?h.hold:h.gap)-h.slab)){warn(o,'门洞超出侧壁或穿过上层地板');break}
   }
   if(o.h<132||o.l<48)warn(o,'门洞小于人物通行尺寸')
   if(doorFit(h,o).error>1)warn(o,'门面与机身曲面采样偏差超过 1 cm，请调整站位','warn')
   continue
  }
  let top=base+o.h
  if(o.type==='stair'){
   top=base+o.h+PLAYER.height
   let inf=stairInfo(o)
   if(inf.clear<PLAYER.radius*2+4)warn(o,'楼梯扶手间距不足 46 cm','danger',null,{code:'stair-size'})
   if(inf.angle>40||inf.depth<19)warn(o,'楼梯偏陡，建议延长梯段','warn',null,{code:'stair-size'})
   if(o.sub===1&&o.l<=o.w/2+32)warn(o,'折返平台占满了梯段','danger',null,{code:'stair-size'})
  }else if(o.type==='hatch'){
   top=base+132
   if(Math.abs(o.y)+o.w/2>h.width*.29)warn(o,'检修口偏离顶部可开孔区域')
   if(Math.min(o.l,o.w)<48)warn(o,'检修口小于人物通行尺寸')
  }
  let side=false,head=false
  for(const [x,y]of poly){
   if(Math.abs(y)>clearWidth(h,x,base)+.01)side=true
   if(top>ceilZ(h,o.type==='stair'?landing(o):o.deck,x,y)+.01)head=true
  }
  if(side)warn(o,'占地越过地板边界')
  else if(head)warn(o,'顶部触碰舱壁或上层楼板')
 }
 for(let i=0;i<items.length;i++)for(let j=i+1;j<items.length;j++){
  let a=items[i],b=items[j]
  const d=sharedDeck(a,b)
  if(d===null)continue
  if(a.type!=='door'&&b.type==='door')[a,b]=[b,a]
  if(a.type==='door'&&b.type==='door'){
   if(a.side===b.side&&Math.abs(a.x-b.x)<(a.l+b.l)/2+5)warn(a,'门框重叠','danger',b)
   continue
  }
  let A=boxes.get(a.id),B=boxes.get(b.id)
  if(A.b.x0>B.b.x1+6||B.b.x0>A.b.x1+6)continue
  const door=a.type==='door'
  if(!door&&(A.b.y0>B.b.y1||B.b.y0>A.b.y1))continue
  const ap=door?footprint(doorEntry(h,a)):A.poly,bp=B.poly
  const depth=overlapDepth(ap,bp)
  if(!depth)continue
  if(a.type!=='stair'&&b.type!=='stair'){
   warn(a,door?'门内 80 cm 通行区被占用':'占地重叠','danger',b,{deck:d,code:door?'door-entry':'overlap'})
   continue
  }
  const stair=opensAt(a,d)?a:opensAt(b,d)?b:a.type==='stair'?a:b
  const other=stair===a?b:a,area=stair===a?bp:ap
  const opening=opensAt(stair,d),where=LEVEL[d]+(opening?'楼板开口':'楼梯占地')
  const obstacle=other.name+(door?'门内 80 cm 通行区':'')
  const message=where+'与'+obstacle+'重叠 '+rnd(depth)+' cm'
  // Clip the exact same polygons as the floor cut. The overlay is a diagnostic,
  // never a part, walking obstacle or GLB mesh.
  let patch=[]
  try{patch=polygonClipping.intersection([ap],[bp])[0]?.[0]?.slice(0,-1)??[]}catch{}
  warn(stair,message,'danger',other,{deck:d,code:'stair-overlap',opening,depth:rnd(depth),area,patch})
 }
 const maps=[]
 if(routes){
  for(let d of levels(h)){
   const G=graph(m,d);maps.push(G)
   const open=(x,y,r)=>G.big&&G.at(x,y,r)?.zone===G.big
   for(let o of stairs){
    if(!activeOn(o,d))continue
    let end=stairEnds(o)[o.deck===d?0:1]
    if(!open(...end,19))warn(o,LEVEL[d]+'梯口被堵或与主通道隔断','danger',null,{deck:d,code:'stair-route'})
   }
   for(let o of items.filter(t=>t.deck===d)){
    if(o.type==='door'){
     const a=doorEntry(h,o)
     if(!open(a.x,a.y,20))warn(o,'从舱门无法到达本层主要通道')
    }
    if(['seat','wc','hatch','tools','galley','rack','cargo','shelf','tie'].includes(o.type)){
     let access=[point(o,0,o.w/2+30),point(o,0,-o.w/2-30),point(o,o.l/2+30,0),point(o,-o.l/2-30,0)]
     if(!access.some(p=>open(...p,13)))warn(o,'周边未连通本层主要通道','warn')
    }
   }
  }
 }
 // Draw exact stair contact patches separately from broad selection/error boxes.
 const whole=new Set(issues.filter(q=>q.code!=='stair-overlap'||q.patch.length<3).flatMap(q=>q.ids))
 return {issues,ids,errors,maps,whole}
}
// These are overlays on the viewer's deck. They must stay out of the part
// list and per-deck pathfinding. Handle two stairs sharing a landing as well.
export function stairIndicators(m,report,d){
 const out=[]
 for(const [index,q] of report.issues.entries()){
  if(q.code!=='stair-overlap')continue
  const [a,b]=q.ids.map(id=>m.parts.find(o=>o.id===id))
  if(!a||!b)continue
  const onA=activeOn(a,d)
  if(!onA&&!activeOn(b,d))continue
  const stair=onA?a:b,other=onA?b:a
  const remote=q.deck!==d
  const text=LEVEL[q.deck]+'投影 · '+other.name+(other.type==='door'?'通行区':'')
  out.push({index,q,stair,other,remote,text,area:onA?q.area:footprint(a)})
 }
 return out
}
// Suggest a small translation in the editor grid. Check both ends of the
// stairs and all existing routes before offering a move. Never edit the input.
export function stairClearance(m,id,baseline=inspect(m)){
 const o=m.parts.find(p=>p.id===id)
 if(!o||o.type!=='stair'||o.locked||!baseline.issues.some(q=>q.code==='stair-overlap'&&q.ids.includes(id)))return null
 if(baseline.issues.some(q=>q.code==='stair-size'&&q.ids.includes(id)))return null
 const obstacles=m.parts.filter(p=>p!==o&&sharedDeck(o,p)!==null).map(p=>{
  const poly=footprint(p.type==='door'?doorEntry(m.hull,p):p)
  return {poly,b:bounds(poly)}
 })
 const offsets=[]
 for(let dx=-80;dx<=80;dx+=5)for(let dy=-80;dy<=80;dy+=5){
  const r2=dx*dx+dy*dy
  if(r2&&r2<=6400)offsets.push({dx,dy,r2})
 }
 offsets.sort((a,b)=>a.r2-b.r2||Math.abs(a.dx)-Math.abs(b.dx))
 const before=new Set(baseline.issues.map(q=>JSON.stringify(q)))
 let trials=0
 for(const {dx,dy} of offsets){
  const copy={...o,x:rnd(o.x+dx,3),y:rnd(o.y+dy,3)}
  const pad=footprint(copy,2),a=bounds(pad)
  if(obstacles.some(({poly,b})=>a.x1>b.x0&&a.x0<b.x1&&a.y1>b.y0&&a.y0<b.y1&&intersect(pad,poly,0)))continue
  const test={...m,parts:m.parts.map(p=>p===o?copy:p)}
  if(inspect(test,false).ids.has(id))continue
  const results=inspect(test)
  if(!results.ids.has(id)&&results.issues.every(q=>before.has(JSON.stringify(q))))return {x:copy.x,y:copy.y,dx,dy}
  if(++trials>=12)break
 }
 return null
}
export function normalize(input){
 if(input?.format!=='cabinlab.1'||!Array.isArray(input.parts)||input.parts.length>240||!input.hull)throw Error('请选择 CabinLab 方案 JSON，部件上限为 240 个')
 let h={},m={format:'cabinlab.1',name:String(input.name||'新方案').slice(0,42),hull:h,parts:[]}
 function val(v,lo,hi){if(!Number.isFinite(v)||v<lo||v>hi)throw Error('方案含无效尺寸或坐标');return v}
 for(let [k,r] of Object.entries(bound))h[k]=val(input.hull[k],...r)
 h.hold=input.hull.hold==null||input.hull.hold===0?0:val(input.hull.hold,120,300)
 h.color=/^#[0-9a-f]{6}$/i.test(input.hull.color)?input.hull.color:HULL.color
 let used=new Set()
 for(let p of input.parts){
  if(!Object.hasOwn(KIND,p.type)||!/^\w{1,46}$/.test(p.id)||typeof p.id!=='string'||used.has(p.id))throw Error('方案部件类型或编号有误')
  used.add(p.id)
  const o=obj(p.type,val(p.x,-5000,5000),val(p.y,-1600,1600),p.deck===2&&h.hold?2:p.deck===1?1:0)
  Object.assign(o,{id:p.id,name:String(p.name||o.name).slice(0,34),l:val(p.l,5,p.type==='tie'?maxColumns*railPitch:1500),w:val(p.w,4,1500),h:val(p.h,1,1100),a:val(p.a,-360,360),sub:[1,2].includes(p.sub)&&p.type==='stair'?p.sub:0,side:p.side===1?1:-1,locked:!!p.locked})
  if(isMount(o))parseMount(o,p)
  m.parts.push(o)
 }
 return sync(m)
}
export function exportsFor(m){
 let state=inspect(m)
 const h=m.hull
 return {format:'cabinlab.apbu.1',units:'cm',basis:'X forward / Y starboard / Z up. Origin at body centre on main floor.',design:clone(m),
  advisory:'Unbound design. The offline A380 mod does not import this file. All counts are proposed. No gameplay actors or bindings are created.',
  reference:'A380_nologo / amvlab / CC BY 4.0 / https://github.com/amvlab/aircraft-models',
  issues:state.issues,freight:totals(m,null),crew:PLAYER,stations:outline(h,200).map(t=>[rnd(t.x),rnd(t.w),rnd(t.lo),rnd(t.hi)]),
  floors:levels(h).map(d=>({level:d,z:floorZ(h,d),outline:floorPolygon(h,d).map(p=>p.map(q=>rnd(q))),holes:m.parts.filter(o=>opensAt(o,d)).map(o=>footprint(o).map(p=>p.map(q=>rnd(q))))})),
  nodes:m.parts.map(o=>({id:o.id,label:o.name,type:codeNames[o.type],location:[o.x,rnd(o.y),floorZ(h,o.deck)],size:[o.l,o.w,rnd(o.h)],floor:o.deck,yaw:o.a,...(isMount(o)?{freight:exportSlots(o,point,floorZ(h,o.deck),rnd)}:{}),...(o.type==='stair'?{kind:o.sub,toFloor:landing(o),approach:stairEnds(o),centreline:stairTrack(o).map(p=>p.map((q,i)=>rnd(q+(i===2?floorZ(h,o.deck):0)))),steps:steps(o).map(s=>({z:rnd(s.z+floorZ(h,o.deck)),footprint:s.poly.map(p=>point(o,...p).map(q=>rnd(q)))}))}:{}),...(o.type==='door'?{side:o.side,hinge:hinge(h,o),panel:doorFrame,fit:doorFit(h,o)}:{})}))}
}


// The same parametric panel grid is used by the 3D model, the swing projection,
// the glTF exporter and the residual calculation. No scaled game door mesh.
export const doorFrame={nu:8,nv:16,gap:1.5,maxAngle:98}
export function doorPoint(h,o,u,v,offset=0){
 const {gap}=doorFrame
 let x=o.x+(u-.5)*(o.l-2*gap),z=floorZ(h,o.deck)+gap+(o.h-gap*2)*v
 return [x,o.side*(half(h,x,z)+offset),z]
}
export function hinge(h,o){
 // A vertical hinge clear of the bulging part of the door, not the floor tangent.
 const {nv}=doorFrame
 let max=0
 for(let j=0;j<=nv;j++)max=Math.max(max,Math.abs(doorPoint(h,o,1,j/nv)[1]))
 return [o.x+o.l/2,o.side*(max+1.8),floorZ(h,o.deck)]
}
export function rotatedDoor(h,o,angle,p,pivot=hinge(h,o)){
 let t=o.side*angle*deg,c=Math.cos(t),s=Math.sin(t),x=p[0]-pivot[0],y=p[1]-pivot[1]
 return [pivot[0]+x*c+y*s,pivot[1]-x*s+y*c,p[2]]
}
export function doorFit(h,o){
 let lo=Infinity,hi=-Infinity,error=0,samples=0
 const {nu,nv}=doorFrame
 const grid=[]
 for(let j=0;j<=nv;j++){
  let row=[]
  for(let i=0;i<=nu;i++){
   let p=doorPoint(h,o,i/nu,j/nv)
   row.push(p);lo=Math.min(lo,Math.abs(p[1]));hi=Math.max(hi,Math.abs(p[1]))
  }
  grid.push(row)
 }
 function mid(p,q,r=null){
  let v=p.map((n,j)=>r?(n+q[j]+r[j])/3:(n+q[j])/2)
  error=Math.max(error,Math.abs(v[1]-o.side*half(h,v[0],v[2])));samples++
 }
 for(let j=1;j<=nv;j++)for(let i=1;i<=nu;i++){
  let a=grid[j-1][i-1],b=grid[j-1][i],c=grid[j][i],d=grid[j][i-1]
  mid(a,b,c);mid(a,c,d);mid(a,c);mid(b,c);mid(c,d)
  if(i===1)mid(a,d)
  if(j===1)mid(a,b)
 }
 return {offset:hi-lo,error,samples}
}
export function resizeBounds(o,h,key){
 const generic={l:[8,950],w:[6,650],h:[6,720],x:[-h.len/2,h.len/2],y:[-h.width*.9,h.width*.9]}
 const spec={
  stair:{l:o.sub===2?[90,530]:[140,950],w:[46,480]},
  door:{l:[45,295],h:[75,380]},hatch:{l:[32,215],w:[32,180]},
  seat:{w:[24,200],h:[31,240],l:[35,185]},wall:{}
 }
 return ((spec[o.type]||{w:[24,370],l:[32,520],h:[24,380]})[key]||generic[key])
}

