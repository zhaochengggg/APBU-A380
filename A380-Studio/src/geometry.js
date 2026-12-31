// Render and export use the same local-space parts and analytic envelope.
import {isMount,layout,fit,load,cells} from './freight.js'
import * as T from 'three'
import {RoundedBoxGeometry} from 'three/addons/geometries/RoundedBoxGeometry.js'
import polygonClipping from 'polygon-clipping'
import AMV from './amv.json'
import {opensAt,doorFrame,doorPoint,hinge,section,spanAt,arcHeight,half,doorY,floorZ,steps,stairInfo,footprint,floorPolygon,cabinLimits,sides,deg,lerp,clamp,point,clearWidth} from './model.js'
const cream='#f2f4f2',pearl='#f6f6ed',navy='#233b52',glass='#153443',aqua='#38a5ad',steel='#93a9b5',gold='#efa948',white='#fafaf7'
const palette=new Map()
function col(s){if(!palette.has(s))palette.set(s,new T.Color(s));return palette.get(s)}
function shade(s,light){let c=col(s).clone().multiplyScalar(light);return '#'+c.getHexString()}
export const material=new T.MeshStandardMaterial({vertexColors:true,side:T.DoubleSide,metalness:.07,roughness:.72})
const bolt=new Map()
export class Shape{
 constructor(){this.p=[];this.c=[];this.n=[]}
 tri(color,a,b,c,na,nb,nc){
  const v=col(color)
  this.p.push(a[0],a[2],a[1],b[0],b[2],b[1],c[0],c[2],c[1])
  for(let i=0;i<3;i++)this.c.push(v.r,v.g,v.b)
  if(na)this.n.push(...na,...nb,...nc)
  else{
   let x1=b[0]-a[0],y1=b[2]-a[2],z1=b[1]-a[1],x2=c[0]-a[0],y2=c[2]-a[2],z2=c[1]-a[1]
   let x=y1*z2-z1*y2,y=z1*x2-x1*z2,z=x1*y2-y1*x2,d=Math.hypot(x,y,z)||1
   for(let j=0;j<3;j++)this.n.push(x/d,y/d,z/d)
  }
 }
 face(c,...p){for(let i=2;i<p.length;i++)this.tri(c,p[0],p[i-1],p[i])}
 box(c,x,y,z,a,b,h,r=0,tilt=0){
  if(Math.min(a,b,h)<.001)return
  if(r||tilt){
   const k=[a,b,h,r,tilt].join('/')
   if(!bolt.has(k)){
    if(bolt.size>100)bolt.clear()
    let g=new RoundedBoxGeometry(a,h,b,1,r||.01);if(tilt)g.rotateZ(tilt*deg)
    bolt.set(k,[g.attributes.position.array,g.attributes.normal.array])
   }
   const [p,n]=bolt.get(k),v=col(c)
   for(let j=0;j<p.length;j+=3){this.p.push(x+p[j],z+p[j+1],y+p[j+2]);this.n.push(n[j],n[j+1],n[j+2]);this.c.push(v.r,v.g,v.b)}
   return
  }
  let A=x-a/2,B=x+a/2,C=y-b/2,D=y+b/2,E=z-h/2,F=z+h/2
  let q=[[A,C,E],[A,D,E],[B,D,E],[B,C,E],[A,C,F],[A,D,F],[B,D,F],[B,C,F]]
  for(let ids of [[3,2,1,0],[4,5,6,7],[0,1,5,4],[1,2,6,5],[2,3,7,6],[3,0,4,7]])this.face(c,...ids.map(i=>q[i]))
 }
 beam(c,a,b,r=1,n=8){
  let u=new T.Vector3(...a),v=new T.Vector3(...b),d=v.clone().sub(u).normalize()
  if(d.lengthSq()<.5)return
  let e=new T.Vector3(0,0,1)
  if(Math.abs(d.z)>.94)e.set(1,0,0)
  e.cross(d).normalize().multiplyScalar(r)
  const f=d.clone().cross(e)
  function ring(o,i){
   const t=i*Math.PI*2/n
   return o.clone().addScaledVector(e,Math.cos(t)).addScaledVector(f,Math.sin(t)).toArray()
  }
  for(let i=0;i<n;i++){
   const p=ring(u,i),q=ring(u,i+1),w=ring(v,i+1),z=ring(v,i)
   this.face(c,p,q,w,z)
   this.tri(c,a,p,q);this.tri(c,b,z,w)
  }
 }
 path(c,path,r=1,n=6){path.slice(1).forEach((v,i)=>this.beam(c,path[i],v,r,n))}
 plate(c,poly,z,depth=2,edge=c){
  const q=poly.map(p=>[p[0],p[1],z]),w=q.map(([x,y,z])=>[x,y,z-depth])
  this.face(c,...q);this.face(c,...w.slice().reverse())
  q.forEach((a,i)=>this.face(edge,a,q[(i+1)%q.length],w[(i+1)%q.length],w[i]))
 }
 make(name,mat=material){
  const g=new T.BufferGeometry()
  for(const [s,a]of [['position',this.p],['color',this.c],['normal',this.n]])g.setAttribute(s,new T.Float32BufferAttribute(a,3))
  const m=new T.Mesh(g,mat);m.name=name;m.castShadow=m.receiveShadow=true
  return m
 }
}
export function dispose(o){
 o?.traverse?.(p=>{p.geometry?.dispose();if(p.material&&p.material!==material)p.material.dispose()})
 o?.removeFromParent()
}
export function component(o,h,open=false){
 const B=new Shape(),{l,w,h:t,type}=o
 let A=l/2,D=w/2
 const box=(...args)=>B.box(...args),beam=(...args)=>B.beam(...args)
 const upholstery=o.deck?'#36728a':'#245578',pillow=o.deck?'#ffcb73':'#87d9d0'
 if(type==='seat'){
  for(let s of sides){box(navy,-l*.055,s*w*.23,t*.15,l*.43,5,t*.28);box('#344d62',0,s*w*.23,t*.025,.74*l,9,.05*t,1)}
  box(navy,-l*.01,0,t*.30,l*.8,w*.92,t*.115,4)
  box(upholstery,l*.04,0,t*.396,l*.73,w*.81,t*.14,5)
  box('#d1dbe0',-l*.361,0,t*.637,l*.179,w*.84,t*.676,5,5)
  box(upholstery,-l*.285,0,t*.652,l*.19,w*.795,t*.685,6,5)
  box(pillow,-l*.245,0,t*.89,l*.18,w*.62,t*.17,4.5,5)
  box(white,-l*.455,0,t*.70,2,w*.62,t*.28,1,5)
  box(navy,-l*.474,0,t*.72,2,w*.48,t*.17,1,5)
  for(let s of sides){
   box(steel,-l*.16,s*w*.446,t*.434,l*.18,w*.075,t*.213,1)
   box(navy,l*.01,s*w*.446,t*.542,l*.64,w*.1,t*.064,2)
   box(s===1?'#ffac60':'#db7f48',l*.27,s*w*.446,t*.553,l*.095,w*.104,t*.05,1)
  }
 }else if(type==='bench'){
  box(navy,0,0,t*.208,l,w,t*.416,5)
  box('#6092a9',0,0,t*.42,l,w,.18*t,4)
  box('#27576e',0,w*.38,t*.72,l,w*.24,t*.56,5)
  for(let i of [-1,0,1])box('#92c8cb',l*i*.31,w*.27,t*.8,l*.285,w*.22,t*.28,4)
 }else if(type==='stair'){
  const table=steps(o),{n,rise}=stairInfo(o)
  for(const [i,S] of table.entries()){
   B.plate('#f1c185',S.poly,S.z,Math.min(4,rise*.38),'#b37643')
   if(o.sub!==2){
    let edge=(o.sub===1&&i>n/2)?1:3
    let p=S.poly[edge],q=S.poly[(edge+1)%S.poly.length]
    B.face('#b57e51',[...p,S.z-3],[...q,S.z-3],[...q,S.z-rise],[...p,S.z-rise])
    beam(cream,[...p,S.z+.45],[...q,S.z+.45],.7)
   }
  }
  function rail(path){
   for(const [i,p] of path.entries())if(i%2===0||i===path.length-1)beam(navy,p,[p[0],p[1],p[2]+69],1.6)
   B.path('#ec9d48',path.map(([a,b,c])=>[a,b,c+69]),2.4)
   B.path(steel,path.map(([a,b,c])=>[a,b,c+33]),1.15)
   B.path('#345365',path,3)
  }
  function line(x0,x1,y,z0,z1,k){rail(Array.from({length:k+1},(_,i)=>[lerp(x0,x1,i/k),y,lerp(z0,z1,i/k)]))}
  if(o.sub===0){
   for(const s of sides)line(-A,A,s*(D-3),3,t,n)
  }else if(o.sub===1){
   for(const [s,v]of [[-1,0],[1,1]]){
    for(let y of [s*(D-3),s*4])line(-A,A-D,y,v?t:2,t/2,n/2)
   }
   rail([[A-D,-D+3,t/2],[A-4,-D+3,t/2],[A-4,0,t/2],[A-4,D-3,t/2],[A-D,D-3,t/2]])
  }else{
   beam(navy,[0,0,0],[0,0,t+66],7,16)
   // Leave a clear opening on the two outermost treads at each entrance.
   const skip=Math.min(Math.floor((n-2)/2),Math.ceil(51/(2*(D-4)*Math.sin(165*deg/n))))
   const path=table.map(s=>[...s.hand,s.z])
   rail(path.slice(skip,n-skip+1))
  }
 }else if(type==='door'){
  const X=o.x,Y=o.y,Z=floorZ(h,o.deck),s=o.side
  const mapped=(x,z,dy=0)=>[x,s*(half(h,X+x,Z+z)+dy)-Y,z]
  const r=Math.min(10,A/4,t/8)
  const edge=(x,z,dx)=>mapped(x,z,dx)
  const frame=[]
  for(let i=0;i<=16;i++)frame.push(mapped(-A,t*i/16,.75))
  for(let i=1;i<=8;i++)frame.push(mapped(-A+l*i/8,t,.75))
  for(let i=1;i<=16;i++)frame.push(mapped(A,t*(1-i/16),.75))
  for(let i=1;i<=8;i++)frame.push(mapped(A-l*i/8,0,.75))
  B.path('#244054',frame,1.65)
  for(let i=1;i<frame.length;i++){
   const p=frame[i-1],q=frame[i]
   B.face('#9eafb6',p,q,[q[0],q[1]-s*h.skin,q[2]],[p[0],p[1]-s*h.skin,p[2]])
  }
  let body=new Shape()
  const pt=(u,v,offset=0)=>{let p=doorPoint(h,o,u,v,offset);return [p[0]-X,p[1]-Y,p[2]-Z]}
  for(let i=0;i<doorFrame.nu;i++)for(let j=0;j<doorFrame.nv;j++){
   let u=i/doorFrame.nu,v=(i+1)/doorFrame.nu,z=j/doorFrame.nv,z1=(j+1)/doorFrame.nv
   const window=o.deck!==2&&i>=3&&i<=4&&j>=10&&j<=12
   for(let [offset,color]of [[0,o.deck===2?(j===12?gold:'#345868'):window?glass:pearl],[-h.skin+.16,window?glass:'#e0e7eb']]){
    body.face(color,pt(u,z,offset),pt(v,z,offset),pt(v,z1,offset),pt(u,z1,offset))
   }
   for(let side of i===0?[u]:i===7?[v]:[]){
    body.face(steel,pt(side,z),pt(side,z1),pt(side,z1,-h.skin),pt(side,z,-h.skin))
   }
   for(let row of j===0?[z]:j===15?[z1]:[])body.face(steel,pt(u,row),pt(v,row),pt(v,row,-h.skin),pt(u,row,-h.skin))
  }
  for(let off of [2,-h.skin-2]){
   body.beam(o.deck===2?gold:'#d46c37',pt(.14,.5,off),pt(.38,.5,off),2.6)
   body.beam(navy,pt(.24,.89,off),pt(.76,.89,off),1.75)
  }
  const g=new T.Group(),frameObj=B.make('Door rim'),panel=body.make('Fitted door')
  let pivot=new T.Group(),a0=hinge(h,o),ax=[a0[0]-X,a0[1]-Y]
  pivot.position.set(ax[0],0,ax[1]);panel.position.copy(pivot.position).negate()
  pivot.add(panel);pivot.rotation.y=s*(open===true?doorFrame.maxAngle:(open||0))*deg;pivot.name='Hinge';g.add(frameObj,pivot)
  return placed(g,o,h)
 }else if(type==='wall'){
  box('#d2dfe2',0,0,t*.5,l,w,t,2)
  box('#46757e',0,0,t*.91,l+1,w+1,8)
 }else if(type==='wc'){
  const s=o.y>0?1:-1
  box('#e5e8e2',0,0,t/2,l,w,t,7)
  for(let d of sides){
   box('#becbca',d*(A+.3),0,t*.53,1,w*.78,t*.59)
   box('#6c86a1',d*(A+1),0,t*.70,1,w*.4,t*.14)
  }
  box('#91a6b1',0,-s*D,t*.475,l*.625,3,t*.94)
  box('#eff1ed',0,-s*(D+1.4),t*.47,l*.58,3,t*.91)
  box(navy,0,-s*(D+4),t*.669,31,3,19,2)
  box('#cf8431',l*.22,-s*(D+5),t*.486,5,6,14,1)
  box('#748fa6',0,0,t*.91,l+1,w+1,6)
 }else if(type==='rack'||type==='tools'||type==='galley'){
  const s=o.y>0?1:-1
  const kitchen=type==='galley',tools=type==='tools'
  let base=kitchen?'#477f83':tools?'#3c797b':'#40596b'
  for(let i of sides)box(base,i*(A-3),0,t/2,6,w,t,2)
  box(base,0,s*(D-2),t*.5,l,4,t)
  for(let r of [0,.5,1]){
   box(r===1?'#bacccc':base,0,0,3+r*(t-6),l,w,6,1.5)
   box(steel,0,-s*(D-1),6+r*(t-6),l,4,4)
  }
  for(let j of [0,1]){
   for(let i=-1;i<=1;i++){
    let a=l*.29*i,z=t*(.25+.5*j)
    if(kitchen||tools){
     box(kitchen?'#d8dedc':'#86adaa',a,0,z,l*.27,w*.96,t*.39,1.5)
     box(navy,a,-s*D,z+t*.09,l*.14,3,4)
     if(tools&&i===0){box('#ce6740',a,-s*(D+2),z,20,2,20);box('#ffe5bd',a,-s*(D+4),z,13,2,4);box('#ffe5bd',a,-s*(D+4),z,4,2,13)}
    }else{
     let shade=['#216c74','#c78342','#90aabb','#d79843','#5c8190','#374f6a'][i+1+j*3]
     box(shade,a,0,z,l*.256,w*.79,t*.36,5)
     box('#e6d6b2',a+l*.05,0,z,l*.023,w*.81,t*.37)
    }
   }
  }
 }else if(isMount(o)){
  const {pitch,cols,count,shelf}=layout(o)
  const frame='#405566',trim='#b0c6ca',edge='#f6ad43'
  if(shelf){
   for(const z of o.fittedShelf?[1.5,74,147.5]:[4,84,146]){
    box(frame,0,0,z,l,w,o.fittedShelf?3:z===146?6:8)
    for(const s of sides)box(trim,0,s*(D-1),z,l,1.9,3)
   }
   for(let i=0;i<=cols;i++)for(let s of sides){
    let x=clamp(-A+pitch*i,-A+2,A-2)
    box(frame,x,s*(D-3),74,4,6,148)
    for(let z of [14,94,137])box(edge,x,s*(D-3),z,4.2,6.2,5)
   }
   for(let i=0;i<cols;i++){
    const x=-A+pitch*(i+.5)
    for(let z of o.fittedShelf?[3,75.5]:[8,88]){
     box('#83989d',x,0,z-.35,pitch-7,w-10,.6)
     box('#78c9bc',x,D-1.1,z-4,23,2.2,3)
    }
   }
  }else{
   box('#4e656e',0,0,1.1,l,w,1.8)
   for(let i=0;i<count;i++){
    const {x,y}=fit(o,load(i))
    box('#718890',x,y,2.05,pitch-2,78,.25)
    for(let s of sides){
     box(edge,x+s*(pitch/2-2),y,2.4,1.3,78,.4)
     box(edge,x,y+s*38,2.4,pitch-3,1.3,.4)
     for(let q of sides){
      box('#304855',x+s*(pitch/2-7),y+q*33,2.6,9,6,.6)
      box('#a7bec5',x+s*(pitch/2-7),y+q*33,2.89,6,2,.2)
     }
    }
   }
  }
  for(const p of o.loads){
   const {x,y,z,l:dx,w:dy,h:dz}=fit(o,p),top=z+dz
   const boxColor=p.tall?'#cc8d50':'#487f9b',strap=p.tall?'#424955':'#efb351'
   box(boxColor,x,y,z+dz*.5,dx,dy,dz,3)
   for(let s of sides){
    const a=x+s*dx*.31
    box(strap,a,y,z+dz*.5+.4,5,dy+1.4,dz+1.3)
    for(let q of sides){
     box(frame,a,y+q*(dy*.5+.84),z+dz*.41,7,1.4,9)
     box(edge,a,y+q*(dy*.5+1.63),z+dz*.41,5,.7,3.6)
    }
    box('#f9f1da',x,y+s*(dy*.5+.2),z+dz*.66,21,1,13)
    for(let i=0;i<p.n;i++)box(frame,x+3.9*(i-(p.n-1)/2),y+s*(dy*.5+.78),z+dz*.66,2,.3,7)
   }
   box(strap,x,y,z+dz*.5+.5,dx+1,4,dz+1.5)
   box('#f4f2e7',x,y+dy*.23,top+.21,23,13,.4)
   for(let i=0;i<p.n;i++)box(navy,x+4.5*(i-(p.n-1)/2),y+dy*.23,top+.47,2.5,7,.18)
  }
 }else if(type==='cargo'){
  box('#c38e58',0,0,t*.5,l-1.4,w-1.4,t-1.4,2)
  for(let s of sides){
   box('#694a36',s*l*.32,0,t*.5,Math.min(5,l*.08),w,t)
   box('#8a603a',0,s*w*.32,t*.5,l,Math.min(4,w*.08),t-.3)
  }
  const code=o.name.match(/C(\d\d)$/)?.[1]
  if(code){
   const seg=['abcdef','bc','abged','abgcd','fgbc','afgcd','afgecd','abc','abcdefg','abcdfg']
   const bars={a:[0,1,1,.17],b:[.5,.5,.17,.92],c:[.5,-.5,.17,.92],d:[0,-1,1,.17],e:[-.5,-.5,.17,.92],f:[-.5,.5,.17,.92],g:[0,0,1,.17]}
   const size=Math.min(l/8,w/8,t/4)
   function tag(at){
    function stamp(c,x,y,a,b,z){
     B.face(c,...[[-1,-1],[1,-1],[1,1],[-1,1]].map(([i,j])=>at((x+i*a/2)*size,(y+j*b/2)*size,z)))
    }
    stamp(navy,0,0,3.35,2.88,.45)
    for(let k=0;k<2;k++)for(let key of seg[+code[k]]){
     const [x,y,a,b]=bars[key]
     stamp('#fff5cf',x+(k-.5)*1.44,y,a,b,.2)
    }
   }
   for(let s of sides){
    tag((a,b,z)=>[s*(A-z),-s*a,t*.55+b])
    tag((a,b,z)=>[s*a,s*(D-z),t*.55+b])
   }
   tag((a,b,z)=>[a,-b,t-z])
  }else box(white,0,0,t-.6,l*.26,w*.24,.9)
 }else if(type==='cart'){
  box('#a7bcc5',0,0,t*.55,l,w,t*.9,3)
  box('#335c6c',0,0,t*.96,l,w,t*.07,2)
  for(let s of sides)for(let y of sides)beam(navy,[s*l*.36,y*w*.35,7],[s*l*.36,y*w*.45,7],6)
 }else if(type==='hatch'){
  for(let s of sides)beam(navy,[-A+4,s*D*.78,0],[-A+4,s*D*.78,t+3],2.4)
  for(let i=14;i<t;i+=21)beam('#d69142',[-A+4,-D*.78,i],[-A+4,D*.78,i],2.4)
  function at(x,y){return [x,y,arcHeight(section(h,x+o.x),y+o.y)-h.gap+1]}
  for(let i=0;i<6;i++)for(let j=0;j<8;j++){
   let x=-A+l*i/6,y=-D+w*j/8
   B.face('#b1cbcf',at(x,y),at(x+l/6,y),at(x+l/6,y+w/8),at(x,y+w/8))
  }
  B.path('#355268',[at(-A,-D),at(A,-D),at(A,D),at(-A,D),at(-A,-D)],2)
  box(gold,7,0,t+4,24,5,6,2)
 }
 return placed(B.make(o.name),o,h)
}
function placed(g,o,h){
 g.name=o.name;g.position.set(o.x,floorZ(h,o.deck),o.y);g.rotation.y=-o.a*deg
 g.userData={id:o.id,part:o.type,deck:o.deck}
 if(isMount(o))g.userData.freight={cols:o.cols,ties:o.loads.map(p=>({...p,cells:cells(o,p)}))}
 return g
}


const order=a=>[...new Set(a.map(n=>Math.round(n*1e5)/1e5))].sort((x,y)=>x-y)
export function windows(h,doors){
 let out=[]
 const [lo,hi]=cabinLimits(h)
 for(let z of [0,h.gap]){
  let pitch=clamp(h.len*.0215,65,108)
  let n=Math.floor((hi-lo-90)/pitch)
  for(let i=0;i<n;i++){
   const x=(lo+hi)/2+(i-(n-1)/2)*pitch,a=clamp(pitch*.203,11,20),b=z+85
   if(doors.some(o=>Math.abs(o.x-x)<o.l/2+a+18&&Math.abs(floorZ(h,o.deck)-z)<10))continue
   if(half(h,x,b+55)<h.width*.26)continue
   out.push([x-a,x+a,b,b+49])
  }
 }
 return out
}
function pane(B,s,h,[u,v,a,b]){
 let r=Math.min(9,(v-u)*.3)
 const path=[]
 for(let [x,z,t] of [[v-r,b-r,0],[u+r,b-r,90],[u+r,a+r,180],[v-r,a+r,270]]){
  for(let i=0;i<=3;i++){
   let X=x+r*Math.cos((t+i*30)*deg),Z=z+r*Math.sin((t+i*30)*deg)
   path.push([X,s*half(h,X,Z),Z])
  }
 }
 path.push(path[0])
 const mid=[(u+v)/2,s*half(h,(u+v)/2,(a+b)/2),(a+b)/2]
 for(let i=0;i<path.length-1;i++){
  const p=path[i],q=path[i+1]
  B.face(i<7?'#345968':'#203c50',p,q,mid)
 }
 B.path('#bdcfd1',path,1.95,5)
 const corners=[[v,b],[u,b],[u,a],[v,a]]
 for(let j=0;j<4;j++)for(let i=4*j;i<4*j+3;i++){
  let [x,z]=corners[j]
  B.tri(cream,[x,s*half(h,x,z),z],path[i],path[i+1])
 }
}
// Past the last opening, rings can contract with the nose instead of
// collapsing fixed horizontal rows onto the centreline one by one.
export function noseStart(m){
 const h=m.hull
 return order([Math.max(h.nose*h.len/2,cabinLimits(h)[1]+42,
  ...m.parts.filter(o=>o.type==='door'||o.type==='hatch').map(o=>o.x+o.l/2))])[0]
}
// One set of boundaries for the fuselage, glass and game cockpit trim.
export function cockpitWindows(h,flightDeck=false){
 const scale=flightDeck?1:Math.min(1,(h.gap-h.slab)/212)
 const cab1=74*scale,cab2=Math.min(h.gap-h.slab-5,197*scale)
 const cockStart=Math.max(cabinLimits(h)[1]+42+20,h.nose*h.len/2)
 // The upper slab stops at .39 L. Beyond it the flight-deck liner can
 // rise to the windscreen header without cutting the passenger floor.
 const pilot=h.len*.414,rampStart=h.len*.39+6,rampEnd=h.len*.423
 const cuts=[.11,.235,.258,.382,.405,.631,.656,1]
 const front=lerp(cockStart,h.len/2,cuts[6])
 const lift=clamp(section(h,front+14).hi-cab2-5,0,58*scale)
 function rise(x){
  const t=clamp((x-rampStart)/(rampEnd-rampStart),0,1)
  return lift*t*t*(3-2*t)
 }
 return {cab1,cab2,cockStart,cuts,pilot,rise,front,post:5.5*scale}
}
function skin(m,s,cut,near,flightDeck=false){
 const h=m.hull,B=new Shape(),L=h.len/2,doors=m.parts.filter(o=>o.type==='door'&&o.side===s)
 const W=windows(h,doors)
 const D=doors.map(o=>[o.x-o.l/2,o.x+o.l/2,floorZ(h,o.deck),floorZ(h,o.deck)+o.h])
 const apertures=[...W,...D]
 const [left,right]=cabinLimits(h)
 const xleft=left-55,xright=right+42,top=h.height-h.belly
 const {cab1,cab2,cockStart,cuts,rise,front,post}=cockpitWindows(h,flightDeck)
 const lids=m.parts.filter(o=>o.type==='hatch')
 const X=order([...lids.flatMap(o=>[o.x-o.l/2,o.x+o.l/2]),...cuts.map(t=>lerp(cockStart,L,t)),...Array.from({length:63},(_,i)=>lerp(cockStart,L,1-(1-i/62)**1.5)),...Array.from({length:123},(_,i)=>L*(2*i/122-1)),...apertures.flatMap(p=>p.slice(0,2)),xleft,xright,
     ...[.97,.98,.99,.995,.999,.9998].flatMap(k=>[k*L,-k*L]),h.nose*L,-h.tail*L]).filter(x=>x>=-L&&x<=L)
 const start=noseStart(m),reference=section(h,start)
 const cutBottom=h.hold?-h.hold:0
 let Z=order([cutBottom,cab1,cab2,0,-6,-18,-24,-31,-35,-42,-66,-90,h.gap-12,h.gap,top,
  ...Array.from({length:41},(_,i)=>.5*h.height*(1-Math.cos(i*Math.PI/40))-h.belly),...apertures.flatMap(p=>p.slice(2))])
 // Reserve a ring vertex for the edge of the centre post. On the rest
 // of the fuselage this vertex coincides with the top seam.
 Z.push(top)
 function uv(x,z){
  const t=section(h,x),Z=clamp(z,t.lo,t.hi)
  return [x,s*spanAt(t,Z),Z]
 }
 // Store shared edge sections so the exterior follows the actual door outline.
 function ring(x){
  const q=section(h,x)
  const pts=Z.map((z,j)=>{
   let v=clamp(z,q.lo,q.hi)
   if(x>start&&reference.r>0)v=q.c+q.r*clamp((z-reference.c)/reference.r,-1,1)
   if(j===0)v=q.lo
   if(j===Z.length-1)v=q.hi
   return [x,s*spanAt(q,v),v]
  })
  const k=pts.length-2
  if(x>=front-1e-4 && q.hi>cab1-20){
   const y=Math.min(post,Math.abs(pts[k-1][1])*.85)
   pts[k]=[x,s*y,arcHeight(q,y)]
  }else pts[k]=pts[k+1]
  return pts
 }
 function normals(p){
  let [x,y,z]=p,q=section(h,x)
  if(x>=start){
   // Gradient of the moving superellipse. The same normal is used on
   // both sides of a paint boundary and across the glass centre seam.
   if(q.r<.001)return [s,0,0]
   const a=Math.abs(y)/q.w,b=(z-q.c)/q.r
   const lo=section(h,x-.01),hi=section(h,x+.01)
   const ny=a**1.23/q.w,nz=Math.sign(b)*Math.abs(b)**1.23/q.r
   const nx=-(ny*a*(hi.w-lo.w)+nz*(hi.c-lo.c+b*(hi.r-lo.r)))/.02
   const length=Math.hypot(nx,ny,nz)
   return [s*nx/length,s*nz/length,ny/length]
  }
  if(Math.abs(y)<.002){
   let dz=section(h,x+.13)[z>q.c?'hi':'lo']-section(h,x-.13)[z>q.c?'hi':'lo']
   let a=(z>=q.c?1:-1)*s,dx=-dz/.26,mag=Math.hypot(1,dx)
   return [a*dx/mag,a/mag,0]
  }
  let dx=s*(half(h,x-.14,z)-half(h,x+.14,z))/.28
  let dz=s*(half(h,x,z-.14)-half(h,x,z+.14))/.28,n=Math.hypot(dx,dz,1)
  return [dx/n,dz/n,1/n]
 }
 // Cut paint and window edges through the curved grid. Interpolate on
 // actual edges so both materials always share the same vertices.
 const bands=[-42,-35,-31,-24,-6,cab1,cab2]
 const edge=(level,x)=>level===cab2?cab2+rise(x):level
 function noseFace(points,glazed){
  const draw=(poly,windshield=false)=>{
   if(poly.length<3)return
   const z=poly.reduce((sum,p)=>sum+p[2],0)/poly.length
   const color=glazed&&windshield?'#2a495d':
    z< -42?'#234657':z<-35?'#39747c':z<-31?'#f4bd63':z<-24?white:z<-6?h.color:cream
   const n=poly.map(normals)
   for(let i=2;i<poly.length;i++)B.tri(color,poly[0],poly[i-1],poly[i],n[0],n[i-1],n[i])
  }
  for(const level of bands){
   // Mark the material at the cut. Re-evaluating a curved header on a
   // linearly interpolated vertex can glaze an entire face above it.
   if(!points.some(p=>p[2]<edge(level,p[0])))continue
   if(!points.some(p=>p[2]>edge(level,p[0])))return draw(points,level===cab2)
   const bottom=[],top=[]
   for(let j=0;j<points.length;j++){
    const a=points[j],b=points[(j+1)%points.length]
    const da=a[2]-edge(level,a[0]),db=b[2]-edge(level,b[0])
    if(da<=0)bottom.push(a)
    if(da>=0)top.push(a)
    if(da*db<0){
     const t=da/(da-db)
     const pt=[lerp(a[0],b[0],t),lerp(a[1],b[1],t),lerp(a[2],b[2],t)]
     bottom.push(pt);top.push(pt)
    }
   }
   draw(bottom,level===cab2);points=top
  }
  draw(points)
 }
 let prevN=ring(X[0]).map(normals)
 let r=ring(X[0])
 for(let i=1;i<X.length;i++){
  const a=X[i-1],b=X[i],x=(a+b)*.5,k=ring(b),N=k.map(normals)
  const hats=lids.filter(o=>Math.abs(x-o.x)<o.l/2&&o.y*s+o.w/2>0)
  let openings=apertures.filter(p=>p[0]<x&&x<p[1])
  let sideCut=cut&&near&&x>=xleft&&x<=xright
  for(let j=1;j<Z.length;j++){
   const z=(Z[j]+Z[j-1])/2
   const u=r[j-1],v=k[j-1],w=k[j],p=r[j]
   if(p[2]-u[2]+w[2]-v[2]<.0001)continue
   if(sideCut&&z>cutBottom-.00001)continue
   if(openings.some(q=>z>q[2]&&z<q[3]))continue
   if(a>=start){
    const t=(x-cockStart)/(L-cockStart)
    noseFace([u,v,w,p],j!==Z.length-1&&cuts.some((v,i)=>i%2===0&&t>v&&t<cuts[i+1]))
    continue
   }
   const value=(u[2]+v[2]+w[2]+p[2])/4
   let c=value< -42?'#234657':value<-35?'#39747c':value< -31?'#f4bd63':value< -24?white:value< -6?h.color:cream
   if(x<-.65*L&&value<Math.min(60,(-x/L-.65)*260)&&z>=-6)c=h.color
   if(cut&&!near&&x>xleft&&x<xright&&value>=cutBottom)c=pearl
   if(x>cockStart&&z>=cab1&&z<=cab2&&value>=cab1-.1){
    const q=(x-cockStart)/(L-cockStart)
    if(cuts.some((v,i)=>i%2===0&&q>v&&q<cuts[i+1]))c=z>(cab1+cab2)*.51?'#2a495d':'#183348'
   }
   if(hats.length&&z>section(h,x).c){
    let area=[[u,v,w,p]]
    function keep(face,y,greater){
     const rr=[]
     for(let j=0;j<face.length;j++){
      const a=face[j],b=face[(j+1)%face.length],i=a[1]-y,k=b[1]-y
      if(greater?i>=0:i<=0)rr.push(a)
      if(i*k<0){
       const X=lerp(a[0],b[0],i/(i-k))
       rr.push([X,y,arcHeight(section(h,X),y)])
      }
     }
     return rr
    }
    for(let o of hats)area=area.flatMap(q=>[keep(q,o.y-o.w/2,false),keep(q,o.y+o.w/2,true)]).filter(f=>f.length>=3)
    for(let f of area){
     for(let i=2;i<f.length;i++)B.tri(c,f[0],f[i-1],f[i],normals(f[0]),normals(f[i-1]),normals(f[i]))
    }
    continue
   }
   B.tri(c,u,v,w,prevN[j-1],N[j-1],N[j])
   B.tri(c,u,w,p,prevN[j-1],N[j],prevN[j])
  }
  r=k;prevN=N
 }
 for(let w of W)if(!cut||!near||w[0]<xleft||w[1]>xright)pane(B,s,h,w)
 if(cut&&near){
  let rim=X.filter(x=>x>=xleft&&x<=xright).map(x=>uv(x,cutBottom));B.path(navy,rim,2.5)
  for(let x of [xleft,xright]){
   let q=ring(x).filter(p=>p[2]>=cutBottom)
   B.path('#63838d',q,2.8)
  }
 }
 if(cut&&!near){
  let rim=X.filter(x=>x>=xleft&&x<=xright).map(x=>uv(x,top))
  B.path('#63888b',rim,2.4)
 }
 return B.make(s<0?'Left fuselage':'Right fuselage')
}
export function floors(m,d,{flightDeck=false}={}){
 const h=m.hull,poly=floorPolygon(h,d,16),z=floorZ(h,d)
 if(poly.length<3){const g=new T.Group();g.name=['Main floor','Upper floor','Cargo floor'][d];return g}
 const cuts=m.parts.filter(o=>opensAt(o,d)).map(o=>[footprint(o)])
 let islands
 try{islands=cuts.length?polygonClipping.difference([poly],...cuts):[[poly]]}catch{islands=[[poly]]}
 const B=new Shape()
 // Trim spans the hull thickness. No second inner wall is used.
 for(let side of sides){
  for(let j=0;j<poly.length/2-1;j++){
   let a=poly[j][0],b=poly[j+1][0],inset=(x)=>[x,side*(clearWidth(h,x,z)-.5),z-.08]
   if(a!==b)B.face('#7f9ca4',inset(a),inset(b),[b,side*half(h,b,z),z-.08],[a,side*half(h,a,z),z-.08])
  }
 }
 for(let [outer,...holes]of islands){
  const vec=poly=>poly.map(q=>new T.Vector2(...q))
  const o=vec(outer),hs=holes.map(vec),tri=T.ShapeUtils.triangulateShape(o,hs),p=[o,...hs].flat()
  const bottom=pt=>{
   const edge=clearWidth(h,pt.x,z-h.slab)
   return [pt.x,clamp(pt.y,-edge,edge),z-h.slab]
  }
  const at=(j,t)=>t<z?bottom(p[j]):[p[j].x,p[j].y,t]
  for(let f of tri){
   B.face(d===2?'#8499a9':d?'#bbcccc':'#b3c3c9',...f.map(i=>at(i,z)))
   B.face('#e2e7e2',...f.map(i=>at(i,z-h.slab)))
  }
  for(let loop of [o,...hs]){
   loop.forEach((a,i)=>{
    let b=loop[(i+1)%loop.length]
    B.face(loop===o?'#557681':'#ce8945',[a.x,a.y,z],[b.x,b.y,z],bottom(b),bottom(a))
    if(loop===o)B.beam(d?'#90b6b9':'#5e919a',[a.x,a.y,z],[b.x,b.y,z],2.0,4)
   })
  }
 }
 // Carpet and narrow edge stripes are physically clipped to the stair opening.
 const [l,r]=cabinLimits(h)
 for(const [a,b,c]of [[-49,49,'#5d7889'],[-53,-49,'#e9b466'],[49,53,'#e9b466']]){
  let ribbons=[]
  try{ribbons=polygonClipping.intersection(islands,[[[l,a],[r,a],[r,b],[l,b]]])}catch{}
  for(let [e,...q]of ribbons){
   let out=e.map(p=>new T.Vector2(...p)),gaps=q.map(r=>r.map(p=>new T.Vector2(...p)))
   let tri=T.ShapeUtils.triangulateShape(out,gaps),v=[out,...gaps].flat()
   for(let f of tri)B.face(d===2?(a===-49?'#3c5964':'#ffaf34'):c,...f.map(i=>[v[i].x,v[i].y,z+.4]))
  }
 }
 // A live flight deck supplies the working seats, controls and instruments.
 if(!d&&!flightDeck){
  const x=h.len*.346,{pilot}=cockpitWindows(h)
  B.box('#789099',x,0,94,12,93,188)
  for(let s of sides){
   B.box('#dee2d8',x,s*121,91,15,139,182,4)
   B.box('#25566b',x-9,s*121,145,4,138,28)
   B.box('#224556',pilot,s*60,42,52,46,84,4)
   B.box('#203844',pilot+102,s*60,75,62,105,92,8)
  }
 }
 return B.make(d===2?'Cargo floor':d?'Upper floor':'Main floor')
}
function projector(h,ref,flightDeck=false){
 const f=h.len/7059
 return (p,i)=>{
  let [y,x,down]=p
  if(ref)return [(x+3.014)*f*100,y*f*100,-down*f*100]
  let tail=i===5||i===16||i===17
  let scaleY=clamp(f,.44,1.05)*100,side=Math.sign(y),ax=Math.abs(y)
  let b=h.width/2*.89
  let sy=tail?y*scaleY:side*(b+(ax-3.93)*scaleY)
  let axially=(x+3.014)*100*f
  let z=tail?h.height*.42-h.belly-down*f*100:(-h.belly*.30-down*scaleY)
  if(i===5)z=h.height*.69-h.belly+(-down-5.1)*h.len*.01165
  if(i===16||i===17)z=section(h,-h.len*.425).c+(-down-3.05)*f*100
  if(!tail&&ax<8){
   let q=section(h,axially),rootZ=clamp(z,q.lo+16,q.hi-16),k=clamp(1-(ax-3.93)/4.07,0,1)
   z=lerp(z,rootZ,k)
   sy+=side*k*(spanAt(q,z)-b-1)
   if(flightDeck)sy=side*Math.max(Math.abs(sy),spanAt(q,z)+.05)
  }
  return [axially,sy,z]
 }
}
// Shared by the offline converter and the preview. Derive the real fan
// centres and pylon contact from AMV triangles, never from a cabin offset.
export function enginePorts(h,baseZ){
 const project=projector(h,false,true)
 const points=i=>AMV.g[i].flat().map(j=>project(AMV.v[j],i))
 const limits=v=>[0,1,2].map(k=>[Math.min(...v.map(p=>p[k])),Math.max(...v.map(p=>p[k]))])
 return [18,19,20,21].map(i=>{
  const f=limits(points(i)),bounds=limits(points(i-17))
  const [x,y,z]=f.map(([a,b])=>(a+b)/2)
  const radius=(f[1][1]-f[1][0])/2
  let leading=-Infinity
  for(const face of AMV.g[26]){
   const v=face.map(j=>project(AMV.v[j],26))
   for(let j=0;j<v.length;j++){
    const [a,b]=v[j],[u,w]=v[(j+1)%v.length]
    if(b===w||Math.min(b,w)>y||Math.max(b,w)<y)continue
    leading=Math.max(leading,a+(y-b)*(u-a)/(w-b))
   }
  }
  bounds[2]=bounds[2].map(t=>t+baseZ)
  return {fan:[x,y,z+baseZ],radius,bounds,leading}
 })
}
function appendages(h,ref=false,keep=0,showWings=true,flightDeck=false,runningFans=false){
 const B=new Shape(),f=h.len/7059
 const transform=projector(h,ref,flightDeck)
 for(let i=0;i<AMV.g.length;i++){
  if(i===0&&!ref||i===26&&ref||runningFans&&i>=22&&i<=25)continue
  let fin=i===5,tail=fin||i===16||i===17
  if(!ref&&!showWings&&!tail)continue
  for(let ids of AMV.g[i]){
   let face=ids.map(k=>AMV.v[k])
   let x=0,y=0,z=0
   for(let v of face){y+=v[0];x+=v[1];z+=v[2]}
   y/=face.length;x/=face.length;z/=face.length
   if(!ref&&!tail&&keep&&y*keep<0)continue
   const outer=Math.abs(y)>20,q=x+(outer?8.05:0)
   let color=cream
   if(i===0)color=z>1?'#c2cfd4':cream
   else if(fin)color=h.color
   else if(tail)color='#cbd6dc'
   else if(i===26||i===10||i===11)color=Math.abs(y)>38.4?h.color:Math.abs(y)>35?'#5d838c':z>.95?'#9eb5bf':'#d6e2e6'
   else if(i>=1&&i<=4)color=q>8.2?steel:q>7.55?navy:q<4?'#4a6979':h.color
   else if(i>=18&&i<=21)color='#243646'
   else if(i>=22)color='#9bbac0'
   else color='#718a95'
   let pts=face.map(p=>transform(p,i))
   if(!ref&&tail){
    const gap=([x,y,z])=>fin?z-section(h,x).hi:Math.abs(y)-half(h,x,z)
    // Subdivide the lower root, then fit each intersection to the actual envelope.
    function clipTri(t,depth){
     let gs=t.map(gap)
     if(gs.every(n=>n< -8))return
     if(depth>0&&Math.min(...gs)<65){
      const [a,b,c]=t,mid=(u,v)=>u.map((e,j)=>(e+v[j])*.5)
      let d=mid(a,b),e=mid(b,c),f=mid(c,a)
      for(let face of [[a,d,f],[b,e,d],[c,f,e],[d,e,f]])clipTri(face,depth-1)
      return
     }
     const p=[]
     for(let j=0;j<3;j++){
      const a=t[j],b=t[(j+1)%3],s=gs[j]+1,w=gs[(j+1)%3]+1
      if(s>=0)p.push(a)
      if(s*w<0){
       let lo=0,hi=1,point
       for(let q=0;q<11;q++){
        let r=(lo+hi)/2
        point=a.map((v,k)=>lerp(v,b[k],r))
        if(s*(gap(point)+1)>0)lo=r;else hi=r
       }
       p.push(point)
      }
     }
     if(p.length>=3)B.face(color,...p)
    }
    clipTri(pts,3)
   }else if(flightDeck&&!ref&&!tail&&pts.some(([x,y,z])=>Math.abs(y)<half(h,x,z)+12)){
    // Only refine the chord where a long root triangle crosses the curved shell.
    const fit=([x,y,z])=>[x,Math.sign(y)*Math.max(Math.abs(y),half(h,x,z)+.16),z]
    const root=(a,b,c,depth)=>{
     let v=[a,b,c],split=-1,worst=.08,where
     if(depth<6)for(let j=0;j<3;j++){
      let p=v[j],q=v[(j+1)%3],m=p.map((k,i)=>(k+q[i])/2)
      let chord=half(h,m[0],m[2])+.12-Math.abs(m[1])
      if(chord>worst){worst=chord;split=j;where=fit(m)}
     }
     if(split<0){B.tri(color,a,b,c);return}
     const d=v[split],e=v[(split+1)%3],f=v[(split+2)%3]
     root(d,where,f,depth+1);root(where,e,f,depth+1)
    }
    root(...pts.map(fit),0)
   }else B.face(ref?(fin?'#9aaab2':color):color,...pts)
  }
 }
 if(!ref){
  const P=(v)=>transform(v,5)
  for(const s of sides){
   if(Math.abs(h.len)<1)break
   for(const [c,t]of [[gold,0],['#e5eee7',.97]]){
    let q=[[-37.12,11.4+t],[-31.28-.93*t,11.4+t],[-32.35-.93*t,12.08+t],[-37.38,12.08+t]]
    B.face(c,...q.map(([x,z])=>P([s*.53,x,-z])))
   }
   if(runningFans||!showWings||keep&&s*keep<0)continue
   for(let i of (s===1?[19,21]:[18,20])){
    const pts=AMV.g[i].flat().map(j=>AMV.v[j]),aa=[0,1,2].map(j=>pts.map(t=>t[j]))
    let [y,x,z]=aa.map(a=>(Math.min(...a)+Math.max(...a))*.5)
    const circle=(t,r)=>transform([y+Math.cos(t)*r,x+.06,z+Math.sin(t)*r],i)
    for(let j=0;j<18;j++){
     let t=j*Math.PI/9
     B.face('#708999',circle(t,.25),circle(t+.23,1.39),circle(t+.37,1.39),circle(t+.16,.25))
    }
    B.beam('#acbcc4',circle(0,0),transform([y,x+.40,z],i),12,12)
   }
  }
 }
 return B.make(ref?'A380 reference | amvlab':'A380 appendages | amvlab')
}
export function aircraftBody(m,opt={}){
 const {mode='cut',near=1,wings=true,deck=0}=opt,h=m.hull
 const body=new T.Group();body.name='Airframe'
 if(mode==='ref'){body.add(appendages(h,true));return body}
 if(mode!=='bare'){
  for(const s of sides)body.add(skin(m,s,mode==='cut',near===s,opt.flightDeck))
  body.add(appendages(h,false,mode==='cut'?-near:0,mode==='inside'?false:wings,opt.flightDeck,opt.runningFans))
 }
 body.add(floors(m,0,opt),floors(m,1));if(h.hold)body.add(floors(m,2))
 return body
}
export function partVisible(o,opt){
 if(opt.mode==='ref')return false
 if(opt.mode==='cut'&&o.type==='door'&&o.side===opt.near)return false
 return true
}
export function buildExport(m){
 const group=new T.Group()
 group.name='CabinLab | A380'
 group.userData={model:'AMV A380 adapted CC BY 4.0',author:'amvlab',source:'https://github.com/amvlab/aircraft-models',license:'https://creativecommons.org/licenses/by/4.0/',draft:true}
 group.add(aircraftBody(m,{mode:'outer'}))
 for(let o of m.parts)group.add(component(o,m.hull,false))
 group.scale.setScalar(.01)
 group.updateMatrixWorld(true)
 return group
}


// Orthographic projections come from the very same scaled vertices as the GLB.
let lastOutline=null
export function outlinesFor(h){
 const sig=[h.len,h.width,h.height,h.belly,h.tail,h.nose].join('/')
 if(lastOutline?.sig===sig)return lastOutline
 const map=projector(h,false),top=[],side=[]
 function combine(verts,dest,b){
  const faces=[]
  for(let v of verts){
   let p=v.map(q=>[rnd2(q[0]),rnd2(b?q[1]:-q[2])])
   if(Math.abs((p[1][1]-p[0][1])*(p[2][0]-p[0][0])-(p[1][0]-p[0][0])*(p[2][1]-p[0][1]))<.01)continue
   faces.push([p])
  }
  if(!faces.length)return
  try{
   let shapes=polygonClipping.union(...faces)
   for(let [p] of shapes)if(p.length>=4)dest.push(p)
  }catch{
   // If two projected triangles coincide to roundoff, retain all filled facets.
   for(let [p]of faces)dest.push(p)
  }
 }
 function rnd2(x){return Math.round(x*100)/100}
 const mapped=i=>AMV.g[i].map(face=>face.map(j=>map(AMV.v[j],i)))
 const airfoil=mapped(26)
 for(let s of sides){
  combine(airfoil.filter(f=>f[0][1]*s>0),top,true)
  combine(mapped(s>0?17:16),top,true)
 }
 combine(mapped(5),side,false)
 combine(mapped(16),side,false)
 return lastOutline={sig,top,side}
}

