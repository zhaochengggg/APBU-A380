-- Append to an Awake build in the local pair fixture only. Both endpoints
-- must see the moving body, a real crash flag and the game's result line.
do
 local side='@@SIDE@@'
 local eco='@@CASE@@'=='ecosystem'
 local seed=eco and 82381 or 82373
 local start,primed,seen,crashed,meal,grip
 local function tick()
  local m=mpSession
  if not m or not m.running then later(240,tick);return end
  local s,p,g=m.s,m.p,m.game
  local f,t=p.F,now(s)
  if m.host and not primed and next(m.users)then
   start=start or t
   if t-start>1.2 then
    primed=true
    station(7).State=0;station(8).State=0
    local st=station(1);local v=loc(st)
    move(g.c,v.X-42,v.Y+21,plan.baseZ+72)
    g.pc:SetControlRotation(R())
    g.c:ServerInteract(st)
    assert(valid(g.c.Seat),'pilot seat')
    s.Day=1;s.HereBiome=3;s.Active.Danger=1;s.Active.Biome=3
    s.Active.DistanceKm=45;s.Active.Seed=seed;s.Active.bTame=1
    s.Phase=3;s.PhaseStart=t
    f.Alt=2360;f.X=9260;f.Y=0;f.Speed=115;f.Heading=0;f.Pitch=0;f.Roll=0;f.Throttle=.6;f.DestX=45000
    f.bPower=true;f.bEng0=true;f.bEng1=true;f.Fuel=1;f.Hull=100
    f.bGear=false;f.bFlaps=false;f.bDoorOpen=false;f.bAirborne=true;f.bBelt=true
    f.bAP=true;f.APAltitude=2360;f.APHeading=0
    gs:SetGlobalTimeDilation(p,2)
   end
  end
  local q=m.awake
  if q and not seen and q.age>=20 then
   assert(q.age<25 and q.z>2200 and q.x<16100 and q.x>14800)
   assert(m.awakeView.visible and q.gate.x==29475)
   local slot=m.awakeView.slots[q.active]
   assert(slot.kind==q.sites[q.active].kind and slot.open==1)
   assert(m.awakeView.bite==Awake.forms[slot.kind] and (eco or m.awakeView.bite.name=='ash'))
   out('AW_VIEW',side,q.seed,q.active,q.x,q.z,m.awakeView.bite.name)
   seen=true
  end
  if eco and q and q.event then
   local e,c=q.event,m.awakeView.creature
   if e.result=='locked' and not meal and q.age>22 then
    assert(q.taken and q.wind==0 and c.bell.o:IsVisible() and c.arms.o:IsVisible())
    out('AW_MEAL',side,q.age,q.size)
    meal=true
   elseif e.result=='grip' and not grip then
    assert(q.size==0 and m.awakeView.gone and c.hand.o:IsVisible() and c.portal.o:IsVisible())
    assert(not c.arms.o:IsVisible())
    out('AW_GRIP',side,q.age,e.x,e.y,e.z,f.X,f.Y,f.Alt)
    grip=true
   end
  end
  if f.bCrashed and not crashed and q and q.hit then
   out('AW_CRASH',side,q.hit)
   crashed=true
  end
  if s.Phase==6 and #s.Results>0 then
   out('AW_DONE',side,s.ResultTotal,s.Results[1].Label:ToString())
   return
  end
  later(43,tick)
 end
 later(500,tick)
end
