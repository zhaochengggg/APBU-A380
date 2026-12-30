import * as M from 'cabinlab/model.js'
import {enginePorts} from 'cabinlab/geometry.js'
const {abs,max,min,hypot,atan2,PI,cos,sin}=Math
const deg=180/PI
const clamp=(x,a,b)=>max(a,min(b,x))
const zinc='#668593',gold='#f2b448',navy='#253d51',rim='#cedee2'

// Use the clear space between the SAME rows on both sides. This is a
// runtime adaptation only. No edits to the user's serialised draft.
export function addExits(m,requireFit){
 const h=m.hull
 const xs=[-h.len*.034,h.len*.089]
 let spans=[xs]
 for(const o of m.parts){
  if(o.deck!==0&&!M.opensAt(o,0))continue
  if(['tie','shelf','cargo','rack'].includes(o.type))continue
  const {x0,x1}=M.bounds(o)
  spans=spans.flatMap(([a,b])=>x0>=b||x1<=a?[[a,b]]:[[a,min(x0,b)],[max(a,x1),b]].filter(([l,r])=>r>l))
 }
 const best=spans.filter(([a,b])=>b-a>=74).map(([a,b])=>{
  const l=min(86,b-a-2),x=clamp(h.len*.0296,a+l/2+1,b-l/2-1)
  return {x,l,cost:abs(h.len*.0296-x)+2*(86-l)}
 }).sort((a,b)=>a.cost-b.cost)[0]
 requireFit(best,'主舱机翼上方需留出 74 cm 宽的横向过道，通往左右维修出口')
 const doors=[-1,1].map(s=>{
  const o={...M.obj('door',best.x,s*200,0,{id:s<0?'gameWingL':'gameWingR',name:'翼上出口',l:best.l,h:min(166,h.gap-h.slab-8)}),w:h.skin}
  o.y=M.doorY(h,o)
  return o
 })
 m.parts.push(...doors)
 return doors
}

// Read the skin actually emitted by the designer. Horizontal slices exclude
// the tail. The uppermost intersecting triangle sets the surface height.
function sampleWing(chunks,h){
 const bands=new Map()
 for(const {part,a}of chunks.values()){
  if(part!=='AMV')continue
  for(let i=0;i<a.length;i+=12){
   const [x,y,z,x1,y1,z1,x2,y2,z2]=a.slice(i,i+9)
   if(max(y,y1,y2)<h.width*.40||max(x,x1,x2)<-h.len*.34)continue
   const dx=x1-x,dy=y1-y,dz=z1-z,u=x2-x,v=y2-y,w=z2-z,det=dx*v-dy*u
   if(abs(det)<.0001)continue
   const face={x,y,z,dx,dy,dz,u,v,w,det,lo:min(x,x1,x2),hi:max(x,x1,x2)}
   for(let band=Math.floor(min(y,y1,y2)/40);band<=Math.floor(max(y,y1,y2)/40);band++){
    if(!bands.has(band))bands.set(band,[])
    bands.get(band).push(face)
   }
  }
 }
 return (a,b)=>{
  b=abs(b)
  let q=-Infinity
  for(const t of bands.get(Math.floor(b/40))||[]){
   if(a<t.lo||a>t.hi)continue
   let i=((a-t.x)*t.v-(b-t.y)*t.u)/t.det,j=((b-t.y)*t.dx-(a-t.x)*t.dy)/t.det
   if(i>=-1e-6&&j>=-1e-6&&i+j<=1.000001)q=max(q,t.z+i*t.dz+j*t.w)
  }
  return q
 }
}

export function serviceArea(ctx,chunks){
 const {plan:P,h,art:B,box,baseZ:Z,requireFit}=ctx
 const height=sampleWing(chunks,h)
 for(const d of P.doors){
  // Kinds 9/10 are the original sliding hatches. Additional cabin doors
  // use separate instances of those stations. Keep their full open stop
  // clear of both the sill and the starboard ladder.
  if(d.kind===9 || d.kind===10 || d.kind===0) {
   // Measured native plug travel is 15 cm. Increase only where a
   // curved door would cross the shell while sliding aft.
   let depth=15
   for(let row=0;row<=16;row++){
    const level=d.z-Z+d.h*row/16
    for(let col=0;col<=8;col++){
     const px=d.x+d.l*(col/8-.5)
     for(let u=0;u<=8;u++){
      depth=max(depth,h.skin+5+M.half(h,px-u*d.travel/8,level)-M.half(h,px,level))
     }
    }
   }
   d.plug=Math.ceil(depth)
   continue
  }
  if(d.kind!==8)continue
  // One through-handle just aft of the cut-out, normal to the actual skin.
  const handleX=d.x-d.l*.5-18,handleZ=d.h*.51
  const side=q=>M.half(h,handleX,d.z-Z+q)
  const slope=atan2(side(handleZ+9)-side(handleZ-9),18)
  d.bail=[handleX,d.s*side(handleZ),d.z+handleZ,-slope*deg]
  // Follow the cargo skin in four strips. Each box rotates with the
  // visual leaf, so a partially open ramp is a real sloping surface.
  const yy=z=>M.half(h,d.x,d.z-Z+z)-abs(d.y)
  d.ramp=[]
  for(let j=0;j<4;j++){
   const z0=d.h*j/4,z1=d.h*(j+1)/4,y0=yy(z0),y1=yy(z1)
   const lean=atan2(y1-y0,z1-z0),t=h.skin*cos(lean)
   d.ramp.push([d.s*((y0+y1)/2+cos(lean)*t/2),(z0+z1)/2-sin(lean)*t/2,
                d.s*lean*deg,t,hypot(y1-y0,z1-z0)+.6])
  }
  const a=79/deg
  d.lip=[d.pivot[1]+d.s*(cos(a)*yy(d.h)+sin(a)*d.h),
         d.z-sin(a)*yy(d.h)+cos(a)*d.h]
  requireFit(d.ramp.every(r=>abs(r[2]*d.s+79-90)<42)&&d.lip[1]>-141,'货舱门放下时斜率超出步行范围')
 }
 const scale=h.len/3960,root=h.width/2
 const wing=P.doors.find(o=>o.kind===10)
 const x=wing.x,y0=abs(wing.y)-6
 const yr=root+116*scale
 // The ramp follows the mesh. Keep the walkway clear even
 // when the wing root is one step lower than the cabin floor.
 const rampZ=height(x,yr)+2
 requireFit(Number.isFinite(rampZ),'机翼出口下方没有可通行的翼面')
 const end=max(yr,y0+1.3*abs(Z-rampZ))
 const crest=height(x,end)+2
 const w=wing.l-1,ang=atan2(crest-Z,end-y0),L=hypot(end-y0,crest-Z)
 const service={ex:x,front:root,engine:[],faults:[]}
 P.service=service
 const pods=service.pods=enginePorts(h,Z)
 requireFit(pods.length===4&&pods.every(p=>Number.isFinite(p.leading)&&p.radius>0),'发动机吊架和机翼不能对齐')
 // Both wings use the same AMV airfoil section. Follow its change in pitch
 // and dihedral. Reject any tile whose corners would extend into air.
 const dx=74*scale,dy=70*scale
 for(let j=0;j<24;j++){
  const y=root-4+j*dy+dy/2
  for(let i=-18;i<8;i++){
   const cx=(i+.5)*dx,q=height(cx,y)
   if(!Number.isFinite(q)||q<Z-103*scale)continue
   const [a,b,c,d]=[height(cx-dx*.48,y),height(cx+dx*.48,y),height(cx,y-dy*.48),height(cx,y+dy*.48)]
   if(![a,b,c,d].every(Number.isFinite)||max(a,b,c,d)-min(a,b,c,d)>44*scale)continue
   const pitch=atan2(b-a,dx*.96),slope=atan2(d-c,dy*.96)
   for(const sign of [-1,1])box('wing',cx,sign*y,q-2.1,dx/cos(pitch)+1.1,dy/cos(slope)+1.1,5,pitch*deg,0,-sign*slope*deg)
  }
 }
 for(const sign of [-1,1]){
  const ramp=(sx,f,o=0)=>[x+sx*w/2,sign*(y0+(end-y0)*f),Z+(crest-Z)*f+o]
  box('wingStep',x,sign*((y0+end)/2+2*sin(ang)),(Z+crest)/2-2*cos(ang),L+.7,w,4,ang*deg,sign*90)
  B.face(zinc,ramp(-1,0,.7),ramp(1,0,.7),ramp(1,1,.7),ramp(-1,1,.7))
  for(let line of [-1,1])B.beam(gold,ramp(line,0,1.5),ramp(line,1,1.5),1.55)
  for(let t=.11;t<1;t+=.16)B.beam(navy,ramp(-.92,t,1.1),ramp(.92,t,1.1),1)
  // A lit yellow grab bar at each wing hatch. The trigger is the original exit.
  for(let side of [-1,1]){
   const ax=x+side*(wing.l/2+3)
   B.beam(gold,[ax,sign*(M.half(h,ax,53)-h.skin-2),Z+53],[ax,sign*(M.half(h,ax,135)-h.skin-2),Z+135],2.4)
  }
  const side=sign>0?1:0
  const pod=pods[side],engineY=abs(pod.fan[1])
  // Attach the stock lever on the exposed top of the inner pylon.
  const engineX=pod.leading+pod.radius*.49
  const q=height(engineX,engineY)
  requireFit(q<=pod.bounds[2][1]+3&&q>=pod.bounds[2][0]&&engineX<pod.fan[0],'手摇杆需要安装在发动机吊架上')
  pod.approach=[pod.leading-60*scale,pod.fan[1]-sign*33*scale,height(pod.leading-60*scale,engineY-33*scale)]
  requireFit([q,crest].every(Number.isFinite),'发动机和维修点必须落在实际翼面上')
  service.engine[side]=[engineX,sign*engineY,q]
  // Stock slots 0..4 port / 5..9 starboard, inboard to outboard.
  // Use the same anchor for ice and oil. Oil originates 22 cm aft,
  // 2 cm higher in the game. Keep both over walkable surfaces.
  const span=abs(pods[side+2].fan[1])-root
  for(const [offset,fraction] of [[166,.133],[133,.286],[61,.56],[-103,.748],[-296,.96]]){
   const x=offset*scale,y=root+fraction*span
   const z=height(x,y),leakZ=height(x-22,y)
   requireFit([z,leakZ].every(Number.isFinite)&&abs(z-leakZ)<8,'结冰和漏油位置需要落在可维修的翼面上')
   service.faults.push([x,sign*y,max(z,leakZ-2)+4])
  }
 }
 // Outside ladder follows the starboard shell and ends beside the catwalk.
 // Store a separate path for the centre of the player's capsule.
 const ideal=clamp(x-205*scale,-129*scale,-67*scale)
 const panes=P.windows.filter(p=>p[3]===1).map(p=>p[0]).sort((a,b)=>a-b)
 const gaps=panes.slice(1).map((u,i)=>(u+panes[i])/2).filter(u=>abs(u-ideal)<65)
 const lx=gaps.sort((a,b)=>abs(a-ideal)-abs(b-ideal))[0]??ideal
 const foot=height(lx,root+54)
 requireFit(Number.isFinite(foot),'右翼登顶梯底部必须落在翼面上')
 // The demo has a 57 cm high rail along the aft edge of each work
 // area and a short angled return. Keep the rest of the wing exposed.
 // Sample the wing itself so the rail follows its pitch along the span.
 const aft=lx-48*scale
 const railEnd=root+388*scale
 for(const s of [-1,1]){
  let last
  for(let j=0;j<=11;j++){
   const x=aft+max(0,j-9)*47*scale
   const y=(root+6)+(railEnd-root-6)*min(9,j)/9+max(0,j-9)*50*scale
   const z=height(x,y)
   requireFit(Number.isFinite(z),'机翼后缘的维修护栏需要支撑')
   const pt=[x,s*y,z]
   const edge=(p,q)=>[p[0],p[1],p[2]+q]
   B.beam(navy,edge(pt,-2),edge(pt,55),2.1)
   if(last){
    const dx=x-last[0],dy=s*y-last[1],dz=z-last[2],len=hypot(dx,dy)
    const q=edge(pt,55)
    B.beam(gold,edge(last,55),q,2.3)
    B.beam(zinc,edge(last,26),edge(pt,26),1.45)
    B.beam(navy,edge(last,4),edge(pt,4),3.1)
    box('wingRail',(x+last[0])/2,(s*y+last[1])/2,(z+last[2])/2+28.5,
        hypot(len,dz)+1,5,57,atan2(dz,len)*deg,atan2(dy,dx)*deg)
   }
   last=pt
  }
 }
 const sect=M.section(h,lx)
 const path=[],rungs=[]
 const crown=sect.hi+Z
 let prev=-99
 for(let z=foot+12;z<crown-10;z+=2){
  const y=M.half(h,lx,z-Z)+7
  if(!rungs.length||hypot(z-prev,y-rungs.at(-1)[1])>=23){rungs.push([lx,y,z]);prev=z}
 }
 const shoulder=rungs.at(-1)[1]
 for(let y=shoulder-20;y>73;y-=20)rungs.push([lx,y,Z+M.arcHeight(sect,y)+7])
 rungs.push([lx,62,crown+8])
 const shift=(a,dx)=>[a[0]+dx,a[1],a[2]]
 for(const side of [-1,1])B.path(gold,rungs.map(p=>shift(p,side*20.5)),2.7)
 for(const p of rungs){
  B.beam(navy,shift(p,-20.5),shift(p,20.5),2.5)
  B.beam(zinc,shift(p,-14),shift(p,14),2.85)
 }
 // Stay outside the hull at shoulder and heel height during the transition.
 for(let z=foot+11;z<crown;z+=10){
  const y=max(...[0,20,45,70,95,111].map(d=>M.half(h,lx,z-Z+d)))
  if(z>crown-20)break
  path.push([lx,y+43,z])
 }
 path.push([lx,path.at(-1)[1]-10,crown+5],[lx,37,crown+5],[lx,0,crown+.4])
 service.ladder={x:lx,foot,top:crown,path,rungs}
 // The stock aircraft has a railed roof walk. Cover the approach as well
 // as the antenna, leaving exactly one break at the starboard ladder.
 const hatch=P.hatch
 const from=min(lx-72,hatch?hatch.x-hatch.l*.5-42:lx-142),to=P.radio[0]+99
 const floor=P.roofZ+.25
 for(const [a,b] of (hatch?[[from,hatch.x-hatch.l/2],[hatch.x+hatch.l/2,to]]:[[from,to]])){
  if(b<=a)continue
  B.box(zinc,(a+b)/2,0,floor-2,b-a,108,4)
  box('roofWalk',(a+b)/2,0,floor-2,b-a,108,4)
 }
 function guard(a,b){
  const length=hypot(b[0]-a[0],b[1]-a[1]),n=Math.ceil(length/105)
  if(length<2)return
  const at=(t,off)=>[a[0]+t*(b[0]-a[0]),a[1]+t*(b[1]-a[1]),floor+off]
  const angle=atan2(b[1]-a[1],b[0]-a[0])*deg
  box('guard',...at(.5,45),length,4,94,0,angle)
  B.beam(navy,at(0,6),at(1,6),3)
  B.beam(zinc,at(0,44),at(1,44),1.65)
  B.beam(gold,at(0,90),at(1,90),2.45)
  for(let i=0;i<=n;i++)B.beam(navy,at(i/n,-6),at(i/n,90),2.6)
 }
 guard([from,-55],[to,-55])
 guard([from,55],[lx-38,55]);guard([lx+38,55],[to,55])
 for(const x of [from,to])guard([x,-55],[x,55])
 // A visible pad and collision cover close the gap only at the lower threshold.
 for(let side of [-1,1])B.beam(gold,[lx+side*29,root+8,foot+8],[lx+side*29,root+71,foot+8],2)
 const y=root+42
 B.box(zinc,lx,y,foot+1,60,76,4)
 box('ladderFoot',lx,y,foot-1,63,80,8)
 if(P.hatch){
  const o=P.hatch
  o.rungs=[[o.x,o.y-28,o.q+10],[o.x,o.y-28,o.ht+7]]
  o.path=[[o.x,o.y,o.q],[o.x,o.y,o.ht+4],[o.x+o.l*.5+36,o.y,o.ht+2]]
 }
}
