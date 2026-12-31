-- Adapted from BIT-ZY/APBU-A380-FlightDeck flightdeck-r13 (000d6f4).
-- All speeds and lengths in the controller use native m/s and m.
-- Only A380 (standalone or listen host) runs flightTick. Display data
-- and button transport live elsewhere. No secondary weather or failures.
local Flight={}
do
 Flight.__index=Flight
 local modes={'HDG','ALT','VS','SPD','APP','OFF'}
 local function clamp(x,a,b)return math.min(b,math.max(a,x))end
 local function round(x)return math.floor(x+.5)end
 local function signed(h)return (h+180)%360-180 end
 local function bit(v)return v and 1 or 0 end
 function Flight.new(book)
  return setmetatable({ops=FlightOps.new(book),voice=false,keys={},pending={},limits={},
   selection=1,modeName=modes[1],targets={0,2600,0,110},atcDone=0,atcMiss=0,
   passed={},peak=0,notice='',untilTime=0,call='',prevTime=-1,radioText='',guide='',stage=''},Flight)
 end
 function Flight:note(t,text,seconds)
  self.notice=text;self.untilTime=t+(seconds or 3)
 end
 function Flight:say(text)
  -- Consumption and muting are per machine. A muted host still has peers.
  self.call=text
 end
 function Flight:warn(f,t,status)
  if f.bAirborne and not self.failed then
   local changed=status~='' and status~=self.lastStatus
   if changed and (f.bStall or f.bGpws or not f.bEng0 or not f.bEng1)then
    self:say(status)
   elseif self.wasAP and not f.bAP then
    local text='自动驾驶断开，手动接管'
    if t>=self.untilTime then self:note(t,text,5)end
    self:say(text)
   elseif self.ops.wxSevere and not self.wxWarned then
    self:say(self.ops.wx)
   end
  end
  self.wxWarned=self.ops.wxSevere
  self.lastStatus=status
  self.wasAP=f.bAP
 end
 function Flight.stable(f,delta,d,ref)
  return f.bAirborne and not f.bStall and not f.bCrashed and not f.bDitched
   and math.abs(delta)<math.max(5,d*.007) and math.abs(f.Y)<math.max(6,d*.006)
   and f.bGear and f.bFlaps and math.abs(f.Speed-ref)<=8
   and f.VS>=-8 and f.VS<=1 and math.abs(f.Roll)<10 and math.abs(signed(f.Heading))<8
 end

 -- The demo uses an X-axis runway. Close-in guidance targets a point 140
 -- units past DestX. Further out, compress descent to fit short contracts.
 function Flight.path(d)
  return math.max(0,math.min(d+140,3140)*.0524+math.max(0,d-3000)*.19)
 end
 local function points(max,err,easy,zero)
  return round(max*clamp((zero-math.abs(err))/(zero-easy),0,1))
 end
 function Flight:touch(f)
  local a=self.lastAir
  if not a or self.score or math.abs(f.DestX-f.X)>1800 or self.failed then return end
  local location=points(25,f.X-f.DestX-140,60,730)
  local sink=points(25,a.vs,2.5,9)
  local line=points(20,f.Y,3,45)
  local speed=points(15,a.speed-self.ops.ref,6,32)
  local config=bit(a.gear)*5+bit(a.flaps)*5
  local comfort=points(5,a.roll,3,17)
  self.score=location+sink+line+speed+config+comfort
  self.result=string.format('着陆 %d / 100    VS %.1f m/s    偏移 %+.1f m',self.score,a.vs,f.Y)
  self.detail=string.format('落点 %d   平稳 %d   中线 %d   速度 %d   构型 %d   坡度 %d',
   location,sink,line,speed,config,comfort)
  self:say('着陆得分'..self.score..'分')
 end
 function Flight:route(f,t,phase)
  local d=f.DestX-f.X
  self.distance=d
  self.peak=math.max(self.peak,f.Alt)
  self.final=f.DestX>0 and f.bAirborne and (phase==3 or phase==4) and d<=4500
  local start=math.min(16500,math.max(13000,f.DestX*.5))
  self.descent=f.DestX>0 and f.bAirborne and (phase==4 or self.final or (phase==3 and d<=start and self.peak>=400))
  self.delta=f.Alt-Flight.path(d)
  self.stable=self.descent and Flight.stable(f,self.delta,d,self.ops.ref)
  self.guide=''
  if f.bCrashed or f.bDitched or phase>=6 then
   self.stage='中止';self.failed=true;self.result=nil;self.score=nil;self.detail=nil;self.stable=false
   return
  end
  if not f.bAirborne and f.DestX>0 and self.lastAir and not self.score and (phase>=3 and phase<=5) then
   self:touch(f)
  end
  if self.score then
   self.stage=phase==5 and '到达' or '滑跑';self.guide=self.detail
  elseif f.bAirborne then
   if self.final then
    self.stage='进近'
    local side=math.abs(f.Y)<math.max(6,d*.006) and '中线' or (f.Y>0 and '向左' or '向右')
    local path=math.abs(self.delta)<math.max(5,d*.007) and '在下滑道' or (self.delta>0 and '偏高' or '偏低')
    self.guide=string.format('%s %+d m   %s %+d m',side,round(f.Y),path,round(self.delta))
    if d<0 and f.Alt>35 then self.guide='越过入口仍偏高 · 检查落点'
    elseif f.Alt<8 then self.guide='拉平 · 收油门 · 保持跑道中线'
    elseif not f.bGear or not f.bFlaps then self.guide=self.guide..'  检查轮翼' end
    if self.lastAir then
     for _,h in ipairs({500,100,50,30,20,10,5})do
      if self.lastAir.alt>h and f.Alt<=h and not self.passed[h]then
       self.passed[h]=true;self:say(h==5 and '拉平，收油门' or tostring(h))
      end
     end
    end
   elseif self.descent then
    self.stage='下降'
    self.guide=string.format('参考高度 %d m   偏差 %+d m   减速至 324 km/h（175 kt）',round(Flight.path(d)),round(self.delta))
   elseif f.Alt<400 and self.peak<500 then
    self.stage='爬升'
    self.guide=f.bGear and '正爬升后收轮' or (f.bFlaps and '加速后收襟翼' or '保持爬升，留意速度')
   else
    self.stage='巡航'
    self.guide=string.format('航迹偏移 %+.0f    剩余 %.1f km',f.Y,d/1000)
   end
   self.lastAir={alt=f.Alt,vs=f.VS,speed=f.Speed,roll=f.Roll,gear=f.bGear,flaps=f.bFlaps}
  elseif phase==1 or phase==2 then
   self.stage=phase==1 and '准备' or '起飞'
   local todo={}
   if not f.bPower then todo[#todo+1]='供电' end
   if not f.bEng0 or not f.bEng1 then todo[#todo+1]='发动机' end
   if f.bDoorOpen then todo[#todo+1]='关门' end
   if not f.bBelt then todo[#todo+1]='安全带灯' end
   if not f.bFlaps then todo[#todo+1]='襟翼' end
   if not f.bGear then todo[#todo+1]='起落架' end
   if self.unsecured then todo[#todo+1]='未绑货物' end
   self.guide=#todo>0 and ('检查 '..table.concat(todo,' / ')) or '构型就绪 · 保持跑道中线'
   if phase==2 then
    if f.Speed>=self.ops.vr-7 and not self.v1 then self.v1=true;self:say('V one') end
    if f.Speed>=self.ops.vr then
     if not self.vr then self.vr=true;self:say('抬轮') end
     if #todo==0 then self.guide='抬轮 · 轻拉至 8° · 正爬升后收轮' end
    end
   end
  else self.stage='地面';self.guide='等待选择航班   ·   检查起飞构型' end
  if f.bAirborne and self.vr and not self.v2 and f.Speed>=self.ops.vr+10 then
   self.v2=true;self:say('V two')
  end
 end

 -- Commit only from a current pilot's Delete press. Edits and page
 -- changes are local to this plane's selector and never arm native AP.
 local steps={1,100,1,5}
 local lows={0,100,-20,65}
 local highs={359,4000,20,175}
 local function ready(f)
  return f.bAP and f.bPower and f.bAirborne and f.bEng0 and f.bEng1
   and not (f.bStall or f.bCrashed or f.bDitched or f.bLanded)
 end
 function Flight:release()
  self.vs=nil;self.spd=nil;self.app=nil;self.bias=nil
 end
 function Flight:control(f,t,pilot,key)
  if key=='ScrollLock' then self.voice=not self.voice;return end
  if not pilot or self.failed or self.score then return end
  if key=='End' then
   if self.task and not self.task.done and not self.task.ack and t<self.task.due then
    self.task.ack=true;self:note(t,'已复诵 · 按指令飞行')
   end
   return
  end
  local i=self.selection
  if key=='Insert' then self.selection=i%#modes+1;return end
  if key=='PageUp' or key=='PageDown' then
   if i>4 then return end
   local x=self.targets[i]+(key=='PageUp' and 1 or -1)*steps[i]
   self.targets[i]=i==1 and x%360 or clamp(x,lows[i],highs[i])
   return
  end
  if key~='Delete' then return end
  if not f.bAirborne or self.phase<2 or self.phase>4 then self:note(t,'仅空中可执行');return end
  if i==6 then
   self:release();f.bAP=false;self:note(t,'手动接管');return
  end
  if not ready(f) then self:note(t,'检查飞机并接通原生 AP');return end
  local x=self.targets[i]
  if i==1 then f.APHeading=signed(x);self.app=nil
  elseif i==2 then f.APAltitude=x;self.vs=nil;self.app=nil
  elseif i==3 then self.vs=x;self.app=nil
  elseif i==4 then
   if self.spd==x then self.spd=nil;self.bias=nil;self:note(t,'自动油门已解除');return end
   self.spd=x;self.bias=f.Throttle
  elseif i==5 then
   if not self.descent or f.Alt<120 or self.distance<=1000 then
    self:note(t,'APP 仅限下降段，高度 ≥120 m，距离 >1 km');return
   end
   if self.ops.ridgeWarning or f.bGpws then self:note(t,'地形预警 · APP 未接通');return end
   self.app=true;self.vs=nil
  end
  self:note(t,modes[i]..' 已执行')
 end
 function Flight:drive(f,t,dt,phase)
  if not ready(f) or phase<2 or phase>4 then self:release();return end
  if self.app then
   if self.ops.ridgeWarning or f.bGpws or not self.descent or f.Alt<=100 or self.distance<=1000 then
    local terrain=self.ops.ridgeWarning or f.bGpws
    self:release();f.bAP=false
    self:note(t,terrain and '地形预警 · 手动接管' or '接管进近 · 手动着陆',5)
    return
   end
   f.APHeading=clamp(-math.deg(math.atan(f.Y/math.max(800,self.distance*.38))),-22,22)
   f.APAltitude=clamp(Flight.path(self.distance-f.Speed*4),70,4000)
  elseif self.vs then
   f.APAltitude=clamp(f.Alt+self.vs*7+(self.vs-f.VS)*2,100,4000)
  end
  if self.spd then
   local err=self.spd-f.Speed
   self.bias=clamp(self.bias+err*dt*.012,0,1)
   f.Throttle=clamp(self.bias+.045*err,0,1)
  end
 end

 local function instruction(self,f,phase)
  if phase==2 and not f.bAirborne then
   return 1,'起飞 · 保持中线，设置襟翼',f.bFlaps and math.abs(f.Y)<15 and f.Speed>40
  elseif not f.bAirborne or phase<2 or phase>4 then return
  elseif self.ops.ridgeWarning then
   return 6,'地形 · 爬升至 '..self.ops.ridgeWarning..' m',f.Alt>=self.ops.ridgeWarning-20
  elseif self.final then
   return 5,'准许着陆 · 对正，放轮和襟翼',f.bGear and f.bFlaps and math.abs(f.Y)<30 and f.Speed<95
  elseif self.descent then
   return 4,'开始下降 · 减速至 360 km/h（194 kt）以下',f.Speed<=100 and f.VS<0
  elseif self.peak<400 then
   return 2,'爬升 · 收轮，保持航向 000',not f.bGear and f.Alt>=150 and math.abs(signed(f.Heading))<8
  end
  local course=self.ops.course or 0
  return 3,string.format('巡航 · 航向 %03d，保持平飞',course),
   math.abs(signed(f.Heading-course))<6 and math.abs(f.VS)<5
 end
 function Flight:atc(f,t,phase)
  self.radioText=''
  if self.failed then self.task=nil;return end
  local id,msg,met=instruction(self,f,phase)
  local q=self.task
  if q and q.id~=id and not q.done then self.atcMiss=self.atcMiss+1 end
  if not id then
   self.task=nil
   if self.score then self.radioText=string.format('ATC  完成 %d   未完成 %d',self.atcDone,self.atcMiss)end
   return
  end
  if not q or q.id~=id then
   q={id=id,due=t+55};self.task=q
  end
  if not q.done then
   if t>=q.due then self.atcMiss=self.atcMiss+1;q.done='超时'
   elseif q.ack and met then
    q.since=q.since or t
    if t-q.since>=.6 then q.done='完成';self.atcDone=self.atcDone+1 end
   else q.since=nil end
  end
  self.radioText='ATC  '..msg..'  '..(q.done or ((q.ack and '已确认 ' or 'End 复诵 ')..math.ceil(q.due-t)..'s'))
 end
 function Flight:step(f,t,phase,pilot,pressed,status)
  local dt=self.prevTime<0 and 0 or clamp(t-self.prevTime,0,.2)
  self.prevTime=t;self.phase=phase
  self:route(f,t,phase)
  if not self.score and not self.failed then self.ops:weather(f,dt)end
  self:atc(f,t,phase)
  local pending=self.pending;self.pending={}
  for _,request in ipairs(pending)do
   if t-request.t<=.25 and Flight.pilot(request.c) then self:control(f,t,true,request.key)end
  end
  for _,key in ipairs(pressed or {})do self:control(f,t,pilot,key)end
  self:drive(f,t,dt,phase)
  self.ops:update(self,f,t,dt,phase)
  self:warn(f,t,status or '')
  self.modeName=modes[self.selection]
 end

 local flightKeys={'Insert','PageUp','PageDown','Delete','End','ScrollLock'}
 local delays={Insert=.12,PageUp=.06,PageDown=.06,Delete=.16,End=.16}
 function Flight.pilot(c)
  if not valid(c) or c.bLost then return false end
  local seat=c.Seat
  return valid(seat) and (seat.Kind==1 or seat.Kind==2)
 end
 function Flight.keys(c,pc,state,t)
  local pressed={}
  local pilot=Flight.pilot(c)
  local enabled=not pc.bShowMouseCursor and not gs:IsGamePaused(c)
  for _,k in ipairs(flightKeys)do
   local down=(pilot or k=='ScrollLock') and tapped(pc,k)
   if not down then state[k]=nil
   elseif not enabled then state[k]=math.huge
   elseif not state[k] or t>=state[k] then
    pressed[#pressed+1]=k
    local repeatable=k=='PageUp' or k=='PageDown'
    state[k]=repeatable and (t+(state[k] and .09 or .4)) or math.huge
   end
  end
  return pressed,pilot
 end
 -- The transport supplies an actor and a button, never an editable
 -- target value. Recheck the same actor's seat on the actual control tick.
 function A380:flightKey(c,key)
  local fd=self.fd
  local delay=delays[key]
  if not delay or not fd or self.flightTurn~=self.turn or not Flight.pilot(c)
   or not self.p:HasAuthority() or self.s.Phase>=6 or gs:IsGamePaused(c)
   or #fd.pending>=8 then return false end
  local t=now(self.s)
  local id=name(c)
  local nextAt=fd.limits[id] or {}
  if t<(nextAt[key] or -1)then return false end
  nextAt[key]=t+delay
  fd.limits[id]=nextAt
  fd.pending[#fd.pending+1]={c=c,key=key,t=t}
  return true
 end
 function A380:flightTick(t)
  if not self.fd or self.flightTurn~=self.turn then
   local old=self.fd
   if not self.career then self.career=FlightOps.readBook(cabinCareerPath)end
   self.fd=Flight.new(self.career);self.flightTurn=self.turn
   if old then self.fd.voice=old.voice end
  end
  local fd=self.fd
  local pressed,pilot=Flight.keys(self.c,self.pc,fd.keys,t)
  local phase=self.s.Phase
  if #pressed==0 and #fd.pending==0 and phase==fd.phase and t-fd.prevTime<.04 then return fd end
  if (phase==1 or phase==2) and not self.p.F.bAirborne then
   if phase~=fd.phase or t>=(fd.auditAt or 0) then
    fd.auditAt=t+1
    local h,n,b,m=self:freightCount(true)
    fd.unsecured=h<n or b<m
   end
  else fd.unsecured=false end
  fd.ops:sample(self,t)
  fd:step(self.p.F,t,phase,pilot,pressed,Instruments.status(self.p))
  if fd.ops.finished and not fd.settled then
   fd.settled=true
   out('FLIGHT_GRADE',fd.ops.grade,fd.ops.total,fd.ops.xp,self.career.xp)
  end
  if fd.score and not fd.reported then
   fd.reported=true
   out('LANDING',fd.result,fd.detail)
  end
  return fd
 end
end
