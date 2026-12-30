local function report(mark,s,p,c)
 local n=0;local placed=0;local higher=0
 local door,added,seat0,seat35
 local dup={}
 local duplicates=0
 for _,a in ipairs(FindAllOf('TJStation')or{}) do
  local k,i=a.Kind,a.Index
  local pt=loc(a)
  if k==18 then
   n=n+1
   if pt.Z>440 then higher=higher+1 end
   if i==0 then seat0=a end
   if i==35 then seat35=a end
   if dup[i]then duplicates=duplicates+1 end
   dup[i]=true
  elseif k==7 and i==0 then door=a
  elseif k==10 and i==2 then added=a end
 end
 local function desc(a)
  if not valid(a)then return '-' end
  return name(a)..'/'..vec(loc(a))..'/'..tostring(a.State)..'/'..a:GetLocalRole()..'/'..tostring(a.bReplicates)
 end
 local count,coll,procedural=0,0,0
 for _,o in ipairs(FindAllOf('BoxComponent')or{})do
  if name(o:GetOwner())==name(p)then count=count+1;if o:GetCollisionEnabled()~=0 then coll=coll+1 end end
 end
 for _,o in ipairs(FindAllOf('ProceduralMeshComponent')or{})do if name(o:GetOwner())==name(p) then procedural=procedural+1 end end
 local color={R=0,G=0,B=0,A=0}
 local function floor(x,y,z)
  local hit={}
  if sys:LineTraceSingle(c,V(x,y,z+28),V(x,y,z-11),0,false,{},0,hit,true,color,color,0)then return string.format('%.1f',hit.ImpactPoint.Z)end
  return '-'
 end
 out('COMPARE',mark,'stations',#FindAllOf('TJStation'),'chairs',n,'upper',higher,'duplicates',duplicates,'pboxes',count,'active',coll,'procedural',procedural,'floorUpperMainHold',floor(95,-43,474),floor(95,-43,250),floor(95,-20,84))
 out('STATIONS',mark,'entry',desc(door),'extra',desc(added),'0',desc(seat0),'35',desc(seat35))
end
