-- Owner-only context line. The native HUD still believes there are 14
-- cells on the old deck. Draw only while aiming at a relocated interaction.
-- Do not write the flight objective, native prompts or alarm queue.
-- Split reports at word boundaries. Ordinary actions stay on a single line.
local function lines(msg)
 local a,b=msg:match('^(.-)\n(.*)$')
 if a then return a,b end
 local status=msg:find('  底舱',1,true) or msg:find('  已绑货',1,true)
 if status then return msg:sub(1,status-1),msg:sub(status+2)end
 local n,mid,cut=0,1,1
 for i,k in utf8.codes(msg)do
  n=n+(k<128 and 1 or 2)
  if n<=35 then mid=i;if k==32 then cut=i end end
 end
 if n<=35 then return msg end
 if cut<mid*.68 then cut=mid end
 return msg:sub(1,cut-1),msg:sub(cut):gsub('^ +','')
end
local function makePrompt(c)
 local render=StaticFindObject('/Script/Engine.Default__KismetRenderingLibrary')
 local mat=LoadAsset('/Engine/EngineMaterials/Widget3DPassThrough_Opaque.Widget3DPassThrough_Opaque')
 local mesh=LoadAsset('/Engine/BasicShapes/Plane.Plane')
 local font
 for _,f in ipairs(FindAllOf('Font')or{})do if name(f)=='Roboto'then font=f;break end end
 assert(valid(render)and valid(font)and valid(mesh)and valid(mat),'unavailable HUD material')
 local background={R=.008,G=.021,B=.043,A=1}
 local rt=render:CreateRenderTarget2D(c,1024,112,2,background,false,false)
 assert(valid(rt),'no hint texture')
 local m=component(c,'StaticMeshComponent',0,0,0)
 m:SetVisibility(false,false);m:SetCollisionEnabled(0)
 m:SetCastShadow(false);m:SetOnlyOwnerSee(true)
 m:SetStaticMesh(mesh)
 m:K2_AttachToComponent(c.Cam,FName('None'),2,2,2,false)
 m:K2_SetRelativeLocation(V(15,0,-4.5),false,{},true)
 m:K2_SetRelativeRotation(R(0,90,90),false,{},true)
 m:SetRelativeScale3D(V(.113,.01236,1))
 local mi=m:CreateDynamicMaterialInstance(0,mat,FName('None'))
 mi:SetTextureParameterValue(FName('SlateUI'),rt)
 local o={part=m,id=name(c)}
 function o:display(tag,msg,bad)
  if self.tag==tag and self.msg==msg and self.bad==bad then return end
  self.tag,self.msg,self.bad=tag,msg,bad
  if not msg then m:SetVisibility(false,false);return end
  local obj,ctx={},{}
  render:ClearRenderTarget2D(c,rt,background)
  render:BeginDrawCanvasToRenderTarget(c,rt,obj,{},ctx)
  local ok,err=pcall(function()
   local cv=assert(obj.Canvas)
   local accent=bad and {R=1,G=.38,B=.15,A=1}or{R=.22,G=.95,B=.82,A=1}
   local function text(str,x,clr,sz,y)
    cv:K2_DrawText(font,str,{X=x,Y=y or 55},{X=sz,Y=sz},clr,0,{R=0,G=0,B=0,A=0},{X=0,Y=0},true,true,false,{R=0,G=0,B=0,A=0})
   end
   cv:K2_DrawLine({X=4,Y=0},{X=4,Y=112},8,accent)
   cv:K2_DrawLine({X=214,Y=23},{X=214,Y=89},2,{R=.17,G=.26,B=.35,A=1})
   text(tag or 'A380',110,accent,3.18)
   local a,b=lines(msg)
   local white={R=.98,G=.99,B=1,A=1}
   if b then
    local function row(str,y)
     local n=utf8.len(str)or #str
     if n>37 then str=str:sub(1,utf8.offset(str,36)-1)..'…'end
     text(str,616,white,math.min(2.72,75/math.max(1,n)),y)
    end
    row(a,30);row(b,81)
   else text(a,616,white,math.min(3.55,74/math.max(1,utf8.len(a)or #a)))end
  end)
  render:EndDrawCanvasToRenderTarget(c,ctx)
  if not ok then error(err)end
  m:SetVisibility(true,false)
 end
 return o
end

local function contextLine(g,t)
 local c,h,A=g.c,g.hold,planeState
 if g.p.F.bCrashed or g.s.Phase>=6 or valid(c.ClimbLadder)then return end
 if g.report and g.report.untilT>t and not gs:IsGamePaused(c) and not g.pc.bShowMouseCursor and not A.climb then
  return g.report.key,g.report.text
 end
 if not handsFree(c,g.pc)then return end
 if A.climb then
  return A.climb.tag=='wing'and '右翼梯'or'竖梯','W 上爬   S 下爬   空格 松手'
 end
 if A.ladderHint then
  local v=loc(c)
  return A.ladderHint==plan.hatch and '竖梯'or'右翼梯',v.Z>plan.roofZ and 'E  爬下梯子' or 'E  抓住梯子'
 end
 if h.notice and t<h.notice.untilT then return '装卸',h.notice.msg,h.notice.bad end
 local held=c.Held
 if inHold(c)then
  local slot=h:target(valid(held))
  if slot and valid(held)and sizes[held.Kind]then
   local r,why=h:fit(held,slot)
   if not r then return slot.label,why,true end
   if slot.rail and footprintOccupied(r,loc(c))then return slot.label,'退到过道再绑货',true end
   if #r.cells==2 then return slot.label,'左键 绑两格    F4 转向    Q 散放'end
   return slot.label,'左键 绑好 '..#r.cells..' 格     Q 散放'
  elseif slot and not valid(held)then
   if h.owner[slot.id]then return slot.label,'左键 取走     E 松绑'end
   if h.peekId~=slot.id or t>(h.peekAt or 0)then
    h.peekAt=t+.2;h.peekId=slot.id;h.peekItem=h:loose(slot)
   end
   if valid(h.peekItem)then return slot.label,'左键 拿起     E 系紧绑带'end
  end
 elseif bagType(held)then
  local i=binTarget(c)
  if i then
   if h.binId~=i or t>(h.binAt or 0)then
    h.binId=i;h.binAt=t+.24;h.binItem=inBin(i,name(held))
   end
   if valid(h.binItem)and not valid(h.binItem.Holder)then return plan.seats[i].label,'这格已有包，请换一个空格',true end
   return plan.seats[i].label,'左键 放回登机包     Q 散放'
  end
 end
 if A.nearDoor then
  local r=A.nearDoor;local d=r.d
  if d.kind==0 or d.kind==8 then
   if d.rear and A.atSelector()then return '拉杆',A.ramp.State~=0 and 'E  关闭底层货舱门'or'E  打开底层货舱门'end
   if d.kind==0 and g.s.Phase>1 and g.s.Phase<5 then return '客舱门','飞行中请使用翼上出口' end
   local open=r.open or valid(r.station)and r.station.State~=0
   return d.kind==8 and '货舱门'or'客舱门',open and 'E  关门'or'E  开门'
  end
 end
end
function A380:prompt(t)
 if self.noPrompt==nil then
  self.noPrompt=try(function()return sys:GetCommandLine():lower():find('-nullrhi',1,true)~=nil end,false)
 end
 if self.noPrompt or t<(self.nextHint or 0)then return end
 self.nextHint=t+.052
 local ok,err=pcall(function()
  local tag,msg,bad=contextLine(self,t)
  local old=self.overlay
  if old and (not valid(old.part) or old.id~=name(self.c))then
   if valid(old.part)then old.part:SetVisibility(false,false)end
   self.overlay=nil
  end
  if msg and not self.overlay then self.overlay=makePrompt(self.c)end
  if self.overlay then self.overlay:display(tag,msg,bad)end
 end)
 if not ok then
  self.noPrompt=true
  if self.overlay and valid(self.overlay.part)then self.overlay.part:SetVisibility(false,false)end
  out('HINT_ERROR',err)
 end
end
