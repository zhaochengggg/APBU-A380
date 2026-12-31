param([switch]$OffscreenCheck,[switch]$NoGraphics,[switch]$Pick,[string]$Version,[ValidateRange(1,3)][int]$Passengers=3)
$ErrorActionPreference='Stop'
$env:PYTHONUTF8='1'
$env:PYTHONIOENCODING='utf-8'
$env:PYTHONDONTWRITEBYTECODE='1'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
# Use the same SHA-256 checks from Windows PowerShell 5.1 even when a
# parent process has supplied a PowerShell 7 module search path.
function Get-CabinLabFileDigest([string]$FilePath) {
 $sha=[System.Security.Cryptography.SHA256]::Create()
 try {
  $stream=[System.IO.File]::OpenRead($FilePath)
  try { return [System.BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','') }
  finally { $stream.Dispose() }
 } finally { $sha.Dispose() }
}
$Walk=$true
$Live=$true
$kind='LIVE'
$Menu=$false
$ScriptName='CabinLab'
$Render=(-not $NoGraphics)
$Tag=if($OffscreenCheck){if($NoGraphics){'snapshotLaunchNull'}else{'snapshotLaunchRender'}}else{'snapshotSession'}
$Seconds=80
if($NoGraphics -and (-not $OffscreenCheck)){throw '-NoGraphics is only available for launch checks'}
$project=Split-Path $PSScriptRoot -Parent
$root=Split-Path $project -Parent
$bin=Join-Path $root 'lab\TrashJet\Binaries\Win64'
$exe=Join-Path $bin 'TrashJet-Win64-Shipping.exe'
$ue=Join-Path $bin 'ue4ss'
$log=Join-Path $ue 'UE4SS.log'
$run=Join-Path $root 'research'
if(-not (Test-Path -LiteralPath $run)){New-Item -ItemType Directory -Path $run | Out-Null}
$profileName=if($OffscreenCheck){'snapshot-check-Profile'}else{'snapshot-Profile'}
$userDir=Join-Path $root $profileName
if($Tag -notmatch '^[-a-zA-Z_0-9]+$' -or $ScriptName -notmatch '^[-a-zA-Z_0-9]+$' -or $root -match '\s'){throw 'Bad source, tag, or lab root'}
if(-not (Test-Path -LiteralPath $exe -PathType Leaf)){
 throw "Missing offline game copy at $exe. See README.md and run prepare.py from the repository root before launching."
}
if((Get-CabinLabFileDigest $exe) -ne '02EFD8BA20A441A63B78250D552BBC270397A8C71C5A9C895247319E8D5F0406'){throw 'Wrong lab build'}
if(Get-Process -Name 'TrashJet-Win64-Shipping' -ErrorAction SilentlyContinue){throw 'Close the other game before starting the offline lab.'}
$other=$false
if(-not (Test-Path -LiteralPath $userDir)){New-Item -ItemType Directory -Path $userDir | Out-Null}
$targetScript=Join-Path $ue 'Mods\DeckProbe\Scripts\main.lua'
foreach($item in @('lab','lab\TrashJet','lab\TrashJet\Binaries',$profileName,'research','lab\TrashJet\Binaries\Win64','lab\TrashJet\Binaries\Win64\ue4ss','lab\TrashJet\Binaries\Win64\ue4ss\Mods','lab\TrashJet\Binaries\Win64\ue4ss\Mods\DeckProbe','lab\TrashJet\Binaries\Win64\ue4ss\Mods\DeckProbe\Scripts')){
 $path=Join-Path $root $item
 if((Get-Item -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'This launcher only supports a separate local lab'}
}
$temp=Join-Path ([IO.Path]::GetTempPath()) ('CabinLab-'+[guid]::NewGuid().ToString('N')+'.lua')
$arg=@((Join-Path $project 'bridge\launch.py'),'--dest',$temp,'--offline-gate',$Passengers)
if($Pick){$arg+='--pick'}
if($Version){$arg+=@('--version',$Version)}
try{
 & python @arg
 if($LASTEXITCODE -eq 7){exit 0}
 if($LASTEXITCODE -ne 0){throw 'CabinLab could not compile the selected snapshot.'}
 $source=[IO.File]::ReadAllText($temp,[Text.Encoding]::UTF8)
 if($OffscreenCheck){
  $source="local cabinCareerPath=nil"+[Environment]::NewLine+$source
 }else{
  . "$PSScriptRoot\deckAudio.ps1"
  $source="local cabinCareerPath='../../../../snapshot-Profile/A380-career.log'"+[Environment]::NewLine+$source
 }
}finally{
 if(Test-Path -LiteralPath $temp){Remove-Item -LiteralPath $temp -Force}
}
$opts=@('-nosteam','-NoEOS','-NoOnlineSubsystem','-NoSplash','-NoSound','-unattended','-NoCrashDialog','-NoSend','-NoAnalytics','-NoScreenMessages','-ini:Engine:[OnlineSubsystem]:DefaultPlatformService=Null',"-UserDir=$userDir",'-ExecCmds="t.MaxFPS 45"')
if($Live -and -not $OffscreenCheck){$opts=@($opts | Where-Object {$_ -notin @('-NoSound','-NoScreenMessages')})}
if($other){$opts+=@('-multiprocess','-NoSplash','-NoLoadingScreen','-NoMessaging','-NoLiveCoding','-NoXGE')}
if(-not $Menu){$opts=@('/Game/TJ/Maps/L_Game')+$opts}
$style='Hidden'
if($Walk -and -not $OffscreenCheck){
 $style='Normal'
 $opts+=@('-windowed','-ResX=1280','-ResY=800','-ForceRes','-dx11')
}elseif(-not $Render){$opts+='-nullrhi'}else{$opts+=@('-RenderOffScreen','-windowed','-ResX=960','-ResY=540','-ForceRes','-dx11')}
$mods=Join-Path $ue 'Mods\mods.txt'
if((Get-CabinLabFileDigest (Join-Path $ue 'UE4SS.dll')) -ne '3843D81A8280096B0DE3C750EEBF15507E374C250DC551CBF07E7BE7ACC1E2BA'){throw 'Loader mismatch'}
if((Get-CabinLabFileDigest (Join-Path $bin 'dwmapi.dll')) -ne '21FAFB3E49958E2B16721D57D5C1AF3EFCAAAE6D91A430BB6124A67E80F5FB42'){throw 'Proxy mismatch'}
foreach($f in @($mods,$targetScript,$log,"$userDir\A380-career.log")){
 if((Test-Path -LiteralPath $f) -and ((Get-Item -LiteralPath $f).Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Unexpected link in lab'}
}
if((Get-Content -LiteralPath $mods -Raw).Trim() -ne 'DeckProbe : 0'){throw 'Unexpected mod list or preview already starting'}
if(-not(Test-Path -LiteralPath $targetScript -PathType Leaf)){throw 'Missing local lab entry script'}
$owned=$false
$lock=[Threading.Mutex]::new($false,'Local\APBU_A380_Cargo_startup')
try{$owned=$lock.WaitOne(0)}catch [Threading.AbandonedMutexException]{$owned=$true}
if(-not $owned){$lock.Dispose();throw 'An A380 session is already launching.'}
try{
 $original=[IO.File]::ReadAllBytes($targetScript)
 $originalMods=[IO.File]::ReadAllBytes($mods)
 if([Text.Encoding]::UTF8.GetString($originalMods).Trim() -ne 'DeckProbe : 0' -or @(Get-Process -Name 'TrashJet-Win64-Shipping' -ErrorAction SilentlyContinue | Where-Object {$_.Path -eq $exe}).Count -gt 0){throw 'Offline copy is busy.'}
 $oldLog=$null
 if($OffscreenCheck -and (Test-Path -LiteralPath $log)){$oldLog=[IO.File]::ReadAllBytes($log)}
}catch{
 $lock.ReleaseMutex();$lock.Dispose();throw
}
$proc=$null
$notice=$null
$ready=$false
$checked=$false
$tt=[Diagnostics.Stopwatch]::StartNew()
try{
 if(Test-Path -LiteralPath $log){Copy-Item -LiteralPath $log -Destination (Join-Path $run 'before-snapshot-session.log') -Force; Remove-Item -LiteralPath $log}
 [IO.File]::WriteAllText($targetScript,$source,[Text.UTF8Encoding]::new($false))
 [IO.File]::WriteAllText($mods,'DeckProbe : 1'+[Environment]::NewLine)
 $proc=Start-Process -FilePath $exe -WorkingDirectory $bin -ArgumentList $opts -WindowStyle $style -PassThru
 if($style -eq 'Hidden' -and (-not $proc.HasExited)){try{$proc.PriorityClass=[Diagnostics.ProcessPriorityClass]::BelowNormal}catch{}}
 if($style -eq 'Hidden'){$notice=[Threading.EventWaitHandle]::new($false,[Threading.EventResetMode]::ManualReset,"Local\APBU_A380_Test_$($proc.Id)")}
 while(!$proc.HasExited -and $tt.Elapsed.TotalSeconds -lt $Seconds){
  Start-Sleep -Milliseconds 350
  if($notice -and $notice.WaitOne(0)){'Giving the lab to the player.';break}
  if(Test-Path -LiteralPath $log){
   $t=Get-Content -LiteralPath $log -Tail 50 -ErrorAction SilentlyContinue
   if($t -match 'GATE_LOAD_FAILED'){throw 'CabinLab native layout failed. Check the build and loader.'}
   if($Walk){
    if(-not $ready -and ($t -match ("\[A38\] "+$kind+"_READY .*ignoreMove false ignoreLook false"))){
     [IO.File]::WriteAllBytes($mods,$originalMods)
     $ready=$true
     if(-not $OffscreenCheck){break}
    }
    if($ready -and ($t -match ("\[A38\] "+$kind+"_CHECK .*ignoreMove false ignoreLook false"))){
     $checked=((Get-Content -LiteralPath $mods -Raw).Trim() -eq 'DeckProbe : 0')
     break
    }
   }
   if($t -match '\[A38\] FINISH'){Start-Sleep -Milliseconds 350; break}
  }
 }
}finally{
 try{
 if($notice){$notice.Dispose()}
 [IO.File]::WriteAllBytes($mods,$originalMods)
 [IO.File]::WriteAllBytes($targetScript,$original)
 $interactive=($Walk -and $ready -and (-not $OffscreenCheck) -and $proc -and (-not $proc.HasExited))
 if($proc -and !$proc.HasExited -and (-not $interactive) -and $proc.Path -eq $exe){Stop-Process -InputObject $proc -Force -ErrorAction SilentlyContinue; $null=$proc.WaitForExit(3000)}
 if($interactive){if($Live){'CabinLab ready. E interact, left click load or take, W/S climb, Space release, F8 counts, F10 stair escape.'}else{'A380 ground preview is ready. Use Alt+F4 to exit.'}}else{"Elapsed $([Math]::Round($tt.Elapsed.TotalSeconds,2)) exit $($proc.ExitCode)"}
 if(Test-Path -LiteralPath $log){
   $lines=Get-Content -LiteralPath $log -Encoding UTF8
   $summary=$lines | Where-Object {$_ -match '\[A38\]|Lua error|[Ee]rror executing|stack traceback|DeckProbe.*lua:'} | ForEach-Object {$_ -replace '^.*?\[A38\] ',''}
   if($summary){$summary | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $run "$Tag.log"); if(-not $interactive){$summary | Select-Object -Last 22}}
   else{$lines | Select-Object -Last 22}
 }else{'No UE4SS.log'}
 }finally{
  try{
   if($OffscreenCheck){
    if($null -ne $oldLog){[IO.File]::WriteAllBytes($log,[byte[]]$oldLog)}
    elseif(Test-Path -LiteralPath $log){Remove-Item -LiteralPath $log -Force}
   }
  }finally{if($owned){$lock.ReleaseMutex()};$lock.Dispose()}
 }
}
if($Walk -and -not $OffscreenCheck -and -not $interactive){throw "The A380 lab could not start. See research/$Tag.log."}
if($interactive){
 Write-Host '本机语音默认关闭，可在游戏中按 Scroll Lock 切换。保持此窗口开启可接收语音，游戏退出后自动关闭。'
 Watch-CabinLog $proc $log
}
if($Walk -and $OffscreenCheck){
 if(-not $checked){throw 'The A380 startup check failed'}
 'Passed: fully loaded, inputs available, loader flag reset.'
}
