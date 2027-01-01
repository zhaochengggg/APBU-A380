-- Adapted from BIT-ZY/APBU-A380-FlightDeck 000d6f4, operations.lua.
-- Aircraft, crew, passengers and freight are read-only inputs. Only the
-- host evaluates the optional flight report and appends its own journal.
local FlightOps={}
FlightOps.__index=FlightOps
do
 local O=FlightOps
 local function bound(x,a,b)return math.min(b,math.max(a,x))end
 local function rnd(x)return math.floor(x+.5)end
 local function on(v)return v==true or v==1 end
 function O.knots(v)return rnd(tonumber(v)*3600/1852)end
 -- The native map places east (090) on the runway's +X axis.
 function O.compass(angle)return rnd(angle+90)%360 end
 function O.axis(hdg)return (hdg+90)%360-180 end

 local titles={'实习飞行员','副驾驶','机长','高级机长','A380 教员'}
 local gates={0,120,400,900,1600}
 local function rank(xp)
  for i=#gates,1,-1 do if xp>=gates[i]then return i end end
  return 1
 end

 -- Each record is self-contained. A partial trailing append cannot
 -- invalidate previous legs. Keep accepting FlightDeck's old A1 lines.
 function O.readBook(path)
  local book={xp=0,legs=0,last=0,path=path}
  if not path or path=='' then book.path=nil;return book end
  if not io or not io.open then book.path=nil;book.error=true;return book end
  local file=io.open(path,'r')
  if not file then return book end
  for line in file:lines()do
   local x,n,s=line:match('^A2 (%d+) (%d+) (%d+) OK$')
   if not x then x,n,s=line:match('^A1 (%d+) (%d+) [123] (%d+) OK$')end
   if x and tonumber(s)<=100 and tonumber(x)<1e9 and tonumber(n)<1e8 then
    book.xp,book.legs,book.last=tonumber(x),tonumber(n),tonumber(s)
   end
  end
  file:close()
  return book
 end
 function O:save()
  local b=self.book
  if not b.path then return end
  local file=io.open(b.path,'a')
  if not file then b.error=true;return end
  local ok=file:write(string.format('\nA2 %d %d %d OK\n',b.xp,b.legs,b.last))
  b.error=not file:close() or not ok
 end
 function O.new(book)
  local ops=setmetatable({book=book or O.readBook(),comfort=100,stormTime=0,
   elapsed=0,vr=55,ref=72,cells={},way={},ice=0,wx='',wxSevere=false,
   mission='平稳着陆',goal='着陆≥80',started=false},O)
  ops:load({},{})
  return ops
 end

 -- +X points to the nose, +Y to starboard. The load page counts each
 -- seat and each tied object once. A multi-slot object's centroid selects
 -- its quadrant and its whole footprint contributes to the slot count.
 function O:load(seats,tied)
  local zones={}
  for i=1,4 do zones[i]={pax=0,boxes=0,floor=0,shelf=0}end
  local function zone(a)return zones[(a.x<0 and 3 or 1)+(a.y>0 and 1 or 0)]end
  for _,seat in pairs(seats)do
   local z=zone(seat)
   z.pax=z.pax+1
  end
  for _,article in ipairs(tied)do
   local z=zone(article)
   local kind=article.rail and 'floor' or 'shelf'
   z.boxes=z.boxes+1
   z[kind]=z[kind]+article.cells
  end
  self.pax,self.boxes,self.floor,self.shelf=0,0,0,0
  for _,z in ipairs(zones)do
   self.pax=self.pax+z.pax;self.boxes=self.boxes+z.boxes
   self.floor=self.floor+z.floor;self.shelf=self.shelf+z.shelf
  end
  self.zones=zones
 end
 -- Copy UE struct fields only while valid. A later refresh also picks
 -- up route data that arrived after the client entered the current phase.
 function O:readRoute(r)
  local cells,way={},{}
  if not r or not r.Cells or not r.Way then
   self.cells,self.way=cells,way
   self.ridge,self.ridgeAlt,self.night=nil,nil,false
   return
  end
  r.Cells:ForEach(function(_,item)
   local c=item:get()
   if c.R>0 then cells[#cells+1]={x=c.X,y=c.Y,r=c.R,p=c.Power}end
  end)
  r.Way:ForEach(function(_,item)
   local q=item:get()
   way[#way+1]={x=q.X,y=q.Y}
  end)
  self.cells,self.way=cells,way
  self.ridge,self.ridgeAlt,self.night=r.RidgeX,r.RidgeAlt,on(r.bNight)
 end
 function O:sample(game,t)
  local phase=game.s.Phase or 0
  if self.sampleAt and t<self.sampleAt and self.phase==phase then return end
  self.phase=phase;self.sampleAt=t+1
  if phase<1 or phase>5 then
   self:load({},{})
   self.cells,self.way={},{}
   self.ridge=nil
   return
  end
  if phase<=4 then self:readRoute(game.s.Active)end
  local seats,sat,n={},0,0
  for _,a in ipairs(FindAllOf('TJPassenger')or{})do
   if passengerPresent(a) and a.PState>=3 and not seats[a.SeatIndex]then
    seats[a.SeatIndex]=plan.seats[a.SeatIndex+1]
    sat=sat+bound(a.Satisfaction,0,100);n=n+1
   end
  end
  if n>0 and phase<=4 then self.satisfaction=sat/n end
  self:load(seats,game.hold:flightLoads())
 end

 -- The same heading limit must drive the controller and terrain search.
 -- At each 80 m column bracket a prompt response and a lagged, banked
 -- turn. Neither a power curve nor instant alignment describes a turn
 -- already in progress. This is a conservative advisory, not a flight sim.
 local maxIntercept=22
 local slope=math.tan(math.rad(maxIntercept))
 function O.intercept(y,d)
  return bound(-math.deg(math.atan(y/math.max(800,d*.38))),-maxIntercept,maxIntercept)
 end
 function O.canIntercept(f,d)
  local heading=((f.Heading or 0)+180)%360-180
  return math.abs(heading)<90 and math.abs(f.Y or 0)<=math.max(0,d)*slope
 end
 local function corridor(f,d)
  local y=f.Y
  local angle=(f.Heading+180)%360-180
  if math.abs(angle)>=90 then return end
  local v=math.max(45,f.Speed)
  local function path(lag)
   local a,h,roll=y,angle,f.Roll or 0
   local points={[0]=a}
   for i=1,math.ceil(d/80)+1 do
    local rem=d-80*(i-1)
    if not lag then
     a=a+80*math.tan(math.rad(O.intercept(a,rem)))
    else
     -- 27809580 AUTO requests up to 20 degrees of bank. Use the same
     -- 1.75 turn multiplier as native/flight.hpp. Vary the roll response
     -- to bracket course capture without sampling the whole valley.
     for k=0,1 do
      if math.abs(h)>=89 then return end
      local dt=40/(v*math.cos(math.rad(h)))
      local bank=bound(2.6*(O.intercept(a,rem-40*k)-h),-20,20)
      roll=roll+(bank-roll)*(1-math.exp(-dt/lag))
      local dh=math.deg(9.81*1.75*math.tan(math.rad(roll))*dt/v)
      if math.abs(h+dh)>=89 then return end
      a=a+40*math.tan(math.rad(h+dh*.5))
      h=h+dh
     end
    end
    points[i]=a
   end
   return points
  end
  local prompt,normal,slow=path(),path(.45),path(1.5)
  if not (normal and slow)then return end
  local join=math.max(0,math.floor((d-1000)/80))
  local missed=math.abs(normal[join])>(d-join*80)*slope
  return function(dx)
   local i=math.max(0,math.floor(dx/80))
   local lo=math.min(prompt[i],normal[i],slow[i],prompt[i+1],normal[i+1],slow[i+1])
   local hi=math.max(prompt[i],normal[i],slow[i],prompt[i+1],normal[i+1],slow[i+1])
   -- Include both sides of every intersected cell plus one row for
   -- wind, roll and the lateral motion until the next scan.
   return math.floor(lo/80)+79,math.ceil(hi/80)+81
  end,missed
 end

 -- 27809580 builds the local terrain in 80 m cells. Each of 160 rows
 -- has two triangles per cell and a four-vertex skirt at either end.
 -- Read only the strip along the expected APP intercept, in the native
 -- route frame (cm). Never keep mesh/vertex references across frames.
 function O.terrainProfile(f,tiles)
  local d=f.DestX-f.X
  local rows,missed=corridor(f,d)
  if not rows then return end
  local samples={}
  for i=1,#tiles do
   local o=tiles[i]
   if valid(o) and o:GetNumSections()>0 then
    local x=o.RelativeLocation.X/100
    local vertices=o.ProcMeshSections[1].ProcVertexBuffer
    local stride=#vertices//160
    if #vertices>0 and stride*160==#vertices and (stride-8)%6==0
     and vertices[1].Position.Y==-640000 and vertices[#vertices].Position.Y==632000 then
     local left=x+vertices[1].Position.X/100
     local count=(stride-8)//6
     if left<=f.DestX and left+80*count>=f.X-160 then
      for j=0,count-1 do
       local remaining=f.DestX-(left+80*j)
       if remaining>=0 and remaining<=d+160 then
        local from,to=rows(d-remaining)
        if from<0 or to>159 then return end
        local z=-math.huge
        local offset=j*6+(j==0 and 1 or 5)
        for row=from,to do
         local p=vertices[row*stride+offset].Position
         if math.abs(p.X/100+x-(left+80*j))>.1 or math.abs(p.Y/100-(row-80)*80)>.1 then return end
         z=math.max(z,p.Z)
        end
        samples[#samples+1]={d=remaining,z=z/100}
       end
      end
     end
    end
   end
  end
  table.sort(samples,function(a,b)return a.d<b.d end)
  local last=0
  for _,p in ipairs(samples)do
   if p.d-last>81 then return end
   last=p.d
  end
  if last>=d-81 and #samples>0 then return samples,missed end
 end
 local function profile(f)
  local world=get('TJOutsideWorld')
  if world then return O.terrainProfile(f,world.TerrainParts)end
 end
 function O:terrain(f,t)
  if self.scanAt and t<self.scanAt and self.scanDest==f.DestX and f.X>=self.scanX and
   f.X-self.scanX<160 and math.abs(f.Y-self.scanY)<80 and math.abs((f.Heading-self.scanHeading+180)%360-180)<5 then return end
  self.scanAt=t+1
  self.scanDest,self.scanX,self.scanY,self.scanHeading=f.DestX,f.X,f.Y,f.Heading
  local ok,strip,missed=pcall(profile,f)
  self.strip=ok and strip or nil
  self.missed=ok and missed or false
 end

 -- Native contract cells and waypoints drive advisories only. The
 -- caller handles radio priority and any explicit pilot commands.
 function O:weather(f,dt)
  local nearest,edge,way,dist=nil,math.huge,nil,math.huge
  self.course=nil;self.ridgeWarning=nil;self.inCell=0
  for _,c in ipairs(self.cells)do
   local x,y=c.x-f.X,c.y-f.Y
   local d=math.sqrt(x*x+y*y)-c.r
   if d<=0 then self.inCell=math.max(self.inCell,c.p)end
   if x+c.r>=0 and d<edge then edge=d;nearest=c end
  end
  for _,q in ipairs(self.way)do
   local x=q.x-f.X
   if x>0 and x<dist then way=q;dist=x end
  end
  self.wx='航路无已知气象区';self.wxSevere=false
  if way then
   local dy=way.y-f.Y
   self.course=O.compass(math.deg(math.atan(dy/dist)))
   self.wx=string.format('航点 %03d°  %.1f km',self.course,math.sqrt(dist*dist+dy*dy)/1000)
  end
  if nearest then
   local delta=nearest.y-f.Y
   local side=delta>0 and '左' or '右'
   if way and math.abs(way.y-nearest.y)>nearest.r then side=way.y<nearest.y and '左' or '右' end
   local risk=math.abs(delta)<nearest.r+250 and edge<6500
   if edge<=0 then self.wx='气象区内 · 向'..side..'绕出'
   elseif risk then self.wx=string.format('气象区 %d m · 建议向%s绕飞',rnd(edge),side)
   elseif not way then self.wx=string.format('气象区边缘 %.1f km',edge/1000)end
   self.wxSevere=risk or edge<=0
  end
  self.ice=math.max(f.IceL or 0,f.IceR or 0)
  if self.ridge and self.ridge>0 and self.ridge>f.X and self.ridge-f.X<9000 and f.Alt<self.ridgeAlt+250 then
   self.ridgeWarning=rnd(self.ridgeAlt+250)
   self.wx=string.format('前方山脊 %.1f km · 建议高度 %d m 以上',(self.ridge-f.X)/1000,self.ridgeWarning)
   self.wxSevere=true
  elseif self.ice>.12 then
   local a,b=f.IceL or 0,f.IceR or 0
   self.wx=(a==b and '双翼' or (a>b and '左翼' or '右翼'))..'积冰 · 机外除冰'
   self.wxSevere=true
  elseif math.abs(f.Turb or 0)>.45 and not f.bBelt then
   self.wx='强颠簸 · 开安全带灯';self.wxSevere=true
  end
  if f.bAirborne and edge<=0 then self.stormTime=self.stormTime+dt end
 end

 function O:performance(f,dt)
  local fuel=bound(f.Fuel,0,1)
  if not self.startFuel then self.startFuel=fuel;self.startX=f.X end
  self.elapsed=self.elapsed+dt
  local flown=f.X-self.startX
  if flown>700 and self.elapsed>=6 then
   local rate=math.max(0,self.startFuel-fuel)/flown
   self.reserve=rnd(100*(fuel-rate*math.max(0,f.DestX-f.X)))
  end
  local turbulence=bound(math.max(math.abs(f.Turb or 0),self.inCell or 0),0,1)
  local stress=math.max(0,math.abs(f.Roll)-22)/14+math.max(0,math.abs(f.VS)-21)/15+
   math.max(0,math.abs(f.GLoad or 0)-1.35)*2+turbulence*(f.bBelt and .48 or 1.5)
  if f.bStall then stress=stress+2 end
  self.rough=stress>.6
  self.comfort=bound(self.comfort+dt*(.045-stress*.76),0,100)
 end
 function O:assign()
  local lv=rank(self.book.xp)
  if lv>=5 then self.mission='教员考核';self.goal='总评≥90'
  elseif lv>=4 and self.night then self.mission='夜航';self.goal='着陆≥85'
  elseif lv>=3 and #self.cells>0 then self.mission='绕飞';self.goal='避开气象区'
  elseif lv>=2 and self.boxes>=3 then self.mission='货运';self.goal='接地时绑好至少 3 件'
  else self.mission='平稳着陆';self.goal='着陆≥80' end
 end
 function O:evaluate(deck,f,phase)
  if self.finished then return end
  local b=self.book
  local atc=deck.atcDone+deck.atcMiss
  local radio=atc>0 and deck.atcDone/atc or 1
  local calm=bound(self.comfort*.8+(self.satisfaction or self.comfort)*.2,0,100)
  local fuel=bound(f.Fuel/.15,0,1)
  local penalty=math.min(10,self.stormTime*.25)
  -- No points for simulated failures or weight. Score against flight
  -- observations only, independently of fares, deliveries and contracts.
  self.total=deck.failed and 0 or bound(rnd((deck.score or 0)*.5+calm*.25+radio*15+fuel*10-penalty),0,100)
  if not self.touchBoxes then self.touchBoxes=self.boxes end
  local goal=({['教员考核']=self.total>=90,['夜航']=(deck.score or 0)>=85,
   ['绕飞']=self.stormTime==0,['货运']=self.touchBoxes>=3,['平稳着陆']=(deck.score or 0)>=80})[self.mission]
  self.bonus=not deck.failed and goal and 20 or 0
  self.xp=self.total+self.bonus
  self.grade=deck.failed and '中止' or (self.total>=90 and 'S' or self.total>=80 and 'A' or self.total>=65 and 'B' or 'C')
  self.breakdown=string.format('着陆%d 客舱%d 管制%d 燃油%d 气象−%d',
   rnd((deck.score or 0)*.5),rnd(calm*.25),rnd(radio*15),rnd(fuel*10),rnd(penalty))
  -- No award for a provisional touchdown or an aborted flight.
  if deck.failed or phase==5 or on(f.bLanded) then
   self.finished=true
   b.xp=b.xp+self.xp;b.legs=b.legs+1;b.last=self.total
   self:save()
  end
 end
 function O:update(deck,f,t,dt,phase)
  if self.finished then return end
  if f.bAirborne and phase>=2 and phase<=4 and not deck.failed and not deck.score then
   if not self.started then self:assign();self.started=true end
   self:performance(f,dt)
  elseif (deck.score or deck.failed) and self.started then
   self:evaluate(deck,f,phase)
  elseif phase<=2 then
   self:assign()
  end
 end
 function O:display(deck,f,phase)
  local b=self.book
  local level=rank(b.xp)
  local progress=titles[level]..'  '..b.xp..(gates[level+1] and '/'..gates[level+1] or '')..' XP'
  local fuel=self.reserve and (self.reserve<0 and '预计缺油 '..(-self.reserve)..'%' or '预计余油 '..self.reserve..'%') or '余油估算中'
  local cabin=string.format('舒适 %d   %s',rnd(self.comfort),fuel)
  local action=self.mission..' · '..self.goal
  local wx,severe=self.wx,self.wxSevere
  if phase==0 then
   wx=string.format('累计 %d 班    上次总评 %d',b.legs,b.last)
   cabin=progress;severe=false
  elseif phase<=2 and not self.started then
   cabin=string.format('V1 %d    VR %d    V2 %d    进近 %d kt',O.knots(self.vr-7),O.knots(self.vr),O.knots(self.vr+10),O.knots(self.ref))
  end
  if self.total then
   action=string.format('%s %s %d/100  %s%d XP',self.finished and '总评' or '预评',self.grade,self.total,
    self.finished and '+' or '预计 ',self.xp)
   wx=self.breakdown;severe=false
   cabin=string.format('舒适 %d   余油 %d%%',rnd(self.comfort),rnd(f.Fuel*100))
  end
  if b.error and (phase==0 or self.finished)then cabin='生涯写入失败 · 仅本局有效' end
  return {cabin=cabin,wx=wx,action=action,wxSevere=severe}
 end
end
