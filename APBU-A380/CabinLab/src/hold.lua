-- The original TJItem retains its native cargo lot, physics, stow and settlement.
local Hold={}
Hold.__index=Hold
local function shown(a)
 return valid(a) and valid(a.Mesh) and a.Mesh:IsVisible() and not a.bHidden
end
-- Cell positions arrive already transformed by the CabinLab fixture, in cm.
local function inHold(c)
 if not valid(c)or c.bLost or valid(c.Seat)then return false end
 local v=loc(c);local lo=plan.hull[3]
 return v.Z>=lo[3]+43 and v.Z<plan.baseZ-20 and v.X>=lo[1] and v.X<=lo[2] and math.abs(v.Y)<plan.width*.5
end
local function aimSlots()
 local list={}
 local nRail,nRack=0,0
 for bank,o in ipairs(plan.mounts)do
  if o.rail then nRail=nRail+1 else nRack=nRack+1 end
  for j,pt in ipairs(o.points)do
   local row,idx=math.floor((j-1)/o.cols),(j-1)%o.cols+1
   local tag=o.rail and ((nRail>1 and ('F'..nRail..'-')or'')..string.format('%02d',idx)..(row==0 and '内'or'外')) or string.char(64+nRack)..j
   list[#list+1]={id=#list+1,bank=bank,cols=o.cols,idx=idx,row=row,rail=o.rail,x=pt[1],y=pt[2],z=pt[3],label=tag}
  end
 end
 out('MOUNTS',#list,nRail,nRack)
 return list
end
-- The native short rack (bits 0..7) and floor (bits 8..13) are
-- independent. The player changes which physical columns are in reach.
-- Nothing in the level moves. A settled piece outside these columns has
-- no local bit, but it must stay tied. Bit 14 intersects no native cell.
local offGrid=1<<14
local function localBits(view,r)
 local mask,whole=0,true
 for _,id in ipairs(r.cells)do
  local bit=view.map[id]
  if bit then mask=mask|(1<<bit) else whole=false end
 end
 return mask,whole
end
function Hold:select(view)
 if not view or self.active[view.rail]==view then return end
 if self.stowing[view.rail] then return end
 assert(view.load(true),'Cargo layout unavailable')
 self.active[view.rail]=view
 for _,r in pairs(self.tied)do
  if r.cell.rail==view.rail and shown(r.a) and r.a.Seed==r.seed and
     r.a.CargoLot==r.lot and r.a.CargoTie.Cells==r.mask then
   local mask=localBits(view,r)
   if mask==0 then mask=offGrid end
   if mask~=r.mask then
    r.a.CargoTie.Cells=mask
    r.mask=mask
   end
  end
 end
end
function Hold:track()
 if not inHold(self.c) or self.s.Phase>=6 then return end
 local slot=self:target(valid(self.c.Held))
 if not slot then return end
 local item=self.owner[slot.id]
 local best,score=nil,1e9
 for _,view in ipairs(cargoViews)do
  if view.map[slot.id]then
   local full=true
   if item then full=select(2,localBits(view,item))end
   local d=math.abs(view.x-slot.x)
   if full and d<score then best=view;score=d end
  end
 end
 self:select(best)
 if self.shareView and best and self.active[best.rail]==best then self.shareView(best)end
end
function Hold:observe(a,code,work)
 if not valid(a)then return end
 local key=name(a)
 local mask=a.CargoTie.Cells
 if work==2 or work==3 then
  if mask~=0 or not self.tied[key]then return end
  self:clear(self.tied[key])
  out('CARGO_NATIVE',work,key,code,0)
  return
 end
 if mask==0 or valid(a.Holder) or self.tied[key] then return end
 local view=self.active[code>=8]
 if not view then return end
 -- Record only the game's accepted result, including automatic rotation.
 local cells,used,x,y={},0,0,0
 for id,bit in pairs(view.map)do
  if mask&(1<<bit)~=0 then
   cells[#cells+1]=id
   used=used|(1<<bit)
   local slot=self.slots[id]
   x=x+slot.x;y=y+slot.y
  end
 end
 if used~=mask then out('CARGO_LAYOUT_MISS',key,code,work,mask);return end
 table.sort(cells)
 local r={a=a,key=key,seed=a.Seed,lot=a.CargoLot,kind=a.Kind,mask=mask,
  cells=cells,cell=self.slots[cells[1]],x=x/#cells,y=y/#cells}
 self.tied[key]=r
 for _,id in ipairs(cells)do self.owner[id]=r end
 self.stowing[view.rail]=true
 out('CARGO_NATIVE',work,key,code,mask,table.concat(cells,','),a.CargoTie.bTurned)
end
function Hold:viewer(p,s,c,pc,game)
 return setmetatable({p=p,s=s,c=c,pc=pc,game=game,slots=aimSlots(),inputs={}},self)
end
function Hold:new(p,s,c,pc,game)
 local session=game.opts and game.opts.session
 assert((session and session.ready and session.host and session.p==p and p:HasAuthority()) or
  (sys:IsStandalone(p) and #FindAllOf('TJCrew')==1),'Cargo authority required')
 local h=Hold:viewer(p,s,c,pc,game)
 -- Observer only. The game's native handler receives the player's exact
 -- item, cell and action. Its rejection, animation, HUD and sounds stand.
 RegisterHook('/Script/TrashJet.TJCrew:ServerWorkCargo',function(ctx,expected,cell,work)
  if not valid(h.p) or not valid(h.c) or (session and session.closed) then return end
  h.incoming=nil
  if session and not ctx:get():IsLocallyControlled() then
   if not session:selectCargo(ctx:get(),cell:get()) then cell:set(-1);return end
  elseif name(ctx:get())~=name(h.c)then return end
  h.incoming={expected:get(),cell:get(),work:get()}
 end,function(ctx)
  local task=h.incoming;h.incoming=nil
  if task then h:observe(table.unpack(task))end
 end)
 h:listenBins()
 return h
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
 self.owner={};self.tied={};self.stowing={};self.active={}
 self.incoming=nil;self.binRequest=nil
 for _,view in ipairs(cargoViews)do
  if not self.active[view.rail]then self:select(view)end
 end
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
   if ray.Z<-.035 then d=(v.z-.55-q.Z)/ray.Z end
   if (not d or d>265) and ray.Y>.05 then d=(v.y-40-q.Y)/ray.Y end
  else
   if ray.Y<-.025 and q.Y>v.y+35 then d=(v.y+40-q.Y)/ray.Y end
  end
  if d and d>0 and d<291 then
   local x,y,z=q.X+d*ray.X-v.x,q.Y+d*ray.Y-v.y,q.Z+d*ray.Z-v.z
   local u=x
   local w=v.rail and y or z-33
   if math.abs(u)<51 and math.abs(w)<(v.rail and 48 or 41)then
    local f=u*u+w*w+d*.45
    if f<score then score=f;best=v end
   end
  end
 end
 if not loading then
  -- A tall crate hides its track. Hit-test the visible item, not its
  -- floor behind it.
  local nearest=286
  for _,r in pairs(self.tied)do
   if (r.x-q.X)^2+(r.y-q.Y)^2<279^2 and shown(r.a)then
    local v,e={},{};sys:GetComponentBounds(r.a.Mesh,v,e,{})
    local at=v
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
  if not sys:LineTraceSingle(c,V(x,y,z+20),V(x,y,z-6),0,false,{c},0,hit,true,color,color,0) or
   math.abs(hit.ImpactPoint.Z-z)>2 or hit.ImpactNormal.Z<.95 then return false end
  if sys:CapsuleTraceSingle(c,V(x,y,z+hh+5),V(x,y,z+hh+2.5),radius+1,hh+1,0,false,{c},0,{},true,color,color,0)then return false end
  if not c:K2_TeleportTo(V(x,y,z+cap:GetScaledCapsuleHalfHeight()+2.4),c:K2_GetActorRotation())then return false end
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
 self.stowing={}
 for _,r in pairs(self.tied)do
  local a=r.a
  if valid(a)and r.kind==25 and a.Kind==26 then r.kind=26 end
  if not shown(a) or a.Kind~=r.kind or a.CargoLot~=r.lot or a.Seed~=r.seed
     or a.CargoTie.Cells~=r.mask or valid(a.Holder)or self.s.Phase>=6 then
   self:clear(r)
  elseif not r.done then
   -- Hold the relevant group still until the stock web is attached.
   if valid(a.CargoWeb) or (r.untilTime and t>=r.untilTime)then r.done=true
   else self.stowing[r.cell.rail]=true end
  end
 end
 self:track()
end
