-- One LD3 per bed. Both peers derive the second drawbar from the stock
-- replicated tug and front trailer headings. No extra vehicle or driver.
local Trailer={}
do
 local none=FName('None')
 local function dot(a,b)return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
 -- First contact with a rotated box, measured from the crew's eye.
 function Trailer.hit(c,m,half,height,held)
  local eye=c.Cam:K2_GetComponentLocation()
  local ray=km:GetForwardVector(c:GetControlRotation())
  local p=m:K2_GetComponentLocation()
  local d=V(eye.X-p.X,eye.Y-p.Y,eye.Z-p.Z-height)
  local near,far=0,215
  for i,v in ipairs({m:GetForwardVector(),m:GetRightVector(),m:GetUpVector()})do
   local a,k,w=dot(d,v),dot(ray,v),half[i]
   if math.abs(k)<.0001 then
    if math.abs(a)>w then return end
   else
    local u,l=(-w-a)/k,(w-a)/k
    near=math.max(near,math.min(u,l));far=math.min(far,math.max(u,l))
    if near>far then return end
   end
  end
  local stop=math.max(0,near-3)
  local to=V(eye.X+ray.X*stop,eye.Y+ray.Y*stop,eye.Z+ray.Z*stop)
  local clear={R=0,G=0,B=0,A=0}
  if sys:LineTraceSingle(c,eye,to,0,false,{c,m:GetOwner(),held},0,{},true,clear,clear,0)then return end
  return near
 end
 local function fit(st,tug)
  local cls=StaticFindObject('/Script/Engine.StaticMeshComponent')
  for _,m in ipairs(tug:K2_GetComponentsByClass(cls))do
   if not valid(m)then m=m:get()end
   if name(m.StaticMesh)=='SM_BaggageCart'then
    local scale=V(1,1.55,1)
    m:SetRelativeScale3D(scale)
    local rear=component(tug,'StaticMeshComponent',-681,0,0)
    rear:SetStaticMesh(m.StaticMesh)
    for i=0,m:GetNumMaterials()-1 do rear:SetMaterial(i,m:GetMaterial(i))end
    rear:SetRelativeScale3D(scale)
    rear:SetCollisionProfileName(FName('BlockAllDynamic'),true)
    rear:SetCollisionEnabled(3)
    st.train={tug=tug,m,rear}
    return
   end
  end
 end
 function Trailer.update(st,t)
  local train=st.train
  if not train or not valid(train.tug) or not valid(train[1]) or not valid(train[2])then
   if t<(st.retryTow or 0)then return end
   st.retryTow=t+1
   st.train=nil
   local tug=station(32,0)
   if tug then fit(st,tug)end
   train=st.train
   if not train or not valid(train.tug)then return end
  end
  local front=train[1]
  local yaw=front:K2_GetComponentRotation().Yaw
  local turn=(yaw-train.tug:K2_GetActorRotation().Yaw+180)%360-180
  local angle=yaw+math.max(-40,math.min(40,turn))
  local v,f=front:K2_GetComponentLocation(),front:GetForwardVector()
  local r=math.rad(angle)
  local p=V(v.X-110*f.X-216*math.cos(r),v.Y-110*f.Y-216*math.sin(r),v.Z)
  if train.x~=p.X or train.y~=p.Y or train.z~=p.Z or train.angle~=angle then
   train[2]:K2_SetWorldLocationAndRotation(p,R(0,angle),false,{},true)
   train.x,train.y,train.z,train.angle=p.X,p.Y,p.Z,angle
  end
 end
 function Trailer.target(st,c,a)
  local train=st.train
  if not train or not valid(train.tug)then return end
  local best,near=nil,math.huge
  for i,m in ipairs(train)do
   local d=Trailer.hit(c,m,{119,106,42},66,a)
   if d and d<near then best,near=i,d end
  end
  return best
 end
 local function occupied(st,b,i)
  for _,other in pairs(st.boxes)do
   if other~=b and other.deck==i then return true end
  end
  local m=st.train[i]
  local v=m:K2_GetComponentLocation()
  for _,a in ipairs(FindAllOf('TJItem')or{})do
   if name(a)~=b.key and not st.inside[name(a)] and shown(a) and not valid(a.Holder)then
    local p=loc(a)
    local d=V(p.X-v.X,p.Y-v.Y,p.Z-v.Z)
    if d.Z>38 and d.Z<178 and math.abs(dot(d,m:GetForwardVector()))<108
      and math.abs(dot(d,m:GetRightVector()))<99 then return true end
   end
  end
 end
 -- Printed on both side rails. The text and highlight are local to the
 -- viewer. No replicated toasts, collision, or additional input bindings.
 local ink={R=.008,G=.023,B=.049,A=1}
 local white={R=1,G=1,B=1,A=1}
 local active={R=.02,G=.36,B=.23,A=1}
 local busy={R=.55,G=.15,B=.015,A=1}
 local idle={R=.02,G=.12,B=.22,A=1}
 local function sign(train,i)
  local mesh=train.tug:AddComponentByClass(
   StaticFindObject('/Script/ProceduralMeshComponent.ProceduralMeshComponent'),
   false,km:MakeTransform(V(0,0,0),R(),V(1,1,1)),false)
  mesh:SetCollisionEnabled(0)
  assert(mesh:K2_AttachToComponent(train[i],none,2,2,2,false))
  mesh:SetWorldScale3D(V(1,1,1))
  local pts,uv={},{}
  for _,v in ipairs({{-1,1,0,0},{1,1,1,0},{1,-1,1,1},{-1,-1,0,1}})do
   pts[#pts+1]=V(v[1]*69,103,65+v[2]*13)
   uv[#uv+1]={X=v[3],Y=v[4]}
  end
  local tri={0,1,2,0,2,3,2,1,0,3,2,0}
  mesh:CreateMeshSection(0,pts,tri,{},uv,{},{},false)
  local rl=StaticFindObject('/Script/Engine.Default__KismetRenderingLibrary')
  local rt=rl:CreateRenderTarget2D(mesh,768,144,2,ink,false,false)
  local mat=mesh:CreateDynamicMaterialInstance(0,planeState.displayMaterial,none)
  mat:SetTextureParameterValue(FName('SlateUI'),rt)
  return {mesh=mesh,rl=rl,rt=rt,font=LoadAsset('/Engine/EngineFonts/Roboto.Roboto')}
 end
 local function draw(k,i,text,color)
  if k.text==text and k.color==color then return end
  local canvas,size,ctx={},{},{}
  k.rl:BeginDrawCanvasToRenderTarget(k.mesh,k.rt,canvas,size,ctx)
  local cv=canvas.Canvas
  cv:K2_DrawLine({X=0,Y=72},{X=768,Y=72},144,ink)
  cv:K2_DrawLine({X=10,Y=72},{X=178,Y=72},124,color)
  Instruments.label(cv,k.font,94,72,143,i==1 and '前斗' or '后斗',5,white)
  Instruments.label(cv,k.font,473,72,492,text,4.1,white)
  k.rl:EndDrawCanvasToRenderTarget(k.mesh,ctx)
  k.text,k.color=text,color
 end
 function Trailer.hints(g,st,t)
  local tr=st.train
  if not tr or not valid(tr.tug) or not planeState.displayMaterial or t<(tr.refresh or 0)then return end
  tr.refresh=t+.12
  local q,v=loc(g.c),loc(tr.tug)
  if (q.X-v.X)^2+(q.Y-v.Y)^2>1600^2 then return end
  local held=st.boxes[name(g.c.Held)]
  local focus=held and Trailer.target(st,g.c,held.a)
  tr.signs=tr.signs or {}
  for i=1,2 do
   if not tr.signs[i]then tr.signs[i]=sign(tr,i)end
   local k,p=tr.signs[i],tr[i]:K2_GetComponentLocation()
   local side=dot(V(q.X-p.X,q.Y-p.Y,0),tr[i]:GetRightVector())>=0 and 0 or 180
   if k.side~=side then
    k.mesh:K2_SetRelativeLocationAndRotation(V(0,0,0),R(0,side),false,{},true)
    k.side=side
   end
   local box
   for _,b in pairs(st.boxes)do if b.deck==i then box=b;break end end
   local text,color='空位  ·  可放航空箱',idle
   if box then
    text,color=held and '已固定航空箱' or '左键  取下航空箱',busy
   elseif held then
    if occupied(st,held,i)then text,color='请先移开货物',busy
    else text,color='左键 / Q  固定航空箱',focus==i and active or idle end
   end
   draw(k,i,text,color)
  end
 end
 local function publish(b)
  b.link.Detail='ULD/'..b.id..'/C'..(b.deck or '')
  b.link:ForceNetUpdate();b.a:ForceNetUpdate()
 end
 function Trailer.release(b,host)
  if not b.deck then return end
  local a=b.a
  b.deck=nil
  if not valid(a) or not valid(a.Mesh)then return end
  if name(a:GetAttachParentActor())==b.tug then a:K2_DetachFromActor(1,1,1)end
  if not valid(a.Holder) and a.CargoTie.Cells==0 and not valid(a.StowCart)then
   a.Mesh:SetCollisionEnabled(b.collision)
   a.Mesh:SetSimulatePhysics(b.physics)
  end
  if host and valid(b.link)then publish(b)end
 end
 function Trailer.mount(st,b,i,host)
  local train=st.train
  if not train or not valid(train[i]) or not valid(train.tug)then return end
  local a,m=b.a,b.a.Mesh
  if valid(a.Holder) or valid(a.StowCart) or a.CargoTie.Cells~=0 then return end
  if host and occupied(st,b,i)then return end
  b.collision=m:GetCollisionEnabled();b.physics=m:IsSimulatingPhysics(none)
  m:SetSimulatePhysics(false);m:SetCollisionEnabled(1)
  -- Use the replicated root. Runtime-only mesh components have no stable
  -- network address. Position the case relative to its own bed below.
  if not a:K2_AttachToComponent(train.tug.RootComponent,none,2,2,1,false)then
   m:SetCollisionEnabled(b.collision);m:SetSimulatePhysics(b.physics);return
  end
  b.deck=i;b.tug=name(train.tug)
  if host then publish(b);out('CASE_DOCK',b.id,i)end
  return true
 end
 function Trailer.follow(st,b,host)
  if not b.deck then return end
  local train=st.train
  local m=train and train[b.deck]
  if not valid(m) or valid(b.a.Holder) or name(b.a:GetAttachParentActor())~=b.tug then
   Trailer.release(b,host);return
  end
  local p=m:K2_GetComponentLocation()
  b.a.Mesh:K2_SetWorldLocationAndRotation(V(p.X,p.Y,p.Z+107),m:K2_GetComponentRotation(),false,{},true)
 end
end
