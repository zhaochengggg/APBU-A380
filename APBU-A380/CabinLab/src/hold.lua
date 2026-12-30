-- Cargo belongs to the actual TJItem. We leave identity, CargoLot, price,
-- contract and settlement to the game. CargoTie is a 16-bit field: use a
-- valid local footprint for webbing/physics, NOT a fictitious 60-bit mask.
-- Per-flight occupancy below is authoritative for slot selection.
local Hold={}
Hold.__index=Hold
local rackOK={[20]=true,[21]=true,[22]=true,[23]=true,[24]=true,[25]=true,[26]=true,[30]=true,[32]=true,[33]=true,[38]=true,[40]=true,[41]=true}
local sizes={[27]=1,[28]=1,[34]=1,[36]=4,[37]=2,[39]=2,[42]=1,[47]=1,[48]=1}
for k in pairs(rackOK)do sizes[k]=1 end
-- Native mesh pivots above the support surface, measured in centimetres.
-- All crates, luggage and multi-slot items have a foot pivot.
local aboveBase={[33]=52.98,[40]=22.14,[41]=11,[42]=8.1}
local function shown(a)
 return valid(a) and valid(a.Mesh) and a.Mesh:IsVisible() and not a.bHidden
end
-- Cell positions arrive already transformed by the CabinLab fixture, in cm.
local function inHold(c)
 if not valid(c)or c.bLost or valid(c.Seat)then return false end
 local v=loc(c);local lo=plan.hull[3]
 return v.Z>=lo[3]+43 and v.Z<plan.baseZ-20 and v.X>=lo[1] and v.X<=lo[2] and math.abs(v.Y)<plan.width*.5
end
local function slotText(slot)return slot and slot.label or '空'end
local function aimSlots()
 local list={}
 local nRail,nRack=0,0
 for bank,o in ipairs(plan.mounts)do
  if o.rail then nRail=nRail+1 else nRack=nRack+1 end
  local dir=math.rad(o.a)
  local side=(math.cos(dir)*o.y-math.sin(dir)*o.x>0)and -1 or 1
  local sx,sy=-math.sin(dir)*side,math.cos(dir)*side
  for j,pt in ipairs(o.points)do
   local row,idx=math.floor((j-1)/o.cols),(j-1)%o.cols+1
   local tag=o.rail and ((nRail>1 and ('F'..nRail..'-')or'')..string.format('%02d',idx)..(row==0 and '内'or'外')) or string.char(64+nRack)..j
   list[#list+1]={id=#list+1,bank=bank,cols=o.cols,idx=idx,row=row,rail=o.rail,x=pt[1],y=pt[2],z=pt[3],label=tag,angle=o.a,
     ux=math.cos(dir),uy=math.sin(dir),sx=sx,sy=sy}
  end
 end
 out('MOUNTS',#list,nRail,nRack)
 return list
end
local function footprintOccupied(r,v)
 local dx,dy=v.X-r.x,v.Y-r.y
 return math.abs(dx*r.cell.ux+dy*r.cell.uy)<44*r.dx+20 and math.abs(dy*r.cell.ux-dx*r.cell.uy)<40*r.dy+20
end
function Hold:new(p,s,c,pc,game)
 assert(sys:IsStandalone(p) and #FindAllOf('TJCrew')==1,'Single player only')

 local h=setmetatable({p=p,s=s,c=c,pc=pc,game=game,slots=aimSlots(),pins={},owner={},tied={},turn=false,lastLook=0,lastNotice=-50,closed=false},self)

 h.inputs={}
 -- The demo computes its fourteen cell indices in the old fuselage. Reuse
 -- the action it selected, never the old index. Defer work until outside
 -- the native callback so a grab/release cannot recurse through itself.
 local function mine(ctx)
  return not h.closed and valid(h.p) and valid(h.c) and name(ctx:get())==name(h.c)
 end
 local function capture(a,action)
  if not valid(a) or not valid(h.pc) or not handsFree(h.c,h.pc)then return end
  if not sizes[a.Kind]then return end
  local t=gs:GetTimeSeconds(h.s)
  if h.mutating or t-(h.lastAction or -10)<.075 then return end
  if not inHold(h.c)and a.Kind~=22 then return end
  h.request={a=a,key=name(a),kind=a.Kind,seed=a.Seed,lot=a.CargoLot,action=action,t=t}
 end
 RegisterHook('/Script/TrashJet.TJCrew:ServerWorkCargo',function(ctx,expected,cell,work)
  if not mine(ctx)then return end
  local a=expected:get()
  if inHold(h.c)then capture(a,work:get())else h.legacyHint=true end
  cell:set(-1)
 end)
 RegisterHook('/Script/TrashJet.TJCrew:ServerRelease',function(ctx,power)
  if not mine(ctx)or h.mutating or not valid(h.pc)or not valid(h.c.Held)then return end
  if power:get()<=0 and tapped(h.pc,'LeftMouseButton')and not tapped(h.pc,'Q')and not tapped(h.pc,'RightMouseButton')then
   capture(h.c.Held,0)
  end
 end)
 RegisterHook('/Script/TrashJet.TJCrew:ServerGrab',function(ctx,item)
  if mine(ctx)and not h.mutating then h.grabTime=gs:GetTimeSeconds(h.s)end
 end)
 return h
end
function Hold:say(t)
 if self.game and self.game.message then self.game:message(t)end
end
function Hold:total()
 local n,b,items=0,0,0
 for id in pairs(self.owner)do
  n=n+1
  if not self.slots[id].rail then b=b+1 end
 end
 for _ in pairs(self.tied)do items=items+1 end
 return n,b,items
end
function Hold:clear(r)
 for _,id in ipairs(r.cells)do if self.owner[id]==r then self.owner[id]=nil end end
 if self.tied[r.key]==r then self.tied[r.key]=nil end
end
function Hold:reset()
 for _,r in pairs(self.tied)do self:unpin(r,true)end
 self.owner={};self.tied={};self.turn=false;self.legacyHint=false;self.request=nil;self.lastAction=nil;self.reclaim=nil;self.notice=nil;self.peekId=nil
 self.lastNotice=-50
end
function Hold:target(loading)
 if not inHold(self.c)then return end
 local q,ray=lookRay(self.c)
 local best,score=nil,1e9
 -- Project onto the actual track plane or front of the rack. Aiming over
 -- an aisle must not silently choose a slot on the opposite side of it.
 for _,v in ipairs(self.slots)do
  local d
  if v.rail then
   if ray.Z<-.08 then d=(v.z+3-q.Z)/ray.Z end
  else
   local toward=ray.X*v.sx+ray.Y*v.sy
   if toward<-.1 then d=((v.x-q.X)*v.sx+(v.y-q.Y)*v.sy+38)/toward end
  end
  if d and d>0 and d<291 then
   local x,y,z=q.X+d*ray.X-v.x,q.Y+d*ray.Y-v.y,q.Z+d*ray.Z-v.z
   local u=x*v.ux+y*v.uy
   local w=v.rail and (y*v.ux-x*v.uy)or z-33
   if math.abs(u)<51 and math.abs(w)<(v.rail and 48 or 41)then
    local f=u*u+w*w+d*.45
    if f<score then score=f;best=v end
   end
  end
 end
 if not loading then
  -- A tall crate hides its track. Hit-test the visible item, not its
  -- settlement anchor at the old world height.
  local nearest=286
  for _,r in pairs(self.tied)do
   if (r.x-q.X)^2+(r.y-q.Y)^2<279^2 and shown(r.a)then
    local v,e={},{};sys:GetComponentBounds(r.a.Mesh,v,e,{})
    local at=air(v)
    local a,b=0,nearest
    for _,k in ipairs({'X','Y','Z'})do
     local w=math.abs(ray[k])<.00001 and .00001 or ray[k]
     local l=(at[k]-e[k]-3-q[k])/w
     local h=(at[k]+e[k]+3-q[k])/w
     a=math.max(a,math.min(l,h));b=math.min(b,math.max(l,h))
    end
    if b>=a and a<nearest then best=r.cell;nearest=a end
   end
  end
 end
 return best
end
function Hold:fit(a,slot)
 local size=sizes[a.Kind]
 if not size then return nil,'这件物品不支持绑货'end
 if not slot.rail and not rackOK[a.Kind]then return nil,'请把这件货放在地绑位'end
 if self.owner[slot.id]then return nil,'该格已有货物'end
 local dx,dy=1,1
 if size==4 then dx,dy=2,2 elseif size==2 then
  if self.turn then dy=2 else dx=2 end
 end
 local best
 for offset=0,dx-1 do
  local first=slot.idx-offset
  if dx==1 or first>0 and first+dx-1<=slot.cols then
   local id=slot.id-offset
   if dy==2 and slot.row==1 then id=id-slot.cols end
   local cells={}
   local free=true
   for j=0,dy-1 do for i=0,dx-1 do
    local which=id+j*slot.cols+i
    if self.owner[which] or not self.slots[which] or self.slots[which].bank~=slot.bank then free=false end
    cells[#cells+1]=which
   end end
   if free then
    local ref=self.slots[id]
    local mask=1
    if slot.rail then
     mask=size==4 and 6912 or (size==2 and (self.turn and 2304 or 768) or 256)
    else mask=(1 << (slot.idx-1+slot.row*4)) end
    best={a=a,key=name(a),kind=a.Kind,lot=a.CargoLot,seed=a.Seed,cells=cells,cell=ref,mask=mask,turned=size==2 and self.turn,
     x=ref.x+(dx-1)*44*ref.ux-(dy-1)*40*ref.uy,y=ref.y+(dx-1)*44*ref.uy+(dy-1)*40*ref.ux,z=ref.z+(aboveBase[a.Kind] or 0),dx=dx,dy=dy}
    break
   end
  end
 end
 if best then return best end
 return nil,'需要相邻空位，检查另一排或换个方向'
end
local function cargoState(a,cells,turned)
 a.CargoTie.Cells=cells
 a.CargoTie.bTurned=turned
 a:OnRep_CargoTie()
end
-- A bound item lives on a mount. Its scene root is the mount on the main
-- floor directly over the hold slot. The actual original Mesh and web stay
-- in the lower bay. With a raw mesh as root, the game applies outdoor wind
-- every frame below the old belly and pools the item on world transitions.
-- Restore the native hierarchy BEFORE untying, release or reuse.
-- The native transport volume is evaluated in world coordinates, even
-- after rebasing. Only the engine-side mount is in that frame.
local function freightReference(r)
 return math.max(-850,math.min(845,r.x-originX))+originX,math.max(-135,math.min(135,r.y)),originZ+13.55
end
function Hold:unpin(r,reused)
 local a=r.a;local pin=r.pin
 if not pin or not valid(pin) or not valid(a) or not valid(a.Mesh)then return end
 local m=a.Mesh
 if name(a.RootComponent)==name(pin) then
  local v=loc(a)
  if name(m:GetAttachParent())==name(pin)then m:K2_DetachFromComponent(1,1,1,false)end
  a.RootComponent=m
  if reused then move(a,v.X,v.Y,v.Z)end
  pin:K2_AttachToComponent(m,FName('None'),2,2,2,false)
 end
 r.pin=nil
end
local function alignWeb(r)
 local w=r.a.CargoWeb
 if not valid(w)then return end
 local v=air(w:K2_GetComponentLocation())
 local z=r.cell.z-.55
 if math.abs(v.X-r.x)+math.abs(v.Y-r.y)+math.abs(v.Z-z)>.16 then
  w:K2_SetWorldLocation(world(r.x,r.y,z),false,{},true)
 end
end
function Hold:anchor(r)
 local a=r.a;local m=a.Mesh
 local px,py,pz=freightReference(r)
 if not r.pin then
  assert(name(a.RootComponent)==name(m),'Cargo mesh root changed')
  local pin=self.pins[r.key]
  local rot=a:K2_GetActorRotation()
  rot.Yaw=rot.Yaw+r.cell.angle
  if not valid(pin) or name(pin:GetOwner())~=r.key then
   local cl=StaticFindObject('/Script/Engine.SceneComponent')
   local tr=km:MakeTransform(world(px,py,pz),rot,V(1,1,1))
   pin=a:AddComponentByClass(cl,true,tr,false)
   assert(valid(pin),'No cargo mount')
   self.pins[r.key]=pin
  elseif valid(pin:GetAttachParent()) then pin:K2_DetachFromComponent(1,1,1,false) end
  pin:K2_SetWorldLocation(world(px,py,pz),false,{},true)
  pin:K2_SetWorldRotation(rot,false,{},true)
  a.RootComponent=pin;r.pin=pin
  if r.cell.angle~=0 then m:K2_SetWorldRotation(rot,false,{},true) end
  m:K2_AttachToComponent(pin,FName('None'),1,1,1,false)
 end
 move(a,px,py,pz)
 m:K2_SetWorldLocation(world(r.x,r.y,r.z),false,{},true)
 alignWeb(r)
end
function Hold:place(a,slot,t,loose)
 if not inHold(self.c)or not slot then return false,'在底舱靠近货位再操作'end
 local carrying=shown(a) and name(a.Holder)==name(self.c) and name(self.c.Held)==name(a)
 if not shown(a) or name(a.RootComponent)~=name(a.Mesh) or not (carrying or loose and not valid(a.Holder) and not valid(self.c.Held)) or a.CargoTie.Cells~=0 or self.tied[name(a)] or a.ClosetSlot>=0 then return false,'请先拿起货物'end
 local v=loc(self.c)
 if (v.X-slot.x)^2+(v.Y-slot.y)^2>272^2 then return false,'距离太远'end
 local r,why=self:fit(a,slot)
 if not r then return false,why end
 if r.cell.rail and footprintOccupied(r,v) then return false,'请先退到过道'end
 if carrying then self.c:ServerRelease(0)end
 if valid(a.Holder)or valid(self.c.Held)then return false,'没有成功放手'end
 cargoState(a,r.mask,r.turned)
 if a.CargoTie.Cells~=r.mask then
  cargoState(a,0,false);if carrying then self.c:ServerGrab(a,a:K2_GetActorLocation())end;return false,'物品未能固定'
 end
 self.tied[r.key]=r;r.since=t
 for _,id in ipairs(r.cells)do self.owner[id]=r end
 -- The native item builds its web on its next actor update, using the
 -- current root as its height reference. Wait for that mesh to exist.
 move(a,r.x,r.y,r.z)
 out('HOLD_LOAD',r.key,r.lot,r.kind,r.mask,table.concat(r.cells,','),r.x,r.y,r.z)
 return true,'已绑 '..slotText(r.cell)..' · '..#r.cells..' 格'
end
function Hold:take(slot,t,releaseOnly)
 local c=self.c
 if not inHold(c)or not slot then return false,'请靠近底舱货位'end
 if valid(c.Held)then return false,'手里已有物品'end
 local r=self.owner[slot.id]
 if not r then return false,'空位 '..slotText(slot)end
 local a=r.a;local v=loc(c)
 if not shown(a) or a.CargoTie.Cells~=r.mask or valid(a.Holder)then return false,'这件货已经移走'end
 if (v.X-slot.x)^2+(v.Y-slot.y)^2>272^2 then return false,'距离太远'end
 if t-r.since<.20 then return false,'捆绑中，请稍等'end
 self:unpin(r,false)
 cargoState(a,0,false)
 move(a,r.x,r.y,r.z)
 if releaseOnly then
  self:clear(r)
  out('HOLD_UNSTRAP',r.key,a.CargoLot,a.Kind,slot.id)
  return true,'已松绑，货物留在原位'
 end
 c:ServerGrab(a,a:K2_GetActorLocation())
 if name(c.Held)~=r.key or name(a.Holder)~=name(c)then
  if not valid(a.Holder)then
   cargoState(a,r.mask,r.turned);move(a,r.x,r.y,r.z);r.since=t
  end
  return false,'请靠近物品，朝它看再取货'
 end
 self:clear(r)
 out('HOLD_TAKE',r.key,a.CargoLot,a.Kind,slot.id,#r.cells,name(c.Held))
 return true,'已取下整件货 · 释放 '..#r.cells..' 格'
end

function Hold:press(key,t)
 if self.s.Phase>=6 or self.p.F.bCrashed or not inHold(self.c)then
  return false,'请在航班中进入底舱后操作'
 end
 if key=='F4'then self.turn=not self.turn;return true,self.turn and '双格货改为跨两排' or '双格货改为沿机身放置'end
 local slot=self:target(valid(self.c.Held))
 if not slot then return false,'看向货架或地面格线，再按 F5'end
 if valid(self.c.Held)then return self:place(self.c.Held,slot,t)end
 return self:take(slot,t)
end
-- Show the entire prospective footprint, including the far row for tall loads.
-- Focus = available, Busy = retrieve, Invalid = target disallowed.
function Hold:highlight()
 if not self.markers then return end
 local slot=self.s.Phase<6 and not self.p.F.bCrashed and self:target(valid(self.c.Held))
 local chosen,r,x,y,z,dx,dy
 if slot then
  local held=self.c.Held;local mode
  if valid(held)then
   r=self:fit(held,slot)
   mode=r and 'Focus' or 'Invalid'
   if r and slot.rail then
    local v=loc(self.c)
    if footprintOccupied(r,v) then mode='Invalid'end
   end
  else
   r=self.owner[slot.id]
   if r then mode='Busy'end
  end
  if mode then
   chosen=self.markers[(slot.rail and 'Tie' or 'Shelf')..mode]
   x=slot.rail and (r and r.x or slot.x) or slot.x+slot.sx*44
   y=slot.rail and (r and r.y or slot.y) or slot.y+slot.sy*44
   z=slot.rail and (slot.z+1.15) or (slot.z+32)
   dx,dy=r and r.dx or 1,r and r.dy or 1
  end
 end
 if self.mark==chosen and self.mx==x and self.my==y and self.mz==z and self.mdx==dx and self.mdy==dy then return end
 if self.mark and valid(self.mark)then self.mark:SetVisibility(false,false)end
 self.mark,self.mx,self.my,self.mz,self.mdx,self.mdy=chosen,x,y,z,dx,dy
 if chosen and valid(chosen)then
  chosen:K2_SetWorldLocation(world(x,y,z),false,{},true)
  chosen:K2_SetWorldRotation(R(0,slot.angle),false,{},true)
  chosen:SetWorldScale3D(V(dx,dy,1))
  chosen:SetVisibility(true,false)
 end
end
-- F8 samples only the local controller at the moment the player requests
-- a report. No global key hook or background key history.
function Hold:movementReport()
 local c,pc=self.c,self.pc
 local v=loc(c);local keys=''
 for _,key in ipairs({'W','A','S','D'})do
  if pc:IsInputKeyDown({KeyName=FName(key)})then keys=keys..key end
 end
 out('MOVE_CHECK',vec(v),'ramp',rampAt(v,10)~=nil,'tick',c:IsActorTickEnabled(),
  'input',keys=='' and '-' or keys,'ignored',pc:IsMoveInputIgnored(),'cursor',pc.bShowMouseCursor,
  'mode',c.CharacterMovement.MovementMode,'speed',vec(c:GetVelocity()),'held',name(c.Held),'seat',name(c.Seat))
end

-- An explicit escape for a jammed, empty-handed crew member on a cargo
-- stair. The two landings come from the actual compiled ramp. Refuse a
-- missing floor, a blocked landing, or a location outside this stair.
function Hold:unstick()
 local c,pc=self.c,self.pc
 if c.bLost or valid(c.Seat) or self.p.F.bCrashed or self.s.Phase>=6 or
  valid(c.ClimbLadder) or pc.bShowMouseCursor or pc:IsMoveInputIgnored()then return false end
 local v=loc(c)
 local b,u=rampAt(v,6)
 if not b then return false,'F10 仅用于货梯中段脱困' end
 if valid(c.Held) then return false,'请先按 Q 放下货物，再按 F10' end
 local speed=c:GetVelocity()
 if speed.X^2+speed.Y^2+speed.Z^2>20^2 then return false,'请先停稳再按 F10' end
 local r=b.r
 local cap=c.CapsuleComponent
 local radius=math.max(21,cap:GetScaledCapsuleRadius())
 local hh=math.max(66,cap:GetScaledCapsuleHalfHeight())
 local color={R=0,G=0,B=0,A=0}
 local function landing(side)
  local x,y=table.unpack(r.ends[side])
  local z=r.z+(side==2 and r.h or 0)
  local hit={}
  if not sys:LineTraceSingle(c,world(x,y,z+20),world(x,y,z-6),0,false,{c},0,hit,true,color,color,0) or
   math.abs(air(hit.ImpactPoint).Z-z)>2 or hit.ImpactNormal.Z<.95 then return false end
  if sys:CapsuleTraceSingle(c,world(x,y,z+hh+5),world(x,y,z+hh+2.5),radius+1,hh+1,0,false,{c},0,{},true,color,color,0)then return false end
  if not c:K2_TeleportTo(world(x,y,z+cap:GetScaledCapsuleHalfHeight()+2.4),c:K2_GetActorRotation())then return false end
  c.CharacterMovement:StopMovementImmediately()
  out('STAIR_ESCAPE',side,vec(v),vec(loc(c)))
  return true
 end
 local side=u>=0 and 2 or 1
 if not landing(side)then
  side=3-side
  if not landing(side)then return false,'两端没有安全落脚点，未移动' end
 end
 return true,side==2 and '已回到主舱梯口' or '已回到底舱梯口'
end

function Hold:tick(t,c,pc)
 self.c=c;self.pc=pc
 if self.legacyHint then
  self.legacyHint=false
  if t-self.lastNotice>2.7 then
   self:say('地绑位和矮货架在底舱 · 左键装卸，E 松紧绑带')
   self.lastNotice=t
  end
 end
 local f=self.p.F
 local phase=self.s.Phase
 for _,r in pairs(self.tied)do
  local a=r.a
  -- A broken fragile crate remains one physical crate. Do not repair it.
  if valid(a) and r.kind==25 and a.Kind==26 and a.Seed==r.seed and a.CargoLot==r.lot then r.kind=26 end
  if not shown(a) or a.Kind~=r.kind or a.CargoLot~=r.lot or a.Seed~=r.seed or a.CargoTie.Cells~=r.mask or valid(a.Holder) then
   if valid(a) and valid(a.Mesh)then
    out('HOLD_REMOVED',r.key,self.s.Phase,f.Alt,a.Kind,a.CargoLot,a.CargoTie.Cells,vec(loc(a)),shown(a),name(a.Holder),f.X,f.DestX)
   end
   self:unpin(r,true)
   self:clear(r)
  elseif phase>=6 then
   self:unpin(r,false);self:clear(r)
  else
   local v=loc(a);local q=air(a.Mesh:K2_GetComponentLocation())
   local px,py,pz=freightReference(r)
   if not r.pin and (t-r.since<.024 or not valid(a.CargoWeb) and t-r.since<.35)then
    if math.abs(q.X-r.x)+math.abs(q.Y-r.y)+math.abs(q.Z-r.z)>.36 then move(a,r.x,r.y,r.z)end
   elseif not r.pin or math.abs(v.X-px)+math.abs(v.Y-py)+math.abs(v.Z-pz)+
    math.abs(q.X-r.x)+math.abs(q.Y-r.y)+math.abs(q.Z-r.z)>.36 then
    self:anchor(r)
   else alignWeb(r)end
  end
 end
 self:highlight()
 if inHold(c)then
  if not self.below then self.below=true;self:say('底舱 · 左键绑货 / 取走   E 松紧绑带   Q 散放   F4 转向')end
 else self.below=false end
end

-- Loose pieces are still physical items. Only fasten a piece actually
-- resting on the chosen support. Do not grab a nearby item through a wall.
function Hold:loose(slot)
 local best,dist=nil,1e9
 for _,a in ipairs(FindAllOf('TJItem')or{})do
  if sizes[a.Kind]and shown(a) and not valid(a.Holder) and a.ClosetSlot<0 and a.CargoTie.Cells==0 and name(a.RootComponent)==name(a.Mesh) then
   local q=loc(a)
   if (q.X-slot.x)^2+(q.Y-slot.y)^2<131^2 and math.abs(q.Z-slot.z)<107 then
    local mid,e={},{}
    sys:GetComponentBounds(a.Mesh,mid,e,{})
    local v=air(mid)
    local dz=v.Z-e.Z-slot.z
    local size=sizes[a.Kind]
    local x,y=v.X-slot.x,v.Y-slot.y
    local du,dv=math.abs(x*slot.ux+y*slot.uy),math.abs(y*slot.ux-x*slot.uy)
    local score=du*du+dv*dv+dz*dz
    if du<=(size>1 and 90 or 45) and dv<=(size>1 and 82 or 42) and dz>=-11 and dz<=17 and score<dist then
     best=a;dist=score
    end
   end
  end
 end
 return best
end

function Hold:cargoInput(req,buttonName,t)
 local a=req and req.a or self.c.Held
 local loading=(req and req.action==0)or(not req and valid(a))
 local strap=buttonName=='E'
 local slot=self:target(loading)
 if req and req.action~=0 and valid(req.a)then
  local r=self.tied[req.key]
  if r and (not slot or self.owner[slot.id]~=r)then
   local v=loc(self.c)
   if (r.x-v.X)^2+(r.y-v.Y)^2<252^2 then slot=r.cell end
  end
 end
 if not slot then return end
 if strap then
  if valid(self.c.Held)then return end
  if self.owner[slot.id]then return self:take(slot,t,true)end
  local obj=self:loose(slot)
  if obj then return self:place(obj,slot,t,true)end
  return
 end
 if loading then
  if not valid(a)or not sizes[a.Kind]then return end
  return self:place(a,slot,t,req~=nil)
 end
 if self.owner[slot.id]then return self:take(slot,t,false)end
end
