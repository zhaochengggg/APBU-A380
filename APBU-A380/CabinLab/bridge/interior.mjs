import * as M from 'cabinlab/model.js'
import {Shape,cockpitWindows} from 'cabinlab/geometry.js'
const {cos,sin,abs,min,max,PI,sqrt}=Math
export function interior(c){
 const {m,h,plan:P,list,z,baseZ:Z,art:B,box,meshObject,requireFit}=c
 const pearl='#e5ebe5',edge='#385769',brass='#f0aa40',mint='#386c74',gray='#a8babb',navy='#23384b'
 function panel(tag,color,x,y,q,l,w,t){
  B.box(color,x,y,q,l,w,t)
  box(tag,x,y,q,l,w,t)
 }
 function wallEnd(x,y,q,height,sign,clr){
  for(let j=0;j<16;j++){
   let a=j/16*height,b=(j+1)/16*height
   let u=sign*(M.half(h,x,q+a-Z)-.9),v=sign*(M.half(h,x,q+b-Z)-.9)
   B.face(clr,[x,y,q+a],[x,u,q+a],[x,v,q+b],[x,y,q+b])
  }
 }
 P.wcs=[]
 for(const [i,o] of list('wc').entries()){
  const s=o.y>=0?1:-1,q=z(o.deck),x=o.x,y=o.y-s*o.w/2,A=o.l/2
  const top=o.deck?min(193,M.ceilZ(h,o.deck,x,y)-h.gap):h.gap-h.slab
  const toHull=(xx,t)=>s*(M.half(h,xx,q+t-Z)-.9)
  requireFit(o.l>128 && top>177,'洗手间需留出可开门的正面和站立空间')
  // The curved outer fuselage is the back wall. No rear box or sealed gap.
  const H=min(199,top-5),L=min(109,o.l-26),hinge=x-L*.5*s
  for(const t of [-1,1]){
   const u=x+t*A
   const depth=abs(toHull(u,50)-y)
   wallEnd(u,y,q,top,s,pearl)
   B.box(edge,u,y,q+top/2,5,7,top-.25)
   for(let j=0;j<7;j++){
    let height=top/7,a=j*height
    const b=toHull(u,a+height/2)
    box('lavend',u,(y+b)/2,q+a+height/2,5,abs(b-y),height)
   }
   panel('lavface',pearl,x+t*(A+L/2)/2,y,q+top/2,A-L/2,5,top-.4)
   B.box(mint,x+t*(A+L/2)/2,y-s*3.45,q+151,A-L/2-4,1,23)
   B.box(navy,x+t*(L/2+1.3),y-s*1.1,q+H*.5,2.1,6.6,H-.8)
   B.box(edge,u,y+s*depth*.5,q+4,7,depth,8)
  }
  panel('lavhead',pearl,x,y,q+(H+top)/2,L,5,top-H)
  B.box(mint,x,y-s*3,q+(H+top)/2,2*A,1.2,top-H)
  // Small illuminated lavatory pictogram & keep-clear sill.
  const mark=x+s*(A-12)
  B.box(navy,mark,y-s*4.9,q+151,19,1.4,24)
  // The stock lavatory uses a button fixed to the jamb on both sides.
  const keyX=hinge+s*(L+11.5)
  for(const face of [-1,1]){
   B.box(navy,keyX,y+face*3.8,q+103,16,3,24)
   B.box('#61cccb',keyX,y+face*6,q+103,10.5,2.1,10.5)
   B.box(pearl,keyX,y+face*7.5,q+103,6,.9,1.1)
  }
  for(let k of [-4,4]){
   B.box(pearl,mark+k,y-s*6.5,q+157,4,1,4)
   B.box(pearl,mark+k,y-s*6.5,q+149,4.8,1,9)
   for(let u of [-1.3,1.3])B.box(pearl,mark+k+u,y-s*6.5,q+143,1.5,1,5)
  }
  B.box(brass,x,y,q+.8,L,4,1)
  const rear=s*min(abs(toHull(x,48))-48,abs(y)+164)
  for(let j=0;j<9;j++){
   let a=j/9,b=(j+1)/9
   const corner=(f,k)=>{let xx=x+(f-.5)*o.l;return [xx,k?toHull(xx,0):y,q+.6]}
   B.face(j%2?'#8fabb0':'#a3bec2',corner(a,0),corner(b,0),corner(b,1),corner(a,1))
  }
  // Basin is at the back, clear of the native door's swing.
  const sink=x+s*(A-24),sinkY=rear-s*4
  panel('basin',mint,sink,sinkY,q+39,42,51,78)
  B.box(pearl,sink,sinkY,q+81,46,55,7,2)
  B.box('#91a9af',sink,sinkY,q+85,32,38,2,1)
  B.beam(gray,[sink,sinkY+s*21,q+85],[sink,sinkY+s*21,q+99],2)
  B.beam(gray,[sink,sinkY+s*21,q+99],[sink,sinkY+s*8,q+99],2)
  B.box(edge,sink+s*20,sinkY,q+133,3,50,62)
  B.box('#8ebdce',sink+s*18,sinkY,q+133,2,44,56)
  P.wcs.push({x:hinge,y,q,s,keyX,sz:H/200,l:L,pan:[x-s*31,rear,q]})
  P.lights.push([x,y+s*63,q+top-12,5200,199])
 }
 const tools=list('tools')[0]
 if(tools){
  const s=tools.y<0?-1:1,q=z(tools.deck),x=tools.x,y=tools.y
  // Native closet origins form a 242 cm wide group. Keep the returned tool slot identities.
  const scale=Math.max(.66,Math.min(1,(tools.l-12)/220))
  const W=tools.l,dep=tools.w
  P.tools={x,y,q,s,scale};P.toolDepth=dep
  for(const k of [-1,1])panel('locker',edge,x+k*(W-3)/2,y,q+97,3,dep,194)
  for(let l of [1,48,99,152,195]){
   panel('shelf',mint,x,y,q+l,W,dep,3)
   B.box(l===195?brass:gray,x,y-s*dep/2,q+l,W,2,3.1)
  }
  panel('locker',navy,x,y+s*(dep/2-1),q+97,W,3,194)
 }
 // Let the working appliances face the aisle. Keep the counter and boarding vestibule separate.
 const galley=list('galley')[0]
 if(galley){
  const s=galley.y>0?1:-1,q=z(galley.deck)
  const x=galley.x,y=galley.y,w=max(60,galley.w)
  P.galley={x,y,q,s}
  panel('galley',mint,x-4,y,q+45,125,w,90)
  B.box(pearl,x-4,y,q+92,126,w+2,6)
  for(let i=0;i<3;i++){
   B.box('#e2e3d9',x-45+i*41,y-s*w/2,q+45,38,1.5,75)
   B.box(edge,x-45+i*41,y-s*(w/2+1),q+68,19,2,4)
  }
  B.box(edge,x-4,y+s*w/2,q+89,126,4,179)
  B.box(brass,x-4,y+s*w/2,q+175,126,7,4)
 }
 const windows=cockpitWindows(h,true),{pilot}=windows
 // Keep the chair, yoke and panel in their native relative positions.
 // Only the two seated views use the higher eye reference.
 P.pilot={x:pilot,dx:pilot-1153,eyeLift:24}
 for(const s of [-1,1]){
  const xx=h.len*.346
  const hh=h.gap-h.slab,w=M.half(h,xx,0)
  panel('flight',pearl,xx,s*(w+56)/2,Z+hh/2,9,w-56,hh)
  B.box(mint,xx-5,s*(w+56)/2,Z+147,3,w-56,27)
  B.box(navy,xx,s*56,Z+hh/2,12,5,hh)
 }
 flightDeck(c,windows)
 cockpitFrames(c,h.len*.346+4,windows)
 const desk=h.len*.346
 B.box('#274352',desk,0,Z+h.gap-h.slab-8,11,115,16)
 for(let i=0;i<3;i++)B.box('#f1bd58',desk-7,0,Z+h.gap-h.slab-5-i*4,42-8*i,2,1.7)
 // Trolley bay and small service alcoves. Keep a clear crossing in front of the stair.
 P.dock=[P.entry.x-163,-221,Z]
 P.grill=[P.entry.x-250,211,Z]
 P.fuse=[(P.wcs[0]?.x??-500)-39,159,Z+120]
 for(const o of list('hatch')){
  const q=z(1),x=o.x,y=o.y,ht=M.arcHeight(M.section(h,x),y)+Z
  const L=o.l,W=o.w
  const lid=new Shape()
  lid.box('#a7c6ca',0,0,-2,L-1,W-1,4)
  for(let s of [-1,1]){
   lid.box(brass,0,s*(W/2-3),.2,L,4,.6)
   lid.box(edge,s*(L/2-3),0,.2,4,W,.6)
   let a=x+s*(L/2-3),b=y-28
   B.beam(navy,[a,b,q],[a,b,ht+15],1.6)
   B.beam(edge,[a,b,ht+15],[a,b,ht+22],1.9)
  }
  for(let v=q+18;v<ht;v+=22)B.beam(brass,[x-L/2+3,y-28,v],[x+L/2-3,y-28,v],1.8)
  for(let s of [-1,1])B.box(brass,x,y+s*(W*.5+3),q+1,L,5,2)
  if(!P.hatch){
   P.hatch={x,y,q,ht,l:L,w:W}
   meshObject(lid.make('Hatch cover'),'HatchCover',[x,y,ht+.2])
  }else meshObject(lid.make('Hatch'),'Fitments',[x,y,ht])
 }
 // Low grip strips on the crown, no shell extension. The antenna is a real station.
 const rx=Math.min(h.len*.09,270)
 P.radio=[rx,0,P.roofZ]
 if(P.hatch){
  const lid=P.hatch
  for(let x=lid.x+lid.l*.5+6;x<=rx+57;x+=12){
   const t=M.arcHeight(M.section(h,x),0)+Z
   B.box('#608592',x,0,t+.5,10,62,1.3)
   for(const s of [-1,1])B.box(brass,x,s*32,t+.2,10,3,1.5)
  }
 }
 for(let d of [0,1,2]){
  const [a,b]=P.hull[d],t=d===2?h.hold-h.slab:d===1?180:h.gap-h.slab
  const n=Math.ceil((b-a)/262)
  for(let j=0;j<n;j++){
   const x=a+(j+.5)*(b-a)/n
   let high=min(t,M.ceilZ(h,d,x,0)-M.floorZ(h,d))
   P.lights.push([x,0,z(d)+high-22,d===2?17800:15500,425])
   if(d===0 && !list('stair').some(o=>!o.deck&&abs(o.x-x)<o.l/2+70)){
    // The last strip sits on the flat entry ceiling, aft of the riser.
    const cockpit=x>desk
    const cx=cockpit?(desk+h.len*.39)/2:x,cz=cockpit?t-5:t
    for(let s of [-1,1]){
     B.box(edge,cx,s*75,z(d)+cz-1,115,9,2)
     B.box('#fbfff0',cx,s*75,z(d)+cz-2.2,108,6,1)
    }
   }
  }
 }
 // Wheels sit at the apron datum and retract with the native gear state.
 const gear=new Shape()
 for(let [x,y,n] of [[h.len*.304,0,1],[-h.len*.013,-137,2],[-h.len*.013,137,2],[-h.len*.047,-197,2],[-h.len*.047,197,2]]){
  const l=-160,r=26,up=Z+M.section(h,x).c-(M.arcHeight(M.section(h,x),y)-M.section(h,x).c)
  gear.beam('#798e9a',[x,y,l+r],[x,y,up+4],9,10)
  gear.beam(gray,[x-36,y,up+1],[x,y,l+r+12],4)
  for(let j=0;j<n;j++)for(let k of [-1,1]){
   const a=x+57*(j-(n-1)/2),b=y+12*k
   gear.beam('#22323e',[a,b-9,l+r],[a,b+9,l+r],r,18)
   gear.beam(gray,[a,b-10,l+r],[a,b+10,l+r],r*.58,12)
   gear.beam(navy,[a,b-11,l+r],[a,b+11,l+r],r*.23,8)
  }
  gear.beam(edge,[x-32,y,l+r],[x+32,y,l+r],6)
 }
 meshObject(gear.make('Undercarriage'),'Gear',[0,0,0])
}

// Both the solid headliner and the trim end where the curved nose
// crosses the requested height on the centreline.
function noseEnd(h,x0,z){
 let a=x0,b=h.len/2
 for(let k=0;k<32;k++){
  const x=(a+b)/2
  if(M.section(h,x).hi>z)a=x
  else b=x
 }
 return a
}

// The native panel includes the side desks, overhead controls and both
// instrument clusters. Fit only the reveal between their backs and the
// windshield, leaving the original faces and seat triggers unobstructed.
function flightDeck({h,box,meshObject,baseZ:Z,requireFit},{pilot,cab1:sill,cab2:head,rise,front:glassStart}){
 const B=new Shape()
 const aft=h.len*.346+4,front=pilot+116
 const slate='#2f4a60',pad='#243949',trim='#537283',lining='#e2e8e6'
 const span=(x,z)=>M.half(h,x,z)
 const point=(x,y,z)=>[x,y,Z+z]
 requireFit(span(front,sill)>206&&head>176,'原版驾驶台需要足够的侧窗宽度和顶板净高')
 // The solid is behind the yokes and below the compass and radar.
 box('dash',pilot+108,0,Z+40,42,278,80)
 const ceiling=h.gap-h.slab
 for(const side of [-1,1]){
  // Extend the side desks behind their stock edging. Return the inner
  // wall to the floor so that there is no pocket beside the consoles.
  const ledge=(x,off)=>point(x,side*(off===0?200:off===1?min(212,span(x,72)-2):span(x,72)-.45),off===0?58:72)
  for(let j=0;j<16;j++){
   const a=aft+(front-aft)*j/16,b=aft+(front-aft)*(j+1)/16
   for(let k=0;k<2;k++)B.face(k?slate:trim,ledge(a,k),ledge(b,k),ledge(b,k+1),ledge(a,k+1))
   B.face(pad,point(a,side*200,0),point(b,side*200,0),ledge(b,0),ledge(a,0))
   B.beam(trim,ledge(a,1),ledge(b,1),1.25,6)
  }
  box('sill',(aft+front)/2,side*205,Z+29,front-aft,10,58)
 }
 // Fill the curved nose in transverse strips. Width goes to zero at
 // the window lip. Keep the rear edge inside the stock panel shell.
 function cap(x0,lip,height,color,sections=[]){
  const a=noseEnd(h,x0,lip),end=a-1
  const at=(x,u)=>{
   const taper=max(0,min(1,(end-x)/max(1,end-front)))
   const edge=height(x,span(x,lip),taper)
   const y=u*max(0,span(x,edge)-1)
   return point(x,y,height(x,abs(y),taper))
  }
  const xs=Array.from({length:41},(_,i)=>x0+(end-x0)*sin(PI*i/80))
  xs.push(a,...sections.filter(x=>x>x0&&x<end))
  xs.sort((a,b)=>a-b)
  // Shared vertex normals keep the curved liner and glare shield smooth
  // at grazing angles. One-sided differences at the two rails.
  let previous
  function row(x){
   const points=Array.from({length:49},(_,i)=>at(x,(i-24)/24))
   return points.map(([x,y,z],i)=>{
    const a=points[max(0,i-1)],b=points[min(48,i+1)]
    const dy=(b[2]-a[2])/max(.01,b[1]-a[1])
    const l=max(x0,x-4),r=min(end+1,x+4)
    const sample=t=>height(t,abs(y),max(0,min(1,(end-t)/max(1,end-front))))
    const dx=(sample(r)-sample(l))/(r-l)
    const size=Math.hypot(dx,dy,1)
    return {p:points[i],n:[dx/size,-1/size,dy/size]}
   })
  }
  for(const x of xs){
   const next=row(x)
   if(previous)for(let i=1;i<next.length;i++){
    const a=previous[i-1],b=next[i-1],c=next[i],d=previous[i]
    B.tri(color,a.p,b.p,c.p,a.n,b.n,c.n)
    B.tri(color,a.p,c.p,d.p,a.n,c.n,d.n)
   }
   previous=next
  }
  return u=>at(x0,u)
 }
 const back=cap(front,72,(x,y,t)=>{
  const damp=min(1,max(0,(span(x,72)-y)/42))
  const center=max(0,1-(y/163)**2)
  const crown=18+30*center
  return 72+damp*t*crown
 },pad)
 for(let j=-24;j<24;j++){
  const a=back(j/24),b=back((j+1)/24)
  const foot=p=>point(front,p[1]*(span(front,0)-1)/span(front,72),0)
  B.face(slate,a,b,foot(b),foot(a))
 }
 // The native overhead, two visors and grab handles are all part of
 // SM_Cockpit_Panel. Shape the headliner to their measured mounting
 // planes, then return it to the header beyond the visor hinges.
 const lip=head+rise(glassStart)+1,flat=ceiling-5
 const clamp01=t=>min(1,max(0,t))
 function liner(x,y){
  const roof=M.lerp(flat,lip,rise(x)/max(1,rise(glassStart)))
  const u=x-pilot
  if(u< -90||u>124||y>138)return roof
  const grip=217+2*clamp01(-u/25)
  const brow=M.lerp(grip,236.6-.245*max(0,u),clamp01((44-y)/13))
  const surround=M.lerp(brow,roof,clamp01((u-52)/31))
  // The CRT sits on the centreline above the post. Its bracket is
  // higher than the visor shelf, clear of both pilots' sight lines.
  const mount=253+max(0,abs(u-98)-8)*.75+max(0,y-15)
  return M.lerp(min(roof,surround,mount),roof,clamp01((y-102)/36))
 }
 cap(aft,lip,liner,lining,[-90,-40,-26,0,32,49,52,66,83,90,106,124].map(u=>pilot+u))
 meshObject(B.make('Windshield surround'),'Coaming',[0,0,0])
}

// The panes are part of the existing glass draw. Add only the inside
// reveal, from the glass seat through the gasket to the moulded liner.
// No separate glass, physics mesh or extra silhouette outside the hull.
function cockpitFrames({h,meshObject,baseZ:Z},aft,{cockStart,cuts,cab1,cab2,rise,front,post}){
 const xs=cuts.map(t=>M.lerp(cockStart,h.len/2,t))
 const B=new Shape(),seal='#182a35',shadow='#2f4a60',metal='#829ba5'
 const pearl='#d2dfe1',edge='#afc3c9',light='#e6efed',trim='#537283'
 const low=cab1-2.35,high=h.gap-h.slab-4
 const margin=min(5.65,(xs[2]-xs[1])*.44)
 const depth=min(12,max(8.5,h.skin+2))
 const posts=10,stop=(xs[5]+xs[6])/2
 for(const side of [-1,1]){
  const at=(x,z,d)=>{
   z+=rise(x)*min(1,max(0,(z-low)/(high-low)))
   return [x,side*(M.half(h,x,z)-d),Z+z]
  }
  // The side console and overhead trim absorb the two short returns.
  // The leading pair tapers into the first windshield pillar.
  const wall=(x,d)=>Array.from({length:posts+1},(_,i)=>at(x,M.lerp(low,high,i/posts),d))
  function panel(a,b,color){
   for(let j=0;j<posts;j++)B.face(color,a[j],b[j],b[j+1],a[j+1])
  }
  const band=(x,x1,d,d1,color)=>panel(wall(x,d),wall(x1,d1),color)
  let last=aft+.3
  const seam=xs[0]-margin-13
  band(last,last+3,depth+3,depth+3,shadow)
  band(last+3,last+6,depth+3,depth,edge)
  band(last+6,seam,depth,depth,pearl)
  band(seam,seam+1.4,depth,depth-.7,trim)
  band(seam+1.4,seam+2.3,depth-.7,depth,metal)
  last=seam+2.3
  for(let i=0;i<6;i+=2){
   const a=xs[i],b=xs[i+1]
   const start=a-margin,end=b+margin
   if(i===0)band(last,start,depth,depth,pearl)
   else{
    const w=(start-last)*.30
    band(last,last+w,depth,depth-.7,metal)
    band(last+w,start-w,depth-.7,depth-.7,shadow)
    band(start-w,start,depth-.7,depth,metal)
   }
   last=end
   // Use the same perimeter samples through every bevel. Matching the
   // vertical steps to the posts prevents cracks even after cm rounding.
   let previous
   function ring(color,spread,d,rect=false){
    const L=a-spread,R=b+spread
    const H=rect?high:cab2+spread,T=rect?low:cab1-spread*.29
    const rad=rect?0:min(10,(b-a)*.135)+spread
    const next=[]
    for(let k=0;k<4;k++){
     const x=k===0||k===3?R-rad:L+rad,z=k<2?H-rad:T+rad
     for(let j=0;j<=5;j++){
      const angle=(k+j/5)*PI*.5
      next.push(at(x+rad*cos(angle),z+rad*sin(angle),d))
     }
     const n=k%2?posts:9
     for(let j=1;j<n;j++){
      const u=j/n
      if(k%2)next.push(at(k===1?L:R,M.lerp(T+rad,H-rad,k===1?1-u:u),d))
      else next.push(at(M.lerp(L+rad,R-rad,k===0?1-u:u),k===0?H:T,d))
     }
    }
    if(previous)for(let j=0;j<next.length;j++){
     const k=(j+1)%next.length
     B.face(color,previous[j],previous[k],next[k],next[j])
    }
    previous=next
   }
   ring(null,margin*.65,1)
   ring(seal,-1.1,1.45)
   ring(seal,-1.25,3.1)
   ring(metal,-.25,3.85)
   ring(shadow,.1,4.3)
   ring(trim,margin*.42,depth*.80)
   ring(edge,margin*.65,depth*.96)
   ring(light,margin*.78,depth+.45)
   ring(metal,margin*.90,depth)
   ring(pearl,margin,depth,true)
  }
  band(last,stop,depth,depth-1,metal)
  band(stop,stop+margin*.46,depth-1,1.4,shadow)
  // Recessed fasteners on the wide trailing jamb; nothing interactive.
  for(const z of [cab1+12,(cab1+cab2)/2,cab2-12]){
   const x=xs[0]-margin-5.4
   B.beam(trim,at(x,z,depth-.3),at(x,z,depth+.25),1.14,10)
   B.beam(edge,at(x,z,depth+.18),at(x,z,depth+.45),.74,6)
  }
 }
 meshObject(B.make('Cockpit window liners'),'CockpitSides',[0,0,0])

 // Both front panes share the curved sill and the raised header.
 // Carry the jambs onto the two existing side returns at exactly stop.
 const W=new Shape(),head=cab2+rise(front)
 function ribbon(a,b,color){
  if(a)for(let i=1;i<a.length;i++)W.face(color,a[i-1],a[i],b[i],b[i-1])
  return b
 }
 // At the side return, depth runs in Y. Turn it into -X through
 // the centre so neither the sill nor the header collapses at y=0.
 for(const side of [-1,1]){
  let prev
  function frame(color,spread,d,top,bottom,finish=false){
   const x0=finish?stop:xs[6]-spread
   const r=finish?0:10+spread
   const path=[]
   function run(z,reverse){
    const nose=noseEnd(h,xs[6],z)
    for(let j=0;j<=20;j++){
     const t=(reverse?20-j:j)/20,n=1-t*t
     const x=M.lerp(x0+r,nose,n)
     const len=d*(1+.40*n)/Math.hypot(n,t)
     path.push([x-len*n,side*(t?M.half(h,x,z)-len*t:0),Z+z])
    }
   }
   function point(x,z){path.push([x,side*(M.half(h,x,z)-d),Z+z])}
   run(top,false)
   for(let j=1;j<=5;j++){
    const a=j*PI/10
    point(x0+r*(1-sin(a)),top-r*(1-cos(a)))
   }
   for(let j=1;j<=posts;j++)point(x0,M.lerp(top-r,bottom+r,j/posts))
   for(let j=1;j<5;j++){
    const a=j*PI/10
    point(x0+r*(1-cos(a)),bottom+r*(1-sin(a)))
   }
   run(bottom,true)
   prev=ribbon(prev,path,color)
  }
  frame(null,3.5,1.1,head+1.4,cab1-1.5)
  frame(seal,-1.3,1.55,head-2.5,cab1+1.4)
  frame(seal,-1.5,3.4,head-2.8,cab1+1.5)
  frame(metal,-.45,4.2,head-1.98,cab1+.8)
  frame(shadow,.1,5,head-1.7,cab1+.6)
  frame(trim,margin*.42,depth*.80,head-1.35,cab1-.2)
  frame(edge,margin*.65,depth*.96,head-.8,cab1-.8)
  frame(light,margin*.78,depth+.45,head-.4,cab1-1.2)
  frame(metal,margin*.9,depth,head+.2,cab1-1.65)
  frame(pearl,margin,depth-1,high+rise(stop),low,true)
 }
 // The centre mullion follows the nose rake at constant lateral width.
 // Its exterior is the solid strip between the two actual glass edges.
 for(const side of [-1,1]){
  let last
  function strip(color,y,d){
   const path=[]
   for(let j=0;j<=28;j++){
    const z=M.lerp(low,head+2,j/28)
    let a=front,b=h.len/2
    for(let i=0;i<24;i++){
     const x=(a+b)/2
     if(M.half(h,x,z)>y)a=x
     else b=x
    }
    path.push([a-d,side*y,Z+z])
   }
   last=ribbon(last,path,color)
  }
  strip(null,post-1,1)
  strip(seal,post+1.3,1.4)
  strip(seal,post+1.4,3)
  strip(metal,post+.65,4)
  strip(shadow,post+.15,7.5)
  strip(trim,post-.55,depth-.6)
  strip(edge,post-1.4,depth)
  strip(pearl,0,depth)
 }
 meshObject(W.make('Windscreen surround'),'WindshieldFrame',[0,0,0])
}
