-- Mesh space here is metres. WorldRoot already carries the stock inverse
-- attitude, origin shifts and 100 cm per flight metre translation.
do
 local A=Awake
 local pi,sin,cos,abs,sqrt=math.pi,math.sin,math.cos,math.abs,math.sqrt
 local tau=2*pi
 local function group(w,parent,mesh)
  local kind=mesh and '/Script/ProceduralMeshComponent.ProceduralMeshComponent' or '/Script/Engine.SceneComponent'
  local cl=StaticFindObject(kind)
  local o=w:AddComponentByClass(cl,false,km:MakeTransform(V(0,0,0),R(),V(1,1,1)),false)
  assert(valid(o),'Awake component')
  if mesh then o:SetCollisionEnabled(0);o:SetCastShadow(false) end
  assert(o:K2_AttachToComponent(parent,FName('None'),0,0,0,false),'WorldRoot attachment')
  return o
 end
 local function pose(o,x,y,z,p,yaw,roll)
  o:K2_SetRelativeLocationAndRotation(V(x,y,z),R(p,yaw,roll),false,{},true)
 end
 A.addSurface=function(v)return group(v.w,v.root,true)end
 local function scale(o,x,y,z)o:SetRelativeScale3D(V(x,y,z))end
 local palette={
  shale={.122,.12,.162},iron={.16,.108,.103},char={.018,.011,.022},
  vein={1,.32,.084,.63},
  rimBlue={.075,.24,.52,1.2},rimIce={.18,.51,.74,1.7},pearl={.73,.91,1,2.35},
  bronze={.31,.147,.073,1},sand={.95,.71,.37,1.4},
  eclipse={.027,.063,.194,1},dusk={.096,.137,.35,1},
  indigo={.22,.28,.51,1.5},lilac={.33,.47,.71,2.25},
  opal={.48,.76,.89,3.1},ivory={.91,.85,.68,5.35}
 }
 local random=A.random
 local function builder(v,parent)
  local o=group(v.w,parent,true)
  local bins,order={},{}
  local function tri(key,a,b,c)
   local m=bins[key]
   if not m then
    m={p={},i={},n={}};bins[key]=m;order[#order+1]=key
   end
   local ux,uy,uz=b.X-a.X,b.Y-a.Y,b.Z-a.Z
   local vx,vy,vz=c.X-a.X,c.Y-a.Y,c.Z-a.Z
   local x,y,z=uy*vz-uz*vy,uz*vx-ux*vz,ux*vy-uy*vx
   local l=sqrt(x*x+y*y+z*z)
   if l<.000001 then return end
   local n=V(x/l,y/l,z/l)
   local k=#m.p
   m.p[k+1],m.p[k+2],m.p[k+3]=a,b,c
   m.n[k+1],m.n[k+2],m.n[k+3]=n,n,n
   -- Include the reverse winding for fly-through, interior and underside views.
   local j=#m.i
   m.i[j+1],m.i[j+2],m.i[j+3],m.i[j+4],m.i[j+5],m.i[j+6]=k,k+2,k+1,k,k+1,k+2
  end
  local function quad(k,a,b,c,d)tri(k,a,b,c);tri(k,a,c,d)end
  local function finish()
   for _,k in ipairs(order)do
    local m=bins[k]
    local ix=o:GetNumSections()
    o:CreateMeshSection(ix,m.p,m.i,m.n,{},{},{},false)
    local mat=v.mat[k]
    if not mat then
     local p=assert(palette[k],k)
     local glowing=p[4] and valid(v.emissive)
     mat=o:CreateDynamicMaterialInstance(ix,glowing and v.emissive or v.basic,FName('None'))
     local u=p[4] or 1
     local tint={R=u*p[1],G=u*p[2],B=u*p[3],A=1}
     if glowing then
      local rt=v.rl:CreateRenderTarget2D(o,8,8,6,tint,false,false)
      v.rl:ClearRenderTarget2D(o,rt,tint)
      mat:SetTextureParameterValue(FName('SlateUI'),rt)
      v.lights[k]=rt
     else mat:SetVectorParameterValue(FName('Color'),tint)end
     v.mat[k]=mat
    else o:SetMaterial(ix,mat)end
    v.triangles=v.triangles+#m.p/3
   end
   return o
  end
  return tri,quad,finish
 end
 -- The authoring step bakes the grain, lighting and relief of each solid.
 -- Decode the sleepers and any replacement at route selection.
 -- No asset extraction, file I/O or texture updates during the chase.
 local function skin(v,o,kind)
  if valid(v.skins[kind])then o:SetMaterial(0,v.skins[kind]);return end
  -- A headless instance has no widgets or render target. It still needs
  -- the exact same geometry and simulation on both sides of the flight.
  if not valid(v.emissive)then return end
  local data=assert(awakeMaps[kind])
  local bytes={}
  local lut={}
  for i=0,255 do lut[string.format('%02x',i)]=i end
  for i=1,#data,2 do bytes[(i+1)//2]=lut[data:sub(i,i+1)]end
  local tex=v.rl:ImportBufferAsTexture2D(v.w,bytes)
  assert(valid(tex),'planet atlas import')
  local mat=o:CreateDynamicMaterialInstance(0,v.emissive,FName('None'))
  mat:SetTextureParameterValue(FName('SlateUI'),tex)
  local tint=kind=='visitors' and {R=1.46,G=1.74,B=1.95,A=1}
   or kind=='arch' and {R=1.12,G=1.45,B=1.52,A=1}
   or kind=='ash' and {R=1.21,G=1.89,B=2.03,A=1}
   or kind=='parent' and {R=.91,G=1.36,B=1.67,A=1} or {R=1.59,G=1.81,B=1.88,A=1}
  mat:SetVectorParameterValue(FName('TintColorAndOpacity'),tint)
  v.skins[kind]=mat
  v.maps[kind]=tex
 end
 -- Both visitors use the same local flight coordinate system and atlas loader.
 A.meshGroup,A.meshPose,A.meshScale,A.meshSkin=group,pose,scale,skin
 -- The fixed mesh and moving strip are both indexed. Duplicate just the
 -- back meridian, where the high and low ends of the UV map meet.
 local function shellPart(v,o,d,lower,create)
  local p,uv,indices,normals={},{},{},{}
  local function strip(first,last,back)
   for j=first,last do
    for i=0,d.n do
     local a=d.cols[i][j]
     local k=#p
     p[k+1]=V(a.X,a.Y,a.Z)
     normals[k+1]=V(a.X/1500,a.Y/1500,a.Z/1500)
     uv[k+1]={X=a.U,Y=(back and j==d.back) and 0 or a.V}
     if create and i>0 and j>first then
      local s=#indices
      local m=k-d.n-2
      indices[s+1],indices[s+2],indices[s+3]=m,k,m+1
      indices[s+4],indices[s+5],indices[s+6]=m,k-1,k
      indices[s+7],indices[s+8],indices[s+9]=m,m+1,k
      indices[s+10],indices[s+11],indices[s+12]=m,k,k-1
     end
    end
   end
  end
  if lower then strip(d.hinge,d.m,false)else strip(0,d.back,false);strip(d.back,d.hinge,true)end
  if create then
   o:CreateMeshSection(0,p,indices,normals,uv,{},{},false)
   v.triangles=v.triangles+#indices/6
  else o:UpdateMeshSection(0,p,normals,uv,{},{})end
 end
 local function skull(v,slot,kind)
  if slot.kind==kind and slot.open==A.gape(-1)then return end
  local d=A.shell(kind,A.gape(-1))
  shellPart(v,slot.cap,d,false,not slot.kind)
  shellPart(v,slot.chin,d,true,not slot.kind)
  skin(v,slot.cap,d.form.name)
  skin(v,slot.chin,d.form.name)
  slot.kind,slot.open=kind,d.gape
 end

 -- Full-depth oral cavity. The two rows of teeth move with the boundaries
 -- of the actual opening. Empty space in the mouth is visible from within.
 local function mouth(v,d)
  local o=v.mouth
  local create=v.bite~=d.form
  local points,uv,index,normals={},{},{},{}
  local function vertex(p,u,t)
   local i=#points
   points[i+1]=p;uv[i+1]={X=u,Y=t};normals[i+1]=V(1,0,0)
   return i
  end
  local function face(a,b,c)
   if not create then return end
   local j=#index
   index[j+1],index[j+2],index[j+3]=a,c,b
   index[j+4],index[j+5],index[j+6]=a,b,c
  end
  local function wall(a,b,c,e)face(a,b,c);face(a,c,e)end
  local blush=d.form.name=='ochre'
  local last
  for i=d.edge,d.n-d.edge do
   local col=d.cols[i]
   local y=col.y
   local section={}
   for side=0,1 do
    local lower=side==1
    local p=lower and col[d.m] or col[0]
    local strip={}
    for j,x in ipairs({p.X,p.X-43,p.X-132,A.deep,490})do
     local pos=V(x,y,A.palate(d,y,lower,x))
     local u=(blush and .834 or .5)+.158*y/d.form.width
     local t=({.012,.055,.148,.27,.33})[j]
     strip[j]=vertex(pos,u,blush and lower and 1-t or t)
     if last and j>1 then wall(last[side][j-1],strip[j-1],strip[j],last[side][j])end
    end
    section[side]=strip
   end
   if last then wall(last[0][5],section[0][5],section[1][5],last[1][5])end
   last=section
  end
  for side=0,1 do
   local lower=side==1
   local sign=lower and 1 or -1
   local count=A.fangs(d.form,lower)
   for i=0,count-1 do
    local y,half,length=A.tooth(d.form,i,lower)
    local light=(lower and .72 or .99)*(.84+.16*sin(16*i+1))*(1-.30*abs(y/d.form.width))
    local function enamel(a,r,h,u)
     local py=y+half*cos(a)*r
     local x=A.lip(d,py,lower)-65+sin(a)*43*r
     local z=A.palate(d,py,lower,x)+sign*length*d.gape*h
     return vertex(V(x,py,z),.008+.31*u,.076+.89*h)
    end
    local tip=enamel(0,0,1,.43*light)
    local root,mid
    for j=0,7 do
     local a=j*tau/7
     local lightness=light*(.235+.765*math.max(0,cos(a-.93)))
     local b=enamel(a,1,-.07,lightness)
     local w=enamel(a,.58,.42,lightness)
     if root then wall(b,w,mid,root);face(w,tip,mid)end
     root,mid=b,w
    end
   end
  end
  if create then
   o:CreateMeshSection(0,points,index,normals,uv,{},{},false)
   skin(v,o,'oral')
   v.bite=d.form
  else o:UpdateMeshSection(0,points,normals,uv,{},{})end
 end
 -- Tilted annuli of ice or dust. They have no solid mass.
 -- The broken gate further down the valley is separate and remains solid.
 local function rings(v,style)
  local _,quad,finish=builder(v,v.body)
  local function arc(a,r)
   local t=sin(a)
   local k=style==1 and .389 or style==2 and .443 or -.672
   return V(-t*r*sqrt(1-k*k),cos(a)*r,-k*t*r)
  end
  local colors=style==3 and {'bronze','sand','pearl'} or {'rimBlue','rimIce','pearl'}
  local bands=style==1 and {{1.22,.014,1},{1.29,.017,2},{1.34,.068,1},{1.434,.03,2},{1.49,.008,3},{1.56,.015,2},{1.69,.004,2}}
   or style==2 and {{1.26,.016,1},{1.30,.011,2},{1.43,.031,2},{1.5,.013,1},{1.55,.007,3},{1.62,.006,2},{1.77,.007,2},{1.81,.01,1}}
   or {{1.21,.043,1},{1.28,.105,2},{1.40,.026,3},{1.46,.092,1},{1.57,.012,2},{1.63,.034,2},{1.75,.009,1}}
  for _,band in ipairs(bands)do
   local function point(j,edge)
    local a=tau*j/184
    return arc(a,1500*(band[1]+band[2]*edge))
   end
   for j=0,183 do
    local shade=j>39 and j<78
    quad(colors[shade and 1 or band[3]],point(j,0),point(j,1),point(j+1,1),point(j+1,0))
   end
  end
  return finish()
 end

 -- One six-face chart for each possible angular slot. Radial rows on the
 -- two trapezoids keep the texture continuous with their matching sides.
 -- Use the exact planes tested by A.stone, including at the fractured ends.
 function A.stoneMesh(g)
  local p,idx,uv={},{},{}
  local charts={{0,0,128,128},{128,0,128,128},{256,0,64,128},
                {320,0,64,128},{0,128,128,64},{128,128,128,64}}
  for _,b in ipairs(g.stones)do
   local ox,oy=b.index%4*384,b.index//4*192
   for face,chart in ipairs(charts)do
    local fixed=face%2==1 and -1 or 1
    local rows=face<=4 and 6 or 1
    for j=0,rows do
     for i=0,1 do
      local u,w=i*2-1,j/rows*2-1
      local x,t,r
      if face<=2 then x,t,r=fixed,u,w
      elseif face<=4 then x,t,r=u,fixed,w
      else x,t,r=w,u,fixed end
      local h=b.lo+(b.hi-b.lo)*(.5+.5*r)
      local k=t*h*b.slope
      local n=#p
      p[n+1]=V(b.shift+x*b.thick,b.c*h-b.s*k,b.s*h+b.c*k)
      uv[n+1]={X=(ox+chart[1]+1.5+i*(chart[3]-3))/1536,
               Y=(oy+chart[2]+1.5+j/rows*(chart[4]-3))/1536}
      if i==1 and j>0 then
       local a,c,d,e=n-3,n-2,n,n-1
       local m=#idx
       idx[m+1],idx[m+2],idx[m+3],idx[m+4],idx[m+5],idx[m+6]=a,c,d,a,d,e
       idx[m+7],idx[m+8],idx[m+9],idx[m+10],idx[m+11],idx[m+12]=a,d,c,a,e,d
      end
     end
    end
   end
  end
  return p,idx,uv
 end
 local function halo(v,g)
  local p,idx,uv=A.stoneMesh(g)
  local arch=group(v.w,v.root,true)
  arch:CreateMeshSection(0,p,idx,{},uv,{},{},false)
  skin(v,arch,'arch')
  v.triangles=v.triangles+#idx/6
  v.arch=arch
  pose(arch,g.x,g.y,g.z,g.tilt)
 end
 -- A distant parent planet, outside the playable atmosphere. Its rings
 -- orbit in the same 3D frame as the terrain and remain behind the peaks.
 local function firmament(v)
  v.parent=group(v.w,v.root)
  local cloud=group(v.w,v.parent,true)
  local p,n,uv,ix={},{},{},{}
  for j=0,80 do
   local t=tau*j/80-pi
   for i=0,44 do
    local u=pi*(i/44-.5)
    local k=#p
    local pos=V(-cos(u)*cos(t),-sin(u),cos(u)*sin(t))
    p[k+1]=pos;n[k+1]=pos
    uv[k+1]={X=.5+(2*u+.27*sin(2*u))/tau,Y=.5+(t+.58*sin(t))/tau}
    if i>0 and j>0 then
     local s=#ix
     ix[s+1],ix[s+2],ix[s+3]=k-46,k,k-45
     ix[s+4],ix[s+5],ix[s+6]=k-46,k-1,k
     ix[s+7],ix[s+8],ix[s+9]=k-46,k-45,k
     ix[s+10],ix[s+11],ix[s+12]=k-46,k,k-1
    end
   end
  end
  cloud:CreateMeshSection(0,p,ix,n,uv,{},{},false)
  skin(v,cloud,'parent')
  -- Keep the distant rings much fainter than nearby ice or dust.
  local _,quad,finish=builder(v,v.parent)
  for _,band in ipairs({{1.33,1.405,'dusk'},{1.412,1.46,'indigo'},{1.49,1.59,'lilac'},
      {1.597,1.62,'ivory'},{1.65,1.68,'opal'},{1.69,1.74,'lilac'},{1.86,1.875,'lilac'}})do
   local function ring(t,r)return V(r*cos(t),r*sin(t),0)end
   for j=0,143 do
    local a,b=tau*j/144,tau*(j+1)/144
    local tone=sin(a)<-.29 and cos(a)>.48 and 'indigo' or band[3]
    quad(tone,ring(a,band[1]),ring(a,band[2]),ring(b,band[2]),ring(b,band[1]))
   end
  end
  finish()
  scale(v.parent,5830,5830,5830)
 end
 local function fragments(v)
  local rand=random(1783)
  v.dust={}
  for i=1,5 do
   local tri,_,finish=builder(v,v.root)
   for _=1,19 do
    local t=tau*rand()
    local d=1500+rand()*425
    local x,y,z=d*cos(t),d*sin(t),255*rand()
    local r=7+42*rand()^3
    local top=V(x,y,z+r*1.44)
    local bottom=V(x+r*.34,y,z-r)
    for j=0,4 do
     local a,b=j*tau/5,(j+1)*tau/5
     local p=V(x+r*cos(a),y+r*sin(a),z)
     local u=V(x+r*cos(b),y+r*sin(b),z)
     tri(j==2 and 'iron' or 'shale',top,p,u)
     tri(j==1 and i%2==0 and 'vein' or 'char',bottom,u,p)
    end
   end
   v.dust[i]=finish()
  end
 end

 local function newShell(v)
  local root=group(v.w,v.root)
  return {root=root,cap=group(v.w,root,true),chin=group(v.w,root,true)}
 end
 function A.initView(w)
  local v={w=w,mat={},triangles=0,lights={},skins={},maps={},slots={},rings={}}
  v.basic=LoadAsset('/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial')
  v.emissive=planeState.displayMaterial
  v.rl=StaticFindObject('/Script/Engine.Default__KismetRenderingLibrary')
  v.root=group(w,w.WorldRoot)
  scale(v.root,100,100,100);pose(v.root,0,0,-160)
  v.root:SetVisibility(false,true)
  v.body=group(w,v.root)
  v.mouth=group(w,v.body,true)
  for i=1,3 do
   v.slots[i]=newShell(v)
   v.rings[i]=rings(v,i)
  end
  fragments(v)
  firmament(v)
  v.root:SetVisibility(false,true)
  return v
 end
 function A.draw(v,q,f)
  if not v.arch then halo(v,q.gate)end
  local g=q.gate
  if v.leg~=q then
   pose(v.arch,g.x,g.y,g.z,g.tilt)
   v.side=q.seed%2==1 and 1 or -1
   for i,site in ipairs(q.sites)do
    skull(v,v.slots[i],site.kind)
    scale(v.slots[i].root,1,1,1)
    pose(v.slots[i].root,site.x,site.y,A.rest,-90,180)
    -- At most one of the three potential first nests has a fresh delivery.
    -- Keep its texture on an actual section so UE can collect neither it
    -- nor its dynamic material before the second encounter.
    if A.variant(q,i)==2 then
     v.reserve=v.reserve or newShell(v)
     local kind=A.deliveryKind(site.kind)
     skull(v,v.reserve,kind)
     v.reserve.root:SetVisibility(false,true)
     out('AW_RESERVE',i,A.forms[kind].name)
    end
   end
   v.showBite=false;v.gone=false
   scale(v.body,1,1,1)
   out('AW_MESH',v.triangles,name(v.emissive))
   v.leg=q
  end
  if not v.visible then
   v.root:SetVisibility(true,true);v.visible=true
   if v.reserve then v.reserve.root:SetVisibility(false,true)end
   A.prepareEco(v)
   v.body:SetVisibility(false,true)
   for _,o in ipairs(v.dust)do o:SetVisibility(false,false)end
  end
  -- Fixed celestial direction at a finite sky depth, even on long routes.
  pose(v.parent,f.X+39900,f.Y+26600*v.side,f.Alt+14100,0,33*v.side,22*v.side)
  A.drawEco(v,q)
  if q.active==0 then return end
  local id=q.active
  local x,y,z,p,h,a,u=A.position(q,id)
  local b,slot=q.sites[id],v.slots[id]
  if a>=92 or u<=0 then
   if not v.gone then
    slot.root:SetVisibility(false,true)
    v.body:SetVisibility(false,true)
    for _,o in ipairs(v.dust)do o:SetVisibility(false,false)end
    v.gone=true;v.showBite=false
   end
   return
  end
  if slot.kind~=b.kind then
   if v.reserve and v.reserve.kind==b.kind then
    slot.root:SetVisibility(false,true)
    v.slots[id],v.reserve=v.reserve,slot
    slot=v.slots[id];v.lastSize=nil;v.gone=true
    out('AW_DELIVER',id,A.forms[b.kind].name)
   else
    -- A client can first see a route after a delivery.
    skull(v,slot,b.kind)
   end
   v.showBite=false
  end
  if v.gone then slot.root:SetVisibility(true,true);v.gone=false end
  if not v.showBite then v.body:SetVisibility(true,true)end
  if v.lastSize~=u or v.sizeLeg~=q then
   scale(slot.root,u,u,u);scale(v.body,u,u,u);v.lastSize=u;v.sizeLeg=q
  end
  pose(slot.root,x,y,z,p,h)
  pose(v.body,x,y,z,p,h)
  local gape=A.gape(a)*(1-.952*A.ramp(0,1.2,q.closing or 0))
  if slot.open~=gape or not v.showBite then
   local d=A.shell(b.kind,gape)
   if slot.open~=gape then shellPart(v,slot.chin,d,true,false)end
   mouth(v,d)
   v.showBite=true
   slot.open=gape
  end
  local form=A.forms[b.kind]
  local chosen=form.name=='cobalt' and 1 or form.name=='frost' and 2 or form.name=='amber' and 3 or 0
  for i,o in ipairs(v.rings)do
   o:SetVisibility(chosen==i and a>10,false)
   if chosen==i and a>10 then
    local crush=0
    if q.event then
     local t=A.huntClock(q.event,q.age-q.event.at)
     if q.event.op=='place' then crush=1-A.ramp(13,18,t)
     elseif q.event.result~='miss' and q.event.result~='watch' and q.event.op~='snare' then crush=A.ramp(7,13,t)end
    end
    local u=(.48+.52*A.ramp(10,17,a))*(1-.46*crush)
    scale(o,u,u,u);pose(o,0,0,0,0,0,form.ring+4*sin(a*.157))
   end
  end
  for i,o in ipairs(v.dust)do
   local rise=(q.age-i*.6)/13
   o:SetVisibility(rise>0 and rise<1.6,false)
   if rise>0 and rise<1.6 then
    local u=A.ramp(0,.93,rise)
    local sz=1-A.ramp(.75,1.58,rise)
    pose(o,b.x,b.y,270+u*(1020+i*325),0,rise*(i%2==1 and -32 or 41))
    scale(o,1-.75*(1-sz),1-.75*(1-sz),1)
   end
  end
 end
end
