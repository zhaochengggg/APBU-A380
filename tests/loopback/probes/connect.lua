local host=__HOST__
local url='127.0.0.1:__PORT__'
local gs=StaticFindObject('/Script/Engine.Default__GameplayStatics')
local sys=StaticFindObject('/Script/Engine.Default__KismetSystemLibrary')
local opening=false
local function openOnce(w)
 if opening then return end
 opening=true
 out("NET_OPEN",host and 'listen' or url,name(w))
 if host then gs:OpenLevel(w,FName('/Game/TJ/Maps/L_Game'),true,'listen')
 else gs:OpenLevel(w,FName(url),true,'') end
end
