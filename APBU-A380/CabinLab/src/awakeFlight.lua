-- Only included by --awake. Host simulates one encounter per accepted leg.
-- The visual is parented to TJOutsideWorld, never the cabin or a player's
-- camera. Slot 2 is the existing F8 diagnostic pad. Only its label is used.
do
 local A=Awake
 local function send(m,q,t)
  local pad=m.pads[2]
  if q.active==0 then return end
  local age=q.age
  if q.sent and ((t-q.sent<.1 and not q.hit) or q.finished) then return end
  local dt=q.sent and math.max(.001,t-q.sent) or 1
  local function rate(v,k)
   local delta=(v-(q[k] or v))/dt
   q[k]=v
   return delta
  end
  pad.Label=string.format('AX1 %d %d %d %.3f %.3f %.2f %.2f %.2f %.2f %.2f %.2f %.2f %.2f %.2f %.2f %d',
   q.seed,m.s.Day,q.active,t,age,q.x,q.y,q.z,q.pitch,q.yaw,
   rate(q.x,'px'),rate(q.y,'py'),rate(q.z,'pz'),rate(q.pitch,'pp'),rate(q.yaw,'ph'),
   q.hit=='swallow' and 1 or 0)
  pad:ForceNetUpdate()
  q.sent=t;q.finished=age>=92 or q.hit~=nil
 end
 local function receive(m,q,t)
  if t>=(q.poll or 0)then
   q.poll=t+.032
   local text=m.pads[2].Label:ToString()
   if text~=q.text and #text<180 and text:match('^AX1 [%d%. %-]+$')then
    q.text=text
    local a={}
    for s in text:sub(5):gmatch('%S+')do
     local n=tonumber(s)
     if not n or math.abs(n)>2147483648 then return end
     a[#a+1]=n
    end
    if #a==16 and a[1]==q.seed and a[2]==m.s.Day and a[3]>=1 and a[3]<=3
      and a[3]%1==0 and a[5]>=0 and a[5]<96 and (not q.net or a[4]>q.net[4]) then
     q.net=a;q.arrived=t
     q.delay=A.clamp(m.s:GetServerWorldTimeSeconds()-a[4],0,.12)
    end
   end
  end
  local a=q.net
  if not a then return end
  if a[16]==1 then q.hit='swallow' end
  local lag=q.hit and 0 or A.clamp(t-q.arrived+q.delay,0,.24)
  q.active=a[3];q.age=a[5]+lag
  q.x,q.y,q.z=a[6]+lag*a[11],a[7]+lag*a[12],a[8]+lag*a[13]
  q.pitch,q.yaw=a[9]+lag*a[14],a[10]+lag*a[15]
 end
 local function bind(m)
  local api={}
  for _,op in ipairs({'Lift','Roar','Stone','Swallow','Clear'})do
   api[op]=loadLayoutFunction('Awake'..op)
  end
  m.awakeAPI=api
 end
 local function cue(m,q,old)
  local a=q.age
  if old<0 and a>=0 then
   m.s:MultiSound2D(FName('thunder'),.82,.62)
  elseif old<3 and a>=3 then
   m.awakeAPI.Lift()
   m.s:MultiSound2D(FName('creak_3'),.66,.68)
  elseif old<12 and a>=12 then
   m.awakeAPI.Roar()
   m.s:MultiSound2D(FName('thunder'),.94,.48)
  elseif old<18 and a>=18 then
   m.s:MultiSound2D(FName('gasp_crowd'),.58,.9)
  end
  if q.wind>5 and a>=(q.creak or 0) then
   q.creak=a+3.4
   m.s:MultiSound2D(FName('creak_1'),.45+q.wind*.012,.72)
  end
 end
 -- The demo scatters ordinary towns, trees and tall grass on any land
 -- tile. Hide only its non-colliding scenery in the alien belt. Runways,
 -- airport meshes, local storm clouds and actual obstacles stay untouched.
 local function landscape(v,active,t)
  if active and (not v.mask or t>=v.refresh) then
   local w=v.w
   -- FloraISM is filled in batches after the flight has already started.
   -- Check infrequently and retain each changed component only once.
   v.refresh=t+.75
   v.mask=v.mask or {}
   local function mask(c)
    if valid(c) and not c.bHiddenInGame then
     v.mask[name(c)]=c
     c:SetHiddenInGame(true,false)
    end
   end
   local function decor(c)
    if valid(c) and c:GetCollisionEnabled()==0 then mask(c)end
   end
   mask(w.VCloud)
   decor(w.Trees)
   for i=1,#w.FloraISM do decor(w.FloraISM[i])end
   for i=1,math.min(38,#w.Scenery)do
    local c=w.Scenery[i]
    if valid(c) and valid(c.StaticMesh)then
     local k=name(c.StaticMesh)
     -- Stock rock clusters and dust sit on the coarse display surface.
     -- They can float in front of the finer canyon walls as bright specks.
     if k:find('^SM_W_') or k:find('^SM_F')then decor(c)end
    end
   end
  elseif not active and v.mask then
   for _,c in pairs(v.mask)do if valid(c)then c:SetHiddenInGame(false,false)end end
   v.mask=nil
  end
 end
 local function stop(m)
  local v=m.awakeView
  A.dropSurface(v)
  if v and valid(v.root)then
   v.root:SetVisibility(false,true);v.visible=false;v.gone=false;v.leg=nil
   landscape(v,false)
  end
  if m.host and m.awakeAPI then
   m.awakeAPI.Clear()
   if valid(m.pads[2])then m.pads[2].Label='';m.pads[2]:ForceNetUpdate()end
  end
  m.awake=nil
 end
 local function update(m,t)
  local f,s=m.p.F,m.s
  local q=m.awake
  -- The game recentres the outside world at the destination before the
  -- results phase. Clear the previous route as soon as it releases DestX.
  if s.Phase<1 or s.Phase>5 or (s.Phase==5 and f.DestX<1) then
   if q then stop(m)end
   return
  end
  -- Retain the impact backdrop while the stock crash camera is running.
  -- Never advance a new chase or apply another impulse after contact.
  if f.bCrashed or f.bLanded or s.Phase==5 then
   if q and f.bCrashed then
    if not m.host then receive(m,q,t)end
    if q.hit=='swallow' and (q.closing or 0)<1.2 then
     q.closeAt=q.closeAt or t
     q.closing=t-q.closeAt
     A.draw(m.awakeView,q,f)
    end
   elseif q then landscape(m.awakeView,false);A.dropSurface(m.awakeView)end
   return
  end
  local dest=f.DestX
  if dest<21500 or dest>500000 then if q then stop(m)end;return end
  local seed=s.Active.Seed
  if q and (seed~=q.seed or math.abs(dest-q.dest)>1 or q.day~=s.Day)then stop(m);q=nil end
  if not q then
   local w=get('TJOutsideWorld')
   if not w or not valid(w.WorldRoot)then return end
   if m.host and not m.awakeAPI then bind(m)end
   if not m.awakeView or not valid(m.awakeView.root)then m.awakeView=A.initView(w)end
   q=A.new(dest,seed,s.Day);m.awake=q
   out('AW_ROUTE',m.host,seed,dest,q.sites[1].x,q.sites[1].y,q.gate.x)
  end
  local v=m.awakeView
  local old=q.age
  if m.host then
   if s.Phase>=2 and f.bAirborne and not q.hit then
    local h=A.advance(q,f,t)
    cue(m,q,old)
    if h and h~='inside' then
     q.hit=h
     if h=='swallow' then m.awakeAPI.Swallow() else m.awakeAPI.Stone()end
     out('AW_HIT',h,q.age,f.X,f.Y,f.Alt)
    elseif h and not q.inside then
     q.inside=true;out('AW_THROAT',q.age)
    end
    send(m,q,t)
   end
  else receive(m,q,t)end
  local stage=A.stage(q.age)
  if q.stage~=stage then
   q.stage=stage
   out('AW_STAGE',m.host,stage,q.age,q.active,f.X,f.Y,f.Alt,A.forms[q.sites[math.max(1,q.active)].kind].name)
  end
  local apron=s.Active.Biome==6 and 8200 or 5400
  landscape(v,f.X>3050 and f.X<dest-apron,t)
  A.draw(v,q,f)
  A.streamSurface(v,q,f,t,apron)
 end
 function Deck.awake(m,t)
  A.releaseSurface()
  if m.awakeOff then return end
  local ok,err=pcall(update,m,t)
  if not ok then
   m.awakeOff=true
   out('AW_ERROR',err)
   pcall(stop,m)
  end
 end
end
