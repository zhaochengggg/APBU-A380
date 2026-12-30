import {half,floorZ} from 'cabinlab/model.js'
// Attach each REAL personal carry-on to a shelf beside its own row.
// These shelves never supply contract cells or block a stair.
export function bins({plan:P,h,box,art:B,requireFit}){
 for(const s of P.seats){
  const side=s.y>0?1:-1,local=floorZ(h,s.d)
  const nearby=P.seats.filter(t=>t.d===s.d&&Math.abs(t.x-s.x)<38&&(t.y>0?1:-1)===side).sort((a,b)=>a.y-b.y)
  const x=nearby.reduce((v,o)=>v+o.x,0)/nearby.length+(nearby.indexOf(s)-(nearby.length-1)/2)*54
  const q=s.z+(s.d?151:161),v=q-P.baseZ
  const wall=half(h,x,v)-1
  const outer=Math.min(wall-9,half(h,x,v+36)-10)
  const y=side*(outer-16)
  if(outer<66||s.d===0&&h.gap-h.slab<200){s.bin=[s.x,s.y,s.z+5];s.tuck=true;continue}
  const lip=outer-33,mid=side*(lip+wall)/2
  s.bin=[x,y,q+.5]
  box('personal',x,mid,q-1.5,53.9,wall-lip,3)
  B.box('#cddbd9',x,mid,q-1.5,53.9,wall-lip,3)
  B.box('#316475',x,side*lip,q+2,54,2,7)
  B.box('#de9944',x,side*lip,q+5,54,2.5,1.25)
  for(let sign of [-1,1]){
   const u=x+sign*26
   box('lockerLip',u,y,q+11,1.8,31,22)
   B.box('#94aeb2',u,y,q+11,1.8,31,22)
   for(let k=0;k<5;k++){
    let a=k*7,b=a+7
    B.face('#b6c7c8',[u,side*lip,q+a],[u,side*(half(h,u,v+a)-1.3),q+a],[u,side*(half(h,u,v+b)-1.3),q+b],[u,side*lip,q+b])
   }
  }
  for(let d of [-1,1])box('lockerLip',x,y+16*d,q+4,52,2,8)
 }
}
