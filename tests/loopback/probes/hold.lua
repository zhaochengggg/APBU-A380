 local h=setmetatable({p=p,s=s,c=c,pc=pc,slots=aimSlots(),inputs={}},Hold)
 h:reset()
 local cargo={}
 local my,prevLog=nil,-1
 local x=host and -590 or 1082
 local function selectNearby(a)
  local v=loc(a)
  local best,dist,idx=nil,1e6,nil
  for j,r in ipairs(cargoViews)do if r.rail and math.abs(v.X-r.x)<dist then
   best=r;dist=math.abs(v.X-r.x);idx=j
  end end
  if best and dist<45 and inHold(a)then
   h:select(best)
   out('SENDER_WINDOW',a:IsLocallyControlled(),idx,vec(v),h.active[true]==best)
  else out('WINDOW_UNCERTAIN',vec(v))end
 end
 if host then
  local work
  RegisterHook('/Script/TrashJet.TJCrew:ServerWorkCargo',function(ctx,expected,cell,action)
   local sender=ctx:get()
   work={expected:get(),cell:get(),action:get()}
   out('OP',sender:IsLocallyControlled(),work[2],work[3],work[1].Kind,work[1].Seed)
   selectNearby(sender)
  end,function()
   if work then h:observe(table.unpack(work));work=nil end
  end)
 end
 local function isSmall(a)
  return shown(a) and a.CargoLot>=0 and (a.Kind>=20 and a.Kind<=25 or a.Kind==28 or a.Kind==48)
 end
-- @observer
 local function summary(t)
-- @inspect
  for _,a in ipairs(FindAllOf('TJItem')or{})do
   if isSmall(a)then
    local v=loc(a)
    if v.Z>=78 and v.Z<230 and math.abs(v.Y)<190 then
     out('TIE_NET',math.floor(t),a.Kind,a.Seed,a.CargoLot,vec(v),a.CargoTie.Cells,valid(a.CargoWeb),name(a.Holder))
    end
   end
  end
 end
 local lastScan=-10
 local seats={}
 for i=0,#plan.seats-1 do seats[i]=assert(station(18,i))end
 local game=setmetatable({p=p,s=s,c=c,pc=pc,seats=seats,byActor={},people={},scanAt=0,opts={notify=false}},A380)
 if host then registerRoutes() end
-- @step
  if t-last>=7 then show('T',t);last=t end
  if host then
   once('pick',.4,function()c.CharacterMovement:StopMovementImmediately();move(c,1238,-1880,-80);pc:SetControlRotation(R(0,90,0));c:ServerInteract(station(23))end)
   once('pick2',1.6,function()c:ServerInteract(station(23))end)
   if s.Phase==1 then game:board(tm) end
   if t<13 and valid(s.GatePax) and s.GatePax.GateStage==2 and t-lastScan>.4 then c:ServerInteract(s.GatePax);lastScan=t end
   if t>11 and t<20 and #cargo<2 then
    for _,a in ipairs(FindAllOf('TJItem')or{})do
     if isSmall(a) and not valid(a.Holder) and loc(a).Z< -100 and name(cargo[1])~=name(a) then
      local X=#cargo==0 and 1082 or -590
      cargo[#cargo+1]=a;move(a,X,42,108)
      if a.Mesh:IsSimulatingPhysics(FName('None'))then a.Mesh:SetPhysicsLinearVelocity(V(0,0,0),false,FName('None'))end
      out('ARRANGE',#cargo,a.Kind,a.Seed,a.CargoLot,vec(loc(a)))
      if #cargo==2 then break end
     end
    end
   end
  end
  once('location',host and 13.5 or 8,function()
   c.CharacterMovement:StopMovementImmediately()
   move(c,x,-25,154)
   pc:SetControlRotation(R(-48,90,0));out('TEST_POSITION',x)
  end)
  if t>(host and 14 or 10)then
   h:tick(tm,c,pc)-- @correct
   if not my then
    for _,a in ipairs(FindAllOf('TJItem')or{})do
     if isSmall(a)and math.abs(loc(a).X-x)<55 and math.abs(loc(a).Y-42)<68 and math.abs(loc(a).Z-100)<58 then
      my=a;out('MY_ITEM',a.Kind,a.Seed,vec(loc(a)));break
     end
    end
   end
   if valid(my)then
    once('grab',.5,function()c:ServerGrab(my,loc(my));out('GRAB',vec(loc(c)),vec(loc(my)))end)
    if valid(c.Held)then
     once('stow',.9,function()
      local slot=h:target(true);local view=h.active[true]
      local code=slot and view.map[slot.id]
      out('PUT',my.Kind,my.Seed,slot and slot.id,view.x,code)
      if code then c:ServerWorkCargo(my,code,0)end
     end)
    end
    if not host and t>23 and not valid(c.Held)then
     once('take',.4,function()
      local view=h.active[true];local code=view.map[21]
      out('LIFT',my.Kind,my.Seed,my.CargoTie.Cells,view.x,code)
      if code then c:ServerWorkCargo(my,code,2)end
     end)
    end
   end
  end
  if t>11 and t-prevLog>=1 then
   summary(t);prevLog=t;out('HELD_NET',math.floor(t),name(c.Held),valid(c.Held) and c.Held.Seed or -1,h:total())
  end
  if t>27 then summary(t);out('NET_DONE');return end
