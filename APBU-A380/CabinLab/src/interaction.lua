-- Read the local controller only. A short press can begin and end in one
-- engine frame. A held key must not retrigger an action on the next frame.
local function button(pc,k)
 local key={KeyName=FName(k)}
 return pc:IsInputKeyDown(key),pc:WasInputKeyJustPressed(key)
end
local function tapped(pc,k)
 local down,tap=button(pc,k)
 return down or tap
end
local function edge(state,pc,k,t)
 local down,tap=button(pc,k)
 local prev=state[k]
 state[k]=down
 if tap or down and not prev then
  local id=k..'_at'
  if t-(state[id]or -50)>.075 then state[id]=t;return true end
 end
 return false
end
local function handsFree(c,pc)
 return valid(c) and valid(pc) and not c.bLost and not valid(c.Seat)
  and not pc.bShowMouseCursor and not pc:IsMoveInputIgnored() and not gs:IsGamePaused(c)
end
local function lookRay(c)
 local cam=c.Cam
 return air(cam:K2_GetComponentLocation()),cam:GetForwardVector()
end
local function aimScore(u,r,x,y,z)
 local a,b,d=x-u.X,y-u.Y,z-u.Z
 local length=math.max(.1,math.sqrt(a*a+b*b+d*d))
 return (r.X*a+r.Y*b+r.Z*d)/length,length
end
local function nearAim(c,pt,maxDist,limit)
 local u,r=lookRay(c)
 local dot,dist=aimScore(u,r,pt[1],pt[2],pt[3])
 return dist<maxDist and dot>limit
end

-- Station 34 in the demo climbs a curve fixed in world space. These rails
-- use the same inputs on the new shell. Keep the real crew and camera
-- ticking, move the normal capsule with sweeps and release it at either end.
local function ladderAt(c,manual)
 local v=loc(c)
 local foot=v.Z-c.CapsuleComponent:GetScaledCapsuleHalfHeight()
 local cabin,wing=plan.hatch,plan.service.ladder
 local function ends(o,tag,range)
  if not o then return end
  local p=o.path
  for _,top in ipairs({false,true})do
   local at=p[top and #p or 1]
   local tx=top and o.x or at[1]
   local ty=tag=='wing' and (top and 34 or at[2]-30) or at[2]
   if math.abs(foot-at[3])<42 and (v.X-tx)^2+(v.Y-ty)^2<range^2 then
    if manual or (v.X-tx)^2+(v.Y-ty)^2<56^2 or nearAim(c,{tx,ty,at[3]+(top and 8 or 94)},194,.49)then
     return o,tag,top
    end
   end
  end
 end
 local o,tag,top=ends(cabin,'cabin',113)
 if o then return o,tag,top end
 if v.Y>plan.width*.5+8 or foot>plan.roofZ-40 then return ends(wing,'wing',131)end
end
local function lid(A,closed)
 if valid(A.cover)then A.cover:SetCollisionEnabled(closed and 3 or 0)end
 if A.meshes and valid(A.meshes.HatchCover)then A.meshes.HatchCover:SetVisibility(closed,false)end
end
local function dismount(A,why)
 local climb=A.climb
 if not climb then return end
 A.climb=nil
 local c=climb.crew
 if valid(c)then
  local m=c.CharacterMovement
  if valid(m)and m.MovementMode==5 and not valid(c.ClimbLadder)then
   m:StopMovementImmediately();m:SetMovementMode(3,0)
  end
  out('LADDER_OFF',climb.tag,why,vec(loc(c)),c:IsActorTickEnabled(),name(c.Held))
 end
end
local function onRail(path,d)
 local a=path[1]
 for i=2,#path do
  local b=path[i]
  local l=math.sqrt((b[1]-a[1])^2+(b[2]-a[2])^2+(b[3]-a[3])^2)
  if l>.001 and d<=l then
   local f=d/l
   return a[1]+f*(b[1]-a[1]),a[2]+f*(b[2]-a[2]),a[3]+f*(b[3]-a[3])
  end
  d=d-l;a=b
 end
 return table.unpack(a)
end
local function startClimb(A,c,o,tag,top,t,help)
 if A.climb or valid(c.ClimbLadder) or t<(A.untilLadder or 0)then return false end
 local v=loc(c);local hh=c.CapsuleComponent:GetScaledCapsuleHalfHeight()
 local path=o.path
 local total=0
 for j=2,#path do
  local a,b=path[j-1],path[j]
  total=total+math.sqrt((a[1]-b[1])^2+(a[2]-b[2])^2+(a[3]-b[3])^2)
 end
 local m=c.CharacterMovement
 if tag=='cabin'then lid(A,false)end
 m:StopMovementImmediately();m:SetMovementMode(5,0)
 A.climb={crew=c,tag=tag,path=path,hh=hh+2.5,d=top and total or 0,total=total,
  starting=true,top=top,since=t}
 out('LADDER_ON',tag,top,vec(v),name(c.Held))
 help('W 向上爬   S 向下爬   空格松手')
 return true
end
local function climbStep(A,c,t,dt,axis,jump,alive,help)
 local climb=A.climb
 local h=plan.hatch
 if h and A.cover:GetCollisionEnabled()==0 and (not climb or climb.tag~='cabin')then
  local v=loc(c)
  if math.abs(v.X-h.x)>h.l/2+23 or math.abs(v.Y-h.y)>h.w/2+23 or math.abs(v.Z-h.ht)>67 then lid(A,true)end
 end
 if not climb then return end
 if not alive or name(c)~=name(climb.crew) or valid(c.ClimbLadder) or jump then
  dismount(A,jump and 'space' or 'stop');A.untilLadder=t+.26;return
 end
 local m=c.CharacterMovement
 if m.MovementMode~=5 then dismount(A,'interrupted');return end
 local v=loc(c)
 local nextD=math.max(0,math.min(climb.total,climb.d+axis*dt*176))
 if climb.starting then nextD=climb.d end
 local x,y,z=onRail(climb.path,nextD);z=z+climb.hh
 local d=math.sqrt((x-v.X)^2+(y-v.Y)^2+(z-v.Z)^2)
 if d>175 then dismount(A,'relocated');return end
 if climb.starting and d>1 then
  local k=math.min(1,dt*385/d)
  x=v.X+(x-v.X)*k;y=v.Y+(y-v.Y)*k;z=v.Z+(z-v.Z)*k
 else climb.starting=false end
 m:StopMovementImmediately()
 local hit={}
 c:K2_SetActorLocation(world(x,y,z),true,hit,false)
 local q=loc(c)
 if (q.X-x)^2+(q.Y-y)^2+(q.Z-z)^2>3^2 then
  climb.stopped=climb.stopped or t
  if t-climb.stopped>.32 then
   out('LADDER_BLOCK',vec(q),x,y,z,name(hit.Component))
   dismount(A,'blocked');help('梯口被挡住，请移开障碍再试')
  end
  return
 end
 climb.stopped=nil;climb.d=nextD
 if not climb.starting and ((nextD<=0 and axis<0)or(nextD>=climb.total and axis>0))then
  dismount(A,axis<0 and 'bottom'or'top');A.untilLadder=t+.34
 end
end
-- Only relocate native wing hazards from the retired airframe. Preserve
-- the live actor, damage level, tools, repair credit and removal logic.
local function serviceHazards(A,t)
 if t<(A.nextHazardScan or 0)then return end
 A.nextHazardScan=t+.27
 for _,a in ipairs(FindAllOf('TJHazard')or{})do
  local v=loc(a);local k=a.Kind
  -- Stock wing and nacelle boxes in plane-local cm, with space for the
  -- hazard sphere. Keep the inboard edge outside the cargo deck (192 cm).
  -- Do not collect distant apron fires or reprocess our own repair points.
  local y=math.abs(v.Y)
  if (k==1 or k==5 or k==0) and y>202 and y<1100
    and v.X>-240 and v.X<360 and v.Z>-130 and v.Z<math.min(200,plan.baseZ-48) then
   local side=v.Y<0 and 1 or 2
   local pt=k==1 and plan.service.ice[side] or k==5 and plan.service.leak[side] or plan.service.engine[side]
   move(a,table.unpack(pt))
   out('WING_REPAIR_POINT',name(a),k,vec(v),vec(loc(a)),a.Slot)
  end
 end
end
