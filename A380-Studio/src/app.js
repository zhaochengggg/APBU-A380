import layout07 from '../../layouts/07.json'
import layout06 from '../../layouts/06.json'
import {auditView,inLibrary,designNote,standardRacks} from './gameplay.js'
import {gameHold,gameHoldPanel} from './hold-game.js'
import {previewGameSection} from './section-preview.js'
import stairsGraphic from '../reference/A380-stairs.svg'
import {isMount,totals,fit,layout,owner,load,recols,originalBox,labelFor,invalid,maxColumns} from './freight.js'
import {cargoPanel,pickLoad,preview,selectFixture,focusNearby} from './loader.js'
import {jumpState,headroom} from './motion.js'
import {stairIndicators,stairClearance,distance,walkable,solidSet,levels,landing,continuousHold,canExpand,cargoStations,cargoCount,equipHold,floorZ,doorFit,doorFrame,resizeBounds,KIND,LEVEL,sides,HULL,bound,paint,PROCEDURES,uid,clone,clamp,rnd,snap,stairInfo,stairEnds,cargoExample,inspect,half,footprint,bounds,intersect,graph,point,activeOn,normalize,sync,basic,obj,stats,exportsFor,section,deg} from './model.js'
import {makeDrawing,miniSection,safe} from './draw.js'
import {makeView,glb} from './view3d.js'
const $=s=>document.querySelector(s),all=s=>[...document.querySelectorAll(s)]
const icons=__ICONS__,iconsByType={seat:'armchair',stair:'chartNoAxesCombined',door:'doorOpen',wall:'squareSplitHorizontal',wc:'bath',galley:'cookingPot',rack:'archive',tools:'wrench',cargo:'packageOpen',tie:'panelsTopLeft',shelf:'archive',hatch:'construction',bench:'sofa',cart:'shoppingCart'}
function ic(n,size=16){
 const data=icons[n]||icons.box
 return `<svg class="ic" width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${data.map(([kind,a])=>'<'+kind+' '+Object.entries(a).filter(([k])=>k!=='key').map(([k,v])=>k+'="'+v+'"').join(' ')+'/>').join('')}</svg>`
}
all('[data-ic]').forEach(el=>el.outerHTML=ic(el.dataset.ic))
const bundled={'06':layout06,'07':layout07}
const layoutId=document.documentElement.dataset.layout
const initial=bundled[layoutId]
const spaceKey=initial?'.'+layoutId:''
const storeKey='cabinlab.draft.1'+spaceKey,versionKey='cabinlab.versions.1'+spaceKey
let m=initial?normalize(initial):sync(basic()),versions=[],recovered=false,readable=true
try{
 let draft=localStorage.getItem(storeKey)
 if(draft){m=normalize(JSON.parse(draft));recovered=true}
 let saved=JSON.parse(localStorage.getItem(versionKey)||'[]')
 if(Array.isArray(saved))versions=saved.slice(0,20).map(v=>({id:String(v.id).replace(/[^a-z0-9]/gi,''),stamp:String(v.stamp),title:String(v.title),model:normalize(v.model)}))
}catch{readable=false}
const previousKey='cabinlab.previous.1'+spaceKey
let previous=null
try{const value=localStorage.getItem(previousKey);if(value)previous=normalize(JSON.parse(value))}catch{}
let first=m.parts.find(o=>o.type==='stair')
let sel=new Set(first?[first.id]:[]),deck=0,mode='both',plane='plan',look='cut',route=false,showCut=true,cutX=first?.x||0,grid=true,wings=true,single=false,snapping=true,hand=false,ruler=false,space=false,tab='library',query='',walk=null,opened=new Map(),report=inspect(m),hullUI=false,back=[],forward=[],tx=null,thumbs={},dialogMode='',savedAt=0
const current=()=>m.parts.find(o=>sel.has(o.id))
const picked=()=>m.parts.filter(o=>sel.has(o.id))
const modifySet=()=>m.parts.filter(o=>sel.has(o.id)&&!o.locked)
const onSmall=()=>matchMedia('(max-width:930px)').matches
const content=()=>({m,sel,report,deck,plane,mode:look,showCut,cutX,route,grid,wings,single,walk,opened,loading:!walk&&sel.size===1&&isMount(current())?{id:current().id,...preview(current(),m)}:null})
function disable(items,t){for(let el of all(items))el.disabled=t}
function hidden(selector,t){for(let el of all(selector))el.hidden=t}
let noteId
function toast(msg){
 clearTimeout(noteId)
 $('#toast').textContent=msg;$('#toast').classList.add('visible')
 noteId=setTimeout(()=>$('#toast').classList.remove('visible'),3100)
}
function saved(flag=true,text=null){
 let s=$('#saved')
 s.innerHTML=ic(flag?'checkCheck':'triangleAlert')+'<span>'+safe(text||(flag?'已保存':'存储不可用'))+'</span>'
 s.title=flag?'草稿在此浏览器内自动保存':'请导出 JSON 文件备份'
 s.style.color=flag?'':'#bd4b39'
}
function persist(){
 try{
  localStorage.setItem(storeKey,JSON.stringify(m));saved();savedAt=Date.now()
 }catch{saved(false);toast('浏览器存储不可用，请导出 JSON 备份方案')}
}
function remember(){return {m:clone(m),ids:[...sel],deck,cutX}}
function push(record){
 if(!record||JSON.stringify(record.m)===JSON.stringify(m))return false
 back.push(record);if(back.length>80)back.shift()
 forward=[];persist();return true
}
function restore(a,b){
 if(walk||!a.length)return
 if(tx)end(false,true)
 b.push(remember())
 const old=a.pop()
 m=sync(old.m);sel=new Set(old.ids);deck=old.deck;cutX=old.cutX;opened.clear();hullUI=false
 persist();update(true)
}
function edit(fn,redraw=true){
 if(walk)return
 let old=remember()
 fn();sync(m);push(old)
 if(redraw)update(true)
}
function begin(id){
 if(walk)return
 if(!tx)tx={...remember(),lead:id,prior:JSON.stringify(m)}
}
function drag(dx,dy,free=false){
 if(!tx||walk)return
 let base=tx.m.parts.find(o=>o.id===tx.lead)
 if(!base||base.locked)return
 const unit=!free&&snapping?5:1
 let X=snap(base.x+dx,unit)-base.x,Y=snap(base.y+dy,unit)-base.y
 for(let o of modifySet()){
  let b=tx.m.parts.find(p=>p.id===o.id);if(!b)continue
  o.x=rnd(clamp(b.x+X,-m.hull.len*.5,m.hull.len*.5))
  if(o.type!=='door')o.y=rnd(clamp(b.y+Y,-m.hull.width*.88,m.hull.width*.88))
 }
 cutX=clamp(Math.round(base.x+X),-m.hull.len*.5,m.hull.len*.5)
 sync(m)
 live()
}
function adjustHull(k,v){
 if(!tx||!bound[k])return
 m.hull[k]=clamp(rnd(v,['tail','nose'].includes(k)?3:0),...bound[k])
 sync(m);live()
}
function end(moved,cancel=false){
 if(!tx)return
 let start=tx;tx=null
 if(cancel)m=sync(start.m)
 if(start.prior===JSON.stringify(m)&&!cancel){if(moved)update(true);return}
 if(!cancel)push({m:start.m,deck:start.deck,ids:start.ids,cutX:start.cutX})
 update(true)
}
function live(){
 report=inspect(m,route)
 draw();status()
 let o=sel.size===1?current():null
 all('#props input[data-key]').forEach(el=>{
  let k=el.dataset.key
  let v=el.dataset.target==='hull'?m.hull[k]:o?.[k]
  if(v!==undefined)el.value=rnd(['nose','tail'].includes(k)?v*100:v,1)
 })
}
function pick(id,multi=false){
 if(walk)return
 hullUI=false
 if(!id)sel.clear()
 else if(multi){if(sel.has(id))sel.delete(id);else sel.add(id)}
 else if(!sel.has(id)||sel.size===1)sel=new Set([id])
 const o=m.parts.find(q=>q.id===id)
 if(o){
  cutX=o.x
  if(!activeOn(o,deck))deck=o.deck
  if(isMount(o))selectFixture(o)
 }
 update(false)
}
function cut(v){
 cutX=Math.round(clamp(v,-m.hull.len/2+1,m.hull.len/2-1))
 draw(true)
}
function setZoom(which,val){for(let el of all('[data-zone="'+which+'"] .percent'))el.textContent=Math.round(val*100)+'%'}
function drawAxis(cam){
 const q=cam.quaternion.clone().invert(),svg=$('#axis')
 let out=''
 for(let [x,y,z,c,key]of [[1,0,0,'#d46c54','X'],[0,0,1,'#329678','Y'],[0,1,0,'#497ebe','Z']]){
  let v=cam.position.clone().set(x,y,z).applyQuaternion(q),a=v.x*19,b=-v.y*19
  out+=`<line x1="0" y1="0" x2="${a}" y2="${b}" stroke="${c}" stroke-width="1.45"/><circle cx="${a}" cy="${b}" r="2.3" fill="${c}"/><text x="${1.42*a}" y="${1.39*b+3}" fill="${c}" font-size="10" font-weight="630" text-anchor="middle">${key}</text>`
 }
 svg.innerHTML=out+'<circle r="3" fill="#7a939d"/>'
}
let lastWalk=0
function moved(p){
 let old=deck
 walk=p
 if(!p){$('#nearCargo').hidden=true;return}
 deck=p.d
 if(old!==deck){actions();status()}
 $('#nearCargo').hidden=!reachable().length
 const state=jumpState(p,m.hull)
 const head=$('#headState')
 if(head.textContent!==state){head.textContent=state;head.classList.toggle('capped',state==='低顶限跳')}
 const gap=headroom(m.hull,p.d,p.x,p.y)-(p.z-floorZ(m.hull,p.d))
 const info=$('#walkClearance')
 if(info)info.textContent=p.tour?'沿楼梯移动中':'头顶余量 '+rnd(gap)+' cm · 离地 '+rnd(p.z-floorZ(m.hull,p.d))+' cm'
 if(old===deck&&performance.now()-lastWalk<38)return
 lastWalk=performance.now()
 $('#walkInfo').textContent=walk.tour?'楼梯中':LEVEL[deck]
 drawing.refresh(content())
}
function pickSlot(id,index){
 const o=m.parts.find(q=>q.id===id)
 if(!isMount(o)||walk&&!inHoldDialog()||index>=layout(o).count)return
 pickLoad.id=id;pickLoad.at=index
 if(!walk){
  const b=fit(o,load(index))
  cutX=clamp(Math.round(point(o,b.x,b.y)[0]),-m.hull.len/2+1,m.hull.len/2-1)
 }
 refreshPanel()
}
const shared={pick,pickSlot,begin,end,drag,adjustHull,cut,toast,beginHull:()=>{begin(null);sel.clear();hullUI=true;props()},hand:()=>hand||space,measuring:()=>ruler,resize:resizePart}
const drawing=makeDrawing($('#drawing'),{...shared,zoom:q=>setZoom('2d',q)})
const view=makeView($('#stage'),{...shared,zoom:q=>setZoom('3d',q),axis:drawAxis,walk:moved})
function draw(no3d=false){
 const data=content()
 const note=$('#stairNotice')
 const multi=walk||!['bare','cut'].includes(look)?[]:stairIndicators(m,report,deck).filter(v=>v.remote)
 const conflict=multi.find(t=>sel.has(t.stair.id))||multi[0]
 note.hidden=!conflict
 if(conflict){
  note.dataset.showConflict=conflict.index
  note.title=conflict.q.message+'，点击查看'+LEVEL[conflict.q.deck]
  const count=multi.filter(t=>t.stair.id===conflict.stair.id).length
  note.textContent=(count===1?conflict.q.message:LEVEL[conflict.q.deck]+' · '+count+' 个部件与楼梯重叠')+'　›'
 }else delete note.dataset.showConflict
 if(!no3d)view.refresh(data)
 drawing.refresh(data)
 miniSection($('#cross'),data)
 let x=rnd(cutX/100,2)
 $('#sectionStation').textContent='X '+(x>0?'+':'')+x.toFixed(2)+' m'
 for(let s of all('#station,#largeSlider input')){
  s.min=-Math.round(m.hull.len*.5)+1;s.max=-s.min;s.value=cutX
  s.style.setProperty('--pct',100*((s.valueAsNumber-Number(s.min))/(s.max-s.min))+'%')
 }
 const out=$('#largeSlider output')
 if(out)out.textContent=$('#sectionStation').textContent
}
function actions(){
 $('#title').textContent=m.name
 $('#workspace').dataset.mode=mode
 $('#workspace').classList.toggle('hand',hand||space)
 $('#app').classList.toggle('walking',!!walk)
 function active(q,v){for(let el of all(q)){const yes=v(el);el.classList.toggle('active',yes);el.setAttribute('aria-pressed',yes)}}
 active('#viewModes button',e=>e.dataset.mode===mode)
 active('[data-look]',e=>e.dataset.look===look)
 active('[data-deck]',e=>Number(e.dataset.deck)===deck)
 active('[data-side]',e=>e.dataset.side===tab)
 for(let el of all('[data-tool]'))el.classList.toggle('selected',el.dataset.tool===(hand||space?'pan':ruler?'measure':'select'))
 for(let [k,v]of Object.entries({grid,cut:showCut,snap:snapping,route,wings,single})){
  let el=$('[data-do="'+k+'"]')
  el.classList.toggle('selected',v);el.setAttribute('aria-pressed',v)
 }
 disable('[data-do="undo"]',!back.length||!!walk)
 disable('[data-do="redo"]',!forward.length||!!walk)
 disable('[data-do="wings"]',['ref','bare'].includes(look))
 disable('[data-do="single"]',['ref','outer'].includes(look))
 disable('[data-do="walk"]',look==='ref')
 disable('[data-do="route"]',plane!=='plan')
 $('#workspace').classList.toggle('measure',ruler)
 disable('[data-do="cut"]',plane!=='plan')
 hidden('#decks',plane!=='plan')
 hidden('#largeSlider',plane!=='section')
 hidden('.walkbar',!walk)
 hidden('.walkpad',!walk||!matchMedia('(pointer:coarse)').matches)
 hidden('#refInfo',look!=='ref')
 $('#refInfo').textContent='amvlab A380 · 原始比例 · 按当前全长缩放 · 仅供外形对照'
 hidden('#view3 .zoom',look==='ref')
 const n=stats(m),sum=totals(m);$('#cargoBadge').textContent=!m.hull.hold?'+':sum.count?sum.bound+'/'+sum.count:'配置';for(let el of all('#decks [data-deck]'))el.querySelector('span').textContent=el.dataset.deck==='2'?(m.hull.hold?(sum.count?sum.bound+'/'+sum.count:'配置'):'+'):n[+el.dataset.deck]
}
function status(){
 let n=stats(m),issues=report.issues
 const check=$('#checkButton')
 check.classList.toggle('warning',!!issues.length)
 check.innerHTML=ic(issues.length?'triangleAlert':'circleCheck',14)+(issues.length?'空间检查 · '+issues.length+' 项':'空间检查通过')+ic('chevronUp',12)
 $('#counts').textContent=`主舱 ${n[0]} 座　上舱 ${n[1]} 座　共 ${n[0]+n[1]} 座${m.hull.hold?'　已绑 '+totals(m).bound+'/'+cargoCount(m)+' 格':''}`
 $('#selectionLabel').textContent=walk?'漫游预览':sel.size===1?('已选 · '+current()?.name):sel.size?'已选 '+sel.size+' 个部件':'已选 · 机身'
 $('#measure').textContent=`全长 ${(m.hull.len/100).toFixed(2)} m　外宽 ${(m.hull.width/100).toFixed(2)} m`
}
function update(check=true){
 if(check)report=inspect(m)
 cutX=clamp(cutX,-m.hull.len/2+1,m.hull.len/2-1)
 actions();draw();status();props()
 if(tab==='layers')layerList()
}
function palette(){
 if(walk){$('#palette').innerHTML='<p class="smallNote">漫游中暂停编辑。按 Esc 返回设计视图。</p>';return}
 $('#palette').innerHTML=`<label class="search">${ic('search',15)}<input type="search" id="find" placeholder="${tab==='library'?'搜索部件':'查找对象'}" value="${safe(query)}" aria-label="搜索部件"></label><div id="layerList"></div>`
 layerList()
}
function layerList(){
 let list=$('#layerList')
 if(!list)return
 const filter=o=>o.includes(query.trim())
 if(tab==='layers'){
  let g=''
  for(let d of levels(m.hull)){
   let arr=m.parts.filter(o=>o.deck===d&&filter(o.name+KIND[o.type][0]))
   g+=`<h3>${LEVEL[d]}<span>${arr.length}</span></h3>`+arr.map(o=>`<button data-layer="${o.id}" class="${sel.has(o.id)?'selected':''}" title="${safe(o.name)}">${ic(iconsByType[o.type],14)}<span class="rowtitle">${safe(o.name)}</span>${o.locked?ic('lockKeyhole',13):''}${report.ids.has(o.id)?'<i class="dot-red"></i>':''}</button>`).join('')
  }
  list.innerHTML=g;return
 }
 const parts=Object.entries(KIND).filter(([k,a])=>inLibrary(k)&&filter(a[0]+k))
 list.innerHTML=`<div class="tiles">${parts.map(([k,a])=>`<button class="tile" data-add="${k}" draggable="true" title="${a[0]} · ${designNote({type:k})}">${thumbs[k]?' <img draggable="false" alt="" src="'+thumbs[k]+'">':ic(iconsByType[k],28)}<span>${a[0]}</span></button>`).join('')}</div><div class="palhint">${ic('mousePointerClick',14)}<span>${parts.length?'点击添加，或拖到图纸中':'没有匹配的部件'}</span></div>`
}


function group(keys,values,v,disabled=false){
 return `<div class="seg">${values.map(([id,n])=>`<button data-${keys}="${id}" ${disabled?'disabled':''} class="${v===id?'active':''}">${n}</button>`).join('')}</div>`
}
function iconButton(key,n,title,disabled=false){return `<button class="icon" data-do="${key}" title="${title}" ${disabled?'disabled':''}>${ic(n)}</button>`}
function shiftLabel(delta){
 const dir=[]
 if(delta.dx)dir.push((delta.dx>0?'向机头 ':'向机尾 ')+Math.abs(delta.dx)+' cm')
 if(delta.dy)dir.push((delta.dy>0?'向右舷 ':'向左舷 ')+Math.abs(delta.dy)+' cm')
 return dir.join('，')
}
function stairConflict(o){
 const conflicts=report.issues.filter(q=>q.code==='stair-overlap'&&q.ids.includes(o.id))
 return conflicts.find(v=>v.deck!==deck)||conflicts[0]
}
function stairProblem(o){
 const q=stairConflict(o)
 if(!q)return ''
 const target=q.deck===deck?(deck===o.deck?landing(o):o.deck):q.deck
 const delta=stairClearance(m,o.id,report)
 const sizeError=report.issues.find(p=>p.code==='stair-size'&&p.ids.includes(o.id))
 const note=deck!==q.deck?'橙色虚线为'+LEVEL[q.deck]+'投影，红色为重叠处。':'红色为重叠处，切换楼层可对照梯段。'
 return '<div class="stairProblem"><b>'+ic('triangleAlert',14)+safe(q.message)+'</b><small>'+note+'</small>'+
  '<div><button data-do="inspectStair" class="btn compact">查看'+LEVEL[target]+'</button>'+
  (delta?'<button class="btn compact moveStair" data-do="avoidStair" title="只移动楼梯，可撤销">避让 · '+shiftLabel(delta)+'</button>':
   '<button class="btn compact" data-do="check">查看检查</button>')+'</div>'+
  (standardRacks(m).some(p=>q.ids.includes(p.id))?'<button class="btn compact showRack" data-do="gameplay">挡路的是旧占位架 · 查看移除选项</button>':'')+
  (!delta?'<small>'+(o.locked?'位置已锁定。':sizeError?safe(sizeError.message):'附近没有找到能通过检查的位置，请手动调整。')+'</small>':'')+'</div>'
}
function props(){
 const p=$('#props'),editTools=$('#editTools'),o=sel.size===1?current():null,h=m.hull,hull=!sel.size||hullUI
 const lock=o?.locked
 let t=''
 function field(key,text,units='cm',disable=false,wide=false,value=null){
  let obj=hull?h:o
  return `<label class="${wide?'wide':''}"><span>${text}</span><div class="unitInput"><input type="number" step="any" data-target="${hull?'hull':'item'}" data-key="${key}" value="${rnd(value??obj[key])}" ${(disable||lock)?'disabled':''} aria-label="${text}"><i>${units}</i></div></label>`
 }
 const currentTag=hull?'hull':sel.size===1?o.id:'multi'
 if(p.dataset.record!==currentTag)p.scrollTop=0
 p.dataset.record=currentTag
 $('#panelTitle').textContent=walk?'漫游控制':hull?'机身参数':sel.size>1?'批量编辑':'部件属性'
 editTools.innerHTML=walk||hull?'':iconButton('lock',picked().every(t=>t.locked)?'lockKeyhole':'lockKeyholeOpen','锁定或解锁位置')+iconButton('copy','copy','复制  Ctrl D',!modifySet().length)+iconButton('delete','trash2','删除  Delete',!modifySet().length)
 if(walk){
  p.innerHTML='<section><h3>走舱预览</h3><p class="smallNote">WASD 移动，拖动转头。靠近货位按 F 装卸，梯口按 E 换层，按空格跳跃。头顶余量不足 44 cm 时保持站立。</p><p id="walkClearance" class="smallNote">正在测量头顶余量…</p><p class="smallNote">人物直径 42 cm，身高 132 cm，视点高 110 cm。通行检查使用平面占地。</p><br><button class="btn main" data-do="stopWalk">退出漫游</button></section>';moved(walk);return
 }
 if(hull){
  t=`<section><div class="object-name"><span class="object-icon">${ic('plane')}</span><strong>${h.hold?'双层客舱与底舱':'双层客舱'}</strong><span class="tag">参数化</span></div><div class="formgrid">${field('len','机身长度')+field('width','最大外宽')+field('height','机身外高')+field('belly','机腹深度')+(h.hold?field('hold','货舱层高'):'')+field('gap','两层地板间距')+field('slab','楼板厚度')+field('skin','侧壁厚度')}</div></section><section><h3>轮廓 <span>距机身中心 / 半长</span></h3><div class="formgrid">${field('tail','机尾收窄点','%',false,false,h.tail*100)+field('nose','机头收窄点','%',false,false,h.nose*100)}</div><div class="smallNote">改变机身时保留部件的绝对位置。舱门跟随侧壁，楼梯随层高变化。</div></section><section><h3>涂装配色</h3><div class="spread">${paint.map(c=>`<button class="paint ${c===h.color?'active':''}" data-color="${c}" style="--color:${c}" aria-label="涂装 ${c}"></button>`).join('')}</div></section>`
 }else if(!o){
  t=`<section><h3>选中 ${sel.size} 个部件</h3><p class="smallNote">拖动整体平移，按方向键微调。锁定的部件保持原位。</p><br><div class="group"><button data-do="alignX" class="btn compact">对齐 X</button><button data-do="alignY" class="btn compact">对齐 Y</button></div><br><button class="btn" data-do="mirror">沿中线镜像</button></section>`
 }else{
  let stair=o.type==='stair',door=o.type==='door',hatch=o.type==='hatch',mount=isMount(o)
  if(mount){$('#panelTitle').textContent='货物试装';t+=cargoPanel(o,m,safe,ic)}
  t+=`<section><div class="object-name"><span class="object-icon">${ic(iconsByType[o.type])}</span><input class="nameEditor" aria-label="部件名称" maxlength="34" value="${safe(o.name)}" data-rename><span class="tag">${stair?(o.deck===2?'货舱 ↔ 主舱':'主舱 ↔ 上舱'):LEVEL[o.deck]}</span></div>`
  t+='<button data-do="gameplay" class="playNote" title="查看玩法核对"><span>'+designNote(o)+'</span>'+ic('chevronRight',13)+'</button>'
  if(stair)t+=stairProblem(o)+group('stair',PROCEDURES.map((v,i)=>[i,v]),o.sub,lock)+'<button class="stairsLink" data-do="stairsRef">'+ic('bookOpen',14)+'真机楼梯参考'+ic('chevronRight',14)+'</button>'
  else if(door)t+=group('side',[[-1,'左舷'],[1,'右舷']],o.side,lock)+`<label class="setrow">预览打开舱门<input class="switch" id="openDoor" type="checkbox" ${opened.has(o.id)?'checked':''}></label>`
  else if(!hatch)t+=group('level',levels(h).filter(d=>d!==2||o.type!=='seat').map(d=>[d,LEVEL[d]]),o.deck,lock)
  else t+='<p class="hint">这里只检查爬梯所需的空间。</p>'
  t+='</section>'
  t+=`<section><h3>位置 <span>${door?'沿舱壁吸附':'相对机身中心'}</span></h3><div class="formgrid">${field('x','纵向 X')+field('y','横向 Y','cm',door)}${door||hatch?'':field('a','朝向','°')+`<div class="rotator">${iconButton('turnL','rotateCcw','逆时针旋转 90°',lock)}${iconButton('turnR','rotateCw','顺时针旋转 90°  R',lock)}${iconButton('mirror','arrowRightLeft','沿中线镜像',lock)}</div>`}</div></section>`
  if(mount){
   t+='<section><h3>每列 2 格 <span>'+o.l+' × '+o.w+' cm</span></h3>'
   if(o.type==='tie')t+='<div class="railSize">地绑列数<div class="seg"><button aria-label="减少一列" data-columns="'+(o.cols-1)+'" '+(lock||o.cols<=2?'disabled':'')+'>−</button><span>'+o.cols+' 列</span><button aria-label="增加一列" data-columns="'+(o.cols+1)+'" '+(lock||o.cols>=maxColumns?'disabled':'')+'>+</button></div></div><div class="smallNote">每列两格，每格 88 × 80 cm。载货时自动计算高度。</div>'
   else t+='<div class="smallNote">每层 2 格，层距 80 cm。一件货物不能跨上下层。</div>'
   t+='</section>'
  }else t+=`<section><h3>尺寸 <span>cm</span></h3><div class="formgrid">${field('l',door?'门洞宽度':stair&&o.sub===2?'外径':'长度')+(door?'':field('w','宽度','cm',stair&&o.sub===2))+field('h',door?'门洞高度':stair?'层高':'高度','cm',stair||hatch)}</div>`
  if(stair){
   let q=stairInfo(o)
   t+=`<div class="details"><span>${q.n} 级 · ${rnd(q.angle)}°</span><span>净宽 <strong>${rnd(q.clear)} cm</strong></span></div>`
  }
  if(door){
   let fit=doorFit(h,o),angle=opened.get(o.id)||0
   t+=`<div class="setrow"><span>开门角度</span><b id="sAngle">${angle}°</b></div><input style="width:100%;margin-top:6px;--pct:${angle/doorFrame.maxAngle*100}%" id="swing" type="range" min="0" max="${doorFrame.maxAngle}" step="1" value="${angle}" aria-label="开门角度"><div class="details"><span>闭合曲面 · ${fit.samples} 点</span><b>最大偏差 ${rnd(fit.error*10,2)} mm</b></div><div class="details"><span>门面横向起伏</span><b>${rnd(fit.offset)} cm</b></div><div class="smallNote">按关门时门板网格与机身曲面的距离计算。开门仅作几何预览。</div>`
  }
  if(!mount)t+='</section>'
  if(o.deck===2)t+='<section><h3>货舱 · '+cargoCount(m)+' 格 <span>净高 '+(h.hold-h.slab)+' cm</span></h3><button class="btn compact" data-do="findStair">定位货舱楼梯</button></section>'
  const msg=report.issues.find(p=>p.ids.includes(o.id)&&(!stair||p.code!=='stair-overlap'))
  if(msg)t+=`<button class="message" data-do="check">${ic('triangleAlert')}${safe(msg.message)}</button>`
  if(lock)t+='<section class="hint">部件已锁定。点击上方锁形图标继续编辑。</section>'
 }
 p.innerHTML=t
}
function expandDraft(automatic=false){
 if(walk||!canExpand(m))return
 const key='cabinlab.cargo.before60'
 if(automatic){
  if(!recovered||!readable||![14,50].includes(cargoCount(m))||!['holdTie','holdShelfA','holdShelfB'].every(id=>m.parts.some(o=>o.id===id&&o.deck===2)))return
  try{if(localStorage.getItem(key))return}catch{return}
 }
 const next=continuousHold(m)
 if(!next){if(!automatic)toast('无法连铺，请检查地绑位是否改动、锁定，或有障碍挡住通道');return}
 if(automatic){
  try{localStorage.setItem(key,JSON.stringify(m))}catch{return}
 }
 edit(()=>{
  m.parts=next
  pickLoad.id=''
  if(!automatic)sel=new Set(['holdTie'])
 })
 if(!automatic)level(2)
 toast('已连铺 22 列地绑位，底舱共 '+cargoCount(m)+' 格 · Ctrl Z 可撤销')
}
function init(){
 $('#largeSlider').innerHTML='<span>剖切位置</span><input type="range" step="1" aria-label="剖切位置"><output></output>'
 palette();update();saved(readable,recovered?'已恢复':'本地草稿');expandDraft(true)
 if(initial&&m.hull.hold)level(2)
 if(view.thumbnails){
  requestAnimationFrame(()=>requestAnimationFrame(()=>{
   let items=Object.keys(KIND).filter(inLibrary).map(k=>obj(k,0,0,k==='hatch'?1:0,{side:1,y:k==='door'?half(m.hull,0,0):0}))
   thumbs=view.thumbnails(items,m.hull);layerList()
  }))
 }
}
init()


function setTool(t){
 hand=t==='pan';ruler=t==='measure'
 drawing.clearMeasure()
 if(ruler)toast('在图纸上拖动量距，按 Shift 锁定方向，Esc 退出')
 actions()
}
function resizePart(handle,x,y,free){
 if(!tx||walk)return
 const src=tx.m.parts.find(o=>o.id===tx.lead),p=current()
 if(!src||!p||p.locked||isMount(p)||p.id!==tx.lead)return
 const [sx,sy]=[[-1,-1],[1,-1],[1,1],[-1,1]][handle]
 const c=Math.cos(src.a*deg),s=Math.sin(src.a*deg),unit=free||!snapping?1:5
 const fitted=(key,delta)=>clamp(snap(src[key]+delta,unit),...resizeBounds(p,m.hull,key))
 p.l=fitted('l',sx*(x*c+y*s));p.w=fitted('w',sy*(-x*s+y*c))
 if(p.type==='stair'&&p.sub===2)p.w=p.l
 const a=sx*(p.l-src.l)/2,b=sy*(p.w-src.w)/2
 ;[p.x,p.y]=point(src,a,b).map(t=>rnd(t))
 cutX=Math.round(p.x)
 sync(m);live()
}
function changeMode(which){
 if(walk)stopWalk()
 mode=which
 plane=mode==='side'||mode==='section'?mode:'plan'
 actions();draw()
}
function switchLook(k){
 if(walk)stopWalk()
 let was=look;look=k
 if(look==='ref'||look==='outer')single=false
 actions();draw()
 if(look===was)view.reset()
}
function level(d){
 if(walk)stopWalk()
 if(d===2&&!m.hull.hold){
  modal('给旧方案加装底层货舱','<p>将向下扩展机腹，增加底舱地板、矮货架和地绑位（标准布局 60 格）、右后装卸门和楼梯。现有部件保持原坐标。加装后请查看空间检查，可用 Ctrl Z 撤销。</p><button class="btn main" data-do="installHold">加装货舱</button>')
  return
 }
 if(d===2){
  if(mode==='side'||mode==='section'){plane='plan';mode='both'}
  const item=m.parts.find(o=>o.deck===2&&isMount(o))||m.parts.find(o=>o.deck===2)
  if(!isMount(item)){
   const count=m.parts.filter(originalBox).length
   modal('布置可绑货位','<p>在底舱布置矮货架和地绑位，标准布局共 60 格。遇到障碍时保留基础布局。附四件示范货物。'+(count?'替换 '+count+' 个未修改的旧示例箱。':'')+'自行摆放、改动或锁定的箱子会保留为散货，升级后可撤销。</p><div class="group wrap"><button class="btn" data-do="dismiss">只看原布局</button><button class="btn main" data-do="addFreight">布置货位</button></div>')
  }
  sel=new Set(item?[item.id]:[]);cutX=item?.x||0;hullUI=false
  look='bare';single=true
 }else if(deck===2){look='cut';single=false;sel.clear()}
 deck=d
 if(current()&&!activeOn(current(),deck))sel.clear()
 if(mode==='3d'&&look==='outer'){look='bare';single=true}
 update(false);drawing.reset();view.reset()
 if(d===2&&isMount(current())){drawing.holdZoom();view.holdZoom?.()}
}
function drawer(which){
 if(!onSmall())return
 closePanels()
 $('#'+which).classList.add('open')
 $('#shade').hidden=false
}
function closePanels(){
 for(let a of all('aside.open'))a.classList.remove('open')
 $('#shade').hidden=true
}
function cargoName(extra=[]){
 const used=new Set([...m.parts,...extra].filter(o=>o.type==='cargo').map(o=>o.name))
 for(let n=1;n<=240;n++){
  const label='占位箱 C'+String(n).padStart(2,'0')
  if(!used.has(label))return label
 }
 return '占位箱'
}
function place(type,at=null){
 if(walk||!Object.hasOwn(KIND,type))return
 if(m.parts.length>=240){toast('当前方案已满，最多 240 个部件');return}
 const d=type==='stair'?(deck===2?2:0):type==='hatch'?1:type==='seat'&&deck===2?0:deck
 const round=v=>snap(v,snapping?5:1)
 let p=at||[0,0],o=obj(type,round(p[0]),round(p[1]),d)
 if(d===2&&type==='door')o.h=Math.max(75,m.hull.hold-m.hull.slab-10)
 if(d===2&&type==='stair')Object.assign(o,{l:258,w:94})
 o.name=type==='cargo'?cargoName():KIND[type][0]+' '+(m.parts.filter(x=>x.type===type).length+1)
 if(!at){
  const [cx,cy]=(mode==='3d'?view:drawing).getTarget(),xc=clamp(cx,-m.hull.len*.3,m.hull.len*.32)
  let candidates=[]
  for(let i=0;i<=60;i++)for(let sign of sides)for(let y of (type==='door'?[-1,1]:type==='hatch'?[0]:[100,-100,146,-146,0,52,-52])){
   const x=round(xc+sign*i*25)
   if(Math.abs(x)>m.hull.len*.32)continue
   candidates.push({x,y,score:Math.abs(x-xc)+Math.abs(y-cy)*.28+(Math.abs(y)<70&&type!=='hatch'?620:0)})
  }
  candidates.sort((a,b)=>a.score-b.score)
  let attempt={hull:m.hull,parts:[...m.parts,o]}
  for(let v of candidates){
   o.x=v.x;o.y=v.y;o.side=v.y>0?1:-1
   sync(attempt)
   if(!inspect(attempt,false).ids.has(o.id))break
  }
 }
 o.x=clamp(o.x,-m.hull.len*.5,m.hull.len*.5)
 o.y=clamp(o.y,-m.hull.width*.86,m.hull.width*.86)
 edit(()=>{
  if(look==='ref')look='cut'
  m.parts.push(o);sel=new Set([o.id]);hullUI=false;deck=d;cutX=o.x
  if(!at&&mode==='section')mode='both'
 })
 if(!at&&plane!=='plan')changeMode('both')
 if(!at&&drawing.scale()>1.5)drawing.focus(o.id)
 closePanels()
 if(report.ids.has(o.id))toast('已添加，请调整位置消除冲突')
 else toast('已添加到'+LEVEL[d]+' · '+o.name)
}
function duplicate(){
 if(walk)return
 let original=modifySet()
 if(!original.length)return
 if(m.parts.length+original.length>240){toast('最多放置 240 个部件');return}
 let arr=original.map(o=>({...clone(o),id:uid(),name:(o.name+' 副本').slice(0,34)}))
 arr.forEach((o,i)=>{if(o.type==='cargo')o.name=cargoName(arr.slice(0,i))})
 const b=bounds(original.flatMap(o=>footprint(o)))
 const u=snap(b.x1-b.x0+15),v=snap(b.y1-b.y0+12)
 let options=[]
 for(let [x,y] of [[u,0],[-u,0],[0,v],[0,-v],[2*u,0],[-2*u,0]]){
  const list=arr.map(o=>({...o,x:clamp(o.x+x,-m.hull.len*.5,m.hull.len*.5),y:clamp(o.y+y,-m.hull.width*.88,m.hull.width*.88)}))
  const preview=sync({hull:m.hull,parts:[...m.parts,...list]})
  const faults=inspect(preview,false)
  options.push({list,n:list.filter(o=>faults.ids.has(o.id)).length})
 }
 arr=options.sort((a,b)=>a.n-b.n)[0].list
 edit(()=>{m.parts.push(...arr);sel=new Set(arr.map(o=>o.id));cutX=arr[0].x})
 toast('已复制 '+arr.length+' 个部件')
}
function remove(){
 if(walk)return
 let ids=new Set(modifySet().map(o=>o.id));if(!ids.size)return
 edit(()=>{
  m.parts=m.parts.filter(o=>!ids.has(o.id))
  ids.forEach(id=>{sel.delete(id);opened.delete(id)})
 })
 toast('已删除 '+ids.size+' 个部件 · Ctrl Z 撤销')
}
const normAngle=a=>((a%360)+360)%360
function moveSelection(dx,dy){
 if(!sel.size||walk)return
 begin(modifySet()[0]?.id);drag(dx,dy,true);end(true)
}
function switchStair(k){
 let o=current()
 if(!o||o.type!=='stair'||o.locked||o.sub===k)return
 edit(()=>{
  let dims=[[395,112],[305,195],[185,185]]
  if(k!==o.sub)[o.l,o.w]=dims[k]
  o.sub=k
 })
}
function changeField(el){
 if(walk)return
 let k=el.dataset.key,v=el.valueAsNumber,o=current()
 if(!Number.isFinite(v)){props();return}
 if(el.dataset.target==='hull'){
  if(['nose','tail'].includes(k))v/=100
  let limited=clamp(v,...(k==='hold'?[120,300]:bound[k]))
  if(v!==limited)toast('已限制在可用的参数范围内')
  edit(()=>{m.hull[k]=rnd(limited,['nose','tail'].includes(k)?3:0)})
  return
 }
 if(!o||o.locked)return
 let next=k==='a'?normAngle(v):clamp(v,...resizeBounds(o,m.hull,k))
 if(k!=='a'&&next!==v)toast('输入超出范围，已采用 '+rnd(next)+' cm')
 edit(()=>{o[k]=rnd(next);if(k==='x')cutX=o.x})
}
function reachable(){
 if(!walk||walk.tour||walk.flight)return []
 return m.parts.filter(o=>o.deck===walk.d&&isMount(o)).map(o=>{
  const dist=distance(footprint(o),walk.x,walk.y)
  return {o,dist}
 }).filter(q=>q.dist<=155).sort((a,b)=>a.dist-b.dist).map(q=>q.o)
}
function inHoldDialog(){return !!walk&&$('#dialog').open&&dialogMode==='holdAccess'}
function showLoading(id=null){
 const near=reachable()
 if(!near.length){toast('请在货位附近站稳后再试');return}
 const o=near.find(q=>q.id===id)||near.find(q=>sel.has(q.id))||near[0]
 view.pauseInput();sel=new Set([o.id]);cutX=o.x
 selectFixture(o)
 if(!inHoldDialog()||id!==pickLoad.nearId)focusNearby(o,walk)
 pickLoad.nearId=o.id
 modal('就近装卸 · '+LEVEL[deck],cargoPanel(o,m,safe,ic,walk,near)+'<div class="walkActions"><small>只显示身边的货架与地绑位</small><button class="btn compact" data-do="dismiss">继续漫游 · Esc</button></div>','holdAccess')
}
function refreshPanel(){
 if(inHoldDialog()){showLoading(current()?.id);return}
 props();draw(true)
}
function applyCargo(o,fn){
 if(!walk){edit(fn);return}
 if(!inHoldDialog()||!reachable().includes(o))return
 const before=remember()
 fn();sync(m)
 if(!walkable(m,walk.d,walk.x,walk.y,solidSet(m,walk.d))){
  m=before.m;update(true);showLoading(o.id);return
 }
 push(before);update(true);showLoading(o.id)
}
function beginWalk(){
 if(walk)return
 if(!view.canvas){toast('漫游需要 WebGL 2');return}
 const G=report.maps[deck]
 if(!G?.big){toast('当前楼层没有可用通道');return}
 const o=current()
 let x=deck===2?-620:-392,y=0
 let direction=0
 if(isMount(o)&&o.deck===deck){
  const sign=o.y<0?1:-1
  selectFixture(o)
  const offset=o.type==='tie'?fit(o,load(pickLoad.at)).x:-o.l/2-68
  ;[x,y]=point(o,offset,sign*(o.w/2+54));direction=o.a*deg
 }
 if(o&&o.type==='stair'){
  const [u,v]=stairEnds(o)[deck===o.deck?0:1]
  direction=(o.a+(o.sub===2||deck!==o.deck&&!o.sub?180:0))*deg
  x=u-45*Math.cos(direction);y=v-45*Math.sin(direction)
 }
 if(!view.start(x,y,deck))return
 if(mode!=='both'&&mode!=='3d'){mode='3d';plane='plan'}
 if(o&&(o.type==='stair'||isMount(o))){
  walk.a=direction
  view.render()
 }
 update(false);palette();closePanels()
}
function stopWalk(){
 if(!walk)return
 view.stop();walk=null;update(false);palette()
}
function act(k,el){
 if(!k)return
 if(walk&&!['stopWalk','climb','hop','bind','untie','walkLoad','left','right','closePanels','dismiss','help','check','about','export','json','geometry','layout','svg','licenses','gameplay','cargoExportPreview','cargoSave','cargoSection'].includes(k))stopWalk()
 let o=current(),q=el?.closest('[data-zone]')?.dataset.zone==='2d'?drawing:view
 switch(k){
 case 'left':drawer('left');return
 case 'right':drawer('right');return
 case 'closePanels':closePanels();return
 case 'more':q.zoom(1.2);return
 case 'less':q.zoom(1/1.2);return
 case 'home':q.reset();return
 case 'section':changeMode(mode==='section'?'both':'section');closePanels();return
 case 'undo':restore(back,forward);return
 case 'redo':restore(forward,back);return
 case 'copy':duplicate();return
 case 'delete':remove();return
 case 'single':single=!single;break
 case 'wings':wings=!wings;break
 case 'snap':snapping=!snapping;break
 case 'grid':grid=!grid;break
 case 'route':route=!route;break
 case 'cut':showCut=!showCut;break
 case 'hull':sel.clear();hullUI=true;update(false);drawer('right');return
 case 'lock':edit(()=>{let b=picked().some(o=>!o.locked);picked().forEach(o=>o.locked=b)});return
 case 'turnR':case 'turnL':edit(()=>modifySet().forEach(o=>o.a=normAngle(o.a+(k==='turnR'?90:-90))));return
 case 'mirror':edit(()=>modifySet().forEach(o=>{o.side=-o.side;o.y=-o.y;o.a=normAngle(-o.a)}));return
 case 'alignX':case 'alignY':{if(!o)return;let a=k.slice(-1).toLowerCase();edit(()=>modifySet().forEach(p=>p[a]=o[a]));return}
 case 'walkLoad':showLoading();return
 case 'cargoView':level(2);closePanels();if(isMount(current())&&onSmall()&&!$('#dialog').open)drawer('right');return
 case 'expandHold':expandDraft();return
 case 'addFreight':
  dismiss()
  if(m.parts.filter(p=>!originalBox(p)).length>237){toast('布置需要预留 3 个部件名额');return}
  edit(()=>{m.parts=m.parts.filter(p=>!originalBox(p));cargoStations(m);sel.clear()})
  level(2);return
 case 'bind':case 'untie':{
  if(!isMount(o)||sel.size!==1)return
  let {why,item,proposed}=preview(o,m,walk)
  if(k==='bind'&&!item&&!why){
   applyCargo(o,()=>o.loads.push(proposed))
   toast('已绑紧 '+labelFor(proposed))
  }else if(k==='untie'&&item&&!why){
   Object.assign(pickLoad,item)
   applyCargo(o,()=>o.loads=o.loads.filter(p=>p!==item))
   toast('已取下整件，释放 '+item.n+' 格')
  }
  return
 }
 case 'installHold':
  if(m.parts.length>235){dismiss();toast('加装至少需要 5 个部件名额');return}
  dismiss();edit(()=>equipHold(m));level(2);return
 case 'inspectStair':{
  if(o?.type!=='stair')return
  const q=stairConflict(o)
  if(q)locateStair(o,deck===o.deck?landing(o):o.deck,q)
  return
 }
 case 'avoidStair':{
  if(o?.type!=='stair'||o.locked||sel.size!==1)return
  const delta=stairClearance(m,o.id,report)
  if(!delta){toast('没有找到合适的避让位置，请手动调整');return}
  edit(()=>{o.x=delta.x;o.y=delta.y;cutX=o.x})
  toast('已移动楼梯 · '+shiftLabel(delta)+' · Ctrl Z 撤销');return
 }
 case 'findStair':{
  const stair=m.parts.find(o=>o.type==='stair'&&o.deck===2)
  if(!stair){toast('从货舱图纸添加一段楼梯即可连通主舱');return}
  sel.clear();pick(stair.id);view.focus(stair.id);drawing.focus(stair.id);closePanels();return
 }
 case 'walk':beginWalk();return
 case 'stopWalk':stopWalk();return
 case 'climb':view.step();return
 case 'hop':view.hop?.();return
 default:dialogAction(k,el);return
 }
 actions();draw()
}
document.addEventListener('click',e=>{
 let el=e.target.closest('button')||e.target
 const t=el.dataset
 if(el.disabled)return
 if(t.do){act(t.do,el);return}
 if(t.mode){changeMode(t.mode);return}
 if(t.look){switchLook(t.look);return}
 if(t.deck!==undefined){level(+t.deck);return}
 if(t.side&&el.closest('.tabs')){tab=t.side;query='';actions();palette();return}
 if(t.tool){setTool(t.tool);return}
 if(t.add){place(t.add);return}
 if(t.layer){
  pick(t.layer,e.shiftKey||e.ctrlKey)
  const a=current()
  if(mode==='3d'&&a?.type==='door'){switchLook('outer');view.focus(a.id)}
  if(onSmall())closePanels()
  return
 }
 if(t.fixture){
  if(inHoldDialog()){showLoading(t.fixture);return}
  sel.clear();pick(t.fixture)
  if(deck===2){drawing.holdZoom();view.holdZoom?.(current())}
  return
 }
 if(t.cell!==undefined||t.rail!==undefined){pickSlot(current()?.id,Number(t.cell??t.rail));return}
 if(t.colJump!==undefined){
  const o=current()
  if(!isMount(o))return
  pickLoad.start=clamp(+t.colJump,0,o.cols-6)
  pickSlot(o.id,pickLoad.start+Math.floor(pickLoad.at/o.cols)*o.cols);return
 }
 if(t.size!==undefined||t.tall!==undefined||t.turn!==undefined){
  const o=current()
  if(!isMount(o))return
  if(t.size!==undefined){pickLoad.n=+t.size;pickLoad.turned=false}
  if(t.tall!==undefined)pickLoad.tall=!!+t.tall
  if(t.turn!==undefined)pickLoad.turned=!!+t.turn
  if(owner(o,pickLoad.at)){pickLoad.id='';selectFixture(o);if(walk)focusNearby(o,walk)}
  refreshPanel();return
 }
 if(t.columns!==undefined&&current()?.type==='tie'){
  const o=current()
  if(o.locked||+t.columns<2||+t.columns>maxColumns)return
  const next=recols(o,+t.columns)
  if(!next){toast('缩短会移除已绑货物，请先解捆');return}
  edit(()=>Object.assign(o,next));return
 }
 if(t.stair!==undefined){switchStair(+t.stair);return}
 if(t.level!==undefined&&current()){edit(()=>{current().deck=deck=+t.level});return}
 if(t.side&&current()){edit(()=>{current().side=+t.side});return}
 if(t.color){edit(()=>m.hull.color=t.color);return}
 if(t.jump!==undefined){jump(+t.jump);return}
 if(t.showConflict!==undefined){jump(+t.showConflict);return}
 if(t.use){loadVersion(t.use);return}
 if(t.drop){deleteVersion(t.drop);return}
 if(t.compare){compareVersion(t.compare);return}
 if(el.closest('#cross'))act('section')
})
document.addEventListener('change',e=>{
 const el=e.target
 if(el.dataset.key)changeField(el)
 if(el.hasAttribute('data-rename')&&current())edit(()=>{let next=el.value.trim();if(next)current().name=next.slice(0,34)})
 if(el.id==='openDoor'&&current()){
  let a=current()
  if(el.checked)opened.set(a.id,doorFrame.maxAngle);else opened.delete(a.id)
  if(mode==='both'||mode==='3d'){if(look==='bare'||look==='ref'||look==='cut')switchLook('outer');view.focus(a.id)}
  draw();props()
 }
})
document.addEventListener('input',e=>{
 let el=e.target
 if(el.id==='find'){query=el.value;layerList()}
 if(el.id==='swing'&&current()?.type==='door'){
  const id=current().id,deg=el.valueAsNumber
  if(deg)opened.set(id,deg);else opened.delete(id)
  $('#openDoor').checked=!!deg;$('#sAngle').textContent=deg+'°';el.style.setProperty('--pct',deg/doorFrame.maxAngle*100+'%')
  if((mode==='both'||mode==='3d')&&look!=='outer'){switchLook('outer');view.focus(id)}
  draw();return
 }
 if(el.type==='range')cut(el.valueAsNumber)
})
let dragType=''
document.addEventListener('dragstart',e=>{
 const el=e.target.closest('[data-add]')
 if(!el)return
 dragType=el.dataset.add;e.dataTransfer.effectAllowed='copy';e.dataTransfer.setData('text/plain',dragType)
})
document.addEventListener('dragend',()=>{dragType='';$('#dropNote').hidden=true})
for(let zone of all('.view')){
 zone.addEventListener('dragover',e=>{if(dragType){e.preventDefault();e.dataTransfer.dropEffect='copy';$('#dropNote').hidden=false}})
 zone.addEventListener('drop',e=>{
  if(!dragType)return
  e.preventDefault()
  const k=dragType
  let p=zone.id==='view3'?view.at?.(e,k==='stair'?(deck===2?2:0):k==='hatch'?1:deck):drawing.at(e)
  if(!p)return
  if(zone.id==='view2'){
   if(plane==='section')p=[cutX,p[0]]
   if(plane==='side')p=[p[0],0]
  }
  place(k,p)
  dragType='';$('#dropNote').hidden=true
 })
}
let sliding=false
$('#divider').onpointerdown=e=>{e.preventDefault();$('#divider').setPointerCapture(e.pointerId);sliding=true}
$('#divider').onpointermove=e=>{
 if(sliding){
  let b=$('#views').getBoundingClientRect()
  $('#views').style.setProperty('--split',clamp((e.clientY-b.y)*100/b.height,26,74)+'%')
 }
}
$('#divider').onlostpointercapture=()=>sliding=false
for(let pad of all('[data-move]')){
 let key={code:pad.dataset.move,preventDefault(){}}
 pad.onpointerdown=e=>{e.preventDefault();pad.setPointerCapture(e.pointerId);view.onKey(key,true)}
 pad.onlostpointercapture=()=>view.onKey(key,false)
}
document.addEventListener('keydown',e=>{
 let key=e.key.toLowerCase(),ctrl=e.ctrlKey||e.metaKey
 if($('#dialog').open){
  if(e.key==='Enter'&&e.target.tagName==='INPUT')$('#dialogMain .fieldrow button')?.click()
  return
 }
 if(['INPUT','TEXTAREA','SELECT'].includes(e.target.tagName)){
  if(e.key==='Enter')e.target.blur()
  if(e.key==='Escape'){e.target.value=e.target.defaultValue;e.target.blur()}
  return
 }
 if(e.key==='Escape'){
  if(walk)stopWalk()
  else if(tx)end(false,true)
  else if(ruler||hand)setTool('select')
  else{closePanels();pick(null)}
  return
 }
 if(walk){if(e.code==='KeyF'&&!e.repeat)showLoading();else view.onKey(e,true);return}
 if(ctrl&&['z','y','d','s'].includes(key)){
  e.preventDefault();act(key==='s'?'versions':key==='d'?'copy':key==='y'||e.shiftKey?'redo':'undo');return
 }
 if(ctrl)return
 if(key==='delete'||key==='backspace'){e.preventDefault();remove();return}
 if(e.code==='Space'){e.preventDefault();space=true;actions();return}
 if(e.key.startsWith('Arrow')){
  e.preventDefault()
  let q=e.shiftKey?10:1
  moveSelection((key==='arrowleft'?-q:key==='arrowright'?q:0),(key==='arrowup'?-q:key==='arrowdown'?q:0))
 }
 if(key==='r')act('turnR')
 if(['h','v','m'].includes(key))setTool(({h:'pan',v:'select',m:'measure'})[key])
 if(key==='?')act('help')
 if(key==='f'){if(sel.size){view.focus(current().id);drawing.focus(current().id)}else{drawing.reset();view.reset()}}
 if(key==='1'||key==='2'||key==='3')level(Number(key)-1)
})
document.addEventListener('keyup',e=>{
 if(e.code==='Space'){space=false;actions()}
 if(walk)view.onKey(e,false)
})
window.addEventListener('blur',()=>{space=false;actions()})
window.addEventListener('resize',()=>{if(!onSmall())closePanels();miniSection($('#cross'),content())})


function modal(title,html,kind=''){
 dialogMode=kind
 const dialog=$('#dialog')
 $('#dialogHeader h2').textContent=title
 $('#dialogMain').innerHTML=html;$('#dialogMain').scrollTop=0
 if(!dialog.open)dialog.showModal()
 const input=$('#dialogMain .fieldrow input')
 if(input){input.focus();input.select()}
}
function dismiss(){$('#dialog').close();dialogMode=''}
$('#dialog').addEventListener('click',e=>{
 if(e.target===$('#dialog')){
  const r=e.target.getBoundingClientRect()
  if(e.clientX<r.left||e.clientY<r.top||e.clientX>r.right||e.clientY>r.bottom)dismiss()
 }
})
function resultDialog(){
 const v=report.issues
 let text=v.length?'点选问题可以定位到相关部件。':'本次检查未发现部件越界、重叠或通道阻断。'
 let rows=v.map((p,i)=>{
  let names=p.ids.map(id=>m.parts.find(o=>o.id===id)?.name).filter(Boolean)
  return `<button class="checkitem ${p.level}" data-jump="${i}">${ic('triangleAlert')}<div class="flex"><b>${LEVEL[p.deck]} · ${safe(names.join(' / ')||'客舱结构')}</b><div class="details">${safe(p.message)}</div></div>${ic('chevronRight')}</button>`
 }).join('')
 modal('空间检查 · '+(v.length?v.length+' 项提示':'通过'),`<p>${text}</p>${rows}<button class="download" data-do="trace">${ic('route',20)}<div class="flex"><strong>查看人物可通行区</strong><div class="details">角色直径 42 cm · 高 132 cm · 采样间距 10 cm</div></div>${ic('chevronRight')}</button><p class="smallNote">按舱壁曲面、部件占地和顶部高度做保守检查，包含楼梯两端、侧门内 80 cm 和每层的最大连通区域。对门板仅计算闭合时的几何关系。动画、开门转动、载人动态和游戏触发器需要另外验证。</p>`,'checker')
}
function locateStair(o,d,issue){
 deck=d;hullUI=false;sel=new Set([o.id])
 look='bare';single=true;plane='plan'
 if(mode!=='plan')mode='both'
 const area=issue.patch?.length?bounds(issue.patch):null
 cutX=area?rnd((area.x0+area.x1)/2):o.x
 update(false)
 drawing.focus(o.id);view.focusStair?.(o,issue);closePanels()
}
function jump(n){
 const item=report.issues[n]
 if(!item)return
 if($('#dialog').open)dismiss()
 if(walk)stopWalk()
 if(item.code==='stair-overlap'||item.code==='stair-route'){
  const stair=m.parts.find(o=>o.id===item.ids[0])
  if(stair){locateStair(stair,item.deck,item);return}
 }
 deck=item.deck;sel=new Set(item.ids.slice(0,1));hullUI=!sel.size
 if(sel.size)cutX=current().x
 if(mode!=='plan'&&mode!=='both')changeMode('both')
 update(false)
 if(sel.size)drawing.focus(current().id)
 closePanels()
}
const stamp=()=>new Date().toLocaleString('zh-CN',{hour12:false,month:'2-digit',day:'2-digit',hour:'2-digit',minute:'2-digit'})
function summary(q){
 let s=stats(q)
 return `${s[0]} + ${s[1]} 座 · ${q.parts.length} 个部件 · ${totals(q).bound}/${cargoCount(q)} 货格 · ${rnd(q.hull.len/100,2)} m`
}
function versionDialog(){
 const arr=versions.map(v=>`<div class="version"><div><b class="rowtitle">${safe(v.title)}</b><small>${safe(v.stamp)}　${summary(v.model)}</small></div><button class="btn compact" data-compare="${v.id}">对比</button><button class="btn compact" data-use="${v.id}">载入</button><button data-drop="${v.id}" class="icon" aria-label="删除快照">${ic('trash2')}</button></div>`).join('')
 modal('方案管理',`<p>快照和草稿保存在当前浏览器。要在游戏里使用新布局，先导出 JSON，再用项目里的编译器生成游戏包。</p><div class="fieldrow"><input id="saveName" class="field" maxlength="40" aria-label="保存的方案名" value="${safe(m.name)} · ${String(versions.length+1).padStart(2,'0')}"><button class="btn main" data-do="save">${ic('save')}保存快照</button></div><div class="notice" role="status"></div><h3>本地快照　${versions.length} / 20</h3>${arr||'<p>暂时没有保存的快照。</p>'}<h3>项目方案</h3><button class="download" data-do="load07">${ic('packageOpen',20)}<div class="flex"><b>07 · 双侧地绑和矮货架</b><div class="details">主舱和上舱各 18 座，88 个地绑格，左后方矮架 4 格。</div></div>${ic('chevronRight')}</button><button class="download" data-do="load06">${ic('packageOpen',20)}<div class="flex"><b>06 · 双侧地绑货舱</b><div class="details">主舱和上舱各 18 座，货舱左右各 44 格。</div></div>${ic('chevronRight')}</button><h3>其他方案</h3><div class="group wrap"><button class="btn compact" data-do="import">${ic('folderOpen')}导入 JSON</button><button class="btn compact" data-do="blank">空白机身</button><button class="btn compact" data-do="sample">直梯 · 10 + 10 座</button></div><button class="download" data-do="cargoPreview">${ic('packageOpen',20)}<div class="flex"><b>对比折返梯 · 8 + 12 座</b><div class="details">主舱右前方放折返梯，底舱有独立货梯和 60 个绑货格。</div></div>${ic('chevronRight')}</button>${previous?'<button class="btn compact" data-do="previous">恢复上次替换前的方案</button> ':''}<span class="hint">载入和新建均可撤销。快照只保存布局和尺寸。</span>`,'versions')
}
function storeVersions(next){
 try{localStorage.setItem(versionKey,JSON.stringify(next));versions=next;return true}
 catch{modal('没有足够的本地存储','<p>请把当前方案导出到本机。</p><button class="btn main" data-do="json">导出 JSON</button>');return false}
}
function fresh(next){
 if(walk)stopWalk()
 if(JSON.stringify(next)!==JSON.stringify(m)){
  previous=clone(m)
  try{localStorage.setItem(previousKey,JSON.stringify(previous))}catch{}
 }
 edit(()=>{
  m=next
  let o=m.parts.find(p=>p.type==='stair')
  sel=new Set(o?[o.id]:[]);opened.clear();deck=0;cutX=o?.x??0;hullUI=!o
  look='cut';mode='both';plane='plan';single=false;hand=false;ruler=false;drawing.clearMeasure();route=false
 })
 drawing.reset();view.reset();closePanels();dismiss();toast('已载入 '+m.name+' · 可撤销')
}
function loadVersion(id){
 let v=versions.find(v=>v.id===id)
 if(v)fresh(normalize(v.model))
}
function deleteVersion(id){
 let v=versions.find(v=>v.id===id)
 if(!v)return
 modal('删除快照',`<p>要删除「${safe(v.title)}」吗？当前草稿会保留。</p><div class="group"><button class="btn" data-do="versions">取消</button><button class="btn main" id="yesDelete">确认删除</button></div>`)
 $('#yesDelete').onclick=()=>{if(storeVersions(versions.filter(v=>v.id!==id)))versionDialog()}
}
function compareVersion(id){
 const sample=id==='cargo-example'
 let v=sample?{model:cargoExample(),title:'折返梯 · 8 + 12 座'}:versions.find(v=>v.id===id);if(!v)return
 const a=v.model,names=[(sample?'示例 · ':'快照 · ')+v.title,'当前草稿']
 const dim=h=>[h.len,h.width,h.height,h.gap].join(' / ')
 const diagram=(q,d)=>{let h=q.hull,l=Math.max(a.hull.len,m.hull.len)*.36
 let y= Math.max(m.hull.width,a.hull.width)*.61
 let rows=outlineForCompare(q,d)
 return `<svg viewBox="${-l} ${-y} ${2*l} ${2*y}" width="100%" aria-label="${LEVEL[d]}对照图">${rows}</svg>`}
 function outlineForCompare(q,d){
  const h=q.hull
  let line=Array.from({length:81},(_,i)=>{
   let x=h.len*(i/80-.5)
   return [x,half(h,x,floorZ(h,d))]
  })
  const poly=(v,c,s)=>`<polygon points="${v.map(pt=>pt.join(',')).join(' ')}" stroke="${s}" fill="${c}" stroke-width="5"/>`
  let base=poly(line.concat(line.slice().reverse().map(([x,y])=>[x,-y])),'#f3f7f8','#789198')
  return base+q.parts.filter(o=>activeOn(o,d)).map(o=>poly(footprint(o),KIND[o.type][4],KIND[o.type][4])).join('')
 }
 const body=[a,m].map((q,i)=>`<h3>${safe(names[i])}</h3><div class="hint">${summary(q)} · 长 / 宽 / 高 / 层距　${dim(q.hull)} cm</div>${levels(q.hull).map(d=>'<div class="compareRow"><small>'+LEVEL[d]+'</small>'+diagram(q,d)+'</div>').join('')}`).join('')
 modal('布局对比',body+`<p class="hint">相同缩放，横向展示客舱中部。机头在右。</p><br><div class="group"><button class="btn" data-do="versions">返回</button><button class="btn main" ${sample?'data-do="cargoLoad"':'data-use="'+id+'"'}>${sample?'载入示例':'载入快照'}</button></div>`)
}
function download(name,x){
 let url=URL.createObjectURL(x),a=document.createElement('a')
 a.href=url;a.download=name;document.body.append(a);a.click();a.remove()
 setTimeout(()=>URL.revokeObjectURL(url),15000)
}
const filename=()=>m.name.trim().replace(/[<>:"/|?*\\]/g,'-')||'CabinLab'
function exportDialog(){
 let rows=[
  ['cargoExportPreview','packageOpen','游戏货舱 · A380','检查连续地绑位和矮货架，导出可由货舱版读取的配置。'],
  ['json','fileJson','可编辑方案 · JSON','完整保留机身、部件、尺寸与位置，可重新导入。'],
  ['geometry','fileBox','三维模型 · GLB','完整机身、客舱和货舱内装，1 单位 = 1 米。可在 Blender 中打开。'],
  ['svg','image','当前图纸 · SVG','导出当前平面、侧视或横剖面，包括标注与检查图层。'],
  ['layout','fileCode2','布局坐标 · JSON','厘米坐标与试装数据。旧版 Mod 无法读取，导出不会生成游戏货位或乘客。']
 ]
 modal('导出设计',rows.map(([k,p,n,tip])=>`<button class="download" data-do="${k}">${ic(p,22)}<div class="flex"><b>${n}</b><div class="details">${tip}</div></div>${ic('download')}</button>`).join('')+`<p class="smallNote">${report.issues.length?'当前有 '+report.issues.length+' 项空间检查提示。':''}导出保留当前设计。三维模型采用舱门关闭状态。布局坐标需要另行转换，无法直接作为 Mod 加载。</p>`)
}
async function exportFile(k){
 const name=filename()
 try{
  if(k==='geometry'){
   let el=$('#dialogMain [data-do="geometry"]')
   if(el)el.disabled=true
   const data=await glb(clone(m))
   download(name+'.glb',data)
  }else if(k==='svg'){
   const svg=$('#drawing')
   if(!svg.clientWidth){mode='plan';plane='plan';actions();draw();drawing.reset()}
   const doc=svg.cloneNode(true);doc.setAttribute('width',svg.clientWidth);doc.setAttribute('height',svg.clientHeight)
   doc.setAttribute('font-family','Microsoft YaHei, sans-serif')
   doc.setAttribute('style','background:#f9fbfc;stroke-linejoin:round;stroke-linecap:round')
   download(name+'-'+plane+'.svg',new Blob([new XMLSerializer().serializeToString(doc)],{type:'image/svg+xml'}))
  }else{
   const payload=k==='layout'?exportsFor(m):m
   download(name+(k==='layout'?'-APBU':'')+'.json',new Blob([JSON.stringify(payload,null,2)],{type:'application/json'}))
  }
  dismiss();toast('已生成文件，请查看浏览器下载记录')
 }catch(e){console.error(e);dismiss();toast('未能生成文件 · '+e.message)}
}
$('#import').addEventListener('change',async e=>{
 const file=e.target.files?.[0]
 if(!file)return
 try{
  if(file.size>6e6)throw Error('文件超过 6 MB')
  let data=JSON.parse((await file.text()).replace(/^\uFEFF/,''))
  let next=normalize(data.format==='cabinlab.apbu.1'?data.design:data)
  fresh(next)
 }catch(err){modal('无法载入方案','<p>'+safe(err.message)+'</p><p>原草稿没有更改。</p><button class="btn" data-do="versions">返回</button>')}
 e.target.value=''
})
function showStairsReference(){
 const cabin=m.parts.filter(o=>o.type==='stair'&&o.deck===0).length
 const cargo=m.parts.filter(o=>o.type==='stair'&&o.deck===2).length
 const link=(href,label)=>'<a target="_blank" rel="noopener noreferrer" href="'+href+'">'+label+ic('externalLink',12)+'</a>'
 modal('A380 · 真机楼梯参考',`<div class="stairsRef">
  <div class="refLine"><b>两座楼梯都连接主客舱和上层客舱</b><span>典型布局 · 非等比例</span></div>
  ${stairsGraphic}
  <div class="refPair">
   <div><h3>后部 · 旋梯</h3><p>紧邻后厨房。由主舱登梯时向左旋转，主要供机组使用。</p></div>
   <div><h3>前部 · 宽直梯</h3><p>沿机身中线布置。乘客从主舱登机时，可由此上楼，离机时原路返回。</p></div>
  </div>
  <div class="refDraft"><b>当前草稿</b><span>主舱 ↔ 上舱 ${cabin} 座</span>　${m.hull.hold?'<span>货舱 ↔ 主舱 '+cargo+' 座</span>':''}
   ${cargo?'<div>货舱楼梯仅用来预览搬货路线。真机后旋梯连接的是两个客舱。</div>':''}
  </div>
  <div class="refLinks">
   ${link('https://www.singaporeair.com/saar5/pdf/OurFleet/A380-BusinessandSuites-upperdeck-4class.pdf#page=1','新航座位图')}
   ${link('https://rosap.ntl.bts.gov/view/dot/58291/dot_58291_DS1.pdf#page=138','FAA 实拍 · 图 105–106')}
   ${link('https://www.airbus.com/sites/g/files/jlcbta136/files/2022-10/A380_Auction_Catalog.pdf#page=5','空客介绍')}
  </div>
 </div>`,'stairsRef')
}
function dialogAction(k){
 if(k==='cargoExportPreview'){modal('游戏货舱 · 导出前确认',gameHoldPanel(m),'cargoExportPreview');return}
 if(k==='cargoSection'&&['gameplay','cargoExportPreview'].includes(dialogMode)){
  const {config,capacity}=gameHold(m)
  if(!config)return
  const back=dialogMode
  modal('导出前核对 · '+capacity+' 格','<div id="sectionMount"></div><div class="sectionButtons"><button type="button" class="btn compact" data-do="'+back+'">返回'+(back==='gameplay'?'玩法核对':'导出确认')+'</button><button type="button" class="btn compact" data-do="cargoSave">下载货舱配置</button></div>','cargoSection')
  previewGameSection($('#sectionMount'),config)
  return
 }
 if(k==='cargoSave'&&['gameplay','cargoExportPreview','cargoSection'].includes(dialogMode)){
  const {config,capacity}=gameHold(m)
  if(!config)return
  download(filename()+'-Cargo.json',new Blob([JSON.stringify(config,null,2)],{type:'application/json'}))
  dismiss();toast('已导出 '+capacity+' 格 · 用 A380-Cargo-Layout.cmd 打开')
  return
 }
 if(k==='gameplay'){modal('玩法核对',auditView(m,!walk),'gameplay');return}
 if(k==='clearLegacyRacks'&&dialogMode==='gameplay'&&!walk){
  const ids=new Set(standardRacks(m).map(o=>o.id))
  if(!ids.size)return
  dismiss()
  edit(()=>{
   m.parts=m.parts.filter(o=>!ids.has(o.id))
   ids.forEach(id=>sel.delete(id))
  })
  toast('已移除 '+ids.size+' 个默认空架，货位和楼梯保留原位 · Ctrl Z 撤销')
  return
 }
 if(k==='stairsRef')showStairsReference()
 if(k==='dismiss')dismiss()
 if(k==='check')resultDialog()
 if(k==='trace'){dismiss();if(walk)stopWalk();route=true;changeMode('plan');drawing.reset()}
 if(k==='versions')versionDialog()
 if(k==='sample'||k==='blank')fresh(sync(basic(k==='blank')))
 if(k==='cargoPreview')compareVersion('cargo-example')
 if(k==='load06'||k==='load07'){fresh(normalize(bundled[k.slice(-2)]));level(2)}
 if(k==='cargoLoad')fresh(cargoExample())
 if(k==='previous'&&previous)fresh(clone(previous))
 if(k==='import')$('#import').click()
 if(k==='save'){
  let title=$('#saveName').value.trim()
  if(!title||versions.length>=20){$('.notice').textContent=title?'快照已满，请先删除一份不需要的快照':'请填写方案名';return}
  if(storeVersions([{id:uid(),stamp:stamp(),title,model:clone(m)},...versions])){versionDialog();$('.notice').textContent='已保存 · '+title}
 }
 if(k==='rename')modal('方案名称',`<div class="fieldrow"><input class="field" id="editName" aria-label="方案名称" maxlength="42" value="${safe(m.name)}"><button class="btn main" data-do="name">确定</button></div>`)
 if(k==='name'){
  const value=$('#editName').value.trim()
  if(!value)return
  edit(()=>m.name=value);dismiss()
 }
 if(k==='export')exportDialog()
 if(['json','geometry','layout','svg'].includes(k))exportFile(k)
 if(k==='about')modal('CabinLab · A380',`<p>本机离线客舱设计工作台。所有部件均为可编辑的设计代理。没有安装游戏补丁，也不会自动写入游戏。</p><h3>参考模型</h3><p>amvlab 的 <a target="_blank" rel="noopener" href="https://github.com/amvlab/aircraft-models/blob/main/models/A380_nologo.glb">A380_nologo</a> © 2026，遵循 <a target="_blank" rel="noopener" href="https://creativecommons.org/licenses/by/4.0/">CC BY 4.0</a>。原型视图保留原模型比例，按设计长度等比缩放、重新着色。编辑视图调整了机翼、四台发动机与尾翼的位置和尺度，自建机身与内装。</p><p>图纸坐标以机身中心主舱地板为原点。X 朝机头，Y 朝右舷，Z 向上，单位为厘米。游戏坐标锚点仍需校准。</p><div class="group"><button data-do="licenses" class="btn">许可与署名</button><button data-do="help" class="btn main">操作指南</button></div>`)
 if(k==='licenses')modal('许可与署名','<pre>'+safe(__NOTICES__)+'</pre>')
 if(k==='help'){
  const rows=[['选中部件，按住多选','Shift + 点击'],['平移图纸','空格 + 拖动'],['量距，按 Shift 锁定方向','M + 拖动'],['调整占地尺寸','拖动选框角点'],['旋转视角，平移三维视图','拖动 / 右键拖动'],['视图缩放，聚焦部件','滚轮 / F'],['旋转选中件','R'],['移动 1 cm 或 10 cm','方向键 / Shift'],['复制，删除','Ctrl D / Delete'],['切换主舱、上舱、货舱','1 / 2 / 3'],['撤销或重做','Ctrl Z / Ctrl Y'],['管理快照','Ctrl S'],['走舱、跳跃、上下楼','WASD / 空格 / E'],['漫游时就近装卸','F']]
  modal('操作指南',`<p>点击「玩法核对」查看原版、旧 Mod 和当前草稿的区别。网页试装与漫游只用于验证布局。</p><p>按 3 单独查看货舱。默认地绑位共 22 列，点缩略图或平面图直接定位。右栏选择地绑位或矮货架，选货物规格、起始格后点捆绑。点击占用的任一格可解捆整件。占位箱不计入绑货格，选中后舱货梯再点漫游，按 E 往返主舱。</p><p>从部件库拖到平面图，或点击添加。选中后可拖动或在右侧输入尺寸，按 Alt 拖动可临时关掉吸附。剖切线沿机身拖动，右下的横剖面实时更新。</p><p>空白处点一下即可修改机身。横剖面和侧视图的绿色控制点可以调整外宽、外高、层距和收窄位置。遇到红色标记，点左下角“空间检查”定位。</p>${rows.map(([t,key])=>`<div class="keyrow">${t}<kbd>${key}</kbd></div>`).join('')}<br><button data-do="stairsRef" class="btn compact">真机楼梯参考</button> <button data-do="about" class="btn compact">关于与模型来源</button>`)
 }
}

