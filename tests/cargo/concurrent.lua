-- QA only. Append in the isolated loopback runner after crew.lua. No input hook,
-- manual tie result, requested cell number, web creation or stow correction.
do
local function installFixedQA()
 local function setDetail(a,v) if a.Detail:ToString()~=v then a.Detail=v;a:ForceNetUpdate()end end
 for _,u in ipairs({{0xbfc,"Cell","Int"},{0xc08,"PromptSize","Int"},{0xc00,"AimAction","Str"},{0xc20,"AimKey","Str"}})do
  RegisterCustomProperty({Name="FixedQA"..u[2],BelongsToClass="/Script/TrashJet.TJCrew",
   OffsetInternal=u[1],Type=PropertyTypes[u[3]..'Property']})
 end
 local scenario='@@CASE@@'
 -- Physical cells 1..22,23..44 are selected from geometry, not from any active
 -- bank's lookup table. They are used only for moving the test crew and
 -- verifying observations. ServerWorkCargo receives the real reticle code.
 local slots={}
 local offset=0
 for _,o in ipairs(plan.mounts)do
  if o.rail then
   assert(o.cols==22,'Test needs all 22 columns')
   for row=0,1 do
    for col=1,o.cols do
     local j=row*o.cols+col
     local p=o.points[j]
     slots[o.cols*row+col]={x=p[1],y=p[2],z=p[3],row=row,id=offset+j}
    end
   end
   break
  end
  offset=offset+#o.points
 end
 assert(#slots==44 and #fixedCells==60,'60 cell build required')
 local specs={
  [151]={kind=42,aim=1,cells={1}},
  [152]={kind=42,aim=44,cells={44}},
  [153]={kind=39,aim=20,cells={19,20}},
  [154]={kind=36,aim=20,cells={19,20,41,42}},
  [155]={kind=42,aim=2,cells={2}},
  [156]={kind=20,aim=2,cells={2}},
  [157]={kind=20,aim=18,cells={18}},
  [158]={kind=20,aim=20,cells={20}},
  [159]={kind=37,aim=19,cells={19,41}},
 }
 if scenario=='edge'then
  specs[154]={kind=36,aim=22,cells={21,22,43,44}}
 end
 local jobs={}
 local function add(tag,guest,host)
  jobs[#jobs+1]={tag=tag,guest=guest,host=host}
 end
 if scenario=='parallel' or scenario=='all' then
  add('parallel',152,151)
  if scenario=='parallel' then add('take',152);add('reload',152) end
 end
 if scenario=='rotate' then
  add('blockleft',157)
  add('blockright',158)
  add('rotate',159)
 end
 if scenario=='bike' or scenario=='all' then
  add('bike',153)
  if scenario=='all' then add('unbike',153)end
 end
 if scenario=='piano' or scenario=='edge' or scenario=='all' then add('piano',154)end
 if scenario=='race' or scenario=='all' then add('race',156,155)end
 local qa={n=0,stage='idle',seen={},expected={},mask={},side='?',done=false}
 local function take()
  local k=qa.job.tag
  return k=='take' or k=='vacate' or k=='unbike'
 end
 local function peer(g)
  for _,c in ipairs(FindAllOf('TJCrew')or{})do
   if valid(c) and name(c)~=name(g.c) then return c end
  end
 end
 local function fetch(seed)
  local a=qa.seen[seed]
  if valid(a) and a.Seed==seed and a.CargoLot==50 then return a end
  for _,v in ipairs(FindAllOf('TJItem')or{})do
   if valid(v) and v.Seed==seed and v.CargoLot==50 then
    assert(v.Kind==specs[seed].kind,'wrong item kind for seed '..seed)
    qa.seen[seed]=v
    return v
   end
  end
 end
 local function placeCrew(c,seed,pc)
  local s=slots[specs[seed].aim]
  local x=s.x
  if qa.job.tag=='race' then x=x+(seed==155 and -51 or 51)end
  local y=s.row==0 and -42 or -25
  c.CharacterMovement:StopMovementImmediately()
  move(c,x,y,153)
  if pc then
   local yaw=math.deg(math.atan(s.y-y,s.x-x))
   pc:SetControlRotation(R(s.row==0 and -54 or -40,yaw))
  end
 end
 local function createFixture(g,seed)
  if not seed or take() or qa.job.tag=='reload' then return end
  local s=slots[specs[seed].aim]
  local x=s.x
  if qa.job.tag=='race' then x=x+(seed==155 and -51 or 51)end
  assert(not valid(fetch(seed)),'duplicate fixture')
  -- A loose piano at the very last column would overlap the end wall
  -- and the crew. Start it loose in the clear 2x2 area before grabbing it.
  local y,z=24,110
  if scenario=='edge' then x=x-44;y=99;z=s.z+2 end
  local a=spawn(g.p,'TJItem',x,y,z,function(v)
   v.Kind=specs[seed].kind;v.Seed=seed;v.CargoLot=50
  end)
  qa.seen[seed]=a
  out('FIXED_SPAWN',qa.job.tag,seed,specs[seed].kind,name(a),vec(loc(a)))
 end
 local function prepare(m,t,n)
  local g=m.game
  if qa.job and (qa.job.tag=='vacate' or qa.job.tag=='unbike')then qa.expected[qa.job.guest]=nil end
  local job=jobs[n]
  qa.n=n;qa.job=job;qa.side=m.host and 'host' or 'guest'
  qa.start=t;qa.stage='prepare';qa.sent=false;qa.ack=false;qa.reason='not started'
  qa.turn=nil;qa.turned=false;qa.inspectAt=0;qa.goodSince=nil;qa.grabAt=nil
  qa.localSeed=job[qa.side]
  out('FIXED_BEGIN',qa.side,job.tag,n,t)
  if m.host then
   local c=assert(peer(g),'missing remote pawn')
   placeCrew(c,job.guest)
   if job.host then placeCrew(g.c,job.host,g.pc)
   else
    g.c.CharacterMovement:StopMovementImmediately()
    move(g.c,slots[1].x-120,-42,153)
    g.pc:SetControlRotation(R(0,-90))
   end
   createFixture(g,job.host);createFixture(g,job.guest)
   setDetail(m.pads[2],'Q'..n)
  else
   placeCrew(g.c,job.guest,g.pc)
  end
  if job.tag~='race' then
   if job.host then qa.expected[job.host]='tied'end
   qa.expected[job.guest]=take() and 'hand' or 'tied'
  end
 end
 local function input(g,seed)
  local c=g.c
  local a=fetch(seed)
  local code=c.FixedQACell
  local size=c.FixedQAPromptSize
  local key=c.FixedQAAimKey:ToString()
  local action=size>0 and size<220 and c.FixedQAAimAction:ToString() or '-'
  local q,d=lookRay(c)
  local s=slots[specs[seed].aim]
  local k=(s.z-.55-q.Z)/d.Z
  local ex=q.X+k*d.X-s.x
  local ey=q.Y+k*d.Y-s.y
  out('FIXED_AIM',qa.side,qa.job.tag,seed,code,key,action,name(c.Held),vec(q),vec(d),ex,ey)
  assert(valid(a) and code>=0 and key=='LMB' and action~='-','no native cargo reticle')
  if action:find('[\128-\255]')then
   assert(action:find(take() and '拿走' or '绑好',1,true),'not a native cargo prompt')
  end
  assert(k>0 and math.abs(ex)<44 and math.abs(ey)<40,'test ray missed intended cell')
  local actual=fixedCells and fixedCells[code+1] or nil
  local hit=false
  for _,i in ipairs(specs[seed].cells)do if slots[i].id==actual then hit=true end end
  out('FIXED_CELL',qa.side,qa.job.tag,seed,code,actual,s.id)
  assert(actual and ((take() and hit) or actual==s.id),'reticle decoded to wrong physical cell')
  if take() then
   assert(not valid(c.Held) and valid(a.CargoWeb),'item not available for removal')
  else
   assert(name(c.Held)==name(a) and a.CargoTie.Cells==0,'wrong object in hand')
  end
  if qa.job.tag=='bike' then qa.before=V(d.X,d.Y,d.Z)end
  return a,code,take() and 2 or 0
 end
 local function commit(m,t)
  local g=m.game
  qa.fired=t;qa.stage='check';qa.reason='waiting for native decision'
  if not qa.localSeed then return end
  local a,code,work=input(g,qa.localSeed)
  -- The peer's two ordered RPCs share a frame. The first just marks the
  -- instant the host presses its own action; neither RPC conveys a QA slot.
  if not m.host then g.c:ServerInteract(m.pads[2])end
  out('FIXED_PRESS',qa.side,qa.job.tag,qa.localSeed,code,work,t)
  g.c:ServerWorkCargo(a,code,work)
 end
 local function stillHeld(g,a,who)
  local c=who==qa.side and g.c or peer(g)
  return (valid(c) and (name(c.Held)==name(a) or name(a.Holder)==name(c)))
 end
 local function updateTurn(g,t)
  if qa.job.tag~='bike' or qa.side~='guest' or qa.turned then return end
  local a=fetch(153)
  if not valid(a)then return end
  if a.CargoTie.Cells~=0 and not valid(a.CargoWeb)then
   if not qa.turn and t-qa.fired>.07 then
    qa.turn=t
    g.pc:SetControlRotation(R(-32,151))
   elseif qa.turn then
    local _,d=lookRay(g.c)
    local dot=d.X*qa.before.X+d.Y*qa.before.Y+d.Z*qa.before.Z
    if dot<.86 then
     out('FIXED_TURN',t-qa.fired,dot,a.CargoTie.Cells,valid(a.CargoWeb),g.c.FixedQACell)
     qa.turned=true
    end
   end
  end
 end
 local function inspect(g)
  local observations={}
  if qa.side=='guest' and qa.job.tag=='bike' and not qa.turned then return nil,'no observed mid-stow turn' end
  if qa.job.tag=='race' then
   local a,b=fetch(155),fetch(156)
   if not valid(a)or not valid(b)then return nil,'missing contenders'end
   local first,second=a.CargoTie.Cells~=0,b.CargoTie.Cells~=0
   if first==second then return nil,'race needs exactly one accepted tie' end
   qa.expected[155]=first and 'tied' or 'hand'
   qa.expected[156]=second and 'tied' or 'hand'
  end
  for seed,state in pairs(qa.expected)do
   local a=fetch(seed)
   if not valid(a)then return nil,'missing fixture '..seed end
   local spec=specs[seed]
   if state=='hand' then
    local who=seed==155 and 'host' or 'guest'
    if a.CargoTie.Cells~=0 or valid(a.CargoWeb) or not stillHeld(g,a,who)then
     return nil,'expected in '..who..' hand '..seed..' '..name(a.Holder)..' '..a.CargoTie.Cells
    end
    local rec=g.hold and g.hold.tied and g.hold.tied[name(a)]
    if rec then return nil,'removed item still occupies cells '..seed end
    observations[#observations+1]={seed,'hand',who}
   else
    if a.CargoTie.Cells==0 or valid(a.Holder) or not valid(a.CargoWeb)then
     return nil,'tie incomplete '..seed..' '..a.CargoTie.Cells..' '..tostring(valid(a.CargoWeb))
    end
    local x,y,z,ids=0,0,0,{}
    for _,idx in ipairs(spec.cells)do
     local s=slots[idx]
     x=x+s.x;y=y+s.y;z=z+s.z;ids[#ids+1]=s.id
    end
    local n=#spec.cells
    x=x/n;y=y/n;z=z/n
    local v=loc(a);local w=V(0,0,0);local e=V(0,0,0)
    sys:GetComponentBounds(a.CargoWeb,w,e,{})
    local cells=assert(tiedCells and tiedCells[a.CargoTie.Cells],'unmapped occupied code '..a.CargoTie.Cells)
    if seed==159 and not a.CargoTie.bTurned then return nil,'native item did not rotate' end
    local actual=table.concat(cells,'.')
    if actual~=table.concat(ids,'.') then return nil,'decoded tie occupies wrong cells '..seed..' '..actual end
    local rec=g.hold and g.hold.tied and g.hold.tied[name(a)]
    if rec and rec.cells then
     local copied={}
     for _,id in ipairs(rec.cells)do copied[#copied+1]=id end
     table.sort(copied)
     if table.concat(copied,'.')~=actual then return nil,'Lua tracking differs from native tie '..seed end
    end
    if math.abs(v.X-x)>2 or math.abs(v.Y-y)>2 or math.abs(v.Z-z-(spec.kind==42 and 8.1 or 0))>3 then
     return nil,'cargo wrong position '..seed..' '..vec(v)..' expected '..vec(V(x,y,z))
    end
    if math.abs(w.X-x)>20 or math.abs(w.Y-y)>20 or w.Z<z-3 or w.Z>z+160 or e.X<1 or e.Y<1 then
     return nil,'web wrong position '..seed..' '..vec(w)..' extents '..vec(e)
    end
    if qa.mask[seed] and qa.mask[seed]~=a.CargoTie.Cells then
     return nil,'settled mask changed '..seed..' '..qa.mask[seed]..'->'..a.CargoTie.Cells
    end
    observations[#observations+1]={seed,'tied',a.CargoTie.Cells,actual,vec(v),vec(w),vec(e),a.CargoTie.bTurned}
   end
  end
  return observations
 end
 local function afterCheck(m,t)
  local g=m.game
  updateTurn(g,t)
  if t<qa.inspectAt or t-qa.fired<.28 then return end
  qa.inspectAt=t+.055
  local samples,reason=inspect(g)
  if not samples then qa.goodSince=nil;qa.reason=reason;return end
  qa.goodSince=qa.goodSince or t
  if t-qa.goodSince<.17 then return end
  for _,v in ipairs(samples)do
   if v[2]=='tied'then qa.mask[v[1]]=v[3]else qa.mask[v[1]]=nil end
   out('FIXED_OBS',qa.side,qa.job.tag,table.unpack(v))
  end
  qa.stage='confirmed'
  out('FIXED_PASS',qa.side,qa.job.tag,t-qa.fired)
  if not m.host then g.c:ServerInteract(m.pads[2])end
 end
 local function nextJob(m,t)
  if qa.n==#jobs then
   setDetail(m.pads[2],'Q99')
   qa.stage='end';qa.finishAt=t+.50;return
  end
  prepare(m,t,qa.n+1)
 end
 local function step(m,t)
  if qa.done then return end
  local g=m.game
  for seed,mask in pairs(qa.mask)do
   if qa.expected[seed]=='tied' then
    local a=fetch(seed)
    assert(valid(a) and a.CargoTie.Cells==mask and valid(a.CargoWeb),
      'settled item lost its web or changed cells during another action '..seed)
   end
  end
  if m.host then
   if not next(m.users)then return end
   if qa.stage=='idle'then
    RegisterHook('/Script/TrashJet.TJCrew:ServerWorkCargo',function(ctx,expected,cell,work)
     local a=expected:get()
     if valid(a) and a.CargoLot==50 and specs[a.Seed] then
      local side=ctx:get():IsLocallyControlled() and 'host' or 'guest'
      out('FIXED_ARRIVE',side,qa.job and qa.job.tag or '-',a.Seed,cell:get(),work:get(),now(g.s))
     end
    end,function()end)
    g.s.Phase=1;g.s.PhaseStart=t;qa.stage='start';qa.open=t+.42
    out('FIXED_CASE',scenario,#jobs)
    return
   end
   if qa.stage=='start'then if t>=qa.open then nextJob(m,t)end;return end
   if qa.stage=='end'then
    if t>=qa.finishAt then out('FIXED_DONE','host',scenario);qa.done=true end
    return
   end
   if qa.stage=='cleanup'then
    assert(t-qa.start<9,'timeout during fixture cleanup')
    local a=fetch(qa.job.guest)
    if valid(a) and not valid(a.Holder) and a.CargoTie.Cells==0 and not valid(a.CargoWeb) then
     out('FIXED_CLEAN',qa.job.tag,a.Seed)
     a:K2_DestroyActor()
     nextJob(m,t)
    end
    return
   end
  else
   local n=tonumber(m.pads[2].Detail:ToString():match('^Q(%d+)$') or '')
   if not n or g.s.Phase~=1 then return end
   if n==99 then
    assert(qa.n==#jobs and qa.stage=='confirmed','missing previous step')
    out('FIXED_DONE','guest',scenario);qa.done=true;return
   end
   if n~=qa.n then
    assert(n==qa.n+1,'skipped QA phase')
    prepare(m,t,n)
   end
  end
  if t-qa.start>9 then
   error('timeout '..qa.stage..' '..qa.job.tag..' '..qa.reason)
  end
  if qa.stage=='prepare' then
   local seed=qa.localSeed
   if seed and not take() and qa.job.tag~='reload' and not qa.sent and t-qa.start>.30 then
    local a=fetch(seed)
    if not valid(a)then qa.reason='missing spawned item '..seed;return end
    out('FIXED_GRAB',qa.side,seed,vec(loc(g.c)),vec(loc(a)),name(g.c.Held))
    g.c:ServerGrab(a,loc(a));qa.sent=true;qa.grabAt=t
   end
   if not m.host and t-qa.start>(qa.sent and .94 or .47) and t-(qa.grabAt or 0)>.33 then
    if not take()and not valid(g.c.Held) and t-qa.start<1.55 then return end
    commit(m,t)
   end
  elseif qa.stage=='check' then
   afterCheck(m,t)
  elseif m.host and qa.stage=='confirmed' and qa.ack then
   if qa.job.tag=='vacate' or qa.job.tag=='unbike' then
    local c=peer(g)
    assert(valid(c.Held) and c.Held.Seed==qa.job.guest,'cleanup needs released fixture in hand')
    c:ServerRelease(0);qa.stage='cleanup'
   else nextJob(m,t)end
  end
 end
 local function protected(f,...)
  local good,why=pcall(f,...)
  if not good then qa.done=true;out('FIXED_FAIL',qa.side,qa.n,qa.stage,why)end
 end
 local oldCommand=MP.command
 function MP:command(c,id)
  if id==2 and self.host and not qa.done then
   if qa.stage=='prepare'then protected(commit,self,now(self.s))
   elseif qa.stage=='check'or qa.stage=='confirmed'then qa.ack=true end
   return
  end
  return oldCommand(self,c,id)
 end
 local pulse=A380.pulse
 function A380:pulse(t)
  pulse(self,t)
  protected(step,mpSession,t)
 end
 local receive=MP.inputs
 function MP:inputs(t)
  receive(self,t)
  protected(step,self,t)
 end
end
installFixedQA()
end
