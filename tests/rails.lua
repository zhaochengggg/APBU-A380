-- An unmodified gamepad axis exercises native climb movement. Only the
-- initial setup places the crew. Never move a player while on the ladder.
do
for _,u in ipairs({{0xc98,"Travel","Float"},{0xc9c,"Axis","Float"},{0xc08,"PromptSize","Int"},{0xc00,"AimAction","Str"},{0xc20,"AimKey","Str"}})do
 RegisterCustomProperty({Name="Lab"..u[2],BelongsToClass="/Script/TrashJet.TJCrew",OffsetInternal=u[1],Type=PropertyTypes[u[3]..'Property']})
end
for _,u in ipairs({{0x738,"TestControl","Byte"},{0x740,"TestLateral","Int64"},{0x748,"TestVertical","Int64"}})do
 RegisterCustomProperty({Name="Lab"..u[2],BelongsToClass="/Script/TrashJet.TJPlayerController",OffsetInternal=u[1],Type=PropertyTypes[u[3]..'Property']})
end
local st,at,last,joined,start=0,0,0,false,nil
local midway={}
local remote='@@SIDE@@'=='guest'
local function tick()
 local m=mpSession;local g=m and m.game
 if not g or not m.running then return end
 local p,s,c,pc=g.p,g.s,g.c,g.pc
 local t=now(s)
 local A=planeState;local h=plan.hatch;local w=plan.service.ladder
 if not remote and not next(m.users)then return end
 local function step(n)st=n;at=t;last=0 end
 local function stick(v)pc.LabTestVertical=doubleBits(v);pc.LabTestControl=v==0 and 0 or 1 end
 local other
 for _,a in ipairs(FindAllOf('TJCrew')or{})do if name(a)~=name(c) and valid(a)then other=a end end
 if not other then return end
 if st==0 then
  if remote and s.Phase~=1 then return end
  assert(pc.LabTestControl==0 and pc.LabTestVertical==0 and pc.LabTestLateral==0)
  if not remote then
   s.Phase=1;s.PhaseStart=t
   move(other,h.x+80,h.y,h.q+69)
   move(c,w.x,w.path[1][2]+49,w.foot+70)
   pc:SetControlRotation(R(0,-90))
  else move(c,h.x+80,h.y,h.q+69);pc:SetControlRotation(R(0,198))end
  start=t;step(1)
 end
 local sz=c.LabPromptSize
 local what=sz>0 and sz<400 and c.LabAimAction:ToString()or '-'
 local function log(k)
  out('RQ',k,st,('%.2f'):format(t-start),vec(loc(c)),name(c.ClimbLadder),c.LabTravel,c.LabAxis,A.lidOpen,A.innerRail,c.LabAimKey:ToString(),what,vec(loc(other)),name(other.ClimbLadder))
 end
 if t-start<.9 and st==1 and loc(other).Z<h.q and not remote then move(other,h.x+80,h.y,h.q+69)end
 if t-start<.9 and st==1 and loc(c).Z<h.q and remote then move(c,h.x+80,h.y,h.q+69)end
 if t>last then log('read');last=t+.31 end
 if t-start>36 then error("ladder timeout")end
 local dt=t-at
 if not remote and st==1 then
  if valid(other.ClimbLadder) then joined=true end
  if not valid(other.ClimbLadder) and joined and loc(other).Z>490 and loc(other).Z<580 and t-start>5 then
   log('GUEST_BACK');step(2)
  end
 elseif (remote and st==1)or st==2 or st==4 then
  if dt>1.02 then
   log('HUD')
   if c.LabAimKey:ToString()=='E' and what:find('梯',1,true) then
    c:ServerInteract(A.nativeLadder);step(st==4 and 5 or 3)
   elseif dt>2 then error('no native ladder prompt')end
  end
 elseif st==3 or st==5 then
  if valid(c.ClimbLadder)then
   local v=loc(c)
   local low=remote and h.q or w.foot
   if v.Z>low+118 and v.Z<h.ht+15 and math.abs(c.LabAxis)>.9 then
    assert((not not A.lidOpen)==remote and (not not A.innerRail)==remote,'wrong rail or lid')
    midway[st]=true
   end
   if dt>.25 then stick(st==3 and 1 or -1)end
  elseif dt>.53 then
   stick(0);log('OFF')
   assert(midway[st] and not c.bLost,'missing native travel')
   if st==3 then
    assert(math.abs(loc(c).Z-plan.roofZ-68)<6,'upper landing')
    if remote then pc:SetControlRotation(R(-54,-160))else pc:SetControlRotation(R(-53,90))end
    step(4)
   else
    local low=remote and h.q or w.foot
    assert(math.abs(loc(c).Z-low-68)<12,'lower landing')
    return true
   end
  end
 end
end
local function poll()
 if tick()then out('RAIL_DONE',remote and 'guest' or 'host',st)else later(22,poll)end
end
later(300,poll)
end
