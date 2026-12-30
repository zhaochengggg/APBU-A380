-- Use the original item actors, trigger volumes and station callbacks whenever available.
local function deckSystems(p,s,c,pc)
 local A=planeState
 local clock=nil
 local release=nil
 local released=pcall(function()
  RegisterHook('/Script/TrashJet.TJCrew:ServerRelease',function(ctx)
   local a=ctx:get()
   if valid(c)and valid(a)and name(a)==name(c)then release=nil end
  end)
 end)
 A.lastInteraction=-20
 RegisterHook('/Script/TrashJet.TJCrew:ServerInteract',function(ctx,target)
  if valid(p)and valid(c)and name(ctx:get())==name(c)then
   A.lastInteraction=gs:GetTimeSeconds(s)
  end
 end)
 local keys={}
 local function help(note)pcall(function()s:MultiToast(FText('A380  '..note),0)end)end
 local function doorAt(q,manual)
  local choice,dist=nil,1e8
  for _,r in ipairs(A.doors)do
   local d=r.d
   local depth=math.abs(q.Z-d.z-68)
   local e=(q.X-d.x)^2+(q.Y-d.mid)^2+depth^2
   local reach=manual and 214 or 173
   if depth<77 and e<reach^2 and e<dist then
    local dot,l=aimScore(air(c.Cam:K2_GetComponentLocation()),c.Cam:GetForwardVector(),d.x,d.mid,d.z+d.h*.55)
    if manual or (dot>.68 and l*math.sqrt(math.max(0,1-dot*dot))<d.l*.58+17)then choice=r;dist=e end
   end
  end
  return choice
 end
 local function selector()
  if not valid(A.ramp)or not valid(A.ramp.Trigger)then return end
  local v=air(A.ramp.Trigger:K2_GetComponentLocation())
  if nearAim(c,{v.X,v.Y,v.Z},193,.96)then return A.ramp end
 end
 A.atSelector=selector
 local function operate(q,manual)
  if manual==nil then manual=true end
  if A.climb then return true end
  local t=gs:GetTimeSeconds(s)
  local o,tag,top=ladderAt(c,manual)
  if o and not valid(c.ClimbLadder) then return startClimb(A,c,o,tag,top,t,help)end
  local radio=A.radio
  if valid(radio) and q.Z>plan.roofZ+42 and math.abs(q.X-plan.radio[1])<143 and math.abs(q.Y)<88
   and (manual or nearAim(c,plan.radio,195,.61))then
   if radio.State==0 then help('天线完好')
   elseif valid(c.Held) and (c.Held.Kind==2 or c.Held.Kind==3)then
    local before=radio.State;c:ServerInteract(radio);out('RADIO',before,radio.State,vec(q))
    if radio.State~=0 then help('对准损坏的天线使用工具')end
   else help('检修天线需要胶带或锤子')end
   return true
  end
  local lever=selector()
  if lever then
   local before=lever.State
   c:ServerInteract(lever)
   out('SELECTOR',before,lever.State,vec(q))
   return true
  end
  local choice=doorAt(q,manual)
  if choice then
   local d,a=choice.d,choice.station
   if not valid(a) and s.Phase>1 and s.Phase<5 then help('地面舱门已锁，请使用机翼出口');return true end
   if valid(a) then
    local old=a.State
    local use=d.kind==8 and A.bail or a
    c:ServerInteract(use)
    out('DOOR_ACTION',d.kind,old,a.State,vec(q))
    if a.State==old then help('请靠近门把手再试一次')end
   else
    choice.open=not choice.open
    out('AUX_DOOR',d.id,choice.open,vec(q))
   end
   return true
  end
  if manual then help('靠近舱门、竖梯或机顶天线再按 F9')end
  return false
 end
 A.operate=operate
 A.hint=help
 local function tick(t,who,ctrl)
  c=who or c;pc=ctrl or pc
  if not valid(c)or not valid(pc)or not valid(p)or not valid(s)then return end
  local q=loc(c)
  local dt=clock and math.max(0,math.min(.08,t-clock)) or 0
  clock=t
  local alive=not c.bLost and not valid(c.Seat) and not p.F.bCrashed and s.Phase<6
  local current=c.Held
  -- The artificial horizon's native update resets its offset each frame.
  for _,o in ipairs(A.dynamic)do
   if valid(o)then
    local u=o:K2_GetComponentLocation()
    if u.X>1220 and u.X<1288 and u.Z>80 and u.Z<145 then
     o:K2_SetWorldLocation(V(u.X+plan.pilot.dx,u.Y,u.Z+plan.baseZ),false,{},true)
    end
   end
  end
  if A.meshes then syncDoors(t)end
  local parked=s.Phase<=1 or s.Phase==5
  if parked~=A.parked then
   for _,o in ipairs(A.apronLight)do o:SetVisibility(parked,false)end
   for _,o in ipairs(A.ground)do o:SetCollisionEnabled(parked and 3 or 0)end
   if A.meshes then
    for k,o in pairs(A.meshes)do if k:find('^Ground')then o:SetVisibility(parked,false)end end
   end
   if not parked then for _,r in ipairs(A.doors)do r.open=false end end
   A.parked=parked
  end
  if A.stairTruck and (A.stairTruck:GetCollisionEnabled()~=0 or A.stairTruck:IsVisible())then hide(A.stairTruck)end
  -- The native interaction trace can reach a seat through the curved
  -- wall. While outside, suspend seat queries only. No seat mesh,
  -- passenger, walking collision or pilot station changes.
  local outside=A.climb~=nil or math.abs(q.Y)>plan.width*.5 or q.Z>plan.roofZ
  if A.seatQueryOff~=outside then
   for _,r in ipairs(A.seatTargets or {})do
    if valid(r.o)then r.o:SetCollisionEnabled(outside and 0 or r.mode)end
   end
   A.seatQueryOff=outside
  end
  local usable=alive and handsFree(c,pc)
  if alive and s.Phase>=1 then serviceHazards(A,t)end
  if A.climb and not gs:IsGamePaused(c)then
   local axis=usable and ((tapped(pc,'W')and 1 or 0)-(tapped(pc,'S')and 1 or 0))or 0
   climbStep(A,c,t,dt,axis,usable and tapped(pc,'SpaceBar'),alive,help)
  elseif not A.climb then
   climbStep(A,c,t,dt,0,false,alive,help)
   if usable then
    local o,tag,top=ladderAt(c,false)
    if o and A.ladderHint~=o then
     help(top and 'E 爬下梯子   W / S 上下   空格松手' or 'E 爬梯子   W / S 上下   空格松手')
    end
    A.ladderHint=o
    local r=not o and doorAt(q,false)or nil
    if r and A.nearDoor~=r and (r.d.kind==0 or r.d.kind==8)then
     help(r.d.kind==8 and 'E 开关货舱门 · 主舱尾部拉杆也控制这扇门' or 'E 开关客舱门')
    end
    A.nearDoor=r
   end
  end
  -- A release event cancels retention immediately, even on the same frame as
  -- a native closet return. Never re-grab a manually released item.
  if release and released and alive and not valid(current)and t-release.t<=.2 and t>=release.t then
   local r=release.row
   if valid(r.o) and not valid(r.o.Holder) and r.o.ClosetSlot==r.slot and r.o.CargoLot==-1 then
    local u=loc(r.o);local old=r.before
    if (u.X-old.X)^2+(u.Y-old.Y)^2+(u.Z-old.Z)^2<9 and (q.X-release.q.X)^2+(q.Y-release.q.Y)^2+(q.Z-release.q.Z)^2<170^2 then
     local at=release.at or q
     move(r.o,at.X,at.Y,at.Z)
     if release.rot then r.o:K2_SetActorRotation(release.rot,true)end
     c:ServerGrab(r.o,r.o:K2_GetActorLocation());current=c.Held
     if valid(current)and current.Kind==3 and release.using and pc:IsInputKeyDown({KeyName=FName('LeftMouseButton')})then
      c:ServerUse(true)
     end
     if not r.recovered then out('TOOL_RETAIN',r.slot,name(current),vec(q));r.recovered=true end
    end
   end
  end
  release=nil
  for key,r in pairs(A.tools)do
   local a=r.o
   if valid(a) and a.CargoLot==-1 then
    if a.ClosetSlot==r.slot and not valid(a.Holder)then
     if a:IsActorTickEnabled()then a:SetActorTickEnabled(false)end
     local u=loc(a);local v=r.at
     if math.abs(u.X-v.X)+math.abs(u.Y-v.Y)+math.abs(u.Z-v.Z)>.1 then move(a,v.X,v.Y,v.Z)end
    else
     if not a:IsActorTickEnabled()then a:SetActorTickEnabled(true)end
     if valid(current)and key==name(current) and alive and valid(a.Holder) and q.Z>plan.baseZ-130 and q.Z<plan.roofZ+190 and math.abs(q.X)<plan.len*.436 and math.abs(q.Y)<plan.service.engine[2][2]+217 then
      local angle=a:K2_GetActorRotation()
      release={row=r,q=q,t=t,at=loc(a),rot=R(angle.Pitch,angle.Yaw,angle.Roll),using=c.bUsing}
     end
    end
   end
  end
  -- Give native E (buttons, handles, engines, seats) first refusal. The
  -- fallback runs next frame only if no native interaction consumed the tap.
  if A.pendingE and t>A.pendingE then
   if usable and t-A.pendingE<.24 and A.lastInteraction<A.pendingE-.055 and not A.climb then
    operate(q,false)
   end
   A.pendingE=nil
  end
  if edge(keys,pc,'E',t)and usable and not A.climb and not valid(c.ClimbLadder)then A.pendingE=t end
  if edge(keys,pc,'F9',t)and usable then operate(q,true)end
 end
 return tick
end
