-- Player-controlled standalone game. No scripted pilot, item creation or time scaling.
play(function()
 local p,s,c,pc=get('TJPlane'),get('TJGameState'),get('TJCrew'),get('TJPlayerController')
 assert(p and s and c and pc and sys:IsStandalone(p),'Offline game required')
 local game=A380:create(p,s,c,pc)
 local meshes=model(p,game.hold.layout);game.hold.markers=meshes
 local started=now(s)
 local shown,notified,checked=false,false,false
 local function state(label)
  if not valid(p) or not valid(s) or not valid(game.c) or not valid(game.pc) then return end
  local count=0
  for i=0,#plan.seats-1 do if valid(game.seats[i])then count=count+1 end end
  out(label,'phase',s.Phase,'staging',s.bStaging,'lost',game.c.bLost,'crew',vec(loc(game.c)),
   'stairs','native-v2','crewTick',game.c:IsActorTickEnabled(),'ignoreMove',game.pc:IsMoveInputIgnored(),'ignoreLook',game.pc:IsLookInputIgnored(),
   'cursor',game.pc.bShowMouseCursor,'seats',count,'tickets',s.SeatsTaken,'mode',game.mode)
 end
 local function tick()
  if not valid(s) or not valid(p) then out('SCENE_LEFT');return end
  if not valid(game.pc) or not valid(game.c)then
   if not sys:IsStandalone(p)then return end
   game.pc=get('TJPlayerController');game.c=get('TJCrew')
   if not game.pc or not game.c then later(400,tick);return end
  end
  local t=now(s)
  game:keys(t);game:pulse(t);game:prompt(t)
  local elapsed=t-started
  if not shown and elapsed>=.55 then shown=true;state('LIVE_READY')end
  if not notified and elapsed>=1.5 then
   notified=true
   if s.Phase==0 then
    game.reportKey='A380'
    game:message('主舱 '..plan.counts[1]..' 座   上舱 '..plan.counts[2]..' 座   F8 清点\n左键装卸   E 互动   F10 货梯脱困')
    game.reportKey=nil
    if game.report then game.report.untilT=t+5 end
   end
  end
  if not checked and elapsed>=6.5 then checked=true;state('LIVE_CHECK')end
  later(4,tick)
 end
 tick()
end)
