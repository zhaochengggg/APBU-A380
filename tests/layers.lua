-- 02 isolated fixture. Test the native use loop, running contact, passenger
-- reactions, and wandering/return on both floors. The guest observes replication.
local function levels()
 if '@@SIDE@@'=='guest' then
  local inputs=MP.inputs
  local nextAt,start,placed=0,nil,false
  function MP:inputs(t)
   inputs(self,t)
   if t<nextAt then return end
   if not placed then
    move(self.game.c,1150,-120,322);placed=true
   end
   if self.s.Phase~=3 then return end
   start=start or t
   for _,h in ipairs(FindAllOf('TJHazard')or{})do
    if valid(h) and h.Kind==0 and math.abs(loc(h).X-22)<1 then
     out('LAYER_REMOTE',t-start,h.Level,vec(loc(h)))
    end
   end
   if t-start>6.4 then out('LAYER_DONE','guest');nextAt=1e10 else nextAt=t+.25 end
  end
  return
 end
 for _,v in ipairs({{'TJGameMode','Next',0x3c8,'Float'},{'TJGameMode','Seed',0x3c4,'Int'},{'TJGameMode','Last',0x3e0,'Int'},
 {'TJPassenger','WaitUntil',0xb7c,'Float'},{'TJPassenger','Stuck',0xb8c,'Float'},{'TJPassenger','Scare',0xbc0,'Float'},{'TJPassenger','Type',0x928,'Int'},{'TJPassenger','Panic',0xbd4,'Byte'},
 {'TJHazard','Cooldown',0x30c,'Float'}})do
  RegisterCustomProperty({Name='LayerQA'..v[2],BelongsToClass='/Script/TrashJet.'..v[1],OffsetInternal=v[3],Type=PropertyTypes[v[4]..'Property']})
 end
 local savedSpeed={}
 local before=A380.pulse
 local st,due,fire,water,crew=0,0,nil,nil,{}
 local function getpath(a)
  local path=''
  for i=1,math.min(a.CabinPathCount,6)do
   local bit=a.CabinPath[i]
   if bit then path=path..string.format('/%.1f',(string.unpack('<d',string.pack('<i8',bit))))end
  end
  return path
 end
 function A380:pulse(t)
  before(self,t)
  if t<due or st>34 or not next(mpSession.users) then return end
  local p,s,c,pc=self.p,self.s,self.c,self.pc
  local gm=get('TJGameMode')
  local function at(x,y,z,pitch,yaw)
    c.CharacterMovement:StopMovementImmediately();move(c,x,y,z);pc:SetControlRotation(R(pitch,yaw))
  end
  if st==0 then
   station(7).State=0;station(8).State=0
   s.Day=2;s.Cycle=1;s.Active.Danger=1;s.Phase=3;s.PhaseStart=t
   p.F.Alt=2600;p.F.X=2000;p.F.Speed=84;p.F.Throttle=.76;p.F.DestX=100000
   p.F.bPower=true;p.F.bEng0=true;p.F.bEng1=true;p.F.Fuel=100;p.F.Hull=100
   p.F.APAltitude=2600;p.F.bGear=false;p.F.bDoorOpen=false;p.F.bAP=true
   p.F.bAirborne=true;p.F.bBelt=true
   for _,a in ipairs(FindAllOf('TJPassenger'))do
    if #crew>=4 then break end
    if a.PState==0 then
     local i=({1,19,0,18})[#crew+1]
     local seat=plan.seats[i+1]
     a.SeatIndex=i;a.bSelected=true;a.GateStage=3;a.PState=3;a.bAsleep=false
     move(a,seat.x,seat.y,seat.z+68)
     crew[#crew+1]=a
    end
   end
   for _,a in ipairs(FindAllOf('TJItem'))do
    if a.Kind==1 then local v=loc(a);at(v.X,v.Y+90,322,-4,-90);c:ServerGrab(a,v);break end
   end
  else
   out('LAYER_STEP',st,gm.LayerQALast,vec(loc(c)),vec(c:GetVelocity()),valid(c.Held) and c.Held.Kind or -1,
    valid(fire) and fire.Level or -1,valid(water) and water.LayerQACooldown or -1)
   for j,a in ipairs(crew)do
    if j>2 or st<4 then out('LAYER_PAX',st,j,a.PState,vec(loc(a)),a.LayerQAStuck,a.LayerQAScare,a.CabinNext,a.CabinPathCount,getpath(a))end
   end
   local function leave(i,x,y,seconds)
    local a=crew[i]
    move(a,x,y,i%2==1 and 318 or 542)
    a.PState=4;a.LayerQAWaitUntil=t+seconds;a.LayerQAType=0;a.LayerQAPanic=0
    a.CabinPathCount=0;a.CabinNext=0
   end
   if st==1 then
    leave(1,588,-55,1.3);leave(2,588,-55,1.3)
    gm.LayerQASeed=825;gm.LayerQANext=.10
   elseif st==2 then
    -- Script only establishes the two test hazards, never the result.
    fire=spawn(p,'TJHazard',22,-55,252,function(a)a.Kind=0;a.Level=.54 end)
    at(-70,-55,544,-72,0)
   elseif st==3 then
    c:ServerUse(true)
   elseif st==5 then c:ServerUse(false);at(-245,-55,322,-19,0)
   elseif st==6 then c:ServerUse(true)
   elseif st==8 then
    c:ServerUse(false)
    at(-482,-60,153,0,0)
    water=spawn(p,'TJHazard',-395,-60,251,function(a)a.Kind=3;a.Level=1 end)
   elseif st==9 or st==11 then
    at(-422,-60,st==9 and 153 or 319,0,0)
    c.CharacterMovement.Velocity=V(600,0,0)
   elseif st==13 then
    -- Temporarily impede one passenger on each floor and advance only
    -- the stuck timer. The game decides whether and where to recover.
    leave(3,428,-54,2.6);leave(4,428,-54,2.6)
    for i=3,4 do
     local m=crew[i].CharacterMovement
     savedSpeed[i]=m.MaxAcceleration
     m:StopMovementImmediately()
     m.MaxAcceleration=0
    end
   elseif st==14 then
    for i=3,4 do
     local a=crew[i];a.LayerQAStuck=3.49
     out('LAYER_STOP',i,a.CharacterMovement.MaxAcceleration,vec(loc(a)),vec(a:GetVelocity()))
    end
   elseif st==16 then
    for i=3,4 do crew[i].CharacterMovement.MaxAcceleration=savedSpeed[i] end
   elseif st==34 then out('LAYER_DONE','host') end
  end
  st=st+1;due=t+((st==10 or st==12) and .11 or .4)
 end
end
levels()
