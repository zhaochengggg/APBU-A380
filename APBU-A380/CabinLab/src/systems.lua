-- Use the original item actors, trigger volumes and station callbacks whenever available.
local function deckSystems(p,s,c,pc)
 local A=planeState
 local function tick(t,who,ctrl)
  c=who or c;pc=ctrl or pc
  if not valid(c)or not valid(pc)or not valid(p)or not valid(s)then return end
  local q=loc(c)
  local climber=c
  if A.crew and not valid(c.ClimbLadder)then
   for _,other in ipairs(FindAllOf('TJCrew')or{})do
    if valid(other.ClimbLadder)then climber=other;break end
   end
  end
  selectRail(A,climber,climber==c and q or loc(climber))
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
     if not parked and (not A.crew or A.crew.host)then r.station.State=0 end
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
 end
 return tick
end
