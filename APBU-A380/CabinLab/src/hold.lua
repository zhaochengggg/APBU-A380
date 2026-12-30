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
-- Stock CargoTie.Cells uses one bit per cell. The original work function
-- tests a fixed 3 x 2 track and two 2 x 2 shelves in world space. Align a
-- nearby group with these coordinates using the same world-origin API as
-- the runway. No crew teleport, duplicate items, or replacement HUD.
local function nearest(x)return math.floor(x+.5)end
local function cargoFrame(h,slot,first)
 local rail=slot.rail
 local pt=h.slots[first]
 local frame={rail=rail,map={}}
 frame.x=nearest(pt.x+(rail and 1090 or 1086))
 frame.y=nearest(pt.y-(rail and 54 or -136))
 frame.z=nearest(slot.z-(rail and 8.55 or 13.55+slot.row*80))
 for id,other in ipairs(h.slots)do
  if other.rail==rail and other.angle==0 then
   local start=rail and -1090 or -1086
   local col=nearest((other.x-frame.x-start)/(rail and 88 or 84))
   local row=other.row
   local y=rail and 54+80*row or -136
   local z=rail and 8.55 or 13.55+80*row
   if col>=0 and col<(rail and 3 or 4) and row<2
    and math.abs(other.x-frame.x-start-col*(rail and 88 or 84))<1
    and math.abs(other.y-frame.y-y)<1 and math.abs(other.z-frame.z-z)<9 then
    frame.map[id]=(rail and 8 or 0)+row*(rail and 3 or 4)+col
   end
  end
 end
 return frame
end
local function mapped(frame,r)
 if not frame then return end
 local mask=0
 for _,id in ipairs(r.cells)do
  local bit=frame.map[id]
  if not bit then return end
  mask=mask | (1 << bit)
 end
 return mask
end
function Hold:frameFor(c)
 local t=gs:GetTimeSeconds(self.s)
 -- Finish the in-progress native stow in the same coordinate frame.
 if t<(self.busyUntil or -1)then return self.window end
 if not inHold(c)then self.window=nil;return end
 if t<(self.checkAt or -1)then return self.window end
 self.checkAt=t+.055
 local held=c.Held
 local loading=valid(held)
 local slot=self:target(loading)
 local item
 if not loading then
  local hit,under=self:underAim()
  if hit then item=hit;slot=under end
 end
 if not slot or slot.angle~=0 or (loading and not sizes[held.Kind])then
  if t>(self.lookedAt or 0)+.48 then self.window=nil end
  return self.window
 end
 local r=self.owner[slot.id]
 if loading and not r then r=self:fit(held,slot)end
 if not loading and not r and not item then
  if t>(self.lookedAt or 0)+.48 then self.window=nil end
  return self.window
 end
 self.lookedAt=t
 local previous=self.window
 local across=r and r.turned and loading
 if previous and previous.map[slot.id] and (not r or mapped(previous,r))
  and (not across or (previous.map[slot.id]-8)%3==0)
  and (slot.rail or previous.z==nearest(slot.z-13.55-slot.row*80)) then return previous end
 local start=slot.id-slot.row*slot.cols-slot.idx+1
 if slot.rail then
  local center=(r and r.cell or slot).idx
  if across then start=start+center-1
  else start=start+math.max(0,math.min(slot.cols-3,center-2))end
 else
  if start>4 and not self.slots[start-4].rail and math.abs(self.slots[start-4].x+168-self.slots[start].x)<1 then start=start-4 end
 end
 self.window=cargoFrame(self,slot,start)
 return self.window
end
-- Keep inactive items tied without aliasing a bit in the active group.
-- Set the mask only on a group change, after the native web has settled.
function Hold:mapRecord(r,frame)
 local a=r.a
 if not valid(a)or a.CargoTie.Cells~=r.mask or not shown(a)or a.Seed~=r.seed or a.CargoLot~=r.lot then return end
 local mask=mapped(frame,r)
 r.localSlot=mask~=nil
 r.mask=mask or (frame and (frame.rail and 128 or 8192))or r.baseMask
 a.CargoTie.Cells=r.mask
 if r.localSlot and r.pin then self:unpin(r,false);move(a,r.x,r.y,r.z)end
end
function Hold:setFrame(frame)
 if self.frame==frame then return end
 self.frame=frame
 for _,r in pairs(self.tied)do
  if not r.animating then self:mapRecord(r,frame)end
 end
end
function Hold:workPlan(a,slot,action)
 local frame=self.frame
 if not frame or self.game and self.game.framePending or not valid(a)or not slot or not frame.map[slot.id]then return end
 local r,code
 if action==0 or action==1 then
  if self.tied[name(a)]or a.CargoTie.Cells~=0 then return end
  if action==0 and name(a.Holder)~=name(self.c)then return end
  r=self:fit(a,slot)
  if not r or (slot.rail and footprintOccupied(r,loc(self.c)))then return end
  code=frame.map[r.cell.id]
  if not code or not mapped(frame,r)then return end
  -- For a long piece the center cell prefers the forward neighbour.
  -- Selecting the last column forces the 2nd + 3rd native cells.
  if r.dx==2 and (code-8)%3==1 then code=code+1 end
  -- A manual quarter turn selects an end column. A center click
  -- between two occupied cells cannot turn in the demo.
  if r.turned and (code-8)%3==1 and self.owner[r.cell.id-1]and self.owner[r.cell.id+1]then return end
 else
  r=self.tied[name(a)]
  if not r or not r.localSlot or r.animating or r.pin or self.owner[slot.id]~=r then return end
  code=frame.map[slot.id]
 end
 return {r=r,cell=code,work=action,mask=mapped(frame,r)}
end
-- The initial handle target is the game's chosen point on the object.
-- Store it in local space once so changing rows does not shift the grip.
function Hold:rememberGrip()
 local a,handle=self.c.Held,self.c.Handle
 self.grip=nil
 if valid(a)and valid(handle)and valid(handle:GetGrabbedComponent())then
  local q={};handle:GetTargetLocationAndRotation(q,{})
  self.grip={key=name(a),offset=km:InverseTransformLocation(a:GetTransform(),q)}
 end
end
function Hold:workDone(task)
 local r,work=task.r,task.work
 local a=r.a
 if not valid(a)then return false end
 local t=gs:GetTimeSeconds(self.s)
 if work==0 or work==1 then
  local actual=a.CargoTie.Cells
  if actual==0 or valid(a.Holder)then return false end
  -- The stock operation chose a valid footprint. Apply F4 before the
  -- first stow tick so the game animates and builds the web on that pair.
  if actual~=task.mask or (r.turned or false)~=a.CargoTie.bTurned then
   out('NATIVE_FOOTPRINT',actual,task.mask,r.key,r.turned)
   a.CargoTie.Cells=task.mask;a.CargoTie.bTurned=r.turned;actual=task.mask
  end
  r.baseMask=r.mask;r.mask=actual;r.since=t;r.native=true;r.animating=true;r.localSlot=true
  self.tied[r.key]=r
  for _,id in ipairs(r.cells)do self.owner[id]=r end
  self.busyUntil=t+.55
 else
  if a.CargoTie.Cells~=0 then return false end
  self:clear(r)
  if work==2 then self:rememberGrip()end
  self.busyUntil=t+.45
 end
 out('CARGO_NATIVE',work,r.key,task.cell,a.CargoTie.Cells,table.concat(r.cells,','))
 return true
end
function Hold:work(task)
 self.nativeCall=true
 local ok,err=pcall(function()self.c:ServerWorkCargo(task.r.a,task.cell,task.work)end)
 self.nativeCall=false
 if not ok then out('CARGO_CALL_ERROR',err);return false end
 return self:workDone(task)
end
function Hold:new(p,s,c,pc,game)
 assert(sys:IsStandalone(p) and #FindAllOf('TJCrew')==1,'Single player only')

 local h=setmetatable({p=p,s=s,c=c,pc=pc,game=game,slots=aimSlots(),pins={},owner={},tied={},turn=false,lastLook=0,lastNotice=-50,closed=false},self)

 h.inputs={}
 -- Preserve the game's own cargo request whenever the active group matches.
 -- Outside that group, defer the extension until the input callback returns.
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
  if not mine(ctx)or h.nativeCall then return end
  local a=expected:get()
  if inHold(h.c) and valid(a)then
   local action=work:get()
   local r=h.tied[name(a)]
   local slot=r and r.cell or h:target(action==0)
   if action==1 then
    local hit,base=h:underAim()
    if hit then slot=name(a)==name(hit) and base or nil end
   end
   local task=h:workPlan(a,slot,action)
   if task then
    cell:set(task.cell)
    h.incoming=task
    return
   end
   capture(a,action)
  end
  cell:set(-1)
 end,function(ctx)
  if h.nativeCall or not h.incoming or not mine(ctx)then return end
  local task=h.incoming;h.incoming=nil
  h.request=nil;h.lastAction=gs:GetTimeSeconds(h.s)
  h:workDone(task)
 end)
 RegisterHook('/Script/TrashJet.TJCrew:ServerRelease',function(ctx,power)
  if not mine(ctx)or h.mutating or h.nativeCall or h.incoming or not valid(h.pc)or not valid(h.c.Held)then return end
  if power:get()<=0 and tapped(h.pc,'LeftMouseButton')and not tapped(h.pc,'Q')and not tapped(h.pc,'RightMouseButton')then
   capture(h.c.Held,0)
  end
 end)
 RegisterHook('/Script/TrashJet.TJCrew:ServerGrab',function(ctx,item)
  if mine(ctx)and not h.mutating then h.grabTime=gs:GetTimeSeconds(h.s)end
 end,function(ctx)
  if not mine(ctx)then return end
  h:rememberGrip()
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
 self.owner={};self.tied={};self.turn=false;self.request=nil;self.lastAction=nil;self.reclaim=nil
 self.lastNotice=-50
 self.incoming=nil;self.busyUntil=nil;self.checkAt=nil;self.window=nil;self.frame=nil;self.grip=nil;self.lookedAt=nil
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
-- The departure check can run between the engine origin shift and the
-- next Lua tick. Keep the transport mount inside the overlap of BOTH
-- cabin bounds, so even that single frame cannot flag it as airport cargo.
local function freightReference(r)
 local dx=math.max(0,runwayX,originX)
 local x=math.max(dx-850,math.min(845+math.min(0,runwayX),r.x))
 return x,math.max(-135,math.min(135,r.y)),runwayZ+36
end
function Hold:unpin(r,reused)
 local a=r.a;local pin=r.pin
 if not pin or not valid(pin) or not valid(a) or not valid(a.Mesh)then return end
 local m=a.Mesh
 if name(a.RootComponent)==name(pin) then
  local v=loc(a)
  if r.animating then
   local at=m:K2_GetComponentLocation();m:SetAbsolute(false,false,false)
   m:K2_SetWorldLocation(at,false,{},true);r.animating=false
  end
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
-- The original work call checks distance to the old cabin. Reuse the
-- TJItem's own StowFrom / StowStart animation and CargoWeb on the real
-- contract item; translate the moving mesh to its selected mount.
local surfaces={
 [20]='case',[21]='case',[25]='wood',[26]='wood',[28]='wood',[30]='wood',[48]='wood',
 [27]='heavy',[36]='heavy',[47]='heavy',[34]='metal',[37]='metal',[39]='metal'
}
local function cue(h,key,at)
 local s=h.s
 if not valid(s)then return end
 local impact=key:sub(1,7)=='impact_'
 local vol=impact and .42 or key=='strap_release' and .85 or .90
 s:MultiSound(FName(key..'_'..math.random(impact and 3 or 2)),at,vol,impact and .94 or 1)
end
local function cargoHand(h,a,v,rot)
 -- Native Load, FastenLoose and Release use this same hand action.
 -- Take is a normal ServerGrab and supplies its own lift and grab sound.
 local f=h.c.HandAction
 f.Target=a;f.Hand=1
 f.Origin.X=v.X;f.Origin.Y=v.Y;f.Origin.Z=v.Z
 f.Facing=rot;f.Start=gs:GetTimeSeconds(h.s);f.Kind=6
end
local function originalMount(r)
 -- Centers of the native footprint used to build each strap in 27472029.
 local o=r.cell
 if o.rail then return -1090+(r.dx-1)*44,54+(r.dy-1)*40,8.55+(aboveBase[r.kind]or 0)end
 return -1086+(o.idx-1)*84,-136,13.55+o.row*80+(aboveBase[r.kind]or 0)
end
local function startStow(r)
 local a=r.a
 local v,rot=a:K2_GetActorLocation(),a:K2_GetActorRotation()
 local q=world(r.x,r.y,r.z)
 local u,w=r.cell.ux,r.cell.uy
 local x,y,z=originalMount(r)
 local dx,dy=v.X-q.X,v.Y-q.Y
 r.start=V(x+u*dx+w*dy,y-w*dx+u*dy,z+v.Z-q.Z)
 r.orientation=R(rot.Pitch,rot.Yaw-r.cell.angle,rot.Roll)
 r.animating=true
 a.StowFrom=km:MakeTransform(r.start,r.orientation,V(1,1,1))
 a.StowStart=r.since
end
function Hold:mount(r,v,rot)
 local a=r.a
 local pin=self.pins[r.key]
 if not valid(pin) or name(pin:GetOwner())~=r.key then
  local cl=StaticFindObject('/Script/Engine.SceneComponent')
  pin=a:AddComponentByClass(cl,true,km:MakeTransform(v,rot,V(1,1,1)),false)
  assert(valid(pin),'No cargo mount')
  self.pins[r.key]=pin
 elseif valid(pin:GetAttachParent())then pin:K2_DetachFromComponent(1,1,1,false)end
 pin:K2_SetWorldLocation(v,false,{},true)
 pin:K2_SetWorldRotation(rot,false,{},true)
 a.RootComponent=pin;r.pin=pin
 a.Mesh:K2_AttachToComponent(pin,FName('None'),1,1,1,false)
end
function Hold:anchor(r)
 local a=r.a;local m=a.Mesh
 local px,py,pz=freightReference(r)
 if not r.pin then
  local rot=a:K2_GetActorRotation()
  rot.Yaw=rot.Yaw+r.cell.angle
  self:mount(r,world(px,py,pz),rot)
  m:K2_SetWorldRotation(rot,false,{},true)
 end
 move(a,px,py,pz)
 m:K2_SetWorldLocation(world(r.x,r.y,r.z),false,{},true)
 alignWeb(r)
end
function Hold:stowing(r,t)
 local a=r.a;local m=a.Mesh
 local x,y,z=originalMount(r)
 local v=a:K2_GetActorLocation()
 local dx,dy=v.X-x,v.Y-y
 local u,w=r.cell.ux,r.cell.uy
 -- Translation follows the native actor's stow arc, rotation is inherited.
 local web=a.CargoWeb
 if not valid(web) and t-r.since<.8 then
  m:K2_SetWorldLocation(world(r.x+dx*u-dy*w,r.y+dx*w+dy*u,r.z+v.Z-z),false,{},true)
  return
 end
 if valid(web)then
  -- The game measures web height from the old floor to the visible mesh.
  -- Remove just the floor delta so its upper edge touches the same load.
  local b,e={},{}
  sys:GetComponentBounds(web,b,e,{})
  local delta=m:K2_GetComponentLocation().Z-v.Z
  local scale=web:K2_GetComponentScale()
  if e.Z>0 and 2*e.Z-delta>1 then
   web:SetWorldScale3D(V(scale.X,scale.Y,scale.Z*(1-delta/(2*e.Z))))
  end
 end
 m:SetAbsolute(false,false,false)
 r.animating=false
 self:anchor(r)
 if valid(web) then cue(self,'strap_fasten',world(r.x,r.y,r.z))
 else out('STOW_TIMEOUT',r.key,r.kind)end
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
 local task=self:workPlan(a,slot,carrying and 0 or 1)
 if task and self:work(task)then return true end
 if carrying then self.c:ServerRelease(0)end
 if valid(a.Holder)or valid(self.c.Held)then return false,'没有成功放手'end
 r.since=gs:GetTimeSeconds(self.s);r.baseMask=r.mask;self.busyUntil=r.since+.55
 startStow(r)
 cargoState(a,r.mask,r.turned)
 if a.CargoTie.Cells~=r.mask then
  a.StowStart=-10
  cargoState(a,0,false);if carrying then self.c:ServerGrab(a,a:K2_GetActorLocation())end;return false,'物品未能固定'
 end
 self.tied[r.key]=r
 for _,id in ipairs(r.cells)do self.owner[id]=r end
 local v,rot=a:K2_GetActorLocation(),a:K2_GetActorRotation()
 self:mount(r,r.start,r.orientation)
 a.Mesh:SetAbsolute(true,false,false)
 a.Mesh:K2_SetWorldLocation(v,false,{},true)
 cargoHand(self,a,v,rot)
 cue(self,'impact_'..(surfaces[r.kind]or 'soft'),v)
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
 if r.animating or t-r.since<.20 then return false,'捆绑中，请稍等'end
 local task=self:workPlan(a,slot,releaseOnly and 3 or 2)
 if task and self:work(task)then return true end
 self:unpin(r,false)
 cargoState(a,0,false)
 move(a,r.x,r.y,r.z)
 if releaseOnly then
  cargoHand(self,a,a:K2_GetActorLocation(),a:K2_GetActorRotation())
  cue(self,'strap_release',a:K2_GetActorLocation())
  self:clear(r)
  out('HOLD_UNSTRAP',r.key,a.CargoLot,a.Kind,slot.id)
  return true,'已松绑，货物留在原位'
 end
 cue(self,'strap_release',a:K2_GetActorLocation())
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
  elseif r.animating then
   if r.native then
    if valid(a.CargoWeb) or t-r.since>.85 then
     r.animating=false;self:mapRecord(r,self.frame)
     move(a,r.x,r.y,r.z);alignWeb(r)
    end
   else
    self:stowing(r,t)
    if not r.animating then self:mapRecord(r,self.frame)end
   end
  elseif r.localSlot then
   local v=loc(a)
   if math.abs(v.X-r.x)+math.abs(v.Y-r.y)+math.abs(v.Z-r.z)>.5 then move(a,r.x,r.y,r.z)end
   alignWeb(r)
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
end

-- A loose suitcase may hide its floor slot entirely. Follow the same
-- visible item the player's crosshair hits, then look under that item.
-- Only called on an empty-hand press, never as a per-frame item scan.
local function resting(a)
 if not valid(a) or not sizes[a.Kind] or not shown(a) or valid(a.Holder) or a.ClosetSlot>=0
  or a.CargoTie.Cells~=0 or name(a.RootComponent)~=name(a.Mesh)then return end
 local mid,e={},{}
 sys:GetComponentBounds(a.Mesh,mid,e,{})
 return air(mid),e.Z,sizes[a.Kind]
end
local function support(slot,v,h,size)
 local dz=v.Z-h-slot.z
 if dz< -11 or dz>17 then return end
 local x,y=v.X-slot.x,v.Y-slot.y
 local du,dv=math.abs(x*slot.ux+y*slot.uy),math.abs(y*slot.ux-x*slot.uy)
 if du<=(size>1 and 90 or 45) and dv<=(size>1 and 82 or 42)then return du*du+dv*dv+dz*dz end
end
function Hold:loose(slot)
 local best,dist=nil,1e9
 for _,a in ipairs(FindAllOf('TJItem')or{})do
  local v,h,size=resting(a)
  local score=v and support(slot,v,h,size)
  if score and score<dist then best=a;dist=score end
 end
 return best
end
function Hold:underAim()
 local c=self.c
 local q,ray=lookRay(c)
 local hit,cc={},{R=1,G=1,B=1,A=1}
 if not sys:LineTraceSingle(c,world(q.X,q.Y,q.Z),world(q.X+ray.X*274,q.Y+ray.Y*274,q.Z+ray.Z*274),0,false,{c},0,hit,true,cc,cc,0)then return end
 local part=hit.Component:get()
 local a=valid(part)and part:GetOwner()
 if not valid(a)or name(a:GetClass())~='TJItem'then return end
 local r=self.tied[name(a)]
 if r then return a,r.cell end
 local v,h,size=resting(a)
 if not v then return a end
 local best,score=nil,1e9
 for _,slot in ipairs(self.slots)do
  local value=support(slot,v,h,size)
  if value and value<score then score=value;best=slot end
 end
 return a,best
end

function Hold:cargoInput(req,buttonName,t)
 local a=req and req.a or self.c.Held
 local loading=(req and req.action==0)or(not req and valid(a))
 local strap=buttonName=='E'
 local slot=self:target(loading)
 if not loading and not valid(self.c.Held)then
  local hit,base=self:underAim()
  if hit then
   if not base then return end
   if not self.tied[name(hit)]then
    if strap then return self:place(hit,base,t,true)end
    return -- loose items use the game's own grab
   end
   slot=base
  end
 end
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
