-- Local isolated fixture, 07. Pick up the supplied case, never create one
-- in the probe. Check real child transforms and visibility on both peers.
do
for _,u in ipairs({{0xbfc,"Cell","Int"},{0xc08,"PromptSize","Int"},{0xc00,"AimAction","Str"},{0xc20,"AimKey","Str"}})do
 RegisterCustomProperty({Name="Test"..u[2],BelongsToClass="/Script/TrashJet.TJCrew",OffsetInternal=u[1],Type=PropertyTypes[u[3]..'Property']})
end
local k
local stage,at,start,first,ref,seq=0,0,nil,nil,{},0
local function check()
 local m=mpSession
 if not m or not m.running or (m.host and not next(m.users))then return end
 local g=m.game
 local c,s,p=g.c,g.s,g.p
 local t=now(s)
 if not start then start=t end
 local st=g.cases
 local box,replacement,boxes=nil,nil,0
 for _,b in pairs(st.boxes)do
  boxes=boxes+1
  if tonumber(b.id)==1 then box=b elseif tonumber(b.id)==2 then replacement=b end
 end
 local a=box and box.a
 if t-start>34 then out('ULD_END');return true end
 if box and t>=(st.logAt or 0)then
  st.logAt=t+.35
  if replacement and box.deck==1 and replacement.deck==2 and st.train then
   local function aligned(b,i)
    local v,q=loc(b.a),st.train[i]:K2_GetComponentLocation()
    return name(b.a:GetAttachParentActor())==name(st.train.tug) and
     math.abs(v.X-q.X)<1 and math.abs(v.Y-q.Y)<1 and math.abs(v.Z-q.Z-107)<1
   end
   out('ULD_TRAIN',aligned(box,1),aligned(replacement,2),vec(loc(a)),vec(loc(replacement.a)))
  end
  local pockets,hidden={},0
  for _,r in ipairs(box.members)do
   local v=loc(r.a)
   if name(r.a:GetAttachParentActor())==name(a)then pockets[vec(v)]=true end
   if not shown(r.a) and r.a.Mesh:GetCollisionEnabled()==0 then hidden=hidden+1 end
  end
  local count=0;for _ in pairs(pockets)do count=count+1 end
  out('ULD_STATE',stage,boxes,#box.members,count,hidden,vec(loc(a)),a.CargoTie.Cells,g.hold:total())
 end
 if not m.host or t<at then return end
 local function fixture(i,x,y,z)
  local it=spawn(p,'TJItem',x,y,z,function(o)o.Kind=20+i%5;o.Seed=160+i;o.CargoLot=50 end)
  ref[i]=it;return it
 end
 local function look(item)
  g.pc:SetControlRotation(km:FindLookAtRotation(c.Cam:K2_GetComponentLocation(),loc(item)))
 end
 local function advance(delay)
  stage=stage+1;at=t+delay
 end
 if stage==0 then
  if not a then return end
  s.Phase=1;s.PhaseStart=t
  move(c,1550,-1020,-89);look(a);first=a;advance(.6)
 elseif not box or name(first)~=name(a)then out('ULD_FAIL','lost first');return true
 elseif stage==1 then
  out('ULD_PAD',vec(loc(a)),a.CargoLot,#box.members)
  c:ServerGrab(a,loc(a));advance(.6)
 elseif stage==2 then
  move(c,885,-825,-89);g.pc:SetControlRotation(R(-25,90));advance(1.6)
 elseif stage==3 then
  out('ULD_RESTOCK',name(c.Held)==name(a),boxes,replacement and vec(loc(replacement.a)))
  c:ServerRelease(0);advance(.9)
 elseif stage==4 then
  local v=loc(a)
  move(c,v.X,v.Y-178,-89);look(a);advance(.4)
 elseif stage==5 then
  local v=loc(c);local bag=fixture(1,v.X,v.Y+70,-105)
  c:ServerGrab(bag,loc(bag));look(a);advance(.5)
 elseif stage==6 then
  out('ULD_DROPPING',name(c.Held),vec(loc(ref[1])),vec(loc(a)))
  c:ServerRelease(0);advance(.8)
 elseif stage==7 then
  out('ULD_DROP',#box.members,name(ref[1]:GetAttachParentActor())==name(a))
  c:ServerGrab(a,loc(a));advance(.6)
 elseif stage==8 then
  move(c,-203,0,153);g.pc:SetControlRotation(R(-41,90));seq=1;advance(.6)
 elseif stage==9 then
  seq=seq+1;fixture(seq,-191,116,118);advance(.09)
 elseif stage==10 then
  Cases.press(g,c,t);at=t+.36;stage=seq<9 and 9 or 11
 elseif stage==11 then
  out('ULD_FULL',#box.members,valid(ref[9]:GetAttachParentActor()))
  move(c,237,0,153);g.pc:SetControlRotation(R(-62,90));advance(.7)
 elseif stage==12 then
  k=c.TestCell
  out('ULD_HIT',k,fixedCells[k+1],c.TestAimKey:ToString(),c.TestAimAction:ToString())
  assert(k>=0 and fixedCells[k+1]==13 and c.TestAimKey:ToString()=='LMB','LD3 reticle')
  c:ServerWorkCargo(a,k,0);advance(2.6)
 elseif stage==13 then
  out('ULD_FIXED',table.concat(tiedCells[a.CargoTie.Cells]or{},','),g:freightCount())
  c:ServerWorkCargo(a,k,2);advance(.8)
 elseif stage==14 then
  move(c,885,-825,-89);g.pc:SetControlRotation(R(-25,90));advance(.55)
 elseif stage==15 then
  c:ServerRelease(0);advance(.85)
 elseif stage==16 then
  local v=loc(a);move(c,v.X,v.Y-183,-89);look(a);advance(.4)
 elseif stage==17 then
  look(a);Cases.press(g,c,t);advance(.9)
 elseif stage==18 then
  out('ULD_AFTER',#box.members,name(ref[8]:GetAttachParentActor()),ref[8].Mesh:IsSimulatingPhysics(FName('None')),shown(ref[8]),vec(loc(ref[8])))
  advance(.35)
 elseif stage==19 then
  look(a);Cases.press(g,c,t)
  at=t+.36
  if #box.members==0 then advance(.6)end
 elseif stage==20 then
  local free,spots=0,{}
  for i=1,8 do
   local it=ref[i]
   if shown(it) and not valid(it:GetAttachParentActor()) and it.Mesh:IsSimulatingPhysics(FName('None'))then
    free=free+1;spots[vec(loc(it))]=true
   end
  end
  local count=0;for _ in pairs(spots)do count=count+1 end
  out('ULD_EMPTY',free,count,#box.members,valid(a))
  c:ServerGrab(a,loc(a));advance(.45)
 elseif stage==21 or stage==25 then
  local i=stage==21 and 1 or 2
  local v=st.train[i]:K2_GetComponentLocation()
  move(c,v.X,v.Y+185,-91);g.pc:SetControlRotation(R(-31,-90));advance(.75)
 elseif stage==22 then
  -- The front and rear now both use a real loose release. This
  -- fixture calls the RPC, not the local button handling.
  c:ServerRelease(0);advance(1.4)
 elseif stage==26 then
  c:ServerRelease(0);advance(1.4)
 elseif stage==23 then
  move(c,1550,-1025,-91);look(replacement.a);advance(.4)
 elseif stage==24 then
  c:ServerGrab(replacement.a,loc(replacement.a));advance(.5)
 elseif stage==27 then
  -- Native rejection must leave the box on the same bed.
  local v=st.train[2]:K2_GetComponentLocation()
  move(c,900,-820,-91)
  local q=loc(replacement.a)
  local r=loc(c)
  local d=math.sqrt((q.X-r.X)^2+(q.Y-r.Y)^2+(q.Z-r.Z)^2)
  c:ServerGrab(replacement.a,q)
  out('ULD_REJECT',replacement.deck,not valid(c.Held),name(replacement.a:GetAttachParentActor())==name(st.train.tug),d)
  move(c,v.X,v.Y+185,-91);look(replacement.a);advance(.55)
 elseif stage==28 then
  c:ServerGrab(replacement.a,loc(replacement.a));advance(.6)
 elseif stage==29 then
  out('ULD_OFF',name(c.Held)==replacement.key,not valid(replacement.a:GetAttachParentActor()),box.deck)
  advance(30)
 end
end
local function loop()if not check()then later(70,loop)end end
later(500,loop)
end
