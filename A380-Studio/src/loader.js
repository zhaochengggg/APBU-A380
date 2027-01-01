import {cells,owner,invalid,layout,isMount,totals,unitLabel,labelFor,load,fit} from './freight.js'
import {point,ceilZ,floorZ,PLAYER,footprint,distance,graph,stairEnds,doorEntry,activeOn,canExpand} from './model.js'
export const pickLoad={id:'',at:0,start:0,n:1,tall:false,turned:false}
export function selectFixture(o){
 if(!isMount(o))return
 if(pickLoad.id===o.id&&pickLoad.at<layout(o).count)return
 pickLoad.id=o.id;pickLoad.start=0
 let ii=Array.from({length:layout(o).count},(_,i)=>i)
 pickLoad.at=ii.find(i=>!invalid(o,load(i,pickLoad.n,pickLoad.tall,pickLoad.turned)))??ii.find(i=>!owner(o,i))??0
}
// In walk mode proximity applies to each load, including an entire tied item
// when a player picks one of its secondary cells.
function handlingDistance(o,p,walker){
 const b=fit(o,p),[x,y]=point(o,b.x,b.y)
 return distance(footprint({...o,x,y,l:b.l,w:b.w}),walker.x,walker.y)
}
const outOfReach='距离太远，请走到这列旁边'
export function focusNearby(o,walker){
 if(o.type!=='tie'||o.cols<=8)return
 const chosen=owner(o,pickLoad.at)||load(pickLoad.at,pickLoad.n,pickLoad.tall,pickLoad.turned)
 if(handlingDistance(o,chosen,walker)<=155)return
 const locations=Array.from({length:o.cols*2},(_,at)=>{
  const p=owner(o,at)||load(at,pickLoad.n,pickLoad.tall,pickLoad.turned)
  const dist=handlingDistance(o,p,walker)
  return {at,dist,ok:!invalid(o,p)&&dist>PLAYER.radius+1}
 }).filter(t=>t.dist<=155)
 locations.sort((a,b)=>Number(b.ok)-Number(a.ok)||a.dist-b.dist)
 pickLoad.at=locations[0]?.at??0
}
export function trialReason(o,p,h,walker=null){
 const why=invalid(o,p)
 if(why)return why
 const b=fit(o,p)
 if(walker){
  const dist=handlingDistance(o,p,walker)
  if(o.type==='tie'&&o.cols>8&&dist>155)return outOfReach
  if(dist<PLAYER.radius+1)return '人物靠得太近，请先退到通道上'
 }
 for(const i of [-1,1])for(const j of [-1,1]){
  const [x,y]=point(o,b.x+i*b.l/2,b.y+j*b.w/2)
  if(floorZ(h,o.deck)+b.z+b.h+2>ceilZ(h,o.deck,x,y))return '顶部空间不足，请换矮货或调整位置'
 }
 return ''
}
// A new crate must not cut the walker off from routes available before placing it.
export function exitRisk(o,p,m,walker){
 if(!walker||o.type!=='tie')return ''
 const {d,x,y}=walker
 const trial={...m,parts:m.parts.map(q=>q===o?{...q,loads:[...q.loads,p]}:q)}
 const next=graph(trial,d),newZone=next.at(x,y)?.zone
 if(!newZone)return '货物挡住了落脚点，请退到通道上'
 const before=graph(m,d),oldZone=before.at(x,y)?.zone
 for(const q of m.parts){
  if(!activeOn(q,d)||!['door','stair'].includes(q.type))continue
  const pad=q.type==='door'?doorEntry(m.hull,q):null
  const end=pad?[pad.x,pad.y]:stairEnds(q)[q.deck===d?0:1]
  if(oldZone&&before.at(...end)?.zone===oldZone&&next.at(...end)?.zone!==newZone)
   return '绑货会切断到楼梯或舱门的路线，请换一格'
 }
 return ''
}
export function preview(o,m,walker=null){
 selectFixture(o)
 const {at,n,tall,turned}=pickLoad,proposed=load(at,n,tall,turned),item=owner(o,at)
 const why=item?(walker&&o.type==='tie'&&o.cols>8&&handlingDistance(o,item,walker)>155?outOfReach:''):trialReason(o,proposed,m.hull,walker)||exitRisk(o,proposed,m,walker)
 const indices=why?[at]:cells(o,item||proposed)
 return {item,why,indices,proposed}
}
export function cargoPanel(o,m,safe,ic,walker=null,local=null){
 const {item,why,indices,proposed}=preview(o,m,walker),u=pickLoad,g=layout(o),sum=totals(m,o.deck)
 const keys=indices.map(i=>unitLabel(o,i)).join(' · ')
 const button=(k,label,val,active)=>`<button data-`+k+`="${val}" aria-pressed="${active}" class="${active?'active':''}">${label}</button>`
 const mounts=local||m.parts.filter(t=>t.deck===o.deck&&isMount(t))
 const list=(kind,heading,total)=>{
  const items=mounts.filter(p=>p.type===kind).sort((a,b)=>a.x-b.x)
  if(!items.length)return ''
  return '<div class="bayRow"><span>'+heading+'<small>'+total+' 格</small></span><div class="stationList" style="--bays:'+Math.min(items.length,4)+'">'+items.map(v=>`<button data-fixture="${v.id}" class="${v.id===o.id?'on':''}" title="${safe(v.name)}">${safe(v.name.replace(/^(地绑位|矮货架) ([A-H])$/,'$2'))}<small>${v.loads.reduce((a,b)=>a+b.n,0)}/${layout(v).count}</small></button>`).join('')+'</div></div>'
 }
 const nearby=list('shelf','矮货架',sum.shelf)+list('tie','地绑位',sum.floor)
 let rows='',guide=''
 const long=!g.shelf&&g.cols>8,visible=long?6:g.cols
 let start=0
 if(long){
  const cols=indices.map(i=>i%g.cols),first=Math.min(...cols),last=Math.max(...cols)
  start=Math.max(0,Math.min(u.start,g.cols-visible))
  const cursor=u.at%g.cols
  if(cursor<start||cursor>=start+visible)start=Math.max(0,Math.min(first-2,g.cols-visible))
  else if(last>=start+visible)start=last-visible+1
  u.start=start
  let bars=''
  for(let c=0;c<g.cols;c++){
   const active=c>=start&&c<start+visible
   let pair=''
   for(let row of [0,1]){
    const at=c+row*g.cols,p=owner(o,at)
    pair+='<i class="'+(indices.includes(at)?why?'bad':'focus':p?p.tall?'high':'low':'')+'"></i>'
   }
   const txt='定位到第 '+(c+1)+' 列'
   bars+='<button class="'+(active?'inside':'')+'" data-rail="'+(c+Math.floor(u.at/g.cols)*g.cols)+'" aria-label="'+txt+'" title="'+txt+'">'+pair+'</button>'
  }
  guide='<div class="scopeRail"><div class="railMini" style="--cols:'+g.cols+'">'+bars+'</div>'+
   '<div class="railNav"><button data-col-jump="'+(start-visible)+'" '+(!start?'disabled':'')+' aria-label="前六列">‹</button><span>第 '+(start+1)+' – '+(start+visible)+' 列 / 共 '+g.cols+' 列</span><button data-col-jump="'+(start+visible)+'" '+(start+visible===g.cols?'disabled':'')+' aria-label="后六列">›</button></div></div>'
 }
 for(let j of g.shelf?[1,0]:[0,1]){
  let grid=''
  for(let i=j*g.cols+start;i<j*g.cols+start+visible;i++){
   const cargo=owner(o,i)
   const caption=cargo?cargo.at===i?(cargo.tall?'高':'矮')+cargo.n+'格':'同件':'空'
   const tag=unitLabel(o,i)
   const cls=[cargo?cargo.tall?'tall':'short':'free',indices.includes(i)?why?'blocked':'glow':'',u.at===i?'current':''].join(' ')
   grid+=`<button class="${cls}" data-cell="${i}" title="${tag} · ${cargo?labelFor(cargo):'空格'}" aria-pressed="${u.at===i}"><b>${tag}</b><small>${caption}</small></button>`
  }
  rows+=`<div class="cells" style="--columns:${visible}"><small>${g.shelf?(j?'上':'下'):long?unitLabel(o,j*g.cols).slice(-1):(j?'②':'①')}</small>${grid}</div>`
 }
 const options=`<div class="pick-type"><div class="seg">${button('tall','矮货',0,!u.tall)}${button('tall','高货',1,u.tall)}</div><div class="seg">${[1,2,4].map(n=>button('size',n+'格',n,u.n===n)).join('')}</div></div>`+
 (u.n===2?`<div class="seg turn">${button('turn','横向 2 × 1',0,!u.turned)}${button('turn','纵向 1 × 2',1,u.turned)}</div>`:'')
 const feedback=why||(g.shelf&&(item?.n??u.n)===2?'旧稿双格试装，可取下改放地绑位':item?labelFor(item)+'，已绑 '+keys:'待绑 '+keys)
 const action=why?(item?'无法取下':'无法捆绑'):item?'解捆并取下':('捆绑'+(u.tall?'高货':'矮货')+' · '+u.n+' 格')
 return `<section class="cargoPanel">
  <h3>网页试装<span id="loadTotal">${sum.pieces} 件 · 已占 ${sum.bound} / ${sum.count} 格</span></h3>
  ${nearby}
  ${!walker&&o.deck===2&&canExpand(m)?'<button class="btn compact extendHold" data-do="expandHold">连铺为 22 列地绑位</button>':''}
  <div class="deckRule">${g.shelf?'货舱版只收单格矮货 · 双格请放地面':long?'每列两格 · 内侧靠通道，外侧靠舱壁':'地绑位 · 每列两格，起点向右、向下延伸'}</div>
  ${options}
  ${guide}
  <div class="cargoGrid ${g.cols>4?'dense':''}">${rows}</div>
  <div id="loadFeedback" role="status" class="${why?'why':''}">${feedback}</div>
  <button id="bindButton" data-do="${item?'untie':'bind'}" class="btn ${item?'unload':'main'}" ${why?'disabled':''}>${ic(item?'lockKeyholeOpen':'lockKeyhole',14)}${action}</button>
  <div class="deckRule">${long?(walker?'请在目标列旁装卸，距离过远时需先靠近。':'点缩略图或平面图定位，横剖面随选格移动。'):'选空格绑货，点已占格可整件取下。'}</div>
 </section>`
}
