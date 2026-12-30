local testNow=0
local did=false
local function readyPeers()
 for i=0,#plan.seats-1 do if not valid(station(18,i))then return false end end
 for _,d in ipairs(plan.doors)do if d.kind==0 and not valid(station(d.s<0 and 9 or 10,d.id))then return false end end
 return true
end
local function flag(n,mark)
 local path='../../../../../scratch/ready-'..n..'-__SYNC__'
 if mark then local h=assert(io.open(path,'w'));h:write('1');h:close();return end
 local h=io.open(path,'r')
 if h then h:close();return true end
end
local function start(s,p,c,pc,crew)
 local A=planeState
 local sysTick=deckSystems(p,s,c,pc)
 local other
 for _,a in ipairs(crew)do if not a:IsLocallyControlled()then other=a end end
 assert(valid(other),'peer not found')
 local remote=host and other or c
-- @setup
 local function stands(x,y,z)
  assert(not host);remote.CharacterMovement:StopMovementImmediately();move(remote,x,y,z+70)
  out('SPOT',vec(loc(remote)))
 end
 local function face(st)
  local q=c.Cam:K2_GetComponentLocation()
  local v=st.Trigger:K2_GetComponentLocation()
  local x,y,z=v.X-q.X,v.Y-q.Y,v.Z-q.Z
  pc:SetControlRotation(R(math.deg(math.atan(z,math.sqrt(x*x+y*y))),math.deg(math.atan(y,x)),0))
 end
 local first=nil
 local last=-10;local stage=0
 local act={}
 local function near(x,y,z,r)
  local u=loc(c)
  return (u.X-x)^2+(u.Y-y)^2+(u.Z-z-68)^2<(r or 40)^2
 end
 local function once(id,after,fn)
  if not act[id] then act[id]=now(s)+after end
  if now(s)>=act[id]then act[id]=math.huge;fn()end
 end
 local function show(tag,t)
  local r=A.doors[1];local b=A.doors[2]
  out('SAMPLE_NET',tag,string.format('%.2f',t),vec(loc(remote)),remote.CharacterMovement.MovementMode,
  'main',r.station.State,string.format('%.1f',r.angle or -1),r.stop:GetCollisionEnabled(),
  'right',b.station.State,string.format('%.1f',b.dx or -1),b.stop:GetCollisionEnabled(),'stage',s.Phase)
 end
 local function run()
  if not valid(remote)then out('NET_STOP','peer gone');return end
  local tm=now(s)
  sysTick(tm,c,pc)
  if not first then
   if not flag(host and 'guest' or 'host')then later(80,run);return end
   first=tm
   report('paired',s,p,c)
  end
  local t=tm-first
-- @step
  later(13,run)
 end
 flag(host and 'host' or 'guest',true)
 later(200,run)
end
local n=0
local function tick()
 local w=get('World')
 if name(w)=='L_Menu'then openOnce(w)end
 local s=get('TJGameState');local p=get('TJPlane');local crew=FindAllOf('TJCrew')or{}
 local c=valid(w)and gs:GetPlayerPawn(w,0);local pc=valid(w)and gs:GetPlayerController(w,0)
 if name(w)=='L_Game' and s and p and valid(c)and valid(pc)and not sys:IsStandalone(w) and sys:IsServer(w)==host and #crew==2 and c:IsLocallyControlled() then
  n=n+1
  if n==2 then report('before',s,p,c)end
  if n>=5 and (host or readyPeers())then
   out('START_FIT',n,host)
   fit(p);seatlayout(p);model(p)
   out('MODEL_DONE',plan.signature)
   start(s,p,c,pc,crew)
   return
  end
  if n%25==0 then report('waiting',s,p,c)end
 end
 later(160,tick)
end
later(1200,tick)
