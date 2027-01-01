-- Player-controlled standalone game. No scripted pilot, item creation or time scaling.
play(function()
 local p,s,c,pc=get('TJPlane'),get('TJGameState'),get('TJCrew'),get('TJPlayerController')
 assert(p and s and c and pc and sys:IsStandalone(p),'Offline game required')
 local game=A380:create(p,s,c,pc)
 Cases.listen(game)
 model(p)
 local started=now(s)
 local shown,checked=false,false
 local function state(label)
  if not valid(p) or not valid(s) or not valid(game.c) or not valid(game.pc) then return end
  local count=0
  for i=0,#plan.seats-1 do if valid(game.seats[i])then count=count+1 end end
  out(label,'phase',s.Phase,'staging',s.bStaging,'lost',game.c.bLost,'crew',vec(loc(game.c)),
   'stairs','native-v2','crewTick',game.c:IsActorTickEnabled(),'ignoreMove',game.pc:IsMoveInputIgnored(),'ignoreLook',game.pc:IsLookInputIgnored(),
   'cursor',game.pc.bShowMouseCursor,'seats',count,'tickets',s.SeatsTaken)
 end
 local function tick()
  if not valid(s) or not valid(p) then out('SCENE_LEFT');return end
  if not valid(game.pc) or not valid(game.c)then
   if not sys:IsStandalone(p)then return end
   game.pc=get('TJPlayerController');game.c=get('TJCrew')
   if not game.pc or not game.c then return 400 end
  end
  local t=now(s)
  game:keys(t);game:pulse(t)
  Boarding.update(game,t)
  Cases.update(game,t)
  Deck.update(game,t)
  local elapsed=t-started
  if not shown and elapsed>=.55 then shown=true;state('LIVE_READY')end
  if not checked and elapsed>=6.5 then checked=true;state('LIVE_CHECK')end
  return 5
 end
 runSession(tick,function(err,count)
  if valid(p) and valid(s) and count<3 then out('UPDATE_RETRY',count,err);return true end
  out('EXCEPTION',err);out('FINISH')
 end)
end)
