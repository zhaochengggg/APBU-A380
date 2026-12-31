-- One real prey slot, one visitor at a time. Distances are flight metres.
-- The host alone chooses targets and commits catches. A viewer needs only
-- the current grip, flight clock and target, even after joining mid-meal.
do
 local A=Awake
 local sin,cos,rad,deg,sqrt=math.sin,math.cos,math.rad,math.deg,math.sqrt
 local abs,min,max=math.abs,math.min,math.max
 local ramp,clamp=A.ramp,A.clamp
 -- A banked A380 takes about 15 s to achieve a 38 degree turn. A pilot
 -- needs to see the opening, decide and roll before the grasp closes.
 local reachDelay=8
 local function graspClock(t)
  local reach=11.4+reachDelay
  return t<reach and t*11.4/reach or t-reachDelay
 end
 -- The hunting flank is visible before the pilot needs to bank.
 -- Both timelines advance monotonically, including a missed interception.
 -- The three sleepers use offsets 0, 2 and 5. Keep a fourth colour ready.
 function A.reserveKind(q)return 1+(q.seed+q.day+3)%#A.forms end
 local function huntClock(e,t)
  if not e.patrol then return t end
  return t<12.6 and t*.5 or t-6.3
 end
 A.huntClock=huntClock
 local function axis(e)
  local h=rad(e.heading)
  local p=rad(e.op=='snare' and 7 or e.patrol and 12 or e.op=='feed' and 28 or 24)
  local cp,sp,cy,sy=cos(p),sin(p),cos(h),sin(h)
  return cp*cy,cp*sy,sp,cp,cy,sy
 end
 local function radial(e,d)
  local x,y,z=axis(e)
  return e.x+x*d,e.y+y*d,e.z+z*d
 end
 local function travel(e,t)
  if e.op=='feed' then return 2.13*ramp(14,23,t)end
  if e.op=='place' then return 3.26*(1-ramp(2,12,t))end
  return 3.26*ramp(14,23,t)
 end
 local function sizeAt(e,t)
  if e.op=='feed' then return 1-ramp(.51,2.08,travel(e,t))end
  return 1-ramp(1.83,3.04,travel(e,t))
 end
 local function carry(q,e,t)
  q.x,q.y,q.z=radial(e,A.radius*travel(e,t))
  q.size=sizeAt(e,t)
 end
 A.syncCarry=carry
 -- A visitor targets a world position. The hand aimed at a plane commits
 -- before it descends; it never follows the camera or corrects a miss.
 local function visit(q,op,f,side,patrol)
  local e={op=op,at=q.age,x=q.x,y=q.y,z=q.z,heading=side*57,result='seek'}
  local h=rad(f.Heading)
  if op=='snare' then
   local lead=clamp(f.Speed,40,200)*(12.4+reachDelay)
   e.x=f.X+lead*cos(h);e.y=f.Y+lead*sin(h)
   e.z=clamp(f.Alt+clamp(f.VS,-32,32)*(11+reachDelay),850,5100)
   e.heading=f.Heading+side*36
  elseif op=='place' then
   -- Commit to a point on this heading before the hand appears. Include
   -- motion while the fingers open. Do not steer the portal after a turn.
   local lead=clamp(f.Speed,65,180)*(44+q.dice()*9)
   local offset=side*(530+q.dice()*620)
   local ahead=f.X+lead*cos(h)-offset*sin(h)
   if ahead<f.X+3250 or abs(ahead-q.gate.x)<2450 or ahead>q.dest-q.apron-3500 then return end
   for _,site in ipairs(q.sites)do if abs(ahead-site.x)<2900 then return end end
   e.x=ahead;e.y=f.Y+lead*sin(h)+offset*cos(h)
   e.z=clamp(f.Alt+clamp(f.VS,-28,28)*16+320,2320,5100)
   e.heading=f.Heading+side*57
   -- Freeze the intercept at the opening, not thirteen seconds later
   -- when the hand lets go. An early bank must not be retargeted.
   e.track={X=f.X+13*f.Speed*cos(h),Y=f.Y+13*f.Speed*sin(h),Heading=f.Heading,Speed=f.Speed}
   local star=q.sites[q.active]
   if not q.stored then
    star.kind=star.kind==q.baseKind and A.reserveKind(q) or q.baseKind
   end
   q.stored=false
   q.yaw=deg(math.atan(f.Y-e.y,f.X-e.x))
   q.pitch=-9;q.life=17;q.vz=0
   carry(q,e,0)
  elseif patrol then
   -- An unbaited hunter patrols the other lip of the fault. Cross towards
   -- its side while the star is rising and it can intercept the pursuit.
   e.x=q.x-640;e.y=f.Y+side*3380;e.z=clamp(f.Alt+270,2100,5100)
   e.patrol=true;e.heading=side*22
   e.result='watch'
  end
  q.event=e
 end
 local function grasp(q,e,f,t)
  local d2=(f.X-e.x)^2+(f.Y-e.y)^2+(f.Alt-e.z)^2
  if e.result=='seek' and t>=11.4 then
   if d2<(A.gripRadius*.76)^2 and t<13.5 then
    e.result='grip';e.touch=q.age
   elseif t>=13.5 then e.result='miss' end
  end
  if e.result=='grip' then
   local elapsed=q.age-e.touch
   if d2>(A.gripRadius*.91)^2 then e.result='free'
   elseif elapsed>=2.35 then
    e.result='caught';q.captured='snare'
   end
  end
 end
 A.gripRadius=385
 function A.drag(q,f,dt)
  local e=q.event
  if not e or e.result~='grip' then return end
  -- Resist forward motion and lift towards the knuckles. The original
  -- flight model still handles throttle, attitude, AP and vertical speed.
  local h=rad(f.Heading)
  local k=ramp(0,.45,q.age-e.touch)
  local u=dt*k
  local brake=min(63,(f.Speed or 115)*.55)
  f.X=f.X+u*(clamp((e.x-f.X)*.13,-24,24)-brake*cos(h))
  f.Y=f.Y+u*(clamp((e.y-f.Y)*.13,-24,24)-brake*sin(h))
  f.VS=f.VS+u*clamp(8+(e.z-f.Alt)*.032,0,12)
 end
 local function update(q,e,f,dt)
  local t=q.age-e.at
  if e.op=='snare' then
   t=graspClock(t)
   grasp(q,e,f,t)
   if t>=21 then q.event=nil end
   return
  end
  if e.op=='place' then
   if e.result=='seek' then
    carry(q,e,t)
    if t>=13 then
     e.result='released'
     q.taken=false;q.release=q.age
     A.intercept(q,e.track,false)
     q.yaw=deg(math.atan(f.Y-q.y,f.X-q.x));q.pitch=deg(math.atan(f.Alt-q.z,math.max(1,q.x-f.X)))
    end
   end
   if t>=21 then q.event=nil end
   return
  end
  t=huntClock(e,t)
  if e.result=='watch' then
   -- Look along the actual flight path, not just the pilot's current Y.
   local cross=(f.Y-e.y+sin(rad(f.Heading))*f.Speed*11)*(e.heading>0 and 1 or -1)+3380
   if t<=6.3 and cross>365 then e.result='seek'
   elseif t>6.3 then e.result='miss' end
  end
  if e.result=='seek' then
   local dx,dy,dz=q.x-e.x,q.y-e.y,q.z-e.z
   local dist=sqrt(dx*dx+dy*dy+dz*dz)
   local w=min(1,dt*995/max(.01,dist))
   e.x=e.x+w*dx;e.y=e.y+w*dy;e.z=e.z+w*dz
   if t>=13 then
    if dist<140 then
     e.x,e.y,e.z=q.x,q.y,q.z
     e.result='locked';q.taken=true;q.wind=0
    else e.result='miss' end
   end
  end
  if e.result=='locked' then
   carry(q,e,t)
   q.pitch=q.pitch+dt*4.5
   if q.size==0 then e.result=e.op=='feed' and 'eaten' or 'stored' end
  end
  if t>=27 or e.result=='miss' and t>=19 then q.event=nil end
 end
 -- Travel, not a repeating clock, opens the next opportunity. Leave an
 -- undisturbed interval after a miss and reserve the normal APP descent.
 local function finish(q,f)
  q.event=nil;q.taken=true;q.size=0;q.finished=true;q.wind=0
  q.nextX=nil
  local last=q.dest-16500
  local room=last-f.X
  if room<11100 then return end
  local gap=6900+q.dice()*math.min(room-10700,13400)
  local x=f.X+gap
  -- Approaching the arch should never require a simultaneous hand dodge.
  if x>q.gate.x-7600 and x<q.gate.x+1600 then x=q.gate.x+1600+q.dice()*2100 end
  if x+3800<last then q.nextX=x end
 end
 function A.resume(q,f)
  q.nextX=nil
  if f.X+3800>=q.dest-16500 or abs(f.X-q.gate.x)<1500 then return end
  q.age=0;q.life=0;q.wave=q.wave+1
  q.finished=false;q.finalSent=nil;q.sent=nil;q.sentState=nil
  q.px,q.py,q.pz,q.pp,q.ph=nil,nil,nil,nil,nil
  q.release=nil;q.check=nil;q.visited=nil;q.captured=nil;q.inside=nil
  q.attempted=true
  local side=q.dice()<.5 and -1 or 1
  local deliver=q.stored or q.dice()<(q.lastOp=='snare' and .88 or .55)
  if deliver and f.X+8800<q.dest-16500 then visit(q,'place',f,side)end
  if not q.event then visit(q,'snare',f,side)end
 end
 local function visitor(q,f)
  local side=q.dice()<.5 and -1 or 1
  local roll=q.dice()
  -- No prescribed chain. A hungry predator can head for the prey or
  -- patrol a flank. A live star may also get a completely clear run.
  if roll<.28 then visit(q,'pluck',f,side)
  elseif roll<.56 then visit(q,'feed',f,side)
  elseif roll<.79 then visit(q,'feed',f,side,true)end
 end
 function A.encounter(q,f,dt)
  local age=q.age
  if not q.size then q.size=1 end
  local endX=q.dest-q.apron
  if f.X>=endX or age>=148 then finish(q,f);return end
  if not q.taken then
   q.life=q.release and age-q.release+17 or age
   A.chase(q,f,dt,q.life)
   if q.life>=92 then q.size=0;q.taken=true end
  end
  local e=q.event
  if e then
   update(q,e,f,dt)
   if q.event then return end
   q.lastOp=e.op
   if e.result=='stored' then q.stored=true end
   if e.op=='snare' then finish(q,f);return end
   if e.op=='place' then q.visited=nil;q.check=nil end
  end
  if q.size>0 and not q.taken then
   if not q.visited then
    q.check=q.check or age+(q.release and 1+q.dice()*6 or 5+q.dice()*10)
    if age>=q.check then
     q.visited=true;q.check=nil
     if f.X+3700<endX then visitor(q,f)end
    end
   end
   return
  end
  -- Reassess after a catch. A stored star can be returned, a swallowed
  -- one cannot. A hand may instead grab the plane, or nothing may follow.
  if q.attempted or (q.life or 0)>=92 or f.X+3800>=endX then finish(q,f);return end
  if not q.check then q.check=age+1+q.dice()*9 end
  if age<q.check then return end
  q.check=nil;q.attempted=true
  local side=q.dice()<.5 and -1 or 1
  local roll=q.dice()
  if roll<(q.stored and .53 or .27) then visit(q,'place',f,side)
  elseif roll<.72 and not (f.X>q.gate.x-6400 and f.X<q.gate.x+1200) then visit(q,'snare',f,side)end
  if not q.event then finish(q,f)end
 end
 -- Pose around a local X axis pointing back into the aperture.
 function A.ecoRig(q)
  local e=q.event
  if not e then return end
  local t=q.age-e.at
  local fed=e.op=='feed'
  local snare=e.op=='snare'
  local drop=e.op=='place'
  local appear=ramp(0,3,t)
  if snare then t=graspClock(t)else t=huntClock(e,t)end
  local r=snare and A.gripRadius or A.radius
  local nx,ny,nz,cp,cy,sy=axis(e)
  local enter=ramp(2,11.4,t)
  local close=ramp(7.7,13.35,t)
  local back=ramp(14,23,t)
  local gone=ramp(22,26.9,t)
  local palm,fold=4.66*(1-enter),1
  if fed then
   local escape=e.result=='miss' and ramp(7,19,t) or ramp(21,27,t)
   palm=8.2*(1-ramp(-1,11,t))+9*escape
   fold=ramp(0,6,t)*(1-escape)
   close=close*(1-ramp(21,26,t))
  elseif drop then
   palm=travel(e,t)+4.66*ramp(15,19.8,t)
   close=1-ramp(12,16,t);gone=ramp(17,21,t)
  elseif snare then
   palm=palm+4.66*ramp(15,19.7,t)
   close=ramp(8,14,t)*(1-ramp(14.5,17,t));gone=ramp(17,21,t)
  else palm=palm+back*3.26+1.40*ramp(22,25,t) end
  -- The outermost fingertips must fit through the actual opening.
  -- Unfurl only once all the phalanges have cleared the bright rim.
  if not fed then close=max(close,ramp(1.65,2.65,palm))end
  return {op=e.op,t=q.age-e.at,motion=t,feed=fed,gripping=e.result=='grip',r=r,x=e.x,y=e.y,z=e.z,nx=nx,ny=ny,nz=nz,
    cp=cp,cy=cy,sy=sy,palm=palm,close=close,fold=fold,portal=appear*(1-gone),
    pitch=deg(math.asin(nz)),heading=e.heading,
    meal=fed and e.result=='locked' and sizeAt(e,t) or 0,
    pursuing=fed and e.result=='seek', missed=fed and e.result=='miss',
    squeeze=snare and ramp(10.8,14,t)*(1-ramp(14.5,16,t)) or
     (drop or e.op=='pluck') and .56*(1-sizeAt(e,t)) or 0}
 end
end

do
 local A=Awake
 local sin,cos,pi,sqrt=math.sin,math.cos,math.pi,math.sqrt
 local abs,min,max=math.abs,math.min,math.max
 local ramp=A.ramp
 local function blend(a,b,t)return a+(b-a)*t end
 -- Four unequal fingers arch over the prey. An opposed thumb rises from
 -- the heel of the palm. Centre lines are cubic through the knuckle chain.
 local knuckles={{-.84,.87},{-.31,1.02},{.24,1.09},{.81,.96},{2.93,.88}}
 local function cubic(a,b,c,d,u)
  return b+.5*u*(c-a+u*(2*a-5*b+4*c-d+u*(3*(b-c)+d-a)))
 end
 local function digit(g,i)
  local k,length=knuckles[i][1],knuckles[i][2]
  if g.op=='snare' then
   -- Put the open palm across the windscreen before curling the fingers.
   k=k+(g.heading%360>180 and 1 or -1)*.76
  end
  local thumb=i==5
  local d=g.close
  local l=1-.65*g.squeeze
  local finger={}
  local function joint(x,dist,rad,yaw)
   local a=k+yaw
   finger[#finger+1]={x+g.palm,dist*sin(a),dist*cos(a),rad*(thumb and 1.21 or 1)}
  end
  local lean=(i-3)*.044
  joint(1.42,.39,.235,0)
  joint(1.19,.81,.253,lean)
  joint(.86,blend(1.43,1.08,d)*(.52+.48*l),.226,lean)
  joint(blend(.37,.11,d)*length,blend(1.88,1.23,d)*l,.193,lean-.043)
  joint(blend(-.025,-.57,d)*length,blend(2.25,1.08,d)*l,.147,lean-.082)
  joint(blend(-.42,-.998,d)*length,blend(2.49,.78,d)*l,.105,lean-.105)
  joint(blend(-.73,-1.19,d)*length,blend(2.53,.425,d)*l,.015,lean-.115)
  local nodes={}
  for j=1,6 do
   local a,b,c,y=finger[max(1,j-1)],finger[j],finger[j+1],finger[min(7,j+2)]
   for step=0,2 do
    local u=step/3
    local p={}
    for h=1,4 do p[h]=cubic(a[h],b[h],c[h],y[h],u)end
    p[4]=p[4]*(1-.068*sin(pi*u)^2)
    nodes[#nodes+1]=p
   end
  end
  nodes[#nodes+1]=finger[7]
  return nodes
 end
 A.armCount,A.armSides=8,12
 -- Stations along a muscular arm: open axial/radial position, curled
 -- axial/radial position, thickness. The first station is under the mantle.
 local arm={
  {1.94,1.22, 1.94,1.22,.156},{1.55,1.46, 1.55,1.44,.312},
  {1.26,1.74, 1.22,1.48,.268},{1.05,2.06, .88,1.39,.228},
  {.87,2.40, .51,1.26,.191},{.65,2.68, .12,1.16,.158},
  {.38,2.86,-.26,1.10,.128},{.12,3.145,-.57,.96,.102},
  {-.12,3.25,-.81,.77,.076},{-.31,3.12,-.99,.53,.046},
  {-.34,2.78,-1.06,.29,0}
 }
 local function tendril(g,i)
  local base=(i-.5)*2*pi/A.armCount
  local t=g.motion
  -- Phase and reach are functions of the arm index, not local randomness.
  -- Stagger the catch, then peel back as the prey disappears.
  local phase=i*2.39996
  local lag=.61*sin(phase*2+.34)
  local reach=sin(phase+1.8)
  local turn=(sin(phase+.65)>0 and 1 or -1)*(.249+.041*sin(.84*g.t+phase))
  local grip=g.missed and 0 or ramp(6.9+lag,12.94+lag,t)*(1-ramp(16.4+lag,21.8+lag,t))
  local pull=ramp(14,20,t)
  local meal=g.pursuing and 1 or g.meal
  local centre=2.13*ramp(14,23,t)
  if base>pi then base=base-2*pi end
  -- Clearance in the same folded, pitched frame as the rendered mesh.
  local floor=((min(1480,g.z*.59)-g.z)/g.r-g.palm*g.nz)/max(.001,g.fold)
  local p={}
  for j,s in ipairs(arm)do
   local u=(j-1)/(#arm-1)
   local wave=6.45*u-.85*g.t+phase
   -- One smooth return at the tip. Continuing the travelling wave here
   -- can cancel the turn and double a fingertip back through itself.
   local curl=ramp(.6,1,u)
   local arc=min(.6,u)
   local bend=.145*sin(6.45*arc-.85*g.t+phase)*arc+.096*sin(3.7*arc+phase)*sin(pi*arc)
   local open=base+bend*(1-.64*curl)+curl*turn
   local twist=blend(open,base+.91*u*u+.06*sin(wave)*u,grip)
   local x=blend(s[1]+u*(.39*sin(wave)-.41*reach),s[3]+pull*1.57*u,grip)
   local r=blend(s[2]+u*(.21*reach+.11*cos(wave)),s[4]*(1-.26*pull*u),grip)
   local radius=s[5]*(1+.045*sin(phase)+.029*sin(wave*1.5))
   p[j]={x,r,twist,radius}
  end
  local nodes={}
  local function append(x,r,a,radius)
   -- Preserve angular order while fitting around both the floor and
   -- the moving meal. The tube skin has up to 4.05% surface relief.
   local cap=floor+1.042*radius
   x=max(x,cap/g.nz)
   if meal>0 then
    local dx=g.palm+x-centre
    r=max(r,sqrt(max(0,(meal+radius)^2-dx*dx)))
   end
   -- For 0..1 radii of headroom, c + c^3/6 underestimates asin(c).
   -- Reserve a little of that arc for writhing past the outermost root.
   local c=max(0,(x*g.nz-cap)/(r*g.cp))
   local half=pi*(1-1/A.armCount)
   local k=min(1,(pi*.5+c+c*c*c/6)/(half+.16))
   a=base*k+(a-base)*blend(.24-.155*grip,1,ramp(1,1.7,c))
   nodes[#nodes+1]={g.palm+x,r*sin(a),r*cos(a),radius}
  end
  for j=1,#p-1 do
   local a,b,c,d=p[max(1,j-1)],p[j],p[j+1],p[min(#p,j+2)]
   for k=0,2 do
    local u=k/3
    append(cubic(a[1],b[1],c[1],d[1],u),cubic(a[2],b[2],c[2],d[2],u),
     cubic(a[3],b[3],c[3],d[3],u),cubic(a[4],b[4],c[4],d[4],u))
   end
  end
  append(table.unpack(p[#p]))
  return nodes
 end
 function A.limbs(g)
  if not g.lines then
   g.lines={}
   for i=1,g.feed and A.armCount or 5 do g.lines[i]=g.feed and tendril(g,i) or digit(g,i)end
  end
  return g.lines
 end
 function A.localPoint(g,x,y,z)
  x,y,z=(x-g.x)/g.r,(y-g.y)/g.r,(z-g.z)/g.r
  local forward=x*g.cy+y*g.sy
  return forward*g.cp+z*g.nz,y*g.cy-x*g.sy,z*g.cp-forward*g.nz
 end
 local function nearLink(a,b,x,y,z,pad)
  local dx,dy,dz=b[1]-a[1],b[2]-a[2],b[3]-a[3]
  local px,py,pz=x-a[1],y-a[2],z-a[3]
  local t=A.clamp((dx*px+dy*py+dz*pz)/max(1e-8,dx*dx+dy*dy+dz*dz),0,1)
  local r=blend(a[4],b[4],t)+pad
  return (px-t*dx)^2+(py-t*dy)^2+(pz-t*dz)^2<=r*r
 end
 function A.nearRig(q,f)
  if not q.event then return end
  local g=A.ecoRig(q)
  local x,y,z=A.localPoint(g,f.X,f.Y,f.Alt)
  local extent=g.feed and 4.85 or 3.65
  if (x-g.palm-1)^2+y*y+z*z>extent^2 then return end
  local span=g.feed and 3.85 or 3.45
  if (not g.feed and x>3.43) or abs(y)>span or abs(z)>span
   or x-g.palm< -1.95 or x-g.palm>(g.feed and 4.25 or 3.60)then return end
  return g
 end
 -- Axial profile shared with the plated body. Front rows of the predator
 -- describe its open throat; the rim surrounds a real concave recess.
 A.palmShape={{.91,0,0},{.966,.39,.33},{1.08,.765,.61},{1.28,.978,.766},
  {1.51,1.01,.745},{1.7,.917,.65},{1.91,.70,.567},{2.08,.636,.524},
  {2.28,.702,.571},{2.59,.748,.603},{2.83,.70,.574},{3.1,.746,.61},{3.43,.84,.72}}
 -- Each scallop continues from one arm root over a single annular lip.
 -- The same profile and angular modulation are used for rendering and hits.
 function A.mantleScale(a)
  return 1-.029*cos(A.armCount*a)+.011*sin(3*a+.42)+.006*cos(19*a+.7)
 end
 A.bellShape={{1.20,1.14,1.14},{1.214,1.20,1.20},{1.28,1.298,1.298},
  {1.40,1.375,1.375},{1.58,1.438,1.438},{1.87,1.469,1.469},
  {2.12,1.425,1.425},{2.38,1.366,1.366},{2.62,1.341,1.341},
  {2.84,1.315,1.315},{3.07,1.243,1.243},{3.29,1.118,1.118},
  {3.49,.945,.945},{3.66,.725,.725},{3.79,.459,.459},{3.858,.231,.231},{3.88,0,0}}
 A.mawShape={A.bellShape[1],{1.224,1.084,1.084},{1.27,1.032,1.032},
  {1.34,1.007,1.007},{1.425,.985,.985},{1.54,.97,.97},{1.73,.944,.944},
  {1.95,.922,.922},{2.23,.876,.876},{2.51,.808,.808},{2.81,.699,.699},
  {3.06,.563,.563},{3.25,.375,.375},{3.34,.193,.193},{3.38,0,0}}
 -- Test the continuous wall in an axial slice. Padding each row interval
 -- independently used to close the entire cavity at every ring joint.
 local function wall(rows,x,r,scale,pad)
  local inside=false
  for i=2,#rows do
   local a,b=rows[i-1],rows[i]
   if x<b[1]+pad and x>=a[1]-pad then
    local dx,dr=b[1]-a[1],(b[2]-a[2])*scale
    local u,v=x-a[1],r-a[2]*scale
    if u>=0 and u<=dx and v*dx<=dr*u then inside=true end
    local t=A.clamp((u*dx+v*dr)/(dx*dx+dr*dr),0,1)
    if (u-t*dx)^2+(v-t*dr)^2<=pad*pad then return inside,true end
   end
  end
  return inside,false
 end
 local function profile(rows,x,y,z,pad)
  for i=2,#rows do
   local a,b=rows[i-1],rows[i]
   if x<=b[1]+pad and x>=a[1]-pad then
    local t=A.clamp((x-a[1])/(b[1]-a[1]),0,1)
    return (y/max(.001,blend(a[2],b[2],t)+pad))^2+
           (z/max(.001,blend(a[3],b[3],t)+pad))^2<=1
   end
  end
  return false
 end
 function A.rigContact(g,x,y,z,pad)
  local u,v,w=A.localPoint(g,x,y,z)
  pad=pad/g.r
  if not g.feed and (g.portal<=.02 or g.palm>=4.57 or u>3.31+pad) or g.feed and g.fold<=.005 then return end
  local cut=g.feed and 'tendril' or g.gripping and 'snare' or 'claw'
  if g.feed then
   u,v,w,pad=g.palm+(u-g.palm)/g.fold,v/g.fold,w/g.fold,pad/g.fold
   local x,r,s=u-g.palm,sqrt(v*v+w*w),A.mantleScale(math.atan(v,w))
   local body,outer=wall(A.bellShape,x,r,s,pad)
   local hollow,inner=wall(A.mawShape,x,r,s,pad)
   if outer or inner or body and not hollow then return cut end
  elseif profile(A.palmShape,u-g.palm,v,w,pad)then return cut end
  for _,line in ipairs(A.limbs(g))do
   for j=2,#line do
    if nearLink(line[j-1],line[j],u,v,w,pad)then return cut end
   end
  end
 end
end

-- A single, replaceable snapshot rides the existing hidden status label.
-- A client may drop any intermediate state. No player input is sent here.
do
 local A=Awake
 local ops={'pluck','feed','place','snare'}
 local results={'seek','watch','locked','miss','stored','eaten','released','grip','free','caught'}
 local hits={'swallow','arch','stone','tendril','claw','snare'}
 local function index(t,v)
  if not v then return 0 end
  for i,name in ipairs(t)do if name==v then return i end end
  error('unknown encounter state')
 end
 function A.encode(q,t)
  local e=q.event or {}
  local dt=q.sent and math.max(.001,t-q.sent) or 1
  local function rate(v,k)
   local delta=(v-(q[k] or v))/dt
   q[k]=v
   return A.clamp(delta,-1200,1200)
  end
  return string.format('AX3 %d %d %.0f %d %.3f %.3f %.2f %.2f %.2f %.2f %.2f %.2f %.2f %.2f %.2f %.2f %d %d %.3f %.5f %d %d %d %d %.3f %.2f %.2f %.2f %.2f %d %d',
    q.seed,q.day,q.dest,q.active,t,q.age,q.x,q.y,q.z,q.pitch,q.yaw,
    rate(q.x,'px'),rate(q.y,'py'),rate(q.z,'pz'),rate(q.pitch,'pp'),rate(q.yaw,'ph'),
    index(hits,q.hit),q.sites[q.active].kind,q.life or q.age,q.size or 1,q.taken and 1 or 0,
    q.finished and 1 or 0,index(ops,e.op),index(results,e.result),e.at or 0,
    e.x or 0,e.y or 0,e.z or 0,e.heading or 0,e.patrol and 1 or 0,q.wave or 1)
 end
 function A.decode(q,text)
  if #text>340 or not text:match('^AX3 [%d%. %-]+$')then return end
  local a={}
  for s in text:sub(5):gmatch('%S+')do
   local n=tonumber(s)
   if not n or math.abs(n)>2147483648 then return end
   a[#a+1]=n
  end
  if #a~=31 or (a[30]~=0 and a[30]~=1) or a[31]%1~=0 or a[31]<1 or a[31]>100 or a[1]~=q.seed or a[2]~=q.day or math.abs(a[3]-q.dest)>.6 or not q.sites[a[4]]
   or q.net and a[5]<=q.net[5] or a[6]<0 or a[6]>152 or not A.forms[a[18]]
   or a[19]<0 or a[19]>152 or a[20]<0 or a[20]>1 or a[25]<0 or a[25]>a[6]
   or a[17]~=0 and not hits[a[17]] or a[23]~=0 and (not ops[a[23]] or not results[a[24]])then return end
  for _,i in ipairs({7,8,9,26,27,28})do if math.abs(a[i])>650000 then return end end
  for _,i in ipairs({10,11,12,13,14,15,16,29})do if math.abs(a[i])>1800 then return end end
  return a
 end
 function A.sync(q,a,lag)
  q.active=a[4];q.hit=hits[a[17]];q.sites[q.active].kind=a[18]
  q.wave=a[31]
  q.taken=a[21]==1;q.finished=a[22]==1
  lag=(q.hit or q.finished) and 0 or A.clamp(lag,0,.24)
  q.age=a[6]+lag;q.life=a[19]+(q.taken and 0 or lag);q.size=a[20]
  q.x,q.y,q.z=a[7]+lag*a[12],a[8]+lag*a[13],a[9]+lag*a[14]
  q.pitch,q.yaw=a[10]+lag*a[15],a[11]+lag*a[16]
  if a[23]==0 then q.event=nil;return end
  q.event={op=ops[a[23]],result=results[a[24]],at=a[25],x=a[26],y=a[27],z=a[28],heading=a[29]}
  local e=q.event
  e.patrol=a[30]==1 and e.op=='feed'
  if lag>0 and q.taken and not q.finished and (e.result=='locked' or e.op=='place')then
   A.syncCarry(q,e,A.huntClock(e,q.age-e.at))
  end
 end
end
