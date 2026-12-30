 -- Guest test: if an already tied item has a stable replicated target exactly on
 -- one floor slot, resolve that slot using the snapshot, then let the original
 -- client notification recreate its own visual and stow. Never infer success.
 local events,restoring={},false
 if not host then
  RegisterHook('/Script/TrashJet.TJItem:OnRep_CargoTie',function(ctx)
   local a=ctx:get()
   if valid(a) and isSmall(a) then
    local key=name(a)
    tracked[key]=a
    if not restoring then
     out('RECV_TIE',a.Seed,a.CargoTie.Cells)
     events[key]=a.CargoTie.Cells~=0 and {a=a,since=now(s),seed=a.Seed,lot=a.CargoLot} or nil
     if h.tied[key]then h:clear(h.tied[key])end
    end
   end
  end,function()end)
 end
 local function materialize(tm)
  if host or h.stowing[true]then return end
  for key,e in pairs(events) do
   local a=e.a
   if not valid(a) or a.CargoTie.Cells==0 or a.Seed~=e.seed or a.CargoLot~=e.lot then events[key]=nil
   elseif tm-e.since>.85 and not valid(a.Holder) and valid(a.CargoWeb) then
    local v=a.ReplicatedMovement.Location
    local slot
    for _,r in ipairs(h.slots)do
     if r.rail and math.abs(r.x-v.X)<1 and math.abs(r.y-v.Y)<1 and math.abs(r.z-v.Z)<1 then
      if slot then slot=nil;break end
      slot=r
     end
    end
    if slot then
     local best,dist=nil,1e6
     for i,q in ipairs(cargoViews)do
      if q.map[slot.id] and math.abs(q.x-slot.x)<dist then best=q;dist=math.abs(q.x-slot.x)end
     end
     if best then
      events[key]=nil
      local u=loc(a)
      local code=best.map[slot.id]
      local previous=a.CargoTie.Cells
      h:select(best)
      assert(h.active[true]==best)
      if previous~=0 and a.CargoTie.Cells~=0 and h.owner[slot.id]==nil then
       local aligned=math.abs(u.X-v.X)<2 and math.abs(u.Y-v.Y)<2 and math.abs(u.Z-v.Z)<2
       a.CargoTie.Cells=1<<code
       if not aligned then
        restoring=true
        a:OnRep_CargoTie()
        restoring=false
       end
       out('RECONCILE',a.Kind,a.Seed,slot.id,vec(u),vec(v),previous,a.CargoTie.Cells,aligned)
       h:observe(a,code,0)
      end
      return
     end
    end
   end
  end
 end
