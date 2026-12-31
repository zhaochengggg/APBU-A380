-- Mount authored game objects on the single cabin frame. Only the airport remains in world coordinates.
local planeState
local holdRamps={}
for _,r in ipairs(plan.stairs)do
 if r.deck==2 then
  local rad=math.rad(r.a)
  local x,y=math.cos(rad),math.sin(rad)
  holdRamps[#holdRamps+1]={r=r,x=x,y=y}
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
local function station(k,i)
 for _,a in ipairs(FindAllOf('TJStation')or{})do
  if valid(a) and valid(a.RootComponent) and a.Kind==k and a.Index==(i or 0)then return a end
 end
end
local function put(o,x,y,z)
 if valid(o)then o:K2_SetWorldLocation(V(x,y,z),false,{},true)end
end
local function relocate(o,x,y,z,yaw)
 if not valid(o)then return end
 move(o,x,y,z)
 if yaw then o:K2_SetActorRotation(R(0,yaw),true)end
end
local function hide(o)
 if valid(o)then o:SetVisibility(false,false);o:SetHiddenInGame(true,false);o:SetCollisionEnabled(0)end
end
-- The WC mesh can be absent when a rendered room first opens. Finish
-- the airframe now and retry only missing components on this station.
local function fitWashroom(A,a,w)
 local scaled,bound=false,false
 local function mount(left)
  if planeState~=A or not valid(a) or not valid(a.RootComponent) then return end
  local part,trigger=a.Part,a.Trigger
  if not scaled and valid(part) then
   part:SetRelativeScale3D(V(w.l/109,1,w.sz))
   scaled=true
  end
  if not bound and valid(trigger) then
   put(trigger,w.keyX,w.y,w.q+103)
   trigger:SetBoxExtent(V(10.5,12,14),true)
   trigger:SetCollisionEnabled(1)
   A.wc=a
   bound=true
  end
  if scaled and bound then return end
  if left>0 then later(250,function()mount(left-1)end)
  else out('WC_COMPONENTS',name(a),scaled,bound) end
 end
 mount(12)
end
local function placeDoor(d,st)
 local left=d.s
 if d.kind==7 then
  move(st,table.unpack(d.pivot))
  hide(st.Part)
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
  local lever=assert(station(8,1),'Missing original cargo handle')
  local x,y,z,roll=table.unpack(d.bail)
  move(lever,x,y,z)
  lever:K2_SetActorRotation(R(0,d.s>0 and 180 or 0,roll),true)
  lever.Trigger:SetBoxExtent(V(19,16,15),true)
  lever.Trigger:SetCollisionEnabled(1)
  -- Its original handle is only visible on the apron side. Mount a
  -- matching grip inside the hold, on the very same interactive actor.
  -- Both sides share the original selector, trigger, angle and sound.
  for _,source in ipairs({lever.Body,lever.Part2})do
   assert(valid(source) and valid(source.StaticMesh),'Missing handle mesh')
   local o=component(lever,'StaticMeshComponent',0,0,0)
   o:SetCollisionEnabled(0)
   o:SetStaticMesh(source.StaticMesh)
   for k=0,source:GetNumMaterials()-1 do o:SetMaterial(k,source:GetMaterial(k))end
   local sc=source.RelativeScale3D
   o:SetRelativeScale3D(V(sc.X,-sc.Y,sc.Z))
   planeState.insideGrip[#planeState.insideGrip+1]={source=source,o=o}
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
-- Diagnostic for the actual native instrument, including after joining
-- an existing flight. Do not write the attitude pose from Lua.
local function reportAttitude(p)
 local ball=p.HorizonBall
 if not valid(ball)then out('ATTITUDE_CHECK','missing');return end
 local parent=ball:GetAttachParent()
 out('ATTITUDE_CHECK',name(ball),vec(ball:K2_GetComponentLocation()),
  'mount',name(parent),valid(parent) and vec(parent:K2_GetComponentLocation()) or '-',
  'visible',ball:IsVisible(),'pitch',p.F.Pitch,'roll',p.F.Roll)
end
local function fit(p,session)
 if type(session)=='table' then
  assert(session.p==p and session.ready and not sys:IsStandalone(p),'Unknown crew session')
 else
  assert(sys:IsStandalone(p),'Standalone only')
  session=nil
 end
 local A={ground={},doors={},insideGrip={},old={},blocked={},boxes={},glass=nil,gear=nil,p=p,low={},lights={}}
 planeState=A
 A.crew=session
 local Z=plan.baseZ
 local hidden={SM_Plane_Interior=1,SM_Plane_Exterior=1,SM_Plane_Wings=1,SM_RoofCatwalk=1,
  SM_Plane_GearBays=1,SM_Plane_ExitSigns=1,SM_Plane_CeilingLights=1,SM_CargoRack=1,SM_CargoFloorTrack=1,
  SM_Plane_PortholePane=1,SM_Plane_Glass_Windshield=1}
 local deck={SM_Cockpit_Panel=1,SM_Compass_Card=1,SM_Gauge_Needle=1,SM_Lamp=1,SM_Throttle=1,SM_Radar_Sweep=1,SM_CabinMonitor=1}
 local WC=plan.wcs[1]
 local staged={}
 local panel,horizon=nil,p.HorizonBall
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
    -- Leave the tilted CRT visible between the stock overhead and the post.
    local crt=k=='SM_CabinMonitor'
    staged[#staged+1]={o,q.X+plan.pilot.dx+(crt and 15 or 0),q.Y,q.Z+Z+(crt and 30 or 0)}
    if k=='SM_Cockpit_Panel' then panel=o end
   elseif k=='SM_Toilet' then
    if WC then put(o,table.unpack(WC.pan)) else hide(o)end
   elseif k=='SM_TrolleyDock' then put(o,table.unpack(plan.dock))
   elseif k=='SM_CabinCam' then put(o,q.X,q.Y,q.Z+Z-28)
   end
  elseif k=='SM_GatePodium' then A.podium=o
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
 -- In this build the stock panel starts at the plane origin. The game
 -- writes the attitude ball's *relative* pose every frame. Keep that
 -- pose intact and move it exactly once, with the panel, in the pass below.
 assert(valid(panel) and valid(horizon),'Missing native attitude indicator')
 assert(horizon:K2_AttachToComponent(panel,FName('None'),0,0,0,false),
  'Cannot mount native attitude indicator on cockpit panel')
 -- Preserve paired pane, torn edge, patch and mask indices, mirror and
 -- native visibility. Only replace their mounting point and aperture scale.
 local panes,torn,patches,masks=p.Panes,p.Torn,p.Patches,p.Masks
 assert(#panes==10 and #torn==10 and #patches==10 and #masks==10,'Window layout mismatch')
 for i,row in ipairs(plan.damageRows)do
  for j,sign in ipairs({-1,1})do
   local k=(i-1)*2+j
   for _,o in ipairs({panes[k],torn[k],patches[k]})do
    local scale=o:K2_GetComponentScale()
    put(o,row[1],(row[2]+2.2)*sign,row[3])
    o:SetWorldScale3D(V((plan.windowWidth+2)/89,scale.Y<0 and -.105 or .105,51/111.5))
   end
   put(masks[k],row[1]-2,sign*132,Z+math.min(plan.gap-32,186))
  end
 end
 -- An independent widget layer is present with the renderer enabled.
 -- It includes both functional avionics and the original localized signs.
 local attached=0
 for _,o in ipairs(FindAllOf('WidgetComponent')or{})do
  if name(o:GetOwner())==name(p)then
   if not A.displayMaterial and name(o:GetMaterial(0))=='Widget3DPassThrough_Opaque_OneSided' then
    A.displayMaterial=o:GetMaterial(0)
   end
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
 reportAttitude(p)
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
  if valid(a) and valid(a.RootComponent) then
  local k,i=a.Kind,a.Index
  local q=loc(a)
  local pose=session and session.poses[k..':'..i]
  if pose then move(a,table.unpack(pose))
  elseif k>=1 and k<=6 then move(a,q.X+plan.pilot.dx,q.Y,q.Z+Z)
  elseif k==22 then
   if WC then
    relocate(a,WC.x,WC.y-11.5*WC.s,WC.q,WC.s==1 and 0 or 180)
    fitWashroom(A,a,WC)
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
  elseif k==9 or k==10 then
   hide(a.Part)
   if valid(a.Trigger) then a.Trigger:SetCollisionEnabled(0) end
  end
  end
 end
 for _,d in ipairs(plan.doors)do
  local a
  if d.index>0 and (not session or session.host)then
   -- Extra cabin openings use the stock MainDoor, distinct from ExitL/R.
   a=spawn(p,'TJStation',d.pivot[1],d.pivot[2],d.pivot[3],function(st)
    st.Kind=d.kind;st.Index=d.index;st.State=0
   end)
  else a=station(d.kind,d.index)end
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
 -- A late join may have already resolved the initial replicated slots
 -- against the stock cabinet. Reapply the game's own notification once,
 -- after installing the layout. Never take items back from a player.
 if session then
  local refreshed=0
  for _,i in ipairs(FindAllOf('TJItem')or{})do
   if valid(i) and not valid(i.Holder)then
    if i.ClosetSlot>=0 and i.ClosetSlot<14 and (not session.host or session.lateLayout)then
     i:OnRep_ClosetSlot()
     refreshed=refreshed+1
    elseif session.lateLayout and session.host and i.Kind==35 and i.Parked==2 then
     local v=loc(i)
     if math.abs(v.X-968)<1 and math.abs(v.Y+148)<1 and math.abs(v.Z-.5)<1 then
      move(i,plan.dock[1],plan.dock[2],plan.dock[3]+.5)
     end
    end
   end
  end
  out('MP_CLOSET_REFRESH',refreshed)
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
local function seatlayout(p,session)
 local seat={}
 for _,o in ipairs(FindAllOf('TJStation'))do
  if valid(o) and valid(o.RootComponent) and o.Kind==18 then seat[o.Index]=o end
 end
 for n,s in ipairs(plan.seats)do
  local i=n-1
  if not valid(seat[i]) then
   assert(not session or session.host,'Missing replicated seat')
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
