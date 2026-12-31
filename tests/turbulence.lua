-- QA only. Same airborne setup as flight.lua, one weather jolt and one
-- pocket. Leave the game's time integration, RNG, impulses and RPCs live.
do
 local side='@@SIDE@@'
 local first,last=nil,nil
 RegisterHook('/Script/TrashJet.TJGameState:MultiShake',function(ctx,amount)
  out('GUST_SHAKE',side,amount:get())
 end)
 if side=='guest' then
  local before=MP.inputs
  function MP:inputs(t)
   before(self,t)
   if self.s.Phase==3 and self.p.F.Turb>.75 and not first then
    first=t
    out('GUST_PEER',self.p.F.Turb)
   end
   if first and t-first>3.8 and not last then last=t;out('GUST_DONE',side)end
  end
 else
  for k,off in pairs({NextJolt=0x770,NextPocket=0x7a0,Floor=0x3d4,Power=0x7ac,
                     Drop=0x7ec,Roll=0x7b8,Pitch=0x7bc,Total=0x2b0})do
   RegisterCustomProperty({Name='GustQA'..k,BelongsToClass='/Script/TrashJet.TJPlane',
     OffsetInternal=off,Type=PropertyTypes.FloatProperty})
  end
  local before=A380.pulse
  function A380:pulse(t)
   before(self,t)
   if not next(mpSession.users)or last==t then return end
   local s,c,p=self.s,self.c,self.p
   local f=p.F
   if not first then
    station(7).State=0;station(8).State=0
    local st=station(1);local v=loc(st)
    move(c,v.X-42,v.Y+21,plan.baseZ+72)
    self.pc:SetControlRotation(R())
    c:ServerInteract(st)
    assert(valid(c.Seat),'pilot seat')
    s.Day=1;s.HereBiome=3;s.Active.Danger=3;s.Active.Biome=6
    s.Active.DistanceKm=81.84;s.Active.Seed=82373;s.Active.bTame=0
    s.Phase=3;s.PhaseStart=t
    f.Alt=2600;f.X=5500;f.Speed=116;f.Throttle=.55;f.DestX=81840
    f.bPower=true;f.bEng0=true;f.bEng1=true;f.Fuel=100;f.Hull=100
    f.bGear=false;f.bFlaps=false;f.bDoorOpen=false;f.bAirborne=true;f.bBelt=true
    f.bAP=false;f.Turb=.8;p.GustQAFloor=.8
    p.GustQANextJolt=t+1.4;p.GustQANextPocket=t+2.4
    first=t
   end
   last=t
   if t-first<4.5 then
    out('GUST_FRAME',t,t-first,gs:GetWorldDeltaSeconds(s),f.Turb,f.Roll,f.Pitch,
        p.GustQARoll,p.GustQAPitch,f.Alt,f.VS,p.GustQAPower,p.GustQADrop,f.GLoad,
        p.GustQATotal,p.GustQANextJolt,p.GustQANextPocket)
   elseif not self.gustComplete then
    self.gustComplete=true;out('GUST_DONE',side)
   end
  end
 end
end
