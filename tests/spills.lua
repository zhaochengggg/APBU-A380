-- Offline 02 regression only. The game draws the failure, handles the two
-- expired requests and cleans all four hazards. Never write hazard state.
local function testSpills()
 for _,v in ipairs({{'TJGameMode','Next',0x3c8,'Float'},{'TJGameMode','Seed',0x3c4,'Int'},
                     {'TJPlayerState','Clean',0x36c,'Int'}})do
  RegisterCustomProperty({Name='SpillQA'..v[2],BelongsToClass='/Script/TrashJet.'..v[1],
   OffsetInternal=v[3],Type=PropertyTypes[v[4]..'Property']})
 end
 local seen,passengers={},{}
 local before,inputs=A380.pulse,MP.inputs
 local step,due,initial=0,0,0
 local function inspect(side)
  local count=0
  for _,h in ipairs(FindAllOf('TJHazard')or{})do
   if valid(h) and (h.Kind==3 or h.Kind==4 or h.Kind==6) and valid(h.Visual) and h.Visual:IsVisible() then
    local v=loc(h)
    local b,e=V(0,0,0),V(0,0,0)
    sys:GetComponentBounds(h.Visual,b,e,{})
    if not seen[name(h)] then
     out('SPILL',side,h.Kind,vec(v),vec(h.Sphere:K2_GetComponentLocation()),vec(b))
     seen[name(h)]=true
    end
    count=count+1
   end
  end
  return count
 end
 function A380:pulse(t)
  before(self,t)
  if t<due or not next(mpSession.users) or step>22 then return end
  local s,p,c=self.s,self.p,self.c
  local n=inspect('host')
  if step==0 then
   initial=c.PlayerState.SpillQAClean
   station(7).State=0;station(8).State=0
   s.Day=2;s.Cycle=0;s.Active.Danger=1;s.Phase=3;s.PhaseStart=t
   p.F.Alt=2600;p.F.X=2000;p.F.Speed=84;p.F.Throttle=.76;p.F.DestX=100000
   p.F.bPower=true;p.F.bEng0=true;p.F.bEng1=true;p.F.Fuel=100;p.F.Hull=100
   p.F.APAltitude=2600;p.F.bGear=false;p.F.bDoorOpen=false;p.F.bAP=true
   p.F.bAirborne=true;p.F.bBelt=true
   for _,a in ipairs(FindAllOf('TJPassenger'))do
    if #passengers==2 then break end
    if a.PState==0 then
     local i=#passengers*18
     local seat=plan.seats[i+1]
     a.SeatIndex=i;a.bSelected=true;a.GateStage=3;a.PState=3;a.bAsleep=false
     move(a,seat.x,seat.y,seat.z+68)
     passengers[#passengers+1]=a
    end
   end
  elseif step==1 then
   local gm=get('TJGameMode')
   gm.SpillQANext=.10;gm.SpillQASeed=3
   for _,a in ipairs(passengers)do a.NeedStart=t-.1;a.NeedDeadline=t+.52;a.Need=4 end
   for _,a in ipairs(FindAllOf('TJItem'))do
    if a.Kind==4 then
     local v=loc(a);move(c,v.X,v.Y+90,322);self.pc:SetControlRotation(R(-4,-90))
     c:ServerGrab(a,loc(a));break
    end
   end
  elseif step==3 or step==6 or step==14 or step==17 then
   c:ServerUse(false)
   c.CharacterMovement:StopMovementImmediately()
   -- Approach from the aisle, then inside the lavatory. Aim at the
   -- actual propagated puddle since its offset is random.
   if step==3 or step==6 then
    move(c,step==3 and 620 or 405,4,step==3 and 320 or 544)
    self.pc:SetControlRotation(R(-58,-90))
   elseif step==14 then
    move(c,-541,140,320);self.pc:SetControlRotation(R(-58,90))
   else
    for _,w in ipairs(FindAllOf('TJHazard')or{})do
     if valid(w) and w.Kind==3 and valid(w.Visual) and w.Visual:IsVisible() then
      local v=loc(w);move(c,v.X,v.Y-73,320);self.pc:SetControlRotation(R(-58,90));break
     end
    end
   end
  elseif step==4 or step==7 or step==15 or step==18 then
   assert(valid(c.Held) and c.Held.Kind==4,'Mop was not picked up')
   c:ServerUse(true)
  elseif step==9 or step==20 then c:ServerUse(false)
  elseif step==22 then out('SPILL_DONE','host',n,c.PlayerState.SpillQAClean-initial) end
  step=step+1
  due=t+(step==1 and .40 or step==2 and .31 or .67)
 end
 function MP:inputs(t)
  inputs(self,t)
  if step>0 or t<due then return end
  due=t+.15
  local n=inspect('guest')
  local observed=0
  for _ in pairs(seen)do observed=observed+1 end
  if n==0 and observed>=4 then step=1;out('SPILL_DONE','guest',n)end
 end
end
testSpills()
