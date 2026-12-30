// Only the stair traversal can change d. Jumps have one analytical arc on one floor.
import {floorZ,headroom,walkable,clamp} from './model.js'
export const JUMP={peak:42,margin:2,duration:.58}
export {headroom}
export function jumpState(c,h){
 if(c.tour)return '楼梯中'
 if(c.flight)return '跳跃中'
 return headroom(h,c.d,c.x,c.y)<JUMP.peak+JUMP.margin?'低顶限跳':'可以跳跃'
}
export function requestJump(c,h){
 if(c.tour||c.flight)return false
 const z=floorZ(h,c.d)
 c.z=z
 if(headroom(h,c.d,c.x,c.y)<JUMP.peak+JUMP.margin)return false
 c.flight={elapsed:0}
 return true
}
export function advanceJump(c,h,dt){
 if(c.tour)return
 const base=floorZ(h,c.d)
 if(!c.flight){c.z=base;return}
 const arc=c.flight
 arc.elapsed+=Math.max(0,dt)
 const t=clamp(arc.elapsed/JUMP.duration,0,1)
 if(t>=1){c.z=base;c.flight=null;return}
 c.z=base+4*JUMP.peak*t*(1-t)
}
export function movePlanar(c,m,solids,dx,dy){
 const cap=c.flight?JUMP.peak+JUMP.margin:0
 const good=(x,y)=>walkable(m,c.d,x,y,solids)&&(!cap||headroom(m.hull,c.d,x,y)>=cap)
 // Subdivide the sweep so a slow frame cannot skip a wall or a stair opening.
 const n=Math.max(1,Math.ceil(Math.hypot(dx,dy)/5))
 for(let i=0;i<n;i++){
  if(dx&&good(c.x+dx/n,c.y))c.x+=dx/n
  if(dy&&good(c.x,c.y+dy/n))c.y+=dy/n
 }
}
