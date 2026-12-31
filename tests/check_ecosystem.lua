-- Run with Lua 5.4, independently of the UE fixture.
-- Fail if a meal leaves suction/solid debris, if the same straight flight
-- always survives, or if the human pilot cannot physically miss a grasp.
local function source(file)
 local f=assert(io.open('APBU-A380/CabinLab/src/'..file))
 local s=f:read('*a');f:close();return s
end
local A=assert(load('local awakeCatalogue=...\n'..source('awake.lua')..'\n'..source('awakeEco.lua')..'\nreturn Awake'))(source('awake_catalog.csv'))
local function plane(x,y,z)
 return {X=x,Y=y,Alt=z,VS=0,Heading=0,Pitch=0,Roll=0,Speed=115}
end
local function fly(seed,dt,turn,check,dest)
 local q=A.new(dest or 45000,seed,1)
 local f=plane(q.sites[1].x-6900,0,2360)
 local events={}
 local impact
 for j=0,math.ceil(112/dt)do
  if turn then turn(q,f)end
  local hit=A.advance(q,f,j*dt)
  if q.event then events[q.event.op..'/'..q.event.result]=true end
  if check then check(q,f,hit)end
  if hit and hit~='inside' then impact=hit;break end
  f.X=f.X+dt*f.Speed*math.cos(math.rad(f.Heading))
  f.Y=f.Y+dt*f.Speed*math.sin(math.rad(f.Heading))
  f.Alt=f.Alt+dt*f.VS
 end
 return q,events,impact
end
assert(A.encounter and A.ecoRig,'no predators on the flight path')
for seed=82370,82389 do
 local q=A.new(45000,seed,1)
 local ready=0
 for id,site in ipairs(q.sites)do
  q.active=id
  assert(A.variant(q)==A.variant(q,id))
  if A.variant(q,id)==2 then
   ready=ready+1
   local k=A.deliveryKind(site.kind)
   assert(k~=site.kind and A.forms[k])
  end
 end
 assert(ready<=1,'multiple deliveries need separate prepared shells')
end

-- The same predator can miss an unsteered chase or commit to the decoy
-- trajectory. The original uncontrolled swallow remains reachable.
local function steer(q,f)
 local a=q.age
 local k=q.sites[1].y<0 and 1 or -1
 if (a>=2 and a<16) or (a>36 and a<47)then f.Heading=k*34
 elseif a>47 and a<69 then f.Heading=-k*43
 else f.Heading=0 end
end
-- Recorded AP roll-in took about two seconds. Limit the heading change
-- to three degrees a second and accept four more seconds for recognition.
local function pilotTurn(q,f)
 if q.age<36 or q.finished then return end
 local away=q.sites[1].y>0 and 1 or -1
 f.Heading=away*math.min(38,math.max(0,q.age-42)*3)
end
local function lure(q,f)
 -- Pilot notices the guard 3 s after emergence, then rolls in for 2 s.
 local towards=q.sites[1].y<0 and 1 or -1
 f.Heading=towards*math.min(31,math.max(0,q.age-13)*3,math.max(0,35-q.age)*3)
 if q.age>35 then pilotTurn(q,f)end
end
local function releaseTurn(q,f)
 if q.age>=45 and q.age<71 then f.Heading=q.sites[1].y>0 and 43 or -43
 else f.Heading=0 end
end
local function replay(q,f)
 if q.active==0 then return end
 local text=A.encode(q,q.age+32)
 local peer=A.new(q.dest,q.seed,q.day)
 local a=assert(A.decode(peer,text),text)
 A.sync(peer,a,0)
 assert(peer.active==q.active and peer.size and math.abs(peer.size-q.size)<.002)
 assert(peer.sites[peer.active].kind==q.sites[q.active].kind)
 assert(peer.taken==not not q.taken and peer.finished==not not q.finished)
 assert(math.abs(peer.x-q.x)<1 and math.abs(peer.y-q.y)<1 and math.abs(peer.z-q.z)<1)
 if q.event then
  assert(peer.mode==q.mode and not not peer.event.patrol==not not q.event.patrol)
  assert(peer.event.op==q.event.op and peer.event.result==q.event.result)
  local p=A.ecoRig(peer)
  local g=A.ecoRig(q)
  assert(math.abs(p.palm-g.palm)<.002 and math.abs(p.close-g.close)<.002)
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
for _,dt in ipairs({.036,.31})do
 local w,b,h=fly(82373,dt)
 assert(b['feed/miss'] and h=='swallow')
 local q,t,r=fly(82373,dt,steer)
 assert(t['feed/eaten'] and not r and q.finished,'could not lure or evade')
 for _,seed in ipairs({82373,82374})do
  q,t,r=fly(seed,dt,lure,replay)
  assert(t['feed/watch'] and t['feed/locked'] and t['feed/eaten'],'cannot lure using a real bank')
 end
 q,t,r=fly(82381,dt,nil,replay)
 assert(t['feed/eaten'] and t['snare/grip'] and r=='snare')
 q,t,r=fly(82381,dt,steer,replay)
 assert(t['snare/miss'] and q.finished and not r)
 for _,seed in ipairs({82381,82382})do
  q,t,r=fly(seed,dt,pilotTurn)
  assert(t['snare/miss'] and not r,'AP could not clear hand '..seed..' '..tostring(r))
 end
 q,t,r=fly(82376,dt,releaseTurn,replay)
 assert(t['pluck/stored'] and t['place/released'] and t['feed/eaten'] and q.finished and not r)
 assert(q.sites[1].kind==A.new(q.dest,q.seed).sites[1].kind,'stored star changed')
 q,t,r=fly(82386,dt,releaseTurn,replay)
 assert(t['feed/eaten'] and t['place/released'] and not r)
 assert(q.sites[1].kind~=A.new(q.dest,q.seed).sites[1].kind,'eaten star reused')
 q,t,r=fly(82386,dt)
 assert(t['place/released'] and r=='swallow','delivery has no teeth')
end
print('Flight: bait, miss, storage, release, replacement, real chase, grip, escape and snapshot checks OK')

-- Test rendered index buffers, not a second hand-authored collision sketch.
local env=setmetatable({Awake=A,V=function(x,y,z)return {X=x,Y=y,Z=z}end},{__index=_G})
assert(load(source('awakeCreature.lua'),'visitor','t',env))()
local function world(g,x,y,z)
 return g.x+g.r*(x*g.nx-y*g.sy-z*g.nz*g.cy),
        g.y+g.r*(x*g.ny+y*g.cy-z*g.nz*g.sy),g.z+g.r*(x*g.nz+z*g.cp)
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
for _,op in ipairs({'snare','pluck','place','feed'})do
 local q={age=op=='snare' and 21 or 13,event={op=op,at=0,x=9000,y=-350,z=2178,heading=-47,result='locked'}}
 local g=A.ecoRig(q)
 local part=g.feed and 'arms' or 'hand'
 local mesh=A.visitorSurface(g,part)
 validMesh(mesh)
 validMesh(A.visitorSurface(g,g.feed and 'bell' or 'portal'))
 for i,line in ipairs(A.limbs(g))do
  local offset=g.feed and 0 or (#A.palmShape+1)*45
  local count=g.feed and 12 or 14
  for j=3,#line-1,4 do
   -- A ring's opposing vertices lie on either side of the swept solid.
   local k=offset+((i-1)*#line+j-1)*count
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
q.size=0;q.taken=true;q.first=true;q.second=true;q.apron=8200
q.event={op='snare',result='grip',at=36,x=14600,y=0,z=2200,heading=36,touch=55.4}
f.X=q.dest-q.apron
A.advance(q,f,2)
assert(q.finished and q.event==nil and not q.captured and f.VS==0 and q.wind==0)
assert(not A.decode(q,'AX2 0 nan 5') and not A.decode(q,'AX2 '..string.rep('1',400)))
print('Meshes: both visitors, arm contacts, open centre, aperture, frame reuse and approach clear OK')
