-- World-space instruments adapted from BIT-ZY/APBU-A380-FlightDeck
-- flightdeck-r13 (000d6f4), cockpit.lua. No control input, simulated
-- incidents, independent flight model or auxiliary network messages.
local Instruments={}
do
 local function clamp(v,a,b)return math.max(a,math.min(v,b))end
 local function round(x)return math.floor(x+.5)end
 -- The plane's first text component carries the localized system line,
 -- including the native priority when several events are active.
 function Instruments.status(p)
  return try(function()
   local screen=p.Screens[1]
   -- The game separates the title and instruction with a newline.
   return valid(screen) and (screen.Text:ToString():gsub('[\r\n]+','  ')) or ''
  end,'')
 end

 -- Match the local player's unit selection on build 27472029. This is
 -- display-only, independent of the host's preferences.
 local unitsReady=false
 local function aviation(s)
  if not unitsReady then
   RegisterCustomProperty({Name='CabinUnits',BelongsToClass='/Script/TrashJet.TJGameInstance',
    OffsetInternal=0x2b4,Type=PropertyTypes.IntProperty})
   unitsReady=true
  end
  return gs:GetGameInstance(s).CabinUnits==1
 end
 -- Both seats share the same rendering pass. Reuse the existing flight
 -- sample on the host, and read the client's replicated cargo and route.
 function Instruments.sample(g,t)
  local f=g.p.F
  if not f.bPower then return {power=false}end
  if not g.fd and not g.localOps then g.localOps=FlightOps.new()end
  local m=g.fd and g.fd.ops or g.localOps
  m:sample(g,t)
  if t>=(g.unitAt or 0)then
   g.unitAt=t+1;g.aviation=try(function()return aviation(g.s)end,false)
  end
  local av=g.aviation
  local h=av and 1/.3048 or 1
  local speed=av and 3600/1852 or 3.6
  local leg=g.s.Phase>=1 and g.s.Phase<=4 and f.DestX>0
  local dx=leg and f.DestX-f.X or nil
  local delta,stable=0,false
  if dx and g.approach then delta,stable=g.approach(f,dx,m.ref)end
  return {power=true,manifest=m,aviation=av,info=g.guidance or {},voice=g.voice,
   ref=round(m.ref*speed),delta=delta,stable=stable,airborne=f.bAirborne,landed=f.bLanded,
   speed=round(f.Speed*speed),alt=round(f.Alt*h),vs=av and round(f.VS*60/.3048) or f.VS,
   pitch=f.Pitch,roll=f.Roll,hdg=round(f.Heading)%360,
   ap=f.bAP,apHdg=round(f.APHeading)%360,apAlt=round(f.APAltitude*h),
   thr=round(f.Throttle*100),fuel=round(f.Fuel*100),
   gear=f.bGear,flaps=f.bFlaps,status=Instruments.status(g.p),
   x=f.X,y=f.Y,dx=dx}
 end

 local W,H=2048,1024
 local function colour(r,g,b)return {R=r,G=g,B=b,A=1}end
 local bg=colour(.009,.018,.028)
 local white,cyan,green=colour(.86,.93,1),colour(.14,.82,1),colour(.26,1,.62)
 local amber,rule=colour(1,.65,.12),colour(.095,.21,.29)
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
    local x=plan.pilot.dx+1250.5+(pt[2]-114)*.428+(pt[5] or 0)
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
 local function paint(c,font,d)
  local function line(x,y,a,b,size,col)
   c:K2_DrawLine({X=x,Y=y},{X=a,Y=b},size,col)
  end
  local function label(x,y,w,s,scale,col)
   if s==''then return end
   local size=c:K2_TextSize(font,s,{X=1,Y=1})
   scale=math.min(scale,w/math.max(1,size.X))
   c:K2_DrawText(font,s,{X=x,Y=y},{X=scale,Y=scale},col,0,clear,{X=0,Y=0},true,true,false,clear)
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
  local tape=colour(.043,.093,.14)
  local function box(x,y,w,h,col)line(x,y+h/2,x+w,y+h/2,h,col)end
  local function diamond(x,y,r,col)
   line(x-r/2,y-r/2,x+r/2,y+r/2,r*1.42,col)
  end
  -- PFD. The horizon is a circular banked disk. Pitch moves the horizon
  -- and ladder together underneath a fixed aircraft reference.
  frame(0,0,800,700,6)
  label(400,58,733,d.status,4.35,white)
  line(27,97,773,97,4,rule)
  label(111,131,177,d.aviation and 'SPD KT' or 'KM/H',3.55,cyan)
  local ap=d.ap and (d.info.app and 'APP' or 'AP ON') or 'AP OFF'
  label(295,131,182,ap,3.55,d.ap and green or white)
  label(488,131,200,string.format('HDG %03d°',d.hdg),3.55,white)
  label(678,131,180,d.aviation and 'ALT FT' or 'ALT M',3.55,cyan)
  local function drawTape(x,value,step,side)
   box(x-85,173,170,318,tape)
   local edge=x+side*81
   line(edge,173,edge,491,4,white)
   local base=math.floor(value/step)
   for j=base-3,base+3 do
    local y=332+(value/step-j)*74
    if j>=0 and y>193 and y<471 then
     line(edge,y,edge-19*side,y,4,white)
     if math.abs(y-332)>56 then label(x-side*9,y,130,tostring(j*step),3.25,white)end
    end
    if j>=0 and y>210 and y<528 then line(edge,y-37,edge-10*side,y-37,3,cyan)end
   end
   box(x-85,294,170,76,bg)
   line(x-85,295,x+85,295,4,green);line(x-85,369,x+85,369,4,green)
   label(x,332,155,tostring(value),5.25,green)
   line(edge+side*20,317,edge,332,6,green);line(edge,332,edge+side*20,347,6,green)
  end
  drawTape(110,d.speed,d.aviation and 5 or 10,1);drawTape(682,d.alt,d.aviation and 500 or 100,-1)
  local cx,cy=396,332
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
  diamond(cx+143*sn,cy-143*cs,10,amber)
  for _,side in ipairs({-1,1})do
   line(cx+side*115,cy,cx+side*48,cy,11,amber)
   line(cx+side*48,cy,cx+side*48,cy+20,10,amber)
   line(cx+side*27,cy+14,cx,cy-6,8,amber)
  end
  local vs=d.aviation and string.format('VS %+d FPM',d.vs) or string.format('VS %+.1f M/S',d.vs)
  line(26,507,774,507,3,rule)
  label(142,549,225,'THR '..d.thr..'%',3.65,white)
  label(400,549,274,vs,3.8,white)
  label(655,549,226,'FUEL '..d.fuel..'%',3.65,white)
  label(283,626,216,d.gear and 'GEAR DN' or 'GEAR UP',3.5,d.gear and green or white)
  label(516,626,210,d.flaps and 'FLAPS 1' or 'FLAPS 0',3.5,d.flaps and green or white)

  -- Two shared side displays. Four quadrants have actual passenger
  -- and item counts, independent of aircraft weight or handling.
  local m,v=d.manifest,d.info
  frame(800,0,640,588,5)
  local function value(x,y,w,s,k,col)label(800+x,y,w,s or '',k,col or white)end
  value(320,50,566,string.format('配载    %d 人    %d 件',m.pax,m.boxes),3.55,cyan)
  line(824,85,1416,85,3,rule)
  local ax=961
  arc(ax,158,55,math.pi,math.pi*2,cyan,5)
  for _,side in ipairs({-1,1})do
   line(ax+side*50,201,ax+side*126,252,17,rule)
   line(ax+side*45,316,ax+side*86,344,11,rule)
   line(ax+side*55,158,ax+side*55,306,5,cyan)
   line(ax+side*55,306,ax+side*28,351,5,cyan)
   line(ax+side*28,351,ax,351,5,cyan)
  end
  local peak=1
  for _,z in ipairs(m.zones)do peak=math.max(peak,z.pax+z.boxes)end
  for i,z in ipairs(m.zones)do
   local x=ax+(i%2==1 and -45 or 6)
   local y=i<=2 and 147 or 238
   box(x,y,39,80,tape)
   local people,items=z.pax*80/peak,z.boxes*80/peak
   if people>0 then box(x,y+80-people,39,people,green)end
   if items>0 then box(x,y+80-people-items,39,items,amber)end
   local cy=124+(i-1)*64
   value(351,cy,113,({'左前','右前','左后','右后'})[i],3.15)
   value(468,cy,108,z.pax..'人',3.1,green)
   value(565,cy,98,z.boxes..'件',3.1,amber)
  end
  line(ax-68,232,ax+68,232,4,white)
  value(320,386,573,string.format('地绑 %d 格    货架 %d 格',m.floor,m.shelf),3.25)
  line(824,414,1416,414,3,rule)
  value(320,445,565,v.cabin,3.2,cyan)
  value(320,496,568,v.action,3.25,green)
  value(320,547,570,v.wx,3.2,v.severe and amber or white)

  -- Approach: actual aircraft displacement from centreline and the
  -- optional reference slope. Markers point towards the aircraft.
  frame(0,700,800,324,5)
  local active=d.dx and v.descent and d.airborne
  local status=active and (d.stable and '稳定' or '不稳定') or (d.landed and '接地' or '待进近')
  local tint=active and (d.stable and green or amber) or cyan
  label(152,748,235,status,3.6,tint)
  line(43,874,260,874,4,rule);line(152,787,152,961,4,rule)
  for j=-2,2 do
   line(152+j*44,866,152+j*44,882,3,white)
   line(144,874+j*34,160,874+j*34,3,white)
  end
  if active then
   local y=874-clamp(d.delta/math.max(5,d.dx*.007),-2.25,2.25)*34
   local magenta=colour(1,.35,.82)
   line(138,y,152,y-14,5,magenta);line(152,y-14,166,y,5,magenta)
   line(166,y,152,y+14,5,magenta);line(152,y+14,138,y,5,magenta)
   diamond(152+clamp(d.y/math.max(6,d.dx*.006),-2.25,2.25)*44,874,11,green)
  end
  line(282,726,282,998,3,rule)
  local range='距跑道  --'
  if d.dx then range=math.abs(d.dx)<1000 and string.format('距入口 %d M',round(d.dx))
    or string.format('距入口 %.1f KM',d.dx/1000)end
  label(533,755,451,range,3.6,cyan)
  label(533,820,456,string.format('当前 %d   参考 %d %s',d.speed,d.ref,d.aviation and 'KT' or 'KM/H'),3.45,white)
  label(533,884,453,(d.gear and '轮 放下' or '轮 收起')..(d.flaps and '   襟翼 展开' or '   襟翼 收起'),3.45,
    active and (not d.gear or not d.flaps) and amber or green)
  local offset=active and string.format('中线 %+.0f M    高差 %+.0f M',d.y,d.delta) or '等待下滑道'
  label(533,950,453,d.landed and '滑跑' or offset,3.4,tint)

  -- Contract weather boundaries in a runway-up semicircle.
  frame(1440,0,400,286,5)
  local ox,oy,r=1640,232,147
  local scale=r/16000
  label(ox,48,348,'WX   16 KM',3.25,cyan)
  for j=1,2 do arc(ox,oy,r*j/2,-math.pi,0,rule,4)end
  line(ox,oy-r,ox,oy,3,rule);line(ox-r,oy,ox+r,oy,3,rule)
  for _,cell in ipairs(m.cells)do
   local u,v=(cell.y-d.y)*scale,(d.x-cell.x)*scale
   local radius=cell.r*scale
   if v<=radius and u*u+v*v<=(r+radius)^2 then
    local x,y
    for j=0,48 do
     local a=j*math.pi/24
     local px,py=u+radius*math.cos(a),v+radius*math.sin(a)
     if py<=0 and px*px+py*py<=r*r then
      if x then line(ox+x,oy+y,ox+px,oy+py,7,amber)end
      x,y=px,py
     else x=nil end
    end
   end
  end
  line(ox-18,oy+7,ox,oy-17,7,green);line(ox,oy-17,ox+18,oy+7,7,green)
  -- The original annunciator row and moving map sit below this strip.
  frame(800,808,1248,216,4)
  if v.targets then
   local u=v.targets
   local function height(x)return round(x*(d.aviation and 1/.3048 or 1))end
   local function rate(x)return d.aviation and round(x*60/.3048)or x end
   local function speed(x)return round(x*(d.aviation and 3600/1852 or 3.6))end
   local preset={u[1],height(u[2]),rate(u[3]),speed(u[4])}
   local live={d.apHdg,d.apAlt,v.vs and rate(v.vs),v.spd and speed(v.spd)}
   for i,key in ipairs({'HDG','ALT','VS','SPD'})do
    local selected=v.selection==i
    local engaged=d.ap and not selected and live[i]
    local number=engaged or preset[i]
    local suffix=i==1 and '°' or ''
    label(955+252*(i-1),849,236,key..' '..(i==1 and string.format('%03d',number)or tostring(number))..suffix,
     3.6,selected and amber or (engaged and green or cyan))
   end
   local select=v.selection==5 and 'APP' or v.selection==6 and 'OFF'
   label(1930,849,195,select or (v.app and 'APP ON' or (d.voice and 'VOX ON' or 'VOX OFF')),
    3.3,select and amber or (v.app and green or cyan))
  end
  line(823,882,2025,882,3,rule)
  label(909,917,148,v.stage or '',3.3,cyan)
  label(1500,917,982,v.guide or '',3.4,white)
  label(1424,977,1180,v.radio or '',3.5,green)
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
  if not planeState.displayMaterial or t<(g.nextPanel or 0)then return end
  local near=loc(g.c).X>plan.pilot.x-430
  g.nextPanel=t+(near and 1/15 or .8)
  local ok,why=pcall(render,g,t)
  if not ok then
   g.nextPanel=t+5
   out('INSTRUMENTS_ERROR',why)
  end
 end
end
