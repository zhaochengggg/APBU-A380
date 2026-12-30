import * as M from 'cabinlab/model.js'
const {abs,max,min,round,hypot,ceil,floor,sin,cos}=Math
// Route over a capsule-inflated grid at build time. Keep the entrance and each
// change of level explicit so the obstruction-free run never cuts a stair corner.
export function routes({m,h,plan:P,requireFit,z,report}){
 const door=P.entry,st=P.stairs[P.main-1]
 const inc=10
 function map(d){
  const plane={...m,parts:m.parts.filter(o=>!['rack','tools','galley','wc','cargo','hatch'].includes(o.type))}
  let shapes=M.solidSet(plane,d)
  function obstacle(x,y,l,w,a=0){
   const o={x,y,l,w,a,id:'_runtime'}
   shapes.push({o,b:M.bounds(o),poly:M.footprint(o)})
  }
  for(let b of P.boxes){
   if(!['flight','locker','lavend','lavface','galley','pole','basin'].includes(b[0]))continue
   if(b[3]+b[6]/2>z(d)+3 && b[3]-b[6]/2<z(d)+124)obstacle(b[1],b[2],b[4],b[5],b[8])
  }
  if(d===0){
   obstacle(...P.dock.slice(0,2),60,94)
   obstacle(...P.grill.slice(0,2),70,91)
   obstacle(P.entry.x-373,-172,55,54)
  }
  if(d===1 && P.galley)obstacle(P.galley.x-103,P.galley.y,69,67)
  const step=inc,x0=floor(-h.len*.34/step)*step,y0=floor(-h.width/2/step)*step,nx=2+ceil(-2*x0/step),ny=2+ceil(-2*y0/step)
  const cost=new Float64Array(nx*ny),dist=new Float64Array(nx*ny),prev=new Int32Array(nx*ny)
  const coord=i=>[x0+i%nx*step,y0+floor(i/nx)*step],id=(x,y)=>round((x-x0)/step)+nx*round((y-y0)/step)
  for(let i=0;i<cost.length;i++){
   const [x,y]=coord(i)
   if(!M.walkable(m,d,x,y,shapes,null,25))continue
   cost[i]=M.walkable(m,d,x,y,shapes,null,35)?1:M.walkable(m,d,x,y,shapes,null,30)?1.14:2.25
  }
  function anchor(u,v,range){
   let best=-1,score=1e6
   for(let i=0;i<cost.length;i++){
    if(!cost[i])continue
    let [x,y]=coord(i),r=hypot(x-u,y-v)
    let q=r+cost[i]*3
    if(r<=range&&q<score){best=i;score=q}
   }
   return best
  }
  function from(x,y){
   const root=anchor(x,y,55); requireFit(root>=0,'无法抵达楼梯口或登机门')
   dist.fill(Infinity);prev.fill(-1);dist[root]=0
   const q=[root],seen=new Set(q)
   while(q.length){
    let i=q.pop();seen.delete(i)
    let [x,y]=coord(i)
    for(let u of [-1,0,1])for(let v of [-1,0,1]){
     let j=i+u+v*nx
     if(!cost[j]||!cost[i+u]||!cost[i+v*nx])continue
     let sc=dist[i]+(u&&v?1.414:1)*cost[j]
     if(sc<dist[j]-.0001){
      prev[j]=i;dist[j]=sc
      if(!seen.has(j)){q.unshift(j);seen.add(j)}
     }
    }
   }
   return function(to,range=32){
    let goal=-1,best=Infinity
    for(const [px,py,pre=0] of to){
     const i=anchor(px,py,range)
     if(i<0||!Number.isFinite(dist[i]))continue
     const [x,y]=coord(i),sc=dist[i]+pre+hypot(px-x,py-y)*.16
     if(sc<best){best=sc;goal=i}
    }
    if(goal===-1)return null
    const pts=[]
    for(let u=goal;u>=0;u=prev[u])pts.push(coord(u))
    pts.reverse()
    function clear(a,b){
     const dx=b[0]-a[0],dy=b[1]-a[1],n=ceil(hypot(dx,dy)/5)
     for(let i=1;i<n;i++){
      let x=a[0]+dx*i/n,y=a[1]+dy*i/n
      if(!M.walkable(m,d,x,y,shapes,null,27))return false
     }
     return true
    }
    const out=[pts[0]];let t=0
    while(t<pts.length-1){
     let n=pts.length-1
     while(n>t+1&&!clear(pts[t],pts[n]))n--
     out.push(pts[n]);t=n
    }
    return out.map(([x,y])=>[x,y,z(d)+67,13])
   }
  }
  return from
 }
 let low=map(0)(door.x,door.y+56)
 let upper=map(1)(...st.ends[1])
 let toMain=low([st.ends[0]],47)
 requireFit(toMain,'主舱入口无法通向楼梯')
 P.routes=[]
 const rise=st.trace.filter((p,j,a)=>j===0||j===a.length-1||st.sub===2&&j%2===0||st.sub===1&&abs(j-a.length/2)<1.5)
 const steps=[]
 for(const [x,y,q] of rise){
  const prev=steps.at(-1)
  if(prev){
   const n=ceil(hypot(x-prev[0],y-prev[1])/94)
   for(let j=1;j<n;j++)steps.push([prev[0]+(x-prev[0])*j/n,prev[1]+(y-prev[1])*j/n,prev[2]+(q+68-prev[2])*j/n,15,'step'])
  }
  steps.push([x,y,q+68,15,'step'])
 }
 const border=P.gate.y
 const before=[[1280,-1737,-90,20,'desk'],[1270,-1602,-90,34],[1220,-1510,-90,40],[1100,-1370,-90,43],
  [920,-1270,-90,35],[865,-1090,-91,30],[door.x,-1030,-90,17],[door.x,border-60,-90,18],[door.x,door.y-24,P.baseZ+67,14,'entrance'],[door.x,door.y+55,P.baseZ+67,13,'inside']]
 const lead=before.concat(toMain.slice(1),steps)
 for(let [i,s] of P.seats.entries()){
  const via=s.d===0?low:upper
  let aims=[]
  for(let [u,v,r] of [[80,0,0],[74,-20,1],[74,20,1],[22,-76,4],[22,76,4],[-75,0,10]]){
   let [x,y]=M.point(s,u,v);aims.push([x,y,r])
  }
  const pts=via(aims,24)
  requireFit(pts,'无法进入 '+(s.d?'上':'主')+'舱 '+s.label+' 座，请为乘客留出空隙')
  let flight=s.d?lead.slice():before.slice()
  if(pts.length>1)flight.push(...pts.slice(1))
  else flight.push(pts[0])
  let t=flight.at(-1);flight[flight.length-1]=[t[0],t[1],t[2],19,'seat']
  P.routes.push(flight)
 }
}
