local gs=StaticFindObject('/Script/Engine.Default__GameplayStatics')
local sys=StaticFindObject('/Script/Engine.Default__KismetSystemLibrary')
local km=StaticFindObject('/Script/Engine.Default__KismetMathLibrary')
local function spawn(ctx,cls,x,y,z,init)
 local tr=km:MakeTransform(V(x,y,z),R(),V(1,1,1))
 local k=StaticFindObject('/Script/TrashJet.'..cls)
 local a=gs:BeginDeferredActorSpawnFromClass(ctx,k,tr,1,nil,0)
 assert(valid(a),'spawn failed '..cls)
 if init then init(a)end
 gs:FinishSpawningActor(a,tr,0)
 return a
end
