-- Standalone A380 standby desk. The original contract and passport queue always go first.
-- Every additional passenger is an independent TJPassenger with a reserved station.
local A380 = {}
A380.__index=A380
local seatOrder=plan.order
local function level(i)return plan.seats[i+1].d end
local function xyDistance(v,x,y)
 local a,b=x-v.X,y-v.Y
 return math.sqrt(a*a+b*b),a,b
end
local function now(s) return gs:GetTimeSeconds(s)end
local function toast(s,zh,en)
 local ok=pcall(function()s:MultiToast(FText(zh),0)end)
 if not ok then out('NOTICE',en)end
end
local function getStation(kind,i)
 for _,st in ipairs(FindAllOf('TJStation') or {})do if st.Kind==kind and st.Index==i then return st end end
end
local function route(seat,key)return plan.routes[key+1]end
function A380:create(p,s,c,pc,opts)
 assert(sys:IsStandalone(p) and #FindAllOf('TJCrew')==1,'This version supports standalone play only')
 local z=setmetatable({p=p,s=s,c=c,pc=pc,opts=opts or {},limit=#plan.seats,mode=1,turn=0,people={},reserved={},phase=-1},self)
 fit(p,true)
 z.seats=seatlayout(p)
 z.door=getStation(7,0)
 z.systems=deckSystems(p,s,c,pc)
 z.hold=Hold:new(p,s,c,pc,z)
 unclipCabinBags(z)
 z:reset()
 return z
end
function A380:reset()
 self.hold:reset();self.lastCountAt=nil
 self.turn=self.turn+1
 self.people={};self.regular={};self.byActor={};self.scanAt=0;self.lastRegular=nil; self.reserved={}; self.used={}; self.nativeCount=0;self.count=0;self.seated=0
 self.begun=false;self.finished=false;self.clearSince=nil;self.desk=nil;self.lastPax=-10
 self.paused=false;self.hinted=false;self.startedAt=nil;self.warningAt=nil;self.tries={};self.lastCheck=nil
 self.lowerStow=false;self.autopilotSeen=false;self.powerWarning=false
 self.order=nil;self.nextService=nil;self.orderCount=0;self.picked={};self.exitBegin=nil;self.checkNeeds=nil;self.calls={}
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
function A380:inspect()
 local used,found={},0
 for _,a in ipairs(FindAllOf('TJPassenger') or {})do
  if passengerPresent(a) or self.byActor[name(a)] then
   used[a.SeatIndex]=true;found=found+1
  end
 end
 self.nativeCount=self.s.SeatsTaken
 self.used=used
 out('REGULAR',found,self.nativeCount,self.s.bCheckingPassports)
 return found==self.nativeCount
end
function A380:assign()
 for _,k in ipairs(seatOrder) do
  if not self.used[k] and not self.reserved[k] and (self.tries[k] or 0)<2 and valid(self.seats[k]) then return k end
 end
end
function A380:admit(t)
 local i=self:assign()
 if i==nil then self.finished=true;self:message('候补已结束  F8 查看人数');return end
 local gate=world(1160,-1720,-89)
 local a=passenger(self.p,(i+(self.turn-1)*5)%24+1,gate.X,gate.Y,gate.Z)
 a.PState=1;a.GateStage=0
 local m=a.CharacterMovement
 m.bRunPhysicsWithNoController=true;m.bOrientRotationToMovement=true
 local r={number=i,who=a,leader=self.people[#self.people] or self.lastRegular,steps=route(self.seats[i],i),at=1,admitted=false,created=t,last=t,best=1e6,speed=m.MaxWalkSpeed,mark=t,reach=0}
 m.MaxWalkSpeed=211
 self.reserved[i]=true
 self.people[#self.people+1]=r
 self.desk=r;self.lastPax=t
 out('LINE',i,name(a),vec(loc(a)),t)
end
function A380:release(r,t)
 local a=r.who
 a.CharacterMovement:SetMovementMode(1,0)
 a.PState=0;a.SeatIndex=r.number; a.bSelected=true;a.GateStage=3
 r.admitted=true;r.mark=t;r.last=t
 self.count=self.count+1
 self.s.SeatsTaken=self.nativeCount+self.count
 self.desk=nil
 out('TICKET',r.number,name(a),self.s.SeatsTaken,t)
end
function A380:drop(r,reason)
 if r.gone then return end
 if r.native then out('QUEUE_WAIT',r.number,reason);r.mark=now(self.s);return end
 if valid(r.who)then r.who:K2_DestroyActor() end
 self.reserved[r.number]=nil
 if r.admitted then self.count=self.count-1 end
 if r.sat then self.seated=self.seated-1 end
 if self.desk==r then self.desk=nil end
 r.gone=true
 if self.s.Phase==1 then self.s.SeatsTaken=self.nativeCount+self.count end
 out('DROP',r.number,reason)
end
function A380:walk(r,t)
 local a=r.who
 if r.gone or r.sat then return end
 if not valid(a)then self:drop(r,'removed');return end
 if r.sitting then
  if a.PState==3 then
   r.sat=true;if not r.native then self.seated=self.seated+1 end
   if r.beforeBag then
    local ok,bag=pcall(storeCabinBag,self.seats[r.number],r.number,r.beforeBag)
    if ok then r.bag=bag else out('BIN_SKIP',r.number,bag)end
    r.beforeBag=nil
   end
   out('SEATED',r.number,a.SeatIndex,vec(loc(a)),t-r.created)
  elseif t-r.sitting>6 then
   self:drop(r,'sit timeout')
  end
  return
 end
 a:ConsumeMovementInputVector()
 if r.handle then
  if t>=r.handle and (self.mode==1 or r.approved) then self:release(r,t);r.handle=nil end
  return
 end
 local q=r.steps[r.at]
 local v=loc(a)
 -- While aiming into the hold the fixed airport floor can briefly
 -- stop walkers on the apron. Keep their tickets and original waypoints.
 if originZ~=0 and r.at<=9 then r.mark=t end
 local d,dx,dy=xyDistance(v,q[1],q[2])
 local across=q[5]=='inside' and v.Y>=q[2] and math.abs(v.X-q[1])<18
 if (d<q[4] or across) and math.abs(v.Z-q[3])<46 then
  -- Both decks initially emit bags at the base cabin's fixed shelf height.
  -- If two same-side rows line up, serialize only those two seat animations.
  -- The earlier bag is then present in the following bag's "before" snapshot.
  if q[5]=='seat' then
   for _,other in ipairs(self.people)do
    if other~=r and not other.gone and other.sitting and not other.sat and
       (r.number>=10 or other.number>=10) and other.number%2==r.number%2 and
       math.abs(loc(self.seats[r.number]).X-loc(self.seats[other.number]).X)<96 then
     r.mark=t
     if not r.binWait then r.binWait=true;out('BIN_QUEUE',r.number,other.number)end
     return
    end
   end
  end
  if q[5] then out('PASS',r.number,q[5],vec(v),t) end
  if q[5]=='desk' then
   a.GateStage=0
   a.CharacterMovement:SetMovementMode(0,0)
   r.handle=t+.52
   if self.mode==2 and not self.hinted then self.hinted=true;self:message('检票台按 F7 放行一人，F6 更改模式')end
  elseif q[5]=='seat' then
   a.CharacterMovement.MaxWalkSpeed=r.speed
   if not r.native then r.beforeBag=cabinBagList()end
   -- A ticketed actor retains the old jet's path in state 2. Hand
   -- it to the native seated update only after the physical approach.
   a.CharacterMovement:StopMovementImmediately()
   a.PState=r.native and 3 or 2
   r.sitting=t
  end
  r.at=r.at+1;r.best=1e6;r.mark=t
  return
 end
 -- Keep real space between passengers along the common part of their route.
 local lead=r.leader
 if lead and not lead.gone and not lead.sitting and not lead.sat and valid(lead.who) and
    (r.at<=10 or (level(r.number)==1 and level(lead.number)==1 and r.at<=13)) and
    lead.at>=r.at and lead.at<=r.at+1 then
  local ahead=loc(lead.who)
  if math.abs(ahead.Z-v.Z)<76 and xyDistance(ahead,v.X,v.Y)<87 then
   r.mark=t;return
  end
 end
 if d<r.best-6 then r.best=d;r.mark=t end
 if t-r.mark>8 and (not self.warningAt or t-self.warningAt>15)then
  self.warningAt=t;self:message('乘客在等候，请留出登机通道和楼梯')
 end
 if t-r.mark>18 then
  out('BLOCKED',r.number,r.at,vec(v))
  self.tries[r.number]=(self.tries[r.number] or 0)+1
  self:drop(r,'path blocked')
  return
 end
 if d>.1 then
  local m=a.CharacterMovement
  m.MaxWalkSpeed=math.min(171,math.max(72,d*3.1))
  a:AddMovementInput(V(dx/d,dy/d,0),4,true)
 end
end
-- Only adopt after a ticket has been accepted by the real desk. The local
-- walker supplies direction, not the passenger's transform or ticket result.
function A380:regularQueue(t)
 if not self.begun and t>=self.scanAt then
  self.scanAt=t+.065
  for _,a in ipairs(FindAllOf('TJPassenger') or {})do
   if valid(a) and a.PState==2 and a.GateStage==3 and a.bSelected and a.SeatIndex>=0 and not self.byActor[name(a)]then
    local key=a.SeatIndex
    if self.seats[key] and loc(a).Y< -1190 then
     local m=a.CharacterMovement
     local r={native=true,number=key,who=a,leader=self.lastRegular,steps=plan.routes[key+1],at=2,admitted=true,created=t,last=t,best=1e6,speed=m.MaxWalkSpeed,mark=t}
     self.lastRegular=r
     self.regular[#self.regular+1]=r;self.byActor[name(a)]=r
     a.PState=0;m.bRunPhysicsWithNoController=true;m.bOrientRotationToMovement=true;m:SetMovementMode(1,0)
     out('REG_ROUTE',key,vec(loc(a)))
    end
   end
  end
 end
 for _,r in ipairs(self.regular)do if not r.sat then self:walk(r,t)end end
end
function A380:board(t)
 self:regularQueue(t)
 local s=self.s
 if not self.begun then
  if self.mode==3 or s.bCheckingPassports or not s.bGateOpen or s.SeatsTaken<1 then self.clearSince=nil;return end
  if not self.clearSince then self.clearSince=t;return end
  if t-self.clearSince<2.3 then return end
  if not self:inspect()then self.clearSince=t;return end
  self.begun=true;self.startedAt=t
  out('STANDBY',t,self.limit,self.nativeCount)
  self:message(self.mode==2 and '候补开始  检票台按 F7 放行' or '候补登机中，请保持前门开启  F8 查看进度')
 end
 if self.door.State==0 then
  if not self.paused then self:closeStandby()end
 elseif self.paused then self.paused=false end
 if self.mode~=3 and not self.paused and not self.finished and not self.desk and s.bGateOpen and self.count+self.nativeCount<self.limit and t-self.lastPax>=1.58 then self:admit(t) end
 for _,r in ipairs(self.people)do self:walk(r,t)end
 if not self.finished and self.count+self.nativeCount>=self.limit and self.count==self.seated then
  self.finished=true
  self:message('候补就座完毕  F8 清点人数及货位')
  out('ALL_ON_BOARD',s.SeatsTaken,self.seated,t-self.startedAt)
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
  if old==1 and self.phase>=2 then self:depart()end
  if self.lowerStow and (self.phase<2 or self.phase>=5)then
   self.lowerStow=false
   transferCabinBags(self,false)
  end
  if old==3 and self.phase~=3 then self:stopService()end
  if self.phase==0 and old>0 then self:cleanup();self:reset()end
 end
 if self.phase==1 then self:board(t)
 elseif self.phase==2 and not self.lowerStow then
  self.lowerStow=true;transferCabinBags(self,true)
 elseif self.phase==3 then self:service(t);self:monitorCockpit()
 elseif self.phase==5 then self:deplane(t)end
end
