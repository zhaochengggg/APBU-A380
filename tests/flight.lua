-- Sparse 80 m TJOutsideWorld test tiles. No live mesh, autopilot or
-- financial state is written by this check.
local function checkApproach()
 local function test(y,h,roll,mountain,missing)
  local f={bPower=true,bAirborne=true,bEng0=true,bEng1=true,bAP=true,Alt=1000,APAltitude=1000,
   Heading=h,APHeading=h,VS=0,Speed=110,Throttle=.5,Roll=roll,Y=y,X=0,DestX=8000}
  local tiles={}
  for start=0,8000,3200 do
   local count=math.min(40,(8000-start)//80)
   local stride=count*6+8
   local n=stride*160
   local vertices=setmetatable({[n]={Position={Y=632000}}},{
    __len=function()return n end,
    __index=function(_,i)
     local row=(i-1)//stride
     local j=((i-1)%stride-4)//6
     if i%stride==1 then j=0 end
     local dx,dy=j*80,(row-80)*80
     local high=start+dx==1600 and dy==mountain
     return {Position={X=dx*100,Y=dy*100,Z=high and 190000 or 0}}
    end})
   if not missing or start~=3200 then
    tiles[#tiles+1]={IsValid=function()return true end,GetNumSections=function()return 1 end,
     RelativeLocation={X=start*100},ProcMeshSections={{ProcVertexBuffer=vertices}}}
   end
  end
  local panel=Flight.new({})
  panel.phase=3
  panel.ops.strip,panel.ops.missed=FlightOps.terrainProfile(f,tiles)
  panel.ops.scanAt=2
  panel:route(f,1,3)
  panel:control(f,1,true,'Set5')
  panel:drive(f,1,.04,3)
  return panel,f
 end
 for _,s in ipairs({1,-1})do
  local p,f=test(4000*s,0,0,3360*s)
  assert(p.floor==2150 and p.blocked and p.alignFirst and not p.app and f.APAltitude==1000)
  p,f=test(4000*s,0,0,nil)
  assert(not p.app and p.alignFirst and f.APAltitude==1000)
  -- Even on centreline, a turn away from the runway sweeps other rows.
  p,f=test(0,20*s,18*s,240*s)
  assert(p.floor==2150 and p.blocked and not p.app and f.APAltitude==1000)
 end
 local p,f=test(0,0,0,nil,true)
 assert(not p.ops.strip and not p.app and f.APAltitude==1000)
 p,f=test(0,0,0,3360)
 assert(p.app and not p.blocked and f.APAltitude<1000 and f.APHeading==0)
 f.Y=4000;p:route(f,1.1,3);p:drive(f,1.1,.04,3)
 assert(not p.app and not f.bAP and not p.spd)
end
checkApproach()

-- Exercise control transitions on a scratch table, before touching the
-- real plane. These checks are separate from host/guest replication.
local function checkControls()
 local f={bPower=true,bAirborne=true,bEng0=true,bEng1=true,bAP=true,
  Alt=2600,APAltitude=2600,Heading=359,APHeading=-1,VS=0,Speed=110,Throttle=.5}
 local panel=Flight.new({})
 assert(not panel.voice and panel.targets[1]==90)
 for _,pair in ipairs({{0,90},{24,114},{-12,78},{-91,359},{-90,0},{-180,270}})do
  assert(FlightOps.compass(pair[1])==pair[2] and FlightOps.axis(pair[2])==pair[1])
 end
 panel.phase=3
 local t=0
 local function key(k)
  t=t+.2
  panel:control(f,t,true,k)
 end
 key('ScrollLock');assert(panel.voice);key('ScrollLock');assert(not panel.voice)
 f.APHeading=-91
 key('Up1');key('Set1')
 assert(f.APHeading==-90 and panel.targets[1]==0)
 key('Clear1');key('Up1');key('Set1')
 assert(f.APHeading==0 and panel.targets[1]==90)
 key('Up2');key('Down3')
 assert(f.APAltitude==2600 and panel.edits==6)
 key('Set2');key('Set3')
 assert(not panel.vs and panel.alt==2700)
 key('Up3');key('Up3');key('Set3')
 panel:drive(f,t,.04,3)
 assert(panel.vs==1 and f.APAltitude>2600 and f.APAltitude<2700)
 key('Down2')
 f.Alt=2699
 panel:drive(f,t,.04,3)
 assert(not panel.vs and f.APAltitude==2700 and panel.targets[2]==2600)
 key('Set4');key('Set4')
 panel:drive(f,t,.04,3)
 f.Throttle=.48 -- Native AP's final correction on disconnect.
 f.bAP=false;panel:drive(f,t,.04,3)
 panel:drive(f,t,.04,3)
 assert(panel.spd==214 and not panel.heading and not panel.alt)
 for _,input in ipairs({-.0075,.0075})do
  local manual=f.Throttle+input
  f.Throttle=manual
  panel:drive(f,t,.04,3)
  assert(not panel.spd and not panel.bias and f.Throttle==manual)
  panel:drive(f,t,.04,3)
  assert(not panel.spd and panel.targets[4]==214 and f.Throttle==manual)
  key('Set4')
  panel:drive(f,t,.04,3);panel:drive(f,t,.04,3)
  assert(panel.spd==214 and f.Throttle~=manual)
 end
 f.bAP=true;f.APAltitude=f.Alt;f.APHeading=9
 panel:drive(f,t,.04,3)
 assert(f.APHeading==9 and f.APAltitude==2699 and panel.targets[1]==90)
 key('Set2');key('Down3');key('Down3');key('Set3')
 assert(panel.vs==-2)
 key('Clear3')
 assert(not panel.vs and f.APAltitude==2600)
 key('Set7')
 assert(not panel.alt and f.APAltitude==2699 and panel.spd==214)
 key('Clear4')
 assert(not panel.spd)
 key('Up2');key('Set6')
 assert(not f.bAP and panel.targets[2]==2800)
 -- A 2600 m cruise formerly had 16.5 km or less and a 19% descent.
 f.Alt=2600;f.DestX=81840;f.X=f.DestX-27000;f.Y=0;f.Heading=0;f.Roll=0
 f.bAP=true;f.APHeading=0
 panel:route(f,t,3)
 assert(panel.descent and panel.delta<0 and panel.call=='进入下降段')
 panel.ops.way={{x=f.X+1000,y=1000}}
 panel.ops:weather(f,.04);assert(panel.ops.course==135)
 key('Up1');key('Up3');key('Set5');panel:drive(f,t,.04,3)
 assert(panel.app and panel.edits & 7==0 and not panel.vs and f.APAltitude==2600)
 assert(panel.call=='进近已接通' and f.APHeading==0)
 f.X=f.DestX-8000;f.Alt=730
 panel:route(f,t,3);panel:drive(f,t,.04,3)
 assert(math.abs(Flight.path(8000)-689.536)<.01 and f.APAltitude<Flight.path(8000))
 f.X=f.DestX-6000;f.Alt=495
 panel:route(f,t,3);assert(panel.call=='500')
 f.X=f.DestX-2400
 panel:route(f,t,4);panel:drive(f,t,.04,4)
 assert(panel.guide:find('距离不足') and math.abs(Flight.path(2400)-133.096)<.01)
 f.bGpws=true;panel:drive(f,t,.04,4)
 assert(not f.bAP and not panel.app);f.bGpws=false
 -- Even a lower second ridge can leave too little distance to descend.
 f.bAP=true;f.Alt=2600;f.X=f.DestX-12000
 panel.ops.strip={{d=9920,z=2236},{d=2720,z=1158}}
 panel:route(f,t,3);key('Set5');panel:drive(f,t,.04,3)
 assert(panel.basin and panel.app and f.APAltitude==2486)
 local packet=Deck.encode({selection=5,targets=panel.targets,app=true,descent=true,
  serial=1,edits=0,terrain='1',floor=panel.floor})
 local peer=Deck.decode(packet)
 assert(peer and peer.floor==2486 and peer.terrain=='1' and peer.app)
 f.X=f.DestX-3200;f.Alt=1500
 panel:route(f,t,4);panel:drive(f,t,.04,4)
 assert(panel.basin and panel.app and f.APAltitude==1267)
 f.X=f.DestX-2000
 panel:route(f,t,4);panel:drive(f,t,.04,4)
 assert(not panel.app and not f.bAP and panel.call:find('盘旋'))
 f.bAP=true;f.X=f.DestX-3200;f.Alt=350
 panel:route(f,t,4);key('Set5');assert(panel.blocked and not panel.app)
 panel.ops.strip=nil;panel.ops.scanAt=t+1;panel:route(f,t,4);key('Set5')
 assert(not panel.app and panel.notice:find('地形数据不全'))
 panel.ops.scanAt=nil
 f.X=f.DestX-11000;f.Alt=350
 panel.ops.strip={{d=10000,z=400}}
 panel:route(f,t,3);assert(panel.blocked and panel.floor==650)
 panel.ops.strip=nil;panel:route(f,t,3)
 -- Both tick orders at the 1 km handoff, and the separate height limit.
 f.Y=0
 for _,limit in ipairs({{false,995,200},{true,995,200},{true,1750,100}})do
  f.bAP=true;f.Alt=210
  panel.descent=true;panel.distance=1700
  key('Set4');key('Set5');panel:drive(f,t,.04,4)
  assert(f.bAP and panel.app and panel.spd)
  f.bAP,panel.distance,f.Alt=table.unpack(limit)
  panel:drive(f,t,.04,4)
  assert(not f.bAP and not panel.app and not panel.spd)
 end
 -- Both seated eyes can aim at all seven printed controls. The radio
 -- line and buttons below the panel must not acquire a wheel target.
 for _,y in ipairs({-60,60})do
  local eye={X=plan.pilot.x+17,Y=y,Z=plan.baseZ+146+plan.pilot.eyeLift}
  local function aim(x,z)
   local u,v,w=plan.pilot.dx+1250.5+(z-114)*.428-eye.X,x-y,plan.baseZ+z-eye.Z
   local n=math.sqrt(u*u+v*v+w*w)
   return Instruments.hit(eye,{X=u/n,Y=v/n,Z=w/n})
  end
  for i,x in ipairs({-33,-14,5,22})do assert(aim(x,139)==i)end
  assert(aim(37,139)==7 and aim(37,136)==5 and aim(37,133)==6)
  assert(not aim(0,133) and not aim(10,125))
 end
end
checkControls()

-- Only appended by the isolated local test. Start clean, far from the
-- airfield, then exercise the actual pilot seat, AP and short-field final.
local function flightTest()
 local side='@@SIDE@@'
 local basin='@@CASE@@'=='basin'
 local phase,start,sample=0,0,0
 local function log(t,p,stage)
  local f=p.F
  -- The shipping renderer is disabled in this fixture. Inspect the
  -- actual values feeding each seat without adding any replication.
  local d=Instruments.sample(mpSession.game,t)
  if d.power then
   assert(math.abs(d.ias-f.Speed*3600/1852)<=.501 and math.abs(d.alt-f.Alt)<=.501)
   assert(d.vs==f.VS and d.status==nil)
   assert(d.roll==f.Roll and d.pitch==f.Pitch and d.ap==f.bAP)
   assert(d.gear==f.bGear and d.flaps==f.bFlaps and math.abs(d.fuel-100*f.Fuel)<=.501)
   if d.dx then
    assert(d.dx==f.DestX-f.X and d.y==f.Y)
    out('PANEL_CHECK',side,d.ap,d.gear,d.flaps,d.dx,d.ias,d.alt,d.fuel)
   end
  end
  reportAttitude(p)
  out('FLT',stage,t,f.X-f.DestX,f.Y,f.Alt,f.Speed,f.Roll,f.Pitch,
      f.Heading,f.VS,f.YokeX,f.YokeY,f.bAP,f.bAirborne,f.bCrashed,f.Hull)
 end
 if side=='guest' then
  local original=MP.inputs
  local buttons={}
  for i,k in ipairs(Deck.commands)do buttons[k]=i end
  local step=0
  function MP:inputs(t)
   original(self,t)
   local f=self.p.F
   -- Make an uncommitted edit from the real right seat. Wait for the
   -- host's confirmation before restoring the initial target.
   local g=self.game
   local v=g.guidance
   if Flight.pilot(g.c) and v and g.c.Seat.Kind==2 and not basin then
    if step==0 and v.selection==1 then
     self:sendPilot(1);step=1
    elseif step==1 and v.selection==2 then
     self:sendPilot(2);step=2
    elseif step==2 and v.targets[2]==2700 and v.edits==2 then
     out('DECK_ACK',side,v.selection,v.targets[2])
     self:sendPilot(buttons.Up4);step=3
    elseif step==3 and v.targets[4]==215 and v.edits==10 then
     out('WHEEL_ACK',side,v.selection,v.targets[2],v.targets[4])
     self:sendPilot(buttons.Down4);step=4
    elseif step==4 and v.targets[4]==214 then
     self:sendPilot(buttons.Down2);step=5
    end
   end
   if t>=sample and self.s.Phase>=3 and phase<3 then
    log(t,self.p,'peer')
    sample=t+.15
    if f.bAirborne and f.Alt<100 then phase=2 end
    if phase==2 and not f.bAirborne and v and (v.radio or ''):find('着陆 ',1,true)==1 then
     out('DECK_TOUCH',side,v.radio)
     phase=3;out('FLT_END',side)
    end
   end
  end
  return
 end
 local original=A380.pulse
 local function limit(v)return math.max(-1,math.min(1,v))end
 local function smooth(v)
  local a=math.max(0,math.min(1,v));return a*a*(3-2*a)
 end
 local last,leg,turned=nil,0,0
 -- Fly the mountain segment solely with normalised stick and throttle.
 -- Integrate actual heading, not a timer or the requested turn rate.
 local function steer(t,c,f)
  local d=f.DestX-f.X
  local head=(f.Heading+180)%360-180
  local roll,pitch=f.Roll,f.Pitch
  local rp,rq=0,0
  if last and t>last.t then
   rp=(roll-last.roll)/(t-last.t);rq=(pitch-last.pitch)/(t-last.t)
   if leg==1 then turned=turned-((head-last.h+180)%360-180)end
  end
  last={roll=roll,pitch=pitch,t=t,h=head}
  if leg==0 and d<=1050 then leg=1;out('FLT_IN',t,d,f.Alt,f.Speed)end
  if leg==1 and turned>717 and math.abs(roll)<4 then
   leg=2;out('FLT_OUT',t,d,f.Alt,f.Speed,turned,f.Y,head)
  end
  local bank,slope=0,0
  if leg==0 then
   slope=.19+(f.Alt-1085-(d-1050)*.19)/1000
   bank=limit((-head-f.Y*.13)*.25)*8
  elseif leg==1 then
   bank=-math.min(35,math.max(-6,(720-turned-1.1)*3.5))
   local arc=math.rad(720-turned)*386+115
   slope=.206+(f.Alt-74-arc*.206)/math.max(410,arc)
  else
   local h=math.deg(math.atan(-f.Y/math.max(170,math.min(360,d+100))))
   bank=limit((h-head)/5)*16
   -- Leave room for pitch / VS lag during the round-out over the ledge.
   slope=(f.Alt-3.4)/math.max(80,d)
  end
  local aim=-math.deg(math.asin(math.min(.32,math.max(.025,slope))))
  if leg==2 and f.Alt<11 then aim=f.Alt>4 and -2.1 or -1.6 end
  local cos=math.cos(math.rad(roll))
  local authority=math.max(.76,math.min(1.05,f.Speed*f.Speed/9025))
  local centre=roll*(.16+.00017222225*roll*roll)
  local x=(centre+(2.45*(bank-roll)-.39*rp)/.62)/((46+18*smooth((math.abs(roll)-25)/50))*authority)
  local trim=.25*(1.5-pitch)*(1-smooth(math.abs(f.YokeY)/.25))
  local y=(2.55*(aim-pitch)-.34*rq+3*(1-cos)-trim)/(12.6*authority*cos)
  if leg==2 and f.Alt<11 then y=(aim-pitch)*.27-.09 end
  local need=f.Speed*f.Speed*.00051423+9.81*math.sin(math.rad(pitch))+2/cos-2
  local throttle=need/7+((leg==2 and 67 or 68)-f.Speed)*.058
  c:ServerPilot({X=limit(x),Y=limit(y)},f.Alt<6 and -1 or limit((throttle-f.Throttle)*5),false)
 end
 local peer,ack,wheelAck
 function A380:pulse(t)
  original(self,t)
  if phase==5 or not next(mpSession.users) then return end
  local s,c,p=self.s,self.c,self.p
  local f=p.F
  if phase==0 then
   if not basin then
    if not peer then
     if not self.fd then return end
     f.bPower=true
     for _,crew in ipairs(FindAllOf('TJCrew')or{})do
      if mpSession.users[name(crew)]then
       peer=crew
       local st=station(2);local pos=loc(st)
       move(peer,pos.X-42,pos.Y-21,plan.baseZ+72)
       peer:ServerInteract(st)
       out('RIGHT_SEAT',Flight.pilot(peer))
       start=t
       break
      end
     end
     return
    end
    if self.fd.targets[2]==2700 and not ack then
     out('DECK_ACK',side,self.fd.selection,self.fd.targets[2])
     ack=true
    end
    if self.fd.targets[4]==215 and not wheelAck then
     out('WHEEL_ACK',side,self.fd.selection,self.fd.targets[2],self.fd.targets[4])
     wheelAck=true
    end
    if t-start<6 and (not wheelAck or self.fd.targets[2]~=2600)then return end
    if Flight.pilot(peer)then peer:ServerInteract(station(2))end
   end
   station(7).State=0;station(8).State=0
   local pilot=station(1);local v=loc(pilot)
   move(c,v.X-42,v.Y+21,plan.baseZ+72)
   self.pc:SetControlRotation(R(0,0,0))
   c:ServerInteract(pilot)
   assert(valid(c.Seat),'pilot seat')
   s.Day=1;s.HereBiome=3;s.Active.Danger=3;s.Active.Biome=6
   s.Active.DistanceKm=81.84;s.Active.Seed=82373;s.Active.bTame=0
   s.Phase=3;s.PhaseStart=t
   f.Alt=2600;f.X=5500;f.Speed=116;f.Throttle=.55;f.DestX=81840
   f.bPower=true;f.bEng0=true;f.bEng1=true;f.Fuel=1;f.Hull=100
   f.bGear=false;f.bFlaps=false;f.bDoorOpen=false;f.bAirborne=true;f.bBelt=true
   f.bAP=false
   out('FLT_SETUP',s.Active.Biome,f.DestX,name(c.Seat))
   phase=1;start=t
  end
  local age=t-start
  if t>=sample then log(t,p,phase);sample=t+(basin and phase==4 and .25 or .04)end
  assert(not f.bCrashed and valid(c.Seat),'lost aircraft or pilot')
  if phase==1 then
   if age<1.45 then c:ServerPilot({X=1,Y=.52},0,false)
   elseif age<2.8 then c:ServerPilot({X=-1,Y=-.52},0,false)
   else
    c:ServerPilot({X=0,Y=0},0,false)
    start=t;phase=2
   end
  elseif phase==2 and age>.36 then
   f.APHeading=f.Heading+38;f.APAltitude=f.Alt
   f.bAP=true;phase=3;start=t
  elseif phase==3 and age>3.6 and not basin then
   -- Test the actual AUTO switch and the game's own trip, without APP
   -- writing bAP on our behalf. Keep clear of terrain for this check.
   if f.bAP then c:ServerInteract(station(3))end
   assert(not f.bAP)
   f.X=f.DestX-1220;f.Y=0;f.Roll=0;f.Heading=0;f.Pitch=0
   f.Alt=2600;f.Speed=110
   phase=6;start=t
  elseif phase==6 and age>.25 then
   c:ServerInteract(station(3))
   assert(f.bAP,'AUTO denied above 1 km')
   phase=7
  elseif phase==7 and f.DestX-f.X>960 then
   if f.DestX-f.X>1010 then assert(f.bAP,'AUTO released early')end
   assert(age<5,'AUTO boundary timeout')
  elseif phase==7 or (basin and phase==3 and age>3.6)then
   if not basin then
    assert(not f.bAP,'AUTO did not disconnect')
    c:ServerInteract(station(3))
    assert(not f.bAP,'AUTO accepted below 1 km')
    out('AUTO_LIMIT',f.DestX-f.X)
   end
   -- New initial condition. All subsequent changes use the pilot input.
   s.Phase=4;s.PhaseStart=t
   f.bAP=false;f.X=f.DestX-770;f.Y=0;f.Alt=54;f.Pitch=-4
   f.VS=-4.65;f.Heading=0;f.Roll=0;f.Speed=67;f.Throttle=.24
   f.bGear=true;f.bFlaps=true
   if basin then
    f.X=f.DestX-4800;f.Alt=1800;f.Speed=68;f.Pitch=-11;f.VS=-13;f.Throttle=.08
    gs:SetGlobalTimeDilation(s,3.5)
   end
   start=t;phase=4
  elseif phase==4 then
   if not f.bAirborne then
    log(t,p,'contact');out('FLT_END',side);phase=5;return
   end
   if basin then
    assert(age<180,'basin timed out')
    steer(t,c,f)
    return
   end
   assert(age<24,'final timed out')
   local target=f.Alt>14 and -4 or (f.Alt>4 and -2.1 or -1.6)
   local heading=(f.Heading+180)%360-180
   local bank=math.max(-9,math.min(9,(-f.Y*.16-heading)*3))
   local power=f.Alt<6 and -1 or limit((.26+(67-f.Speed)*.04-f.Throttle)*5)
   c:ServerPilot({X=limit((bank-f.Roll)*.07),Y=limit((target-f.Pitch)*.27-.09)},power,false)
  end
 end
end
flightTest()
