-- LD3 / AKE. Hi Fly's A380 drawing gives a 200.7 cm crown, 153.4 cm
-- base, 156.2 cm depth and 162.6 cm height. Scale to the 160 cm bay.
local ULD={scale=V(1.18,1.52,1.23)}
do
 local none=FName('None')
 local function rgb(r,g,b)return {R=r,G=g,B=b,A=1}end
 local silver,edge,shadow=rgb(.55,.6,.62),rgb(.78,.82,.81),rgb(.14,.18,.21)
 local ink,navy,white,orange=rgb(.009,.018,.028),rgb(.012,.067,.127),rgb(.95,.96,.92),rgb(1,.39,.015)
 local labels={}
 local function label(g,n,cap)
  if valid(labels[n])then return labels[n]end
  local rl=StaticFindObject('/Script/Engine.Default__KismetRenderingLibrary')
  local rt=rl:CreateRenderTarget2D(g.p,512,512,2,navy,false,false)
  if not valid(rt)then return end
  local font=LoadAsset('/Engine/EngineFonts/Roboto.Roboto')
  local canvas,sz,ctx={},{},{}
  rl:BeginDrawCanvasToRenderTarget(g.p,rt,canvas,sz,ctx)
  local cv=canvas.Canvas
  local function bar(x,y,u,v,w,col)cv:K2_DrawLine({X=x,Y=y},{X=u,Y=v},w,col)end
  local function text(x,y,w,s,size,col)Instruments.label(cv,font,x,y,w,s,size,col)end
  -- Stitched door, load placard, webbing with two cam buckles.
  for x=0,512,8 do
   local a=.94+.065*math.cos(x*.102)+.045*math.cos(x*.267)
   bar(x,0,x,512,9,rgb(.009*a,.058*a,.12*a))
  end
  for _,y in ipairs({16,496})do bar(0,y,512,y,6,ink)end
  for _,x in ipairs({54,458})do
   bar(x,0,x,512,30,ink);bar(x,0,x,512,17,shadow)
   for y=4,512,14 do bar(x-6,y,x-6,y+6,2,silver)end
   bar(x-21,403,x+21,403,60,edge);bar(x-16,403,x+16,403,43,ink)
   bar(x-13,399,x+13,399,15,silver);bar(x,425,x,459,12,orange)
  end
  bar(90,78,422,78,80,white)
  text(256,78,304,'AKE   03800   TJ',4.3,ink)
  bar(90,131,422,131,8,orange)
  text(256,188,285,'LD3    /    航空箱',3.1,white)
  text(256,269,304,n..' / '..cap,7.5,n==cap and orange or white)
  for i=1,cap do local x=100+(i-1)*40;bar(x,335,x+33,335,19,i<=n and orange or ink)end
  text(256,390,310,'持包 Q 装入  ·  空手 E 取出',2.8,white)
  bar(100,451,412,451,38,white)
  for j=1,31 do local x=104+j*5;bar(x,438,x,464,1+j%4,ink)end
  text(336,451,128,'A380   2×2',2.3,ink)
  rl:EndDrawCanvasToRenderTarget(g.p,ctx)
  labels[n]=rt
  return rt
 end

 -- Extrude the five-sided contour. Only the original item participates
 -- in grabbing, physics and the stock bounding-box cargo solver.
 local function build(b)
  local mesh=b.a:AddComponentByClass(StaticFindObject('/Script/ProceduralMeshComponent.ProceduralMeshComponent'),
   false,km:MakeTransform(V(0,0,0),R(),V(1,1,1)),false)
  b.skin=mesh
  mesh:SetCollisionEnabled(0)
  assert(mesh:K2_AttachToComponent(b.a.Mesh,none,2,2,2,false))
  mesh:SetWorldScale3D(V(1,1,1))
  local points,tri,norm,uv={},{},{},{}
  local function quad(a,d,e,f)
   local i=#points
   local x,y,z=d[1]-a[1],d[2]-a[2],d[3]-a[3]
   local u,v,w=f[1]-a[1],f[2]-a[2],f[3]-a[3]
   local nx,ny,nz=y*w-z*v,z*u-x*w,x*v-y*u
   local l=math.sqrt(nx*nx+ny*ny+nz*nz)
   for j,p in ipairs({a,d,e,f})do
    points[#points+1]=V(p[1],p[2],p[3])
    norm[#norm+1]=V(nx/l,ny/l,nz/l)
    uv[#uv+1]={X=(j==2 or j==3)and 1 or 0,Y=j>2 and 1 or 0}
   end
   for _,k in ipairs({0,1,2,0,2,3,0,2,1,0,3,2})do tri[#tri+1]=i+k end
  end
  local function rail(x,y,z,l,w,h)
   local a,d=x-l/2,x+l/2
   local u,v=y-w/2,y+w/2
   local r,s=z-h/2,z+h/2
   quad({a,u,r},{a,u,s},{a,v,s},{a,v,r})
   quad({d,u,r},{d,v,r},{d,v,s},{d,u,s})
   quad({a,u,r},{d,u,r},{d,u,s},{a,u,s})
   quad({a,v,r},{a,v,s},{d,v,s},{d,v,r})
   quad({a,u,s},{d,u,s},{d,v,s},{a,v,s})
   quad({a,u,r},{a,v,r},{d,v,r},{d,u,r})
  end
  local base=LoadAsset('/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial')
  local function finish(col)
   local i=mesh:GetNumSections()
   mesh:CreateMeshSection(i,points,tri,norm,uv,{},{},false)
   points,tri,norm,uv={},{},{},{}
   if col then
    local mat=mesh:CreateDynamicMaterialInstance(i,base,none)
    mat:SetVectorParameterValue(FName('Color'),col)
   else b.mat=mesh:CreateDynamicMaterialInstance(i,planeState.displayMaterial,none)end
  end
  -- Outboard shoulder extends 36 cm beyond the slim pallet.
  local contour={{-74,-58},{39,-58},{74,-17},{74,59},{-74,59}}
  for i,a in ipairs(contour)do
   local d=contour[i%5+1]
   quad({-57,a[1],a[2]},{-57,d[1],d[2]},{57,d[1],d[2]},{57,a[1],a[2]})
  end
  for _,x in ipairs({-57,57})do
   quad({x,-74,59},{x,74,59},{x,74,-17},{x,-74,-17})
   quad({x,-74,-17},{x,74,-17},{x,39,-58},{x,-74,-58})
  end
  finish(silver)
  rail(0,-17.8,-60,118,116,3)
  rail(0,0,60,118,152,3)
  for _,x in ipairs({-57,57})do
   rail(x,-74,0,4,4,120);rail(x,74,21,4,4,78);rail(x,38,0,4,4,120)
   quad({x*1.035,36,-58},{x*1.035,41,-58},{x*1.035,76,-17},{x*1.035,71,-17})
   rail(x,56,52,3,32,3)
  end
  for _,x in ipairs({-38,-19,0,19,38})do
   rail(x,-74,1,2,1.8,114);rail(x,74,21,2,1.8,72);rail(x,0,61.5,2,142,.65)
  end
  finish(edge)
  rail(0,-17.8,-57.5,118,116,2)
  for _,y in ipairs({-72,72})do rail(0,y,61.5,114,2,.7)end
  rail(0,74,-16,117,3,3)
  for _,x in ipairs({-57,57})do
   rail(x,-18,1,2,108,112)
   for _,y in ipairs({-70,34})do rail(x,y,-53,4,7,6)end
   rail(x,56,35,3,24,16)
  end
  finish(shadow)
  for _,x in ipairs({-58,58})do
   rail(x,56,35,2,20,11);rail(x,56,-8,2,32,3)
  end
  finish(orange)
  for _,side in ipairs({-1,1})do
   local x=-58.4*side
   local l,r=-18-51*side,-18+51*side
   quad({x,l,55},{x,r,55},{x,r,-53},{x,l,-53})
  end
  finish()
  caseSkins[b.key]=mesh
  b.a.Mesh:SetHiddenInGame(true,false)
 end
 function ULD.paint(g,b,cap)
  local n=#b.members
  if b.painted==n or not planeState.displayMaterial then return end
  local ok,err=pcall(function()
   local rt=label(g,n,cap)
   if not rt then return end
   if not valid(b.skin)then build(b)end
   b.mat:SetTextureParameterValue(FName('SlateUI'),rt)
   b.painted=n
  end)
  if not ok then b.painted=n;out('CASE_PAINT_ERROR',err)end
 end
 -- Only the carrier sees a compact foreground model. Keep the full
 -- physical dimensions for fitting and the full silhouette for peers.
 function ULD.carry(g,b)
  if not valid(b.skin)then return end
  local held=name(g.c.Held)==name(b.a)
  if not b.a.Mesh.bHiddenInGame then b.a.Mesh:SetHiddenInGame(true,false)end
  if held==b.firstPerson then return end
  b.firstPerson=held
  local s=held and .46 or 1
  b.skin:SetWorldScale3D(V(s,s,s))
 end
 function ULD.clear(b)
  caseSkins[b.key]=nil
  if valid(b.skin)then b.skin:SetVisibility(false,false);b.skin:ClearAllMeshSections()end
  if valid(b.a) and valid(b.a.Mesh)then b.a.Mesh:SetHiddenInGame(false,false)end
 end
end
