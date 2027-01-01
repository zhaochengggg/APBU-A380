-- Isolated Cargo QA. Never include in the player build.
do
for _,u in ipairs({{0xbfc,"Cell","Int"},{0xc08,"PromptSize","Int"},{0xc00,"AimAction","Str"},{0xc20,"AimKey","Str"}})do
 RegisterCustomProperty({Name="Test"..u[2],BelongsToClass="/Script/TrashJet.TJCrew",OffsetInternal=u[1],Type=PropertyTypes[u[3]..'Property']})
end
local dual=#fixedCells>=88
local function aimSlot(game,id)
 local slot=game.hold.slots[id];local c=game.c
 local x,y=slot.x,dual and slot.rail and 0 or slot.rail and (slot.row==1 and -25 or -42)or -14
 c.CharacterMovement:StopMovementImmediately()
 move(c,x,y,153)
 if dual and slot.rail then game.pc:SetControlRotation(R(math.abs(slot.y)>100 and -39 or -62,slot.y>0 and 90 or -90));return end
 game.pc:SetControlRotation(R(slot.rail and (slot.row==1 and -40 or -54) or (slot.row==1 and -1 or -40),slot.rail and 90 or -90))
end
local function testObj(game,id,k)
 local v=game.hold.slots[id]
 local a=spawn(game.p,'TJItem',v.x,dual and v.rail and (v.y>0 and 56 or -56) or v.rail and 24 or -68,v.rail and 110 or 141,function(o)o.Kind=k;o.Seed=id+100;o.CargoLot=50 end)
 game.c:ServerGrab(a,loc(a))
 return a
end
local order={}
for i=23,44 do order[#order+1]=i end
for i=1,22 do order[#order+1]=i end
for i=45,#fixedCells do order[#order+1]=i end
local verified={}
local stage,idx,at,a,aimed=0,0,0,nil,0
local function stowed(g,id,ref)
 if not valid(ref)or not valid(ref.CargoWeb) or valid(ref.Holder)then return false end
 local slot=g.hold.slots[id]
 local cells=tiedCells[ref.CargoTie.Cells]
 if not cells or #cells~=1 or cells[1]~=id then return false end
 local p=loc(ref);local w=V(0,0,0);local e=V(0,0,0)
 sys:GetComponentBounds(ref.CargoWeb,w,e,{})
 return math.abs(p.X-slot.x)<1 and math.abs(p.Y-slot.y)<1 and math.abs(p.Z-slot.z)<2 and math.abs(w.X-slot.x)<18 and math.abs(w.Y-slot.y)<15 and w.Z>p.Z-2 and w.Z<p.Z+85 and e.X>1 and e.Y>1
end
local function check(g,t)
 if t<at then return end
 if stage==0 then
  g.s.Phase=1;g.s.PhaseStart=t
  stage=1;out('GRID_START',#fixedCells,#g.hold.slots)
 end
 if stage==1 then
  idx=idx+1
  if idx>#fixedCells then
   local n=0
   for i=1,#fixedCells do
    local b=verified[i]
    if stowed(g,i,b)then n=n+1 else out('GRID_LOST',i)end
   end
   out('GRID_END',aimed,n,g.hold:total());out('CARGO_END');stage=5;return
  end
  local id=order[idx]
  aimSlot(g,id);at=t+.084;stage=2
 elseif stage==2 then
  a=testObj(g,order[idx],20)
  at=t+.22;stage=3
 elseif stage==3 then
  local id=order[idx];local c=g.c
  local k,size=c.TestCell,c.TestPromptSize
  local act=size>0 and size<220 and c.TestAimAction:ToString()or'-'
  local ok=valid(c.Held) and name(c.Held)==name(a)and k>=0 and fixedCells[k+1]==id and c.TestAimKey:ToString()=='LMB' and act:find('绑好',1,true)
  out('GRID_TARGET',id,k,act,fixedCells[k+1],name(c.Held))
  if ok then
   aimed=aimed+1
   c:ServerWorkCargo(a,k,0)
   g.pc:SetControlRotation(R(0,170))
  end
  at=t+.53;stage=4
 elseif stage==4 then
  local id=order[idx]
  if stowed(g,id,a)then verified[id]=a
  else
   out('GRID_FAIL',id,a.CargoTie.Cells,valid(a.CargoWeb),vec(loc(a)))
   if valid(g.c.Held)then g.c:ServerRelease(0)end
   if a.CargoTie.Cells==0 then a:K2_DestroyActor()end
  end
  stage=1
 end
end
-- Bypass the whole player update for this fixture. Only game objects tick.
function A380:pulse(t)
 check(self,t)
end
end
