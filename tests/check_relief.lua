-- Lua 5.4 fixture. Exercise the display handoff with no game, filesystem
-- writes or real threads. The geometry itself is checked in check_relief.cpp.
local source=assert(io.open('APBU-A380/CabinLab/src/awakeSurface.lua','r'))
local script=source:read('a');source:close()
local A,files,api,errors={},{},{},{}
local ready,fail,release,tag=false,false,0
local function open(path,mode)
 if mode=='rb' and not files[path]then return nil end
 return {write=function(_,data)files[path]=data;return true end,
  read=function()return files[path]end,close=function()return true end}
end
local job='CabinLabRelief.job'
function api.AwakeSurvey()
 local _,_,lo,hi,k,first,last,prev,following=string.unpack('<i4fi4i4i4i4i4i4i4',assert(files[job]))
 assert(lo==6240 and hi==9280 and first==lo and last==hi and prev==3200 and following==12320)
 tag='CabinLabRelief-'..k
 files[tag..'.bin']=string.pack('<c4i4i4i4i4i4','RLF2',lo,hi,761,3201,1)..
   string.pack('<I4I4I4fffffffffI4I4I4',0,3,3,lo,0,30,lo,80,33,lo+80,0,35,0,1,2)
 return true
end
function api.AwakeSurveyBusy()return not ready end
function api.AwakeSurveyReady()return ready end
function api.AwakeSurveyRelease()release=release+1;files[tag..'.bin']=nil end
local env=setmetatable({Awake=A,io={open=open},os={time=function()return 561 end,
 remove=function(name)files[name]=nil end},V=function(x,y,z)return {X=x,Y=y,Z=z}end,
 loadLayoutFunction=function(name)return assert(api[name])end,LoadAsset=function()return {}end,
 FName=function(x)return x end,valid=function(x)return x~=nil and x~=false end,
 out=function(key,msg)if key=='AW_SURFACE_FALLBACK'then errors[#errors+1]=msg end end},
 {__index=_G})
assert(load(script,'terrain','t',env))()
local function part(at)
 local c={RelativeLocation={X=at,Y=-1e-11,Z=-159.9999999999},bHiddenInGame=false,
  GetCollisionEnabled=function()return 0 end,GetNumSections=function()return 1 end,
  IsVisible=function(self)return not self.bHiddenInGame end,
  SetHiddenInGame=function(self,on)self.bHiddenInGame=on end}
 return c
end
local created=0
function A.addSurface()
 created=created+1
 local o=part(0)
 function o:SetVisibility()end
 function o:SetMaterial()end
 function o:ClearAllMeshSections()self.populated=false end
 function o:CreateMeshSection(slot,p,i,n,uv,col,tan,collision)
  assert(not collision and self.bHiddenInGame and #p==3 and #uv==3)
  self.populated=true
 end
 function o:CreateDynamicMaterialInstance()
  return {SetTextureParameterValue=function()end,SetVectorParameterValue=function()end}
 end
 return o
end
local parts={part(-640000),part(-320000),part(0),part(472000),part(775999.99999999988),part(1080000)}
local v={w={TerrainParts=parts},emissive={},rl={ImportFileAsTexture2D=function()
 if fail then return nil end
 return {Blueprint_GetSizeX=function()return 761 end,Blueprint_GetSizeY=function()return 3201 end}
end}}
local f={X=50}
local function tick(q,t)A.releaseSurface();A.streamSurface(v,q,f,t,8200)end
local function route()return {dest=21500,seed=61249}end
local a=route()
tick(a,1)
assert(v.surface.tiles[5] and not parts[5].bHiddenInGame and not files[job])
ready=true;tick(a,2);tick(a,3);tick(a,4)
assert(not a.noSurface and v.surface.count==1 and parts[5].bHiddenInGame)
assert(v.surface.tiles[5].parts[1].populated and release==1)
A.dropSurface(v)
assert(not parts[5].bHiddenInGame and #v.surfacePool==1)
-- Cancel a worker while a new flight is being picked.
ready=false;local b=route();tick(b,5);A.dropSurface(v)
assert(not parts[5].bHiddenInGame and release==1)
ready=true;A.releaseSurface();assert(release==2)
-- Reuse a hidden component and retain stock geometry on an import error.
local c=route();tick(c,6);tick(c,7);tick(c,8)
assert(created==1 and parts[5].bHiddenInGame and release==3)
A.dropSurface(v)
fail=true;local d=route();tick(d,9);tick(d,10);A.releaseSurface()
assert(d.noSurface and not parts[5].bHiddenInGame and #errors==1 and release==4)
assert(not next(files))
print('take-off rounding, deferred handoff, cancellation, reuse and fallback OK')
