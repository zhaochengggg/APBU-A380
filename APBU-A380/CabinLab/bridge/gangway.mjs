import {Shape,component} from 'cabinlab/geometry.js'
// Transition platforms are airport equipment, independent of the aircraft hull.
export function gangways({h,meshObject,plan:P,box}){
 const active=P.doors.filter(q=>q===P.entry||q.deck===2||q.rear)
 const ground=-160
 for(const v of active){
  // At the cargo door the airport platform ends at the tip of the
  // lowered leaf. Keep the entire sweep of the ramp clear.
  const [mouth,level]=v.lip??[v.y,v.z]
  const depth=65,height=level-ground
  const span=height*1.36
  let w=v===P.entry?124:v.deck===2?158:134
  const start=mouth+v.s*(span+depth),end=mouth+v.s*depth,base=mouth-v.s*3
  if(v===P.entry)P.gate={dx:v.x-860,y:start,scale:height/160}
  const boxTag='apron'+v.id
  const S=new Shape(),steel='#385164',sand='#ffb94d',white='#d0dadb'
  if(v===P.entry){
   const ramp={type:'stair',name:'Boarding',id:'access',l:span,w,h:height,x:v.x,y:(start+end)*.5,sub:0,deck:0,a:-v.s*90}
   meshObject(component(ramp,h),'Ground'+v.id,[0,0,ground])
  }else{
   const y=t=>start+(end-start)*t
   const pt=(s,t,x=0)=>[v.x+s*w/2,y(t),ground+height*t+x]
   S.face(steel,pt(-1,0),pt(1,0),pt(1,1),pt(-1,1))
   for(let t=.018;t<1;t+=25/span)S.beam('#97aebb',pt(-1,t),pt(1,t),1.5)
   for(let s of [-1,1]){
    S.beam(sand,pt(s,0),pt(s,1),3)
    S.beam(steel,pt(s,0,28),pt(s,1,28),2)
    S.beam(sand,pt(s,0,65),pt(s,1,65),2.3)
    for(let i=0;i<=8;i++)S.beam(steel,pt(s,i/8),pt(s,i/8,65),2)
   }
  }
  const theta=Math.atan2(height,span),mid=(end+start)/2
  box(boxTag,v.x,mid-v.s*3*Math.sin(theta),ground+height/2-3*Math.cos(theta),Math.hypot(span,height),w,6,theta*180/Math.PI,-v.s*90)
  box(boxTag,v.x,(base+end)/2,level-4,Math.min(v.l,w),depth+3,8)
  S.box(steel,v.x,(base+end)/2,level-5,w,depth+3,10)
  S.box(white,v.x,(base+end)/2,level-.9,w,depth+3,2)
  for(let s of [-1,1]){
   const x=v.x+s*(w*.5-3)
   box(boxTag,x,mid,ground+height/2+35,Math.hypot(span,height),5,66,theta*180/Math.PI,-v.s*90)
   box(boxTag,x,(base+end)/2,level+30,5,depth-20,60)
   S.beam(steel,[x,start,ground-2],[x,end,level-9],5)
   S.beam(steel,[x,end,level-42],[x,mid,ground+height/2-19],5)
   S.beam(sand,[x,end,level+65],[x,base+v.s*18,level+65],2.3)
   S.beam(steel,[x,base+v.s*18,level],[x,base+v.s*18,level+65],2)
   for(let d of [0,Math.abs(start-end)*.47]){
    const y=end+v.s*d
    S.beam(steel,[x,y,ground+16],[x,y,level-10-d*height/span],5)
    S.beam('#202933',[x-8,y,ground+19],[x+8,y,ground+19],19,14)
    S.beam(white,[x-9,y,ground+19],[x+9,y,ground+19],9,12)
   }
   S.beam(steel,[x,end,ground+30],[x,mid,ground+30],7)
  }
  meshObject(S.make('Apron'),'Ground'+v.id,[0,0,0])
 }
}
