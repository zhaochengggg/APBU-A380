local function cabinBag(item)
 return valid(item) and item.Kind==22 and item.CargoLot==-1 and item.CargoTie.Cells==0
  and item.ClosetSlot==-1 and not valid(item.Holder) and not item.bSecured
end
local function cabinBagList()
 local names={}
 for _,it in ipairs(FindAllOf('TJItem')or{})do
  if it.Kind==22 then names[name(it)]=true end
 end
 return names
end
local function storeCabinBag(seat,number,seen)
 if not seen then return end
 local v=loc(seat);local s=v.Y>0 and 1 or -1
 local picked=nil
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
 local m=picked.Mesh
 if not valid(m) or not m:IsSimulatingPhysics(FName('None'))then out('BIN_SKIP',number,'not loose');return end
 local pos=loc(picked)
 local vel=V(0,0,0)
 m:SetPhysicsLinearVelocity(vel,false,FName('None'))
 m:SetPhysicsAngularVelocityInDegrees(vel,false,FName('None'))
 picked:K2_SetActorRotation(R(0,s>0 and 180 or 0,0),true)
 local center,extent={},{}
 sys:GetComponentBounds(m,center,extent,{})
 local base=loc(picked)

 local slot=plan.seats[number+1].bin
 move(picked,base.X+slot[1]-center.X,base.Y+slot[2]-center.Y,base.Z+slot[3]+extent.Z-center.Z)
 local after={};sys:GetComponentBounds(m,after,{},{})
 out('BIN',number,name(picked),vec(after))
 return picked
end
-- The base game clears unmounted outdoor objects on the departure roll.
-- Give each stowed object a temporary interior mount, preserving the visible
-- mesh in its exact compartment. Never capture luggage held or moved by crew.
local function transferCabinBags(game,down,requested)
 local count=0
 for _,r in ipairs(game.people)do
  local a=r.bag
  if not r.gone and r.sat and valid(a) and valid(a.Mesh)and (not requested or name(a)==requested)then
   local m=a.Mesh
   local b=plan.seats[r.number+1].bin
   if down and not r.transfer and cabinBag(a) and m:IsVisible() and name(a.RootComponent)==name(m)then
    local u=loc(a)
    if math.abs(u.X-b[1])<30 and math.abs(u.Y-b[2])<25 and math.abs(u.Z-b[3])<42 and m:IsSimulatingPhysics(FName('None'))then
     local x=math.min(878,math.max(-416,b[1]))
     local at=V(x,b[2]>0 and 117 or -117,plan.baseZ-52)
     local cl=StaticFindObject('/Script/Engine.SceneComponent')
     local tr=km:MakeTransform(world(at.X,at.Y,at.Z),R(),V(1,1,1))
     local pin=a:AddComponentByClass(cl,true,tr,false)
     if valid(pin) then
      r.transfer={at=u,id=name(a),col=m:GetCollisionEnabled(),pin=pin,tag=a.Seed,tick=a:IsActorTickEnabled()}
      m:SetSimulatePhysics(false);m:SetCollisionEnabled(1)
      if r.transfer.tick then a:SetActorTickEnabled(false)end
      put(pin,at.X,at.Y,at.Z)
      a.RootComponent=pin
      m:K2_AttachToComponent(pin,FName('None'),1,1,1,false)
      put(m,u.X,u.Y,u.Z)
      count=count+1
     end
    end
   elseif not down and r.transfer and name(a)==r.transfer.id then
    local old=r.transfer;r.transfer=nil
    if valid(old.pin)and name(a.RootComponent)==name(old.pin)then
     local actual=loc(a)
     m:K2_DetachFromComponent(1,1,1,false)
     a.RootComponent=m
     if m:IsVisible() and cabinBag(a)and old.tag==a.Seed then
      move(a,old.at.X,old.at.Y,old.at.Z+.15)
      m:SetCollisionEnabled(old.col);m:SetSimulatePhysics(true)
      count=count+1
     else
      move(a,actual.X,actual.Y,actual.Z)
     end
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
   if valid(a)and a.Kind==22 and a.CargoLot==-1 then transferCabinBags(game,false,name(a))end
  end
 end)
end
