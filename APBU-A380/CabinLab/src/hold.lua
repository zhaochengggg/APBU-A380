-- The original TJItem retains its native cargo lot, physics, stow and settlement.
local Hold={}
Hold.__index=Hold
-- An LD3 uses a visible procedural skin on its hidden physics proxy.
local caseSkins={}
local function shown(a)
 if not valid(a) or not valid(a.Mesh) or a.bHidden then return false end
 if a.Mesh:IsVisible()then return true end
 local skin=caseSkins[name(a)]
 return valid(skin) and skin:IsVisible()
end
local function aimSlots()
 local list={}
 local nRail,nRack=0,0
 for bank,o in ipairs(plan.mounts)do
  if o.rail then nRail=nRail+1 else nRack=nRack+1 end
  for j,pt in ipairs(o.points)do
   local row,idx=math.floor((j-1)/o.cols),(j-1)%o.cols+1
   local inner=(row==0)==(o.y>=0)
   local tag=o.rail and ((nRail>1 and ('F'..nRail..'-')or'')..string.format('%02d',idx)..(inner and '内'or'外')) or string.char(64+nRack)..j
   list[#list+1]={id=#list+1,bank=bank,cols=o.cols,idx=idx,row=row,rail=o.rail,x=pt[1],y=pt[2],z=pt[3],label=tag}
  end
 end
 out('MOUNTS',#fixedCells,nRail,nRack)
 return list
end
function Hold:viewer(p,s,c,pc,game)
 return setmetatable({p=p,s=s,c=c,pc=pc,game=game,slots=aimSlots(),inputs={}},self)
end
function Hold:new(p,s,c,pc,game)
 local session=game.opts and game.opts.session
 assert((session and session.ready and session.host and session.p==p and p:HasAuthority()) or
  (sys:IsStandalone(p) and #FindAllOf('TJCrew')==1),'Cargo authority required')
 local h=Hold:viewer(p,s,c,pc,game)
 h:listenBins()
 return h
end
-- F8 and both cockpit displays read this game-owned replicated
-- field, even if every Lua callback stops after assembly.
function Hold:total()
 local count,shelves,items=0,0,0
 for _,a in ipairs(FindAllOf('TJItem')or{})do
  if shown(a) and not valid(a.Holder)then
   local cells=tiedCells[a.CargoTie.Cells]
   if cells then
    count=count+#cells
    if not self.slots[cells[1]].rail then shelves=shelves+#cells end
    items=items+1
   end
  end
 end
 return count,shelves,items
end
-- Adapted from BIT-ZY FlightDeck. Multi-cell ties are one article,
-- located at the centre of their occupied cells. No mass is assumed.
function Hold:flightLoads()
 local loads={}
 for _,a in ipairs(FindAllOf('TJItem')or{})do
  if shown(a) and not valid(a.Holder)then
   local cells=tiedCells[a.CargoTie.Cells]
   if cells and #cells>0 then
    local x,y=0,0
    for _,i in ipairs(cells)do
     local slot=self.slots[i]
     x=x+slot.x;y=y+slot.y
    end
    loads[#loads+1]={x=x/#cells,y=y/#cells,kind=a.Kind,cells=#cells,rail=self.slots[cells[1]].rail}
   end
  end
 end
 return loads
end
function Hold:reset()
 self.binRequest=nil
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
