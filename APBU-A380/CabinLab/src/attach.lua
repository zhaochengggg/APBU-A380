local function model(p)
 local km=StaticFindObject('/Script/Engine.Default__KismetMathLibrary')
 local cl=StaticFindObject('/Script/ProceduralMeshComponent.ProceduralMeshComponent')
 local tr=km:MakeTransform(V(0,0,0),R(),V(1,1,1))
 local base=LoadAsset('/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial')
 local sl=StaticFindObject('/Script/Engine.Default__KismetSystemLibrary')
 local lib=StaticFindObject('/Script/ProceduralMeshComponent.Default__KismetProceduralMeshLibrary')
 local meshes,materials={},{}
 local total=0
 local noseVertices,noseIndices={},{}
 customAirframe(function(part,key,r,g,b,d,solid,smooth)
  local o=meshes[part]
  if not o then
   o=p:AddComponentByClass(cl,false,tr,false)
   o:SetCollisionEnabled(0)
   meshes[part]=o
  end
  local positions,indices,normals={},{},{}
  for i=1,#d,12 do
   local a=V(d[i],d[i+1],d[i+2]);local b1=V(d[i+3],d[i+4],d[i+5]);local c=V(d[i+6],d[i+7],d[i+8])
   local j=#positions
   positions[j+1],positions[j+2],positions[j+3]=a,c,b1
   positions[j+4],positions[j+5],positions[j+6]=a,b1,c
   if smooth then
    local offset=(i-1)/12*9+1
    for k,t in ipairs({0,6,3,0,3,6})do
     local l=offset+t
     local sign=k<=3 and 1 or -1
     normals[j+k]=V(sign*smooth[l],sign*smooth[l+1],sign*smooth[l+2])
    end
   else
    local n=V(d[i+9],d[i+10],d[i+11]);local m=V(-n.X,-n.Y,-n.Z)
    for k=1,6 do normals[j+k]=k<=3 and n or m end
   end
   if solid then
    local n=#noseVertices
    noseVertices[n+1],noseVertices[n+2],noseVertices[n+3]=a,c,b1
    noseIndices[n+1],noseIndices[n+2],noseIndices[n+3]=n,n+1,n+2
   end
   for k=1,6 do indices[j+k]=j+k-1 end
  end
  if #indices==0 then return end
  local ix=o:GetNumSections()
  o:CreateMeshSection(ix,positions,indices,normals,{},{},{},false)
  local mi=materials[key]
  if part=='Glass' and valid(planeState.glass)then mi=planeState.glass end
  if not mi then
   mi=o:CreateDynamicMaterialInstance(ix,base,FName('None'))
   mi:SetVectorParameterValue(FName('Color'),{R=r,G=g,B=b,A=1})
   materials[key]=mi
  else o:SetMaterial(ix,mi)end
  local vv,tt={},{}
  lib:GetSectionFromProceduralMesh(o,ix,vv,tt,{},{},{})
  assert(#vv==#positions and #tt==#indices,'mesh readback failed')
  total=total+#indices/3
 end)
 local A=planeState
 -- Cook the emitted nose and windshield together, once. Keep only one
 -- winding per triangle for physics, without duplicating the render skin.
 assert(#noseVertices>0,'Missing forward shell')
 local nose=p:AddComponentByClass(cl,false,tr,false)
 nose:SetVisibility(false,false)
 nose:SetCollisionProfileName(FName('BlockAll'),true)
 nose:CreateMeshSection(0,noseVertices,noseIndices,{},{},{},{},true)
 nose:SetCollisionEnabled(3)
 A.nose=nose
 for _,r in ipairs(A.doors)do
  local o=assert(meshes['Leaf'..r.d.id])
  put(o,table.unpack(r.d.pivot));r.leaf=o
  if r.d.ramp then
   r.panels={}
   for _,strip in ipairs(r.d.ramp)do
    local y,z,roll,t,length=table.unpack(strip)
    local b=block(p,0,0,0,r.d.l-1,t,length)
    assert(b:K2_AttachToComponent(o,FName('None'),2,2,2,false),'Ramp attachment failed')
    b:K2_SetRelativeLocationAndRotation(V(0,y,z),R(0,0,roll),false,{},true)
    r.panels[#r.panels+1]=b
   end
  end
 end
 for k,o in pairs(meshes)do
  local a,b={},{};sl:GetComponentBounds(o,a,b,{})
  out('PART',k,o:GetNumSections(),vec(a),vec(b))
 end
 out('TRIANGLES',total)
 A.meshes=meshes
 return meshes
end
local function syncDoors(t)
 local A=planeState
 for _,r in ipairs(A.insideGrip)do
  local v,a=r.source.RelativeLocation,r.source.RelativeRotation
  if v.X~=r.x or v.Y~=r.y or v.Z~=r.z or a.Pitch~=r.pitch or a.Yaw~=r.yaw or a.Roll~=r.roll then
   r.o:K2_SetRelativeLocationAndRotation(V(v.X,3-v.Y,v.Z),R(a.Pitch,-a.Yaw,-a.Roll),false,{},true)
   r.x,r.y,r.z,r.pitch,r.yaw,r.roll=v.X,v.Y,v.Z,a.Pitch,a.Yaw,a.Roll
  end
 end
 for _,fan in ipairs(A.fans)do
  local src=fan.source
  fan.follower:K2_SetWorldRotation(src:K2_GetComponentRotation(),false,{},true)
 end
 for _,r in ipairs(A.doors)do
  local d,a=r.d,r.station
  local panel=a.Part
  if valid(panel)then
   if not r.mounted then
    -- Spawned hatches can build their mesh on the first game tick.
    hide(panel)
    -- A MainDoor station also owns the repair panel. The game switches
    -- it on after a successful repair. Fit that mesh to this door opening
    -- once, leaving visibility, materials and GateBlock to the station.
    if d.kind==7 and valid(a.Body) and name(a.Body.StaticMesh)=='SM_DoorPatch' then
     local patch=a.Body
     local center,extent=V(0,0,0),V(0,0,0)
     sys:GetComponentBounds(patch,center,extent,{})
     if extent.X>0 and extent.Z>0 then
      local scale=patch.RelativeScale3D
      patch:SetRelativeScale3D(V(scale.X*d.l/(2*extent.X),scale.Y*math.min(1,11/math.max(1,extent.Y)),scale.Z*d.h/(2*extent.Z)))
      sys:GetComponentBounds(patch,center,extent,{})
      local at=patch:K2_GetComponentLocation()
      put(patch,at.X+d.x-center.X,at.Y+d.mid-center.Y,at.Z+d.z+d.h/2-center.Z)
     end
    end
    if d.travel then a.Trigger:SetBoxExtent(V(d.l*.5,25,d.h*.5),true)end
    r.mounted=true
   end
   local angle,dx,dy,blocked,roll=0,0,0,false,0
   if d.travel then
    -- Read the game's own two-stage sideways motion every frame, even on
    -- a reversal. Only the distances change for wider or curved apertures.
    local v=panel.RelativeLocation
    dx=v.X/96*d.travel
    dy=v.Y/15*d.plug
    blocked=-dx<d.l*.62
   elseif d.kind==7 then
    angle=-d.s*panel.RelativeRotation.Yaw
    local intact=a.State<2
    blocked=intact and math.abs(angle)<59
    if r.leaf and r.intact~=intact then
     r.leaf:SetVisibility(intact,false);r.intact=intact
    end
   else
    -- Original selector controls the pitch from -50 to +29 degrees.
    -- Turn the axis to the side of this hold. Its own surface is the
    -- collision, including while stationary or reversing mid-stroke.
    roll=d.s*(panel.RelativeRotation.Pitch+50)
   end
   if r.stop and r.blocked~=blocked then
    r.stop:SetCollisionEnabled(blocked and 3 or 0);r.blocked=blocked
   end
   if r.leaf and (r.dx~=dx or r.dy~=dy or r.angle~=angle or r.roll~=roll)then
    put(r.leaf,d.pivot[1]+dx,d.pivot[2]+dy,d.pivot[3])
    r.leaf:K2_SetWorldRotation(R(0,angle,roll),false,{},true)
    r.dx,r.dy,r.angle,r.roll=dx,dy,angle,roll
   end
   if panel:GetCollisionEnabled()~=0 then panel:SetCollisionEnabled(0)end
  end
 end
 for _,k in ipairs(A.blocked)do if k:GetCollisionEnabled()~=0 then k:SetCollisionEnabled(0)end end
 if A.gear and A.meshes and A.meshes.Gear then
  -- The native gear stays visible during retraction. HiddenInGame is
  -- set on the old mesh only, leaving its visibility flag under game control.
  local show=A.gear.bVisible
  if A.gearShown~=show then A.meshes.Gear:SetVisibility(show,false);A.gearShown=show end
 end
end
