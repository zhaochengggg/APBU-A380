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
   edits=0,previous={},expires={},selection=1,modeName=modes[1],targets={90,2600,0,214},atcDone=0,atcMiss=0,
   passed={},peak=0,notice='',untilTime=0,call='',prevTime=-1,radioText='',guide='',stage=''},Flight)
 end
 function Flight:note(t,text,seconds)
  self.notice=text;self.untilTime=t+(seconds or 3)
 end
 function Flight:say(text)
  -- Consumption and muting are per machine. A muted host still has peers.
  self.call=text
 end
 function Flight.stable(f,delta,d,ref)
  return f.bAirborne and not f.bStall and not f.bCrashed and not f.bDitched
   and math.abs(delta)<math.max(5,d*.007) and math.abs(f.Y)<math.max(6,d*.006)
   and f.bGear and f.bFlaps and math.abs(f.Speed-ref)<=8
   and f.VS>=-8 and f.VS<=1 and math.abs(f.Roll)<10 and math.abs(signed(f.Heading))<8
 end

 -- Native AUTO bottoms out near -8 degrees (~14% gradient). Leave
 -- room for capture and keep the original 3-degree final inside 3 km.
 local outer=.105
 function Flight.path(d)
  return math.max(0,math.min(d+140,3140)*.0524+math.max(0,d-3000)*outer)
 end
 function Flight:referenceAt(d)
  return math.max(Flight.path(d),self.floor or 0)
 end
 -- Do not descend through a crest even when the next pitch target
 -- would lie on the other side. Check the descent left after each crest
 -- independently of the highest one. Preserve the native GPWS override.
 function Flight:clearance(f)
  local o,d=self.ops,self.distance
  self.floor,self.basin,self.blocked,self.handoff=0,false,false,false
  self.alignFirst=self.descent and d>1000 and (not FlightOps.canIntercept(f,d) or o.missed)
  if not self.descent then return end
  local function consider(rem,h)
   -- Even a hill below the nominal path matters during capture from below.
   if rem<0 or rem>d+120 or h<=0 then return end
   self.floor=math.max(self.floor,math.ceil(h))
   if h>100+math.max(0,rem-1000)*.135 then self.basin=true end
   if f.Alt+.08*math.max(0,d-rem-450)<h-25 then self.blocked=true end
  end
  for _,p in ipairs(o.strip or {})do
   consider(p.d,p.z+math.min(250,p.d*.04))
  end
  if o.ridge and o.ridge>0 and o.ridgeAlt>0 then consider(f.DestX-o.ridge,o.ridgeAlt+250)end
  if self.basin and not self.mountainCall then
   self:say('前方山地，越岭后需手动盘旋')
   self.mountainCall=true
  end
  self.handoff=self.app and self.crossing and not self.basin and f.Alt>100+math.max(0,d-1000)*.14
  self.crossing=self.basin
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
  local start=math.max(13000,3000+(self.peak-Flight.path(3000))/outer+1500)
  local wasDescending=self.descent
  self.descent=f.DestX>0 and f.bAirborne and (phase==4 or self.final or (phase==3 and d<=start and self.peak>=400))
  if self.descent and not wasDescending and not self.announced and not f.bCrashed and not f.bDitched then
   self.announced=true;self:say('进入下降段')
  end
  self:clearance(f)
  self.delta=f.Alt-self:referenceAt(d)
  self.stable=self.descent and not self.basin and Flight.stable(f,self.delta,d,self.ops.ref)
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
   if self.descent and self.lastAir then
    for _,h in ipairs({500,100,50,30,20,10,5})do
     if self.lastAir.alt>h and f.Alt<=h and not self.passed[h]then
      self.passed[h]=true;self:say(h==5 and '拉平，收油门' or tostring(h))
     end
    end
   end
   if self.alignFirst then
    self.stage='进近';self.guide='偏离进近航迹 · 请先对正跑道'
   elseif self.descent and self.ops.scanAt and not self.ops.strip then
    self.stage='地形';self.guide='地形数据不全 · 请手动进近'
   elseif self.descent and (self.floor>Flight.path(d) or self.basin or self.blocked) then
    self.stage=self.basin and '山地' or '越岭'
    local advice=self.blocked and '高度不足，请爬升或绕飞' or (self.basin and '过岭后需手动盘旋' or '越岭后继续下降')
    self.guide=string.format('越岭 ≥ %d m · %s',self.floor,advice)
   elseif self.final then
    self.stage='进近'
    local side=math.abs(f.Y)<math.max(6,d*.006) and '中线' or (f.Y>0 and '向左' or '向右')
    local path=math.abs(self.delta)<math.max(5,d*.007) and '在下滑道' or (self.delta>0 and '偏高' or '偏低')
    self.guide=string.format('%s %+d m   %s %+d m',side,round(f.Y),path,round(self.delta))
    if d<0 and f.Alt>35 then self.guide='越过入口仍偏高 · 检查落点'
    elseif f.Alt<8 then self.guide='拉平 · 收油门 · 保持跑道中线'
    elseif not f.bGear or not f.bFlaps then self.guide=self.guide..'  检查轮翼' end
   elseif self.descent then
    self.stage='下降'
    self.guide=string.format('参考高度 %d m   偏差 %+d m   建议 175 kt',round(Flight.path(d)),round(self.delta))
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

 -- The panel stores integral degrees, metres, m/s and knots. The game
 -- still owns the airframe, attitude, AP switch and native pitch loop.
 local steps={1,100,1,1}
 local lows={0,100,-20,126}
 local highs={359,4000,20,340}
 local function available(f)
  return f.bPower and f.bAirborne and f.bEng0 and f.bEng1
   and not (f.bStall or f.bCrashed or f.bDitched or f.bLanded)
 end
 local function current(f,i)
  if i==1 then return FlightOps.compass(f.Heading) end
  if i==2 then return round(f.Alt)end
  if i==3 then return clamp(round(f.VS),-20,20)end
  return clamp(FlightOps.knots(f.Speed),126,340)
 end
 function Flight:finishEdit(i)
  self.edits=self.edits & ~(1 << (i-1))
  self.previous[i]=nil;self.expires[i]=nil
 end
 function Flight:adjust(f,t,i,direction,mouse,source)
  if i>4 then return end
  local base=self.targets[i]
  if not self.previous[i]then
   self.previous[i]=base
   -- Start at the displayed value, including a native turn in progress.
   if i==1 and self.edits & 1==0 then base=f.bAP and FlightOps.compass(f.APHeading) or current(f,1)
   elseif i==3 and not self.vs then base=current(f,3)
   elseif i==2 and f.bAP and not self.alt and not self.vs and self.edits & 2==0 then
    base=round((self.app and self:referenceAt(self.distance) or f.APAltitude)/100)*100
   end
  end
  if i==1 or i==3 then self.expires[i]=t+45 end
  self.edits=self.edits | (1 << (i-1))
  local n=1
  if mouse then
   local last=self.wheel
   local count=last and last.source==source and last.i==i and last.dir==direction
    and t-last.t<.095 and last.count+1 or 1
   self.wheel={i=i,dir=direction,t=t,count=count,source=source}
   if count>=4 then n=({5,5,2,5})[i]end
  end
  local x=base+direction*steps[i]*n
  self.targets[i]=i==1 and x%360 or clamp(x,lows[i],highs[i])
 end
 function Flight:stopSpeed()
  self.spd=nil;self.bias=nil;self.handThrottle=nil
 end
 function Flight:stopRate()
  self.vs=nil;self.trim=nil
 end
 function Flight:releaseAxes()
  -- On reconnect the native switch holds the aircraft where it is.
  -- Keep the old clearance visible as a preset until explicitly recalled.
  if self.heading then self.edits=self.edits | 1 end
  if self.alt then self.edits=self.edits | 2 end
  self:stopRate()
  self.alt=nil;self.heading=nil;self.app=nil
 end
 function Flight:release()
  self:releaseAxes();self:stopSpeed()
 end
 -- Leave approach guidance with native holds on both axes. Do not leave
 -- its last intercept command behind when only one channel is selected.
 function Flight:cancelApproach(f)
  if not self.app then return end
  self.app=nil
  if f.bAP then f.APHeading=signed(f.Heading);f.APAltitude=f.Alt end
 end
 function Flight:level(f)
  self:cancelApproach(f);self:stopRate()
  self.alt=nil;f.APAltitude=f.Alt
  self.targets[2]=round(f.Alt);self.targets[3]=0
  self:finishEdit(2);self:finishEdit(3)
 end
 function Flight:cancel(f,i)
  if i==5 then self:cancelApproach(f);return end
  if i>4 then return end
  self:finishEdit(i)
  self.targets[i]=current(f,i)
  if i==4 then self:stopSpeed();return end
  self:cancelApproach(f)
  if i==1 then
   self.heading=nil
   if f.bAP then f.APHeading=signed(f.Heading)end
  elseif i==2 then
   if f.bAP then self:level(f)else self:releaseAxes()end
  else
   self:stopRate();self.targets[3]=0
   if f.bAP then f.APAltitude=self.alt or f.Alt end
  end
 end

 -- A mouse command always addresses a specific control, regardless of
 -- keyboard selection or what the other pilot happens to be looking at.
 Flight.commands={'Insert','PageUp','PageDown','Delete','End'}
 local clicks={}
 local delays={Insert=.12,PageUp=.06,PageDown=.06,Delete=.16,End=.16}
 local function bind(action,i,delay)
  local k=action..i
  clicks[k]={action=action,index=i}
  delays[k]=delay;Flight.commands[#Flight.commands+1]=k
 end
 for i=1,4 do bind('Up',i,0);bind('Down',i,0)end
 for i=1,7 do bind('Set',i,.15)end
 for i=1,5 do bind('Clear',i,.15)end
 function Flight:control(f,t,pilot,key,source)
  if key=='ScrollLock' then self.voice=not self.voice;return end
  if not pilot or self.failed or self.score then return end
  if key=='End' then
   if self.task and not self.task.done and not self.task.ack and t<self.task.due then
    self.task.ack=true;self:note(t,'已复诵 · 按指令飞行')
   end
   return
  end
  local i=self.selection
  local click=clicks[key]
  if click then
   if not f.bPower then return end
   i=click.index
   if i<=6 then self.selection=i end
   if click.action=='Clear' then self:cancel(f,i);return end
   if click.action~='Set' then self:adjust(f,t,i,click.action=='Up' and 1 or -1,true,source);return end
  elseif key=='Insert' then self.selection=i%#modes+1;return
  elseif key=='PageUp' or key=='PageDown' then self:adjust(f,t,i,key=='PageUp' and 1 or -1,false);return
  elseif key~='Delete' then return end
  self.wheel=nil
  if not f.bAirborne or self.phase<2 or self.phase>4 then self:note(t,'仅空中可执行');return end
  if i==6 then
   self:release();f.bAP=false;self:note(t,'手动接管');return
  end
  if not available(f)then self:note(t,'当前不可接通');return end
  local x=self.targets[i]
  if i==4 then
   self:finishEdit(4)
   if self.spd==x then
    if not click then self:stopSpeed();self:note(t,'自动油门已解除')end
    return
   end
   self.spd=x;self.bias=f.Throttle
  elseif not f.bAP then self:note(t,'请先接通 AP');return
  elseif i==7 then self:level(f);self:note(t,'平飞 · 保持当前高度');return
  elseif i==1 then
   if self.edits & 1==0 then x=FlightOps.compass(f.APHeading);self.targets[1]=x end
   self:cancelApproach(f)
   self.heading=x;f.APHeading=FlightOps.axis(x)
  elseif i==2 then
   if self.edits & 2==0 and not self.vs and not self.alt then
    x=clamp(round(self.app and self:referenceAt(self.distance) or f.APAltitude),100,4000);self.targets[2]=x
   end
   self:cancelApproach(f)
   if self.vs and (x-f.Alt)*self.vs<=0 then self:stopRate()end
   self.alt=x;f.APAltitude=x
  elseif i==3 then
   if self.app and self.edits & 4==0 then x=current(f,3);self.targets[3]=x end
   if x==0 then self:level(f);self:note(t,'平飞 · 保持当前高度');return end
   if self.alt and (self.alt-f.Alt)*x<=0 then self:note(t,'检查 ALT 和垂速方向');return end
   self:cancelApproach(f)
   self.vs=x;self.trim=0
  elseif i==5 then
   if not self.descent or f.Alt<120 or self.distance<=1000 then
    self:note(t,'APP 仅限下降段，高度 ≥120 m，距离 >1 km');return
   end
   if self.ops.ridgeWarning or f.bGpws then self:note(t,'地形预警 · APP 未接通');return end
   if self.alignFirst then self:note(t,'请先对正跑道 · APP 未接通');return end
   if self.ops.scanAt and not self.ops.strip then self:note(t,'地形数据不全 · 请手动进近');return end
   if self.blocked or (self.floor or 0)>4000 then self:note(t,'越岭高度不足 · 请爬升或绕飞');return end
   if self.app then return end
   self:releaseAxes()
   for axis=1,3 do self:finishEdit(axis)end
   self.targets[3]=0
   self.app=true;self:say(self.basin and '山地进近，越岭后请手动盘旋' or '进近已接通')
  end
  if i<=4 then self:finishEdit(i)end
  self:note(t,modes[i]..' 已执行')
 end
 function Flight:drive(f,t,dt,phase)
  if not available(f) or phase<2 or phase>4 then self:release();return end
  -- At the final handoff native AUTO can disconnect before our next
  -- panel tick. Release APP's throttle as well in either tick order.
  local terrain=self.ops.ridgeWarning or f.bGpws or self.blocked or (self.floor or 0)>4000
  local unavailable=self.ops.scanAt and not self.ops.strip
  if self.app and (terrain or unavailable or self.alignFirst or self.handoff or not self.descent or f.Alt<=100 or self.distance<=1000) then
   self:release();f.bAP=false
   local msg=terrain and '地形预警，请接管' or unavailable and '地形数据不全，请接管'
    or self.alignFirst and '航迹偏离，请接管对正' or self.handoff and '请接管，手动盘旋降高' or f.Alt<=100 and '一百米，请接管，手动着陆' or '请接管，手动着陆'
   self:say(msg);self:note(t,msg,5)
   return
  end
  if not f.bAP then
   self:releaseAxes()
  elseif self.app then
   f.APHeading=FlightOps.intercept(f.Y,self.distance)
   -- Advance along the runway axis by the native altitude loop's lag.
   -- Capture from below in level flight until the path comes down.
   local vx=math.max(0,f.Speed*math.cos(math.rad(f.Heading)))
   local lead=clamp(318/math.max(60,f.Speed)+.55,1.7,5.8)
   local target=Flight.path(self.distance-vx*lead)
   if self.distance>3000 then target=math.min(target,f.Alt)end
   f.APAltitude=clamp(math.max(target,self.floor or 0),70,4000)
   if self.basin or (self.floor or 0)>target then
    self.guide=string.format('越岭 ≥ %d m · %s',self.floor,self.basin and '过岭后需手动盘旋' or '越岭后继续下降')
   elseif f.Alt>100+math.max(0,self.distance-1000)*.14+15 then
    self.guide='进近偏高 · 距离不足，建议复飞'
   elseif self.distance>3000 and target==f.Alt then
    self.guide='保持高度 · 等待截获下滑道   建议 175 kt'
   end
  elseif self.vs then
   -- Only the confirmed ALT is a stop. Never pass the runway-relative
   -- clearance through the temporary altitude used to request pitch.
   local dir=self.vs>0 and 1 or -1
   local goal=self.alt or (dir>0 and 4000 or 100)
   local err=self.vs-f.VS
   local lead=clamp(318/math.max(60,f.Speed),1.7,5)
   self.trim=clamp(self.trim+.8*err*dt,-10,10)
   local request=f.Alt+self.vs*lead+err*.85+self.trim
   if (goal-f.Alt)*dir<=math.max(2,math.abs(self.vs)*lead) then
    f.APAltitude=goal;self:stopRate()
   else
    f.APAltitude=dir>0 and math.min(request,goal) or math.max(request,goal)
   end
  end
  if self.spd then
   -- Native AP also moves the levers. When it switches off, sample one
   -- frame before resuming SPD so its last correction isn't pilot input.
   -- During hand flight, yield to any native lever movement on the host
   -- (including a remote pilot). Never undo that input on the next tick.
   if f.bAP then
    self.handThrottle=nil
   elseif self.handThrottle==nil then
    self.handThrottle=f.Throttle
    return
   elseif f.Throttle~=self.handThrottle then
    self:stopSpeed()
    return
   end
   local err=self.spd*1852/3600-f.Speed
   self.bias=clamp(self.bias+err*dt*.012,0,1)
   f.Throttle=clamp(self.bias+.045*err,0,1)
   -- Read back the stored float, rather than comparing it to a Lua double.
   if not f.bAP then self.handThrottle=f.Throttle end
  end
 end

 local function instruction(self,f,phase)
  if phase==2 and not f.bAirborne then
   return 1,'起飞 · 保持中线，设置襟翼',f.bFlaps and math.abs(f.Y)<15 and f.Speed>40
  elseif not f.bAirborne or phase<2 or phase>4 then return
  elseif self.ops.ridgeWarning then
   return 6,'地形 · 爬升至 '..self.ops.ridgeWarning..' m',f.Alt>=self.ops.ridgeWarning-20
  elseif self.basin or (self.floor or 0)>Flight.path(self.distance) then
   return 6,'地形 · 保持 '..self.floor..' m 以上',f.Alt>=self.floor-20
  elseif self.final then
   return 5,'准许着陆 · 对正，放轮和襟翼',f.bGear and f.bFlaps and math.abs(f.Y)<30 and f.Speed<95
  elseif self.descent then
   return 4,'开始下降 · 减速至 360 km/h（194 kt）以下',f.Speed<=100 and f.VS<0
  elseif self.peak<400 then
   return 2,'爬升 · 收轮，保持航向 090',not f.bGear and f.Alt>=150 and math.abs(signed(f.Heading))<8
  end
  local course=self.ops.course or 90
  return 3,string.format('巡航 · 航向 %03d，保持平飞',course),
   math.abs(signed(f.Heading-FlightOps.axis(course)))<6 and math.abs(f.VS)<5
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
 function Flight:step(f,t,phase,pilot,pressed)
  local dt=self.prevTime<0 and 0 or clamp(t-self.prevTime,0,.2)
  self.prevTime=t;self.phase=phase
  self:route(f,t,phase)
  if not self.score and not self.failed then self.ops:weather(f,dt)end
  self:atc(f,t,phase)
  for i,due in pairs(self.expires)do
   if t>=due then self.targets[i]=self.previous[i];self:finishEdit(i)end
  end
  local pending=self.pending;self.pending={}
  -- Rendering the cockpit can stall one frame for over 250 ms. Keep
  -- that frame's detents and confirm together, with their arrival times.
  for _,request in ipairs(pending)do
   if t-request.t<=1 and Flight.pilot(request.c) and request.c.Seat.Kind==request.seat then
    self:control(f,request.t,true,request.key,request.source)
   end
  end
  for _,key in ipairs(pressed or {})do self:control(f,t,pilot,key)end
  self:drive(f,t,dt,phase)
  self.ops:update(self,f,t,dt,phase)
  self.modeName=modes[self.selection]
 end

 local flightKeys={'Insert','PageUp','PageDown','Delete','End','ScrollLock'}
 -- Read the wheel once per game frame, not once per Lua callback.
 -- A scroll key can be pressed and released in the very same frame.
 local function mouse(c,pc,state,t,enabled,pressed)
  local held=tapped(pc,'MiddleMouseButton')
  local right=tapped(pc,'RightMouseButton')
  local click,clear=held and not state.middle,right and not state.right
  state.middle,state.right=held,right
  state.focus=nil
  if not enabled or valid(c.Held) then return end
  -- The pawn's Cam omits the final in-flight camera motion. For the
  -- panel use the centre of this player's rendered view, in both seats.
  local view=pc.PlayerCameraManager
  if not valid(view)then return end
  local i=Instruments.hit(view:GetCameraLocation(),km:GetForwardVector(view:GetCameraRotation()))
  state.focus=i
  if not i then return end
  if i<=4 and state.wheelFrame~=t then
   state.wheelFrame=t
   local axis=pc:GetInputAnalogKeyState({KeyName=FName('MouseWheelAxis')})
   local up,down=tapped(pc,'MouseScrollUp'),tapped(pc,'MouseScrollDown')
   local dir=axis~=0 and axis or (up and 1 or down and -1 or 0)
   if dir~=0 then
    local n=clamp(round(math.abs(dir)),1,4)
    for k=1,n do pressed[#pressed+1]=(dir>0 and 'Up' or 'Down')..i end
   end
  end
  if clear and i<=5 then pressed[#pressed+1]='Clear'..i
  elseif click then pressed[#pressed+1]='Set'..i end
 end
 function Flight.pilot(c)
  if not valid(c) or c.bLost then return false end
  local seat=c.Seat
  return valid(seat) and (seat.Kind==1 or seat.Kind==2)
 end
 function Flight.keys(c,pc,state,t)
  local pressed={}
  local pilot=Flight.pilot(c)
  local enabled=not pc.bShowMouseCursor and not gs:IsGamePaused(c)
  if not pilot then state.keyboard=nil end
  for _,k in ipairs(flightKeys)do
   local down=(pilot or k=='ScrollLock') and tapped(pc,k)
   if not down then state[k]=nil
   elseif not enabled then state[k]=math.huge
   elseif not state[k] or t>=state[k] then
    pressed[#pressed+1]=k
    local repeatable=k=='PageUp' or k=='PageDown'
    if repeatable or k=='Insert' or k=='Delete' then state.keyboard=true end
    state[k]=repeatable and (t+(state[k] and .09 or .4)) or math.huge
   end
  end
  local n=#pressed
  mouse(c,pc,state,t,enabled and pilot,pressed)
  if #pressed>n then state.keyboard=nil end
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
  if delay==0 then
   -- A burst may represent several detents. Bound sustained requests
   -- independently of frame rate, using one budget across all axes.
   local left=math.min(8,(nextAt.wheel or 8)+math.max(0,t-(nextAt.at or t))*32)
   if left<1 then return false end
   nextAt.wheel=left-1;nextAt.at=t
  end
  nextAt[key]=t+delay
  fd.limits[id]=nextAt
  fd.pending[#fd.pending+1]={c=c,key=key,t=t,source=id,seat=c.Seat.Kind}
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
  self.panelFocus,self.panelKeyboard=fd.keys.focus,fd.keys.keyboard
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
  local f=self.p.F
  if (phase==3 or phase==4) and f.bAirborne and f.DestX>f.X and (phase==4 or f.DestX-f.X<=45000) then
   fd.ops:terrain(f,t)
  end
  fd:step(self.p.F,t,phase,pilot,pressed)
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
