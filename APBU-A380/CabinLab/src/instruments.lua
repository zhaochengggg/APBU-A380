-- World-space instruments adapted from BIT-ZY/APBU-A380-FlightDeck
-- flightdeck-r13 (000d6f4), cockpit.lua. The central panel shares one
-- coordinate map for drawing and aiming. Input stays in flight.lua.
local Instruments={}
do
 local function clamp(v,a,b)return math.max(a,math.min(v,b))end
 local function round(x)return math.floor(x+.5)end
 local kt=FlightOps.knots
 -- Faults and announcements belong to the native cockpit.
 -- Both seats share the same rendering pass. Reuse the existing flight
 -- sample on the host, and read the client's replicated cargo and route.
 function Instruments.sample(g,t)
  local f=g.p.F
  if not f.bPower then return {power=false}end
  if not g.fd and not g.localOps then g.localOps=FlightOps.new()end
  local m=g.fd and g.fd.ops or g.localOps
  m:sample(g,t)
  local leg=g.s.Phase>=1 and g.s.Phase<=4 and f.DestX>0
  local dx=leg and f.DestX-f.X or nil
  local delta,stable,reference=0,false,0
  if dx and g.approach then delta,stable,reference=g.approach(f,dx,m.ref,g.guidance)end
  return {power=true,manifest=m,info=g.guidance or {},focus=g.panelFocus,keyboard=g.panelKeyboard,
   ref=kt(m.ref),delta=delta,reference=round(reference),stable=stable,airborne=f.bAirborne,landed=f.bLanded,
   ias=kt(f.Speed),alt=round(f.Alt),vs=f.VS,
   pitch=f.Pitch,roll=f.Roll,hdg=FlightOps.compass(f.Heading),
   ap=f.bAP,apHdg=FlightOps.compass(f.APHeading),apAlt=round(f.APAltitude),
   thr=round(f.Throttle*100),fuel=round(f.Fuel*100),
   gear=f.bGear,flaps=f.bFlaps,x=f.X,y=f.Y,dx=dx}
 end

 local W,H=2048,1024
 -- Intersect the centre camera ray with the actual sloping fascia. The
 -- aircraft and both cameras use cabin coordinates, including in flight.
 -- Keep hit regions in atlas pixels so they also drive the drawn controls.
 local regions={
  {818,820,1086,887},{1086,820,1354,887},{1354,820,1622,887},{1622,820,1852,887},
  {1858,887,2035,949},{1858,953,2035,1012},{1858,820,2035,883},
 }
 local function planeX(z)return plan.pilot.dx+1250.5+(z-114)*.428 end
 function Instruments.hit(eye,ray)
  local z=eye.Z-plan.baseZ
  local dot=ray.X-ray.Z*.428
  if dot<=.01 then return end
  local t=(planeX(z)-eye.X)/dot
  if t<=0 or t>190 then return end
  local u=801+(eye.Y+t*ray.Y+44)*1246/88
  local v=809+(141.3-z-t*ray.Z)*214/11.2
  for i,r in ipairs(regions)do
   if u>=r[1] and u<r[3] and v>=r[2] and v<r[4]then return i end
  end
 end
 local function colour(r,g,b)return {R=r,G=g,B=b,A=1}end
 local bg=colour(.009,.018,.028)
 local white,cyan,green=colour(.86,.93,1),colour(.14,.82,1),colour(.26,1,.62)
 local amber,red,rule=colour(1,.65,.12),colour(1,.23,.12),colour(.095,.21,.29)
 local clear={R=0,G=0,B=0,A=0}
 local function attach(p,glass)
  local rl=StaticFindObject('/Script/Engine.Default__KismetRenderingLibrary')
  local font=LoadAsset('/Engine/EngineFonts/Roboto.Roboto')
  local rt=rl:CreateRenderTarget2D(p,W,H,2,bg,false,false)
  if not valid(rt)or not valid(font)then return end
  local points,tri,norm,uv={},{},{},{}
  local function quad(corners)
   local i=#points
   for _,pt in ipairs(corners)do
    local x=planeX(pt[2])+(pt[5] or 0)
    points[#points+1]=V(x,pt[1],plan.baseZ+pt[2])
    norm[#norm+1]=V(-1,0,0)
    uv[#uv+1]={X=pt[3]/W,Y=pt[4]/H}
   end
   for _,k in ipairs({0,1,2,0,2,3,0,2,1,0,3,2})do tri[#tri+1]=i+k end
  end
  -- Fold a non-interactive fascia back to the existing curved dashboard.
  -- Sample the gray bezel for the edge, and the dark rim for the housing.
  local function face(l,r,b,t,u,v,w,h,baseL,baseR)
   local panel={{l,t,u,v},{r,t,u+w,v},{r,b,u+w,v+h},{l,b,u,v+h}}
   quad(panel)
   local back={}
   for i,a in ipairs(panel)do
    local left=i==1 or i==4
    local lower=i>2
    local outer=a[1]+(left and -.32 or .32)
    local z=a[2]+(lower and -.3 or .3)
    back[i]={outer,lower and (left and baseL or baseR) or z,8,8,3.8}
   end
   for i=1,4 do
    local j=i%4+1
    local a,d=panel[i],panel[j]
    local function rim(k)
     return {back[k][1],panel[k][2]+(k>2 and -.3 or .3),7,7,.35}
    end
    quad({{a[1],a[2],2,2},{d[1],d[2],2,2},rim(j),rim(i)})
    quad({rim(i),rim(j),back[j],back[i]})
   end
   quad(back)
  end
  for _,side in ipairs({-1,1})do
   local function pair(a,b,low,high,u,v,w,h)
    local left=side<0 and -b or a
    face(left,left+b-a,low,high,u+1,v+1,w-2,h-2,low-.4,low-.4)
   end
   pair(64.6,104.8,106.8,138.8,0,0,800,700)      -- PFD
   pair(105.3,138,108.4,136.6,800,0,640,588)     -- load & balance
   pair(19.4,55.3,106.8,121.1,0,700,800,324)     -- approach
   pair(44.5,64.1,125,138.2,1440,0,400,286)      -- WX
  end
  face(-44,44,130.1,141.3,801,809,1246,214,129,129)
  local mesh=p:AddComponentByClass(StaticFindObject('/Script/ProceduralMeshComponent.ProceduralMeshComponent'),
   false,km:MakeTransform(V(0,0,0),R(),V(1,1,1)),false)
  mesh:SetCollisionEnabled(0)
  mesh:CreateMeshSection(0,points,tri,norm,uv,{},{},false)
  local mat=mesh:CreateDynamicMaterialInstance(0,glass,FName('None'))
  mat:SetTextureParameterValue(FName('SlateUI'),rt)
  out('INSTRUMENTS_READY',name(mesh),mesh:GetCollisionEnabled())
  return {mesh=mesh,rt=rt,font=font,rl=rl}
 end
 local function offset(n,tol,negative,positive)
  return math.abs(n)<tol and '' or (n<0 and negative or positive)
 end
 function Instruments.label(c,font,x,y,w,s,scale,col)
  if s==''then return end
  local size=c:K2_TextSize(font,s,{X=1,Y=1})
  scale=math.min(scale,w/math.max(1,size.X))
  c:K2_DrawText(font,s,{X=x,Y=y},{X=scale,Y=scale},col,0,clear,{X=0,Y=0},true,true,false,clear)
 end
 local function paint(c,font,d)
  local function line(x,y,a,b,size,col)
   c:K2_DrawLine({X=x,Y=y},{X=a,Y=b},size,col)
  end
  local function label(x,y,w,s,scale,col)
   Instruments.label(c,font,x,y,w,s,scale,col)
  end
  local function frame(x,y,w,h,b)
   for i,col in ipairs({colour(.21,.3,.34),colour(.058,.089,.11),colour(.018,.038,.052)})do
    local d=(i-.5)*b
    line(x,y+d,x+w,y+d,b,col);line(x,y+h-d,x+w,y+h-d,b,col)
    line(x+d,y,x+d,y+h,b,col);line(x+w-d,y,x+w-d,y+h,b,col)
   end
  end
  local function arc(x,y,r,a,b,col,width)
   local u,v=x+r*math.cos(a),y+r*math.sin(a)
   for j=1,22 do
    local q=a+(b-a)*j/22
    local m,n=x+r*math.cos(q),y+r*math.sin(q)
    line(u,v,m,n,width,col);u,v=m,n
   end
  end
  local m,v=d.manifest,d.info
  local magenta=colour(1,.35,.82)
  local tape=colour(.043,.093,.14)
  local function box(x,y,w,h,col)line(x,y+h/2,x+w,y+h/2,h,col)end
  local function diamond(x,y,r,col,fill)
   if fill then line(x-r/2,y-r/2,x+r/2,y+r/2,r*1.42,col)
   else
    line(x-r,y,x,y-r,5,col);line(x,y-r,x+r,y,5,col)
    line(x+r,y,x,y+r,5,col);line(x,y+r,x-r,y,5,col)
   end
  end
  -- PFD. The horizon is a circular banked disk. Pitch moves the horizon
  -- and ladder together underneath a fixed aircraft reference.
  frame(0,0,800,700,6)
  label(111,58,177,'SPD  KT',3.3,cyan)
  local ap=v.app and d.ap and 'APP' or (d.ap and 'AP ON' or 'AP OFF')
  label(295,57,182,ap,3.25,d.ap and green or white)
  label(488,57,200,string.format('HDG %03d°',d.hdg),3.3,white)
  label(678,58,180,'ALT  M',3.3,cyan)
  local function drawTape(x,value,step,side)
   box(x-85,100,170,370,tape)
   local edge=x+side*81
   line(edge,100,edge,470,4,white)
   local base=math.floor(value/step)
   for j=base-3,base+3 do
    local y=285+(value/step-j)*74
    if j>=0 and y>118 and y<452 then
     line(edge,y,edge-19*side,y,4,white)
     if math.abs(y-285)>46 then label(x-side*9,y,124,tostring(j*step),3.25,white)end
    end
    if j>=0 and y>143 and y<504 then line(edge,y-37,edge-10*side,y-37,3,cyan)end
   end
   box(x-85,247,170,76,bg)
   line(x-85,248,x+85,248,4,green);line(x-85,322,x+85,322,4,green)
   label(x,285,155,tostring(value),4.65,green)
   line(edge+side*20,270,edge,285,6,green);line(edge,285,edge+side*20,300,6,green)
  end
  drawTape(110,d.ias,5,1);drawTape(682,d.alt,100,-1)
  local cx,cy=396,285
  local bank=math.rad(-d.roll)
  local sn,cs=math.sin(bank),math.cos(bank)
  local pitch=clamp(d.pitch*6,-175,175)
  local function stroke(a,b,y,size,col)
   line(cx+a*cs-y*sn,cy+a*sn+y*cs,cx+b*cs-y*sn,cy+b*sn+y*cs,size,col)
  end
  local sky,ground=colour(.045,.32,.62),colour(.42,.18,.068)
  for y=-166,166,4 do
   local r=math.sqrt(168^2-y*y)
   stroke(-r,r,y,5,y<pitch and sky or ground)
  end
  for j=-6,6 do
   local y=pitch-j*30
   if math.abs(y)<158 then
    local r=j==0 and math.sqrt(168^2-y*y) or (j%2==0 and 56 or 26)
    stroke(-r,r,y,j==0 and 6 or 3,white)
   end
  end
  arc(cx,cy,169,0,math.pi*2,rule,6)
  for a=-60,60,15 do
   local t=math.rad(a);local x,y=math.sin(t),-math.cos(t)
   line(cx+151*x,cy+151*y,cx+167*x,cy+167*y,5,white)
  end
  diamond(cx+143*sn,cy-143*cs,10,amber,true)
  for _,side in ipairs({-1,1})do
   line(cx+side*115,cy,cx+side*48,cy,11,amber)
   line(cx+side*48,cy,cx+side*48,cy+20,10,amber)
   line(cx+side*27,cy+14,cx,cy-6,8,amber)
  end
  line(28,478,772,478,3,rule)
  label(147,524,235,'THR '..d.thr..'%',3.35,white)
  label(400,524,258,string.format('V/S %+.1f',d.vs),3.35,white)
  label(653,524,232,'FUEL '..d.fuel..'%',3.35,d.fuel<12 and amber or white)
  label(299,604,187,d.gear and 'GEAR DN' or 'GEAR UP',3,d.gear and green or white)
  label(510,604,188,d.flaps and 'FLAPS 1' or 'FLAPS 0',3,d.flaps and green or white)

  -- Same four quadrants, using actual counts.
  frame(800,0,640,588,5)
  label(938,50,223,'配载',3.25,cyan)
  label(1230,50,336,string.format('%d 人   %d 件',m.pax,m.boxes),3.6,white)
  line(826,88,1414,88,3,rule)
  local ax=952
  for _,side in ipairs({-1,1})do
   line(ax+side*47,220,ax+side*128,266,18,rule)
   line(ax+side*39,354,ax+side*86,379,13,rule)
   line(ax+side*52,337,ax+side*27,385,5,cyan)
   line(ax+side*27,385,ax,385,5,cyan)
  end
  arc(ax,158,52,math.pi,math.pi*2,cyan,5)
  local peak=1
  for _,z in ipairs(m.zones)do peak=math.max(peak,z.pax+z.boxes)end
  for i,z in ipairs(m.zones)do
   local x=ax+(i%2==1 and -43 or 4)
   local y=i<=2 and 151 or 248
   box(x,y,39,89,tape)
   local people,items=z.pax*89/peak,z.boxes*89/peak
   if people>0 then box(x,y+89-people,39,people,green)end
   if items>0 then box(x,y+89-people-items,39,items,amber)end
   local zone=({'左前','右前','左后','右后'})[i]
   label(1244,({139,202,270,339})[i],319,string.format('%s   %d人   %d件',zone,z.pax,z.boxes),3.35,white)
  end
  for _,side in ipairs({-1,1})do line(ax+side*52,158,ax+side*52,337,6,cyan)end
  line(ax-67,244,ax+67,244,4,white)
  line(826,403,1414,403,3,rule)
  label(1120,449,576,v.cabin or '',3.2,white)
  label(1120,526,578,(v.severe and v.wx or v.action) or '',3.3,green)

  -- Runway deviations show aircraft position (right/high = right/above).
  frame(0,700,800,324,5)
  local active=d.dx and v.descent and d.airborne and v.terrain~='2'
  local landed=d.landed
  local vertical=math.max(5,(d.dx or 0)*.007)
  local lateral=math.max(6,(d.dx or 0)*.006)
  local status=active and (d.stable and '稳定' or '不稳定') or (landed and '接地' or '待进近')
  if active and v.terrain=='1'then status='山地' end
  if v.descent and v.terrain=='2'then status='地形未知' end
  local tint=active and (d.stable and green or amber) or cyan
  label(152,744,242,active and '进近  '..status or status,3.3,tint)
  line(43,874,260,874,4,rule);line(152,787,152,961,4,rule)
  for j=-2,2 do
   line(152+j*44,866,152+j*44,882,3,white)
   line(144,874+j*34,160,874+j*34,3,white)
  end
  if active then
   diamond(152,874-clamp(d.delta/vertical,-2.25,2.25)*34,14,magenta,false)
   diamond(152+clamp(d.y/lateral,-2.25,2.25)*44,874,10,green,true)
  end
  line(282,726,282,998,3,rule)
  label(534,749,462,d.dx and d.dx>0 and string.format('距跑道  %.1f km',d.dx/1000) or (active and '越过入口' or '距跑道  --'),3.4,cyan)
  label(534,812,468,string.format('当前 %d   目标 %d kt',d.ias,d.ref),3.4,white)
  label(534,877,465,(d.gear and '起落架 放下' or '起落架 收起')..(d.flaps and '   襟翼 展开' or '   襟翼 收起'),3.3,
   active and (not d.gear or not d.flaps) and amber or green)
  local delta=landed and '滑跑' or '等待下滑道'
  if active then
   local v=offset(d.delta,vertical,'偏低','偏高')
   local h=offset(d.y,lateral,'偏左','偏右')
   delta=(v=='' and '在下滑道' or v)..'   '..(h=='' and '中线' or h)
  end
  label(506,942,420,delta,3.45,tint)

  -- Runway-up radar (+X), outer ring at 16 km.
  frame(1440,0,400,286,5)
  label(1640,47,345,'WX  16 km',3.1,cyan)
  for j=1,3 do arc(1640,233,51*j,-math.pi,0,rule,3)end
  line(1640,78,1640,230,3,rule)
  for _,cell in ipairs(m.cells)do
   local x,y,r,power=round(cell.x-d.x),round(cell.y-d.y),round(cell.r),round(cell.p*100)
   local px,py=1640+y*.0095,233-x*.0095
   if py<245 and py>75 and px>1490 and px<1790 then
    arc(px,py,clamp(r*.0095,7,22),0,math.pi*2,power>65 and red or amber,7)
   end
  end
  line(1623,244,1640,218,6,green);line(1640,218,1657,244,6,green)

  -- Shared autopilot preselector and radio. Never draw to the viewport.
  frame(800,808,1248,216,4)
  local sel,u=v.selection,v.targets
  if u then
   local targets={string.format('HDG %03d',u[1]),'ALT '..u[2],'V/S '..u[3],'SPD '..u[4]}
   local live={string.format('HDG %03d',d.ap and d.apHdg or d.hdg),
    d.ap and ('ALT '..(v.alt or d.apAlt)),d.ap and v.vs and 'V/S '..v.vs,v.spd and 'SPD '..v.spd}
   if v.app and d.ap and d.dx then
    live[2]='ALT '..d.reference
    live[3]=string.format('V/S %+.1f',d.vs)
   end
   for i,s in ipairs(targets)do
    local r=regions[i]
    local editing=((v.edits or 0) & (1 << (i-1)))~=0
    local engaged=not editing and live[i]
    local col=editing and amber or (engaged and green or cyan)
    if i==1 and not d.ap and not editing then col=cyan end
    if i==2 and v.vs and not v.alt and not editing then
     -- A moving native pitch reference is never an altitude clearance.
     engaged=false;col=cyan
    end
    label((r[1]+r[3])/2,855,r[3]-r[1]-14,engaged or s,3.4,col)
   end
   line(1855,824,1855,1008,3,rule)
   for i=5,7 do
    local r=regions[i]
    local col=(i==5 and v.app) and green or cyan
    label((r[1]+r[3])/2,(r[2]+r[4])/2,155,i==5 and 'APP' or i==6 and 'OFF' or '平飞',3.2,col)
    if i<7 then line(r[1],r[2]-2,r[3]-5,r[2]-2,3,rule)end
   end
   local r=regions[d.focus or (d.keyboard and sel)]
   if r then
    line(r[1]+10,r[4]-7,r[3]-10,r[4]-7,d.focus and 6 or 3,amber)
   end
  end
  line(828,885,1855,885,3,rule)
  label(904,918,155,v.stage or '',3,cyan)
  label(1415,918,842,v.guide or '',3,white)
  label(1336,977,1004,v.radio or '',3,v.severe and amber or green)
 end

 local function render(g,t)
  local deck=g.instruments
  if not deck or not valid(deck.mesh)then
   deck=attach(g.p,planeState.displayMaterial)
   if not deck then g.nextPanel=t+3;return end
   g.instruments=deck
  end
  local data=Instruments.sample(g,t)
  local rl=deck.rl
  if not data.power and deck.off then return end
  rl:ClearRenderTarget2D(g.p,deck.rt,bg)
  deck.off=not data.power
  if deck.off then return end
  local cv,sz,ctx={},{},{}
  rl:BeginDrawCanvasToRenderTarget(g.p,deck.rt,cv,sz,ctx)
  local ok,why=pcall(paint,cv.Canvas,deck.font,data)
  rl:EndDrawCanvasToRenderTarget(g.p,ctx)
  if not ok then error(why)end
 end
 function Instruments.update(g,t)
  if not planeState.displayMaterial or t<(g.panelRetry or 0)then return end
  -- Don't leave the last row highlighted for a 15 Hz refresh interval.
  if g.paintedFocus==g.panelFocus and t<(g.nextPanel or 0)then return end
  g.paintedFocus=g.panelFocus
  local near=loc(g.c).X>plan.pilot.x-430
  g.nextPanel=t+(near and 1/15 or .8)
  local ok,why=pcall(render,g,t)
  if not ok then
   g.panelRetry=t+5
   out('INSTRUMENTS_ERROR',why)
  end
 end
end
