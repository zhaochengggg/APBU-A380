-- Isolated late-arrival test. Identical item metadata, no surrogate item key,
-- no direct writes to cargo occupancy, animations, nets, or physical results.
do
local function installJoinCheck()
 for _,u in ipairs({{0xbfc,"Cell","Int"},{0xc08,"PromptSize","Int"},{0xc00,"AimAction","Str"},{0xc20,"AimKey","Str"}})do
  RegisterCustomProperty({Name="JoinQA"..u[2],BelongsToClass="/Script/TrashJet.TJCrew",
   OffsetInternal=u[1],Type=PropertyTypes[u[3]..'Property']})
 end
 local last=#fixedCells
 local dual=last>=88
 assert(dual or last==60,'unsupported cell count')
 local K,S,L=20,181,50
 local q={stage='idle',refs={},names={},side='?',masks={}}
 local slots={}
 for _,o in ipairs(plan.mounts)do
  for j,p in ipairs(o.points)do
   slots[#slots+1]={x=p[1],y=p[2],z=p[3],rail=o.rail,row=math.floor((j-1)/o.cols)}
  end
 end
 assert(slots[44].rail and slots[44].row==1 and slots[last].rail==(last==88) and slots[last].row==1)
 local function setStage(label,t)
  q.stage=label;q.start=t;q.nextReport=t+.6;q.stable=nil
  out('JOIN_STAGE',q.side,label,t)
 end
 local function signal(m,v)
  m.pads[2].Detail=v;m.pads[2]:ForceNetUpdate()
 end
 local function same(a)
  return valid(a) and a.Kind==K and a.Seed==S and a.CargoLot==L
 end
 local function remote(g)
  for _,c in ipairs(FindAllOf('TJCrew')or{})do
   if valid(c)and name(c)~=name(g.c) then return c end
  end
 end
 local function crew(c,i,pc)
  local s=slots[i]
  c.CharacterMovement:StopMovementImmediately()
  if dual and s.rail then
   move(c,s.x,0,153)
   if pc then pc:SetControlRotation(s.y>0 and R(-39,90) or R(-62,-90))end
   return
  end
  move(c,s.x,s.rail and -25 or -14,153)
  if pc then pc:SetControlRotation(s.rail and R(-40,90)or R(-1,-90))end
 end
 local function spawnCase(g,i,t)
  local s=slots[i]
  crew(g.c,i,g.pc)
  local a=spawn(g.p,'TJItem',s.x,dual and s.rail and (s.y>0 and 56 or -56) or s.rail and 24 or -68,s.rail and 110 or 141,
   function(o)o.Kind=K;o.Seed=S;o.CargoLot=L end)
  assert(same(a),'fixture metadata mismatch')
  assert(not q.names[i],'duplicate fixture')
  q.refs[i]=a;q.names[i]=name(a);q.focus=i
  out('JOIN_SPAWN',i,name(a),a.Kind,a.Seed,a.CargoLot,vec(loc(a)))
  setStage('grab',t)
 end
 local function bindOrTake(g,i,work)
  local a=q.refs[i];local c=g.c;local s=slots[i]
  assert(same(a) and name(a)==q.names[i])
  local code=c.JoinQACell
  local key=c.JoinQAAimKey:ToString()
  local n=c.JoinQAPromptSize
  local action=n>0 and n<220 and c.JoinQAAimAction:ToString()or '-'
  local p,d=lookRay(c)
  local dist=s.rail and (s.z-.55-p.Z)/d.Z or (s.y+40-p.Y)/d.Y
  local ex=p.X+d.X*dist-s.x
  local ey=s.rail and p.Y+d.Y*dist-s.y or p.Z+d.Z*dist-s.z-33
  out('JOIN_AIM',q.side,i,name(a),code,work,key,action,name(c.Held),vec(p),vec(d),ex,ey)
  assert(code>=0 and key=='LMB' and action~='-' and fixedCells[code+1]==i,'native reticle missed')
  assert(dist>0 and math.abs(ex)<44 and math.abs(ey)<40,'bad test ray')
  if action:find('[\128-\255]')then assert(action:find(work==2 and '拿走'or '绑好',1,true),'unexpected native prompt')end
  if work==2 then
   assert(not valid(c.Held) and valid(a.CargoWeb),'unsuitable take action')
  else
   assert(name(c.Held)==name(a)and a.CargoTie.Cells==0,'wrong object in hand')
  end
  c:ServerWorkCargo(a,code,work)
 end
 local function targets()
  local found={}
  for _,a in ipairs(FindAllOf('TJItem')or{})do
   if same(a) then found[#found+1]=a end
  end
  return found
 end
 local function near(v,s)
  return math.abs(v.X-s.x)<2 and math.abs(v.Y-s.y)<2 and math.abs(v.Z-s.z)<3
 end
 local function locate()
  local list=targets()
  if #list~=2 then return false end
  local refs={}
  for _,a in ipairs(list)do
   if not valid(a.CargoWeb)then return false end
   local v=loc(a)
   for _,i in ipairs({44,last})do if near(v,slots[i])then refs[i]=a end end
  end
  if not refs[44] or not refs[last] or name(refs[44])==name(refs[last]) then return false end
  for i,a in pairs(refs)do q.refs[i]=a;q.names[i]=name(a)end
  out('JOIN_DISTINCT',q.side,q.names[44],q.names[last])
  return true
 end
 local function inspect(i,phase)
  local a=q.refs[i];local s=slots[i]
  if not same(a) or name(a)~=q.names[i] or valid(a.Holder) or not valid(a.CargoWeb) then return false end
  local mask=a.CargoTie.Cells
  local ids=tiedCells[mask]
  if not ids or #ids~=1 or ids[1]~=i or (q.masks[i] and mask~=q.masks[i])then return false end
  local v=loc(a);local w=V(0,0,0);local e=V(0,0,0)
  sys:GetComponentBounds(a.CargoWeb,w,e,{})
  if not near(v,s) or math.abs(w.X-s.x)>20 or math.abs(w.Y-s.y)>20 or
     w.Z<s.z-3 or w.Z>s.z+90 or e.X<1 or e.Y<1 then return false end
  if phase then
   q.masks[i]=mask
   out('JOIN_OBS',q.side,phase,i,name(a),a.Kind,a.Seed,a.CargoLot,mask,ids[1],vec(v),vec(w),vec(e),a.CargoTie.bTurned)
  end
  return true
 end
 local function record(phase)
  assert(#targets()==2 and q.names[44]~=q.names[last],'fixture count / identity mismatch')
  assert(inspect(44,phase) and inspect(last,phase),'readback failed')
 end
 local function untied(c,save)
  local a=q.refs[last]
  if not (same(a) and name(a)==q.names[last] and name(c.Held)==name(a) and
          not valid(a.CargoWeb) and a.CargoTie.Cells==0)then return false end
  if save then
   assert(inspect(44,'held'),'other case moved')
   out('JOIN_HELD',q.side,name(c.Held),name(a),a.CargoTie.Cells,valid(a.CargoWeb))
  end
  return true
 end
 local function stable(t,ok,dt)
  if not ok then q.stable=nil;return false end
  q.stable=q.stable or t
  return t-q.stable>=dt
 end
 local function diagnostics(t)
  if not q.start then return end
  if t>q.nextReport then
   q.nextReport=t+2
   local list=targets()
   out('JOIN_WAIT',q.side,q.stage,t-q.start,#list)
   for _,a in ipairs(list)do
    local w=V(0,0,0)
    if valid(a.CargoWeb)then sys:GetComponentBounds(a.CargoWeb,w,{},{})end
    out('JOIN_STATE',q.side,name(a),a.CargoTie.Cells,vec(loc(a)),valid(a.CargoWeb),vec(w),name(a.Holder))
   end
  end
  assert(t-q.start<(q.stage=='peer' and 25 or 12),'timeout '..q.stage)
 end
 local function host(m,t)
  local g=m.game
  if q.stage=='idle'then
   q.side='host'
   RegisterHook('/Script/TrashJet.TJCrew:ServerWorkCargo',function(ctx,expected,cell,work)
    local a=expected:get()
    if same(a)then
     out('JOIN_RX',ctx:get():IsLocallyControlled() and 'host' or 'guest',name(a),cell:get(),work:get())
    end
   end,function()end)
   assert(not next(m.users),'guest arrived too early')
   g.s.Phase=1;g.s.PhaseStart=t
   setStage('init',t)
  elseif q.stage=='init' and t-q.start>.35 then spawnCase(g,44,t)
  elseif q.stage=='grab' and t-q.start>.32 then
   local a=q.refs[q.focus]
   g.c:ServerGrab(a,loc(a));setStage('bind',t)
  elseif q.stage=='bind' and t-q.start>.55 then
   bindOrTake(g,q.focus,0);setStage('stow',t)
  elseif q.stage=='stow' then
   assert(not next(m.users),'guest arrived during preloading')
   if stable(t,inspect(q.focus),.27)then
    if q.focus==44 then
     assert(inspect(44,'floor'));spawnCase(g,last,t)
    else
     record('before')
     g.c.CharacterMovement:StopMovementImmediately()
     move(g.c,slots[1].x,-42,153);g.pc:SetControlRotation(R(0,-90))
     setStage('peer',t);out('JOIN_READY','both_stowed')
    end
   end
  elseif q.stage=='peer' then
   assert(inspect(44) and inspect(last),'preloaded item lost while waiting')
   local c=remote(g)
   if next(m.users) and valid(c)then
    q.remote=c;crew(c,last)
    record('arrival')
    setStage('take',t);signal(m,'late-take')
   end
  elseif q.stage=='take'then
   if stable(t,untied(q.remote),.12) then
    assert(untied(q.remote,true))
    setStage('replace',t);signal(m,'late-replace')
   end
  elseif q.stage=='replace'then
   if stable(t,inspect(last),.32)then
    record('restored');signal(m,'late-confirm')
    q.done=true;out('JOIN_DONE','host')
   end
  end
 end
 local function guest(m,t)
  local g=m.game
  local msg=m.pads[2].Detail:ToString()
  if q.stage=='idle' then q.side='guest';setStage('locate',t)end
  if q.stage=='locate' then
   if msg=='late-take' and locate()then
    crew(g.c,last,g.pc);setStage('read',t)
   end
  elseif q.stage=='read' then
   if stable(t,inspect(44)and inspect(last),.48)then
    record('arrival');bindOrTake(g,last,2);setStage('held',t)
   end
  elseif q.stage=='held'then
   if stable(t,msg=='late-replace' and untied(g.c),.42)then
    assert(untied(g.c,true))
    bindOrTake(g,last,0);setStage('restore',t)
   end
  elseif q.stage=='restore'then
   if stable(t,msg=='late-confirm' and inspect(last),.25)then
    record('restored')
    q.done=true;out('JOIN_DONE','guest')
   end
  end
 end
 local function tick(m,t)
  if q.done then return end
  if q.masks[44]then assert(inspect(44),'other case changed while joining or interacting')end
  diagnostics(t)
  if m.host then host(m,t)else guest(m,t)end
 end
 local function checked(m,t)
  local ok,why=pcall(tick,m,t)
  if not ok then q.done=true;out('JOIN_FAIL',q.side,q.stage,why)end
 end
 local old=A380.pulse
 function A380:pulse(t)old(self,t);checked(mpSession,t)end
 local inputs=MP.inputs
 function MP:inputs(t)inputs(self,t);checked(self,t)end
end
installJoinCheck()
end
