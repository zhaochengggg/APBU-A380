-- Optional, visual only. Swap the non-colliding inner display strips when
-- their complete render data is ready. Never modify an airport or GPWS.
do
 local A=Awake
 local api,inFlight,serial=nil,nil,0
 local function bind()
  if api then return end
  api={}
  for _,k in ipairs({'Survey','SurveyBusy','SurveyReady','SurveyRelease'})do
   api[k]=loadLayoutFunction('Awake'..k)
  end
 end
 local function submit(tile,q,first,last,previous,following)
  local path='CabinLabRelief.job'
  local prior=io.open(path,'rb')
  if prior then prior:close();error('terrain job file in use')end
  serial=serial+1
  local tag=(os.time()%9900000)*100+serial%100+1
  local file=assert(io.open(path,'wb'))
  local wrote=file:write(string.pack('<i4fi4i4i4i4i4i4i4',q.seed,q.dest,tile.left,tile.right,tag,first,last,previous,following))
  local closed=file:close()
  local ok=wrote and closed and api.Survey(true)
  os.remove(path)
  if ok then
   tile.path='CabinLabRelief-'..tag
   inFlight=tile
  end
  return ok
 end
 -- Only discard a finished worker after the engine imported its texture,
 -- or if the player has already changed flights.
 function A.releaseSurface()
  if inFlight and inFlight.cancelled and not api.SurveyBusy(true)then
   api.SurveyRelease();inFlight=nil
  end
 end
 local function readBatch(job)
  local bytes=job.bytes
  local mode,count,num,pos=string.unpack('<I4I4I4',bytes,job.pos)
  assert(mode<=1 and count<=16384 and num<=count*6 and num%3==0,'terrain batch')
  local pts,uv,indices={},{},{}
  for i=1,count do
   local x,y,z
   x,y,z,pos=string.unpack('<fff',bytes,pos)
   assert(x>=job.left and x<=job.right and math.abs(y)<=6400 and math.abs(z)<12000,'terrain point')
   pts[i]=V(x,y,z)
   local sy=math.abs(y)
   local v=(sy<=3200 and sy*.4 or 1280+(sy-3200)*.1)*(y<0 and -1 or 1)
   uv[i]={X=((x-job.left)/4+.5)/job.width,Y=(1600.5+v)/job.height}
  end
  for i=1,num,3 do
   indices[i],indices[i+1],indices[i+2],pos=string.unpack('<I4I4I4',bytes,pos)
   assert(indices[i]<count and indices[i+1]<count and indices[i+2]<count,'terrain index')
  end
  job.pos=pos
  return pts,uv,indices,mode
 end
 local function openBatch(path)
  local h=assert(io.open(path..'.bin','rb'))
  local bytes=h:read(40*1024*1024);h:close()
  local magic,left,right,width,height,n,pos=string.unpack('<c4i4i4i4i4i4',bytes)
  assert(magic=='RLF2' and n>=1 and n<=192,'terrain header')
  return {bytes=bytes,left=left,right=right,width=width,height=height,n=n,pos=pos}
 end
 local function safe(c)
  return valid(c) and c:GetCollisionEnabled()==0 and c:GetNumSections()==1
 end
 local function recycle(v,tile)
  if tile.shown and valid(tile.stock)then tile.stock:SetHiddenInGame(false,false)end
  if tile==inFlight then tile.cancelled=true end
  for _,o in ipairs(tile.parts)do
   if valid(o)then
    o:SetHiddenInGame(true,false)
    for j=0,o:GetNumSections()-1 do o:SetMaterial(j,v.basic)end
    o:ClearAllMeshSections()
    table.insert(v.surfacePool,o)
   end
  end
  tile.parts={};tile.job=nil;tile.material=nil;tile.texture=nil
  tile.shown=false;tile.cancelled=true
 end
 function A.dropSurface(v)
  if v and v.surface then
   for _,tile in pairs(v.surface.tiles)do recycle(v,tile)end
   v.surface=nil
  end
 end
 local function startTile(v,tile)
  assert(api.SurveyReady(true),'terrain worker')
  local job=openBatch(tile.path)
  assert(job.left<=tile.left and job.left>=tile.left-5440 and job.right>=tile.right and
    job.right<=tile.right+5440 and job.width==(job.right-job.left)/4+1
    and job.height==3201,'terrain extent')
  local texture=v.rl:ImportFileAsTexture2D(v.w,tile.path..'.bmp')
  assert(valid(texture) and texture:Blueprint_GetSizeX()==job.width and
        texture:Blueprint_GetSizeY()==job.height,'terrain texture')
  tile.job=job;tile.texture=texture;tile.section=0;tile.material={}
  tile.start=job.left;tile.finish=job.right
  api.SurveyRelease();inFlight=nil
 end
 local function extend(v,tile)
  local job=tile.job
  local section=tile.section%5
  if section==0 then
   local o=table.remove(v.surfacePool)
   if not valid(o)then o=A.addSurface(v)end
   o:SetHiddenInGame(true,false)
   o:SetVisibility(true,false)
   tile.parts[#tile.parts+1]=o
  end
  local o=tile.parts[#tile.parts]
  local pts,uv,indices,mode=readBatch(job)
  o:CreateMeshSection(section,pts,indices,{},uv,{},{},false)
  if not tile.material[mode]then
   local base=mode==1 and v.translucent or v.emissive
   local mat=o:CreateDynamicMaterialInstance(section,base,FName('None'))
   assert(valid(mat),'terrain material')
   mat:SetTextureParameterValue(FName('SlateUI'),tile.texture)
   mat:SetVectorParameterValue(FName('TintColorAndOpacity'),{R=1,G=1.21,B=1.18,A=1})
   tile.material[mode]=mat
  else o:SetMaterial(section,tile.material[mode])end
  tile.section=tile.section+1
  if tile.section==job.n then
   assert(job.pos==#job.bytes+1 and safe(tile.stock) and not tile.stock.bHiddenInGame,
          'terrain was replaced during upload')
   tile.job=nil
   tile.shown=true
   tile.stock:SetHiddenInGame(true,false)
   for _,part in ipairs(tile.parts)do part:SetHiddenInGame(false,false)end
   return true
  end
 end
 -- The flight terrain uses three special approach chunks. Starting at route
 -- metre 3200 the inner band is contiguous and centred on each component.
 -- Recover individual widths from those centres, including the remainder.
 local function choose(v,q,f,t,apron)
  local s=v.surface
  for i,tile in pairs(s.tiles)do
   if tile.right<f.X-13900 or tile.left>f.X+22000 or
      not safe(tile.stock) or math.abs(tile.stock.RelativeLocation.X-(tile.left+tile.right)*50)>.1 then
    recycle(v,tile);s.tiles[i]=nil
    if s.upload==tile then s.upload=nil end
   end
  end
  if inFlight then return end
  local parts=v.w.TerrainParts
  local left=3200
  local best,candidate,first,last,previous,following
  for i=4,#parts do
   local o=parts[i]
   if not valid(o)then break end
   local p=o.RelativeLocation
   local right=math.floor(p.X/50+.5)-left
   -- UE stores the centre after coming back through a rotated WorldRoot.
   -- At take-off even a flat runway can produce 775999.99999999988 cm.
   if math.abs(p.Y)>.1 or math.abs(p.Z+160)>.1 or math.abs(p.X-(left+right)*50)>.1 or
      right<=left or right-left>3200 or right%80~=0 then break end
   if right>q.dest-apron-2200 then following=right;break end
   if left>=5700 then first=first or left;last=right else previous=left end
   if left>=5700 and left<f.X+19700 and right>f.X-11700 and not s.tiles[i]
     and safe(o) and o:IsVisible() and not o.bHiddenInGame then
    local dist=f.X>right and f.X-right+4700 or math.max(0,left-f.X)
    if not best or dist<best then
     best=dist;candidate={stock=o,index=i,left=left,right=right,parts={}}
    end
   end
   left=right
  end
  if not candidate or not following then s.next=t+.46;return end
  if submit(candidate,q,first,last,previous,following)then
   s.tiles[candidate.index]=candidate
   s.nack=0
  else
   s.nack=s.nack+1;s.next=t+.38
   if s.nack>=10 then error('terrain route pending')end
  end
 end
 local function tick(v,q,f,t,apron)
  if not v.surface then
   bind()
   if not valid(v.translucent)then
    local n='Widget3DPassThrough_Translucent_OneSided'
    v.translucent=LoadAsset('/Engine/EngineMaterials/'..n..'.'..n)
    assert(valid(v.translucent),'terrain transition material')
   end
   v.surfacePool=v.surfacePool or {}
   v.surface={tiles={},next=0,nack=0,count=0}
  end
  local s=v.surface
  if s.upload then
   if extend(v,s.upload)then
    s.count=s.count+1
    if s.count==1 then out('AW_SURFACE',q.seed,s.upload.left,s.upload.right,s.upload.section)end
    s.upload=nil
   end
  elseif inFlight and not inFlight.cancelled and not api.SurveyBusy(true)then
   s.upload=inFlight
   startTile(v,s.upload)
  end
  if t>=s.next then
   s.next=t+.23
   choose(v,q,f,t,apron)
  end
 end
 function A.streamSurface(v,q,f,t,apron)
  if q.noSurface or not valid(v.emissive)then return end
  local ok,err=pcall(tick,v,q,f,t,apron)
  if not ok then
   q.noSurface=true
   out('AW_SURFACE_FALLBACK',err)
   pcall(A.dropSurface,v)
  end
 end
end
