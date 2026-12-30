-- In-cabin controls. Only this game's own player controller is read.
local needNames={[1]='热餐',[2]='咖啡',[3]='汽水',[4]='呕吐袋',[5]='枕头'}
local function seatLabel(i)
 return plan.seats[i+1].label
end
function A380:message(text)
 if self.opts.notify==false then return end
 -- Explicit reports share the stock message queue. Do not add a camera HUD.
 toast(self.s,text,text)
 out('NOTICE',text)
end
-- Warn the player upstairs if the flight deck needs attention. Read only.
local function flightIssue(f)
 if not f.bPower then return '供电中断' end
 if not f.bEng0 or not f.bEng1 then return '发动机故障' end
end
function A380:monitorCockpit()
 local f=self.p.F
 if not f.bAirborne or f.bCrashed then return end
 local issue=flightIssue(f)
 local away=not valid(self.c.Seat)
 local dropped=self.autopilotSeen and not f.bAP
 local changed=issue and self.powerWarning~=issue
 if away and (dropped or changed) then
  local label=dropped and '自动驾驶已断开' or issue
  self:message(label..'，请返回驾驶舱')
  out('FLIGHT_ALERT',label,issue or '-')
 end
 self.autopilotSeen=f.bAP;self.powerWarning=issue or false
end
-- Count all active cargo lots, even kinds for which we have no slot rule.
-- This is a gate-time physical count, independent of fare or delivery logic.
local freightNames={[20]='箱A',[21]='箱B',[22]='箱C',[23]='旅行袋',[24]='背包',
 [25]='易碎箱',[26]='破损箱',[27]='保险箱',[28]='鸡笼',[30]='烟花箱',[32]='气球箱',
 [33]='气球',[34]='桶',[36]='钢琴',[37]='设备',[38]='面粉包',[39]='自行车',[40]='沙滩球',
 [41]='足球',[42]='救生圈',[47]='工业磁铁',[48]='蜂箱'}
function A380:freightCount()
 local signed,held,bags,stowed=0,0,0,0
 local miss,byType={},{}
 for _,a in ipairs(FindAllOf('TJItem')or{})do
  if valid(a)and a.CargoLot>=0 and shown(a) then
   local r=self.hold.tied[name(a)]
   local loaded=r and r.seed==a.Seed and r.lot==a.CargoLot and r.mask==a.CargoTie.Cells and not valid(a.Holder)
   if a.CargoLot==50 then
    bags=bags+1
    if loaded then stowed=stowed+1 end
   else
    signed=signed+1
    if loaded then held=held+1
    else byType[a.Kind]=(byType[a.Kind]or 0)+1 end
   end
  end
 end
 local keys={}
 for k in pairs(byType)do keys[#keys+1]=k end
 table.sort(keys)
 for _,k in ipairs(keys)do miss[#miss+1]=(freightNames[k]or('编号'..k))..'×'..byType[k] end
 if stowed<bags then miss[#miss+1]='托运×'..(bags-stowed)end
 local list=table.concat(miss,' ')
 out('FREIGHT_AUDIT',self.s.Day,held,signed,stowed,bags,list)
 return held,signed,stowed,bags,list
end
function A380:summary(detail)
 local on,up,low=0,0,0
 for _,a in ipairs(FindAllOf('TJPassenger')or{})do
  if self.s.Phase~=0 and passengerPresent(a) and a.PState>=3 then
   on=on+1
   if level(a.SeatIndex)==1 then up=up+1 else low=low+1 end
  end
 end
 local n,b,loads=self.hold:total()
 local need={}
 if self.s.Phase==3 then
  for _,r in ipairs(self.people)do
   if not r.gone and valid(r.who) and r.who.Need~=0 and level(r.number)==1 then
    need[#need+1]=seatLabel(r.number)..(needNames[r.who.Need] or '')
   end
  end
 end
 local more=''
 if #need>0 then more='  楼上 '..table.concat(need,' ',1,math.min(#need,3))
 elseif self.s.Phase==1 and self.begun and not self.finished then more='  在途 '..math.max(0,self.s.SeatsTaken-on)end
 if self.s.Phase==3 then
  local f=self.p.F
  local caution=flightIssue(f) or (not f.bAP and '自动驾驶关')
  if caution then more='  '..caution..more end
 end
 if self.s.Phase==1 then
  local done,all,stowed,bags,list=self:freightCount()
  if detail then
   self:message((list~='' and ('场内未绑  '..list) or '场内货物及托运均已绑好')..string.format('  架 %d 格 地 %d 格',b,n-b))
  else
   self:message(string.format('上 %d 主 %d  %d/%d 格  已绑货 %d/%d 托运 %d/%d%s',up,low,n,#self.hold.slots,done,all,stowed,bags,list~='' and '  再按 F8 查漏' or more))
  end
 else
  self:message(string.format('上层 %d/%d  主舱 %d/%d  底舱 %d/%d 格（架 %d，地 %d）%s',up,plan.counts[2],low,plan.counts[1],n,#self.hold.slots,b,n-b,more))
 end
 out('SUMMARY',up,low,n,on,self.s.SeatsTaken)
end
function A380:command(key,t)
 local s=self.s
 if key=='F4' or key=='F5' then
  local ok,msg=self.hold:press(key,t)
  if msg then self:message(msg)end
  return
 end
 if key=='F10' then
  local ok,moved,message=pcall(self.hold.unstick,self.hold)
  if not ok then out('STAIR_CHECK_ERROR',moved);self:message('无法确认梯口安全，已取消')
  elseif message then self:message(message)end
  return
 end
 if key=='F8' then
  local ok,why=pcall(self.hold.movementReport,self.hold)
  if not ok then out('MOVE_CHECK_ERROR',why)end
  local detail=s.Phase==1 and self.lastCountAt and t>=self.lastCountAt and t-self.lastCountAt<=4
  if detail then self.lastCountAt=nil else self.lastCountAt=t end
  self:summary(detail);return
 end
end
function A380:keys(t)
 self.hold.c,self.hold.pc=self.c,self.pc
 if self.framePending then runwayOrigin(self)end
 self.keyState=self.keyState or {}
 for _,k in ipairs({'F4','F5','F8','F10'})do
  if edge(self.keyState,self.pc,k,t)and not self.pc.bShowMouseCursor and not gs:IsGamePaused(self.c)then
   self:command(k,t)
  end
 end
end
