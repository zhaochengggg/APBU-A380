 if not host then
  RegisterHook('/Script/TrashJet.TJItem:OnRep_CargoTie',function(ctx)
   local a=ctx:get()
   if valid(a) and isSmall(a)then tracked[name(a)]=a;examine('before',a)end
  end,function(ctx)examine('after',ctx:get())end)
 end
