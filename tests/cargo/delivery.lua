-- Optional first-day local two-player test for Classic 07. Use fresh isolated profiles.
-- The crew is positioned for setup, never during the walk through the cargo door.
-- No changes to flight, contract, passenger, cargo tie or financial state.
-- Local invoice check. Actual gate, bags, player actions and result rows.
do
for _,u in ipairs({{0xbfc,"Cell","Int"},{0xc00,"AimAction","Str"},{0xc20,"AimKey","Str"}})do
 RegisterCustomProperty({Name="V"..u[2],BelongsToClass="/Script/TrashJet.TJCrew",OffsetInternal=u[1],Type=PropertyTypes[u[3]..'Property']})
end
local start,stage,at,logAt,whole=nil,0,0,0,nil
local bags,attempts,flight,hold= {},0
local function pos(c,...)
 c.CharacterMovement:StopMovementImmediately();move(c,...)
end
local function audit(s,b,c,t)
 local v=loc(c)
 out('SHIP',stage,math.floor(t),s.Phase,s.SeatsTaken,#b.members,b.deck,name(c.Held),vec(v),vec(loc(b.a)),b.a.CargoTie.Cells,c.VCell,c.VAimKey:ToString(),c.VAimAction:ToString())
end
local function tick()
 local m=mpSession;local g=m and m.game
 if not g or not m.running or not g.cases or (m.host and not next(m.users))then return end
 local p,s,c,pc,st=g.p,g.s,g.c,g.pc,g.cases
 local f=p.F
 local t=now(s)
 local other
 for _,q in ipairs(FindAllOf('TJCrew')or{})do if valid(q)and name(q)~=name(c)then other=q end end
 if not other then return end
 if not start then
  start=t
  RegisterHook('/Script/TrashJet.TJGameState:MultiToast',function(ctx,msg)
   out('SHIP_MSG',try(function()return msg:get():ToString()end,'?'))
  end)
 end
 local function nextStage(n,delay)
  stage=n;at=t+(delay or .28)
 end
 local function look(a)pc:SetControlRotation(km:FindLookAtRotation(c.Cam:K2_GetComponentLocation(),loc(a)))end
 local function hit(k,i)
  local u=station(k,i)
  local v=loc(u)
  if k==1 then pos(c,v.X-42,v.Y+21,plan.baseZ+72);pc:SetControlRotation(R())
  elseif k==23 then pos(c,v.X,v.Y-92,-80);pc:SetControlRotation(R(0,90))
  elseif k==8 or k==7 then pos(c,v.X,v.Y+(v.Y<0 and 64 or -64),v.Z);look(u)end
  if k~=7 and k~=8 or u.State~=0 then c:ServerInteract(u)end
  out('SHIP_PRESS',k,u.State,vec(loc(c)),name(c.Seat))
 end
 local b
 for _,v in pairs(st.boxes)do if tonumber(v.id)==1 then b=v end end
 if t-start>125 and stage<18 then error('cargo timeout '..stage)end
 if stage>=18 then
  return flight(m,g,p,s,c,pc,b,t,stage,nextStage,hit)
 end
 if not b then return end
 if t>logAt then
  audit(s,b,c,t)
  logAt=t+(stage==12 and .4 or (stage==3 and 5 or 1.4))
 end
 if t<at then return end
 if not m.host then
  if stage==0 and b.deck==1 and #b.members==8 then
   local q=loc(b.a);pos(c,q.X,q.Y+185,-91)
   look(b.a);nextStage(1,.86)
  elseif stage==1 then
   look(b.a);c:ServerGrab(b.a,loc(b.a));nextStage(2,.52)
  elseif stage==2 and name(c.Held)==b.key then
   pc:SetControlRotation(R(0,-90));pos(c,plan.cargo.x,390,113);nextStage(11,.48)
  elseif stage==11 and loc(c).X < -950 then
   nextStage(12,.33)
  elseif stage==12 then
   pc:SetControlRotation(R(0,-90))
   if loc(c).Y>74 then
    c:AddMovementInput(V(0,-1,0),1,true)
   else
    out('SHIP_RAMP_END',vec(loc(c)),vec(loc(b.a)),name(c.Held),#b.members)
    nextStage(13,1.08)
   end
  elseif stage==13 then
   pos(c,237,0,153);pc:SetControlRotation(R(-62,90));nextStage(14,.7)
  elseif stage==14 then
   local id=c.VCell
   out('SHIP_CLIENT_HIT',id,fixedCells[id+1],c.VAimKey:ToString(),c.VAimAction:ToString(),#b.members)
   assert(fixedCells[id+1]==13 and name(c.Held)==b.key,'guest slot')
   c:ServerWorkCargo(b.a,id,0)
   nextStage(15,.45)
  elseif stage==15 and valid(b.a.CargoWeb)then
   out('SHIP_CLIENT_BOUND',vec(loc(b.a)),b.a.CargoTie.Cells,#b.members)
   nextStage(16,3)
  elseif stage==16 then
   pos(c,600,-50,326);nextStage(18,.2)
  end
  return
 end
 if stage==0 then
  whole=s.Day;hit(23);nextStage(1,1.15)
 elseif stage==1 then hit(23);nextStage(2,.6)
 elseif stage==2 and g.gateOpen then
  local v=planeState.podium:K2_GetComponentLocation()
  pos(c,v.X+36,v.Y-96,-90);Boarding.press(g,c,t)
  out('SHIP_BOOK',f.DestX,s.Active.Seed,s.Active.Biome,g.autoGate,s.bGateFreight)
  pos(c,710,-1810,-92)
  gs:SetGlobalTimeDilation(s,3)
  nextStage(3,1)
 elseif stage==3 and not g.gateOpen and s.SeatsTaken>0 then
  local count=0
  for _,a in ipairs(FindAllOf('TJPassenger')or{})do if valid(a) and a.bSelected and a.PState==3 then count=count+1 end end
  if count~=s.SeatsTaken then return end
  gs:SetGlobalTimeDilation(s,1)
  for _,a in ipairs(FindAllOf('TJItem')or{})do
   if valid(a) and a.CargoLot==50 and shown(a) then
    bags[#bags+1]=a
    out('SHIP_TAG',name(a),a.Kind,a.Seed,vec(loc(a)))
   end
  end
  out('SHIP_LOAD',#bags,s.SeatsTaken,station(8).State)
  assert(#bags==9,'need nine generated checked bags')
  pos(c,1550,-1020,-89);look(b.a);nextStage(4,.47)
 elseif stage==4 then
  c:ServerGrab(b.a,loc(b.a));nextStage(5,.5)
 elseif stage==5 then
  assert(name(c.Held)==b.key,'case pickup')
  local a
  for _,it in ipairs(bags)do if not st.inside[name(it)]then a=it;break end end
  local v=loc(a)
  pos(c,v.X-134,v.Y,-92);look(a);nextStage(6,.34)
 elseif stage==6 then
  attempts=attempts+1
  Cases.press(g,c,t)
  if #b.members==8 then
   for _,a in ipairs(bags)do if not st.inside[name(a)]then hold=a;break end end
   assert(hold,'single bag')
   out('SHIP_FULL',#b.members,name(hold))
   nextStage(7,.31)
  elseif attempts>20 then error('load blocked')else nextStage(5,.05)end
 elseif stage==7 then
  local v=st.train[1]:K2_GetComponentLocation()
  pos(c,v.X,v.Y+185,-91);pc:SetControlRotation(R(-31,-90));nextStage(8,.68)
 elseif stage==8 then c:ServerRelease(0);nextStage(9,.83)
 elseif stage==9 then
  assert(b.deck==1 and #b.members==8,'front bed')
  pos(c,710,-1350,-92)
  local v=loc(b.a);pos(other,v.X,v.Y+185,-91)
  nextStage(10,.85)
 elseif stage==10 and name(other.Held)==b.key then
  out('SHIP_GUEST_GOT',vec(loc(other)),vec(loc(b.a)),b.deck,#b.members,station(8).State)
  nextStage(10.5,.40)
 elseif stage==10.5 then
  if loc(other).X>-950 then pos(other,plan.cargo.x,390,113)end
  nextStage(11,.36)
 elseif stage==11 and loc(other).Y<90 then
  out('SHIP_GUEST_DOOR',vec(loc(other)),vec(loc(b.a)),name(other.Held))
  nextStage(12,.86)
 elseif stage==12 then
  assert(loc(other).Y<113 and name(other.Held)==b.key,'through cargo door')
  nextStage(13,.83)
 elseif stage==13 and valid(b.a.CargoWeb)and b.a.CargoTie.Cells~=0 then
  out('SHIP_PEER',#b.members,vec(loc(b.a)),g:freightCount())
  local v=loc(hold)
  pos(c,v.X-135,v.Y,-91);look(hold);nextStage(14,.78)
 elseif stage==14 then c:ServerGrab(hold,loc(hold));nextStage(15,.76)
 elseif stage==15 then
  assert(name(c.Held)==name(hold),'loose bag pickup')
  pos(c,-203,0,153);pc:SetControlRotation(R(-62,90));nextStage(16,.61)
 elseif stage==16 then
  local id=c.VCell
  out('SHIP_LOOSE',id,fixedCells[id+1],c.VAimKey:ToString(),c.VAimAction:ToString())
  assert(id>=0,'loose slot')
  c:ServerWorkCargo(hold,id,0);nextStage(17,1.1)
 elseif stage==17 then
  assert(hold.CargoTie.Cells~=0 and valid(hold.CargoWeb),'loose web')
  out('SHIP_STOWED',#b.members,b.a.CargoTie.Cells,hold.CargoTie.Cells,g:freightCount())
  pos(other,600,-50,326)
  nextStage(18,1)
 end
end
local engaged=false
local steps,finish={},nil
local function limit(x,r)r=r or 1;return math.max(-r,math.min(r,x))end
local function ramp(a,b,x)
 local u=math.max(0,math.min(1,(x-a)/(b-a)))
 return u*u*(3-2*u)
end
local function logResult(g)
 local s=g.s
 local total=0
 for i=1,#s.Results do
  local item=s.Results[i];total=total+item.Amount
  out('BILL',i,item.Amount,item.Label:ToString())
 end
 out('BILL_SUM',s.ResultTitle:ToString(),s.ResultTotal,total,s.Money,s.QuotaEarned,s.Day)
end
flight=function(m,g,p,s,c,pc,b,t,st,go,hit)
 local f=p.F
 if s.Phase>=6 or finish then
  if not finish and #s.Results>0 then
   logResult(g);finish=t
  end
  if s.Phase==0 or s.Phase==7 or finish and t-finish>41 then
   local old=0;local active=0
   for _,a in ipairs(bags)do if valid(a)and a.CargoLot==50 and shown(a)then old=old+1 end end
   for _ in pairs(g.cases.inside)do active=active+1 end
   out('BILL_TURN',s.Phase,whole,s.Day,active,old,b~=nil,s.Money)
   return true
  end
  return
 end
 if t>logAt then
  out('BILL_LEG',st,s.Phase,math.floor(t),math.floor(f.X),math.floor(f.DestX),math.floor(f.Y),math.floor(f.Alt),math.floor(f.Speed),f.bDoorOpen,f.bCrashed,math.floor(f.Hull),s.SeatsTaken,b and #b.members,b and b.a.CargoTie.Cells,valid(hold) and hold.CargoTie.Cells)
  logAt=t+14
 end
 if t<at or not m.host then return end
 if st==18 then
  hit(8);go(19,.85)
 elseif st==19 then
  hit(7);go(20,1.15)
 elseif st==20 then
  hit(1);go(21,.63)
 elseif st==21 then
  assert(valid(c.Seat),'pilot seat')
  if not f.bBelt then hit(4)end
  if not f.bFlaps then hit(6)end
  gs:SetGlobalTimeDilation(s,3.8)
  go(22,.4)
 elseif st==22 and valid(c.Seat)then
  local d=f.DestX-f.X
  if f.bAirborne then engaged=true end
  if f.bLanded or (engaged and not f.bAirborne)then
   c:ServerPilot({X=0,Y=0},-1,true);return
  end
  if f.Alt>46 and f.bGear and not steps.gear then hit(5);steps.gear=true end
  if f.Alt>210 and f.bFlaps and not steps.flaps then hit(6);steps.flaps=true end
  if d<3700 and f.Speed<91 and not f.bFlaps and not steps.land then hit(6);steps.land=true end
  if d<2960 and not f.bGear and not steps.down then hit(5);steps.down=true end
  local hdg=limit(math.deg(math.atan(-f.Y,1650)),39)
  local bank=limit(((hdg-f.Heading+180)%360-180)*2.1,30)
  if d<4700 then bank=limit(((hdg-f.Heading+180)%360-180-f.Y*.13)*2.1,12)end
  local alt=1780
  local slope=math.min(.16,.068+.095*ramp(1700,7300,d))
  local aim=limit((alt-f.Alt)*.03,15)
  if d<10700 then
   local goal=math.max(1,math.min(alt,d*slope+5))
   local down=(slope+.11*(1-math.min(1,math.abs(d-4500)/3000)))*57.3
   aim=limit(-down+(goal-f.Alt)*.069,13.4)
   if d<1500 then aim=limit(-3.87+(d*.068+5-f.Alt)*.18,7)end
   if f.Alt<13 then aim=f.Alt>5 and -2.55 or -1.93 end
  end
  local speed=math.min(108,67+41*ramp(2100,7900,d))
  local throttle=limit((speed-f.Speed)*.046+(speed*speed*.000514+math.sin(math.rad(aim))*9.81)/7)
  local rate=limit((throttle-f.Throttle)*5)
  if f.X<1150 then rate=1 elseif f.Alt<6 then rate=-1 end
  local input=limit((aim-f.Pitch)*.32)
  if f.Speed<56 and not engaged then input=0 end
  c:ServerPilot({X=limit((bank-f.Roll)*.081),Y=input},rate,false)
 end
end
local function poll()if tick()then out('TEST_DONE')else later(22,poll)end end
later(300,poll)
end
