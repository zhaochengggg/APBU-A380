-- Geometry for the two visitors. Work in units of the target radius.
-- Each tube uses a parallel-transport frame, so a curling tip can cross
-- the polar axis without flipping its texture or exchanging its sides.
do
 local A=Awake
 local sin,cos,pi,abs,sqrt=math.sin,math.cos,math.pi,math.abs,math.sqrt
 local min,max=math.min,math.max
 local tau=pi*2
 local group,pose,scale,skin=A.meshGroup,A.meshPose,A.meshScale,A.meshSkin

 local function chart(tile,u,v)
  return {X=((tile%2)*512+2.5+507*u)/1024,Y=((tile//2)*512+2.5+507*v)/1536}
 end
 local function sheet(mesh)
  local p,uv,ix=mesh.p,mesh.uv,mesh.ix
  local k=0
  local function grid(tile,w,h,point)
   for j=0,h do
    for i=0,w do
     local u,t=i/w,j/h
     local x,y,z,s,r=point(u,t,i,j)
     k=k+1
     local a=p[k]
     if a then a.X=x;a.Y=y;a.Z=z
     else
      p[k]=V(x,y,z)
      uv[k]=chart(tile,s or u,r or t)
      if j>0 and i>0 then
       local n=#ix
       local b,c,d,e=k-w-3,k-w-2,k-1,k-2
       ix[n+1],ix[n+2],ix[n+3],ix[n+4],ix[n+5],ix[n+6]=b,c,d,b,d,e
       ix[n+7],ix[n+8],ix[n+9],ix[n+10],ix[n+11],ix[n+12]=b,d,c,b,e,d
      end
     end
    end
   end
  end
  return grid
 end
 local function unit(x,y,z)
  local w=1/sqrt(max(.000000001,x*x+y*y+z*z))
  return w*x,w*y,w*z
 end
 -- Keep geometry beyond the crossing behind the opaque event horizon.
 -- Sections fold at the wrist, never taper the fingers to a common apex.
 local function clipArm(x,y,z)return min(x,3.42),y,z end
 local function hose(grid,tile,line,n,clip,wave)
  local ux,uy,uz=0,1,0
  local vx,vy,vz
  grid(tile,n,#line-1,function(u,t,i,j)
   local b=line[j+1]
   if i==0 then
    local a,c=line[max(1,j)],line[min(#line,j+2)]
    local dx,dy,dz=unit(c[1]-a[1],c[2]-a[2],c[3]-a[3])
    if j==0 and abs(dy)>.92 then ux,uy,uz=0,0,1 end
    vx,vy,vz=unit(dy*uz-dz*uy,dz*ux-dx*uz,dx*uy-dy*ux)
    ux,uy,uz=vy*dz-vz*dy,vz*dx-vx*dz,vx*dy-vy*dx
   end
   local a=tau*u
   local r=b[4]*(1+wave*(cos(4*a+5*t)+.5*sin(7*a+12*t)))
   local ca,sa=r*cos(a),r*sin(a)
   local x=b[1]+ca*ux+sa*vx
   local y,z=b[2]+ca*uy+sa*vy,b[3]+ca*uz+sa*vz
   if clip then return clipArm(x,y,z)end
   return x,y,z
  end)
 end
 local function hull(grid,rows,offset,tile,slices,clip)
  local function shell(u,t,j)
   local row=rows[j+1]
   local a=tau*u
   local seam=tile==2 and .048*cos(12*a+3*t) or .022*sin(a*6-t*7)
   local bend=1+seam+.011*cos(19*a+17*t)
   local x=offset+row[1]
   local y,z=row[2]*sin(a)*bend,row[3]*cos(a)*bend
   if clip then return clipArm(x,y,z)end
   return x,y,z
  end
  if clip then
   -- A planar chart on the palm avoids a radial pinch up close.
   grid(tile,slices,3,function(u,t,i,j)
    local x,y,z=shell(u,j/(#rows-1),j)
    return x,y,z,.5+.45*y,.5+.56*z
   end)
  end
  local first=clip and 3 or 0
  grid(tile,slices,#rows-1-first,function(u,t,i,j)
   return shell(u,(j+first)/(#rows-1),j+first)
  end)
 end
 -- Narrows to a black, recessed pupil, surrounded by two counter-curved
 -- whorls of amber hooks. Ribs grow out of the mantle towards the spine.
 local function mantle(grid)
  hull(grid,A.bellShape,0,2,72)
  hull(grid,A.mawShape,0,4,72)
  grid(4,32,1,function(u,t)return 2.78,.02*t*sin(u*tau),.02*t*cos(u*tau),u,1 end)
  for h=1,2 do
   local n=h==1 and 27 or 19
   for i=1,n do
    local a=tau*i/n
    local off=h==1 and 0 or .28
    local len=.375+.11*sin(13*i+h)-.112*off
    grid(1,6,4,function(u,t)
     local k=a+t*.125*(h*2-3)
     local thick=(.087+.019*sin(i*.55))*(1-.98*t)
     local r=.91-off-len*(.55*t+.45*t*t)+thick*cos(u*tau)
     local x=1.94+off+.11*t-.25*sin(pi*t)+thick*sin(u*tau)
     return x,r*sin(k),r*cos(k),u,.77+.23*t
    end)
   end
  end
  for i=0,11 do
   local path={}
   for j=0,18 do
    local t=j/18
    local a=tau*i/12+t*.99
    local x=2.13+t*2.84
    local r
    for k=2,#A.bellShape do
     local l,h=A.bellShape[k-1],A.bellShape[k]
     if x<=h[1]then r=l[2]+(h[2]-l[2])*(x-l[1])/(h[1]-l[1]);break end
    end
    r=r*(.99+.048*cos(12*a+3*t))
    path[j+1]={x,r*sin(a),r*cos(a),.011+.085*(1-t)^.64}
   end
   hose(grid,2,path,7,false,.027)
  end
 end
 local function fingers(grid,g)
  if not g.feed then hull(grid,A.palmShape,g.palm,0,44,true)end
  for _,line in ipairs(A.limbs(g))do
   hose(grid,g.feed and 3 or 1,line,g.feed and 11 or 13,not g.feed,g.feed and .055 or .039)
  end
 end

 -- The throat is a recessed funnel with a thin, broken shear layer.
 -- It has no collision. Only the arm extending out of it can hit a wing.
 local function aperture(grid)
  grid(5,144,24,function(u,t)
   local a=tau*u
   local r=1.89*t*(1+.043*cos(a*5)+.016*sin(a*13)+.017*cos(a*7))
   return 3.26+.062*(1-t)^2-.031*sin(a*6+t*9)*t,r*sin(a),r*cos(a)
  end)
  local random=A.random(2751)
  for i=1,44 do
   local start=tau*random()
   local span=.06+.88*random()
   local radius=1.31+.54*random()
   local drift=random()*.34
   local flare=.003+.031*random()^2
   local phase=tau*random()
   grid(5,1,18,function(u,t)
    local a=start+t*span
    local r=radius+drift*t+.041*sin(a*9+phase)+.025*sin(33*a+phase)
      +(u-.5)*flare*sin(pi*t)
    return 3.25-.17*sin(pi*t)+.091*sin(2*a+phase),r*sin(a),r*cos(a),t,.707+.099*u
   end)
  end
 end
 function A.visitorSurface(g,part,mesh)
  mesh=mesh or {p={},uv={},ix={}}
  local grid=sheet(mesh)
  if part=='portal' then aperture(grid)
  elseif part=='bell' then mantle(grid)
  else fingers(grid,g)end
  return mesh
 end

 local function create(v,parent)
  return {o=group(v.w,parent,true)}
 end
 local function show(k,visible)
  if k.visible~=visible then k.o:SetVisibility(visible,false);k.visible=visible end
 end
 local function display(v,g,k,part,animated)
  if animated or not k.mesh then
   local mesh=A.visitorSurface(g,part,k.mesh)
   if not k.mesh then
    k.o:CreateMeshSection(0,mesh.p,mesh.ix,{},mesh.uv,{},{},false)
    skin(v,k.o,'visitors')
    v.triangles=v.triangles+#mesh.ix/6
    k.mesh=mesh
   else k.o:UpdateMeshSection(0,mesh.p,{},mesh.uv,{},{})end
  end
  show(k,true)
 end
 local function clear(v)
  local c=v.creature
  c.root:SetVisibility(false,true)
  for _,k in ipairs({c.portal,c.hand,c.bell,c.arms})do k.visible=false end
  c.visible=false;c.stamp=nil
 end
 function A.prepareEco(v)
  if v.creature then clear(v);return end
  local root=group(v.w,v.root)
  local c={root=root,portal=create(v,root),hand=create(v,root),bell=create(v,root),arms=create(v,root)}
  v.creature=c
  -- Import once while the flight is being selected, never during a grab.
  display(v,nil,c.portal,'portal')
  display(v,nil,c.bell,'bell')
  clear(v)
 end
 function A.drawEco(v,q)
  local c=v.creature
  local g=A.ecoRig(q)
  if not g then
   if c.visible then clear(v)end
   return
  end
  if not c.visible then c.root:SetVisibility(true,false);c.visible=true end
  pose(c.root,g.x,g.y,g.z,g.pitch,g.heading)
  scale(c.root,g.r,g.r,g.r)
  -- Reuse indexed sections. Refresh at most 30 times a game second.
  local stamp=math.floor(30*g.t)
  local refresh=c.stamp~=stamp or c.op~=g.op
  c.stamp=stamp;c.op=g.op
  if g.feed then
   show(c.portal,false);show(c.hand,false)
   display(v,g,c.bell,'bell')
   display(v,g,c.arms,'arms',refresh)
   local u=max(.001,g.fold)
   scale(c.bell.o,u,u,u);pose(c.bell.o,g.palm,0,0)
   scale(c.arms.o,u,u,u);pose(c.arms.o,g.palm*(1-u),0,0)
  else
   show(c.bell,false);show(c.arms,false)
   local u=max(.001,g.portal)
   display(v,g,c.portal,'portal')
   scale(c.portal.o,1,u,u);pose(c.portal.o,0,0,0,0,0,g.t*11)
   if g.portal>.02 and g.palm<4.57 then display(v,g,c.hand,'hand',refresh)
   else show(c.hand,false)end
  end
 end
end
