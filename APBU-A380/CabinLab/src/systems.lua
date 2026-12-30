-- Use the original item actors, trigger volumes and station callbacks whenever available.
local function deckSystems(p,s,c,pc)
 local A=planeState
 local function tick(t,who,ctrl)
  c=who or c;pc=ctrl or pc
  if not valid(c)or not valid(pc)or not valid(p)or not valid(s)then return end
  -- A joining client can already have its eleven smoke components before
  -- the layout loads. Fit the existing set exactly once after creation.
  -- TJPlane still decides when they are visible and how dense the fog is.
  if not A.smokeFitted and #p.SmokeVols==11 then
   local hold=plan.hull[3]
   local z=(hold[3]+plan.roofZ)/2
   local radius=math.max(plan.width/2,z-hold[3])
   local aft,front=hold[1]+radius,plan.hull[1][2]-radius
   local scale=.38*radius/190
   local count=0
   for i=1,11 do
    local volume=p.SmokeVols[i]
    if valid(volume)then
     put(volume,aft+(i-1)*(front-aft)/10,0,z)
     volume:SetRelativeScale3D(V(scale,scale,scale))
     count=count+1
    end
   end
   A.smokeFitted=count==11
  end
  local q=loc(c)
  local climber=c
  if A.crew and not valid(c.ClimbLadder)then
   for _,other in ipairs(FindAllOf('TJCrew')or{})do
    if valid(other.ClimbLadder)then climber=other;break end
   end
  end
  selectRail(A,climber,climber==c and q or loc(climber))
  syncDoors(t)
  local parked=s.Phase<=1 or s.Phase==5
  if parked~=A.parked then
   for _,o in ipairs(A.apronLight)do o:SetVisibility(parked,false)end
   for _,o in ipairs(A.ground)do o:SetCollisionEnabled(parked and 3 or 0)end
   if A.meshes then
    for k,o in pairs(A.meshes)do if k:find('^Ground')then o:SetVisibility(parked,false)end end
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
