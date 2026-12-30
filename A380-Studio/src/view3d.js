import {requestJump,advanceJump,movePlanar,jumpState} from './motion.js'
import * as T from 'three'
import {OrbitControls} from 'three/addons/controls/OrbitControls.js'
import {aircraftBody,component,partVisible,dispose,buildExport,floors} from './geometry.js'
import {stairIndicators,activeOn,floorZ,landing,half,deg,rnd,clamp,footprint,point,stairTrack,stairEnds,walkable,lerp,stairInfo,sides} from './model.js'
export async function glb(m){
 const {GLTFExporter}=await import('three/addons/exporters/GLTFExporter.js')
 const model=buildExport(m)
 try{
  const data=await new GLTFExporter().parseAsync(model,{binary:true,onlyVisible:true})
  return new Blob([data],{type:'model/gltf-binary'})
 }finally{dispose(model)}
}
export function makeView(host,A){
 let renderer
 try{renderer=new T.WebGLRenderer({antialias:true,alpha:true,powerPreference:'high-performance',preserveDrawingBuffer:true})}
 catch(e){
  host.innerHTML='<div class="weberror">此浏览器未能启用 WebGL 2。请在 Chrome 或 Edge 中开启硬件加速。平面、侧视与剖面仍可用。</div>'
  return {refresh(){},reset(){},resize(){},zoom(){},start(){return false},stop(){},focus(){},step(){},scale(){return 1},getTarget(){return [0,0]}}
 }
 const canvas=renderer.domElement
 renderer.setPixelRatio(Math.min(2,devicePixelRatio||1))
 renderer.outputColorSpace=T.SRGBColorSpace
 canvas.setAttribute('aria-label','飞机三维模型，可拖动旋转或点选部件')
 host.append(canvas)
 const scene=new T.Scene(),cam=new T.OrthographicCamera(-1,1,1,-1,1,42000),eye=new T.PerspectiveCamera(72,1,.8,22000)
 const orbital=new OrbitControls(cam,canvas)
 orbital.enableDamping=false;orbital.zoomToCursor=true
 orbital.minPolarAngle=.15;orbital.maxPolarAngle=2.32
 orbital.minZoom=.35;orbital.maxZoom=12
 orbital.rotateSpeed=.7;orbital.panSpeed=.86
 const light=new T.HemisphereLight(0xf7fbff,0xdce3e7,1.77)
 const sun=new T.DirectionalLight(0xfffbf1,2.22)
 sun.position.set(1400,3300,1800)
 const back=new T.DirectionalLight(0xe1eeff,.91)
 back.position.set(-1900,1700,-2400)
 scene.add(light,sun,back)
 let body=null,cache='',near=1,markers=null,items=new Map(),data,ww=0,hh=0
 let active=null,walking=null,moveKeys=new Set(),last=0,raf=0,turn=null
 let ref=false,scaleFactor=1,work=null
 const ray=new T.Raycaster()
 let matSign='',shadow,stairSignature=''
 function setShadows(h){
  if(shadow)dispose(shadow)
  const cv=document.createElement('canvas');cv.width=320;cv.height=140
  let g=cv.getContext('2d')
  for(const [w,hh,a] of [[1,1,.22],[.84,.45,.13]]){
   g.save();g.translate(160,70);g.scale(160*w,70*hh)
   let grad=g.createRadialGradient(0,0,.05,0,0,1)
   grad.addColorStop(0,'rgba(29,61,81,'+a+')');grad.addColorStop(.62,'rgba(41,73,91,'+a*.64+')');grad.addColorStop(1,'rgba(65,88,102,0)')
   g.fillStyle=grad;g.fillRect(-1,-1,2,2);g.restore()
  }
  let tex=new T.CanvasTexture(cv)
  shadow=new T.Mesh(new T.PlaneGeometry(h.len*1.16,h.width*2.28),new T.MeshBasicMaterial({map:tex,transparent:true,depthWrite:false,opacity:.77}))
  shadow.material.addEventListener('dispose',()=>tex.dispose())
  shadow.position.set(-50,-Math.max(h.belly+90,h.len*.058),0);shadow.rotation.x=-Math.PI/2;scene.add(shadow)
 }
 const axis=new T.Vector3()
 function reset(keep=false){
  if(!data)return
  const h=data.m.hull,mode=data.mode
  ref=mode==='ref'
  if(!keep)near=1
  if(!keep){
   let v=ref||mode==='outer'?[.88,.57,1]:mode==='bare'?[.41,.59,1]:[.412,.351,1]
   orbital.target.set(-h.len*(ref||mode==='outer'?.009:.032),ref?70:h.height*.5-h.belly+(mode==='outer'?24:mode==='bare'?90:h.len*.045),0)
   if(data.single&&data.deck===2&&mode==='bare'){
    orbital.target.set(-h.len*.05,-h.hold+60,0);v=[.28,.84,1]
   }
   cam.position.copy(orbital.target).add(new T.Vector3(...v).multiplyScalar(6500))
   cam.zoom=data.single&&data.deck===2&&mode==='bare'?1.34:1
  }
  resize(true);orbital.update();queue()
 }
 function resize(force=false){
  const w=host.clientWidth,h=host.clientHeight
  if(w<2||h<2||!data)return
  if(!force&&w===ww&&h===hh)return
  ww=w;hh=h
  renderer.setSize(ww,hh,false)
  let len=data.m.hull.len
  const full=['ref','outer'].includes(data.mode)
  let aspect=w/h,baseWidth=full?1.18:1.07,minH=full?.64:.377
  scaleFactor=Math.max((baseWidth*len)/w,minH*len/Math.max(h-55,120),full?1:1.65*data.m.hull.height/h)
  cam.right=ww*scaleFactor/2;cam.left=-cam.right;cam.top=hh*scaleFactor/2;cam.bottom=-cam.top
  cam.updateProjectionMatrix();eye.aspect=aspect;eye.updateProjectionMatrix();queue()
 }
 function render(){
  raf=0;if(!data||!host.clientWidth)return
  if(walking){stepFrame();placeEye()}
  renderer.render(scene,walking?eye:cam)
  if(!walking&&A.axis)A.axis(cam)
  if(walking&&(moveKeys.size||walking.tour||walking.flight))queue()
 }
 function queue(){if(!raf)raf=requestAnimationFrame(render)}
 orbital.addEventListener('change',()=>{
  if(data&&data.mode==='cut'&&!walking){
   let z=cam.position.z-orbital.target.z
   if(Math.abs(z)>100&&near!==Math.sign(z)){near=Math.sign(z);refresh(data)}
  }
  if(data)A.zoom?.(cam.zoom)
  queue()
 })
 new ResizeObserver(()=>resize()).observe(host)
 function refresh(next){
  const first=!data,was=data?.mode
  data=next
  const {m,sel,report}=data
  let h=m.hull,mode=walking?'inside':data.mode
  let opt={mode,wings:data.wings,near,deck:data.deck}
  let mask=o=>o.type==='door'||o.type==='hatch'
  let stepKey=JSON.stringify(m.parts.filter(o=>o.type==='stair').map(o=>[o.x,o.y,o.l,o.w,o.a,o.sub,o.deck]))
  const sig=JSON.stringify([h,mode,near,data.wings,m.parts.filter(mask).map(o=>[o.type,o.x,o.y,o.l,o.w,o.h,o.a,o.side,o.sub,o.deck])])
  if(sig!==cache){
   cache=sig
   if(body)dispose(body)
   body=aircraftBody(m,opt);scene.add(body)
   if(matSign!==h.len+'/'+h.width+'/'+h.height){matSign=h.len+'/'+h.width+'/'+h.height;setShadows(h)}
   stairSignature=stepKey
  }else if(mode!=='ref'&&stepKey!==stairSignature){
   for(let d of [0,1]){let floor=body.getObjectByName(d?'Upper floor':'Main floor');if(floor)dispose(floor);body.add(floors(m,d))}
   stairSignature=stepKey
  }
  let only=data.single&&!walking&&['bare','cut'].includes(mode)
  body.children.forEach(o=>{
   if(o.name==='Upper floor')o.visible=!only||data.deck===1
   if(o.name==='Cargo floor')o.visible=!only||data.deck===2
   if(o.name==='Main floor')o.visible=!only||data.deck===0
  })
  shadow.visible=!walking
  const have=new Set()
  for(let o of m.parts){
   let id=o.id,old=items.get(id),door=o.type==='door',hatch=o.type==='hatch'
   let sign=JSON.stringify([o.type,o.l,o.w,o.h,o.sub,o.deck,o.name,o.loads,door||hatch?[h,o.x,o.y,o.side,door&&data.opened.get(id)]:null])
   let show=partVisible(o,opt)&&(!only||activeOn(o,data.deck))
   if(!old||old.sign!==sign){
    if(old)dispose(old.g)
    let g=component(o,h,data.opened.get(o.id))
    old={g,sign};items.set(id,old);scene.add(g)
   }
   let g=old.g
   g.visible=show;g.position.set(o.x,floorZ(h,o.deck),o.y);g.rotation.y=-o.a*deg
   have.add(id)
  }
  for(let [id,item] of items)if(!have.has(id)){dispose(item.g);items.delete(id)}
  if(markers)dispose(markers)
  markers=new T.Group();scene.add(markers)
  if(mode!=='ref'&&!walking)for(let o of m.parts){
   let on=sel.has(o.id),bad=report.whole.has(o.id)
   if((mode==='outer'&&o.type!=='door')||(!on&&!bad)||(!items.get(o.id).g.visible&&o.type!=='door'))continue
   const a=footprint(o,3),points=[],c=bad?0xe14e3e:0x078f9e,z=floorZ(h,o.deck)+1
   const xy=[...a,a[0]]
   if(o.type==='door'){
    let p=(u,v)=>{const x=o.x+o.l*(u-.5),Z=floorZ(h,o.deck)+v*o.h;return new T.Vector3(x,Z,o.side*(half(h,x,Z)+1))}
    for(let side of [0,1]){
     for(let i=0;i<16;i++)points.push(p(side,i/16),p(side,(i+1)/16))
     for(let i=0;i<8;i++)points.push(p(i/8,side),p((i+1)/8,side))
    }
   }else for(let i=0;i<xy.length-1;i++){
    for(let top of [0,o.h+3])points.push(...[xy[i],xy[i+1]].map(([x,y])=>new T.Vector3(x,z+top,y)))
    if(i%Math.max(1,Math.floor(a.length/4))===0)for(let t of [0,o.h+3])points.push(new T.Vector3(a[i][0],z+t,a[i][1]))
   }
   const line=new T.LineSegments(new T.BufferGeometry().setFromPoints(points),new T.LineDashedMaterial({color:c,transparent:true,opacity:bad?.95:.84,depthTest:false,dashSize:17,gapSize:8}))
   line.computeLineDistances();line.renderOrder=5;markers.add(line)
  }
  // An amber copy shows a hidden obstacle on its own deck. Never put it in
  // the pick targets. Mark the actual shared patch, not the enclosing boxes.
  if(!walking&&['cut','bare'].includes(mode)){
   const projected=new Set()
   for(const {q,other,area,remote} of stairIndicators(m,report,data.deck)){
    const z=floorZ(h,q.deck)+1
    const at=([x,y])=>new T.Vector3(x,z,y)
    const shape=items.get(other.id)?.g
    if(remote&&shape&&!shape.visible&&!projected.has(other.id)){
     projected.add(other.id)
     if(shape.isMesh&&other.type!=='door'){
      const ghost=new T.Mesh(shape.geometry.clone(),new T.MeshBasicMaterial({color:0xf5a331,transparent:true,opacity:.2,depthWrite:false}))
      ghost.position.copy(shape.position);ghost.quaternion.copy(shape.quaternion)
      ghost.scale.copy(shape.scale);ghost.renderOrder=3;markers.add(ghost)
     }
     const edge=new T.LineLoop(new T.BufferGeometry().setFromPoints(area.map(at)),new T.LineDashedMaterial({color:0xbd6e14,transparent:true,depthTest:false,depthWrite:false,dashSize:10,gapSize:5}))
     edge.computeLineDistances();edge.renderOrder=6;markers.add(edge)
    }
    if(q.patch.length>=3){
     const points=q.patch.map(at),verts=[]
     for(let j=1;j<points.length-1;j++)verts.push(points[0],points[j],points[j+1])
     const patch=new T.Mesh(new T.BufferGeometry().setFromPoints(verts),new T.MeshBasicMaterial({color:0xe43a2f,side:T.DoubleSide,transparent:true,depthTest:false,depthWrite:false,opacity:.9}))
     patch.renderOrder=7;markers.add(patch)
     const edge=new T.LineLoop(new T.BufferGeometry().setFromPoints(points),new T.LineBasicMaterial({color:0xc93125,transparent:true,depthTest:false,depthWrite:false}))
     edge.renderOrder=8;markers.add(edge)
    }
   }
  }
  if(first||was!==data.mode)reset()
  else if(data.m.hull.len!==work){resize(true)}
  work=h.len
  queue()
 }
 function rayAt(e){
  const r=canvas.getBoundingClientRect()
  cam.updateMatrixWorld();ray.setFromCamera(new T.Vector2((e.clientX-r.left)*2/r.width-1,1-(e.clientY-r.top)*2/r.height),cam)
  return ray
 }
 function hit(e){
  if(!data||data.mode==='ref')return
  scene.updateMatrixWorld()
  const targets=[...items.values()].map(t=>t.g).filter(g=>g.visible)
  if(data.mode==='outer')targets.push(body)
  const result=rayAt(e).intersectObjects(targets,true)[0]
  let g=result?.object
  while(g&&!g.userData.id)g=g.parent
  return g?.userData.id
 }
 function onLevel(e,d){
  const pt=rayAt(e).ray.intersectPlane(new T.Plane(new T.Vector3(0,1,0),-floorZ(data.m.hull,d)),new T.Vector3())
  return pt?[pt.x,pt.z]:null
 }
 function syncControls(){orbital.enabled=!walking&&!active}
 canvas.addEventListener('pointerdown',e=>{
  if(e.button!==0)return
  if(walking){
   turn={id:e.pointerId,x:e.clientX,y:e.clientY}
   canvas.setPointerCapture(e.pointerId);e.stopImmediatePropagation();return
  }
  let id=hit(e)
  if(!id||e.altKey||A.hand())return
  e.stopImmediatePropagation()
  let item=data.m.parts.find(o=>o.id===id)
  let p=onLevel(e,item.deck)
  active={id,p,d:item.deck,moved:false,x:e.clientX,y:e.clientY,ptr:e.pointerId}
  syncControls();canvas.setPointerCapture(e.pointerId)
  A.pick(id,e.shiftKey||e.ctrlKey)
  if(data.sel.has(id))A.begin(id)
 },true)
 canvas.addEventListener('pointermove',e=>{
  if(walking){
   if(turn&&turn.id===e.pointerId&&!walking.tour){
    walking.a+=(e.clientX-turn.x)*.004
    walking.pitch=clamp(walking.pitch-(e.clientY-turn.y)*.004,-1.28,1.28)
    turn.x=e.clientX;turn.y=e.clientY;queue();A.walk(walking)
   }
   return
  }
  if(!active)return
  if(e.pointerId!==active.ptr||!active.p||!data.sel.has(active.id))return
  const q=onLevel(e,active.d)
  if(q&&Math.hypot(e.clientX-active.x,e.clientY-active.y)>4){
   active.moved=true;A.drag(q[0]-active.p[0],q[1]-active.p[1],e.altKey)
  }
 })
 function done(e){
  turn=null
  if(active){
   let a=active;active=null;syncControls()
   A.end(a.moved,e.type==='pointercancel')
  }
 }
 canvas.addEventListener('pointerup',done);canvas.addEventListener('pointercancel',done)
 canvas.addEventListener('lostpointercapture',done)
 canvas.addEventListener('dblclick',e=>{if(!walking){let id=hit(e);if(id)focus(id);else reset()}})
 function zoom(k){cam.zoom=clamp(cam.zoom*k,.35,12);cam.updateProjectionMatrix();orbital.update();queue();A.zoom(cam.zoom)}
 function focus(id){
  let o=data.m.parts.find(p=>p.id===id);if(!o)return
  let q=new T.Vector3(o.x,floorZ(data.m.hull,o.deck)+o.h*.48,o.y),delta=cam.position.clone().sub(orbital.target)
  if(o.type==='door'&&data.mode==='outer')delta.z=Math.abs(delta.z)*o.side
  orbital.target.copy(q);cam.position.copy(q).add(delta)
  zoom(clamp(Math.min(ww*scaleFactor/(o.l+430),hh*scaleFactor/(o.h+265)),1,6)/cam.zoom)
 }
 function focusStair(o,q){
  if(!data||walking||!ww||!hh)return
  const patch=q.patch||[]
  const avg=(i,v)=>patch.length?patch.reduce((n,p)=>n+p[i],0)/patch.length:v
  const end=floorZ(data.m.hull,q.deck)
  const z=data.deck===q.deck?end:(floorZ(data.m.hull,o.deck)+o.h*.5)
  orbital.target.set((o.x+avg(0,o.x))/2,z,(o.y+avg(1,o.y))/2)
  cam.position.copy(orbital.target).add(new T.Vector3(-.23,1.52,1).multiplyScalar(6100))
  const factor=Math.min(ww*scaleFactor/(o.l+440),Math.max(110,hh-95)*scaleFactor/(Math.max(o.l,o.w)+255))
  zoom(clamp(factor,1.15,6)/cam.zoom)
 }
 function holdZoom(focusItem=null){
  if(!data||walking||data.deck!==2||data.mode!=='bare')return
  const items=focusItem?[focusItem]:data.m.parts.filter(o=>o.deck===2)
  if(!items.length)return
  const lo=Math.min(...items.map(o=>o.x-o.l/2)),hi=Math.max(...items.map(o=>o.x+o.l/2))
  orbital.target.set((lo+hi)/2,-data.m.hull.hold+86,0)
  cam.position.copy(orbital.target).add(new T.Vector3(focusItem?-.39:-.245,.80,1).multiplyScalar(6000))
  const factor=Math.min(ww*scaleFactor/(hi-lo+390),Math.max(100,hh-76)*scaleFactor/(425+(hi-lo)*(focusItem?.19:.14)))
  zoom(clamp(factor,1.2,7)/cam.zoom)
 }
 function best(x,y,d){
  const G=data.report.maps[d]
  let best=Infinity,ans=null
  if(!G)return null
  for(let i=0;i<G.zone.length;i++)if(G.zone[i]===G.big&&G.big){
   let u=G.x0+i%G.nx*G.s,v=G.y0+Math.floor(i/G.nx)*G.s,r=(x-u)**2+(y-v)**2
   if(r<best){best=r;ans=[u,v]}
  }
  return ans
 }
 function start(x,y,d){
  const spot=best(x,y,d);if(!spot)return false
  walking={x:spot[0],y:spot[1],d,a:0,pitch:-.11,z:floorZ(data.m.hull,d),tour:null,flight:null};last=performance.now()
  syncControls();refresh(data);A.walk(walking);canvas.classList.add('roaming')
  return true
 }
 function stop(){walking=null;turn=null;moveKeys.clear();syncControls();canvas.classList.remove('roaming');refresh(data);A.walk(null);queue()}
 function placeEye(){
  if(!walking)return
  let {x,y,a,pitch,z}=walking
  eye.position.set(x,z+110,y)
  eye.lookAt(x+Math.cos(a)*Math.cos(pitch),z+110+Math.sin(pitch),y+Math.sin(a)*Math.cos(pitch))
 }
 function step(){
  if(!walking||walking.tour||walking.flight)return
  const d=walking.d
  const stairs=data.m.parts.filter(o=>o.type==='stair'&&activeOn(o,d)).map(o=>{
   let ends=stairEnds(o),[x,y]=ends[o.deck===d?0:1]
   return {o,ends,dist:Math.hypot(walking.x-x,walking.y-y)}
  }).sort((a,b)=>a.dist-b.dist)
  if(!stairs.length||stairs[0].dist>125){A.toast('先走到楼梯入口 1.25 m 以内');return}
  let {o,ends}=stairs[0]
  if(data.report.ids.has(o.id)){
   const issue=data.report.issues.find(t=>t.code==='stair-overlap'&&t.ids.includes(o.id))
   A.toast(issue?.message||'这段楼梯需要先解决空间检查提示');return
  }
  const h=data.m.hull,up=d===o.deck,target=up?landing(o):o.deck,path=stairTrack(o).map(([x,y,z])=>[x,y,z+floorZ(h,o.deck)])
  const newSpot=data.report.maps[target].at(...ends[up?1:0],20)
  if(!newSpot){A.toast('出口没有落脚点');return}
  if(!up)path.reverse()
  path.unshift([walking.x,walking.y,floorZ(h,d)]);path[path.length-1]=[newSpot.x,newSpot.y,floorZ(h,target)]
  let len=0
  for(let i=0;i<path.length;i++){if(i>0)len+=Math.hypot(...path[i].slice(0,3).map((v,j)=>v-path[i-1][j]));path[i][3]=len}
  walking.tour={path,dist:0,len,target,up};queue()
 }
 function stepFrame(){
  const t=performance.now(),dt=clamp((t-last)/1000,0,.05);last=t
  const c=walking,v=moveKeys
  if(c.tour){
   let tour=c.tour,{path,len}=tour,D=tour.dist=Math.min(len,tour.dist+dt*147)
   let i=Math.max(1,path.findIndex(p=>p[3]>=D))
   const p=path[i-1],q=path[i],t=(D-p[3])/Math.max(.001,q[3]-p[3])
   c.x=lerp(p[0],q[0],t);c.y=lerp(p[1],q[1],t);c.z=lerp(p[2],q[2],t)
   let diff=Math.atan2(q[1]-p[1],q[0]-p[0])-c.a
   c.a+=Math.atan2(Math.sin(diff),Math.cos(diff))*Math.min(1,dt*10)
   c.pitch=lerp(c.pitch,tour.up?.21:-.46,dt*6)
   if(D>=len){c.d=tour.target;c.tour=null;c.pitch=-.11}
  }else{
   let a=+v.has('KeyW')-v.has('KeyS'),b=+v.has('KeyD')-v.has('KeyA')
   c.a+=(+v.has('ArrowRight')-v.has('ArrowLeft'))*dt*1.9
   c.pitch=clamp(c.pitch+(+v.has('ArrowUp')-v.has('ArrowDown'))*dt*1.5,-1.26,1.26)
   let u=dt*(v.has('ShiftLeft')?260:152)/Math.max(1,Math.hypot(a,b))
   const dx=u*(Math.cos(c.a)*a-Math.sin(c.a)*b),dy=u*(Math.sin(c.a)*a+Math.cos(c.a)*b)
   advanceJump(c,data.m.hull,dt)
   movePlanar(c,data.m,data.report.maps[c.d].solid,dx,dy)
  }
  A.walk(c)
 }
 function pauseInput(){moveKeys.clear();turn=null}
 function hop(){
  if(!walking||walking.tour||walking.flight)return
  if(requestJump(walking,data.m.hull)){last=performance.now();queue();A.walk(walking)}
  else A.toast('头顶空间不足，已保持站立')
 }
 function onKey(e,down){
  if(!walking)return false
  if(e.code==='Space'){e.preventDefault();if(down&&!e.repeat)hop();return true}
  if(e.code==='KeyE'&&down&&!e.repeat)step()
  if(['KeyW','KeyS','KeyA','KeyD','ShiftLeft','ArrowUp','ArrowDown','ArrowLeft','ArrowRight'].includes(e.code)){
   if(down)moveKeys.add(e.code);else moveKeys.delete(e.code);queue();e.preventDefault()
   return true
  }
  return false
 }
 window.addEventListener('blur',()=>moveKeys.clear())
 function thumbnails(objs,h){
  let count=0,icons={}
  const r=new T.Scene(),thumb=new T.OrthographicCamera(-1,1,1,-1,.1,4000)
  let a=light.clone(),s=sun.clone()
  r.add(a,s,back.clone())
  const dims=new T.Vector2();renderer.getSize(dims)
  let p=renderer.getPixelRatio();renderer.setPixelRatio(1);renderer.setSize(192,136,false)
  for(let item of objs){
   let grp=component(item,h,false)
   grp.position.set(0,0,0)
   let obj=new T.Group();obj.add(grp)
   if(item.type==='door')obj.rotation.y=-.45
   r.add(obj)
   let box=new T.Box3().setFromObject(obj,true),centre=box.getCenter(new T.Vector3()),size=box.getSize(new T.Vector3())
   thumb.position.copy(centre).add(new T.Vector3(.78,.75,1).multiplyScalar(850));thumb.lookAt(centre);thumb.updateMatrixWorld()
   let ext=new T.Box3()
   obj.traverse(g=>{
    if(!g.geometry)return
    let pos=g.geometry.attributes.position,pt=new T.Vector3()
    for(let i=0;i<pos.count;i+=2){
     pt.fromBufferAttribute(pos,i).applyMatrix4(g.matrixWorld).applyMatrix4(thumb.matrixWorldInverse)
     ext.expandByPoint(pt)
    }
   })
   let sz=ext.getSize(new T.Vector3()),c=ext.getCenter(new T.Vector3()),width=1.13*Math.max(sz.x,sz.y*192/136)
   thumb.left=c.x-width/2;thumb.right=c.x+width/2;thumb.bottom=c.y-width*68/192;thumb.top=c.y+width*68/192
   thumb.updateProjectionMatrix()
   renderer.render(r,thumb)
   icons[item.type]=renderer.domElement.toDataURL('image/png')
   dispose(obj)
  }
  renderer.setPixelRatio(p);renderer.setSize(dims.x,dims.y,false)
  queue()
  return icons
 }
 return {refresh,zoom,focus,focusStair,pauseInput,holdZoom,reset,resize,step,hop,start,stop,onKey,thumbnails,scale:()=>cam.zoom,
  getTarget:()=>[orbital.target.x,orbital.target.z],at:onLevel,canvas,render}
}

