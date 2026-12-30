-- Mount authored game objects on the single cabin frame. Only the airport remains in world coordinates.
local planeState
-- The demo checks the pilot against a world-space departure box. Rebase
-- the entire standalone world in one engine operation on the runway.
-- Airframe coordinates, physics contacts and every relative pose stay fixed.
local originX,originY,originZ=0,0,0
local runwayX=math.floor(plan.pilot.x-1153+.5)
local runwayZ=math.max(0,math.floor(plan.baseZ-108+.5))
local function air(v)
 if originX==0 and originY==0 and originZ==0 then return v end
 return V(v.X+originX,v.Y+originY,v.Z+originZ)
end
local function world(x,y,z)return V(x-originX,y-originY,z-originZ)end
local function loc(o)return air(o:K2_GetActorLocation())end
local function move(o,x,y,z)return o:K2_SetActorLocation(world(x,y,z),false,{},true)end
-- Never suspend the crew actor on the ramp. Movement, jumping, grabbing and
-- dropping are processed by the game. Only a stair overlapping the old
-- cabin can trigger the demo's fallback to Y=0, Z=68.5. Use the existing
-- engine origin mechanism there. The aft transverse stair is outside it.
local holdRamps={}
for _,r in ipairs(plan.stairs)do
 if r.deck==2 then
  local rad=math.rad(r.a)
  local x,y=math.cos(rad),math.sin(rad)
  local nearest=math.abs(r.x)-.5*(math.abs(x)*r.l+math.abs(y)*r.w)
  holdRamps[#holdRamps+1]={r=r,x=x,y=y,legacy=nearest<1170}
 end
end
local function rampAt(v,pad)
 for _,b in ipairs(holdRamps)do
  local r=b.r
  local dx,dy=v.X-r.x,v.Y-r.y
  local along=dx*b.x+dy*b.y
  local across=dy*b.x-dx*b.y
  if math.abs(along)<r.l*.5+pad and math.abs(across)<r.w*.5+pad then
   local floor=r.z+r.h*math.max(0,math.min(1,.5+along/r.l))
   if v.Z>floor+21 and v.Z<floor+127 then return b,along end
  end
 end
end
-- A change of origin can be interpreted as an impulse by physical items.
-- Carry their poses and velocities through that single engine transition.
-- A heavy load keeps its actual holder and the same grip on its mesh.
local function beforeShift(game)
 if game.freeBodies then return end
 local saved={}
 local bone=FName('None')
 local handle=game.c.Handle
 local dragged=handle:GetGrabbedComponent()
 for _,a in ipairs(FindAllOf('TJItem')or{})do
  local held=valid(dragged)and valid(a)and name(a)==name(game.c.Held)and name(dragged:GetOwner())==name(a)
  if valid(a)and not a.bHidden and (not valid(a.Holder)or held) and a.CargoTie.Cells==0 and a.ClosetSlot<0 then
   local m=a.Mesh
   if valid(m)and m:IsVisible()and name(a.RootComponent)==name(m)and m:IsSimulatingPhysics(bone)then
    local state={a=a,m=m,id=a.Seed,lot=a.CargoLot,kind=a.Kind,at=loc(a),rot=a:K2_GetActorRotation(),
     v=m:GetPhysicsLinearVelocity(bone),spin=m:GetPhysicsAngularVelocityInDegrees(bone),awake=m:IsAnyRigidBodyAwake()}
    if held then
     local q,rot={},{}
     handle:GetTargetLocationAndRotation(q,rot)
     state.target=air(q);state.targetRot=rot;state.handle=handle
     local grip=game.hold.grip
     state.point=grip and grip.key==name(a)and air(km:TransformLocation(a:GetTransform(),grip.offset))or air(q)
    end
    saved[#saved+1]=state
    m:SetSimulatePhysics(false)
   end
  end
 end
 game.freeBodies=saved
end
local function afterShift(game)
 if not game.freeBodies then return end
 local bone=FName('None')
 for _,r in ipairs(game.freeBodies)do
  local a,m=r.a,r.m
  if valid(a) and valid(m) and name(a.RootComponent)==name(m) and not a.bHidden and m:IsVisible()
   and a.Seed==r.id and a.CargoLot==r.lot and a.Kind==r.kind and (r.handle or not valid(a.Holder))
   and a.CargoTie.Cells==0 and a.ClosetSlot<0 then
   local resume=valid(r.handle)and name(game.c.Held)==name(a)and name(a.Holder)==name(game.c)
   if resume then r.handle:ReleaseComponent()end
   move(a,r.at.X,r.at.Y,r.at.Z)
   a:K2_SetActorRotation(r.rot,true)
   m:SetSimulatePhysics(true)
   if resume then
    local pt,q=r.point,r.target
    r.handle:GrabComponentAtLocationWithRotation(m,bone,world(pt.X,pt.Y,pt.Z),r.rot)
    r.handle:SetTargetLocationAndRotation(world(q.X,q.Y,q.Z),r.targetRot)
   end
   if r.awake then
    m:SetPhysicsLinearVelocity(r.v,false,bone)
    m:SetPhysicsAngularVelocityInDegrees(r.spin,false,bone)
   else m:PutRigidBodyToSleep(bone)end
  end
 end
 game.freeBodies=nil
end
local function runwayOrigin(game)
 local p,s,c=game.p,game.s,game.c
 local function refresh()
  local o=gs:GetWorldOriginLocation(p)
  originX,originY,originZ=o.X,o.Y,o.Z
 end
 if game.framePending then refresh()end
 local x,y,z,mode=0,0,0,'normal'
 local frame
 if s.Phase==2 then
  x,z=runwayX,runwayZ
  mode='runway'
 elseif s.Phase<6 and not p.F.bCrashed and not c.bLost and not valid(c.Seat)then
  local prior=game.frameMode=='stair'
  local v=loc(c)
  local slope=rampAt(v,prior and 18 or 9)
  if slope and slope.legacy and v.Z>(prior and 173 or 186) and v.Z<plan.baseZ+(prior and 67 or 64)then
   z=math.max(0,math.floor(plan.baseZ-87+.5))
   mode='stair'
  elseif s.Phase<=1 and not slope then
   frame=game.hold:frameFor(c)
   if frame then x,y,z,mode=frame.x,frame.y,frame.z,frame end
  end
 end
 if game.frameMode~=mode then
  game.frameMode=mode
  if x~=originX or y~=originY or z~=originZ or game.framePending then
   if frame or game.hold.frame or game.freeBodies then beforeShift(game)end
   gs:SetWorldOriginLocation(p,{X=x,Y=y,Z=z})
   refresh()
   out('RUNWAY_FRAME',s.Phase,x,z,frame and 'cargo' or mode,y)
  end
 end
 game.framePending=(originX~=x or originY~=y or originZ~=z)
 if not game.framePending then afterShift(game);game.hold:setFrame(frame)end
end
local function station(k,i)
 for _,a in ipairs(FindAllOf('TJStation')or{})do if a.Kind==k and a.Index==(i or 0)then return a end end
end
local function put(o,x,y,z)
 if valid(o)then o:K2_SetWorldLocation(world(x,y,z),false,{},true)end
end
local function relocate(o,x,y,z,yaw)
 if not valid(o)then return end
 move(o,x,y,z)
 if yaw then o:K2_SetActorRotation(R(0,yaw),true)end
end
local function hide(o)
 if valid(o)then o:SetVisibility(false,false);o:SetHiddenInGame(true,false);o:SetCollisionEnabled(0)end
end
local function placeDoor(d,st)
 local left=d.s
 if d.kind==7 then
  move(st,table.unpack(d.pivot))
  hide(st.Part);hide(st.Body)
  put(st.Trigger,d.x,d.mid-left*10,d.z+d.h/2)
  st.Trigger:SetBoxExtent(V(d.l/2+4,27,d.h/2),true)
  if valid(st.GateBlock)then put(st.GateBlock,d.x,d.mid,d.z+d.h/2);st.GateBlock:SetBoxExtent(V(d.l/2,3,d.h/2),true)end
 elseif d.kind==8 then
  -- The two native selectors share one ramp state. Keep the cockpit-side
  -- selector next to the aft main door. Its target is the hold, never that door.
  local m=plan.rear or d
  local xx=m.x+m.l*.5+22
  local anchor=m.mid-m.s*13
  relocate(st,xx-390,anchor+197.99,m.z-11,0)
  hide(st.Part)
  local lever=station(8,1)
  if lever then
   -- Native bail faces -Y. Rotate the entire assembly for a starboard port.
   local at=d.x-d.l*.5-18
   relocate(lever,at,d.mid+d.s*8,d.z+d.h*.51,d.s>0 and 180 or 0)
   lever.Trigger:SetBoxExtent(V(21,18,19),true)
   lever.Trigger:SetCollisionEnabled(1)
  end
  planeState.bail=lever
 elseif st then
  move(st,d.x,d.mid,d.z+d.h*.5)
  hide(st.Part)
  st.Trigger:SetBoxExtent(V(d.l*.5,25,d.h*.5),true)
 end
end
-- The two real fan components continue to receive the game's RPM and
-- coast-down. The two outer intakes share the corresponding side's pose.
local function mountFans(A,p)
 A.fans={}
 for i,source in ipairs({p.FanL,p.FanR})do
  assert(valid(source) and name(source.StaticMesh)=='SM_EngineFan','Missing original engine fan')
  local follower=component(p,'StaticMeshComponent',0,0,0)
  follower:SetCollisionEnabled(0)
  follower:SetStaticMesh(source.StaticMesh)
  for k=0,source:GetNumMaterials()-1 do follower:SetMaterial(k,source:GetMaterial(k))end
  local function mount(o,j)
   local pod=plan.service.pods[j]
   local scale=pod.radius*.97/48.47
   o:SetWorldScale3D(V(scale,scale,scale))
   put(o,table.unpack(pod.fan))
  end
  mount(source,i);mount(follower,i+2)
  A.fans[i]={source=source,follower=follower}
 end
end
local function fit(p)
 assert(sys:IsStandalone(p),'Standalone only')
 local A={ground={},doors={},old={},blocked={},boxes={},glass=nil,gear=nil,p=p,tools={},low={},lights={}}
 planeState=A
 local Z=plan.baseZ
 local hidden={SM_Plane_Interior=1,SM_Plane_Exterior=1,SM_Plane_Wings=1,SM_RoofCatwalk=1,
  SM_Plane_GearBays=1,SM_Plane_ExitSigns=1,SM_Plane_CeilingLights=1,SM_CargoRack=1,SM_CargoFloorTrack=1,
  SM_Plane_PortholePane=1,SM_Plane_Glass_Windshield=1}
 local deck={SM_Cockpit_Panel=1,SM_Compass_Card=1,SM_Gauge_Needle=1,SM_Horizon_Ball=1,SM_Lamp=1,SM_Throttle=1,SM_Radar_Sweep=1,SM_CabinMonitor=1}
 local WC=plan.wcs[1]
 local staged={}
 A.dynamic={}
 -- The Chinese cabin plaques and display quads are built separately from
 -- the shell. Retain the pilot displays. Retire the removed floor's labels.
 for _,o in ipairs(FindAllOf('ProceduralMeshComponent')or{})do
  if name(o:GetOwner())==name(p)then
   local v,e={},{};sys:GetComponentBounds(o,v,e,{})
   local q=o:K2_GetComponentLocation()
   if v.X>1035 and v.X<1510 and math.abs(v.Y)<192 and v.Z>5 and v.Z<272 then
    staged[#staged+1]={o,q.X+plan.pilot.dx,q.Y,q.Z+Z}
   elseif math.abs(v.X)<1175 and math.abs(v.Y)<245 and v.Z>45 and v.Z<263 and e.Z<54 then
    hide(o)
   end
   out('LEGACY_SURFACE',name(o),vec(v),vec(e),name(o:GetMaterial(0)),o:IsVisible())
  end
 end
 for _,o in ipairs(FindAllOf('BoxComponent')or{})do
  if name(o:GetOwner())==name(p) then
   o:SetCollisionEnabled(0);A.old[#A.old+1]=o
  end
 end
 for _,o in ipairs(FindAllOf('StaticMeshComponent')or{})do
  local k=name(o.StaticMesh)
  local q=o:K2_GetComponentLocation()
  if name(o:GetOwner())==name(p) then
   if k=='SM_Plane_Glass_Windshield' and not valid(A.glass) then A.glass=o:GetMaterial(0)end
   if hidden[k]then hide(o)
   elseif k=='SM_Plane_Gear' then A.gear=o;o:SetHiddenInGame(true,false);o:SetCollisionEnabled(0)
   elseif deck[k] then
    staged[#staged+1]={o,q.X+plan.pilot.dx,q.Y,q.Z+Z}
    if k=='SM_Horizon_Ball' then A.dynamic[#A.dynamic+1]=o end
   elseif k=='SM_Toilet' then
    if WC then put(o,table.unpack(WC.pan)) else hide(o)end
   elseif k=='SM_TrolleyDock' then put(o,table.unpack(plan.dock))
   elseif k=='SM_CabinCam' then put(o,q.X,q.Y,q.Z+Z-28)
   elseif k=='SM_Plane_WindowPane' or k=='SM_OxygenMask' or k=='SM_PatchPanel' or k=='SM_Plane_WindowTorn' then
    local best,score=nil,1e8
    for _,w in ipairs(plan.windows)do
     local s=math.abs(q.X-w[1])+(q.Y*w[4]<0 and 10000 or 0)
     if s<score then best=w;score=s end
    end
    if best then
     if k=='SM_OxygenMask' then put(o,best[1],best[4]*132,Z+math.min(plan.gap-32,186))
     else put(o,best[1],best[2],best[3]);o:SetWorldScale3D(V(.41,.42,.47))
      if k=='SM_Plane_WindowPane'then o:SetHiddenInGame(true,false)end
     end
    else hide(o)end
   end
  elseif k=='SM_StairTruck' and math.abs(q.X-860)<2 then
   local d=plan.entry;local scale=plan.gate.scale
   o:SetWorldScale3D(V(1,scale,scale));put(o,d.x,d.y+2,d.z)
   A.stairTruck=o;hide(o)
   local at,sz={},{};sys:GetComponentBounds(o,at,sz,{})
   out('APRONTOP',vec(o:K2_GetComponentLocation()),vec(at),vec(sz))
  elseif k=='SM_BoardingArch' and math.abs(q.X-860)<2 then put(o,plan.entry.x,plan.gate.y-73,-160)
  elseif k=='SM_BoardingCarpet' then put(o,plan.entry.x,plan.gate.y-231,q.Z)
  end
 end
 -- An independent widget layer is present with the renderer enabled.
 -- It includes both functional avionics and the original localized signs.
 local attached=0
 for _,o in ipairs(FindAllOf('WidgetComponent')or{})do
  if name(o:GetOwner())==name(p)then
   local q=o:K2_GetComponentLocation()
   local x,y,h=q.X,q.Y,q.Z
   if x>1100 then staged[#staged+1]={o,x+plan.pilot.dx,y,h+Z}
   elseif math.abs(x+565)<4 and plan.tools then
    local k=plan.tools
    staged[#staged+1]={o,k.x,k.y-k.s*(plan.toolDepth*.5+1.6),k.q+188}
    if k.s>0 then o:K2_SetWorldRotation(R(0,-90,0),false,{},true)end
   elseif math.abs(x-996)<2 or math.abs(x-1012)<2 then
    staged[#staged+1]={o,plan.len*.346+(x<1000 and -6.8 or 6.8),0,Z+plan.gap-plan.slab-9.7}
   elseif math.abs(x-860)<2 and h>210 then
    staged[#staged+1]={o,plan.entry.x,plan.entry.mid+17,plan.entry.z+plan.entry.h+9}
   elseif math.abs(x-698)<2 or math.abs(x+404)<2 then
    staged[#staged+1]={o,x,y,Z+plan.gap-plan.slab-6}
   else hide(o)end
   attached=attached+1
  end
 end
 out('LABELS',attached)
 for _,v in ipairs(staged)do put(table.unpack(v))end
 for _,o in ipairs(FindAllOf('TextRenderComponent')or{})do
  local q=o:K2_GetComponentLocation()
  if name(o:GetOwner())==name(p)then
   if q.X>1140 then put(o,q.X+plan.pilot.dx,q.Y,q.Z+Z) else o:SetVisibility(false,false)end
  end
 end
 for _,o in ipairs(FindAllOf('PointLightComponent')or{})do
  if name(o:GetOwner())==name(p)then
   local q=o:K2_GetComponentLocation()
   if q.X>1060 and q.Z>35 then put(o,q.X+plan.pilot.dx,q.Y,Z+q.Z)
   elseif q.Z>0 and q.Z<250 then put(o,q.X,q.Y,Z+math.min(plan.gap-25,q.Z))
   elseif q.Z<0 then o:SetVisibility(false,false)end
  end
 end
 -- Keep the cockpit's cabin monitor level with the selected main deck.
 if valid(p.CabinCam) and name(p.CabinCam:GetClass())=='SceneCaptureComponent2D'then
  local f=plan.stairs[plan.main]
  local x=math.min(plan.entry.x-75,math.min(f.ends[1][1],f.ends[2][1])-35)
  put(p.CabinCam,x,0,Z+plan.gap-plan.slab-29)
  p.CabinCam:K2_SetWorldRotation(R(-10,180,0),false,{},true)
 end
 local gal=plan.galley
 -- Keep interactions on native actors and remove obsolete shell-mounted visuals.
 for _,a in ipairs(FindAllOf('TJStation'))do
  local k,i=a.Kind,a.Index
  local q=loc(a)
  if k>=1 and k<=6 then move(a,q.X+plan.pilot.dx,q.Y,q.Z+Z)
  elseif k==22 then
   if WC then
    relocate(a,WC.x,WC.y-11.5*WC.s,WC.q,WC.s==1 and 0 or 180)
    a.Part:SetRelativeScale3D(V(WC.l/109,1,WC.sz))
    put(a.Trigger,WC.keyX,WC.y,WC.q+103)
    a.Trigger:SetBoxExtent(V(10.5,12,14),true);a.Trigger:SetCollisionEnabled(1);A.wc=a
   else hide(a.Part);hide(a.Trigger)end
  elseif k==31 then move(a,table.unpack(plan.radio));A.radio=a
  elseif k==34 then hide(a.Body);hide(a.Trigger);A.nativeLadder=a
  elseif (k==11 or k==12 or k==14) and gal then
   local x=gal.x+({[11]=32,[12]=-103,[14]=-34})[k]
   relocate(a,x,gal.y,gal.q+(k==12 and 0 or 95),gal.s==1 and -90 or 90)
  elseif k==11 or k==12 or k==14 then move(a,q.X,q.Y,Z+q.Z)
  elseif k==15 then move(a,plan.entry.x-170,-260,Z+125)
  elseif k==17 then
   if i==0 then move(a,plan.entry.x-373,-172,Z)else move(a,-395,-225,Z)end
  elseif k==19 then move(a,table.unpack(plan.fuse))
  elseif k==28 then move(a,table.unpack(plan.grill))
  elseif k==20 or k==21 then move(a,table.unpack(plan.service.engine[k-19]))
  elseif k==9 or k==10 then hide(a.Part);a.Trigger:SetCollisionEnabled(0)
  end
 end
 for _,d in ipairs(plan.doors)do
  local a
  if d.kind==0 then
   -- Extra ground-only doors need their own native input target, motion
   -- and sound. Never share the wing's index or the hold selector.
   a=spawn(p,'TJStation',d.x,d.mid,d.z+d.h*.5,function(st)
    st.Kind=d.s<0 and 9 or 10;st.Index=d.id;st.State=0
   end)
  else a=station(d.kind)end
  assert(valid(a) and valid(a.Trigger),'missing trigger '..d.id)
  out('BIND_DOOR',d.id,d.kind,name(a),name(a.Trigger),name(a.Part))
  placeDoor(d,a)
  a.Trigger:SetCollisionEnabled(1)
  local r={d=d,station=a}
  if not d.ramp then r.stop=block(p,d.x,d.mid,d.z+d.h/2,d.l,7,d.h)end
  if d.kind==8 then
   A.ramp=a
   for _,o in ipairs(FindAllOf('BoxComponent')or{})do
    if name(o:GetOwner())==name(a)and name(o)~='Trigger'then o:SetCollisionEnabled(0);A.blocked[#A.blocked+1]=o end
   end
  end
  A.doors[#A.doors+1]=r
 end
 for _,i in ipairs(FindAllOf('TJItem')or{})do
  local v=loc(i)
  if i.ClosetSlot>=0 and i.CargoLot==-1 and plan.tools and v.X< -390 and v.X> -730 and v.Y<0 then
   local t=plan.tools
   local at=V(t.x+(v.X+557)*t.scale,t.y+(v.Y+150),t.q+v.Z)
   A.tools[name(i)]={o=i,before=v,at=at,slot=i.ClosetSlot}
   i:SetActorTickEnabled(false);move(i,at.X,at.Y,at.Z)
  elseif i.Kind==35 and math.abs(v.X-968)<20 then move(i,plan.dock[1],plan.dock[2],Z+.5)end
 end
 for _,b in ipairs(plan.boxes)do
  local o=block(p,table.unpack(b,2,8))
  if b[9]~=0 or b[10]~=0 then o:K2_SetWorldRotation(R(b[8],b[9],b[10]),false,{},true) end
  if b[1]=='rackTray' or b[1]=='rackPost'then o:SetCollisionResponseToChannel(2,0)end
  if b[1]=='rail' then o:SetCollisionResponseToChannel(5,0) end
  if b[1]:match('^apron')then A.ground[#A.ground+1]=o end
  A.boxes[#A.boxes+1]=o
 end
 if plan.hatch then
  local r=plan.hatch
  A.cover=block(p,r.x,r.y,r.ht-2,r.l-1,r.w-1,4)
 end
 for _,pt in ipairs(plan.lights)do
  local l=component(p,'PointLightComponent',pt[1],pt[2],pt[3])
  l:SetCastShadows(false);l:SetIntensity(pt[4]);l:SetAttenuationRadius(pt[5]);A.lights[#A.lights+1]=l
 end
 -- Apron lighting only while parked. Leave cruise time and weather to the game.
 A.apronLight={}
 for _,s in ipairs({-1,1})do
  for _,x in ipairs({-plan.len*.31,0,plan.len*.31})do
   local o=component(p,'PointLightComponent',x,s*(plan.width*.5+665),plan.roofZ+135)
   o:SetCastShadows(false);o:SetIntensity(325000);o:SetAttenuationRadius(1430)
   A.apronLight[#A.apronLight+1]=o
  end
 end
 mountFans(A,p)
 out('CABINLAB',plan.signature,'mainZ',Z,'oldOff',#A.old,'box',#A.boxes,'stairs',#plan.stairs,'doors',#plan.doors,'wc',#plan.wcs,'glass',name(A.glass))
 return A
end
local function seatlayout(p)
 local seat={}
 for _,o in ipairs(FindAllOf('TJStation'))do
  if o.Kind==18 then seat[o.Index]=o end
 end
 for n,s in ipairs(plan.seats)do
  local i=n-1
  if not valid(seat[i]) then
   seat[i]=spawn(p,'TJStation',s.x,s.y,s.z,function(o)o.Kind=18;o.Index=i end)
  end
  local a=seat[i]
  relocate(a,s.x,s.y,s.z,s.a)
  local A=planeState
  A.seatTargets=A.seatTargets or {}
  if valid(a.Trigger)then A.seatTargets[#A.seatTargets+1]={o=a.Trigger,mode=a.Trigger:GetCollisionEnabled()}end
  out('CHAIR',i,s.label,s.d,vec(loc(a)),valid(a.Body) and vec(a.Body:K2_GetComponentLocation()) or "deferred",name(a.Body))
 end
 return seat
end
