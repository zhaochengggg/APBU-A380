-- Use the original item actors, trigger volumes and station callbacks whenever available.
local function deckSystems(p,s,c,pc)
 local A=planeState
 local lastKey,down,clock,gear=-20,false,nil,nil
 local release=nil
 local released=pcall(function()
  RegisterHook('/Script/TrashJet.TJCrew:ServerRelease',function(ctx)
   local a=ctx:get()
   if valid(c)and valid(a)and name(a)==name(c)then release=nil end
  end)
 end)
 local function help(note)pcall(function()s:MultiToast(FText('A380  '..note),'')end)end
 local function operate(q)
  local hatch=plan.hatch
  if hatch and math.abs(q.X-hatch.x)<104 and math.abs(q.Y-hatch.y)<92 and q.Z>hatch.q+40 then
   if A.liftGoal then return end
   local dx,dy=math.abs(q.X-hatch.x),math.abs(q.Y-hatch.y)
   local under=math.abs(q.Z-68-hatch.q)<16
   local over=math.abs(q.Z-68-hatch.ht)<16
   if (under and A.level>hatch.q+10) or (over and A.level<hatch.ht-10) then
    if dx<hatch.l/2+22 and dy<hatch.w/2+22 then help('请退到检修口旁再呼叫升降板');return end
    A.liftGoal=over and hatch.ht or hatch.q
   elseif (under or over) and dx<hatch.l/2-18 and dy<hatch.w/2-18 then
    A.liftGoal=under and hatch.ht or hatch.q
   else help('站到黄色检修板正中，再按 F9');return end
   out('SERVICE_LIFT',A.level,A.liftGoal,vec(q));return
  end
  local radio=station(31)
  if q.Z>plan.roofZ+42 and math.abs(q.X-plan.radio[1])<137 and math.abs(q.Y)<77 then
   if radio.State==0 then help('天线完好')
   elseif valid(c.Held) and c.Held.Kind==2 then
    local before=radio.State;c:ServerInteract(radio);out('RADIO',before,radio.State,vec(q))
    help(radio.State==0 and '天线已修复' or '靠近天线再试一次')
   else help('检修天线需要工具柜上的锤子')end
   return
  end
  local choice,dist=nil,1e8
  for _,r in ipairs(A.doors)do
   local d=r.d
   local e=(q.X-d.x)^2+(q.Y-d.mid)^2+(q.Z-d.z-68)^2
   if e<dist and math.abs(q.Z-d.z-68)<89 then choice=r;dist=e end
  end
  if choice and dist<208^2 then
   if s.Phase~=0 and s.Phase~=1 and s.Phase~=5 then help('飞行中请勿开舱门');return end
   local d,a=choice.d,choice.station
   if valid(a) then
    local old=a.State
    c:ServerInteract(a)
    out('DOOR_ACTION',d.kind,old,a.State,vec(q))
    if a.State==old then help('请靠近门把手再试一次')end
   else choice.open=not choice.open end
   return
  end
  help('靠近舱门、上舱检修口或机顶天线后再按 F9')
 end
 A.operate=operate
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
  if A.liftGoal then
   local lid=plan.hatch;local target=A.liftGoal
   local v=math.min(A.level+dt*93,math.max(A.level-dt*93,target))
   put(A.platform,lid.x,lid.y,v-2)
   if A.meshes then put(A.meshes.Lift,lid.x,lid.y,v)end
   A.level=v
   if math.abs(v-target)<.002 then
    out('LIFT_STOP',v,vec(q));A.liftGoal=nil
   end
  end
  -- A release event cancels retention immediately, even on the same frame as
  -- a native closet return. Never re-grab a manually released item.
  if release and released and alive and not valid(current)and t-release.t<=.2 and t>=release.t then
   local r=release.row
   if valid(r.o) and not valid(r.o.Holder) and r.o.ClosetSlot==r.slot and r.o.CargoLot==-1 then
    local u=loc(r.o);local old=r.before
    if (u.X-old.X)^2+(u.Y-old.Y)^2+(u.Z-old.Z)^2<9 and (q.X-release.q.X)^2+(q.Y-release.q.Y)^2+(q.Z-release.q.Z)^2<170^2 then
     move(r.o,q.X,q.Y,q.Z)
     c:ServerGrab(r.o,r.o:K2_GetActorLocation());current=c.Held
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
     if valid(current)and key==name(current) and alive and valid(a.Holder) and q.Z>plan.baseZ-130 and q.Z<plan.roofZ+190 and math.abs(q.X)<plan.len*.436 and math.abs(q.Y)<plan.width*.5 then
      release={row=r,q=q,t=t}
     end
    end
   end
  end
  local key=pc:IsInputKeyDown({KeyName=FName('F9')})
  if key and not down and alive and t-lastKey>.63 then lastKey=t;operate(q)end
  down=key
 end
 return tick
end
