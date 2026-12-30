import {isMount,layout,owner,unitLabel,fit,load} from './freight.js'
import {windows,outlinesFor} from './geometry.js'
import {stairIndicators,levels,opensAt,floorZ,doorPoint,rotatedDoor,hinge,lerp,LEVEL,KIND,arcHeight,section,half,outline,footprint,doorEntry,point,clearWidth,stairInfo,steps,bounds,cutLine,activeOn,cabinLimits,floorPolygon,rnd,clamp,deg,sides} from './model.js'
const dark='#2d4656',rim='#72929e',navy='#2d596e',teal='#007d79',red='#d64839',gold='#ac6828',ink='#5f7582'
export const safe=v=>String(v).replace(/[&<>"']/g,a=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[a]))
const xy=p=>p.map(q=>q.map(v=>rnd(v,2)).join(',')).join(' ')
const stroke=(s,w,d='')=>s?` stroke="${s}" stroke-width="${w}" vector-effect="non-scaling-stroke" ${d?'stroke-dasharray="'+d+'"':''}`:''
const poly=(p,c,s='',w=1,d='')=>`<polygon points="${xy(p)}" fill="${c}"${stroke(s,w,d)}/>`
const rect=(x,y,a,b,c,s='',w=1,r=0,d='')=>`<rect x="${x}" y="${y}" width="${Math.max(0,a)}" height="${Math.max(0,b)}" fill="${c}" rx="${r}"${stroke(s,w,d)}/>`
const line=(a,b,c,d,s=navy,w=1,t='')=>`<line x1="${a}" y1="${b}" x2="${c}" y2="${d}"${stroke(s,w,t)}/>`
const path=(p,c=dark,w=1,d='')=>`<polyline points="${xy(p)}" fill="none"${stroke(c,w,d)}/>`
const dot=(x,y,r,c,s='',w=1)=>`<circle cx="${x}" cy="${y}" r="${r}" fill="${c}"${stroke(s,w)}/>`
const label=(x,y,text,sz=11,c=ink,anchor='middle',weight=500,extra='')=>`<text x="${x}" y="${y}" font-size="${sz}" text-anchor="${anchor}" dominant-baseline="central" font-weight="${weight}" fill="${c}" ${extra}>${safe(text)}</text>`
function shape(o,k,selected,bad,active,loading){
 const {l,w,h,type}=o,a=l/2,b=w/2,c=bad?red:selected?teal:KIND[type][4]
 let f=bad?'#ffe0dc':selected?'#aeebe3':o.deck?'#d8e3ee':'#cde4e9',r=bad?red:selected?teal:navy
 let t=''
 if(isMount(o)){
  const {shelf,cols,pitch,count}=layout(o),mark=loading?.id===o.id?loading:null
  t+=rect(-a,-b,l,w,shelf?'#d7e8e8':'#fff5dd',bad?red:shelf?'#427381':'#b07c34',1.1,2)
  for(let i=0;i<count;i++){
   let {x,y}=fit(o,load(i)),v=owner(o,i),row=Math.floor(i/cols)
   let hh=shelf?b:80
   if(shelf)y=row?-b*.5:b*.5
   let high=mark?.indices.includes(i)
   let color=high?(mark.why?red:teal):v?v.tall?'#97511b':'#386587':shelf?'#497d85':'#a17339'
   let fill=high&&!v?(mark.why?'#ffd8d5':'#b0ede0'):v?v.tall?'#f6c47f':'#a1c6dc':shelf?'#eef7f7':'#fff6e6'
   t+='<g data-slot="'+i+'">'+rect(x-pitch/2+1,y-hh/2+1,pitch-2,hh-2,fill,color,high?1.8:.65,1,v?'':'3 2')
   if(k*pitch>21&&k*hh>=10)t+=label(x,y,unitLabel(o,i),Math.min(11/k,hh*.62),color,'middle',650)
   t+='</g>'
  }
  t+='<g pointer-events="none">'
  for(let p of o.loads){
   let v=fit(o,p),row=Math.floor(p.at/cols),hh=shelf?b:80
   const x=v.x,y=shelf?(row?-b*.5:b*.5):v.y,H=shelf?hh-5:v.w
   let color=p.tall?'#805121':'#2b516f'
   t+=rect(x-v.l/2,y-H/2,v.l,H,'none',color,1.2,2)
   for(let s of sides)t+=line(x+s*(v.l/2-5),y-H/2,x+s*(v.l/2-5),y+H/2,color,1.8)
  }
  t+='</g>'
 }else if(type==='seat'){
  t+=rect(-a,-b,l,w,f,r,1.15,12)
  t+=rect(-a+1,-b+4,l*.24,w-8,bad?red:o.deck?'#5188a5':'#277e82',r,.8,5)
  for(let s of sides)t+=rect(-a+l*.18,(s<0?-b:b-9),l*.68,9,'#f8fbfb',r,.8,3)
  t+=rect(-a+l*.35,-b+12,l*.6,w-24,bad?'#efb2a9':'#f7fbfb',r,.52,6)
  if(k*l>41)t+=label(l*.15,0,o.name.split(' ').at(-1).slice(-3),11/k,r)
 }else if(type==='bench'){
  t+=rect(-a,-b,l,w,'#abcfd3',r,1,6)
  for(let i=0;i<3;i++)t+=rect(-a+3+l*i/3,-b+3,l/3-6,w*.66,'#dfedee',r,.65,4)
 }else if(type==='stair'){
  t+=o.sub===2?dot(0,0,b,'#faecce',c,1.2):rect(-a,-b,l,w,'#faecce',c,1.2,3)
  for(let s of steps(o))t+=poly(s.poly,bad?'#ffd5cc':'#f8dda9',bad?red:gold,.85)
  let p=o.sub===1?[[-a+13,-b/2],[a-b*.6,-b/2],[a-b*.6,b/2],[-a+13,b/2]]:[[-a+8,0],[a-14,0]]
  if(o.sub===2)p=[[b-2,b*.4],...steps(o).map(s=>s.centre),[b-2,-b*.4]]
  let [x,y]=p.at(-1),[u,v]=p.at(-2),theta=Math.atan2(y-v,x-u)
  t+=path(p,gold,1.5)
  t+=poly([[x,y],...[1,-1].map(s=>[x-22*Math.cos(theta+s*.51),y-22*Math.sin(theta+s*.51)])],gold)
 }else if(type==='hatch'){
  t+=rect(-a,-b,l,w,'#fdf2de',c,1.2,5)
  for(let i=0;i<6;i++)t+=line(-a+9,-b+9+i*(w-18)/5,a-9,-b+9+i*(w-18)/5,c)
 }else if(type==='wc'){
  t+=rect(-a,-b,l,w,'#e0e3f0',r,1.2,6)
  t+=rect(-a+10,-b+9,l*.25,w-18,'#f8f9fc',r,.85,7)
  t+=dot(-a+l*.19,0,Math.min(l,w)*.075,'none',r,.9)
  t+=rect(l*.1,-w*.18,l*.33,w*.36,'#fafbfe',r,.9,15)
  t+=line(a-10,-w*.21,a-10,w*.21,r,2)
  if(k*l>=55)t+=label(0,0,'WC',11/k,navy)
 }else if(type==='wall'){
  t+=rect(-a,-b,l,w,'#80949d',navy,.85)
 }else{
  let c1=bad?'#ffe0dc':type==='tools'||type==='galley'?'#c0dad4':type==='cargo'?'#eee1d1':'#dde8eb'
  t+=rect(-a,-b,l,w,c1,r,1,5)
  if(type==='cargo'){
   t+=rect(-a,-b,l,w,bad?'#f6b1a8':'#f7ca8b',bad?red:'#97551c',1.15,4)
   for(let s of sides)t+=line(s*a*.72,-b,s*a*.72,b,'#ad732c',1.4)
   if(k*l>23)t+=label(0,0,o.name.match(/C\d+$/)?.[0]||'货',Math.min(11/k,l*.29),'#633a18','middle',650)
  }
  else if(type==='tools'){
   t+=rect(-a+7,-b+7,l*.28,w-14,'#eff7f3',teal,.8,3)
   t+=line(-a+l*.18,-b*.35,-a+l*.18,b*.35,teal,2)+line(-a+l*.12,0,-a+l*.24,0,teal,2)
   for(let i of [0,1,2])t+=line(l*(i*.17-.05),-b+6,l*(i*.17-.05),b-6,r,.85)
  }else{
   for(let j of [0,1,2])t+=rect(-a+6+j*l/3,-b+6,l/3-12,w-12,'#f1f5f4',r,.8,4)
  }
 }
 return `<g transform="translate(${o.x} ${o.y}) rotate(${o.a})">${t}</g>`
}
function seatSide(o,highlight){
 let {l,w,h}=o,a=l/2,t=h,c=highlight||'#517d8f'
 let path=[[-a,0],[-a,-t],[-a*.58,-t],[-a*.44,-t*.45],[a,-t*.45],[a,-t*.28],[-a*.35,-t*.28],[-a*.35,0]]
 return poly(path,c,c,.7)+rect(-a,-t,l*.2,t*.17,'#fde4ad')
}
function sideProfile(o,deck,k,report,sel,sectionX=null){
 const slice=sectionX!==null,t=o.type,cc=report.ids.has(o.id)?red:sel.has(o.id)?teal:KIND[t][4]
 let s='',z=-floorZ(deck,o.deck),off=`translate(0 ${z})`
 if(isMount(o)){
  function piece(x,y,w,d,base,height,fill,edge){
   const [a,b]=point(o,x,y),poly=footprint({...o,x:a,y:b,l:w,w:d}),bb=bounds(poly)
   const pos=slice?cutLine(poly,sectionX):[bb.x0,bb.x1]
   if(!pos)return
   const [u,v]=pos
   s+=rect(u,-base-height,v-u,height,fill,edge,.9,1)
   if(height>20&&fill!=='none')for(const r of [.21,.79])s+=line(u+(v-u)*r,-base-height,u+(v-u)*r,-base,edge,1.4)
  }
  if(o.type==='tie')piece(0,0,o.l,o.w,0,3,'#e4a259',cc)
  else{
   piece(0,0,o.l,o.w,0,149,'none',cc)
   for(const h of [0,80,141])piece(0,0,o.l,o.w,h,8,'#729098',cc)
  }
  for(let p of o.loads){
   let v=fit(o,p)
   piece(v.x,v.y,v.l,v.w,v.z,v.h,p.tall?'#f6be75':'#9ac9e1',cc)
  }
 }else if(t==='stair'){
  for(let q of steps(o)){
   const poly=q.poly.map(p=>point(o,...p)),b=bounds(poly),line=slice?cutLine(poly,sectionX):[b.x0,b.x1]
   if(!line)continue
   s+=rect(line[0],-q.z,line[1]-line[0],5,'#e6ad62',cc,.8)
   if(slice)for(let x of line)s+=rect(x-1.8,-q.z-69,3.5,69,cc,cc,.5)
  }
  if(!slice){
   let p=steps(o).map(q=>[point(o,...q.hand)[0],-q.z-69])
   s+=path(p,cc,1.6)
   p.forEach(([x,y],i)=>{if(i%2===0)s+=line(x,y,x,y+69,cc,.9)})
  }
 }else{
  const b=bounds(o)
  let pos=slice?cutLine(footprint(o),sectionX):[b.x0,b.x1]
  if(!pos)return ''
  let x=pos[0],l=pos[1]-x,h=o.h
  if(t==='seat'&&!slice&&o.a%180===0)s+=`<g transform="translate(${o.x} 0) scale(${Math.cos(o.a*deg)} 1)">${seatSide(o,cc)}</g>`
  else if(t==='door'){
   if(slice)return ''
   s+=rect(x,-h,l,h,'#f4fbfc',cc,1.4,9)+rect(x+l*.36,-h*.812,l*.28,h*.165,navy,'',0,9)+line(x+l*.14,-h*.5,x+l*.36,-h*.5,gold,2)
  }else{
   s+=rect(x,-h,l,h,t==='hatch'?'#fae8d5':cc+'44',cc,1.18,5)
   if(t==='seat')s+=rect(x+4,-h,l-8,h*.15,'#f5dba2')+line(x,-h*.36,x+l,-h*.36,cc,1.3)
   if(t==='cargo'){s+=rect(x,-h,l,h,report.ids.has(o.id)?'#ec8175':'#f5be72','#92541b',1,3);for(let t of [.18,.82])s+=line(x+l*t,-h,x+l*t,0,'#945719',1.2)}
   if(t==='rack'||t==='tools')s+=line(x,-h*.5,x+l,-h*.5,cc)
   if(t==='hatch')for(let a=10;a<h;a+=22)s+=line(x,-a,x+l,-a,cc,.8)
  }
 }
 return s?`<g data-id="${o.id}" transform="${off}">${s}</g>`:''
}
function plan(D,k,ww,hh){
 let {m,deck:d,sel,report,route,cutX}=D,h=m.hull,Z=floorZ(h,d)
 const [lo,hi]=cabinLimits(h),s=outline(h)
 const out=s.map(v=>[v.x,-v.w]).concat(s.slice().reverse().map(v=>[v.x,v.w]))
 let t=''
 for(let wing of outlinesFor(h).top)t+=poly(wing,'#e6edf27a','#b3c2ca',.85)
 t+=poly(out,'#e2eaee','#8aa2af',1.15)
 let floor=floorPolygon(h,d)
 t+=poly(floor,'#fcfdfd','#557c88',1.3)
 for(let i=-6;i<=6;i++)for(let a of sides){
  const x=i*170,y=clearWidth(h,x,Z)
  t+=line(x,a*y,x,a*(y-13),'#7a99a5',.75)
 }
 for(let a of sides){
  const doors=m.parts.filter(o=>o.deck===d&&o.type==='door'&&o.side===a)
  for(let [x1,x2,z0]of windows(h,doors)){
   if(z0!==Z+85)continue
   const y=clearWidth(h,(x1+x2)/2,Z)
   t+=line(x1,a*(y-5),x2,a*(y-5),'#437588',2)
  }
  if(d!==2)for(let i of [0,1]){
   let v=h.len*(.378+i*.021),u=clearWidth(h,v,0)
   t+=poly([[v-24,a*u],[v+25,a*(u-10)],[v+30,a*(u-38)],[v-24,a*(u-30)]],navy)
  }
 }
 let cy=clearWidth(h,hi+25,Z)
 t+=line(hi+25,-cy,hi+25,-64,rim,2)+line(hi+25,cy,hi+25,64,rim,2)
 if(d===0)for(let s of sides){
  t+=rect(hi+84,s*78-32,60,64,'#8497a5',navy,.7,9)
  t+=rect(hi+163,s*75-39,54,78,'#b0c3c8',navy,.7,7)
 }
 let a=clearWidth(h,lo,Z)
 t+=path([[lo,-a],[lo,-74],[lo-33,-66],[lo-33,66],[lo,74],[lo,a]],rim,1.3)
 t+=line(lo,0,hi,0,'#98adb9',.9,'6 5')
 if(d===2){
  t+=label(172,-35,'货运通道',11/k,'#805421')
  if(k>.11)t+=label(-h.len*.39,0,'货舱',12/k,'#87511e')
 }else if(k>.132)t+=label(lo-h.len*.056,0,'机尾',11/k,'#637b88')+label(hi+h.len*.076,d?0:-3,d?'机头':'驾驶舱',10/k,'#637b88')
 let G=report.maps?.[d]
 if(route&&G){
  let lines=''
  for(let j=0;j<G.ny;j++)for(let i=0;i<G.nx;i++){
   let flag=G.zone[j*G.nx+i]
   if(flag!==G.big||!flag)continue
   let q=i
   while(i+1<G.nx&&G.zone[j*G.nx+i+1]===flag)i++
   lines+='M'+(G.x0+G.s*(q-.5))+' '+(G.y0+G.s*(j-.5))+'h'+(i-q+1)*G.s+'v'+G.s+'h-'+(i-q+1)*G.s+'Z'
  }
  t+=`<path d="${lines}" fill="#76d7b859"/>`
 }
 const parts=m.parts.filter(o=>activeOn(o,d)).sort((a,b)=>+sel.has(a.id)- +sel.has(b.id))
 let marks=''
 for(let o of parts){
  const bad=report.whole.has(o.id),selected=sel.has(o.id),color=bad?red:teal
  let a=o
  if(o.type==='door'){
   let y=clearWidth(h,o.x,Z)
   a={...o,y:o.side*y,w:Math.max(h.skin+11,11/k)}
   let H=doorEntry(h,o)
   t+=`<g data-id="${o.id}">${poly(footprint(H),bad?'#f8bfb779':'#e6a65b25',bad?red:'#c48b4c',.98,'4 2')}${rect(o.x-o.l/2,a.y-a.w/2,o.l,a.w,'#fbf5e8','#9f6324',1,3)}<g pointer-events="none">${line(o.x-o.l*.45,a.y,o.x+o.l*.45,a.y,'#cb8432',2)}</g>${dot(o.x+o.l*.45,a.y,3/k,'#fff',gold,1.3)}</g>`
   if(D.opened.has(o.id)){
    const pos=hinge(h,o),angle=D.opened.get(o.id),q=(x,z,r)=>rotatedDoor(h,o,r,doorPoint(h,o,x,z),pos).slice(0,2)
    const arc=Array.from({length:17},(_,i)=>q(0,0,angle*i/16))
    t+=path(arc,gold,.95,'3 2')+path([q(0,0,angle),q(1,0,angle)],gold,2.2)
   }
  }else{
   t+=`<g data-id="${o.id}"><title>${safe(o.name)}</title>${poly(footprint(o,3),'transparent')}${shape(o,k,selected,bad,d,D.loading)}</g>`
  }
  if(selected||bad){
   const ps=footprint(a,3/k)
   marks+=poly(ps,bad?'#e9483e1e':'none',color,selected?1.75:1.35,selected?'':'4 2')
   if(selected&&sel.size===1&&!o.locked){
    if(o.type!=='door'&&!isMount(o)&&Math.min(o.l,o.w)*k>=14){
     let corners=footprint({...o,sub:0},3/k)
     corners.forEach(([x,y],j)=>{marks+='<g data-handle="resize" data-index="'+j+'" data-grip="'+o.id+'" pointer-events="all">'+rect(x-4/k,y-4/k,8/k,8/k,'transparent')+rect(x-2.8/k,y-2.8/k,5.6/k,5.6/k,'#fff',color,1.2,.7/k)+'</g>'})
    }
   }
   if(bad)marks+=dot(ps[0][0],ps[0][1],4/k,red,'white',1)
  }
 }
 // Draw remote footprints only while they block a stair. Pointer events
 // fall through to the actual objects, including during drag and resize.
 const marked=new Set(),tagged=new Set(),byStair=new Map()
 const indicators=stairIndicators(m,report,d)
 for(const v of indicators)if(v.remote){
  if(!byStair.has(v.stair.id))byStair.set(v.stair.id,[])
  byStair.get(v.stair.id).push(v)
 }
 for(const {q,remote,text,area,other,stair} of indicators){
  if(remote&&!marked.has(other.id)){
   marked.add(other.id)
   marks+='<g data-projection="'+other.id+'" data-floor="'+q.deck+'"><title>'+safe(q.message)+'</title>'
   marks+=poly(area,'#fcb75035','#bd7117',1.55,'5 3')
   if(!tagged.has(stair.id)){
    tagged.add(stair.id)
    const group=byStair.get(stair.id),b=bounds(group.flatMap(v=>v.area)),x=(b.x0+b.x1)/2
    const side=b.y0+b.y1<0?-1:1
    const y=(side<0?b.y0:b.y1)+side*14/k
    const caption=group.length>1?LEVEL[q.deck]+'投影 · '+group.length+' 个部件':text.length>18?text.slice(0,17)+'…':text
    const w=(Array.from(caption).reduce((n,c)=>n+(c.charCodeAt(0)>255?11:6.4),0)+14)/k
    marks+=rect(x-w/2,y-9/k,w,18/k,'#fff4dc','#dca960',.85,4/k)
    marks+=label(x,y,caption,11/k,'#854915','middle',600)
   }
   marks+='</g>'
  }
  if(q.patch.length>2)marks+='<g data-contact="'+q.deck+'">'+poly(q.patch,'#e04137cd','#bc2726',1.5)+'</g>'
 }
 if(D.showCut){
  let y=h.width*.5+13/k
  t+='<g pointer-events="none">'+line(cutX,-y,cutX,y,'#188d87',1.1,'6 4')+'</g>'
  let n=8/k
  t+=`<g data-handle="slice">${dot(cutX,-y,11/k,'transparent')}${dot(cutX,y,11/k,'transparent')}${poly([[cutX-n,-y-4/k],[cutX+n,-y-4/k],[cutX,-y+6/k]],teal)}${dot(cutX,y,5/k,teal,'white',1.4)}</g>`
 }
 if(D.walk){
  let p=D.walk
  if(p.d===d)t+=`<g transform="translate(${p.x} ${p.y}) rotate(${p.a/deg})">${poly([[0,0],[98,58],[98,-58]],'#0c7f9f44')}${dot(0,0,21,teal,'white',2)}</g>`
 }
 return t+`<g pointer-events="none">${marks}</g>`
}


function side(D,k){
 let {m,cutX,report,sel}=D,h=m.hull,s=outline(h),L=h.len/2
 let t=''
 for(let fin of outlinesFor(h).side)t+=poly(fin,'#d4e4e6',rim,1.1)
 let p=s.map(q=>[q.x,-q.hi]).concat(s.slice().reverse().map(q=>[q.x,-q.lo]))
 t+=poly(p,'#f8fbfb',rim,1.6)
 for(let d of levels(h)){
  let row=floorPolygon(h,d),z=floorZ(h,d)
  if(row.length){
   let a=row[0][0],b=row[(row.length/2)-1][0]
   t+=rect(a,-z,b-a,h.slab,d===2?'#be804b':'#829ea9',navy,.75)
   if(d===2)t+=label(h.len*.203,-z-61,'底层货舱',12/k,'#92541b')
   t+=line(a,-z-132,b,-z-132,'#7aaea8',.8,'4 4')
  }
  for(let [x1,x2,z1,z2]of windows(h,m.parts.filter(o=>o.type==='door'&&o.side<0)))if(z1===z+85)t+=rect(x1,-z2,x2-x1,z2-z1,'#dce8eb','#acbdc0',1,10)
 }
 const list=[...m.parts].sort((a,b)=>+sel.has(a.id)- +sel.has(b.id)||+(a.type==='door')- +(b.type==='door'))
 for(let o of list)t+=sideProfile(o,h,k,report,sel)
 let lift=h.height-h.belly
 t+='<g pointer-events="none">'+line(cutX,-lift-68,cutX,h.belly+28,teal,1.25,'4 3')+'</g>'
 t+=`<g data-handle="slice">${dot(cutX,-lift-55,11/k,'transparent')}${dot(cutX,h.belly+25,11/k,'transparent')}${dot(cutX,-lift-55,6/k,teal,'white',1.5)}${dot(cutX,h.belly+25,5/k,teal,'white',1)}</g>`
 for(let [id,x,z,name] of [['nose',h.nose*L,-lift,'机头收窄点'],['tail',-h.tail*L,-lift,'机尾收窄点'],['gap',-10,-h.gap,'层高 '+h.gap+' cm']]){
  let textY=z-(id==='gap'?21:25)/k
  t+=`<g data-handle="${id}">${dot(x,z,6/k,'#fff',teal,2)}${label(x,textY,name,12/k,teal)}</g>`
 }
 return t
}
function slice(D,k,mini){
 const {m,report,cutX,sel}=D,h=m.hull,s=section(h,cutX)
 if(s.w<1)return ''
 const Y=Array.from({length:101},(_,i)=>lerp(s.lo,s.hi,(1-Math.cos(i*Math.PI/100))/2))
 const shell=Y.map(z=>[-spanAtSafe(s,z),-z]).concat(Y.slice().reverse().map(z=>[spanAtSafe(s,z),-z]))
 let t=poly(shell,'#f7faf9',navy,mini?1.2:2)
 t+=line(0,-s.hi,0,-s.lo,'#a5bec3',.75,'4 4')
 for(let d of levels(h)){
  let z=floorZ(h,d),w=half(h,cutX,z)
  if(!w)continue
  let intervals=[[-w,w]]
  for(let o of m.parts.filter(p=>opensAt(p,d))){
   let q=cutLine(footprint(o),cutX)
   if(q)intervals=intervals.flatMap(([a,b])=>[[a,Math.min(b,q[0])],[Math.max(a,q[1]),b]].filter(([a,b])=>a<b))
  }
  for(let [a,b]of intervals)t+=rect(a,-z,b-a,h.slab,'#90a7b0','#526d79',.85)
  if(s.hi>z+132){
   let v=half(h,cutX,z+132)
   t+=line(-v,-132-z,v,-132-z,'#85b6b1',.8,'4 4')
  }
  if(w>0&&!mini){
   let y=d?-z+20/k:-z+20/k
   t+=label(-s.w-19/k,-z,LEVEL[d],12/k,ink,'end')
   t+=label(s.w+19/k,-z,(z>0?'+'+z:z)+' cm',12/k,ink,'start')
  }
 }
 for(let o of m.parts){
  if(o.type==='door'&&Math.abs(cutX-o.x)<=o.l/2){
   let arr=Array.from({length:26},(_,i)=>{
    let z=floorZ(h,o.deck)+i*o.h/25
    return [o.side*half(h,cutX,z),-z]
   })
   t+=`<g data-id="${o.id}">${path(arr,report.ids.has(o.id)?red:sel.has(o.id)?teal:gold,mini?3:5)}</g>`
  }else if(o.type!=='door')t+=sideProfile(o,h,k,report,sel,cutX)
 }
 let center=-s.c
 if(!mini){
  const z=-s.hi-29/k
  t+=line(-s.w,z,s.w,z,rim,1.15)+line(-s.w,z+7/k,-s.w,z-7/k,rim)+line(s.w,z+7/k,s.w,z-7/k,rim)
  t+=label(0,z-14/k,'截面外宽 '+rnd(s.w*2)+' cm',12/k,navy)
  t+=label(0,-s.lo+25/k,'外高 '+rnd(s.r*2)+' cm',12/k,navy)
  for(let [id,x,y]of [['width',s.w,center],['height',0,-s.hi],['gap',-s.w*.58,-h.gap]])t+=`<g data-handle="${id}">${dot(x,y,5.8/k,white,teal,2)}</g>`
 }
 return t
}
const white='#fff'
function spanAtSafe(s,z){return s.w*Math.pow(Math.max(0,1-(Math.abs(z-s.c)/s.r)**2.23),1/2.23)}
export function miniSection(el,D){
 const h=D.m.hull,w=el.clientWidth,ht=el.clientHeight
 if(w<=0||ht<=0)return
 const k=Math.min((w-28)/h.width,(ht-10)/h.height)
 const y=ht/2+(h.height/2-h.belly)*k
 el.setAttribute('viewBox','0 0 '+w+' '+ht)
 el.innerHTML=`<g transform="translate(${w*.5} ${y}) scale(${k})">${slice(D,k,true)}</g>`+
  levels(h).map(d=>{
   const z=floorZ(h,d),p=y-z*k,c=d===2?'#985b1d':ink
   return label(7,p,LEVEL[d],10,c,'start')+label(w-7,p,z>0?'+'+z:z||'±0',10,c,'end')
  }).join('')
}
export function makeDrawing(el,A){
 let D,plane='plan',k=1,w=0,h=0,cx=0,cy=0,ox=0,oy=0,z=1,drag=null
 let measurement=null,measureDeck=null
 function world(e){
  let r=el.getBoundingClientRect()
  return [(e.clientX-r.left-cx)/k,(e.clientY-r.top-cy)/k]
 }
 function draw(data){
  if(!data)return
  D=data
  if(!el.clientWidth||!el.clientHeight)return
  if(plane!==D.plane||measureDeck!==D.deck)measurement=null
  if(plane!==D.plane){plane=D.plane;ox=oy=0;z=1}
  const hull=D.m.hull,isPlan=plane==='plan',isSide=plane==='side'
  w=el.clientWidth;h=el.clientHeight
  let base=isPlan?Math.min((w-45)/(hull.len*1.015),(h-83)/(hull.width*1.04)):isSide?Math.min((w-65)/(hull.len*1.04),(h-174)/(hull.height*1.35)):Math.min((w-211)/hull.width,(h-188)/hull.height)
  k=Math.max(.032,base)*z
  cx=w/2+k*ox;cy=h/2+k*oy+(isPlan?10:(hull.height*.5-hull.belly+(isSide?38:0))*k)
  const fine=k*20<7?50:k>1?10:20,spacing=k*fine
  const pattern=(size,id,color)=>`<pattern id="${id}" width="${size}" height="${size}" x="${cx}" y="${cy}" patternUnits="userSpaceOnUse"><path d="M0 ${size}V0H${size}" stroke="${color}" fill="none" stroke-width="1"/></pattern>`
  let grid=`<defs>${pattern(spacing,'small-grid','#e8eef2')}${pattern(spacing*5,'big-grid','#dbe4ea')}</defs>`
  if(D.grid)grid+=rect(0,0,w,h,'url(#small-grid)')+rect(0,0,w,h,'url(#big-grid)')
  let t=isPlan?plan(D,k,w,h):isSide?side(D,k):slice(D,k,false)
  let meter=[10,20,50,100,200,500,1000].find(x=>x*k>54)||1000
  let size=meter*k,x0=18,y0=h-15
  let overlay=path([[x0,y0-4],[x0,y0],[x0+size,y0],[x0+size,y0-4]],'#5b7380',1.35)+label(x0+size/2,y0-11,meter>=100?meter/100+' m':meter+' cm',10,ink)
  if(isPlan){
   overlay+=label(w-17,y0-5,'机头 →',11,ink,'end')
   if(w>495)overlay+=label(w/2,y0-4,'右舷',10,'#7d929f')
   if(D.route)overlay+=label(w*.5,51,'绿色区域为人物中心可通行范围',11,teal)
  }
  if(measurement&&A.measuring()){
   let [u,v]=measurement,a=cx+u[0]*k,b=cy+u[1]*k,c=cx+v[0]*k,d=cy+v[1]*k,dx=v[0]-u[0],dy=v[1]-u[1]
   let text=rnd(Math.hypot(dx,dy))+' cm'
   let x=clamp((a+c)/2,50,w-50),y=clamp((b+d)/2-22,59,h-23),font=12
   overlay+=line(a,b,c,d,teal,1.8)+dot(a,b,4.2,white,teal,1.7)+dot(c,d,4.2,teal,white,1.4)
   overlay+=rect(x-44,y-13,88,26,'#096b68','',0,6)+label(x,y,text,font,white,'middle',600)
   if(Math.abs(dx*k)>76&&Math.abs(dy*k)>50)overlay+=path([[a,b],[c,b],[c,d]],teal,1,'4 4')+label((a+c)/2,b+(d>b?-11:11),rnd(Math.abs(dx))+' cm',11,teal)
  }
  el.setAttribute('viewBox','0 0 '+w+' '+h)
  el.innerHTML=grid+`<g transform="translate(${cx} ${cy}) scale(${k})">${t}</g><g pointer-events="none">${overlay}</g>`
  A.zoom(z)
 }
 function zoom(factor,e){
  const q=e?world(e):[0,0],scale=z
  z=clamp(z*factor,.4,9)
  ox=(ox+q[0])*scale/z-q[0];oy=(oy+q[1])*scale/z-q[1]
  draw(D)
 }
 function reset(){z=1;ox=oy=0;draw(D)}
 function holdZoom(){
  if(!D||plane!=='plan'||!el.clientWidth)return
  const st=D.m.parts.filter(o=>o.deck===2)
  if(!st.length)return
  const bb=bounds(st.flatMap(o=>footprint(o)))
  const targetK=Math.min((w-88)/(bb.x1-bb.x0+185),Math.max(56,h-102)/(Math.max(Math.abs(bb.y0),Math.abs(bb.y1))*2+25))
  z=clamp(targetK/(k/z),.7,6);ox=-(bb.x0+bb.x1)*.5;oy=0;draw(D)
 }
 function focus(id){
  const item=D.m.parts.find(p=>p.id===id)
  if(!item)return
  if(plane==='section'){A.cut(item.x);return}
  z=clamp(D.m.hull.len/(Math.max(item.l,item.w)*3.2+250),1.4,4)
  ox=-item.x;oy=plane==='side'?floorZ(D.m.hull,item.deck)+item.h/2-(D.m.hull.height*.5-D.m.hull.belly+38):-item.y
  draw(D)
 }
 el.addEventListener('wheel',e=>{e.preventDefault();zoom(Math.exp(clamp(-e.deltaY*.0014,-.33,.33)),e)},{passive:false})
 el.addEventListener('contextmenu',e=>e.preventDefault())
 el.addEventListener('pointerdown',e=>{
  if(e.button>2||!D||drag)return
  e.preventDefault()
  const handleNode=e.target.closest('[data-handle]'),handle=handleNode?.dataset.handle,id=handleNode?.dataset.grip||e.target.closest('[data-id]')?.dataset.id
  let type=e.button||A.hand()?'pan':A.measuring()?'measure':handle==='resize'?'resize':handle?'handle':id?'item':'pan'
  if(D.walk)type='pan'
  el.setPointerCapture(e.pointerId)
  const h=D.m.hull
  drag={type,x:e.clientX,y:e.clientY,u:ox,v:oy,id,handle,ptr:e.pointerId,moved:false,k,old:{...h},ctrl:e.shiftKey||e.ctrlKey}
  if(type==='measure'){measureDeck=D.deck;measurement=[world(e),world(e)];draw(D)}
  if(type==='resize'){drag.index=Number(handleNode.dataset.index);A.begin(id)}
  if(type==='item'){drag.slot=e.target.closest('[data-slot]')?.dataset.slot;A.pick(id,drag.ctrl);if(D.sel.has(id))A.begin(id)}
  if(type==='handle'&&handle!=='slice')A.beginHull()
  el.classList.add('moving')
 })
 el.addEventListener('pointermove',e=>{
  if(!drag||drag.ptr!==e.pointerId)return
  const dx=(e.clientX-drag.x)/drag.k,dy=(e.clientY-drag.y)/drag.k
  if(!drag.moved&&Math.hypot(dx,dy)*drag.k<2.5)return
  drag.moved=true
  if(drag.type==='pan'){ox=drag.u+dx;oy=drag.v+dy;draw(D)}
  if(drag.type==='measure'){
   let pt=world(e)
   if(e.shiftKey){let ax=Math.abs(dx)>Math.abs(dy)?1:0;pt[ax]=measurement[0][ax]}
   measurement[1]=pt;draw(D)
  }
  if(drag.type==='resize')A.resize(drag.index,dx,dy,e.altKey)
  if(drag.type==='item'&&D.sel.has(drag.id)){
   if(plane==='section')A.drag(0,dx,e.altKey)
   else A.drag(dx,plane==='plan'?dy:0,e.altKey)
  }
  if(drag.type==='handle'){
   const h=drag.old
   if(drag.handle==='slice')A.cut(world(e)[0])
   else{
    const changes={width:h.width+2*dx,height:h.height-dy,gap:h.gap-dy,nose:h.nose+2*dx/h.len,tail:h.tail-2*dx/h.len}
    A.adjustHull(drag.handle,changes[drag.handle])
   }
  }
 })
 function done(e){
  if(!drag)return
  const q=drag;drag=null
  el.classList.remove('moving')
  if(q.type==='item'||q.type==='resize'||q.type==='handle'&&q.handle!=='slice')A.end(q.moved,e.type==='pointercancel')
  if(q.type==='item'&&!q.moved&&!q.ctrl&&q.slot!==undefined&&e.type==='pointerup')A.pickSlot(q.id,+q.slot)
  if(q.type==='pan'&&!q.moved&&!D.walk){
   if(plane==='plan'||plane==='side')A.cut(world(e)[0])
   A.pick(null)
  }
 }
 el.addEventListener('pointerup',done);el.addEventListener('pointercancel',done);el.addEventListener('lostpointercapture',done)
 el.addEventListener('dblclick',e=>{let id=e.target.closest('[data-id]')?.dataset.id;if(id)focus(id);else reset()})
 new ResizeObserver(()=>draw(D)).observe(el)
 return {refresh:draw,holdZoom,clearMeasure(){measurement=null;draw(D)},zoom,reset,focus,at:world,scale:()=>z,getTarget:()=>[-ox,-oy]}
}

