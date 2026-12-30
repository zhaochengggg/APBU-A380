-- Track only passengers accepted by the game. No separate standby roster.
local A380 = {}
A380.__index=A380
local function level(i)return plan.seats[i+1].d end
local function now(s) return gs:GetTimeSeconds(s)end
local function toast(s,zh,en)
 local ok=pcall(function()s:MultiToast(FText(zh),0)end)
 if not ok then out('NOTICE',en)end
end
function A380:create(p,s,c,pc,opts)
 assert(sys:IsStandalone(p) and #FindAllOf('TJCrew')==1,'This version supports standalone play only')
 local z=setmetatable({p=p,s=s,c=c,pc=pc,opts=opts or {},turn=0,phase=-1},self)
 registerRoutes()
 fit(p,true)
 z.seats=seatlayout(p)
 z.systems=deckSystems(p,s,c,pc)
 z.hold=Hold:new(p,s,c,pc,z)
 unclipCabinBags(z)
 z:reset()
 return z
end
function A380:reset()
 self.hold:reset();self.lastCountAt=nil
 self.turn=self.turn+1
 self.people={};self.byActor={};self.scanAt=0;self.count=0;self.seated=0
 self.begun=false;self.finished=false;self.lowerStow=false
 self.autopilotSeen=false;self.powerWarning=false
 self.day=self.s.Day;self.cycle=self.s.Cycle
 out('RESET',self.turn,self.day,self.cycle)
end
-- Crew and passengers are pooled by the demo between shifts. After a
-- failed landing they may retain a seated state at the hidden origin.
local function passengerPresent(a)
 if not valid(a) or not a.bSelected or a.SeatIndex<0 or a.SeatIndex>=#plan.seats or a.PState<2 or a.PState>=7 then return false end
 local v=loc(a)
 return math.abs(v.X)+math.abs(v.Y)+math.abs(v.Z)>1
end
function A380:board(t)
 if t>=self.scanAt then
  self.scanAt=t+.06
  for _,a in ipairs(FindAllOf('TJPassenger')or{})do
   if valid(a) and a.bSelected and a.GateStage==3 and a.PState==2 and self.seats[a.SeatIndex] and not self.byActor[name(a)]then
    local r={number=a.SeatIndex,who=a,at=5,created=t,mark=t}
    self.byActor[name(a)]=r;self.people[#self.people+1]=r
    out('REG_ROUTE',r.number,name(a),vec(loc(a)))
   end
  end
 end
 local seated=0
 for _,r in ipairs(self.people)do
  local a=r.who
  if valid(a)and a.bSelected and a.SeatIndex==r.number then
   if a.PState==2 and not r.final then
    -- Let each airport route the passenger out of its own checkpoint.
    -- The second terminal has its desk 180 cm farther along the apron.
    if r.writing or loc(a).Y> -1320 then followRoute(r,plan.routes[r.number+1])end
    if r.final then r.beforeBag=cabinBagList()end
   elseif a.PState==3 then
    if not r.sat then
     r.sat=true
     r.bag=storeCabinBag(self.seats[r.number],r.number,r.beforeBag)
     r.beforeBag=nil
     out('SEATED',r.number,vec(loc(a)),t-r.created,name(r.bag))
    end
    seated=seated+1
   end
  end
 end
 self.count=self.s.SeatsTaken;self.seated=seated
 self.begun=self.count>0
 self.finished=self.begun and not self.s.bCheckingPassports and seated==self.count
end
function A380:deplane(t)
 for _,r in ipairs(self.people)do
  local a=r.who
  if valid(a)and a.PState==7 then
   if not r.exit then
    r.exit={who=a,at=1,number=r.number,steps=outwardRoute(r.number)}
    out('EXIT_START',r.number,vec(loc(a)),t)
   end
   if not r.exit.final then followRoute(r.exit,r.exit.steps)end
  elseif r.exit and not r.exit.done then
   r.exit.done=true
   out('EXIT_END',r.number,valid(a)and a.PState or 'removed',r.exit.at,t)
  end
 end
end
function A380:pulse(t)
 runwayOrigin(self)
 self.systems(t,self.c,self.pc)
 self.hold.c,self.hold.pc=self.c,self.pc
 self.hold:inputsTick(t)
 self.hold:tick(t,self.c,self.pc)
 local s=self.s
 if s.Phase~=self.phase then
  local old=self.phase
  self.phase=s.Phase
  out('PHASE',self.phase,s.Day,s.SeatsTaken)
  if self.lowerStow and (self.phase<2 or self.phase>=5)then
   self.lowerStow=false
   transferCabinBags(self,false)
  end
  if self.phase==0 and old>0 then self:reset()end
 end
 if self.phase==1 then self:board(t)
 elseif self.phase==2 and not self.lowerStow then
  self.lowerStow=true;transferCabinBags(self,true)
 elseif self.phase==3 then self:monitorCockpit()
 elseif self.phase==5 then self:deplane(t)end
end
