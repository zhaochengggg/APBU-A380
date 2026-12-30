-- Use the original item actors, trigger volumes and station callbacks whenever available.
local function deckSystems(p,s,c,pc)
 local A=planeState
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
 local function operate(q,manual)
  if manual==nil then manual=true end
  if valid(c.ClimbLadder)then return true end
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
   if d.kind==0 and s.Phase>1 and s.Phase<5 then
    if manual then help('地面舱门已锁，请使用机翼出口')end
    return true
   end
   local old=a.State
   local use=d.kind==8 and A.bail or a
   c:ServerInteract(use)
   out('DOOR_ACTION',d.kind,old,a.State,vec(q))
   if manual and a.State==old then help('请靠近门把手再试一次')end
   return true
  end
  if manual then help('靠近舱门或机顶天线再按 F9')end
  return false
 end
 A.operate=operate
 A.hint=help
 local function tick(t,who,ctrl)
  c=who or c;pc=ctrl or pc
  if not valid(c)or not valid(pc)or not valid(p)or not valid(s)then return end
  local q=loc(c)
  selectRail(A,c,q)
  local alive=not c.bLost and not valid(c.Seat) and not p.F.bCrashed and s.Phase<6
  -- The artificial horizon's native update resets its offset each frame.
  for _,o in ipairs(A.dynamic)do
   if valid(o)then
    local u=o:K2_GetComponentLocation()
    if u.X>1220 and u.X<1288 and u.Z>80 and u.Z<145 then
     o:K2_SetWorldLocation(V(u.X+plan.pilot.dx,u.Y,u.Z+plan.baseZ),false,{},true)
    end
   end
  end
  syncDoors(t)
  local parked=s.Phase<=1 or s.Phase==5
  if parked~=A.parked then
   for _,o in ipairs(A.apronLight)do o:SetVisibility(parked,false)end
   for _,o in ipairs(A.ground)do o:SetCollisionEnabled(parked and 3 or 0)end
   if A.meshes then
    for k,o in pairs(A.meshes)do if k:find('^Ground')then o:SetVisibility(parked,false)end end
   end
   for _,r in ipairs(A.doors)do
    if r.d.kind==0 then
     if not parked then r.station.State=0 end
     r.station.Trigger:SetCollisionEnabled(parked and 1 or 0)
    end
   end
   A.parked=parked
  end
  if A.stairTruck and (A.stairTruck:GetCollisionEnabled()~=0 or A.stairTruck:IsVisible())then hide(A.stairTruck)end
  -- The native interaction trace can reach a seat through the curved
  -- wall. While outside, suspend seat queries only. No seat mesh,
  -- passenger, walking collision or pilot station changes.
  local outside=valid(c.ClimbLadder) or math.abs(q.Y)>plan.width*.5 or q.Z>plan.roofZ
  if A.seatQueryOff~=outside then
   for _,r in ipairs(A.seatTargets or {})do
    if valid(r.o)then r.o:SetCollisionEnabled(outside and 0 or r.mode)end
   end
   A.seatQueryOff=outside
  end
  local usable=alive and handsFree(c,pc)
  -- Give native E (buttons, handles, engines, seats) first refusal. The
  -- fallback runs next frame only if no native interaction consumed the tap.
  if A.pendingE and t>A.pendingE then
   if usable and t-A.pendingE<.24 and A.lastInteraction<A.pendingE-.055 and not valid(c.ClimbLadder)then
    operate(q,false)
   end
   A.pendingE=nil
  end
  if edge(keys,pc,'E',t)and usable and not valid(c.ClimbLadder)then A.pendingE=t end
  if edge(keys,pc,'F9',t)and usable then operate(q,true)end
 end
 return tick
end
