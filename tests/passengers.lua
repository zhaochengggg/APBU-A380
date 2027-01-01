-- Closed doors, no tape, no belt. Real ticketing. Stage a cruise start after boarding,
-- then use the game controls. No writes to passenger state, finances or loss checks.
-- For the isolated stock comparison the harness only supplies common helpers.
do
RegisterHook('/Script/TrashJet.TJGameState:MultiToast',function(ctx,msg)
 out('BANK_TOAST',try(function()return msg:get():ToString()end,'?'))
end)
local begin,phase,reported,people,flight,adverse=nil,0,0,{},nil,0
local function step()
 local s,p,c,pc
 if plan then
  local m=mpSession;local g=m and m.game
  if not g or not m.running then return end
  s,p,c,pc=g.s,g.p,g.c,g.pc
 else
  if name(get('World'))~='L_Game' then return end
  s,p,c,pc=get('TJGameState'),get('TJPlane'),get('TJCrew'),get('TJPlayerController')
  if not s or not p or not c or not pc or not station(23) then return end
 end
 local t=now(s)
 local f=p.F
 if not begin then
  begin=t
  out('BANK_INIT',plan and 'A380' or 'stock',#FindAllOf('TJPassenger'),s.Phase)
 end
 if t-begin<.65 then return end
 local function at(u)
  local v=loc(u)
  c.CharacterMovement:StopMovementImmediately()
  move(c,v.X,v.Y-86,-80);pc:SetControlRotation(R(0,90,0))
 end
 if phase==0 or (phase==1 and t-begin>2)then
  local menu=station(23)
  at(menu);c:ServerInteract(menu)
  phase=phase+1
  if phase==2 then gs:SetGlobalTimeDilation(s,2.8)end
  return
 end
 if phase==1 then return end
 if phase==2 then
  local a=s.GatePax
  if valid(a)and a.GateStage==2 then
   at(a);c:ServerInteract(a)
   if a.SeatIndex>=0 and a.bSelected then out('BANK_PASS',a.SeatIndex,a.PState,vec(loc(a)))end
   move(c,650,-2270,-90)
  end
  local n=0
  for _,o in ipairs(FindAllOf('TJPassenger')or{})do
   if valid(o)and o.bSelected and o.PState==3 then n=n+1 end
  end
  if t>reported then
   reported=t+7
   out('BANK_QUEUE',s.Phase,math.floor(t),s.SeatsTaken,n,s.bCheckingPassports)
  end
  if t-begin>130 then out('BANK_STUCK');return true end
  if s.SeatsTaken==0 or n~=s.SeatsTaken or s.bCheckingPassports then return end
  for _,o in ipairs(FindAllOf('TJPassenger')or{})do
   if valid(o)and o.bSelected and o.PState==3 then
    people[#people+1]={a=o,z=loc(o).Z,seat=o.SeatIndex,state=3}
    out('BANK_SEAT',o.SeatIndex,vec(loc(o)),o.BagKind,o.FreightLot)
   end
  end
  for _,a in ipairs(FindAllOf('TJStation')) do
   if a.Kind>=7 and a.Kind<=10 then a.State=0 end
  end
  local st=station(1);local v=loc(st)
  move(c,v.X-42,v.Y+21,v.Z+72);pc:SetControlRotation(R())
  c:ServerInteract(st)
  assert(valid(c.Seat),'pilot seat')
  s.Day=1;s.Active.Danger=1;s.Phase=3;s.PhaseStart=t
  f.Alt=2600;f.X=5500;f.Speed=116;f.Throttle=.55;f.DestX=81840
  f.bPower=true;f.bEng0=true;f.bEng1=true;f.Fuel=100;f.Hull=100
  f.bGear=false;f.bFlaps=false;f.bDoorOpen=false;f.bAirborne=true;f.bBelt=false
  f.bAP=false
  gs:SetGlobalTimeDilation(s,1.3)
  phase=3;reported=t;flight=t
 end
 if phase==3 then
  local dt=t-flight
  local cycle=dt%6
  local direction=cycle<1.5 and 1 or cycle<4.5 and -1 or 1
  local amount=dt>19 and 0 or direction
  local roll=dt>19 and 0 or (cycle<3 and 1 or -1)
  c:ServerPilot({X=roll,Y=amount},0,false)
  local n=0
  for _,entry in ipairs(people)do
   local a=entry.a;local state=valid(a)and a.PState or -1
   local v=valid(a)and loc(a) or V(0,0,0)
   if state~=entry.state or (state~=3 and t>reported)then
    out('BANK_PAX',('%.2f'):format(dt),valid(a)and a.SeatIndex,entry.state,state,vec(v),valid(a)and a.bSelected,valid(a)and a.Satisfaction)
   end
   if state~=entry.state and entry.state==3 then adverse=adverse+1 end
   if state==3 then
    n=n+1
    if math.abs(v.Z-entry.z)>10 or a.SeatIndex~=entry.seat then out('BANK_LOST',entry.seat,'seat',vec(v))end
   elseif state<0 or state==8 then
    if state~=entry.state then out('BANK_LOST',entry.seat,state,vec(v))end
   end
   entry.state=state
  end
  if t>reported then
   reported=t+.7
   out('BANK_F',('%.2f %.1f %.1f %.2f %.1f'):format(dt,f.Roll,f.Pitch,f.GLoad,f.Alt),f.bDoorOpen,f.bBelt,n,s.SeatsTaken)
  end
  if dt>29 or f.bCrashed or s.Phase~=3 then
   out('BANK_RESULT',#people,adverse,n,f.bCrashed,s.Phase)
   return true
  end
 end
end
local function poll()if not step()then later(12,poll)end end
later(300,poll)
end
