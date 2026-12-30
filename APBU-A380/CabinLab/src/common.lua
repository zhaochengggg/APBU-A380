local function out(...) local s={...};for i=1,select('#',...) do s[i]=tostring(s[i]) end; print('[A38] '..table.concat(s,' ')..'\n') end
local function try(f,default) local ok,a=pcall(f); if ok and a~=nil then return a end;return default end
local function valid(o) return o and try(function() return o:IsValid() end,false) end
local function name(o) return valid(o) and o:GetFName():ToString() or '-' end
local function vec(p) return string.format('%.2f,%.2f,%.2f',p.X,p.Y,p.Z) end
local function V(x,y,z) return {X=x,Y=y,Z=z} end
local function R(p,y,r) return {Pitch=p or 0,Yaw=y or 0,Roll=r or 0} end
local function loc(o) return o:K2_GetActorLocation() end
local function get(c) local o=FindFirstOf(c); if valid(o) then return o end end
local function later(ms,f)
 ExecuteWithDelay(ms,function()
  ExecuteInGameThread(function()
   local yes,why=pcall(f)
   if not yes then out('EXCEPTION',why);out('FINISH') end
  end)
 end)
end
out("BEGIN")
local function play(callback)
 local attempt=0;local opening=false
 local function poll()
  attempt=attempt+1
  local w=get('World')
  local c=get('TJCrew')
  if name(w)=='L_Game' and c and get('TJPlane') then
   out('SCENE',name(w),name(c),vec(loc(c)))
   later(600,callback)
  elseif attempt>85 then out('TIMEOUT',name(w),name(c));out('FINISH')
  else
   if name(w)=='L_Menu' and not opening then
    opening=true
    local gs=StaticFindObject('/Script/Engine.Default__GameplayStatics')
    out('OPEN',name(w),name(gs))
    gs:OpenLevel(w,FName('/Game/TJ/Maps/L_Game'),true,'')
   end
   later(300,poll)
  end
 end
 later(1200,poll)
end
local function component(parent,kind,x,y,z,pitch,yaw,roll)
 local class=StaticFindObject('/Script/Engine.'..kind)
 local km=StaticFindObject('/Script/Engine.Default__KismetMathLibrary')
 local tr=km:MakeTransform(V(x,y,z),R(pitch,yaw,roll),V(1,1,1))
 local o=parent:AddComponentByClass(class,false,tr,false)
 assert(valid(o),'component not created')
 return o
end
local function block(parent,x,y,z,dx,dy,dz,pitch)
 local box=component(parent,'BoxComponent',x,y,z,pitch)
 box:SetBoxExtent(V(dx/2,dy/2,dz/2),true)
 box:SetCollisionProfileName(FName('BlockAll'),true)
 box:SetCollisionEnabled(3)
 return box
end
local function move(o,x,y,z)
 return o:K2_SetActorLocation(V(x,y,z),false,{},true)
end
local function record(t,o)
 local m=o.CharacterMovement
 local base=try(function()return name(o.BasedMovement.MovementBase) end,'?')
 out('SAMPLE',t,vec(loc(o)),'mode',m.MovementMode,'base',base,'lost',o.bLost,'wind',o.WindStart,'phase',get('TJGameState').Phase)
end
