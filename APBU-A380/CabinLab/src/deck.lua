-- Host owns AP helpers, ATC, mission and career. Aim is local to each seat.
local Deck={commands=Flight.commands}
do
 local fields={'stage','guide','radio','cabin','wx','action','speech','floor','terrain'}
 local function clean(v)
  return (tostring(v or ''):gsub('[%c|]',' '))
 end
 -- Only values not present in native replication, on the existing room
 -- station. No position, aircraft state, per-item data or weather arrays.
 function Deck.encode(v)
  local a=v.targets
  local row={'D3',v.selection,a[1],a[2],a[3],a[4],v.vs or '',v.spd or '',
   v.app and 1 or 0,v.descent and 1 or 0,v.severe and 1 or 0,v.serial,v.alt or '',v.edits}
  for _,k in ipairs(fields)do row[#row+1]=clean(v[k])end
  return table.concat(row,'|')
 end
 function Deck.decode(text)
  if type(text)~='string' or #text>2048 or text:find('%c')then return end
  local a={}
  for s in (text..'|'):gmatch('(.-)|')do
   if #a>=14+#fields or #s>320 then return end
   a[#a+1]=s
  end
  if #a~=14+#fields or a[1]~='D3'then return end
  for i=2,14 do
   if (i==7 or i==8 or i==13) and a[i]==''then a[i]=nil
   else
    if not a[i]:match('^%-?%d+$')then return end
    a[i]=tonumber(a[i])
    if math.abs(a[i])>1000000 then return end
   end
  end
  if a[2]<1 or a[2]>6 or a[14]<0 or a[14]>15 then return end
  local v={selection=a[2],targets={a[3],a[4],a[5],a[6]},vs=a[7],spd=a[8],
   app=a[9]==1,descent=a[10]==1,severe=a[11]==1,serial=a[12],alt=a[13],edits=a[14]}
  for i,k in ipairs(fields)do v[k]=a[14+i]end
  if not v.floor:match('^%d+$') or not v.terrain:match('^[012]$')then return end
  v.floor=tonumber(v.floor)
  if v.floor>100000 then return end
  return v
 end
 local function localVoice(g,on)
  if g.voice==on then return end
  g.voice=on
  out('DECK_VOICE',on and 1 or 0)
 end
 local function host(g,t,m)
  g:flightTick(t)
  local f=g.fd
  if not f then return end
  localVoice(g,f.voice==true)
  if f.call and f.call~=''then
   g.voiceSerial=((g.voiceSerial or 0)+1)%1000000
   g.speech=clean(f.call);g.speechUntil=t+1.5
   if g.voice then out('DECK_SAY',g.speech)end
   f.call=''
   g.infoAt=nil
  end
  if t<(g.infoAt or 0) and g.infoTurn==g.turn then return end
  g.infoAt=t+.1;g.infoTurn=g.turn
  local o=f.ops:display(f,g.p.F,g.s.Phase)
  -- Share only the lines currently displayed. Do not broadcast the
  -- career book, or duplicate a landing breakdown as a second field.
  local hint=t<f.untilTime and f.notice or f.guide
  local radio=f.result or (f.radioText~='' and f.radioText or (o.wxSevere and o.action or o.wx))
  local v={selection=f.selection,targets=f.targets,vs=f.vs,spd=f.spd,app=f.app,alt=f.alt,edits=f.edits,
   descent=f.descent,severe=o.wxSevere or f.basin or f.blocked,serial=g.voiceSerial or 0,
   floor=f.floor or 0,terrain=(f.ops.scanAt and not f.ops.strip) and '2' or (f.basin or f.blocked) and '1' or '0',
   stage=f.stage,guide=hint,radio=radio,cabin=o.cabin,wx=o.wx,action=o.action,
   speech=t<(g.speechUntil or 0) and g.speech or ''}
  g.guidance=v
  if m and next(m.users)then
   local text=Deck.encode(v)
   if text~=m.deckSent and #text<=2048 then
    m.deckSent=text;m.pads[0].Detail=text;m.pads[0]:ForceNetUpdate()
   end
  end
 end
 local function peer(g,t,m)
  m.deckKeys=m.deckKeys or {}
  for _,key in ipairs(Flight.keys(g.c,g.pc,m.deckKeys,t))do
   if key=='ScrollLock'then localVoice(g,not g.voice)
   else
    for i,k in ipairs(Deck.commands)do
     if key==k then m:sendPilot(i);break end
    end
   end
  end
  g.panelFocus,g.panelKeyboard=m.deckKeys.focus,m.deckKeys.keyboard
  if t<(m.deckAt or 0)then return end
  m.deckAt=t+.05
  local text=m.pads[0].Detail:ToString()
  if m.deckText==text then return end
  m.deckText=text
  local v=Deck.decode(text)
  g.guidance=v
  if not v then return end
  if m.voiceSerial and m.voiceSerial~=v.serial and g.voice and v.speech~=''then
   out('DECK_SAY',v.speech)
  end
  m.voiceSerial=v.serial
 end
 -- The native seat moves the hands and yoke together, and updates Cam's
 -- relative pose during flight. Give this local view a fixed eye reference
 -- on entry. Keep the native pose, bob and FOV, then restore its parent.
 local function seatedView(g)
  local c,v=g.c,g.seatView
  local seated=Flight.pilot(c)
  if not seated and not (v and v.on) then return end
  local changed=v and (not valid(v.owner) or v.owner~=c or not valid(v.cam) or not valid(v.mount))
  if v and v.on and (changed or not seated)then
   if valid(v.cam) and valid(v.parent)then
    assert(v.cam:K2_AttachToComponent(v.parent,FName('None'),0,0,0,false),'restore seat camera')
   end
   v.on=false
  end
  if changed then v=nil;g.seatView=nil end
  if not seated or (v and v.on)then return end
  if not v then
   local cam=c.Cam
   if not valid(cam) or not valid(cam:GetAttachParent())then return end
   v={owner=c,cam=cam,parent=cam:GetAttachParent(),mount=component(c,'SceneComponent',0,0,plan.pilot.eyeLift)}
   g.seatView=v
  end
  assert(v.cam:K2_AttachToComponent(v.mount,FName('None'),0,0,0,false),'mount seat camera')
  v.on=true
 end
 local function step(g,t,m)
  if m and not m.host then peer(g,t,m)else host(g,t,m)end
 end
 local function approach(f,dx,ref,v)
  local height=math.max(Flight.path(dx),v and v.floor or 0)
  local delta=f.Alt-height
  return delta,(not v or v.terrain=='0') and Flight.stable(f,delta,dx,ref),height
 end
 function Deck.update(g,t,m)
  g.approach=approach
  -- A local camera failure must never suspend the host's flight controls.
  if t>=(g.viewRetry or 0)then
   local ok,err=pcall(seatedView,g)
   if not ok then
    g.viewRetry=t+.5
    out('PILOT_VIEW_ERROR',err)
   end
  end
  if t>=(g.deckRetry or 0)then
   local ok,err=pcall(step,g,t,m)
   if not ok then
    g.deckRetry=t+2;g.guidance=nil
    out('DECK_ERROR',err)
   end
  end
  Instruments.update(g,t)
 end
end
