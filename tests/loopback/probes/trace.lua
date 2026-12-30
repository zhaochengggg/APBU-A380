 local tracked={}
 local function examine(what,a)
  if valid(a)and isSmall(a) then
   local scene=loc(a)
   local real=try(function()return vec(a.ReplicatedMovement.Location)end,'?')
   local stow=try(function()return vec(a.StowPose.Translation)end,'?')
   local mesh=try(function()return vec(a.Mesh:K2_GetComponentLocation())end,'?')
   out('OBJECT',what,a.Kind,a.Seed,a.CargoTie.Cells,valid(a.CargoWeb),'actor',vec(scene),'net',real,'mesh',mesh,'stow',stow,'moves',a.bReplicateMovement)
  end
 end
