local n=0
local function tick()
 local w=get('World')
 if name(w)=='L_Menu'then openOnce(w)end
 local s=get('TJGameState');local p=get('TJPlane')
 local c=valid(w)and gs:GetPlayerPawn(w,0)
 if name(w)=='L_Game' and s and p and valid(c)and not sys:IsStandalone(w) and sys:IsServer(w)==host and #(FindAllOf('TJCrew')or{})==2 then
  n=n+1
  if n==3 then report('before',s,p,c) end
  if n==6 and host then
   fit(p);seatlayout(p);model(p);out('MODEL_DONE',plan.signature)
  end
  if n==19 or n==35 then report('after'..n,s,p,c) end
  if n>37 then out('NET_DONE');return end
 end
 later(160,tick)
end
later(1200,tick)
