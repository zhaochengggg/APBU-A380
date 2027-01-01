-- Co-op transport adapted from BIT-ZY/APBU-A380, codex/a380-multiplayer
-- 2fc5989. Only this entry includes the room protocol. No new socket or HUD.
local MP={}
local mpSession
local base=38000
local protocol='A380/N3/'..plan.signature..'/'..mpBuild
local HELLO,REPORT,ESCAPE=1,2,3
local BINS=ESCAPE
local BOARD=BINS+#plan.seats+1
local CASE=BOARD+1
local count=CASE
assert(#Deck.commands<=#plan.seats,'Not enough co-op input channels')
-- The game builds the day's queue during level startup, before the room
-- polling loop sees a local pawn. Prime only a listen host, after the
-- lobby's privacy flag is known. Clients still wait for a matching host.
local gatePrimed=false
local function primeHost(ctx)
 if gatePrimed or mpSession or mpMode=='join' then return end
 local a=ctx:get()
 if not valid(a)then return end
 local cls=name(a:GetClass())
 if cls~='TJGameMode' and cls~='TJPlane' and cls~='TJStation' then return end
 local s=get('TJGameState')
 if not valid(s) or sys:IsStandalone(s) or not s:HasAuthority() or s.Phase~=0 then return end
 if mpMode~='host' and not (mpMode=='steam' and s.bFriendsOnly) then return end
 local before=#(FindAllOf('TJPassenger')or{})
 installGate()
 gatePrimed=true
 out('MP_GATE_PRIMED',cls,s.Day,before)
end
if mpMode~='join' then RegisterBeginPlayPreHook(primeHost)end

local function localCrew()
 for _,pc in ipairs(FindAllOf('TJPlayerController') or {})do
  if valid(pc) and pc:IsLocalController()then
   local c=pc:K2_GetPawn()
   if valid(c) and c:IsA('/Script/TrashJet.TJCrew')then return c,pc end
  end
 end
end
local function quiet(a)
 hide(a.Body);hide(a.Trigger);hide(a.Part);hide(a.Part2);hide(a.Glow)
 a:SetActorEnableCollision(false)
end
local function positions()
 local rows={}
 for _,a in ipairs(FindAllOf('TJStation')or{})do
  local k=a.Kind
  if (k>=1 and k<=6) or k==20 or k==21 or
    (not plan.galley and (k==11 or k==12 or k==14))then
   rows[#rows+1]=k..':'..a.Index..'='..vec(loc(a))
  end
 end
 return table.concat(rows,';')
end
local function decodePoses(s)
 local poses={}
 if #s>2048 then return end
 for id,x,y,z in s:gmatch('(%d+:%-?%d+)=([%d%.%-]+),([%d%.%-]+),([%d%.%-]+)')do
  x,y,z=tonumber(x),tonumber(y),tonumber(z)
  if not x or not y or not z or math.abs(x)>5000 or math.abs(y)>2000 or math.abs(z)>2000 then return end
  poses[id]={x,y,z}
 end
 if poses['1:0']then return poses end
end
-- The stock item and CargoTie carry the full attachment. No extra view
-- packet, pooled-item identity matching or per-frame occupancy updates.
-- Initial replication may have finished a stow before this client learned
-- the room protocol. Re-read that initial snapshot with the correct layout
-- once, without changing a single tie, item transform or server state.
local function initializeExistingCargo()
 local n=0
 for _,a in ipairs(FindAllOf('TJItem')or{})do
  if valid(a) and valid(a.CargoWeb) and not valid(a.Holder) and tiedCells[a.CargoTie.Cells]then
   a:OnRep_CargoTie()
   n=n+1
  end
 end
 if n>0 then out('MP_INITIAL_CARGO',n)end
end
-- Match an overhead-bin hint with a real release from that crew member.
function MP:bags(t)
 for _,u in pairs(self.users)do
  local b,i=u.bag,u.bin
  if b and t-b.time>.45 then u.bag=nil
  elseif i and t-u.binTime>.45 then u.bin=nil
  elseif b and i and cabinBag(b.item)and b.item.Seed==b.seed then
   u.bag=nil;u.bin=nil
   local slot=plan.seats[i].bin
   local q=loc(b.item)
   if slot and (q.X-slot[1])^2+(q.Y-slot[2])^2+(q.Z-slot[3])^2<340^2
     and not inBin(i,name(b.item))then layBag(b.item,i)end
  end
 end
end
function MP:command(c,id)
 local g=self.game
 if not valid(c) or not valid(c.Controller) then return end
 local who=name(c)
 local u=self.users[who]
 if id==HELLO then
  if not u then self.users[who]={last={}};out('MP_JOIN',who,protocol)end
  return
 end
 if not u or c.bLost or g.p.F.bCrashed or g.s.Phase>=6 then return end
 local t=now(g.s)
 if id==CASE then
  if valid(c.Held)then Cases.press(g,c,t)end
 elseif id==BOARD then
  Boarding.press(g,c,t)
 elseif id>BINS then
  -- The overhead-bin input is disabled while seated. Pilot controls
  -- use that mutually exclusive context without adding RPC stations.
  if valid(c.Seat)then
   local key=Deck.commands[id-BINS]
   if key and (c.Seat.Kind==1 or c.Seat.Kind==2)then g:flightKey(c,key)end
   return
  end
  u.bin=id-BINS;u.binTime=t
 elseif t-(u.last[id]or -1)>.25 then
  u.last[id]=t
  if id==REPORT then g:summary(false)
  elseif id==ESCAPE then
   local h=setmetatable({c=c,pc=c.Controller},{__index=g.hold})
   local _,msg=h:unstick()
   if msg then g:message(msg)end
  end
 end
end
function MP:hostStart(c,pc)
 if not gatePrimed then
  self.lateLayout=true
  out('MP_GATE_LATE',self.s.Day,#(FindAllOf('TJPassenger')or{}))
  installGate()
 end
 -- The terminal also spawns six bystanders of the same class.
 local waitingAtGate=0
 for _,a in ipairs(FindAllOf('TJPassenger')or{})do
  if valid(a) and a.PState==0 then waitingAtGate=waitingAtGate+1 end
 end
 out('MP_QUEUE',self.s.Day,waitingAtGate)
 self.ready=true
 local g=A380:create(self.p,self.s,c,pc,{session=self})
 Cases.listen(g)
 self.game=g
 model(self.p)
 self.byName={};self.users={}
 for i=0,count do
  local a=spawn(self.p,'TJStation',0,0,-3000-i*5,function(o)o.Kind=0;o.Index=base+i end)
  quiet(a)
  self.pads[i]=a
  if i>0 then self.byName[name(a)]=i end
 end
 self.pads[1].Label=positions()
 self.pads[0].Label=protocol
 self.pads[0]:ForceNetUpdate()
 out('MP_HOST',protocol,#fixedCells,#plan.seats)
end
function MP:join(c,pc)
 local seats=0
 for _,a in ipairs(FindAllOf('TJStation')or{})do
  if a.Kind==0 and a.Index>=base and a.Index<=base+self.count then
   self.pads[a.Index-base]=a
  elseif a.Kind==18 then seats=seats+1 end
 end
 if not valid(self.pads[0])then return end
 local label=self.pads[0].Label:ToString()
 if label~=protocol then
  if label~='' and not self.warned then
   self.warned=true;out('MP_MISMATCH',protocol)
   if label:match('^A380/')then
    self.failed=true
    gs:OpenLevel(pc,FName('/Game/TJ/Maps/L_Menu'),true,'')
   end
  end
  return
 end
 for i=0,self.count do if not valid(self.pads[i])then return end end
 local poses=decodePoses(self.pads[1].Label:ToString())
 if not poses or seats<#plan.seats then return end
 for i=0,#plan.seats-1 do if not valid(station(18,i))then return end end
 for _,d in ipairs(plan.doors)do
  if not valid(station(d.kind,d.index)) then return end
 end
 if not valid(station(8,1)) or not valid(station(34))then return end
 self.poses=poses
 for _,a in pairs(self.pads)do quiet(a)end
 installGate()
 self.ready=true
 local g={p=self.p,s=self.s,c=c,pc=pc}
 self.game=g
 fit(self.p,self)
 g.seats=seatlayout(self.p,self)
 g.systems=deckSystems(self.p,self.s,c,pc)
 g.hold=Hold:viewer(self.p,self.s,c,pc,g)
 g.hold:reset()
 initializeExistingCargo()
 model(self.p)
 out('MP_CLIENT',protocol,seats)
end
function MP:sendCase()
 local pad=self.pads[CASE]
 if valid(pad)then self.game.c:ServerInteract(pad)end
end
function MP:sendBoarding()
 if valid(self.pads[BOARD])then self.game.c:ServerInteract(self.pads[BOARD])end
end
function MP:sendPilot(i)
 if Flight.pilot(self.game.c) and valid(self.pads[BINS+i]) then
  self.game.c:ServerInteract(self.pads[BINS+i])
 end
end
function MP:inputs(t)
 local g=self.game
 if self.sent~=name(g.c)then
  self.sent=name(g.c);self.keys={}
  g.c:ServerInteract(self.pads[HELLO])
 end
 if g.pc.bShowMouseCursor or gs:IsGamePaused(g.c)then return end
 if edge(self.keys,g.pc,'F8',t)then
  reportAttitude(self.p)
  g.c:ServerInteract(self.pads[REPORT])
 end
 if edge(self.keys,g.pc,'F10',t)then g.c:ServerInteract(self.pads[ESCAPE])end
 if edge(self.keys,g.pc,'LeftMouseButton',t)and handsFree(g.c,g.pc)then
  local i=binTarget(g.c)
  if i and (bagType(g.c.Held)or self.heldBag)then g.c:ServerInteract(self.pads[BINS+i])end
 end
 self.heldBag=bagType(g.c.Held)
end
local function installHook(m)
 RegisterHook('/Script/TrashJet.TJCrew:ServerInteract',function(ctx,target)
  if m.closed or not m.byName or not valid(m.p) or not valid(m.s)then return end
  local a=target:get()
  local id=m.byName[name(a)]
  if id then
   local ok,why=pcall(m.command,m,ctx:get(),id)
   if not ok then out('MP_INPUT_ERROR',why)end
  elseif valid(a) and name(a)==name(planeState.nativeLadder)then
   local c=ctx:get()
   if valid(c) and not c:IsLocallyControlled()then
    for _,other in ipairs(FindAllOf('TJCrew')or{})do if valid(other.ClimbLadder)then return end end
    selectRail(planeState,c,loc(c))
   end
  end
 end)
 RegisterHook('/Script/TrashJet.TJCrew:ServerRelease',function(ctx,power)
  if m.closed or not valid(m.s)or not m.users then return end
  local c=ctx:get()
  local u=m.users[name(c)]
  if not u then return end
  local a=c.Held
  if power:get()==0 and bagType(a)then u.bag={item=a,seed=a.Seed,time=now(m.s)}end
 end)
end
local publicWorld,waiting=nil,0
local function update()
 local m=mpSession
 if m and (not valid(m.p) or not valid(m.s))then
  if m.game and m.game.hold then m.game.hold.closed=true end
  m.closed=true
  mpSession=nil;planeState=nil
  -- Native coordinates belong to this process. Do not carry the adapter into a second lobby.
  out('MP_LEFT');return
 end
 if not m then
  local s=get('TJGameState')
  if not s or not valid(s.Plane) or sys:IsStandalone(s)then
   if mpMode=='join' and waiting<75 then
    waiting=waiting+1
    if waiting==75 then out('MP_TIMEOUT')end
   end
   return 400
  end
  local p=s.Plane
  local host=p:HasAuthority()
  if mpMode=='join' and host or mpMode=='host' and not host then return 250 end
  if host and mpMode=='steam' and not s.bFriendsOnly then
   if publicWorld~=name(s)then publicWorld=name(s);out('MP_PUBLIC')end
   return 400
  end
  if host and (not valid(station(1)) or not valid(station(34))or not valid(station(8,1)))then return 250 end
  m=setmetatable({p=p,s=s,host=host,pads={},keys={},poses={},count=count},{__index=MP})
  mpSession=m
  out('MP_WAIT',host,protocol)
 end
 if m.failed then return 800 end
 local g=m.game
 local c,pc
 if g and valid(g.c) and valid(g.pc) and name(g.pc:K2_GetPawn())==name(g.c)then c,pc=g.c,g.pc
 else c,pc=localCrew()end
 if not c then return 250 end
 if not g then
  -- On a rendered level the replicated station can precede its two
  -- meshes. Never start a partial fit or lose the one-shot host callback.
  local lever=station(8,1)
  if not (valid(lever) and valid(lever.Trigger) and valid(lever.Body) and valid(lever.Body.StaticMesh)
     and valid(lever.Part2) and valid(lever.Part2.StaticMesh)) then
   m.gripWait=(m.gripWait or 0)+1
   if m.gripWait==1 then out('MP_WAIT_HANDLE') end
   if m.gripWait>100 then error('Missing handle mesh after level load')end
   return 120
  end
  if m.gripWait then out('MP_HANDLE_READY',m.gripWait);m.gripWait=nil end
  if m.host then m:hostStart(c,pc);installHook(m)else m:join(c,pc)end
  g=m.game
  if not g then
   m.attempts=(m.attempts or 0)+1
   if m.attempts==80 and not m.warned then out('MP_TIMEOUT')end
   return 250
  end
 end
 m.running=true
 g.c,g.pc=c,pc
 local t=now(m.s)
 if m.host then
  g:keys(t);g:pulse(t);m:bags(t)
 else
  g.hold.c,g.hold.pc=c,pc
  m:inputs(t)
  g.systems(t,c,pc)
 end
 Boarding.update(g,t,m,m.pads[BOARD])
 Cases.update(g,t,m)
 Deck.update(g,t,m)
 if Deck.awake then Deck.awake(m,t)end
 if t>=(m.reportAt or 0)then
  m.reportAt=t+6
  out('MP_READY',m.host and 'host' or 'client',#(FindAllOf('TJCrew')or{}),m.s.Phase,vec(loc(station(1))),vec(loc(c)),pc:IsMoveInputIgnored(),pc:IsLookInputIgnored())
 end
 return 5
end
local function updateFailed(reason,count)
 local m=mpSession
 -- Never retry partial assembly and never duplicate handlers or stations.
 if m and m.running and not m.closed and count<3 then
  out('MP_UPDATE_RETRY',count,reason)
  return true
 end
 out('MP_ERROR',reason)
 if m then m.failed=true;m.closed=true end
end
local function enter()
 if mpMode=='host' or mpMode=='join'then
  local pc=get('TJPlayerController')
  if not pc or name(get('World'))~='L_Menu' then later(350,enter);return end
  if mpMode=='host'then gs:OpenLevel(pc,FName('/Game/TJ/Maps/L_Game'),true,'listen')
  else gs:OpenLevel(pc,FName(mpAddress..':18784'),true,'')end
 end
 runSession(update,updateFailed)
end
out('MP_START',mpMode,protocol)
later(1200,enter)
