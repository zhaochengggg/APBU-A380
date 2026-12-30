-- 27472029 only, checked by the offline launcher. The stock passenger owns
-- a TArray<FVector> for boarding and leaving. UE4SS 4 can expose the leading
-- words of this private array but has no double property. Read/write three
-- 64-bit words per vector. Never allocate, grow or replace the UE buffer.
local function registerRoutes()
 for _,v in ipairs({{'CabinPath',0xb68,'ArrayProperty'},{'CabinPathCount',0xb70},{'CabinNext',0xb78}})do
  local prop={Name=v[1],Type=PropertyTypes[v[3]or 'IntProperty'],BelongsToClass='/Script/TrashJet.TJPassenger',OffsetInternal=v[2]}
  if v[3]then prop.ArrayProperty={Type=PropertyTypes.Int64Property}end
  RegisterCustomProperty(prop)
 end
end
local function doubleBits(value)return (string.unpack('<i8',string.pack('<d',value)))end
local function followRoute(r,steps)
 local a=r.who
 local q=a.CabinPath
 local n=#q
 local cursor=a.CabinNext
 -- Each Lua index addresses 8 bytes, the native num/max count 24-byte
 -- vectors. Use a small moving window. The game advances its cursor,
 -- chooses its own speed, handles obstructions and decides when to sit.
 local window=math.floor(n/3)
 if window<2 or n>q:GetArrayMax() or n~=a.CabinPathCount or cursor<0 then
  if not r.pathError then out('ROUTE_UNAVAILABLE',r.number,n,cursor);r.pathError=true end
  return
 end
 if r.writing and cursor==0 and r.ox==originX and r.oy==originY and r.oz==originZ then return end
 if r.writing then
  r.at=math.min(#steps,r.at+cursor)
  -- The demo considers horizontal proximity alone. A second passenger
  -- can deflect a walker around the foot of the stairs. Re-approach the
  -- missed landing instead of letting the final seat snap cross a deck.
  local v=loc(a)
  local missed=steps[r.at-1]
  if missed and (missed[5]=='step' or missed[5]=='entrance') and math.abs(v.Z-missed[3])>46 then
   local nextAt=r.at-1
   while nextAt>1 and steps[nextAt][5]=='step' and math.abs(v.Z-steps[nextAt][3])>46 do nextAt=nextAt-1 end
   r.at=nextAt
   out('PATH_LANDING',r.number,r.at,vec(v))
  end
 end
 local left=#steps-r.at+1
 for i=0,window-1 do
  local pt=steps[math.min(#steps,r.at+i)]
  q[3*i+1]=doubleBits(pt[1]-originX)
  q[3*i+2]=doubleBits(pt[2]-originY)
  q[3*i+3]=doubleBits(pt[3]-68-originZ)
 end
 a.CabinNext=0
 r.writing=true;r.ox,r.oy,r.oz=originX,originY,originZ
 if left<=window and math.abs(loc(a).Z-steps[#steps][3])<46 then
  -- Leave the final leg and the transition to the original state machine.
  a.CabinPathCount=left
  r.final=true
 end
end
local function outwardRoute(i)
 local src=plan.routes[i+1]
 local steps={}
 for n=#src,3,-1 do steps[#steps+1]=src[n]end
 return steps
end
