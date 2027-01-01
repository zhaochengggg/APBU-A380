-- Independently carryable LD3. The carrier has no passenger or contract lot.
-- Contents remain native tagged bags. The host owns membership and resupply.
local Cases={capacity=8}
do
 local markerIndex=48000
 local none=FName('None')
 local function state(g)
  if not g.cases then g.cases={boxes={},inside={},last={},seq=0}end
  return g.cases
 end
 local function bag(a)
  return valid(a) and a.CargoLot==50 and a.Kind>=20 and a.Kind<=24
   and valid(a.Mesh) and not a.bHidden and a.ClosetSlot==-1
 end
 local function carrier(a)
  return valid(a) and valid(a.Mesh) and not a.bHidden and a.Kind==20 and a.CargoLot==-1
 end
 local function loose(a)
  return valid(a) and a.CargoTie.Cells==0 and not a.bSecured and not valid(a.Holder)
   and not valid(a.StowCart) and not valid(a:GetAttachParentActor()) and shown(a)
 end
 local function distance(a,b)
  return (a.X-b.X)^2+(a.Y-b.Y)^2+(a.Z-b.Z)^2
 end
 -- The replicated station is only an identity link. Unreal resolves the
 -- attached actor on late join, even for bags of identical kind and seed.
 local function mark(g,a,id,role)
  local v=loc(a)
  local m=spawn(g.p,'TJStation',v.X,v.Y,v.Z,function(o)o.Kind=0;o.Index=markerIndex end)
  m:SetActorEnableCollision(false)
  for _,k in ipairs({'Body','Trigger','Part','Part2','Glow'})do hide(m[k])end
  if not m:K2_AttachToComponent(a.Mesh,none,2,2,2,false)then m:K2_DestroyActor();return end
  m.Detail='ULD/'..id..'/'..role;m:ForceNetUpdate()
  return m
 end
 local function unmark(link)
  if valid(link)then
   link.Detail='';link:K2_DetachFromActor(1,1,1);link:K2_DestroyActor()
  end
 end
 local function paint(g,b)
  ULD.paint(g,b,Cases.capacity)
  ULD.carry(g,b)
 end
 local function shell(g,a,id,link)
  local m=a.Mesh
  local b={a=a,key=name(a),id=id,link=link,seed=a.Seed,members={},slots={},mesh=m.StaticMesh,scale=m:K2_GetComponentScale(),mats={}}
  for i=0,m:GetNumMaterials()-1 do b.mats[i]=m:GetMaterial(i)end
  local cube=LoadAsset('/Engine/BasicShapes/Cube.Cube')
  if not valid(cube)or not m:SetStaticMesh(cube)then return end
  -- Both dimensions exceed one cell, including after a 90 degree turn.
  m:SetWorldScale3D(ULD.scale)
  state(g).boxes[name(a)]=b
  paint(g,b)
  return b
 end
 local function restore(b)
  ULD.clear(b)
  if not valid(b.a) or not valid(b.a.Mesh)then return end
  local m=b.a.Mesh
  if valid(b.mesh) and name(m.StaticMesh)=='Cube'then
   m:SetStaticMesh(b.mesh);m:SetWorldScale3D(b.scale)
   for i,v in pairs(b.mats)do if valid(v)then m:SetMaterial(i,v)end end
  end
 end
 -- Eight separate pockets inside the straight portion of the LD3.
 -- Coordinates are local to the scaled collision body, not world axes.
 local function pocket(i)
  local j=i-1
  return V((j%2==0 and -25 or 25)/1.18,(j%4<2 and -42 or 6)/1.52,(j<4 and -25 or 25)/1.23)
 end
 local function enclose(r)
  local m=r.a.Mesh
  if m:IsSimulatingPhysics(none)then m:SetSimulatePhysics(false)end
  if m:GetCollisionEnabled()~=0 then m:SetCollisionEnabled(0)end
  if not m.bHiddenInGame then m:SetHiddenInGame(true,false)end
 end
 local function attach(g,b,a,link,slot)
  if not slot or slot<1 or slot>Cases.capacity or b.slots[slot]then return end
  local m=a.Mesh
  local r={a=a,key=name(a),seed=a.Seed,link=link,box=b,slot=slot,collision=m:GetCollisionEnabled(),
   scale=m:K2_GetComponentScale(),physics=m:IsSimulatingPhysics(none)}
  m:SetSimulatePhysics(false);m:SetCollisionEnabled(0)
  if not a:K2_AttachToComponent(b.a.Mesh,none,2,2,1,false)then
   m:SetCollisionEnabled(r.collision);m:SetSimulatePhysics(r.physics);return
  end
  -- Keep native size. A late joiner would otherwise cache the packed
  -- scale as the size to restore on unload.
  m:K2_SetRelativeLocationAndRotation(pocket(slot),R(),false,{},true)
  enclose(r)
  b.slots[slot]=r;b.members[#b.members+1]=r;state(g).inside[r.key]=r
  paint(g,b)
  return true
 end
 local function detach(g,b,i,host,drop)
  local r=table.remove(b.members,i)
  local a=r.a
  if host then unmark(r.link)end
  b.slots[r.slot]=nil;state(g).inside[r.key]=nil
  if not valid(a)or not valid(a.Mesh)then return end
  local m=a.Mesh
  if name(a:GetAttachParentActor())==name(b.a)then a:K2_DetachFromActor(1,1,1)end
  m:SetWorldScale3D(r.scale);m:SetHiddenInGame(false,false)
  if valid(a.Holder) or a.CargoTie.Cells~=0 or a.bHidden then return end
  if drop then
   a:K2_SetActorRotation(R(),true);move(a,drop.X,drop.Y,drop.Z)
  end
  m:SetCollisionEnabled(r.collision);m:SetSimulatePhysics(r.physics)
  if host then a:ForceNetUpdate()end
 end
 local function remove(g,k,b,host)
  Trailer.release(b,host)
  for i=#b.members,1,-1 do detach(g,b,i,host)end
  if host then unmark(b.link)end
  restore(b);state(g).boxes[k]=nil
  if host and carrier(b.a) and b.a.Seed==b.seed then b.a:K2_DestroyActor()end
 end
 -- Cache the parked cart's initial location once per terminal. Do not
 -- chase a moving tug, or generate a second case under the player.
 local function supply(g,st,t)
  if g.s.Phase~=0 and g.s.Phase~=1 or t<(st.check or 0)then return end
  st.check=t+.32
  if not st.pad then
   local tug=station(32,0)
   if not tug then return end
   local base=loc(tug)
   if base.Z>0 then return end
   st.pad=V(base.X-430,base.Y-210,base.Z+66)
  end
  local v=st.pad
  if st.ready then
   local q=st.ready.a
   if carrier(q) and st.boxes[st.ready.key]==st.ready then
    if not valid(q.Holder) and distance(loc(q),v)<165^2 then return end
   end
   st.ready=nil;st.check=t+.55;return
  end
  for _,cls in ipairs({'TJItem','TJCrew','TJPassenger'})do
   for _,a in ipairs(FindAllOf(cls)or{})do
    if valid(a) and not a.bHidden then
     local p=loc(a)
     local limit=st.boxes[name(a)] and 196 or 125
     if math.abs(p.Z-v.Z)<125 and distance(v,p)<limit^2 then return end
    end
   end
  end
  -- A returning tow vehicle, another item or a wall can block the pad.
  local clear={R=0,G=0,B=0,A=0}
  if sys:BoxTraceSingle(g.p,v,V(v.X,v.Y,v.Z+1),V(78,61,58),R(),0,false,{},0,{},true,clear,clear,0)then return end
  st.seq=st.seq+1
  local a=spawn(g.p,'TJItem',v.X,v.Y,v.Z,function(o)o.Kind=20;o.Seed=st.seq%250+1;o.CargoLot=-1 end)
  a:K2_SetActorRotation(R(0,90),true)
  local link=mark(g,a,st.seq,'C')
  local b=link and shell(g,a,st.seq,link)
  if not b then unmark(link);a:K2_DestroyActor();return end
  st.ready=b;a:ForceNetUpdate()
  out('CASE_READY',b.id,vec(v))
 end
 local function insert(g,b,a)
  local st=state(g)
  if not bag(a)or not loose(a)or st.inside[name(a)]or st.boxes[name(a)] or #b.members>=Cases.capacity
    or not carrier(b.a) or b.a.CargoTie.Cells~=0 then return end
  local slot=1;while b.slots[slot]do slot=slot+1 end
  local link=mark(g,a,b.id,'B'..slot)
  if not link then return end
  if not attach(g,b,a,link,slot)then unmark(link);return end
  a:ForceNetUpdate()
  out('CASE_LOAD',b.id,name(a),#b.members)
  return true
 end
 -- Use the same eye and control rotation for both local and remote
 -- players. The host rechecks reach and never accepts an actor ID.
 local function boxTarget(g,c,held)
  local best,score=nil,math.huge
  for _,b in pairs(state(g).boxes)do
   if carrier(b.a) and (b.deck or loose(b.a)) and not valid(b.a.Holder)then
    local d=Trailer.hit(c,b.a.Mesh,{68,85,70},0,held)
    if d and d<score then best,score=b,d end
   end
  end
  return best
 end
 local function pickBag(g,c,held)
  local st=state(g)
  local eye=c.Cam:K2_GetComponentLocation()
  local ray=km:GetForwardVector(c:GetControlRotation())
  local best,score=nil,math.huge
  local clear={R=0,G=0,B=0,A=0}
  for _,a in ipairs(FindAllOf('TJItem')or{})do
   if bag(a) and loose(a) and not st.inside[name(a)]then
    local v,e={},{}
    sys:GetComponentBounds(a.Mesh,v,e,{})
    local dx,dy,dz=v.X-eye.X,v.Y-eye.Y,v.Z-eye.Z
    local dot=dx*ray.X+dy*ray.Y+dz*ray.Z
    local d2=dx*dx+dy*dy+dz*dz
    local cross=math.max(0,d2-dot*dot)
    local rank=cross+d2*.12
    if dot>0 and d2<193^2 and cross<92^2 and rank<score then
     local hit={}
     local blocked=sys:LineTraceSingle(c,eye,V(v.X,v.Y,v.Z),0,false,{c,held},0,hit,true,clear,clear,0)
     if not blocked or distance(hit.ImpactPoint,v)<47^2 then best,score=a,rank end
    end
   end
  end
  return best
 end
 local function usable(g,c)
  return valid(c) and not c.bLost and not valid(c.Seat) and not valid(c.ClimbLadder)
    and not g.p.F.bCrashed and (g.s.Phase==1 or g.s.Phase==5)
 end
 function Cases.press(g,c,t,expected)
  if not g.p:HasAuthority() or not usable(g,c)then return end
  if expected and valid(c.Held)then return end
  local st=state(g)
  local who=name(c)
  if t<(st.last[who]or 0)then return end
  st.last[who]=t+.22
  local held=c.Held
  if valid(held)then
   if g.s.Phase~=1 then return end
   local b=st.boxes[name(held)]
   if not b or name(held.Holder)~=who or #b.members>=Cases.capacity then return end
   local a=pickBag(g,c,held)
   if a and distance(loc(a),loc(held))<185^2 then insert(g,b,a)end
   return
  end
  local b=boxTarget(g,c)
  if not b or (expected and b~=expected)then return end
  local a=b.a
  if #b.members>0 then
   -- Keep E for the native tie on either bank, including the frame in
   -- which a player loosens a web. Unpack away from the tie-downs.
   local center=loc(a)
   for _,slot in ipairs(g.hold.slots)do
    if math.abs(center.X-slot.x)<46 and math.abs(center.Y-slot.y)<42
      and math.abs(center.Z-slot.z)<105 then return end
   end
   -- Unload on the player-facing side. A bag popped out above a
   -- full-height LD3 would pass straight through the cabin floor.
   local v,q=loc(a),loc(c)
   local dx,dy=q.X-v.X,q.Y-v.Y
   local d=math.sqrt(dx*dx+dy*dy)
   if d<1 then return end
   local clear={R=0,G=0,B=0,A=0}
   local drop
   local near={}
   for _,it in ipairs(FindAllOf('TJItem')or{})do
    if name(it)~=b.key and shown(it) and distance(v,loc(it))<300^2 then near[#near+1]=loc(it)end
   end
   -- Prefer the near side, then look behind the case or in a second
   -- row. Sweep over previously unloaded bags, never through a wall.
   local function blocked(from,to)
    return sys:BoxTraceSingle(c,from,to,V(24,24,24),R(),0,false,{a,c},0,{},true,clear,clear,0)
   end
   for _,radius in ipairs({130,207})do
    for _,angle in ipairs({0,.58,-.58,1.16,-1.16,1.74,-1.74,2.32,-2.32,2.9,-2.9})do
     local h,k=math.cos(angle)*radius/d,math.sin(angle)*radius/d
     local pos=V(v.X+dx*h-dy*k,v.Y+dy*h+dx*k,math.min(v.Z+6,q.Z+10))
     local free=distance(pos,q)>52^2
     for _,p in ipairs(near)do
      if (pos.X-p.X)^2+(pos.Y-p.Y)^2<69^2 and math.abs(pos.Z-p.Z)<108 then free=false;break end
     end
     if free then
      local above=V(pos.X,pos.Y,pos.Z+42)
      local clearPath=not blocked(v,pos) or
       (not blocked(V(v.X,v.Y,above.Z),above) and not blocked(above,pos))
      if clearPath then drop=pos;break end
     end
    end
    if drop then break end
   end
   if not drop then return end
   detach(g,b,#b.members,true,drop)
   paint(g,b);out('CASE_UNLOAD',b.id,#b.members)
  end
 end
 -- The local E fallback has already been separated from LMB before
 -- either RPC is sent. Never detach on an attempted grab. A rejected
 -- request must not consume a pending drop, release a bed or clear hands.
 function Cases.listen(g)
  if not g.p:HasAuthority()then return end
  -- Empty-hand E now uses the game's own interaction with that exact
  -- TJItem. No parallel unpack message or guess based on packet timing.
  RegisterHook('/Script/TrashJet.TJCrew:ServerInteract',function(ctx,target)
   if not valid(g.s) or not valid(g.p) or not g.cases then return end
   local c=ctx:get()
   local b=g.cases.boxes[name(target:get())]
   if not b or #b.members==0 or not valid(c) or valid(c.Held)then return end
   local m=g.opts and g.opts.session
   if m and not c:IsLocallyControlled() and (not m.users or not m.users[name(c)])then return end
   Cases.press(g,c,now(g.s),b)
  end)
  RegisterHook('/Script/TrashJet.TJCrew:ServerGrab',function()end,function(ctx,target)
   if not valid(g.s) or not valid(g.p) or not g.cases then return end
   local c,a=ctx:get(),target:get()
   if not valid(a) or name(c.Held)~=name(a) or name(a.Holder)~=name(c)then return end
   local st,key=g.cases,name(a)
   if st.drops then st.drops[key]=nil end
   local b=st.boxes[key]
   if b and b.deck then Trailer.release(b,true)end
  end)
  RegisterHook('/Script/TrashJet.TJCrew:ServerRelease',function(ctx,power)
   if not valid(g.s)or not valid(g.p)or not g.cases or power:get()~=0 then return end
   local c=ctx:get()
   if not usable(g,c) or not valid(c.Held)then return end
   local st,a=g.cases,c.Held
   local b=st.boxes[name(a)]
   local deck
   if b then
    deck=Trailer.target(st,c,a)
    if not deck then return end
   elseif g.s.Phase==1 and bag(a)then
    b=boxTarget(g,c,a)
    if not b or #b.members>=Cases.capacity then return end
   else return end
   st.drops=st.drops or {}
   st.drops[name(a)]={a=a,b=b,c=c,at=now(g.s),seed=a.Seed,deck=deck}
  end)
 end
 -- A release can span several physics frames. Only the original holder's
 -- release may complete, and never after a throw, re-grab or flight reset.
 local function pending(g,st,r,t)
  local a,b=r.a,r.b
  if t-r.at>.45 or not usable(g,r.c) or not valid(a) or a.Seed~=r.seed
    or st.boxes[b.key]~=b or not carrier(b.a) or b.a.Seed~=b.seed then return end
  if valid(a.Holder)then return name(a.Holder)==name(r.c)end
  if not loose(a)then return true end
  if r.deck then
   local m=st.train and st.train[r.deck]
   if valid(m) and distance(loc(a),m:K2_GetComponentLocation())<330^2 then Trailer.mount(st,b,r.deck,true)end
  elseif g.s.Phase==1 and (b.deck or loose(b.a)) and not valid(b.a.Holder)
    and distance(loc(a),loc(b.a))<305^2 then insert(g,b,a)end
 end
 local function host(g,st,t)
  st.reset=g.s.Phase==0 and st.phase and st.phase~=0
  if st.reset then
   st.pad=nil;st.ready=nil;st.check=t+.5;st.last={}
   st.drops=nil
  end
  st.phase=g.s.Phase
  if st.drops then
   for k,r in pairs(st.drops)do
    if not pending(g,st,r,t)then st.drops[k]=nil end
   end
   if not next(st.drops)then st.drops=nil end
  end
  for k,b in pairs(st.boxes)do
   if st.reset or g.s.Phase>=6 or not carrier(b.a) or b.a.Seed~=b.seed or not valid(b.link)then
    remove(g,k,b,true)
   else
    for i=#b.members,1,-1 do
     local r=b.members[i]
     if not bag(r.a) or r.a.Seed~=r.seed or valid(r.a.Holder) or not valid(r.link)
       or name(r.a:GetAttachParentActor())~=k then detach(g,b,i,true)else enclose(r)end
    end
    paint(g,b)
   end
  end
  supply(g,st,t)
 end
 local function sync(g,st)
  local groups,items={},{}
  for _,m in ipairs(FindAllOf('TJStation')or{})do
   if m.Kind==0 and m.Index==markerIndex then
    local id,role,slot=m.Detail:ToString():match('^ULD/(%d+)/([CB])(%d*)$')
    local a=m:GetAttachParentActor()
    if id and ((role=='C' and carrier(a)) or (role=='B' and bag(a)))then
     m:SetActorEnableCollision(false)
     for _,k in ipairs({'Body','Trigger','Part','Part2','Glow'})do hide(m[k])end
     local k=name(a)
     if role=='C'then
      local b=st.boxes[k] or shell(g,a,id,m)
      groups[id]=b
      if b and b.deck~=tonumber(slot)then
       Trailer.release(b,false)
       if tonumber(slot)then Trailer.mount(st,b,tonumber(slot),false)end
      end
     else items[k]={id=id,a=a,link=m,slot=tonumber(slot)}end
    end
   end
  end
  for k,b in pairs(st.boxes)do
   if not valid(b.link) or not carrier(b.a) or groups[b.id]~=b then remove(g,k,b,false)
   else
    for i=#b.members,1,-1 do
     local r=b.members[i]
     if not valid(r.link) or not bag(r.a) or not items[r.key] or items[r.key].id~=b.id or items[r.key].slot~=r.slot then
      detach(g,b,i,false)
     else enclose(r)end
    end
    paint(g,b)
   end
  end
  for k,r in pairs(items)do
   local b=groups[r.id]
   if b and not st.inside[k] and not valid(r.a.Holder) and #b.members<Cases.capacity then
    attach(g,b,r.a,r.link,r.slot)
   end
  end
 end
 local function tick(g,t,m)
  local st=state(g)
  local authority=not m or m.host
  Trailer.update(st,t)
  if t>=(st.nextAt or 0) or st.drops then
   st.nextAt=t+(authority and .1 or .16)
   if authority then host(g,st,t)else sync(g,st)end
  end
  for _,b in pairs(st.boxes)do
   if b.deck and valid(b.a)then Trailer.follow(st,b,authority)end
  end
  if st.carried~=st.boxes[name(g.c.Held)]then
   if st.carried then ULD.carry(g,st.carried)end
   st.carried=st.boxes[name(g.c.Held)]
   if st.carried then ULD.carry(g,st.carried)end
  end
  if not usable(g,g.c) or not handsFree(g.c,g.pc)then return end
  Trailer.hints(g,st,t)
  local held=st.boxes[name(g.c.Held)]
  if not held or #held.members>=Cases.capacity or tapped(g.pc,'LeftMouseButton')then return end
  local down,tap=button(g.pc,'E')
  if tap or (down and t>=(st.again or 0))then
   st.again=t+.34
   if authority then Cases.press(g,g.c,t)else m:sendCase()end
  end
 end
 function Cases.update(g,t,m)
  if t<(g.caseRetry or 0)then return end
  local ok,err=pcall(tick,g,t,m)
  if not ok then g.caseRetry=t+1;out('CASE_ERROR',err)end
 end
end
