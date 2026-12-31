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
 -- Hold:total counts native tied footprints including multi-cell items.
 -- Never sum invented weights or freeze the manifest at departure.
 local function snapshot(g)
  local cells,shelf,items=g.hold:total()
  local taken,count={},0
  if g.s.Phase~=0 then
   for _,a in ipairs(FindAllOf('TJPassenger')or{})do
    if passengerPresent(a) and a.PState>=3 and not taken[a.SeatIndex]then
     count=count+1;taken[a.SeatIndex]=true
    end
   end
  end
  local weather={}
  if g.s.Phase>=1 and g.s.Phase<=4 then
   g.s.Active.Cells:ForEach(function(_,item)
    local q=item:get()
    if q.R>0 then weather[#weather+1]={x=q.X,y=q.Y,r=q.R}end
   end)
  end
  return {pax=count,floor=cells-shelf,shelf=shelf,items=items,weather=weather,
          aviation=try(function()return aviation(g.s)end,false)}
 end
 function Instruments.sample(g,t)
  local f=g.p.F
  if not f.bPower then return {power=false}end
  if not g.readout or g.readout.phase~=g.s.Phase or t>=g.readout.untilTime then
   local data=snapshot(g)
   data.untilTime=t+1;data.phase=g.s.Phase
   g.readout=data
  end
  local m=g.readout
  local h=m.aviation and 1/.3048 or 1
  local leg=g.s.Phase>=1 and g.s.Phase<=4 and f.DestX>0
  return {power=true,manifest=m,aviation=m.aviation,
   speed=round(f.Speed*(m.aviation and 3600/1852 or 3.6)),alt=round(f.Alt*h),
   vs=m.aviation and round(f.VS*60/.3048) or f.VS,
   pitch=f.Pitch,roll=f.Roll,hdg=round(f.Heading)%360,
   ap=f.bAP,apHdg=round(f.APHeading)%360,apAlt=round(f.APAltitude*h),
   thr=round(f.Throttle*100),fuel=round(f.Fuel*100),
   gear=f.bGear,flaps=f.bFlaps,status=Instruments.status(g.p),
   x=f.X,y=f.Y,dx=leg and f.DestX-f.X or nil}
 end

 local W,H=1536,896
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
  local function quad(a,b,c,d)
   local i=#points
   for _,pt in ipairs({a,b,c,d})do
    points[#points+1]=V(plan.pilot.dx+pt[1],pt[2],plan.baseZ+pt[3])
    norm[#norm+1]=V(-1,0,0)
    uv[#uv+1]={X=pt[4]/W,Y=pt[5]/H}
   end
   for _,k in ipairs({0,1,2,0,2,3,0,2,1,0,3,2})do tri[#tri+1]=i+k end
  end
  -- Keep the centre clear through the whole lamp strip, both gauges
  -- flanking the sticks and the attitude ball at y=-76.5. The second
  -- face turns in towards the seat and returns into the side coaming.
  local function face(side,a,b,lo,hi,u,w,h,angle)
   local panel,rim,back={},{},{}
   for i=1,4 do
    local left,top=i==1 or i==4,i<=2
    local y=side*((left==(side<0))and b or a)
    local z=top and hi or lo
    local x=1251.6+(z-114)*.428-(math.abs(y)-a)*angle
    panel[i]={x,y,z,left and u+1 or u+w-1,top and 1 or h-1}
    local y1,z1=y+(left and -.4 or .4),z+(top and .4 or -.4)
    rim[i]={x+.3,y1,z1,3,3}
    back[i]={angle>0 and 1270 or x+5,y1,top and z1 or lo-1,10,10}
   end
   -- Share the attitude tape. Give the right seat a separate footer
   -- so each hand on the yoke clears the vertical speed readout.
   if angle==0 and side>0 then
    local function seam(i,v)
     local a,b=panel[i],panel[5-i]
     local f=(508-1)/(h-2)
     return {a[1]+f*(b[1]-a[1]),a[2],a[3]+f*(b[3]-a[3]),a[4],v}
    end
    quad(panel[1],panel[2],seam(2,508),seam(1,508))
    panel[3][5]=719;panel[4][5]=719
    quad(seam(1,628),seam(2,628),panel[3],panel[4])
   else quad(table.unpack(panel))end
   for i=1,4 do
    local j=i%4+1
    local a1,b1=panel[i],panel[j]
    quad({a1[1],a1[2],a1[3],3,3},{b1[1],b1[2],b1[3],3,3},rim[j],rim[i])
    quad(rim[i],rim[j],back[j],back[i])
   end
   quad(table.unpack(back))
  end
  for _,side in ipairs({-1,1})do
   face(side,88,127,105.5,127.2,0,800,600,0)
   face(side,128.2,156,82,120,816,720,880,.61)
  end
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
  frame(0,0,800,600,6)
  label(400,58,733,d.status,4.35,white)
  line(27,97,773,97,4,rule)
  label(111,131,177,d.aviation and 'SPD KT' or 'KM/H',3.55,cyan)
  local ap=d.ap and 'AP ON' or 'AP OFF'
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
  label(245,542,400,vs,4.15,white)
  frame(0,608,800,112,6)
  label(555,662,400,vs,4.15,white)

  -- Outboard display. The diamonds represent the aircraft's measured
  -- lateral offset, never a commanded path or guessed descent target.
  local m=d.manifest
  frame(816,0,720,880,6)
  local height=d.aviation and ' FT' or ' M'
  label(1176,58,644,d.ap and string.format('AP   %03d°   %d%s',d.apHdg,d.apAlt,height)
   or 'AP OFF',4,d.ap and green or white)
  line(844,100,1508,100,4,rule)
  local range='RWY  --'
  if d.dx then range=math.abs(d.dx)<1000 and string.format('RWY %d M',round(d.dx))
    or string.format('RWY %.1f KM',d.dx/1000)end
  label(1015,150,326,range,3.7,cyan)
  local side=d.y<0 and 'L' or 'R'
  local dev=round(math.abs(d.y))
  label(1350,150,295,d.dx and (dev==0 and 'CL  0 M' or side..'  '..dev..' M') or 'CL  --',3.7,white)
  line(908,213,1444,213,4,rule)
  for j=-2,2 do line(1176+j*117,203,1176+j*117,223,4,j==0 and white or cyan)end
  if d.dx then diamond(1176+clamp(d.y/50,-2.2,2.2)*117,213,15,green) end
  line(844,262,1508,262,4,rule)
  -- WX is aligned to the runway (+X). Clip the true cell circumferences
  -- to the forward semicircle. Do not invent storm locations from seeds.
  local ox,oy,r=1176,556,224
  local scale=r/16000
  label(1176,308,620,'WX   16 KM',3.2,cyan)
  for j=1,2 do arc(ox,oy,r*j/2,-math.pi,0,rule,4)end
  line(ox,oy-r,ox,oy,3,rule);line(ox-r,oy,ox+r,oy,3,rule)
  for _,cell in ipairs(m.weather)do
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
  line(844,591,1508,591,4,rule)
  label(1176,629,645,string.format('THR %d%%      FUEL %d%%',d.thr,d.fuel),3.9,white)
  label(1010,687,290,d.gear and 'GEAR DN' or 'GEAR UP',3.9,d.gear and green or white)
  label(1340,687,290,d.flaps and 'FLAPS 1' or 'FLAPS 0',3.9,d.flaps and green or white)
  line(844,729,1508,729,4,rule)
  label(1176,767,645,string.format('PAX %d/%d      CARGO %d',m.pax,#plan.seats,m.items),3.9,white)
  label(1176,830,645,string.format('FLOOR %d      RACK %d',m.floor,m.shelf),3.6,cyan)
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
