-- Independent of UE bindings. Flight coordinates are metres in the moving
-- outside world, with +X along the route. All event times are game seconds.
local Awake={}
do
 local A=Awake
 local sin,cos,sqrt,abs,atan,min,max=math.sin,math.cos,math.sqrt,math.abs,math.atan,math.min,math.max
 local rad,deg,pi=math.rad,math.deg,math.pi
 local function clamp(x,lo,hi)return max(lo,min(hi,x))end
 local function ramp(a,b,t)
  local u=clamp((t-a)/(b-a),0,1)
  return u*u*(3-2*u)
 end
 local function steer(a,target,rate)
  return a+clamp((target-a+180)%360-180,-rate,rate)
 end
 A.ramp=ramp
 A.clamp=clamp
 -- Dimensions of each skull and its bite in flight metres. The texture
 -- baker consumes this same catalogue. Eye and jaw shape are model space.
 A.radius=1500
 A.deep=788
 A.rest=68
 A.warn=6640
 A.forms={}
 local fields={}
 for line in awakeCatalogue:gmatch('[^\r\n]+')do
  if #fields==0 then
   for key in line:gmatch('[^,]+')do fields[#fields+1]=key end
  else
   local item,k={},1
   for cell in line:gmatch('[^,]+')do
    item[fields[k]]=tonumber(cell) or cell
    k=k+1
   end
   assert(k==#fields+1 and item.width>0 and item.width<1200,'bad planet catalogue')
   A.forms[#A.forms+1]=item
  end
 end
 function A.gape(age)
  -- Discrete animation samples are shared by the rendered jaw and probes.
  return .048+.952*math.floor(.5+64*ramp(9.8,20,age))/64
 end
 function A.lips(form,y,open)
  local t=clamp(y/form.width,-1,1)
  local upper=form.crown+form.arc*t^2+form.grin*t^8+11*sin(7*t)+7*sin(15*t)
  upper=upper*(1-ramp(form.width,form.width+300,abs(y)))
  return upper,upper-open*form.drop*(1-t*t)^form.curve
 end
 function A.fangs(form,lower)
  local count=math.floor(form.width/(lower and 27 or 39))
  return count,form.width*1.92/count
 end
 function A.tooth(form,i,lower)
  local count,step=A.fangs(form,lower)
  local p=i*37.39+(lower and 7 or 0)
  local y=(i+.5-count*.5+.091*sin(p))*step
  local size=form.tooth*(lower and .50 or 1)*(.96+.24*cos(p)+.31*sin(9*i+1))
  return y,step*(.42+.07*sin(p*2)),size*(1-(y/form.width)^2)^.62
 end
 -- Fixed stone ring cut into independent trapezoidal voussoirs. The
 -- section planes below are shared with the actual polyhedra in awakeMesh.
 function A.arch(seed,dest)
  local gate={x=math.floor(min(dest*.655,dest-9350)+.5),y=0,z=1230,tilt=(seed%2==1 and 1 or -1)*16,stones={}}
  local n=32
  for i=0,n-1 do
   local a=2*pi*i/n
   if sin(a)>-.91 and i~=3 and i~=4 and i~=13 and i~=22 then
    local t=math.tan(pi/n*(i%4==0 and .83 or .93))
    local b={a=a,c=cos(a),s=sin(a),slope=t,
     lo=1430+60*sin(i*9.1),hi=1760+140*cos(i*3.7),thick=98+60*sin(i*2.8+1),
     shift=67*sin(i*13.4),index=i}
    gate.stones[#gate.stones+1]=b
   end
  end
  return gate
 end
 function A.new(dest,seed,day,salt)
  local x=clamp(math.floor(dest*.36+.5),10200,25000)
  local side=seed%2==1 and -1 or 1
  local q={seed=seed,dest=dest,age=-1,active=0,gate=A.arch(seed,dest),wind=0}
  q.sites={{x=x,y=side*540},{x=x+1500,y=-5080*side},{x=x+2850,y=5550*side}}
  -- Three different sleepers per flight. Peers already replicate Day and
  -- Seed. Do not consume game RNG or depend on how often a client draws.
  q.day=day or 1
  -- Gameplay draws use a private host stream. Never advance the game's RNG.
  -- Supplying a salt from the log reproduces this flight for a given pilot path.
  q.dice=A.random(1+(seed*65537+q.day*1009+(salt or 0)*104729)%2147483646)
  q.look=q.dice()
  for i,s in ipairs(q.sites)do
   s.kind=1+(seed+q.day+({0,2,5})[i])%#A.forms
   s.initial=s.kind
  end
  return q
 end
 function A.stage(age)
  if age<0 then return 'buried' end
  if age<3 then return 'fault' end
  if age<17 then return 'rise' end
  if age<64 then return 'hunt' end
  if age<92 then return 'depart' end
  return 'gone'
 end
 function A.position(q,i)
  local a=q.sites[i]
  if q.active~=i then return a.x,a.y,A.rest,-90,180,-1,1 end
  -- The point of aim is the oral cavity, below the equator of the skull.
  local life=q.life or q.age
  return q.x,q.y,q.z,q.pitch+A.forms[a.kind].tilt*ramp(5.4,16.6,life),q.yaw,life,q.size or 1
 end
 -- Pick a crossing once, before the pilot takes evasive action. The
 -- shell has to clear its crater first. At a wide offset, heading towards
 -- the aircraft's current position would always leave the shell behind.
 function A.intercept(q,f,launch)
  local h=rad(f.Heading)
  local v=clamp(f.Speed or 115,40,200)
  local vx,vy=v*cos(h),v*sin(h)
  local x,y=f.X-q.x,f.Y-q.y
  -- A glancing approach is readable and leaves a shorter escape on one
  -- side. Other draws take the direct line. Commit once per launch.
  local bias=(q.dice()*2-1)*1130
  x,y=x-bias*sin(h),y+bias*cos(h)
  local best,aim=math.huge,0
  local reach=0
  for i=1,112 do
   local t=i*.5
   local age=t+(launch and 0 or 17)
   reach=reach+.5*ramp(13,20,age)*(67+20*ramp(20,39,age))
   local dx,dy=x+vx*t,y+vy*t
   local miss=sqrt(dx*dx+dy*dy)-reach
   if miss<best then best=miss;aim=deg(atan(dy,dx))end
   if miss<=0 then break end
  end
  q.course=aim
 end
 local function trigger(q,f)
  local nearest,dist,ready=nil,math.huge,false
  -- Distance along track buys time for a lateral intercept. Altitude
  -- affects rise, never eligibility. The three physical sockets stay put.
  local advance=A.encounter and clamp((f.Speed or 115)*(54+q.look*16),6300,10600) or A.warn
  if A.encounter and f.X<math.min(5000,q.sites[1].x-5600)then return end
  for i,s in ipairs(q.sites)do
   local dx,dy=s.x-f.X,s.y-f.Y
   local d=dx*dx+dy*dy
   local ok=d<A.warn^2
   if A.encounter then
    ok=dx>=-800 and abs(dy)<8000
    d=abs(dy)+math.max(0,dx)*.18
   end
   if ok and d<dist then
    nearest,dist=i,d
    ready=not A.encounter or dx<=advance+math.min(1500,abs(dy)*.6)
   end
  end
  if not nearest or not ready then return end
  local s=q.sites[nearest]
  q.active,q.age=nearest,0
  q.x,q.y,q.z=s.x,s.y,A.rest
  q.yaw=deg(atan(f.Y-s.y,f.X-s.x))
  q.course=q.yaw
  if A.encounter then
   q.wave=1;q.size=1;q.baseKind=s.kind
   A.intercept(q,f,true)
  end
  q.pitch=-90
  q.vz=0
  q.lift=clamp(f.Alt+120+clamp(f.VS or 0,-32,32)*14,1980,5100)
 end
 -- Course and gaze are different. The eye can follow a breaking aircraft;
 -- the mass cannot turn on the spot. A miss is survivable even at low speed.
 function A.step(q,f,dt)
  if q.active==0 then trigger(q,f);return end
  if q.finished then
   if q.nextX and f.X>=q.nextX then A.resume(q,f)end
   return
  end
  q.age=q.age+dt
  if A.encounter then return A.encounter(q,f,dt)end
  A.chase(q,f,dt,q.age)
 end
 function A.chase(q,f,dt,a)
  if a>=92 then return end
  local dx,dy=f.X-q.x,f.Y-q.y
  local d=sqrt(dx*dx+dy*dy)
  local goal=deg(atan(dy,dx))
  local facing=deg(atan(f.Alt+2-q.z,d))
  local hunt=ramp(13,20,a)
  if a<17 then
   q.z=A.rest+(q.lift-A.rest)*ramp(2.7,17,a)
   q.pitch=-90+(90+facing)*ramp(5.4,16.6,a)
   q.yaw=steer(q.yaw,goal,12*dt)
  elseif a<64 then
   q.yaw=steer(q.yaw,goal,12*dt)
   q.pitch=steer(q.pitch,facing,10*dt)
   local desired=clamp((math.max(f.Alt,1910)-q.z)*.38,-52,52)
   q.vz=q.vz+clamp(desired-q.vz,-12*dt,12*dt)
   q.z=q.z+q.vz*dt
  else
   q.pitch=steer(q.pitch,62,6*dt)
   q.z=q.z+dt*(20+418*ramp(64,75,a))
  end
  if a>17 and a<64 and not q.wave then
   -- Momentum keeps the launch bearing until the shell clears its rim.
   q.course=steer(q.course,goal,(d>2800 and .82 or .25)*dt)
  end
  local distance=dt*hunt*(67+20*ramp(20,39,a))*(1-ramp(64,80,a))
  q.x=q.x+distance*cos(rad(q.course))
  q.y=q.y+distance*sin(rad(q.course))
 end
 -- A finite wind vector in world space. It cannot hold an aircraft still,
 -- write pilot inputs or change the AP. The stock displacement runs as usual.
 function A.pull(q,f,dt)
  local a=q.life or q.age
  if q.taken or a<11 or a>72 then q.wind=0;return end
  local dx,dy,dz=q.x-f.X,q.y-f.Y,q.z-f.Alt
  local d=max(1,sqrt(dx*dx+dy*dy+dz*dz))
  local cp=cos(rad(q.pitch))
  local alignment=-(cp*(cos(rad(q.yaw))*dx+sin(rad(q.yaw))*dy)+sin(rad(q.pitch))*dz)/d
  local k=ramp(11,21,a)*(1-ramp(61,72,a))*ramp(.44,.94,alignment)*(1-ramp(1440,4200,d))
  q.wind=27*k
  if k>0 then
   f.X=f.X+q.wind*dt*dx/d
   f.Y=f.Y+q.wind*dt*dy/d
   f.VS=f.VS+clamp(dz*.009,-5,5)*k*dt
  end
 end
end

do
 local A=Awake
 local abs,cos,sin,sqrt,atan,pi,rad=math.abs,math.cos,math.sin,math.sqrt,math.atan,math.pi,math.rad
 local tau=2*pi
 function A.random(seed)
  return function()
   seed=(seed*48271)%2147483647
   return seed/2147483647
  end
 end
 local shells={}
 local ramp,min,max=A.ramp,math.min,math.max
 local function vertex(d,col,t,j)
  local y,r,form=col.y,col.r,d.form
  local ca,sa=cos(t),sin(t)
  local x,z=ca*r,sa*r
  -- Sunken orbits, bony ridges, a bridge, hollow cheeks and lower jaw.
  -- Holding the section's Y coordinate makes the surface at any given
  -- lateral station an exact polyline through the rendered triangles.
  local grain=sin(x*.015+y*.011)*cos(z*.016+y*.013)+.63*cos(y*.027-z*.035+x*.008)
  local rough=grain*7+5*sin(x*.039+y*.024+z*.011)
  local off=rough
  if x>0 then
   local u=abs(y)-form.eyeY
   local h=(z-form.eyeZ-form.brow*u-7*sin(.013*y))/form.eyeH
   local orbit=sqrt((u/form.eyeW)^2+(h*(h<0 and 1.22 or .94))^2)
   local brow=sqrt((u/(form.eyeW*1.28))^2+((h-.54)*.84)^2)
   local nose=(1-ramp(10,143,abs(y)))*(1-ramp(56,279,abs(z-116)))
   off=off-128*(1-ramp(.43,1.41,orbit))+32*(1-ramp(.2,1.32,abs(brow-1.1)))*ramp(0,1,h)+39*nose
   local cheek=ramp(280,720,abs(y))*(1-ramp(1070,1440,abs(y)))
   off=off-109*cheek*(1-ramp(12,397,abs(z+548)))
   if z<0 then
    off=off+105*(1-ramp(54,420,abs(z+1040)))*(1-ramp(320,908,abs(y)))
   end
   -- Exact shared boundary with the gum strips, even near the two dimples.
   local lip=z>col.hi and col.hi or col.lo
   off=rough+(off-rough)*ramp(0,365,x)
   off=off*ramp(0,141,sqrt((z-lip)^2+max(0,abs(y)-form.width)^2))
  end
  -- The jaw narrows below the round cranial mass. Blend round the back
  -- so the two sides of the same meridian agree while the head rolls.
  local mask=ramp(-736,220,x)*ramp(304,775,-z)*ramp(0,240,col.lo-z)
  local strength=form.name=='ash' and 1 or form.name=='ochre' and .78 or .35
  off=off-strength*mask*(198*ramp(312,808,abs(y))-62)
  if j==0 or j==d.m then off=0 end
  local scale=1+off/A.radius
  local v=.5+(t+.58*sin(t))/tau
  return {X=x*scale,Y=y,Z=z*scale,U=col.u,V=v}
 end
 local function hinge(d,col,open)
  local _,lo=A.lips(d.form,col.y,open)
  col.lo=lo
  local endAngle=math.asin(A.clamp(lo/max(1,col.r),-.999,.999))
  for j=d.hinge+1,d.m do
   local t=(j-d.hinge)/(d.m-d.hinge)
   local theta=-1.24+(endAngle+1.24)*t
   local p=vertex(d,col,theta,j)
   -- Keep the same rock attached to the jaw while it pivots.
   if col[j]then p.V=col[j].V end
   col[j]=p
  end
 end
 function A.shell(kind,open)
  open=open or 1
  local d=shells[kind]
  if not d then
   local form=A.forms[kind]
   -- Split the back seam to avoid interpolating across the entire atlas.
   d={form=form,cols={},n=112,edge=22,back=58,hinge=81,m=98}
   local limit=math.asin(form.width/A.radius)
   local step=(.5*pi-limit)/d.edge
   for i=0,d.n do
    local phi=i<d.edge and -.5*pi+step*i or i>d.n-d.edge and .5*pi-step*(d.n-i)
     or (2*(i-d.edge)/(d.n-2*d.edge)-1)*limit
    local y,r=A.radius*sin(phi),A.radius*cos(phi)
    if i==d.edge then y=-form.width elseif i==d.n-d.edge then y=form.width end
    local hi,lo=A.lips(form,y,1)
    local col={r=r,y=y,u=.5+(2*phi+.27*sin(2*phi))/tau,hi=hi,lo=lo}
    d.cols[i]=col
    local start=math.asin(A.clamp(hi/max(1,r),-.999,.999))
    for j=0,d.back do
     local t=j/d.back
     col[j]=vertex(d,col,start+(pi-start)*(.26*t+.74*t*t),j)
    end
    for j=d.back+1,d.hinge do
     local t=(j-d.back)/(d.hinge-d.back)
     col[j]=vertex(d,col,-pi+(pi-1.24)*t,j)
    end
    hinge(d,col,1)
   end
   d.gape=1
   shells[kind]=d
  end
  if d.gape~=open then
   for i=d.edge+1,d.n-d.edge-1 do hinge(d,d.cols[i],open)end
   d.gape=open
  end
  return d
 end
 local function column(d,y)
  local a,b=0,d.n
  while b-a>1 do
   local i=(a+b)//2
   if y>=d.cols[i].y then a=i else b=i end
  end
  local left,right=d.cols[a],d.cols[b]
  return left,right,A.clamp((y-left.y)/(right.y-left.y),0,1)
 end
 local function slice(a,b,t)return a.X+(b.X-a.X)*t,a.Z+(b.Z-a.Z)*t end
 -- Distance to the first face on the section ray. A missing intersection
 -- at the front is the unobstructed gap between upper and lower lips.
 function A.reach(kind,x,y,z,open)
  local d=A.shell(kind,open)
  local a,b,h=column(d,y)
  local r=sqrt(x*x+z*z)
  if r<.00001 then return A.radius end
  local u,v=x/r,z/r
  local px,pz=slice(a[0],b[0],h)
  local l=u*pz-v*px
  for j=1,d.m do
   local qx,qz=slice(a[j],b[j],h)
   local t=u*qz-v*qx
   if l<.0001 and t>-.0001 and t-l>.000001 then
    local mx,mz=slice(a[j-1],b[j],h)
    local m=u*mz-v*mx
    if m>=0 and m-l>.000001 then qx,qz,t=mx,mz,m
    elseif t-m>.000001 then px,pz,l=mx,mz,m end
    local w=(px*qz-pz*qx)/(t-l)
    if w>0 then return sqrt(w*w+y*y)end
   end
   px,pz,l=qx,qz,t
  end
 end
 -- Lip at the actual rendered column, including linear interpolation
 -- between vertices. Positive X points out of the face.
 function A.lip(d,y,lower)
  local a,b,h=column(d,y)
  local j=lower and d.m or 0
  return slice(a[j],b[j],h)
 end
 -- The recess narrows towards a dark deep palate. All sections on the
 -- left and right meet at the corners, with solid gum behind each tooth.
 function A.palate(d,y,lower,x)
  local px,pz=A.lip(d,y,lower)
  local k=A.clamp((px-x)/max(1,px-A.deep),0,1)
  local top,base=A.lips(d.form,y,d.gape)
  local mid=(top+base)*.5
  return mid+(pz-mid)*(1-.41*k)+k*.268*(top-base)
 end
 local function stone(g,x,y,z,r)
  x,y,z=x-g.x,y-g.y,z-g.z
  if abs(x)>850+r or abs(y)>2000+r or abs(z)>2000+r then return false end
  local c,s=cos(rad(g.tilt)),sin(rad(g.tilt))
  x,z=x*c+z*s,z*c-x*s
  for _,b in ipairs(g.stones)do
   if abs(x-b.shift)<=b.thick+r then
    local h=y*b.c+z*b.s
    if h>=b.lo-r and h<=b.hi+r and abs(z*b.c-y*b.s)<=h*b.slope+r then return true end
   end
  end
  return false
 end
 A.stone=stone
 local function contact(q,i,x,y,z,pad)
  local cx,cy,cz,pitch,yaw,age,size=A.position(q,i)
  if size<=0 then return end
  x,y,z,pad=(x-cx)/size,(y-cy)/size,(z-cz)/size,pad/size
  local d2=x*x+y*y+z*z
  if age>=92 or d2>(A.radius+150+pad)^2 then return end
  local c,s=cos(rad(yaw)),sin(rad(yaw))
  x,y=x*c+y*s,y*c-x*s
  c,s=cos(rad(pitch)),sin(rad(pitch))
  x,z=x*c+z*s,z*c-x*s
  local open=A.gape(age)
  local kind=q.sites[i].kind
  local form=A.forms[kind]
  local d=A.shell(kind,open)
  if x>0 and abs(y)<form.width-pad then
   local top=A.palate(d,y,false,x)
   local low=A.palate(d,y,true,x)
   if z>low+pad and z<top-pad then
    if d2>(A.radius+pad)^2 then return end
    -- Check tapered stone teeth only within the thickness of the gums.
    -- The roots recede behind the outer lip as the jaw opens.
    for index=0,1 do
     local lower=index==1
     local px=A.lip(d,y,lower)
     local depth=px-x
     if depth>=16-pad and depth<=106+pad then
      local count,step=A.fangs(form,lower)
      local k=math.floor(y/step+count*.5)
      for j=max(0,k-1),min(count-1,k+1)do
       local cy,half,len=A.tooth(form,j,lower)
       local width=1-max(0,abs(cy-y)-pad)/half
       local reach=min(1,(depth-16+pad)/49,(106+pad-depth)/41,width)
       local gap=lower and z-low or top-z
       if reach>0 and gap<pad+len*reach*open then return 'stone' end
      end
     end
    end
    if x<=A.deep+pad then return 'swallow' end
    return 'inside'
   end
  end
  if d2<(A.radius-260)^2 then return 'stone' end
  local r=A.reach(kind,x,y,z,open) or A.radius
  if d2<=(r+pad)^2 then return 'stone' end
 end
 A.contact=contact
 -- Metres, sampled from the R17 outer skin, AMV wing tips and upper tail.
 -- Wing and tail contacts matter especially in a bank through a stone gap.
 local probes={{0,0,2.3,3.25},{17,0,2.7,2.7},{-15,0,3.4,2.7},{-20.6,0,10.7,.65}}
 for _,s in ipairs({-1,1})do
  probes[#probes+1]={-9.05,s*22.16,3.6,1.1}
  probes[#probes+1]={-4,s*14,1.5,2.1}
  probes[#probes+1]={1,s*8.8,.7,2}
 end
 function A.hits(q,f)
  local hitting={}
  for i=1,#q.sites do
   local x,y,z=A.position(q,i)
   if (f.X-x)^2+(f.Y-y)^2+(f.Alt-z)^2<1680^2 then hitting[#hitting+1]=i end
  end
  local near=abs(f.X-q.gate.x)<950
  local rig=A.nearRig and A.nearRig(q,f)
  if not rig and not near and #hitting==0 then return end
  local hc,hs=cos(rad(f.Heading)),sin(rad(f.Heading))
  local pc,ps=cos(rad(f.Pitch)),sin(rad(f.Pitch))
  local rc,rs=cos(rad(f.Roll)),sin(rad(f.Roll))
  local result
  for _,k in ipairs(probes)do
   local x,y,z,r=k[1],k[2],k[3],k[4]
   y,z=y*rc+z*rs,z*rc-y*rs
   x,z=x*pc-z*ps,x*ps+z*pc
   x,y,z=f.X+x*hc-y*hs,f.Y+x*hs+y*hc,f.Alt+z
   if near and stone(q.gate,x,y,z,r) then return 'arch' end
   if rig then
    local hit=A.rigContact(rig,x,y,z,r)
    if hit then return hit end
   end
   for _,i in ipairs(hitting)do
    local h=contact(q,i,x,y,z,r)
    if h and h~='inside' then return h end
    result=h or result
   end
  end
  return result
 end
 function A.advance(q,f,t)
  local prev=q.last
  local dt=prev and math.max(0,t-prev.t) or 0
  local u={t=t,X=f.X,Y=f.Y,Alt=f.Alt,Heading=f.Heading,Pitch=f.Pitch,Roll=f.Roll}
  if not prev then prev=u end
  local distance=sqrt((prev.X-u.X)^2+(prev.Y-u.Y)^2+(prev.Alt-u.Alt)^2)
  -- Substep relative motion so low frame rates cannot skip a thin segment.
  local moving=q.event and 850 or 270
  local n=A.clamp(math.ceil((distance+dt*moving)/9),1,240)
  local probe={Heading=u.Heading,Roll=u.Roll,Pitch=u.Pitch,Speed=f.Speed or 115,VS=f.VS or 0}
  local h
  for j=1,n do
   local v=j/n
   probe.X=prev.X+(u.X-prev.X)*v
   probe.Y=prev.Y+(u.Y-prev.Y)*v
   probe.Alt=prev.Alt+(u.Alt-prev.Alt)*v
   A.step(q,probe,dt/n)
   h=q.captured or A.hits(q,probe)
   if h and h~='inside' then break end
  end
  q.last=u
  if not h or h=='inside' then
   A.pull(q,f,min(dt,.2))
   if A.drag then A.drag(q,f,min(dt,.2))end
  end
  return h
 end
end
