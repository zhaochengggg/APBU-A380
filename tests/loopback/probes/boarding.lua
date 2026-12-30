 local seats={}
 for i=0,#plan.seats-1 do seats[i]=assert(station(18,i))end
 local game=setmetatable({p=p,s=s,c=c,pc=pc,seats=seats,byActor={},people={},scanAt=0,opts={notify=false}},A380)
 if host then registerRoutes()end
 local freight=nil
 local audit=-1
 local lastticket=-10
 local placed=nil
 local function tally(t)
  local on,up,match,selected,used=0,0,0,0,{}
  for _,a in ipairs(FindAllOf('TJPassenger')or{})do
   if a.bSelected then selected=selected+1 end
   if a.PState==3 and a.SeatIndex>=0 then
    local i=a.SeatIndex
    if seats[i]then
     local v,w=loc(a),loc(seats[i])
     local error=math.abs(w.X-v.X)+math.abs(w.Y-v.Y)+math.abs(w.Z+61-v.Z)
     if not used[i]and error<1.1 then match=match+1 end
     if v.Z>475 then up=up+1 end
     on=on+1;used[i]=true
     if t>47 then out('PAX',i,a.PState,vec(v),error)end
    end
   end
  end
  out('GATE',math.floor(t),s.Phase,s.SeatsTaken,selected,'seated',on,'upper',up,'align',match,'scan',s.bCheckingPassports,name(s.GatePax))
  if valid(freight)then
   out('FREIGHT',math.floor(t),freight.Kind,freight.CargoLot,freight.Seed,vec(loc(freight)),freight.CargoTie.Cells,name(freight.CargoWeb),name(remote.Held))
  end
 end
 RegisterHook('/Script/TrashJet.TJCrew:ServerWorkCargo',function(ctx,expected,cell,work)
  local it=expected:get()
  out('CARGO_OP',ctx:get():IsLocallyControlled(),cell:get(),work:get(),it.Kind,it.CargoTie.Cells)
 end,function(ctx)
  out('CARGO_RESULT',ctx:get():IsLocallyControlled(),name(ctx:get().Held))
 end)
 local x=1082
-- @step
  if t-last>=7 then show('T',t);last=t end
  if host then
   once('pick',.4,function()
    c.CharacterMovement:StopMovementImmediately();move(c,1238,-1880,-80);pc:SetControlRotation(R(0,90,0));c:ServerInteract(station(23))
   end)
   once('pick2',1.6,function()c:ServerInteract(station(23))end)
   if s.Phase==1 then game:board(tm)end
   if t>15 and t<27 and not placed then
    for _,a in ipairs(FindAllOf('TJItem')or{})do
     if shown(a)and a.CargoLot>=0 and not valid(a.Holder) and (a.Kind>=20 and a.Kind<=25 or a.Kind==28 or a.Kind==48) and loc(a).Z< -103 then
      freight=a;move(a,x,42,108);placed=t
      if a.Mesh:IsSimulatingPhysics(FName('None'))then a.Mesh:SetPhysicsLinearVelocity(V(0,0,0),false,FName('None'))end
      out('STAGED',a.Kind,a.Seed,a.CargoLot,vec(loc(a)));break
     end
    end
   end
   once('match',25,function()assert(cargoViews[20].load(true));out('SERVER_WINDOW',20)end)
  else
   once('desk',.4,function()stands(1310,-1855,-160);pc:SetControlRotation(R(0,90,0))end)
   once('bay',9,function()stands(x,-25,84);pc:SetControlRotation(R(-40,90,0));assert(cargoViews[20].load(true));out('CLIENT_WINDOW',20)end)
   if t>14 and t<31 and not valid(freight)then
    for _,a in ipairs(FindAllOf('TJItem')or{})do
     if shown(a) and (a.Kind>=20 and a.Kind<=25 or a.Kind==28 or a.Kind==48) and math.abs(loc(a).X-x)<60 and math.abs(loc(a).Y-26)<90 and math.abs(loc(a).Z-108)<60 then
      freight=a;out('FOUND',a.Kind,a.Seed,a.CargoLot,vec(loc(a)));break
     end
    end
   end
   if valid(freight)then
    once('grab',.40,function()c:ServerGrab(freight,loc(freight));out('GRAB',vec(loc(c)),vec(loc(freight)))end)
    if valid(c.Held)then
     once('stow',.81,function()out('STOW_TRY',1);c:ServerWorkCargo(freight,cargoViews[20].map[21],0)end)
     if t>26 then once('stow2',.6,function()out('STOW_TRY',2);c:ServerWorkCargo(freight,cargoViews[20].map[21],0)end)end
    end
   end
  end
  if s.Phase==1 and valid(s.GatePax) and s.GatePax.GateStage==2 and tm-lastticket>.5 then
   if (host and (t>7 or s.SeatsTaken>=2)) or (not host and t>.95 and t<7 and s.SeatsTaken<2)then
    c:ServerInteract(s.GatePax);lastticket=tm;out('SCANNED',t,s.SeatsTaken)
   end
  end
  if t-audit>1.8 then audit=t;tally(t) end
  if t>50 or (t>8 and s.Phase==0)then tally(t);out('NET_DONE');return end
