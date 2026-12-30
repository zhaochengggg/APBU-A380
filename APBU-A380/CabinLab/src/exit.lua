-- Reverse the actual walk in the current design, down to the terminal.
local exitOrder=plan.order
local function aisleWay(n)
 local way=plan.routes[n.Index+1]
 local out={}
 for k=#way,3,-1 do
  local t=way[k]
  out[#out+1]={t[1],t[2],t[3],math.max(t[4],17),k==3 and 'terminal' or t[5]}
 end
 return out
end
function A380:deplane(t)
 if not valid(self.door) or self.door.State==0 then return end
 if not self.exitBegin then
  self.exitBegin=t;self.exitQueue=1;self.exitAt=t+.35
  self.disembark={}
  for _,v in ipairs({self.people,self.regular}) do for _,r in ipairs(v)do self.disembark[#self.disembark+1]=r end end
 end
 if self.exitQueue<=#exitOrder and t>=self.exitAt then
  local number=exitOrder[self.exitQueue];self.exitQueue=self.exitQueue+1
  for _,r in ipairs(self.disembark)do
   if not r.gone and r.sat and r.number==number and valid(r.who) and (r.who.PState==3 or (r.who.PState==7 and loc(r.who).Z>plan.baseZ-8)) then
    local a=r.who;local m=a.CharacterMovement
    r.egress={steps=aisleWay(self.seats[number]),index=1,start=t}
    out('EXIT_START',number,a.PState,vec(loc(a)),m.MovementMode,a.CapsuleComponent:GetCollisionEnabled(),t-self.exitBegin)
    a.PState=0
    a:SetActorEnableCollision(true)
    a.CapsuleComponent:SetCollisionEnabled(3)
    m.bRunPhysicsWithNoController=true
    m:SetMovementMode(1,0);m.MaxWalkSpeed=224
    -- Stagger the arrival *at the landing*. If a nearer seat follows one
    -- farther away, its occupant would otherwise reach the turn at the same time.
    local nextSeat=self.seats[exitOrder[self.exitQueue] or -1]
    local gap=1.0
    if valid(nextSeat)then
     local ahead=math.abs(loc(self.seats[number]).X-plan.entry.x)
     local behind=math.abs(loc(nextSeat).X-plan.entry.x)
     gap=gap+math.max(0,(ahead-behind)/195)
    end
    self.exitAt=t+gap
    break
   end
  end
 end
 for _,r in ipairs(self.disembark)do
  local e=r.egress;local a=r.who
  if e and not e.done and valid(a)then
   local q=e.steps[e.index]
   local v=loc(a);local d,dx,dy=xyDistance(v,q[1],q[2])
   
   if a.PState~=0 or t-e.start>38 then
    out('EXIT_STOP',r.number,a.PState,e.index,vec(v),t-e.start)
    if a.PState==0 then a.PState=7 end
    e.done=true
   elseif d<q[4] and math.abs(v.Z-q[3])<36 then
    if q[5]then out('EXIT_STEP',r.number,q[5],vec(v),t-e.start)end
    e.index=e.index+1
    if e.index>#e.steps then
     a.PState=7;a.CharacterMovement.MaxWalkSpeed=170
     e.done=true
     out('EXIT_HANDOFF',r.number,vec(v),t-self.exitBegin)
    end
   elseif d>.05 then
    a:AddMovementInput(V(dx/d,dy/d,0),math.min(1,math.max(.43,d/56)),true)
   end
  end
 end
end
