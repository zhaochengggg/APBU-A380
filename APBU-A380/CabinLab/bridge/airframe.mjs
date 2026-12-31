import * as M from 'cabinlab/model.js'
import * as G from 'cabinlab/geometry.js'
import * as T from 'three'
import {layout,fit,load} from 'cabinlab/freight.js'
import fs from 'node:fs'
import {buildPhysics} from './physics.mjs'
import {interior} from './interior.mjs'
import {bins} from './lockers.mjs'
import {gangways} from './gangway.mjs'
import {routes} from './paths.mjs'
import {addExits,serviceArea} from './service.mjs'
const input=JSON.parse(fs.readFileSync(0,'utf8'))
const m=M.normalize(input.model), h=m.hull, list=t=>m.parts.filter(o=>o.type===t), counts=M.stats(m)
function requireFit(test,why){if(!test)throw Error(why)}
requireFit(input.sig.match(/^[a-f0-9]{12}$/),'坏的版本标记')
requireFit(h.hold>=h.slab+140 && h.gap>=h.slab+185,'三层净高不够，货舱需至少 140 cm，主舱至少 185 cm')
requireFit(counts[0]+counts[1]>=10 && !list('seat').some(o=>o.deck===2),'快照需要至少十个主舱或上舱座位')
// Add only the two game-specific wing hatches to this transient copy.
// Shell triangles, window exclusions and collision all read the same apertures.
const savedIssues=M.inspect(m).issues
const exits=addExits(m,requireFit)
const body=G.aircraftBody(m,{mode:'outer',flightDeck:true,runningFans:true})
const underside=Math.min(...body.children.map(o=>new T.Box3().setFromObject(o).min.y))
const baseZ=Math.max(h.hold+84,Math.ceil(-160-underside+21))
const z=d=>baseZ+M.floorZ(h,d)
const fwd=list('door').filter(o=>o.deck===0&&o.side<0&&!exits.includes(o)).sort((a,b)=>b.x-a.x)[0]
requireFit(fwd&&fwd.l>=80&&fwd.h>=148,'需要一扇可登机的左侧主舱门')
const freight=list('door').find(o=>o.deck===2)
const aft=list('door').filter(o=>o!==fwd&&!exits.includes(o)&&o.side===-1&&!o.deck).sort((a,b)=>a.x-b.x)[0]
const st=list('stair'),main=st.filter(o=>!o.deck).sort((a,b)=>a.sub-b.sub||b.x-a.x)[0]
requireFit(main && st.some(o=>o.deck===2),'需要一部上楼梯和一部货梯')
const stairs=st.map(o=>({deck:o.deck,sub:o.sub,x:o.x,y:o.y,z:z(o.deck),a:o.a,l:o.l,w:o.w,h:o.h,
 ends:M.stairEnds(o),trace:M.stairTrack(o).map(([x,y,t])=>[x,y,z(o.deck)+t])}))
for(const o of st){const s=M.stairInfo(o);requireFit(s.angle<49 && s.clear>45,'楼梯过陡或过窄，请加长或加宽')}
const units=list('door').map((o,i)=>{
 const kind=o===freight?8:exits.includes(o)?(o.side>0?10:9):7
 // Index zero is the original boarding door. MainDoor stations added by
 // the layout keep independent indices on the host and all clients.
 const index=kind===7&&o!==fwd?i+1:0
 // The cargo station is a bottom-hinged ramp. Its cabin-side face
 // sits on the sill when the game lowers it.
 const pivot=kind===8?[o.x,o.y-o.side*(h.skin-.16),z(o.deck)]:M.hinge(h,o)
 if(kind!==8)pivot[2]+=baseZ
 return {id:i+1,kind,index,...([9,10].includes(kind)?{travel:Math.max(96,o.l+10)}:{}),rear:o===aft,x:o.x,y:o.y,z:z(o.deck),s:o.side,l:o.l,h:o.h,pivot,deck:o.deck,
  mid:M.half(h,o.x,M.floorZ(h,o.deck)+o.h*.5)*o.side}
})
const seats=list('seat').map(o=>({x:o.x,y:o.y,z:z(o.deck),d:o.deck,a:o.a,l:o.l,w:o.w,h:o.h}))
const rows=[]
// Numeric IDs are assigned from the location, never from a title string.
for(let d=0;d<2;d++){
 const group=seats.filter(r=>r.d===d).sort((a,b)=>b.x-a.x)
 const byRow=[]
 for(const r of group){
  let row=byRow.find(p=>Math.abs(p[0].x-r.x)<35)
  if(!row)byRow.push(row=[])
  row.push(r)
 }
 for(const [j,row] of byRow.entries()){
  row.sort((a,b)=>a.y-b.y)
  for(const [i,r] of row.entries())r.label=(j+1)+String.fromCharCode(65+i)
  rows.push(row)
 }
}
const all=rows.flatMap(a=>a)
const seatsByDist=all.map((s,i)=>i).sort((a,b)=>all[b].d-all[a].d||all[a].x-all[b].x||all[b].y-all[a].y)
const deck={signature:input.sig,baseZ,gap:h.gap,slab:h.slab,hold:h.hold,width:h.width,len:h.len,
  seats:all,order:seatsByDist,stairs,main:st.indexOf(main)+1,doors:units,counts,
  entry:units.find(d=>d.kind===7&&d.index===0),rear:units.find(d=>d.rear),cargo:units.find(d=>d.kind===8),roofZ:baseZ+h.height-h.belly,
  hull:[],boxes:[],lights:[],racks:[],mounts:[],parts:{},info:[],groups:[],windows:[],kit:[],steps:[]}
const plan=deck
for(const s of [1,-1])for(const [lo,hi,b,t] of G.windows(h,list('door').filter(o=>o.side===s))){
 if(b>h.gap)continue
 let x=(lo+hi)/2
 plan.windows.push([x,s*(M.half(h,x,(b+t)/2)-3),baseZ+(b+t)/2,s])
}
// The demo has ten breakable windows in five paired rows. Choose actual
// apertures on the straight cabin sides, clear of every sliding panel.
const panes=plan.windows.filter(([x,y,z,s])=>s>0&&
 plan.windows.some(([u,v,w,t])=>t<0&&Math.abs(u-x)<.01&&Math.abs(y+v)<.01)&&
 !units.some(d=>d.travel&&x>d.x-d.travel-d.l/2-27&&x<d.x+d.l/2+27))
const damageRows=[]
for(const nominal of [620,410,200,-10,-220]){
 const best=panes.filter(w=>!damageRows.includes(w)&&Math.abs(w[1]-h.width/2)<12)
   .sort((a,b)=>Math.abs(a[0]-nominal)-Math.abs(b[0]-nominal))[0]
 requireFit(best,'主舱需要五对远离滑动门的舷窗')
 damageRows.push(best)
}
plan.damageRows=damageRows.sort((a,b)=>b[0]-a[0]).map(([x,y,z])=>[x,y,z])
plan.windowWidth=2*Math.max(11,Math.min(20,.203*Math.max(65,Math.min(108,h.len*.0215))))
const holds=[...list('tie'),...list('shelf')]
for(const o of holds){
 requireFit(o.deck===2,'货物锚点应放在底舱')
 const dat=layout(o),points=[]
 for(let i=0;i<dat.count;i++){
  const pt=fit(o,load(i)),[x,y]=M.point(o,pt.x,pt.y)
  points.push([x,y,z(2)+(dat.shelf?3+Math.floor(i/dat.cols)*72.5:pt.z)+.1])
 }
 plan.mounts.push({rail:!dat.shelf,cols:dat.cols,x:o.x,y:o.y,a:o.a,points})
}
const report={input:input.sig,baseZ,counts,native:[],omitted:[],meshes:{},triangles:0,issues:savedIssues}
const chunks=new Map(),vec=new T.Vector3(),col=new T.Color()
const noseStart=G.noseStart(m)
const round=(n,d=3)=>Number(n.toFixed(d))
function meshObject(o,name,offset=[0,0,baseZ]){
 o.updateWorldMatrix(true,true)
 o.traverse(obj=>{
  if(!obj.isMesh)return
  let p=obj.geometry.attributes.position,colors=obj.geometry.attributes.color
  let mi=obj.matrixWorld
  for(let j=0;j<p.count;j+=3){
   let part=name
   col.fromBufferAttribute(colors,j)
   const key=col.getHexString()
   if(name.startsWith('Skin') && ['2a495d','183348','345968','203c50'].includes(key))part='Glass'
   const a=[]
   for(let k=j;k<j+3;k++){
    vec.fromBufferAttribute(p,k).applyMatrix4(mi)
    a.push(round(vec.x+offset[0],2),round(vec.z+offset[1],2),round(vec.y+offset[2],2))
   }
   let [x,y,z,u,v,w,l,q,t]=a
   // A live native pane occupies each of these ten openings. A second
   // permanent skin would still show glass when that window is broken.
   if(part==='Glass'&&plan.damageRows.some(([cx,cy,cz])=>
      Math.abs((x+u+l)/3-cx)<plan.windowWidth/2+.1 &&
      Math.abs((z+w+t)/3-cz)<25 && Math.abs(Math.abs((y+v+q)/3)-cy)<16))continue
   let nx=(v-y)*(t-z)-(w-z)*(q-y),ny=(w-z)*(l-x)-(u-x)*(t-z),nz=(u-x)*(q-y)-(v-y)*(l-x)
   let size=Math.hypot(nx,ny,nz)
   if(size<1e-4)continue
   const nose=name.startsWith('Skin') && (x+u+l)/3>noseStart
   // Continue the underside below the hold, so a jump immediately aft
   // of the nose seam can't get behind it. No door extends below deck 2.
   const belly=name.startsWith('Skin') && Math.max(z,w,t)<=baseZ-h.hold && Math.min(x,u,l)>=-h.len*h.tail/2
   const solid=nose||belly||part==='Coaming'||part==='FrontWalls'
   const k=part+':'+key+(nose?':nose':belly?':belly':'')
   if(!chunks.has(k))chunks.set(k,{part,key,c:[col.r,col.g,col.b].map(n=>round(n,5)),a:[],solid,smooth:nose||part==='Coaming'?[]:null})
   const chunk=chunks.get(k)
   chunk.a.push(...a,round(nx/size),round(ny/size),round(nz/size))
   if(chunk.smooth){
    // Studio's normal is ordered X, height, span. UE reverses winding.
    for(let i=j;i<j+3;i++){
     vec.fromBufferAttribute(obj.geometry.attributes.normal,i)
     chunk.smooth.push(-round(vec.x,5),-round(vec.z,5),-round(vec.y,5))
    }
   }
   let info=report.meshes[part]??={n:0,min:[1e6,1e6,1e6],max:[-1e6,-1e6,-1e6]}
   for(let i=0;i<9;i++){
    let k=i%3
    info.min[k]=Math.min(info.min[k],a[i]);info.max[k]=Math.max(info.max[k],a[i])
   }
   info.n++;report.triangles++
  }
 })
}
for(let [i,obj] of body.children.entries())meshObject(obj,['SkinL','SkinR','AMV','Floor0','Floor1','Floor2'][i])
let n=0
for(const o of m.parts){
 switch(o.type){
  case 'seat':case 'wc':case 'galley':case 'tools':case 'cart':case 'hatch':
   report.native.push(o.id);break
  case 'cargo':case 'rack':report.omitted.push([o.type,o.id]);break
  case 'door':{
   const q=G.component(o,h),d=units[list('door').indexOf(o)]
   q.updateMatrixWorld(true)
   meshObject(q.children[0],'DoorFrames')
   meshObject(q.children[1],'Leaf'+d.id,[-d.pivot[0],-d.pivot[1],baseZ-d.pivot[2]])
   break
  }
  case 'stair':meshObject(G.component(o,h),'Stair'+(++n));break
  case 'tie':case 'shelf':meshObject(G.component({...o,loads:[],fittedShelf:true},h),o.type==='tie'?'FloorTracks':'ShortRacks');break
  default:meshObject(G.component(o,h),'Fixtures')
 }
}
const art=new G.Shape()
const ctx={m,h,list,plan,art,meshObject,z,baseZ,report,requireFit,noseStart}
buildPhysics(ctx);interior(ctx);bins(ctx);serviceArea(ctx,chunks);gangways(ctx);routes(ctx)
meshObject(art.make('Adapted furnishings'),'Fitments',[0,0,0])
const f=process.argv[2],out=fs.openSync(f+'.lua','w')
function lua(v){
 if(v===null||v===undefined)return 'nil'
 if(typeof v==='number'){if(!Number.isFinite(v))throw Error('Bad coordinate');return ''+round(v)}
 if(typeof v==='string'){requireFit(/^[a-zA-Z0-9_+ .-]+$/.test(v),'未支持的参数');return '"'+v+'"'}
 if(typeof v==='boolean')return v?'true':'false'
 if(Array.isArray(v))return '{'+v.map(lua).join(',')+'}'
 return '{'+Object.entries(v).map(([k,q])=>'["'+k+'"]='+lua(q)).join(',')+'}'
}
fs.writeSync(out,'local plan='+lua(plan)+'\nlocal function customAirframe(draw)\n')
for(const {part,key,c,a,solid,smooth} of chunks.values()){
 for(let j=0;j<a.length;j+=12*3500){
  const normals=smooth?',{'+smooth.slice(j/12*9,j/12*9+9*3500).join(',')+'}':''
  fs.writeSync(out,'draw("'+part+'","'+key+'",'+c.join(',')+',{'+a.slice(j,j+12*3500).join(',')+'},'+solid+normals+')\n')
 }
}
fs.writeSync(out,'end\n');fs.closeSync(out)
// Only the native fit needs the windshield triangles. Keep them out of crew.lua.
const windshield=new Map()
for(const {part,key,a} of chunks.values()){
 if(part!=='Glass'||!['2a495d','183348'].includes(key))continue
 for(let i=0;i<a.length;i+=12)for(const j of [i,i+3,i+6]){
  const pt=a.slice(j,j+3)
  windshield.set(pt.join(','),pt)
 }
}
plan.birdHull={belly:h.belly,nose:h.nose,glass:[...windshield.values()]}
// Fit the original five strike targets to actual exterior vertices. Work
// only on the compiler report, not game geometry or the editable snapshot.
const strikes=[null,null,null,null,plan.radio]
for(const {part,a} of chunks.values()){
 if(!['SkinL','SkinR','AMV'].includes(part))continue
 for(let j=0;j<a.length;j+=3){
  if(j%12===9)continue // normal
  const [x,y,z]=a.slice(j,j+3)
  if(part==='AMV'){
   const side=y<0?0:1
   if(!strikes[side]||Math.abs(y)>Math.abs(strikes[side][1]))strikes[side]=[x,y,z]
   if(x<-h.len*.3&&(!strikes[3]||z>strikes[3][2]))strikes[3]=[x,y,z]
  }else if(!strikes[2]||x>strikes[2][0])strikes[2]=[x,y,z]
 }
}
plan.strikes=strikes
fs.writeFileSync(f+'.audit',JSON.stringify({plan,report}))
console.log('CabinLab '+input.sig+'  '+counts.join('+')+' seats, '+st.length+' stairs, '+plan.mounts.reduce((n,t)=>n+t.points.length,0)+' cells, '+report.triangles+' faces, '+plan.boxes.length+' collision boxes.')
