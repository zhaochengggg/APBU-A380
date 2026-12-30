-- Only issue one supplemental request at once. The game's passenger and crew
-- handle item matching, satisfaction, and Served. Never modify the balance.
local serviceStops=plan.order
local serviceTypes={2,3,1,2,1,3}
local function ownRequest(r)
 return r and valid(r.who) and r.who.Need==r.kind and math.abs(r.who.NeedStart-r.started)<0.1
end
function A380:markCall(i,on)
 self.lamps=self.lamps or {}
 local lamp=self.lamps[i]
 if not valid(lamp) and on then
  local v=loc(self.seats[i])
  lamp=component(self.p,'PointLightComponent',v.X+10,v.Y*.87,v.Z+139)
  lamp:SetCastShadows(false);lamp:SetAttenuationRadius(107)
  lamp:SetLightColor({R=.025,G=.84,B=1,A=1},false)
  self.lamps[i]=lamp
 end
 if valid(lamp)then lamp:SetIntensity(on and 1700 or 0)end
 out('CALL_LIGHT',i,on)
end
function A380:readCalls(t)
 if self.checkNeeds and t<self.checkNeeds then return end
 self.checkNeeds=t+.3
 for _,r in ipairs(self.people)do
  local a=r.who;local i=r.number
  if level(i)==1 and r.sat and not r.gone then
   local value=valid(a) and a.PState==3 and a.Need or 0
   if value~=(self.calls[i]or 0)then
    self:markCall(i,value~=0)
    self.calls[i]=value
    if value~=0 and not (self.order and self.order.number==i)then
     out('NATIVE_REQUEST',i,value,t)
     self:message(seatText(i)..'  想要'..(needNames[value]or '服务'))
    end
   end
  end
 end
end
function A380:stopService()
 local r=self.order
 if ownRequest(r)then
  r.who.Need=0
  out('END_REQUEST',r.number,r.kind)
 end
 self.order=nil
 for i,v in pairs(self.calls)do if v>0 then self:markCall(i,false)end end
 self.calls={}
end
function A380:service(t)
 if self.seated==0 then return end
 self:readCalls(t)
 if not self.nextService then self.nextService=t+12 end
 if self.order then
  local r=self.order
  if not ownRequest(r) then
   out('REQUEST_CHANGED',r.number,r.kind,valid(r.who) and r.who.Need or '-',t-r.started)
   self.order=nil
   self.nextService=t+52
  elseif t>r.expires then
   self:stopService()
   self.nextService=t+52
  end
  return
 end
 if t<self.nextService then return end
 local f=self.p.F
 self.nextService=t+4
 if not f.bAirborne or f.bCrashed or f.Alt<150 or f.DestX-f.X<11800 then return end
 for _,v in pairs(self.calls)do if v~=0 then return end end
 for _,i in ipairs(serviceStops)do
  for _,r in ipairs(self.people)do
   local a=r.who
   if r.number==i and r.sat and not r.gone and not self.picked[i] and valid(a) and a.PState==3 and a.Need==0 and not a.bAsleep and a.SeatIndex==i then
    local k=serviceTypes[(self.orderCount%#serviceTypes)+1]
    self.orderCount=self.orderCount+1
    self.picked[i]=true
    self.order={number=i,who=a,kind=k,started=t,expires=t+96}
    a.NeedStart=t;a.NeedDeadline=t+95;a.Need=k
    self:message(seatText(i)..'  想要'..needNames[k]..'  从前门内侧上楼')
    out('REQUEST',i,k,t,a.NeedDeadline)
    return
   end
  end
 end
end
