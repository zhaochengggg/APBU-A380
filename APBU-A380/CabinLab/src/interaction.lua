-- Read the local controller only. A short press can begin and end in one
-- engine frame. A held key must not retrigger an action on the next frame.
local function button(pc,k)
 local key={KeyName=FName(k)}
 return pc:IsInputKeyDown(key),pc:WasInputKeyJustPressed(key)
end
local function tapped(pc,k)
 local down,tap=button(pc,k)
 return down or tap
end
local function edge(state,pc,k,t)
 local down,tap=button(pc,k)
 local prev=state[k]
 state[k]=down
 if tap or down and not prev then
  local id=k..'_at'
  if t-(state[id]or -50)>.075 then state[id]=t;return true end
 end
 return false
end
local function handsFree(c,pc)
 return valid(c) and valid(pc) and not c.bLost and not valid(c.Seat)
  and not pc.bShowMouseCursor and not pc:IsMoveInputIgnored() and not gs:IsGamePaused(c)
end
local function lookRay(c)
 local cam=c.Cam
 return air(cam:K2_GetComponentLocation()),cam:GetForwardVector()
end
local function aimScore(u,r,x,y,z)
 local a,b,d=x-u.X,y-u.Y,z-u.Z
 local length=math.max(.1,math.sqrt(a*a+b*b+d*d))
 return (r.X*a+r.Y*b+r.Z*d)/length,length
end
local function nearAim(c,pt,maxDist,limit)
 local u,r=lookRay(c)
 local dot,dist=aimScore(u,r,pt[1],pt[2],pt[3])
 return dist<maxDist and dot>limit
end

-- The original climb target uses one rail at a time. This lab is
-- standalone. Select the fitted rail near the player and hold it stable
-- until the game releases the ladder. Never drive or relocate the crew.
local function selectRail(A,c,q)
 if not selectHatch then return end
 local climbing=valid(c.ClimbLadder)
 local h=plan.hatch
 if not climbing then
  local inner=h and math.abs(q.X-h.x)<350 and math.abs(q.Y-h.y)<234 and q.Z>h.q-14 or false
  if inner~=A.innerRail then
   if inner then assert(selectHatch(true))else assert(selectWing(true))end
   local w=plan.service.ladder
   if inner then
    move(A.nativeLadder,h.x,h.y-28,(h.q+h.ht)/2+60)
   else
    move(A.nativeLadder,w.x,(w.path[1][2]+30)*.5,(w.foot+w.top)*.5+60)
   end
   A.innerRail=inner
  end
 end
 if h and valid(A.cover)then
  local crossing=math.abs(q.X-h.x)<h.l/2+25 and math.abs(q.Y-h.y)<h.w/2+25 and math.abs(q.Z-h.ht)<65
  local open=(A.innerRail and climbing)or(A.lidOpen and crossing and not c.bLost)or false
  if A.lidOpen~=open or A.lidArt~=A.meshes then
   A.cover:SetCollisionEnabled(open and 0 or 3)
   if A.meshes and valid(A.meshes.HatchCover)then A.meshes.HatchCover:SetVisibility(not open,false)end
   A.lidArt=A.meshes;A.lidOpen=open
  end
 end
end
