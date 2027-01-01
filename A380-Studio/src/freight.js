// Tie coordinates are local to a fixture. The two rack rows are levels, not depth.
export const isMount=o=>o?.type==='tie'||o?.type==='shelf'
export const rackPitch=84, railPitch=88, rowPitch=80, maxColumns=22
export const shortHeight=50, highHeight=118
export function layout(o){
 const shelf=o.type==='shelf',cols=shelf?2:o.cols??3,pitch=shelf?rackPitch:railPitch
 return {shelf,cols,pitch,count:cols*2,l:pitch*cols,w:shelf?81:160}
}
export function load(at,n=1,tall=false,turned=false){
 return {at,n,tall,turned:n===2&&turned}
}
export function dims(p){
 return [p.n===4||p.n===2&&!p.turned?2:1,p.n===4||p.n===2&&p.turned?2:1]
}
export function cells(o,p){
 const {cols}=layout(o),[a,b]=dims(p)
 const r=[]
 for(let j=0;j<b;j++)for(let i=0;i<a;i++)r.push(p.at+j*cols+i)
 return r
}
export const owner=(o,at)=>(o.loads||[]).find(p=>cells(o,p).includes(at))
export function unitLabel(o,at){
 if(o.type==='tie'&&o.cols>8)return String(at%o.cols+1).padStart(2,'0')+((at<o.cols)!==(o.y<0)?'内':'外')
 const prefix=/^hold(?:Shelf|Tie)([A-H])$/.exec(o.id)?.[1]||(o.type==='tie'?'F':'S')
 return prefix+(at+1)
}
export const labelFor=p=>(p.tall?'高货':'矮货')+' · '+p.n+' 格'
export function invalid(o,p,legacyImport=false){
 if(!isMount(o)||!p||!Number.isInteger(p.at)||![1,2,4].includes(p.n)||typeof p.tall!=='boolean'||typeof p.turned!=='boolean'||p.n!==2&&p.turned)return '货物规格无效'
 const {shelf,cols,count}=layout(o),[dx,dy]=dims(p)
 if(p.at<0||p.at>=count)return '格位编号无效'
 if(shelf&&p.tall)return '矮货架限高，请把高货绑在地面'
 if(shelf&&dy===2)return p.n===4?'4 格货需要 2 × 2 地绑位':'货架不能跨层，双格货请放地绑位'
 // Existing horizontal two-cell trials remain readable and removable.
 if(shelf&&p.n===2&&!legacyImport)return '矮货架只收单格矮货，双格货请放地绑位'
 if(p.at%cols+dx>cols||Math.floor(p.at/cols)+dy>2)return '超出格位边界，请换起点或转向'
 const taken=cells(o,p).filter(i=>owner(o,i))
 if(taken.length)return taken.map(i=>unitLabel(o,i)).join('、')+' 已有货物'
 return ''
}
export function fit(o,p){
 const {cols,shelf,pitch,l}=layout(o),[a,b]=dims(p)
 const row=Math.floor(p.at/cols)
 const x=-l/2+(p.at%cols+a/2)*pitch,y=shelf?0:(row+b/2-1)*rowPitch,z=shelf?8+row*rowPitch:3
 return {x,y,z,l:a*pitch-(shelf?10:7),w:b*rowPitch-8,h:p.tall?highHeight:shortHeight}
}
export function syncMount(o){
 if(!isMount(o))return o
 const {cols,l,w,shelf}=layout(o)
 if(!Number.isInteger(cols)||cols<2||cols>maxColumns)throw Error('地绑位需要 2 到 '+maxColumns+' 列')
 o.cols=cols;o.l=l;o.w=w;o.loads??=[]
 o.h=shelf?149:Math.max(3,...o.loads.map(p=>fit(o,p).z+fit(o,p).h+2))
 return o
}
export function parseMount(o,input){
 o.cols=input.cols??(o.type==='shelf'?2:3)
 o.loads=[]
 syncMount(o)
 if(!Array.isArray(input.loads)||input.loads.length>o.cols*2)throw Error('货物清单无效')
 for(const p of input.loads){
  let reason=invalid(o,p,true)
  if(reason)throw Error('载货方案有误，'+reason)
  o.loads.push(load(p.at,p.n,p.tall,p.turned))
 }
 return syncMount(o)
}
export function recols(o,count){
 const trial={...o,cols:count,loads:[]}
 syncMount(trial)
 for(let p of o.loads){
  if(p.at%o.cols>=count)return null
  const next={...p,at:p.at%o.cols+Math.floor(p.at/o.cols)*count}
  if(invalid(trial,next))return null
  trial.loads.push(next)
 }
 return syncMount(trial)
}
export function totals(m,deck=2){
 let floor=0,shelf=0,bound=0,pieces=0,loose=0
 for(const o of m.parts){
  if(deck!==null&&o.deck!==deck)continue
  if(o.type==='cargo')loose++
  if(!isMount(o))continue
  const g=layout(o)
  if(g.shelf)shelf+=g.count
  else floor+=g.count
  for(const p of o.loads){bound+=p.n;pieces++}
 }
 return {floor,shelf,bound,pieces,loose,count:floor+shelf}
}
export const originalBox=o=>o.type==='cargo'&&o.deck===2&&/^holdBox[1-8]$/.test(o.id)&&!o.locked&&o.l===143&&o.w===92&&o.h===91&&o.a===0&&o.x===-410+(Number(o.id.slice(-1))-1)%4*235&&o.y===(Number(o.id.slice(-1))>4?108:-108)&&o.name==='货位 C0'+o.id.slice(-1)
export function exportSlots(o,point,z,rnd){
 const {cols,count,shelf}=layout(o)
 const world=(u,v,w)=>[...point(o,u,v),z+w].map(x=>rnd(x,2))
 const slots=Array.from({length:count},(_,i)=>{
  const dim=fit(o,load(i))
  return {index:i,key:unitLabel(o,i),centre:world(dim.x,dim.y,dim.z),tier:shelf?Math.floor(i/cols):0}
 })
 return {kind:shelf?'low-rack':'floor-tie',columns:cols,rows:2,slots,
  loads:o.loads.map(p=>{
   let b=fit(o,p)
   return {...p,cells:cells(o,p),size:[b.l,b.w,b.h],base:world(b.x,b.y,b.z),tied:true}
  })}
}
