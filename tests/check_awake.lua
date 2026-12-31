-- Run in the repository root with Lua 5.4. No engine or game data required.
local file=assert(io.open('APBU-A380/CabinLab/src/awake.lua','r'))
local cat=assert(io.open('APBU-A380/CabinLab/src/awake_catalog.csv','r'))
local A=assert(load('local awakeCatalogue=...\n'..file:read('*a')..'\nreturn Awake'))(cat:read('*a'))
cat:close()
file:close()
local mesh=assert(io.open('APBU-A380/CabinLab/src/awakeMesh.lua','r'))
local env=setmetatable({Awake=A,V=function(x,y,z)return {X=x,Y=y,Z=z}end},{__index=_G})
assert(load(mesh:read('*a'),'gate','t',env))()
mesh:close()
local function plane(x,y,z)
 return {X=x,Y=y,Alt=z,VS=0,Heading=0,Pitch=0,Roll=0}
end
local function cross(seed,alt)
 local q=A.new(45000,seed)
 A.advance(q,plane(q.gate.x-800,0,alt),0)
 return A.advance(q,plane(q.gate.x+800,0,alt),.42)
end
for _,seed in ipairs({82373,82374})do
 local q=A.new(45000,seed)
 local g=q.gate
 assert(g.x==29475 and q.sites[1].x==16200)
 assert(not cross(seed,1230),'centre of arch blocked')
 assert(cross(seed,2870)=='arch','top of arch missed')
 assert(not cross(seed,3520),'space above arch blocked')
 local t=math.rad(g.tilt)
 -- The UV charts duplicate shared edges. Verify every rendered triangle
 -- stays on one of its stone's six collision planes for both inclinations.
 local pts,indices,uv=A.stoneMesh(g)
 assert(#pts==#g.stones*64 and #pts==#uv and #indices==#g.stones*26*12)
 for i=1,#indices,3 do
  local n=indices[i]//64
  local b=g.stones[n+1]
  local x,y,z=0,0,0
  for j=i,i+2 do
   local k=indices[j]
   assert(k//64==n)
   local p,u=pts[k+1],uv[k+1]
   assert(math.floor(u.X*4)==b.index%4 and math.floor(u.Y*8)==b.index//4)
   x=x+p.X/3;y=y+p.Y/3;z=z+p.Z/3
  end
  local h=y*b.c+z*b.s
  local dist=math.min(b.thick-math.abs(x-b.shift),h-b.lo,b.hi-h,h*b.slope-math.abs(z*b.c-y*b.s))
  assert(math.abs(dist)<1e-6,'visual gate drifted from collision')
  assert(A.stone(g,g.x+math.cos(t)*x-math.sin(t)*z,y,g.z+math.sin(t)*x+math.cos(t)*z,1e-6))
 end
 for _,b in ipairs(g.stones)do
  local h=(b.lo+b.hi)/2
  local x=g.x+math.cos(t)*b.shift-math.sin(t)*b.s*h
  local z=g.z+math.sin(t)*b.shift+math.cos(t)*b.s*h
  assert(A.stone(g,x,b.c*h,z,0))
 end
end
-- Probe the actual two triangles in each cell, including the back seam,
-- the holes above and below the teeth and the moving hinge.
assert(#A.forms==6)
local roster={}
for day=1,#A.forms do
 local leg=A.new(45000,82373,day)
 local second=A.new(45000,82373,day)
 local seen={}
 for i,site in ipairs(leg.sites)do
  assert(not seen[site.kind] and second.sites[i].kind==site.kind)
  seen[site.kind]=true
 end
 assert(not roster[leg.sites[1].kind]);roster[leg.sites[1].kind]=true
end
for kind,form in ipairs(A.forms)do
 local q=A.new(45000,82372+kind)
 assert(q.sites[1].kind==kind and q.sites[2].kind~=kind and q.sites[3].kind~=kind)
 q.active,q.age,q.x,q.y,q.z,q.pitch,q.yaw=1,25,0,0,0,-form.tilt,0
 for _,open in ipairs({A.gape(-1),A.gape(14),1})do
  local d=A.shell(kind,open)
  for i=1,d.n-2,5 do
   local a,b=d.cols[i],d.cols[i+1]
   for j=1,d.m,2 do
    for _,t in ipairs({{a[j-1],b[j-1],b[j]},{a[j-1],a[j],b[j]}})do
     local x,y,z=(t[1].X+t[2].X+t[3].X)/3,(t[1].Y+t[2].Y+t[3].Y)/3,(t[1].Z+t[2].Z+t[3].Z)/3
     local r=A.reach(kind,x,y,z,open)
     assert(r and math.abs(r-math.sqrt(x*x+y*y+z*z))<.01,kind..'/'..i..'/'..j)
    end
   end
  end
 end
 local d=A.shell(kind)
 assert(A.contact(q,1,1340,0,-339,1)=='inside')
 local n=A.fangs(form,false)
 local y,_,tooth=A.tooth(form,n//2,false)
 local x=A.lip(d,y,false)-65
 local z=A.palate(d,y,false,x)-tooth*.85
 assert(A.contact(q,1,x,y,z,1)=='stone')
 assert(A.contact(q,1,A.deep,0,-263,1)=='swallow')
 assert(A.contact(q,1,-1420,0,0,1)=='stone')
 assert(A.contact(q,1,1600,0,0,1)==nil)
 assert(A.contact(q,1,1410,form.eyeY,form.eyeZ,0)==nil)
 assert(A.contact(q,1,1230,form.eyeY,form.eyeZ,0)=='stone')
 q.age=0;q.pitch=0
 assert(A.contact(q,1,1340,0,-339,1)=='stone')
end
for i=1,3 do
 local leg=A.new(45000,82373)
 local site=leg.sites[i]
 A.step(leg,plane(site.x-6150,site.y*1.2,1800),0)
 assert(leg.active==i)
end
for kind=1,#A.forms do
 for _,dt in ipairs({.016,.08,.35})do
  local leg=A.new(45000,82372+kind)
  local f=plane(9310,0,2360)
  local mouth,hit=false,nil
  for j=0,math.ceil(60/dt)do
   local h=A.advance(leg,f,j*dt)
   if h=='inside'then mouth=true elseif h then hit=h;break end
   f.X=f.X+dt*115
  end
  assert(mouth and hit=='swallow' and leg.age>32 and leg.age<39,kind..' at '..leg.age..' '..tostring(hit))
 end
end
local leg=A.new(45000,82373)
local f=plane(9600,0,2360)
A.advance(leg,f,0)
for j=1,1000 do
 f.Heading=j>40 and j<315 and 44 or 0
 f.X=f.X+11.5*math.cos(math.rad(f.Heading))
 f.Y=f.Y+11.5*math.sin(math.rad(f.Heading))
 assert(not A.advance(leg,f,.1*j))
end
assert(A.stage(leg.age)=='gone' and leg.wind==0)
print('Awake: gate solids and gaps, six shells and jaws, three distinct nests, pursuit, escape OK')
