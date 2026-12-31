import * as M from 'cabinlab/model.js'
import {Shape} from 'cabinlab/geometry.js'
const {min,max,abs,hypot,cos,sin,PI}=Math, D=PI/180
function sorted(a){return [...new Set(a.map(t=>Math.round(t*1e4)/1e4))].sort((a,b)=>a-b)}
function subtract(a,lo,hi){return a.flatMap(([u,v])=>hi<=u||lo>=v?[[u,v]]:[[u,min(lo,v)],[max(hi,u),v]].filter(p=>p[1]-p[0]>.1))}
function divide(x,y,s){
 const n=max(1,Math.ceil((y-x)/s))
 return Array.from({length:n+1},(_,j)=>x+(y-x)*j/n)
}
export function buildPhysics(c){
 const {h,m,plan,baseZ,z,list,art,noseStart,meshObject}=c
 const frontWalls=new Shape()
 function box(k,x,y,b,l,w,t,pitch=0,yaw=0,roll=0){
  if(min(l,w,t)<.09)return
  const a=[k,x,y,b,l,w,t,pitch,yaw,roll]
  plan.boxes.push(a);return a
 }
 c.box=box
 let lids=list('hatch')
 for(const d of [0,1,2]){
  const poly=M.floorPolygon(h,d,16),bounds=M.bounds(poly),q=z(d),open=list('stair').filter(o=>M.opensAt(o,d)).map(p=>M.footprint(p))
  const slices=[bounds.x0,bounds.x1,-h.len*h.tail/2,h.len*h.nose/2]
  for(let [x,y] of poly)if(x< -h.len*h.tail/2||x>h.len*h.nose/2)slices.push(x)
  for(const pp of open){
   slices.push(...pp.map(p=>p[0]))
   if(pp.length===4 && Math.abs(pp[1][0]-pp[0][0])>.1 && Math.abs(pp[1][1]-pp[0][1])>.1){
    const bb=M.bounds(pp);slices.push(...divide(bb.x0,bb.x1,5))
   }
  }
  const xs=sorted(slices.filter(x=>x>=bounds.x0&&x<=bounds.x1))
  // Each strip shares the rendered polygon and every aperture, including the circular stair.
  for(let j=1;j<xs.length;j++){
   const x0=xs[j-1],x1=xs[j],x=(x0+x1)/2
   const lim=M.cutLine(poly,x)
   if(!lim)continue
   let ranges=[lim]
   for(const pp of open){
    const hole=M.cutLine(pp,x)
    if(hole)ranges=subtract(ranges,...hole)
   }
   for(const [a,b] of ranges)box('deck'+d,x,(a+b)/2,q-h.slab/2,x1-x0,b-a,h.slab)
  }
 }
 // Tangential panels follow the same envelope; the door hole is removed at
 // every height, including the outward curve of the lower cargo port.
 let left=-h.len*.328,right=h.len*.35
 const door=list('door')
 const ends=[min(left,...list('stair').map(o=>M.bounds(o).x0-64)),right]
 for(let d of [0,1,2]){
  const q=M.floorZ(h,d),ceil=d===0?h.gap-h.slab:d===2?-h.slab:h.height*.5-h.belly
  let a=ends[0],b=d===2?min(h.len*.367,h.len*.39-12):d===1?min(h.len*.36,h.len*.39-12):h.len*.429
  if(d===2)a=max(a,M.bounds(M.floorPolygon(h,2,16)).x0+22)
  if(d===1)a=min(a,...lids.map(o=>o.x-o.l/2-36))
  const upper=d===1
  const top=upper?max(q+90,min(q+160,h.height-h.belly-120)):ceil
  let lo=upper?q-h.slab*.5:q
  let doors=door.filter(o=>o.deck===d)
  const edges=sorted([a,b,noseStart,...doors.flatMap(o=>[o.x-o.l/2,o.x+o.l/2]),...lids.flatMap(o=>[o.x-o.l/2,o.x+o.l/2]),
   ...divide(a,-h.len*h.tail/2,48),...divide(h.len*h.nose/2,b,48)].filter(t=>t>=a&&t<=b))
  for(let j=1;j<edges.length;j++){
   let u=edges[j-1],v=edges[j],x=(u+v)/2
   if(x>=noseStart)continue
   const s=M.section(h,x)
   let last=min(top,s.hi-1)
   for(const sign of [-1,1]){
    let opening=doors.find(o=>o.side===sign&&abs(o.x-x)<o.l/2)
    let start=opening?q+opening.h:lo
    const ys=divide(start,last,upper?42:65)
    if(start<last)for(let i=1;i<ys.length;i++){
     let low=ys[i-1],high=ys[i],y0=sign*M.half(h,x,low),y1=sign*M.half(h,x,high)
     box('skin'+d,x,(y0+y1)/2-sign*2.5,baseZ+(low+high)/2,v-u,6,hypot(high-low,y1-y0)+.9,0,0,Math.atan2(y1-y0,high-low)/D)
    }
   }
   if(upper){
    let ymax=M.spanAt(s,last)
    const hatches=lids.filter(o=>abs(o.x-x)<o.l/2)
    const roof=sorted([...divide(-ymax,0,38),...divide(0,ymax,38),...hatches.flatMap(o=>[o.y-o.w/2,o.y+o.w/2])])
    for(let j=1;j<roof.length;j++){
     const y1=roof[j-1],y2=roof[j],y=(y1+y2)/2
     if(hatches.some(o=>abs(o.y-y)<o.w/2))continue
     const a=M.arcHeight(s,y1),b=M.arcHeight(s,y2)
     box('crown',x,y,baseZ+(a+b)/2-2.3,v-u,hypot(y2-y1,b-a)+.25,5,0,0,-Math.atan2(b-a,y2-y1)/D)
    }
   }
  }
  // End walls close the short taper where a standing capsule cannot turn.
  for(let [i,x] of [a,b].entries()){
   let t=upper?M.section(h,x).hi-q:ceil-q
   if(d===0&&i)continue // Actual forward shell is cooked by attach.lua.
   const n=14
   if(!i)box('end'+d,x,0,z(d)+t/2,5,min(2*M.section(h,x).w,h.width),t)
   for(let k=0;k<n;k++){
    const pt=(s,r)=>[x,s*max(0,M.half(h,x,q+r*t)-.7),z(d)+r*t]
    let r=k/n,v=(k+1)/n
    // The upper and cargo partitions taper. A full-width rectangle
    // extends outside the nose, especially above the upper windows.
    const wall=i?frontWalls:art
    wall.face(k===1?'#396879':k===2?'#ddac5e':d===2?'#5e7580':'#d9e1e2',pt(-1,r),pt(1,r),pt(1,v),pt(-1,v))
   }
  }
  plan.hull.push([a,b,z(d),lastFinite(upper?baseZ+h.height-h.belly:baseZ+ceil)])
 }
 meshObject(frontWalls.make('Front walls'),'FrontWalls',[0,0,0])
 function lastFinite(x){return Number.isFinite(x)?x:0}
 for(const o of list('stair')){
  const q=z(o.deck),A=o.l/2,B=o.w/2,n=M.stairInfo(o).n
  const loc=(x,y)=>M.point(o,x,y)
  function slope(x0,x1,y,w,z0,z1){
   const p=Math.atan2(z1-z0,x1-x0)
   const t=4,v=(x1+x0)/2+t/2*sin(p),b=q+(z1+z0)/2-t/2*cos(p)
   box('ramp'+o.deck,...loc(v,y),b,hypot(x1-x0,z1-z0),w,t,p/D,o.a)
   for(let s of [-1,1]){
    const h=55
    box('rail',...loc((x0+x1)/2,y+s*(w*.5-1.5)),q+(z1+z0)*.5+h*.5,hypot(x1-x0,z1-z0)-5,3.5,h*cos(p),p/D,o.a)
   }
  }
  if(!o.sub){
   slope(-A,A,0,o.w,0,o.h)
  }else if(o.sub===1){
   slope(-A,A-B,-B/2,B,0,o.h/2)
   slope(-A,A-B,B/2,B,o.h,o.h/2)
   box('turn',...loc(A-B/2,0),q+o.h/2-2,B,o.w,4,0,o.a)
   box('rail',...loc(A-2,0),q+o.h/2+33,4,o.w,66,0,o.a)
   for(const s of [-1,1])box('rail',...loc(A-B/2,s*(B-2)),q+o.h/2+33,B,4,66,0,o.a)
  }else{
   const r=B-4,da=M.SPIRAL.turn/n
   box('pole',o.x,o.y,q+o.h*.5+32,12,12,o.h+64)
   for(let j=0;j<n;j++){
    const th=M.SPIRAL.start+(j+.5)*da,ang=o.a+th/D,rise=o.h/n,zz=q+(j+1)*rise
    for(let a=8;a<r;a+=17){
     let b=min(r,a+17),t=(a+b)/2
     box('spiral',...loc(t*cos(th),t*sin(th)),zz-1.8,b-a+1,2*t*Math.tan(da/2)+.8,3.6,0,ang)
    }
    if(j>=2&&j<n-2)box('rail',...loc(r*cos(th),r*sin(th)),zz+31,3,2*r*Math.tan(da/2),63,0,ang)
   }
  }
 }
 // Leave the mouths open. A single solid box makes a loose suitcase
 // collide with empty air before it can reach either shelf.
 for(const o of list('shelf')){
  const {l,w,a}=o,q=z(o.deck)
  for(const b of [1.5,74,147.5])box('rackTray',o.x,o.y,q+b,l,w,3,0,a)
  const cols=Math.max(1,Math.round(l/84))
  for(let j=0;j<=cols;j++)for(const side of [-1,1]){
   const u=max(-l/2+2,min(l/2-2,-l/2+l*j/cols))
   box('rackPost',...M.point(o,u,side*(w/2-3)),q+74,4,6,148,0,a)
  }
 }
 for(const o of m.parts)if(['bench','wall'].includes(o.type))box(o.type,o.x,o.y,z(o.deck)+o.h/2,o.l,o.w,o.h,0,o.a)
}
