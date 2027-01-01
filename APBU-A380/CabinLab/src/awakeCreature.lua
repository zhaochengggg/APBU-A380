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
  if tile>=2 and tile<=4 then
   -- Two top islands for the body and eight arms, short dark throat below.
   local x=(tile%2)*512+2+507*u
   local y=(tile//2-1)*512+2+507*v
   return {X=(2*x+.5)/2048,Y=(min(1279,2*y)+.5)/1280}
  end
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
 local function digit(grid,line)
  local ux,uy,uz=0,1,0
  local vx,vy,vz
  grid(1,13,#line-1,function(u,t,i,j)
   local b=line[j+1]
   if i==0 then
    local a,c=line[max(1,j)],line[min(#line,j+2)]
    local dx,dy,dz=unit(c[1]-a[1],c[2]-a[2],c[3]-a[3])
    if j==0 and abs(dy)>.92 then ux,uy,uz=0,0,1 end
    vx,vy,vz=unit(dy*uz-dz*uy,dz*ux-dx*uz,dx*uy-dy*ux)
    ux,uy,uz=vy*dz-vz*dy,vz*dx-vx*dz,vx*dy-vy*dx
   end
   local a=tau*u
   local r=b[4]*(1+.039*(cos(4*a+5*t)+.5*sin(7*a+12*t)))
   local ca,sa=r*cos(a),r*sin(a)
   local x=b[1]+ca*ux+sa*vx
   local y,z=b[2]+ca*uy+sa*vy,b[3]+ca*uz+sa*vz
   return clipArm(x,y,z)
  end)
 end
 -- A sector of the mantle is the root loop of one arm. Six edges on
 -- the back, two along each side and six on the face. Neighbouring
 -- patches have the exact same side edges, even during swallowing.
 local face,waist,back=5,9,12
 local function socket(g,id,i)
  local row=i<4 and back or i==4 and waist or i<=11 and face or i==12 and waist or back
  local step=i<=3 and 3+i or i==4 and 6 or i<=11 and 11-i or i==12 and 0 or i-13
  local a=tau*(id-1+step/6)/A.armCount
  local profile=A.bellShape[row]
  local r=A.sectionRadius(profile,g.gape)*A.mantleScale(a)
  local x=profile[1]
  -- The control ring follows the tangent of the shell before bending
  -- outward. The opposite end joins the transported tube tangentially.
  local h=a+(tau*(id-.5)/A.armCount-a)*.36
  local m=r+(row==face and .247-.13*g.gape or row==back and .139 or .07)
  return g.palm+x,r*sin(a),r*cos(a),g.palm+x+(2.04-x)*.47,m*sin(h),m*cos(h),step,row
 end
 local function join(p,q,r,s,u)
  local v=1-u
  return p*v*v*v+3*q*v*v*u+3*r*v*u*u+s*u*u*u
 end
 -- The arms share one strip atlas. The width of a chart includes its
 -- own gutters so that a narrow tip cannot sample its neighbour.
 local function armPoints(g,id,line)
  local endRing=A.socketEnd
  local b=line[endRing+1]
  local dx,dy,dz
  local ux,uy,uz=unit(0,b[2],b[3])
  local vx,vy,vz
  local function frame(j)
   local a,c=line[j],line[min(#line,j+2)]
   dx,dy,dz=unit(c[1]-a[1],c[2]-a[2],c[3]-a[3])
   vx,vy,vz=unit(dy*uz-dz*uy,dz*ux-dx*uz,dx*uy-dy*ux)
   ux,uy,uz=vy*dz-vz*dy,vz*dx-vx*dz,vx*dy-vy*dx
  end
  frame(endRing)
  local nextJoint=line[endRing+2]
  local prevJoint=line[endRing]
  local reach=endRing/6
  local u0,v0=((id-1)%4)*128,((id-1)//4)*256
  return function(u,t,i,j,collar)
   if j>endRing and i==0 then frame(j)end
   local k=max(j,endRing)
   local p=line[k+1]
   local a,w=tau*u,k/(#line-1)
   local r=p[4]*(1+.024*cos(4*a+5*w)+.012*sin(7*a+12*w))
   local ca,sa=r*cos(a),r*sin(a)
   local x=p[1]+ca*ux+sa*vx
   local y=p[2]+ca*uy+sa*vy
   local z=p[3]+ca*uz+sa*vz
   if j<endRing then
    local x0,y0,z0,x1,y1,z1,step,row=socket(g,id,i)
    local s=j/endRing
    x=join(x0,x1,x-reach*(nextJoint[1]-prevJoint[1]),x,s)
    y=join(y0,y1,y-reach*(nextJoint[2]-prevJoint[2]),y,s)
    z=join(z0,z1,z-reach*(nextJoint[3]-prevJoint[3]),z,s)
    if collar then
     local a=(id-.5+(step/6-.5)*(1-.66*t))/A.armCount
     local v=.375+((row-1)/20-.375)*(1-.82*t)
     return x,y,z,a,v
    end
   end
   -- Give the broad joint more atlas rows than the tapered tip.
   return x,y,z,(u0+123*u)/507,(v0+251*t*(1.5-.5*t))/507
  end
 end
 -- The shoulder occupies the empty middle band of the mantle chart.
 -- Duplicate only the UV seam, never the shared physical boundary.
 local function limb(grid,g,id,line)
  local point=armPoints(g,id,line)
  local seam=4
  grid(2,A.armSides,seam,function(u,t,i,j)return point(u,t,i,j,true)end)
  grid(3,A.armSides,#line-1-seam,function(u,t,i,j)return point(u,t,i,j+seam)end)
 end
 -- Contact with a flared shoulder cannot be reduced to the round
 -- centre line. Only build the nearby shoulder, once for all wing probes
 -- in this substep. Use the renderer's patch, including its diagonals.
 local function shoulder(g,id,line)
  local n=A.armSides
  local rings={}
  local point=armPoints(g,id,line)
  for j=0,A.socketEnd do
   local row={}
   for i=1,n do
    local x,y,z=point((i-1)/n,0,i-1,j)
    row[i]={x,y,z}
   end
   row[n+1]=row[1]
   rings[j]=row
  end
  local a=tau*(id-.5)/A.armCount
  rings.base={g.palm+2.1,1.08*sin(a),1.08*cos(a)}
  return rings
 end
 -- A ray along the local X axis tests the inside of the closed patch.
 -- Include the probe radius on both sides of the skin and at its edges.
 local function inside(rings,tip,x,y,z,pad)
  local count=0
  local function edge(a,b)
   local u,v,w=x-a[1],y-a[2],z-a[3]
   local dx,dy,dz=b[1]-a[1],b[2]-a[2],b[3]-a[3]
   local t=A.clamp((u*dx+v*dy+w*dz)/max(1e-12,dx*dx+dy*dy+dz*dz),0,1)
   return (u-t*dx)^2+(v-t*dy)^2+(w-t*dz)^2<=pad*pad
  end
  local function faceHit(a,b,c)
   if y+pad<min(a[2],b[2],c[2]) or y-pad>max(a[2],b[2],c[2])
    or z+pad<min(a[3],b[3],c[3]) or z-pad>max(a[3],b[3],c[3])
    or x-pad>max(a[1],b[1],c[1]) then return end
   local u,v,w=x-a[1],y-a[2],z-a[3]
   local p,q,r=b[1]-a[1],b[2]-a[2],b[3]-a[3]
   local h,k,l=c[1]-a[1],c[2]-a[2],c[3]-a[3]
   local nx,ny,nz=q*l-r*k,r*h-p*l,p*k-q*h
   local d=u*nx+v*ny+w*nz
   if abs(nx)>1e-10 then
    local s,t=(v*l-w*k)/nx,(q*w-r*v)/nx
    if s>=0 and t>=0 and s+t<=1 and d*nx<0 then count=count+1 end
   end
   local nn=nx*nx+ny*ny+nz*nz
   if d*d>nn*pad*pad or nn<1e-14 then return end
   local s=((v*l-w*k)*nx+(w*h-u*l)*ny+(u*k-v*h)*nz)/nn
   local t=((q*w-r*v)*nx+(r*u-p*w)*ny+(p*v-q*u)*nz)/nn
   return s>=0 and t>=0 and s+t<=1 or edge(a,b) or edge(b,c) or edge(c,a)
  end
  for j=1,A.socketEnd do
   local prev,row=rings[j-1],rings[j]
   for i=1,A.armSides do
    if faceHit(prev[i],prev[i+1],row[i+1]) or faceHit(prev[i],row[i+1],row[i])then return true end
   end
  end
  local a,b=rings[0],rings[A.socketEnd]
  for i=1,A.armSides do
   if faceHit(rings.base,a[i+1],a[i]) or faceHit(tip,b[i],b[i+1])then return true end
  end
  return count%2==1
 end
 function A.shoulderHit(g,x,y,z,pad)
  local u=x-g.palm
  if u<.65-pad or u>2.81+pad or y*y+z*z>(2.8+pad)^2 then return end
  for id,line in ipairs(A.limbs(g))do
   local endPt=line[A.socketEnd+1]
   local a=tau*(id-.5)/A.armCount
   if (y-1.45*sin(a))^2+(z-1.45*cos(a))^2<(1.07+pad)^2 or
      (y-endPt[2])^2+(z-endPt[3])^2<(.97+pad)^2 then
    g.shoulders=g.shoulders or {}
    local rings=g.shoulders[id] or shoulder(g,id,line)
    g.shoulders[id]=rings
    if inside(rings,endPt,x,y,z,pad)then return true end
   end
  end
 end
 local function hull(grid,rows,offset,tile,slices,clip,gape)
  local function shell(u,t,j)
   local row=rows[j+1]
   local a=tau*u
   local bend=clip and (1+.022*sin(a*6-t*7)+.011*cos(19*a+17*t)) or A.mantleScale(a)
   local x=offset+row[1]
   if not clip then
    local r=A.sectionRadius(row,gape)*bend
    return x,r*sin(a),r*cos(a),u,t
   end
   local y,z=row[2]*sin(a)*bend,row[3]*cos(a)*bend
   return clipArm(x,y,z)
  end
  if clip then
   -- A planar chart on the palm avoids a radial pinch up close.
   grid(tile,slices,3,function(u,t,i,j)
    local x,y,z=shell(u,j/(#rows-1),j)
    return x,y,z,.5+.45*y,.5+.56*z
   end)
  end
  local function band(first,last)
   grid(tile,slices,last-first,function(u,t,i,j)
    return shell(u,(j+first)/(#rows-1),j+first)
   end)
  end
  if rows==A.bellShape then
   band(0,face-1);band(back-1,#rows-1)
  else band(clip and 3 or 0,#rows-1)end
 end
 -- The two surfaces meet on the very same lip. The inside continues
 -- into the body, all the way to the back of the throat.
 local function mantle(grid,gape)
  local slices=A.armCount*6
  hull(grid,A.bellShape,0,2,slices,false,gape)
  hull(grid,A.mawShape,0,4,slices,false,gape)
 end
 local function fingers(grid,g)
  if not g.feed then hull(grid,A.palmShape,g.palm,0,44,true)end
  for i,line in ipairs(A.limbs(g))do
   if g.feed then limb(grid,g,i,line)
   else digit(grid,line)end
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
  elseif part=='bell' then mantle(grid,g and g.gape or 0)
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
    skin(v,k.o,(part=='bell' or part=='arms') and 'stone05' or 'visitors')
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
  c.bell.gape=0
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
   -- Mouth changes only during ingestion. Restore the resting shape on
   -- a fresh encounter, including an interrupted swallow or a late join.
   local reshape=not c.bell.visible or refresh
   if reshape then
    display(v,g,c.bell,'bell',c.bell.gape~=g.gape)
    c.bell.gape=g.gape
   end
   if refresh then c.arms.palm=g.palm end
   display(v,g,c.arms,'arms',refresh)
   local u=max(.001,g.fold)
   scale(c.bell.o,u,u,u);pose(c.bell.o,g.palm,0,0)
   -- Between mesh updates translate the cached sockets by the change
   -- in palm position, keeping the shoulder seam closed at high FPS.
   scale(c.arms.o,u,u,u);pose(c.arms.o,g.palm-u*c.arms.palm,0,0)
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
