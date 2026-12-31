-- Append only to an isolated 27809580 loopback QA build. Observe both
-- ends of one flight. Never write a hazard, spawned bag, score or result.
local function testEvents()
 -- Both isolated instances use the friends-only map URL with Steam disabled.
 if '@@SIDE@@'=='host' then
  for _,v in ipairs({{'Next',0x3c8,'Float'},{'Seed',0x3c4,'Int'},{'Last',0x3e0,'Int'}})do
   RegisterCustomProperty({Name='EventQA'..v[1],BelongsToClass='/Script/TrashJet.TJGameMode',
    OffsetInternal=v[2],Type=PropertyTypes[v[3]..'Property']})
  end
 end
 local pulse,inputs=A380.pulse,MP.inputs
 local start,due,done,placed=nil,0,false,nil
 local seen,counts={}, {water=0,bag=0,fire=0}
 local shelves={}
 local function snapshot()
  for _,a in ipairs(FindAllOf('TJItem')or{})do
   if cabinBag(a) and binOf(a) then shelves[name(a)]=loc(a) end
  end
  for _,h in ipairs(FindAllOf('TJHazard')or{})do
   if valid(h) then seen[name(h)]=true end
  end
 end
 local function point(component)
  return valid(component) and vec(component:K2_GetComponentLocation()) or '-'
 end
 local function observe(side,p,t)
  local elapsed=t-start
  for _,h in ipairs(FindAllOf('TJHazard')or{})do
   if valid(h) and (h.Kind==0 or h.Kind==3) then
    local id=name(h)
    if not seen[id] then
     local k=h.Kind==0 and 'fire' or 'water'
     counts[k]=counts[k]+1
     out('EVENT_HAZ',side,h.Kind,vec(loc(h)),point(h.Sphere),id,h.Slot,h.Level,elapsed)
     seen[id]=t
    elseif type(seen[id])=='number' and t-seen[id]>=.35 then
     out('EVENT_VIEW',side,h.Kind,vec(loc(h)),point(h.Visual),id,h.Level,elapsed)
     seen[id]=true
    end
   end
  end
  for _,a in ipairs(FindAllOf('TJItem')or{})do
   if cabinBag(a) and shelves[name(a)] then
    local id=name(a)
    if not seen[id] and math.abs(loc(a).Y)<110 and loc(a).Z<shelves[id].Z-3 then
     counts.bag=counts.bag+1
     out('EVENT_BAG',side,a.Kind,vec(loc(a)),point(a.Mesh),id,a.Seed,elapsed,vec(shelves[id]))
     seen[id]=t
    elseif type(seen[id])=='number' and t-seen[id]>=2 then
     out('EVENT_LATER',side,a.Kind,vec(loc(a)),point(a.Mesh),id,a.Seed,elapsed)
     seen[id]=true
    end
   end
  end
  if elapsed>=22 then
   local volumes=p.SmokeVols
   for i=1,#volumes do
    local v=volumes[i]
    if valid(v) then out('EVENT_FOG',side,i,point(v),v:IsVisible(),vec(v.RelativeScale3D))end
   end
   for _,c in ipairs(FindAllOf('TJCrew'))do
    if c:IsLocallyControlled() then out('EVENT_CREW',side,vec(loc(c)),c.bLost)end
   end
   done=true
   out('EVENT_DONE',side,counts.water,counts.bag,counts.fire)
  end
 end
 -- First stream draw schedules the next event. Second draw selects the
 -- weighted ID in Cycle 1. Native random choices for location and spread
 -- are independent. Loose items can defer a new event. Draw the bin last.
 local draws={{16,825,.6},{1,401,1.5},{7,295,2.4}}
 local index,pending=1,nil
 function A380:pulse(t)
  pulse(self,t)
  if done or t<due or not next(mpSession.users) then return end
  local s,p=self.s,self.p
  if not start then
   if not self.finished or self.seated~=9 then return end
   if not placed then
    placed=t
    for _,c in ipairs(FindAllOf('TJCrew'))do
     c.CharacterMovement:StopMovementImmediately()
     move(c,c:IsLocallyControlled() and 780 or 625,-55,322)
    end
   end
   if t-placed<.8 then return end
   snapshot()
   start=t
   station(7).State=0;station(8).State=0
   s.Day=2;s.Cycle=1;s.Active.Danger=1;s.Phase=3;s.PhaseStart=t
   p.F.Alt=2600;p.F.X=2000;p.F.Speed=84;p.F.Throttle=.76;p.F.DestX=100000
   p.F.bPower=true;p.F.bEng0=true;p.F.bEng1=true;p.F.Fuel=100;p.F.Hull=100
   p.F.APAltitude=2600;p.F.bGear=false;p.F.bDoorOpen=false;p.F.bAP=true
   p.F.bAirborne=true;p.F.bBelt=true
  end
  local row=draws[index]
  if row and t-start>=row[3] then
   local gm=get('TJGameMode')
   if not pending then
    out('EVENT_DRAW',row[1],row[2])
    gm.EventQASeed=row[2];gm.EventQANext=.10
    pending=t
   elseif t-pending>=.35 then
    out('EVENT_LAST',row[1],gm.EventQALast)
    index=index+1;pending=nil
   end
  end
  observe('host',p,t)
  due=t+.065
 end
 function MP:inputs(t)
  inputs(self,t)
  if done or t<due then return end
  if not start and self.s.Phase~=3 then
   if self.s.SeatsTaken==9 then snapshot()end
   due=t+.15
   return
  end
  if not placed then
   self.game.c.CharacterMovement:StopMovementImmediately()
   move(self.game.c,625,-55,322)
   placed=t
  end
  if not start then
   start=t
  end
  observe('guest',self.p,t)
  due=t+.065
 end
end
testEvents()
