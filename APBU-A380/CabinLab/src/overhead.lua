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
   if math.abs(at.X-v.X)<54 and math.abs(math.abs(at.Y)-125)<52 and at.Z>=156 and at.Z<=242 then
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
-- Transit through the demo's departure cleanup uses an internal reference
-- component. Keep the visible, grabbable mesh at its chosen bin.
local function transferCabinBags(game,down,requested)
 local count=0
 game.transfers=game.transfers or {}
 game.binPins=game.binPins or {}
 if down then
  for _,a in ipairs(FindAllOf('TJItem')or{})do
   local key=name(a)
   if (not requested or key==requested) and a.Kind==22 and not game.transfers[key] and cabinBag(a)and name(a.RootComponent)==name(a.Mesh)then
    local i=binOf(a)
    if i then
     local m=a.Mesh;local u=loc(a);local b=plan.seats[i].bin
     local x=math.min(878,math.max(-416,b[1]))
     local at=V(x,b[2]>0 and 117 or -117,plan.baseZ-52)
     local pin=game.binPins[key]
     if not valid(pin)or name(pin:GetOwner())~=key then
      local cl=StaticFindObject('/Script/Engine.SceneComponent')
      local tr=km:MakeTransform(world(at.X,at.Y,at.Z),R(),V(1,1,1))
      pin=a:AddComponentByClass(cl,true,tr,false);game.binPins[key]=pin
     elseif valid(pin:GetAttachParent())then pin:K2_DetachFromComponent(1,1,1,false)end
     if valid(pin)then
      local r={a=a,at=u,col=m:GetCollisionEnabled(),pin=pin,tag=a.Seed,tick=a:IsActorTickEnabled()}
      game.transfers[key]=r
      m:SetSimulatePhysics(false);m:SetCollisionEnabled(1)
      if r.tick then a:SetActorTickEnabled(false)end
      put(pin,at.X,at.Y,at.Z);a.RootComponent=pin
      m:K2_AttachToComponent(pin,FName('None'),1,1,1,false)
      put(m,u.X,u.Y,u.Z);count=count+1
     end
    end
   end
  end
 else
  for key,old in pairs(game.transfers)do
   if not requested or key==requested then
    local a=old.a;game.transfers[key]=nil
    if valid(a)and valid(a.Mesh)and valid(old.pin)and name(a.RootComponent)==name(old.pin)then
     local m=a.Mesh;local actual=loc(a)
     m:K2_DetachFromComponent(1,1,1,false);a.RootComponent=m
     if cabinBag(a)and old.tag==a.Seed then
      move(a,old.at.X,old.at.Y,old.at.Z+.15)
      m:SetCollisionEnabled(old.col);m:SetSimulatePhysics(true)
      count=count+1
     else move(a,actual.X,actual.Y,actual.Z)end
     old.pin:K2_AttachToComponent(m,FName('None'),2,2,2,false)
     if old.tick then a:SetActorTickEnabled(true)end
    end
   end
  end
 end
 out('BAGS',down and 'secured' or 'bins',count)
end
local function unclipCabinBags(game)
 RegisterHook('/Script/TrashJet.TJCrew:ServerGrab',function(ctx,item)
  if game.lowerStow and valid(game.c) and name(ctx:get())==name(game.c)then
   local a=item:get()
   if valid(a)and a.Kind==22 and a.CargoLot==-1 and game.transfers and game.transfers[name(a)]then transferCabinBags(game,false,name(a))end
  end
 end)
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
  if self.game.lowerStow then transferCabinBags(self.game,true,name(a))end
  return true,'已放回登机包 · '..plan.seats[i].label
 elseif other then
  if self.game.lowerStow then transferCabinBags(self.game,false,name(other))end
  c:ServerGrab(other,other:K2_GetActorLocation())
  if name(c.Held)==name(other)then out('BIN_TAKE',i,name(other));return true,'已拿取登机包'end
  if self.game.lowerStow then transferCabinBags(self.game,true,name(other))end
  return false,'靠近行李架再拿取'
 end
end

-- ServerRelease has a native short grab cooldown. A failed snap may be
-- retried only for this same dropped item while the player has not moved
-- away, picked something else, used Q or given another command.
local function reclaimDropped(h,t)
 local r=h.reclaim
 if not r then return end
 local a,c=r.a,h.c
 if t<r.t or t-r.t>.62 or not shown(a) or name(a)~=r.key or a.Seed~=r.seed
  or a.CargoLot~=r.lot or a.Kind~=r.kind or valid(c.Held) or valid(a.Holder)
  or a.CargoTie.Cells~=0 or a.ClosetSlot>=0 then h.reclaim=nil;return end
 local v,u=loc(a),loc(c)
 if (v.X-u.X)^2+(v.Y-u.Y)^2+(v.Z-u.Z)^2>164^2 then h.reclaim=nil;return end
 if t<r.retry then return end
 h.mutating=true
 c:ServerGrab(a,a:K2_GetActorLocation())
 h.mutating=false
 h.reclaim=nil
 if name(c.Held)==r.key then out('STILL_HELD',r.key,t-r.t)end
end

-- Both the UE input callback and the Lua frame can see a click. Dispatch
-- exactly once, never recycle Q, right-click throws or a fresh native grab.
function Hold:inputsTick(t)
 local c,pc=self.c,self.pc
 local req=self.request;self.request=nil
 local left=edge(self.inputs,pc,'LeftMouseButton',t)
 local alt=edge(self.inputs,pc,'E',t)
 if self.p.F.bCrashed or self.s.Phase>=6 or not handsFree(c,pc)or planeState.climb or valid(c.ClimbLadder)then self.reclaim=nil;return end
 if self.reclaim then
  if req or left or alt or tapped(pc,'Q')or tapped(pc,'RightMouseButton')or (self.grabTime or -100)>self.reclaim.t then self.reclaim=nil
  else reclaimDropped(self,t)end
 end
 if not inHold(c)then
  if bagType(c.Held)and binTarget(c)then
   if not self.atBin then self.atBin=true;self:say('左键放回登机包   Q 散放')end
  else self.atBin=false end
 end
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
  self.lastAction=t;self.peekId=nil
  self.notice=not done and msg and {msg=msg,bad=true,untilT=t+1.35}or nil
  if key=='E'then planeState.pendingE=nil end
  -- A rejected load must leave the original piece in hand. A native
  -- put-down may have run first within this very click.
  if not done and req and req.action==0 and not valid(c.Held)and not valid(req.a.Holder)and req.a.CargoTie.Cells==0 and shown(req.a)then
   req.retry=t+.43;self.reclaim=req
  end
  out('STORAGE_INPUT',key,done,msg,name(c.Held))
  if msg then self:say(msg)end
 end
end
