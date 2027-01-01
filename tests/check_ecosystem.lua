-- Run with Lua 5.4, independently of the UE fixture.
-- Fail if a meal leaves suction/solid debris, if the same straight flight
-- always survives, or if the human pilot cannot physically miss a grasp.
local function source(file)
 local f=assert(io.open('APBU-A380/CabinLab/src/'..file))
 local s=f:read('*a');f:close();return s
end
local A=assert(load('local awakeCatalogue=...\n'..source('awake.lua')..'\n'..source('awakeEco.lua')..'\nreturn Awake'))(source('awake_catalog.csv'))
local env=setmetatable({Awake=A,V=function(x,y,z)return {X=x,Y=y,Z=z}end},{__index=_G})
assert(load(source('awakeCreature.lua'),'visitor','t',env))()
local function plane(x,y,z)
 return {X=x,Y=y,Alt=z,VS=0,Heading=0,Pitch=0,Roll=0,Speed=115}
end
local function route(salt,dt,y,turn,alt,all,validator)
 local q=A.new(83360,41378,1,salt)
 q.apron=5400
 local f=plane(11200,y,alt or 4000)
 local trace,prev={},nil
 local hit,maxY=nil,0
 for j=0,math.ceil((all and 740 or 168)/dt) do
  if turn then turn(q,f,j*dt)end
  local h=A.advance(q,f,j*dt)
  if q.active>0 then
   local tag=q.event and q.event.op..'-'..q.event.result or q.finished and 'rest' or 'star'
   if prev~=tag then trace[#trace+1]=tag..'@'..math.floor(f.X/1000+.5);prev=tag end
   if validator then validator(q,f,j*dt)end
  end
  if h and h~='inside' then hit=h;break end
  if q.finished and (not all or not q.nextX) then break end
  f.X=f.X+dt*f.Speed*math.cos(math.rad(f.Heading))
  f.Y=f.Y+dt*f.Speed*math.sin(math.rad(f.Heading))
  f.Alt=f.Alt+dt*f.VS
  maxY=math.max(maxY,math.abs(f.Y))
 end
 return table.concat(trace,','),hit or 'clear',q,maxY
end

-- Four seconds to react to a portal or twelve to spot a rising star.
-- Bank in and roll out over time, then resume the runway heading.
local function avoid(sign)
 local since,stamp=0,nil
 return function(q,f,t)
  local ev=q.event
  local key=q.wave and (ev and (ev.op=='snare' or ev.op=='place') and (q.wave..ev.op) or q.wave==1 and not q.taken and not q.release and 'wake')
  if key and key~=stamp then stamp=key;since=t end
  if not stamp then return end
  if stamp=='wake' and (q.event and (q.event.op=='feed' or q.event.op=='pluck') and not q.event.patrol or q.taken) then f.Heading=0;return end
  local u=t-since-(stamp=='wake' and 12 or 4)
  local span=stamp:match('place') and 30 or 26
  f.Heading=sign*math.min(36,math.max(0,u*3),math.max(0,(span-u)*3))
 end
end
local function replay(q,f,clock)
 if q.active==0 then return end
 local text=A.encode(q,clock+32)
 local peer=A.new(q.dest,q.seed,q.day)
 local a=assert(A.decode(peer,text),text)
 A.sync(peer,a,0)
 assert(peer.active==q.active and peer.size and math.abs(peer.size-q.size)<.002)
 assert(peer.sites[peer.active].kind==q.sites[q.active].kind)
 assert(peer.taken==not not q.taken and peer.finished==not not q.finished)
 assert(math.abs(peer.x-q.x)<1 and math.abs(peer.y-q.y)<1 and math.abs(peer.z-q.z)<1)
 if q.event then
  assert(peer.wave==q.wave and not not peer.event.patrol==not not q.event.patrol)
  assert(peer.event.op==q.event.op and peer.event.result==q.event.result)
  local p=A.ecoRig(peer)
  local g=A.ecoRig(q)
  assert(math.abs(p.palm-g.palm)<.002 and math.abs(p.close-g.close)<.002)
  if p.feed and g.fold>.8 and math.floor(q.age*10)%10==0 then
   local left,right=A.limbs(p),A.limbs(g)
   assert(#left==8 and #right==8,'eight arms on both peers')
   for i,line in ipairs(left)do
    for _,j in ipairs({1,#line//2,#line})do
     for k=1,4 do assert(math.abs(line[j][k]-right[i][j][k])<.006,'arm pose after AX3 rejoin')end
    end
   end
  end
 end
 peer.net=a
 assert(not A.decode(peer,text))
 assert(not A.decode(A.new(q.dest+30,q.seed,q.day),text))
 assert(not A.decode(A.new(q.dest,q.seed,q.day+1),text))
 if not q.size or q.size==0 then
  assert(not A.contact(q,q.active,q.x,q.y,q.z,3),'invisible solid')
  assert(q.wind==0 and q.taken)
 end
end
assert(A.encounter and A.ecoRig,'no predators on the flight path')
for seed=82370,82389 do
 local q=A.new(45000,seed,1)
 for _,site in ipairs(q.sites)do
  assert(site.kind~=A.reserveKind(q) and A.forms[A.reserveKind(q)])
 end
end
-- Same contract, replayable host draws. Only the host knows the salt.
for _,dt in ipairs({.036,.31})do
 local w,h,q,y=route(15,dt,0,nil,4000,false,replay)
 assert(w:match('feed%-miss') and h=='swallow')
 w,h,q,y=route(15,dt,0,avoid(-1),4000,false,replay)
 assert(w:match('feed%-watch') and w:match('feed%-locked') and w:match('feed%-eaten') and h=='clear' and q.finished)
 w,h=route(129,dt,0,nil,4000,false,replay)
 assert(w:match('snare%-grip') and h=='snare')
 w,h,q,y=route(129,dt,0,avoid(1),4000,false,replay)
 assert(w:match('snare%-miss') and h=='clear' and q.finished and y<1100)
 w,h,q,y=route(5,dt,0,nil,4000,true,replay)
 assert(w:match('pluck%-stored') and w:match('place%-released') and q.sites[q.active].kind==q.baseKind)
 w,h,q=route(7,dt,0,nil,4000,true,replay)
 assert(w:match('feed%-eaten') and w:match('place%-released') and h=='swallow')
 assert(q.sites[q.active].kind~=q.baseKind)
 w,h,q,y=route(7,dt,0,avoid(-1),4000,true,replay)
 assert(w:match('pluck%-stored') and w:match('snare%-miss') and h=='clear' and y<2300)
 assert(q.wave==3 and q.finished and not q.nextX)
 for _,offset in ipairs({-4500,-3000,0,3000,4500})do
  w,h,q=route(23,dt,offset)
  assert(h=='swallow' and q.lift>4000,'intercept missed at '..offset)
 end
 w,h,q,y=route(23,dt,0,avoid(1))
 assert(h=='clear' and y<1100)
end
print('Flight: high and offset interceptions, variable visits, bait, storage, return, replacement, lateral escape and AX3 rejoin OK')

-- Test rendered index buffers, not a second hand-authored collision sketch.
local function world(g,x,y,z)
 return g.x+g.r*(x*g.nx-y*g.sy-z*g.nz*g.cy),
        g.y+g.r*(x*g.ny+y*g.cy-z*g.nz*g.sy),g.z+g.r*(x*g.nz+z*g.cp)
end
-- Check an independently carried, unscaled star against the scaled rig.
local function meal(g,q,t)
 assert(A.radius==1500 and g.r==A.hunterScale*1500)
 local target={}
 A.syncCarry(target,q.event,t)
 local x,y,z=A.localPoint(g,target.x,target.y,target.z)
 assert(math.abs(y)+math.abs(z)<1e-8 and math.abs(g.mealX-x)<1e-8)
 assert(math.abs(g.r*x-1500*2.13*A.ramp(14,23,t))<1e-6)
 if q.event.result=='locked' then
  assert(math.abs(g.meal*g.r-target.size*1500)<1e-6)
 end
 return x
end
local function vertex(q,rig,p)
 local x,y,z=world(rig,p.X,p.Y,p.Z)
 assert(A.nearRig(q,plane(x,y,z)),'broad phase culled an active digit')
 assert(A.rigContact(rig,x,y,z,3),'failed to contact visible skin')
end
local function validMesh(mesh)
 assert(#mesh.ix%12==0 and #mesh.uv==#mesh.p)
 for _,x in ipairs(mesh.ix)do assert(x>=0 and x<#mesh.p)end
 for _,uv in ipairs(mesh.uv)do assert(uv.X>0 and uv.X<1 and uv.Y>0 and uv.Y<1)end
end
-- Inspect the actual mouth and the full fan from the open side (-X).
-- A second rank of hooks in front of a deep collision void still blocks
-- the silhouette. Test the mesh as well as the host's contact function.
do
 local q={age=6,event={op='feed',at=0,x=9000,y=0,z=4000,heading=57,result='seek'}}
 local g=A.ecoRig(q)
 local arms=A.limbs(g)
 assert(#arms==8,'expected eight physical arms')
 local mesh=A.visitorSurface(g,'bell')
 validMesh(mesh)
 local lip,depth,wide=math.huge,math.huge,0
 for _,p in ipairs(mesh.p)do
  local r=math.sqrt(p.Y^2+p.Z^2)
  if p.X<depth then depth,lip=p.X,r end
  wide=math.max(wide,r)
  if p.X<1.85 then assert(r>.32,'obstruction at the mouth')end
 end
 assert(lip/wide<.4 and lip/wide>.2,'mouth overwhelms the resting body')
 local left,right=math.huge,-math.huge
 for _,p in ipairs(mesh.p)do left=math.min(left,p.Y);right=math.max(right,p.Y) end
 local ratio=(right-left)*g.r*g.fold/(2*A.radius)
 assert(ratio>1.80 and ratio<1.94,'unexpected mantle to prey width ratio')
 local low,high=math.huge,-math.huge
 local function contact(x,y,z)
  local a,b,c=world(g,g.palm+x,y,z)
  return A.rigContact(g,a,b,c,2)
 end
 -- A positive contact pad must not create a solid disc at a profile seam.
 for _,row in ipairs(A.mawShape)do
  if row[2]>.05 then
   assert(not contact(row[1],0,0),'invisible wall inside the throat at '..row[1])
   assert(contact(row[1],0,row[2]*A.mantleScale(0))=='tendril','missing inner wall')
  end
 end
 assert(not contact(2.25,0,0) and contact(3.55,0,0)=='tendril','open throat with a solid back')
 local occupied={}
 for _,line in ipairs(arms)do
  low,high=math.min(low,line[#line][1]),math.max(high,line[#line][1])
  local a=line[1]
  assert(contact(a[1]-g.palm,a[2],a[3])=='tendril')
  local i=math.floor(math.atan(a[2],a[3])*4/math.pi)%8
  assert(not occupied[i],'stacked arm sockets')
  occupied[i]=true
  local reach=0
  for _,p in ipairs(line)do
   local r=math.sqrt(p[2]^2+p[3]^2)
   reach=math.max(reach,r)
   assert(r-p[4]>.90,'an open arm blocks the mouth')
  end
  assert(reach>2.20,'arm failed to unfurl')
 end
 assert(high-low>1.15,'all tips flattened into one ring')
end
-- Weld a diagnostic copy of the real indexed sections by position. The
-- visual shell has the opposite winding duplicated, plus collapsed tips.
-- Every other undirected edge must be shared by exactly two triangles.
local function watertight(g,body,arms)
 local count={}
 local function insert(mesh,shift)
  local keys={}
  for i,p in ipairs(mesh.p)do
   keys[i-1]=string.format('%d,%d,%d',math.floor((p.X+shift)*1e6+.5),
    math.floor(p.Y*1e6+.5),math.floor(p.Z*1e6+.5))
  end
  local function edge(a,b)
   local key=a<b and a..'/'..b or b..'/'..a
   count[key]=(count[key] or 0)+1
  end
  for i=1,#mesh.ix,12 do
   for j=i,i+3,3 do
    local a,b,c=keys[mesh.ix[j]],keys[mesh.ix[j+1]],keys[mesh.ix[j+2]]
    if a~=b and b~=c and a~=c then edge(a,b);edge(b,c);edge(c,a)end
   end
  end
 end
 insert(body,g.palm)
 insert(arms,0)
 for _,n in pairs(count)do assert(n==2,'unmatched or doubled edge on the moving shoulder')end
end
do
 local body,arms
 for _,t in ipairs({6,13.5,17.8,19.4,22.4})do
  local q={age=t,event={op='feed',at=0,x=8150,y=77,z=4000,heading=57,
   result=t<13 and 'seek' or t<22.2 and 'locked' or 'eaten'}}
  local g=A.ecoRig(q)
  body=A.visitorSurface(g,'bell',body)
  arms=A.visitorSurface(g,'arms',arms)
  watertight(g,body,arms)
  local radius=math.sqrt(body.p[1].Y^2+body.p[1].Z^2)
  if t==17.8 then assert(radius>.9,'opening did not stretch')
  elseif t==6 or t==22.4 then assert(radius<.65,'opening did not relax')end
  local centre=meal(g,q,t)
  for _,p in ipairs(body.p)do
   assert((g.palm+g.fold*p.X-centre)^2+g.fold^2*(p.Y^2+p.Z^2)>g.meal^2,'body clips visible star')
  end
  if g.fold==1 then
   for i,line in ipairs(A.limbs(g))do
    local n=A.armSides+1
    for j=1,A.socketEnd do
     local start=((i-1)*(#line+1)+j-1+(j>5 and 1 or 0))*n
     for k=1,A.armSides,4 do vertex(q,g,arms.p[start+k])end
    end
   end
  end
  if t==6 then
   for i=0,7 do
    local a=math.pi*i/4
    local x,y,z=world(g,g.palm+1.1,2.3*math.sin(a),2.3*math.cos(a))
    assert(not A.rigContact(g,x,y,z,15),'blocked gap between open arms')
   end
  end
 end
end
-- The host may render two frames in one 30 Hz geometry tick.
-- Pose both sections at the latest flight time while reusing the mesh.
do
 local function stub()
  return {SetVisibility=function()end,CreateMeshSection=function()end,UpdateMeshSection=function()end}
 end
 local fake=setmetatable({
  meshGroup=stub,meshSkin=function()end,
  meshPose=function(o,x)o.x=x end,meshScale=function(o,x)o.scale=x end
 },{__index=A})
 local env=setmetatable({Awake=fake,V=function(x,y,z)return {X=x,Y=y,Z=z}end},{__index=_G})
 assert(load(source('awakeCreature.lua'),'visible','t',env))()
 local v={triangles=0}
 fake.prepareEco(v)
 local q={age=0,event={op='feed',at=0,x=9000,y=0,z=4000,heading=57,result='seek'}}
 local function frame(time,result)
  q.age=time;q.event.result=result
  fake.drawEco(v,q)
  local a,b=v.creature.arms,v.creature.bell
  local p=a.mesh.p[9]
  local r=b.mesh.p[(A.armCount*6+1)*4+4]
  local ax=a.o.x+a.o.scale*p.X
  local bx=b.o.x+b.o.scale*r.X
  assert(math.abs(ax-bx)<1e-7 and math.abs(p.Y-r.Y)<1e-7 and math.abs(p.Z-r.Z)<1e-7,'gap at cached pose')
 end
 frame(3.002,'seek')
 frame(3.012,'seek')
 frame(16.004,'locked')
 frame(16.019,'locked')
 q.event=nil;fake.drawEco(v,q)
 q.event={op='feed',at=0,x=9000,y=0,z=4000,heading=57}
 frame(3.004,'seek')
 assert(v.creature.bell.gape==0)
end
-- Check both approach pitches and the actual folded arm transform.
-- A sideways correction after the meal constraint can force tips back
-- under the local floor or into the next arm when the prey is low.
for _,height in ipairs({1000,2200,4000})do
 for _,patrol in ipairs({false,true})do
  for _,t in ipairs({4,7.7,10.5,13.5,15.7,17,19.2,20.8,22.4})do
   local q={age=t+(patrol and math.min(6.3,t) or 0),event={op='feed',at=0,
    x=9000,y=-350,z=height,heading=57,patrol=patrol,
    result=t<13 and 'seek' or t<22.2 and 'locked' or 'eaten'}}
   local g=A.ecoRig(q)
   local lines=A.limbs(g)
   local centre=meal(g,q,t)
   local clearance=math.min(1480,height*.59)
   for _,part in ipairs({'bell','arms'})do
    local points=A.visitorSurface(g,part).p
    local stride=(#lines[1]+1)*(A.armSides+1)
    local closest={}
    for idx,p in ipairs(points)do
     local x=g.palm+g.fold*(p.X-(part=='arms' and g.palm or 0))
     local y,z=p.Y*g.fold,p.Z*g.fold
     local _,_,alt=world(g,x,y,z)
     assert(alt>=clearance-.01,'lower skin below local clearance')
     if part=='arms' and t==13.5 then
      local arm=1+(idx-1)//stride
      local gap=(math.sqrt((x-centre)^2+y*y+z*z)-g.meal)*g.r
      closest[arm]=math.min(closest[arm] or math.huge,gap)
     end
    end
    if part=='arms' and t==13.5 then
     assert(#closest==8)
     for _,gap in ipairs(closest)do
      assert(gap>=-.01 and gap<55,'grip not wrapped around true prey size')
     end
    end
   end
   for i,line in ipairs(lines)do
    local nextArm=lines[i%8+1]
    for j,p in ipairs(line)do
     local x=g.palm+(p[1]-g.palm)*g.fold
     local y,z,r=p[2]*g.fold,p[3]*g.fold,p[4]*g.fold
     local a,b,h=world(g,x,y,z)
     assert(h-g.r*r>=math.min(1480,height*.59),'low arm below clearance')
     assert(A.nearRig(q,plane(a,b,h)),'arm outside broad phase')
     if g.meal>0 then
      local dx=x-centre
      assert(dx*dx+y*y+z*z+1e-6>=(g.meal+r)^2,'arm inside prey')
     end
     local n=nextArm[j]
     assert((p[1]-n[1])^2+(p[2]-n[2])^2+(p[3]-n[3])^2>(p[4]+n[4])^2,'merged arms')
     if j==16 or j==28 then assert(A.rigContact(g,a,b,h,2)=='tendril')end
    end
   end
  end
 end
end
for _,op in ipairs({'snare','pluck','place','feed'})do
 local q={age=op=='snare' and 21 or 13,event={op=op,at=0,x=9000,y=-350,z=2178,heading=-47,result='locked'}}
 local g=A.ecoRig(q)
 assert(g.r==(op=='feed' and 1500*A.hunterScale or op=='snare' and 385 or 1500))
 local part=g.feed and 'arms' or 'hand'
 local mesh=A.visitorSurface(g,part)
 validMesh(mesh)
 validMesh(A.visitorSurface(g,g.feed and 'bell' or 'portal'))
 for i,line in ipairs(A.limbs(g))do
  local offset=g.feed and 0 or (#A.palmShape+1)*45
  local count=g.feed and A.armSides+1 or 14
  for j=g.feed and A.socketEnd+1 or 3,#line-1,4 do
   -- A ring's opposing vertices lie on either side of the swept solid.
   local k=offset+((i-1)*(#line+(g.feed and 1 or 0))+j-1+(g.feed and 1 or 0))*count
   local p=mesh.p[k+1]
   local d=line[j]
   assert(math.abs(math.sqrt((d[1]-p.X)^2+(d[2]-p.Y)^2+(d[3]-p.Z)^2)-d[4])<.09*d[4])
   local inner={X=.85*p.X+.15*d[1],Y=.85*p.Y+.15*d[2],Z=.85*p.Z+.15*d[3]}
   vertex(q,g,inner)
  end
 end
 assert(not A.rigContact(g,g.x,g.y,g.z,3),'centre of open grip is solid')
 local px,py,pz=world(g,3.65,0,0)
 if not g.feed then assert(not A.rigContact(g,px,py,pz,1),'arm behind the gate is solid')end
 q.age=q.age+1
 local nextMesh=A.visitorSurface(A.ecoRig(q),part,mesh)
 assert(nextMesh==mesh)
 validMesh(mesh)
end
-- Ending an encounter at the protected approach releases the plane even
-- mid-snare. The next flight cannot inherit that visitor's packet.
local q=A.new(45000,82381)
local f=plane(14600,0,2200)
q.age=55.6;q.active=1;q.x=15500;q.y=0;q.z=3400;q.yaw=0;q.pitch=0
q.size=0;q.taken=true;q.apron=8200
q.event={op='snare',result='grip',at=36,x=14600,y=0,z=2200,heading=36,touch=55.4}
f.X=q.dest-q.apron
A.advance(q,f,2)
assert(q.finished and q.event==nil and not q.captured and f.VS==0 and q.wind==0)
assert(not A.decode(q,'AX3 0 nan 5') and not A.decode(q,'AX3 '..string.rep('1',400)))
print('Meshes: both visitors, arm contacts, open centre, aperture, frame reuse and approach clear OK')
