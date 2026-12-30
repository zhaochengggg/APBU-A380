-- Co-op transport adapted from BIT-ZY/APBU-A380, codex/a380-multiplayer
-- 2fc5989. Only this entry includes the room protocol. No new socket or HUD.
local MP={}
local mpSession
local base=38000
local protocol='A380/N2/'..plan.signature..'/'..mpBuild
local HELLO,REPORT,ESCAPE,VIEWS=1,2,3,3
local BINS=VIEWS+#cargoViews
local count=BINS+#plan.seats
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
local function setDetail(a,v)
 if a.Detail:ToString()~=v then a.Detail=v;a:ForceNetUpdate()end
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
-- The server is the only source of physical cell IDs. A 16-bit mask is
-- meaningful only in the process's currently selected native bank.
local function identity(kind,seed,lot)
 return kind..':'..seed..':'..lot
end
function MP:publish(t)
 if t<(self.nextState or 0)then return end
 self.nextState=t+.10
 local rows={}
 for _,r in pairs(self.game.hold.tied)do
  if valid(r.a) and r.a.CargoTie.Cells~=0 then
   rows[#rows+1]=table.concat({r.kind,r.seed,r.lot,r.a.CargoTie.bTurned and 1 or 0,table.concat(r.cells,'.')},',')
  end
 end
 table.sort(rows)
 setDetail(self.pads[1],'N2/'..table.concat(rows,';'))
end

-- The client tells the host which group of columns is under its cursor.
-- Validate the requested group against the actual sender before the stock
-- RPC handles the item, orientation, occupied cells and reach as usual.
function MP:selectCargo(c,code)
 local user=self.users[name(c)]
 if not user or not inHold(c) or code<0 or code>13 then return false end
 local h=self.game.hold
 local view=user.views[code>=8]
 if not view then return false end
 local v=loc(c)
 for id,bit in pairs(view.map)do
  if bit==code then
   local slot=h.slots[id]
   if (slot.x-v.X)^2+(slot.y-v.Y)^2>385^2 then return false end
   h:select(view)
   return h.active[view.rail]==view
  end
 end
 return false
end

local function parseCargo(h,text)
 if #text>4096 or text:sub(1,3)~='N2/' then return end
 local result,used={},{}
 for row in text:sub(4):gmatch('[^;]+')do
  local k,s,l,turn,ids=row:match('^(%d+),(%-?%d+),(%d+),([01]),([%d%.]+)$')
  if not ids then return end
  local cells,x,y={},0,0
  for token in ids:gmatch('%d+')do
   local id=tonumber(token)
   local slot=h.slots[id]
   if not slot or used[id]then return end
   used[id]=true
   cells[#cells+1]=id
   x=x+slot.x;y=y+slot.y
  end
  local n=#cells
  if (n~=1 and n~=2 and n~=4) or table.concat(cells,'.')~=ids then return end
  local r={cell=h.slots[cells[1]],cells=cells,x=x/n,y=y/n,kind=tonumber(k),
    seed=tonumber(s),lot=tonumber(l),turned=turn=='1',token=row}
  for _,view in ipairs(cargoViews)do
   local _,full=localBits(view,r)
   if full then r.view=view;break end
  end
  if not r.view then return end
  result[#result+1]=r
 end
 return result
end

-- Prefer the replicated target for duplicate item signatures. Do not bind
-- a random actor when a pooled item is ambiguous or not yet replicated.
local function findCargo(list,r)
 if not list then return end
 if #list==1 then return list[1]end
 local hit
 for _,a in ipairs(list)do
  local v=a.ReplicatedMovement.Location
  if math.abs(r.x-v.X)<2 and math.abs(r.y-v.Y)<2 and math.abs(r.cell.z-v.Z)<3 then
   if hit then return end
   hit=a
  end
 end
 return hit
end
-- CargoTie replicates before the native stow animation has necessarily
-- finished. The same 14 bits can mean different cells on these two PCs.
-- Keep occupancy projected for the local cursor. Only retry a completed
-- web if the game actually placed the cargo in the wrong physical cell.
local function alignCargo(h,a,r)
 local rail=r.cell.rail
 local mask=localBits(h.active[rail],r)
 if mask==0 then mask=offGrid end
 a.CargoTie.Cells=mask
 a.CargoTie.bTurned=r.turned
 r.mask=mask;r.a=a;r.key=name(a);r.done=true
 h.tied[r.key]=r
 for _,id in ipairs(r.cells)do h.owner[id]=r end
 out('MP_CARGO',r.token)
end
local function verifyCargo(m,h,r,t)
 local a=r.a
 if r.checked or not valid(a.CargoWeb)then return end
 local pos=loc(a)
 if math.abs(r.x-pos.X)<2 and math.abs(r.y-pos.Y)<2 and math.abs(r.cell.z-pos.Z)<36 then
  r.checked=true
  return
 end
 local rail=r.cell.rail
 if h.stowing[rail] then return end
 if r.retried then
  out('MP_CARGO_MISMATCH',r.token,vec(pos))
  r.checked=true
  return
 end
 -- OnRep starts native work which finishes on an item tick. Keep this
 -- group selected through that tick. Never hold the cursor indefinitely.
 h:select(r.view)
 if h.active[rail]~=r.view then return end
 m.rendering=true
 local ok,err=pcall(function()a:OnRep_CargoTie()end)
 m.rendering=false
 if not ok then error(err)end
 r.retried=true
 r.done=false
 r.untilTime=t+.65
 h.stowing[rail]=true
 out('MP_CARGO_REPROJECT',r.token,vec(pos))
end
function MP:receive(t)
 if t<(self.readAt or 0)then return end
 self.readAt=t+.10
 local h=self.game.hold
 local text=self.pads[1].Detail:ToString()
 local rows=parseCargo(h,text)
 if not rows then return end
 local wanted={}
 for _,r in ipairs(rows)do wanted[r.token]=true end
 for _,r in pairs(h.tied)do
  if not wanted[r.token]then h:clear(r)end
 end
 if #rows==0 then return end
 local index={}
 for _,a in ipairs(FindAllOf('TJItem')or{})do
  if valid(a) and a.CargoLot>=0 and a.CargoTie.Cells~=0 and not valid(a.Holder) and shown(a) then
   local key=identity(a.Kind,a.Seed,a.CargoLot)
   index[key]=index[key]or{}
   table.insert(index[key],a)
  end
 end
 for _,r in ipairs(rows)do
  local a=findCargo(index[identity(r.kind,r.seed,r.lot)],r)
  if a then
   local key=name(a)
   local prev=h.tied[key]
   if not prev or prev.token~=r.token or a.CargoTie.Cells~=prev.mask or self.dirty[key] then
    if prev then h:clear(prev)end
    alignCargo(h,a,r)
    prev=r
    self.dirty[key]=nil
   end
   verifyCargo(self,h,prev,t)
  end
 end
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
  if not u then self.users[who]={views={},last={}};out('MP_JOIN',who,protocol)end
  return
 end
 if not u or c.bLost or g.p.F.bCrashed or g.s.Phase>=6 then return end
 local t=now(g.s)
 if id>BINS then
  u.bin=id-BINS;u.binTime=t
 elseif id>VIEWS then
  local view=cargoViews[id-VIEWS]
  if view then u.views[view.rail]=view end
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
 out('MP_HOST',protocol,#g.hold.slots,#plan.seats)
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
 self.dirty={}
 g.hold.shareView=function(v)
  if self.sentViews[v.rail]==v then return end
  for i,a in ipairs(cargoViews)do
   if a==v then
    g.c:ServerInteract(self.pads[VIEWS+i])
    self.sentViews[v.rail]=v
    return
   end
  end
 end
 model(self.p)
 RegisterHook('/Script/TrashJet.TJItem:OnRep_CargoTie',function(ctx)
  if not self.closed and not self.rendering then self.dirty[name(ctx:get())]=true end
 end,function()end)
 out('MP_CLIENT',protocol,seats)
end
function MP:inputs(t)
 local g=self.game
 if self.sent~=name(g.c)then
  self.sent=name(g.c);self.sentViews={};self.keys={}
  g.c:ServerInteract(self.pads[HELLO])
 end
 if g.pc.bShowMouseCursor or gs:IsGamePaused(g.c)then return end
 if edge(self.keys,g.pc,'F8',t)then g.c:ServerInteract(self.pads[REPORT])end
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
  g:keys(t);g:pulse(t);m:bags(t);m:publish(t)
 else
  g.hold.c,g.hold.pc=c,pc
  m:receive(t);m:inputs(t)
  g.systems(t,c,pc);g.hold:tick(t,c,pc)
 end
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
