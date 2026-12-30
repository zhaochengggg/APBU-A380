-- QA only. Append to a temporary copy of the assembled crew.lua in the
-- isolated test runner. Do not install as a separate mod. In a level plane,
-- vary pitch and roll in both directions. Sample BEFORE any Lua correction.
-- There is no input injection and no write to a game object in this probe.
do
 local oldFit=fit
 fit=function(p,session)
  local ball,panel
  for _,o in ipairs(FindAllOf('StaticMeshComponent')or{})do
   if name(o:GetOwner())==name(p)then
    local k=name(o.StaticMesh)
    if k=='SM_Horizon_Ball' then ball=o end
    if k=='SM_Cockpit_Panel' then panel=o end
   end
  end
  oldFit(p,session)
  assert(valid(ball) and valid(panel),'Missing attitude components')
  local bad,n,reported=0,0,false
  local low,high,minRoll,maxRoll=math.huge,-math.huge,math.huge,-math.huge
  local function sample()
   if not valid(p)then return end
   local v=ball:K2_GetComponentLocation()
   local c=panel:K2_GetComponentLocation()
   local roll=ball.RelativeRotation.Roll
   local z=v.Z-c.Z
   n=n+1
   if name(ball:GetAttachParent())~=name(panel) or
      math.abs(c.X-plan.pilot.dx)>.02 or math.abs(c.Z-plan.baseZ)>.02 or
      math.abs(v.X-c.X-1256.05)>3 or math.abs(v.Y-c.Y+76.5)>.1 or
      math.abs(z-114.26)>5 then
    bad=bad+1
    if bad==1 then out('ATTITUDE_FAIL',n,vec(c),vec(v),name(ball:GetAttachParent()))end
   end
   low=math.min(low,z);high=math.max(high,z)
   minRoll=math.min(minRoll,roll);maxRoll=math.max(maxRoll,roll)
   if not reported and bad==0 and high-low>1 and minRoll< -10 and maxRoll>10 then
    reported=true
    out('ATTITUDE_RANGE_OK',n,low,high,minRoll,maxRoll)
   end
  end
  if session.host then
   local before=A380.pulse
   function A380:pulse(t)sample();return before(self,t)end
  else
   local before=MP.receive
   function MP:receive(t)sample();return before(self,t)end
  end
 end
end
