-- Personal carry-ons use the stock TJItem, stay loose in their shelf and
-- never consume a freight cell. Resolve occupancy from the visible mesh:
-- a passenger's original bag may be in the other row, or in someone's hand.
local function bagType(a)
 return valid(a)and a.Kind==22 and a.CargoLot==-1 and a.CargoTie.Cells==0 and a.ClosetSlot==-1 and not a.bSecured and shown(a)
end
local function cabinBag(a)return bagType(a)and not valid(a.Holder)end
local function cabinBagList()
 local names={}
 for _,it in ipairs(FindAllOf('TJItem')or{})do
  if it.Kind==22 then names[name(it)]=true end
 end
 return names
end
local function binTarget(c)
 local q,ray=lookRay(c);local best,score=nil,1e9
 for i,r in ipairs(plan.seats)do
  local b=r.bin
  if not r.tuck and b and math.abs(q.Z-r.z-108)<68 and math.abs(ray.Y)>.24 then
   local d=(b[2]-(b[2]>0 and 16 or -16)-q.Y)/ray.Y
   local x,z=q.X+d*ray.X-b[1],q.Z+d*ray.Z-b[3]-16
   if d>0 and d<298 and math.abs(x)<36 and math.abs(z)<38 then
    local f=x*x+z*z+d*.5
    if f<score then best=i;score=f end
   end
  end
 end
 return best
end
local function binOf(a)
 if not cabinBag(a) then return end
 local v,e={},{}
 sys:GetComponentBounds(a.Mesh,v,e,{})
 v=air(v)
 local best,dist=nil,1e9
 for i,r in ipairs(plan.seats)do
  local b=r.bin
  if b and not r.tuck and math.abs(v.X-b[1])<27 and math.abs(v.Y-b[2])<23 and math.abs(v.Z-e.Z-b[3])<12 then
   local d=(v.X-b[1])^2+(v.Y-b[2])^2
   if d<dist then best=i;dist=d end
  end
 end
 return best
end
local function inBin(i,skip)
 for _,a in ipairs(FindAllOf('TJItem')or{})do
  if a.Kind==22 and name(a)~=skip and binOf(a)==i then return a end
 end
end
local function layBag(picked,i)
 local slot=plan.seats[i].bin
 local m=picked.Mesh
 if not cabinBag(picked)or not valid(m)or name(picked.RootComponent)~=name(m)then return end
 if not m:IsSimulatingPhysics(FName('None'))then m:SetSimulatePhysics(true)end
 local vel=V(0,0,0)
 m:SetPhysicsLinearVelocity(vel,false,FName('None'))
 m:SetPhysicsAngularVelocityInDegrees(vel,false,FName('None'))
 picked:K2_SetActorRotation(R(0,slot[2]>0 and 180 or 0,0),true)
 local center,extent={},{}
 sys:GetComponentBounds(m,center,extent,{})
 local base=loc(picked)
 center=air(center)
 move(picked,base.X+slot[1]-center.X,base.Y+slot[2]-center.Y,base.Z+slot[3]+extent.Z-center.Z)
 local after={};sys:GetComponentBounds(m,after,{},{})
 out('BIN',i-1,name(picked),vec(air(after)),vec(extent))
 return picked
end
local function storeCabinBag(seat,number,seen)
 if not seen then return end
 local v=loc(seat);local picked
 for _,it in ipairs(FindAllOf('TJItem')or{})do
  if not seen[name(it)] and cabinBag(it)then
   local at=loc(it)
   -- The game takes X from the actual seat and Z from the fixed cabin.
   -- It may have emitted this bag just before the origin changed.
   local z=at.Z-originZ
   if math.abs(at.X-v.X)<54 and math.abs(math.abs(at.Y)-125)<52 and
     (at.Z>=156 and at.Z<=242 or z>=156 and z<=242)then
    if picked then out('BIN_SKIP',number,'ambiguous');return end
    picked=it
   end
  end
 end
 if not picked then out('BIN_SKIP',number,'no new bag');return end
 local i=number+1
 if inBin(i,name(picked))then
  local nearest=1e9
  for n,r in ipairs(plan.seats)do
   local d=math.abs(r.x-v.X)+math.abs(r.y-v.Y)
   if r.d==plan.seats[number+1].d and not r.tuck and d<nearest and not inBin(n,name(picked))then nearest=d;i=n end
  end
  if nearest==1e9 then out('BIN_SKIP',number,'full');return end
 end
 return layBag(picked,i)
end
function Hold:binInput(req)
 local c=self.c;local a=req and req.a or c.Held
 if valid(a) and not bagType(a)then return end
 local i=binTarget(c)
 if not i then return end
 local other=inBin(i,name(a))
 if valid(a)then
  if valid(other)then return false,'这个行李格已有包，请换一个空格'end
  if name(c.Held)==name(a)then c:ServerRelease(0)end
  if valid(c.Held)or valid(a.Holder)then return false,'未放下登机包'end
  if not layBag(a,i)then return false,'登机包未放稳'end
  return true,'已放回登机包 · '..plan.seats[i].label
 elseif other then
  c:ServerGrab(other,other:K2_GetActorLocation())
  if name(c.Held)==name(other)then out('BIN_TAKE',i,name(other));return true,'已拿取登机包'end
  return false,'靠近行李架再拿取'
 end
end

-- Both the UE input callback and the Lua frame can see a click. Dispatch
-- exactly once, never recycle Q, right-click throws or a fresh native grab.
function Hold:inputsTick(t)
 local c,pc=self.c,self.pc
 local req=self.request;self.request=nil
 local left=edge(self.inputs,pc,'LeftMouseButton',t)
 local alt=edge(self.inputs,pc,'E',t)
 if self.p.F.bCrashed or self.s.Phase>=6 or not handsFree(c,pc)or valid(c.ClimbLadder)then return end
 if req and (t-req.t>.22 or not valid(req.a)or name(req.a)~=req.key or req.a.Kind~=req.kind or req.a.CargoLot~=req.lot or req.a.Seed~=req.seed)then return end
 if not req and not left and not alt then return end
 if t-(self.lastAction or -50)<.09 or tapped(pc,'Q')or tapped(pc,'RightMouseButton')then return end
 if not req and left and t-(self.grabTime or -50)<.06 then return end
 if alt and t-planeState.lastInteraction<.065 then return end
 local key=alt and 'E'or'Left'
 if req then key=(req.action==1 or req.action==3)and 'E'or'Left'end
 self.mutating=true
 local ok,done,msg=pcall(function()
  if inHold(c)then return self:cargoInput(req,key,t)end
  if key=='Left'then return self:binInput(req)end
 end)
 self.mutating=false
 if not ok then out('INPUT_ERROR',done);return end
 if done~=nil then
  self.lastAction=t
  if key=='E'then planeState.pendingE=nil end
  out('STORAGE_INPUT',key,done,msg,name(c.Held))
  if not done and msg and t-self.lastNotice>1.4 then
   self:say(msg);self.lastNotice=t
  end
 end
end
