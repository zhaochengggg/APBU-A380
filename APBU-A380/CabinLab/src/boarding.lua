-- A single opt-in control on SM_GatePodium. The desk is repositioned
-- between terminals. Keep both the mesh and aim in its local frame.
local Boarding={}
do
 local x,y,z=-21,-36,104.5
 local w,d,slope=16,5.6,.52
 local function dot(a,b)return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
 local function relative(desk,pos)
  local v=desk:K2_GetComponentLocation()
  local delta=V(pos.X-v.X,pos.Y-v.Y,pos.Z-v.Z)
  return dot(delta,desk:GetForwardVector())-x,dot(delta,desk:GetRightVector())-y,delta.Z-z
 end
 function Boarding.hit(desk,eye,ray)
  local a,b,h=relative(desk,eye)
  local u,v=dot(ray,desk:GetForwardVector()),dot(ray,desk:GetRightVector())
  local den=u*slope-ray.Z
  if den<=.01 then return false end
  local t=(h-a*slope)/den
  return t>0 and t<165 and math.abs(a+t*u)<=d and math.abs(b+t*v)<=w
 end
 local function close(c)
  local desk=planeState.podium
  if not valid(desk) or c.bLost or valid(c.Seat) or valid(c.Held)then return false end
  local a,b,h=relative(desk,loc(c))
  return a<0 and a*a+b*b+h*h<170*170
 end
 local function open(g)
  local s=g.s
  return s.Phase==1 and s.bGateOpen and s.bCheckingPassports and s.SeatsTaken<#plan.seats
 end
 function Boarding.press(g,c,t)
  if not open(g) or not close(c) or t<(g.gateLock or 0) then return end
  g.gateLock=t+.35
  g.autoGate=not g.autoGate
  out('BOARD_SWITCH',name(c),g.autoGate,g.s.SeatsTaken)
 end

 local dark={R=.013,G=.026,B=.04,A=1}
 local white={R=.97,G=.99,B=1,A=1}
 local function mount(desk)
  local mesh=desk:GetOwner():AddComponentByClass(
   StaticFindObject('/Script/ProceduralMeshComponent.ProceduralMeshComponent'),
   false,km:MakeTransform(V(0,0,0),R(),V(1,1,1)),false)
  mesh:SetCollisionEnabled(0)
  assert(mesh:K2_AttachToComponent(desk,FName('None'),2,2,2,false))
  mesh:K2_SetRelativeLocationAndRotation(V(x,y,z),R(),false,{},true)
  local pts,uv,idx={},{},{}
  local corners={{d,-w,0,0},{d,w,1,0},{-d,w,1,1},{-d,-w,0,1}}
  for i,a in ipairs(corners)do
   pts[i],pts[i+4]=V(a[1],a[2],a[1]*slope),V(a[1],a[2],-6)
   uv[i],uv[i+4]={X=a[3],Y=a[4]},{X=.005,Y=.005}
  end
  local function face(a,b,c,e)
   for _,j in ipairs({a,b,c,a,c,e,c,b,a,e,c,a})do idx[#idx+1]=j end
  end
  face(0,1,2,3)
  for i=0,3 do
   local j=(i+1)%4
   for _,k in ipairs({i,j,j+4,i+4})do
    pts[#pts+1]=pts[k+1];uv[#uv+1]={X=.005,Y=.005}
   end
   face(#pts-4,#pts-3,#pts-2,#pts-1)
  end
  mesh:CreateMeshSection(0,pts,idx,{},uv,{},{},false)
  local rl=StaticFindObject('/Script/Engine.Default__KismetRenderingLibrary')
  local rt=rl:CreateRenderTarget2D(mesh,512,216,2,dark,false,false)
  local mat=mesh:CreateDynamicMaterialInstance(0,planeState.displayMaterial,FName('None'))
  mat:SetTextureParameterValue(FName('SlateUI'),rt)
  return {mesh=mesh,rl=rl,rt=rt,font=LoadAsset('/Engine/EngineFonts/Roboto.Roboto')}
 end
 local function paint(c,font,active,focus)
  local col=active and {R=.58,G=.115,B=.018,A=1} or {R=.008,G=.23,B=.14,A=1}
  c:K2_DrawLine({X=14,Y=108},{X=498,Y=108},188,focus and white or dark)
  c:K2_DrawLine({X=24,Y=108},{X=488,Y=108},168,col)
  c:K2_DrawLine({X=50,Y=108},{X=132,Y=108},92,white)
  Instruments.label(c,font,91,108,66,'E',4,dark)
  Instruments.label(c,font,306,108,300,active and '停止放行' or '全部放行',4,white)
 end
 local function draw(g,show,focus)
  local k=g.gateKey
  if not show then
   if k and k.visible then k.mesh:SetVisibility(false,false);k.visible=false end
   return
  end
  if not planeState.displayMaterial then return end
  if not k or not valid(k.mesh) then k=mount(planeState.podium);g.gateKey=k end
  if not k.visible then k.mesh:SetVisibility(true,false);k.visible=true end
  if k.active==g.autoGate and k.focus==focus then return end
  local cv,sz,ctx={},{},{}
  k.rl:BeginDrawCanvasToRenderTarget(k.mesh,k.rt,cv,sz,ctx)
  local ok,why=pcall(paint,cv.Canvas,k.font,g.autoGate,focus)
  k.rl:EndDrawCanvasToRenderTarget(k.mesh,ctx)
  if not ok then error(why)end
  k.active,k.focus=g.autoGate,focus
 end
 local function step(g,t,m,pad)
  local host=not m or m.host
  if host then
   g.gateOpen=open(g)
   if not g.gateOpen then g.autoGate=false end
  elseif t>=(g.gateRead or 0)then
   g.gateRead=t+.08
   local msg=pad.Detail:ToString()
   g.gateOpen=msg=='manual' or msg=='auto'
   g.autoGate=msg=='auto'
  end
  local show=g.gateOpen and g.s.Phase==1 and valid(planeState.podium)
  local focus=false
  if show and close(g.c) and handsFree(g.c,g.pc)then
   local view=g.pc.PlayerCameraManager
   focus=valid(view) and Boarding.hit(planeState.podium,view:GetCameraLocation(),km:GetForwardVector(view:GetCameraRotation()))
   local _,tap=button(g.pc,'E')
   if tap and focus and t>=(g.nextGatePress or 0) then
    g.nextGatePress=t+.35
    if host then Boarding.press(g,g.c,t)else m:sendBoarding()end
   end
  end
  if host then
   if pad then
    local state=g.gateOpen and (g.autoGate and 'auto' or 'manual') or 'closed'
    if g.gateSent~=state then pad.Detail=state;pad:ForceNetUpdate();g.gateSent=state end
   end
   local a=g.autoGate and g.s.GatePax
   if valid(a) and a.GateStage==2 then
    if g.pendingPax~=name(a)then
     g.pendingPax=name(a);g.decisionAt=t+.15
    elseif t>=g.decisionAt then
     acceptNext();g.decisionAt=t+1
    end
   else g.pendingPax=nil end
  end
  draw(g,show,focus)
 end
 function Boarding.update(g,t,m,pad)
  if g.gateFailed then return end
  if g.s.Phase~=1 and not g.gateOpen and not g.autoGate then return end
  local ok,why=pcall(step,g,t,m,pad)
  if not ok then
   g.gateFailed=true;g.autoGate=false
   out('BOARD_ERROR',why)
  end
 end
end
