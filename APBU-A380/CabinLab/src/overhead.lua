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
 move(picked,base.X+slot[1]-center.X,base.Y+slot[2]-center.Y,base.Z+slot[3]+extent.Z-center.Z)
 local after={};sys:GetComponentBounds(m,after,{},{})
 out('BIN',i-1,name(picked),vec(after),vec(extent))
 return picked
end
local function storeCabinBag(seat,number,seen)
 if not seen then return end
 local v=loc(seat);local picked
 for _,it in ipairs(FindAllOf('TJItem')or{})do
  if not seen[name(it)] and cabinBag(it)then
   local at=loc(it)
   -- The game takes X from the actual seat and Z from the fixed cabin.
   if math.abs(at.X-v.X)<54 and math.abs(math.abs(at.Y)-125)<52 and
     at.Z>=156 and at.Z<=242 then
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
-- A personal bag is loose luggage. Observe a real left-click release;
-- putting it down elsewhere, throwing and Q remain the game's actions.
function Hold:listenBins()
 RegisterHook('/Script/TrashJet.TJCrew:ServerRelease',function(ctx,power)
  if not valid(self.c)or not valid(self.p)or name(ctx:get())~=name(self.c)then return end
  local a=self.c.Held
  if not bagType(a)or power:get()>0 or not handsFree(self.c,self.pc)then return end
  if not tapped(self.pc,'LeftMouseButton')or tapped(self.pc,'Q')or tapped(self.pc,'RightMouseButton')then return end
  local slot=binTarget(self.c)
  if slot then self.binRequest={a=a,key=name(a),seed=a.Seed,i=slot,t=gs:GetTimeSeconds(self.s)}end
 end)
end
function Hold:inputsTick(t)
 local r=self.binRequest;self.binRequest=nil
 if not r or t-r.t>.22 or self.p.F.bCrashed or self.s.Phase>=6 then return end
 if not cabinBag(r.a)or name(r.a)~=r.key or r.a.Seed~=r.seed or valid(self.c.Held)then return end
 if not inBin(r.i,r.key)then layBag(r.a,r.i)end
end
