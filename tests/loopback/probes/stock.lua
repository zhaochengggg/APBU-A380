local n,n2=0,0
local function tick()
 n=n+1
 local w=get('World')
 if name(w)=='L_Menu' then openOnce(w) end
 local s=get('TJGameState')
 local p=get('TJPlane')
 local crew=FindAllOf('TJCrew')or{}
 local pc=valid(w)and gs:GetPlayerController(w,0)
 local c=valid(w)and gs:GetPlayerPawn(w,0)
 local us = valid(w)and sys:IsStandalone(w)
 local auth = valid(w)and sys:IsServer(w)
 local two=(#crew==2 and not us and valid(c)and valid(s)and valid(p)and auth==host)
 if two then n2=n2+1 end
 if n<8 or n%5==0 or n2==1 then
  out('NET',n,name(w),'solo',us,'server',auth,'pc',name(pc),'local',name(c),'crew',#crew,'phase',s and s.Phase,'stage',s and s.bStaging,'planes',#(FindAllOf('TJPlane')or{}),'stations',#(FindAllOf('TJStation')or{}),'mode',name(get('TJGameMode')))
  for _,a in ipairs(crew)do out('CREW',name(a),vec(loc(a)),a:IsLocallyControlled(),a:GetLocalRole(),try(function()return a.PlayerState.PlayerId end,-1),name(a.Seat))end
 end
 if n2>4 and n2<=12 and not host then c:AddMovementInput(V(1,0,0),1,false)end
 if n2>=21 then out('NET_DONE');return end
 later(200,tick)
end
later(1200,tick)
