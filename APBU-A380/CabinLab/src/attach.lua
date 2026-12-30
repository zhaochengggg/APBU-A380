local function model(p,holdLayout)
 local km=StaticFindObject('/Script/Engine.Default__KismetMathLibrary')
 local cl=StaticFindObject('/Script/ProceduralMeshComponent.ProceduralMeshComponent')
 local tr=km:MakeTransform(V(0,0,0),R(),V(1,1,1))
 local base=LoadAsset('/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial')
 local sl=StaticFindObject('/Script/Engine.Default__KismetSystemLibrary')
 local lib=StaticFindObject('/Script/ProceduralMeshComponent.Default__KismetProceduralMeshLibrary')
 local meshes,materials={},{}
 local total=0
 customAirframe(function(part,key,r,g,b,d)
  local o=meshes[part]
  if not o then
   o=p:AddComponentByClass(cl,false,tr,false)
   o:SetCollisionEnabled(0)
   meshes[part]=o
  end
  local positions,indices,normals={},{},{}
  for i=1,#d,12 do
   local a=V(d[i],d[i+1],d[i+2]);local b1=V(d[i+3],d[i+4],d[i+5]);local c=V(d[i+6],d[i+7],d[i+8])
   local n=V(d[i+9],d[i+10],d[i+11]);local m=V(-n.X,-n.Y,-n.Z)
   local j=#positions
   positions[j+1],positions[j+2],positions[j+3]=a,c,b1
   positions[j+4],positions[j+5],positions[j+6]=a,b1,c
   for k=1,6 do normals[j+k]=k<=3 and n or m;indices[j+k]=j+k-1 end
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
 for _,r in ipairs(A.doors)do
  local o=assert(meshes['Leaf'..r.d.id])
  put(o,table.unpack(r.d.pivot));r.leaf=o
 end
 for k,o in pairs(meshes)do
  local a,b={},{};sl:GetComponentBounds(o,a,b,{})
  out('PART',k,o:GetNumSections(),vec(a),vec(b))
  if k:find('^Tie') or k:find('^Shelf')then o:SetVisibility(false,false)end
 end
 out('TRIANGLES',total)
 A.meshes=meshes
 return meshes
end
local function syncDoors(t)
 local A=planeState
 local dt=math.min(.15,math.max(0,t-(A.last or t)))
 A.last=t
 for _,r in ipairs(A.doors)do
  local d,a=r.d,r.station
  local opened=r.open or valid(a) and a.State~=0
  local dest=opened and 98 or 0
  local ang=r.ang==nil and dest or math.min(r.ang+dt*105,math.max(dest,r.ang-dt*105))
  if r.ang~=ang then
   r.ang=ang;r.leaf:K2_SetWorldRotation(R(0,-d.s*ang,0),false,{},true)
   if d.clearance then
    local k=math.sin(math.min(90,ang)*math.pi/180)
    put(r.leaf,d.pivot[1]+d.clearance*k,d.pivot[2]+d.s*12*k,d.pivot[3])
   end
   if r.stop then r.stop:SetCollisionEnabled(ang>59 and 0 or 3)end
   if ang==dest then out('PANEL',d.id,d.kind,dest,vec(r.leaf:K2_GetComponentLocation()))end
  end
  if valid(a)and valid(a.Part) and a.Part:GetCollisionEnabled()~=0 then a.Part:SetCollisionEnabled(0)end
 end
 for _,k in ipairs(A.blocked)do if k:GetCollisionEnabled()~=0 then k:SetCollisionEnabled(0)end end
 if A.gear and A.meshes.Gear then
  local show=A.p.F.bGear
  if A.gearShown~=show then A.meshes.Gear:SetVisibility(show,false);A.gearShown=show end
 end
end
