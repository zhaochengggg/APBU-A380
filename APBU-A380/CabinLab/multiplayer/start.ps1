param(
 [ValidateSet('steam','host','join','solo')][string]$Mode,
 [string]$Address, [string]$Demo, [string]$Loader, [switch]$PrepareOnly
)
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.UTF8Encoding]::new($false)
$utf=[Text.UTF8Encoding]::new($false)
$awake='@EDITION@' -eq 'Impact'
$baseline=Join-Path $env:LOCALAPPDATA 'A380-Native-Crew\27472029'
$root=if($awake){Join-Path $env:LOCALAPPDATA 'A380-Impact-Crew\27472029'}else{$baseline}
$game=Join-Path $root 'lab'
$relative='TrashJet\Binaries\Win64'
$bin=Join-Path $game $relative
$exe='TrashJet-Win64-Shipping.exe'
$ue=Join-Path $bin 'ue4ss'
$demoHash='02efd8ba20a441a63b78250d552bbc270397a8c71c5a9c895247319e8d5f0406'
$archiveHash='251ad0d1381a241750e036f5918cbf2b5d7ec58ebc608cb2dd09d459d0c81e45'
# @DECK_AUDIO@
function Get-CrewHash($Path){
 $stream=[IO.File]::OpenRead($Path)
 $hash=[Security.Cryptography.SHA256]::Create()
 try{return [BitConverter]::ToString($hash.ComputeHash($stream)).Replace('-','')}finally{$stream.Dispose();$hash.Dispose()}
}
function Assert-FileHash($Path,$Expected){
 if(!(Test-Path -LiteralPath $Path -PathType Leaf) -or (Get-CrewHash $Path) -ne $Expected){
  throw "文件版本不支持或校验失败。请确认试玩版为 27472029，UE4SS 为 4.0.0。$Path"
 }
}
function Find-InstalledDemo{
 # Steam may have advanced to a newer build. An existing R17 lab has the
 # original base files. Reuse those as a read-only source after validation.
 if($awake){
  foreach($copy in $baseline,(Join-Path $env:LOCALAPPDATA 'A380-Relief-Crew\27472029'),(Join-Path $env:LOCALAPPDATA 'A380-Awake-Crew\27472029')){
   $previous=Join-Path $copy 'lab'
   $candidate=Join-Path $previous "$relative\$exe"
   if((Test-Path -LiteralPath $candidate -PathType Leaf) -and (Get-CrewHash $candidate) -eq $demoHash){
    Write-Host '已找到 27472029 版 A380 副本，将另建撞击地貌版副本。'
    return $previous
   }
  }
 }
 $steam=(Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
 if($steam){
  $libraries=@($steam)
  foreach($line in (Get-Content -LiteralPath "$steam\steamapps\libraryfolders.vdf" -Encoding UTF8 -ErrorAction SilentlyContinue)){
   if($line -match '^\s*"path"\s*"([^"]+)"'){$libraries+=$Matches[1].Replace('\\','\')}
  }
  foreach($folder in $libraries){
   $path=Join-Path $folder 'steamapps\common\ALL PASSENGERS BUCKLE UP Demo'
   if(Test-Path -LiteralPath "$path\$relative\$exe"){return $path}
  }
 }
 return (Read-Host '请粘贴 Steam 试玩版的安装目录').Trim('"')
}
function Install-CrewCopy{
 if(Test-Path -LiteralPath $game){return}
 if(!$Demo){$Demo=Find-InstalledDemo}
 $Demo=(Resolve-Path -LiteralPath $Demo).Path
 if($awake -and (Test-Path -LiteralPath "$Demo\$relative\$exe" -PathType Leaf) -and (Get-CrewHash "$Demo\$relative\$exe") -ne $demoHash){
  throw '裂壳需要试玩版 27472029。当前副本版本不匹配，请使用已保留的 27472029 副本。未启动或修改此游戏。'
 }
 Assert-FileHash "$Demo\$relative\$exe" $demoHash
 if($root.StartsWith($Demo+'\',[StringComparison]::OrdinalIgnoreCase)){throw '游戏源目录与目标目录不能重叠。'}
 # Only copy the base demo. The Steam installation may use a different
 # UE4SS build for TrashJetSaveMod. Never copy or edit those files.
 if(!$Loader){$Loader=Join-Path $PSScriptRoot 'UE4SS_v4.0.0.zip'}
 if($awake -and !(Test-Path -LiteralPath $Loader) -and (Test-Path -LiteralPath "$baseline\UE4SS_v4.0.0.zip" -PathType Leaf)){
  $Loader=Join-Path $baseline 'UE4SS_v4.0.0.zip'
 }
 if(!(Test-Path -LiteralPath $Loader)){
  $Loader=Join-Path $root 'UE4SS_v4.0.0.zip'
  if(!(Test-Path -LiteralPath $Loader)){
   Write-Host '首次运行，正在从 UE4SS 官方 GitHub 下载加载器…'
   [Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12
   $url='https://github.com/UE4SS-RE/RE-UE4SS/releases/download/v4.0.0/UE4SS_v4.0.0.zip'
   $part=Join-Path $root ('loader-'+[guid]::NewGuid().ToString('N')+'.part')
   try{
    $ProgressPreference='SilentlyContinue'
    Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $part -TimeoutSec 150
    Assert-FileHash $part $archiveHash
    Move-Item -LiteralPath $part -Destination $Loader
   }catch{throw "下载失败。请将官方 UE4SS_v4.0.0.zip 放到启动器旁再试。$url"}
  }
 }
 Assert-FileHash $Loader $archiveHash
 Write-Host '正在建立独立游戏副本，Steam 原目录保持不变…'
 $stage=Join-Path $root ('install-'+[guid]::NewGuid().ToString('N'))
 [IO.Directory]::CreateDirectory($stage)|Out-Null
 foreach($folder in 'Engine','TrashJet'){
  & robocopy.exe "$Demo\$folder" "$stage\$folder" /E /XJ /XD Saved Crashes Logs ue4ss /XF dwmapi.dll CabinLabCrew.dll /R:1 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
  if($LASTEXITCODE -ge 8){throw "无法复制游戏文件。请检查磁盘空间。$stage"}
 }
 foreach($f in 'TrashJet.exe','NOTICES.txt','SOUND_CREDITS.md'){
  if(Test-Path -LiteralPath "$Demo\$f"){Copy-Item -LiteralPath "$Demo\$f" -Destination $stage}
 }
 if((Test-Path -LiteralPath "$stage\$relative\ue4ss") -or (Test-Path -LiteralPath "$stage\$relative\dwmapi.dll")){throw '未能隔离已有加载器，请检查游戏目录。'}
 Add-Type -AssemblyName System.IO.Compression.FileSystem
 $archive=[IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $Loader).Path)
 try{
  foreach($file in 'dwmapi.dll','ue4ss/UE4SS.dll','ue4ss/UE4SS-settings.ini','ue4ss/LICENSE','ue4ss/UE4SS_SDK_Backends/UE4SS.json'){
   $path=Join-Path "$stage\$relative" $file
   [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))|Out-Null
   [IO.Compression.ZipFileExtensions]::ExtractToFile($archive.GetEntry($file),$path)
  }
 }finally{$archive.Dispose()}
 [IO.Directory]::CreateDirectory("$stage\$relative\ue4ss\Mods\A380Crew\Scripts")|Out-Null
 [IO.File]::WriteAllText("$stage\$relative\ue4ss\Mods\mods.txt","A380Crew : 1",$utf)
 Assert-FileHash "$stage\$relative\$exe" $demoHash
 Move-Item -LiteralPath $stage -Destination $game
}
function Test-LocalIP([string]$ip){
 if($ip -notmatch '^\d{1,3}(\.\d{1,3}){3}$'){return $false}
 try{$addr=[Net.IPAddress]::Parse($ip)}catch{return $false}
 return $addr.ToString() -eq $ip -and $ip -match '^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.|127\.|100\.(6[4-9]|[789]\d|1[01]\d|12[0-7])\.)'
}
function Start-CrewGame{
 $title=if($awake){'裂壳 / @LAYOUT@ 撞击地貌版'}else{'R17 / @LAYOUT@ 自动放行版'}
 Write-Host "A380  $title    36 座 / 60 货位    所有人请使用同一份安装包" -ForegroundColor Cyan
 $build=$luaHash.Substring(0,12)+'-'+$dllHash.Substring(0,12)
 Write-Host "联机版本号  $build    请确认每位玩家显示的版本号一致。" -ForegroundColor Cyan
 if(!$Mode){
  Write-Host '[1] Steam 好友房（实验）   [2] 局域网建房   [3] 局域网加入   [4] 单人飞行'
  $choice=Read-Host '选择玩法 1 / 2 / 3 / 4'
  $Mode=switch($choice){'1'{'steam'} '2'{'host'} '3'{'join'} '4'{'solo'} default{throw '请选择 1、2、3 或 4'}}
 }
 if($Mode -eq 'solo'){$Mode='host';$Address='127.0.0.1'}
 $opts=@('-NoSplash','-windowed','-ResX=1280','-ResY=800','-ForceRes','-dx11',('-UserDir="'+$root+'\profile"'))
 if($Mode -eq 'steam'){
  if(!(Get-Process -Name steam -ErrorAction SilentlyContinue)){throw '请先登录 Steam。'}
  $opts+='-CabinLabCrew=Friends'
  $env:SteamAppId='5734740';$env:SteamGameId='5734740'
  Write-Host '在游戏内创建仅限好友的房间。其他人也先用此启动器，再加入好友房。离房后重启联机包。'
  $Address=''
 }else{
  $opts+=@('-CabinLabCrew=LAN','-nosteam','-NoEOS','-NoOnlineSubsystem','-ini:Engine:[OnlineSubsystem]:DefaultPlatformService=Null','-NoMessaging','-port=18784')
  if($Mode -eq 'host'){
   $ips=@([Net.Dns]::GetHostAddresses([Net.Dns]::GetHostName())|ForEach-Object {$_.ToString()}|Where-Object {(Test-LocalIP $_) -and $_ -notmatch '^127\.'})
   if(!$Address -and $ips.Count -eq 1){$Address=$ips[0]}
   if(!$Address){Write-Host ('本机可用地址  '+($ips -join '  '));$Address=Read-Host '请输入与朋友同一网络的本机 IPv4 地址'}
   if($Address -notin $ips -and $Address -ne '127.0.0.1'){throw '请选择本机的局域网地址。'}
   $opts+="-multihome=$Address"
   if($Address -eq '127.0.0.1'){Write-Host '单人飞行，仅本机可连接。'}
   else{Write-Host "进入机舱后请将此地址告诉朋友  $Address  （UDP 18784）" -ForegroundColor Green}
  }elseif(!$Address){$Address=Read-Host '请输入房主的局域网 IPv4 地址'}
  if(!(Test-LocalIP $Address)){throw '请输入局域网 IPv4 地址，无需填写端口。'}
 }
 $payload=Join-Path $PSScriptRoot 'crew.lua'
 $code="local mpMode,mpAddress,mpBuild='$Mode','$Address','$build'"+[Environment]::NewLine
 $code+="local cabinCareerPath='../../../../profile/A380-career.log'"+[Environment]::NewLine

 [IO.File]::WriteAllText("$ue\Mods\A380Crew\Scripts\main.lua",$code+[IO.File]::ReadAllText($payload,$utf),$utf)
 $log=Join-Path $ue 'UE4SS.log'
 if(Test-Path -LiteralPath $log){Move-Item -LiteralPath $log -Destination "$root\research\previous.log" -Force}
 $proc=Start-Process -FilePath "$bin\$exe" -WorkingDirectory $bin -ArgumentList $opts -WindowStyle Normal -PassThru
 for($i=0;$i -lt 180;$i++){
  if($proc.HasExited){throw '游戏在加载完成前退出。请检查 Steam、游戏版本和日志。'}
  if((Test-Path -LiteralPath $log) -and (Select-String -LiteralPath $log -SimpleMatch '[A38] MP_START' -Quiet)){break}
  Start-Sleep -Milliseconds 300
 }
 if($i -eq 180){throw "Mod 未成功加载，请检查 $log"}
 Write-Host "Mod 已启动  $build    请保留此窗口，游戏结束后会自动关闭。"
 Write-Host '本机语音默认关闭，可在游戏中按 Scroll Lock 切换。'
 Watch-CabinLog $proc $log {
  param($text)
  if($text -match '\[A38\] MP_GATE_LATE '){Write-Warning '载客倍率启用过晚，本轮旅客可能仍是原版人数。请从一开始创建仅限好友的房间。'}
  if($text -match '\[A38\] MP_QUEUE (\d+) (\d+)'){Write-Host ("第 {0} 天，待检旅客 {1} 人。" -f $Matches[1],$Matches[2])}
  if($text -match '\[A38\] MP_HOST ' -and $Address -ne '127.0.0.1'){Write-Host '房间已就绪，可以邀请朋友。' -ForegroundColor Green}
  if($text -match '\[A38\] MP_LEFT'){Write-Warning '已离开本局，请关闭游戏并重新启动联机包后再进入其他房间。'}
  if($text -match '\[A38\] MP_JOIN '){Write-Host '一位机组成员已完成同步。' -ForegroundColor Green}
  if($text -match '\[A38\] MP_CLIENT '){Write-Host 'A380 机舱已同步。' -ForegroundColor Green}
  if($text -match '\[A38\] MP_MISMATCH'){Write-Warning '版本不一致。请退出房间，所有人换用同一份联机包。'}
  if($text -match 'LUA_ERRRUN|Ref was not function'){Write-Warning "UE4SS 回调异常，货位和机舱更新可能已停止。请保留日志 $log"}
  if($text -match '\[A38\] MP_ERROR'){Write-Warning "同步出错，请退出重试。日志在 $log"}
  if($text -match '\[A38\] MP_PUBLIC'){Write-Warning '请创建仅限好友的房间。公开房不加载 A380。'}
  if($text -match '\[A38\] MP_TIMEOUT'){Write-Warning '未找到兼容房主。请检查房间、网络和 Mod 版本。'}
 }
}
$lock=[Threading.Mutex]::new($false,'Local\A380NativeCrew_27472029')
try{
 try{$owned=$lock.WaitOne(0)}catch [Threading.AbandonedMutexException]{$owned=$true}
 # A first-time, prepare-only copy writes exclusively to a new directory.
 # Actual play and updates to an existing copy still require a clean exit.
 $freshCopy=$awake -and $PrepareOnly -and !(Test-Path -LiteralPath $root)
 if(!$owned -or (!$freshCopy -and (Get-Process -Name TrashJet-Win64-Shipping -ErrorAction SilentlyContinue))){throw '请先关闭已经运行的试玩版和启动器。'}
 foreach($d in $root,"$root\profile","$root\research"){[IO.Directory]::CreateDirectory($d)|Out-Null}
 $luaHash='@LUA_HASH@'
 $dllHash='@DLL_HASH@'
 Assert-FileHash "$PSScriptRoot\crew.lua" $luaHash
 Assert-FileHash "$PSScriptRoot\CabinLabCrew.dll" $dllHash
 Install-CrewCopy
 foreach($path in $root,$game,"$game\TrashJet","$game\TrashJet\Binaries",$bin,$ue,"$ue\Mods","$ue\Mods\A380Crew","$ue\Mods\A380Crew\Scripts","$ue\Mods\A380Crew\Scripts\main.lua","$root\profile","$root\profile\A380-career.log","$bin\CabinLabCrew.dll","$ue\Mods\mods.txt","$ue\UE4SS.log","$root\research\previous.log","$root\research"){
  if((Test-Path -LiteralPath $path) -and ((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint)){throw "不支持符号链接。$path"}
 }
 Assert-FileHash "$bin\$exe" $demoHash
 Assert-FileHash "$ue\UE4SS.dll" '3843D81A8280096B0DE3C750EEBF15507E374C250DC551CBF07E7BE7ACC1E2BA'
 Assert-FileHash "$bin\dwmapi.dll" '21FAFB3E49958E2B16721D57D5C1AF3EFCAAAE6D91A430BB6124A67E80F5FB42'
 if((Get-Content -LiteralPath "$ue\Mods\mods.txt" -Raw).Trim() -ne 'A380Crew : 1'){throw '独立副本的 Mod 列表已变更。'}
 Copy-Item -LiteralPath "$PSScriptRoot\CabinLabCrew.dll" -Destination "$bin\CabinLabCrew.dll" -Force
 Assert-FileHash "$bin\CabinLabCrew.dll" $dllHash
 if($PrepareOnly){Write-Host "已准备好联机副本  $game"}else{Start-CrewGame}
}finally{if($owned){$lock.ReleaseMutex()};$lock.Dispose()}
