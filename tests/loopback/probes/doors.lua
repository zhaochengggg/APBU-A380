-- @step
  if t-last>=.33 then show('T',t);last=t end
  local a=plan.entry
  local b=plan.doors[2]
  local function interact(i,id)
   local st=A.doors[i].station
   face(st)
   once(id,.3,function()out('PEER_INTERACT',i,st.State,vec(loc(c)));c:ServerInteract(st)end)
  end
  if not host then
   if stage==0 and t>.45 then stage=1;stands(200,-43,474)
   elseif stage==1 and t>2.6 then stage=2;stands(a.x,a.mid+110,a.z)
   elseif stage==2 and t>5.5 then stage=3;stands(b.x,b.mid-110,b.z)
   elseif stage==3 and t>8.3 then stage=4;stands(65,-3,84)
   end
  end
  if not host then
   local z=loc(c).Z
   if z>530 and z<560 and loc(c).X<415 then c:AddMovementInput(V(1,0,0),1,false)
   elseif near(a.x,a.mid+110,a.z)then interact(1,1)
   elseif near(b.x,b.mid-110,b.z)then interact(2,2)
   elseif near(100,-3,84,105)then c:AddMovementInput(V(1,0,0),1,false)end
  end
  if t>10.2 then show('END',t);out('NET_DONE');return end
