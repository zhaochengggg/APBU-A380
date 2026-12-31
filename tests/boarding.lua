-- Two isolated copies. Script the camera and E edge at the input boundary.
-- No ticket writes, no substitute passengers. Day 1, 3x, stock 02.
do
 local side='@@SIDE@@'
 local stage,since,reported,limit=0,0,-1,0
 local function tick()
  local m=mpSession
  local g=m and m.game
  if not g or not m.running then return end
  local c,pc,s=g.c,g.pc,g.s
  local t=now(s)
  if reported~=stage then
   out('BOARD_STAGE',side,stage,t,name(planeState.podium),g.gateOpen,g.autoGate,s.SeatsTaken)
   reported=stage;limit=t+16
  end
  if not valid(planeState.podium)then error('missing podium')end
  if t>limit and stage<(m.host and 6 or 3)then
   error('gate wait '..stage..' '..tostring(g.gateOpen)..' '..tostring(g.autoGate)..' '..vec(loc(c)))
  end
  local v=planeState.podium:K2_GetComponentLocation()
  if m.host then
   if not next(m.users)then return end
   if stage==0 or stage==1 and t-since>1.25 then
    local menu=station(23)
    local q=loc(menu)
    move(c,q.X,q.Y-92,-80);pc:SetControlRotation(R(0,90,0))
    c:ServerInteract(menu)
    since=t;stage=stage+1
   elseif stage==2 and s.Phase==1 then
    for _,a in ipairs(FindAllOf('TJCrew')or{})do
     if m.users[name(a)]then
      move(a,v.X+36,v.Y-96,-90)
      stage=3
      break
     end
    end
   elseif stage==3 and s.SeatsTaken==1 and not g.autoGate and valid(s.GatePax)then
    since=t;stage=4
   elseif stage==4 and t-since>.6 then
    assert(not g.autoGate and s.SeatsTaken==1 and valid(s.GatePax))
    c:ServerInteract(s.GatePax)
    out('BOARD_MANUAL',s.SeatsTaken)
    stage=5
   elseif stage==5 and g.autoGate then
    for _,a in ipairs(FindAllOf('TJCrew')or{})do
     move(a,m.users[name(a)] and 650 or 855,-2270,-90)
    end
    stage=6
   end
  else
   if g.gateOpen and stage==0 and loc(c).Y<v.Y-170 then
    move(c,v.X+36,v.Y-96,-90)
   elseif g.gateOpen and loc(c).Y>v.Y-170 and stage<3 then
    local camera=pc.PlayerCameraManager
    local target=V(v.X+36,v.Y-21,v.Z+104.5)
    local eye=camera:GetCameraLocation()
    pc:SetControlRotation(km:FindLookAtRotation(eye,target))
    if Boarding.hit(planeState.podium,eye,km:GetForwardVector(camera:GetCameraRotation())) and
      ((stage==0 and not g.autoGate) or (stage==1 and g.autoGate and s.SeatsTaken==1)
       or (stage==2 and not g.autoGate and s.SeatsTaken==2))then
     local original=button
     button=function(controller,k)
      if k=='E' then return true,true end
      return original(controller,k)
     end
     Boarding.update(g,t,m,m.pads[BOARD])
     button=original
     out('BOARD_INPUT',stage,s.SeatsTaken)
     stage=stage+1
    end
   elseif stage==3 and g.autoGate and loc(c).Y>v.Y-170 then
    move(c,650,-2270,-90)
   end
  end
  if s.SeatsTaken==9 and not g.gateOpen and not g.autoGate and stage==(m.host and 6 or 3) then
   out('BOARD_DONE',side,s.SeatsTaken)
   return true
  end
 end
 local function poll()
  if not tick()then later(85,poll)end
 end
 later(300,poll)
end
